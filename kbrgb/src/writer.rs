// The thread that talks to the keyboard, so a slow chip never holds up input
// or rendering. It keeps one pending frame: a newer frame replaces one not yet
// sent, so it never falls behind, and it only ever sends the latest state.
//
// The keyboard drops a live frame 1-3 s after the last one and goes back to
// its own effect, so when nothing new comes it resends the current frame every
// KEEPALIVE (tested steady at 1 s). That is the only regular work kbrgb does.

use crate::device::Device;
use crate::keys::Frame;
use std::sync::{Arc, Condvar, Mutex};
use std::time::Duration;

const KEEPALIVE: Duration = Duration::from_millis(1000);

#[derive(Default)]
struct State {
    pending: Option<Frame>,
    /// The frame the keyboard should be showing, resent after a replug.
    current: Option<Frame>,
    resend: bool,
    busy: bool,
}

#[derive(Clone)]
pub struct Writer(Arc<(Mutex<State>, Condvar)>);

impl Writer {
    pub fn start() -> Writer {
        let w = Writer(Arc::new((Mutex::new(State::default()), Condvar::new())));
        let w2 = w.clone();
        std::thread::spawn(move || w2.run());
        w
    }

    pub fn submit(&self, f: Frame) {
        let (m, cv) = &*self.0;
        let mut s = m.lock().unwrap();
        if s.current == Some(f) {
            return; // the keyboard already shows it (or is about to)
        }
        s.current = Some(f);
        s.pending = Some(f);
        cv.notify_all();
    }

    /// Sends the current frame again: the keyboard was replugged or woke up
    /// and went back to its own lighting.
    pub fn resend(&self) {
        let (m, cv) = &*self.0;
        m.lock().unwrap().resend = true;
        cv.notify_all();
    }

    /// Waits until everything submitted has been written.
    pub fn flush(&self) {
        let (m, cv) = &*self.0;
        let mut s = m.lock().unwrap();
        while s.pending.is_some() || s.busy {
            s = cv.wait(s).unwrap();
        }
    }

    fn run(&self) {
        let (m, cv) = &*self.0;
        let mut dev: Option<Device> = None;
        loop {
            let f = {
                let mut s = m.lock().unwrap();
                while s.pending.is_none() && !s.resend {
                    let (g, t) = cv.wait_timeout(s, KEEPALIVE).unwrap();
                    s = g;
                    if t.timed_out() {
                        s.resend = true;
                    }
                }
                s.resend = false;
                s.busy = true;
                match s.pending.take().or(s.current) {
                    Some(f) => f,
                    None => {
                        s.busy = false;
                        continue;
                    }
                }
            };
            if dev.is_none() {
                dev = Device::open();
            }
            let ok = dev.as_ref().is_some_and(|d| d.send(&f));
            if !ok {
                // Either one dropped frame or a stale handle after a replug:
                // reopen and try once more. If the keyboard is gone, the
                // device-arrival notice brings us back here.
                dev = Device::open();
                if !dev.as_ref().is_some_and(|d| d.send(&f)) {
                    dev = None;
                }
            }
            m.lock().unwrap().busy = false;
            cv.notify_all();
        }
    }
}
