// The layers, composed bottom to top into one frame:
//   1. base     the background: borealis, aurora, breathe, starlight, static...
//   2. stars    keys twinkling light cyan (STARS)
//   3. ripples  waves from each keypress, screen-blended over the base (off)
//   4. presses  the pressed key lit (lime), fading after release
//   5. overlays named groups of keys with fixed colours (workspaces...), drawn
//               over everything; a later group wins
// then brightness and gamma.
//
// Colours are blended in the gamma-encoded space they're written in (like CSS),
// so a linear fade there looks even to the eye; GAMMA converts at the end.
//
// A ripple, built for 66 LEDs at 30 fps:
// - It's a wave with a wake, not a thin ring: a crisp leading edge (RIPPLE_FRONT)
//   and a long soft tail (RIPPLE_TAIL). A band narrower than one key flickers
//   as it jumps from LED to LED; this one glides.
// - It slows as it spreads (ease-out to RIPPLE_REACH) and fades as it goes,
//   like a ripple on water rather than a radar sweep.
// - The crest is RIPPLE_CREST (near white), the tail RIPPLE_WAKE (silver).
// - Distances run between key edges, not centres, so long keys (Space, Shift,
//   Enter) light when the wave actually reaches them, and Space sends a flat
//   wave up the board.
// - Overlapping ripples screen-blend (1 - (1-a)(1-b)), so fast typing builds
//   up light without flattening into solid white.
//
// A press: PRESS_COLOR at once, with a brief white-hot flash, burning brighter
// (PRESS_HOT) while the key is down (at least PRESS_MIN_MS, so a quick tap still shows), then an
// ease-out fade over PRESS_FADE_MS: it starts to dim straight away and lands
// softly, with no visible last step. Pressing the key again restarts it.
//
// Moving backgrounds run on their own clock (`clock`), which slows to a stop
// while the screen is off (and BASE_IDLE_S after the last keypress, if set)
// and speeds up again afterwards, so the motion eases out and in instead of
// freezing; once stopped, nothing is drawn until something changes.

use crate::config;
use crate::keys::{Frame, Key, Rgb, KEYS, KEY_H};
use std::time::Instant;

#[derive(Clone, Copy)]
pub enum Base {
    Off,
    Static(Rgb),
    /// Left to right.
    Gradient(Rgb, Rgb),
    /// Two tones drifting in broad, slow, soft-edged shapes.
    Aurora(Rgb, Rgb),
    /// The northern lights: a folded curtain over a night sky (see borealis()).
    Borealis,
    /// The colour swells and settles; period in ms.
    Breathe(Rgb, u32),
    /// A dim board where single keys twinkle, each at its own pace.
    Starlight(Rgb, Rgb),
    /// A band of colour sweeping left to right; period in ms.
    Wave(Rgb, Rgb, u32),
}

impl Base {
    fn moves(&self) -> bool {
        matches!(self, Base::Aurora(..) | Base::Borealis | Base::Breathe(..) | Base::Starlight(..) | Base::Wave(..))
    }
}

struct Ripple {
    origin: &'static Key,
    t0: Instant,
    released: Option<Instant>,
}

struct Press {
    key: &'static Key,
    t0: Instant,
    released: Option<Instant>,
}

pub struct Scene {
    pub base: Base,
    pub ripple: bool,
    pub crest: Rgb,
    pub wake: Rgb,
    pub stars: bool,
    pub star_color: Rgb,
    pub press: bool,
    pub press_color: Rgb,
    pub press_fade_ms: f32,
    pub brightness: u8,
    /// How loud the PC is playing, 0-1 (set by the daemon; see audio.rs).
    pub audio: f32,
    /// False while the screen is off: moving backgrounds ease to a stop.
    pub display_on: bool,
    ripples: Vec<Ripple>,
    presses: Vec<Press>,
    overlays: Vec<(String, Vec<(u8, Rgb)>)>,
    gamma: [u8; 256],
    /// The background's clock in seconds, and how fast it runs (0-1).
    clock: f32,
    speed: f32,
    last_frame: Instant,
    last_input: Instant,
    /// Borealis: typing energy (0-1, decays), and the substorms on the clock.
    energy: f32,
    surge_at: f32,
    next_surge: f32,
}

