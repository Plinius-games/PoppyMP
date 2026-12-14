# Building PoppyMP

Requirements: **Go 1.21+** (any OS; the output is a Windows program).

1. Download UE4SS `UE4SS_v4.0.0-9-gb2d936b9.zip`
   ([RE-UE4SS](https://github.com/UE4SS-RE/RE-UE4SS), experimental-latest, MIT) into `src/ue4ss/`.
2. Build the network service (it is embedded in the installer):

   ```sh
   cd src
   GOOS=windows go build -tags servico -trimpath -ldflags "-s -w -H=windowsgui" -o svc/PoppyMP-servico.exe .
   ```

3. Build the installer:

   ```sh
   GOOS=windows go build -trimpath -ldflags "-s -w" -o ../PoppyMP.exe .
   ```

4. Put the `Model` folder (from the release zip) next to `PoppyMP.exe`.

## Layout

| Path | What it is |
| --- | --- |
| `src/*.go` | Installer, network service (rooms, Steam lobbies, relay) |
| `src/modfiles/PoppyMP/Scripts/main.lua` | The UE4SS Lua mod (sync, menu, ghosts, chases) |
| `src/modfiles/PoppyMP/Scripts/config.lua` | Default settings |
| `src/presets/` | Per-chapter settings (Chapters 4 and 5) |
| `Model/` (release only) | Player model packs for Chapters 1–4 |

Note: many code comments and log messages are still in Portuguese; they are being translated.
