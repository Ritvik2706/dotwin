// The running instance: a hidden message-only window that sleeps until
// something happens. Events:
//   WM_INPUT          a key on the X66 went down (Raw Input: a copy of the
//                     input, not a hook, so typing never waits on kbrgb)
//   WM_COPYDATA       a command from `kbrgb send ...` (AutoHotkey, the bar)
//   WM_DEVICECHANGE   a HID device arrived: resend the frame (replug)
//   WM_POWERBROADCAST resume from sleep: resend the frame; screen off/on:
//                     stop/restart a moving background
//   frame timer       armed only while something moves
// Nothing polls; with nothing moving the process makes no calls at all.

use crate::config;
use crate::keys;
use crate::scene::{Base, Scene};
use crate::win::*;
use crate::writer::Writer;
use std::cell::RefCell;
use std::collections::{HashMap, HashSet};
use std::time::Instant;

pub const CLASS: &str = "kbrgb";
pub const COPYDATA_MAGIC: usize = 0x6B62_7267; // "kbrg"

struct App {
    scene: Scene,
    writer: Writer,
    timer: Timer,
    animating: bool,
    meter: crate::audio::Meter,
    audio_at: Instant,
    ours: HashMap<HANDLE, bool>,
    held: HashSet<u16>,
}

thread_local! {
    static APP: RefCell<Option<App>> = const { RefCell::new(None) };
}

impl App {
    fn refresh(&mut self) {
        let now = Instant::now();
        if self.scene.uses_audio() {
            let dt = now.saturating_duration_since(self.audio_at).as_secs_f32().min(0.1);
            self.scene.audio = self.meter.level(dt);
        } else {
            self.meter.close();
            self.scene.audio = 0.0;
        }
        self.audio_at = now;
        let f = self.scene.render(now);
        self.writer.submit(f);
        if self.scene.animating() && !self.animating {
            self.timer.arm(config::FRAME_MS as u64 * 1000, config::FRAME_MS);
            self.animating = true;
        } else if !self.scene.animating() && self.animating {
            self.timer.cancel();
            self.animating = false;
        }
    }

    /// Whether a Raw Input device is the X66 (injected input has handle 0).
    fn is_ours(&mut self, h: HANDLE) -> bool {
        if h == 0 {
            return false;
        }
        *self.ours.entry(h).or_insert_with(|| unsafe {
            let mut n = 0u32;
            GetRawInputDeviceInfoW(h, RIDI_DEVICENAME, std::ptr::null_mut(), &mut n);
            let mut buf = vec![0u16; n as usize + 1];
            GetRawInputDeviceInfoW(h, RIDI_DEVICENAME, buf.as_mut_ptr().cast(), &mut n);
            String::from_utf16_lossy(&buf).to_lowercase().contains("vid_0c45&pid_8006")
        })
    }

    fn input(&mut self, lparam: isize) {
        let mut ri = std::mem::MaybeUninit::<RAWINPUT_KB>::zeroed();
        let mut size = std::mem::size_of::<RAWINPUT_KB>() as u32;
        let got = unsafe { GetRawInputData(lparam, RID_INPUT, ri.as_mut_ptr().cast(), &mut size, std::mem::size_of::<RAWINPUTHEADER>() as u32) };
        if got == u32::MAX || got == 0 {
            return;
        }
        let ri = unsafe { ri.assume_init() };
        if ri.header.dwType != RIM_TYPEKEYBOARD || !self.is_ours(ri.header.hDevice) {
            return;
        }
        let kb = &ri.keyboard;
        let sc = kb.MakeCode | if kb.Flags & RI_KEY_E0 != 0 { 0x100 } else { 0 };
        let Some(k) = keys::by_scancode(sc) else { return };
        if kb.Flags & RI_KEY_BREAK != 0 {
            if self.held.remove(&sc) {
                self.scene.release(k, Instant::now());
                self.refresh();
            }
            return;
        }
        if !self.held.insert(sc) {
            return; // auto-repeat
        }
        self.scene.press(k, Instant::now());
        self.refresh(); // draw now, not at the next tick: no added latency
    }

