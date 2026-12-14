package main

import (
	"fmt"
	"net"
	"os"
	"path/filepath"
	"runtime"
	"sort"
	"strconv"
	"strings"
	"sync"
	"time"
)

// Multiplayer pela rede da Steam (sem VPN, sem abrir porta, sem estar na mesma rede).
//
// O servico usa a biblioteca da Steam que ja vem com o jogo (steam_api64.dll dos capitulos)
// com o AppID 480 (Spacewar, o app de teste publico da Valve). Com isso:
//   - salas da Steam: o host cria um "lobby" com os dados da sala; quem procura ve a lista
//     (rooms.txt, linhas com IP "steam:<id do lobby>");
//   - convite: o host convida um amigo da Steam; o amigo aceita pelo chat da Steam e entra;
//   - dados do jogo: o mesmo protocolo UDP de sempre passa por dentro da Steam (P2P com os
//     servidores de retransmissao da Valve quando nao da direto). O servidor da sala continua
//     rodando no PC do host; a Steam so faz o "tunel".

const steamAppID = "480"
const steamLobbyKey = "poppymp"

type steamEventKind int

const (
	evLobbyCreated steamEventKind = iota
	evLobbyList
	evLobbyEntered
	evJoinRequested
	evSessionRequest
)

type steamEvent struct {
	kind    steamEventKind
	ok      bool
	lobby   uint64
	friend  uint64
	lobbies []uint64
}

type steamPacket struct {
	peer uint64 // de quem veio (entrada) ou para quem vai (saida)
	data []byte
}

// SteamFriend e um amigo da lista da Steam.
type SteamFriend struct {
	ID     uint64
	Name   string
	Online bool
	InMod  bool // com o PoppyMP aberto (aparece jogando o app 480)
}

// steamBackend e a Steam de verdade (steam_windows.go) ou uma falsa (testes).
// Todas as chamadas acontecem na mesma thread (o laco do SteamNet).
type steamBackend interface {
	MyID() uint64
	MyName() string
	Poll() ([]steamEvent, []steamPacket)
	CreateLobby(max int)
	SetLobbyData(lobby uint64, key, value string)
	GetLobbyData(lobby uint64, key string) string
	LobbyOwner(lobby uint64) uint64
	LobbyMembers(lobby uint64) int
	LeaveLobby(lobby uint64)
	RequestLobbyList()
	JoinLobby(lobby uint64)
	Invite(lobby, friend uint64) bool
	Friends() []SteamFriend
	Send(to uint64, data []byte) bool
	Accept(from uint64)
	Close()
}

// launchSteam abre a Steam numa thread propria (a Steam quer tudo na mesma thread) e roda o laco.
func launchSteam(ipcDir string, logf func(string, ...any), ready func(*SteamNet), fail func(error)) {
	go func() {
		lockThread()
		defer unlockThread()
		be, err := openSteam(ipcDir, logf)
		if err != nil {
			fail(err)
			return
		}
		sn := NewSteamNet(be, ipcDir, logf)
		ready(sn)
		sn.Run()
	}()
}

// openSteam e trocado nos testes; no Windows abre a steam_api64.dll do jogo.
var openSteam = func(ipcDir string, logf func(string, ...any)) (steamBackend, error) {
	return openRealSteam(ipcDir, logf)
}

// SteamNet: salas, convites e tunel pela Steam.
type SteamNet struct {
	be     steamBackend
	logf   func(string, ...any)
	ipcDir string
	cmds   chan func()
	out    chan steamPacket
	done   chan struct{}

	mu       sync.Mutex
	lobbies  []RoomInfo
	friends  []SteamFriend
	myName   string
	listing  bool
	lobbyID  uint64
	statusOK bool

	// usado so dentro do laco
	curLobby  uint64
	hosting   bool
	hostPort  int
	srv       *Server
	room      string
	hostName  string
	invited   map[uint64]bool
	peers     map[uint64]*net.UDPConn
	owner     uint64
	joining   uint64
	local     *net.UDPConn
	bridgeTo  *net.UDPAddr
	onReady   func(addr string)
	onFail    func(msg string)
	onInvite  func(lobby uint64, friend string)
	chapterFn func() string
	lastList  time.Time
	lastFrnd  time.Time
	lastData  time.Time
	joinSince time.Time
}

func NewSteamNet(be steamBackend, ipcDir string, logf func(string, ...any)) *SteamNet {
	if logf == nil {
		logf = func(string, ...any) {}
	}
	sn := &SteamNet{be: be, logf: logf, ipcDir: ipcDir, cmds: make(chan func(), 64), out: make(chan steamPacket, 512),
		done: make(chan struct{}), invited: map[uint64]bool{}, peers: map[uint64]*net.UDPConn{}, statusOK: true}
	sn.myName = be.MyName()
	return sn
}

