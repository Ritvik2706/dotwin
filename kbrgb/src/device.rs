// The X66's lighting interface and its live per-key frame.
//
// Taken from the vendor app (DeviceDriver.exe, functions 0x427fe0/0x4329d0 and
// its fast sender 0x44f0a0). Feature reports of 65 bytes (report ID 0 + 64) go
// to interface MI_02 (usage page 0xFF13). Keypresses come in on MI_00/MI_01,
// so lighting traffic never shares the typing interface.
//
//   04 20 00 00 00 00 00 00 08 ..   header: 8 data chunks follow      (acked)
//   8 x 64 bytes                    128 slots of [light index, R, G, B]
//   04 02 ..                        end; acked only if every chunk arrived
//
// A command is acked when byte 3 of the feature report read back is 1, but an
// ack doesn't mean the frame is shown. The keyboard drops a live frame 1-3 s
// after the last one and goes back to its own effect (empty frames don't
// count), so the writer resends it every second.
// Every settings write in the app is wrapped in 04 18 ... 04 F0 (begin, commit
// to flash); this frame is not, so it's the live RAM-only path. Nothing here
// ever sends a settings command.
//
// Measured: with 1 ms gaps (a high-resolution timer, no spinning) a frame takes
// about 15 ms and shows steadily; at 0.5 ms one in 40 fails, below that most do.
// A failed frame needs no reset: the next one works.

use crate::win::*;
use crate::keys::Frame;

const REPORT: usize = 65;
const CHUNKS: usize = 8;
const CHUNK_GAP_US: u64 = 1000;
const ACK_POLL_US: u64 = 300;
const ACK_TRIES: u32 = 30;

pub struct Device {
    h: HANDLE,
    timer: Timer,
}

fn find_path() -> Option<Vec<u16>> {
    unsafe {
        let mut g = GUID(0, 0, 0, [0; 8]);
        HidD_GetHidGuid(&mut g);
        let mut n = 0u32;
        if CM_Get_Device_Interface_List_SizeW(&mut n, &g, std::ptr::null(), 0) != 0 || n == 0 {
            return None;
        }
        let mut buf = vec![0u16; n as usize];
        if CM_Get_Device_Interface_ListW(&g, std::ptr::null(), buf.as_mut_ptr(), n, 0) != 0 {
            return None;
        }
        buf.split(|&c| c == 0)
            .find(|p| String::from_utf16_lossy(p).to_lowercase().contains("vid_0c45&pid_8006&mi_02"))
            .map(|p| p.iter().copied().chain(Some(0)).collect())
    }
}

impl Device {
    pub fn open() -> Option<Device> {
        let path = find_path()?;
        // Access 0 suffices for feature reports and never conflicts with
        // Windows or the vendor app holding the device.
        let h = unsafe { CreateFileW(path.as_ptr(), 0, 3, std::ptr::null(), 3, 0, 0) };
        if h == INVALID_HANDLE_VALUE {
            return None;
        }
        let timer = Timer::new();
        if timer.0 == 0 {
            dbg("high-resolution timer unavailable");
        }
        Some(Device { h, timer })
    }

    fn set(&self, data: &[u8]) -> bool {
        let mut r = [0u8; REPORT];
        r[1..1 + data.len()].copy_from_slice(data);
        unsafe { HidD_SetFeature(self.h, r.as_ptr(), REPORT as u32) != 0 }
    }

    fn cmd(&self, c: u8, chunks: u8) -> bool {
        let mut p = [0u8; 64];
        p[0] = 0x04;
        p[1] = c;
        p[8] = chunks;
        if !self.set(&p) {
            dbg("command write failed");
            return false;
        }
        for _ in 0..ACK_TRIES {
            self.timer.sleep_us(ACK_POLL_US);
            let mut r = [0u8; REPORT];
            if unsafe { HidD_GetFeature(self.h, r.as_mut_ptr(), REPORT as u32) } == 0 {
                return false;
            }
            if std::env::var_os("KBRGB_DEBUG").is_some() {
                eprintln!("  {:02x} reply {:02x?}", c, &r[1..9]);
            }
            if r[4] == 1 {
                return true;
            }
        }
        false
    }

    /// Sends one frame; false if the keyboard didn't take it.
    pub fn send(&self, f: &Frame) -> bool {
        let mut data = [0u8; CHUNKS * 64];
        for (i, k) in crate::keys::KEYS.iter().enumerate() {
            let c = f[k.light as usize];
            data[i * 4..i * 4 + 4].copy_from_slice(&[k.light, c.0, c.1, c.2]);
        }
        if !self.cmd(0x20, CHUNKS as u8) {
            dbg("header not acked");
            return false;
        }
        for chunk in data.chunks(64) {
            if !self.set(chunk) {
                dbg("chunk write failed");
                return false;
            }
            self.timer.sleep_us(CHUNK_GAP_US);
        }
        let ok = self.cmd(0x02, 0);
        if !ok {
            dbg("end not acked");
        }
        ok
    }
}

impl Drop for Device {
    fn drop(&mut self) {
        unsafe {
            CloseHandle(self.h);
            CloseHandle(self.timer.0);
        }
    }
}

fn dbg(m: &str) {
    if std::env::var_os("KBRGB_DEBUG").is_some() {
        eprintln!("kbrgb: {m}");
    }
}
