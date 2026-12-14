package main

import (
	"context"
	"fmt"
	"net"
	"os"
	"path/filepath"
	"runtime"
	"strconv"
	"strings"
	"sync"
	"time"
)

// DefaultIPCDir e a pasta onde o mod Lua e este programa trocam arquivos.
// Precisa ser a mesma regra usada em main.lua.
func DefaultIPCDir() string {
	if d := os.Getenv("POPPYMP_IPC"); d != "" {
		return d
	}
	if runtime.GOOS == "windows" {
		if d := os.Getenv("LOCALAPPDATA"); d != "" {
			return filepath.Join(d, "PoppyMP")
		}
	}
	home, err := os.UserHomeDir()
	if err != nil {
		return "PoppyMP"
	}
	return filepath.Join(home, ".poppymp")
}

// Bridge liga o jogo (arquivos local.txt / remote.txt) ao servidor de sala (UDP).
type Bridge struct {
	IPCDir     string
	ServerAddr string
	Room       string
	Name       string
	TickRate   time.Duration
	Logf       func(format string, args ...any)

	conn *net.UDPConn

	mu          sync.Mutex
	id          int
	lastRecv    time.Time
	players     []Player
	refused     string
	lastRefused string

	localSeq     int
	localSeqSeen time.Time
	localState   State
	gameAlive    bool
	remoteSeq    int

	known     map[int]string // id -> "nome|capitulo|mapa" (para avisos no console)
	wasOnline bool

	chans map[string]*worldChan // "N" monstros, "W" portas/caixas, "E" maos/morte, "T" progresso

	Code     string // codigo da sala privada (vazio = publica)
	startSeq int
}

// worldChan liga um par de arquivos do mod (saida/entrada) a um tipo de mensagem.
type worldChan struct {
	kind, relay   string
	outFile       string
	inFile        string
	outSeq, inSeq int
	in            map[int]npcSnapshot // ultimo pacote recebido de cada jogador
}

type npcSnapshot struct {
	chapter, level, payload string
	at                      time.Time
}

func NewBridge(ipcDir, serverAddr, room, name string, logf func(string, ...any)) *Bridge {
	if logf == nil {
		logf = func(string, ...any) {}
	}
	return &Bridge{
		IPCDir:     ipcDir,
		ServerAddr: serverAddr,
		Room:       Sanitize(room, 32),
		Name:       Sanitize(name, MaxNameLen),
		TickRate:   50 * time.Millisecond,
		Logf:       logf,
		known:      map[int]string{},
		chans: map[string]*worldChan{
			"N": {kind: "N", relay: "M", outFile: "npcs_out.txt", inFile: "npcs_in.txt", in: map[int]npcSnapshot{}},
			"W": {kind: "W", relay: "X", outFile: "world_out.txt", inFile: "world_in.txt", in: map[int]npcSnapshot{}},
			"E": {kind: "E", relay: "Y", outFile: "extra_out.txt", inFile: "extra_in.txt", in: map[int]npcSnapshot{}},
			"T": {kind: "T", relay: "U", outFile: "prog_out.txt", inFile: "prog_in.txt", in: map[int]npcSnapshot{}},
		},
	}
}

// LocalChapter: capitulo do jogo deste PC (para a lista de salas).
func (b *Bridge) LocalChapter() string {
	b.mu.Lock()
	defer b.mu.Unlock()
	if !b.gameAlive {
		return NoLevel
	}
	return b.localState.Chapter
}

func (b *Bridge) localPath() string { return filepath.Join(b.IPCDir, "local.txt") }

// parseNPCOut le npcs_out.txt (escrito pelo mod de quem controla os monstros):
//
//	PMP1 seq capitulo mapa
//	payload
//	END
func parseNPCOut(data string) (seq int, chapter, level, payload string, ok bool) {
	lines := strings.Split(strings.ReplaceAll(data, "\r", ""), "\n")
	if len(lines) < 3 || strings.TrimSpace(lines[2]) != "END" {
		return 0, "", "", "", false
	}
	f := strings.Fields(lines[0])
	if len(f) < 4 || f[0] != Magic {
		return 0, "", "", "", false
	}
	seq, err := strconv.Atoi(f[1])
	if err != nil {
		return 0, "", "", "", false
	}
	return seq, f[2], f[3], strings.TrimSpace(lines[1]), true
}

