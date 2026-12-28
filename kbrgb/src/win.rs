// The few Win32 calls kbrgb needs, declared by hand (no crates).
#![allow(non_snake_case, non_camel_case_types, clippy::upper_case_acronyms, dead_code)]

use std::ffi::c_void;

pub type HANDLE = isize;
pub type HWND = isize;
pub type BOOL = i32;

#[repr(C)]
#[derive(Clone, Copy, PartialEq)]
pub struct GUID(pub u32, pub u16, pub u16, pub [u8; 8]);

#[repr(C)]
pub struct WNDCLASSEXW {
    pub cbSize: u32,
    pub style: u32,
    pub lpfnWndProc: unsafe extern "system" fn(HWND, u32, usize, isize) -> isize,
    pub cbClsExtra: i32,
    pub cbWndExtra: i32,
    pub hInstance: HANDLE,
    pub hIcon: HANDLE,
    pub hCursor: HANDLE,
    pub hbrBackground: HANDLE,
    pub lpszMenuName: *const u16,
    pub lpszClassName: *const u16,
    pub hIconSm: HANDLE,
}

#[repr(C)]
pub struct MSG {
    pub hwnd: HWND,
    pub message: u32,
    pub wParam: usize,
    pub lParam: isize,
    pub time: u32,
    pub pt: [i32; 2],
    pub lPrivate: u32,
}

#[repr(C)]
pub struct RAWINPUTDEVICE {
    pub usUsagePage: u16,
    pub usUsage: u16,
    pub dwFlags: u32,
    pub hwndTarget: HWND,
}

#[repr(C)]
pub struct RAWINPUTHEADER {
    pub dwType: u32,
    pub dwSize: u32,
    pub hDevice: HANDLE,
    pub wParam: usize,
}

#[repr(C)]
pub struct RAWKEYBOARD {
    pub MakeCode: u16,
    pub Flags: u16,
    pub Reserved: u16,
    pub VKey: u16,
    pub Message: u32,
    pub ExtraInformation: u32,
}

#[repr(C)]
pub struct RAWINPUT_KB {
    pub header: RAWINPUTHEADER,
    pub keyboard: RAWKEYBOARD,
}

#[repr(C)]
pub struct COPYDATASTRUCT {
    pub dwData: usize,
    pub cbData: u32,
    pub lpData: *const c_void,
}

#[repr(C)]
pub struct DEV_BROADCAST_DEVICEINTERFACE_W {
    pub dbcc_size: u32,
    pub dbcc_devicetype: u32,
    pub dbcc_reserved: u32,
    pub dbcc_classguid: GUID,
    pub dbcc_name: [u16; 1],
}

pub const HWND_MESSAGE: HWND = -3;
pub const WM_CLOSE: u32 = 0x0010;
pub const WM_COPYDATA: u32 = 0x004A;
pub const WM_INPUT: u32 = 0x00FF;
pub const WM_DEVICECHANGE: u32 = 0x0219;
pub const WM_POWERBROADCAST: u32 = 0x0218;
pub const WM_QUIT: u32 = 0x0012;
pub const DBT_DEVICEARRIVAL: usize = 0x8000;
pub const PBT_APMRESUMEAUTOMATIC: usize = 0x12;
pub const PBT_POWERSETTINGCHANGE: usize = 0x8013;
/// GUID_CONSOLE_DISPLAY_STATE: data is 0 off, 1 on, 2 dimmed.
pub const GUID_CONSOLE_DISPLAY_STATE: GUID = GUID(0x6FE6_9556, 0x704A, 0x47A0, [0x8F, 0x24, 0xC2, 0x8D, 0x93, 0x6F, 0xDA, 0x47]);
#[repr(C)]
pub struct POWERBROADCAST_SETTING {
    pub PowerSetting: GUID,
    pub DataLength: u32,
    pub Data: [u8; 1],
}
pub const RIDEV_INPUTSINK: u32 = 0x100;
pub const RIDEV_DEVNOTIFY: u32 = 0x2000;
pub const RID_INPUT: u32 = 0x1000_0003;
pub const RIDI_DEVICENAME: u32 = 0x2000_0007;
pub const RIM_TYPEKEYBOARD: u32 = 1;
pub const RI_KEY_BREAK: u16 = 1;
pub const RI_KEY_E0: u16 = 2;
pub const PM_REMOVE: u32 = 1;
pub const QS_ALLINPUT: u32 = 0x04FF;
pub const MWMO_INPUTAVAILABLE: u32 = 0x4;
pub const INFINITE: u32 = 0xFFFF_FFFF;
pub const WAIT_OBJECT_0: u32 = 0;
pub const CREATE_WAITABLE_TIMER_HIGH_RESOLUTION: u32 = 0x2;
pub const TIMER_ALL_ACCESS: u32 = 0x1F_0003;
pub const INVALID_HANDLE_VALUE: HANDLE = -1;

