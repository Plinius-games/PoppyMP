package main

import (
	"bytes"
	"fmt"
	"io"
	"io/fs"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"runtime"
	"sort"
	"strings"
)

// configPreset devolve um config.lua especifico do capitulo, se existir.
func configPreset(project string) ([]byte, bool) {
	data, err := presetFS.ReadFile("presets/config_" + strings.ToLower(project) + ".lua")
	return data, err == nil
}

const modName = "PoppyMP"

// Chapter descreve um capitulo instalado (cada capitulo e um executavel separado).
type Chapter struct {
	Project  string // nome da pasta do projeto (ex.: ch4_pro)
	Label    string // "Capítulo 4"
	Win64Dir string // ...\Binaries\Win64
	Exe      string
	UE4SS    string // "", "classico" ou "novo"
	ModsDir  string // onde ficam os mods do UE4SS ("" se o UE4SS nao esta instalado)
}

func exists(path string) bool {
	_, err := os.Stat(path)
	return err == nil
}

var vdfPath = regexp.MustCompile(`"path"\s+"([^"]+)"`)

func regQuery(key, value string) string {
	if runtime.GOOS != "windows" {
		return ""
	}
	out, err := exec.Command("reg", "query", key, "/v", value).Output()
	if err != nil {
		return ""
	}
	for _, line := range strings.Split(string(out), "\n") {
		if i := strings.Index(line, "REG_SZ"); i >= 0 {
			return strings.TrimSpace(line[i+len("REG_SZ"):])
		}
	}
	return ""
}