// Run e o laco da Steam (uma thread so). Termina com Stop.
func (sn *SteamNet) Run() {
	lockThread()
	defer unlockThread()
	t := time.NewTicker(8 * time.Millisecond)
	defer t.Stop()
	for {
		select {
		case <-sn.done:
			sn.leaveLobby()
			sn.be.Close()
			return
		case f := <-sn.cmds:
			f()
		case <-t.C:
			sn.frame()
		}
	}
}

func (sn *SteamNet) Stop() {
	select {
	case <-sn.done:
	default:
		close(sn.done)
	}
}

func (sn *SteamNet) do(f func()) {
	select {
	case sn.cmds <- f:
	case <-sn.done:
	}
}

func (sn *SteamNet) frame() {
	evs, pkts := sn.be.Poll()
	for _, ev := range evs {
		sn.handle(ev)
	}
	for _, p := range pkts {
		sn.incoming(p)
	}
	// saida (respostas do servidor local / pacotes da ponte)
	for i := 0; i < 256; i++ {
		select {
		case p := <-sn.out:
			sn.be.Send(p.peer, p.data)
		default:
			i = 256
		}
	}
	now := time.Now()
	sn.mu.Lock()
	listing := sn.listing
	sn.mu.Unlock()
	if listing && now.Sub(sn.lastList) > 4*time.Second {
		sn.lastList = now
		sn.be.RequestLobbyList()
	}
	if now.Sub(sn.lastFrnd) > 5*time.Second {
		sn.lastFrnd = now
		fr := sn.be.Friends()
		sort.Slice(fr, func(i, j int) bool {
			if fr[i].InMod != fr[j].InMod {
				return fr[i].InMod
			}
			if fr[i].Online != fr[j].Online {
				return fr[i].Online
			}
			return strings.ToLower(fr[i].Name) < strings.ToLower(fr[j].Name)
		})
		sn.mu.Lock()
		sn.friends = fr
		sn.mu.Unlock()
		sn.writeFriends(fr)
	}
	if sn.hosting && sn.curLobby != 0 && now.Sub(sn.lastData) > 3*time.Second {
		sn.lastData = now
		sn.updateLobbyData()
	}
	if sn.joining != 0 && now.Sub(sn.joinSince) > 20*time.Second {
		sn.joining = 0
		if sn.onFail != nil {
			sn.onFail("A sala da Steam não respondeu (o host fechou?).")
		}
	}
}

func (sn *SteamNet) handle(ev steamEvent) {
	switch ev.kind {
	case evLobbyCreated:
		if !sn.hosting {
			if ev.ok {
				sn.be.LeaveLobby(ev.lobby) // a sala ja foi fechada enquanto a Steam criava
			}
			return
		}
		if !ev.ok {
			sn.logf("Steam: não consegui criar a sala na Steam (a sala continua pela rede local/IP).")
			return
		}
		sn.setLobby(ev.lobby)
		sn.updateLobbyData()
		sn.logf("Steam: sala publicada na Steam (amigos podem entrar pela lista ou por convite).")
	case evLobbyList:
		var rooms []RoomInfo
		me := sn.be.MyID()
		for _, id := range ev.lobbies {
			if sn.be.GetLobbyData(id, steamLobbyKey) != "1" {
				continue
			}
			if sn.be.LobbyOwner(id) == me {
				continue // a minha propria sala
			}
			max, _ := strconv.Atoi(sn.be.GetLobbyData(id, "max"))
			if max <= 0 {
				max = 8
			}
			rooms = append(rooms, RoomInfo{
				IP: "steam:" + strconv.FormatUint(id, 10), Port: 0,
				Room:    Sanitize(sn.be.GetLobbyData(id, "room"), 32),
				Host:    Sanitize(sn.be.GetLobbyData(id, "host"), MaxNameLen),
				Players: sn.be.LobbyMembers(id), Max: max,
				Private: sn.be.GetLobbyData(id, "priv") == "1",
				Chapter: Sanitize(sn.be.GetLobbyData(id, "chapter"), MaxChapLen),
				Started: sn.be.GetLobbyData(id, "started") == "1",
				Seen:    time.Now(),
			})
		}
		sn.mu.Lock()
		sn.lobbies = rooms
		sn.mu.Unlock()
	case evLobbyEntered:
		if sn.hosting || ev.lobby != sn.joining {
			return
		}
		sn.joining = 0
		if !ev.ok {
			if sn.onFail != nil {
				sn.onFail("A Steam não deixou entrar na sala (cheia ou fechada).")
			}
			return
		}
		sn.setLobby(ev.lobby)
		sn.owner = sn.be.LobbyOwner(ev.lobby)
		if err := sn.openLocal(); err != nil {
			if sn.onFail != nil {
				sn.onFail("Não consegui abrir a ponte local: " + err.Error())
			}
			return
		}
		sn.logf("Steam: entrou na sala; conectando ao host pela Steam.")
		if sn.onReady != nil {
			sn.onReady(sn.local.LocalAddr().String())
		}
	case evJoinRequested:
		// o amigo convidou e voce clicou "Entrar" no chat da Steam
		name := ""
		for _, f := range sn.friendsCopy() {
			if f.ID == ev.friend {
				name = f.Name
			}
		}
		sn.logf("Steam: convite aceito (de %s).", name)
		if sn.onInvite != nil {
			sn.onInvite(ev.lobby, name)
		}
	case evSessionRequest:
		if sn.hosting || ev.friend == sn.owner {
			sn.be.Accept(ev.friend)
		}
	}
}

