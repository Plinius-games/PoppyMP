//go:build windows

package main

import (
	"encoding/binary"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"syscall"
	"unsafe"
)

// Steam de verdade: chama a API "flat" (funcoes C) da steam_api64.dll que vem com o jogo.
// Os retornos e eventos chegam pelo "despacho manual" (ManualDispatch), sem codigo C++.

// numeros dos eventos (callbacks) da Steam
const (
	cbGameLobbyJoinRequested = 333
	cbLobbyEnter             = 504
	cbLobbyMatchList         = 510
	cbLobbyCreated           = 513
	cbAPICallCompleted       = 703
	cbNetMsgSessionRequest   = 1251
)

type winSteam struct {
	dll   *syscall.DLL
	procs map[string]*syscall.Proc
	logf  func(string, ...any)

	user, friends, mm, nm uintptr
	pipe                  uintptr
	me                    uint64
	name                  string
	calls                 map[uint64]int // chamada pendente -> evento esperado
}

func (w *winSteam) proc(name string) *syscall.Proc {
	if p, ok := w.procs[name]; ok {
		return p
	}
	p, err := w.dll.FindProc(name)
	if err != nil {
		p = nil
	}
	w.procs[name] = p
	return p
}

func (w *winSteam) call(name string, args ...uintptr) uintptr {
	p := w.proc(name)
	if p == nil {
		return 0
	}
	r, _, _ := p.Call(args...)
	return r
}

func (w *winSteam) callBool(name string, args ...uintptr) bool {
	return w.call(name, args...)&0xff != 0
}

func cstr(s string) *byte {
	b := append([]byte(s), 0)
	return &b[0]
}

func gostr(p uintptr) string {
	if p == 0 {
		return ""
	}
	var out []byte
	for i := 0; i < 512; i++ {
		c := *(*byte)(unsafe.Pointer(p + uintptr(i)))
		if c == 0 {
			break
		}
		out = append(out, c)
	}
	return string(out)
}

func copyCBytes(p uintptr, n int) []byte {
	if p == 0 || n <= 0 {
		return nil
	}
	return append([]byte(nil), unsafe.Slice((*byte)(unsafe.Pointer(p)), n)...)
}

// accessor: a primeira versao da interface que a dll exporta (ex.: SteamAPI_SteamFriends_v017)
func (w *winSteam) accessor(base string, versions ...string) uintptr {
	for _, v := range versions {
		if p := w.proc(base + v); p != nil {
			r, _, _ := p.Call()
			if r != 0 {
				return r
			}
		}
	}
	return 0
}

