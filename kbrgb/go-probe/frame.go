package main

// The live per-key frame, as DeviceDriver.exe sends it (functions 0x427fe0 and
// 0x4329d0, both through its fast sender 0x44f0a0):
//
//	04 20 00 00 00 00 00 00 08 ...   header: 8 chunks follow
//	8 x 64 bytes                     128 slots of [light index, R, G, B]
//	04 02 ...                        end
//
// Unlike every settings write, it has no 04 18 begin and no 04 F0 commit,
// which is what makes it the RAM-only path.

import (
	"fmt"
	"time"
)

// chunkGap is the pause between data chunks; the app uses 2 ms.
var chunkGap = 2 * time.Millisecond

// pollGap is the pause between reads of a command's reply.
var pollGap = time.Millisecond

// wait spins for short pauses: Windows' Sleep can't go below about 1 ms.
func wait(d time.Duration) {
	if d >= 2*time.Millisecond {
		time.Sleep(d)
		return
	}
	for t := time.Now(); time.Since(t) < d; {
	}
}

type rgb struct{ R, G, B uint8 }

// Light index of each key, from the app's layouts/rgb-keyboard.xml.
var keyLight = map[string]uint8{
	"Esc": 1, "1": 20, "2": 21, "3": 22, "4": 23, "5": 24, "6": 25, "7": 26, "8": 27, "9": 28, "0": 29, "-": 30, "=": 31, "Backspace": 103,
	"Tab": 37, "Q": 38, "W": 39, "E": 40, "R": 41, "T": 42, "Y": 43, "U": 44, "I": 45, "O": 46, "P": 47, "[": 48, "]": 49, "\\": 67, "Del": 119,
	"CapsLock": 55, "A": 56, "S": 57, "D": 58, "F": 59, "G": 60, "H": 61, "J": 62, "K": 63, "L": 64, ";": 65, "'": 66, "Enter": 85, "PgUp": 118,
	"LShift": 73, "Z": 74, "X": 75, "C": 76, "V": 77, "B": 78, "N": 79, "M": 80, ",": 81, ".": 82, "/": 83, "RShift": 84, "Up": 101, "PgDn": 121,
	"LCtrl": 91, "LWin": 92, "LAlt": 93, "Space": 94, "RAlt": 95, "Fn": 96, "Left": 99, "Down": 100, "Right": 102,
}

// sendFrame writes one frame. colors is indexed by light index.
func (d *device) sendFrame(colors *[128]rgb, verbose bool) error {
	t0 := time.Now()
	hdr := make([]byte, 64)
	hdr[0], hdr[1], hdr[8] = 0x04, 0x20, 0x08
	if err := d.cmd(hdr, verbose); err != nil {
		return fmt.Errorf("header: %w", err)
	}
	var data [512]byte
	n := 0
	for _, li := range keyLight {
		c := colors[li]
		data[n], data[n+1], data[n+2], data[n+3] = li, c.R, c.G, c.B
		n += 4
	}
	for i := 0; i < 8; i++ {
		if err := d.set(data[i*64 : i*64+64]); err != nil {
			return fmt.Errorf("chunk %d: %w", i, err)
		}
		wait(chunkGap)
	}
	end := make([]byte, 64)
	end[0], end[1] = 0x04, 0x02
	// The end command is only acked once every chunk arrived.
	if err := d.cmd(end, verbose); err != nil {
		return fmt.Errorf("end: %w", err)
	}
	if verbose {
		fmt.Printf("frame sent in %v\n", time.Since(t0))
	}
	return nil
}

// cmd sends a command packet and reads the keyboard's reply.
func (d *device) cmd(p []byte, verbose bool) error {
	if err := d.set(p); err != nil {
		return err
	}
	// The app sleeps 5 ms, then wants byte 3 of the reply to be 1 (0xFF: retry).
	t0 := time.Now()
	for i := 0; i < 40; i++ {
		wait(pollGap)
		r, err := d.get()
		if err != nil {
			return err
		}
		if verbose {
			fmt.Printf("  %02x %02x +%v -> % x\n", p[0], p[1], time.Since(t0).Round(100*time.Microsecond), r[:8])
		}
		if r[3] == 1 {
			return nil
		}
	}
	return fmt.Errorf("no ack for %02x %02x", p[0], p[1])
}