fn ms_since(t: Instant, now: Instant) -> f32 {
    now.saturating_duration_since(t).as_secs_f32() * 1000.0
}

fn lerp(a: Rgb, b: Rgb, t: f32) -> [f32; 3] {
    let l = |a: u8, b: u8| a as f32 + (b as f32 - a as f32) * t;
    [l(a.0, b.0), l(a.1, b.1), l(a.2, b.2)]
}

/// Encoded 0-255 to LED duty. Never maps a lit value to 0, so dim colours
/// stay visible instead of switching off.
fn gamma_table(g: f32) -> [u8; 256] {
    let mut t = [0u8; 256];
    for (i, v) in t.iter_mut().enumerate() {
        let x = ((i as f32 / 255.0).powf(g) * 255.0).round() as u8;
        *v = if i > 0 { x.max(1) } else { 0 };
    }
    t
}

fn smoothstep(x: f32) -> f32 {
    let x = x.clamp(0.0, 1.0);
    x * x * (3.0 - 2.0 * x)
}

/// A fixed pseudo-random number in 0-1 for (a, b).
fn hash(a: u32, b: u32) -> f32 {
    let mut h = a.wrapping_mul(0x9E37_79B1) ^ b.wrapping_mul(0x85EB_CA77);
    h ^= h >> 15;
    h = h.wrapping_mul(0x2C1B_3C6D);
    h ^= h >> 12;
    h = h.wrapping_mul(0x297A_2D39);
    h ^= h >> 15;
    (h >> 8) as f32 / (1u32 << 24) as f32
}

/// How lit key `id` is as a star at clock time t (0-1). Each key twinkles on
/// its own cycle of 5-11 s, skipping about half its cycles at random, so about
/// 5 keys glow at any moment: a soft 1.8 s rise and fall with a faint shimmer
/// at the peak, like a star through air.
fn twinkle(id: u32, t: f32) -> f32 {
    twinkle_cycle(id, t).0
}

/// twinkle(), and a fixed random 0-1 for this twinkle (to vary its colour).
fn twinkle_cycle(id: u32, t: f32) -> (f32, f32) {
    const TWINKLE: f32 = 1.8;
    let period = 5.0 + 6.0 * hash(id, 0);
    let x = t / period + hash(id, 1);
    let cycle = x.floor() as u32;
    let local = (x - x.floor()) * period;
    let pick = hash(id, cycle.wrapping_add(2));
    if local >= TWINKLE || pick >= 0.5 {
        return (0.0, 0.0);
    }
    let b = (std::f32::consts::PI * local / TWINKLE).sin().powi(2);
    (b * (0.88 + 0.12 * (11.0 * t + 6.0 * hash(id, 3)).sin()), pick * 2.0)
}

/// Gap between two keys' edges (0 for the same or touching keys).
fn edge_distance(a: &Key, b: &Key) -> f32 {
    let dx = ((a.x - b.x).abs() - (a.w + b.w) / 2.0).max(0.0);
    let dy = ((a.y - b.y).abs() - KEY_H).max(0.0);
    (dx * dx + dy * dy).sqrt()
}

impl Ripple {
    /// (brightness 0-1, how much of it is crest 0-1) at key `k`. `glow`: light
    /// the pressed key itself (when the press layer is off).
    fn at(&self, k: &Key, now: Instant, glow: bool) -> (f32, f32) {
        let p = (ms_since(self.t0, now) / config::RIPPLE_LIFE_MS).min(1.0);
        let mut v = 0.0;
        let mut crest = 0.0;
        if p < 1.0 {
            // ease-out: fast at first, settling at REACH
            let r = config::RIPPLE_REACH * (1.0 - (1.0 - p) * (1.0 - p));
            let s = edge_distance(self.origin, k) - r; // > 0: ahead of the edge
            let shape = if s > 0.0 { s / config::RIPPLE_FRONT } else { s / config::RIPPLE_TAIL };
            let fade = (1.0 - p).powf(1.6);
            v = (-shape * shape).exp() * fade;
            crest = (-(s / config::RIPPLE_FRONT).powi(2)).exp();
        }
        if glow && std::ptr::eq(k, self.origin) {
            let g = match self.released {
                None => 1.0,
                Some(t) => (1.0 - ms_since(t, now) / config::RIPPLE_RELEASE_MS).max(0.0).powi(2),
            };
            if g > v {
                return (g, 1.0);
            }
        }
        (v, crest)
    }

