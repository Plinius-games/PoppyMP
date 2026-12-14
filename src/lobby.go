package main

import (
	"context"
	"fmt"
	"net"
	"os"
	"sort"
	"strconv"
	"strings"
	"sync"
	"time"
)

// Lista de salas (sem digitar IP).
//
// Quem cria a sala responde a perguntas na porta UDP DiscoveryPort:
//
//	pergunta: PMP1|Q
//	resposta: PMP1|A|sala|host|jogadores|max|privada(0/1)|capitulo|porta|iniciada(0/1)|versao
//
// Quem procura manda a pergunta para o broadcast de cada rede do PC (rede de casa,
// Radmin VPN, ZeroTier, Hamachi...) e para 127.0.0.1 (duas janelas no mesmo PC).
// O resultado vai para rooms.txt (para o menu do jogo):
//
//	PMP1 seq
//	ip|porta|sala|host|jogadores|max|privada|capitulo|iniciada
//	END
const DiscoveryPort = 47778

func discoveryPort() int {
	if p, err := strconv.Atoi(os.Getenv("POPPYMP_DISC_PORT")); err == nil && p > 0 {
		return p
	}
	return DiscoveryPort
}

// RoomInfo e uma sala encontrada na rede.
type RoomInfo struct {
	IP, Room, Host, Chapter string
	Port, Players, Max      int
	Private, Started        bool
	Seen                    time.Time
}

func (r RoomInfo) line() string {
	b := func(v bool) string {
		if v {
			return "1"
		}
		return "0"
	}
	return strings.Join([]string{r.IP, strconv.Itoa(r.Port), r.Room, r.Host, strconv.Itoa(r.Players),
		strconv.Itoa(r.Max), b(r.Private), r.Chapter, b(r.Started)}, "|")
}

func parseAnswer(data []byte, from *net.UDPAddr) (RoomInfo, bool) {
	kind, rest, ok := splitMsg(data)
	if !ok || kind != "A" {
		return RoomInfo{}, false
	}
	f := strings.Split(rest, "|")
	if len(f) < 8 {
		return RoomInfo{}, false
	}
	players, _ := strconv.Atoi(f[2])
	max, _ := strconv.Atoi(f[3])
	port, err := strconv.Atoi(f[6])
	if err != nil || port <= 0 {
		return RoomInfo{}, false
	}
	return RoomInfo{
		IP: from.IP.String(), Port: port,
		Room: Sanitize(f[0], 32), Host: Sanitize(f[1], MaxNameLen),
		Players: players, Max: max, Private: f[4] == "1",
		Chapter: Sanitize(f[5], MaxChapLen), Started: f[7] == "1", Seen: time.Now(),
	}, true
}

// runDiscoveryResponder responde "quem tem sala?" enquanto este PC for o host.
func runDiscoveryResponder(ctx context.Context, srv *Server, port int, chapter func() string, logf func(string, ...any)) {
	conn, err := net.ListenUDP("udp4", &net.UDPAddr{Port: discoveryPort()})
	if err != nil {
		logf("lista de salas: não consegui abrir a porta %d (%v); os amigos podem entrar pelo IP", discoveryPort(), err)
		return
	}
	go func() {
		<-ctx.Done()
		conn.Close()
	}()
	buf := make([]byte, 512)
	for {
		n, addr, err := conn.ReadFromUDP(buf)
		if err != nil {
			return
		}
		kind, _, ok := splitMsg(buf[:n])
		if !ok || kind != "Q" {
			continue
		}
		priv := "0"
		if srv.Code != "" {
			priv = "1"
		}
		started := "0"
		if srv.Started() {
			started = "1"
		}
		ans := strings.Join([]string{Magic, "A", Sanitize(srv.RoomName, 32), Sanitize(srv.HostName, MaxNameLen),
			strconv.Itoa(srv.PlayerCount()), strconv.Itoa(srv.MaxPerRoom), priv, Sanitize(chapter(), MaxChapLen),
			strconv.Itoa(port), started, appVersion}, "|")
		conn.WriteToUDP([]byte(ans), addr)
	}
}

