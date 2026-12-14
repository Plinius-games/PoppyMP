//go:build !windows

package main

import "errors"

func openRealSteam(ipcDir string, logf func(string, ...any)) (steamBackend, error) {
	return nil, errors.New("Steam só no Windows")
}
