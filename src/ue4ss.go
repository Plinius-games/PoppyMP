package main

import (
	"archive/zip"
	"bytes"
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"strings"
)

const (
	ue4ssVersion = "v4.0.0-9-gb2d936b9"
	ue4ssSHA256  = "b2c50e71012cf71b081fa0e0f1b9f987580053672c3d701fbd3918d249315bd0"
	oldUE4SSDir  = "_ue4ss_antigo_desligado"
)

func checkEmbeddedUE4SS() error {
	sum := sha256.Sum256(ue4ssZip)
	if hex.EncodeToString(sum[:]) != ue4ssSHA256 {
		return fmt.Errorf("the bundled UE4SS is corrupted")
	}
	return nil
}

// moveAsideOldUE4SS tira o UE4SS antigo (v3, arquivos soltos na pasta Win64)
// do caminho, movendo os arquivos para uma subpasta. Nada e apagado.
func moveAsideOldUE4SS(win64 string) ([]string, error) {
	names := []string{"UE4SS.dll", "UE4SS-settings.ini", "Mods", "Changelog.md", "README.md", "UE4SS.log", "dwmapi.dll", "xinput1_3.dll"}
	// xinput1_3.dll e dwmapi.dll so sao do UE4SS se o UE4SS.dll antigo estiver junto
	if !exists(filepath.Join(win64, "UE4SS.dll")) {
		return nil, nil
	}
	dest := filepath.Join(win64, oldUE4SSDir)
	if err := os.MkdirAll(dest, 0o755); err != nil {
		return nil, err
	}
	var moved []string
	for _, n := range names {
		src := filepath.Join(win64, n)
		if !exists(src) {
			continue
		}
		target := filepath.Join(dest, n)
		if exists(target) {
			os.RemoveAll(target)
		}
		if err := os.Rename(src, target); err != nil {
			return moved, fmt.Errorf("couldn't move %s (is the game open?): %w", n, err)
		}
		moved = append(moved, n)
	}
	return moved, nil
}

// extractUE4SS extrai o UE4SS embutido na pasta Win64. Arquivos que ja
// existem nao sao sobrescritos (as configuracoes do usuario ficam).
func extractUE4SS(win64 string) (int, error) {
	if err := checkEmbeddedUE4SS(); err != nil {
		return 0, err
	}
	zr, err := zip.NewReader(bytes.NewReader(ue4ssZip), int64(len(ue4ssZip)))
	if err != nil {
		return 0, err
	}
	root, _ := filepath.Abs(win64)
	n := 0
	for _, f := range zr.File {
		name := filepath.FromSlash(f.Name)
		dest := filepath.Join(root, name)
		// protecao contra caminhos que saem da pasta (zip slip)
		if dest != root && !strings.HasPrefix(dest, root+string(filepath.Separator)) {
			return n, fmt.Errorf("invalid path in zip: %s", f.Name)
		}
		if f.FileInfo().IsDir() {
			if err := os.MkdirAll(dest, 0o755); err != nil {
				return n, err
			}
			continue
		}
		if exists(dest) {
			continue
		}
		if err := os.MkdirAll(filepath.Dir(dest), 0o755); err != nil {
			return n, err
		}
		rc, err := f.Open()
		if err != nil {
			return n, err
		}
		out, err := os.Create(dest)
		if err != nil {
			rc.Close()
			return n, fmt.Errorf("couldn't create %s (is the game open?): %w", f.Name, err)
		}
		_, err = io.Copy(out, rc)
		rc.Close()
		out.Close()
		if err != nil {
			return n, err
		}
		n++
	}
	return n, nil
}

// installUE4SS deixa o capitulo com o UE4SS testado. Devolve uma descricao do que foi feito.
func installUE4SS(ch *Chapter) (string, error) {
	var notes []string
	moved, err := moveAsideOldUE4SS(ch.Win64Dir)
	if err != nil {
		return "", err
	}
	if len(moved) > 0 {
		notes = append(notes, "UE4SS antigo (v3) movido para "+oldUE4SSDir)
	}
	already := exists(filepath.Join(ch.Win64Dir, "ue4ss", "UE4SS.dll")) && exists(filepath.Join(ch.Win64Dir, "dwmapi.dll"))
	n, err := extractUE4SS(ch.Win64Dir)
	if err != nil {
		return "", err
	}
	switch {
	case already && n == 0:
		notes = append(notes, "UE4SS was already installed")
	case already:
		notes = append(notes, fmt.Sprintf("UE4SS completed (%d missing files)", n))
	default:
		notes = append(notes, "UE4SS "+ue4ssVersion+" installed")
	}
	detectUE4SS(ch)
	if ch.UE4SS != "novo" {
		return "", fmt.Errorf("UE4SS did not end up where expected")
	}
	return strings.Join(notes, "; "), nil
}

// uninstallChapter remove o UE4SS e o mod do capitulo (o jogo volta ao original).
func uninstallChapter(ch Chapter) ([]string, error) {
	var removed []string
	for _, n := range []string{"dwmapi.dll", "ue4ss", oldUE4SSDir, "_ue4ss_v301_desligado", "UE4SS.dll", "UE4SS-settings.ini", "UE4SS.log", "Mods"} {
		p := filepath.Join(ch.Win64Dir, n)
		if !exists(p) {
			continue
		}
		// "Mods" e "dwmapi.dll" soltos so sao removidos se forem do UE4SS antigo
		if (n == "Mods" || n == "UE4SS-settings.ini") && !exists(filepath.Join(ch.Win64Dir, "UE4SS.dll")) {
			continue
		}
		if err := os.RemoveAll(p); err != nil {
			return removed, fmt.Errorf("couldn't remove %s (is the game open?): %w", n, err)
		}
		removed = append(removed, n)
	}
	return removed, nil
}

// createDesktopShortcut cria "Poppy Playtime Multiplayer" na Area de Trabalho (so no Windows).
func createDesktopShortcut() error {
	if runtime.GOOS != "windows" {
		return fmt.Errorf("Windows only")
	}
	exe, err := os.Executable()
	if err != nil {
		return err
	}
	ps := `$s=(New-Object -ComObject WScript.Shell);` +
		`$d=[Environment]::GetFolderPath('Desktop');` +
		`$l=$s.CreateShortcut((Join-Path $d 'Poppy Playtime Multiplayer.lnk'));` +
		`$l.TargetPath=$env:PMP_EXE;$l.WorkingDirectory=(Split-Path $env:PMP_EXE);` +
		`$l.Description='PoppyMP - Poppy Playtime Multiplayer';$l.Save()`
	cmd := exec.Command("powershell", "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-Command", ps)
	cmd.Env = append(os.Environ(), "PMP_EXE="+exe)
	out, err := cmd.CombinedOutput()
	if err != nil {
		return fmt.Errorf("%v: %s", err, strings.TrimSpace(string(out)))
	}
	return nil
}
