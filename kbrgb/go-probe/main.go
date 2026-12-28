package main

// Protocol test tool. The real daemon will be written in Rust.
//
//	kbrgb fill RRGGBB      one frame, every key one colour
//	kbrgb key NAME RRGGBB  one frame, one key lit, the rest off
//	kbrgb bench N          N frames back to back, reports frame rate

import (
	"fmt"
	"os"
	"strconv"
	"time"
)

func parseColor(s string) rgb {
	v, err := strconv.ParseUint(s, 16, 32)
	if err != nil || len(s) != 6 {
		fmt.Println("colour must be RRGGBB")
		os.Exit(2)
	}
	return rgb{uint8(v >> 16), uint8(v >> 8), uint8(v)}
}

func main() {
	if len(os.Args) < 2 {
		fmt.Println("usage: kbrgb fill RRGGBB | key NAME RRGGBB | bench N")
		os.Exit(2)
	}
	d, err := openDevice()
	if err != nil {
		fmt.Println(err)
		os.Exit(1)
	}
	defer d.Close()
	var f [128]rgb
	switch os.Args[1] {
	case "fill":
		c := parseColor(os.Args[2])
		for _, li := range keyLight {
			f[li] = c
		}
		err = d.sendFrame(&f, true)
	case "key":
		li, ok := keyLight[os.Args[2]]
		if !ok {
			fmt.Println("unknown key", os.Args[2])
			os.Exit(2)
		}
		f[li] = parseColor(os.Args[3])
		err = d.sendFrame(&f, true)
	case "partial":
		partialMain(d)
	case "bench":
		n, _ := strconv.Atoi(os.Args[2])
		if len(os.Args) > 3 {
			us, _ := strconv.Atoi(os.Args[3])
			chunkGap = time.Duration(us) * time.Microsecond
		}
		if len(os.Args) > 4 {
			us, _ := strconv.Atoi(os.Args[4])
			pollGap = time.Duration(us) * time.Microsecond
		}
		fails := 0
		t0 := time.Now()
		for i := 0; i < n; i++ {
			// a dot walking along the number row, so a dropped frame is visible
			f = [128]rgb{}
			f[20+uint8(i%10)] = rgb{255, 255, 255}
			if e := d.sendFrame(&f, false); e != nil {
				fails++
			}
		}
		el := time.Since(t0)
		fmt.Printf("gap %v poll %v: %d frames, %d failed, %.2f ms/frame, %.0f fps\n", chunkGap, pollGap, n, fails, float64(el.Microseconds())/1000/float64(n), float64(n)/el.Seconds())
	}
	if err != nil {
		fmt.Println("error:", err)
		os.Exit(1)
	}
}
