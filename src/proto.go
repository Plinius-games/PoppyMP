package main

import (
	"fmt"
	"regexp"
	"strconv"
	"strings"
)

// Protocolo de rede (UDP, texto):
//
//	cliente -> servidor
//	  PMP1|H|sala|nome                                   pedido de entrada
//	  PMP1|S|id|capitulo|mapa|x|y|z|yaw|pitch|vel|flags  estado do jogador (20x por segundo)
//	  PMP1|B|id                                          saida
//	servidor -> cliente
//	  PMP1|W|id                                          bem-vindo
//	  PMP1|F|motivo                                      recusado
//	  PMP1|R                                             "nao te conheco, mande H de novo"
//	  PMP1|P|id,nome,capitulo,mapa,x,y,z,yaw,pitch,vel,flags;...   os outros jogadores da sala
//
// Todos os numeros sao inteiros (cm, decimos de grau, cm/s) para nao depender
// de ponto ou virgula decimal.
const (
	Magic       = "PMP1"
	DefaultPort = 47777
	DefaultRoom = "poppy"
	MaxNameLen  = 16
	MaxChapLen  = 32
	MaxLevelLen = 48
	NoLevel     = "-"
)

// State e a posicao de um jogador dentro de um capitulo/mapa.
type State struct {
	Chapter string
	Level   string
	X, Y, Z int
	Yaw     int // decimos de grau
	Pitch   int // decimos de grau
	Speed   int // cm/s
	Flags   int
}

// Player e um jogador remoto visto pelo cliente.
type Player struct {
	ID   int
	Name string
	State
}

var unsafeChars = regexp.MustCompile(`[^A-Za-z0-9_\-]`)

// Sanitize deixa apenas letras, numeros, _ e - (o protocolo usa | , ; e espacos como separadores).
func Sanitize(s string, max int) string {
	s = unsafeChars.ReplaceAllString(strings.TrimSpace(s), "_")
	if len(s) > max {
		s = s[:max]
	}
	if s == "" {
		s = "_"
	}
	return s
}

func clampInt(v int) int {
	const lim = 2000000000
	if v > lim {
		return lim
	}
	if v < -lim {
		return -lim
	}
	return v
}

// parseInts converte campos de texto em inteiros. Aceita tambem "12.5" ou "12,5".
func parseInts(fields []string) ([]int, error) {
	out := make([]int, len(fields))
	for i, f := range fields {
		f = strings.TrimSpace(f)
		n, err := strconv.Atoi(f)
		if err != nil {
			fl, err2 := strconv.ParseFloat(strings.Replace(f, ",", ".", 1), 64)
			if err2 != nil || fl != fl {
				return nil, fmt.Errorf("numero invalido %q", f)
			}
			if fl > 2e9 {
				fl = 2e9
			}
			if fl < -2e9 {
				fl = -2e9
			}
			n = int(fl)
		}
		out[i] = clampInt(n)
	}
	return out, nil
}

func stateFromFields(chapter, level string, nums []string) (State, error) {
	if len(nums) < 7 {
		return State{}, fmt.Errorf("campos insuficientes")
	}
	v, err := parseInts(nums[:7])
	if err != nil {
		return State{}, err
	}
	return State{
		Chapter: Sanitize(chapter, MaxChapLen),
		Level:   Sanitize(level, MaxLevelLen),
		X:       v[0], Y: v[1], Z: v[2],
		Yaw: v[3], Pitch: v[4], Speed: v[5], Flags: v[6],
	}, nil
}

func (s State) fields(sep string) string {
	return strings.Join([]string{
		s.Chapter, s.Level,
		strconv.Itoa(s.X), strconv.Itoa(s.Y), strconv.Itoa(s.Z),
		strconv.Itoa(s.Yaw), strconv.Itoa(s.Pitch), strconv.Itoa(s.Speed), strconv.Itoa(s.Flags),
	}, sep)
}

func encodeHello(room, name string, code ...string) []byte {
	msg := Magic + "|H|" + Sanitize(room, 32) + "|" + Sanitize(name, MaxNameLen)
	if len(code) > 0 && code[0] != "" {
		msg += "|" + Sanitize(code[0], 16)
	}
	return []byte(msg)
}

var unsafeMapPath = regexp.MustCompile(`[^A-Za-z0-9_\-/.]`)

// SanitizeMap: nome ou caminho de mapa (/Game/.../Mapa), sem separadores do protocolo.
func SanitizeMap(s string) string {
	s = unsafeMapPath.ReplaceAllString(strings.TrimSpace(s), "_")
	if len(s) > 1200 { // (a sequencia de cliques do menu do jogo tem nomes compridos)
		s = s[:1200]
	}
	if s == "" {
		s = "_"
	}
	return s
}