    fn alive(&self, now: Instant) -> bool {
        ms_since(self.t0, now) < config::RIPPLE_LIFE_MS
            || self.released.is_none_or(|t| ms_since(t, now) < config::RIPPLE_RELEASE_MS)
    }
}

impl Press {
    /// How long it has been fading: from release, but not before PRESS_MIN_MS.
    fn fading_ms(&self, now: Instant) -> Option<f32> {
        let r = self.released?;
        Some(ms_since(r, now).min(ms_since(self.t0, now) - config::PRESS_MIN_MS).max(0.0))
    }

    /// (colour, opacity 0-1) now.
    fn at(&self, now: Instant, color: Rgb, fade_ms: f32) -> ([f32; 3], f32) {
        let a = match self.fading_ms(now) {
            None => 1.0,
            // ease-out: dims at once, lands softly
            Some(ms) => (1.0 - ms / fade_ms).max(0.0).powf(1.7),
        };
        let flash = config::PRESS_FLASH * (-ms_since(self.t0, now) / 90.0).exp();
        let hot = match self.fading_ms(now) {
            None => config::PRESS_HOT,
            Some(ms) => config::PRESS_HOT * (1.0 - smoothstep(ms / (0.4 * fade_ms))),
        };
        (lerp(color, Rgb(255, 255, 255), flash.max(hot)), a)
    }

    fn alive(&self, now: Instant, fade_ms: f32) -> bool {
        self.fading_ms(now).is_none_or(|ms| ms < fade_ms)
    }
}

impl Scene {
    pub fn new() -> Scene {
        let now = Instant::now();
        Scene {
            base: config::BASE,
            ripple: config::RIPPLE,
            crest: config::RIPPLE_CREST,
            wake: config::RIPPLE_WAKE,
            stars: config::STARS,
            star_color: config::STAR_COLOR,
            press: config::PRESS,
            press_color: config::PRESS_COLOR,
            press_fade_ms: config::PRESS_FADE_MS,
            brightness: config::BRIGHTNESS,
            audio: 0.0,
            display_on: true,
            ripples: Vec::new(),
            presses: Vec::new(),
            overlays: Vec::new(),
            gamma: gamma_table(config::GAMMA),
            clock: 0.0,
            speed: 1.0,
            last_frame: now,
            last_input: now,
            energy: 0.0,
            surge_at: -1000.0,
            next_surge: 20.0,
        }
    }

    pub fn press(&mut self, k: &'static Key, now: Instant) {
        self.last_input = now;
        self.energy = (self.energy + 0.05).min(1.0);
        if self.ripple {
            if self.ripples.len() >= config::RIPPLE_MAX {
                self.ripples.remove(0);
            }
            self.ripples.push(Ripple { origin: k, t0: now, released: None });
        }
        if self.press {
            self.presses.retain(|p| !std::ptr::eq(p.key, k));
            self.presses.push(Press { key: k, t0: now, released: None });
        }
    }

    pub fn release(&mut self, k: &'static Key, now: Instant) {
        for r in self.ripples.iter_mut().filter(|r| std::ptr::eq(r.origin, k) && r.released.is_none()) {
            r.released = Some(now);
        }
        for p in self.presses.iter_mut().filter(|p| std::ptr::eq(p.key, k) && p.released.is_none()) {
            p.released = Some(now);
        }
    }

