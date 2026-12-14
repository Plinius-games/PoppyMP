package main

import (
	"bufio"
	"context"
	"flag"
	"fmt"
	"net"
	"os"
	"os/signal"
	"path/filepath"
	"runtime"
	"strconv"
	"strings"
	"time"
)

const appVersion = "1.0.0-alpha"

var stdin = bufio.NewReader(os.Stdin)

// stdinClosed fica verdadeiro quando nao ha mais nada para ler (janela fechada).
var stdinClosed bool

func logf(format string, args ...any) {
	fmt.Printf("[%s] %s\n", time.Now().Format("15:04:05"), fmt.Sprintf(format, args...))
}

func ask(prompt, def string) string {
	if def != "" {
		fmt.Printf("%s [%s]: ", prompt, def)
	} else {
		fmt.Printf("%s: ", prompt)
	}
	line, err := stdin.ReadString('\n')
	if err != nil {
		stdinClosed = true
	}
	line = strings.TrimSpace(line)
	if line == "" {
		return def
	}
	return line
}

func pause() {
	fmt.Print("\nPress ENTER to continue...")
	stdin.ReadString('\n')
}

// ---------------- configuracoes salvas ----------------

type settings struct {
	Name, Host, Room string
}

func settingsPath() string { return filepath.Join(DefaultIPCDir(), "settings.txt") }

func loadSettings() settings {
	s := settings{Name: "Jogador", Host: "", Room: DefaultRoom}
	if u := os.Getenv("USERNAME"); u != "" {
		s.Name = Sanitize(u, MaxNameLen)
	}
	data, err := os.ReadFile(settingsPath())
	if err != nil {
		return s
	}
	for _, line := range strings.Split(string(data), "\n") {
		k, v, ok := strings.Cut(strings.TrimSpace(line), "=")
		if !ok || v == "" {
			continue
		}
		switch k {
		case "name":
			s.Name = v
		case "host":
			s.Host = v
		case "room":
			s.Room = v
		}
	}
	return s
}

func saveSettings(s settings) {
	os.MkdirAll(DefaultIPCDir(), 0o755)
	os.WriteFile(settingsPath(), []byte(fmt.Sprintf("name=%s\nhost=%s\nroom=%s\n", s.Name, s.Host, s.Room)), 0o644)
}

// ---------------- rede ----------------

func withPort(host string, port int) string {
	host = strings.TrimSpace(host)
	if _, _, err := net.SplitHostPort(host); err == nil {
		return host
	}
	return net.JoinHostPort(host, strconv.Itoa(port))
}

func localIPs() []string {
	var out []string
	ifaces, err := net.Interfaces()
	if err != nil {
		return out
	}
	for _, ifc := range ifaces {
		if ifc.Flags&net.FlagUp == 0 || ifc.Flags&net.FlagLoopback != 0 {
			continue
		}
		addrs, _ := ifc.Addrs()
		for _, a := range addrs {
			ipn, ok := a.(*net.IPNet)
			if !ok || ipn.IP.To4() == nil || ipn.IP.IsLinkLocalUnicast() {
				continue
			}
			out = append(out, fmt.Sprintf("%-15s  (%s)", ipn.IP.String(), ifc.Name))
		}
	}
	return out
}

func interruptContext() (context.Context, context.CancelFunc) {
	ctx, cancel := context.WithCancel(context.Background())
	ch := make(chan os.Signal, 1)
	signal.Notify(ch, os.Interrupt)
	go func() {
		select {
		case <-ch:
			cancel()
		case <-ctx.Done():
		}
		signal.Stop(ch)
	}()
	return ctx, cancel
}

// runConsole roda o multiplayer nesta janela (modo antigo, sem o menu do jogo).
// O menu do jogo (F1) continua funcionando e pode trocar de sala.
func runConsole(start func(svc *Service)) error {
	ipc := DefaultIPCDir()
	release, err := AcquireLock(ipc)
	if err != nil {
		return fmt.Errorf("%v (feche o jogo, ou use o menu do jogo com F1)", err)
	}
	defer release()
	ctx, cancel := interruptContext()
	defer cancel()
	svc := NewService(ipc, logf)
	start(svc)
	svc.Run(ctx, false)
	return nil
}

func runHost(name, room string, port int) error {
	fmt.Println()
	fmt.Println("  Creating the room. Give your friends one of these addresses:")
	for _, ip := range localIPs() {
		fmt.Println("     " + ip)
	}
	fmt.Printf("  Port: %d (UDP)   Room: %s\n", port, room)
	fmt.Println("  Now open Poppy Playtime. Ctrl+C closes the room.")
	fmt.Println()
	return runConsole(func(svc *Service) {
		svc.HostPort = port
		svc.Host(name, room)
	})
}

func runJoin(name, room, host string) error {
	fmt.Println()
	fmt.Printf("  Joining room %q at %s as %s...\n", room, withPort(host, DefaultPort), name)
	fmt.Println("  Now open Poppy Playtime. Ctrl+C leaves the room.")
	fmt.Println()
	return runConsole(func(svc *Service) { svc.Join(name, room, host) })
}

