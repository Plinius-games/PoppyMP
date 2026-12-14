//go:build !servico

package main

import "embed"

// Versao completa (instalador/menu): leva o mod, o UE4SS e o servico dentro do .exe.
const serviceBuild = false

//go:embed modfiles
var modFS embed.FS

//go:embed presets
var presetFS embed.FS

// UE4SS testado com os capitulos 1 a 5 (licenca MIT, incluida no zip em ue4ss/LICENSE).
//
//go:embed ue4ss/UE4SS_v4.0.0-9-gb2d936b9.zip
var ue4ssZip []byte

// Servico de rede sem janela (compilado com -tags servico -H=windowsgui).
//
//go:embed svc/PoppyMP-servico.exe
var serviceExe []byte
