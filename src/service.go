package main

import (
	"context"
	"fmt"
	"hash/crc32"
	"net"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"sync"
	"time"
)

// O Service e o "motor" do multiplayer. Ele roda escondido em segundo plano
// (aberto pelo mod quando o jogo comeca) e obedece ao menu do jogo:
//
//	cmd.txt     (mod -> servico)  PMP1 seq unixtime HOST nome sala [codigo]
//	                              PMP1 seq unixtime JOIN nome sala ip [codigo]
//	                              PMP1 seq unixtime START capitulo mapa   (so o host)
//	                              PMP1 seq unixtime LEAVE
//	                              END
//	status.txt  (servico -> mod)  PMP1 seq
//	                              chave=valor (uma por linha)
//	                              END
//
// A posicao dos jogadores continua em local.txt / remote.txt (Bridge).

const cmdMaxAge = 30 * time.Second

type Service struct {
	IPCDir   string
	HostPort int
	Logf     func(format string, args ...any)

	mu        sync.Mutex
	mode      string // "", "host", "join"
	name      string
	room      string
	target    string
	msg       string
	errState  bool
	bridge    *Bridge
	cancel    context.CancelFunc
	done      chan struct{}
	lastCmd   int64
	statusSeq int
	idleSeq   int
	quitReq   bool
	startedAt time.Time
	srv       *Server
	code      string
	scanner   *Scanner
	steam     *SteamNet
	steamErr  string
	steamTry  time.Time
	steamBusy bool
	joinSeq   int
}

// steamNet devolve a Steam (ou nil se nao conectou).
func (s *Service) steamNet() *SteamNet {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.steam
}

// trySteam conecta na Steam (de novo a cada 30 s, se a Steam estiver fechada).
func (s *Service) trySteam(now time.Time) {
	s.mu.Lock()
	if s.steam != nil || s.steamBusy || now.Sub(s.steamTry) < 30*time.Second || os.Getenv("POPPYMP_NO_STEAM") == "1" {
		s.mu.Unlock()
		return
	}
	s.steamTry, s.steamBusy = now, true
	s.mu.Unlock()
	launchSteam(s.IPCDir, s.Logf, func(sn *SteamNet) {
		sn.onInvite = func(lobby uint64, from string) { go s.acceptInvite(lobby, from) }
		s.mu.Lock()
		s.steam, s.steamBusy, s.steamErr = sn, false, ""
		mode, srv, port, room, name := s.mode, s.srv, s.HostPort, s.room, s.name
		s.mu.Unlock()
		if mode == "host" && srv != nil {
			sn.HostLobby(srv, port, room, name, s.localChapter)
		}
	}, func(err error) {
		s.mu.Lock()
		first := s.steamErr != err.Error()
		s.steamBusy, s.steamErr = false, err.Error()
		s.mu.Unlock()
		if first {
			s.Logf("Steam: %v", err)
		}
	})
}

// acceptInvite: o jogador aceitou um convite pela Steam.
func (s *Service) acceptInvite(lobby uint64, from string) {
	name := s.menuName()
	if from == "" {
		from = "um amigo"
	}
	s.Logf("convite da Steam de %s aceito: entrando na sala", from)
	s.Join(name, DefaultRoom, "steam:"+strconv.FormatUint(lobby, 10), "-")
	s.setMsg("Convite de "+Sanitize(from, 24)+" aceito: entrando pela Steam...", false)
}

// menuName: o nome que o jogador usa no menu do jogo (menu.txt); senao, o da Steam.
func (s *Service) menuName() string {
	s.mu.Lock()
	n := s.name
	sn := s.steam
	s.mu.Unlock()
	if n != "" {
		return n
	}
	if data, err := os.ReadFile(s.path("menu.txt")); err == nil {
		for _, l := range strings.Split(string(data), "\n") {
			if strings.HasPrefix(l, "name=") && strings.TrimSpace(l[5:]) != "" {
				return Sanitize(strings.TrimSpace(l[5:]), MaxNameLen)
			}
		}
	}
	if sn != nil && sn.Name() != "" {
		return Sanitize(sn.Name(), MaxNameLen)
	}
	return "Jogador"
}

