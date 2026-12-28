// kbrgb: per-key lighting for the Attack Shark X66, beyond what its app offers.
//
//   kbrgb                 start (replaces a running instance)
//   kbrgb send CMD...     send a command to the running instance:
//                           overlay GROUP KEY=RRGGBB ...   keys over everything
//                           overlay GROUP                  remove a group
//                           clear                          remove all groups
//                           base off|static|gradient|borealis|aurora|breathe|starlight|wave [colours]
//                           ripple on|off|CREST [WAKE]
//                           stars on|off|COLOUR
//                           press on|off|COLOUR [fade ms]
//                           brightness 0-100
//                           gamma 1-3 (lower is brighter)
//                           quit
//   kbrgb quit            stop the running instance (no error if none)
//   kbrgb hold C SECS MS  resend one colour every MS ms, without the daemon
//   kbrgb fill RRGGBB     one solid frame, without the daemon (testing)
//   kbrgb bench N         N frames back to back, prints the frame rate
//
// When kbrgb isn't sending, the keyboard shows the effect saved in the vendor
// app within 3 s. So whatever is set there is the fallback for games (kbrgb
// quits for them), crashes and sign-out: a User Lighting scheme with the game
// keys lit makes a game layout that needs nothing running.
//
// A Windows program (no console window when AutoHotkey or the bar starts it).
#![windows_subsystem = "windows"]

mod audio;
mod config;
mod daemon;
mod device;
mod keys;
mod scene;
mod win;
mod writer;

use std::io::Write;
use win::*;

pub fn send_to(h: HWND, line: &str) -> bool {
    let cd = COPYDATASTRUCT { dwData: daemon::COPYDATA_MAGIC, cbData: line.len() as u32, lpData: line.as_ptr().cast() };
    let mut res = 0usize;
    // SMTO_ABORTIFHUNG: never wait on a hung instance; 2 s covers a final flush.
    let ok = unsafe { SendMessageTimeoutW(h, WM_COPYDATA, 0, &cd as *const _ as isize, 0x2, 2000, &mut res) };
    ok != 0 && res == 1
}

fn direct(f: &keys::Frame) -> bool {
    device::Device::open().is_some_and(|d| d.send(f))
}

fn main() {
    // Show output when started from a terminal.
    unsafe { AttachConsole(u32::MAX) };
    let args: Vec<String> = std::env::args().skip(1).collect();
    let code = match args.first().map(String::as_str) {
        None | Some("run") => {
            daemon::run();
            0
        }
        Some("send") => {
            let h = daemon::find();
            if h == 0 {
                eprintln!("kbrgb isn't running");
                1
            } else if send_to(h, &args[1..].join(" ")) {
                0
            } else {
                eprintln!("command failed: {}", args[1..].join(" "));
                1
            }
        }
        // Stop the running instance, if any (games; deploy). The keyboard
        // goes back to its own effect within 3 s.
        Some("quit") => {
            let h = daemon::find();
            if h != 0 {
                send_to(h, "quit");
            }
            0
        }
        // preview T [AUDIO]: the background at T seconds, one key per line
        // (name RRGGBB, before gamma), for checking a look without the keyboard.
        Some("preview") => {
            let t: f32 = args.get(1).and_then(|s| s.parse().ok()).unwrap_or(0.0);
            let a: f32 = args.get(2).and_then(|s| s.parse().ok()).unwrap_or(0.0);
            let mut out = std::io::stdout().lock();
            for (name, c) in scene::Scene::new().preview(t, a) {
                let _ = writeln!(out, "{name} {:02x}{:02x}{:02x}", c.0, c.1, c.2);
            }
            0
        }
        Some("fill") => match args.get(1).and_then(|c| keys::parse_rgb(c)) {
            Some(c) => {
                let f = [c; 128];
                if direct(&f) { 0 } else { eprintln!("keyboard didn't take the frame"); 1 }
            }
            None => {
                eprintln!("usage: kbrgb fill RRGGBB");
                2
            }
        },
        // hold RRGGBB SECONDS INTERVAL_MS: resend one colour (keep-alive testing)
        Some("hold") => {
            let c = args.get(1).and_then(|c| keys::parse_rgb(c)).unwrap_or(keys::Rgb(255, 255, 255));
            let secs: f64 = args.get(2).and_then(|s| s.parse().ok()).unwrap_or(10.0);
            let every: u64 = args.get(3).and_then(|s| s.parse().ok()).unwrap_or(1000);
            match device::Device::open() {
                Some(d) => {
                    let t0 = std::time::Instant::now();
                    let (mut sent, mut fails) = (0, 0);
                    while t0.elapsed().as_secs_f64() < secs {
                        if !d.send(&[c; 128]) {
                            fails += 1;
                        }
                        sent += 1;
                        std::thread::sleep(std::time::Duration::from_millis(every));
                    }
                    println!("{sent} frames, {fails} failed");
                    0
                }
                None => 1,
            }
        }
        Some("bench") => {
            let n: u32 = args.get(1).and_then(|s| s.parse().ok()).unwrap_or(100);
            match device::Device::open() {
                Some(d) => {
                    let t0 = std::time::Instant::now();
                    let mut fails = 0;
                    for i in 0..n {
                        let mut f = [keys::Rgb(0, 0, 0); 128];
                        f[20 + (i % 10) as usize] = keys::Rgb(255, 255, 255);
                        if !d.send(&f) {
                            fails += 1;
                        }
                    }
                    let el = t0.elapsed();
                    println!("{n} frames, {fails} failed, {:.2} ms/frame", el.as_secs_f64() * 1000.0 / n as f64);
                    0
                }
                None => {
                    eprintln!("keyboard not found");
                    1
                }
            }
        }
        Some(other) => {
            eprintln!("unknown command {other}; see the top of src/main.rs");
            2
        }
    };
    let _ = std::io::stdout().flush();
    std::process::exit(code);
}