// sendWorld envia os pacotes novos de cada canal (se o mod gravou).
func (b *Bridge) sendWorld(id int) {
	for _, ch := range b.chans {
		data, err := os.ReadFile(filepath.Join(b.IPCDir, ch.outFile))
		if err != nil {
			continue
		}
		seq, chapter, level, payload, ok := parseNPCOut(string(data))
		if !ok || seq == ch.outSeq {
			continue
		}
		ch.outSeq = seq
		b.conn.Write(encodeChan(ch.kind, id, chapter, level, payload))
	}
}

// writeNPCIn grava npcs_in.txt com os pacotes recentes de cada jogador:
//
//	PMP1 seq
//	de capitulo mapa idade_ms payload
//	END
func (b *Bridge) writeWorldIn() {
	for _, ch := range b.chans {
		b.mu.Lock()
		ch.inSeq++
		var sb strings.Builder
		fmt.Fprintf(&sb, "%s %d\n", Magic, ch.inSeq)
		now := time.Now()
		for from, sn := range ch.in {
			age := now.Sub(sn.at)
			if age > 5*time.Second {
				delete(ch.in, from)
				continue
			}
			fmt.Fprintf(&sb, "%d %s %s %d %s\n", from, sn.chapter, sn.level, age.Milliseconds(), sn.payload)
		}
		b.mu.Unlock()
		sb.WriteString("END\n")
		writeFileSwap(filepath.Join(b.IPCDir, ch.inFile), sb.String())
	}
}
func (b *Bridge) remotePath() string { return filepath.Join(b.IPCDir, "remote.txt") }

// parseLocal le o conteudo de local.txt (escrito pelo mod Lua):
//
//	PMP1 seq capitulo mapa x y z yaw pitch vel flags
//	END
func parseLocal(data string) (seq int, st State, ok bool) {
	lines := strings.Split(strings.ReplaceAll(data, "\r", ""), "\n")
	hasEnd := false
	for _, l := range lines {
		if strings.TrimSpace(l) == "END" {
			hasEnd = true
		}
	}
	if !hasEnd || len(lines) == 0 {
		return 0, State{}, false
	}
	f := strings.Fields(lines[0])
	if len(f) < 11 || f[0] != Magic {
		return 0, State{}, false
	}
	seq, err := strconv.Atoi(f[1])
	if err != nil {
		return 0, State{}, false
	}
	st, err = stateFromFields(f[2], f[3], f[4:11])
	if err != nil {
		return 0, State{}, false
	}
	if f[3] == NoLevel {
		st.Level = NoLevel
	}
	return seq, st, true
}

// formatRemote gera o conteudo de remote.txt (lido pelo mod Lua):
//
//	PMP1 seq conectado meu_id quantidade
//	id nome capitulo mapa x y z yaw pitch vel flags
//	END
func formatRemote(seq int, connected bool, myID int, players []Player) string {
	var sb strings.Builder
	c := 0
	if connected {
		c = 1
	}
	fmt.Fprintf(&sb, "%s %d %d %d %d\n", Magic, seq, c, myID, len(players))
	for _, p := range players {
		fmt.Fprintf(&sb, "%d %s %s\n", p.ID, p.Name, p.State.fields(" "))
	}
	sb.WriteString("END\n")
	return sb.String()
}

// writeFileSwap grava em arquivo temporario e troca; se a troca falhar
// (o jogo esta com o arquivo aberto naquele instante) grava direto.
func writeFileSwap(path string, content string) error {
	tmp := path + ".tmp"
	if err := os.WriteFile(tmp, []byte(content), 0o644); err == nil {
		if err := os.Rename(tmp, path); err == nil {
			return nil
		}
	}
	return os.WriteFile(path, []byte(content), 0o644)
}