func NewService(ipcDir string, logf func(string, ...any)) *Service {
	if logf == nil {
		logf = func(string, ...any) {}
	}
	port := DefaultPort
	if p, err := strconv.Atoi(os.Getenv("POPPYMP_PORT")); err == nil && p > 0 {
		port = p
	}
	return &Service{IPCDir: ipcDir, HostPort: port, Logf: logf, msg: "Fora de uma sala"}
}

func (s *Service) path(name string) string { return filepath.Join(s.IPCDir, name) }

// AcquireLock garante que so existe um PoppyMP rodando para esta pasta de dados.
// Usa uma porta local como trava: o sistema libera sozinho se o programa fechar.
func AcquireLock(ipcDir string) (func(), error) {
	abs, _ := filepath.Abs(ipcDir)
	port := 48000 + int(crc32.ChecksumIEEE([]byte(strings.ToLower(abs)))%1000)
	l, err := net.ListenUDP("udp4", &net.UDPAddr{IP: net.IPv4(127, 0, 0, 1), Port: port})
	if err != nil {
		return nil, fmt.Errorf("o multiplayer já está aberto neste PC")
	}
	return func() { l.Close() }, nil
}

// stopSession encerra a sala atual (se houver) e espera terminar.
func (s *Service) stopSession() {
	s.mu.Lock()
	cancel, done := s.cancel, s.done
	s.cancel, s.done, s.bridge = nil, nil, nil
	s.mu.Unlock()
	if cancel != nil {
		cancel()
		<-done
	}
}

func (s *Service) setMsg(msg string, isErr bool) {
	s.mu.Lock()
	s.msg, s.errState = msg, isErr
	s.mu.Unlock()
}

// Host cria uma sala neste PC e entra nela. code vazio = sala publica.
func (s *Service) Host(name, room string, code ...string) {
	s.stopSession()
	name, room = Sanitize(name, MaxNameLen), Sanitize(room, 32)
	cd := ""
	if len(code) > 0 && strings.TrimSpace(code[0]) != "" && code[0] != "-" {
		cd = Sanitize(code[0], 16)
	}
	srv := NewServer(func(f string, a ...any) { s.Logf("[servidor] "+f, a...) })
	srv.Code, srv.RoomName, srv.HostName = cd, room, name
	port, err := srv.Listen(s.HostPort)
	s.mu.Lock()
	s.mode, s.name, s.room, s.target = "host", name, room, fmt.Sprintf("127.0.0.1:%d", s.HostPort)
	s.mu.Unlock()
	if err != nil {
		s.mu.Lock()
		s.mode = ""
		s.mu.Unlock()
		s.setMsg(fmt.Sprintf("Não consegui abrir a porta %d (outro programa está usando?)", s.HostPort), true)
		s.Logf("erro ao criar sala: %v", err)
		return
	}
	target := fmt.Sprintf("127.0.0.1:%d", port)
	s.mu.Lock()
	s.srv, s.code = srv, cd
	s.mu.Unlock()
	s.start(target, name, room, func(ctx context.Context) {
		go runDiscoveryResponder(ctx, srv, port, s.localChapter, s.Logf)
		srv.Run(ctx)
	}, cd)
	if sn := s.steamNet(); sn != nil {
		sn.HostLobby(srv, port, room, name, s.localChapter)
	}
	if cd != "" {
		s.setMsg("Sala privada criada (código "+cd+"). Ela aparece na lista dos amigos.", false)
	} else {
		s.setMsg("Sala criada. Ela aparece na lista de salas dos amigos.", false)
	}
	s.Logf("sala %q criada na porta %d por %s (privada: %v)", room, port, name, cd != "")
}