func runServer(port int) error {
	srv := NewServer(logf)
	actual, err := srv.Listen(port)
	if err != nil {
		return err
	}
	logf("Servidor dedicado ouvindo na porta UDP %d. Ctrl+C para fechar.", actual)
	ctx, cancel := interruptContext()
	defer cancel()
	srv.Run(ctx)
	return nil
}

// ---------------- instalacao / diagnostico ----------------

func findChaptersInteractive(extra []string, interactive bool) []Chapter {
	fmt.Println()
	fmt.Println("Looking for Poppy Playtime on this computer...")
	chapters := findAllChapters(extra)
	if len(chapters) == 0 && interactive {
		fmt.Println("Couldn't find the game in your Steam libraries.")
		fmt.Println("In Steam: right-click the game > Manage > Browse local files,")
		fmt.Println("copy the folder path and paste it here.")
		p := strings.Trim(ask("Pasta do jogo (ENTER cancela)", ""), `"`)
		if p != "" {
			chapters = findAllChapters([]string{p})
		}
	}
	if len(chapters) == 0 {
		fmt.Println("No chapter found.")
	}
	return chapters
}

// runInstall instala o UE4SS e o mod em todos os capitulos encontrados.
func runInstall(extra []string, interactive bool) bool {
	chapters := findChaptersInteractive(extra, interactive)
	if len(chapters) == 0 {
		return false
	}
	fmt.Println("Close Poppy Playtime before continuing.")
	ok, failed := 0, 0
	if dest, err := installService(DefaultIPCDir()); err != nil {
		fmt.Printf("[ERROR] Network service: %v\n", err)
		failed++
	} else {
		fmt.Println("[OK] Network service: " + dest)
	}
	for i := range chapters {
		ch := &chapters[i]
		fmt.Println()
		fmt.Printf("== %s (%s)\n", ch.Label, ch.Project)
		fmt.Printf("   %s\n", ch.Win64Dir)
		note, err := installUE4SS(ch)
		if err != nil {
			failed++
			fmt.Printf("   [ERROR] UE4SS: %v\n", err)
			continue
		}
		fmt.Println("   [OK] " + note)
		files, err := installMod(ch.ModsDir, ch.Project)
		if err != nil {
			failed++
			fmt.Printf("   [ERROR] Couldn't copy the mod: %v\n", err)
			continue
		}
		fmt.Printf("   [OK] Multiplayer installed (%d files updated)\n", len(files))
		if n, err := installModel(modelDirNextToExe(), ch); err != nil {
			fmt.Printf("   [WARNING] Couldn't copy the Hazmat model: %v\n", err)
		} else if n > 0 {
			fmt.Println("   [OK] Chapter 5 Hazmat model installed")
		}
		ok++
	}
	fmt.Println()
	fmt.Printf("Done: %d chapter(s) installed", ok)
	if failed > 0 {
		fmt.Printf(", %d with errors", failed)
	}
	fmt.Println(".")
	if failed > 0 {
		fmt.Println("If something failed: close the game and try again. If it keeps failing, right-click")
		fmt.Println("PoppyMP.exe > Run as administrator.")
	}
	if ok > 0 && runtime.GOOS == "windows" {
		if err := createDesktopShortcut(); err == nil {
			fmt.Println("Created the \"Poppy Playtime Multiplayer\" shortcut on the Desktop.")
		}
	}
	return failed == 0
}

func runUninstall(extra []string, interactive bool) {
	chapters := findChaptersInteractive(extra, interactive)
	if len(chapters) == 0 {
		return
	}
	if interactive {
		fmt.Println("This removes the multiplayer and UE4SS from every chapter (the game goes back to the original).")
		if a := strings.ToLower(ask("Confirmar? (s/n)", "n")); a != "s" && a != "sim" {
			fmt.Println("Cancelled.")
			return
		}
	}
	for _, ch := range chapters {
		removed, err := uninstallChapter(ch)
		switch {
		case err != nil:
			fmt.Printf("  %s: ERROR %v\n", ch.Label, err)
		case len(removed) == 0:
			fmt.Printf("  %s: nothing installed\n", ch.Label)
		default:
			fmt.Printf("  %s: removed (%s)\n", ch.Label, strings.Join(removed, ", "))
		}
	}
}