// PMP1|G|seq|capitulo|mapa : o host apertou INICIAR (todos carregam o mesmo mapa)
func encodeStart(seq int, chapter, level string) []byte {
	return []byte(Magic + "|G|" + strconv.Itoa(seq) + "|" + Sanitize(chapter, MaxChapLen) + "|" + SanitizeMap(level))
}

func encodeState(id int, s State) []byte {
	return []byte(Magic + "|S|" + strconv.Itoa(id) + "|" + s.fields("|"))
}

func encodeBye(id int) []byte {
	return []byte(Magic + "|B|" + strconv.Itoa(id))
}

func encodePlayers(players []Player) []byte {
	parts := make([]string, 0, len(players))
	for _, p := range players {
		parts = append(parts, strconv.Itoa(p.ID)+","+p.Name+","+p.State.fields(","))
	}
	return []byte(Magic + "|P|" + strings.Join(parts, ";"))
}

func decodePlayers(payload string) []Player {
	var out []Player
	if payload == "" {
		return out
	}
	for _, item := range strings.Split(payload, ";") {
		f := strings.Split(item, ",")
		if len(f) < 11 {
			continue
		}
		id, err := strconv.Atoi(f[0])
		if err != nil {
			continue
		}
		st, err := stateFromFields(f[2], f[3], f[4:11])
		if err != nil {
			continue
		}
		out = append(out, Player{ID: id, Name: Sanitize(f[1], MaxNameLen), State: st})
	}
	return out
}

// splitMsg separa "PMP1|T|resto" em (tipo, resto).
func splitMsg(data []byte) (kind string, rest string, ok bool) {
	s := string(data)
	if !strings.HasPrefix(s, Magic+"|") {
		return "", "", false
	}
	s = s[len(Magic)+1:]
	if s == "" {
		return "", "", false
	}
	if i := strings.IndexByte(s, '|'); i >= 0 {
		return s[:i], s[i+1:], true
	}
	return s, "", true
}

var chapterDigits = regexp.MustCompile(`(?i)(?:chapter|ch)_?(\d+)`)

// ChapterLabel traduz o nome da pasta do projeto para um nome amigavel.
func ChapterLabel(project string) string {
	switch strings.ToLower(project) {
	case "poppy_playtime":
		return "Chapter 1"
	case "playtime_prototype4":
		return "Chapter 2"
	case "playtime_chapter3":
		return "Chapter 3"
	case "ch4_pro":
		return "Chapter 4"
	case "ch5_pro":
		return "Chapter 5"
	case "-", "", "_":
		return "fora do jogo"
	}
	if m := chapterDigits.FindStringSubmatch(project); m != nil {
		return "Chapter " + m[1]
	}
	return project
}

// ---- Mundo: posicao dos NPCs (monstros) ----
//
//	cliente -> servidor  PMP1|N|id|capitulo|mapa|payload
//	servidor -> clientes PMP1|M|de|capitulo|mapa|payload
//
// payload: "nome,x,y,z,yaw,pitch,roll,vel;nome2,..." (inteiros; yaw/pitch/roll em decimos de grau)
const MaxNPCPayload = 1300

var unsafePayload = regexp.MustCompile(`[^A-Za-z0-9_\-.,;:=]`)

func SanitizePayload(p string) string {
	p = unsafePayload.ReplaceAllString(p, "")
	if len(p) > MaxNPCPayload {
		p = p[:MaxNPCPayload]
		if i := strings.LastIndexByte(p, ';'); i > 0 {
			p = p[:i]
		}
	}
	return p
}

// Canais do mundo: N = monstros (relay M), W = portas/checkpoint (relay X).
// N: monstros, W: portas/caixas, E: maos da GrabPack e morte, T: progresso (tags, puzzles, itens)
var relayKind = map[string]string{"N": "M", "W": "X", "E": "Y", "T": "U"}

func encodeChan(kind string, id int, chapter, level, payload string) []byte {
	return []byte(Magic + "|" + kind + "|" + strconv.Itoa(id) + "|" + Sanitize(chapter, MaxChapLen) + "|" + Sanitize(level, MaxLevelLen) + "|" + SanitizePayload(payload))
}

func encodeRelay(kind string, from int, chapter, level, payload string) []byte {
	return []byte(Magic + "|" + kind + "|" + strconv.Itoa(from) + "|" + chapter + "|" + level + "|" + payload)
}

func encodeNPC(id int, chapter, level, payload string) []byte {
	return encodeChan("N", id, chapter, level, payload)
}