func openRealSteam(ipcDir string, logf func(string, ...any)) (steamBackend, error) {
	if logf == nil {
		logf = func(string, ...any) {}
	}
	var dll *syscall.DLL
	var used string
	var lastErr error
	for _, path := range steamDLLCandidates(ipcDir) {
		if _, err := os.Stat(path); err != nil {
			continue
		}
		d, err := syscall.LoadDLL(path)
		if err != nil {
			lastErr = err
			continue
		}
		_, e1 := d.FindProc("SteamAPI_Init")
		_, e2 := d.FindProc("SteamInternal_SteamAPI_Init")
		if e1 != nil && e2 != nil {
			d.Release()
			continue
		}
		dll, used = d, path
		break
	}
	if dll == nil {
		if lastErr != nil {
			return nil, fmt.Errorf("não consegui abrir a biblioteca da Steam do jogo: %v", lastErr)
		}
		return nil, fmt.Errorf("the game's Steam library was not found (install Chapter 1 or 5)")
	}
	// guarda uma copia ao lado do servico (proxima vez abre mais rapido)
	if dst := filepath.Join(ipcDir, "steam_api64.dll"); used != dst {
		if in, err := os.Open(used); err == nil {
			if out, err := os.Create(dst + ".tmp"); err == nil {
				io.Copy(out, in)
				out.Close()
				os.Rename(dst+".tmp", dst)
			}
			in.Close()
		}
	}
	os.Setenv("SteamAppId", steamAppID)
	os.Setenv("SteamGameId", steamAppID)
	os.WriteFile(filepath.Join(ipcDir, "steam_appid.txt"), []byte(steamAppID), 0o644)
	w := &winSteam{dll: dll, procs: map[string]*syscall.Proc{}, logf: logf, calls: map[uint64]int{}}
	ok := false
	if w.proc("SteamAPI_Init") != nil {
		ok = w.callBool("SteamAPI_Init")
	} else {
		// biblioteca nova (1.58+): SteamAPI_Init virou SteamInternal_SteamAPI_Init(versoes, erro)
		vers := []byte("SteamUser023\x00SteamFriends017\x00SteamMatchMaking009\x00SteamNetworkingMessages002\x00SteamNetworkingUtils004\x00\x00")
		var errMsg [1024]byte
		r := w.call("SteamInternal_SteamAPI_Init", uintptr(unsafe.Pointer(&vers[0])), uintptr(unsafe.Pointer(&errMsg[0])))
		ok = int32(r) == 0
		if !ok {
			logf("Steam: %s", gostr(uintptr(unsafe.Pointer(&errMsg[0]))))
		}
	}
	if !ok {
		dll.Release()
		return nil, fmt.Errorf("a Steam não está aberta (ou não deixou conectar)")
	}
	w.call("SteamAPI_ManualDispatch_Init")
	w.pipe = w.call("SteamAPI_GetHSteamPipe")
	w.user = w.accessor("SteamAPI_SteamUser_v", "023", "022", "021", "020")
	w.friends = w.accessor("SteamAPI_SteamFriends_v", "017")
	w.mm = w.accessor("SteamAPI_SteamMatchmaking_v", "009")
	w.nm = w.accessor("SteamAPI_SteamNetworkingMessages_SteamAPI_v", "002")
	if w.user == 0 || w.friends == 0 || w.mm == 0 || w.nm == 0 {
		w.call("SteamAPI_Shutdown")
		dll.Release()
		return nil, fmt.Errorf("versão da biblioteca da Steam sem as partes necessárias")
	}
	if u := w.accessor("SteamAPI_SteamNetworkingUtils_SteamAPI_v", "004", "003"); u != 0 {
		w.call("SteamAPI_ISteamNetworkingUtils_InitRelayNetworkAccess", u)
	}
	w.me = uint64(w.call("SteamAPI_ISteamUser_GetSteamID", w.user))
	w.name = gostr(w.call("SteamAPI_ISteamFriends_GetPersonaName", w.friends))
	logf("Steam: conectado como %s (biblioteca %s).", w.name, used)
	return w, nil
}

func (w *winSteam) MyID() uint64   { return w.me }
func (w *winSteam) MyName() string { return w.name }

func le32(b []byte, o int) uint32 {
	if len(b) < o+4 {
		return 0
	}
	return binary.LittleEndian.Uint32(b[o:])
}
func le64(b []byte, o int) uint64 {
	if len(b) < o+8 {
		return 0
	}
	return binary.LittleEndian.Uint64(b[o:])
}

func (w *winSteam) decode(id int, data []byte) (steamEvent, bool) {
	switch id {
	case cbLobbyCreated: // EResult (4) + pad + uint64 lobby
		return steamEvent{kind: evLobbyCreated, ok: le32(data, 0) == 1, lobby: le64(data, 8)}, true
	case cbLobbyEnter: // uint64 lobby, uint32 perms, bool locked, uint32 response (1 = ok)
		return steamEvent{kind: evLobbyEntered, lobby: le64(data, 0), ok: le32(data, 16) == 1}, true
	case cbLobbyMatchList: // uint32 quantidade
		n := int(le32(data, 0))
		ev := steamEvent{kind: evLobbyList, ok: true}
		for i := 0; i < n && i < 100; i++ {
			ev.lobbies = append(ev.lobbies, uint64(w.call("SteamAPI_ISteamMatchmaking_GetLobbyByIndex", w.mm, uintptr(i))))
		}
		return ev, true
	case cbGameLobbyJoinRequested: // CSteamID lobby, CSteamID amigo
		return steamEvent{kind: evJoinRequested, lobby: le64(data, 0), friend: le64(data, 8)}, true
	case cbNetMsgSessionRequest: // SteamNetworkingIdentity: tipo (16 = SteamID) + tamanho + id
		if le32(data, 0) == 16 {
			return steamEvent{kind: evSessionRequest, friend: le64(data, 8)}, true
		}
	}
	return steamEvent{}, false
}