    /// Runs one command; returns a reply for the sender.
    fn command(&mut self, line: &str) -> Result<(), String> {
        let mut w = line.split_whitespace();
        match w.next().unwrap_or("") {
            // overlay GROUP [KEY=RRGGBB ...]   (no keys: remove the group)
            "overlay" => {
                let group = w.next().ok_or("overlay needs a group name")?;
                let mut keys = Vec::new();
                for kv in w {
                    let (k, c) = kv.split_once('=').ok_or(format!("expected KEY=RRGGBB, got {kv}"))?;
                    let key = keys::by_name(k).ok_or(format!("unknown key {k}"))?;
                    keys.push((key.light, keys::parse_rgb(c).ok_or(format!("bad colour {c}"))?));
                }
                self.scene.set_overlay(group, keys);
            }
            "clear" => self.scene.clear_overlays(),
            // base off | static [C] | gradient A B | borealis | aurora [A B] | breathe [C] [ms]
            //      | starlight [BG STAR] | wave A B [ms]   (no colours: config.rs's)
            "base" => {
                let kind = w.next().unwrap_or("");
                let args: Vec<&str> = w.collect();
                let c = |i: usize, d: keys::Rgb| match args.get(i) {
                    None => Ok(d),
                    Some(s) => keys::parse_rgb(s).ok_or(format!("bad colour {s}")),
                };
                let need = |i: usize| args.get(i).and_then(|s| keys::parse_rgb(s)).ok_or("needs two colours".to_string());
                let ms = |i: usize, d: u32| args.get(i).and_then(|s| s.parse().ok()).unwrap_or(d);
                self.scene.base = match kind {
                    "off" => Base::Off,
                    "static" => Base::Static(c(0, config::STATIC)?),
                    "gradient" => Base::Gradient(need(0)?, need(1)?),
                    "borealis" => Base::Borealis,
                    "aurora" => Base::Aurora(c(0, config::AURORA_A)?, c(1, config::AURORA_B)?),
                    "breathe" => match args.first().and_then(|s| s.parse::<u32>().ok()) {
                        Some(p) => Base::Breathe(config::BREATHE, p),
                        None => Base::Breathe(c(0, config::BREATHE)?, ms(1, config::BREATHE_MS)),
                    },
                    "starlight" => Base::Starlight(c(0, config::STARLIGHT_BG)?, c(1, config::STARLIGHT_STAR)?),
                    "wave" => Base::Wave(need(0)?, need(1)?, ms(2, 4000)),
                    _ => return Err("base off|static|gradient|borealis|aurora|breathe|starlight|wave".into()),
                };
                self.scene.wake();
            }
            // stars on | off | COLOUR
            "stars" => match w.next() {
                Some("on") => self.scene.stars = true,
                Some("off") => self.scene.stars = false,
                Some(c) => {
                    self.scene.star_color = keys::parse_rgb(c).ok_or("bad colour")?;
                    self.scene.stars = true;
                }
                None => return Err("stars on|off|COLOUR".into()),
            },
            // press on | off | COLOUR [fade ms]
            "press" => match w.next() {
                Some("on") => self.scene.press = true,
                Some("off") => self.scene.press = false,
                Some(c) => {
                    self.scene.press_color = keys::parse_rgb(c).ok_or("bad colour")?;
                    if let Some(ms) = w.next() {
                        self.scene.press_fade_ms = ms.parse::<f32>().map_err(|_| "bad fade ms")?.max(1.0);
                    }
                }
                None => return Err("press on|off|COLOUR [fade ms]".into()),
            },
            // ripple on | off | CREST [WAKE]
            "ripple" => match w.next() {
                Some("on") => self.scene.ripple = true,
                Some("off") => self.scene.ripple = false,
                Some(c) => {
                    self.scene.crest = keys::parse_rgb(c).ok_or("bad colour")?;
                    if let Some(c2) = w.next() {
                        self.scene.wake = keys::parse_rgb(c2).ok_or("bad colour")?;
                    }
                }
                None => return Err("ripple on|off|CREST [WAKE]".into()),
            },
            "gamma" => self.scene.set_gamma(w.next().and_then(|s| s.parse().ok()).ok_or("gamma 1-3")?),
            "brightness" => self.scene.brightness = w.next().and_then(|s| s.parse().ok()).ok_or("brightness 0-100")?,
            "quit" => {
                self.writer.flush();
                unsafe { PostQuitMessage(0) };
                return Ok(());
            }
            other => return Err(format!("unknown command {other}")),
        }
        self.refresh();
        Ok(())
    }
}

unsafe extern "system" fn wndproc(h: HWND, msg: u32, wp: usize, lp: isize) -> isize {
    match msg {
        WM_INPUT => {
            APP.with(|a| a.borrow_mut().as_mut().map(|a| a.input(lp)));
            DefWindowProcW(h, msg, wp, lp) // required after WM_INPUT
        }
        WM_COPYDATA => {
            let cd = &*(lp as *const COPYDATASTRUCT);
            if cd.dwData != COPYDATA_MAGIC {
                return 0;
            }
            let bytes = std::slice::from_raw_parts(cd.lpData as *const u8, cd.cbData as usize);
            let line = String::from_utf8_lossy(bytes).into_owned();
            let ok = APP.with(|a| a.borrow_mut().as_mut().map(|a| a.command(&line).is_ok()));
            if ok == Some(true) { 1 } else { 2 }
        }
        WM_DEVICECHANGE if wp == DBT_DEVICEARRIVAL => {
            APP.with(|a| a.borrow().as_ref().map(|a| a.writer.resend()));
            1
        }
        WM_POWERBROADCAST if wp == PBT_POWERSETTINGCHANGE => {
            let s = &*(lp as *const POWERBROADCAST_SETTING);
            if s.PowerSetting == GUID_CONSOLE_DISPLAY_STATE && s.DataLength >= 1 {
                let on = s.Data[0] != 0;
                APP.with(|a| {
                    if let Some(a) = a.borrow_mut().as_mut() {
                        if a.scene.display_on != on {
                            a.scene.display_on = on;
                            a.refresh();
                        }
                    }
                });
            }
            1
        }
        WM_POWERBROADCAST if wp == PBT_APMRESUMEAUTOMATIC => {
            APP.with(|a| a.borrow().as_ref().map(|a| a.writer.resend()));
            1
        }
        WM_CLOSE => {
            PostQuitMessage(0);
            0
        }
        _ => DefWindowProcW(h, msg, wp, lp),
    }
}