// incoming: pacote que chegou pela Steam.
func (sn *SteamNet) incoming(p steamPacket) {
	if sn.hosting {
		c := sn.peers[p.peer]
		if c == nil {
			addr := &net.UDPAddr{IP: net.IPv4(127, 0, 0, 1), Port: sn.hostPort}
			var err error
			c, err = net.DialUDP("udp4", nil, addr)
			if err != nil {
				return
			}
			sn.peers[p.peer] = c
			peer := p.peer
			go func() {
				buf := make([]byte, 8192)
				for {
					n, err := c.Read(buf)
					if err != nil {
						return
					}
					d := append([]byte(nil), buf[:n]...)
					select {
					case sn.out <- steamPacket{peer: peer, data: d}:
					default:
					}
				}
			}()
		}
		data := p.data
		// convidado pela Steam entra na sala privada sem precisar do codigo
		if sn.invited[p.peer] && sn.srv != nil && sn.srv.Code != "" {
			data = withCode(data, sn.srv.Code)
		}
		c.Write(data)
		return
	}
	if p.peer == sn.owner && sn.local != nil && sn.bridgeTo != nil {
		sn.local.WriteToUDP(p.data, sn.bridgeTo)
	}
}

// withCode troca o codigo num pedido de entrada (PMP1|H|sala|nome|codigo).
func withCode(data []byte, code string) []byte {
	s := string(data)
	if !strings.HasPrefix(s, Magic+"|H|") {
		return data
	}
	f := strings.Split(s, "|")
	if len(f) < 4 {
		return data
	}
	return []byte(strings.Join(append(f[:4], code), "|"))
}

func (sn *SteamNet) openLocal() error {
	if sn.local != nil {
		sn.local.Close()
	}
	c, err := net.ListenUDP("udp4", &net.UDPAddr{IP: net.IPv4(127, 0, 0, 1), Port: 0})
	if err != nil {
		return err
	}
	sn.local, sn.bridgeTo = c, nil
	owner := sn.owner
	go func() {
		buf := make([]byte, 8192)
		for {
			n, from, err := c.ReadFromUDP(buf)
			if err != nil {
				return
			}
			d := append([]byte(nil), buf[:n]...)
			sn.do(func() {
				if sn.local == c {
					sn.bridgeTo = from
				}
			})
			select {
			case sn.out <- steamPacket{peer: owner, data: d}:
			default:
			}
		}
	}()
	return nil
}

func (sn *SteamNet) updateLobbyData() {
	id := sn.curLobby
	if id == 0 || sn.srv == nil {
		return
	}
	priv, started := "0", "0"
	if sn.srv.Code != "" {
		priv = "1"
	}
	if sn.srv.Started() {
		started = "1"
	}
	chapter := NoLevel
	if sn.chapterFn != nil {
		chapter = sn.chapterFn()
	}
	for k, v := range map[string]string{steamLobbyKey: "1", "room": sn.room, "host": sn.hostName, "priv": priv,
		"started": started, "chapter": chapter, "max": strconv.Itoa(sn.srv.MaxPerRoom), "ver": appVersion} {
		sn.be.SetLobbyData(id, k, v)
	}
}

func (sn *SteamNet) leaveLobby() {
	if sn.curLobby != 0 {
		sn.be.LeaveLobby(sn.curLobby)
	}
	sn.setLobby(0)
	sn.owner, sn.joining = 0, 0
	for id, c := range sn.peers {
		c.Close()
		delete(sn.peers, id)
	}
	if sn.local != nil {
		sn.local.Close()
		sn.local = nil
	}
	sn.hosting, sn.srv = false, nil
	sn.invited = map[uint64]bool{}
}

// ---- chamadas do Service (de qualquer goroutine) ----

