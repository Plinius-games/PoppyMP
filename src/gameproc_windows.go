//go:build windows

package main

import (
	"strings"
	"syscall"
	"unsafe"
)

// gameProcessRunning diz se algum capitulo do Poppy Playtime esta aberto ("*-Win64-Shipping.exe").
func gameProcessRunning() bool {
	snap, err := syscall.CreateToolhelp32Snapshot(syscall.TH32CS_SNAPPROCESS, 0)
	if err != nil {
		return false
	}
	defer syscall.CloseHandle(snap)
	var pe syscall.ProcessEntry32
	pe.Size = uint32(unsafe.Sizeof(pe))
	if err := syscall.Process32First(snap, &pe); err != nil {
		return false
	}
	for {
		name := strings.ToLower(syscall.UTF16ToString(pe.ExeFile[:]))
		if isGameExe(name) {
			return true
		}
		if err := syscall.Process32Next(snap, &pe); err != nil {
			return false
		}
	}
}
