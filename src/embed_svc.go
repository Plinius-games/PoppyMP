//go:build servico

package main

import "embed"

// Versao "servico": roda escondida em segundo plano, aberta pelo mod do jogo.
const serviceBuild = true

var modFS embed.FS
var presetFS embed.FS
var ue4ssZip []byte
var serviceExe []byte