// HostLobby publica a sala (que ja esta rodando na porta local) na Steam.
func (sn *SteamNet) HostLobby(srv *Server, port int, room, host string, chapter func() string) {
	sn.do(func() {
		sn.leaveLobby()
		sn.hosting, sn.srv, sn.hostPort, sn.room, sn.hostName = true, srv, port, room, host
		sn.chapterFn = chapter
		sn.be.CreateLobby(srv.MaxPerRoom)
	})
}

// JoinLobby entra numa sala da Steam; onReady recebe o endereco local para a ponte (Bridge).
func (sn *SteamNet) JoinLobby(lobby uint64, onReady func(addr string), onFail func(msg string)) {
	sn.do(func() {
		sn.leaveLobby()
		sn.joining, sn.joinSince = lobby, time.Now()
		sn.onReady, sn.onFail = onReady, onFail
		sn.be.JoinLobby(lobby)
	})
}

func (sn *SteamNet) Leave() { sn.do(sn.leaveLobby) }

// Invite manda o convite da Steam para um amigo (precisa estar numa sala).
func (sn *SteamNet) Invite(friend uint64, done func(ok bool, msg string)) {
	sn.do(func() {
		if sn.curLobby == 0 {
			done(false, "Crie ou entre numa sala antes de convidar.")
			return
		}
		sn.invited[friend] = true
		ok := sn.be.Invite(sn.curLobby, friend)
		if ok {
			done(true, "")
		} else {
			done(false, "A Steam recusou o convite.")
		}
	})
}

func (sn *SteamNet) SetListing(on bool) {
	sn.mu.Lock()
	sn.listing = on
	sn.mu.Unlock()
}

func (sn *SteamNet) Lobbies() []RoomInfo {
	sn.mu.Lock()
	defer sn.mu.Unlock()
	out := make([]RoomInfo, 0, len(sn.lobbies))
	for _, r := range sn.lobbies {
		if time.Since(r.Seen) < 15*time.Second {
			out = append(out, r)
		}
	}
	return out
}

func (sn *SteamNet) friendsCopy() []SteamFriend {
	sn.mu.Lock()
	defer sn.mu.Unlock()
	return append([]SteamFriend(nil), sn.friends...)
}

func (sn *SteamNet) InLobby() bool {
	sn.mu.Lock()
	defer sn.mu.Unlock()
	return sn.lobbyID != 0
}

func (sn *SteamNet) Name() string { return sn.myName }

// friends.txt: id|nome|online(0/1)|com o PoppyMP aberto(0/1)
func (sn *SteamNet) writeFriends(fr []SteamFriend) {
	var b strings.Builder
	fmt.Fprintf(&b, "%s %d\n", Magic, time.Now().UnixNano()/1e6)
	n := 0
	for _, f := range fr {
		if !f.Online || n >= 40 {
			continue
		}
		on, in := "1", "0"
		if f.InMod {
			in = "1"
		}
		fmt.Fprintf(&b, "%d|%s|%s|%s\n", f.ID, Sanitize(f.Name, 24), on, in)
		n++
	}
	b.WriteString("END\n")
	writeFileSwap(filepath.Join(sn.ipcDir, "friends.txt"), b.String())
}

// steamDLLCandidates: a steam_api64.dll que ja vem com os capitulos do jogo.
func steamDLLCandidates(ipcDir string) []string {
	var out []string
	if p := os.Getenv("POPPYMP_STEAM_DLL"); p != "" {
		out = append(out, p)
	}
	out = append(out, filepath.Join(ipcDir, "steam_api64.dll"))
	for _, root := range gameDirs(steamLibraries()) {
		var found []string
		filepath.WalkDir(root, func(path string, d os.DirEntry, err error) error {
			if err != nil {
				return nil
			}
			depth := strings.Count(strings.TrimPrefix(path, root), string(filepath.Separator))
			if d.IsDir() {
				low := strings.ToLower(d.Name())
				if depth > 9 || low == "content" || low == "paks" || low == "mods" || low == "ue4ss" {
					return filepath.SkipDir
				}
				return nil
			}
			if strings.EqualFold(d.Name(), "steam_api64.dll") {
				found = append(found, path)
			}
			return nil
		})
		// as do motor (Engine\...\Steamv15x) primeiro: tem o SteamAPI_Init classico;
		// a do PlaytimeLauncher (mais nova) serve para quem so tem os capitulos 3/4
		sort.SliceStable(found, func(i, j int) bool {
			ei := strings.Contains(strings.ToLower(found[i]), `steamworks`)
			ej := strings.Contains(strings.ToLower(found[j]), `steamworks`)
			return ei && !ej
		})
		out = append(out, found...)
	}
	return out
}

func lockThread()   { runtime.LockOSThread() }
func unlockThread() { runtime.UnlockOSThread() }

func (sn *SteamNet) setLobby(id uint64) {
	sn.curLobby = id
	sn.mu.Lock()
	sn.lobbyID = id
	sn.mu.Unlock()
}
