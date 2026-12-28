// Settings. Colours are written like CSS colours; kbrgb applies GAMMA before
// sending, so fades look even.

use crate::keys::Rgb;
use crate::scene::Base;

/// Background at start. See scene.rs for each; `kbrgb send base NAME` switches
/// live, using the defaults below when no colours are given.
pub const BASE: Base = Base::Borealis;

// Borealis: the northern lights; its colours are fixed (scene.rs, borealis()).

/// Static: one colour (the bar's silver, dimmed).
pub const STATIC: Rgb = Rgb(0x9a, 0x98, 0xa4);
/// Aurora: two close tones drifting slowly across the board, slate and a
/// silver-mauve.
pub const AURORA_A: Rgb = Rgb(0x6e, 0x6d, 0x7a);
pub const AURORA_B: Rgb = Rgb(0xb0, 0x9c, 0xc0);
/// Breathe: the colour swells and settles; one breath in ms.
pub const BREATHE: Rgb = Rgb(0x9a, 0x98, 0xa4);
pub const BREATHE_MS: u32 = 7000;
/// Lowest point of a breath, as a share of the colour.
pub const BREATHE_LOW: f32 = 0.55;
/// Starlight: a dim board with single keys slowly twinkling silver.
pub const STARLIGHT_BG: Rgb = Rgb(0x60, 0x5f, 0x6a);
pub const STARLIGHT_STAR: Rgb = Rgb(0xff, 0xff, 0xff);

/// Moving backgrounds keep moving while the screen is on, and ease to a stop
/// while it's off (never freezing mid-motion). Set this to stop them that many
/// seconds after the last keypress instead; 0 never does.
pub const BASE_IDLE_S: f32 = 0.0;

// Stars: single keys twinkling in light cyan over the background, each on
// its own slow cycle (about 5 at a time), with a faint shimmer at their peak.
pub const STARS: bool = true;
pub const STAR_COLOR: Rgb = Rgb(0x7a, 0xe8, 0xff);
/// One star in four twinkles this pink instead.
pub const STAR_ALT: Rgb = Rgb(0xff, 0x5a, 0xe6);
/// How strongly a star covers the background at its peak.
pub const STAR_STRENGTH: f32 = 0.9;

// The keypress glow: the key you press lights up lime green, stays lit while held
// and fades back into the background after you let go. Drawn over the ripples.
pub const PRESS: bool = true;
/// Lime green (#65FE08), yellower than the aurora's emerald so it stands out.
pub const PRESS_COLOR: Rgb = Rgb(0x65, 0xfe, 0x08);
/// The fade after release, in ms.
pub const PRESS_FADE_MS: f32 = 1600.0;
/// A white-hot flash at the moment of the press (share of white, fading
/// within about 0.15 s), so a press reads as a strike, not just a colour.
pub const PRESS_FLASH: f32 = 0.6;
/// While held the key burns brighter than the colour alone (share of white),
/// cooling to pure PRESS_COLOR during the first part of the fade.
pub const PRESS_HOT: f32 = 0.3;
/// Even a quick tap stays at full colour this long before fading.
pub const PRESS_MIN_MS: f32 = 90.0;

// Ripples on keypress, blended over the base. Distances are in layout units:
// keys are 47 apart, so 400 is about 8.5 keys. See scene.rs for the shape.
/// Off by default; `kbrgb send ripple on` brings it back.
pub const RIPPLE: bool = false;
/// The ring's leading edge, and the pressed key.
pub const RIPPLE_CREST: Rgb = Rgb(0xff, 0xff, 0xff);
/// The tail it leaves behind (the bar's --silver, a little dimmer).
pub const RIPPLE_WAKE: Rgb = Rgb(0xc4, 0xc2, 0xcc);
/// How far the ring travels before it stops; it slows down on the way
/// (starts at 2 x REACH / LIFE units per second, about 9 keys/s).
pub const RIPPLE_REACH: f32 = 400.0;
/// How long one ripple lasts, in ms.
pub const RIPPLE_LIFE_MS: f32 = 1800.0;
/// Softness of the leading edge (about half a key: sharp, but never thinner
/// than one LED, which would flicker as it jumps between keys).
pub const RIPPLE_FRONT: f32 = 22.0;
/// Length of the tail behind the edge (about 1.6 keys).
pub const RIPPLE_TAIL: f32 = 75.0;
/// With the keypress glow off: the pressed key stays white while held,
/// then fades over this many ms.
pub const RIPPLE_RELEASE_MS: f32 = 400.0;
/// At most this many ripples at once; the oldest goes first.
pub const RIPPLE_MAX: usize = 12;

/// Overall brightness, 0-100. `kbrgb send brightness N` changes it live.
pub const BRIGHTNESS: u8 = 100;
/// How colour values map to LED power. 2.2 is a screen's curve, but these
/// LEDs under keycaps then look dim in the mid-tones; 1.6 keeps fades smooth
/// with much brighter colours. `kbrgb send gamma N` (1-3) tries others live.
pub const GAMMA: f32 = 1.6;

/// Frame interval while something moves. A frame takes about 15 ms on the
/// wire, so 33 ms keeps the keyboard's link idle half the time; the ring moves
/// at most a third of a key per frame, so 30 fps looks smooth. When nothing
/// moves, the only traffic is the once-a-second resend the keyboard needs to
/// keep a frame.
pub const FRAME_MS: i32 = 33;
