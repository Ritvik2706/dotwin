// The X66's 66 keys: LED index and centre (from the vendor app's
// layouts/rgb-keyboard.xml; keys are 47 units apart) and the Raw Input
// scan code (set 1; 0x100 marks an E0 prefix). Fn has no scan code.

#[derive(Clone, Copy, PartialEq, Eq, Default, Debug)]
pub struct Rgb(pub u8, pub u8, pub u8);

/// Indexed by LED index.
pub type Frame = [Rgb; 128];

pub struct Key {
    pub name: &'static str,
    pub light: u8,
    pub sc: u16,
    pub x: f32,
    pub y: f32,
    /// Width; every key is 35 high.
    pub w: f32,
}

pub const KEY_H: f32 = 35.0;

const fn k(name: &'static str, light: u8, sc: u16, x: f32, y: f32, w: f32) -> Key {
    Key { name, light, sc, x, y, w }
}

pub const KEYS: [Key; 66] = [
    k("Esc", 1, 0x01, 43.5, 57.5, 35.0),
    k("1", 20, 0x02, 90.5, 57.5, 35.0),
    k("2", 21, 0x03, 137.5, 57.5, 35.0),
    k("3", 22, 0x04, 184.5, 57.5, 35.0),
    k("4", 23, 0x05, 231.5, 57.5, 35.0),
    k("5", 24, 0x06, 278.5, 57.5, 35.0),
    k("6", 25, 0x07, 325.5, 57.5, 35.0),
    k("7", 26, 0x08, 372.5, 57.5, 35.0),
    k("8", 27, 0x09, 420.5, 57.5, 35.0),
    k("9", 28, 0x0A, 467.5, 57.5, 35.0),
    k("0", 29, 0x0B, 514.5, 57.5, 35.0),
    k("Minus", 30, 0x0C, 561.5, 57.5, 35.0),
    k("Equal", 31, 0x0D, 608.5, 57.5, 35.0),
    k("Backspace", 103, 0x0E, 679.5, 57.5, 83.0),
    k("Tab", 37, 0x0F, 56.0, 105.5, 60.0),
    k("Q", 38, 0x10, 114.5, 105.5, 35.0),
    k("W", 39, 0x11, 161.5, 105.5, 35.0),
    k("E", 40, 0x12, 208.5, 105.5, 35.0),
    k("R", 41, 0x13, 255.5, 105.5, 35.0),
    k("T", 42, 0x14, 302.5, 105.5, 35.0),
    k("Y", 43, 0x15, 349.5, 105.5, 35.0),
    k("U", 44, 0x16, 396.5, 105.5, 35.0),
    k("I", 45, 0x17, 443.5, 105.5, 35.0),
    k("O", 46, 0x18, 490.5, 105.5, 35.0),
    k("P", 47, 0x19, 537.5, 105.5, 35.0),
    k("LBracket", 48, 0x1A, 584.5, 105.5, 35.0),
    k("RBracket", 49, 0x1B, 631.5, 105.5, 35.0),
    k("Backslash", 67, 0x2B, 691.0, 105.5, 60.0),
    k("Del", 119, 0x153, 750.5, 105.5, 35.0),
    k("CapsLock", 55, 0x3A, 62.0, 152.5, 72.0),
    k("A", 56, 0x1E, 127.5, 152.5, 35.0),
    k("S", 57, 0x1F, 174.5, 152.5, 35.0),
    k("D", 58, 0x20, 221.5, 152.5, 35.0),
    k("F", 59, 0x21, 267.5, 152.5, 35.0),
    k("G", 60, 0x22, 314.5, 152.5, 35.0),
    k("H", 61, 0x23, 361.5, 152.5, 35.0),
    k("J", 62, 0x24, 408.5, 152.5, 35.0),
    k("K", 63, 0x25, 455.5, 152.5, 35.0),
    k("L", 64, 0x26, 502.5, 152.5, 35.0),
    k("Semicolon", 65, 0x27, 549.5, 152.5, 35.0),
    k("Quote", 66, 0x28, 596.5, 152.5, 35.0),
    k("Enter", 85, 0x1C, 673.0, 152.5, 96.0),
    k("PgUp", 118, 0x149, 750.5, 152.5, 35.0),
    k("LShift", 73, 0x2A, 73.0, 198.5, 94.0),
    k("Z", 74, 0x2C, 149.5, 198.5, 35.0),
    k("X", 75, 0x2D, 196.5, 198.5, 35.0),
    k("C", 76, 0x2E, 243.5, 198.5, 35.0),
    k("V", 77, 0x2F, 290.5, 198.5, 35.0),
    k("B", 78, 0x30, 337.5, 198.5, 35.0),
    k("N", 79, 0x31, 384.5, 198.5, 35.0),
    k("M", 80, 0x32, 431.5, 198.5, 35.0),
    k("Comma", 81, 0x33, 479.5, 198.5, 35.0),
    k("Period", 82, 0x34, 526.5, 198.5, 35.0),
    k("Slash", 83, 0x35, 573.5, 198.5, 35.0),
    k("RShift", 84, 0x36, 637.0, 198.5, 68.0),
    k("Up", 101, 0x148, 703.5, 198.5, 35.0),
    k("PgDn", 121, 0x151, 750.5, 198.5, 35.0),
    k("LCtrl", 91, 0x1D, 48.5, 245.5, 45.0),
    k("LWin", 92, 0x15B, 107.5, 245.5, 45.0),
    k("LAlt", 93, 0x38, 166.5, 245.5, 45.0),
    k("Space", 94, 0x39, 344.5, 245.5, 283.0),
    k("RAlt", 95, 0x138, 519.5, 245.5, 45.0),
    k("Fn", 96, 0, 578.5, 245.5, 45.0),
    k("Left", 99, 0x14B, 655.5, 245.5, 35.0),
    k("Down", 100, 0x150, 703.5, 245.5, 35.0),
    k("Right", 102, 0x14D, 750.5, 245.5, 35.0),
];

pub fn by_name(n: &str) -> Option<&'static Key> {
    KEYS.iter().find(|k| k.name.eq_ignore_ascii_case(n))
}

pub fn by_scancode(sc: u16) -> Option<&'static Key> {
    KEYS.iter().find(|k| k.sc == sc && sc != 0)
}

pub fn parse_rgb(s: &str) -> Option<Rgb> {
    let s = s.trim_start_matches('#');
    if s.len() != 6 {
        return None;
    }
    let v = u32::from_str_radix(s, 16).ok()?;
    Some(Rgb((v >> 16) as u8, (v >> 8) as u8, v as u8))
}