    /// Replaces an overlay group; an empty list removes it.
    pub fn set_overlay(&mut self, group: &str, keys: Vec<(u8, Rgb)>) {
        match self.overlays.iter().position(|(g, _)| g == group) {
            Some(i) if keys.is_empty() => {
                self.overlays.remove(i);
            }
            Some(i) => self.overlays[i].1 = keys,
            None if keys.is_empty() => {}
            None => self.overlays.push((group.to_string(), keys)),
        }
    }

    pub fn clear_overlays(&mut self) {
        self.overlays.clear();
    }

    pub fn set_gamma(&mut self, g: f32) {
        self.gamma = gamma_table(g.clamp(1.0, 3.0));
    }

    /// Wakes a moving background (after a command changes it).
    pub fn wake(&mut self) {
        self.last_input = Instant::now();
    }

    fn base_awake(&self, now: Instant) -> bool {
        self.display_on
            && (config::BASE_IDLE_S <= 0.0
                || now.saturating_duration_since(self.last_input).as_secs_f32() < config::BASE_IDLE_S)
    }

    /// Whether the background listens to audio right now.
    pub fn uses_audio(&self) -> bool {
        matches!(self.base, Base::Borealis) && self.speed > 0.0
    }

    /// True while something moves, so frames must keep coming.
    pub fn animating(&self) -> bool {
        !self.ripples.is_empty()
            || !self.presses.is_empty()
            || ((self.base.moves() || self.stars) && (self.speed > 0.0 || self.base_awake(Instant::now())))
    }

    /// Advances the background clock, easing its speed towards 1 while you're
    /// typing and towards 0 once idle.
    fn tick(&mut self, now: Instant) {
        let dt = now.saturating_duration_since(self.last_frame).as_secs_f32().min(0.1);
        self.last_frame = now;
        let target = if self.base_awake(now) { 1.0 } else { 0.0 };
        let tau = if target > self.speed { 0.6 } else { 2.0 };
        self.speed += (target - self.speed) * (1.0 - (-dt / tau).exp());
        if target == 0.0 && self.speed < 0.01 {
            self.speed = 0.0;
        }
        self.clock += dt * self.speed;
        self.energy *= (-dt / 4.0).exp();
        if matches!(self.base, Base::Borealis) && self.clock >= self.next_surge {
            self.surge_at = self.clock;
            let n = (self.clock as u32).wrapping_add(7);
            self.next_surge = self.clock + 45.0 + 60.0 * hash(n, 99);
        }
    }

    /// The substorm envelope at clock time t: rises over 1.5 s, then fades
    /// over about 12 s.
    fn surge(&self, t: f32) -> f32 {
        let s = t - self.surge_at;
        if s < 0.0 {
            0.0
        } else if s < 1.5 {
            smoothstep(s / 1.5)
        } else {
            (-(s - 1.5) / 12.0).exp()
        }
    }