func (b *Bridge) connected() bool {
	return b.id != 0 && time.Since(b.lastRecv) < 8*time.Second
}

// Run bloqueia ate o contexto ser cancelado.
func (b *Bridge) Run(ctx context.Context) error {
	if err := os.MkdirAll(b.IPCDir, 0o755); err != nil {
		return fmt.Errorf("nao consegui criar a pasta %s: %w", b.IPCDir, err)
	}
	raddr, err := net.ResolveUDPAddr("udp4", b.ServerAddr)
	if err != nil {
		return fmt.Errorf("endereco invalido %q: %w", b.ServerAddr, err)
	}
	conn, err := net.DialUDP("udp4", nil, raddr)
	if err != nil {
		return fmt.Errorf("nao consegui abrir a conexao: %w", err)
	}
	b.conn = conn

	recvDone := make(chan struct{})
	go func() {
		defer close(recvDone)
		buf := make([]byte, 8192)
		for {
			n, err := conn.Read(buf)
			if err != nil {
				if ctx.Err() != nil {
					return
				}
				// "connection refused" acontece enquanto o servidor nao esta no ar
				time.Sleep(200 * time.Millisecond)
				continue
			}
			b.handle(buf[:n])
		}
	}()

	ticker := time.NewTicker(b.TickRate)
	defer ticker.Stop()
	var lastHello, lastIdle time.Time

	for {
		select {
		case <-ctx.Done():
			b.mu.Lock()
			id := b.id
			b.remoteSeq++
			seq := b.remoteSeq
			b.mu.Unlock()
			if id != 0 {
				conn.Write(encodeBye(id))
			}
			writeFileSwap(b.remotePath(), formatRemote(seq, false, id, nil))
			conn.Close()
			<-recvDone
			return nil
		case now := <-ticker.C:
			b.readLocal(now)

			b.mu.Lock()
			online := b.connected()
			id := b.id
			st := b.localState
			alive := b.gameAlive
			refused := b.refused
			b.remoteSeq++
			seq := b.remoteSeq
			players := append([]Player(nil), b.players...)
			if !online {
				players = nil
			}
			b.mu.Unlock()

			if online != b.wasOnline {
				b.wasOnline = online
				if online {
					b.Logf("Connected to room %q as %s (player #%d).", b.Room, b.Name, id)
				} else {
					b.Logf("No answer from server %s. Trying again...", b.ServerAddr)
				}
			}

			if !online {
				if now.Sub(lastHello) > time.Second {
					lastHello = now
					if refused != "" {
						b.Logf("The server refused to let you in: %s", refused)
						b.mu.Lock()
						b.refused = ""
						b.mu.Unlock()
					}
					conn.Write(encodeHello(b.Room, b.Name, b.Code))
				}
			} else if alive {
				conn.Write(encodeState(id, st))
				b.sendWorld(id)
			} else if now.Sub(lastIdle) > 500*time.Millisecond {
				// jogo fechado ou no menu: continua na sala, mas invisivel
				lastIdle = now
				conn.Write(encodeState(id, State{Chapter: NoLevel, Level: NoLevel}))
			}

			writeFileSwap(b.remotePath(), formatRemote(seq, online, id, players))
			b.writeWorldIn()
			b.announce(players, st, alive)
		}
	}
}

func (b *Bridge) readLocal(now time.Time) {
	data, err := os.ReadFile(b.localPath())
	b.mu.Lock()
	defer b.mu.Unlock()
	if err == nil {
		if seq, st, ok := parseLocal(string(data)); ok {
			if seq != b.localSeq {
				b.localSeq = seq
				b.localSeqSeen = now
				b.localState = st
			}
		}
	}
	alive := !b.localSeqSeen.IsZero() && now.Sub(b.localSeqSeen) < 3*time.Second
	if alive != b.gameAlive {
		b.gameAlive = alive
		if alive {
			b.Logf("Game detected: %s.", ChapterLabel(b.localState.Chapter))
		} else {
			b.Logf("The game is not sending data (closed, or the mod did not load).")
		}
	}
}