// Join entra na sala de outra pessoa.
func (s *Service) Join(name, room, ip string, code ...string) {
	s.stopSession()
	name, room = Sanitize(name, MaxNameLen), Sanitize(room, 32)
	ip = strings.TrimSpace(ip)
	if ip == "" {
		s.setMsg("Digite o IP de quem criou a sala.", true)
		return
	}
	if strings.HasPrefix(strings.ToLower(ip), "steam:") {
		s.joinSteam(name, room, ip, code...)
		return
	}
	target := withPort(ip, DefaultPort)
	if _, err := net.ResolveUDPAddr("udp4", target); err != nil {
		s.setMsg("IP inválido: "+ip, true)
		return
	}
	cd := ""
	if len(code) > 0 && code[0] != "-" {
		cd = Sanitize(strings.TrimSpace(code[0]), 16)
		if cd == "_" {
			cd = ""
		}
	}
	s.mu.Lock()
	s.mode, s.name, s.room, s.target, s.srv, s.code = "join", name, room, target, nil, cd
	s.mu.Unlock()
	s.start(target, name, room, nil, cd)
	s.setMsg("Conectando a "+target+"...", false)
	s.Logf("entrando na sala %q em %s como %s", room, target, name)
}

// joinSteam entra numa sala da Steam: quando a Steam liga o tunel, a ponte conecta nele.
func (s *Service) joinSteam(name, room, ip string, code ...string) {
	id, err := strconv.ParseUint(strings.TrimSpace(ip[6:]), 10, 64)
	sn := s.steamNet()
	if err != nil || id == 0 {
		s.setMsg("Sala da Steam inválida.", true)
		return
	}
	if sn == nil {
		s.setMsg("A Steam não está conectada (abra a Steam e espere um pouco).", true)
		return
	}
	cd := ""
	if len(code) > 0 && code[0] != "-" {
		cd = Sanitize(strings.TrimSpace(code[0]), 16)
		if cd == "_" {
			cd = ""
		}
	}
	s.mu.Lock()
	s.joinSeq++
	seq := s.joinSeq
	s.mode, s.name, s.room, s.target, s.srv, s.code = "join", name, room, "Steam", nil, cd
	s.mu.Unlock()
	s.setMsg("Entrando na sala pela Steam...", false)
	s.Logf("entrando na sala da Steam %d como %s", id, name)
	sn.JoinLobby(id, func(addr string) {
		s.mu.Lock()
		ok := s.mode == "join" && s.joinSeq == seq && s.bridge == nil
		s.mu.Unlock()
		if ok {
			s.start(addr, name, room, nil, cd)
			s.setMsg("Conectando ao host pela Steam...", false)
		}
	}, func(msg string) {
		s.mu.Lock()
		ok := s.joinSeq == seq
		s.mu.Unlock()
		if ok {
			s.setMsg(msg, true)
		}
	})
}

// Invite manda o convite da Steam.
func (s *Service) Invite(friend string) {
	sn := s.steamNet()
	id, err := strconv.ParseUint(strings.TrimSpace(friend), 10, 64)
	if sn == nil || err != nil {
		s.setMsg("A Steam não está conectada.", true)
		return
	}
	sn.Invite(id, func(ok bool, msg string) {
		if ok {
			s.setMsg("Convite enviado pela Steam! O amigo aceita no chat da Steam.", false)
			s.Logf("convite da Steam enviado")
		} else {
			s.setMsg(msg, true)
		}
	})
}

// Leave sai da sala (e fecha a sala, se este PC for o host).
func (s *Service) Leave() {
	if sn := s.steamNet(); sn != nil {
		sn.Leave()
	}
	s.stopSession()
	s.mu.Lock()
	s.mode, s.target, s.srv, s.code = "", "", nil, ""
	s.mu.Unlock()
	s.setMsg("Fora de uma sala", false)
	s.Logf("saiu da sala")
}