    /// The northern lights, after UnrealHero's "Aurora Borealis" Chroma
    /// profile (its colours are from the profile file) and real auroras:
    /// - A night sky (#010114) lit violet (#670bb5) in broad, slowly drifting
    ///   shapes, with darker gaps between them, so it never sits flat. Like
    ///   the profile's audio meter, the violet glows brighter with whatever
    ///   the PC is playing (`audio`, 0-1), but it's lit without sound too.
    /// - Magenta-pink (#ff00ff in the profile) blooming where the shapes are
    ///   brightest.
    /// - Two cyan curtains drifting slowly across from the right, folding as
    ///   they go and turning teal at the bottom, like the auroral green seen
    ///   through violet.
    /// - Now and then a faint white sheen sweeps left to right (the profile's
    ///   white wave).
    /// - Substorms every 45-105 s: everything brightens within a second and a
    ///   half and moves faster, then settles over about 12 s.
    /// - Typing feeds it like solar wind: a little brighter and livelier.
    fn borealis(&self, k: &Key) -> [f32; 3] {
        const NIGHT: Rgb = Rgb(0x04, 0x03, 0x1c);
        const VIOLET: Rgb = Rgb(0x7c, 0x1a, 0xe0);
        const MAGENTA: Rgb = Rgb(0xff, 0x22, 0xe0);
        const CYAN: Rgb = Rgb(0x48, 0xe4, 0xff);
        const TEAL: Rgb = Rgb(0x30, 0xf0, 0xc0);
        let t = self.clock;
        let s = self.surge(t);
        let e = self.energy;
        let tt = t * (1.0 + 0.6 * s + 0.4 * e); // livelier in a surge or while typing
        let u = k.x / 47.0; // columns, 0-15
        let v = (k.y - 57.5) / 47.0; // rows, 0 at the top

        // Violet body: three slow sine fields (shapes 10-25 keys across).
        let f = (0.50 * u + 0.23 * tt).sin()
            + (0.28 * u + 0.70 * v - 0.15 * tt + 1.7).sin()
            + (0.20 * (u - v) + 0.19 * tt + 4.1).sin();
        let body = smoothstep(0.5 + f / 4.0);
        let swell = 0.9 + 0.1 * (0.13 * t).sin();
        let lift = (0.62 + 0.38 * body) * swell * (1.0 + 0.55 * self.audio + 0.35 * s + 0.15 * e);
        let mut c = lerp(NIGHT, VIOLET, (0.55 + 0.45 * body) * lift.min(1.0));
        // Magenta where the body is brightest (a second, slower field).
        let g = (0.37 * u - 0.30 * v + 0.11 * tt + 0.6).sin() * 0.6 + (0.61 * u + 0.17 * tt + 2.9).sin() * 0.4;
        let m = smoothstep((g + 0.8 * body - 0.45) / 0.9) * (0.85 + 0.15 * self.audio);
        let mc = lerp(MAGENTA, MAGENTA, 0.0);
        for j in 0..3 {
            c[j] += (mc[j] - c[j]) * m * 0.8;
        }
        // Cyan curtains: two, half a cycle apart, crossing right to left
        // every ~30 s, folding with height.
        for phase in [0.0, 0.5] {
            let span = 24.0;
            let pos = 19.5 - ((tt / 30.0 + phase).fract()) * span;
            let centre = pos + 1.1 * (0.9 * v + 0.5 * tt + phase * 7.0).sin();
            let w = (-((u - centre) / 1.15).powi(2)).exp() * (0.8 + 0.2 * (1.7 * v + tt).sin());
            let cc = lerp(CYAN, TEAL, (v / 4.0).clamp(0.0, 1.0));
            for j in 0..3 {
                c[j] += (cc[j] - c[j]) * w * 0.85;
            }
        }
        // White sheen: a soft band sweeping left to right, once every ~11 s.
        let sweep = -4.0 + (t / 11.0).fract() * 30.0;
        let sh = (-((u - sweep + 0.3 * v) / 1.4).powi(2)).exp() * 0.28;
        for x in c.iter_mut() {
            *x += (255.0 - *x) * sh;
        }
        // Past full in a surge or loud audio: towards white, as a bright aurora.
        let over = (lift - 1.0).max(0.0) * 0.35;
        for x in c.iter_mut() {
            *x += (255.0 - *x) * over;
        }
        c
    }

    fn base_at(&self, i: usize, k: &Key) -> [f32; 3] {
        let t = self.clock;
        match self.base {
            Base::Off => [0.0; 3],
            Base::Static(a) => lerp(a, a, 0.0),
            Base::Gradient(a, b) => lerp(a, b, ((k.x - 43.5) / 707.0).clamp(0.0, 1.0)),
            Base::Aurora(a, b) => {
                // Three slow sine fields at different angles, scales and
                // speeds: broad shapes (11-28 keys across) that drift about a
                // third of a key per second and never visibly repeat.
                let (u, v) = (k.x / 47.0, k.y / 47.0);
                let f = (0.55 * u + 0.21 * t).sin()
                    + (0.30 * u + 0.62 * v - 0.13 * t + 1.7).sin()
                    + (0.22 * (u - v) + 0.17 * t + 4.1).sin();
                lerp(a, b, smoothstep(0.5 + f / 5.0))
            }
            Base::Borealis => self.borealis(k),
            Base::Breathe(a, period) => {
                let ph = t * 1000.0 / period.max(1) as f32 * std::f32::consts::TAU;
                let s = config::BREATHE_LOW + (1.0 - config::BREATHE_LOW) * (0.5 - 0.5 * ph.cos());
                let c = lerp(a, a, 0.0);
                [c[0] * s, c[1] * s, c[2] * s]
            }
            Base::Starlight(bg, star) => lerp(bg, star, twinkle(i as u32 + 1, t)),
            Base::Wave(a, b, period) => {
                let ph = (k.x / 750.0 - t * 1000.0 / period.max(1) as f32) * std::f32::consts::TAU;
                lerp(a, b, 0.5 + 0.5 * ph.sin())
            }
        }
    }