func (b *Bridge) handle(data []byte) {
	kind, rest, ok := splitMsg(data)
	if !ok {
		return
	}
	b.mu.Lock()
	defer b.mu.Unlock()
	switch kind {
	case "W":
		if id, err := strconv.Atoi(strings.TrimSpace(rest)); err == nil && id > 0 {
			b.id = id
			b.lastRecv = time.Now()
			b.lastRefused = ""
		}
	case "P":
		if b.id != 0 {
			b.players = decodePlayers(rest)
			b.lastRecv = time.Now()
		}
	case "M", "X", "Y", "U":
		f := strings.SplitN(rest, "|", 4)
		if b.id == 0 || len(f) < 4 {
			return
		}
		from, err := strconv.Atoi(f[0])
		if err != nil || from == b.id {
			return
		}
		var ch *worldChan
		for _, c := range b.chans {
			if c.relay == kind {
				ch = c
			}
		}
		if ch == nil {
			return
		}
		ch.in[from] = npcSnapshot{chapter: Sanitize(f[1], MaxChapLen), level: Sanitize(f[2], MaxLevelLen), payload: SanitizePayload(f[3]), at: time.Now()}
	case "G":
		// o host apertou INICIAR: avisa o mod (start.txt) para carregar o mesmo mapa
		f := strings.Split(rest, "|")
		if len(f) >= 3 {
			if seq, err := strconv.Atoi(f[0]); err == nil && seq != b.startSeq {
				b.startSeq = seq
				writeFileSwap(filepath.Join(b.IPCDir, "start.txt"), fmt.Sprintf("%s %d %d\n%s %s\nEND\n",
					Magic, seq, time.Now().Unix(), Sanitize(f[1], MaxChapLen), SanitizeMap(f[2])))
				b.Logf("The host started the game (%s, map %s).", ChapterLabel(f[1]), f[2])
			}
		}
	case "R":
		b.id = 0 // servidor reiniciou: pede entrada de novo
	case "F":
		b.id = 0
		b.refused = rest
		b.lastRefused = rest
	}
}

// announce escreve no console quem entrou, saiu ou mudou de capitulo/mapa.
func (b *Bridge) announce(players []Player, me State, alive bool) {
	seen := map[int]bool{}
	for _, p := range players {
		seen[p.ID] = true
		where := p.Chapter + "|" + p.Level
		old, existed := b.known[p.ID]
		if !existed {
			b.Logf("%s joined the room.", p.Name)
		}
		if old != p.Name+"|"+where {
			b.known[p.ID] = p.Name + "|" + where
			if p.Level == NoLevel {
				if existed {
					b.Logf("%s is out of the game (menu or game closed).", p.Name)
				}
			} else {
				msg := fmt.Sprintf("%s is in %s, map %s.", p.Name, ChapterLabel(p.Chapter), p.Level)
				if alive && me.Level != NoLevel {
					if p.Chapter == me.Chapter && p.Level == me.Level {
						msg += " You are on the same map!"
					} else {
						msg += " (you only see each other in the same chapter and map)"
					}
				}
				b.Logf("%s", msg)
			}
		}
	}
	for id, v := range b.known {
		if !seen[id] {
			name := strings.SplitN(v, "|", 2)[0]
			b.Logf("%s left the room.", name)
			delete(b.known, id)
		}
	}
}

// Snapshot devolve o estado atual (usado nos testes).
func (b *Bridge) Snapshot() (id int, online bool, players []Player) {
	b.mu.Lock()
	defer b.mu.Unlock()
	return b.id, b.connected(), append([]Player(nil), b.players...)
}

// BridgeStatus resume a conexao para o menu do jogo.
type BridgeStatus struct {
	Online  bool
	ID      int
	Players int
	Refused string
	Game    bool
}

func (b *Bridge) Status() BridgeStatus {
	b.mu.Lock()
	defer b.mu.Unlock()
	return BridgeStatus{Online: b.connected(), ID: b.id, Players: len(b.players), Refused: b.lastRefused, Game: b.gameAlive}
}