// broadcastTargets: broadcast de cada rede ligada + 255.255.255.255 + o proprio PC.
func broadcastTargets(port int) []*net.UDPAddr {
	seen := map[string]bool{}
	var out []*net.UDPAddr
	add := func(ip net.IP) {
		k := ip.String()
		if !seen[k] {
			seen[k] = true
			out = append(out, &net.UDPAddr{IP: ip, Port: port})
		}
	}
	add(net.IPv4(127, 0, 0, 1))
	add(net.IPv4bcast)
	ifaces, _ := net.Interfaces()
	for _, ifc := range ifaces {
		if ifc.Flags&net.FlagUp == 0 || ifc.Flags&net.FlagLoopback != 0 {
			continue
		}
		addrs, _ := ifc.Addrs()
		for _, a := range addrs {
			ipn, ok := a.(*net.IPNet)
			if !ok || ipn.IP.To4() == nil {
				continue
			}
			ip4, mask := ipn.IP.To4(), ipn.Mask
			if len(mask) == 16 {
				mask = mask[12:]
			}
			if len(mask) != 4 {
				continue
			}
			bc := make(net.IP, 4)
			for i := 0; i < 4; i++ {
				bc[i] = ip4[i] | ^mask[i]
			}
			add(bc)
		}
	}
	return out
}

// Scanner procura salas de tempos em tempos e grava rooms.txt.
type Scanner struct {
	path  string
	extra func() []RoomInfo // salas da Steam
	mu    sync.Mutex
	rooms map[string]RoomInfo
	seq   int
}

func NewScanner(path string) *Scanner {
	return &Scanner{path: path, rooms: map[string]RoomInfo{}}
}

func (sc *Scanner) Run(ctx context.Context, active func() bool) {
	conn, err := net.ListenUDP("udp4", &net.UDPAddr{Port: 0})
	if err != nil {
		return
	}
	go func() {
		<-ctx.Done()
		conn.Close()
	}()
	go func() {
		buf := make([]byte, 512)
		for {
			n, addr, err := conn.ReadFromUDP(buf)
			if err != nil {
				return
			}
			if r, ok := parseAnswer(buf[:n], addr); ok {
				// o mesmo host respondendo por varias redes (127.0.0.1 e o IP da rede): fica um so
				key := r.Host + "|" + r.Room + "|" + strconv.Itoa(r.Port)
				sc.mu.Lock()
				old, had := sc.rooms[key]
				if had && r.IP == "127.0.0.1" && old.IP != "127.0.0.1" && time.Since(old.Seen) < 4*time.Second {
					old.Seen = r.Seen // prefere o IP da rede (o amigo consegue usar)
					old.Players, old.Started, old.Chapter = r.Players, r.Started, r.Chapter
					sc.rooms[key] = old
				} else {
					sc.rooms[key] = r
				}
				sc.mu.Unlock()
			}
		}
	}()
	t := time.NewTicker(1500 * time.Millisecond)
	defer t.Stop()
	q := []byte(Magic + "|Q")
	for {
		if active() {
			for _, a := range broadcastTargets(discoveryPort()) {
				conn.WriteToUDP(q, a)
			}
		}
		sc.write()
		select {
		case <-ctx.Done():
			return
		case <-t.C:
		}
	}
}

func (sc *Scanner) list() []RoomInfo {
	sc.mu.Lock()
	defer sc.mu.Unlock()
	var out []RoomInfo
	for k, r := range sc.rooms {
		if time.Since(r.Seen) > 6*time.Second {
			delete(sc.rooms, k)
			continue
		}
		out = append(out, r)
	}
	sort.Slice(out, func(i, j int) bool {
		if out[i].Room != out[j].Room {
			return out[i].Room < out[j].Room
		}
		return out[i].Host < out[j].Host
	})
	return out
}

func (sc *Scanner) write() {
	rooms := sc.list()
	if sc.extra != nil {
		rooms = append(rooms, sc.extra()...)
	}
	sc.seq++
	var b strings.Builder
	fmt.Fprintf(&b, "%s %d\n", Magic, sc.seq)
	for _, r := range rooms {
		b.WriteString(r.line() + "\n")
	}
	b.WriteString("END\n")
	writeFileSwap(sc.path, b.String())
}