// steamLibraries devolve as pastas "steamapps\common" encontradas no computador.
func steamLibraries() []string {
	var roots []string
	add := func(p string) {
		if p != "" {
			roots = append(roots, filepath.Clean(filepath.FromSlash(p)))
		}
	}
	add(regQuery(`HKCU\Software\Valve\Steam`, "SteamPath"))
	add(regQuery(`HKLM\SOFTWARE\WOW6432Node\Valve\Steam`, "InstallPath"))
	add(regQuery(`HKLM\SOFTWARE\Valve\Steam`, "InstallPath"))
	for _, env := range []string{"ProgramFiles(x86)", "ProgramFiles"} {
		if v := os.Getenv(env); v != "" {
			add(filepath.Join(v, "Steam"))
		}
	}
	if runtime.GOOS == "windows" {
		for d := 'C'; d <= 'Z'; d++ {
			drive := string(d) + `:\`
			if !exists(drive) {
				continue
			}
			for _, sub := range []string{"SteamLibrary", "Steam", `Games\Steam`, `Games\SteamLibrary`, `Jogos\Steam`, `Jogos\SteamLibrary`} {
				add(drive + sub)
			}
		}
	}
	// bibliotecas extras declaradas no proprio Steam
	for _, r := range append([]string(nil), roots...) {
		for _, vdf := range []string{
			filepath.Join(r, "steamapps", "libraryfolders.vdf"),
			filepath.Join(r, "config", "libraryfolders.vdf"),
		} {
			data, err := os.ReadFile(vdf)
			if err != nil {
				continue
			}
			for _, m := range vdfPath.FindAllStringSubmatch(string(data), -1) {
				add(strings.ReplaceAll(m[1], `\\`, `\`))
			}
		}
	}

	seen := map[string]bool{}
	var out []string
	for _, r := range roots {
		common := filepath.Join(r, "steamapps", "common")
		key := strings.ToLower(common)
		if !seen[key] && exists(common) {
			seen[key] = true
			out = append(out, common)
		}
	}
	return out
}

// gameDirs devolve as pastas do Poppy Playtime dentro das bibliotecas do Steam.
func gameDirs(libraries []string) []string {
	var out []string
	for _, lib := range libraries {
		entries, err := os.ReadDir(lib)
		if err != nil {
			continue
		}
		for _, e := range entries {
			if e.IsDir() && strings.Contains(strings.ToLower(e.Name()), "poppy") {
				out = append(out, filepath.Join(lib, e.Name()))
			}
		}
	}
	return out
}

func detectUE4SS(ch *Chapter) {
	ch.UE4SS, ch.ModsDir = "", ""
	switch {
	case exists(filepath.Join(ch.Win64Dir, "ue4ss", "UE4SS.dll")):
		ch.UE4SS = "novo"
		ch.ModsDir = filepath.Join(ch.Win64Dir, "ue4ss", "Mods")
	case exists(filepath.Join(ch.Win64Dir, "UE4SS.dll")):
		ch.UE4SS = "classico"
		ch.ModsDir = filepath.Join(ch.Win64Dir, "Mods")
	}
}

// findChapters procura executaveis "*-Win64-Shipping.exe" em Binaries\Win64.
func findChapters(root string) []Chapter {
	var out []Chapter
	rootDepth := strings.Count(filepath.Clean(root), string(filepath.Separator))
	filepath.WalkDir(root, func(path string, d fs.DirEntry, err error) error {
		if err != nil {
			if d != nil && d.IsDir() {
				return filepath.SkipDir
			}
			return nil
		}
		if d.IsDir() {
			depth := strings.Count(path, string(filepath.Separator)) - rootDepth
			name := strings.ToLower(d.Name())
			if depth > 7 || name == "content" || name == "engine" || name == "mods" || name == "ue4ss" {
				return filepath.SkipDir
			}
			return nil
		}
		if !strings.HasSuffix(strings.ToLower(d.Name()), "-win64-shipping.exe") {
			return nil
		}
		win64 := filepath.Dir(path)
		binaries := filepath.Dir(win64)
		if !strings.EqualFold(filepath.Base(win64), "Win64") || !strings.EqualFold(filepath.Base(binaries), "Binaries") {
			return nil
		}
		project := filepath.Base(filepath.Dir(binaries))
		if strings.EqualFold(project, "PlaytimeLauncher") {
			return nil // launcher da Steam (escolhe o capitulo): nao e um capitulo, nao leva UE4SS nem o mod
		}
		ch := Chapter{Project: project, Label: ChapterLabel(project), Win64Dir: win64, Exe: path}
		detectUE4SS(&ch)
		out = append(out, ch)
		return nil
	})
	sort.Slice(out, func(i, j int) bool { return out[i].Label < out[j].Label })
	return out
}

// findAllChapters procura em todas as bibliotecas do Steam e nas pastas extras informadas.
func findAllChapters(extra []string) []Chapter {
	dirs := gameDirs(steamLibraries())
	dirs = append(dirs, extra...)
	seen := map[string]bool{}
	var out []Chapter
	for _, d := range dirs {
		for _, ch := range findChapters(d) {
			key := strings.ToLower(ch.Exe)
			if !seen[key] {
				seen[key] = true
				out = append(out, ch)
			}
		}
	}
	return out
}

// modInstalled diz se o mod ja esta na pasta de mods do capitulo.
func modInstalled(ch Chapter) bool {
	return ch.ModsDir != "" && exists(filepath.Join(ch.ModsDir, modName, "Scripts", "main.lua"))
}

// installMod copia os arquivos do mod para a pasta Mods do UE4SS.
// O config.lua do usuario nunca e sobrescrito.
func installMod(modsDir, project string) ([]string, error) {
	var written []string
	base := "modfiles/" + modName
	err := fs.WalkDir(modFS, base, func(p string, d fs.DirEntry, err error) error {
		if err != nil {
			return err
		}
		rel := strings.TrimPrefix(strings.TrimPrefix(p, base), "/")
		dest := filepath.Join(modsDir, modName, filepath.FromSlash(rel))
		if d.IsDir() {
			return os.MkdirAll(dest, 0o755)
		}
		data, err := modFS.ReadFile(p)
		if err != nil {
			return err
		}
		if strings.EqualFold(filepath.Base(dest), "config.lua") {
			if preset, ok := configPreset(project); ok {
				data = preset
			}
		}
		if strings.EqualFold(filepath.Base(dest), "config.lua") && exists(dest) {
			old, _ := os.ReadFile(dest)
			if bytes.Equal(old, data) {
				return nil
			}
			// config.lua do usuario fica, mas um ServiceExe apontando para um
			// servico antigo (ex.: PoppyMP-servico-150.exe de teste) e trocado
			// pelo padrao, senao o jogo abriria o servico velho
			if fixed, changed := fixServiceExe(old); changed {
				if err := os.WriteFile(dest, fixed, 0o644); err == nil {
					written = append(written, dest)
				}
			}
			// guarda a versao nova ao lado, so para consulta
			dest = filepath.Join(filepath.Dir(dest), "config.padrao.lua")
		}
		if err := os.WriteFile(dest, data, 0o644); err != nil {
			return err
		}
		written = append(written, dest)
		return nil
	})
	return written, err
}

func utf16le(s string) []byte {
	out := make([]byte, 0, len(s)*2)
	for i := 0; i < len(s); i++ {
		out = append(out, s[i], 0)
	}
	return out
}

var engineVer = regexp.MustCompile(`^[45]\.\d{1,2}`)

func scanEngineVersion(chunk []byte) string {
	const needle = "+Release-"
	// texto ASCII
	for off := 0; ; {
		i := bytes.Index(chunk[off:], []byte(needle))
		if i < 0 {
			break
		}
		start := off + i + len(needle)
		end := start
		for end < len(chunk) && end-start < 6 && (chunk[end] == '.' || (chunk[end] >= '0' && chunk[end] <= '9')) {
			end++
		}
		if v := engineVer.FindString(string(chunk[start:end])); v != "" {
			return v
		}
		off = start
	}
	// texto UTF-16 (como o Windows guarda a versao do executavel)
	wide := utf16le(needle)
	for off := 0; ; {
		i := bytes.Index(chunk[off:], wide)
		if i < 0 {
			break
		}
		start := off + i + len(wide)
		var sb strings.Builder
		for p := start; p+1 < len(chunk) && sb.Len() < 6; p += 2 {
			c := chunk[p]
			if chunk[p+1] != 0 || !(c == '.' || (c >= '0' && c <= '9')) {
				break
			}
			sb.WriteByte(c)
		}
		if v := engineVer.FindString(sb.String()); v != "" {
			return v
		}
		off = start
	}
	return ""
}

// engineVersion tenta descobrir a versao da Unreal Engine lendo o executavel
// (procura o texto "++UE5+Release-5.x"). Devolve "" se nao encontrar.
func engineVersion(exe string) string {
	f, err := os.Open(exe)
	if err != nil {
		return ""
	}
	defer f.Close()
	const chunkSize = 4 << 20
	const overlap = 256
	buf := make([]byte, chunkSize+overlap)
	carry := 0
	for {
		n, err := io.ReadFull(f, buf[carry:])
		chunk := buf[:carry+n]
		if v := scanEngineVersion(chunk); v != "" {
			return v
		}
		if err != nil || len(chunk) < overlap {
			return ""
		}
		copy(buf, chunk[len(chunk)-overlap:])
		carry = overlap
	}
}

func describeChapter(ch Chapter) string {
	ue := engineVersion(ch.Exe)
	if ue == "" {
		ue = "versão não identificada"
	} else {
		ue = "Unreal Engine " + ue
	}
	ue4ss := "UE4SS NÃO instalado"
	if ch.UE4SS != "" {
		ue4ss = "UE4SS instalado"
	}
	mod := "mod não instalado"
	if modInstalled(ch) {
		mod = "mod instalado"
	}
	return fmt.Sprintf("%s (%s) - %s - %s - %s\n      %s", ch.Label, ch.Project, ue, ue4ss, mod, ch.Win64Dir)
}

// installService copia o servico de rede (sem janela) para a pasta de dados,
// de onde o mod o abre quando o jogo comeca.
func installService(ipcDir string) (string, error) {
	if len(serviceExe) < 1000 {
		return "", fmt.Errorf("this PoppyMP.exe was built without the service")
	}
	if err := os.MkdirAll(ipcDir, 0o755); err != nil {
		return "", err
	}
	dest := filepath.Join(ipcDir, "PoppyMP-servico.exe")
	if old, err := os.ReadFile(dest); err == nil && bytes.Equal(old, serviceExe) {
		return dest, nil
	}
	if exists(dest) {
		// no Windows um .exe aberto nao pode ser sobrescrito, mas pode ser renomeado
		os.Remove(dest + ".antigo")
		if err := os.Rename(dest, dest+".antigo"); err != nil {
			return "", fmt.Errorf("feche o jogo antes de instalar: %w", err)
		}
	}
	if err := os.WriteFile(dest, serviceExe, 0o755); err != nil {
		return "", err
	}
	return dest, nil
}

var serviceExeLine = regexp.MustCompile(`(?m)^(\s*ServiceExe\s*=\s*)"([^"]*)"`)
var oldServiceName = regexp.MustCompile(`(?i)PoppyMP-servico[^"\\/]*\.exe$`)

// fixServiceExe zera o ServiceExe do config.lua quando ele aponta para um
// executavel do servico (qualquer versao): o instalador sempre poe o atual
// na pasta de dados, que e o padrao quando ServiceExe = "".
func fixServiceExe(cfg []byte) ([]byte, bool) {
	m := serviceExeLine.FindSubmatchIndex(cfg)
	if m == nil {
		return cfg, false
	}
	val := string(cfg[m[4]:m[5]])
	if val == "" || !oldServiceName.MatchString(strings.ReplaceAll(val, "\\\\", "\\")) {
		return cfg, false
	}
	out := append([]byte{}, cfg[:m[0]]...)
	out = append(out, cfg[m[2]:m[3]]...)
	out = append(out, []byte(`""`)...)
	out = append(out, cfg[m[1]:]...)
	return out, true
}

// installModel copia o modelo do Hazmat (arquivos gerados pelo PoppyMP, pasta "Modelo" ao lado
// do PoppyMP.exe) para Content\Paks\~mods do capitulo. Nomes: PoppyMP_Modelo_<projeto>_P.pak
// (e .utoc/.ucas nos capitulos da Unreal 5). Sem a pasta ou sem arquivo do capitulo, nao faz nada.
func installModel(modelDir string, ch *Chapter) (int, error) {
	if modelDir == "" || !exists(modelDir) {
		return 0, nil
	}
	paks := filepath.Join(ch.Win64Dir, "..", "..", "Content", "Paks")
	if !exists(paks) {
		return 0, nil
	}
	dst := filepath.Join(paks, "~mods")
	n := 0
	for _, ext := range []string{".pak", ".utoc", ".ucas"} {
		src := filepath.Join(modelDir, "PoppyMP_Modelo_"+ch.Project+"_P"+ext)
		if !exists(src) {
			continue
		}
		if err := os.MkdirAll(dst, 0o755); err != nil {
			return n, err
		}
		data, err := os.ReadFile(src)
		if err != nil {
			return n, err
		}
		if err := os.WriteFile(filepath.Join(dst, "PoppyMP_Modelo_P"+ext), data, 0o644); err != nil {
			return n, err
		}
		n++
	}
	return n, nil
}

// modelDirNextToExe devolve a pasta "Modelo" ao lado do PoppyMP.exe ("" se nao existir).
func modelDirNextToExe() string {
	exe, err := os.Executable()
	if err != nil {
		return ""
	}
	// public release: the folder is called "Model" (older packages used "Modelo")
	for _, name := range []string{"Model", "Modelo"} {
		d := filepath.Join(filepath.Dir(exe), name)
		if exists(d) {
			return d
		}
	}
	return ""
}
