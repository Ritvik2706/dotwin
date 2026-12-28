// How loud the PC is playing, for the background's audio glow (like Razer's
// audio meter layer). Reads Windows' own peak meter on the default output
// device (IAudioMeterInformation): no capture, no audio data, just the peak
// level the volume mixer shows. Read once per frame, only while a background
// that uses it is moving. Any failure reads as silence.

use crate::win::GUID;
use std::ffi::c_void;

type HRESULT = i32;
type Vtbl = *const *const c_void;

const CLSID_MM_DEVICE_ENUMERATOR: GUID = GUID(0xBCDE_0395, 0xE52F, 0x467C, [0x8E, 0x3D, 0xC4, 0x57, 0x92, 0x91, 0x69, 0x2E]);
const IID_IMM_DEVICE_ENUMERATOR: GUID = GUID(0xA956_64D2, 0x9614, 0x4F35, [0xA7, 0x46, 0xDE, 0x8D, 0xB6, 0x36, 0x17, 0xE6]);
const IID_IAUDIO_METER_INFORMATION: GUID = GUID(0xC022_16F6, 0x8C67, 0x4B5B, [0x9D, 0x00, 0xD0, 0x08, 0xE7, 0x3E, 0x00, 0x64]);
const CLSCTX_ALL: u32 = 0x17;

#[link(name = "ole32")]
extern "system" {
    fn CoInitializeEx(r: *mut c_void, flags: u32) -> HRESULT;
    fn CoCreateInstance(clsid: *const GUID, outer: *mut c_void, ctx: u32, iid: *const GUID, out: *mut *mut c_void) -> HRESULT;
}

/// The `n`th method of a COM object's vtable.
unsafe fn method(obj: *mut c_void, n: usize) -> *const c_void {
    *(*(obj as *const Vtbl)).add(n)
}

unsafe fn release(obj: *mut c_void) {
    if !obj.is_null() {
        let f: extern "system" fn(*mut c_void) -> u32 = std::mem::transmute(method(obj, 2));
        f(obj);
    }
}

pub struct Meter {
    meter: *mut c_void,
    /// Frames until the next look for the default device (it can change).
    recheck: u32,
    level: f32,
}

impl Meter {
    pub fn new() -> Meter {
        unsafe { CoInitializeEx(std::ptr::null_mut(), 0x2) }; // apartment-threaded
        Meter { meter: std::ptr::null_mut(), recheck: 0, level: 0.0 }
    }

    /// The default output device's meter, or null.
    unsafe fn open() -> *mut c_void {
        let mut en = std::ptr::null_mut();
        if CoCreateInstance(&CLSID_MM_DEVICE_ENUMERATOR, std::ptr::null_mut(), CLSCTX_ALL, &IID_IMM_DEVICE_ENUMERATOR, &mut en) < 0 {
            return std::ptr::null_mut();
        }
        // IMMDeviceEnumerator::GetDefaultAudioEndpoint(eRender, eMultimedia, &dev)
        let get: extern "system" fn(*mut c_void, u32, u32, *mut *mut c_void) -> HRESULT = std::mem::transmute(method(en, 4));
        let mut dev = std::ptr::null_mut();
        let ok = get(en, 0, 1, &mut dev) >= 0;
        release(en);
        if !ok {
            return std::ptr::null_mut();
        }
        // IMMDevice::Activate(iid, ctx, params, &meter)
        let act: extern "system" fn(*mut c_void, *const GUID, u32, *mut c_void, *mut *mut c_void) -> HRESULT = std::mem::transmute(method(dev, 3));
        let mut meter = std::ptr::null_mut();
        let ok = act(dev, &IID_IAUDIO_METER_INFORMATION, CLSCTX_ALL, std::ptr::null_mut(), &mut meter) >= 0;
        release(dev);
        if ok { meter } else { std::ptr::null_mut() }
    }

    /// Loudness 0-1 (-45 dB to 0 dB), rising fast and falling smoothly. Call
    /// once per frame, `dt` seconds apart.
    pub fn level(&mut self, dt: f32) -> f32 {
        unsafe {
            // Every ~3 s, follow the default device (headphones plugged in...).
            if self.recheck == 0 {
                release(self.meter);
                self.meter = Self::open();
                self.recheck = 90;
            }
            self.recheck -= 1;
            let mut peak = 0.0f32;
            if !self.meter.is_null() {
                // IAudioMeterInformation::GetPeakValue(&peak)
                let get: extern "system" fn(*mut c_void, *mut f32) -> HRESULT = std::mem::transmute(method(self.meter, 3));
                if get(self.meter, &mut peak) < 0 {
                    self.recheck = 0;
                    peak = 0.0;
                }
            }
            let db = 20.0 * peak.max(1e-6).log10();
            let target = ((db + 45.0) / 45.0).clamp(0.0, 1.0);
            let tau = if target > self.level { 0.04 } else { 0.35 };
            self.level += (target - self.level) * (1.0 - (-dt / tau).exp());
            self.level
        }
    }

    /// Lets go of the device while nothing reads it.
    pub fn close(&mut self) {
        if self.meter.is_null() && self.level == 0.0 {
            return;
        }
        unsafe { release(self.meter) };
        self.meter = std::ptr::null_mut();
        self.recheck = 0;
        self.level = 0.0;
    }
}
