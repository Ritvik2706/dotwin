package main

// Raw HID access to the X66's vendor interface (MI_02, usage page 0xFF13,
// 65-byte feature reports), the one DeviceDriver.exe uses for lighting.
// Keypresses arrive on MI_00/MI_01, so nothing here sits in the typing path.

import (
	"errors"
	"strings"
	"syscall"
	"unsafe"
)

var (
	hid      = syscall.NewLazyDLL("hid.dll")
	cfgmgr   = syscall.NewLazyDLL("cfgmgr32.dll")
	kernel32 = syscall.NewLazyDLL("kernel32.dll")

	hidGetHidGuid    = hid.NewProc("HidD_GetHidGuid")
	hidSetFeature    = hid.NewProc("HidD_SetFeature")
	hidGetFeature    = hid.NewProc("HidD_GetFeature")
	cmListSize       = cfgmgr.NewProc("CM_Get_Device_Interface_List_SizeW")
	cmList           = cfgmgr.NewProc("CM_Get_Device_Interface_ListW")
	procCreateFileW  = kernel32.NewProc("CreateFileW")
	procCloseHandle  = kernel32.NewProc("CloseHandle")
)

const reportLen = 65 // report ID 0 + 64 data bytes

type device struct{ h syscall.Handle }

// findPath returns the interface path of the lighting interface.
func findPath() (string, error) {
	var guid [16]byte
	hidGetHidGuid.Call(uintptr(unsafe.Pointer(&guid)))
	var n uint32
	if r, _, _ := cmListSize.Call(uintptr(unsafe.Pointer(&n)), uintptr(unsafe.Pointer(&guid)), 0, 0); r != 0 {
		return "", errors.New("CM_Get_Device_Interface_List_Size failed")
	}
	buf := make([]uint16, n)
	if r, _, _ := cmList.Call(uintptr(unsafe.Pointer(&guid)), 0, uintptr(unsafe.Pointer(&buf[0])), uintptr(n), 0); r != 0 {
		return "", errors.New("CM_Get_Device_Interface_List failed")
	}
	start := 0
	for i, c := range buf {
		if c != 0 {
			continue
		}
		if i == start {
			break
		}
		p := syscall.UTF16ToString(buf[start:i])
		if strings.Contains(strings.ToLower(p), "vid_0c45&pid_8006&mi_02") {
			return p, nil
		}
		start = i + 1
	}
	return "", errors.New("keyboard not found (wired X66, 0C45:8006)")
}

func openDevice() (*device, error) {
	path, err := findPath()
	if err != nil {
		return nil, err
	}
	p, _ := syscall.UTF16PtrFromString(path)
	// Access 0 is enough for feature reports and never conflicts with the
	// vendor app or Windows holding the device open.
	h, _, e := procCreateFileW.Call(uintptr(unsafe.Pointer(p)), 0, 3, 0, 3, 0, 0)
	if syscall.Handle(h) == syscall.InvalidHandle {
		return nil, e
	}
	return &device{syscall.Handle(h)}, nil
}

func (d *device) Close() { procCloseHandle.Call(uintptr(d.h)) }

// set sends 64 data bytes as feature report 0.
func (d *device) set(data []byte) error {
	var r [reportLen]byte
	copy(r[1:], data)
	if ok, _, e := hidSetFeature.Call(uintptr(d.h), uintptr(unsafe.Pointer(&r[0])), reportLen); ok == 0 {
		return e
	}
	return nil
}

// get reads feature report 0 and returns its 64 data bytes.
func (d *device) get() ([]byte, error) {
	var r [reportLen]byte
	if ok, _, e := hidGetFeature.Call(uintptr(d.h), uintptr(unsafe.Pointer(&r[0])), reportLen); ok == 0 {
		return nil, e
	}
	return r[1:], nil
}
