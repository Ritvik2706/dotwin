package main

import (
	"fmt"
	"time"
)

// sendPartial sends a frame with fewer than 8 chunks.
func (d *device) sendPartial(entries [][4]byte) error {
	chunks := (len(entries)*4 + 63) / 64
	hdr := make([]byte, 64)
	hdr[0], hdr[1], hdr[8] = 0x04, 0x20, byte(chunks)
	if err := d.cmd(hdr, true); err != nil {
		return err
	}
	data := make([]byte, chunks*64)
	for i, e := range entries {
		copy(data[i*4:], e[:])
	}
	for i := 0; i < chunks; i++ {
		d.set(data[i*64 : i*64+64])
		wait(time.Millisecond)
	}
	end := make([]byte, 64)
	end[0], end[1] = 0x04, 0x02
	return d.cmd(end, true)
}

func partialMain(d *device) {
	var e [][4]byte
	for _, k := range []string{"W", "A", "S", "D"} {
		e = append(e, [4]byte{keyLight[k], 0, 0, 255})
	}
	t0 := time.Now()
	err := d.sendPartial(e)
	fmt.Println("partial:", err, time.Since(t0))
}