func (w *winSteam) Poll() ([]steamEvent, []steamPacket) {
	var evs []steamEvent
	w.call("SteamAPI_ManualDispatch_RunFrame", w.pipe)
	var msg [24]byte // CallbackMsg_t: user(4) id(4) param(8) size(4)
	for i := 0; i < 64; i++ {
		if !w.callBool("SteamAPI_ManualDispatch_GetNextCallback", w.pipe, uintptr(unsafe.Pointer(&msg[0]))) {
			break
		}
		id := int(int32(binary.LittleEndian.Uint32(msg[4:])))
		param := uintptr(binary.LittleEndian.Uint64(msg[8:]))
		size := int(int32(binary.LittleEndian.Uint32(msg[16:])))
		data := copyCBytes(param, size)
		if id == cbAPICallCompleted {
			h := le64(data, 0)
			cid := int(int32(le32(data, 8)))
			n := int(le32(data, 12))
			if n > 0 && n < 4096 {
				buf := make([]byte, n)
				var failed byte
				if w.callBool("SteamAPI_ManualDispatch_GetAPICallResult", w.pipe, uintptr(h), uintptr(unsafe.Pointer(&buf[0])),
					uintptr(n), uintptr(cid), uintptr(unsafe.Pointer(&failed))) && failed == 0 {
					if ev, ok := w.decode(cid, buf); ok {
						evs = append(evs, ev)
					}
				} else if cid == cbLobbyCreated {
					evs = append(evs, steamEvent{kind: evLobbyCreated, ok: false})
				}
			}
			delete(w.calls, h)
		} else if ev, ok := w.decode(id, data); ok {
			// (LobbyEnter tambem chega como evento comum; o SteamNet ignora repetidos)
			evs = append(evs, ev)
		}
		w.call("SteamAPI_ManualDispatch_FreeLastCallback", w.pipe)
	}
	// mensagens do jogo (canal 0)
	var pkts []steamPacket
	var ptrs [64]uintptr
	n := int(int32(w.call("SteamAPI_ISteamNetworkingMessages_ReceiveMessagesOnChannel", w.nm, 0,
		uintptr(unsafe.Pointer(&ptrs[0])), uintptr(len(ptrs)))))
	for i := 0; i < n && i < len(ptrs); i++ {
		p := ptrs[i]
		if p == 0 {
			continue
		}
		dataPtr := *(*uintptr)(unsafe.Pointer(p))
		size := int(*(*int32)(unsafe.Pointer(p + 8)))
		idType := *(*int32)(unsafe.Pointer(p + 16))
		from := *(*uint64)(unsafe.Pointer(p + 24))
		if idType == 16 && size > 0 && size < 65536 {
			pkts = append(pkts, steamPacket{peer: from, data: copyCBytes(dataPtr, size)})
		}
		w.call("SteamAPI_SteamNetworkingMessage_t_Release", p)
	}
	return evs, pkts
}

func (w *winSteam) identity(id uint64) *[136]byte {
	var ident [136]byte
	w.call("SteamAPI_SteamNetworkingIdentity_SetSteamID64", uintptr(unsafe.Pointer(&ident[0])), uintptr(id))
	return &ident
}

func (w *winSteam) CreateLobby(max int) {
	h := uint64(w.call("SteamAPI_ISteamMatchmaking_CreateLobby", w.mm, 2 /* publica */, uintptr(max)))
	if h != 0 {
		w.calls[h] = cbLobbyCreated
	}
}

func (w *winSteam) SetLobbyData(lobby uint64, key, value string) {
	k, v := cstr(key), cstr(value)
	w.call("SteamAPI_ISteamMatchmaking_SetLobbyData", w.mm, uintptr(lobby), uintptr(unsafe.Pointer(k)), uintptr(unsafe.Pointer(v)))
}

func (w *winSteam) GetLobbyData(lobby uint64, key string) string {
	k := cstr(key)
	return gostr(w.call("SteamAPI_ISteamMatchmaking_GetLobbyData", w.mm, uintptr(lobby), uintptr(unsafe.Pointer(k))))
}