// StartGame (so o host): todos da sala carregam o mesmo capitulo/mapa.
func (s *Service) StartGame(chapter, level string) {
	s.mu.Lock()
	srv, mode := s.srv, s.mode
	s.mu.Unlock()
	if mode != "host" || srv == nil {
		s.setMsg("Só quem criou a sala pode iniciar.", true)
		return
	}
	seq := srv.Start(chapter, level)
	s.setMsg("Partida iniciada!", false)
	s.Logf("partida iniciada pelo host (%s, mapa %s, #%d)", ChapterLabel(chapter), level, seq)
}

func (s *Service) localChapter() string {
	s.mu.Lock()
	br := s.bridge
	s.mu.Unlock()
	if br == nil {
		return NoLevel
	}
	return br.LocalChapter()
}

func (s *Service) start(target, name, room string, extra func(ctx context.Context), code ...string) {
	ctx, cancel := context.WithCancel(context.Background())
	done := make(chan struct{})
	br := NewBridge(s.IPCDir, target, room, name, s.Logf)
	if len(code) > 0 {
		br.Code = code[0]
	}
	os.Remove(s.path("start.txt")) // aviso de INICIAR de uma sala anterior
	s.mu.Lock()
	s.cancel, s.done, s.bridge = cancel, done, br
	s.mu.Unlock()
	go func() {
		defer close(done)
		var wg sync.WaitGroup
		if extra != nil {
			wg.Add(1)
			go func() { defer wg.Done(); extra(ctx) }()
		}
		if err := br.Run(ctx); err != nil {
			s.setMsg(err.Error(), true)
			s.Logf("erro: %v", err)
		}
		wg.Wait()
	}()
}

// parseCmd le cmd.txt. Devolve ok=false se o arquivo estiver incompleto.
func parseCmd(data string) (seq int64, ts int64, args []string, ok bool) {
	lines := strings.Split(strings.ReplaceAll(data, "\r", ""), "\n")
	if len(lines) < 2 || strings.TrimSpace(lines[1]) != "END" {
		return 0, 0, nil, false
	}
	f := strings.Fields(lines[0])
	if len(f) < 4 || f[0] != Magic {
		return 0, 0, nil, false
	}
	seq, err1 := strconv.ParseInt(f[1], 10, 64)
	ts, err2 := strconv.ParseInt(f[2], 10, 64)
	if err1 != nil || err2 != nil {
		return 0, 0, nil, false
	}
	return seq, ts, f[3:], true
}

// pollCmd aplica um comando novo do menu do jogo, se houver.
func (s *Service) pollCmd(now time.Time) {
	data, err := os.ReadFile(s.path("cmd.txt"))
	if err != nil {
		return
	}
	seq, ts, args, ok := parseCmd(string(data))
	if !ok || seq <= s.lastCmd {
		return
	}
	s.lastCmd = seq
	if now.Sub(time.Unix(ts, 0)) > cmdMaxAge {
		return // comando antigo (de outra vez que o jogo foi aberto)
	}
	switch strings.ToUpper(args[0]) {
	case "HOST":
		if len(args) >= 4 {
			s.Host(args[1], args[2], args[3])
		} else if len(args) >= 3 {
			s.Host(args[1], args[2])
		}
	case "JOIN":
		if len(args) >= 5 {
			s.Join(args[1], args[2], args[3], args[4])
		} else if len(args) >= 4 {
			s.Join(args[1], args[2], args[3])
		} else {
			s.setMsg("Digite o IP de quem criou a sala.", true)
		}
	case "LEAVE":
		s.Leave()
	case "START":
		if len(args) >= 3 {
			s.StartGame(args[1], args[2])
		}
	case "INVITE":
		if len(args) >= 2 {
			s.Invite(args[1])
		}
	case "QUIT":
		if ts < s.startedAt.Unix()-1 {
			return // pedido feito para um servico anterior
		}
		// o mod achou um servico mais novo instalado: este (antigo) sai para dar lugar
		s.mu.Lock()
		s.quitReq = true
		s.mu.Unlock()
	}
}