func runDiag(extra []string) {
	fmt.Println()
	fmt.Println("PoppyMP " + appVersion)
	fmt.Println("Data folder: " + DefaultIPCDir())
	local := filepath.Join(DefaultIPCDir(), "local.txt")
	if st, err := os.Stat(local); err != nil {
		fmt.Println("  local.txt: doesn't exist yet (the mod never wrote data on this PC)")
	} else {
		age := time.Since(st.ModTime())
		if age < 3*time.Second {
			data, _ := os.ReadFile(local)
			if _, s, ok := parseLocal(string(data)); ok {
				fmt.Printf("  The mod is ACTIVE now: %s, map %s, position %d %d %d\n", ChapterLabel(s.Chapter), s.Level, s.X, s.Y, s.Z)
			} else {
				fmt.Println("  The mod is writing data right now.")
			}
		} else {
			fmt.Printf("  Last time the mod wrote data: %s ago\n", age.Round(time.Second))
		}
	}
	fmt.Println()
	fmt.Println("Chapters found:")
	chapters := findAllChapters(extra)
	if len(chapters) == 0 {
		fmt.Println("  none (use the install option and give the game folder)")
	}
	for _, ch := range chapters {
		fmt.Println("  - " + describeChapter(ch))
	}
	fmt.Println()
	fmt.Println("This PC's addresses:")
	for _, ip := range localIPs() {
		fmt.Println("  " + ip)
	}
}

// ---------------- menu ----------------

func menu() {
	for {
		fmt.Println()
		fmt.Println("==============================================")
		fmt.Println("   PoppyMP " + appVersion + " - Poppy Playtime Multiplayer")
		fmt.Println("==============================================")
		fmt.Println("  1) Install / update everything (UE4SS + multiplayer)")
		fmt.Println("  2) Create a room (I am the host)")
		fmt.Println("  3) Join a friend's room")
		fmt.Println("  4) Diagnostics")
		fmt.Println("  5) Uninstall (back to the original game)")
		fmt.Println("  6) Exit")
		fmt.Println()
		fmt.Println("  To play: open Poppy Playtime and press F1 in the game.")
		fmt.Println("  (Options 2 and 3 are the old way, through this window.)")
		choice := ask("Choose", "")
		if stdinClosed && choice == "" {
			return
		}
		s := loadSettings()
		var err error
		switch choice {
		case "1":
			runInstall(nil, true)
			pause()
		case "2":
			s.Name = Sanitize(ask("Your name", s.Name), MaxNameLen)
			s.Room = Sanitize(ask("Room name (works as a password)", s.Room), 32)
			saveSettings(s)
			err = runHost(s.Name, s.Room, DefaultPort)
		case "3":
			s.Name = Sanitize(ask("Your name", s.Name), MaxNameLen)
			s.Host = ask("Host IP", s.Host)
			if s.Host == "" {
				fmt.Println("You need to give the IP of whoever created the room.")
				continue
			}
			s.Room = Sanitize(ask("Room name", s.Room), 32)
			saveSettings(s)
			err = runJoin(s.Name, s.Room, s.Host)
		case "4":
			runDiag(nil)
			pause()
		case "5":
			runUninstall(nil, true)
			pause()
		case "6", "sair", "q":
			return
		default:
			continue
		}
		if err != nil {
			fmt.Println("ERROR: " + err.Error())
			pause()
		}
	}
}

func usage() {
	fmt.Println(`PoppyMP ` + appVersion + `

Sem argumentos abre o menu. Comandos:
  PoppyMP host    [-name NOME] [-room SALA] [-port PORTA]   cria a sala e conecta
  PoppyMP join    -ip IP[:PORTA] [-name NOME] [-room SALA]  entra numa sala
  PoppyMP server  [-port PORTA]                             servidor dedicado (sem jogo)
  PoppyMP install [-path PASTA_DO_JOGO]                     instala UE4SS + mod em todos os capítulos
  PoppyMP uninstall [-path PASTA_DO_JOGO]                   remove UE4SS + mod
  PoppyMP diag    [-path PASTA_DO_JOGO]                     mostra o que foi encontrado`)
}

func main() {
	if serviceBuild {
		runService(DefaultIPCDir())
		return
	}
	if len(os.Args) < 2 {
		menu()
		return
	}
	s := loadSettings()
	fs := flag.NewFlagSet(os.Args[1], flag.ExitOnError)
	name := fs.String("name", s.Name, "nome do jogador")
	room := fs.String("room", s.Room, "nome da sala")
	port := fs.Int("port", DefaultPort, "porta UDP")
	ip := fs.String("ip", s.Host, "host address")
	path := fs.String("path", "", "pasta do jogo")
	fs.Parse(os.Args[2:])

	var extra []string
	if *path != "" {
		extra = []string{*path}
	}
	var err error
	switch os.Args[1] {
	case "host":
		err = runHost(*name, *room, *port)
	case "join":
		if *ip == "" {
			err = fmt.Errorf("informe o IP do host com -ip")
		} else {
			err = runJoin(*name, *room, *ip)
		}
	case "server":
		err = runServer(*port)
	case "servico":
		runService(DefaultIPCDir())
	case "install":
		if !runInstall(extra, false) {
			os.Exit(1)
		}
	case "uninstall":
		runUninstall(extra, false)
	case "diag":
		runDiag(extra)
	default:
		usage()
	}
	if err != nil {
		fmt.Println("ERROR: " + err.Error())
		os.Exit(1)
	}
}