#[link(name = "user32")]
extern "system" {
    pub fn RegisterClassExW(c: *const WNDCLASSEXW) -> u16;
    pub fn CreateWindowExW(ex: u32, class: *const u16, name: *const u16, style: u32, x: i32, y: i32, w: i32, h: i32, parent: HWND, menu: HANDLE, inst: HANDLE, param: *const c_void) -> HWND;
    pub fn DefWindowProcW(h: HWND, m: u32, w: usize, l: isize) -> isize;
    pub fn PeekMessageW(msg: *mut MSG, h: HWND, min: u32, max: u32, remove: u32) -> BOOL;
    pub fn DispatchMessageW(msg: *const MSG) -> isize;
    pub fn PostQuitMessage(code: i32);
    pub fn MsgWaitForMultipleObjectsEx(n: u32, handles: *const HANDLE, ms: u32, wake: u32, flags: u32) -> u32;
    pub fn RegisterRawInputDevices(d: *const RAWINPUTDEVICE, n: u32, size: u32) -> BOOL;
    pub fn GetRawInputData(h: isize, cmd: u32, data: *mut c_void, size: *mut u32, hdr: u32) -> u32;
    pub fn GetRawInputDeviceInfoW(h: HANDLE, cmd: u32, data: *mut c_void, size: *mut u32) -> u32;
    pub fn FindWindowExW(parent: HWND, after: HWND, class: *const u16, name: *const u16) -> HWND;
    pub fn SendMessageTimeoutW(h: HWND, m: u32, w: usize, l: isize, flags: u32, ms: u32, res: *mut usize) -> isize;
    pub fn RegisterDeviceNotificationW(h: HANDLE, filter: *const c_void, flags: u32) -> HANDLE;
}

#[link(name = "kernel32")]
extern "system" {
    pub fn GetModuleHandleW(name: *const u16) -> HANDLE;
    pub fn CreateFileW(name: *const u16, access: u32, share: u32, sa: *const c_void, disp: u32, flags: u32, tmpl: HANDLE) -> HANDLE;
    pub fn CloseHandle(h: HANDLE) -> BOOL;
    pub fn CreateWaitableTimerExW(sa: *const c_void, name: *const u16, flags: u32, access: u32) -> HANDLE;
    pub fn SetWaitableTimer(h: HANDLE, due: *const i64, period: i32, f: *const c_void, a: *const c_void, resume: BOOL) -> BOOL;
    pub fn CancelWaitableTimer(h: HANDLE) -> BOOL;
    pub fn WaitForSingleObject(h: HANDLE, ms: u32) -> u32;
    pub fn AttachConsole(pid: u32) -> BOOL;
}

#[link(name = "hid")]
extern "system" {
    pub fn HidD_GetHidGuid(g: *mut GUID);
    pub fn HidD_SetFeature(h: HANDLE, buf: *const u8, len: u32) -> u8;
    pub fn HidD_GetFeature(h: HANDLE, buf: *mut u8, len: u32) -> u8;
}

#[link(name = "cfgmgr32")]
extern "system" {
    pub fn CM_Get_Device_Interface_List_SizeW(len: *mut u32, g: *const GUID, dev: *const u16, flags: u32) -> u32;
    pub fn CM_Get_Device_Interface_ListW(g: *const GUID, dev: *const u16, buf: *mut u16, len: u32, flags: u32) -> u32;
}

pub fn wide(s: &str) -> Vec<u16> {
    s.encode_utf16().chain(Some(0)).collect()
}

/// A high-resolution waitable timer: sub-millisecond waits without spinning
/// and without raising the system timer resolution.
pub struct Timer(pub HANDLE);

impl Timer {
    pub fn new() -> Timer {
        unsafe { Timer(CreateWaitableTimerExW(std::ptr::null(), std::ptr::null(), CREATE_WAITABLE_TIMER_HIGH_RESOLUTION, TIMER_ALL_ACCESS)) }
    }
    /// Arms the timer: first fire after `due_us`, then every `period_ms` (0 = once).
    pub fn arm(&self, due_us: u64, period_ms: i32) {
        let due = -((due_us * 10) as i64);
        unsafe { SetWaitableTimer(self.0, &due, period_ms, std::ptr::null(), std::ptr::null(), 0) };
    }
    pub fn cancel(&self) {
        unsafe { CancelWaitableTimer(self.0) };
    }
    pub fn sleep_us(&self, us: u64) {
        self.arm(us, 0);
        unsafe { WaitForSingleObject(self.0, INFINITE) };
    }
}