func cleanValue(v string) string {
	v = strings.ReplaceAll(v, "\r", " ")
	return strings.ReplaceAll(v, "\n", " ")
}

// writeStatus grava status.txt para o menu do jogo.
func (s *Service) writeStatus() {
	s.mu.Lock()
	mode, name, room, target, msg, isErr, br := s.mode, s.name, s.room, s.target, s.msg, s.errState, s.bridge
	code, srv := s.code, s.srv
	steam, steamErr := s.steam, s.steamErr
	s.statusSeq++
	seq := s.statusSeq
	lastCmd := s.lastCmd
	s.mu.Unlock()

	state := "offline"
	players := 0
	if br != nil {
		st := br.Status()
		players = st.Players
		switch {
		case st.Online:
			state = "online"
			if mode == "join" {
				msg = "Conectado!"
			}
		case st.Refused != "":
			state = "error"
			msg = "O host recusou: " + st.Refused
		default:
			state = "connecting"
			if mode == "join" {
				msg = "Conectando a " + target + "..."
			}
		}
	}
	if isErr {
		state = "error"
	}
	if mode == "" {
		mode = "idle"
	}
	var ips []string
	if mode == "host" {
		for _, ip := range localIPs() {
			ips = append(ips, strings.Join(strings.Fields(ip), " "))
		}
	}
	var sb strings.Builder
	fmt.Fprintf(&sb, "%s %d\n", Magic, seq)
	fmt.Fprintf(&sb, "mode=%s\nstate=%s\nname=%s\nroom=%s\ntarget=%s\nplayers=%d\nmsg=%s\nips=%s\ncmdseq=%d\nversion=%s\n",
		mode, state, name, room, target, players, cleanValue(msg), cleanValue(strings.Join(ips, ";")), lastCmd, appVersion)
	started := "0"
	if srv != nil && srv.Started() {
		started = "1"
	}
	fmt.Fprintf(&sb, "code=%s\nstarted=%s\n", code, started)
	switch {
	case steam != nil:
		fmt.Fprintf(&sb, "steam=on\nsteamname=%s\nsteamlobby=%v\n", cleanValue(steam.Name()), steam.InLobby())
	case steamErr != "":
		fmt.Fprintf(&sb, "steam=off\nsteamerr=%s\n", cleanValue(steamErr))
	default:
		sb.WriteString("steam=off\n")
	}
	sb.WriteString("END\n")
	writeFileSwap(s.path("status.txt"), sb.String())

	// sem sala: avisa o mod que nao ha ninguem (remote.txt vazio, mas "vivo")
	if br == nil {
		s.idleSeq++
		writeFileSwap(s.path("remote.txt"), formatRemote(1000000+s.idleSeq, false, 0, nil))
	}
}

// gameRecentlyActive diz se o mod gravou local.txt nos ultimos instantes.
// isGameExe: executavel de um capitulo (nao o launcher da Steam)
func isGameExe(name string) bool {
	name = strings.ToLower(name)
	if !strings.HasSuffix(name, "-win64-shipping.exe") || strings.HasPrefix(name, "playtimelauncher") {
		return false
	}
	for _, p := range []string{"poppy_playtime", "playtime_prototype", "playtime_chapter", "ch4_pro", "ch5_pro", "ch6_pro", "poppy"} {
		if strings.HasPrefix(name, p) {
			return true
		}
	}
	return false
}

func (s *Service) gameRecentlyActive(window time.Duration) bool {
	st, err := os.Stat(s.path("local.txt"))
	return err == nil && time.Since(st.ModTime()) < window
}