func (w *winSteam) LobbyOwner(lobby uint64) uint64 {
	return uint64(w.call("SteamAPI_ISteamMatchmaking_GetLobbyOwner", w.mm, uintptr(lobby)))
}

func (w *winSteam) LobbyMembers(lobby uint64) int {
	return int(int32(w.call("SteamAPI_ISteamMatchmaking_GetNumLobbyMembers", w.mm, uintptr(lobby))))
}

func (w *winSteam) LeaveLobby(lobby uint64) {
	w.call("SteamAPI_ISteamMatchmaking_LeaveLobby", w.mm, uintptr(lobby))
}

func (w *winSteam) RequestLobbyList() {
	k, v := cstr(steamLobbyKey), cstr("1")
	w.call("SteamAPI_ISteamMatchmaking_AddRequestLobbyListStringFilter", w.mm, uintptr(unsafe.Pointer(k)), uintptr(unsafe.Pointer(v)), 0)
	w.call("SteamAPI_ISteamMatchmaking_AddRequestLobbyListDistanceFilter", w.mm, 3 /* mundo todo */)
	w.call("SteamAPI_ISteamMatchmaking_AddRequestLobbyListResultCountFilter", w.mm, 50)
	h := uint64(w.call("SteamAPI_ISteamMatchmaking_RequestLobbyList", w.mm))
	if h != 0 {
		w.calls[h] = cbLobbyMatchList
	}
}

func (w *winSteam) JoinLobby(lobby uint64) {
	h := uint64(w.call("SteamAPI_ISteamMatchmaking_JoinLobby", w.mm, uintptr(lobby)))
	if h != 0 {
		w.calls[h] = cbLobbyEnter
	}
}

func (w *winSteam) Invite(lobby, friend uint64) bool {
	return w.callBool("SteamAPI_ISteamMatchmaking_InviteUserToLobby", w.mm, uintptr(lobby), uintptr(friend))
}

func (w *winSteam) Friends() []SteamFriend {
	const flags = 0x04 // amigos "de verdade"
	n := int(int32(w.call("SteamAPI_ISteamFriends_GetFriendCount", w.friends, flags)))
	var out []SteamFriend
	for i := 0; i < n && i < 500; i++ {
		id := uint64(w.call("SteamAPI_ISteamFriends_GetFriendByIndex", w.friends, uintptr(i), flags))
		if id == 0 {
			continue
		}
		state := int(int32(w.call("SteamAPI_ISteamFriends_GetFriendPersonaState", w.friends, uintptr(id))))
		var info [24]byte // FriendGameInfo_t: CGameID(8) ...
		inMod := false
		if w.callBool("SteamAPI_ISteamFriends_GetFriendGamePlayed", w.friends, uintptr(id), uintptr(unsafe.Pointer(&info[0]))) {
			inMod = binary.LittleEndian.Uint64(info[0:])&0xFFFFFF == 480
		}
		out = append(out, SteamFriend{
			ID: id, Name: gostr(w.call("SteamAPI_ISteamFriends_GetFriendPersonaName", w.friends, uintptr(id))),
			Online: state != 0, InMod: inMod,
		})
	}
	return out
}

func (w *winSteam) Send(to uint64, data []byte) bool {
	if len(data) == 0 {
		return false
	}
	ident := w.identity(to)
	// 0 = sem garantia de entrega (como o UDP) + 32 = refaz a sessao se cair
	r := w.call("SteamAPI_ISteamNetworkingMessages_SendMessageToUser", w.nm, uintptr(unsafe.Pointer(&ident[0])),
		uintptr(unsafe.Pointer(&data[0])), uintptr(len(data)), 32, 0)
	return int32(r) == 1
}

func (w *winSteam) Accept(from uint64) {
	ident := w.identity(from)
	w.call("SteamAPI_ISteamNetworkingMessages_AcceptSessionWithUser", w.nm, uintptr(unsafe.Pointer(&ident[0])))
}

func (w *winSteam) Close() {
	w.call("SteamAPI_Shutdown")
}