#[link(name = "user32")]
extern "system" {
    fn RegisterSuspendResumeNotification(h: HANDLE, flags: u32) -> HANDLE;
    fn RegisterPowerSettingNotification(h: HANDLE, guid: *const GUID, flags: u32) -> HANDLE;
}

pub fn find() -> HWND {
    let class = wide(CLASS);
    unsafe { FindWindowExW(HWND_MESSAGE, 0, class.as_ptr(), std::ptr::null()) }
}

pub fn run() {
    // Like AutoHotkey's #SingleInstance Force: a new instance replaces the old.
    let old = find();
    if old != 0 {
        crate::send_to(old, "quit");
        for _ in 0..100 {
            if find() == 0 {
                break;
            }
            std::thread::sleep(std::time::Duration::from_millis(10));
        }
    }
    unsafe {
        let inst = GetModuleHandleW(std::ptr::null());
        let class = wide(CLASS);
        let wc = WNDCLASSEXW {
            cbSize: std::mem::size_of::<WNDCLASSEXW>() as u32,
            style: 0,
            lpfnWndProc: wndproc,
            cbClsExtra: 0,
            cbWndExtra: 0,
            hInstance: inst,
            hIcon: 0,
            hCursor: 0,
            hbrBackground: 0,
            lpszMenuName: std::ptr::null(),
            lpszClassName: class.as_ptr(),
            hIconSm: 0,
        };
        RegisterClassExW(&wc);
        let hwnd = CreateWindowExW(0, class.as_ptr(), class.as_ptr(), 0, 0, 0, 0, 0, HWND_MESSAGE, 0, inst, std::ptr::null());

        let rid = RAWINPUTDEVICE { usUsagePage: 1, usUsage: 6, dwFlags: RIDEV_INPUTSINK, hwndTarget: hwnd };
        RegisterRawInputDevices(&rid, 1, std::mem::size_of::<RAWINPUTDEVICE>() as u32);

        let mut g = GUID(0, 0, 0, [0; 8]);
        HidD_GetHidGuid(&mut g);
        let filter = DEV_BROADCAST_DEVICEINTERFACE_W {
            dbcc_size: std::mem::size_of::<DEV_BROADCAST_DEVICEINTERFACE_W>() as u32,
            dbcc_devicetype: 5,
            dbcc_reserved: 0,
            dbcc_classguid: g,
            dbcc_name: [0],
        };
        RegisterDeviceNotificationW(hwnd, (&filter as *const DEV_BROADCAST_DEVICEINTERFACE_W).cast(), 0);
        RegisterSuspendResumeNotification(hwnd, 0);

        let mut app = App {
            scene: Scene::new(),
            writer: Writer::start(),
            timer: Timer::new(),
            animating: false,
            meter: crate::audio::Meter::new(),
            audio_at: Instant::now(),
            ours: HashMap::new(),
            held: HashSet::new(),
        };
        app.refresh();
        let timer = app.timer.0;
        APP.with(|a| *a.borrow_mut() = Some(app));
        // After APP exists: Windows answers with the current screen state.
        RegisterPowerSettingNotification(hwnd, &GUID_CONSOLE_DISPLAY_STATE, 0);

        let mut msg = std::mem::zeroed::<MSG>();
        loop {
            let animating = APP.with(|a| a.borrow().as_ref().is_some_and(|a| a.animating));
            let (n, hs) = if animating { (1, &timer as *const HANDLE) } else { (0, std::ptr::null()) };
            let r = MsgWaitForMultipleObjectsEx(n, hs, INFINITE, QS_ALLINPUT, MWMO_INPUTAVAILABLE);
            if n == 1 && r == WAIT_OBJECT_0 {
                APP.with(|a| a.borrow_mut().as_mut().map(|a| a.refresh()));
            }
            while PeekMessageW(&mut msg, 0, 0, 0, PM_REMOVE) != 0 {
                if msg.message == WM_QUIT {
                    return;
                }
                DispatchMessageW(&msg);
            }
        }
    }
}