// Run fica rodando ate o contexto acabar ou, se exitWhenGameCloses, ate o
// jogo ficar um tempo sem dar sinal de vida.
func (s *Service) Run(ctx context.Context, exitWhenGameCloses bool) {
	if err := os.MkdirAll(s.IPCDir, 0o755); err != nil {
		s.Logf("não consegui criar %s: %v", s.IPCDir, err)
		return
	}
	// ignora comandos que ja estavam no arquivo antes de abrir (exceto recentes)
	started := time.Now()
	s.mu.Lock()
	s.startedAt = started
	s.mu.Unlock()
	tick := time.NewTicker(100 * time.Millisecond)
	defer tick.Stop()
	n := 0
	// lista de salas: procura enquanto voce nao esta numa sala
	s.scanner = NewScanner(s.path("rooms.txt"))
	s.scanner.extra = func() []RoomInfo {
		if sn := s.steamNet(); sn != nil {
			return sn.Lobbies()
		}
		return nil
	}
	scanCtx, scanCancel := context.WithCancel(ctx)
	defer scanCancel()
	go s.scanner.Run(scanCtx, func() bool {
		s.mu.Lock()
		defer s.mu.Unlock()
		return s.mode == "" || (s.mode == "join" && (s.bridge == nil || !s.bridge.connected()))
	})
	for {
		select {
		case <-ctx.Done():
			s.stopSession()
			if sn := s.steamNet(); sn != nil {
				sn.Stop()
			}
			s.writeStatus()
			return
		case now := <-tick.C:
			s.trySteam(now)
			if sn := s.steamNet(); sn != nil {
				s.mu.Lock()
				listing := s.mode == "" || (s.mode == "join" && s.bridge == nil)
				s.mu.Unlock()
				sn.SetListing(listing)
			}
			s.pollCmd(now)
			s.mu.Lock()
			quit := s.quitReq
			s.mu.Unlock()
			if quit && exitWhenGameCloses {
				s.Logf("pedido para encerrar (atualização do serviço)")
				s.stopSession()
				s.mu.Lock()
				s.mode = ""
				s.mu.Unlock()
				s.setMsg("Atualizando o serviço de rede...", false)
				s.writeStatus()
				return
			}
			n++
			if n%2 == 0 {
				s.writeStatus()
			}
			// 3.8.6: o jogo carregando um mapa grande (Cap. 2: mais de 1 minuto) para de escrever o
			// local.txt; antes o servico achava que o jogo tinha fechado, saia da sala e voltava depois
			// ("desconectando do nada"). Agora so sai se o processo do jogo nao existe mais.
			if exitWhenGameCloses && now.Sub(started) > 90*time.Second && !s.gameRecentlyActive(60*time.Second) &&
				(!gameProcessRunning() || !s.gameRecentlyActive(20*time.Minute)) {
				s.Logf("o jogo foi fechado; encerrando o serviço")
				s.stopSession()
				s.mu.Lock()
				s.mode = ""
				s.mu.Unlock()
				s.setMsg("Fora de uma sala", false)
				s.writeStatus()
				return
			}
		}
	}
}

// runService e o modo escondido (aberto pelo mod).
func runService(ipcDir string) {
	os.MkdirAll(ipcDir, 0o755)
	logPath := filepath.Join(ipcDir, "servico.log")
	if st, err := os.Stat(logPath); err == nil && st.Size() > 1<<20 {
		os.Remove(logPath)
	}
	lf, _ := os.OpenFile(logPath, os.O_CREATE|os.O_APPEND|os.O_WRONLY, 0o644)
	logf := func(format string, args ...any) {
		if lf != nil {
			fmt.Fprintf(lf, "[%s] %s\n", time.Now().Format("2006-01-02 15:04:05"), fmt.Sprintf(format, args...))
		}
	}
	release, err := AcquireLock(ipcDir)
	if err != nil {
		logf("já existe um PoppyMP rodando; saindo")
		return
	}
	defer release()
	logf("serviço iniciado (versão %s)", appVersion)
	svc := NewService(ipcDir, logf)
	svc.Run(context.Background(), true)
}