    /// For `kbrgb preview`: the frame at background time `t` (seconds) with
    /// this audio level, before brightness and gamma, as (key, colour).
    pub fn preview(&mut self, t: f32, audio: f32) -> Vec<(&'static str, Rgb)> {
        self.clock = t;
        self.audio = audio;
        self.gamma = gamma_table(1.0);
        self.brightness = 100;
        self.speed = 0.0;
        self.surge_at = -1000.0;
        self.next_surge = f32::MAX;
        let now = self.last_frame;
        let f = self.render(now);
        KEYS.iter().map(|k| (k.name, f[k.light as usize])).collect()
    }

    pub fn render(&mut self, now: Instant) -> Frame {
        self.ripples.retain(|r| r.alive(now));
        let fade = self.press_fade_ms;
        self.presses.retain(|p| p.alive(now, fade));
        self.tick(now);
        let mut f: Frame = [Rgb(0, 0, 0); 128];
        let scale = self.brightness.min(100) as f32 / 100.0;
        for (i, k) in KEYS.iter().enumerate() {
            let mut c = self.base_at(i, k);
            if self.stars {
                // other seeds than Base::Starlight, so the two never pair up
                let (b, pick) = twinkle_cycle(i as u32 + 101, self.clock);
                let b = b * config::STAR_STRENGTH;
                if b > 0.0 {
                    let col = if pick < 0.25 { config::STAR_ALT } else { self.star_color };
                    let sc = lerp(col, col, 0.0);
                    for j in 0..3 {
                        c[j] += (sc[j] - c[j]) * b;
                    }
                }
            }
            // Screen-blend all ripples into one intensity, with a crest share
            // weighted by how much each one contributes.
            let (mut dark, mut wsum, mut csum) = (1.0f32, 0.0f32, 0.0f32);
            for r in &self.ripples {
                let (v, crest) = r.at(k, now, !self.press);
                dark *= 1.0 - v.min(1.0);
                wsum += v;
                csum += v * crest;
            }
            let v = 1.0 - dark;
            if v > 0.0 {
                let rc = lerp(self.wake, self.crest, if wsum > 0.0 { csum / wsum } else { 0.0 });
                for i in 0..3 {
                    // screen: brightens towards the ripple colour, never past white
                    c[i] = 255.0 - (255.0 - c[i]) * (255.0 - rc[i] * v) / 255.0;
                }
            }
            if let Some(p) = self.presses.iter().find(|p| std::ptr::eq(p.key, k)) {
                let (pc, a) = p.at(now, self.press_color, fade);
                for i in 0..3 {
                    c[i] += (pc[i] - c[i]) * a;
                }
            }
            f[k.light as usize] = Rgb(
                self.gamma[(c[0] * scale).clamp(0.0, 255.0) as usize],
                self.gamma[(c[1] * scale).clamp(0.0, 255.0) as usize],
                self.gamma[(c[2] * scale).clamp(0.0, 255.0) as usize],
            );
        }
        for (_, keys) in &self.overlays {
            for &(light, c) in keys {
                let g = |v: u8| self.gamma[(v as f32 * scale) as usize];
                f[light as usize] = Rgb(g(c.0), g(c.1), g(c.2));
            }
        }
        f
    }
}
