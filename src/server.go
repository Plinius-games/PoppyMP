package main

import (
	"context"
	"net"
	"sort"
	"strconv"
	"strings"
	"sync"
	"time"
)

type srvClient struct {
	id    int
	name  string
	room  string
	addr  *net.UDPAddr
	state State
	last  time.Time
}

// Server e o servidor de sala: recebe a posicao de cada jogador e
// repassa para os outros jogadores da mesma sala.
type Server struct {
	MaxPerRoom int
	Timeout    time.Duration
	TickRate   time.Duration
	Logf       func(format string, args ...any)

	// sala do host (para a lista de salas) e codigo de sala privada ("" = publica)
	Code     string
	RoomName string
	HostName string

	startSeq   int
	startCh    string
	startLv    string
	startTicks int

	conn    *net.UDPConn
	mu      sync.Mutex
	clients map[string]*srvClient // chave: ip:porta
	nextID  int
}

func NewServer(logf func(string, ...any)) *Server {
	if logf == nil {
		logf = func(string, ...any) {}
	}
	return &Server{
		MaxPerRoom: 8,
		Timeout:    20 * time.Second, // Wi-Fi que engasga / PC carregando o mapa: nao derruba da sala
		TickRate:   50 * time.Millisecond,
		Logf:       logf,
		clients:    map[string]*srvClient{},
		nextID:     1,
	}
}

// Listen abre a porta UDP. Use porta 0 para escolher uma porta livre (testes).
func (s *Server) Listen(port int) (int, error) {
	conn, err := net.ListenUDP("udp4", &net.UDPAddr{Port: port})
	if err != nil {
		return 0, err
	}
	s.conn = conn
	return conn.LocalAddr().(*net.UDPAddr).Port, nil
}

// Run bloqueia ate o contexto ser cancelado.
func (s *Server) Run(ctx context.Context) {
	done := make(chan struct{})
	go func() {
		defer close(done)
		buf := make([]byte, 4096)
		for {
			n, addr, err := s.conn.ReadFromUDP(buf)
			if err != nil {
				return
			}
			s.handle(buf[:n], addr)
		}
	}()

	ticker := time.NewTicker(s.TickRate)
	defer ticker.Stop()
	for {
		select {
		case <-ctx.Done():
			s.conn.Close()
			<-done
			return
		case <-ticker.C:
			s.broadcast()
		}
	}
}

func (s *Server) send(addr *net.UDPAddr, data []byte) {
	s.conn.WriteToUDP(data, addr)
}

func (s *Server) roomCount(room string) int {
	n := 0
	for _, c := range s.clients {
		if c.room == room {
			n++
		}
	}
	return n
}

func (s *Server) handle(data []byte, addr *net.UDPAddr) {
	kind, rest, ok := splitMsg(data)
	if !ok {
		return
	}
	key := addr.String()
	s.mu.Lock()
	defer s.mu.Unlock()

	switch kind {
	case "H":
		f := strings.Split(rest, "|")
		if len(f) < 2 {
			return
		}
		room, name := Sanitize(f[0], 32), Sanitize(f[1], MaxNameLen)
		if s.RoomName != "" {
			room = Sanitize(s.RoomName, 32) // um servidor = uma sala (quem entra pelo IP nao precisa saber o nome)
		}
		code := ""
		if len(f) >= 3 {
			code = Sanitize(f[2], 16)
		}
		c := s.clients[key]
		if c == nil && s.Code != "" && !strings.EqualFold(code, s.Code) {
			s.send(addr, []byte(Magic+"|F|codigo da sala errado"))
			return
		}
		if c == nil {
			if s.roomCount(room) >= s.MaxPerRoom {
				s.send(addr, []byte(Magic+"|F|sala cheia"))
				return
			}
			c = &srvClient{id: s.nextID, addr: addr, state: State{Chapter: NoLevel, Level: NoLevel}}
			s.nextID++
			s.clients[key] = c
			s.Logf("%s joined room %q (player #%d, %s)", name, room, c.id, key)
		}
		c.name, c.room, c.last = name, room, time.Now()
		s.send(addr, []byte(Magic+"|W|"+strconv.Itoa(c.id)))
		if s.startSeq > 0 {
			s.send(addr, encodeStart(s.startSeq, s.startCh, s.startLv))
		}

	case "S":
		f := strings.Split(rest, "|")
		c := s.clients[key]
		if c == nil || len(f) < 10 || f[0] != strconv.Itoa(c.id) {
			s.send(addr, []byte(Magic+"|R"))
			return
		}
		st, err := stateFromFields(f[1], f[2], f[3:10])
		if err != nil {
			return
		}
		c.state, c.last = st, time.Now()

	case "N", "W", "E", "T":
		f := strings.SplitN(rest, "|", 4)
		c := s.clients[key]
		if c == nil || len(f) < 4 || f[0] != strconv.Itoa(c.id) {
			return
		}
		c.last = time.Now()
		msg := encodeRelay(relayKind[kind], c.id, Sanitize(f[1], MaxChapLen), Sanitize(f[2], MaxLevelLen), SanitizePayload(f[3]))
		for _, o := range s.clients {
			if o.room == c.room && o.id != c.id {
				s.send(o.addr, msg)
			}
		}

	case "B":
		if c := s.clients[key]; c != nil {
			s.Logf("%s left room %q", c.name, c.room)
			delete(s.clients, key)
		}
	}
}

func (s *Server) broadcast() {
	s.mu.Lock()
	defer s.mu.Unlock()

	now := time.Now()
	for key, c := range s.clients {
		if now.Sub(c.last) > s.Timeout {
			s.Logf("%s dropped from room %q (no answer)", c.name, c.room)
			delete(s.clients, key)
		}
	}

	// partida iniciada: repete o aviso de vez em quando (UDP pode perder pacote)
	if s.startSeq > 0 {
		s.startTicks++
		// (so nos primeiros ~45 s: quem entrar muito depois nao recebe um "novo jogo" velho)
		if s.startTicks%40 == 1 && s.startTicks < 900 {
			msg := encodeStart(s.startSeq, s.startCh, s.startLv)
			for _, c := range s.clients {
				s.send(c.addr, msg)
			}
		}
	}

	rooms := map[string][]*srvClient{}
	for _, c := range s.clients {
		rooms[c.room] = append(rooms[c.room], c)
	}
	for _, members := range rooms {
		sort.Slice(members, func(i, j int) bool { return members[i].id < members[j].id })
		for _, me := range members {
			others := make([]Player, 0, len(members)-1)
			for _, o := range members {
				if o.id != me.id {
					others = append(others, Player{ID: o.id, Name: o.name, State: o.state})
				}
			}
			s.send(me.addr, encodePlayers(others))
		}
	}
}

// PlayerCount devolve quantos jogadores estao conectados (todas as salas).
func (s *Server) PlayerCount() int {
	s.mu.Lock()
	defer s.mu.Unlock()
	return len(s.clients)
}

// Start avisa todos da sala que o host apertou INICIAR: todos carregam o mesmo mapa.
func (s *Server) Start(chapter, level string) int {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.startSeq++
	s.startCh, s.startLv, s.startTicks = Sanitize(chapter, MaxChapLen), SanitizeMap(level), 0
	msg := encodeStart(s.startSeq, s.startCh, s.startLv)
	for _, c := range s.clients {
		s.send(c.addr, msg)
	}
	return s.startSeq
}

// Started diz se o host ja apertou INICIAR.
func (s *Server) Started() bool {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.startSeq > 0
}
