-- ============================================================
--  PoppyMP - multiplayer "fantasma" para Poppy Playtime
--  Mod Lua para UE4SS. Funciona em qualquer capitulo porque nao
--  depende de nenhuma classe especifica do jogo: usa apenas
--  classes da propria Unreal Engine (PlayerController, Pawn,
--  SkeletalMeshActor, TextRenderActor).
--
--  O que este script faz:
--    1. Le a posicao do jogador local e grava em local.txt
--    2. Le remote.txt (escrito pelo PoppyMP.exe) com os outros
--       jogadores e desenha cada um como um boneco Hazmat.
--
--  Toda a rede fica no PoppyMP.exe (o Lua do UE4SS nao tem sockets).
-- ============================================================

local TAG = "[PoppyMP] "
local VERSION = "1.0.0-alpha"

local function log(msg)
    print(TAG .. tostring(msg) .. "\n")
    -- 4.2.7: copia no mod.log da pasta de dados DESTE jogo (com 2 janelas abertas, as duas escrevem no mesmo
    -- UE4SS.log e as linhas de uma apagavam as da outra)
    local sk = rawget(_G, "PoppyMP_LogSink")
    if sk then pcall(sk, tostring(msg)) end
end

-- ------------------------------------------------------------
-- Configuracao
-- ------------------------------------------------------------
local DEFAULTS = {
    CableCh5 = false,
    ListKey = "Tab",              -- segure para ver quem esta na sala             -- cabo da mao lancada no Cap. 5 (desligado: la ele nao ficava certo)
    NetHz = 20,
    TickMs = 16,
    ShowNameTags = true,
    NameTagHeight = 120,
    NameTagSize = 18,
    ModelPaths = { "/Game/Mods/PoppyMP/SK_HazmatSuit" },
    ModelKeyword = "Hazmat",
    AnimIdle = "",
    AnimWalk = "",
    AnimRun = "",
    WalkSpeed = 30,
    RunSpeed = 420,
    MeshYawOffset = -90,
    MeshZOffset = -90,
    MeshScale = 1.0,
    FallbackShape = true,
    TeleportKey = "",             -- (removido: ir ate o amigo pela tecla)
    CallKey = "F5",               -- chama o amigo (aparece um aviso na tela dele)
    PingKey = "F9",               -- marca o lugar para onde voce esta olhando (o amigo ve o marcador)
    StatusKey = "F8",
    IpcDir = "",
    MenuKey = "F1",    -- abre/fecha o menu do multiplayer
    KeepRunningWhenPaused = true, -- numa sala, o Esc nao congela o mundo
    SyncNPCs = true,              -- monstros iguais para todos (quem tem o menor numero manda)
    NPCAuto = true,               -- acha os monstros sozinho em todos os capitulos (pausa quando alguem morre)
    NPCClasses = {},              -- tipos de monstro sincronizados (ex.: "BP_GenericLocomotion_C")
    NPCHz = 10,
    SyncScriptedChase = false,    -- perseguicoes roteiradas (Huggy do comeco do Cap. 5, monstros "loco" que correm
                                  -- num trilho): false = cada PC roda a SUA perseguicao inteira, ao mesmo tempo
                                  -- (o mod sincroniza a largada, a morte e o fim). true = o monstro do PC de menor
                                  -- numero e copiado nos outros (antigo: congelava o monstro do amigo e ele morria)
    WorldSync = true,             -- portas e checkpoint sincronizados
    DoorTypes = {},               -- { { Class = "BaseDoor", IsOpen = "IsOpen()", Open = "Open", Unlock = "SetLocked" } }
    CheckpointClass = "CheckpointSubsystem",
    GrabpackMesh = "",            -- mochila presa nas costas dos outros jogadores
    GrabpackSocket = "spine_05",
    GrabpackX = 0, GrabpackY = 0, GrabpackZ = 0,
    GrabpackPitch = 0, GrabpackYaw = 0, GrabpackRoll = 0,
    GrabpackScale = 1.0,
    ShowHud = true,    -- mostra o status do multiplayer no canto da tela
    ServiceExe = "",   -- "" = %LOCALAPPDATA%\\PoppyMP\\PoppyMP-servico.exe
    StartDelay = 12,   -- segundos de espera depois de o jogo abrir
    Trace = false,     -- grava cada passo em trace.txt (para achar travamentos)

    ProcHazmat = true,            -- Hazmat montado na hora onde o jogo nao tem o modelo
    AutoRecord = false,           -- capitulos 1 a 4: grava como o capitulo funciona (so para ajustar o mod)
    AutoRecordMinutes = 12,

    -- ---- coop (1.6) ----
    GrabpackAuto = true,          -- copia a posicao da mochila do seu proprio personagem
    ShowGrabpack = false,         -- desenhar a GrabPack no amigo (desligado: so a mao lancada e o cabo aparecem)
    GameGrabpack = true,
    ChaseReviveSeconds = 8,
    Language = "en",              -- 4.5.0: idioma da tela do mod ("en" ingles, "pt" portugues)       -- 4.5.0: pego na perseguicao, volta a correr ao lado do amigo depois disso (0 = so no fim)          -- 4.4.0: Caps. 1 e 2: GrabPack do amigo com as pecas do proprio jogo (mochila e armas)
    GameGrabpackScale = 0.45,
    Grabpack3 = true,             -- GrabPack de terceira pessoa de verdade (SK_Grabpack3): mochila, tubos, armas e maos
    Grabpack3Paths = { "/Game/ch5_pro/Characters/FirstPersonPlayer/Mesh/SK_Grabpack3", "/Game/Mods/PoppyMP/SK_Grabpack3" },
    GP3Back = 20,                 -- mochila: distancia para tras das costas (cm)
    GP3Up = -4,                   -- mochila: altura em relacao ao meio das costas (cm)
    GP3GunScale = 0.8,            -- tamanho das armas nos antebracos
    GP3TipOut = 6,                -- a ponta da arma passa um pouco da mao (cm)
    GP3SwapSides = true,          -- o lado "_l" do modelo da GrabPack fica no braco direito do Hazmat
    OldGrabpack = false,          -- GrabPack antiga montada pelo mod (antes do modelo de verdade)
    HazmatGameMaterial = true,    -- Hazmat do pak do PoppyMP: textura aplicada com um material do proprio jogo
    HazmatParentMaterial = "",    -- (opcional) caminho do material do jogo a usar
    Spectate = true,              -- quem morre numa perseguicao assiste o amigo ate ela acabar
    UniversalSync = true,         -- 4.3.0: sincronizador universal das maquinas/puzzles (rede de seguranca)
    TryGamePacks = false,         -- tentar as mochilas de cena do jogo no Hazmat (nunca encaixam)
    ShowDockedHands = false,      -- maos guardadas no pulso do Hazmat (desligado: so aparecem quando lancadas)
    GrabpackGuns = false,         -- armas antigas (montadas pelo mod) nos antebracos do amigo
    GrabpackFirstPerson = false,  -- usa a GrabPack de primeira pessoa do proprio jogo (antigo)
    GunScale = 1.0,               -- tamanho das armas e maos guardadas (1 = tamanho real do jogo)
    DockedHandScale = 1.0,        -- tamanho da mao guardada no encaixe da arma
    LaunchedHandScale = 0.85,     -- tamanho da mao lancada (1 = igual a primeira pessoa)
    HandMaxRadius = 30,           -- a mao do amigo nunca passa deste tamanho (raio, cm)
    HandSync = true,              -- maos e cabos da GrabPack dos outros jogadores
    HandClasses = {},             -- classes das maos (ex.: "PoppyGrabPackLaunchableHand")
    HandSpawnPaths = {},          -- maos criadas a cada tiro (Cap. 1 e 2): o jogo avisa quando nascem
    PuzzleSync = true,            -- scanners, valvulas, receptores de energia...
    PuzzleTypes = {},
    ReceiverSync = true,          -- reacoes do mundo (luzes, portoes, maquinas) iguais para todos
    ReceiverAllow = { "door", "gate", "shutter", "hatch", "light", "lamp", "bridge", "platform", "elevator",
        "lift", "valve", "lever", "fan", "vent", "pipe", "conveyor", "crane", "power", "generator", "barrier",
        "wall", "panel", "scanner", "machine", "train", "cart", "switch", "button", "lock", "pump", "tank",
        "steam", "gas", "water", "flame", "fire", "electric", "fuse", "socket", "battery", "magnet" },
    ReceiverDeny = { "sequence", "cinematic", "sound", "audio", "music", "jumpscare", "huggy", "loco", "spline",
        "teleport", "checkpoint", "tutorial", "subtitle", "camera", "darkness", "kill", "damage", "character",
        "player", "trigger", "streaming", "quest", "objective", "achievement", "save", "loading", "glowby", "ghost" },
    TagSync = true,               -- progresso do jogo (tags globais) igual para todos
    TagIgnore = { "player", "input", "ui.", "hud", "tutorial", "debug", "cheat", "camera", "loading", "menu",
        "death", "dead", "injur", "health", "jumpscare", "pause", "subtitle", "achievement", "settings",
        -- 4.3.7 (tags dos Cap. 3 e 4): o que cada PC faz quando o jogador DAQUELE PC chega (teleporte, carregar
        -- parte do mapa, checkpoint, sustos, cenas, falas, perseguicoes, monstros que aparecem): copiar do amigo
        -- faria o seu jogo pular/rodar isso no lugar errado
        "teleport", "levelstreaming", "audio", "phone.", "gameplaycue", "activation.", "event.character", "checkpoint",
        "scare", "sequences.", ".ls_", "sighting", "stalking", "patrol", "driveby", "clawing", "spawn", "chase",
        "dialog", "docdia", "doclaugh", "rangecheck", "cutscene" },
    ItemSync = true,              -- item pego por um some para todos
    ItemClasses = {},
    CrateSync = true,             -- caixas empurradas/puxadas na mesma posicao para todos
    MoverSync = true,             -- portas, grades, elevadores, plataformas: a posicao final fica igual para todos
    LevelFollow = true,           -- carrega as partes do mapa que o amigo (perto de voce) ja abriu
    VisSync = true,               -- objeto que some/aparece perto de um (papelao arrancado, chave que surge) some/aparece para todos
    StateSync = true,             -- objetos com "estado" (Cap. 3: receptores, portas, grades): mesmo estado para todos
    SyncCutscenes = true,         -- cenas (cutscenes) do amigo rodam para voce tambem, se estiver perto dele
    CutsceneRange = 3500,         -- distancia maxima (cm) para a cena do amigo rodar aqui
    ShareInventory = true,        -- item que um pega vai para o inventario de todos (Cap. 1 e 2)
    CrateClasses = {},
    EventSync = {},               -- capitulos 1 a 3: funcoes do jogo repetidas no PC do amigo
    EventAuto = false,            -- aprende sozinho (Cap. 3): abrir/destrancar/ativar/pegar...
    SyncAll = true,               -- "sincronizar tudo": repete no amigo QUALQUER acao de objeto do mapa
                                  -- (o que for barulhento demais, tipo animacao, e descartado sozinho)
    RespawnOnNewPawn = true,      -- personagem recriado (renasceu) -> volta ao lado do amigo
    -- nunca repetir no amigo: cenas, videos, sustos e trocas de fase (prenderiam a camera dele)
    EventDeny = { "sequence", "cinematic", "jumpscare", "movie", "fade", "tv_lore", "loreTV", "cutscene", "credits" },
    DeathWidget = "WBP_PPDeathScreen_C",
    RespawnNearFriend = true,     -- quem morre volta ao lado do amigo
    AutoPull = true,              -- quem ficou para tras e puxado quando o outro passa um checkpoint
    PullDistance = 2500,          -- cm
    PullDelay = 5,                -- segundos de aviso antes de puxar
}

-- Eventos dos capitulos 1 e 2 (descobertos nas gravacoes de voces jogando)
local EVENTS_CH12 = {
    -- energia: portoes, luzes, maquinas (o valor e lido do objeto depois da chamada)
    { Func = "ElectricalInterface", Arg = "bool", StateProps = { "IsPowered?", "isPoweredUp?", "HasPower", "Power Activate" } },
    { Func = "Unlock Both Doors_Event" },                    -- portas destrancadas
    { Func = "DoorOpen" },                                   -- portas que abrem por evento
    -- portas abertas com a mao: so conta quando a animacao de abrir TERMINA
    -- (assim porta trancada que so "chacoalha" nao abre no amigo)
    { Func = "LeftDoorOpen__FinishedFunc", Classes = { "SingleDoors_C", "DoubleDoors_C" },
      Apply = { "Force Open Door", "Event Open Door", "UnlockAndOpenDoor", "DoorOpen" } },
    { Func = "LeftDoorSlide__FinishedFunc", Classes = { "DoubleDoors_C" },
      Apply = { "UnlockandSLideDoor", "Event SlideDoor", "SlideDoorsOpen", "DoorOpen" } },
    { Func = "Force Door Open", Classes = { "DoorChildBP_C" } },
    -- portas comuns (Cap. 1 e 2): abriu/fechou com a mao -> o estado "Door Open?" vai para o amigo
    { Func = "On Interact", Classes = { "DoorChildBP_C" }, StateProps = { "Door Open?" }, StateDelay = 1.5,
      ApplyBy = { ["1"] = { "Force Door Open", "DoorOpen" }, ["0"] = { "Close Door", "DoorClose" } } },
    { Func = "Set New Door Rotation", Arg = "int", Classes = { "DoorBP_C" } },
    { Func = "Set Door Rotation", Arg = "int", Classes = { "DoorChildBP_C" } },
    -- mensagens que os gatilhos do jogo mandam para portas, esteiras e maquinas
    { Func = "DoorClose" },
    { Func = "LockDoor" },
    { Func = "DestroyDoor" },
    { Func = "Event Open Door" },
    { Func = "Door Close Regular" },
    { Func = "Force Open", Classes = { "EventRaiseLowerDoors_C" } },
    { Func = "Force Closed", Classes = { "EventRaiseLowerDoors_C" } },
    -- 3.9.0: "ToyMachineOne/Two/Three" sairam: pelos arquivos do Cap. 1 e a peca do brinquedo (ToyPartsSpline)
    -- que chama isso na maquina quando chega; a peca ja e repetida (vem do botao). Repetir os dois contava em dobro.
    -- 4.5.0 (lido do DoublePullCatwalk do Cap. 1): o chao/passarela que se puxa com as duas maos. Left/Right so
    -- marcam o lado; a passarela so mexia no PC onde alguem SEGURAVA o botao do mouse (IsInputKeyDown) - por isso
    -- no amigo so mexia "depois de um tempao". Agora a animacao toca direto no amigo.
    { Func = "Left", Classes = { "DoublePullCatwalk_C" }, Custom = "catwalk" },
    { Func = "Right", Classes = { "DoublePullCatwalk_C" }, Custom = "catwalk" },
    -- 4.5.0 (lido do HuggieDisplayBP do Cap. 1): o botao da musica do Huggy no saguao (bate na esfera -> toca)
    { Func = "On Interact", Key = "On Interact@HuggieDisplayBP_C", Classes = { "HuggieDisplayBP_C" }, Steps = { { "", "On Interact", "@comp:Sphere", "@pawn" } } },
    -- 4.5.0 (lido do PoppyDoor do Cap. 1): porta da flor da Poppy (abre/fecha com a mao, so On Interact)
    { Func = "On Interact", Key = "On Interact@PoppyDoor_C", Classes = { "PoppyDoor_C" }, StateProps = { "Door Open?" }, StateDelay = 0.6, Custom = "poppy_door" },
    { Func = "Power Up!" },                                  -- aparelho de duas maos
    { Func = "Power", Classes = { "ExtendoTwoHandActivation_C" } },
    { Func = "Unlock", Classes = { "DoorBP_C", "DoorChildBP_C", "SingleDoors_C", "DoubleDoors_C" } },
    { Func = "Open", Classes = { "SingleDoors_C" } },
    { Func = "Slide", Classes = { "DoubleDoors_C" } },
    { Func = "PowerUp", CountTo = { n = 1, group = "pad", Apply = "DoorOpen" } },   -- leitor de mao (e abre a porta dele)
    { Func = "ForcePullDown" },                              -- alavancas
    -- 4.3.5 (lido do HandleBox/GrabPackUpgradeStation do Cap. 2): pegar a manivela na caixa chama HasRepairLever na
    -- estacao da mao verde (conserta) e some com a caixa. "Has..." o mod nunca repetia: no amigo a estacao ficava
    -- quebrada e a caixa continuava la
    { Func = "HasRepairLever", Classes = { "GrabPackUpgradeStation_C" }, Force = true, Once = true, Custom = "repair_lever",
      SkipIf = { ["IsRepaired?"] = true } },
    { Func = "Rotate Button", Classes = { "WinSimonButton_C" } },
    -- grades de ventilacao arrancadas com a mao: somem para o amigo
    { Func = "Pull__FinishedFunc", Classes = { "PullOffVent_Office_C", "PullOffVent_C" }, Hide = "self" },
    -- itens: some para o outro
    { Func = "On Pick Up", Hide = "owner", Classes = { "PickUp_Component_C" },
      -- 3.9.0: + boneca (a CatBee feita na Make a Friend do Cap. 1 e "CatBee_DollBP": nao estava na lista)
      OwnerHas = { "breaker", "fuse", "tape", "vhs", "key", "battery", "part", "toy", "item", "pickup",
                   "doll", "catbee", "bunzo", "plush", "circuit", "card", "gear", "cog" } },
    { Func = "Collect3DItem", Hide = "self", Classes = { "BP_Generic3DItemPickup_C" } },
    { Func = "AddPickup", Hide = "owner", Classes = { "HotbarPickupComponent_C" } },
    { FuncMatch = "Trophy_Collectable_BP_ExtendoGrab_Component_K2Node_ComponentBoundEvent_1_On Pulling", Hide = "self",
      Classes = { "Trophy_Collectable_BP_C" } },
    -- vidro da GrabPack (Cap. 1): abriu aqui -> abre no amigo (cada um pega a SUA GrabPack)
    { Func = "RotateDoorOpen__FinishedFunc", Classes = { "GrabPackDoor_C" }, Apply = { "DoorOpen", "RotateDoorOpen__FinishedFunc" } },
    -- fita colocada no videocassete
    { Func = "InsertTape__FinishedFunc", Classes = { "VHSPlayerBP_C" } },
    -- as quatro pecas coloridas no suporte da garra: cada encaixe vai; com as quatro, completa
    -- 3.9.0 (lido do ClawStand do Cap. 1): cada bateria colocada mostra a sua peca (Blue/Red/Yellow/GreenBreaker)
    -- e toca a animacao dela; a animacao conta 1 e, com 4, liga a garra. O "fim da animacao" em si NAO faz nada,
    -- entao repetir so ele deixava as baterias invisiveis no amigo. Agora: mostra a peca + toca a mesma animacao.
    { Func = "ItemOneTimeline__FinishedFunc", Classes = { "ClawStand_C" },
      Steps = { { "BlueBreaker", "SetHiddenInGame", false, false }, { "ItemOneTimeline", "PlayFromStart" }, { "", "Play Insertion Sound" } } },
    { Func = "ItemTwoTimeline__FinishedFunc", Classes = { "ClawStand_C" },
      Steps = { { "RedBreaker", "SetHiddenInGame", false, false }, { "ItemTwoTimeline", "PlayFromStart" }, { "", "Play Insertion Sound" } } },
    { Func = "ItemThreeTimeline__FinishedFunc", Classes = { "ClawStand_C" },
      Steps = { { "YellowBreaker", "SetHiddenInGame", false, false }, { "ItemThreeTimeline", "PlayFromStart" }, { "", "Play Insertion Sound" } } },
    { Func = "ItemFourTimeline__FinishedFunc", Classes = { "ClawStand_C" },
      Steps = { { "GreenBreaker", "SetHiddenInGame", false, false }, { "ItemFourTimeline", "PlayFromStart" }, { "", "Play Insertion Sound" } } },
    { Func = "Force Completion" },
    { Func = "OpenDoor__FinishedFunc", Classes = { "RaisingConveyorDoor_C" }, Apply = { "DoorOpen", "OpenDoor__FinishedFunc" } },
    { Func = "Already Took ExtHand", Classes = { "GrabPackDoor_C" }, Apply = { "DoorOpen" } },
    -- jogo das luzes (mao esquerda) e cofre da Poppy
    { Func = "start claw anim", Classes = { "clawActivateBP_C" } },
    { Func = "ActivateRedHand", Classes = { "clawActivateBP_C" } },
    -- 3.9.1 (lido do MachineOperationsButton do Cap. 1): a ALAVANCA da Make a Friend (uso unico). Bate a mao na
    -- esfera dela -> ela desce (ButtonPressed) -> 3 s depois liga a maquina, as esteiras, os tubos e as pecas.
    -- No amigo: liga a energia dela e "bate" na esfera pelo mesmo caminho do jogo (a alavanca desce e liga tudo la).
    { Func = "ButtonPressed__FinishedFunc", Classes = { "MachineOperationsButton_C" },
      Steps = { { "", "ElectricalInterface", true }, { "", "On Interact", "@comp:Sphere", "@pawn" } } },
    -- 4.2.0 (lido do part_tube_BP do Cap. 1): os 3 TUBOS da Make a Friend. Voce agarra a alavanca do tubo com a mao
    -- e puxa (animacao PullLever) -> no fim a portinha abre (DoorSwingOpen) -> a peca cai (ToyPartsSpline) -> chega na
    -- maquina (ToyMachineOne/Two/Three) -> com as 3 pecas a maquina faz a boneca. Antes so o PC de quem puxou fazia
    -- isso (o amigo ficava sem pecas e sem boneca). Agora o mesmo tubo e puxado no amigo pelo caminho do jogo: a
    -- alavanca desce, a portinha abre e a peca cai la tambem (um tubo ja puxado la nao e puxado de novo).
    -- 4.2.10 (lido do BP_GearMachineControlledDoor do Cap. 2): a PORTA DA ENGRENAGEM. Quem tem a engrenagem
    -- (MissingGear) encaixa ela na maquina (On Interact -> HasGear, animacao GearInsert); no fim da animacao a porta
    -- abre. No amigo a maquina continuava SEM engrenagem (HasGear falso) e a porta nunca abria. Agora, quando a
    -- engrenagem termina de entrar aqui, ela entra la tambem pelo caminho do jogo e a porta abre nos dois.
    { Func = "GearInsert__FinishedFunc", Classes = { "BP_GearMachineControlledDoor_C" }, Force = true, Once = true,
      SkipIf = { HasGear = true }, Custom = "gear_door" },
    -- 4.2.10 (lido do BP_MoldInsertSlot e do BP_ToyScanner do Cap. 2): maquinas onde se ENCAIXA um item do
    -- inventario (o molde da engrenagem na fornalha, o brinquedo no scanner). O RunAll (o que a maquina liga) ja ia
    -- para o amigo, mas la a maquina ficava vazia. Agora o item aparece encaixado no amigo tambem (sem rodar o
    -- RunAll de novo).
    { Func = "InsertMold__FinishedFunc", Classes = { "BP_MoldInsertSlot_C" }, Force = true, Once = true,
      Steps = { { "Placed", "SetHiddenInGame", false, true }, { "Placed", "K2_SetRelativeLocation", { X = 10, Y = 0, Z = 0 }, false, {}, false } } },
    { Func = "ScanTimeline__FinishedFunc", Classes = { "BP_ToyScanner_C" }, Force = true, Once = true, SkipIf = { HasToy = true },
      PreSet = { HasToy = true }, Steps = { { "InsertedToy", "SetHiddenInGame", false, false } } },
    { Func = "PullLever__FinishedFunc", Classes = { "part_tube_BP_C" }, Force = true, SkipIf = { ["isPulled?"] = true },
      Steps = { { "PullLever", "PlayFromStart" } } },
    -- 4.2.0 (lido do HuggyRevealVolume do Cap. 1): o Huggy so aparece quando o jogador PASSA pelo gatilho DEPOIS
    -- da boneca escaneada (dollScanned?); ai o gatilho liga o Huggy (ElectricalInterface), que corre atras de quem
    -- joga naquele PC. Antes so quem passou era perseguido. Agora: o amigo passou -> o seu gatilho fica pronto e, se
    -- voce esta perto, o SEU Huggy aparece e corre atras de voce tambem (cada um foge do seu).
    { Func = "BndEvt__HuggyRevealVolume_Box_K2Node_ComponentBoundEvent_0_ComponentBeginOverlapSignature__DelegateSignature",
      Classes = { "HuggyRevealVolume_C" }, Force = true, Custom = "huggy_vol", MineParam = 2, Once = true, NeedTrue = "dollScanned?" },
    -- 3.9.0 (lido do ClawControlPad do Cap. 1): a garra anda ENQUANTO a animacao do botao toca (cada quadro chama
    -- ButtonUp/Down/Left/Right/GrabButton na garra); o "fim da animacao" nao faz nada. Agora toca o mesmo botao aqui.
    { Func = "UpButtonTimeline__FinishedFunc", Classes = { "ClawControlPad_C" }, Steps = { { "UpButtonTimeline", "PlayFromStart" } } },
    { Func = "DownButtonTimeline__FinishedFunc", Classes = { "ClawControlPad_C" }, Steps = { { "DownButtonTimeline", "PlayFromStart" } } },
    { Func = "LeftButtonTimeline__FinishedFunc", Classes = { "ClawControlPad_C" }, Steps = { { "LeftButtonTimeline", "PlayFromStart" } } },
    { Func = "RightButtonTimeline__FinishedFunc", Classes = { "ClawControlPad_C" }, Steps = { { "RightButtonTimeline", "PlayFromStart" } } },
    { Func = "GrabButtonTimeline__FinishedFunc", Classes = { "ClawControlPad_C" }, Steps = { { "GrabButtonTimeline", "PlayFromStart" } } },
    { Func = "DeactivateLightBoxes", Classes = { "LightBox_C" } },
    -- 4.3.4 (lido do Switch do jogo da luz do Cap. 1): o interruptor chama ActivateLightBoxes(a propria caixa) em
    -- cada caixa de luz; com o parametro de objeto o aprendizado automatico pulava - so o "apagar" ia para o amigo
    { Func = "ActivateLightBoxes", Classes = { "LightBox_C" }, Force = true, Custom = "self_arg" },
    { Func = "Deactivate Lighting", Classes = { "LightBox_C" } },
    { Func = "DoorJammedShut__FinishedFunc", Classes = { "PoppyCaseDoor_C" } },
    -- Cap. 2: ativadores dos puzzles
    { Func = "RunAll", Comp = true, Classes = { "ActivationHandler_C" } },
    { Func = "Pressed Button" },
    { Func = "Detatch From Constraint" },
    -- 3.8.9 (lido dos arquivos do Cap. 1): o leitor de mao conta 1 por segundo (Track Time) com a mao nele;
    -- com Time >= 3 ele ativa: abre o alvo (DoorOpen), liga os "Actors To Activate" (ex.: carrega a proxima
    -- area) e marca IsActivated?. O AccessPadMaster olha IsActivated? a cada 0,1 s e sobe a grade
    -- (ex.: a grade do scanner da sala de energia). No amigo: Time = 3 + Track Time = o mesmo caminho do jogo;
    -- "Force Complete" (so marca ativado) fica de reserva.
    { Func = "Track Time", Classes = { "LeftHandAccessPad_C", "RightHandAccessPad_C" }, StateProps = { "IsActivated?" },
      ApplyBy = { ["1"] = { "Track Time", "Force Complete" } }, PreSet = { Time = 3 },
      PostSet = { ["IsActivated?"] = true, DoorIsOpen = true }, OnceState = true },
    -- grades/portas que sobem (EventRaiseLowerDoors): terminou de subir la -> abre aqui
    { Func = "RaiseDoorTimeline__FinishedFunc", Classes = { "EventRaiseLowerDoors_C" }, Apply = { "Force Door Open", "DoorOpen" } },
    -- 3.8.6 (Cap. 2, das gravacoes): Huggy de papelao do comeco (a chave na mao dele), portoes de correr,
    -- alcapoes do chao, alavancas e manivelas
    { Func = "Try Press Button", Classes = { "Huggy_Grabpack_cutout_BP_C" } },
    { Func = "Press Button__FinishedFunc", Classes = { "Huggy_Grabpack_cutout_BP_C", "Mommy_Text_Cutout_BP_C", "Mommy_Train_CutoutBP_C" },
      Apply = { "Pressed Button", "Press Button__FinishedFunc" } },
    -- 3.9.5 (lido do BP_TrainCode do Cap. 2): botoes da maquina do codigo do trem. Cada botao chama sempre a mesma
    -- coisa (sobe/desce a cor de uma peca, anda para os lados, confirma): vale no PC dos dois, cada aperto conta
    -- (a resposta certa vem do PC de menor numero: coop.tc)
    -- 3.9.5 (lido do Whack-A-Mole_Controller do Cap. 2): Whack-a-Wuggy cooperativo. Cada PC sorteia onde/quando os
    -- Huggys aparecem; cada batida chama "Add Hit" (Whacks + 1; com "Whacks to Win" ganha e da a chave a quem
    -- joga). Agora a batida de um conta no placar dos dois (ganham juntos, cada um com a sua chave) e quem comeca o
    -- jogo comeca o do amigo tambem (se ele estiver perto).
    { Func = "Add Hit", Classes = { "Whack-A-Mole_Controller_C" }, Count = true, Force = true },
    { Func = "Begin Game", Classes = { "Whack-A-Mole_Controller_C" }, NearOnly = true, Force = true, PreSet = { ["Game Active"] = true } },
    -- 3.9.5 (lido de TrainGoLever/TrainStopLever do Cap. 2): as alavancas puxadas ate o fim chamam
    -- Train.StartTrainSequence / Train.TrainStopSequence. O trem do amigo so anda se ele estiver perto (no trem)
    -- - longe, ele nao fica para tras sem chao
    { Func = "StartTrainSequence", Classes = { "BP_Train_C" }, NearOnly = true, Force = true },
    { Func = "TrainStopSequence", Classes = { "BP_Train_C" }, NearOnly = true, Force = true },
    -- 3.9.3 (lido dos arquivos do Cap. 2, sala dos moldes): a maquina da mao verde. "Make Hand Green" deixa as maos
    -- prontas (verdes, ReadyToUse) - sem isso o amigo via a mao branca e nao conseguia pegar
    { Func = "Make Hand Green", Classes = { "GreenHandPickUp_C" } },
    { Func = "SetPrereq", Classes = { "GreenHandPickUp_C" } },
    -- cartucho de tinta colocado no encaixe: no amigo o encaixe puxa o cartucho DELE pelo caminho do jogo
    -- ("Force Insert Cartridge"); sem cartucho por perto, so manda o sinal do encaixe ("Send Cartridge")
    { Func = "Send Cartridge", Classes = { "Paint_CartridgeSlot_C" }, Custom = "cartridge" },
    { Func = "DoOpen", Classes = { "BP_SlidingGate_C" } },
    { Func = "DoClose", Classes = { "BP_SlidingGate_C" } },
    { Func = "Break", Classes = { "BP_FloorDoor_C" } },
    { Func = "TurnOn", Classes = { "BP_CraneHandle_C", "BP_Hub_CraneHandle_C" } },
    { Func = "Force Interact", Classes = { "DoorChildBP_C" } },
    { Func = "Swinging Door__FinishedFunc", Classes = { "poppy_case_door_open_BP_C" } },
    -- so no seu PC (nao vao para o amigo): checkpoint e morte
    { Func = "Save New Checkpoint", Local = "checkpoint" },
    { FuncMatch = "ComponentBeginOverlap", Classes = { "CheckpointTrigger0_C", "SaveCheckpointTrigger0_C" },
      Local = "checkpoint", PlayerParam = 2 },
    { FuncMatch = "ComponentBeginOverlap", Classes = { "DeathVolume_C" }, Local = "death", PlayerParam = 2 },
}
for i, n in ipairs({ "OneUp", "TwoUp", "ThreeUp", "FourUp", "OneDown", "TwoDown", "ThreeDown", "FourDown",
    "ShiftRight", "ShiftLeft", "MainOne", "MainTwo", "MainThree", "MainFour" }) do
    EVENTS_CH12[#EVENTS_CH12 + 1] = { Func = "BndEvt__BP_TrainCode_" .. n .. "_K2Node_ComponentBoundEvent_" .. (i - 1) .. "_OnButtonPressed__DelegateSignature",
        Classes = { "BP_TrainCode_C" }, Count = true, Force = true }
end

-- Eventos do Capitulo 3 (sistema de "estado dos objetos")
EVENTS_CH12.CH3 = {   -- (guardado aqui: o arquivo ja usa quase 200 variaveis locais)
    { Func = "SetObjectState", Arg = "byte", StateProps = { "ObjectState" } },
    { Func = "OnReceive_Event" },
    { Func = "Activated" },
    { Func = "Start Power" },
    { Func = "OnScanComplete" },
    { Func = "Unlock", Arg = "bool" },
    { Func = "Open", PawnArg = 1 },
    { Func = "OpenLockedDoor" },
    -- portas/armarios do Cap. 3: terminou de abrir -> abre no amigo tambem
    { Func = "HandleMovementCompleted", Apply = { "AttemptActivate" }, ApplyArgs = { true } },
    { Func = "Activate", Arg = "bool" },
    { Func = "OnTapeInserted" },
    { Func = "OnSetIsPowered", Arg = "bool" },
    { Func = "OnDeath", Local = "death" },
    { Func = "OnRespawnPlayer", Local = "respawn" },
    -- 4.3.6 (lido dos mapas do Cap. 3): a fase do Domo (EDomeState: 1 depois do gerador, 3 depois da Playhouse,
    -- 5...) o mapa conferia com HasPassedDomeState para escolher o que acontece; "Set..." o mod nunca repetia e
    -- no amigo o Domo ficava na fase antiga (ex.: o gerador comecava do zero de novo). So sobe, nunca volta.
    { Func = "SetDomeState", Arg = "byte", Force = true,
      Custom = "dome_state" },
    -- o gerador da Gas Production Zone ("...First Time" o aprendizado pulava por causa de "time")
    { Func = "Start Generator First Time", Classes = { "BP_Generator_GPZ_C" }, Force = true, Once = true },
}

-- Valores por capitulo: usados quando o config.lua nao define a chave
-- (assim quem atualiza o mod sem trocar o config.lua ja ganha tudo).
local CHAPTER_DEFAULTS = {
    ch5_pro = {
        HandClasses = { "PoppyGrabPackLaunchableHand" },
        PuzzleTypes = {
            -- (leitor de mao: NAO vai por estado. Na perseguicao do Huggy o leitor volta ao inicio
            -- a cada morte; marcar como "lido" no PC de quem ainda nao chegou travava o leitor e a
            -- porta nao abria. Vai so como evento, e so com o amigo perto.)
            { Class = "BasicPowerReceiverBase", Done = "bPuzzleCompleted", Apply = { "OnPuzzleComplete", "~PuzzleComplete", "~Complete" } },
            { Class = "BP_ValveWheel_C", Hook = "On Movement Completed", Apply = { "On Movement Completed" } },
            { Class = "RemoveableObjectBase", Done = "bIsFinished", Apply = { "Finish", "~Finish", "~Break" } },
        },
        ItemClasses = { "ItemBase" },
        CrateClasses = { "BP_Moveable_C" },
    },
    Poppy_Playtime = {          -- Capitulo 1: quase tudo e ligado por ElectricalInterface
        HandClasses = { "ExtendoHand_C" },
        HandSpawnPaths = { "/Game/Player/ExtendoHand.ExtendoHand_C" },
        EventSync = "ch12", EventAuto = true,
        TagSync = false, ReceiverSync = false,
    },
    Playtime_Chapter3 = {       -- Capitulo 3: estados dos objetos + aprende sozinho o resto
        EventSync = "ch3", EventAuto = true,
        HandClasses = { "BP_WiredHand_C" },
        CrateClasses = { "BP_PickUpBattery_C" },
        ItemClasses = { "ItemBase" },
        -- 4.3.6 (lido dos mapas do Cap. 3): o progresso fica nas tags do PlaytimeGameState (Playtime.Dome.Doors.GPZ,
        -- Playtime.GPZ.Puzzles.Grid2...) e os mapas conferem essas tags (HasGameTag) para abrir portas, ligar o
        -- gerador etc. Antes ficava desligado: o que o amigo resolvia nao contava no seu jogo
        TagSync = true, ReceiverSync = false,
    },
    Playtime_Prototype4 = {     -- Capitulo 2: mesmo sistema do Cap. 1 + ativadores e itens 3D
        HandClasses = { "ExtendoHand_C" },
        HandSpawnPaths = { "/Game/Player/ExtendoHand.ExtendoHand_C", "/Game/Player/ExtendoHand_RGreen.ExtendoHand_RGreen_C" },
        EventSync = "ch12", EventAuto = true,
        TagSync = false, ReceiverSync = false,
    },
    ch4_pro = {
        HandClasses = { "HandBase" },
        PuzzleTypes = {
            { Class = "PPHandScannerBase", Hook = "AccessGranted__FinishedFunc", Apply = { "OnPuzzleComplete", "~ScanSuccess", "~Success" } },
        },
        ItemClasses = { "PPItem" },
        CrateClasses = { "BP_PhysicsMoveableBase_C" },
        -- 4.3.7 (lido do DefaultGameplayTags do Cap. 4): o progresso fica nas tags do PPGameState (Levels.*.Events,
        -- leitores de cartao, gerador do Safe Haven, puzzles de gas...) e o jogo confere essas tags para liberar as
        -- coisas. Antes ficava desligado: o que o amigo fazia nao contava no seu jogo
        TagSync = true, ReceiverSync = false,
    },
}

local cfg = {}
do
    local ok, user = pcall(require, "config")
    if not ok or type(user) ~= "table" then
        log("config.lua nao pode ser lido, usando valores padrao (" .. tostring(user) .. ")")
        user = {}
    end
    -- capitulo (nome da pasta do projeto), so para escolher os valores padrao
    local src = (debug.getinfo(1, "S") or {}).source or ""
    local chap = src:match("[\\/]([^\\/]+)[\\/][Bb]inaries[\\/][Ww]in64") or ""
    local chap_def = CHAPTER_DEFAULTS[chap] or {}
    for k, v in pairs(DEFAULTS) do
        if user[k] ~= nil and type(user[k]) == type(v) then
            cfg[k] = user[k]
        elseif chap_def[k] ~= nil then
            cfg[k] = chap_def[k]
        else
            cfg[k] = v
        end
    end
    if cfg.EventSync == "ch12" or chap_def.EventSync == "ch12" and type(cfg.EventSync) ~= "table" then
        cfg.EventSync = EVENTS_CH12
    end
    if cfg.EventSync == "ch3" or chap_def.EventSync == "ch3" and type(cfg.EventSync) ~= "table" then
        cfg.EventSync = EVENTS_CH12.CH3
    end
    if cfg.EventSync == "auto" or chap_def.EventSync == "auto" and type(cfg.EventSync) ~= "table" then
        cfg.EventSync = {}
        cfg.EventAuto = true
    end
    if type(cfg.EventSync) ~= "table" then cfg.EventSync = {} end
    -- Cap. 5 (da gravacao): portas, leitor de mao, barras da ventilacao e eventos da fase
    if chap == "ch5_pro" then
        local list = {}
        for _, e in ipairs(cfg.EventSync) do list[#list + 1] = e end
        for _, e in ipairs({
            { Func = "StartOpen", Classes = { "BP_InteractableDoor_C" } },
            { Func = "Notify_OnScanSuccess", Classes = { "BP_HandScanner_C" }, NearOnly = true, OpenNear = 1000 },
            { Func = "Set Vent Cover Physics", NearOnly = true, Force = true },
            -- portoes de correr (os da perseguicao, abertos pelo leitor da Omni Hand)
            { Func = "OpenGate", Classes = { "BP_SlidingDoor_C" }, NearOnly = true },
            { Func = "Notify_ForceOpen", Classes = { "BP_SlidingDoor_C" }, NearOnly = true },
            { Func = "Finish", Classes = { "BP_BreakableBar_Base_C" } },
            -- 4.3.8 (lido do BP_StucheryArm): os bracos do chefe derrubados um a um ("Kill" o aprendizado pulava)
            { Func = "Notify_KillArm1", Classes = { "BP_StucheryArm_C" }, Force = true, Once = true },
            { Func = "Notify_KillArm2", Classes = { "BP_StucheryArm_C" }, Force = true, Once = true },
            { Func = "Notify_KillArm3", Classes = { "BP_StucheryArm_C" }, Force = true, Once = true },
            { Func = "Notify_KillArm4", Classes = { "BP_StucheryArm_C" }, Force = true, Once = true },
            { Func = "Notify_KillArm5", Classes = { "BP_StucheryArm_C" }, Force = true, Once = true },
            { Func = "Notify_OnHandPulling_Event", Classes = { "BP_BreakableBar_Base_C" } },
            -- eventos do mapa (o nome do mapa tem "Chase": Force passa pela lista de bloqueio)
            { Func = "Event Catwalk 2 Slope", NearOnly = true, Force = true },
            { Func = "BoxRoom_CrateFall", NearOnly = true, Force = true },
            { Func = "Sidle Event", NearOnly = true, Force = true },
            { Func = "Small Crate Impact", NearOnly = true, Force = true },
            -- porta do leitor da Omni Hand na perseguicao do Huggy: quem abre e o MAPA, nao o leitor
            { Func = "HuggyChase_HandScanner", NearOnly = true, Force = true },
            -- fim da perseguicao no PC de quem passou: quem esta assistindo volta a jogar
            { Func = "End Huggy Chase", Local = "chase_end", Force = true },
            { Func = "HuggyChase_PostHandScanner", NearOnly = true, Force = true },
            -- portas (da gravacao): destrancar/abrir para um lado ou para o outro
            { Func = "Notify_UnlockDoor", Classes = { "BP_InteractableDoor_C" } },
            { Func = "Notify_OpenDoorForward", Classes = { "BP_InteractableDoor_C" } },
            { Func = "Notify_OpenDoorBackwards", Classes = { "BP_InteractableDoor_C" } },
            { Func = "Notify_ForceUnlockandOpenBackwards", Classes = { "BP_InteractableDoor_C" } },
            { Func = "OnTurnOnConveyorBelt", Classes = { "BP_ConveyorBelt_C" } },
            { Func = "Notify_EnableHandMagnet", Classes = { "BP_SwingHandle_C" } },
            -- objetivos e luzes
            { Func = "Notify_Activate", Classes = { "QuestTrigger" } },
            { Func = "Notify_TurnLightOn" }, { Func = "Notify_TurnLightOff" },
            { Func = "Notify_TurnOn" }, { Func = "Notify_TurnOff" },
            { Func = "Notify_LightsOn" }, { Func = "Notify_LightsOff" },
        }) do list[#list + 1] = e end
        cfg.EventSync = list
        cfg.NotifyAuto = true
        cfg.EventAuto = true
    end
    -- cenas (LevelSequence) em todos os capitulos: tocam no amigo se ele estiver perto
    if cfg.SyncCutscenes then
        cfg.EventSync[#cfg.EventSync + 1] = { Func = "__seqplay", Seq = true, NearOnly = true, Force = true }
    end
    if cfg.SyncAll then cfg.EventAuto = true end
    if cfg.NetHz < 1 then cfg.NetHz = 1 end
    if cfg.NetHz > 60 then cfg.NetHz = 60 end
    if cfg.TickMs < 5 then cfg.TickMs = 5 end
end

-- ------------------------------------------------------------
-- Caminhos
-- ------------------------------------------------------------
local SCRIPT_SOURCE = ""
do
    local info = debug.getinfo(1, "S")
    SCRIPT_SOURCE = (info and info.source) or ""
    if SCRIPT_SOURCE:sub(1, 1) == "@" then SCRIPT_SOURCE = SCRIPT_SOURCE:sub(2) end
end

local function sanitize(s, maxlen)
    s = tostring(s or "")
    s = s:gsub("[^%w_%-]", "_")
    if s == "" then s = "_" end
    if maxlen and #s > maxlen then s = s:sub(1, maxlen) end
    return s
end

-- O "id do capitulo" e o nome da pasta do projeto, por exemplo:
--   ...\WindowsNoEditor\Poppy_Playtime\Binaries\Win64\...   -> Poppy_Playtime (Cap. 1)
--   ...\Playtime_Chapter4\ch4_pro\Binaries\Win64\...        -> ch4_pro        (Cap. 4)
-- Dois jogadores so se veem quando o capitulo E o mapa sao iguais.
local CHAPTER = sanitize(SCRIPT_SOURCE:match("[\\/]([^\\/]+)[\\/][Bb]inaries[\\/][Ww]in64") or "desconhecido", 32)

local MOD_DIR = SCRIPT_SOURCE:match("^(.*)[\\/][Ss]cripts[\\/][^\\/]+$") or "."
local MOD_SEP = MOD_DIR:find("/", 1, true) and "/" or "\\"

local IPC_DIR = cfg.IpcDir
if IPC_DIR == "" then
    IPC_DIR = os.getenv("POPPYMP_IPC") or ""
end
if IPC_DIR == "" then
    local base = os.getenv("LOCALAPPDATA")
    if base and base ~= "" then
        IPC_DIR = base .. "\\PoppyMP"
    else
        IPC_DIR = "PoppyMP"
    end
end
local SEP = IPC_DIR:find("/", 1, true) and "/" or "\\"
do
    local path, first, n = IPC_DIR .. SEP .. "mod.log", true, 0
    PoppyMP_LogSink = function(m)
        n = n + 1
        if n > 30000 then return end
        local f = io.open(path, first and "w" or "a")
        first = false
        if f then
            f:write(os.date("%H:%M:%S") .. string.format(".%03d ", math.floor((os.clock() % 1) * 1000)) .. m .. "\n")
            f:close()
        end
    end
end
local LOCAL_FILE = IPC_DIR .. SEP .. "local.txt"
local CMD_FILE = IPC_DIR .. SEP .. "cmd.txt"
local STATUS_FILE = IPC_DIR .. SEP .. "status.txt"
local PREFS_FILE = IPC_DIR .. SEP .. "menu.txt"
local NPC_OUT_FILE = IPC_DIR .. SEP .. "npcs_out.txt"
local NPC_IN_FILE = IPC_DIR .. SEP .. "npcs_in.txt"
local WORLD_OUT_FILE = IPC_DIR .. SEP .. "world_out.txt"
local WORLD_IN_FILE = IPC_DIR .. SEP .. "world_in.txt"
local SERVICE_EXE = (cfg.ServiceExe ~= "" and cfg.ServiceExe) or (IPC_DIR .. SEP .. "PoppyMP-servico.exe")
local REMOTE_FILE = IPC_DIR .. SEP .. "remote.txt"

-- Rastro de execucao: grava cada passo ANTES de executar, e fecha o arquivo
-- na hora. Se o jogo travar, a ultima linha mostra o passo culpado.
local TRACE_FILE = IPC_DIR .. SEP .. "trace.txt"
local trace_count = 0
local function trace(msg)
    if not cfg.Trace or trace_count > 3000 then return end
    trace_count = trace_count + 1
    local f = io.open(TRACE_FILE, trace_count == 1 and "w" or "a")
    if f then
        f:write(string.format("%d %.2f %s\n", trace_count, os.clock(), tostring(msg)))
        f:close()
    end
end

-- ------------------------------------------------------------
-- Utilidades
-- ------------------------------------------------------------
-- 3.8.7: o mod guarda objetos do jogo em listas (portas, caixas, itens...). Quando o jogo descarrega
-- uma parte do mapa, a memoria desses objetos e reaproveitada por OUTROS objetos: o IsValid() ainda
-- diz "valido", mas chamar uma funcao nele derrubava o jogo (Fatal error dentro do ProcessEvent).
-- Agora cada objeto guardado tem o nome conferido (no maximo a cada 0,5 s): mudou o nome = morto.
local valid
local OBJ = {}      -- 3.9.0: OBJ.live / OBJ.set / OBJ.get (conferencia completa antes de mexer)
do
local OBJ_IDENT = setmetatable({}, { __mode = "k" })
valid = function(obj)
    if obj == nil then return false end
    local t = type(obj)
    if t ~= "userdata" and t ~= "table" then return false end
    local ok, res = pcall(function() return obj:IsValid() end)
    if not (ok and res == true) then return false end
    if t ~= "userdata" then return true end
    local id = OBJ_IDENT[obj]
    local now = os.clock()
    if id and (id.dead or now - id.at < 0.25) then return not id.dead end
    -- 3.9.0: a classe do objeto tambem precisa existir. Objeto que o jogo apagou e a "coleta de lixo" da
    -- Unreal liberou (uns 60 s depois) fica com a classe nula: ler/escrever nele derrubava o jogo
    -- (fatal error do Cap. 1: lido no minidump, crash dentro do UE4SS procurando a propriedade na classe nula)
    local okc, cls = pcall(function() return obj:GetClass() end)
    if not okc or cls == nil then return false end
    local okcv, cv = pcall(function() return cls:IsValid() end)
    if not (okcv and cv == true) then
        if id then id.dead = true end
        return false
    end
    local okn, nm = pcall(function() return obj:GetFName():ToString() end)
    if not okn then return true end
    if not id then
        OBJ_IDENT[obj] = { name = nm, at = now }
        return true
    end
    id.at = now
    if id.name ~= nm then id.dead = true end
    return not id.dead
end
-- conferencia completa agora (sem a memoria de 0,25 s): antes de ler/escrever propriedade num objeto guardado
OBJ.live = function(obj)
    local id = (type(obj) == "userdata") and OBJ_IDENT[obj] or nil
    if id then id.at = -1000 end
    return valid(obj)
end
end
-- escreve/le propriedade so se o objeto ainda existe de verdade
OBJ.set = function(obj, k, v)
    if not OBJ.live(obj) then return false end
    return (pcall(function() obj[k] = v end))
end
OBJ.get = function(obj, k)
    if not OBJ.live(obj) then return false, nil end
    return pcall(function() return obj[k] end)
end

-- Converte para inteiro de forma segura (sem NaN/infinito).
local function I(v)
    v = tonumber(v) or 0
    if v ~= v or v > 2000000000 or v < -2000000000 then return 0 end
    return math.floor(v + 0.5)
end

local function norm_deg(a)
    a = a % 360
    if a > 180 then a = a - 360 end
    return a
end

local function lerp_angle(a, b, t)
    return a + norm_deg(b - a) * t
end

-- Relogio do mod (segundos). No Windows os.clock() conta tempo real, mas em
-- alguns ambientes (ex.: Linux/Proton) pode contar so tempo de CPU e quase
-- nao andar. Se isso acontecer, passamos a contar o tempo pelos ticks.
local NOW = 0
local clock_mode = "os"
local clock_last = os.clock()
local clock_ticks = 0
local clock_accum = 0

local function advance_clock()
    local step = cfg.TickMs / 1000
    local c = os.clock()
    local d = c - clock_last
    clock_last = c
    if d < 0 then d = 0 end
    clock_ticks = clock_ticks + 1
    clock_accum = clock_accum + d
    if clock_mode == "os" then
        if clock_ticks == 300 and clock_accum < clock_ticks * step * 0.25 then
            clock_mode = "ticks"
            log("os.clock() nao acompanha o tempo real; usando contagem por ticks.")
            d = step
        end
    else
        d = step
    end
    NOW = NOW + d
    return d
end

local last_error_time = -100
local function report_error(where, err)
    local t = NOW
    if t - last_error_time > 5 then
        last_error_time = t
        log("ERRO em " .. where .. ": " .. tostring(err))
    end
end

-- ------------------------------------------------------------
-- Ajuste ao vivo: Mods\PoppyMP\ajuste.txt (chave=valor), relido a cada 2 s.
-- Serve para acertar posicao/rotacao do modelo e da mochila sem reabrir o jogo.
-- ------------------------------------------------------------
local TUNE_FILE = MOD_DIR .. MOD_SEP .. "ajuste.txt"
local tune_text = nil
local tune_checked = -100
local TUNABLE = {
    MeshYawOffset = true, MeshZOffset = true, MeshScale = true,
    PackX = true, PackY = true, PackZ = true, PackScale = true,
    GrabpackX = true, GrabpackY = true, GrabpackZ = true,
    GrabpackPitch = true, GrabpackYaw = true, GrabpackRoll = true, GrabpackScale = true,
    WalkSpeed = true, RunSpeed = true,
}
local tune_version = 0
local function check_tuning(now)
    if now - tune_checked < 2 then return end
    tune_checked = now
    local f = io.open(TUNE_FILE, "r")
    if not f then return end
    local data = f:read("a")
    f:close()
    if data == tune_text then return end
    tune_text = data
    local changed = {}
    for k, v in data:gmatch("([%w_]+)%s*=%s*([%-%d%.]+)") do
        if TUNABLE[k] and tonumber(v) then
            cfg[k] = tonumber(v)
            changed[#changed + 1] = k .. "=" .. v
        end
    end
    if #changed > 0 then
        tune_version = tune_version + 1
        log("Ajuste aplicado: " .. table.concat(changed, " "))
    end
end

-- ------------------------------------------------------------
-- Jogador local
-- ------------------------------------------------------------
local cached_pc = nil
local last_pc_search = -100

local function invalidate_caches() end -- definido mais abaixo
local ui_map_change_hook = nil          -- definido junto com o menu
local npc_reset_hook = nil              -- definido junto com os monstros
local disc                              -- estado do modo descoberta (definido mais abaixo)
local world_reset_hook = nil            -- definido junto com portas/checkpoint
local coop_after_teleport = function() end  -- protecao do teleporte (definida na secao Coop)

local function get_player_controller()
    if valid(cached_pc) then
        local pawn = cached_pc.Pawn
        if valid(pawn) then return cached_pc, pawn end
    end
    cached_pc = nil
    local t = NOW
    if t - last_pc_search < 0.5 then return nil, nil end
    last_pc_search = t
    trace("FindAllOf PlayerController")
    local ok, all = pcall(FindAllOf, "PlayerController")
    trace("FindAllOf ok=" .. tostring(ok) .. " tipo=" .. type(all))
    if not ok or not all then return nil, nil end
    for _, pc in pairs(all) do
        trace("pc IsValid")
        if valid(pc) then
            trace("pc.Pawn")
            local pawn = pc.Pawn
            trace("pawn IsValid")
            if valid(pawn) then
                trace("pc ok")
                cached_pc = pc
                return pc, pawn
            end
        end
    end
    return nil, nil
end

local function world_name_of(world)
    local ok, full = pcall(function() return world:GetFullName() end)
    if not ok or not full then return "_" end
    -- "World /Game/Maps/Level_01.Level_01"  ->  Level_01
    local name = tostring(full):match("([^%./%s]+)%s*$") or "_"
    return sanitize(name, 48)
end

local local_state = nil   -- ultimo estado lido do jogador local

local function read_local_player()
    local pc, pawn = get_player_controller()
    if not pc then return nil end

    trace("pawn:GetWorld")
    local world = pawn:GetWorld()
    trace("world IsValid")
    if not valid(world) then return nil end

    trace("K2_GetActorLocation")
    local loc = pawn:K2_GetActorLocation()
    trace("GetControlRotation")
    local yaw, pitch = 0, 0
    local okr, rot = pcall(function() return pc:GetControlRotation() end)
    if not okr or not rot then
        okr, rot = pcall(function() return pawn:K2_GetActorRotation() end)
    end
    if okr and rot then
        yaw = rot.Yaw or 0
        pitch = rot.Pitch or 0
    end

    trace("GetVelocity")
    local speed = 0
    local okv, vel = pcall(function() return pawn:GetVelocity() end)
    if okv and vel then
        local vx, vy = vel.X or 0, vel.Y or 0
        speed = math.sqrt(vx * vx + vy * vy)
    end

    trace("bIsCrouched")
    local flags = 0
    local okc, crouched = pcall(function() return pawn.bIsCrouched end)
    if okc and crouched == true then flags = flags | 1 end

    trace("world:GetFullName")
    local level = world_name_of(world)
    trace("estado local ok " .. level)
    return {
        pc = pc,
        pawn = pawn,
        world = world,
        level = level,
        x = loc.X or 0, y = loc.Y or 0, z = loc.Z or 0,
        yaw = norm_deg(yaw), pitch = norm_deg(pitch),
        speed = speed,
        flags = flags,
    }
end

-- ------------------------------------------------------------
-- Troca de arquivos com o PoppyMP.exe
-- ------------------------------------------------------------
local seq = 0
local warned_no_dir = false

local function write_local(st)
    local f = io.open(LOCAL_FILE, "w")
    if not f then
        if not warned_no_dir then
            warned_no_dir = true
            log("Nao consegui gravar em " .. LOCAL_FILE)
            log("Rode o PoppyMP.exe (opcao 1) para instalar o servico de rede.")
        end
        return false
    end
    if warned_no_dir then
        warned_no_dir = false
        log("PoppyMP.exe detectado, troca de dados funcionando.")
    end
    seq = seq + 1
    if st then
        f:write(string.format("PMP1 %d %s %s %d %d %d %d %d %d %d\nEND\n",
            seq, CHAPTER, st.level,
            I(st.x), I(st.y), I(st.z),
            I(st.yaw * 10), I(st.pitch * 10), I(st.speed), I(st.flags)))
    else
        -- no menu / carregando: avisa que o jogo esta aberto mas sem personagem
        f:write(string.format("PMP1 %d %s - 0 0 0 0 0 0 0\nEND\n", seq, CHAPTER))
    end
    f:close()
    return true
end

local remote = {
    seq = -1,          -- ultimo numero de sequencia lido
    changed_at = -100, -- quando o numero de sequencia mudou pela ultima vez
    connected = false,
    my_id = 0,
    players = {},      -- lista de jogadores remotos
}

local function read_remote()
    local f = io.open(REMOTE_FILE, "r")
    if not f then return false end
    local data = f:read("a")
    f:close()
    if not data or #data < 8 then return false end
    -- arquivo incompleto (o exe ainda estava escrevendo): ignora esta leitura
    if not data:find("\nEND%s*$") then return false end

    local lines = {}
    for line in data:gmatch("[^\r\n]+") do lines[#lines + 1] = line end
    local magic, rseq, conn, myid, count = lines[1]:match("^(%S+)%s+(%-?%d+)%s+(%d+)%s+(%d+)%s+(%d+)")
    if magic ~= "PMP1" then return false end
    rseq = tonumber(rseq)
    if rseq == remote.seq then return true end   -- nada novo

    remote.seq = rseq
    remote.changed_at = NOW
    remote.connected = (conn == "1")
    remote.my_id = tonumber(myid) or 0

    local list = {}
    count = tonumber(count) or 0
    for i = 2, #lines do
        if #list >= count then break end
        local id, name, chap, level, x, y, z, yaw, pitch, speed, flags =
            lines[i]:match("^(%d+)%s+(%S+)%s+(%S+)%s+(%S+)%s+(%-?%d+)%s+(%-?%d+)%s+(%-?%d+)%s+(%-?%d+)%s+(%-?%d+)%s+(%-?%d+)%s+(%-?%d+)")
        if id then
            list[#list + 1] = {
                id = tonumber(id), name = name, chapter = chap, level = level,
                x = tonumber(x), y = tonumber(y), z = tonumber(z),
                yaw = tonumber(yaw) / 10, pitch = tonumber(pitch) / 10,
                speed = tonumber(speed), flags = tonumber(flags),
            }
        end
    end
    remote.players = list
    return true
end

-- ------------------------------------------------------------
-- Recursos (modelo, animacoes, classes)
-- ------------------------------------------------------------
local assets = {
    searched_at = -100,
    mesh = nil,          -- USkeletalMesh do Hazmat
    mesh_source = nil,
    fallback_mesh = nil, -- UStaticMesh (cilindro)
    anims = {},          -- idle / walk / run
    anim_tried = {},     -- quando cada animacao foi procurada pela ultima vez
    grabpack = nil,      -- USkeletalMesh da mochila
    warned = false,
}

local function find_object(path)
    trace("StaticFindObject " .. tostring(path))
    local ok, obj = pcall(StaticFindObject, path)
    if ok and valid(obj) then return obj end
    return nil
end

-- Aceita "/Game/Pasta/Asset" ou "/Game/Pasta/Asset.Asset"
local function resolve_asset(path)
    if type(path) ~= "string" or path == "" then return nil end
    local pkg, obj = path, path
    local dot = path:find("%.[^/]*$")
    if dot then
        pkg = path:sub(1, dot - 1)
    else
        obj = path .. "." .. (path:match("([^/]+)$") or "")
    end
    local found = find_object(obj)
    if found then return found end
    if LoadAsset then
        -- O LoadAsset do UE4SS consulta o Asset Registry pelo caminho completo
        -- ("Pacote.Nome"); tentamos esse formato primeiro e depois so o pacote.
        for _, candidate in ipairs({ obj, pkg }) do
            trace("LoadAsset " .. candidate)
            pcall(LoadAsset, candidate)
            found = find_object(obj)
            if found then break end
        end
    end
    if not found then
        -- arquivos de mod (.pak do PoppyMP) nao estao no Asset Registry do jogo: carrega direto
        -- pelo caminho (FAssetData::GetAsset -> LoadObject)
        local name = obj:match("%.([^%.]+)$") or ""
        local helpers = find_object("/Script/AssetRegistry.Default__AssetRegistryHelpers")
        if helpers then
            local ok, res = pcall(function()
                return helpers:GetAsset({ ObjectPath = FName(obj), PackageName = FName(pkg),
                    PackagePath = FName(pkg:match("^(.*)/[^/]*$") or pkg), AssetName = FName(name),
                    AssetClass = FName("SkeletalMesh") })
            end)
            if ok and res and valid(res) then found = res end
            if not found then found = find_object(obj) end
            assets.load_note = assets.load_note or {}
            if not assets.load_note[obj] then
                assets.load_note[obj] = true
                log("Carregar " .. obj .. ": " .. (found and "ok" or ("nao achou (" .. tostring(res) .. ")")))
            end
        end
    end
    return found
end


-- Material do Hazmat do pak do PoppyMP: se o material proprio nao aparecer no jogo (sombra cinza),
-- usa um material do proprio jogo (que ja funciona em personagem) e so troca as texturas.
assets.nm = function(o)
    local ok, n = pcall(function() return o:GetFName():ToString() end)
    return ok and n or "?"
end
assets.tex_params = function(mi)
    local out = {}
    pcall(function()
        mi.TextureParameterValues:ForEach(function(_, e)
            local v = e:get()
            local okn, n = pcall(function() return v.ParameterInfo.Name:ToString() end)
            if okn and n then out[#out + 1] = n end
        end)
    end)
    return out
end
assets.pick_param = function(names, keys)
    for _, k in ipairs(keys) do
        for _, n in ipairs(names) do
            if n:lower():find(k, 1, true) then return n end
        end
    end
    return nil
end
assets.find_parent_material = function()
    -- 3.8.6: o material escolhido no MENU e descarregado quando o capitulo carrega. Usar o ponteiro
    -- velho em CreateDynamicMaterialInstance era o "Fatal error" na hora de comecar o capitulo.
    if assets.parent_mat then
        if valid(assets.parent_mat.mat) and assets.parent_mat.level == current_level then return assets.parent_mat end
        assets.parent_mat, assets.parent_saved_tried, assets.parent_retry_at = nil, nil, nil
    end
    if assets.parent_mat == false and NOW < (assets.parent_retry_at or 0) then return nil end
    -- o material escolhido da outra vez (sempre o mesmo: o boneco nao fica preto num lugar e certo no outro)
    if not assets.parent_saved_tried then
        assets.parent_saved_tried = true
        local f = io.open(MOD_DIR .. "/material_" .. CHAPTER .. ".txt", "r")
        if f then
            local pth = (f:read("*l") or ""):gsub("%s+$", "")
            f:close()
            local m = pth ~= "" and resolve_asset(pth) or nil
            if m then
                assets.parent_mat = { mat = m, names = assets.tex_params(m), level = current_level }
                log("Material do jogo para o Hazmat (salvo): " .. pth)
                return assets.parent_mat
            end
        end
    end
    if cfg.HazmatParentMaterial ~= "" then
        local m = resolve_asset(cfg.HazmatParentMaterial)
        if m then
            assets.parent_mat = { mat = m, names = assets.tex_params(m), level = current_level }
            log("Material do jogo para o Hazmat (config): " .. assets.nm(m) .. " (" .. table.concat(assets.parent_mat.names, ", ") .. ")")
            return assets.parent_mat
        end
    end
    assets.parent_mat = false
    -- procura entre os materiais do jogo carregados: um de personagem com cor e relevo trocaveis
    local BASE = { "basecolor", "base color", "albedo", "diffuse", "base", "color", "col" }
    local cands = {}
    local ok, all = pcall(FindAllOf, "MaterialInstanceConstant")
    if ok and all then
        for _, m in pairs(all) do
            if valid(m) then
                local names = assets.tex_params(m)
                local pb = assets.pick_param(names, BASE)
                -- so serve material que o jogo preparou para personagem animado (senao vira cinza)
                local skel = nil
                if pb then
                    local okb, base = pcall(function() return m:GetBaseMaterial() end)
                    if okb and valid(base) then
                        local okf, f = pcall(function() return base.bUsedWithSkeletalMesh end)
                        if okf then skel = (f == true) end
                    end
                end
                if pb and skel ~= false then
                    local n = assets.nm(m):lower()
                    local score = 10
                    if assets.pick_param(names, { "normal", "nrm" }) then score = score + 10 end
                    if assets.pick_param(names, { "orm", "rough", "mask", "rma", "arm" }) then score = score + 4 end
                    for _, k in ipairs({ "char", "huggy", "poppy", "player", "hand", "skin", "body", "suit", "kissy", "mommy",
                                         "toy", "monster", "creature", "costume", "cloth" }) do
                        if n:find(k, 1, true) then score = score + 15 break end
                    end
                    for _, k in ipairs({ "decal", "glass", "water", "ui", "particle", "fx", "emiss", "light", "sky", "fog", "terrain", "foliage" }) do
                        if n:find(k, 1, true) then score = score - 30 break end
                    end
                    if skel == true then score = score + 25 end
                    if assets.pick_param(names, { "emissive", "emiss", "glow" }) then score = score - 20 end
                    if n:find("eye", 1, true) then score = score - 20 end
                    cands[#cands + 1] = { mat = m, names = names, score = score, skel = skel }
                end
            end
        end
    end
    table.sort(cands, function(x, y) return x.score > y.score end)
    for i = 1, math.min(8, #cands) do
        log(string.format("  material candidato %d: %s (pontos %d; personagem: %s; texturas: %s)", i, assets.nm(cands[i].mat),
            cands[i].score, tostring(cands[i].skel), table.concat(cands[i].names, ", ")))
    end
    if cands[1] and cands[1].score >= 20 and cands[1].skel ~= false then
        assets.parent_mat = cands[1]
        assets.parent_mat.level = current_level
        log("Material do jogo para o Hazmat: " .. assets.nm(cands[1].mat))
        pcall(function()
            local fn = cands[1].mat:GetFullName()
            local pth = tostring(fn):match("^%S+%s+(.+)$")
            if pth then
                pth = pth:gsub("%..*$", "")
                local f = io.open(MOD_DIR .. "/material_" .. CHAPTER .. ".txt", "w")
                if f then f:write(pth .. "\n") f:close() end
            end
        end)
    else
        assets.parent_retry_at = NOW + 8
        log("Material do jogo para o Hazmat: nenhum material de personagem com textura trocavel (" .. #cands .. " vistos).")
    end
    return assets.parent_mat or nil
end
assets.game_material = function(comp, what)
    if not cfg.HazmatGameMaterial then return end
    if not tostring(assets.mesh_source or ""):find("/Game/Mods/PoppyMP", 1, true) then return end
    local par = assets.find_parent_material()
    if not par or not valid(par.mat) or not valid(comp) then return false end
    local sets = what == "hazmat" and { { "T_Hazmat2_0" } }
        or { { "T_Grabpack_3" }, { "T_RedHandOld" }, { "T_BlueHandOld" } }
    for slot, base in ipairs(sets) do
        local okd, mid = pcall(function() return comp:CreateDynamicMaterialInstance(slot - 1, par.mat, FName("None")) end)
        if okd and valid(mid) then
            for suffix, keys in pairs({ _BC = { "base", "albedo", "diffuse", "color", "col" }, _N = { "normal", "nrm" },
                                        _ORM = { "orm", "rough", "mask", "rma", "arm" } }) do
                local pn = assets.pick_param(par.names, keys)
                local tex = resolve_asset("/Game/Mods/PoppyMP/Textures/" .. base[1] .. suffix)
                if pn and tex and valid(mid) then pcall(function() mid:SetTextureParameterValue(FName(pn), tex) end) end
            end
        end
    end
    if not assets["gm_logged_" .. what] then
        assets["gm_logged_" .. what] = true
        log("Textura do " .. what .. " aplicada com o material do jogo.")
    end
    return true
end

local function search_assets()
    assets.searched_at = NOW

    if not valid(assets.mesh) then
        assets.mesh = nil
        for _, path in ipairs(cfg.ModelPaths) do
            local m = resolve_asset(path)
            if m then
                assets.mesh = m
                assets.mesh_source = path
                break
            end
        end
        if not assets.mesh and cfg.ModelKeyword ~= "" then
            local key = cfg.ModelKeyword:lower()
            trace("FindAllOf SkeletalMesh")
            local ok, all = pcall(FindAllOf, "SkeletalMesh")
            trace("FindAllOf SkeletalMesh ok")
            if ok and all then
                for _, m in pairs(all) do
                    if valid(m) then
                        local okn, full = pcall(function() return m:GetFullName() end)
                        if okn and full and tostring(full):lower():find(key, 1, true) then
                            assets.mesh = m
                            assets.mesh_source = tostring(full)
                            break
                        end
                    end
                end
            end
        end
        if assets.mesh then
            local src = tostring(assets.mesh_source):gsub("^SkeletalMesh ", ""):gsub("%.[^/]*$", "")
            if src ~= assets.logged_src then
                assets.logged_src = src
                log("Modelo do jogador encontrado: " .. src)
            end
            assets.warned = false
        elseif not assets.warned then
            assets.warned = true
            log("Este capitulo nao tem o Hazmat do jogo: os outros jogadores aparecem com o Hazmat montado pelo mod.")
        end
    end

    if cfg.FallbackShape and not valid(assets.fallback_mesh) then
        assets.fallback_mesh = nil
        for _, path in ipairs({
            "/Engine/BasicShapes/Cylinder", "/Engine/BasicShapes/Cube", "/Engine/BasicShapes/Sphere",
            "/Engine/EngineMeshes/Cylinder", "/Engine/EngineMeshes/Cube", "/Engine/EngineMeshes/Sphere",
        }) do
            local m = resolve_asset(path)
            if m then
                assets.fallback_mesh = m
                assets.fallback_source = path
                break
            end
        end
        -- tamanho do boneco simples: ajusta a escala para ~55 cm x 175 cm
        assets.fallback_scale = { X = 0.55, Y = 0.55, Z = 1.75 }
        if assets.fallback_mesh then
            local okb, b = pcall(function() return assets.fallback_mesh:GetBounds() end)
            local ext = okb and b and b.BoxExtent
            if ext and (ext.X or 0) > 1 and (ext.Y or 0) > 1 and (ext.Z or 0) > 1 then
                assets.fallback_scale = { X = 27.5 / ext.X, Y = 27.5 / ext.Y, Z = 87.5 / ext.Z }
            end
            if assets.logged_fallback ~= assets.fallback_source then
                assets.logged_fallback = assets.fallback_source
                log("Boneco simples: " .. tostring(assets.fallback_source))
            end
        elseif not assets.warned_shape then
            assets.warned_shape = true
            log("Nenhuma forma simples encontrada neste capitulo: os outros jogadores aparecem so com o nome.")
        end
    end

    if cfg.GrabpackMesh ~= "" and not valid(assets.grabpack) then
        assets.grabpack = resolve_asset(cfg.GrabpackMesh)
        if assets.grabpack and not assets.grabpack_logged then
            assets.grabpack_logged = true
            log("Mochila encontrada: " .. cfg.GrabpackMesh)
        end
    end
end

-- O jogo descarta da memoria animacoes que ninguem esta usando; por isso a
-- animacao e procurada de novo sempre que estiver invalida (no maximo a cada 3 s).
local ANIM_PATHS = { idle = "AnimIdle", walk = "AnimWalk", run = "AnimRun" }
assets.anim_defaults = {   -- (na tabela assets: o arquivo ja usa 200 variaveis locais)
    ch5_pro = { idle = "/Game/ch5_pro/Characters/Hazmat/Animations/A_Idle",
                walk = "/Game/ch5_pro/Characters/Hazmat/Animations/A_Walk_Fwd",
                run = "/Game/ch5_pro/Characters/Hazmat/Animations/A_Run_Fwd" },
    mods = { idle = "/Game/Mods/PoppyMP/A_Idle", walk = "/Game/Mods/PoppyMP/A_Walk_Fwd", run = "/Game/Mods/PoppyMP/A_Run_Fwd" },
}
local function get_anim(key)
    local a = assets.anims[key]
    if valid(a) then return a end
    local path = cfg[ANIM_PATHS[key]]
    if not path or path == "" then
        -- sem caminho no config: animacoes do Cap. 5 (do proprio jogo, ou do pak do PoppyMP)
        local src = tostring(assets.mesh_source or "")
        local set = src:find("/Game/Mods/PoppyMP", 1, true) and assets.anim_defaults.mods or assets.anim_defaults[CHAPTER]
        path = set and set[key]
    end
    if not path or path == "" then return nil end
    if NOW - (assets.anim_tried[key] or -100) < 3 then return nil end
    assets.anim_tried[key] = NOW
    a = resolve_asset(path)
    assets.anims[key] = a
    return a
end

-- ------------------------------------------------------------
-- Fantasmas (os outros jogadores)
-- ------------------------------------------------------------
local ghosts = {}          -- id -> ghost
local ghosts_visible = true
local current_level = nil

local function destroy_actor(actor)
    if valid(actor) then
        pcall(function() actor:K2_DestroyActor() end)
    end
end

local function destroy_ghost(g)
    for _, sd in ipairs({ "l", "r" }) do
        if g.hoses and g.hoses[sd] then destroy_actor(g.hoses[sd]) end
    end
    g.hoses, g.guns = nil, nil
    destroy_actor(g.pack)
    destroy_actor(g.body)
    destroy_actor(g.tag)
    g.pack = nil
    g.body = nil
    g.tag = nil
    for _, side in ipairs({ "l", "r" }) do
        local h = g.hands and g.hands[side]
        if h then
            destroy_actor(h.hand)
            destroy_actor(h.cable)
            for _, bd in ipairs(h.beads or {}) do destroy_actor(bd) end
            h.beads = nil
        end
    end
    g.hands = nil
    destroy_actor(g.boxpack)
    g.boxpack = nil
    -- GrabPack de pecas do jogo (4.4.0); coop_life ainda nao existe aqui no arquivo, entao direto pela tabela
    if g.ggp then
        for _, k in ipairs({ "pack", "gun_l", "gun_r", "hose_l", "hose_r" }) do destroy_actor(g.ggp[k]) end
    end
    g.ggp = nil
end

local function clear_ghosts(destroy)
    for id, g in pairs(ghosts) do
        if destroy then destroy_ghost(g) end
        ghosts[id] = nil
    end
end

invalidate_caches = function()
    -- Chamado quando o mapa vai trocar: os atores antigos morrem junto
    -- com o mundo, entao so esquecemos as referencias.
    clear_ghosts(false)
    cached_pc = nil
    current_level = nil
    local_state = nil
    assets.mesh = nil
    assets.fallback_mesh = nil
    assets.anims = {}
    assets.anim_tried = {}
    assets.grabpack = nil
    assets.pack_cal = nil
    assets.pack_cal_at = -100
    assets.searched_at = -100
    if assets.drop_map_assets then assets.drop_map_assets() end
    if ui_map_change_hook then ui_map_change_hook() end
end

local function spawn_actor(world, class_path, x, y, z, rot)
    local cls = find_object(class_path)
    if not cls then return nil end
    trace("SpawnActor " .. class_path)
    local ok, actor = pcall(function()
        return world:SpawnActor(cls, { X = x, Y = y, Z = z }, rot or { Pitch = 0, Yaw = 0, Roll = 0 })
    end)
    trace("SpawnActor ok=" .. tostring(ok))
    if ok and valid(actor) then return actor end
    return nil
end

-- ------------------------------------------------------------
-- Hazmat montado na hora (capitulos sem o modelo dentro do jogo)
-- Le hazmat_mesh.lua (gerado do Hazmat.fbx: partes rigidas, cores solidas) e
-- monta o boneco com ProceduralMeshComponent. Se o capitulo nao tiver essa
-- peca, monta o mesmo boneco com formas basicas (cilindros/esferas).
-- Bracos e pernas balancam ao andar.
-- ------------------------------------------------------------
local hz_proc = (function()   -- (funcao propria: o arquivo ja usa quase 200 variaveis locais)
    local api = {}
    local function obj_name(o)
        local ok, n = pcall(function() return o:GetFName():ToString() end)
        return ok and n or "?"
    end
    local data, mode, why = nil, nil, nil
    local broken_proc = false
    local cls = {}
    local IDENT = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = 0, Y = 0, Z = 0 }, Scale3D = { X = 1, Y = 1, Z = 1 } }

    local function load_data()
        if data ~= nil then return data end
        local ok, d = pcall(require, "hazmat_mesh")
        data = (ok and type(d) == "table" and d.parts) and d or false
        if not data then log("Hazmat montado: hazmat_mesh.lua nao encontrado na pasta Scripts.") end
        return data
    end

    local function prepare()
        if mode ~= nil then return mode end
        if not cfg.ProcHazmat or not load_data() then mode = false return mode end
        cls.scene = find_object("/Script/Engine.SceneComponent")
        cls.smc = find_object("/Script/Engine.StaticMeshComponent")
        cls.pmc = find_object("/Script/ProceduralMeshComponent.ProceduralMeshComponent")
        cls.mat = resolve_asset("/Engine/BasicShapes/BasicShapeMaterial")
        cls.cyl = resolve_asset("/Engine/BasicShapes/Cylinder")
        cls.sphere = resolve_asset("/Engine/BasicShapes/Sphere")
        cls.cube = resolve_asset("/Engine/BasicShapes/Cube")
        if not cls.scene or not cls.smc then mode = false return mode end
        if cls.pmc and not broken_proc then mode = "mesh"
        elseif cls.cyl and cls.sphere then mode = "prims"
        else mode = false end
        log("Hazmat montado: modo " .. tostring(mode) .. (cls.pmc and "" or " (este capitulo nao tem ProceduralMeshComponent)"))
        return mode
    end

    local function add_comp(actor, c, parent, loc, rot, scale)
        local ok, comp = pcall(function() return actor:AddComponentByClass(c, true, IDENT, false) end)
        if not ok or not valid(comp) then return nil end
        pcall(function() comp:SetMobility(2) end)
        if parent then pcall(function() comp:K2_AttachToComponent(parent, FName("None"), 2, 2, 2, false) end) end
        pcall(function()
            comp:K2_SetRelativeLocationAndRotation({ X = loc[1], Y = loc[2], Z = loc[3] },
                { Pitch = rot and rot[1] or 0, Yaw = rot and rot[2] or 0, Roll = rot and rot[3] or 0 }, false, {}, true)
        end)
        if scale then pcall(function() comp:SetRelativeScale3D({ X = scale[1], Y = scale[2], Z = scale[3] }) end) end
        return comp
    end

    local function color_of(i)
        local c = data.colors[(i or 0) + 1] or { 0.6, 0.45, 0.05 }
        return { R = c[1], G = c[2], B = c[3], A = 1 }
    end

    local function paint(comp, index, color)
        if not cls.mat then return end
        pcall(function()
            local mid = comp:CreateDynamicMaterialInstance(index, cls.mat, FName("None"))
            if valid(mid) then mid:SetVectorParameterValue(FName("Color"), color) end
        end)
    end

    -- chama CreateMeshSection_LinearColor com os parametros na ordem desta versao da Unreal
    local section_fn = nil
    local function create_section(pmc, idx, sec)
        local verts, tris, norms = {}, {}, {}
        local v, n = sec.v, sec.n
        for i = 1, #v, 3 do
            verts[#verts + 1] = { X = v[i], Y = v[i + 1], Z = v[i + 2] }
            norms[#norms + 1] = { X = n[i], Y = n[i + 1], Z = n[i + 2] }
        end
        local t = sec.t
        for i = 1, #t do tris[i] = t[i] end
        -- os dois lados de cada triangulo: o boneco nunca aparece "do avesso",
        -- seja qual for o lado da frente que esta versao da Unreal usa
        local nt = #t
        for i = 1, nt, 3 do
            tris[nt + i], tris[nt + i + 1], tris[nt + i + 2] = t[i], t[i + 2], t[i + 1]
        end
        local byname = {
            SectionIndex = idx, Vertices = verts, Triangles = tris, Normals = norms,
            UV0 = {}, UV1 = {}, UV2 = {}, UV3 = {}, VertexColors = {}, Tangents = {},
            bCreateCollision = false, bSRGBConversion = false,
        }
        if not section_fn then
            section_fn = {}
            pcall(function()
                local c = pmc:GetClass()
                local f = nil
                local depth = 0
                while valid(c) and not f and depth < 6 do
                    c:ForEachFunction(function(fn)
                        if not f and obj_name(fn) == "CreateMeshSection_LinearColor" then f = fn end
                    end)
                    c = c:GetSuperStruct()
                    depth = depth + 1
                end
                if f then
                    f:ForEachProperty(function(pr)
                        local pn = obj_name(pr)
                        if pn ~= "ReturnValue" then section_fn[#section_fn + 1] = pn end
                    end)
                end
            end)
            if #section_fn == 0 then
                -- ordem conhecida (UE5: UV1..UV3 e bSRGBConversion; UE4: sem eles)
                section_fn = { "SectionIndex", "Vertices", "Triangles", "Normals", "UV0", "UV1", "UV2", "UV3",
                               "VertexColors", "Tangents", "bCreateCollision", "bSRGBConversion" }
                section_fn.guess = true
            end
        end
        local args = {}
        for i, pn in ipairs(section_fn) do args[i] = byname[pn] end
        local ok, err = pcall(function() pmc:CreateMeshSection_LinearColor(table.unpack(args, 1, #section_fn)) end)
        if not ok and section_fn.guess then
            -- talvez seja UE4 (sem UV1..UV3 / bSRGBConversion)
            section_fn = { "SectionIndex", "Vertices", "Triangles", "Normals", "UV0", "VertexColors", "Tangents", "bCreateCollision" }
            args = {}
            for i, pn in ipairs(section_fn) do args[i] = byname[pn] end
            ok, err = pcall(function() pmc:CreateMeshSection_LinearColor(table.unpack(args, 1, #section_fn)) end)
        end
        return ok, err
    end

    -- mochila desenhada por codigo: +X = frente do corpo (ela fica para tras, em -X)
    local function pack_geometry()
        local secs = {
            { c = { 0.20, 0.21, 0.23 }, v = {}, n = {}, t = {} },   -- corpo (metal escuro)
            { c = { 0.62, 0.64, 0.67 }, v = {}, n = {}, t = {} },   -- cilindros (metal claro)
            { c = { 0.07, 0.07, 0.08 }, v = {}, n = {}, t = {} },   -- borracha / alcas
            { c = { 0.15, 0.55, 1.00 }, v = {}, n = {}, t = {} },   -- luz
        }
        local function vert(sec, x, y, z, nx, ny, nz)
            local v, n = sec.v, sec.n
            v[#v + 1], v[#v + 2], v[#v + 3] = x, y, z
            n[#n + 1], n[#n + 2], n[#n + 3] = nx, ny, nz
            return #v / 3 - 1
        end
        local function quad(sec, a, b, c, d, nx, ny, nz)
            local i1 = vert(sec, a[1], a[2], a[3], nx, ny, nz)
            local i2 = vert(sec, b[1], b[2], b[3], nx, ny, nz)
            local i3 = vert(sec, c[1], c[2], c[3], nx, ny, nz)
            local i4 = vert(sec, d[1], d[2], d[3], nx, ny, nz)
            local t = sec.t
            t[#t + 1], t[#t + 2], t[#t + 3] = i1, i2, i3
            t[#t + 1], t[#t + 2], t[#t + 3] = i1, i3, i4
        end
        local function box(sec, cx, cy, cz, hx, hy, hz)
            local x0, x1, y0, y1, z0, z1 = cx - hx, cx + hx, cy - hy, cy + hy, cz - hz, cz + hz
            quad(sec, { x1, y0, z0 }, { x1, y1, z0 }, { x1, y1, z1 }, { x1, y0, z1 }, 1, 0, 0)
            quad(sec, { x0, y1, z0 }, { x0, y0, z0 }, { x0, y0, z1 }, { x0, y1, z1 }, -1, 0, 0)
            quad(sec, { x0, y1, z0 }, { x1, y1, z0 }, { x1, y1, z1 }, { x0, y1, z1 }, 0, 1, 0)
            quad(sec, { x1, y0, z0 }, { x0, y0, z0 }, { x0, y0, z1 }, { x1, y0, z1 }, 0, -1, 0)
            quad(sec, { x0, y0, z1 }, { x1, y0, z1 }, { x1, y1, z1 }, { x0, y1, z1 }, 0, 0, 1)
            quad(sec, { x0, y1, z0 }, { x1, y1, z0 }, { x1, y0, z0 }, { x0, y0, z0 }, 0, 0, -1)
        end
        local function cyl(sec, cx, cy, cz, r, hh, seg)
            for i = 0, seg - 1 do
                local a0, a1 = (i / seg) * math.pi * 2, ((i + 1) / seg) * math.pi * 2
                local c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)
                local nx, ny = math.cos((a0 + a1) / 2), math.sin((a0 + a1) / 2)
                quad(sec, { cx + c0 * r, cy + s0 * r, cz - hh }, { cx + c1 * r, cy + s1 * r, cz - hh },
                          { cx + c1 * r, cy + s1 * r, cz + hh }, { cx + c0 * r, cy + s0 * r, cz + hh }, nx, ny, 0)
                quad(sec, { cx, cy, cz + hh }, { cx + c0 * r, cy + s0 * r, cz + hh }, { cx + c1 * r, cy + s1 * r, cz + hh },
                          { cx, cy, cz + hh }, 0, 0, 1)
                quad(sec, { cx, cy, cz - hh }, { cx + c1 * r, cy + s1 * r, cz - hh }, { cx + c0 * r, cy + s0 * r, cz - hh },
                          { cx, cy, cz - hh }, 0, 0, -1)
            end
        end
        box(secs[1], -7, 0, 0, 7, 15, 19)            -- corpo
        box(secs[1], -8, 0, 21, 5, 11, 2.5)          -- tampa
        box(secs[3], -8, 0, -21, 6, 13, 2.5)         -- base
        box(secs[3], -2, 0, 24, 2, 4, 3)             -- alca
        cyl(secs[2], -15, 10.5, 0, 5, 15, 14)        -- cilindros
        cyl(secs[2], -15, -10.5, 0, 5, 15, 14)
        cyl(secs[3], -15, 10.5, 15.5, 5.6, 1.2, 14)  -- aros
        cyl(secs[3], -15, 10.5, -15.5, 5.6, 1.2, 14)
        cyl(secs[3], -15, -10.5, 15.5, 5.6, 1.2, 14)
        cyl(secs[3], -15, -10.5, -15.5, 5.6, 1.2, 14)
        box(secs[4], -14.4, 0, 8, 0.5, 3.5, 1.2)     -- luz
        box(secs[3], 0.5, 10, 2, 1, 2.5, 18)         -- alcas encostadas nas costas
        box(secs[3], 0.5, -10, 2, 1, 2.5, 18)
        return secs
    end

    -- cria a mochila. Sem "world": presa ao "parent" na posicao relativa loc/rot.
    -- Com "world" ({x,y,z,yaw}): colocada ali e presa ao osso "socket" mantendo a posicao.
    api.pack = function(actor, parent, loc, rot, socket, world)
        if prepare() ~= "mesh" then return nil end
        local comp
        if world then
            local ok
            ok, comp = pcall(function() return actor:AddComponentByClass(cls.pmc, true, IDENT, false) end)
            if not ok or not valid(comp) then return nil end
            pcall(function() comp:SetMobility(2) end)
            pcall(function()
                comp:K2_SetWorldLocationAndRotation({ X = world.x, Y = world.y, Z = world.z },
                    { Pitch = 0, Yaw = world.yaw, Roll = 0 }, false, {}, true)
            end)
            pcall(function() comp:K2_AttachToComponent(parent, FName(socket or "None"), 1, 1, 1, false) end)
        else
            comp = add_comp(actor, cls.pmc, parent, loc, rot)
            if not comp then return nil end
        end
        local okall = true
        for i, sec in ipairs(pack_geometry()) do
            local ok = create_section(comp, i - 1, sec)
            if ok then paint(comp, i - 1, { R = sec.c[1], G = sec.c[2], B = sec.c[3], A = 1 }) else okall = false end
        end
        pcall(function() comp:SetCollisionEnabled(0) end)
        if not okall then pcall(function() comp:K2_DestroyComponent(comp) end) return nil end
        return comp
    end

    -- malha vinda de um arquivo de dados (ex.: armas da GrabPack), com a paleta dele
    -- direcao do braco (ombro -> cotovelo) em repouso, no espaco do corpo
    api.arm_rest = function(sd)
        if not data then return nil end
        for _, part in ipairs(data.parts) do
            if part.name == "lowerarm_" .. sd and part.pivot then
                local v = part.pivot
                local x, y, z = v[1], v[2], v[3]
                local n = math.sqrt(x * x + y * y + z * z)
                if n > 1e-3 then return { x / n, y / n, z / n } end
            end
        end
        return nil
    end

    api.custom_mesh = function(actor, sections, colors)
        if prepare() ~= "mesh" then return nil end
        local ok, comp = pcall(function() return actor:AddComponentByClass(cls.pmc, true, IDENT, false) end)
        if not ok or not valid(comp) then return nil end
        pcall(function() comp:SetMobility(2) end)
        local okall = true
        for i, sec in ipairs(sections) do
            if create_section(comp, i - 1, sec) then
                local c = colors[(sec.color or 0) + 1] or { 0.5, 0.5, 0.5 }
                paint(comp, i - 1, { R = c[1], G = c[2], B = c[3], A = 1 })
            else
                okall = false
            end
        end
        pcall(function() comp:SetCollisionEnabled(0) end)
        if not okall then
            pcall(function() comp:K2_DestroyComponent(comp) end)
            return nil
        end
        return comp
    end

    local function section_count(pmc)
        local ok, n = pcall(function() return pmc:GetNumSections() end)
        return ok and tonumber(n) or nil
    end

    api.spawn = function(world, g)
        if not prepare() then return nil end
        local actor = spawn_actor(world, "/Script/Engine.StaticMeshActor", g.cx, g.cy, g.cz)
        if not actor then return nil end
        local root = actor.StaticMeshComponent
        if not valid(root) then destroy_actor(actor) return nil end
        pcall(function() root:SetMobility(2) end)
        pcall(function() actor:SetActorEnableCollision(false) end)
        local piv = {}
        local okall = true
        for _, part in ipairs(data.parts) do
            local parent = part.parent and piv[part.parent] or root
            local pc = add_comp(actor, cls.scene, parent, part.pivot)
            if not pc then okall = false break end
            piv[part.name] = pc
            if mode == "mesh" then
                local pmc = add_comp(actor, cls.pmc, pc, { 0, 0, 0 })
                if not pmc then okall = false break end
                pcall(function() pmc:SetCollisionEnabled(0) end)
                for i, sec in ipairs(part.sections) do
                    local ok, err = create_section(pmc, i - 1, sec)
                    if not ok then
                        report_error("Hazmat montado", "CreateMeshSection falhou: " .. tostring(err))
                        okall = false
                        break
                    end
                    paint(pmc, i - 1, color_of(sec.color))
                end
                if okall and #part.sections > 0 and section_count(pmc) == 0 then
                    report_error("Hazmat montado", "a malha ficou vazia (listas nao chegaram na Unreal)")
                    okall = false
                end
                if not okall then break end
            else
                for _, pr in ipairs(part.prims) do
                    local mesh = (pr.shape == "sphere") and cls.sphere or ((pr.shape == "cube" and cls.cube) or cls.cyl)
                    local mc = add_comp(actor, cls.smc, pc, pr.c, pr.rot, pr.s)
                    if mc then
                        pcall(function() mc:SetStaticMesh(mesh) end)
                        pcall(function() mc:SetCollisionEnabled(0) end)
                        paint(mc, 0, color_of(pr.color))
                    end
                end
            end
        end
        -- mochila da GrabPack nas costas (caixa cinza)
        local nicepack = nil
        if okall and piv.torso and cfg.ShowGrabpack and cfg.OldGrabpack and mode == "mesh" then
            nicepack = api.pack(actor, piv.torso, { -14, 0, 26 }, { 0, 0, 0 })
            g.hz_pack = nicepack
        end
        if okall and cls.cube and piv.torso and cfg.ShowGrabpack and cfg.OldGrabpack and not nicepack then
            local bp = add_comp(actor, cls.smc, piv.torso, { -22, 0, 28 }, { 0, 0, 0 }, { 0.16, 0.36, 0.42 })
            if bp then
                pcall(function() bp:SetStaticMesh(cls.cube) end)
                pcall(function() bp:SetCollisionEnabled(0) end)
                paint(bp, 0, { R = 0.08, G = 0.08, B = 0.09, A = 1 })
                g.hz_pack = bp
            end
        end
        if not okall then
            destroy_actor(actor)
            if mode == "mesh" then
                broken_proc = true
                mode = nil          -- tenta de novo com formas basicas
                log("Hazmat montado: a malha nao funcionou neste capitulo; usando formas basicas.")
                return api.spawn(world, g)
            end
            return nil
        end
        g.hz = piv
        g.hz_phase = 0
        g.hz_rot = {}
        return actor
    end

    local function set_rot(g, name, pitch, yaw, roll)
        local c = g.hz and g.hz[name]
        if not c then return end
        yaw, roll = yaw or 0, roll or 0
        local o = g.hz_rot[name]
        if type(o) == "table" and math.abs(o[1] - pitch) < 0.4 and math.abs(o[2] - yaw) < 0.4 and math.abs(o[3] - roll) < 0.4 then
            return
        end
        g.hz_rot[name] = { pitch, yaw, roll }
        pcall(function() c:K2_SetRelativeRotation({ Pitch = pitch, Yaw = yaw, Roll = roll }, false, {}, true) end)
    end

    -- Animacao do Hazmat montado (Cap. 1 a 4), feita em codigo:
    --  * bracos descem do "A" do modelo para junto do corpo (o modelo vem de bracos abertos)
    --  * passada no ritmo da velocidade: coxa, joelho dobrando na hora certa, bracos opostos
    --    as pernas, cotovelos dobrados, tronco balanca e inclina, corpo sobe e desce
    --  * parado: respiracao leve; no ar (pulo/queda): pernas encolhidas e bracos abertos
    --  * tudo suavizado: comecar e parar de andar nao da "tranco"
    local ARM_DOWN = 30          -- graus para trazer o braco do "A" para o lado do corpo
    api.animate = function(g, dt, speed)
        dt = math.min(dt or 0, 0.1)
        g.hz_t = (g.hz_t or 0) + dt
        -- velocidade vertical (pulo/queda)
        local vz = 0
        if g.hz_lz and dt > 0 then vz = (g.cz - g.hz_lz) / dt end
        g.hz_lz = g.cz
        g.hz_vz = (g.hz_vz or 0) + (vz - (g.hz_vz or 0)) * math.min(1, dt * 8)
        local air_t = math.abs(g.hz_vz) > 220 and 1 or 0
        g.hz_air = (g.hz_air or 0) + (air_t - (g.hz_air or 0)) * math.min(1, dt * 6)
        -- quanto esta andando (0 parado .. 1 andando .. 1.6 correndo), suavizado
        local target = math.min(1.6, (speed or 0) / 300)
        if target < 0.12 then target = 0 end
        g.hz_amt = (g.hz_amt or 0) + (target - (g.hz_amt or 0)) * math.min(1, dt * 5)
        local amt = g.hz_amt
        g.hz_cr = (g.hz_cr or 0) + (((g.crouch and 1) or 0) - (g.hz_cr or 0)) * math.min(1, dt * 6)
        local cr = g.hz_cr
        local walk = math.min(1, amt)
        local run = math.max(0, amt - 1) / 0.6
        -- ritmo: passos proporcionais a velocidade (passada de ~70 cm)
        local rate = 2 * math.pi * math.max(0.6, (speed or 0) / 140)
        g.hz_phase = (g.hz_phase + dt * rate * math.max(walk, 0.15)) % (2 * math.pi)
        local ph = g.hz_phase
        local sn, cs = math.sin(ph), math.cos(ph)
        local air = g.hz_air
        local ground = 1 - air
        -- pernas
        local A = (22 + 14 * run) * walk * ground
        local swing_l = math.max(0, cs)          -- perna esquerda indo para frente
        local swing_r = math.max(0, -cs)
        local knee = (38 + 22 * run) * walk * ground
        set_rot(g, "thigh_l", A * sn * (1 - 0.5 * cr) + 28 * air + 70 * cr)
        set_rot(g, "thigh_r", -A * sn * (1 - 0.5 * cr) + 18 * air + 70 * cr)
        set_rot(g, "calf_l", -(4 * walk + knee * swing_l) * ground - 45 * air - 110 * cr)
        set_rot(g, "calf_r", -(4 * walk + knee * swing_r) * ground - 35 * air - 110 * cr)
        -- bracos (opostos as pernas), descidos para o lado do corpo
        local breath = math.sin(g.hz_t * 1.6)
        local B = (16 + 18 * run) * walk * ground
        local open = ARM_DOWN - 22 * air - 1.5 * breath * (1 - walk)
        set_rot(g, "upperarm_l", -B * sn + 2 + 18 * air, 0, -open)
        set_rot(g, "upperarm_r", B * sn + 2 + 18 * air, 0, open)
        local elbow = -8 + 20 * walk + 30 * run + 25 * air
        set_rot(g, "lowerarm_l", elbow + 6 * walk * math.max(0, -sn))
        set_rot(g, "lowerarm_r", elbow + 6 * walk * math.max(0, sn))
        -- braco mirando a mao lancada (o cabo sai na direcao certa)
        g.aim_ok = false
        for _, sd in ipairs({ "l", "r" }) do
            local am = g.aim and g.aim[sd]
            if am and NOW - am.at < 0.4 then
                local a0 = api.arm_rest(sd)
                if a0 then
                    -- direcao no espaco do corpo (sem o giro do corpo)
                    local cy, sy = math.cos(math.rad(-(g.cyaw or 0))), math.sin(math.rad(-(g.cyaw or 0)))
                    local d = { am.dir.x * cy - am.dir.y * sy, am.dir.x * sy + am.dir.y * cy, am.dir.z }
                    -- giro que leva o braco em repouso (a0) ate d
                    local kx, ky, kz = a0[2] * d[3] - a0[3] * d[2], a0[3] * d[1] - a0[1] * d[3], a0[1] * d[2] - a0[2] * d[1]
                    local sn = math.sqrt(kx * kx + ky * ky + kz * kz)
                    local cs = a0[1] * d[1] + a0[2] * d[2] + a0[3] * d[3]
                    local function rotv(v)
                        if sn < 1e-5 then return v end
                        local k = { kx / sn, ky / sn, kz / sn }
                        local kv = { k[2] * v[3] - k[3] * v[2], k[3] * v[1] - k[1] * v[3], k[1] * v[2] - k[2] * v[1] }
                        local kd = (k[1] * v[1] + k[2] * v[2] + k[3] * v[3]) * (1 - cs)
                        return { v[1] * cs + kv[1] * sn + k[1] * kd, v[2] * cs + kv[2] * sn + k[2] * kd, v[3] * cs + kv[3] * sn + k[3] * kd }
                    end
                    local X, Z = rotv({ 1, 0, 0 }), rotv({ 0, 0, 1 })
                    local pitch = math.deg(math.asin(math.max(-1, math.min(1, X[3]))))
                    local yaw = math.deg(math.atan(X[2], X[1]))
                    local sp, cp = math.sin(math.rad(pitch)), math.cos(math.rad(pitch))
                    local syw, cyw = math.sin(math.rad(yaw)), math.cos(math.rad(yaw))
                    local Y0 = { -syw, cyw, 0 }
                    local Z0 = { -sp * cyw, -sp * syw, cp }
                    local roll = math.deg(math.atan(Z[1] * Y0[1] + Z[2] * Y0[2] + Z[3] * Y0[3], Z[1] * Z0[1] + Z[2] * Z0[2] + Z[3] * Z0[3]))
                    set_rot(g, "upperarm_" .. sd, pitch, yaw, roll)
                    set_rot(g, "lowerarm_" .. sd, 0)
                    g.aim_ok = true
                end
            end
        end
        -- tronco: inclina para frente correndo, gira um pouco com a passada, respira parado
        set_rot(g, "torso", -(3 * walk + 7 * run) - 18 * cr + 0.8 * breath * (1 - walk), 4 * walk * sn * ground, 1.5 * walk * cs * ground)
        set_rot(g, "head", (3 * walk + 6 * run) * 0.8, -3 * walk * sn * ground, 0)
        -- corpo sobe e desce a cada passo
        g.hz_bob = (math.abs(cs) - 0.6) * 2.5 * walk * ground - 38 * cr
    end

    api.reset = function() mode = nil end
    return api
end)()

local function spawn_body(world, g)
    -- 1) Modelo Hazmat (SkeletalMesh)
    if valid(assets.mesh) then
        local actor = spawn_actor(world, "/Script/Engine.SkeletalMeshActor", g.cx, g.cy, g.cz)
        if actor then
            local comp = actor.SkeletalMeshComponent
            if valid(comp) then
                local ok = pcall(function() comp:SetSkeletalMeshAsset(assets.mesh) end)
                if not ok then
                    ok = pcall(function() comp:SetSkeletalMesh(assets.mesh, true) end)
                end
                if ok then
                    pcall(function() actor:SetActorEnableCollision(false) end)
                    local okg, gm = pcall(assets.game_material, comp, "hazmat")
                    g.gm_ok = okg and gm == true
                    local s = cfg.MeshScale
                    pcall(function() actor:SetActorScale3D({ X = s, Y = s, Z = s }) end)
                    g.kind = "hazmat"
                    g.comp = comp
                    g.anim_key = nil
                    destroy_actor(g.pack)
                    g.pack = nil
                    return actor
                end
            end
            destroy_actor(actor)
        end
    end

    -- 2) Hazmat montado na hora (capitulos 1 a 4)
    if hz_proc then
        local actor = hz_proc.spawn(world, g)
        if actor then
            g.kind = "proc"
            g.comp = nil
            return actor
        end
    end

    -- 3) Cilindro simples
    if cfg.FallbackShape and valid(assets.fallback_mesh) then
        local actor = spawn_actor(world, "/Script/Engine.StaticMeshActor", g.cx, g.cy, g.cz)
        if actor then
            local comp = actor.StaticMeshComponent
            if valid(comp) then
                pcall(function() comp:SetMobility(2) end) -- Movable
                pcall(function() comp:SetStaticMesh(assets.fallback_mesh) end)
                pcall(function() actor:SetActorEnableCollision(false) end)
                local sc = assets.fallback_scale or { X = 0.55, Y = 0.55, Z = 1.75 }
                pcall(function() actor:SetActorScale3D({ X = sc.X, Y = sc.Y, Z = sc.Z }) end)
                g.kind = "shape"
                g.comp = nil
                return actor
            end
            destroy_actor(actor)
        end
    end

    g.kind = "none"
    return nil
end

local function spawn_tag(world, g)
    if not cfg.ShowNameTags then return nil end
    local actor = spawn_actor(world, "/Script/Engine.TextRenderActor", g.cx, g.cy, g.cz + cfg.NameTagHeight)
    if not actor then return nil end
    local comp = actor.TextRender
    if valid(comp) then
        pcall(function() comp:SetMobility(2) end)
        pcall(function() comp:K2_SetText(FText(g.name)) end)
        pcall(function() comp:SetWorldSize(cfg.NameTagSize) end)
        pcall(function() comp:SetHorizontalAlignment(1) end) -- centro
        pcall(function() comp:SetTextRenderColor({ R = 255, G = 230, B = 60, A = 255 }) end)
    end
    pcall(function() actor:SetActorEnableCollision(false) end)
    return actor
end

local function move_actor(actor, x, y, z, yaw)
    actor:K2_SetActorLocationAndRotation(
        { X = x, Y = y, Z = z },
        { Pitch = 0, Yaw = yaw, Roll = 0 },
        false, {}, true)
end

local function update_animation(g, speed)
    if g.kind ~= "hazmat" or not valid(g.comp) then return end
    local want = "idle"
    if speed > cfg.RunSpeed then want = "run" elseif speed > cfg.WalkSpeed then want = "walk" end
    -- usa a melhor animacao disponivel (correr -> andar -> parado)
    local order = { run = { "run", "walk", "idle" }, walk = { "walk", "run", "idle" }, idle = { "idle" } }
    for _, key in ipairs(order[want]) do
        if g.anim_key ~= key then
            local anim = get_anim(key)
            if not anim then goto continue end
            if pcall(function() g.comp:PlayAnimation(anim, true) end) then
                g.anim_key = key
                g.anim_rate = nil
            end
        end
        do
            -- passo no ritmo de quem esta andando (andar do Cap. 5 ~190 cm/s, correr ~425 cm/s)
            local base = (g.anim_key == "run") and 425 or ((g.anim_key == "walk") and 190 or nil)
            local rate = base and math.max(0.6, math.min(1.6, speed / base)) or 1
            if not g.anim_rate or math.abs(rate - g.anim_rate) > 0.08 then
                g.anim_rate = rate
                pcall(function() g.comp:SetPlayRate(rate) end)
            end
        end
        do return end
        ::continue::
    end
end

-- mochila: modelo e posicao copiados do seu proprio personagem (GrabpackAuto),
-- ou o GrabpackMesh do config.lua
local function pack_mesh()
    if cfg.GrabpackMesh ~= "" then return assets.grabpack end
    local cal = assets.pack_cal
    if cal and valid(cal.mesh) then return cal.mesh end
    return nil
end

local function attach_grabpack(world, g)
    if not cfg.ShowGrabpack or not cfg.OldGrabpack then return end
    local mesh = pack_mesh()
    if not valid(mesh) or not valid(g.comp) then return end
    local cal = (cfg.GrabpackMesh == "") and assets.pack_cal or nil
    local socket = (cal and cal.socket) or cfg.GrabpackSocket
    local actor = spawn_actor(world, "/Script/Engine.SkeletalMeshActor", g.cx, g.cy, g.cz)
    if not actor then return end
    local comp = actor.SkeletalMeshComponent
    local ok = valid(comp) and (pcall(function() comp:SetSkeletalMeshAsset(mesh) end)
        or pcall(function() comp:SetSkeletalMesh(mesh, true) end))
    if not ok then destroy_actor(actor) return end
    pcall(function() actor:SetActorEnableCollision(false) end)
    local attached = pcall(function()
        actor:K2_AttachToComponent(g.comp, FName(socket), 2, 2, 1, false)
    end)
    if not attached then
        destroy_actor(actor)
        report_error("prender mochila", "K2_AttachToComponent falhou")
        return
    end
    g.pack = actor
    g.pack_comp = comp
    g.pack_tune = -1
end

local function place_grabpack(g)
    if not valid(g.pack_comp) or g.pack_tune == tune_version then return end
    g.pack_tune = tune_version
    local cal = (cfg.GrabpackMesh == "") and assets.pack_cal or nil
    local loc, rot, sc
    if cal then
        -- mesma posicao da mochila no seu personagem (+ ajuste fino PackX/PackY/PackZ/PackScale)
        loc = { X = cal.x + (cfg.PackX or 0), Y = cal.y + (cfg.PackY or 0), Z = cal.z + (cfg.PackZ or 0) }
        rot = { Pitch = cal.pitch, Yaw = cal.yaw, Roll = cal.roll }
        local k = cfg.PackScale or 1
        sc = { X = cal.sx * k, Y = cal.sy * k, Z = cal.sz * k }
    else
        loc = { X = cfg.GrabpackX, Y = cfg.GrabpackY, Z = cfg.GrabpackZ }
        rot = { Pitch = cfg.GrabpackPitch, Yaw = cfg.GrabpackYaw, Roll = cfg.GrabpackRoll }
        local k = cfg.GrabpackScale
        sc = { X = k, Y = k, Z = k }
    end
    pcall(function() g.pack_comp:K2_SetRelativeLocationAndRotation(loc, rot, false, {}, true) end)
    pcall(function() g.pack_comp:SetRelativeScale3D(sc) end)
end

local function update_ghosts(st, dt)
    -- Jogadores remotos que estao no MESMO capitulo e MESMO mapa
    local wanted = {}
    local bridge_alive = (NOW - remote.changed_at) < 3.0
    -- 3.8.6: no menu principal do jogo ninguem e desenhado (o mapa do menu e descarregado ao
    -- comecar o capitulo; o boneco criado ali so servia para guardar ponteiros que morriam)
    local in_menu = tostring(st.level or ""):lower():find("menu", 1, true) ~= nil
    if bridge_alive and remote.connected and ghosts_visible and not in_menu then
        for _, p in ipairs(remote.players) do
            if p.chapter == CHAPTER and p.level == st.level and p.id ~= remote.my_id then
                wanted[p.id] = p
            end
        end
    end

    -- remove quem saiu
    for id, g in pairs(ghosts) do
        if not wanted[id] then
            log(g.name .. " saiu deste mapa.")
            destroy_ghost(g)
            ghosts[id] = nil
        end
    end

    local alpha = 1 - math.exp(-dt * 12)
    if alpha > 1 then alpha = 1 end

    for id, p in pairs(wanted) do
        local g = ghosts[id]
        if not g then
            g = {
                id = id, name = p.name,
                cx = p.x, cy = p.y, cz = p.z, cyaw = p.yaw,
                kind = nil, retry_at = -100,
            }
            ghosts[id] = g
            log(p.name .. " esta neste mapa com voce.")
        end
        g.tx, g.ty, g.tz, g.tyaw, g.speed, g.flags = p.x, p.y, p.z, p.yaw, p.speed, p.flags
        g.cpitch = p.pitch

        -- suavizacao (teleporta se estiver muito longe do alvo)
        local px, py = g.cx, g.cy
        local dx, dy, dz = g.tx - g.cx, g.ty - g.cy, g.tz - g.cz
        if dx * dx + dy * dy + dz * dz > 1500 * 1500 then
            g.cx, g.cy, g.cz, g.cyaw = g.tx, g.ty, g.tz, g.tyaw
        else
            g.cx = g.cx + dx * alpha
            g.cy = g.cy + dy * alpha
            g.cz = g.cz + dz * alpha
            g.cyaw = lerp_angle(g.cyaw, g.tyaw, alpha)
        end
        -- velocidade medida pelo proprio movimento (a informada pelo outro PC
        -- costuma vir zerada em alguns capitulos)
        if dt > 0 then
            local moved = math.sqrt((g.cx - px) ^ 2 + (g.cy - py) ^ 2) / dt
            if moved > 3000 then moved = 0 end   -- teleporte
            g.vel = (g.vel or 0) + (moved - (g.vel or 0)) * math.min(1, dt * 6)
        end

        -- cria os atores se ainda nao existem (ou se morreram)
        if not valid(g.body) then
            g.body = nil
            if NOW >= g.retry_at then
                g.retry_at = NOW + 2.0
                g.body = spawn_body(st.world, g)
            end
        elseif (g.kind == "shape" or g.kind == "proc") and valid(assets.mesh) then
            -- o modelo Hazmat apareceu depois: troca o cilindro pelo modelo
            destroy_actor(g.body)
            g.body = nil
            g.retry_at = -100
            g.anim_key = nil
        end
        if cfg.ShowNameTags and not valid(g.tag) then
            g.tag = nil
            if not g.tag_retry_at or NOW >= g.tag_retry_at then
                g.tag_retry_at = NOW + 2.0
                g.tag = spawn_tag(st.world, g)
            end
        end

        if valid(g.body) then
            local ok, err
            if g.kind == "hazmat" then
                ok, err = pcall(move_actor, g.body, g.cx, g.cy, g.cz + cfg.MeshZOffset, g.cyaw + cfg.MeshYawOffset)
                if g.scale_tune ~= tune_version then
                    g.scale_tune = tune_version
                    local s2 = cfg.MeshScale
                    pcall(function() g.body:SetActorScale3D({ X = s2, Y = s2, Z = s2 }) end)
                end
                update_animation(g, math.max(g.speed or 0, g.vel or 0))
                if not valid(g.pack) then
                    g.pack = nil
                    if valid(pack_mesh()) and NOW >= (g.pack_retry or -100) then
                        g.pack_retry = NOW + 3
                        attach_grabpack(st.world, g)
                    end
                end
                place_grabpack(g)
            elseif g.kind == "proc" then
                ok, err = pcall(move_actor, g.body, g.cx, g.cy, g.cz + cfg.MeshZOffset + (g.hz_bob or 0), g.cyaw)
                if hz_proc then hz_proc.animate(g, dt, math.max(g.speed or 0, g.vel or 0)) end
            else
                ok, err = pcall(move_actor, g.body, g.cx, g.cy, g.cz, g.cyaw)
            end
            if not ok then report_error("mover jogador", err) end
        end
        if g.kind == "hazmat" and valid(g.comp) and not g.gm_ok and cfg.HazmatGameMaterial
            and NOW - (g.gm_try or -100) > 8 then
            g.gm_try = NOW
            local okg, gm = pcall(assets.game_material, g.comp, "hazmat")
            g.gm_ok = okg and gm == true
        end
        if valid(g.tag) then
            -- nome + distancia (e "chamando!" em vermelho por 6 s quando ele aperta F5)
            if NOW - (g.tag_at or -100) > 0.5 then
                g.tag_at = NOW
                local ddx, ddy, ddz = st.x - g.cx, st.y - g.cy, st.z - g.cz
                local dm = math.floor(math.sqrt(ddx * ddx + ddy * ddy + ddz * ddz) / 100 + 0.5)
                local cb = remote.called_by and remote.called_by[g.id]
                local calling = cb and NOW - cb < 6
                local txt = g.name .. "  " .. dm .. " m" .. (calling and (((rawget(_G, "POPPYMP_FORCE_LANG") or cfg.Language) == "pt") and "  CHAMANDO!" or "  CALLING!") or "")
                if txt ~= g.tag_txt then
                    g.tag_txt = txt
                    local tc = g.tag.TextRender
                    pcall(function() tc:K2_SetText(FText(txt)) end)
                    pcall(function()
                        tc:SetTextRenderColor(calling and { R = 255, G = 60, B = 40, A = 255 } or { R = 255, G = 230, B = 60, A = 255 })
                    end)
                end
            end
            -- o nome sempre vira de frente para voce
            local face = math.deg(math.atan(st.y - g.cy, st.x - g.cx))
            local ok, err = pcall(move_actor, g.tag, g.cx, g.cy, g.cz + cfg.NameTagHeight, face)
            if not ok then report_error("mover nome", err) end
        end
    end
end

-- ------------------------------------------------------------
-- Acoes das teclas (executadas dentro do tick, na thread do jogo)
-- ------------------------------------------------------------
local pending = { teleport = false, toggle = false, status = false, menu = false, discovery = false, usmap = false, funcs = false, diag = false }

-- ------------------------------------------------------------
-- Servico de rede (PoppyMP-servico.exe, sem janela)
-- ------------------------------------------------------------
local svc = {
    status = {},
    seq = -1,
    changed_at = -100,
    last_launch = -100,
    missing = false,
    no_exec = false,
}

local function file_exists(path)
    local f = io.open(path, "rb")
    if f then f:close() return true end
    return false
end

local function read_status()
    local f = io.open(STATUS_FILE, "r")
    if not f then return end
    local data = f:read("a")
    f:close()
    if not data or not data:find("\nEND%s*$") then return end
    local seq = tonumber(data:match("^PMP1 (%d+)"))
    if not seq then return end
    if seq ~= svc.seq then
        -- a primeira leitura pode ser um status.txt velho (servico ja fechado): nao conta
        if svc.seq ~= -1 then svc.changed_at = NOW end
        svc.seq = seq
    end
    local st = {}
    for k, v in data:gmatch("\n([%w_]+)=([^\r\n]*)") do st[k] = v end
    svc.status = st
end

local function service_alive()
    return (NOW - svc.changed_at) < 4.0
end

local function ensure_service()
    if service_alive() or (NOW - svc.last_launch) < 15 then return end
    svc.last_launch = NOW
    if not file_exists(SERVICE_EXE) then
        if not svc.missing then
            log("Servico de rede nao encontrado: " .. SERVICE_EXE)
            log("Rode o PoppyMP.exe e escolha a opcao 1 (Instalar).")
        end
        svc.missing = true
        return
    end
    svc.missing = false
    if type(os) ~= "table" or type(os.execute) ~= "function" then
        svc.no_exec = true
        return
    end
    trace("os.execute servico")
    local ok, err = pcall(os.execute, 'start "" "' .. SERVICE_EXE .. '"')
    log("Iniciando o servico de rede" .. (ok and "." or (": falhou (" .. tostring(err) .. ")")))
end

local cmd_counter = 0
local function send_cmd(...)
    cmd_counter = cmd_counter + 1
    local t = os.time()
    local seq = t * 1000 + (cmd_counter % 1000)
    local f = io.open(CMD_FILE, "w")
    if not f then
        log("Nao consegui gravar o comando em " .. CMD_FILE)
        return false
    end
    f:write(string.format("PMP1 %d %d %s\nEND\n", seq, t, table.concat({ ... }, " ")))
    f:close()
    svc.last_launch = -100   -- se o servico estiver fechado, abre de novo agora
    return true
end

-- Servico antigo ainda rodando (ex.: 1.5 depois de atualizar o mod)? Os
-- canais novos (maos, progresso) so existem a partir da 1.6.0.
local SERVICE_MIN = { 1, 0, 0 }   -- public release: the network service that comes with this version
local function version_older(v, min)
    local a = {}
    for n in tostring(v or ""):gmatch("%d+") do a[#a + 1] = tonumber(n) end
    if #a == 0 then return false end
    for i = 1, 3 do
        local x, y = a[i] or 0, min[i]
        if x ~= y then return x < y end
    end
    return false
end

local function check_service_version()
    if not service_alive() then return end
    local v = svc.status.version
    if not version_older(v, SERVICE_MIN) then
        svc.old_warned = false
        return
    end
    if not svc.quit_sent then
        svc.quit_sent = NOW
        log("Servico de rede antigo rodando (versao " .. tostring(v) .. "): pedindo para ele fechar e abrindo o novo.")
        send_cmd("QUIT")
    elseif NOW - svc.quit_sent > 12 and not svc.old_warned then
        svc.old_warned = true
        local msg = "Serviço de rede antigo (" .. tostring(v) .. ") ainda aberto: feche o jogo, espere 1 minuto e abra de novo"
        if UI_toast then UI_toast(msg) else log(msg) end
    end
end

-- Preferencias do menu (nome, sala, IP) guardadas entre uma partida e outra
local prefs = { name = "", room = "poppy", ip = "", code = "", joincode = "" }
do
    local f = io.open(PREFS_FILE, "r")
    if f then
        for line in f:lines() do
            local k, v = line:match("^(%w+)=(.*)$")
            if k and prefs[k] ~= nil then prefs[k] = v end
        end
        f:close()
    end
    if prefs.name == "" then
        prefs.name = sanitize(os.getenv("USERNAME") or "Jogador", 16)
    end
end

local function save_prefs()
    local f = io.open(PREFS_FILE, "w")
    if not f then return end
    f:write(string.format("name=%s\nroom=%s\nip=%s\ncode=%s\njoincode=%s\n", prefs.name, prefs.room, prefs.ip,
        prefs.code, prefs.joincode))
    f:close()
end

-- ------------------------------------------------------------
-- Telas (UMG) criadas pelo script
-- ------------------------------------------------------------
local COLOR = {
    text   = { R = 0.92, G = 0.93, B = 0.95, A = 1 },
    muted  = { R = 0.55, G = 0.58, B = 0.63, A = 1 },
    accent = { R = 1.00, G = 0.62, B = 0.10, A = 1 },
    ok     = { R = 0.35, G = 0.85, B = 0.45, A = 1 },
    warn   = { R = 1.00, G = 0.78, B = 0.25, A = 1 },
    bad    = { R = 1.00, G = 0.35, B = 0.30, A = 1 },
    dark   = { R = 0.05, G = 0.05, B = 0.06, A = 1 },
}

local UI = {
    menu = nil,       -- { widget, fields = {}, buttons = {}, status = TextBlock }
    hud = nil,        -- { widget, text }
    open = false,
    broken = false,   -- a criacao da tela falhou: nao tenta toda hora
    broken_at = -100,
    hud_text = nil,
    toasts = {},      -- { text, until }
    known = {},       -- id -> nome (para avisar quem entrou/saiu)
}
-- 4.4.0: tema Playtime Co. (as cores dos brinquedos da fabrica sobre o painel escuro dos terminais)
-- 4.5.0: o mod em INGLES (tudo que aparece na tela: menu, indicador, avisos). O mod.log continua em portugues
-- (e o arquivo de diagnostico). Language = "pt" no config.lua volta para portugues.
UI.EN = {
    { "A Steam não está conectada (abra a Steam e espere um pouco).", "Steam is not connected (open Steam and wait a moment)." },
    { "A Steam não está conectada.", "Steam is not connected." },
    { "Atualizando o serviço de rede...", "Updating the network service..." },
    { "Conectando ao host pela Steam...", "Connecting to the host through Steam..." },
    { "Conectando a ", "Connecting to " },
    { " aceito: entrando pela Steam...", " accepted: joining through Steam..." },
    { "Convite de ", "Invite from " },
    { "Convite enviado pela Steam! O amigo aceita no chat da Steam.", "Invite sent through Steam! Your friend accepts it in the Steam chat." },
    { "Entrando na sala pela Steam...", "Joining the room through Steam..." },
    { "IP inválido: ", "Invalid IP: " },
    { "Partida iniciada!", "Game started!" },
    { "Sala criada. Ela aparece na lista de salas dos amigos.", "Room created. It shows up in your friends' room list." },
    { "Sala da Steam inválida.", "Invalid Steam room." },
    { "). Ela aparece na lista dos amigos.", "). It shows up in your friends' list." },
    { "Sala privada criada (código ", "Private room created (code " },
    { "Não consegui abrir a porta ", "Couldn't open port " },
    { " (outro programa está usando?)", " (is another program using it?)" },
    { "Conectado!", "Connected!" },
    { "O host recusou: ", "The host refused: " },
    { "codigo da sala errado", "wrong room code" },
    { "sala cheia", "room is full" },
    { "o multiplayer já está aberto neste PC", "multiplayer is already open on this PC" },
    { "A área do seu amigo ainda não carregou aqui: você voltou para onde estava", "Your friend's area hasn't loaded here yet: you went back to where you were" },
    { "O host vai começar: clique em Novo jogo ou Continuar no seu menu também", "The host is starting: click New Game or Continue in your menu too" },
    { "A área do seu amigo não carregou aqui: você voltou para onde estava", "Your friend's area didn't load here: you went back to where you were" },
    { "\" neste menu: clique nele no menu do jogo (os amigos vão junto).", "\" button in this menu: click it in the game's menu (your friends will follow)." },
    { "O host está escolhendo no menu do jogo... (espere aqui no menu)", "The host is choosing in the game's menu... (wait here in the menu)" },
    { "Não achei o botão: clique no menu do jogo (os amigos vão junto)", "Couldn't find the button: click it in the game's menu (your friends will follow)" },
    { "Você caiu para fora do mapa: voltou para o último chão firme", "You fell out of the map: back to the last solid ground" },
    { "Você morreu na perseguição: entrando no modo espectador...", "You died in the chase: entering spectator mode..." },
    { "Volte ao menu principal do jogo para iniciar o capítulo.", "Go back to the game's main menu to start the chapter." },
    { "Perseguição em andamento: continue do checkpoint do jogo", "Chase in progress: continue from the game's checkpoint" },
    { "Rode o PoppyMP.exe e escolha a opção 1 (Instalar).", "Run PoppyMP.exe and choose option 1 (Install)." },
    { "Crie uma sala (ou entre numa) antes de convidar.", "Create a room (or join one) before inviting." },
    { "Abra o PoppyMP.exe e crie/entre na sala por ele.", "Open PoppyMP.exe and create/join the room there." },
    { " está assistindo você até a perseguição acabar", " is watching you until the chase ends" },
    { " até ela acabar   (setas ← → trocam de amigo)", " until it ends   (arrows ← → switch friend)" },
    { "Ninguém mais está jogando: você volta a jogar", "Nobody else is playing: you're back in the game" },
    { "● GRAVANDO descoberta (Ctrl+F10 para parar)", "● RECORDING discovery (Ctrl+F10 to stop)" },
    { "Esperando a área do seu amigo carregar...", "Waiting for your friend's area to load..." },
    { ": você volta quando a perseguição acabar", ": you come back when the chase ends" },
    { "PLAYTIME CO.  ·  ACESSO DE FUNCIONÁRIOS", "PLAYTIME CO.  ·  EMPLOYEE ACCESS" },
    { "Você morreu na perseguição: assistindo ", "You died in the chase: watching " },
    { "Quando todos entrarem, aperte INICIAR.", "When everyone is in, press START." },
    { "Esperando o host iniciar o capítulo...", "Waiting for the host to start the chapter..." },
    { "Mapeamento gerado! Pode fechar o jogo.", "Mapping generated! You can close the game." },
    { "Essa sala é privada: digite o código.", "This room is private: type the code." },
    { "Funções listadas! Pode fechar o jogo.", "Functions listed! You can close the game." },
    { " pegou a mão nova: você também ganhou", " got the new hand: you got it too" },
    { "Esperando todos carregarem o mapa...", "Waiting for everyone to load the map..." },
    { "Sem a Steam? Entre pelo IP do host:", "No Steam? Join by the host's IP:" },
    { "Clique numa sala da lista primeiro.", "Click a room in the list first." },
    { "Só quem criou a sala pode iniciar.", "Only the room's creator can start." },
    { "Steam não conectada (abra a Steam)", "Steam not connected (open Steam)" },
    { "Digite o IP de quem criou a sala.", "Type the IP of whoever created the room." },
    { " (salas pela internet e convites)", " (internet rooms and invites)" },
    { "  (esperando os amigos entrarem)", "  (waiting for friends to join)" },
    { " morreu! Ele volta ao seu lado.", " died! They'll come back next to you." },
    { "O monstro te pegou: assistindo ", "The monster got you: watching " },
    { "Iniciando o serviço de rede...", "Starting the network service..." },
    { ": você será levado até ele em ", ": you'll be brought to them in " },
    { "Serviço de rede não instalado", "Network service not installed" },
    { "De volta ao jogo, ao lado de ", "Back in the game, next to " },
    { "Nenhum amigo online na Steam", "No Steam friends online" },
    { "Pela internet: IP deste PC: ", "Over the internet: this PC's IP: " },
    { "Você perdeu a mão junto com ", "You lost the hand along with " },
    { "Procurando salas na rede...", "Looking for rooms on the network..." },
    { "aparece na lista dos amigos", "shows up in your friends' list" },
    { " (privada: digite o código)", " (private: type the code)" },
    { "Sala aberta (você é o host)", "Room open (you are the host)" },
    { "Multiplayer · conectando...", "Multiplayer · connecting..." },
    { "Você não está numa sala  (", "You are not in a room  (" },
    { "como os outros vão te ver", "how the others will see you" },
    { "O host iniciou a partida.", "The host started the game." },
    { " passou por um checkpoint", " passed a checkpoint" },
    { " comecou — joguem juntos!", " started — play together!" },
    { " até a perseguição acabar", " until the chase ends" },
    { "só se a sala for privada", "only if the room is private" },
    { "ENTRAR NA SALA ESCOLHIDA", "JOIN SELECTED ROOM" },
    { "  (com o PoppyMP aberto)", "  (has PoppyMP open)" },
    { "O Huggy apareceu: corre!", "Huggy showed up: run!" },
    { " abre e fecha este menu", " opens and closes this menu" },
    { "CONVIDAR AMIGO DA STEAM", "INVITE A STEAM FRIEND" },
    { "Iniciando para todos...", "Starting for everyone..." },
    { "Todos prontos: valendo!", "Everyone's ready: go!" },
    { ": abra o mesmo capítulo", ": open the same chapter" },
    { "Você voltou ao lado de ", "You're back next to " },
    { "Chamando seus amigos...", "Calling your friends..." },
    { "Steam: conectado como ", "Steam: connected as " },
    { "   (setas ← → trocam)", "   (arrows ← → switch)" },
    { "vazio = sala pública", "empty = public room" },
    { " está chamando você!", " is calling you!" },
    { "Procurando salas...", "Looking for rooms..." },
    { "Não achei o botão \"", "Couldn't find the \"" },
    { "Steam só no Windows", "Steam only on Windows" },
    { "Multiplayer · sala ", "Multiplayer · room " },
    { " (marcador amarelo)", " (yellow marker)" },
    { "Seguindo o host...", "Following the host..." },
    { " (pego pelo amigo)", " (picked up by your friend)" },
    { "SALAS ENCONTRADAS", "ROOMS FOUND" },
    { "NOVO JOGO (todos)", "NEW GAME (everyone)" },
    { "CONTINUAR (todos)", "CONTINUE (everyone)" },
    { "Criando a sala...", "Creating the room..." },
    { "Entrando na sala ", "Joining room " },
    { "Saindo da sala...", "Leaving the room..." },
    { "no menu principal", "in the main menu" },
    { "O host iniciou o ", "The host started " },
    { "Gravação iniciada", "Recording started" },
    { "ex.: 26.10.20.30", "e.g. 26.10.20.30" },
    { "Sala escolhida: ", "Selected room: " },
    { "Fora de uma sala", "Not in a room" },
    { "Gravação salva (", "Recording saved (" },
    { "  ·  rede local", "  ·  local network" },
    { " entrou na sala", " joined the room" },
    { "ENTRAR PELO IP", "JOIN BY IP" },
    { " pela Steam...", " through Steam..." },
    { "   ·   código ", "   ·   code " },
    { " para assistir", " to watch" },
    { "Conectando...", "Connecting..." },
    { " abre o menu)", " opens the menu)" },
    { " saiu da sala", " left the room" },
    { "Nome da sala", "Room name" },
    { "SAIR DA SALA", "LEAVE ROOM" },
    { "  ·  PRIVADA", "  ·  PRIVATE" },
    { "  ·  em jogo", "  ·  in game" },
    { " jogador(es)", " player(s)" },
    { "Inventário: ", "Inventory: " },
    { "MAIS AMIGOS", "MORE FRIENDS" },
    { "Convidando ", "Inviting " },
    { "no seu mapa", "on your map" },
    { " para abrir", " to open" },
    { "Assistindo ", "Watching " },
    { "Levado até ", "Brought to " },
    { "IP do host", "Host IP" },
    { "CRIAR SALA", "CREATE ROOM" },
    { "  ·  host ", "  ·  host " },
    { "  ·  morto", "  ·  dead" },
    { "Novo jogo", "New game" },
    { "Conectado", "Connected" },
    { "em outro ", "on another " },
    { "Convidar ", "Invite " },
    { "NA SALA (", "IN THE ROOM (" },
    { "Capítulo ", "Chapter " },
    { " eventos)", " events)" },
    { "Seu nome", "Your name" },
    { "só você", "just you" },
    { " amigos", " friends" },
    { "FECHAR", "CLOSE" },
    { "Código", "Code" },
    { "Sala: ", "Room: " },
    { " amigo", " friend" },
    { "SALA  ", "ROOM  " },
    { "Erro", "Error" },
    { "Só ", "Only " },
}
table.sort(UI.EN, function(x, y) return #x[1] > #y[1] end)
UI.lang = function()
    local f = rawget(_G, "POPPYMP_FORCE_LANG")
    if type(f) == "string" then return f end
    return (cfg.Language == "pt") and "pt" or "en"
end
UI.tr = function(str)
    if type(str) ~= "string" or str == "" or UI.lang() == "pt" then return str end
    local out = str
    for _, pr in ipairs(UI.EN) do
        local a = pr[1]
        local i = out:find(a, 1, true)
        while i do
            out = out:sub(1, i - 1) .. pr[2] .. out:sub(i + #a)
            i = out:find(a, i + #pr[2], true)
        end
    end
    return out
end
UI.PT = {
    red    = { R = 0.86, G = 0.14, B = 0.16, A = 1 },
    yellow = { R = 0.98, G = 0.76, B = 0.12, A = 1 },
    blue   = { R = 0.13, G = 0.43, B = 0.86, A = 1 },
    green  = { R = 0.20, G = 0.68, B = 0.30, A = 1 },
    panel  = { R = 0.055, G = 0.06, B = 0.085, A = 0.97 },
    panel2 = { R = 0.10, G = 0.11, B = 0.15, A = 1 },
    slot   = { R = 0.15, G = 0.16, B = 0.21, A = 1 },
    cream  = { R = 0.98, G = 0.95, B = 0.87, A = 1 },
    gray   = { R = 0.24, G = 0.25, B = 0.30, A = 1 },
    wine   = { R = 0.52, G = 0.12, B = 0.13, A = 1 },
}
-- fontes e logo do PROPRIO jogo de cada capitulo (lidos dos arquivos do jogo); se nao carregar, fica a fonte padrao
UI.ASSETS = {
    Poppy_Playtime = { title = "/Game/Assets/Fonts/ToyBox_Font", mono = "/Game/Assets/Fonts/VCR_OSD_MONO_1_001_Font",
        logo = "/Game/Assets/Texture/UI/poppy_playtime_logo_transparent__1_" },
    Playtime_Prototype4 = { title = "/Game/Assets/Fonts/ToyBox_Font", mono = "/Game/Assets/Fonts/VCR_OSD_MONO_1_001_Font",
        logo = "/Game/Assets/Texture/UI/poppy_playtime_logo_transparent__1_" },
    Playtime_Chapter3 = { title = "/Game/UI/Fonts/Pixellari", mono = "/Game/Blueprints/Interface/Fonts/VCR_OSD_MONO_1_001_Font",
        logo = "/Game/Blueprints/Interface/MainMenu/Textures/T_PoppyPlaytime3_Logo" },
    ch4_pro = { title = "/PoppyPlugin/UI/Foundation/Fonts/OverusedGrotesk/Font_OverusedGrotesk", title_face = "Bold",
        mono = "/PoppyPlugin/UI/Foundation/Fonts/VideoTypeAdjusted/Font_VideotypeAdjusted",
        logo = "/PoppyPlugin/UI/Art/ppch4_logo" },
    ch5_pro = { title = "/MobUI/UI_ch4/Foundation/Fonts/OverusedGrotesk/Font_OverusedGrotesk", title_face = "Bold",
        mono = "/MobUI/UI_ch4/Foundation/Fonts/VideoTypeAdjusted/Font_VideotypeAdjusted",
        logo = "/PoppyCore/PoppyUI/Menus/TitleScreen/Textures/T_ch5_logo_horizontal" },
}


-- ---------- lista de salas e INICIAR (lobby) ----------
UI.chapter_names = { Poppy_Playtime = "Capítulo 1", Playtime_Prototype4 = "Capítulo 2", Playtime_Chapter3 = "Capítulo 3",
    ch4_pro = "Capítulo 4", ch5_pro = "Capítulo 5" }
UI.rooms_file = IPC_DIR .. SEP .. "rooms.txt"
UI.start_file = IPC_DIR .. SEP .. "start.txt"
UI.last_map_file = MOD_DIR .. "/ultimo_mapa_" .. CHAPTER .. ".txt"
-- primeiro mapa de cada capitulo (INICIAR DO COMECO); CONTINUAR usa o ultimo mapa jogado pelo host
UI.first_maps = { ch5_pro = "/Game/ch5_pro/Maps/Level_01/01_LabsChase_Main", Poppy_Playtime = "Player_Level",
    Playtime_Prototype4 = "FinalMainEnvironment", Playtime_Chapter3 = "MP_IntroTunnels_Main" }
UI.read_rooms = function()
    if NOW - (UI.rooms_at or -100) < 1 then return end
    UI.rooms_at = NOW
    local f = io.open(UI.rooms_file, "r")
    if not f then UI.rooms = {} return end
    local data = f:read("a")
    f:close()
    if not data or not data:find("\nEND%s*$") then return end
    local list = {}
    for line in data:gmatch("[^\r\n]+") do
        local ip, port, room, host, pl, mx, priv, chap, started =
            line:match("^([^|]+)|(%d+)|([^|]+)|([^|]+)|(%d+)|(%d+)|([01])|([^|]*)|([01])$")
        if ip and #list < 5 then
            list[#list + 1] = { ip = ip, port = port, room = room, host = host, players = tonumber(pl), max = tonumber(mx),
                priv = priv == "1", chapter = chap, started = started == "1", key = host .. "|" .. room .. "|" .. port }
        end
    end
    UI.rooms = list
end
UI.friends_file = IPC_DIR .. SEP .. "friends.txt"
UI.read_friends = function()
    if NOW - (UI.friends_at or -100) < 2 then return end
    UI.friends_at = NOW
    local f = io.open(UI.friends_file, "r")
    if not f then UI.friends = {} return end
    local data = f:read("a")
    f:close()
    if not data or not data:find("\nEND%s*$") then return end
    local list = {}
    for line in data:gmatch("[^\r\n]+") do
        local id, nm, on, inmod = line:match("^(%d+)|([^|]*)|([01])|([01])$")
        if id and on == "1" then list[#list + 1] = { id = id, name = nm, inmod = inmod == "1" } end
    end
    UI.friends = list
end
UI.lobby_map = function(from_start)
    if not from_start then
        local f = io.open(UI.last_map_file, "r")
        if f then
            local m = f:read("l")
            f:close()
            if m and m ~= "" then return m end
        end
    end
    return UI.first_maps[CHAPTER]
end
UI.remember_map = function(st)
    local lv = tostring(st.level or ""):lower()
    if lv == "" or lv:find("menu", 1, true) then return end
    local okw, wf = pcall(function() return st.world:GetFullName() end)
    local path = okw and tostring(wf):match("%s(/[^%s%.]+)") or nil
    local f = io.open(UI.last_map_file, "w")
    if f then f:write((path or st.level) .. "\n") f:close() end
end
-- Largada junto: depois do NOVO JOGO/CONTINUAR do lobby, cada jogo congela (tempo quase parado)
-- assim que o mapa carrega e so solta quando TODOS da sala estao no mapa. Assim a perseguicao do
-- comeco do Cap. 5 comeca no mesmo instante para todo mundo.
UI.barrier_set = function(st, slow)
    local gs = find_object("/Script/Engine.Default__GameplayStatics")
    if gs and st and valid(st.world) then
        pcall(function() gs:SetGlobalTimeDilation(st.world, slow and 0.0001 or 1.0) end)
    end
end
UI.barrier_release = function(st, why)
    if not UI.barrier then return end
    UI.barrier = nil
    UI.barrier_set(st, false)
    UI_toast("Todos prontos: valendo!")
    log("Largada: liberado (" .. why .. ")")
end
UI.barrier_update = function(st)
    if not UI.barrier or not st or st.menu_only then return end
    local b = UI.barrier
    if b.level ~= st.level then UI.barrier = nil return end
    if NOW - (b.reapply or -100) > 1 then
        b.reapply = NOW
        UI.barrier_set(st, true)
    end
    local s = svc.status
    if s.mode == "host" then
        -- TODOS da sala no mesmo mapa (quem ainda carrega aparece "fora do jogo", sem capitulo)
        local inmap = 0
        for _, p in ipairs(remote.players) do
            if p.chapter == CHAPTER and p.level == st.level then inmap = inmap + 1 end
        end
        local total = math.max(#remote.players, tonumber(s.players or 0) or 0)
        local all = inmap >= total
        -- 3.8.6: espera 3 s DEPOIS que o ultimo chegou (o PC mais lento ainda termina de carregar as
        -- partes do mapa); antes soltava no instante em que o boneco dele aparecia
        if all then b.all_since = b.all_since or NOW else b.all_since = nil end
        if (all and NOW - b.since > 2 and NOW - b.all_since > 3) or NOW - b.since > 60 then
            send_cmd("START", CHAPTER, "lobby/go")
            UI.barrier_release(st, all and "todos no mapa" or "tempo esgotado")
        elseif NOW - (b.msg or -100) > 4 then
            b.msg = NOW
            UI_toast("Esperando todos carregarem o mapa...")
        end
    elseif NOW - b.since > 75 or not (service_alive() and s.state == "online") then
        UI.barrier_release(st, "sem resposta do host")
    elseif NOW - (b.msg or -100) > 4 then
        b.msg = NOW
        UI_toast("Esperando todos carregarem o mapa...")
    end
end
UI.barrier_on_level = function(st)
    local lv = tostring(st.level or ""):lower()
    if UI.barrier_armed and NOW - UI.barrier_armed < 150 and lv ~= "" and not lv:find("menu", 1, true) then
        UI.barrier_armed = nil
        if svc.status.mode ~= "host" and UI.go_at and NOW - UI.go_at < 150 then
            log("Largada: o host ja liberou (voce foi o ultimo a carregar)")
            return
        end
        UI.barrier = { since = NOW, level = st.level }
        UI.barrier_set(st, true)
        log("Largada: congelado ate todos carregarem " .. st.level)
    end
end

UI.in_main_menu = function(st)
    if not st or st.menu_only then return true end
    return tostring(current_level or ""):lower():find("menu", 1, true) ~= nil
end
-- o host apertou INICIAR: quem esta no menu principal do mesmo capitulo carrega o mesmo mapa
UI.start_poll = function(st)
    pcall(UI.menu_scan, st)
    pcall(UI.walk_update, st)
    pcall(UI.click_replay)
    pcall(UI.tab_update, st)
    pcall(UI.barrier_update, st)
    if NOW - (UI.start_at or -100) < 0.2 then return end
    UI.start_at = NOW
    local f = io.open(UI.start_file, "r")
    if not f then return end
    local data = f:read("a")
    f:close()
    local sq, ts, chap, map = (data or ""):match("^PMP1 (%d+) (%d+)\n(%S+) (%S+)\nEND")
    if not sq or sq == UI.start_seq then return end
    -- 3.8.6: aviso VELHO (de uma partida anterior, ou de antes de abrir o jogo) nao aperta nada:
    -- antes o jogo abria e ja comecava o capitulo sozinho, sem o host
    local age = os.time() - (tonumber(ts) or 0)
    local s0 = svc.status
    if age > 45 or age < -60 or not (service_alive() and s0.state == "online") then
        if UI.start_seq ~= sq then log("Lobby: aviso de inicio antigo ignorado (" .. tostring(map) .. ")") end
        UI.start_seq = sq
        return
    end
    if map == "lobby/go" then
        UI.start_seq = sq
        if svc.status.mode ~= "host" then
            UI.go_at = NOW
            UI.barrier_release(st, "o host liberou")
        end
        return
    end
    if not UI.in_main_menu(st) then
        if UI.start_seq ~= nil then UI_toast("O host iniciou a partida.") end
        UI.start_seq = sq
        return
    end
    UI.start_seq = sq
    if chap ~= CHAPTER then
        UI_toast("O host iniciou o " .. (UI.chapter_names[chap] or chap) .. ": abra o mesmo capítulo")
        return
    end
    if svc.status.mode == "host" then return end             -- o proprio clique do host
    if map == "lobby/escolhendo" then
        UI_toast("O host está escolhendo no menu do jogo... (espere aqui no menu)")
        return
    end
    if map == "lobby/manual" then
        UI_toast("O host vai começar: clique em Novo jogo ou Continuar no seu menu também")
        return
    end
    local body = map:match("^click/([%w_/]+)$")
    if body then
        local parts, chain = {}, {}
        for x in body:gmatch("[%w_]+") do parts[#parts + 1] = x end
        for i = 1, #parts - 1, 2 do chain[#chain + 1] = parts[i] .. "/" .. parts[i + 1] end
        -- so os cliques que ainda nao foram repetidos aqui (o comeco igual ao que ja chegou)
        local got = UI.click_got or {}
        local k = 0
        if #got <= #chain then
            k = #got
            for i = 1, #got do if got[i] ~= chain[i] then k = 0 break end end
        end
        UI.click_got = chain
        if UI.open and UI.close_menu then pcall(UI.close_menu, st) end
        UI.click_queue = UI.click_queue or {}
        for i = k + 1, #chain do
            local cname, fname = chain[i]:match("^([%w_]+)/([%w_]+)$")
            UI.click_queue[#UI.click_queue + 1] = { cname = cname, fname = fname, ["until"] = NOW + 12 + 3 * (i - k) }
            log("Lobby: repetindo o clique do host: " .. cname .. ":" .. fname)
        end
        UI.barrier_armed, UI.go_at = NOW, nil
    end
end

local function umg(class_name)
    local cls = find_object("/Script/UMG." .. class_name)
    if not cls then error("classe de tela nao encontrada: " .. class_name) end
    return cls
end

local function new_widget(class_name, outer)
    trace("StaticConstructObject " .. class_name)
    local obj = StaticConstructObject(umg(class_name), outer, 0)
    if not valid(obj) then error("nao consegui criar " .. class_name) end
    return obj
end

local function slate_color(c)
    return { SpecifiedColor = { R = c.R, G = c.G, B = c.B, A = c.A }, ColorUseRule = 0 }
end

local function make_text(tree, str, size, color)
    local tb = new_widget("TextBlock", tree)
    pcall(function() tb.Font.Size = size or 16 end)
    pcall(function() tb:SetColorAndOpacity(slate_color(color or COLOR.text)) end)
    pcall(function() tb:SetShadowOffset({ X = 1, Y = 1 }) end)
    pcall(function() tb:SetShadowColorAndOpacity({ R = 0, G = 0, B = 0, A = 0.7 }) end)
    tb:SetText(FText(UI.tr(str or "")))
    return tb
end

local function pad(l, t, r, b) return { Left = l, Top = t, Right = r, Bottom = b } end

-- fonte do jogo num texto ("title" = fonte de brinquedo da Playtime; "mono" = a do VHS/terminal)
UI.font_cache = {}
function UI.font(tb, kind, size)
    local a = UI.ASSETS[CHAPTER]
    local path = a and a[kind]
    if not path or not valid(tb) then return end
    local f = UI.font_cache[path]
    if f == nil then
        f = resolve_asset(path) or false
        UI.font_cache[path] = f
        if not f then log("Menu: fonte do jogo nao carregou (" .. path .. ") - fica a padrao.") end
    end
    if not f then return end
    local face = (kind == "title" and a.title_face) or (kind == "mono" and a.mono_face) or "Default"
    local info = { FontObject = f, TypefaceFontName = FName(face), Size = size or 16 }
    if not pcall(function() tb:SetFont(info) end) then
        pcall(function() tb.Font.FontObject = f end)
        pcall(function() tb.Font.TypefaceFontName = FName(face) end)
        pcall(function() tb.Font.Size = size or 16 end)
    end
end

-- faixa com as 4 cores dos brinquedos (vermelho, amarelo, verde, azul)
function UI.toy_stripe(tree, h)
    local row = new_widget("HorizontalBox", tree)
    for _, c in ipairs({ UI.PT.red, UI.PT.yellow, UI.PT.green, UI.PT.blue }) do
        local b = new_widget("Border", tree)
        pcall(function() b:SetBrushColor(c) end)
        local sz = new_widget("SizeBox", tree)
        pcall(function() sz:SetHeightOverride(h or 6) end)
        b:SetContent(sz)
        local slot = row:AddChildToHorizontalBox(b)
        if valid(slot) then pcall(function() slot:SetSize({ SizeRule = 1, Value = 1 }) end) end
    end
    return row
end

-- logo do capitulo (textura do proprio jogo), ou nada
function UI.chapter_logo(tree, height)
    local a = UI.ASSETS[CHAPTER]
    if not (a and a.logo) then return nil end
    local tex = UI.logo_tex
    if tex == nil then
        tex = resolve_asset(a.logo) or false
        UI.logo_tex = tex
        if not tex then log("Menu: logo do jogo nao carregou (" .. a.logo .. ").") end
    end
    if not tex then return nil end
    local ok, img = pcall(new_widget, "Image", tree)
    if not ok or not valid(img) then return nil end
    if not pcall(function() img:SetBrushFromTexture(tex, false) end) then return nil end
    local w, h = 0, 0
    pcall(function() w = tex:Blueprint_GetSizeX() end)
    pcall(function() h = tex:Blueprint_GetSizeY() end)
    local box = new_widget("SizeBox", tree)
    local hh = height or 64
    local ww = (tonumber(w) or 0) > 0 and (tonumber(h) or 0) > 0 and math.floor(hh * w / h) or hh * 3
    pcall(function() box:SetHeightOverride(hh) end)
    pcall(function() box:SetWidthOverride(math.min(ww, 340)) end)
    box:SetContent(img)
    return box
end

local function vbox_add(vbox, child, padding, halign)
    local slot = vbox:AddChildToVerticalBox(child)
    if valid(slot) then
        pcall(function() slot:SetPadding(padding or pad(0, 0, 0, 0)) end)
        if halign then pcall(function() slot:SetHorizontalAlignment(halign) end) end
    end
    return slot
end

local function hbox_add(hbox, child, padding, fill)
    local slot = hbox:AddChildToHorizontalBox(child)
    if valid(slot) then
        pcall(function() slot:SetPadding(padding or pad(0, 0, 0, 0)) end)
        pcall(function() slot:SetVerticalAlignment(2) end) -- centro
        if fill then pcall(function() slot:SetSize({ SizeRule = 1, Value = 1 }) end) end
    end
    return slot
end

-- titulo de secao: barrinha colorida + texto na fonte da Playtime
function UI.section_title(tree, vbox, label, color, padding)
    local row = new_widget("HorizontalBox", tree)
    local bar = new_widget("Border", tree)
    pcall(function() bar:SetBrushColor(color) end)
    local bsz = new_widget("SizeBox", tree)
    pcall(function() bsz:SetWidthOverride(6) end)
    pcall(function() bsz:SetHeightOverride(22) end)
    bar:SetContent(bsz)
    hbox_add(row, bar, pad(0, 0, 8, 0))
    local tb = make_text(tree, label, 18, color)
    UI.font(tb, "title", 18)
    hbox_add(row, tb)
    vbox_add(vbox, row, padding or pad(0, 10, 0, 6))
    return tb
end

local function make_button(tree, label, bg, fg)
    local btn = new_widget("Button", tree)
    pcall(function() btn:SetBackgroundColor(bg) end)
    local tb = make_text(tree, label, 15, fg or COLOR.text)
    UI.font(tb, "title", 15)
    pcall(function() tb:SetJustification(1) end)
    btn:SetContent(tb)
    return btn
end

local function make_field(tree, vbox, label, value, hint)
    local row = new_widget("HorizontalBox", tree)
    local box = new_widget("SizeBox", tree)
    pcall(function() box:SetWidthOverride(150) end)
    box:SetContent(make_text(tree, label, 15, COLOR.muted))
    hbox_add(row, box)
    local edit = new_widget("EditableTextBox", tree)
    pcall(function() edit.MinimumDesiredWidth = 260 end)
    pcall(function() edit.WidgetStyle.Font.Size = 15 end)
    pcall(function() edit.WidgetStyle.TextStyle.Font.Size = 15 end)
    pcall(function() edit:SetHintText(FText(UI.tr(hint or ""))) end)
    -- texto escuro na caixa clara (antes ficava texto claro em caixa clara)
    pcall(function() edit:SetForegroundColor(COLOR.dark) end)
    pcall(function() edit.WidgetStyle.ForegroundColor = { SpecifiedColor = COLOR.dark, ColorUseRule = 0 } end)
    pcall(function() edit.WidgetStyle.TextStyle.ColorAndOpacity = { SpecifiedColor = COLOR.dark, ColorUseRule = 0 } end)
    edit:SetText(FText(value or ""))
    hbox_add(row, edit, nil, true)
    vbox_add(vbox, row, pad(0, 4, 0, 4))
    return edit
end

local function build_menu()
    local outer = FindFirstOf("GameInstance")
    if not valid(outer) then error("GameInstance nao encontrado") end
    local P = UI.PT
    local widget = new_widget("UserWidget", outer)
    local tree = new_widget("WidgetTree", widget)
    widget.WidgetTree = tree
    pcall(function() widget.bIsFocusable = true end)
    pcall(function() widget:SetIsFocusable(true) end)

    local canvas = new_widget("CanvasPanel", tree)
    tree.RootWidget = canvas

    -- fundo escurecido na tela toda
    local dim = new_widget("Border", tree)
    pcall(function() dim:SetBrushColor({ R = 0, G = 0, B = 0, A = 0.65 }) end)
    local dslot = canvas:AddChildToCanvas(dim)
    pcall(function() dslot:SetAnchors({ Minimum = { X = 0, Y = 0 }, Maximum = { X = 1, Y = 1 } }) end)
    pcall(function() dslot:SetOffsets(pad(0, 0, 0, 0)) end)

    -- 4.4.0: painel com o tema da Playtime Co. (faixa dos brinquedos em cima e embaixo, logo e fontes do jogo)
    local frame = new_widget("Border", tree)
    pcall(function() frame:SetBrushColor(P.panel) end)
    pcall(function() frame:SetPadding(pad(0, 0, 0, 0)) end)
    local shell = new_widget("VerticalBox", tree)
    frame:SetContent(shell)
    vbox_add(shell, UI.toy_stripe(tree, 7))
    local panel = new_widget("Border", tree)
    pcall(function() panel:SetBrushColor(P.panel) end)
    pcall(function() panel:SetPadding(pad(30, 16, 30, 18)) end)
    vbox_add(shell, panel)
    vbox_add(shell, UI.toy_stripe(tree, 4))
    local pslot = canvas:AddChildToCanvas(frame)
    pcall(function() pslot:SetAnchors({ Minimum = { X = 0.5, Y = 0.5 }, Maximum = { X = 0.5, Y = 0.5 } }) end)
    pcall(function() pslot:SetAlignment({ X = 0.5, Y = 0.5 }) end)
    pcall(function() pslot:SetAutoSize(true) end)

    local outerv = new_widget("VerticalBox", tree)
    panel:SetContent(outerv)
    -- cabecalho: logo do capitulo + MULTIPLAYER
    local head = new_widget("HorizontalBox", tree)
    local logo = UI.chapter_logo(tree, 62)
    if logo then hbox_add(head, logo, pad(0, 0, 18, 0)) end
    local titles = new_widget("VerticalBox", tree)
    local t1 = make_text(tree, "MULTIPLAYER", 34, P.yellow)
    UI.font(t1, "title", 34)
    vbox_add(titles, t1)
    local t2 = make_text(tree, "PLAYTIME CO.  ·  ACESSO DE FUNCIONÁRIOS", 13, P.cream)
    UI.font(t2, "mono", 13)
    vbox_add(titles, t2)
    local t3 = make_text(tree, "PoppyMP " .. VERSION .. "   ·   " .. cfg.MenuKey .. " abre e fecha este menu", 11, COLOR.muted)
    vbox_add(titles, t3, pad(0, 2, 0, 0))
    hbox_add(head, titles, nil, true)
    vbox_add(outerv, head, pad(0, 0, 0, 12))

    -- duas colunas: esquerda = salas e entrar; direita = criar sala e status
    local cols = new_widget("HorizontalBox", tree)
    vbox_add(outerv, cols)
    local left = new_widget("VerticalBox", tree)
    local right = new_widget("VerticalBox", tree)
    local lsz = new_widget("SizeBox", tree)
    pcall(function() lsz:SetWidthOverride(470) end)
    lsz:SetContent(left)
    local rsz = new_widget("SizeBox", tree)
    pcall(function() rsz:SetWidthOverride(430) end)
    rsz:SetContent(right)
    hbox_add(cols, lsz, pad(0, 0, 18, 0))
    hbox_add(cols, rsz, pad(18, 0, 0, 0))

    local fields, buttons = {}, {}
    fields.name = make_field(tree, left, "Seu nome", prefs.name, "como os outros vão te ver")

    -- lista de salas
    UI.section_title(tree, left, "SALAS ENCONTRADAS", P.blue)
    local room_tbs = {}
    for i = 1, 5 do
        local b = new_widget("Button", tree)
        pcall(function() b:SetBackgroundColor(P.slot) end)
        local tb = make_text(tree, i == 1 and "Procurando salas..." or "", 14, P.cream)
        b:SetContent(tb)
        vbox_add(left, b, pad(0, 2, 0, 2))
        buttons["room" .. i] = b
        room_tbs[i] = tb
    end
    fields.joincode = make_field(tree, left, "Código", prefs.joincode, "só se a sala for privada")
    buttons.join = make_button(tree, "ENTRAR NA SALA ESCOLHIDA", P.blue, P.cream)
    vbox_add(left, buttons.join, pad(0, 6, 0, 8))
    vbox_add(left, make_text(tree, "Sem a Steam? Entre pelo IP do host:", 12, COLOR.muted), pad(0, 6, 0, 0))
    fields.ip = make_field(tree, left, "IP do host", prefs.ip, "ex.: 26.10.20.30")
    buttons.joinip = make_button(tree, "ENTRAR PELO IP", P.gray, P.cream)
    vbox_add(left, buttons.joinip, pad(0, 4, 0, 0))

    -- criar sala
    UI.section_title(tree, right, "CRIAR SALA", P.red, pad(0, 0, 0, 6))
    fields.room = make_field(tree, right, "Nome da sala", prefs.room, "aparece na lista dos amigos")
    fields.code = make_field(tree, right, "Código", prefs.code, "vazio = sala pública")
    buttons.host = make_button(tree, "CRIAR SALA", P.red, P.cream)
    vbox_add(right, buttons.host, pad(0, 6, 0, 10))

    -- convite pela Steam
    UI.section_title(tree, right, "CONVIDAR AMIGO DA STEAM", P.green, pad(0, 0, 0, 6))
    local friend_tbs = {}
    for i = 1, 4 do
        local b = new_widget("Button", tree)
        pcall(function() b:SetBackgroundColor(P.slot) end)
        local tb = make_text(tree, "", 14, P.cream)
        b:SetContent(tb)
        vbox_add(right, b, pad(0, 2, 0, 2))
        buttons["friend" .. i] = b
        friend_tbs[i] = tb
    end
    buttons.friendmore = make_button(tree, "MAIS AMIGOS", P.gray, P.cream)
    vbox_add(right, buttons.friendmore, pad(0, 2, 0, 10))

    -- iniciar (so o host) / sair / fechar
    local rowst = new_widget("HorizontalBox", tree)
    buttons.newgame = make_button(tree, "NOVO JOGO (todos)", P.green, COLOR.dark)
    buttons.continue = make_button(tree, "CONTINUAR (todos)", P.yellow, COLOR.dark)
    hbox_add(rowst, buttons.newgame, pad(0, 0, 4, 0), true)
    hbox_add(rowst, buttons.continue, pad(4, 0, 0, 0), true)
    vbox_add(right, rowst, pad(0, 0, 0, 6))
    local row2 = new_widget("HorizontalBox", tree)
    buttons.leave = make_button(tree, "SAIR DA SALA", P.wine, P.cream)
    buttons.close = make_button(tree, "FECHAR", P.gray, P.cream)
    hbox_add(row2, buttons.leave, pad(0, 0, 4, 0), true)
    hbox_add(row2, buttons.close, pad(4, 0, 0, 0), true)
    vbox_add(right, row2, pad(0, 0, 0, 10))

    -- status: "terminal" da fabrica (fonte do VHS)
    local sframe = new_widget("Border", tree)
    pcall(function() sframe:SetBrushColor(P.yellow) end)
    pcall(function() sframe:SetPadding(pad(2, 2, 2, 2)) end)
    local sbox = new_widget("Border", tree)
    pcall(function() sbox:SetBrushColor(P.panel2) end)
    pcall(function() sbox:SetPadding(pad(12, 8, 12, 10)) end)
    sframe:SetContent(sbox)
    local status = make_text(tree, "", 13, P.cream)
    UI.font(status, "mono", 13)
    pcall(function() status:SetAutoWrapText(true) end)
    sbox:SetContent(status)
    local sizer = new_widget("SizeBox", tree)
    pcall(function() sizer:SetMinDesiredHeight(170) end)
    sizer:SetContent(sframe)
    vbox_add(right, sizer)

    local btn_state = {}
    for k in pairs(buttons) do btn_state[k] = false end
    return { widget = widget, fields = fields, buttons = buttons, pressed = btn_state, status = status,
             status_text = nil, room_tbs = room_tbs, room_texts = {}, friend_tbs = friend_tbs, friend_texts = {} }
end

local function build_hud()
    local outer = FindFirstOf("GameInstance")
    if not valid(outer) then error("GameInstance nao encontrado") end
    local widget = new_widget("UserWidget", outer)
    local tree = new_widget("WidgetTree", widget)
    widget.WidgetTree = tree
    local canvas = new_widget("CanvasPanel", tree)
    tree.RootWidget = canvas
    local text = make_text(tree, "", 15, COLOR.text)
    UI.font(text, "mono", 15)                      -- 4.4.0: indicador na fonte do VHS do jogo
    local slot = canvas:AddChildToCanvas(text)
    pcall(function() slot:SetAnchors({ Minimum = { X = 0, Y = 0 }, Maximum = { X = 0, Y = 0 } }) end)
    pcall(function() slot:SetPosition({ X = 24, Y = 20 }) end)
    pcall(function() slot:SetAutoSize(true) end)
    pcall(function() widget:SetVisibility(4) end) -- SelfHitTestInvisible: nao bloqueia o mouse
    return { widget = widget, text = text, level = current_level }
end

local ui_hook_inner
ui_hook_inner = function()
    -- as telas morrem junto com o mapa: so esquece as referencias
    UI.open = false
    UI.menu = nil
    UI.hud = nil
    UI.hud_text = nil
    UI.tab = nil
end

ui_map_change_hook = function()
    ui_hook_inner()
    if npc_reset_hook then npc_reset_hook() end
    if world_reset_hook then world_reset_hook() end
end

local function ui_failed(where, err)
    UI.broken = true
    UI.broken_at = NOW
    log("Menu: falhou ao " .. where .. ": " .. tostring(err))
    log("Use o PoppyMP.exe (janela) para criar/entrar em salas enquanto isso.")
end

local function remove_widget(w)
    if not valid(w) then return end
    if not pcall(function() w:RemoveFromParent() end) then
        pcall(function() w:RemoveFromViewport() end)
    end
end

local function add_to_viewport(w, z)
    w:AddToViewport(z)
end

local function wbl()
    return find_object("/Script/UMG.Default__WidgetBlueprintLibrary")
end

local function set_input_ui(pc, widget)
    local lib = wbl()
    if lib then
        if not pcall(function() lib:SetInputMode_UIOnlyEx(pc, widget, 0, true) end) then
            pcall(function() lib:SetInputMode_UIOnlyEx(pc, widget, 0) end)
        end
    end
    pcall(function() pc.bShowMouseCursor = true end)
end

local function set_input_game(pc)
    local lib = wbl()
    if lib then
        if not pcall(function() lib:SetInputMode_GameOnly(pc, true) end) then
            pcall(function() lib:SetInputMode_GameOnly(pc) end)
        end
    end
    pcall(function() pc.bShowMouseCursor = false end)
end

local function field_text(edit)
    local ok, t = pcall(function() return edit:GetText():ToString() end)
    if ok and type(t) == "string" then return t end
    return ""
end

local function read_fields()
    local m = UI.menu
    if not m then return end
    prefs.name = sanitize(field_text(m.fields.name), 16)
    prefs.room = sanitize(field_text(m.fields.room), 32)
    prefs.ip = (field_text(m.fields.ip):gsub("[^%w%.%-:]", ""))
    prefs.code = (field_text(m.fields.code):gsub("[^%w]", "")):sub(1, 16)
    prefs.joincode = (field_text(m.fields.joincode):gsub("[^%w]", "")):sub(1, 16)
    save_prefs()
end

local function close_menu(st)
    if UI.menu then
        read_fields()
        remove_widget(UI.menu.widget)
    end
    UI.menu = nil
    if UI.open then
        UI.open = false
        if st and valid(st.pc) then set_input_game(st.pc) end
    end
end

UI.close_menu = close_menu

local function open_menu(st)
    if UI.broken and (NOW - UI.broken_at) < 10 then
        log("Menu indisponivel (veja o erro acima).")
        return
    end
    UI.broken = false
    local ok, m = xpcall(build_menu, debug.traceback)
    if not ok then return ui_failed("criar o menu", m) end
    local ok2, err = pcall(add_to_viewport, m.widget, 900)
    if not ok2 then return ui_failed("mostrar o menu", err) end
    UI.menu = m
    UI.open = true
    set_input_ui(st.pc, m.widget)
    svc.last_launch = math.min(svc.last_launch, NOW - 10) -- se o servico estiver fechado, tenta logo
end

local function on_button(name, st)
    read_fields()
    if name == "close" then
        close_menu(st)
    elseif name:sub(1, 4) == "room" then
        local r = UI.rooms and UI.rooms[tonumber(name:sub(5))]
        if r then
            UI.sel = r.key
            UI.local_msg = "Sala escolhida: " .. r.room .. (r.priv and " (privada: digite o código)" or "")
        end
    elseif name:sub(1, 6) == "friend" then
        if name == "friendmore" then
            UI.friend_page = (UI.friend_page or 0) + 1
        else
            local f = UI.friend_shown and UI.friend_shown[tonumber(name:sub(7))]
            local s = svc.status
            if not f then
                -- botao vazio
            elseif s.steamlobby ~= "true" then
                UI.local_msg = "Crie uma sala (ou entre numa) antes de convidar."
            else
                send_cmd("INVITE", f.id)
                UI.local_msg = "Convidando " .. f.name .. " pela Steam..."
            end
        end
    elseif name == "host" then
        send_cmd("HOST", prefs.name, prefs.room, prefs.code ~= "" and prefs.code or "-")
        UI.local_msg = "Criando a sala..."
    elseif name == "join" then
        local r = nil
        for _, x in ipairs(UI.rooms or {}) do if x.key == UI.sel then r = x end end
        if not r and UI.rooms and #UI.rooms == 1 then r = UI.rooms[1] end
        if not r then
            UI.local_msg = "Clique numa sala da lista primeiro."
        elseif r.priv and prefs.joincode == "" then
            UI.local_msg = "Essa sala é privada: digite o código."
        else
            local target = r.ip:find("^steam:") and r.ip or (r.ip .. ":" .. r.port)
            send_cmd("JOIN", prefs.name, r.room, target, prefs.joincode ~= "" and prefs.joincode or "-")
            UI.local_msg = "Entrando na sala " .. r.room .. "..."
        end
    elseif name == "joinip" then
        if prefs.ip == "" then
            UI.local_msg = "Digite o IP de quem criou a sala."
        else
            send_cmd("JOIN", prefs.name, prefs.room, prefs.ip, prefs.joincode ~= "" and prefs.joincode or "-")
            UI.local_msg = "Conectando..."
        end
    elseif name == "newgame" or name == "continue" then
        local s = svc.status
        if not (service_alive() and s.mode == "host" and s.state == "online") then
            UI.local_msg = "Só quem criou a sala pode iniciar."
        elseif not UI.in_main_menu(st) then
            UI.local_msg = "Volte ao menu principal do jogo para iniciar o capítulo."
        else
            -- 3.8.6: aperta os botoes do PROPRIO menu do jogo, tela por tela (Jogar -> Novo jogo ->
            -- Sim...), em qualquer capitulo; cada clique vai para os amigos na mesma ordem
            local kind = name == "newgame" and "new" or "continue"
            local first = UI.menu_candidates(kind, 0)[1]
            if not first then
                UI.local_msg = "Não achei o botão \"" .. (name == "newgame" and "Novo jogo" or "Continuar")
                    .. "\" neste menu: clique nele no menu do jogo (os amigos vão junto)."
            else
                UI.click_rec_until = NOW + 120          -- telas seguintes (confirmar, slot...) tambem vao
                UI.barrier_armed = NOW
                UI.walk = { kind = kind, steps = 0, at = -100, wait = 0, used = {}, ["until"] = NOW + 30 }
                log("Lobby: " .. name .. " pelo menu do mod (" .. CHAPTER .. ")")
                close_menu(st)
                pcall(UI.walk_update, st)
                UI_toast("Iniciando para todos...")
                return
            end
        end
    elseif name == "leave" then
        send_cmd("LEAVE")
        UI.local_msg = "Saindo da sala..."
    end
    UI.local_msg_at = NOW
end

local function state_label(s)
    local st = svc.status
    if not service_alive() then
        if svc.missing then return "Serviço de rede não instalado", COLOR.bad end
        return "Iniciando o serviço de rede...", COLOR.warn
    end
    if st.state == "online" then
        if st.mode == "host" then return "Sala aberta (você é o host)", COLOR.ok end
        return "Conectado", COLOR.ok
    elseif st.state == "connecting" then
        return "Conectando...", COLOR.warn
    elseif st.state == "error" then
        return "Erro", COLOR.bad
    end
    return "Fora de uma sala", COLOR.muted
end

local function players_lines(st)
    local out = {}
    for _, p in ipairs(remote.players) do
        local where
        if p.level == "-" then
            where = "no menu principal"
        elseif st and p.chapter == CHAPTER and p.level == st.level then
            where = "no seu mapa"
        else
            where = "em outro " .. (p.chapter == CHAPTER and "mapa" or "capítulo")
        end
        out[#out + 1] = "  • " .. p.name .. " — " .. where
    end
    return out
end

local function update_menu_status(st)
    local m = UI.menu
    if not m then return end
    UI.read_rooms()
    -- lista de salas nos botoes
    for idx = 1, 5 do
        local r = UI.rooms and UI.rooms[idx]
        local txt
        if r then
            txt = (r.key == UI.sel and "» " or "   ") .. r.room .. "  ·  host " .. r.host .. "  ·  " .. r.players .. "/" .. r.max
                .. (r.ip:find("^steam:") and "  ·  Steam" or "  ·  rede local")
                .. (r.priv and "  ·  PRIVADA" or "") .. (r.started and "  ·  em jogo" or "")
                .. (r.chapter ~= CHAPTER and r.chapter ~= "-" and ("  ·  " .. (UI.chapter_names[r.chapter] or r.chapter)) or "")
        else
            txt = (idx == 1 and (not UI.rooms or #UI.rooms == 0)) and "Procurando salas na rede..." or ""
        end
        if m.room_texts[idx] ~= txt then
            m.room_texts[idx] = txt
            pcall(function() m.room_tbs[idx]:SetText(FText(UI.tr(txt))) end)
        end
    end
    -- amigos da Steam (para convidar)
    UI.read_friends()
    local fl = UI.friends or {}
    local per = 4
    local pages = math.max(1, math.ceil(#fl / per))
    local page = (UI.friend_page or 0) % pages
    UI.friend_shown = {}
    for idx = 1, 4 do
        local f = fl[page * per + idx]
        UI.friend_shown[idx] = f
        local txt
        if f then
            txt = "Convidar " .. f.name .. (f.inmod and "  (com o PoppyMP aberto)" or "")
        elseif idx == 1 and #fl == 0 then
            local ss = svc.status
            txt = (ss.steam == "on") and "Nenhum amigo online na Steam" or "Steam não conectada (abra a Steam)"
        else
            txt = ""
        end
        if m.friend_texts[idx] ~= txt then
            m.friend_texts[idx] = txt
            pcall(function() m.friend_tbs[idx]:SetText(FText(UI.tr(txt))) end)
        end
    end
    local label, color = state_label()
    local s = svc.status
    local lines = { label }
    if service_alive() then
        if s.room and s.room ~= "" and s.mode ~= "idle" then
            lines[#lines + 1] = "Sala: " .. s.room .. ((s.code and s.code ~= "") and ("   ·   código " .. s.code) or "")
        end
        if s.state == "online" then
            local pl = players_lines(st)
            lines[#lines + 1] = "NA SALA (" .. (#pl + 1) .. "):"
            lines[#lines + 1] = "  • " .. (s.name ~= "" and s.name or prefs.name) .. " (você" .. (s.mode == "host" and ", host" or "") .. ")"
            for _, l in ipairs(pl) do lines[#lines + 1] = l end
            if #pl == 0 then lines[#lines + 1] = "  (esperando os amigos entrarem)" end
            if s.mode == "host" then
                if st and st.menu_only then
                    lines[#lines + 1] = "Quando todos entrarem, aperte INICIAR."
                end
                if s.ips and s.ips ~= "" then
                    lines[#lines + 1] = "Pela internet: IP deste PC: " .. (s.ips:match("^[^;]+") or ""):gsub("%s+%(.*", "")
                end
            elseif st and st.menu_only then
                lines[#lines + 1] = "Esperando o host iniciar o capítulo..."
            end
        end
        if s.msg and s.msg ~= "" and s.state ~= "online" and
            not s.msg:lower():find(label:lower(), 1, true) and not label:lower():find(s.msg:lower(), 1, true) then
            lines[#lines + 1] = s.msg
        end
    elseif svc.missing then
        lines[#lines + 1] = "Rode o PoppyMP.exe e escolha a opção 1 (Instalar)."
    elseif svc.no_exec then
        lines[#lines + 1] = "Abra o PoppyMP.exe e crie/entre na sala por ele."
    end
    if service_alive() then
        if s.steam == "on" then
            lines[#lines + 1] = "Steam: conectado como " .. (s.steamname or "?") .. " (salas pela internet e convites)"
        elseif s.steamerr and s.steamerr ~= "" then
            lines[#lines + 1] = "Steam: " .. s.steamerr
        end
    end
    if UI.local_msg and (NOW - (UI.local_msg_at or 0)) < 3 then
        lines[#lines + 1] = UI.local_msg
    end
    local text = table.concat(lines, "\n")
    if text ~= m.status_text then
        m.status_text = text
        pcall(function() m.status:SetText(FText(UI.tr(text))) end)
        pcall(function() m.status:SetColorAndOpacity(slate_color(color)) end)
    end
end

local function poll_buttons(st)
    local m = UI.menu
    if not m then return end
    for name, btn in pairs(m.buttons) do
        local ok, pressed = pcall(function() return btn:IsPressed() end)
        pressed = ok and pressed == true
        if m.pressed[name] and not pressed then
            m.pressed[name] = false
            on_button(name, st)
            if not UI.menu then return end -- o botao fechou o menu
        end
        m.pressed[name] = pressed
    end
end

local function toast(text)
    UI.toasts[#UI.toasts + 1] = { text = text, ["until"] = NOW + 6 }
    while #UI.toasts > 4 do table.remove(UI.toasts, 1) end
    log(text)
end

UI_toast = toast

local function track_players()
    local connected = remote.connected and (NOW - remote.changed_at) < 3.0
    local now_ids = {}
    if connected then
        for _, p in ipairs(remote.players) do
            now_ids[p.id] = p.name
            if not UI.known[p.id] then toast(p.name .. " entrou na sala") end
        end
    end
    for id, name in pairs(UI.known) do
        if not now_ids[id] then toast(name .. " saiu da sala") end
    end
    UI.known = now_ids
end

local function update_hud(st)
    if not cfg.ShowHud then return end
    if UI.broken and (NOW - UI.broken_at) < 10 then return end
    if not UI.hud or not valid(UI.hud.widget) or UI.hud.level ~= current_level then
        if UI.hud then remove_widget(UI.hud.widget) end
        UI.hud = nil
        UI.hud_text = nil
        local ok, h = xpcall(build_hud, debug.traceback)
        if not ok then return ui_failed("criar o indicador", h) end
        local ok2, err = pcall(add_to_viewport, h.widget, 800)
        if not ok2 then return ui_failed("mostrar o indicador", err) end
        UI.hud = h
        UI.broken = false
    end
    local s = svc.status
    local line
    if service_alive() and s.state == "online" then
        local n = #remote.players
        line = "Multiplayer · sala " .. (s.room or "") .. " · " ..
            (n == 0 and "só você" or (n .. (n == 1 and " amigo" or " amigos")))
    elseif service_alive() and s.state == "connecting" then
        line = "Multiplayer · conectando..."
    else
        line = "Multiplayer · " .. cfg.MenuKey .. " para abrir"
    end
    local parts = { line }
    -- 4.4.1: nunca esconder os amigos sem avisar na tela
    if disc and disc.active then
        parts[#parts + 1] = "● GRAVANDO descoberta (Ctrl+F10 para parar)"
    end
    local keep = {}
    for _, t in ipairs(UI.toasts) do
        if t["until"] > NOW then
            parts[#parts + 1] = t.text
            keep[#keep + 1] = t
        end
    end
    UI.toasts = keep
    local text = table.concat(parts, "\n")
    if text ~= UI.hud_text then
        UI.hud_text = text
        pcall(function() UI.hud.text:SetText(FText(UI.tr(text))) end)
    end
end

local function update_ui(st)
    if pending.menu then
        pending.menu = false
        if UI.open then close_menu(st) else open_menu(st) end
    end
    if UI.open then
        if not UI.menu or not valid(UI.menu.widget) then
            -- o jogo removeu a tela (troca de mapa): devolve o controle
            UI.menu = nil
            UI.open = false
            set_input_game(st.pc)
        else
            poll_buttons(st)
            update_menu_status(st)
        end
    end
    update_hud(st)
end

local teleport_index = 0

local function do_status()
    log("---- STATUS ----")
    log("versao " .. VERSION .. " | capitulo: " .. CHAPTER .. " | mapa: " .. tostring(current_level))
    log("pasta de dados: " .. IPC_DIR)
    local alive = (NOW - remote.changed_at) < 3.0
    log("PoppyMP.exe: " .. (alive and "rodando" or "NAO detectado") ..
        " | servidor: " .. ((alive and remote.connected) and "conectado" or "desconectado"))
    log("modelo: " .. tostring(assets.mesh_source or "nao encontrado"))
    log("jogadores na sala: " .. tostring(#remote.players))
    for _, p in ipairs(remote.players) do
        log(string.format("  #%d %s  capitulo=%s mapa=%s", p.id, p.name, p.chapter, p.level))
    end
    -- Ajuda a descobrir o caminho do modelo dentro do jogo (para o ModelPaths)
    if cfg.ModelKeyword ~= "" then
        local key = cfg.ModelKeyword:lower()
        local shown = 0
        local ok, all = pcall(FindAllOf, "SkeletalMesh")
        if ok and all then
            for _, m in pairs(all) do
                if shown >= 10 then break end
                local okn, full = pcall(function() return m:GetFullName() end)
                if okn and full and tostring(full):lower():find(key, 1, true) then
                    shown = shown + 1
                    log("  modelo carregado agora: " .. tostring(full))
                end
            end
        end
        if shown == 0 then
            log("  nenhum modelo com '" .. cfg.ModelKeyword .. "' no nome esta carregado neste mapa.")
        end
    end
end

local function do_teleport(st)
    local same = {}
    for _, p in ipairs(remote.players) do
        if p.chapter == CHAPTER and p.level == st.level and p.id ~= remote.my_id then
            same[#same + 1] = p
        end
    end
    if #same == 0 then
        log("Ninguem neste mapa para teleportar.")
        return
    end
    teleport_index = (teleport_index % #same) + 1
    local p = same[teleport_index]
    local dest = { X = p.x, Y = p.y, Z = p.z + 10 }
    local rot = { Pitch = 0, Yaw = p.yaw, Roll = 0 }
    local ok = pcall(function() st.pawn:K2_TeleportTo(dest, rot) end)
    if not ok then
        ok = pcall(function() st.pawn:K2_SetActorLocation(dest, false, {}, true) end)
    end
    if ok then coop_after_teleport(st, dest.Z) end
    log(ok and ("Teleportado ate " .. p.name) or "Teleporte falhou.")
end


-- ------------------------------------------------------------
-- Modo descoberta (Ctrl+F10): mapeia o que existe no mapa e o que o
-- jogo chama enquanto voce joga, para planejar a sincronizacao.
-- Arquivos: Mods\PoppyMP\descoberta_classes.txt e descoberta_eventos.txt
-- ------------------------------------------------------------
-- cada gravacao vai para arquivos proprios (nunca sobrescreve a anterior)
local DISC_CLASSES = MOD_DIR .. MOD_SEP .. "descoberta_classes.txt"
local DISC_EVENTS = MOD_DIR .. MOD_SEP .. "descoberta_eventos.txt"
local function disc_new_files()
    local stamp = (os.date and os.date("%Y%m%d_%H%M%S")) or tostring(os.time())
    DISC_CLASSES = MOD_DIR .. MOD_SEP .. "descoberta_" .. stamp .. "_classes.txt"
    DISC_EVENTS = MOD_DIR .. MOD_SEP .. "descoberta_" .. stamp .. "_eventos.txt"
end
local DISC_KEYWORDS = {
    "door", "gate", "lever", "button", "switch", "valve", "lock", "key", "elevator", "lift",
    "puzzle", "power", "battery", "generator", "plug", "cable", "wire", "socket", "hand",
    "grab", "pickup", "item", "collect", "tape", "vhs", "note", "checkpoint", "save", "respawn",
    "death", "dead", "kill", "chase", "enemy", "monster", "creature", "boss", "aicontroller",
    "trigger", "sequence", "cinematic", "cutscene", "interact", "objective", "quest", "train",
    "cart", "vent", "crate", "lever", "conveyor", "fuse", "terminal", "console", "lab",
    "player", "character", "gamemode", "gameinstance", "hazmat", "flare", "hud",
    "light", "lamp", "cutout", "cardboard", "breaker", "bug", "critter", "spider", "toy", "notify",
    "objective", "level_", "_main", "swing", "scanner", "magnet",
}
local DISC_SKIP = {
    ReceiveTick = true, Tick = true, UserConstructionScript = true,
}
disc = { active = false, hooks = {}, calls = {}, window = {}, buf = {}, last_flush = 0, n_events = 0 }

local function obj_name(o)
    local ok, n = pcall(function() return o:GetFName():ToString() end)
    return ok and n or "?"
end

local function full_name(o)
    local ok, n = pcall(function() return o:GetFullName() end)
    return ok and tostring(n) or "?"
end

local function path_of(full)
    -- "BlueprintGeneratedClass /Game/A/BP_X.BP_X_C" -> "/Game/A/BP_X.BP_X_C"
    -- (funcoes de Blueprint podem ter espacos: "...BP_X_C:On Movement Completed")
    return (tostring(full):match("^%S+%s+(/.+)$")) or tostring(full)
end

local function is_game_class(path)
    return path:sub(1, 8) ~= "/Script/"
end

local function interesting(path, extra)
    if extra and extra[path] then return true end
    local low = path:lower():match("([^/%.]+)$") or path:lower()
    low = path:lower()
    for _, k in ipairs(DISC_KEYWORDS) do
        if low:find(k, 1, true) then return true end
    end
    return false
end

local function disc_write(path, text, mode)
    local f = io.open(path, mode or "w")
    if not f then
        log("Descoberta: nao consegui gravar " .. path)
        return false
    end
    f:write(text)
    f:close()
    return true
end

local function disc_flush(force)
    if #disc.buf == 0 then return end
    if not force and NOW - disc.last_flush < 1 then return end
    disc.last_flush = NOW
    disc_write(DISC_EVENTS, table.concat(disc.buf, "\n") .. "\n", "a")
    disc.buf = {}
end

local function disc_stop()
    for path, ids in pairs(disc.hooks) do
        if ids.pre then pcall(UnregisterHook, path, ids.pre, ids.post) end
    end
    local lines = { "", "==== RESUMO (chamadas por funcao) ====" }
    local list = {}
    for path, n in pairs(disc.calls) do list[#list + 1] = { path, n } end
    table.sort(list, function(a, b) return a[2] > b[2] end)
    for _, it in ipairs(list) do
        lines[#lines + 1] = string.format("%6d  %s%s", it[2], it[1], disc.hooks[it[1]] and disc.hooks[it[1]].noisy and "  (ruidosa, parou de gravar)" or "")
    end
    disc.buf[#disc.buf + 1] = table.concat(lines, "\n")
    disc_flush(true)
    log(string.format("Descoberta encerrada: %d eventos gravados em %s", disc.n_events, DISC_EVENTS))
    if UI_toast then UI_toast("Gravação salva (" .. disc.n_events .. " eventos)") end
    disc.active = false
    disc.hooks = {}
end

local function disc_on_call(path, short, ctx)
    local t = NOW
    local w = disc.window[path]
    if not w or t - w.start > 2 then
        w = { start = t, n = 0 }
        disc.window[path] = w
    end
    w.n = w.n + 1
    disc.calls[path] = (disc.calls[path] or 0) + 1
    local h = disc.hooks[path]
    if w.n > 40 or disc.calls[path] > 300 then
        if h and not h.noisy then
            h.noisy = true
            if h.pre then pcall(UnregisterHook, path, h.pre, h.post) end
            disc.buf[#disc.buf + 1] = string.format("%.2f  [ruidosa: parou de gravar] %s", t, short)
        end
        return
    end
    local who = "?"
    pcall(function() who = obj_name(ctx:get()) end)
    local st = local_state
    disc.n_events = disc.n_events + 1
    disc.buf[#disc.buf + 1] = string.format("%.2f  %-60s  em %-40s  (eu: %d %d %d)", t, short, who,
        st and I(st.x) or 0, st and I(st.y) or 0, st and I(st.z) or 0)
end

local function disc_start(st)
    disc_new_files()
    disc.active = true
    disc.calls, disc.window, disc.buf, disc.n_events = {}, {}, {}, 0
    local counts, sample, classes = {}, {}, {}
    local function scan(kind)
        local ok, all = pcall(FindAllOf, kind)
        if not ok or not all then return end
        for _, a in pairs(all) do
            local okc, cls = pcall(function() return a:GetClass() end)
            if okc and valid(cls) then
                local cp = path_of(full_name(cls))
                if not counts[cp] then
                    counts[cp] = 0
                    sample[cp] = obj_name(a)
                    classes[cp] = cls
                end
                counts[cp] = counts[cp] + 1
            end
        end
    end
    scan("Actor")
    scan("ActorComponent")

    -- o jogador e o controle dele sempre entram (e por eles que as interacoes comecam)
    local extra = {}
    for _, o in ipairs({ st.pawn, st.pc }) do
        local okc, cls = pcall(function() return o:GetClass() end)
        if okc and valid(cls) then
            local cp = path_of(full_name(cls))
            extra[cp] = true
            if not counts[cp] then
                counts[cp] = 1
                sample[cp] = obj_name(o)
                classes[cp] = cls
            end
        end
    end

    local order = {}
    for cp in pairs(counts) do order[#order + 1] = cp end
    table.sort(order, function(a, b) return counts[a] > counts[b] end)

    local out = {
        "PoppyMP - descoberta | capitulo " .. CHAPTER .. " | mapa " .. tostring(st.level),
        "posicao do jogador: " .. I(st.x) .. " " .. I(st.y) .. " " .. I(st.z),
        "jogador: " .. full_name(st.pawn),
        "",
    }
    local to_hook = {}
    for _, cp in ipairs(order) do
        out[#out + 1] = string.format("%5d  %s   (ex.: %s)", counts[cp], cp, sample[cp])
        if is_game_class(cp) then
            -- funcoes da classe e das classes-pai do jogo (para em /Script/)
            local cls = classes[cp]
            local depth = 0
            while valid(cls) and depth < 6 do
                local fp = path_of(full_name(cls))
                if not is_game_class(fp) then break end
                local names = {}
                pcall(function()
                    cls:ForEachFunction(function(fn)
                        local n = obj_name(fn)
                        names[#names + 1] = n
                        if interesting(cp, extra) and not DISC_SKIP[n] and not n:find("^ExecuteUbergraph")
                            and not n:find("__UpdateFunc$") then
                            to_hook[#to_hook + 1] = { path = path_of(full_name(fn)), short = (fp:match("([^%.]+)$") or fp) .. ":" .. n }
                        end
                    end)
                end)
                table.sort(names)
                if #names > 0 then
                    out[#out + 1] = "         " .. (depth > 0 and ("herda de " .. fp .. ": ") or "") .. table.concat(names, ", ")
                end
                local oks, sup = pcall(function() return cls:GetSuperStruct() end)
                cls = oks and sup or nil
                depth = depth + 1
            end
        end
    end
    disc_write(DISC_CLASSES, table.concat(out, "\n") .. "\n")
    disc.class_objs, disc.counts, disc.extra = classes, counts, extra

    -- gancho em cada funcao interessante (sem repetir)
    local seen, n_hooks = {}, 0
    disc_write(DISC_EVENTS, "PoppyMP - eventos | capitulo " .. CHAPTER .. " | mapa " .. tostring(st.level) .. "\n")
    for _, h in ipairs(to_hook) do
        if n_hooks >= 800 then break end
        if not seen[h.path] then
            seen[h.path] = true
            local okh, pre, post = pcall(RegisterHook, h.path, function(ctx) disc_on_call(h.path, h.short, ctx) end)
            if okh and pre then
                disc.hooks[h.path] = { pre = pre, post = post }
                n_hooks = n_hooks + 1
            end
        end
    end
    log(string.format("Descoberta iniciada: %d tipos de pecas listados, %d funcoes sendo observadas.", #order, n_hooks))
    log("Jogue normalmente (abra portas, use a GrabPack, pegue itens, morra...) e aperte Ctrl+F10 de novo para encerrar.")
    if UI_toast then UI_toast("Gravação iniciada") end
end



-- ------------------------------------------------------------
-- Ctrl+F12: lista as funcoes (com parametros) das pecas nativas que
-- importam para a sincronizacao. Nao precisa jogar: so estar no mapa.
-- Arquivo: Mods\PoppyMP\funcoes_<data>.txt
-- ------------------------------------------------------------
local FUNC_CLASSES = {
    "BaseDoor", "DoorManager", "Checkpoint", "CheckpointSubsystem", "SaveGameSubsystemV2",
    "MobSaveActorBase", "InteractableObjectBase", "PoppyInventoryManagerComponent",
    "BasicPowerReceiverBase", "BasicPowerSourceBase", "BasicPowerPoleBase", "HandScannerBase",
    "SwingHandle", "NotifyInteractable", "NotifyTrigger", "PoppyGameMode", "PoppyCharacter",
    "PoppyPlayerController", "PoppyGrabPackComponent", "ObjectivesSubsystem", "LevelStreamingSubsystem",
    -- capitulo 3
    "SaveableActor", "CheckpointTrigger", "InteractableBase", "LockedDoorComponent", "ReceiverPoweredDoor",
    "PullDownDoor", "RotatingKeyDoor", "HandInteractable", "SimulatedInteractable",
}

local function prop_desc(prop)
    local n = "?"
    pcall(function() n = prop:GetFName():ToString() end)
    local t = ""
    pcall(function() t = prop:GetClass():GetFName():ToString() end)
    return n .. (t ~= "" and (":" .. t:gsub("Property$", "")) or "")
end

local function dump_functions(st)
    local stamp = (os.date and os.date("%Y%m%d_%H%M%S")) or tostring(os.time())
    local path = MOD_DIR .. MOD_SEP .. "funcoes_" .. stamp .. ".txt"
    local out = { "PoppyMP - funcoes | capitulo " .. CHAPTER .. " | mapa " .. tostring(st and st.level), "" }
    local seen = {}
    local found = 0
    local function dump_class(cls, label)
        local depth = 0
        while valid(cls) and depth < 8 do
            local cp = path_of(full_name(cls))
            if seen[cp] or cp:find("^/Script/CoreUObject") or cp == "/Script/Engine.Actor" or cp == "/Script/Engine.Object" then break end
            seen[cp] = true
            local lines = {}
            pcall(function()
                cls:ForEachFunction(function(fn)
                    local params = {}
                    pcall(function() fn:ForEachProperty(function(pr) params[#params + 1] = prop_desc(pr) end) end)
                    lines[#lines + 1] = "    " .. obj_name(fn) .. "(" .. table.concat(params, ", ") .. ")"
                end)
            end)
            table.sort(lines)
            out[#out + 1] = (depth == 0 and ("== " .. label .. "  ") or "   herda de ") .. cp .. "  (" .. #lines .. " funcoes)"
            for _, l in ipairs(lines) do out[#out + 1] = l end
            local oks, sup = pcall(function() return cls:GetSuperStruct() end)
            cls = oks and sup or nil
            depth = depth + 1
        end
        out[#out + 1] = ""
    end
    for _, name in ipairs(FUNC_CLASSES) do
        local ok, all = pcall(FindAllOf, name)
        if ok and all then
            for _, inst in pairs(all) do
                if valid(inst) then
                    local okc, cls = pcall(function() return inst:GetClass() end)
                    if okc and valid(cls) then
                        found = found + 1
                        dump_class(cls, name .. " (ex.: " .. obj_name(inst) .. ")")
                    end
                    break
                end
            end
        else
            out[#out + 1] = "-- " .. name .. ": nenhuma instancia neste mapa"
        end
    end
    disc_write(path, table.concat(out, "\n") .. "\n")
    log(string.format("Funcoes listadas: %d tipos encontrados -> %s", found, path))
    if UI_toast then UI_toast("Funções listadas! Pode fechar o jogo.") end
end

-- ------------------------------------------------------------
-- Monstros sincronizados
-- Quem tem o menor numero na sala (entre os que estao no mesmo capitulo e
-- mapa) e a "autoridade": envia onde cada monstro esta. Nos outros PCs o
-- monstro local para de andar sozinho e segue o da autoridade. Se a
-- autoridade some, o monstro local volta a andar sozinho.
-- ------------------------------------------------------------
local npc = {
    actors = {}, scanned_at = -100,
    out_seq = 0, sent_at = -100,
    in_seq = -1, from = nil, snap_at = -100,
    targets = {},     -- nome -> {x,y,z,yaw,pitch,roll}
    controlled = {},  -- nome -> { actor, cx, cy, cz, cyaw, cpitch, croll }
    authority = nil,
    logged = nil,
}

local function npc_reset()
    npc.actors, npc.scanned_at = {}, -100
    npc.targets, npc.controlled = {}, {}
    npc.from, npc.snap_at, npc.authority = nil, -100, nil
end

npc_reset_hook = npc_reset

-- 3.8.6: monstro de perseguicao ROTEIRADA (anda num trilho/spline e "persegue" quem joga naquele PC:
-- BP_GenericLocomotion / *_loco do Cap. 4 e 5). Copiar a posicao dele de um PC para o outro desligava o
-- monstro do amigo (sem Tick): o trilho, os sustos e as cenas do mapa dele quebravam e ele morria
-- logo no comeco do Cap. 5. Esses ficam com cada PC; a largada/morte/fim sao sincronizados.
npc.scripted_cls = {}
npc.LOCAL_CHASERS = { "huggycharacter_bp",
    -- 3.9.5 (lido dos arquivos do Cap. 2): a Mommy da perseguicao (MommyGoAlongSpline) corre num trilho ate
    -- GetPlayerPawn(0) = quem joga naquele PC; o susto/morte (KillPlayer) e local
    "mommygoalongspline",
    -- 4.1.0 (Cap. 3 e 4): cada perseguicao corre atras de quem joga naquele PC (GetPlayerCharacter(0))
    "catnap_chase", "dogday_chase", "nightmarehuggychase", "doctor_wraithrun", "yarnaby_cinematic" }
-- monstros de perseguicao que nao sao "Character" (atores que andam num trilho)
npc.CHASE_ACTORS = { "MommyGoAlongSpline_C", "MommyGoAlongSpline_ConveyorAccessRoom_C",
    -- 4.1.0: perseguicoes do Cap. 3 e 4 que sao atores (andam num trilho), lidas dos arquivos
    "BP_DogDay_Chase_C", "BP_NightmareHuggyChaseUpdated_C", "BP_NightmareHuggyChase_FurChild_C",
    "BP_Doctor_WraithRun_C", "BP_Yarnaby_Cinematic_C" }
npc.is_scripted = function(a)
    if cfg.SyncScriptedChase then return false end
    local okc, cls = pcall(function() return a:GetClass() end)
    if not okc or not valid(cls) then return false end
    local key = obj_name(cls)
    local known = npc.scripted_cls[key]
    if known ~= nil then return known end
    local res, depth, c = false, 0, cls
    if obj_name(a):lower():find("_loco", 1, true) then res = true end
    -- 3.9.0 (lido dos arquivos do Cap. 1): HuggyCharacter_BP e o Huggy da perseguicao final do Cap. 1. A IA
    -- dele faz "MoveTo" ate GetPlayerCharacter(0) = quem joga NAQUELE PC, e o susto/morte e local. Copiar a
    -- posicao do Huggy do host desligava o Huggy do amigo (sem Tick) e ele seguia o host: perseguicao bugada.
    for _, w in ipairs(npc.LOCAL_CHASERS) do
        if key:lower():find(w, 1, true) then res = true end
    end
    while not res and c and valid(c) and depth < 8 do
        local n = obj_name(c):lower()
        if n:find("genericlocomotion", 1, true) or n:find("_loco_", 1, true) or n:find("chaser", 1, true) then res = true end
        if not res then
            pcall(function()
                c:ForEachFunction(function(fn)
                    local fnn = obj_name(fn)
                    if fnn == "UpdateSplineMovement" or fnn == "ManageChaseSpring" or fnn == "EndManageChaseSpring" then res = true end
                    -- Cap. 1: o Huggy da perseguicao da ventilacao (HuggyVent_Character) corre num trilho
                    -- ("Find Dist Along Spline..."): mesma coisa
                    if fnn:lower():find("along spline", 1, true) or fnn:lower():find("alongspline", 1, true) then res = true end
                end)
            end)
        end
        local oks, sup = pcall(function() return c:GetSuperStruct() end)
        c = oks and sup or nil
        depth = depth + 1
    end
    npc.scripted_cls[key] = res
    if res then log("Perseguicao roteirada (" .. key .. "): cada PC roda a sua; largada, morte e fim sincronizados.") end
    return res
end

-- 3.8.9: objetos com nome de monstro que sao cenario (lido dos arquivos do Cap. 1): o Huggy de pose do saguao
-- (huggy_temp_poseBP / ator "huggy_male_rig_Skeleton_Sequence_Blueprint": o circuito da sala de energia
-- manda ElectricalInterface para ele e ele se destroi) e a mao gigante do Huggy com a chave (HuggyHandBP:
-- e um Character, o jogo da IA para ele, entao nao da para separar por tipo; vai pelo nome)
npc.PROP_NAMES = { "huggyhandbp", "huggy_temp_pose", "huggy_male_rig", "_sequence_blueprint" }
npc.prop_cls = {}
npc.prop_like = function(a, cname)
    if not cname then
        local okc, cls = pcall(function() return a:GetClass() end)
        cname = okc and valid(cls) and obj_name(cls) or obj_name(a)
    end
    if npc.prop_cls[cname] then return true end
    -- so pelo nome: no Cap. 1 ha atores "Huggy" que NAO sao personagem mas fazem parte da perseguicao/sustos
    -- (HuggyTrack = trilho da perseguicao, HuggyStorageScare, HuggyTriggerVolume, HuggyRevealVolume)
    local clow = cname:lower()
    for _, w in ipairs(npc.PROP_NAMES) do
        if clow:find(w, 1, true) then npc.prop_cls[cname] = true; return true end
    end
    local alow = obj_name(a):lower()             -- nome do ator: vale so para ele (nao guarda pela classe)
    for _, w in ipairs(npc.PROP_NAMES) do
        if alow:find(w, 1, true) then return true end
    end
    return false
end

local function npc_scan(force)
    if not force and NOW - npc.scanned_at < 2 then return end
    npc.scanned_at = NOW
    local found = {}
    local classes = {}
    for _, c in ipairs(cfg.NPCClasses) do classes[#classes + 1] = c end
    -- todos os capitulos: qualquer personagem que nao seja jogador (monstros, bonecos que andam)
    -- (Pawn: inclui os bichos que nao sao "Character", como insetos/brinquedos que andam)
    if cfg.NPCAuto then classes[#classes + 1] = "Character"; classes[#classes + 1] = "Pawn" end
    for _, cls in ipairs(classes) do
        local ok, all = pcall(FindAllOf, cls)
        if ok and all then
            for _, a in pairs(all) do
                if valid(a) then
                    local low = obj_name(a):lower()
                    local skip = false
                    for _, w in ipairs({ "player", "firstperson", "poppycharacter", "hazmat", "ghost", "spectator" }) do
                        if low:find(w, 1, true) then skip = true end
                    end
                    if not skip then
                        local okp, mine = pcall(function() return cached_pc and full_name(cached_pc:K2_GetPawn()) end)
                        if okp and mine and mine == full_name(a) then skip = true end
                    end
                    if not skip and npc.is_scripted(a) then skip = true end
                    if not skip and npc.prop_like(a) then skip = true end
                    if not skip then found[sanitize(obj_name(a), 120)] = a end
                end
            end
        end
    end
    npc.actors = found
end

local function npc_release(why)
    local n = 0
    for name, c in pairs(npc.controlled) do
        if valid(c.actor) then
            pcall(function() c.actor:SetActorTickEnabled(true) end)
            n = n + 1
        end
    end
    npc.controlled = {}
    npc.targets = {}
    if n > 0 then log("Monstros voltaram a andar sozinhos (" .. why .. ").") end
    npc.logged = nil
end

-- autoridade = menor numero entre mim e quem esta no mesmo capitulo e mapa
local function npc_authority(st)
    if not (remote.connected and (NOW - remote.changed_at) < 3) or remote.my_id == 0 then return nil end
    local best, others = remote.my_id, 0
    for _, p in ipairs(remote.players) do
        -- quem esta morto/assistindo nao manda nos monstros (o monstro dele esta na cena de morte)
        local busy = remote.busy and remote.busy[p.id] and NOW - remote.busy[p.id] < 5
        if p.chapter == CHAPTER and p.level == st.level and not busy then
            others = others + 1
            if p.id < best then best = p.id end
        end
    end
    if others == 0 then return nil end
    return best
end

local function npc_send(st)
    if NOW - npc.sent_at < 1 / math.max(1, cfg.NPCHz) then return end
    npc.sent_at = NOW
    npc_scan(false)
    local parts = {}
    -- os mais perto de voce primeiro (o pacote leva ate 24)
    local order = {}
    for name, a in pairs(npc.actors) do
        if valid(a) then
            local okl, loc = pcall(function() return a:K2_GetActorLocation() end)
            if okl and loc then
                local ddx, ddy, ddz = loc.X - st.x, loc.Y - st.y, loc.Z - st.z
                order[#order + 1] = { name = name, a = a, d = ddx * ddx + ddy * ddy + ddz * ddz }
            end
        end
    end
    table.sort(order, function(p, q) return p.d < q.d end)
    for _, it in ipairs(order) do
        local name, a = it.name, it.a
        if #parts < 24 then
            local okl, loc = pcall(function() return a:K2_GetActorLocation() end)
            local okr, rot = pcall(function() return a:K2_GetActorRotation() end)
            if okl and loc then
                local r = (okr and rot) or {}
                parts[#parts + 1] = string.format("%s,%d,%d,%d,%d,%d,%d,0", name,
                    I(loc.X), I(loc.Y), I(loc.Z),
                    I(norm_deg(r.Yaw or 0) * 10), I(norm_deg(r.Pitch or 0) * 10), I(norm_deg(r.Roll or 0) * 10))
            end
        end
    end
    if #parts == 0 then return end
    npc.out_seq = npc.out_seq + 1
    local f = io.open(NPC_OUT_FILE, "w")
    if not f then return end
    f:write(string.format("PMP1 %d %s %s\n%s\nEND\n", npc.out_seq, CHAPTER, st.level, table.concat(parts, ";")))
    f:close()
end

local function npc_read(st, authority)
    local f = io.open(NPC_IN_FILE, "r")
    if not f then return end
    local data = f:read("a")
    f:close()
    if not data or not data:find("\nEND%s*$") then return end
    local seq = tonumber(data:match("^PMP1 (%d+)"))
    if not seq or seq == npc.in_seq then return end
    npc.in_seq = seq
    for line in data:gmatch("[^\r\n]+") do
        local from, chap, level, age, payload = line:match("^(%d+) (%S+) (%S+) (%d+) (%S*)$")
        if from and tonumber(from) == authority and chap == CHAPTER and level == st.level and tonumber(age) < 1500 then
            npc.from = tonumber(from)
            npc.snap_at = NOW - tonumber(age) / 1000
            for item in payload:gmatch("[^;]+") do
                local name, x, y, z, yaw, pitch, roll = item:match("^([%w_%-%.]+),(%-?%d+),(%-?%d+),(%-?%d+),(%-?%d+),(%-?%d+),(%-?%d+)")
                if name then
                    npc.targets[name] = { x = tonumber(x), y = tonumber(y), z = tonumber(z),
                        yaw = tonumber(yaw) / 10, pitch = tonumber(pitch) / 10, roll = tonumber(roll) / 10 }
                end
            end
        end
    end
end

local function npc_follow(st, dt)
    local alpha = math.min(1, 1 - math.exp(-dt * 10))
    for name, t in pairs(npc.targets) do
        local c = npc.controlled[name]
        if not c or not valid(c.actor) then
            local a = npc.actors[name]
            if not valid(a) then
                npc_scan(true)
                a = npc.actors[name]
            end
            if not valid(a) then
                -- bicho criado na hora (nome com numero diferente em cada PC): o do mesmo tipo
                -- mais perto da posicao dele que ainda nao esta seguindo ninguem
                local base = name:gsub("_%d+$", "")
                if base ~= name then
                    local claimed = {}
                    for _, cc in pairs(npc.controlled) do if valid(cc.actor) then claimed[full_name(cc.actor)] = true end end
                    local best, bd = nil, 2000
                    for n2, a2 in pairs(npc.actors) do
                        if valid(a2) and n2:gsub("_%d+$", "") == base and not npc.targets[n2] and not claimed[full_name(a2)] then
                            local okl, l2 = pcall(function() return a2:K2_GetActorLocation() end)
                            if okl and l2 then
                                local d2 = math.sqrt((l2.X - t.x) ^ 2 + (l2.Y - t.y) ^ 2 + (l2.Z - t.z) ^ 2)
                                if d2 < bd then best, bd = a2, d2 end
                            end
                        end
                    end
                    a = best
                end
            end
            if valid(a) then
                pcall(function() a:SetActorTickEnabled(false) end)
                c = { actor = a, cx = t.x, cy = t.y, cz = t.z, cyaw = t.yaw, cpitch = t.pitch, croll = t.roll }
                npc.controlled[name] = c
                if not npc.logged then
                    npc.logged = true
                    log("Monstros sincronizados: seguindo o jogador #" .. tostring(npc.from) .. ".")
                end
            end
        end
        if c then
            local dx, dy, dz = t.x - c.cx, t.y - c.cy, t.z - c.cz
            if dx * dx + dy * dy + dz * dz > 1500 * 1500 then
                c.cx, c.cy, c.cz, c.cyaw = t.x, t.y, t.z, t.yaw
            else
                c.cx, c.cy, c.cz = c.cx + dx * alpha, c.cy + dy * alpha, c.cz + dz * alpha
                c.cyaw = lerp_angle(c.cyaw, t.yaw, alpha)
            end
            c.cpitch, c.croll = t.pitch, t.roll
            local ok, err = false, nil
            if OBJ.live(c.actor) then
                ok, err = pcall(function()
                    c.actor:K2_SetActorLocationAndRotation({ X = c.cx, Y = c.cy, Z = c.cz },
                        { Pitch = c.cpitch, Yaw = c.cyaw, Roll = c.croll }, false, {}, true)
                end)
            end
            -- monstro sumiu (o jogo apagou): esquece ele (antes continuava tentando mexer no apagado)
            if not ok then npc.controlled[name] = nil; npc.actors[name] = nil end
        end
    end
end

local function npc_update(st, dt)
    if not cfg.SyncNPCs or (#cfg.NPCClasses == 0 and not cfg.NPCAuto) then return end
    -- voce morto/assistindo: o jogo reinicia o monstro na cena de morte; nao mexer nele
    if npc.paused then
        if next(npc.controlled) then npc_release("voce morreu/esta assistindo") end
        return
    end
    local authority = npc_authority(st)
    if authority ~= npc.authority then
        if npc.authority ~= nil and next(npc.controlled) then npc_release("quem controlava mudou") end
        npc.authority = authority
    end
    if not authority then return end
    if authority == remote.my_id then
        npc_send(st)
    else
        npc_read(st, authority)
        if NOW - npc.snap_at > 2 then
            if next(npc.controlled) then npc_release("sem dados do outro PC") end
            return
        end
        npc_follow(st, dt)
    end
end


-- definidos na secao "Coop" mais abaixo
local coop_crate_payload, coop_fast_world, coop_apply_crates, coop_on_friend_cp, coop_mark_reached, coop_reset

-- ------------------------------------------------------------
-- Portas e checkpoint sincronizados
-- Cada PC envia: checkpoint atual, portas abertas e portas fechadas
-- (cada porta vira um codigo curto: crc32 do nome, que e igual nos dois PCs).
-- Quando uma porta abre no PC de alguem, ela e aberta nos outros.
-- (So abrir: fechar a forca poderia prender alguem do lado errado.)
-- ------------------------------------------------------------
local crc32_hex
do
local CRC_TABLE = {}
for i = 0, 255 do
    local c = i
    for _ = 1, 8 do
        if c & 1 == 1 then c = 0xEDB88320 ~ (c >> 1) else c = c >> 1 end
    end
    CRC_TABLE[i] = c
end
crc32_hex = function(str)
    local c = 0xFFFFFFFF
    for i = 1, #str do
        c = CRC_TABLE[(c ~ str:byte(i)) & 0xFF] ~ (c >> 8)
    end
    return string.format("%08x", (c ~ 0xFFFFFFFF) & 0xFFFFFFFF)
end
end

local world = {
    doors = {}, scanned_at = -100,
    out_seq = 0, sent_at = -100, last_payload = nil,
    in_seq = -1,
    remote = {},       -- id -> { opens = {crc=true}, cp = tag }
    queue = {},        -- crcs para abrir
    tried = {},        -- crc -> { n, at }
    my_cp = "",
}

local function world_reset()
    world.doors, world.scanned_at = {}, -100
    world.remote, world.queue, world.tried = {}, {}, {}
    world.last_payload = nil
    if coop_reset then coop_reset() end
end
world_reset_hook = world_reset

local LOCAL_PREFIXES = { "CallFunc_", "K2Node_", "Temp_", "Local", "UberGraph", "ReturnValue" }
local DEFAULT_BY_TYPE = {
    BoolProperty = false, IntProperty = 0, Int64Property = 0, FloatProperty = 0, DoubleProperty = 0,
    ByteProperty = 0, EnumProperty = 0, StrProperty = "", TextProperty = "",
    ArrayProperty = {},
}

-- chama obj:nome(...). Se a funcao pedir parametros, preenche com valores padrao.
local function call_default(obj, fname, ...)
    local extra = table.pack(...)
    local ok, err = pcall(function() return obj[fname](obj, table.unpack(extra, 1, extra.n)) end)
    if ok then return true end
    -- descobre os parametros pela assinatura da funcao
    local okc, cls = pcall(function() return obj:GetClass() end)
    local params, found = {}, false
    local depth = 0
    while okc and valid(cls) and not found and depth < 8 do
        pcall(function()
            cls:ForEachFunction(function(fn)
                if not found and obj_name(fn) == fname then
                    found = true
                    pcall(function()
                        fn:ForEachProperty(function(pr)
                            local pn = obj_name(pr)
                            for _, pre in ipairs(LOCAL_PREFIXES) do
                                if pn:sub(1, #pre) == pre then return true end
                            end
                            local tn = "?"
                            pcall(function() tn = pr:GetClass():GetFName():ToString() end)
                            params[#params + 1] = tn
                        end)
                    end)
                end
            end)
        end)
        local oks, sup = pcall(function() return cls:GetSuperStruct() end)
        cls = oks and sup or nil
        depth = depth + 1
    end
    if not found then return false, err end
    local args, n = {}, 0
    for i, tn in ipairs(params) do
        n = i
        if extra[i] ~= nil then
            args[i] = extra[i]
        elseif DEFAULT_BY_TYPE[tn] ~= nil then
            args[i] = DEFAULT_BY_TYPE[tn]
        elseif tn == "NameProperty" then
            args[i] = FName("None")
        elseif tn == "StructProperty" then
            args[i] = {}
        else
            args[i] = nil
        end
    end
    local ok2, err2 = pcall(function() return obj[fname](obj, table.unpack(args, 1, n)) end)
    if ok2 then return true end
    return false, err2
end

local function door_is_open(d, t)
    local spec = t.IsOpen or ""
    if spec:sub(-2) == "()" then
        local fn = spec:sub(1, -3)
        local ok, v = pcall(function() return d[fn](d) end)
        if ok and type(v) == "boolean" then return v end
        return nil
    end
    local ok, v = pcall(function() return d[spec] end)
    if ok and type(v) == "boolean" then return v end
    return nil
end

local function world_scan(force)
    if not force and NOW - world.scanned_at < 3 then return end
    world.scanned_at = NOW
    local found = {}
    for _, t in ipairs(cfg.DoorTypes) do
        if type(t) == "table" and t.Class then
            local ok, all = pcall(FindAllOf, t.Class)
            if ok and all then
                for _, d in pairs(all) do
                    if valid(d) then
                        local key = crc32_hex(sanitize(obj_name(d), 120))
                        if not found[key] then found[key] = { actor = d, t = t } end
                    end
                end
            end
        end
    end
    world.doors = found
end

local function sanitize_tag(s)
    s = tostring(s or ""):gsub("[^%w%._%-]", "")
    if s == "None" then s = "" end
    return s:sub(1, 80)
end

local function current_checkpoint()
    if world.cp_override then return world.cp_override end
    local ok, subs = pcall(FindFirstOf, cfg.CheckpointClass)
    if not ok or not valid(subs) then return "" end
    for _, fname in ipairs({ "K2_GetCurrentCheckpointId", "GetCurrentCheckpointId" }) do
        local ok2, tag = pcall(function() return subs[fname](subs) end)
        if ok2 and tag then
            local ok3, name = pcall(function() return tag.TagName:ToString() end)
            if ok3 and name then return sanitize_tag(name) end
        end
    end
    local ok4, name = pcall(function() return subs.CurrentCheckpointId.TagName:ToString() end)
    if ok4 and name then return sanitize_tag(name) end
    return ""
end

local function world_send(st)
    local interval = (coop_fast_world and coop_fast_world()) and 0.1 or 0.5
    if NOW - world.sent_at < interval then return end
    -- mapa (re)carregando / morto / assistindo: caixas e portas voltaram ao save; nao manda isso
    if world.quiet and world.quiet() then return end
    world.sent_at = NOW
    world_scan(false)
    local opens, backs, closed = {}, {}, {}
    for key, e in pairs(world.doors) do
        if valid(e.actor) then
            local open = door_is_open(e.actor, e.t)
            if open == true then
                local fwd = true
                if e.t.DirProp then
                    local okd, v = pcall(function() return e.actor[e.t.DirProp] end)
                    if okd and v == false then fwd = false end
                end
                if fwd then opens[#opens + 1] = key else backs[#backs + 1] = key end
            elseif open == false then closed[#closed + 1] = key end
        end
    end
    table.sort(opens); table.sort(backs); table.sort(closed)
    world.my_cp = current_checkpoint()
    if coop_mark_reached then coop_mark_reached(world.my_cp) end
    local payload = "c:" .. world.my_cp .. ";o:" .. table.concat(opens, ",") .. ";b:" .. table.concat(backs, ",")
    if coop_crate_payload then
        local k, m, q = coop_crate_payload(1250 - #payload - 60)
        if k ~= "" then payload = payload .. ";k:" .. k end
        if q and q ~= "" then payload = payload .. ";q:" .. q end
        if m and m ~= "" then payload = payload .. ";m:" .. m end
    end
    local rest = 1250 - #payload
    local z = {}
    for _, k in ipairs(closed) do
        if rest < 10 then break end
        z[#z + 1] = k
        rest = rest - 9
    end
    payload = payload .. ";z:" .. table.concat(z, ",")
    if payload == world.last_payload and NOW - (world.heartbeat or -100) < 2 then return end
    world.last_payload = payload
    world.heartbeat = NOW
    world.out_seq = world.out_seq + 1
    local f = io.open(WORLD_OUT_FILE, "w")
    if not f then return end
    f:write(string.format("PMP1 %d %s %s\n%s\nEND\n", world.out_seq, CHAPTER, st.level, payload))
    f:close()
end

local function player_name(id)
    for _, p in ipairs(remote.players) do
        if p.id == id then return p.name end
    end
    return "#" .. tostring(id)
end

local function world_read(st)
    local f = io.open(WORLD_IN_FILE, "r")
    if not f then return end
    local data = f:read("a")
    f:close()
    if not data or not data:find("\nEND%s*$") then return end
    local seq = tonumber(data:match("^PMP1 (%d+)"))
    if not seq or seq == world.in_seq then return end
    world.in_seq = seq
    for line in data:gmatch("[^\r\n]+") do
        local from, chap, level, age, payload = line:match("^(%d+) (%S+) (%S+) (%d+) (%S*)$")
        from = tonumber(from)
        if from and from ~= remote.my_id and chap == CHAPTER and level == st.level and tonumber(age) < 5000 then
            local cp = payload:match("c:([^;]*)") or ""
            local o = payload:match("o:([^;]*)") or ""
            local b = payload:match("b:([^;]*)") or ""
            local r = world.remote[from]
            local first = (r == nil)
            if first then r = { opens = {}, cp = cp } world.remote[from] = r end
            local opens = {}
            for list, dir in pairs({ [o] = "f", [b] = "b" }) do
                for key in list:gmatch("[0-9a-f]+") do
                    opens[key] = dir
                    if not r.opens[key] then
                        -- porta acabou de abrir no PC dele (ou ja estava aberta quando eu cheguei)
                        world.queue[#world.queue + 1] = { key = key, dir = dir }
                    end
                end
            end
            r.opens = opens
            if coop_apply_crates then
                coop_apply_crates(from, payload:match("k:([^;]*)"), payload:match("m:([^;]*)"), payload:match("q:([^;]*)"))
            end
            if not first and cp ~= r.cp and cp ~= "" then
                local pulling = coop_on_friend_cp and coop_on_friend_cp(from, cp, st)
                if not pulling then
                    toast(player_name(from) .. " passou por um checkpoint")
                end
            end
            r.cp = cp
        end
    end
end

local function world_apply()
    local done = 0
    while #world.queue > 0 and done < 2 do
        local item = table.remove(world.queue, 1)
        local key, dir = item.key, item.dir
        local e = world.doors[key]
        if not e or not valid(e.actor) then
            world_scan(true)
            e = world.doors[key]
        end
        if e and valid(e.actor) and door_is_open(e.actor, e.t) == false then
            local tr = world.tried[key] or { n = 0, at = -100 }
            if tr.n < 3 and NOW - tr.at > 2 then
                tr.n, tr.at = tr.n + 1, NOW
                world.tried[key] = tr
                if e.t.Unlock then call_default(e.actor, e.t.Unlock, false) end
                local fname = (dir == "b" and e.t.OpenBack) or e.t.Open
                local ok, err = call_default(e.actor, fname)
                if ok then
                    done = done + 1
                    if not world.logged_door then
                        world.logged_door = true
                        log("Portas sincronizadas: abrindo a porta que o outro jogador abriu (" .. obj_name(e.actor) .. ").")
                    end
                else
                    report_error("abrir porta", err)
                end
            end
        end
    end
end

local function world_update(st)
    if not cfg.WorldSync or not (remote.connected and (NOW - remote.changed_at) < 3) then return end
    if #cfg.DoorTypes == 0 and cfg.CheckpointClass == "" and not cfg.CrateSync then return end
    world_send(st)
    world_read(st)
    world_apply()
end

local coop_update, coop_diag
local function build_coop()   -- funcao propria: o arquivo principal ja usa quase 200 variaveis locais
-- ------------------------------------------------------------
-- Coop (1.6): maos e cabos da GrabPack, puzzles, reacoes do mundo,
-- progresso do jogo, itens, caixas, morte/renascer ao lado do amigo e
-- "puxar" quem ficou para tras quando o outro passa um checkpoint.
--
-- Regras:
--   1. quem morre volta ao lado do amigo
--   2. item pego por um some para todos
--   3. quem ficou para tras e puxado quando o outro passa um checkpoint
--   4. so morre quem o monstro pegar (cada PC confere so o proprio jogador)
-- ------------------------------------------------------------
local EXTRA_OUT_FILE = IPC_DIR .. SEP .. "extra_out.txt"
local EXTRA_IN_FILE = IPC_DIR .. SEP .. "extra_in.txt"
local PROG_OUT_FILE = IPC_DIR .. SEP .. "prog_out.txt"
local PROG_IN_FILE = IPC_DIR .. SEP .. "prog_in.txt"

local function chan_write(path, seqn, level, payload)
    local f = io.open(path, "w")
    if not f then return false end
    f:write(string.format("PMP1 %d %s %s\n%s\nEND\n", seqn, CHAPTER, level, payload))
    f:close()
    return true
end

-- Le um arquivo *_in.txt. Devolve (seq, entradas) so se mudou desde last_seq.
local function chan_read(path, last_seq, level)
    local f = io.open(path, "r")
    if not f then return nil end
    local data = f:read("a")
    f:close()
    if not data or not data:find("\nEND%s*$") then return nil end
    local s = tonumber(data:match("^PMP1 (%d+)"))
    if not s or s == last_seq then return nil end
    local out = {}
    for line in data:gmatch("[^\r\n]+") do
        local from, chap, lvl, age, payload = line:match("^(%d+) (%S+) (%S+) (%d+) (%S*)$")
        from = tonumber(from)
        if from and from ~= remote.my_id and chap == CHAPTER and lvl == level and tonumber(age) < 5000 then
            out[#out + 1] = { from = from, payload = payload, age = tonumber(age) }
        end
    end
    return s, out
end

local function pfield(payload, key)
    return payload:match("^" .. key .. ":([^;]*)") or payload:match(";" .. key .. ":([^;]*)")
end

local function list_set(str, pat)
    local set = {}
    for k in (str or ""):gmatch(pat or "[0-9a-f]+") do set[k] = true end
    return set
end

local function keys_sorted(set)
    local out = {}
    for k in pairs(set) do out[#out + 1] = k end
    table.sort(out)
    return out
end

-- junta itens ate caber no orcamento de caracteres
local function join_budget(list, budget)
    local out, used = {}, 0
    for _, k in ipairs(list) do
        if used + #k + 1 > budget then return table.concat(out, ","), true end
        out[#out + 1] = k
        used = used + #k + 1
    end
    return table.concat(out, ","), false
end

local function lower_has_any(low, words)
    for _, w in ipairs(words or {}) do
        if low:find(w, 1, true) then return true end
    end
    return false
end

-- 3.9.0: objeto criado pelo jogo durante a partida (CatBee feita na maquina, baterias, pecas...) ganha um
-- nome com numero gerado na hora ("..._C_2147476588"), diferente em cada PC: o amigo pegava a CatBee e ela
-- continuava aqui. Esses usam uma chave estavel: ator-pai + componente; senao a classe (se so existe um);
-- senao a classe + o lugar onde foi visto primeiro.
local actor_key
do
local RT_KEY, RT_CLS = {}, {}
local function rt_count(cname)
    local c = RT_CLS[cname]
    if c and NOW - c.at < 3 then return c.n end
    local ok, all = pcall(FindAllOf, cname)
    local n = 0
    if ok and all then for _ in pairs(all) do n = n + 1 end end
    RT_CLS[cname] = { n = n, at = NOW }
    return n
end
actor_key = function(a)
    local n = obj_name(a)
    local num = n:match("_(%d+)$")
    -- so nomes gerados na hora pela Unreal 4 (contam para baixo a partir de 2147483647). Nomes "_UAID_..."
    -- dos mapas da Unreal 5 (Cap. 3 a 5) tambem tem numero grande, mas sao iguais nos dois PCs: ficam como estao.
    if not num or #num < 10 or tonumber(num) < 2100000000 or n:find("_UAID_", 1, true) then
        return crc32_hex(sanitize(n, 120))
    end
    local fullk = full_name(a)
    local cached = RT_KEY[fullk]
    if cached then return cached end
    local base
    local okp, par = pcall(function() return a:GetParentActor() end)
    if okp and par and valid(par) then
        local okc, pc = pcall(function() return a:GetParentComponent() end)
        base = "child:" .. actor_key(par) .. "/" .. ((okc and pc and valid(pc)) and obj_name(pc) or "?")
    else
        local okc, cls = pcall(function() return a:GetClass() end)
        local cname = (okc and cls and valid(cls)) and obj_name(cls) or n:gsub("_%d+$", "")
        if rt_count(cname) <= 1 then
            base = "cls:" .. cname
        else
            local ok, l = pcall(function() return a:K2_GetActorLocation() end)
            if ok and l then
                base = string.format("pos:%s:%d,%d,%d", cname, math.floor((l.X or 0) / 200 + 0.5),
                    math.floor((l.Y or 0) / 200 + 0.5), math.floor((l.Z or 0) / 200 + 0.5))
            else
                base = n
            end
        end
    end
    local k = crc32_hex(sanitize(base, 160))
    RT_KEY[fullk] = k
    return k
end
end

local function dist3(ax, ay, az, bx, by, bz)
    local dx, dy, dz = ax - bx, ay - by, az - bz
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local function actor_pos(a)
    local ok, l = pcall(function() return a:K2_GetActorLocation() end)
    if ok and l then return l.X or 0, l.Y or 0, l.Z or 0 end
    return nil
end

local function set_hidden(a, hidden)
    pcall(function() a:SetActorHiddenInGame(hidden) end)
end

-- procura uma funcao pelo nome na classe e nas classes-pai; devolve o caminho completo
local function find_function_path(cls, fname)
    local depth = 0
    while valid(cls) and depth < 10 do
        local found = nil
        pcall(function()
            cls:ForEachFunction(function(fn)
                if not found and obj_name(fn) == fname then found = fn end
            end)
        end)
        if found then return path_of(full_name(found)) end
        local ok, sup = pcall(function() return cls:GetSuperStruct() end)
        cls = ok and sup or nil
        depth = depth + 1
    end
    return nil
end

local APPLY_SKIP = { "OnRep", "Get", "Is", "Can", "Has", "Should", "BndEvt", "ExecuteUbergraph", "Receive", "K2_", "Print", "Debug" }
-- "~texto" = primeira funcao cujo nome contem o texto (sem getters/eventos internos)
local function resolve_apply(actor, name)
    if name:sub(1, 1) ~= "~" then return name end
    local sub = name:sub(2):lower()
    local okc, cls = pcall(function() return actor:GetClass() end)
    if not okc then return nil end
    local depth = 0
    while valid(cls) and depth < 10 do
        local found = nil
        pcall(function()
            cls:ForEachFunction(function(fn)
                if found then return end
                local n = obj_name(fn)
                if n:lower():find(sub, 1, true) and not n:find("__DelegateSignature$")
                    and not n:find("__UpdateFunc$") and not n:find("__FinishedFunc$") then
                    for _, p in ipairs(APPLY_SKIP) do
                        if n:sub(1, #p) == p then return end
                    end
                    found = n
                end
            end)
        end)
        if found then return found end
        local ok, sup = pcall(function() return cls:GetSuperStruct() end)
        cls = ok and sup or nil
        depth = depth + 1
    end
    return nil
end

local function apply_list(actor, list)
    if type(list) == "string" then list = { list } end
    for _, name in ipairs(list or {}) do
        local fname = resolve_apply(actor, name)
        if fname and call_default(actor, fname) then return fname end
    end
    return nil
end

local coop = {}
coop.PROP_WORDS = { "cutout", "cardboard", "poster", "statue", "plush", "painting", "picture", "photo", "mural",
    "sign", "_key", "key_", "keycard", "doll", "figure", "_case", "arm_train",
    -- Cap. 1: luzes que acendem no Huggy do saguao. (3.8.9: "huggycharacter_bp" saiu daqui: pelos arquivos do
    -- jogo e o Huggy da revelacao no corredor, com IA: corre ate voce, empurra e da o susto; cada PC tem o seu)
    "spotlights" }
for _, w in ipairs(npc.PROP_NAMES) do coop.PROP_WORDS[#coop.PROP_WORDS + 1] = w end
coop.strip_monsters = function(low)
    if not lower_has_any(low, coop.PROP_WORDS) then return low end
    for _, w in ipairs({ "huggy", "mommy", "kissy", "catnap", "doey", "monster", "creature", "enemy" }) do low = low:gsub(w, "") end
    return low
end
local ev                     -- eventos sincronizados (definido mais abaixo)
local heavy_last = {}        -- ultima vez que cada busca pesada rodou
local coop_life
coop_life = {          -- sobrevive a troca de mapa (morrer pode recarregar o mapa)
    dead = false, death_at = -100, respawn_at = nil, respawn_deadline = 0,
    death_checked = -100, logged = {},
}
remote.life = coop_life     -- o tick (fora desta funcao) usa F5/F9 por aqui

coop_reset = function()
    for path, h in pairs(coop.hooks or {}) do
        if h.pre then pcall(UnregisterHook, path, h.pre, h.post) end
    end
    coop.hooks, coop.hooked_class = {}, {}
    coop.puzzles, coop.done, coop.tried = {}, {}, {}
    coop.receivers, coop.recv_active, coop.recv_checked = {}, {}, -100
    coop.items, coop.picked, coop.items_checked = {}, {}, -100
    coop.crates, coop.crates_checked, coop.crate_auto, coop.crate_auto_n = {}, -100, {}, 0
    coop.crate_cand, coop.want_rescan = {}, nil
    coop.movers, coop.mover_list, coop.mover_rr, coop.mover_n, coop.mover_cls = {}, {}, 0, 0, {}
    coop.states, coop.state_list, coop.state_rr, coop.state_cls = {}, {}, 0, {}
    if ev then ev.crate_neg = {} end
    coop.puzzles_checked = -100
    coop.remote_prog, coop.remote_extra = {}, coop.remote_extra or {}
    coop.prog_seq, coop.prog_in, coop.prog_sent, coop.prog_last = coop.prog_seq or 0, -1, -100, nil
    coop.extra_seq, coop.extra_in, coop.extra_sent, coop.extra_last = coop.extra_seq or 0, -1, -100, nil
    coop.tags_api, coop.tags_api_at = nil, -100
    coop.my_tags, coop.tags_read_at = {}, -100
    coop.hands = {}
    heavy_last = {}
    coop.hand_mesh = coop.hand_mesh or {}
    coop.level_at = NOW
    -- 3.9.5: o mesmo mapa recarregado porque voce morreu: lembra as cenas que ja tocaram (nao tocam de novo)
    coop.seq_prev = { level = coop.seq_level, played = coop.seq_played or {} }
    if coop_life.shield then coop_life.shield.cols, coop_life.shield.orig, coop_life.shield.on = {}, {}, false end
    coop_life.caught = nil
    coop_life.loco_off, coop_life.loco_pos, coop_life.loco_seen, coop_life.loco_pos2 = {}, {}, {}, {}
    if coop_life.lv then coop_life.lv.seen, coop_life.lv.gone, coop_life.lv.at = {}, {}, -100 end
    coop_life.stale_chase = nil
    coop.seq_list, coop.seq_state, coop.seq_played = {}, {}, {}
    -- 4.3.9: os dois foram pegos (o jogo dos dois voltou ao checkpoint): as cenas comecam de novo para os dois
    if NOW - (coop_life.all_caught_at or -100) < 60 or coop.seq_friend_level ~= current_level then coop.seq_friend = {} end
    coop.seq_friend_level = current_level
    if coop.mh_clear then pcall(coop.mh_clear) end
    if coop.gs then
        -- 4.2.0: o mapa recarregou (ex.: morreu na sala do Musical Memory): o jogo apaga os ganchos dessa classe
        -- ("Unregistering script hook"); sem refazer, as batidas do amigo nao valiam mais e cada um tinha o seu jogo
        for _, h in ipairs(coop.gs.hooks or {}) do pcall(UnregisterHook, h[1], h[2], h[3]) end
        coop.gs.hooks, coop.gs.hooked, coop.gs.canon_hook = {}, false, false
        coop.gs.ctl, coop.gs.start_tried, coop.gs.applied = nil, nil, {}
    end
    if coop.tc then coop.tc.ctl, coop.tg.ctl, coop.tg.held = nil, nil, nil end
    if coop.cr then coop.cr.st, coop.cr.list, coop.cr.list_at = {}, nil, -100 end
    if coop.vs then coop.vs.st, coop.vs.list, coop.vs.list_at = {}, nil, -100 end
    if coop.mm then coop.mm.st, coop.mm.list, coop.mm.list_at = {}, nil, -100 end
    if coop.br then coop.br.st, coop.br.list, coop.br.list_at = {}, nil, -100 end
    if coop.us then
        coop.us.st, coop.us.list, coop.us.near, coop.us.byk, coop.us.list_at, coop.us.near_at = {}, {}, {}, {}, -100, -100
        coop.us.noisy = {}
    end
    if coop.tg then coop.tg.kill_at = nil end
    if ev then ev.cascade = {} end
    if coop.wm then
        for _, h in ipairs(coop.wm.hooks or {}) do pcall(UnregisterHook, h[1], h[2], h[3]) end
        coop.wm.hooks, coop.wm.hooked, coop.wm.ctl, coop.wm.pts, coop.wm.pts_at = {}, false, nil, nil, -100
        coop.wm.applied, coop.wm.ev, coop.wm.said = {}, {}, false
    end
    if coop.rm then coop.rm.actors, coop.rm.applied, coop.rm.at, coop.rm.recs, coop.rm.order, coop.rm.scan_at = {}, {}, {}, {}, {}, -100 end
    coop.vis = { watch = {}, list = {}, rr = 0, state = {}, applied = {}, cls = {}, n = 0 }
    coop.pull = nil
    coop.reached = {}
    coop.applied_log = 0
    coop.hv_mine = {}
    if ev then
        for path, h in pairs(ev.hooked) do pcall(UnregisterHook, path, h.pre, h.post) end
        ev.hooked, ev.checked, ev.actors, ev.mine, ev.applied, ev.scans, ev.quiet = {}, {}, {}, {}, {}, 0, {}
        ev.auto_n = 0
        for fid, e in pairs(ev.byfid) do if e.auto then ev.byfid[fid] = nil end end
    end
end
coop_reset()

-- 3.8.6: modelos/materiais do jogo guardados de um mapa nao valem no outro (o jogo descarrega e o
-- ponteiro velho derruba o jogo). Esquece tudo na troca de mapa; e procurado de novo na hora.
assets.drop_map_assets = function()
    assets.parent_mat, assets.parent_saved_tried, assets.parent_retry_at = nil, nil, nil
    coop.hand_mesh, coop.mesh_by_name, coop.rig_mesh, coop.hand_info, coop.mesh_try = {}, {}, {}, {}, {}
    coop_life.gp3_asset, coop_life.gp3_tried, coop_life.gp3_fail = nil, nil, nil
end

local function coop_log(key, msg)
    if coop_life.logged[key] then return end
    coop_life.logged[key] = true
    log(msg)
end

-- ---------- varredura do mapa (a cada 3 s) ----------
local function hook_puzzle(actor, t)
    if not t.Hook or t.Hook == "" or type(RegisterHook) ~= "function" then return end
    local okc, cls = pcall(function() return actor:GetClass() end)
    if not okc or not valid(cls) then return end
    local hk = path_of(full_name(cls)) .. "|" .. t.Hook
    if coop.hooked_class[hk] then return end
    coop.hooked_class[hk] = true
    local fpath = find_function_path(cls, t.Hook)
    if not fpath or coop.hooks[fpath] then return end
    local okh, pre, post = pcall(RegisterHook, fpath, function(ctx)
        local okg, obj = pcall(function() return ctx:get() end)
        if okg and valid(obj) then coop.done[actor_key(obj)] = true end
    end)
    if okh and pre then coop.hooks[fpath] = { pre = pre, post = post } end
end

local function find_all(class)
    local ok, all = pcall(FindAllOf, class)
    if ok and all then return all end
    return {}
end

-- menu principal do jogo: observa os cliques dos botoes (so o host manda; os amigos repetem)
UI.menu_hooked, UI.menu_checked = {}, {}
-- Um clique dispara varios eventos (o botao generico do menu e o botao "Novo jogo" da tela).
-- Junta os da mesma hora e manda so o mais especifico (o da tela, com o nome do botao).
UI.click_score = function(cname, fname)
    local sc, lowc, lowf = 0, cname:lower(), fname:lower()
    if fname:find("^BndEvt__") then sc = sc + 2 end
    if lowf:find("_button_", 1, true) then sc = sc + 4 end
    if lowc:find("screen", 1, true) or lowc:find("menu_", 1, true) then sc = sc + 2 end
    if lowc:find("menubutton", 1, true) or lowc:find("internal", 1, true) or lowf:find("commonbutton", 1, true)
        or fname == "BP_OnClicked" then sc = sc - 6 end
    return sc
end
UI.menu_clicked = function(cname, fname)
    if UI.replaying then return end
    -- o host, numa sala, no menu principal: todo clique no menu do jogo vai para os amigos
    local s = svc.status
    if not (service_alive() and s.mode == "host" and s.state == "online") then return end
    if not UI.at_main_menu then return end
    UI.click_burst = UI.click_burst or {}
    if #UI.click_burst == 0 then UI.click_burst_t = NOW end
    UI.click_burst[#UI.click_burst + 1] = { cname = cname, fname = fname }
end
UI.click_flush = function()
    local b = UI.click_burst
    if not b or #b == 0 or NOW - (UI.click_burst_t or 0) < 0.15 then return end
    UI.click_burst = {}
    local best, bs = nil, -100
    for _, c in ipairs(b) do
        local sc = UI.click_score(c.cname, c.fname)
        if sc > bs then best, bs = c, sc end
    end
    if best then
        UI.barrier_armed = NOW
        -- manda a SEQUENCIA de cliques desta visita ao menu (Jogar -> Novo jogo -> Sim): quem entrou
        -- atrasado ou perdeu um aviso repete todos, na ordem
        UI.click_chain = UI.click_chain or {}
        local ch = UI.click_chain
        ch[#ch + 1] = best.cname .. "/" .. best.fname
        while #ch > 6 do table.remove(ch, 1) end
        local map = "click/" .. table.concat(ch, "/")
        while #map > 1150 and #ch > 1 do
            table.remove(ch, 1)
            map = "click/" .. table.concat(ch, "/")
        end
        send_cmd("START", CHAPTER, map)
        log("Lobby: clique do host no menu do jogo: " .. best.cname .. ":" .. best.fname .. " (" .. #ch .. " na sequencia)")
    end
end
-- acha no menu do jogo o botao Novo jogo / Continuar (pelo nome da funcao do clique)
UI.find_menu_action = function(kind)
    local keys = kind == "new" and { "newgame", "new_game", "novojogo", "startgame" }
        or { "continue", "resume", "loadgame", "load_game" }
    local best = nil
    for _, w in pairs(find_all("UserWidget")) do
        local okc, cls = pcall(function() return w:GetClass() end)
        local cname = okc and valid(cls) and obj_name(cls) or nil
        local vis = true
        pcall(function() vis = w:IsVisible() ~= false end)
        if cname and vis and cname:find("^[%w_]+$") and path_of(full_name(cls)):sub(1, 8) ~= "/Script/" then
            pcall(function()
                cls:ForEachFunction(function(fn)
                    local fname = obj_name(fn)
                    local low = fname:lower()
                    if fname:find("^[%w_]+$") and (low:find("clicked", 1, true) or low:find("pressed", 1, true)) then
                        for _, k in ipairs(keys) do
                            if low:find(k, 1, true) then
                                local sc = UI.click_score(cname, fname)
                                if not best or sc > best.sc then best = { w = w, cname = cname, fname = fname, sc = sc } end
                            end
                        end
                    end
                end)
            end)
        end
    end
    if best then return best.w, best.cname, best.fname end
    return nil
end
-- ---------- 3.8.6: NOVO JOGO / CONTINUAR pelo menu do mod em TODOS os capitulos ----------
-- Cada capitulo tem um menu diferente (Cap. 1 e 2: Jogar -> Jogar; Cap. 5: Novo jogo direto...).
-- O mod olha os botoes que estao NA TELA, aperta o melhor para o que foi pedido, espera a
-- proxima tela e continua (confirmar, escolher o save...) ate o capitulo comecar.
UI.WALK_KEYS = {
    new = { "newgame", "new_game", "novojogo", "startgame", "start_game", "newsave", "new_save", "startnew", "beginnew", "newstory" },
    continue = { "continue", "resume", "loadgame", "load_game", "loadsave", "load_save", "continuar", "carregar" },
    nav = { "play", "start", "jogar", "begin", "story", "campaign", "iniciar", "comecar" },
    confirm = { "yes", "confirm", "accept", "sim", "proceed", "agree" },
    slot = { "slot", "saveslot", "save_slot", "savegame", "save_game", "file" },
    deny = { "quit", "exit", "option", "setting", "credit", "back", "return", "cancel", "delete", "erase", "language",
        "gamma", "audio", "video", "graphic", "control", "keybind", "discord", "twitter", "store", "shop", "dlc",
        "achiev", "collect", "gallery", "bonus", "extra", "leave", "close", "news", "social", "patreon", "wishlist",
        "steam", "youtube", "link", "url", "lore", "tape", "_no_", "nobutton", "decline", "deny",
        -- 3.8.6: o menu do Cap. 2 tem "Jogar (Join)" e "Jogar (Debug)": NUNCA (o Debug derrubava o jogo do amigo)
        "debug", "join", "_dev", "dev_", "test", "cheat", "multiplayer", "online", "coop", "server", "host",
        "lobby", "editor", "sandbox", "benchmark", "level_select", "levelselect", "mapselect" },
}
UI.has_popup = function(cname)
    local c = cname:lower()
    for _, k in ipairs({ "popup", "pop_up", "confirm", "dialog", "prompt", "warning", "modal", "areyousure" }) do
        if c:find(k, 1, true) then return true end
    end
    return false
end
-- a tela esta mesmo aparecendo? (ela e as telas em volta dela visiveis; alguma no viewport)
UI.on_screen = function(w)
    local uw = find_object("/Script/UMG.UserWidget")
    local cur, inview, depth = w, false, 0
    while cur and depth < 14 do
        local vis, inv = true, nil
        pcall(function() vis = cur:IsVisible() ~= false end)
        if not vis then return false end
        pcall(function() inv = cur:IsInViewport() end)
        if inv == true then inview = true end
        local okp, par = pcall(function() return cur:GetParent() end)
        local nxt = nil
        if okp and par ~= nil and valid(par) then
            nxt = par
        elseif uw then
            -- raiz da arvore desta tela: sobe para a tela (UserWidget) que contem a arvore
            local oko, tree = pcall(function() return cur:GetOuter() end)
            if oko and tree ~= nil and valid(tree) then
                local okq, outer = pcall(function() return tree:GetOuter() end)
                if okq and outer ~= nil and valid(outer) and outer ~= cur then
                    local isw = false
                    pcall(function() isw = outer:IsA(uw) == true end)
                    if isw then nxt = outer end
                end
            end
        end
        cur = nxt
        depth = depth + 1
    end
    return inview or depth > 1
end
UI.button_part = function(cname, fname)
    -- "BndEvt__MainMenu_UI_Two_PlayButton_K2Node_..." -> "playbutton"
    local part = fname:match("^BndEvt__(.-)_K2Node") or fname
    local base = cname:gsub("_C$", "")
    if part:sub(1, #base + 1) == base .. "_" then part = part:sub(#base + 2) end
    part = part:gsub("[Cc]licked", ""):gsub("[Pp]ressed", ""):gsub("^On", "")
    return "_" .. part:lower() .. "_"
end
UI.walk_score = function(kind, step, cname, fname)
    local b = UI.button_part(cname, fname)
    local K = UI.WALK_KEYS
    local function has(list)
        for _, k in ipairs(list) do if b:find(k, 1, true) then return true end end
        return false
    end
    if has(K.deny) then return nil end
    local other = kind == "new" and K.continue or K.new
    local sc
    if has(K[kind]) then sc = 100
    elseif step > 0 and has(K.confirm) then sc = 80
    elseif has(other) then sc = nil
    elseif has(K.nav) then sc = 40
    elseif step > 0 and has(K.slot) then sc = 30
    elseif step > 0 and UI.has_popup(cname) and b:find("^_button_?[01]_$") then sc = 20   -- janela "Tem certeza?" (Sim = 1o botao)
    end
    if not sc then return nil end
    local lowf = fname:lower()
    if lowf:find("clicked", 1, true) then sc = sc + 2 elseif lowf:find("pressed", 1, true) then sc = sc + 1 end
    if lowf:find("hover", 1, true) or lowf:find("focus", 1, true) or lowf:find("unhover", 1, true) then return nil end
    return sc + math.max(-3, math.min(3, UI.click_score(cname, fname) / 3))
end
UI.menu_candidates = function(kind, step, used)
    local out, seen_btn = {}, {}
    for _, w in pairs(find_all("UserWidget")) do
        if valid(w) then
            local okc, cls = pcall(function() return w:GetClass() end)
            local cname = okc and valid(cls) and obj_name(cls) or nil
            if cname and UI.on_screen(w) and cname:find("^[%w_]+$") and path_of(full_name(cls)):sub(1, 8) ~= "/Script/" then
                pcall(function()
                    cls:ForEachFunction(function(fn)
                        local fname = obj_name(fn)
                        local low = fname:lower()
                        if fname:find("^[%w_]+$") and (low:find("clicked", 1, true) or low:find("pressed", 1, true)) then
                            local sc = UI.walk_score(kind, step, cname, fname)
                            local key = cname .. "/" .. fname
                            if sc and used and used[key] then sc = nil end        -- o mesmo botao nunca duas vezes
                            -- tela onde ja apertamos: os OUTROS botoes dela nao (so "Sim"/confirmar)
                            if sc and used and used["screen:" .. cname] and sc < 80 then sc = nil end
                            if sc then
                                -- um botao so (o mesmo botao tem "apertou" e "clicou": fica o melhor)
                                local bk = cname .. UI.button_part(cname, fname)
                                local prev = seen_btn[bk]
                                if not prev or sc > prev.sc then
                                    local it = { w = w, cname = cname, fname = fname, sc = sc }
                                    if prev then prev.dead = true end
                                    seen_btn[bk] = it
                                    out[#out + 1] = it
                                end
                            end
                        end
                    end)
                end)
            end
        end
    end
    local list = {}
    for _, it in ipairs(out) do if not it.dead then list[#list + 1] = it end end
    table.sort(list, function(a, b) return a.sc > b.sc end)
    return list
end
UI.walk_update = function(st)
    local wk = UI.walk
    if not wk then return end
    if not UI.in_main_menu(st) then
        log("Lobby: o capitulo esta carregando (" .. wk.steps .. " clique(s) no menu do jogo).")
        UI.walk = nil
        return
    end
    if NOW > wk["until"] or wk.steps >= 7 then
        UI.walk = nil
        log("Lobby: parei de apertar o menu do jogo sozinho (" .. wk.steps .. " clique(s)).")
        if wk.steps == 0 then UI_toast("Não achei o botão: clique no menu do jogo (os amigos vão junto)") end
        return
    end
    if NOW - wk.at < wk.wait or NOW - (wk.scan_at or -100) < 0.3 then return end
    wk.scan_at = NOW
    local list = UI.menu_candidates(wk.kind, wk.steps, wk.used)
    local best = list[1]
    if not best then return end           -- esperando a proxima tela aparecer
    local key = best.cname .. "/" .. best.fname
    -- o MESMO botao de novo (a tela nao mudou): so depois de 4 s (o mapa pode estar carregando)
    if wk.used[key] and NOW - wk.at < 4 then return end
    wk.used[key] = (wk.used[key] or 0) + 1
    wk.used["screen:" .. best.cname] = true
    wk.steps = wk.steps + 1
    wk.at = NOW
    -- botao "final" (novo jogo, continuar, sim): espera mais antes do proximo (o mapa comeca a carregar)
    wk.wait = best.sc >= 80 and 2.5 or 1.0
    UI.click_chain = UI.click_chain or {}
    local ch = UI.click_chain
    ch[#ch + 1] = key
    while #ch > 6 do table.remove(ch, 1) end
    local map = "click/" .. table.concat(ch, "/")
    while #map > 1150 and #ch > 1 do
        table.remove(ch, 1)
        map = "click/" .. table.concat(ch, "/")
    end
    send_cmd("START", CHAPTER, map)
    log("Lobby: cliquei no menu do jogo (passo " .. wk.steps .. "): " .. best.cname .. ":" .. best.fname)
    UI.replaying = true
    local ok = pcall(function() best.w[best.fname](best.w) end)
    UI.replaying = false
    if not ok then log("Lobby: o clique falhou (" .. key .. ")") end
end
UI.menu_scan = function(st)
    UI.at_main_menu = UI.in_main_menu(st)
    if not UI.at_main_menu then
        UI.click_chain, UI.click_got = nil, nil          -- saiu do menu: a proxima visita comeca do zero
    end
    pcall(UI.click_flush)
    local rec = UI.at_main_menu
    if not UI.at_main_menu or NOW - (UI.menu_scan_at or -100) < 1 then return end
    UI.menu_scan_at = NOW
    for _, w in pairs(find_all("UserWidget")) do
        local okc, cls = pcall(function() return w:GetClass() end)
        local cname = okc and valid(cls) and obj_name(cls) or nil
        if cname and not UI.menu_checked[cname] and cname:find("^[%w_]+$") then
            UI.menu_checked[cname] = true
            local cpath = path_of(full_name(cls))
            if cpath:sub(1, 8) ~= "/Script/" then
                pcall(function()
                    cls:ForEachFunction(function(fn)
                        local fname = obj_name(fn)
                        local low = fname:lower()
                        if fname:find("^[%w_]+$") and (low:find("clicked", 1, true) or low:find("onpressed", 1, true)) then
                            local fpath = path_of(full_name(fn))
                            if not UI.menu_hooked[fpath] then
                                UI.menu_hooked[fpath] = true
                                UI.menu_hook_count = (UI.menu_hook_count or 0) + 1
                                local cn, fnm = cname, fname
                                pcall(RegisterHook, fpath, function() UI.menu_clicked(cn, fnm) end)
                            end
                        end
                    end)
                end)
            end
        end
    end
end
UI.click_replay = function()
    local q = UI.click_queue
    if not q or #q == 0 then return end
    -- espera a tela anterior abrir (a janela "Tem certeza?" aparece um instante depois do clique)
    if NOW - (UI.replay_at or -100) < 0.7 then return end
    local it = q[1]
    it.first = it.first or NOW
    -- prefere a tela que esta NA TELA agora (o jogo guarda copias escondidas de algumas janelas)
    local shown, child, other = nil, nil, nil
    for _, w in pairs(find_all(it.cname)) do
        if valid(w) then
            local vis, inv, par = true, nil, nil
            pcall(function() vis = w:IsVisible() ~= false end)
            pcall(function() inv = w:IsInViewport() end)
            pcall(function() par = w:GetParent() end)
            if vis and inv == true then shown = shown or w
            elseif vis and par and valid(par) then child = child or w     -- janela dentro de outra tela
            elseif vis then other = other or w end
        end
    end
    local wait = NOW - it.first
    local w = shown or (wait > 1 and child) or (wait > 3 and other) or nil
    local bp = UI.button_part(it.cname, it.fname)
    for _, k in ipairs({ "debug", "cheat", "quit", "exit", "_dev", "editor", "sandbox", "benchmark" }) do
        if bp:find(k, 1, true) then
            log("Lobby: clique do host ignorado (perigoso): " .. it.cname .. ":" .. it.fname)
            table.remove(q, 1)
            return
        end
    end
    if w then
        UI.replaying = true
        local ok = pcall(function() w[it.fname](w) end)
        UI.replaying = false
        table.remove(q, 1)
        UI.replay_at = NOW
        if ok then UI_toast("Seguindo o host...") end
        log("Lobby: cliquei " .. it.cname .. ":" .. it.fname .. (ok and "" or " (falhou)"))
        return
    end
    if NOW > it["until"] then
        log("Lobby: nao achei a tela " .. it.cname .. " para repetir o clique do host.")
        table.remove(q, 1)
    end
end

-- lista de quem esta na sala: segure TAB (como no Minecraft)
UI.tab_build = function()
    local outer = FindFirstOf("GameInstance")
    if not valid(outer) then error("GameInstance nao encontrado") end
    local widget = new_widget("UserWidget", outer)
    local tree = new_widget("WidgetTree", widget)
    widget.WidgetTree = tree
    local canvas = new_widget("CanvasPanel", tree)
    tree.RootWidget = canvas
    local panel = new_widget("Border", tree)
    pcall(function() panel:SetBrushColor({ R = 0.03, G = 0.03, B = 0.04, A = 0.80 }) end)
    pcall(function() panel:SetPadding(pad(28, 14, 28, 16)) end)
    local text = make_text(tree, "", 17, COLOR.text)
    panel:SetContent(text)
    local slot = canvas:AddChildToCanvas(panel)
    pcall(function() slot:SetAnchors({ Minimum = { X = 0.5, Y = 0 }, Maximum = { X = 0.5, Y = 0 } }) end)
    pcall(function() slot:SetAlignment({ X = 0.5, Y = 0 }) end)
    pcall(function() slot:SetPosition({ X = 0, Y = 70 }) end)
    pcall(function() slot:SetAutoSize(true) end)
    pcall(function() widget:SetVisibility(3) end)   -- nao pega o mouse
    return { widget = widget, text = text, level = current_level }
end
UI.tab_lines = function(st)
    local s = svc.status
    local lines = {}
    local online = service_alive() and s.state == "online"
    local function where(chap, level)
        if level == nil or level == "-" then return "no menu principal" end
        local cap = UI.chapter_names[chap] or chap or "?"
        return cap .. "  ·  " .. tostring(level)
    end
    if not online then
        lines[1] = "Você não está numa sala  (" .. cfg.MenuKey .. " abre o menu)"
        return lines
    end
    lines[#lines + 1] = "SALA  " .. (s.room or "") .. "     ·     " .. (#remote.players + 1) .. " jogador(es)"
    lines[#lines + 1] = ""
    local my_level = (st and not st.menu_only) and st.level or "-"
    lines[#lines + 1] = "● " .. (s.name ~= "" and s.name or prefs.name) .. "  (você" .. (s.mode == "host" and ", host" or "") .. ")     "
        .. where(CHAPTER, my_level)
    for _, p in ipairs(remote.players) do
        local extra = ""
        if st and not st.menu_only and p.chapter == CHAPTER and p.level == st.level and p.x then
            extra = "  ·  " .. math.floor(dist3(p.x, p.y, p.z, st.x, st.y, st.z) / 100 + 0.5) .. " m"
        end
        local ex = coop.remote_extra and coop.remote_extra[p.id]
        local dead = ex and ex.dead and "  ·  morto" or ""
        lines[#lines + 1] = "● " .. p.name .. "     " .. where(p.chapter, p.level) .. extra .. dead
    end
    return lines
end
UI.tab_update = function(st)
    local down = false
    local pc = st and st.pc
    if valid(pc) and not UI.open then
        pcall(function() down = pc:IsInputKeyDown({ KeyName = FName(cfg.ListKey ~= "" and cfg.ListKey or "Tab") }) == true end)
    end
    if not down then
        if UI.tab then
            remove_widget(UI.tab.widget)        -- soltou o TAB: some
            UI.tab = nil
        end
        return
    end
    if not UI.tab or not valid(UI.tab.widget) or UI.tab.level ~= current_level then
        if UI.tab then remove_widget(UI.tab.widget) end
        local ok, t = xpcall(UI.tab_build, debug.traceback)
        if not ok then UI.tab = nil return end
        if not pcall(add_to_viewport, t.widget, 900) then UI.tab = nil return end
        UI.tab = t
    end
    if not UI.tab.shown then
        pcall(function() UI.tab.widget:SetVisibility(3) end)
        UI.tab.shown = true
        UI.tab.at = -100
    end
    if NOW - (UI.tab.at or -100) > 0.25 then
        UI.tab.at = NOW
        local txt = table.concat(UI.tab_lines(st), "\n")
        if txt ~= UI.tab.txt then
            UI.tab.txt = txt
            pcall(function() UI.tab.text:SetText(FText(UI.tr(txt))) end)
        end
    end
end

-- Buscas no jogo inteiro (FindAllOf) sao pesadas: no maximo UMA por frame,
-- cada uma no seu ritmo, para nao dar engasgos.
local function heavy_due(name, period)
    if coop.heavy_used then return false end
    if NOW - (heavy_last[name] or -100) < period then return false end
    heavy_last[name] = NOW
    coop.heavy_used = true
    return true
end

local function coop_scan()
    if cfg.PuzzleSync then
        for i, t in ipairs(cfg.PuzzleTypes) do
            if type(t) == "table" and t.Class and heavy_due("puzzle" .. i, 3) then
                -- tira os desta classe e poe os encontrados agora
                for k, e in pairs(coop.puzzles) do
                    if e.t == t then coop.puzzles[k] = nil end
                end
                for _, a in pairs(find_all(t.Class)) do
                    if valid(a) then
                        local k = actor_key(a)
                        if not coop.puzzles[k] then
                            coop.puzzles[k] = { actor = a, t = t }
                            hook_puzzle(a, t)
                        end
                    end
                end
            end
        end
    end
    if cfg.ReceiverSync and heavy_due("receivers", 3) then
        local found = {}
        for _, comp in pairs(find_all("NotifyReceiverComponent")) do
            if valid(comp) then
                local okb, act = pcall(function() return comp.bActivated end)
                if okb and type(act) == "boolean" then
                    local oko, owner = pcall(function() return comp:GetOwner() end)
                    if oko and valid(owner) then
                        local okc, cls = pcall(function() return owner:GetClass() end)
                        local low = ((okc and obj_name(cls) or "") .. " " .. obj_name(owner)):lower()
                        if not lower_has_any(low, cfg.ReceiverDeny) and lower_has_any(low, cfg.ReceiverAllow) then
                            local k = crc32_hex(sanitize(obj_name(owner) .. "/" .. obj_name(comp), 160))
                            found[k] = { comp = comp, owner = owner }
                        end
                    end
                end
            end
        end
        coop.receivers = found
    end
    if cfg.ItemSync and heavy_due("items", 3) then
        local old = coop.items
        local found = {}
        for _, cls in ipairs(cfg.ItemClasses) do
            for _, a in pairs(find_all(cls)) do
                if valid(a) and not coop.item_funcs_logged then
                    coop.item_funcs_logged = true
                    pcall(function()
                        local names, c, depth = {}, a:GetClass(), 0
                        while valid(c) and depth < 4 do
                            c:ForEachFunction(function(fn) names[#names + 1] = obj_name(fn) end)
                            c = c:GetSuperStruct()
                            depth = depth + 1
                        end
                        log("Itens: funcoes de " .. obj_name(a:GetClass()) .. ": " .. table.concat(names, ", "):sub(1, 1500))
                    end)
                    pcall(function()
                        local pawn = FindFirstOf("PlayerController").Pawn
                        local acc = find_object("/Script/Engine.ActorComponent")
                        pawn:K2_GetComponentsByClass(acc):ForEach(function(_, e)
                            local comp = e:get()
                            local cn = obj_name(comp:GetClass())
                            if cn:lower():find("invent", 1, true) or cn:lower():find("item", 1, true) then
                                local fns = {}
                                comp:GetClass():ForEachFunction(function(fn) fns[#fns + 1] = obj_name(fn) end)
                                log("Itens: inventario do jogador " .. cn .. ": " .. table.concat(fns, ", "):sub(1, 1500))
                            end
                        end)
                    end)
                end
                if valid(a) then
                    local k = actor_key(a)
                    found[k] = old[k] or { actor = a, near_at = -100 }
                    found[k].actor = a
                end
            end
        end
        -- itens que sumiram entre uma varredura e outra continuam sendo vigiados ate a proxima checagem
        for k, e in pairs(old) do
            if not found[k] and not coop.picked[k] then found[k] = e end
        end
        coop.items = found
    end
    if cfg.CrateSync and heavy_due("crates", 3) then
        local old = coop.crates
        local found = {}
        for _, cls in ipairs(cfg.CrateClasses) do
            for _, a in pairs(find_all(cls)) do
                if valid(a) then
                    local k = actor_key(a)
                    local c = old[k]
                    if not c or c.actor ~= a then
                        local okt, x, y, z = pcall(actor_pos, a)
                        local okr, r = pcall(function() return a:K2_GetActorRotation() end)
                        c = { actor = a, x = okt and x or 0, y = okt and y or 0, z = okt and z or 0,
                              p = okr and r and r.Pitch or 0, yw = okr and r and r.Yaw or 0, r = okr and r and r.Roll or 0,
                              mine = old[k] and old[k].mine, moved_at = old[k] and old[k].moved_at or -100, applied_at = -100, fresh = true }
                    end
                    found[k] = c
                end
            end
        end
        -- caixas achadas sozinhas (qualquer objeto solto com fisica: caixas, barris, cadeiras...)
        for k, a in pairs(coop.crate_auto or {}) do
            if not found[k] and valid(a) then
                local c = old[k]
                if not c or c.actor ~= a then
                    local x, y, z = actor_pos(a)
                    local okr, r = pcall(function() return a:K2_GetActorRotation() end)
                    c = { actor = a, x = x or 0, y = y or 0, z = z or 0,
                          p = okr and r and r.Pitch or 0, yw = okr and r and r.Yaw or 0, r = okr and r and r.Roll or 0,
                          mine = old[k] and old[k].mine, moved_at = old[k] and old[k].moved_at or -100, applied_at = -100, fresh = true }
                end
                found[k] = c
            end
        end
        coop.crates = found
    end
end

-- ---------- puzzles ----------
local function puzzle_is_done(a, t)
    local spec = t.Done
    if type(spec) ~= "string" or spec == "" then return nil end
    local prop, op, num = spec:match("^([%w_]+)%s*([=><]=)%s*(%-?[%d%.]+)$")
    if prop then
        local ok, v = pcall(function() return a[prop] end)
        v = ok and tonumber(v) or nil
        if v == nil then return nil end
        num = tonumber(num)
        if op == "==" then return v == num elseif op == ">=" then return v >= num end
        return v <= num
    end
    local ok, v = pcall(function() return a[spec] end)
    if ok and type(v) == "boolean" then return v end
    return nil
end

local function puzzles_poll()
    if NOW - coop.puzzles_checked < 0.5 then return end
    coop.puzzles_checked = NOW
    for k, e in pairs(coop.puzzles) do
        if not coop.done[k] and valid(e.actor) and puzzle_is_done(e.actor, e.t) == true then
            coop.done[k] = true
        end
    end
end

-- ---------- reacoes do mundo (NotifyReceiver) ----------
local function receivers_poll()
    if NOW - coop.recv_checked < 1 then return end
    coop.recv_checked = NOW
    local act = {}
    for k, e in pairs(coop.receivers) do
        if valid(e.comp) then
            local ok, v = pcall(function() return e.comp.bActivated end)
            if ok and v == true then act[k] = true end
        end
    end
    coop.recv_active = act
end

local function activate_receiver(e)
    local names, seen = {}, {}
    pcall(function()
        e.comp.NotifyEvents:ForEach(function(_, elem)
            local ev = elem:get()
            if valid(ev) then
                local okn, n = pcall(function() return ev.ActivationFunctionName:ToString() end)
                if okn and n and n ~= "" and n ~= "None" and not seen[n] then
                    seen[n] = true
                    names[#names + 1] = n
                end
            end
        end)
    end)
    local any = false
    for _, n in ipairs(names) do
        if call_default(e.owner, n) then any = true end
    end
    return any, names
end

-- ---------- progresso do jogo (tags globais) ----------
local function tags_api()
    if coop.tags_api and valid(coop.tags_api.sub) then return coop.tags_api end
    if NOW - coop.tags_api_at < 5 then return nil end
    coop.tags_api_at = NOW
    local ok, sub = pcall(FindFirstOf, "GameTagsSubsystem")
    if not ok or not valid(sub) then
        -- 4.3.6: no Cap. 3 as tags ficam no PlaytimeGameState (GrantGameTag/RevokeGameTag, propriedade GameTags)
        -- 4.3.7: no Cap. 4 no PPGameState (mesmas funcoes e a mesma propriedade, lido do executavel do Cap. 4)
        for _, gcn in ipairs({ "PlaytimeGameState", "PPGameState" }) do
            ok, sub = pcall(FindFirstOf, gcn)
            if ok and valid(sub) then
                coop.tags_api = { sub = sub, add = "GrantGameTag", remove = "RevokeGameTag", gs = true }
                coop_log("tags_api", "Progresso do jogo: tags do " .. gcn)
                return coop.tags_api
            end
        end
        return nil
    end
    local api = { sub = sub }
    local okc, cls = pcall(function() return sub:GetClass() end)
    local depth = 0
    while okc and valid(cls) and depth < 4 do
        pcall(function()
            cls:ForEachFunction(function(fn)
                local n = obj_name(fn)
                local low = n:lower()
                if low:find("tag", 1, true) and not n:find("__DelegateSignature$") and not low:find("cheat", 1, true) then
                    if (low:find("add", 1, true) or low:find("grant", 1, true)) and not low:find("tags", 1, true)
                        and (not api.add or #n < #api.add) then api.add = n end
                    if (low:find("remove", 1, true) or low:find("revoke", 1, true)) and not low:find("tags", 1, true)
                        and (not api.remove or #n < #api.remove) then api.remove = n end
                end
            end)
        end)
        local oks, sup = pcall(function() return cls:GetSuperStruct() end)
        cls = oks and sup or nil
        depth = depth + 1
    end
    -- nomes do Cap. 5 (achados no executavel do jogo), caso a lista de funcoes venha vazia
    api.add = api.add or "GrantGameTag"
    api.remove = api.remove or "RevokeGameTag"
    coop_log("tags_api", "Progresso do jogo: tags globais encontradas (adicionar=" .. tostring(api.add) ..
        ", remover=" .. tostring(api.remove) .. ")")
    coop.tags_api = api
    return api
end

local function tag_ignored(tag)
    return lower_has_any(tag:lower(), cfg.TagIgnore)
end

local function read_tags(api)
    local set, order = {}, {}
    local function add(t)
        local okn, n = pcall(function() return t.TagName:ToString() end)
        if okn and n then
            n = sanitize_tag(n)
            if n ~= "" and not set[n] and not tag_ignored(n) then
                set[n] = true
                order[#order + 1] = n
            end
        end
    end
    local ok = pcall(function()
        api.sub.GameTagsArray:ForEach(function(_, e) add(e:get()) end)
    end)
    if not ok or #order == 0 then
        pcall(function() api.sub.GameTags.GameplayTags:ForEach(function(_, e) add(e:get()) end) end)
    end
    return set, order
end

local function change_tag(api, fname, tag)
    if not fname then return false end
    return call_default(api.sub, fname, { TagName = FName(tag) })
end

-- ---------- itens ----------
local function item_gone(a)
    if not valid(a) then return true end
    local ok, hidden = pcall(function() return a.bHidden end)
    return ok and hidden == true
end

local function items_poll(st)
    if NOW - coop.items_checked < 0.25 then return end
    coop.items_checked = NOW
    for k, e in pairs(coop.items) do
        if not coop.picked[k] then
            if item_gone(e.actor) then
                -- sumiu perto de mim = eu peguei; longe = o jogo so descarregou aquela parte do mapa
                if NOW - e.near_at < 1.0 and not coop.tried[k] then
                    coop.picked[k] = true
                    coop_log("item_pick", "Item pego por voce: os outros jogadores nao vao mais ve-lo.")
                end
                coop.items[k] = nil
            else
                local x, y, z = actor_pos(e.actor)
                if x and dist3(x, y, z, st.x, st.y, st.z) < 700 then e.near_at = NOW end
            end
        end
    end
end

-- ---------- caixas ----------
-- A parte que se mexe de verdade: em muitos objetos (Cap. 4/5) o ator fica parado e so a
-- malha dentro dele anda quando voce puxa com a mao. Usa a malha; sem malha, o ator.
coop.crate_body = function(c)
    if c.body_checked then return c.body end
    c.body_checked = true
    local smc = find_object("/Script/Engine.StaticMeshComponent")
    local okm, m = false, nil
    if smc then okm, m = pcall(function() return c.actor:GetComponentByClass(smc) end) end
    if okm and valid(m) then c.body = m end
    return c.body
end
local function crate_xform(c)
    local b = coop.crate_body(c)
    if valid(b) then
        local okl, l = pcall(function() return b:K2_GetComponentLocation() end)
        local okr, r = pcall(function() return b:K2_GetComponentRotation() end)
        if okl and l and okr and r then return l.X, l.Y, l.Z, r end
    end
    local x, y, z = actor_pos(c.actor)
    local okr, r = pcall(function() return c.actor:K2_GetActorRotation() end)
    return x, y, z, okr and r or nil
end
local function crate_set(c, x, y, z, p, yw, r)
    local b = coop.crate_body(c)
    if valid(b) then
        local ok = pcall(function()
            b:K2_SetWorldLocationAndRotation({ X = x, Y = y, Z = z }, { Pitch = p, Yaw = yw, Roll = r }, false, {}, true)
        end)
        if ok then
            pcall(function() b:SetPhysicsLinearVelocity({ X = 0, Y = 0, Z = 0 }, false, FName("None")) end)
            return true
        end
    end
    return pcall(function()
        c.actor:K2_SetActorLocationAndRotation({ X = x, Y = y, Z = z }, { Pitch = p, Yaw = yw, Roll = r }, false, {}, true)
    end)
end

-- 3.9.3: entra na sincronizacao NA HORA (antes so na varredura do mapa, a cada 45 s)
coop.crate_now = function(k, a)
    coop.crate_auto = coop.crate_auto or {}
    coop.crate_auto[k] = a
    if coop.crate_cand then coop.crate_cand[k] = nil end
    local c = coop.crates[k]
    if c and c.actor == a then return c end
    local x, y, z = actor_pos(a)
    local okr, r = pcall(function() return a:K2_GetActorRotation() end)
    c = { actor = a, x = x or 0, y = y or 0, z = z or 0, p = okr and r and r.Pitch or 0, yw = okr and r and r.Yaw or 0,
          r = okr and r and r.Roll or 0, moved_at = -100, applied_at = -100, fresh = true }
    coop.crates[k] = c
    return c
end
local function crates_poll(st)
    if NOW - coop.crates_checked < 0.1 then return end
    coop.crates_checked = NOW
    -- candidatos perto de voce que comecaram a se mexer (voce puxou com a mao / empurrou)
    if coop.crate_cand and st and NOW - (coop.cand_at or -100) > 1 then
        coop.cand_at = NOW
        local n = 0
        for k, a in pairs(coop.crate_cand) do
            if n >= 60 then break end
            if not valid(a) then
                coop.crate_cand[k] = nil
            else
                local x, y, z = actor_pos(a)
                if x and dist3(x, y, z, st.x, st.y, st.z) < 2500 then
                    n = n + 1
                    local okr, root = pcall(function() return a:K2_GetRootComponent() end)
                    local oks, sim = false, false
                    if okr and valid(root) then oks, sim = pcall(function() return root:IsSimulatingPhysics(FName("None")) end) end
                    if oks and sim == true then coop.crate_now(k, a) end
                end
            end
        end
    end
    for _, c in pairs(coop.crates) do
        if valid(c.actor) then
            local x, y, z, r = crate_xform(c)
            local okr = r ~= nil
            if x and okr and r and c.fresh then
                c.fresh = false                    -- primeira leitura: so guarda onde esta
                c.x, c.y, c.z, c.p, c.yw, c.r = x, y, z, r.Pitch or 0, r.Yaw or 0, r.Roll or 0
            elseif x and okr and r then
                local moved = dist3(x, y, z, c.x, c.y, c.z) > 3 or
                    math.abs(norm_deg((r.Pitch or 0) - c.p)) + math.abs(norm_deg((r.Yaw or 0) - c.yw)) +
                    math.abs(norm_deg((r.Roll or 0) - c.r)) > 3
                -- so conta como "eu mexi" se foi perto de voce (longe e so a fisica assentando)
                local near = not st or dist3(x, y, z, st.x, st.y, st.z) < 1500
                if moved and NOW - c.applied_at > 0.4 and near then
                    c.mine = true
                    c.moved_at = NOW
                end
                c.x, c.y, c.z, c.p, c.yw, c.r = x, y, z, r.Pitch or 0, r.Yaw or 0, r.Roll or 0
            end
        end
    end
end

local function crates_moving()
    for _, c in pairs(coop.crates) do
        if c.mine and NOW - c.moved_at < 1.0 then return true end
    end
    return false
end

-- trecho "k:" do pacote de portas: caixas que EU mexi (posicao final fica valendo)
coop_crate_payload = function(budget)
    -- portas/pecas e estados primeiro (com espaco garantido); caixas usam o resto
    local q = coop.state_payload and coop.state_payload(math.min(260, budget - 40)) or ""
    local mv = coop.mover_payload and coop.mover_payload(math.min(520, budget - #q - 40)) or ""
    budget = budget - #q - #mv - 10
    if not cfg.CrateSync then return "", mv, q end
    local list = {}
    for k, c in pairs(coop.crates) do
        if c.mine then list[#list + 1] = { k = k, c = c } end
    end
    table.sort(list, function(a, b) return a.c.moved_at > b.c.moved_at end)
    local parts, used = {}, 0
    for _, it in ipairs(list) do
        local c = it.c
        local s = string.format("%s=%d,%d,%d,%d,%d,%d", it.k, I(c.x), I(c.y), I(c.z), I(c.p), I(c.yw), I(c.r))
        if used + #s + 1 > budget then break end
        parts[#parts + 1] = s
        used = used + #s + 1
    end
    return table.concat(parts, ","), mv, q
end

coop_fast_world = function()
    if cfg.CrateSync and crates_moving() then return true end
    -- 3.9.0: porta/plataforma/peca que voce esta puxando: manda a cada 0,1 s enquanto mexe
    for _, m in ipairs(coop.mover_near or {}) do
        if m.mine_any and m.comps then
            for _, e in ipairs(m.comps) do
                if e.mine and not e.noisy and NOW - e.moved_at < 1.0 then return true end
            end
        end
    end
    return false
end

-- 3.8.6: o amigo esta LONGE e alguem esta numa perseguicao: portas/grades/plataformas/caixas dele nao
-- mexem aqui agora (a porta que fecha atras dele na perseguicao dele prendia voce na sua). O pacote e o
-- estado final, entao tudo chega sozinho quando a perseguicao acaba.
coop_life.far_in_chase = function(from)
    if not coop_life.chase_any() then return false end
    local me = coop.my_pos
    if not me then return false end
    for _, p in ipairs(remote.players) do
        if p.id == from and p.x then
            return dist3(p.x, p.y, p.z, me[1], me[2], me[3]) >= (cfg.CutsceneRange or 3500)
        end
    end
    return true
end
coop_apply_crates = function(from, list, movers, states)
    if coop_life.far_in_chase(from) then
        if not coop_life.world_held then
            coop_life.world_held = true
            log("Portas/pecas do outro PC seguradas durante a perseguicao (ele esta longe).")
        end
        return
    end
    coop_life.world_held = nil
    if states and states ~= "" and coop.state_apply then coop.state_apply(from, states) end
    if movers and movers ~= "" and coop.mover_apply then coop.mover_apply(from, movers) end
    if not cfg.CrateSync or not list or list == "" then return end
    for k, x, y, z, p, yw, r in list:gmatch("([0-9a-f]+)=(%-?%d+),(%-?%d+),(%-?%d+),(%-?%d+),(%-?%d+),(%-?%d+)") do
        local c = coop.crates[k]
        if not c then
            local a = coop.crate_cand and coop.crate_cand[k]
            if a and valid(a) then c = coop.crate_now(k, a) else coop.want_rescan = NOW end
        end
        if c and valid(c.actor) then
            x, y, z, p, yw, r = tonumber(x), tonumber(y), tonumber(z), tonumber(p), tonumber(yw), tonumber(r)
            local keep_mine = c.mine and NOW - c.moved_at < 1.5 and (remote.my_id ~= 0 and remote.my_id < from)
            local mp = coop.my_pos
            if mp and c.x and dist3(mp[1], mp[2], mp[3], c.x, c.y, c.z) < 170 then keep_mine = true end
            if not keep_mine then
                c.mine = false
                if dist3(x, y, z, c.x, c.y, c.z) > 2 or math.abs(norm_deg(yw - c.yw)) > 2 or
                    math.abs(norm_deg(p - c.p)) > 2 or math.abs(norm_deg(r - c.r)) > 2 then
                    local ok = crate_set(c, x, y, z, p, yw, r)
                    if ok then
                        c.applied_at = NOW
                        c.x, c.y, c.z, c.p, c.yw, c.r = x, y, z, p, yw, r
                        coop_log("crate", "Caixas sincronizadas: movendo a caixa que o outro jogador mexeu.")
                    end
                end
            end
        end
    end
end




-- ---------- estado dos objetos (Cap. 3: "ObjectState" de receptores, portas, grades...) ----------
local STATE_NO = { "cutscene", "tooltip", "subtitle", "streaming", "transition", "checkpoint", "save", "player",
    "character", "sound", "audio", "music", "jumpscare", "sequence", "death", "volume", "phone", "tv_" }
coop.states, coop.state_list, coop.state_rr, coop.state_cls = {}, {}, 0, {}

coop.state_check = function(a, cname)
    local ok_c = coop.state_cls[cname]
    if ok_c == nil then
        ok_c = false
        if not lower_has_any(cname:lower(), STATE_NO) then
            local ok, v = pcall(function() return a.ObjectState end)
            ok_c = ok and type(v) == "number"
        end
        coop.state_cls[cname] = ok_c
    end
    if not ok_c then return end
    local k = actor_key(a)
    if coop.states[k] then return end
    local e = { actor = a, k = k, fresh = true, changed_at = -100, applied_at = -100 }
    coop.states[k] = e
    coop.state_list[#coop.state_list + 1] = e
    if #coop.state_list == 1 or #coop.state_list % 50 == 0 then
        log("Objetos com estado sincronizados neste mapa: " .. #coop.state_list .. " (ex.: " .. obj_name(a) .. ")")
    end
end

coop.state_poll = function(st)
    if not cfg.StateSync or #coop.state_list == 0 then return end
    if NOW - (coop.state_at or -100) < 0.2 then return end
    coop.state_at = NOW
    local n = #coop.state_list
    for _ = 1, math.min(50, n) do
        coop.state_rr = coop.state_rr % n + 1
        local e = coop.state_list[coop.state_rr]
        if e and not e.dead and valid(e.actor) then
            local ok, v = pcall(function() return e.actor.ObjectState end)
            v = ok and tonumber(v) or nil
            if v then
                if e.fresh then
                    e.fresh, e.v = false, v
                elseif v ~= e.v then
                    e.v = v
                    local ax, ay, az = actor_pos(e.actor)
                    local near = ax and dist3(ax, ay, az, st.x, st.y, st.z) < 3500
                    if NOW - e.applied_at > 1.0 and near then
                        e.mine, e.changed_at = true, NOW
                    end
                end
            end
        elseif e and not valid(e.actor) then
            e.dead = true
        end
    end
end

coop.state_payload = function(budget)
    if not cfg.StateSync or budget < 20 then return "" end
    local list = {}
    for _, e in ipairs(coop.state_list) do
        if e.mine and not e.dead then list[#list + 1] = e end
    end
    table.sort(list, function(a, b) return a.changed_at > b.changed_at end)
    local parts, used = {}, 0
    for _, e in ipairs(list) do
        local str = string.format("%s=%d,%d", e.k, e.v, math.min(999, math.floor(NOW - e.changed_at)))
        if used + #str + 1 > budget then break end
        parts[#parts + 1] = str
        used = used + #str + 1
    end
    return table.concat(parts, ",")
end

coop.state_apply = function(from, list)
    if not cfg.StateSync or not list or list == "" then return end
    local budget = 6
    for k, v, age in list:gmatch("([0-9a-f]+)=(%-?%d+),(%d+)") do
        local e = coop.states[k]
        v, age = tonumber(v), tonumber(age)
        if e and not e.dead and not e.fresh and valid(e.actor) and v ~= e.v and budget > 0 then
            local keep_mine = e.mine and (NOW - e.changed_at < age or
                (NOW - e.changed_at < age + 1 and remote.my_id ~= 0 and remote.my_id < from))
            if not keep_mine and NOW - e.applied_at > 2 then
                budget = budget - 1
                local ok = call_default(e.actor, "SetObjectState", v)
                if not ok then ok = OBJ.set(e.actor, "ObjectState", v) end
                e.applied_at = NOW
                if ok then
                    e.v, e.mine = v, false
                    coop_log("state", "Estado dos objetos sincronizado: " .. obj_name(e.actor) .. " -> " .. v)
                end
            end
        elseif e and v == e.v then
            e.mine = false
        end
    end
end


-- Item dos Cap. 3/4/5 (BP_Item etc.): chama o evento de interagir do proprio item com o SEU
-- personagem, mas so se o evento pedir exatamente 1 parametro de objeto (seguro).
coop.give_item_event = function(actor, st)
    if not valid(actor) then return false end
    local okc, cls = pcall(function() return actor:GetClass() end)
    if not okc or not valid(cls) then return false end
    local cpath = path_of(full_name(cls))
    for _, fname in ipairs({ "OnInteractEvent", "OnPickupEvent", "OnPickedUp", "OnCollectEvent" }) do
        local fn = find_object(cpath .. ":" .. fname)
        if fn then
            local params, kinds = 0, {}
            pcall(function()
                fn:ForEachProperty(function(prop)
                    local okf, isparm = pcall(function() return prop:HasAnyPropertyFlags(0x80) end)
                    local okr, isret = pcall(function() return prop:HasAnyPropertyFlags(0x400) end)
                    if (not okf or isparm) and not (okr and isret) then
                        params = params + 1
                        local okk, k = pcall(function() return prop:GetClass():GetFName():ToString() end)
                        kinds[#kinds + 1] = (okk and k or "?") .. ":" .. (pcall(function() return prop:GetFName():ToString() end) and prop:GetFName():ToString() or "?")
                    end
                end)
            end)
            if not coop.item_sig_logged then
                coop.item_sig_logged = true
                log("Itens: " .. fname .. "(" .. table.concat(kinds, ", ") .. ")")
            end
            local only_obj = params == 1 and kinds[1] and kinds[1]:find("ObjectProperty", 1, true)
            if params == 0 or only_obj then
                local who = st.pawn
                if only_obj and kinds[1]:lower():find("controller", 1, true) then who = st.pc end
                local ok = pcall(function()
                    if params == 0 then actor[fname](actor) else actor[fname](actor, who) end
                end)
                if ok then
                    coop_log("give5", "Inventario: item do amigo foi para o seu inventario tambem (" .. fname .. ").")
                    return true
                end
            end
        end
    end
    return false
end

-- ---------- inventario do Cap. 5 (PoppyInventoryManagerComponent) ----------
-- Cada PC manda a lista de "definicoes" de item que tem; o que o amigo tem e voce nao, entra no
-- seu inventario pelo proprio jogo (AddItemByDefinition). So adiciona (nunca tira o seu).
local INV_SKIP = { "hand", "grabpack", "flare", "omni", "upgrade", "gun", "launcher" }
coop.inv_given = {}
-- 3.8.6: todos os capitulos. Cap. 5: PoppyInventoryManagerComponent; Cap. 2 e outros: o componente de
-- inventario do personagem (listas de tipos de item), adicionando pelo proprio jogo
coop.INV_CLASSES = { "PoppyInventoryManagerComponent", "PlayerInventoryComponent_C", "BP_PlayerInventoryComponent_C",
    "InventoryComponent", "BP_InventoryComponent_C", "PPInventoryComponent", "InventoryManagerComponent" }
coop.inv_comp = function(st)
    if valid(coop.inv_c) and NOW - (coop.inv_c_at or -100) < 10 then return coop.inv_c end
    if coop.inv_none_at and NOW - coop.inv_none_at < 20 then return nil end
    coop.inv_c_at, coop.inv_c = NOW, nil
    for _, cn in ipairs(coop.INV_CLASSES) do
        for _, c in pairs(find_all(cn)) do
            local oko, own = pcall(function() return c:GetOwner() end)
            if oko and valid(own) and (full_name(own) == coop.pawn_full or (valid(st.pc) and full_name(own) == full_name(st.pc))) then
                coop.inv_c = c
            end
        end
        if coop.inv_c then break end
    end
    coop.inv_none_at = (not coop.inv_c) and NOW or nil
    return coop.inv_c
end
-- listas (TArray) do componente cujos itens sao tipos (classes) de item
coop.inv_arrays = function(c)
    if coop.inv_arr_for == c and coop.inv_arr then return coop.inv_arr end
    local names = {}
    local okc, cls = pcall(function() return c:GetClass() end)
    local depth = 0
    while okc and valid(cls) and depth < 4 do
        pcall(function()
            cls:ForEachProperty(function(pr)
                local tn = "?"
                pcall(function() tn = pr:GetClass():GetFName():ToString() end)
                if tn == "ArrayProperty" then names[#names + 1] = obj_name(pr) end
            end)
        end)
        local oks, sup = pcall(function() return cls:GetSuperStruct() end)
        cls = oks and sup or nil
        depth = depth + 1
    end
    coop.inv_arr_for, coop.inv_arr = c, names
    return names
end
coop.inv_list = function(st)
    local c = coop.inv_comp(st)
    if not c then return nil end
    local out, seen = {}, {}
    local function add(o)
        if not valid(o) then return end
        local fn = full_name(o)
        -- tipo de item (classe) ou definicao de item (asset): nunca objetos do mundo
        if fn:find("^BlueprintGeneratedClass ") or fn:find("^Class ") or fn:find("Definition", 1, true)
            or fn:find("^PrimaryDataAsset ") or fn:find("DataAsset ", 1, true) then
            local pth = path_of(fn)
            if pth ~= "" and not seen[pth] and pth:sub(1, 1) == "/" and not pth:find("PersistentLevel", 1, true) then
                seen[pth] = true
                out[#out + 1] = pth
            end
        end
    end
    local ok, arr = pcall(function() return c:GetAllItemDefinitions() end)
    if ok and arr then
        pcall(function() arr:ForEach(function(_, el) local okg, o = pcall(function() return el:get() end) if okg then add(o) end end) end)
    else
        for _, pn in ipairs(coop.inv_arrays(c)) do
            pcall(function()
                c[pn]:ForEach(function(_, el)
                    local okg, o = pcall(function() return el:get() end)
                    if okg and type(o) == "userdata" then add(o) end
                end)
            end)
        end
    end
    table.sort(out)
    return out
end
coop.inv_add = function(c, cls)
    for _, fname in ipairs({ "AddItemByDefinition", "Collect3DInventoryItem", "AddItemToInventory", "AddItem", "AddToInventory" }) do
        if pcall(function() c[fname](c, cls) end) then return fname end
    end
    -- Cap. 2: funcao do proprio personagem
    local pcok, pc = pcall(FindFirstOf, "PlayerController")
    local pawn = nil
    if pcok and valid(pc) then pcall(function() pawn = pc.Pawn end) end
    if valid(pawn) and pcall(function() pawn["Add Stored Item In Inventory"](pawn, cls) end) then return "Add Stored Item In Inventory" end
    return nil
end
coop.inv_payload = function(st)
    if NOW - (coop.inv_read_at or -100) > 1 then
        coop.inv_read_at = NOW
        coop.inv_mine = coop.inv_list(st) or coop.inv_mine
    end
    local parts, used = {}, 0
    for _, p in ipairs(coop.inv_mine or {}) do
        local low = p:lower()
        -- (o servico so deixa passar letras, numeros e _ - . , ; : = : "/" vira ":")
        local enc = p:gsub("/", ":")
        if not lower_has_any(low, INV_SKIP) and used + #enc + 1 < 400 and not enc:find("[^%w_%-%.:]") then
            parts[#parts + 1] = enc
            used = used + #enc + 1
        end
    end
    return table.concat(parts, ",")
end
coop.inv_apply = function(st)
    if not cfg.ShareInventory or NOW - (coop.inv_apply_at or -100) < 1.5 then return end
    coop.inv_apply_at = NOW
    if NOW - (coop.level_at or -100) < 8 then return end
    local c = coop.inv_comp(st)
    if not c or not coop.inv_mine then return end
    local mine = {}
    for _, p in ipairs(coop.inv_mine) do mine[p] = true end
    for _, r in pairs(coop.remote_prog) do
        for enc in tostring(r.n or ""):gmatch("[^,]+") do
            local p = enc:gsub(":", "/")
            if not mine[p] and not coop.inv_given[p] and not lower_has_any(p:lower(), INV_SKIP) then
                coop.inv_given[p] = true
                local cls = find_object(p)
                if not cls then
                    local okl, l = pcall(function() return LoadAsset(p) end)
                    if okl and valid(l) then cls = l end
                end
                if cls then
                    local ok = coop.inv_add(c, cls)
                    if ok then
                        coop.inv_read_at = -100
                        local nm = p:match("([^/%.]+)$") or p
                        UI_toast("Inventário: " .. nm:gsub("_C$", ""):gsub("^BP_", ""):gsub("_", " ") .. " (pego pelo amigo)")
                    end
                else
                    log("Inventario: nao achei o item do amigo " .. p)
                end
            end
        end
    end
end

-- ---------- inventario compartilhado ----------
-- Quando o amigo pega um item, o mesmo item vai para o seu inventario (Cap. 1 e 2).
coop.give_item = function(actor)
    if not cfg.ShareInventory or not valid(actor) then return nil end
    -- Cap. 2: itens 3D (fitas, pecas): o proprio jogo coloca no seu inventario
    local ok3 = pcall(function() actor:ForceCollect3DItem() end)
    if ok3 then return "foi para o seu inventario" end
    -- Cap. 2: trofeu: entra no inventario de trofeus do seu personagem
    local okt, tcls = pcall(function() return actor["Trophy Class"] end)
    if okt and tcls and valid(tcls) then
        local pcok, pc = pcall(FindFirstOf, "PlayerController")
        local pawn = nil
        if pcok and valid(pc) then pcall(function() pawn = pc.Pawn end) end
        local inv = nil
        if valid(pawn) then
            pcall(function() inv = pawn.PlayerInventoryComponent end)
            if not valid(inv) then
                local cls = find_object("/Game/Assets/Blueprints/3DItems/Inventory/PlayerInventoryComponent.PlayerInventoryComponent_C")
                if cls then pcall(function() inv = pawn:GetComponentByClass(cls) end) end
            end
        end
        if valid(inv) and pcall(function() inv:Collect3DInventoryItem(tcls) end) then
            coop_log("trofeu", "Trofeu do amigo foi para o seu inventario tambem.")
            return "trofeu foi para o seu inventario"
        end
    end
    -- 4.5.0 (lido do PlayerBP e do DoubleDoors do Cap. 1): a porta trancada confere a chave na lista
    -- "Inventory Items" do personagem, que so o "Pick Up Object" do jogo preenche (com o "Item Name" do
    -- componente de pegar). So a barra de itens nao bastava: a chave aparecia na barra mas a porta continuava
    -- trancada. Agora o seu personagem pega o item pelo caminho do proprio jogo.
    do
        local pawn = local_state and local_state.pawn or nil
        if not valid(pawn) then
            local pcok, pc = pcall(FindFirstOf, "PlayerController")
            if pcok and valid(pc) then pcall(function() pawn = pc.Pawn end) end
        end
        if valid(pawn) then
            for _, cn in ipairs({ "PickUp_Component", "PickUpComponent", "Pickup_Component", "PickUp Component" }) do
                local okp, pk = pcall(function() return actor[cn] end)
                if okp and pk and valid(pk) then
                    local okn, nm = pcall(function() return pk["Item Name"]:ToString() end)
                    local okd, done = pcall(function() return pk["Picked Up?"] end)
                    if okn and type(nm) == "string" and nm ~= "" and not (okd and done == true) then
                        local had = false
                        pcall(function()
                            pawn["Inventory Items"]:ForEach(function(_, e)
                                local okv, v = pcall(function() return e:get():ToString() end)
                                if okv and v == nm then had = true end
                            end)
                        end)
                        if had then return "ja estava no seu inventario" end
                        local was = ev and ev.applying
                        if ev then ev.applying = true end
                        local okpu = pcall(function() pawn["Pick Up Object"](pawn, pk) end)
                        if ev then ev.applying = was end
                        if okpu then
                            coop_log("pick_" .. nm, "Inventario: " .. nm .. " foi para o seu inventario tambem (pego pelo jogo).")
                            return "foi para o seu inventario"
                        end
                    end
                    break
                end
            end
        end
    end
    -- Cap. 1: barra de itens (fitas VHS, baterias...)
    local okc, hc = pcall(function() return actor.HotbarPickupComponent end)
    if okc and valid(hc) then
        local nm
        for _, prop in ipairs({ "Pickedup Item", "PickedupItem", "Item Name" }) do
            if not nm then
                local okn, v = pcall(function() return actor[prop]:ToString() end)
                if okn and type(v) == "string" and v ~= "" then nm = v end
            end
        end
        if nm then
            local okt, tex = pcall(function() return actor.Texture end)
            local oki, idx = pcall(function() return actor.Index end)
            local ok = pcall(function() hc:AddPickup(nm, okt and tex or nil, oki and tonumber(idx) or 0) end)
            if ok then
                coop_log("give_" .. nm, "Inventario: " .. nm .. " foi para o seu inventario tambem.")
                return "foi para o seu inventario"
            end
        end
    end
    return nil
end

-- ---------- 3.8.6: objetos que SOMEM ou APARECEM ----------
-- Algo do mapa (Blueprint do jogo) sumiu ou ficou escondido perto de voce (o Huggy de papelao
-- arrancado, uma grade, um item...): some tambem no PC do amigo. O que apareceu (a chave que surge
-- na mao do Huggy...) aparece la tambem. Vale o estado final, entao quem chega depois tambem recebe.
local VIS_NO = { "snappoint", "spawnedhand", "simonbutton", "gameshow", "simondoll", "wam_", "wack-a-huggy", "whack", "statuescaterpillar", "huggy", "mommy", "kissy", "catnap", "doey", "monster", "creature", "enemy", "chase", "trigger", "volume", "sound", "audio", "light", "lamp", "fx", "particle", "niagara", "decal", "camera",
    "player", "extendo", "hand_", "_hand", "rope", "spawner", "manager", "streaming", "widget", "sequence", "nav",
    "indicator", "spline", "arrow", "billboard", "note", "marker", "collision", "blocker", "checkpoint", "save",
    "music", "ambient", "post", "reflection", "sky", "fog", "emitter", "timer", "director", "controller", "gamemode",
    "hud", "pool", "dispatcher", "component", "level_", "_level", "foley", "random", "glow", "shadow", "load",
    -- melhorias da GrabPack: cada um pega a sua
    "upgrade", "grabpack", "flare", "omni", "gun", "launcher", "wire" }
coop.vis_check = function(a, cls, cname)
    local V = coop.vis
    local ok_c = V.cls[cname]
    if ok_c == nil then
        local low = coop.strip_monsters(cname:lower())
        -- 4.3.8 (lido dos arquivos do Cap. 5): quase tudo que se quebra/some no Cap. 5 (telas do projetor, frutas,
        -- objetos destrutiveis, grades, raizes...) fica no conteudo dos plugins (/WorldAssetsChapters/, /LDToolkit/...),
        -- nao em /Game/: sumia so no PC de quem quebrou. Agora os plugins entram (menos mao/GrabPack/movimento/menus)
        local cp = path_of(full_name(cls))
        local plugin_ok = cp:sub(1, 1) == "/" and not cp:find("^/Script/") and not cp:find("^/Engine/")
            and not lower_has_any(cp:lower(), { "/poppygrabpack/", "/poppymovement/", "/poppyui/", "/mobui/", "/mobaudio/",
                "/characters/", "/ai/" }) and not low:find("hand", 1, true)
        ok_c = (cp:sub(1, 6) == "/Game/" or plugin_ok) and not lower_has_any(low, VIS_NO)
        V.cls[cname] = ok_c
    end
    if not ok_c then return end
    local k = actor_key(a)
    if V.watch[k] or V.n > 4000 then return end
    if lower_has_any(obj_name(a):lower(), { "player", "extendo", "rope", "trigger", "volume", "spawner", "streaming", "unload",
        "snappoint", "spawnedhand", "bunzobox", "renderer", "tooltip" }) then return end
    -- 4.2.7: objeto criado pelo jogo durante a partida (nome Classe_C_2147xxxxxx): cada PC cria os seus, o mesmo
    -- nome no amigo e OUTRO objeto (sumia uma caixa/um icone qualquer la)
    local rt = tonumber(obj_name(a):match("_C_(%d+)$") or "")
    if rt and rt >= 2000000000 then return end
    local x, y, z = actor_pos(a)
    if not x then return end
    local okh, hid = pcall(function() return a.bHidden end)
    local okl, lvl = pcall(function() return a:GetLevel() end)
    local w = { a = a, k = k, x = x, y = y, z = z, hid = okh and hid == true, lvl = okl and lvl or nil, name = obj_name(a), cn = cname }
    V.cls_n = V.cls_n or {}
    V.cls_n[cname] = (V.cls_n[cname] or 0) + 1
    if w.lvl then
        local lk = full_name(w.lvl)
        w.lk = lk
        V.bylvl = V.bylvl or {}
        V.bylvl[lk] = V.bylvl[lk] or {}
        local b = V.bylvl[lk]
        if #b < 40 then b[#b + 1] = w end
    end
    V.watch[k] = w
    V.list[#V.list + 1] = w
    V.n = V.n + 1
end
coop.vis_poll = function(st)
    local V = coop.vis
    if not V or #V.list == 0 or NOW - (V.at or -100) < 0.25 then return end
    V.at = NOW
    local quiet = coop.quiet_now() or NOW - (coop.level_at or -100) < 10
    local n = #V.list
    for _ = 1, math.min(300, n) do
        V.rr = V.rr % n + 1
        local w = V.list[V.rr]
        -- 3.8.7: longe tambem conta (o Huggy do saguao some quando o AMIGO religa a energia na outra sala)
        if w and not w.done then
            local echo = NOW - (V.applied[w.k] or -100) < 4
            if not valid(w.a) then
                w.done = true
                -- sumiu do mapa (destruido) com a parte do mapa dele ainda carregada (os vizinhos dele
                -- continuam la): nao foi o jogo descarregando a area
                local sib_ok, sib_n = 0, 0
                for _, o in ipairs((V.bylvl or {})[w.lk or ""] or {}) do
                    if o ~= w and sib_n < 8 then
                        sib_n = sib_n + 1
                        if valid(o.a) then sib_ok = sib_ok + 1 end
                    end
                end
                local near = dist3(w.x, w.y, w.z, st.x, st.y, st.z) < 3000
                -- longe: so objetos "unicos" (ate 3 do tipo no mapa, ex.: o Huggy do saguao)
                local few = (V.cls_n[w.cn] or 0) <= 3
                local level_ok = w.lvl and valid(w.lvl) and (near or (few and sib_n >= 3 and sib_ok >= sib_n * 0.75))
                if not quiet and not echo and level_ok and not w.hid then
                    V.state[w.k] = { v = "h", at = NOW }
                    coop_log("vis_" .. w.k, "Sumiu aqui (vai sumir para o amigo): " .. w.name)
                end
            else
                local okh, hid = pcall(function() return w.a.bHidden end)
                if okh and type(hid) == "boolean" and hid ~= w.hid then
                    w.hid = hid
                    -- (tipos com muitas copias o jogo esconde/mostra sozinho por area, para ficar leve: nunca;
                    -- longe, so objetos unicos)
                    local cn_n = V.cls_n[w.cn] or 0
                    local near = dist3(w.x, w.y, w.z, st.x, st.y, st.z) < 3000
                    if not quiet and not echo and cn_n <= 12 and (near or cn_n <= 3) then
                        V.state[w.k] = { v = hid and "h" or "u", at = NOW }
                        coop_log("vis_" .. w.k .. tostring(hid), (hid and "Sumiu aqui: " or "Apareceu aqui: ") .. w.name)
                    end
                end
                if NOW - (w.pos_at or -100) > 10 then
                    w.pos_at = NOW
                    local x, y, z = actor_pos(w.a)
                    if x then w.x, w.y, w.z = x, y, z end
                end
            end
        end
    end
end
coop.vis_payload = function(kind, budget)
    local list = {}
    for k, e in pairs(coop.vis and coop.vis.state or {}) do if e.v == kind then list[#list + 1] = { k = k, at = e.at } end end
    table.sort(list, function(a, b) return a.at > b.at end)
    local keys = {}
    for i, it in ipairs(list) do keys[i] = it.k end
    return (join_budget(keys, budget))
end
coop.vis_apply = function(st, from, r)
    local V = coop.vis
    if not V or (not r.h and not r.u) then return end
    if coop_life.far_in_chase and coop_life.far_in_chase(from) then return end
    for kind, set in pairs({ h = r.h or {}, u = r.u or {} }) do
        for k in pairs(set) do
            local w = V.watch[k]
            local mine = V.state[k]
            if w and w.pawn == nil and valid(w.a) then
                local okp, ispawn = pcall(function() return w.a:IsA(find_object("/Script/Engine.Pawn")) end)
                w.pawn = okp and ispawn == true
            end
            if w and not w.done and valid(w.a) and not (mine and mine.v ~= kind and NOW - mine.at < 2)
                and not (w.pawn and coop_life.chase_mine()) and (V.applied[k .. kind] == nil) then
                V.applied[k .. kind] = NOW
                V.applied[k] = NOW
                if kind == "h" and not w.hid then
                    set_hidden(w.a, true)
                    pcall(function() w.a:SetActorEnableCollision(false) end)
                    w.hid, w.off = true, true
                    if coop.applied_note then coop.applied_note("sumiu tambem aqui: " .. w.name) end
                elseif kind == "u" and w.hid then
                    set_hidden(w.a, false)
                    if w.off then pcall(function() w.a:SetActorEnableCollision(true) end) w.off = nil end
                    w.hid = false
                    if coop.applied_note then coop.applied_note("apareceu tambem aqui: " .. w.name) end
                end
                V.applied[k .. (kind == "h" and "u" or "h")] = nil
            end
        end
    end
end

-- ---------- partes que se mexem (portas, grades, elevadores, plataformas, alavancas) ----------
-- Quando algo para de se mexer perto de voce, a posicao final vai para o amigo. Se o evento do
-- jogo nao chegou la, a peca e colocada no mesmo lugar (ex.: porta aberta, grade arrancada).
local MOVER_YES = { "door", "gate", "vent", "lift", "elevator", "catwalk", "bridge", "platform", "shutter", "pull",
    "hatch", "hook", "archive", "claw",
    "hatch", "lever", "valve", "wheel", "drawer", "locker", "cabinet", "grate", "panel", "barrier", "wall",
    "fence", "crane", "hook", "cart", "button", "switch", "garage", "portal", "arch", "track", "conveyor",
    "cutout", "cardboard", "pivot", "turntable", "rotat", "spinner", "shelf", "target", "sign" }
local MOVER_NO = { "trigger", "volume", "sound", "audio", "light", "lamp", "fx", "particle", "decal", "camera",
    "player", "extendohand", "wiredhand", "grabpackhand", "huggy", "mommy", "kissy", "catnap", "doey", "monster", "enemy", "character",
    "spline", "spawner", "manager", "checkpoint", "save", "streaming", "widget", "indicator", "nav", "post",
    -- 3.9.0: esteiras/caixas decorativas do Cap. 1 (DollPartsTrack, RandomBoxes...) andam sozinhas o tempo todo
    -- e eram 500 "pecas moveis": ocupavam a fila e o que voce puxa com a mao chegava atrasado no amigo
    "dollparts", "randombox", "conveyor", "toyparts", "dollspline", "physicsconveyor",
    -- 3.9.4: botoes do Musical Memory (cada PC anima os seus pelo jogo sincronizado)
    "simonbutton", "gameshow", "simondoll",
    -- 3.9.5 (Cap. 2): o trem anda pela sequencia do jogo em cada PC; Huggys do Whack-a-Wuggy e a lagarta das
    -- Estatuas sao sorteados/andam em cada PC (o placar e a luz sao sincronizados)
    "bp_train", "wam_", "wack-a-huggy", "whack", "statuescaterpillar", "traincode",
    -- 4.2.3 (Cap. 2): o Bron vai pela posicao (caixa); o mini elevador sobe pelo jogo em cada PC (a energia e
    -- sincronizada) - copiar a altura de um no outro brigava com o jogo
    "crane-abledino", "electricalrisingplatform",
    -- 4.2.7 (Cap. 2): tem sincronia propria pelo valor que o jogo usa (coop.vs / coop.cr): Barry, garra, porta do
    -- chao (CurrentPosition), elevador dos brinquedos (CurrentHeight), pontes que giram (TargetRotation)
    "moveablecart", "moveablecrane", "floordoor", "rotatingplatform", "stateflipper", "bunzobox", "furnacedoor" }
coop.movers, coop.mover_list, coop.mover_rr, coop.mover_n, coop.mover_cls = {}, {}, 0, 0, {}

coop.mover_check = function(a, cname)
    local ok_c = coop.mover_cls[cname]
    if ok_c == nil then
        local low = coop.strip_monsters(cname:lower())
        local strong = low:find("door", 1, true) or low:find("gate", 1, true) or low:find("pull", 1, true) or low:find("hatch", 1, true)
        local bad = lower_has_any(low, MOVER_NO)
        if bad and strong and not lower_has_any(low, { "trigger", "volume", "sound", "audio", "widget", "decal" }) then bad = false end
        ok_c = lower_has_any(low, MOVER_YES) and not bad and true or false
        coop.mover_cls[cname] = ok_c
    end
    if not ok_c then return end
    local k = actor_key(a)
    if coop.movers[k] then return end
    if coop.crate_auto and coop.crate_auto[k] then return end
    local m = { actor = a, k = k, comps = nil, n = 0 }
    coop.movers[k] = m
    coop.mover_list[#coop.mover_list + 1] = m
    coop.mover_n = coop.mover_n + 1
    if coop.mover_n == 1 or coop.mover_n % 100 == 0 then
        log("Portas/plataformas/pecas moveis sincronizadas neste mapa: " .. coop.mover_n .. " (ex.: " .. obj_name(a) .. ")")
    end
end

-- malhas do ator (ordem pelo nome: igual nos dois PCs), ate 6 por ator
coop.mover_comps = function(m)
    if m.comps then return m.comps end
    m.comps = {}
    local list = {}
    local skip = { "widget", "arrow", "billboard", "audio", "sound", "text", "light", "particle", "decal", "spline", "sphere", "capsule",
        "grabpack", "gun", "rope" }
    local cls = find_object("/Script/Engine.SceneComponent")
    if cls then
        pcall(function()
            local arr = m.actor:K2_GetComponentsByClass(cls)
            arr:ForEach(function(_, e)
                local c = e:get()
                if valid(c) then
                    local n = obj_name(c)
                    local cn = ""
                    pcall(function() cn = obj_name(c:GetClass()) end)
                    if n ~= "Hand" and not lower_has_any((n .. " " .. cn):lower(), skip) then list[#list + 1] = { name = n, c = c } end
                end
            end)
        end)
    end
    table.sort(list, function(x, y) return x.name < y.name end)
    for i = 1, math.min(8, #list) do
        m.comps[i] = { c = list[i].c, i = i, fresh = true, moved_at = -100, applied_at = -100, changes = 0, first_change = -100 }
    end
    return m.comps
end

local function mover_read(e)
    local okl, l = pcall(function() return e.c.RelativeLocation end)
    local okr, r = pcall(function() return e.c.RelativeRotation end)
    if not (okl and l and okr and r) then return nil end
    local ok, x, y, z, p, yw, rl = pcall(function() return l.X, l.Y, l.Z, r.Pitch, r.Yaw, r.Roll end)
    if not ok or not x then return nil end
    return x, y, z, p or 0, yw or 0, rl or 0
end

-- 3.9.0: as pecas PERTO de voce sao olhadas a cada 0,1 s (lista refeita a cada 1 s); as outras em rodizio.
-- Antes era um rodizio de 40 por vez em ~500 pecas: puxar uma porta/plataforma levava segundos para ir.
coop.mover_poll = function(st)
    if not cfg.MoverSync or #coop.mover_list == 0 then return end
    if NOW - (coop.mover_at or -100) < 0.1 then return end
    coop.mover_at = NOW
    local n = #coop.mover_list
    if NOW - (coop.mover_near_at or -100) > 1 then
        coop.mover_near_at = NOW
        local near = {}
        for _, m in ipairs(coop.mover_list) do
            if not m.dead and #near < 60 then
                if m.mine_any or (m.ax and dist3(m.ax, m.ay, m.az, st.x, st.y, st.z) < 2500) then near[#near + 1] = m end
            end
        end
        coop.mover_near = near
    end
    local todo = {}
    for _, m in ipairs(coop.mover_near or {}) do todo[#todo + 1] = m end
    for _ = 1, math.min(12, n) do
        coop.mover_rr = coop.mover_rr % n + 1
        todo[#todo + 1] = coop.mover_list[coop.mover_rr]
    end
    for _, m in ipairs(todo) do
        if m and not m.dead and valid(m.actor) then
            local ax, ay, az = actor_pos(m.actor)
            if ax then m.ax, m.ay, m.az = ax, ay, az end
            local near = ax and dist3(ax, ay, az, st.x, st.y, st.z) < 2500
            if near or m.mine_any then
                for _, e in ipairs(coop.mover_comps(m)) do
                    if valid(e.c) then
                        local x, y, z, p, yw, r = mover_read(e)
                        if x then
                            if e.fresh then
                                e.fresh = false
                                e.x, e.y, e.z, e.p, e.yw, e.r = x, y, z, p, yw, r
                            else
                                local moved = dist3(x, y, z, e.x, e.y, e.z) > 2 or
                                    math.abs(norm_deg(p - e.p)) + math.abs(norm_deg(yw - e.yw)) + math.abs(norm_deg(r - e.r)) > 2
                                -- movimento feito pelo proprio mod (posicao que veio do amigo): nao e "eu mexi"
                                if moved and NOW - e.applied_at < 0.6 then moved = false end
                                if moved then
                                    if NOW - e.moved_at > 1.5 then e.first_change = NOW end
                                    e.moved_at = NOW
                                    -- se mexe sem parar (ventilador, esteira...): nao e porta, ignora
                                    if NOW - e.first_change > 10 then
                                        e.noisy = true
                                        e.mine = false
                                    elseif NOW - e.applied_at > 1.0 and near and not e.noisy then
                                        e.mine = true
                                        m.mine_any = true
                                    end
                                end
                                e.x, e.y, e.z, e.p, e.yw, e.r = x, y, z, p, yw, r
                            end
                        end
                    end
                end
            end
        elseif m and not valid(m.actor) then
            m.dead = true
        end
    end
end

-- trecho "m:" - so pecas que EU mexi e que ja pararam
coop.mover_payload = function(budget)
    if not cfg.MoverSync or budget < 40 then return "" end
    local list = {}
    for _, m in ipairs(coop.mover_list) do
        if m.mine_any and m.comps and not m.dead then
            for _, e in ipairs(m.comps) do
                -- 3.9.0: vai enquanto se mexe (antes so depois de parar: chegava atrasado)
                if e.mine and not e.noisy then list[#list + 1] = { m = m, e = e } end
            end
        end
    end
    table.sort(list, function(a, b) return a.e.moved_at > b.e.moved_at end)
    local parts, used = {}, 0
    for _, it in ipairs(list) do
        local e = it.e
        local age = math.min(999, math.floor(NOW - e.moved_at))
        local s = string.format("%s%d=%d,%d,%d,%d,%d,%d,%d", it.m.k, e.i, I(e.x), I(e.y), I(e.z), I(e.p), I(e.yw), I(e.r), age)
        if used + #s + 1 > budget then break end
        parts[#parts + 1] = s
        used = used + #s + 1
    end
    return table.concat(parts, ",")
end

coop.mover_apply = function(from, list)
    if not cfg.MoverSync then return end
    for k, i, x, y, z, p, yw, r, age in list:gmatch("([0-9a-f]+)(%d)=(%-?%d+),(%-?%d+),(%-?%d+),(%-?%d+),(%-?%d+),(%-?%d+),(%d+)") do
        -- a chave tem tamanho fixo; o ultimo digito e o numero da malha
        local m = coop.movers[k]
        if m and not m.dead and valid(m.actor) then
            local e = coop.mover_comps(m)[tonumber(i)]
            if e and valid(e.c) and not e.noisy and e.fresh then
                local x0, y0, z0, p0, yw0, r0 = mover_read(e)
                if x0 then e.fresh = false; e.x, e.y, e.z, e.p, e.yw, e.r = x0, y0, z0, p0, yw0, r0 end
            end
            if e and valid(e.c) and not e.noisy then
                x, y, z, p, yw, r = tonumber(x), tonumber(y), tonumber(z), tonumber(p), tonumber(yw), tonumber(r)
                local busy = e.mine and NOW - e.moved_at < 0.8   -- voce mexendo aqui agora: espera parar
                -- vale quem mexeu por ultimo
                age = tonumber(age) or 0
                local keep_mine = e.mine and (NOW - e.moved_at < age or
                    (NOW - e.moved_at < age + 1 and remote.my_id ~= 0 and remote.my_id < from))
                if not busy and not keep_mine and not e.fresh then
                    if dist3(x, y, z, e.x, e.y, e.z) > 3 or math.abs(norm_deg(yw - e.yw)) > 3 or
                        math.abs(norm_deg(p - e.p)) > 3 or math.abs(norm_deg(r - e.r)) > 3 then
                        local ok = pcall(function()
                            e.c:K2_SetRelativeLocationAndRotation({ X = x, Y = y, Z = z },
                                { Pitch = p, Yaw = yw, Roll = r }, false, {}, true)
                        end)
                        if ok then
                            e.mine = false
                            e.applied_at = NOW
                            e.x, e.y, e.z, e.p, e.yw, e.r = x, y, z, p, yw, r
                            coop_log("mover", "Pecas moveis sincronizadas: porta/plataforma colocada onde o outro jogador deixou.")
                        end
                    else
                        e.mine = false
                    end
                end
            end
        end
    end
end

-- ---------- maos da GrabPack ----------
local function hands_scan()
    -- maos que acabaram de nascer (aviso do jogo): entram na hora, sem esperar a busca
    if coop.hands_born and #coop.hands_born > 0 then
        local have = {}
        for _, h in ipairs(coop.hands or {}) do have[h] = true end
        for _, h in ipairs(coop.hands_born) do
            if valid(h) and not have[h] and coop.real_hand(h) then coop.hands[#coop.hands + 1] = h end
        end
        coop.hands_born = {}
    end
    if not heavy_due("hands", 2) then return end
    local list = {}
    for _, cls in ipairs(cfg.HandClasses) do
        for _, h in pairs(find_all(cls)) do
            if valid(h) and coop.real_hand(h) then list[#list + 1] = h end
        end
    end
    coop.hands = list
end
-- mao de verdade no mapa (nao o molde da classe, que fica parado no ponto 0,0,0)
coop.real_hand = function(h)
    local okn, fn = pcall(function() return h:GetFullName() end)
    fn = okn and tostring(fn) or ""
    if fn:find("Default__", 1, true) or fn:find("_GEN_VARIABLE", 1, true) then return false end
    return true
end
coop.hands_born = {}
if type(NotifyOnNewObject) == "function" then
    for _, path in ipairs(cfg.HandSpawnPaths or {}) do
        local ok = pcall(NotifyOnNewObject, path, function(o)
            coop.hands_born = coop.hands_born or {}
            if #coop.hands_born < 16 then coop.hands_born[#coop.hands_born + 1] = o end
        end)
        if ok then log("Maos da GrabPack: aviso de mao nova ligado (" .. path .. ").") end
    end
end

local function mesh_of_component(comp)
    if not valid(comp) then return nil end
    for _, getter in ipairs({
        function() return comp:GetSkeletalMeshAsset() end,
        function() return comp.SkinnedAsset end,
        function() return comp.SkeletalMesh end,
    }) do
        local ok, m = pcall(getter)
        if ok and valid(m) then return "sk", m end
    end
    local ok, m = pcall(function() return comp.StaticMesh end)
    if ok and valid(m) then return "sm", m end
    return nil
end

-- dados da malha de uma mao (modelo, giro e espelho do componente), guardados por ator
local function hand_info(h)
    coop.hand_info = coop.hand_info or {}
    local key = full_name(h)
    local info = coop.hand_info[key]
    if info then return info end
    local okm, mc = pcall(function() return h.HandMesh end)
    local comp = okm and valid(mc) and mc or nil
    local kind, mesh = mesh_of_component(comp)
    if not mesh then
        -- sem HandMesh (Cap. 1 a 4): primeira malha do ator da mao
        for _, cp in ipairs({ "/Script/Engine.SkeletalMeshComponent", "/Script/Engine.StaticMeshComponent" }) do
            local c = find_object(cp)
            if c and not mesh then
                local okc, cc = pcall(function() return h:GetComponentByClass(c) end)
                kind, mesh = mesh_of_component(okc and cc or nil)
                if mesh then comp = cc end
            end
        end
    end
    if not mesh then return nil end
    local okr, rr = pcall(function() return comp.RelativeRotation end)
    local oks, sc = pcall(function() return comp.RelativeScale3D end)
    info = { kind = kind, mesh = mesh, name = obj_name(mesh), comp = comp,
             ry = (okr and rr and rr.Yaw) or 0, sx = (oks and sc and sc.X and sc.X < 0) and -1 or 1 }
    coop.hand_info[key] = info
    coop.mesh_by_name = coop.mesh_by_name or {}
    coop.mesh_by_name[info.name] = info
    return info
end

coop.equipped_hands = function(st)
    if coop.eqh and NOW - coop.eqh.at < 0.5 then return coop.eqh.set end
    local set, n = {}, 0
    pcall(function()
        st.pawn.PoppyGrabPackComponent.GrabPackHands:ForEach(function(_, e)
            local h = e:get()
            if valid(h) then set[full_name(h)] = true; n = n + 1 end
        end)
    end)
    coop.eqh = { at = NOW, set = n > 0 and set or nil }
    return coop.eqh.set
end
local function local_hands(st)
    local out = {}
    for i, h in ipairs(coop.hands) do
        if valid(h) then
            local x, y, z = actor_pos(h)
            if x then
                local okslot, slot = pcall(function() return h.HandSlot end)
                local side = (okslot and tonumber(slot) == 1) and "r" or ((okslot and tonumber(slot) == 0) and "l" or (i % 2 == 1 and "l" or "r"))
                -- lado de verdade pela posicao: mao perto de voce, a sua direita = "r" (o numero do
                -- encaixe muda de um capitulo para outro). Fica guardado para quando ela voar.
                coop.hand_side = coop.hand_side or {}
                local hk = tostring(h)
                if not coop.hand_side[hk] and dist3(x, y, z, st.x, st.y, st.z) < 160 then
                    local yr = math.rad(st.yaw or 0)
                    local dot = (x - st.x) * (-math.sin(yr)) + (y - st.y) * math.cos(yr)
                    if math.abs(dot) > 4 then
                        coop.hand_side[hk] = dot > 0 and "r" or "l"
                        if not coop.hand_side_logged then
                            coop.hand_side_logged = true
                            log("Maos: lado pela posicao = " .. coop.hand_side[hk] .. " (encaixe do jogo: " .. tostring(slot) .. ")")
                        end
                    end
                end
                if coop.hand_side[hk] then side = coop.hand_side[hk] end
                local info = hand_info(h)
                if info and not coop.hand_mesh[side] then coop.hand_mesh[side] = info end
                local d = dist3(x, y, z, st.x, st.y, st.z)
                local okr, r = pcall(function() return h:K2_GetActorRotation() end)
                local rec = { x = x, y = y, z = z, d = d, info = info,
                              p = okr and r and r.Pitch or 0, yw = okr and r and r.Yaw or 0, rl = okr and r and r.Roll or 0 }
                -- a malha da mao no mundo (o que aparece na tela), em vez do ator
                if info and valid(info.comp) then
                    local okl, cl = pcall(function() return info.comp:K2_GetComponentLocation() end)
                    local okq, cr = pcall(function() return info.comp:K2_GetComponentRotation() end)
                    local oks, cs = pcall(function() return info.comp:K2_GetComponentScale() end)
                    if okl and cl and okq and cr then
                        rec.mx, rec.my, rec.mz = cl.X, cl.Y, cl.Z
                        rec.mp, rec.myw, rec.mrl = cr.Pitch, cr.Yaw, cr.Roll
                        rec.msx = (oks and cs and cs.X) or (info.sx or 1)
                        rec.ms = (oks and cs and math.abs(cs.Y or 1)) or 1
                    end
                end
                -- mao equipada = malha visivel (as outras maos do mesmo lado ficam guardadas invisiveis)
                local okv, vis = true, true
                if info and valid(info.comp) then okv, vis = pcall(function() return info.comp:IsVisible() end) end
                local equipped = not (okv and vis == false)
                -- 4.3.9 (lido do PoppyGrabPackComponent do Cap. 5): a mao que nao esta na lista de maos da GrabPack
                -- (GrabPackHands: so as 2 equipadas) nao esta no braco - ex.: a vermelha guardada quando voce troca
                -- para a Omni. Antes ela ia como "lancada" e o amigo via uma mao vermelha parada no ar
                local eq = coop.equipped_hands(st)
                if eq and not eq[full_name(h)] then equipped = false end
                local okhg, hig = pcall(function() return info and info.comp and info.comp.bHiddenInGame end)
                if okhg and hig == true then equipped = false end
                -- presa no jogador = guardada; solta = foi lancada (mesmo perto da parede)
                local oka, par = pcall(function() return h:GetAttachParentActor() end)
                local attached = false
                if oka and valid(par) then
                    local pf = full_name(par)
                    local pn = obj_name(par):lower()
                    -- presa no SEU personagem = guardada (presa numa caixa/parede = lancada)
                    attached = (coop.pawn_full ~= nil and pf == coop.pawn_full)
                        or pn:find("character", 1, true) ~= nil or pn:find("player", 1, true) ~= nil
                end
                -- lancada = solta do personagem E longe do encaixe da mao na arma (ou do corpo).
                -- Guardada (ou trocando de mao) fica perto do encaixe: vai relativa a ele.
                local anc = coop_life.my_anchor and coop_life.my_anchor(side) or nil
                local launched
                if anc and rec.mx then
                    local dA = dist3(rec.mx, rec.my, rec.mz, anc.p.x, anc.p.y, anc.p.z)
                    launched = (not attached) and dA > 150
                    if not launched then coop_life.anchor_rel(rec, anc) end
                else
                    -- sem encaixe conhecido (Cap. 1 a 4): a mao do jogo fica "presa" ao jogador mesmo
                    -- voando, entao vale a distancia da malha ate voce
                    local dm = rec.mx and dist3(rec.mx, rec.my, rec.mz, st.x, st.y, st.z) or d
                    launched = dm > 220 or ((not attached) and d > 160)
                end
                local okh0, hid0 = pcall(function() return h.bHidden end)
                local at0 = math.abs(x) + math.abs(y) + math.abs(z) < 1
                if (okh0 and hid0 == true) or at0 or (not equipped and launched) then
                    -- escondida, no ponto 0,0,0 ou invisivel: nao esta voando de verdade
                elseif not equipped and not launched then
                    -- mao que nao esta no braco agora: ignora
                elseif launched then
                    -- mao VOANDO: vai com posicao e cabo
                    if not out[side] or d > out[side].d then out[side] = rec end
                else
                    -- mao guardada: so o modelo (o amigo a mostra no braco do Hazmat)
                    local up = side:upper()
                    local okh, hid = pcall(function() return h.bHidden end)
                    if not (okh and hid == true) and equipped and (not out[up] or d < out[up].d) then out[up] = rec end
                end
            end
        end
    end
    return out
end

-- 3.8.6: COR da mao (azul, vermelha, verde...): manda o material que esta na mao (e a cor, quando o
-- jogo pinta a mao na hora); o amigo pinta a mao desenhada igual
coop.mat_desc = function(comp)
    coop.md_cache = coop.md_cache or {}
    local ck = tostring(comp)
    local c = coop.md_cache[ck]
    if c and NOW - c.at < 1 then return c.v end
    local v = ""
    pcall(function()
        local m = comp:GetMaterial(0)
        if not valid(m) then return end
        local fn = full_name(m)
        local base, pname, col = m, nil, nil
        local scal = {}
        if fn:find("^MaterialInstanceDynamic ") then
            -- 3.9.0 (lido do ExtendoHand do Cap. 1): a mao azul e a vermelha usam o MESMO material
            -- (hand_launcher_handsSwitch); a cor vem do numero "Red" (0 = azul, 1 = vermelha)
            pcall(function()
                m.ScalarParameterValues:ForEach(function(_, e)
                    if #scal >= 3 then return end
                    local vv = e:get()
                    local n = vv.ParameterInfo.Name:ToString()
                    local val = tonumber(vv.ParameterValue)
                    -- (nomes com espaco/interrogacao, ex.: "Electrical?": vao com ~ e !)
                    if val and n:find("^[%w_ %?]+$") and #n <= 24 then
                        scal[#scal + 1] = string.format(",s=%s=%d", (n:gsub(" ", "~"):gsub("%?", "!")), I(val * 1000))
                    end
                end)
            end)
            local okp, par = pcall(function() return m.Parent end)
            if okp and valid(par) then base = par end
            pcall(function()
                m.VectorParameterValues:ForEach(function(_, e)
                    if pname then return end
                    local vv = e:get()
                    local n = vv.ParameterInfo.Name:ToString()
                    local low = n:lower()
                    -- 3.9.3 (lido dos arquivos do Cap. 2): a cor da mao e "Hand Color" (com espaco). O nome com espaco
                    -- era recusado, entao a cor nao ia e a mao do amigo ficava com a cor padrao do material
                    if n:find("^[%w_ %?]+$") and (low:find("color", 1, true) or low:find("colour", 1, true) or low:find("tint", 1, true)) then
                        pname, col = (n:gsub(" ", "~"):gsub("%?", "!")), vv.ParameterValue
                    end
                end)
            end)
        end
        local pth = path_of(full_name(base))
        if pth == "" or pth:find("PersistentLevel", 1, true) or not pth:find("^/[%w_/%.%-]+$") or #pth > 110 then return end
        v = pth:gsub("/", ":")
        if pname and col and tonumber(col.R) then
            v = v .. string.format(",%s,%d,%d,%d", pname, I(col.R * 1000), I(col.G * 1000), I(col.B * 1000))
        end
        v = v .. table.concat(scal)
    end)
    coop.md_cache[ck] = { v = v, at = NOW }
    return v
end
coop.apply_mat_desc = function(comp, desc)
    -- "caminho[,cor,r,g,b][,s=Nome=valor...]"
    local scal = {}
    local function dec(n) return (n:gsub("~", " "):gsub("!", "?")) end
    local rest = desc:gsub(",s=([%w_~!]+)=(%-?%d+)", function(n, val) scal[#scal + 1] = { dec(n), tonumber(val) / 1000 }; return "" end)
    local enc, pname, r, g, b = rest:match("^([%w_:%.%-]+),([%w_~!]+),(%-?%d+),(%-?%d+),(%-?%d+)$")
    if pname then pname = dec(pname) end
    if not enc then enc = rest:match("^([%w_:%.%-]+)$") end
    if not enc then return false end
    local mat = resolve_asset((enc:gsub(":", "/")))
    if not valid(mat) or not valid(comp) then return false end
    if pname or #scal > 0 then
        local okd, mid = pcall(function() return comp:CreateDynamicMaterialInstance(0, mat, FName("None")) end)
        if okd and valid(mid) then
            if pname then
                pcall(function() mid:SetVectorParameterValue(FName(pname), { R = r / 1000, G = g / 1000, B = b / 1000, A = 1 }) end)
            end
            for _, sp in ipairs(scal) do pcall(function() mid:SetScalarParameterValue(FName(sp[1]), sp[2]) end) end
            return true
        end
        return false
    end
    return pcall(function() comp:SetMaterial(0, mat) end)
end

-- ---------- 3.9.5: codigo do trem e jogo das Estatuas (Cap. 2), lidos dos arquivos ----------
-- Codigo do trem: cada save sorteia o codigo (Chap2_Checkpoints.TrainCodeVariationInUse) e a maquina (BP_TrainCode)
-- guarda a resposta em CorrectInput. Com saves diferentes, a maquina do amigo esperava outro codigo. O PC de menor
-- numero manda a resposta e o numero do codigo; o outro copia (maquina e papeis do codigo iguais nos dois).
-- Estatuas: ToggleGameController sorteia quando a luz apaga (BlackoutState/StateChangeTimer). O PC de menor numero
-- decide a luz; o outro segue (os dois ficam no escuro ao mesmo tempo). Ser pego continua sendo de cada um.
coop.tc = { at = -100 }
coop.tg = {}
coop.find_one = function(slot, cname)
    local c = coop[slot]
    if c.ctl and valid(c.ctl) then return c.ctl end
    if NOW - (c.find_at or -100) < 3 then return nil end
    c.find_at = NOW
    c.ctl = nil
    for _, a in pairs(find_all(cname)) do if valid(a) then c.ctl = a break end end
    return c.ctl
end
coop.tc_save = function(write_v)
    -- o save do Cap. 2 (Chap2Checkpoint), no slot do jogo (o mesmo caminho do BP_TrainCode)
    local GS = find_object("/Script/Engine.Default__GameplayStatics")
    local ctx = coop.tc.ctl
    if not (valid(GS) and valid(ctx)) then return nil end
    local gi = nil
    pcall(function() gi = GS:GetGameInstance(ctx) end)
    local oks, slot = OBJ.get(gi, "SaveSlot")
    slot = (oks and tonumber(slot)) or 0
    local okl, sav = pcall(function() return GS:LoadGameFromSlot("Chap2Checkpoint", slot) end)
    if not (okl and valid(sav)) then return nil end
    local okv, v = OBJ.get(sav, "TrainCodeVariationInUse")
    if write_v ~= nil and okv and tonumber(v) ~= write_v then
        OBJ.set(sav, "TrainCodeVariationInUse", write_v)
        pcall(function() GS:SaveGameToSlot(sav, "Chap2Checkpoint", slot) end)
        return write_v
    end
    return okv and tonumber(v) or nil
end
coop.tc_payload = function(st)
    local ctl = coop.find_one("tc", "BP_TrainCode_C")
    if not ctl then return nil end
    if NOW - coop.tc.at > 10 then coop.tc.at = NOW; coop.tc.var = coop.tc_save(nil) end
    local ans = coop.gs_ints(ctl, "CorrectInput")
    if #ans == 0 then return nil end
    return (coop.tc.var or -1) .. "|" .. table.concat(ans, ".")
end
coop.tg_payload = function(st)
    local ctl = coop.find_one("tg", "ToggleGameController_C")
    if not ctl then return nil end
    local okb, b = OBJ.get(ctl, "BlackoutState")
    if not okb or b == nil then return nil end
    local okw, won = OBJ.get(ctl, "GameWon")
    if okw and won == true then return nil end
    -- 4.2.7: e o PJ (luz | jogo ligado | DollProgress x10 | trilho atual do PJ)
    local okd, dp = OBJ.get(ctl, "DollProgress")
    return string.format("%d|%d|%d|%s", b == true and 1 or b == false and 0 or (tonumber(b) or 0), coop.tg_active(ctl) and 1 or 0,
        math.floor((okd and tonumber(dp) or 0) * 10 + 0.5), sanitize(coop.tg_spline(ctl), 60))
end
-- 4.2.7 (lido do ToggleGameController): o jogo das Estatuas esta rodando (GameLock solto, ainda nao ganhou)
coop.tg_active = function(ctl)
    local okl, lock = OBJ.get(ctl, "GameLock")
    local okw, won = OBJ.get(ctl, "GameWon")
    return okl and lock == false and not (okw and won == true) or false
end
coop.tg_spline = function(ctl)
    local okc, cat = OBJ.get(ctl, "Caterpillar")
    if not (okc and cat and valid(cat)) then return "" end
    local oks, sp = OBJ.get(cat, "Spline")
    if not (oks and sp and valid(sp)) then return "" end
    local okw, ow = pcall(function() return sp:GetOwner() end)
    if okw and ow and valid(ow) then return obj_name(ow) end
    return obj_name(sp)
end
-- O PJ (DollProgress: quanto ele andou no trilho) andava sozinho em cada PC, com a velocidade pelo progresso de
-- cada jogador: cada um via um PJ num lugar. Agora o PC de menor numero com o jogo ligado manda e o outro usa o
-- MESMO PJ (ele pega quem estiver perto dele nos dois PCs).
coop.tg_pj_follow = function(st, tg)
    if not coop.tg_active(tg) then return end
    local best, bd = nil, nil
    for _, p in ipairs(remote.players) do
        local r = coop.remote_extra[p.id]
        if p.id ~= remote.my_id and r and r.tg and NOW - (r.at or -100) < 3 and p.chapter == CHAPTER and p.level == st.level then
            local _, act, pr, spn = r.tg:match("^(%-?%d+)|(%d)|(%-?%d+)|(.*)$")
            if act == "1" and (not best or p.id < best) then best, bd = p.id, { pr = tonumber(pr), sp = spn } end
        end
    end
    if not best or best > (remote.my_id or 0) or not bd.pr then return end
    if bd.sp ~= "" and bd.sp ~= "_" and sanitize(coop.tg_spline(tg), 60) ~= bd.sp then return end
    local okd, dp = OBJ.get(tg, "DollProgress")
    dp = okd and tonumber(dp)
    if not dp then return end
    local want = bd.pr / 10
    if math.abs(dp - want) > 15 and OBJ.set(tg, "DollProgress", want) then
        coop_log("tg_pj", "Estatuas: o PJ esta no mesmo lugar do PJ do amigo (o mesmo PJ nos dois PCs).")
    end
end
-- o amigo morreu no jogo das Estatuas: o PJ pega voce tambem (KillPlayer do proprio jogo) - recomecam juntos
coop.tg_friend_died = function(id, st)
    local tg = coop.find_one("tg", "ToggleGameController_C")
    if not tg or not coop.tg_active(tg) then return end
    local p
    for _, q in ipairs(remote.players) do if q.id == id then p = q end end
    if not p or not st or p.level ~= st.level then return end
    local r = coop.remote_extra[id]
    if not (r and r.tg and r.tg:match("^%-?%d+|1|")) then return end
    if coop_life.spec or coop_life.dead or NOW - (coop.tg.kill_at or -100) < 15 or NOW - (coop.level_at or -100) < 10 then return end
    coop.tg.kill_at = NOW
    call_default(tg, "KillPlayer")
    log("Estatuas: " .. tostring(p.name) .. " morreu - o PJ pega voce tambem (morrem juntos e recomecam juntos).")
end
coop.lead = function(st, field_name)
    -- o PC de menor numero que tem este jogo no mapa (voce ou um amigo)
    local best, bd = nil, nil
    for _, p in ipairs(remote.players) do
        local r = coop.remote_extra[p.id]
        if r and r[field_name] and r[field_name] ~= "" and NOW - (r.at or -100) < 3 and p.chapter == CHAPTER and p.level == st.level then
            if not best or p.id < best then best, bd = p.id, r[field_name] end
        end
    end
    return best, bd
end
coop.tctg_update = function(st)
    if NOW - (coop.tctg_at or -100) < 0.2 then return end
    coop.tctg_at = NOW
    -- codigo do trem
    local tc = coop.tc.ctl and valid(coop.tc.ctl) and coop.tc.ctl or nil
    if tc then
        local lid, ld = coop.lead(st, "tc")
        if lid and lid < (remote.my_id or 0) then
            local v, ans = ld:match("^(%-?%d+)|(.*)$")
            local want = {}
            for x in (ans or ""):gmatch("%-?%d+") do want[#want + 1] = tonumber(x) end
            if coop.gs_copy_ints(tc, "CorrectInput", want) then
                log("Codigo do trem: o mesmo codigo do amigo nos dois PCs.")
            end
            v = tonumber(v)
            if v and v >= 0 and coop.tc.var ~= v and NOW - (coop.tc.wrote_at or -100) > 30 then
                coop.tc.wrote_at = NOW
                if coop.tc_save(v) == v then coop.tc.var = v; log("Codigo do trem: papeis do codigo iguais aos do amigo.") end
            end
        end
    end
    -- Estatuas
    local tg = coop.tg.ctl and valid(coop.tg.ctl) and coop.tg.ctl or nil
    if tg then
        local lid, ld = coop.lead(st, "tg")
        if lid and lid < (remote.my_id or 0) then
            OBJ.set(tg, "StateChangeTimer", 99)          -- o sorteio daqui fica parado: quem manda e o amigo
            OBJ.set(tg, "TicksTillStateChange", 9999)
            coop.tg.held = NOW
            local okb, b = OBJ.get(tg, "BlackoutState")
            local cur = (b == true and 1) or (b == false and 0) or tonumber(b) or 0
            local want = tonumber(tostring(ld or ""):match("^%-?%d+") or "") or 0
            if okb and cur ~= want then
                local arg = (type(b) == "boolean") and (want == 1) or want
                call_default(tg, "SetBlackoutState", arg)
                coop_log("tg_lead", "Estatuas: a luz segue a do amigo (os dois no escuro juntos).")
            end
        end
        pcall(coop.tg_pj_follow, st, tg)
        if not (lid and lid < (remote.my_id or 0)) and coop.tg.held and NOW - coop.tg.held < 5 then
            -- o amigo saiu do jogo: o sorteio daqui volta a funcionar
            OBJ.set(tg, "StateChangeTimer", 2)
            local okd, d = OBJ.get(tg, "DefaultTicksTillStateChange")
            if okd and tonumber(d) then OBJ.set(tg, "TicksTillStateChange", d) end
            coop.tg.held = nil
        end
    end
end

-- ---------- 3.9.5: sorteios dos quebra-cabecas do Cap. 5 iguais nos dois PCs (lidos dos arquivos do Cap. 5) ----------
-- Cada PC sorteava sozinho: o codigo do laboratorio (BP_LabCodeManager: FinalCode + os papeis BP_CodePapers), o
-- codigo da porta da memoria (BP_MemoryMachineAlpha), a prateleira/os numeros da oficina (BP_WorkshopPuzzleManager,
-- BP_WorkshopShelf, BP_WorkshopItem), a sequencia da centrifuga (BP_CentrifugePuzzleManager) e onde fica o bau de
-- brinquedos da casa de bonecas (09_Dollhouse_Main move BP_ToyChest e o item para um de 3 lugares). Resultado: o
-- codigo que um via nao abria o teclado do outro. Agora o PC de menor numero manda o que o jogo dele sorteou (os
-- numeros desenhados - CustomPrimitiveData -, os codigos, a ordem e o lugar) e o outro copia e passa o codigo para o
-- proprio teclado (Keypad.SetUnlockCode, o mesmo caminho do jogo).
coop.RM = {
    { cls = "BP_LabCodeManager_C", str = { "FinalCode" }, after = "lab" },
    { cls = "BP_CodePapers_C", cpd = { "CodeMeshA", "CodeMeshB" }, hid = true },
    { cls = "BP_MemoryMachineAlpha_C", str = { "ExitDoorCode", "ExitDoorCodePart1", "ExitDoorCodePart2", "ExitDoorCodePart3",
        "Exit Door Code", "CodeA", "CodeB", "CodeC" }, after = "mma" },
    { cls = "BP_WorkshopPuzzleManager_C", cpd = { "Whiteboard Hint Texts" }, str = { "Solution Code" }, after = "shop" },
    { cls = "BP_WorkshopShelf_C", cpd = { "Shelf ID Card", "Shelf ID Card1", "Shelf ID Card2" } },
    { cls = "BP_WorkshopItem_C", cpd = { "LabelMesh1", "LabelMesh2", "CodeMesh1", "CodeMesh2" } },
    { cls = "BP_CentrifugePuzzleManager_C", ints = { "Index Order" }, obj = { "Active Sequence Manager" }, after = "centri" },
    { cls = "BP_ToyChest_C", pos = true },
    { cls = "BP_Item_C", pos = true, only = { "BP_Item_C_UAID_60CF84D860A7E69E02_1568441844", "BP_Item_C_UAID_60CF84D860A767B902_1758379995",
        "BP_Item_C_UAID_60CF84D860A71BA202_1865681333" } },
}
coop.rm = { recs = {}, order = {}, rr = 0, scan_at = -100, find = {}, applied = {}, actors = {}, at = {} }
coop.rm_str = function(v)
    if type(v) == "string" then return v end
    local ok, t = pcall(function() return v:ToString() end)
    return ok and type(t) == "string" and t or nil
end
coop.rm_cpd = function(comp)
    local out = {}
    pcall(function()
        comp.CustomPrimitiveData.Data:ForEach(function(_, e) out[#out + 1] = tonumber(e:get()) or 0 end)
    end)
    return out
end
coop.rm_num = function(v)
    local s2 = string.format("%.3f", v):gsub("0+$", ""):gsub("%.$", "")
    return s2
end
coop.rm_actors = function(def)
    local list = {}
    for _, a in pairs(find_all(def.cls)) do
        if valid(a) then
            local nm = obj_name(a)
            local ok = true
            if def.only then
                ok = false
                for _, o in ipairs(def.only) do if nm == o then ok = true end end
            end
            if ok then list[#list + 1] = a end
        end
    end
    return list
end
-- o registro de um objeto: os valores na ordem da tabela coop.RM (sem nomes: curto e sem caracteres especiais)
coop.rm_record = function(def, a)
    local f = {}
    for _, cn in ipairs(def.cpd or {}) do
        local okc, comp = OBJ.get(a, cn)
        local vals = {}
        if okc and comp and OBJ.live(comp) then
            for _, v in ipairs(coop.rm_cpd(comp)) do vals[#vals + 1] = coop.rm_num(v) end
        end
        f[#f + 1] = table.concat(vals, "/")
    end
    for _, pn in ipairs(def.str or {}) do
        local okp, v = OBJ.get(a, pn)
        local sv = okp and coop.rm_str(v) or ""
        f[#f + 1] = (sv or ""):gsub("[^%w%-%.]", ""):sub(1, 24)
    end
    for _, pn in ipairs(def.ints or {}) do
        f[#f + 1] = table.concat((coop.gs_ints(a, pn)), ".")
    end
    for _, pn in ipairs(def.obj or {}) do
        local okp, o = OBJ.get(a, pn)
        f[#f + 1] = (okp and o and valid(o)) and obj_name(o):gsub("[^%w_%-]", "") or ""
    end
    if def.hid then
        local okh, h = OBJ.get(a, "bHidden")
        f[#f + 1] = (okh and h == true) and "1" or "0"
    end
    if def.pos then
        -- na mao de alguem ou ja pego: o lugar nao vale
        local okp, par = pcall(function() return a:GetAttachParentActor() end)
        if okp and par and valid(par) then return nil end
        local okh, h = OBJ.get(a, "bHidden")
        if okh and h == true then return nil end
        local x, y, z = actor_pos(a)
        local okr, r = pcall(function() return a:K2_GetActorRotation() end)
        f[#f + 1] = x and string.format("%d.%d.%d.%d", I(x), I(y), I(z), I(okr and r and r.Yaw or 0)) or ""
    end
    return table.concat(f, "|")
end
coop.rm_payload = function(st)
    local R = coop.rm
    if NOW - R.scan_at > 2 then
        R.scan_at = NOW
        R.recs, R.order = {}, {}
        for ci, def in ipairs(coop.RM) do
            for _, a in ipairs(coop.rm_actors(def)) do
                local okr, rec = pcall(coop.rm_record, def, a)
                -- so manda o que o jogo ja sorteou (codigo vazio = ainda nao sorteou)
                if okr and rec and rec:gsub("[|/.0]", "") ~= "" and #rec <= 300 then
                    local k = ci .. "@" .. crc32_hex(obj_name(a))
                    R.recs[k] = rec
                    R.order[#R.order + 1] = k
                end
            end
        end
    end
    if #R.order == 0 then return nil end
    local out, len = {}, 0
    for _ = 1, #R.order do
        R.rr = R.rr % #R.order + 1
        local k = R.order[R.rr]
        local piece = k .. "=" .. R.recs[k]
        if len > 0 and len + #piece > 360 then R.rr = R.rr - 1; break end
        out[#out + 1] = piece
        len = len + #piece + 1
        if len > 360 then break end
    end
    return table.concat(out, "+")
end
coop.rm_find = function(ci, key)
    local R = coop.rm
    local a = R.actors[ci .. "@" .. key]
    if a and valid(a) then return a end
    if NOW - (R.find[ci] or -100) < 2 then return nil end
    R.find[ci] = NOW
    for _, x in ipairs(coop.rm_actors(coop.RM[ci])) do R.actors[ci .. "@" .. crc32_hex(obj_name(x))] = x end
    a = R.actors[ci .. "@" .. key]
    return (a and valid(a)) and a or nil
end
coop.rm_apply = function(def, a, rec)
    local f, i = {}, 0
    for v in (rec .. "|"):gmatch("([^|]*)|") do f[#f + 1] = v end
    local changed = false
    for _, cn in ipairs(def.cpd or {}) do
        i = i + 1
        local okc, comp = OBJ.get(a, cn)
        if okc and comp and OBJ.live(comp) and f[i] and f[i] ~= "" then
            local have = coop.rm_cpd(comp)
            local n = 0
            for v in f[i]:gmatch("[^/]+") do
                n = n + 1
                local want = tonumber(v)
                if want and math.abs((have[n] or -999) - want) > 0.001 then
                    pcall(function() comp:SetCustomPrimitiveDataFloat(n - 1, want) end)
                    changed = true
                end
            end
        end
    end
    local strs = {}
    for _, pn in ipairs(def.str or {}) do
        i = i + 1
        local want = f[i] or ""
        strs[pn] = want
        local okp, v = OBJ.get(a, pn)
        if want ~= "" and okp and (coop.rm_str(v) or "") ~= want then
            OBJ.set(a, pn, want)
            changed = true
        end
    end
    for _, pn in ipairs(def.ints or {}) do
        i = i + 1
        local want = {}
        for x in (f[i] or ""):gmatch("%-?%d+") do want[#want + 1] = tonumber(x) end
        if coop.gs_copy_ints(a, pn, want) then changed = true end
    end
    local objs = {}
    for _, pn in ipairs(def.obj or {}) do
        i = i + 1
        local want = f[i] or ""
        local okp, o = OBJ.get(a, pn)
        local cur = (okp and o and valid(o)) and obj_name(o) or ""
        if want ~= "" and cur:gsub("[^%w_%-]", "") ~= want then
            -- o objeto do amigo e um do mesmo tipo do daqui (mesmo nome no mapa)
            local okcls, ocls = pcall(function() return o:GetClass() end)
            local cn = (okcls and ocls and valid(ocls)) and obj_name(ocls) or nil
            for _, x in pairs(cn and find_all(cn) or {}) do
                if valid(x) and obj_name(x):gsub("[^%w_%-]", "") == want then
                    OBJ.set(a, pn, x); objs[pn] = x; changed = true
                end
            end
        end
    end
    if def.hid then
        i = i + 1
        local okh, h = OBJ.get(a, "bHidden")
        local want = f[i] == "1"
        if f[i] and f[i] ~= "" and okh and (h == true) ~= want then
            pcall(function() a:SetActorHiddenInGame(want) end)
            changed = true
        end
    end
    if def.pos then
        i = i + 1
        local x, y, z, yw = (f[i] or ""):match("^(%-?%d+)%.(%-?%d+)%.(%-?%d+)%.(%-?%d+)$")
        local cx, cy, cz = actor_pos(a)
        local okp, par = pcall(function() return a:GetAttachParentActor() end)
        local attached = okp and par and valid(par)
        if x and cx and not attached and dist3(cx, cy, cz, tonumber(x), tonumber(y), tonumber(z)) > 30 then
            pcall(function()
                a:K2_SetActorLocationAndRotation({ X = tonumber(x), Y = tonumber(y), Z = tonumber(z) }, { Pitch = 0, Yaw = tonumber(yw), Roll = 0 }, false, {}, true)
            end)
            changed = true
        end
    end
    if changed and def.after == "lab" and strs.FinalCode ~= "" then
        local okk, kp = OBJ.get(a, "LockerKeypad")
        if okk and kp and valid(kp) then call_default(kp, "SetUnlockCode", nil, strs.FinalCode) end
    elseif changed and def.after == "mma" and strs.ExitDoorCode ~= "" then
        local okk, kp = OBJ.get(a, "GameplayKeypad")
        if okk and kp and valid(kp) then call_default(kp, "SetUnlockCode", nil, strs.ExitDoorCode) end
        call_default(a, "UpdateMonitor")
    elseif changed and def.after == "shop" and strs["Solution Code"] ~= "" then
        local okk, kp = OBJ.get(a, "Solution Keypad")
        if okk and kp and valid(kp) then call_default(kp, "SetUnlockCode", nil, strs["Solution Code"]) end
    elseif changed and def.after == "centri" and objs["Active Sequence Manager"] then
        call_default(objs["Active Sequence Manager"], "Notify_EnablePuzzleSequence")
    end
    return changed
end
coop.rm_update = function(st)
    if NOW - (coop.rm.upd_at or -100) < 0.25 then return end
    coop.rm.upd_at = NOW
    local lid, ld = coop.lead(st, "rm")
    if not (lid and lid < (remote.my_id or 0)) then return end
    local R = coop.rm
    for piece in ld:gmatch("[^+]+") do
        local ci, key, rec = piece:match("^(%d+)@(%x+)=(.*)$")
        ci = tonumber(ci)
        local def = ci and coop.RM[ci]
        local ak = def and (ci .. "@" .. key)
        if def and (R.applied[ak] ~= rec or NOW - (R.at[ak] or -100) > 5) then
            local a = coop.rm_find(ci, key)
            if a then
                R.applied[ak], R.at[ak] = rec, NOW
                local okA, ch = pcall(coop.rm_apply, def, a, rec)
                if okA and ch then
                    coop_log("rm_" .. def.cls, "Quebra-cabeca (" .. def.cls:gsub("_C$", "") .. "): igual ao do amigo (o mesmo sorteio nos dois PCs).")
                end
            end
        end
    end
end

-- ---------- 3.9.4: Musical Memory (Cap. 2) cooperativo (lido do GameshowController) ----------
-- O jogo sorteia em cada PC as cores dos botoes, a sequencia (CurrentTargetPattern) e o plano das rodadas; cada
-- botao batido chama ButtonSmacked(indice), conferido com a sequencia DAQUELE PC. Por isso um batia e o outro nao
-- contava. Agora: quem passa a linha de largada comeca o jogo dos dois; o PC de menor numero manda as cores,
-- simbolos, sequencia e plano, e o outro copia (os dois veem o mesmo); e toda batida de qualquer um vale nos dois
-- PCs, na ordem (os dois avancam juntos e erram juntos).
coop.gs = { presses = {}, seq = 0, applied = {}, last_str = {} }
coop.gs_ints = function(obj, prop)
    local out = {}
    local okp, arr = OBJ.get(obj, prop)
    if okp and arr then
        pcall(function() arr:ForEach(function(_, e) out[#out + 1] = tonumber(e:get()) or 0 end) end)
    end
    return out, okp and arr or nil
end
coop.gs_buttons = function(ctl)
    local out = {}
    local okp, arr = OBJ.get(ctl, "Buttons")
    if okp and arr then pcall(function() arr:ForEach(function(_, e) out[#out + 1] = e:get() end) end) end
    return out
end
coop.gs_find = function()
    local G = coop.gs
    if G.ctl and valid(G.ctl) then return G.ctl end
    if NOW - (G.find_at or -100) < 2 then return nil end
    G.find_at = NOW
    G.ctl = nil
    for _, c in pairs(find_all("GameshowController_C")) do
        if valid(c) then G.ctl = c break end
    end
    if G.ctl and G.hooked and not (G.hook_cls and valid(G.hook_cls)) then
        -- a classe do controlador foi descarregada e carregada de novo (parte do mapa): os ganchos sumiram
        for _, h in ipairs(G.hooks or {}) do pcall(UnregisterHook, h[1], h[2], h[3]) end
        G.hooks, G.hooked, G.canon_hook = {}, false, false
    end
    if G.ctl and not G.hooked and type(RegisterHook) == "function" then
        local okc, cls = pcall(function() return G.ctl:GetClass() end)
        G.hook_cls = okc and cls or nil
        local fpath = okc and find_function_path(cls, "ButtonSmacked") or nil
        if fpath then
            G.hooks = G.hooks or {}
            -- 4.2.1: o UE4SS chama o gancho de funcao de Blueprint DEPOIS dela (docs do RegisterHook): aqui o jogo ja
            -- conferiu a batida. Vale so a batida que o jogo aceitou (certa ou errada) - batida com o jogo travado
            -- (mostrando a sequencia) o jogo ignora, e o amigo tambem nao deve contar.
            local okh, pre1, post1 = pcall(RegisterHook, fpath, function(ctx, idx)
                if G.applying then return end
                G.local_press_at = NOW                       -- (o progresso vai pelo "onde estou" - ver gs_update)
            end)
            if okh then G.hooks[#G.hooks + 1] = { fpath, pre1, post1 } end
            if okh then G.hooked = true; log("Musical Memory: modo cooperativo ligado (as batidas dos dois valem no jogo dos dois).") end
        end
        -- 4.2.1: logo depois de o jogo pegar a proxima cor (AddOneToPattern) e ANTES de mostrar (DisplayPattern...):
        -- a cor nova vira a mesma nos dois PCs (ver coop.gs_fix_last)
        local fp2 = okc and find_function_path(cls, "AddOneToPattern") or nil
        if fp2 then
            local okh2, pre2, post2 = pcall(RegisterHook, fp2, function(ctx, spec)
                if G.applying then return end
                local oks, sp = pcall(function() return spec:get() end)
                if oks and sp == true then return end          -- cor fixa do jogo (ex.: a violeta da rodada 2)
                local okf, why = pcall(coop.gs_fix_last, G.ctl)
                if not okf then coop_log("gs_fix_err", "Musical Memory: erro ao igualar a cor nova: " .. tostring(why)) end
            end)
            if okh2 then G.canon_hook = true; G.hooks[#G.hooks + 1] = { fp2, pre2, post2 } end
        end
        -- 4.2.1: conta os erros da rodada (o jogo mostra a sequencia de novo depois de um erro): a batida do amigo
        -- so vale na mesma tentativa
        local fp3 = okc and find_function_path(cls, "WrongAnswer") or nil
        if fp3 then
            local okh3, pre3, post3 = pcall(RegisterHook, fp3, function()
                pcall(function()
                    local R, L = coop.gs_state(G.ctl)
                    G.my_wrong = { r = R, l = L, at = NOW }
                    if G.applying then return end
                    -- erro SEU (batida errada ou tempo esgotado): o amigo erra junto
                    G.seq = G.seq + 1
                    G.wrongs = G.wrongs or {}
                    G.wrongs[#G.wrongs + 1] = { s = G.seq, r = R, l = L }
                    while #G.wrongs > 6 do table.remove(G.wrongs, 1) end
                end)
            end)
            if okh3 then G.hooks[#G.hooks + 1] = { fp3, pre3, post3 } end
        end
    end
    return G.ctl
end
-- 4.2.1 (lido do GameshowController do Cap. 2): cada cor nova da sequencia vem de AddOneToPattern, que pega o
-- proximo numero do plano da rodada (RoundGamePlan; 500 = "qualquer botao": sorteia NA HORA) e o jogo mostra logo
-- depois. Os botoes especiais da rodada (ex.: laranja e branco) tambem entram no plano em lugares sorteados. Cada PC
-- sorteava o seu: cada um via uma sequencia. Agora, logo depois de o jogo pegar a cor (antes de mostrar), os dois
-- PCs trocam essa cor pela do MESMO sorteio (semente do jogador de menor numero, rodada e posicao): os especiais
-- caem nas mesmas posicoes e os "qualquer botao" viram o mesmo botao. A 4.2.0 tentava antes de o jogo pegar, mas o
-- UE4SS so chama o gancho de Blueprint DEPOIS da funcao - nao fazia nada.
coop.gs_seed = function()
    local G = coop.gs
    local best_id, best = remote.my_id or 0, G.my_seed
    for id, s in pairs(G.peer_seeds or {}) do
        if s.at and NOW - s.at < 8 and id < best_id then best_id, best = id, s.v end
    end
    return best
end
coop.gs_peer_fresh = function()
    for _, s in pairs(coop.gs.peer_seeds or {}) do if s.at and NOW - s.at < 8 then return true end end
    return false
end
-- escreve um numero numa lista do jogo (TArray) e confere lendo de volta
coop.gs_arr_set = function(obj, prop, i, v)
    local function readback()
        local have = coop.gs_ints(obj, prop)
        return have[i] == v
    end
    local okp, arr = OBJ.get(obj, prop)
    if not (okp and arr) then return false, "sem " .. prop end
    local err
    -- 1) o elemento entregue pelo ForEach (param do UE4SS com :set)
    local ok1, e1 = pcall(function()
        arr:ForEach(function(k, e) if k == i then e:set(v) end end)
    end)
    if not ok1 then err = tostring(e1) end
    if readback() then return true end
    -- 2) indice direto
    local ok2, e2 = pcall(function() arr[i] = v end)
    if not ok2 then err = (err and (err .. " / ") or "") .. tostring(e2) end
    if readback() then return true end
    return false, err or "valor nao mudou"
end
-- o plano igual da rodada (mesmo resultado nos dois PCs para o mesmo jogo)
coop.gs_schedule = function(ctl, round, plan, nb)
    local G = coop.gs
    local spec = {}
    for _, v in ipairs(plan) do if v ~= 500 then spec[#spec + 1] = v end end
    table.sort(spec)
    local key = table.concat({ coop.gs_seed() or 0, round, #plan, nb, table.concat(spec, ".") }, "/")
    G.sched = G.sched or {}
    if G.sched.key == key then return G.sched.out end
    local h = (tonumber(coop.gs_seed()) or 7) % 2147483647
    local function mix(v) h = (h * 31 + (math.floor(v) % 1000003) + 17) % 2147483647 end
    mix(round); mix(#plan); mix(nb)
    for _, v in ipairs(spec) do mix(v) end
    if h == 0 then h = 12345 end
    local function rnd(n)                                 -- 1..n (o mesmo nos dois PCs)
        h = (h * 48271) % 2147483647
        return (h % n) + 1
    end
    local slots, out = {}, {}
    for i = 1, #plan do slots[#slots + 1] = i end
    for _, v in ipairs(spec) do
        local j = rnd(#slots)
        out[slots[j]] = v
        table.remove(slots, j)
    end
    for _, i in ipairs(slots) do out[i] = rnd(nb) - 1 end
    G.sched = { key = key, out = out }
    return out
end
coop.gs_fix_last = function(ctl)
    local G = coop.gs
    if not (ctl and valid(ctl)) then return false end
    if not coop.gs_peer_fresh() then return false end        -- sozinho: o jogo fica como e
    local plan = coop.gs_ints(ctl, "RoundGamePlan")
    local pat = coop.gs_ints(ctl, "CurrentTargetPattern")
    if #plan == 0 or #pat == 0 then return false end
    local okr, round = OBJ.get(ctl, "CurrentRound")
    round = (okr and tonumber(round)) and math.floor(tonumber(round)) or 0
    local need = coop.gs_ints(ctl, "PatternsNeededToProceedPerRound")
    local okc, cpn = OBJ.get(ctl, "CurrentPatternsNeededToProceed")
    local nb = #coop.gs_buttons(ctl)
    if nb == 0 or not (need[round] and okc and tonumber(cpn)) then return false end
    local k = math.floor(need[round] - tonumber(cpn)) + 1      -- posicao no plano que o jogo acabou de usar
    if k < 1 or k > #plan then return false end
    local want = coop.gs_schedule(ctl, round, plan, nb)[k]
    if want == nil or pat[#pat] == want then return true end
    local ok, err = coop.gs_arr_set(ctl, "CurrentTargetPattern", #pat, want)
    if ok then
        coop_log("gs_fix", "Musical Memory: a sequencia e a mesma nos dois PCs (sorteio igual).")
    else
        G.write_fail = true
        coop_log("gs_fix_fail", "Musical Memory: o jogo nao deixou mudar a cor (" .. tostring(err) .. "); as batidas continuam valendo pelo passo.")
    end
    return ok
end
-- estado do jogo agora: rodada, tamanho da sequencia, quantas batidas certas, travado (mostrando)?
coop.gs_state = function(ctl)
    local okr, round = OBJ.get(ctl, "CurrentRound")
    local pat = coop.gs_ints(ctl, "CurrentTargetPattern")
    local prog = coop.gs_ints(ctl, "PlayerPatternProgress")
    local okl, lock = OBJ.get(ctl, "GameLock")
    local okw, won = OBJ.get(ctl, "GameWon")
    return (okr and tonumber(round)) and math.floor(tonumber(round)) or 0, #pat, #prog, okl and lock == true, pat, prog,
        okw and won == true
end
-- posicao no jogo para comparar (ganhou, rodada, tamanho da sequencia, batidas certas)
coop.gs_pos_cmp = function(a, b)
    for i = 1, 4 do
        if (a[i] or 0) ~= (b[i] or 0) then return (a[i] or 0) < (b[i] or 0) and -1 or 1 end
    end
    return 0
end
-- uma batida SUA que o jogo conferiu (gancho depois de ButtonSmacked)
coop.gs_started = function(ctl)
    local oka, a = OBJ.get(ctl, "StartingLineAlreadyTriggered")
    local okb, b = OBJ.get(ctl, "WantsToStartSequence")
    return (oka and a == true) or (okb and b == true)
end
coop.gs_payload = function(st)
    local ctl = coop.gs_find()
    if not ctl then return nil end
    local G = coop.gs
    local started = coop.gs_started(ctl)
    -- 4.2.2: "onde estou" (ganhou.rodada.tamanho.batidas) + os meus erros (seq:rodada:tamanho)
    local R, L, P, _, _, _, won = coop.gs_state(ctl)
    local pr = {}
    for _, w in ipairs(G.wrongs or {}) do pr[#pr + 1] = w.s .. ":" .. w.r .. ":" .. w.l end
    pr = { (started and table.concat({ won and 1 or 0, R, L, P }, ".") or "") .. "/" .. table.concat(pr, ",") }
    local pat, plan, cols, syms = "", "", "", ""
    if started then
        pat = table.concat((coop.gs_ints(ctl, "CurrentTargetPattern")), ".")
        plan = table.concat((coop.gs_ints(ctl, "RoundGamePlan")), ".")
        local cl, sy = {}, {}
        for i, b in ipairs(coop.gs_buttons(ctl)) do
            local okc, c = OBJ.get(b, "CurrentButtonColor")
            local oku, u = OBJ.get(b, "UsingSymbol")
            local oks, sv = OBJ.get(b, "CurrentButtonSymbol")
            cl[i] = (okc and tonumber(c)) and math.floor(tonumber(c)) or -1
            sy[i] = (oku and u == true and oks and tonumber(sv)) and math.floor(tonumber(sv)) or -1
        end
        cols, syms = table.concat(cl, "."), table.concat(sy, ".")
    end
    if not G.my_seed then G.my_seed = math.random(1, 2000000000) end
    if not started then
        -- longe da sala e sem jogo: nao precisa mandar (nem ocupar o pacote)
        local cx, cy, cz = actor_pos(ctl)
        if cx and st and st.x and dist3(cx, cy, cz, st.x, st.y, st.z) > 12000 then return nil end
    end
    return string.format("%d|%s|%s|%s|%s|%s|%d", started and 1 or 0, pr[1], pat, plan, cols, syms, G.my_seed)
end
coop.gs_copy_ints = function(ctl, prop, want)
    local have, arr = coop.gs_ints(ctl, prop)
    if not arr or #have ~= #want or #want == 0 then return false end
    local changed = false
    for i = 1, #want do
        if have[i] ~= want[i] then
            if pcall(function() arr[i] = want[i] end) then changed = true end
        end
    end
    return changed
end
coop.gs_update = function(st)
    local ctl = coop.gs_find()
    if not ctl then return end
    local G = coop.gs
    do
        local R, L, P, lock = coop.gs_state(ctl)
        if G.unlock and NOW >= G.unlock.at then
            -- tira a trava curta (so se o jogo continua no mesmo ponto: ele mesmo trava para mostrar a sequencia)
            if R == G.unlock.r and L == G.unlock.l and P == G.unlock.p and lock then OBJ.set(ctl, "GameLock", false) end
            G.unlock = nil
        end
    end
    local me_started = coop.gs_started(ctl)
    local auth = me_started and remote.my_id or nil
    local data = {}
    for _, p in ipairs(remote.players) do
        local r = coop.remote_extra[p.id]
        if r and r.gs and NOW - (r.at or -100) < 3 and p.chapter == CHAPTER and p.level == st.level then
            local stt, prs, pat, plan, cols, syms, sd = r.gs:match("^([01])|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|?(%d*)$")
            if stt and tonumber(sd) and p.id ~= remote.my_id then
                G.peer_seeds = G.peer_seeds or {}
                G.peer_seeds[p.id] = { v = tonumber(sd), at = NOW }
            end
            if stt then
                data[p.id] = { started = stt == "1", prs = prs, pat = pat, plan = plan, cols = cols, syms = syms, name = p.name }
                if stt == "1" and (not auth or p.id < auth) then auth = p.id end
            end
        end
    end
    local function nums(str)
        local t = {}
        for v in (str or ""):gmatch("%-?%d+") do t[#t + 1] = tonumber(v) end
        return t
    end
    for id, d in pairs(data) do
        -- largada: o amigo comecou o jogo e voce esta na sala: o seu comeca junto (pela linha de largada do jogo)
        if d.started and not me_started and NOW - (G.start_try_at or -100) > 3 then
            -- 4.2.2: antes so comecava se VOCE estivesse a 60 m do controlador do jogo (que fica longe da sala):
            -- o seu jogo nunca comecava junto. Agora: perto do amigo ou da sala.
            local cx, cy, cz = actor_pos(ctl)
            local near = cx and dist3(cx, cy, cz, st.x, st.y, st.z) < 8000
            for _, p in ipairs(remote.players) do
                if p.id == id and p.x and dist3(p.x, p.y, p.z, st.x, st.y, st.z) < 4000 then near = true end
            end
            if near then
                G.start_try_at = NOW
                local fn
                local okc, cls = pcall(function() return ctl:GetClass() end)
                if okc then
                    pcall(function()
                        cls:ForEachFunction(function(f)
                            local n = obj_name(f)
                            if not fn and n:find("StartingLine", 1, true) and n:find("BeginOverlap", 1, true) then fn = n end
                        end)
                    end)
                end
                G.applying = true
                local ok = fn and call_default(ctl, fn, ctl, st.pawn)
                if not ok then ok = call_default(ctl, "StartSequence") end
                G.applying = false
                me_started = coop.gs_started(ctl)
                if me_started then
                    log("Musical Memory: " .. d.name .. " comecou o jogo; o seu comecou junto.")
                    toast("Musical Memory: " .. d.name .. " comecou — joguem juntos!")
                else
                    coop_log("gs_start_fail", "Musical Memory: nao consegui comecar o seu jogo junto (" .. tostring(fn) .. ").")
                end
            end
        end
        -- 4.2.2: o progresso do amigo ("onde estou") e os erros dele
        local pos_s, wr_s = (d.prs or ""):match("^([^/]*)/?(.*)$")
        local fpos = {}
        for x in (pos_s or ""):gmatch("%-?%d+") do fpos[#fpos + 1] = tonumber(x) end
        d.pos = #fpos == 4 and fpos or nil
        d.wr = {}
        for sq, rr, ll in (wr_s or ""):gmatch("(%d+):(%-?%d+):(%-?%d+)") do
            d.wr[#d.wr + 1] = { s = tonumber(sq), r = tonumber(rr), l = tonumber(ll) }
        end
        table.sort(d.wr, function(x, y) return x.s < y.s end)
        if G.applied[id] == nil then
            -- erros de antes de voce chegar nao contam
            local mx = 0
            for _, w in ipairs(d.wr) do mx = math.max(mx, w.s) end
            G.applied[id] = mx
        end
    end
    if me_started then
        local R, L, P, lock, pat, _, won = coop.gs_state(ctl)
        local mine = { won and 1 or 0, R, L, P }
        -- erros do amigo: voce erra junto (a sequencia aparece de novo para os dois, como no jogo)
        for id, d in pairs(data) do
            for _, w in ipairs(d.wr or {}) do
                if w.s > (G.applied[id] or 0) then
                    G.wr_wait = G.wr_wait or {}
                    local wk = id .. ":" .. w.s
                    G.wr_wait[wk] = G.wr_wait[wk] or NOW
                    local mw = G.my_wrong
                    local same_spot = w.r == R and w.l == L
                    if not same_spot or (mw and mw.r == R and mw.l == L and NOW - mw.at < 4) or NOW - G.wr_wait[wk] > 8 then
                        G.applied[id] = w.s                         -- outra hora / voce ja errou junto
                    elseif not lock then
                        G.applied[id] = w.s
                        local nb = math.max(#coop.gs_buttons(ctl), 2)
                        local want = pat[P + 1] or 0
                        G.applying = true
                        call_default(ctl, "ButtonSmacked", (want + 1) % nb)
                        G.applying = false
                        log("Musical Memory: " .. tostring(d.name) .. " errou: a sequencia aparece de novo para os dois.")
                        R, L, P, lock, pat, _, won = coop.gs_state(ctl)
                        mine = { won and 1 or 0, R, L, P }
                    end
                end
            end
        end
        -- o amigo esta na frente: o seu jogo anda junto (batida certa do SEU jogo, uma por vez, quando ele aceita)
        local ahead, who = nil, nil
        for id, d in pairs(data) do
            if d.started and d.pos and coop.gs_pos_cmp(d.pos, mine) > 0 and (not ahead or coop.gs_pos_cmp(d.pos, ahead) > 0) then
                ahead, who = d.pos, d.name
            end
        end
        local want = pat[P + 1]
        if ahead and not lock and want and P < L and NOW - (G.follow_at or -100) > 0.25 then
            G.follow_at = NOW
            G.applying = true
            call_default(ctl, "ButtonSmacked", want)
            G.applying = false
            local R2, L2, P2 = coop.gs_state(ctl)
            if P2 == P + 1 then
                coop_log("gs_follow", "Musical Memory: as batidas de " .. tostring(who) .. " valem aqui (o seu jogo anda junto).")
                -- a SUA batida no mesmo botao logo depois (os dois bateram) nao conta como o proximo passo
                if P2 < L2 then
                    OBJ.set(ctl, "GameLock", true)
                    G.unlock = { at = NOW + 0.4, r = R2, l = L2, p = P2 }
                end
            else
                coop_log("gs_follow_fail", "Musical Memory: a batida do amigo nao entrou no seu jogo (passo " .. P .. ").")
            end
        end
    else
        for id, d in pairs(data) do
            for _, w in ipairs(d.wr or {}) do G.applied[id] = math.max(G.applied[id] or 0, w.s) end
        end
    end
    -- quem manda nas cores/sequencia: o PC de menor numero que esta jogando; os outros copiam
    local d = auth and auth ~= remote.my_id and data[auth] or nil
    if d and d.started and me_started then
        local cols, syms = nums(d.cols), nums(d.syms)
        for i, b in ipairs(coop.gs_buttons(ctl)) do
            local okc, c = OBJ.get(b, "CurrentButtonColor")
            if cols[i] and cols[i] >= 0 and okc and tonumber(c) ~= cols[i] then call_default(b, "SetColor", cols[i]) end
            local oks, sv = OBJ.get(b, "CurrentButtonSymbol")
            if syms[i] and syms[i] >= 0 and oks and tonumber(sv) ~= syms[i] then call_default(b, "SetSymbol", syms[i]) end
        end
        -- 4.2.0: com o sorteio igual nos dois PCs (coop.gs_canon), copiar o plano/sequencia do amigo (que chega
        -- atrasado) estragava: so copia se o gancho do sorteio nao existe neste jogo
        if not G.canon_hook then
            local c1 = coop.gs_copy_ints(ctl, "RoundGamePlan", nums(d.plan))
            local c2 = coop.gs_copy_ints(ctl, "CurrentTargetPattern", nums(d.pat))
            if c1 or c2 then coop_log("gs_copy", "Musical Memory: mesma sequencia do " .. d.name .. " nos dois PCs.") end
        end
    end
end

-- ---------- 4.2.2: a GARRA depois do Musical Memory (Cap. 2, lido do BP_MoveableCrane) ----------
-- A garra anda num trilho: as 4 alavancas (BP_CraneHandle) puxadas com a mao dao velocidade e, a cada quadro, o
-- jogo leva a garra para o ponto mais perto do trilho atual (CurrentSwitchTrack), trocando de trilho nos desvios.
-- Isso e so posicao: o amigo nao via a garra andar, e quando a garra descia (energia) pegava o dinossauro em outro
-- lugar no mundo dele. Agora quem mexeu a garra por ultimo manda: posicao + trilho atual vao para o amigo.
coop.cr = { st = {}, at = -100 }
coop.cr_list = function()
    local C = coop.cr
    if NOW - (C.list_at or -100) > 2 then
        C.list_at = NOW
        C.list = {}
        -- 4.2.7: o Barry (BP_MoveableCart, o carrinho que voce empurra pelos trilhos no Cap. 2) anda do mesmo
        -- jeito que a garra (trilho atual + ponto mais perto dele a cada quadro): antes ia como "caixa" e o jogo
        -- dele puxava de volta para o trilho errado no PC do amigo
        for _, cn in ipairs({ "BP_MoveableCrane_C", "BP_MoveableCart_C" }) do
            local ok, all = pcall(find_all, cn)
            if ok and all then for _, a in pairs(all) do if valid(a) then C.list[#C.list + 1] = a end end end
        end
    end
    return C.list or {}
end
coop.cr_track_name = function(a)
    local okt, t = OBJ.get(a, "CurrentSwitchTrack")
    return (okt and t and valid(t)) and obj_name(t) or ""
end
-- Barry: passando pelas tabuas (UsePushThrough + PushThroughProgress no trilho BarryPushThroughSpline) e o
-- portao final aberto (CanPassThruFinalGate)
coop.cr_ext = function(a)
    local oku, u = OBJ.get(a, "UsePushThrough")
    if not oku or u == nil then return "-" end
    local okp, pr = OBJ.get(a, "PushThroughProgress")
    local okg, g = OBJ.get(a, "CanPassThruFinalGate")
    return string.format("%d.%d.%d", u == true and 1 or 0, math.floor((okp and tonumber(pr) or 0) * 10 + 0.5), (okg and g == true) and 1 or 0)
end
coop.cr_ext_apply = function(a, ext)
    local u, pr, g = (ext or ""):match("^(%d)%.(%-?%d+)%.(%d)$")
    if not u then return end
    OBJ.set(a, "UsePushThrough", u == "1")
    if u == "1" then OBJ.set(a, "PushThroughProgress", tonumber(pr) / 10) end
    if g == "1" then OBJ.set(a, "CanPassThruFinalGate", true) end
end
coop.cr_scan = function(st)
    local C = coop.cr
    for _, a in ipairs(coop.cr_list()) do
        if valid(a) then
            local k = actor_key(a)
            local s = C.st[k] or { moved_at = -1000 }
            C.st[k] = s
            local x, y, z = actor_pos(a)
            if x then
                if s.px and dist3(x, y, z, s.px, s.py, s.pz) > 3 then
                    -- mexeu: foi o mod (posicao do amigo) ou o SEU jogo (voce puxando a alavanca)?
                    if not (s.ax and dist3(x, y, z, s.ax, s.ay, s.az) < 3) then s.moved_at = NOW end
                end
                s.px, s.py, s.pz = x, y, z
            end
        end
    end
end
coop.cr_payload = function(st)
    local out = {}
    for _, a in ipairs(coop.cr_list()) do
        if valid(a) then
            local k = actor_key(a)
            local s = coop.cr.st[k]
            local x, y, z = actor_pos(a)
            if s and x and dist3(x, y, z, st.x, st.y, st.z) < 8000 and s.moved_at > -1000 then
                out[#out + 1] = string.format("%s,%d,%d,%d,%d,%s,%s", k, math.floor(x + 0.5), math.floor(y + 0.5), math.floor(z + 0.5),
                    math.min(9999, math.floor((NOW - s.moved_at) * 10)), coop.cr_ext(a), sanitize(coop.cr_track_name(a), 60))
            end
        end
    end
    if #out == 0 then return nil end
    return table.concat(out, "+")
end
coop.cr_update = function(st)
    local C = coop.cr
    if NOW - C.at < 0.1 then return end
    C.at = NOW
    pcall(coop.cr_scan, st)
    for _, p in ipairs(remote.players) do
        local r = coop.remote_extra[p.id]
        if p.id ~= remote.my_id and r and r.cr and NOW - (r.at or -100) < 3 and p.chapter == CHAPTER and p.level == st.level then
            for piece in r.cr:gmatch("[^+]+") do
                local k, x, y, z, age, ext, tn = piece:match("^(%x+),(%-?%d+),(%-?%d+),(%-?%d+),(%d+),([^,]*),(.*)$")
                x, y, z, age = tonumber(x), tonumber(y), tonumber(z), tonumber(age)
                local s = k and C.st[k]
                if s and x then
                    local mine_age = math.floor((NOW - s.moved_at) * 10)
                    local a
                    for _, c in ipairs(coop.cr_list()) do if valid(c) and actor_key(c) == k then a = c end end
                    -- o amigo mexeu depois de voce: a garra dele manda
                    if a and age < mine_age and not (s.px and dist3(x, y, z, s.px, s.py, s.pz) < 3) then
                        if tn ~= "" and coop.cr_track_name(a) ~= tn then
                            local okt, cur = OBJ.get(a, "CurrentSwitchTrack")
                            local okc, tcls = pcall(function() return cur:GetClass() end)
                            if okt and cur and okc and tcls then
                                local okf, all = pcall(find_all, obj_name(tcls))
                                for _, t in pairs(okf and all or {}) do
                                    if valid(t) and obj_name(t) == tn then OBJ.set(a, "CurrentSwitchTrack", t) break end
                                end
                            end
                        end
                        coop.cr_ext_apply(a, ext)
                        pcall(function() a:K2_SetActorLocation({ X = x, Y = y, Z = z }, false, {}, true) end)
                        OBJ.set(a, "Velocity", { X = 0, Y = 0, Z = 0 })
                        s.ax, s.ay, s.az = x, y, z
                        s.px, s.py, s.pz = x, y, z
                        if obj_name(a):find("Cart", 1, true) then
                            coop_log("cr_" .. k, "Barry: andando junto com o do amigo (posicao e trilho iguais nos dois PCs).")
                        else
                            coop_log("cr_" .. k, "Garra: andando junto com a do amigo (posicao e trilho iguais nos dois PCs).")
                        end
                    end
                end
            end
        end
    end
end

-- ---------- 4.2.11: perseguicao da Mommy - a MESMA Mommy nos dois PCs (lido do MommyGoAlongSpline) ----------
-- Cada pedaco da perseguicao e um MommyGoAlongSpline que o jogo liga (ElectricalInterface -> Move = true) quando o
-- jogador passa por um gatilho; ela anda no trilho somando Progress com a velocidade pela distancia ate o jogador
-- DAQUELE PC. Cada PC ligava o seu pedaco numa hora e a Mommy de cada um ficava num lugar (e o amigo via mais uma,
-- "so a imagem"). Agora: quem ligou o pedaco primeiro manda; no outro PC o mesmo pedaco liga junto e a Mommy fica
-- no mesmo ponto do trilho (Progress). Ela pega quem ela alcancar em cada PC, como no jogo.
coop.mm = { st = {}, at = -100 }
coop.MM_CLS = { "MommyGoAlongSpline_C", "MommyGoAlongSpline_ConveyorAccessRoom_C" }
coop.mm_list = function()
    local M = coop.mm
    if NOW - (M.list_at or -100) > 2 then
        M.list_at = NOW
        M.list = {}
        for _, cn in ipairs(coop.MM_CLS) do
            local ok, all = pcall(find_all, cn)
            if ok and all then for _, a in pairs(all) do if valid(a) then M.list[#M.list + 1] = { a = a, k = actor_key(a) } end end end
        end
    end
    return M.list or {}
end
coop.mm_spline = function(m)
    local okc, sp = OBJ.get(m, "CurrentSpline")
    if not (okc and sp and valid(sp)) then return "" end
    local okw, ow = pcall(function() return sp:GetOwner() end)
    return sanitize((okw and ow and valid(ow)) and obj_name(ow) or obj_name(sp), 50)
end
coop.mm_scan = function()
    for _, o in ipairs(coop.mm_list()) do
        local m = o.a
        if valid(m) then
            local s = coop.mm.st[o.k] or {}
            coop.mm.st[o.k] = s
            local okv, mv = OBJ.get(m, "Move")
            local on = okv and mv == true and not coop_life.loco_off[full_name(m)]
            if on and not s.on then s.on = NOW end
            if not on and s.on then s.on = nil; s.done = true end
            local okp, pr = OBJ.get(m, "Progress")
            s.prog = okp and tonumber(pr) or nil
        end
    end
end
coop.mm_payload = function(st)
    if coop_life.spec or coop_life.dead or coop_life.spec_hold then return nil end
    local out = {}
    for _, o in ipairs(coop.mm_list()) do
        local s = coop.mm.st[o.k]
        if #out < 3 and s and s.on and s.prog and valid(o.a) then
            local oks, sk = OBJ.get(o.a, "DoSeekAndDestroy")
            out[#out + 1] = string.format("%s,%d,%d,%d,%s", o.k, math.floor(s.prog * 10 + 0.5), math.min(9999, math.floor((NOW - s.on) * 10)),
                (oks and sk == true) and 1 or 0, coop.mm_spline(o.a))
        end
    end
    if #out == 0 then return nil end
    return table.concat(out, "+")
end
coop.mm_update = function(st)
    local M = coop.mm
    if NOW - M.at < 0.1 then return end
    M.at = NOW
    pcall(coop.mm_scan)
    if coop_life.spec or coop_life.dead or coop_life.spec_hold then return end
    local byk
    for _, p in ipairs(remote.players) do
        local r = coop.remote_extra[p.id]
        if p.id ~= remote.my_id and r and r.mm and NOW - (r.at or -100) < 3 and p.chapter == CHAPTER and p.level == st.level then
            if not byk then byk = {}; for _, o in ipairs(coop.mm_list()) do byk[o.k] = o end end
            for piece in r.mm:gmatch("[^+]+") do
                local k, pr, age, sk, spn = piece:match("^(%x+),(%-?%d+),(%d+),(%d),(.*)$")
                local o = k and byk[k]
                if o and valid(o.a) then
                    pcall(coop.mm_apply, o, p, tonumber(pr) / 10, tonumber(age), sk == "1", spn)
                end
            end
        end
    end
end
coop.mm_apply = function(o, p, fprog, fage, fseek, fspline)
    local m = o.a
    local s = coop.mm.st[o.k] or {}
    coop.mm.st[o.k] = s
    if not s.on then
        -- o amigo ligou esse pedaco da perseguicao (ha pouco) e o seu ainda nao: liga o seu tambem
        if s.done or fage > 300 or coop_life.loco_off[full_name(m)] then return end
        if NOW - (s.start_try or -100) < 3 then return end
        s.start_try = NOW
        ev.applying = true
        local ok = call_default(m, "ElectricalInterface", true)
        ev.applying = false
        if ok then
            log("Perseguicao da Mommy: o pedaco " .. obj_name(m) .. " comecou junto com o do amigo (a mesma Mommy nos dois PCs).")
        end
        return
    end
    -- quem ligou primeiro manda (empate: o menor numero)
    local mage = math.floor((NOW - s.on) * 10)
    local friend_leads = fage > mage + 5 or (math.abs(fage - mage) <= 5 and p.id < (remote.my_id or 0))
    if not friend_leads or fseek or not s.prog then return end
    local oks, sk = OBJ.get(m, "DoSeekAndDestroy")
    if oks and sk == true then return end
    if fspline ~= "" and fspline ~= "_" and coop.mm_spline(m) ~= fspline then return end
    if math.abs(s.prog - fprog) > 60 and OBJ.set(m, "Progress", fprog) then
        s.prog = fprog
        coop_log("mm_" .. o.k, "Perseguicao da Mommy: a sua Mommy esta no mesmo lugar da do amigo (" .. obj_name(m) .. ").")
    end
end

-- ---------- 4.3.0: SINCRONIZADOR UNIVERSAL (todos os capitulos) ----------
-- Rede de seguranca por baixo de todas as outras sincronias: o mod le (pelo proprio jogo, sem lista) as variaveis
-- simples de cada Blueprint do mapa perto dos jogadores - liga/desliga, numeros, estados (bool, byte/enum, int,
-- float) - e quem mudou uma delas por ultimo manda o valor. No outro PC, se o valor continuar diferente por alguns
-- segundos (as acoes repetidas pelo jogo chegam antes: elas tocam animacao/som), o mod escreve o valor do amigo.
-- Assim o que nenhuma sincronia especifica cobria (estado de puzzle, porta, alavanca, contador, maquina...) fica
-- igual nos dois PCs. Nao mexe em: jogador, camera, monstros/perseguicoes, minijogos com sincronia propria,
-- tempo/velocidade/animacao (o que muda o tempo todo sozinho) e o que depende de ONDE o jogador daquele PC esta.
coop.us = { st = {}, cls = {}, noisy = {}, list = {}, near = {}, byk = {}, at = -100, rr = 1, sp = 1, sent_rr = 1 }
coop.US_CLS_NO = { "_loco", "player", "hud", "widget", "camera", "sequence", "gamemode", "gamestate", "controller", "spawner",
    "emitter", "streaming", "volume", "trigger", "light", "sound", "audio", "music", "ambient", "sky", "fog", "postprocess",
    "reflection", "character", "huggy", "mommy", "monster", "catnap", "dogday", "kissy", "nightmare", "doey", "prototype",
    "bunzobox", "renderer", "tooltip", "checkpoint", "save", "menu", "ui_", "_ui", "deathscreen", "jumpscare", "chase",
    "locomotion", "spline", "conveyorcontrollift", "floordoor", "stateflipper", "rotatingplatform", "furnacedoor",
    "moveablecrane", "moveablecart", "togglegamecontroller", "statuescaterpillar", "statuesdoll", "whack", "gameshow",
    "simonbutton", "wam_", "crane-abledino", "playtestfromhere", "pmp_", "poppymp", "ghost", "mirror", "decal", "particle",
    "niagara", "fx_", "_fx", "vfx", "cable", "rope", "extendo", "pickup", "3ditem", "projectile", "debug",
    -- 4.3.2: roteiros que cada PC roda quando o jogador DAQUELE PC chega (sustos, encontros, diretores de cena)
    "scare", "quest", "director", "encounter", "ambush", "_main_c", "levelscript", "spawn", "_ai", "ai_", "navmesh",
    "foliage", "landscape", "brush", "instanced", "hlod", "worldsettings", "info", "note", "tag", "cutout" }
coop.US_PROP_NO = { "player", "pawn", "character", "camera", "overlap", "inbox", "inbounds", "inside", "insafe", "safezone",
    "near", "distance", "look", "view", "seen", "sees", "tick", "timer", "time", "delta", "alpha", "sound", "audio", "music",
    "volume", "debug", "interp", "lerp", "random", "seed", "speed", "velocity", "accel", "pull", "grab", "hold", "held",
    "attach", "hand", "health", "dead", "death", "kill", "jumpscare", "caught", "chase", "frame", "initd", "isclosed",
    "temp", "k2node", "callfunc", "uber", "pitch", "yaw", "roll", "rotation", "location", "offset", "scale", "rate",
    "intensity", "brightness", "flicker", "blink", "glow", "emissive", "opacity", "fade", "loop", "playing", "anim",
    "montage", "notify", "cooldown", "duration", "progressbar", "spring", "physics", "simulat", "mass", "force", "impulse",
    -- coisas que o jogo de CADA PC faz quando o jogador DAQUELE PC chega perto (cena, susto, porta automatica,
    -- dica na tela): copiar do amigo faria o seu jogo achar que ja aconteceu e nunca tocar
    "trigger", "played", "fired", "entered", "reveal", "intro", "scare", "cutscene", "cinematic", "sequence", "hasbeen",
    "once", "first", "spawn", "tutorial", "hint", "tooltip", "message", "text", "widget", "open", "close", "door",
    "visible", "hidden", "show", "ending", "credits" }
-- so maquinas/puzzles (classes que o jogador opera): as que tem funcoes sincronizadas ou pelo nome
coop.US_CLS_YES = { "lever", "button", "switch", "valve", "puzzle", "panel", "machine", "generator", "breaker", "battery",
    "power", "conduit", "receiver", "sender", "platform", "elevator", "lift", "bridge", "fan", "pipe", "pump", "console",
    "keypad", "code", "lock", "slot", "socket", "gear", "scanner", "station", "terminal", "computer", "cart", "crate",
    "handle", "wheel", "crank", "dial", "counter", "display", "light_switch", "fuse", "circuit", "wire", "cable_box", "toy" }
coop.us_hash = function(s)
    local h = 5381
    for i = 1, #s do h = (h * 33 + s:byte(i)) % 65536 end
    return string.format("%04x", h)
end
-- variaveis simples declaradas nos Blueprints da classe (e dos Blueprints pais)
coop.us_props = function(cls, cname)
    local U = coop.us
    if U.cls[cname] ~= nil then return U.cls[cname] end
    local list, byh = {}, {}
    local c, depth = cls, 0
    while c and valid(c) and depth < 6 do
        local cp = path_of(full_name(c))
        if cp:find("^/Script/") or cp:find("^/Engine/") or cp:sub(1, 1) ~= "/" then break end
        pcall(function()
            c:ForEachProperty(function(pr)
                if #list >= 48 then return end
                local n, t = "?", ""
                pcall(function() n = pr:GetFName():ToString() end)
                pcall(function() t = pr:GetClass():GetFName():ToString() end)
                local kind = (t == "BoolProperty") and "b"
                    or ((t == "FloatProperty" or t == "DoubleProperty") and "f")
                    or ((t == "IntProperty" or t == "ByteProperty" or t == "EnumProperty" or t == "Int64Property") and "i")
                local low = n:lower()
                if kind and n ~= "?" and not lower_has_any(low, coop.US_PROP_NO) then
                    local h = coop.us_hash(n)
                    if not byh[h] then
                        local p = { n = n, k = kind, h = h }
                        list[#list + 1] = p
                        byh[h] = p
                    end
                end
            end)
        end)
        local oks, sup = pcall(function() return c:GetSuperStruct() end)
        c = oks and sup or nil
        depth = depth + 1
    end
    local info = (#list > 0) and { list = list, byh = byh } or false
    U.cls[cname] = info
    return info
end
coop.us_class_ok = function(a)
    local okc, cls = pcall(function() return a:GetClass() end)
    if not (okc and cls and valid(cls)) then return nil end
    local cname = obj_name(cls)
    local U = coop.us
    U.cls_ok = U.cls_ok or {}
    local ok = U.cls_ok[cname]
    if ok == nil then
        local cp = path_of(full_name(cls))
        ok = not lower_has_any(cname:lower(), coop.US_CLS_NO) and cp:sub(1, 1) == "/" and not cp:find("^/Script/")
            and not cp:find("^/Engine/")
        U.cls_ok[cname] = ok
    end
    if not ok then return nil end
    local an = obj_name(a)
    if lower_has_any(an:lower(), coop.US_CLS_NO) then return nil end
    local rt = tonumber(an:match("_C_(%d+)$") or "")
    if rt and rt >= 2000000000 then return nil end           -- criado durante a partida: cada PC tem o seu
    return cls, cname
end
coop.us_refresh = function(st)
    local U = coop.us
    local list, byk = {}, {}
    for _, a in pairs(find_all("Actor")) do
        if valid(a) then
            local cls, cname = coop.us_class_ok(a)
            -- 4.3.2: todos os Blueprints do jogo (menos os da lista de fora); antes so maquinas com funcao sincronizada
            -- ou nome de maquina, e ficava muita coisa de fora
            if cls then
                local info = coop.us_props(cls, cname)
                if info then
                    local k = actor_key(a)
                    if k and not byk[k] then
                        local o = { a = a, k = k, cname = cname, info = info }
                        list[#list + 1] = o
                        byk[k] = o
                    end
                end
            end
        end
    end
    U.list, U.byk = list, byk
    U.list_at = NOW
    -- 4.3.1: o que ele achou neste mapa (no mod.log de cada PC)
    local key = "us_map_" .. tostring(st and st.level) .. "_" .. tostring(#list > 0)
    if not U.logged_map or U.logged_map ~= key then
        U.logged_map = key
        local cn, seen = {}, {}
        for _, o in ipairs(list) do
            if not seen[o.cname] and #cn < 8 then
                seen[o.cname] = true
                local names = {}
                for i, p in ipairs(o.info.list) do if i <= 4 then names[#names + 1] = p.n end end
                cn[#cn + 1] = o.cname .. "(" .. table.concat(names, ",") .. (#o.info.list > 4 and ",..." or "") .. ")"
            end
        end
        log("Sincronizador universal: " .. #list .. " maquinas/puzzles com estado neste mapa" ..
            (#cn > 0 and (": " .. table.concat(cn, " ")) or ""))
    end
end
coop.us_near = function(st)
    local U = coop.us
    local near = {}
    for _, o in ipairs(U.list) do
        if valid(o.a) then
            local x, y, z = actor_pos(o.a)
            if x and dist3(x, y, z, st.x, st.y, st.z) < 7000 then near[#near + 1] = o end
        end
    end
    U.near = near
    U.near_at = NOW
end
coop.us_read = function(a, p, checked)
    local ok, v
    if checked then ok, v = pcall(function() return a[p.n] end)     -- o ator ja foi conferido agora
    else ok, v = OBJ.get(a, p.n) end
    if not ok or v == nil then return nil end
    if p.k == "b" then return (v == true) and 1 or 0 end
    v = tonumber(v)
    if not v or v ~= v or v == math.huge or v == -math.huge then return nil end
    if p.k == "f" then return math.floor(v * 100 + 0.5) / 100 end
    return math.floor(v + 0.5)
end
coop.us_same = function(p, a, b)
    if p.k == "f" then return math.abs(a - b) <= 0.05 + math.abs(b) * 0.001 end
    return a == b
end
-- uma mudanca foi do mod ou de uma acao do amigo repetida aqui (nao e "sua")
coop.us_not_mine = function(o, s)
    if NOW - (s.applied_at or -100) < 2 then return true end
    if NOW - ((ev.touched or {})[o.k] or -100) < 1.5 then return true end
    if NOW - (coop.level_at or -100) < 8 then return true end      -- o mapa acabou de carregar (o jogo arrumando)
    return false
end
coop.us_scan = function()
    local U = coop.us
    local n = #U.near
    if n == 0 then return end
    local budget = math.min(n, 15)
    for _ = 1, budget do
        if U.sp > n then U.sp = 1 end
        local o = U.near[U.sp]
        U.sp = U.sp + 1
        if o and OBJ.live(o.a) then
            local S = U.st[o.k] or {}
            U.st[o.k] = S
            for _, p in ipairs(o.info.list) do
                local v = coop.us_read(o.a, p, true)
                if v then
                    local s = S[p.h]
                    if not s then
                        s = { v = v, moved_at = -1000 }
                        S[p.h] = s
                    elseif not coop.us_same(p, v, s.v) then
                        local nk = o.cname .. "." .. p.h
                        if s.av and coop.us_same(p, v, s.av) then
                            -- e o valor que o mod escreveu
                        elseif not coop.us_not_mine(o, s) then
                            s.moved_at = NOW
                            U.n_own = (U.n_own or 0) + 1
                            -- muda sozinho o tempo todo (contador, animacao): nao sincroniza
                            local ns = U.noisy[nk] or { n = 0, t0 = NOW }
                            if NOW - ns.t0 > 10 then ns.n, ns.t0 = 0, NOW end
                            ns.n = ns.n + 1
                            if ns.n > 10 and not ns.off then
                                ns.off = NOW
                                coop_log("us_noisy_" .. nk, "Sincronizador universal: " .. o.cname .. "." .. p.n .. " muda sozinho o tempo todo - fica de fora.")
                            end
                            U.noisy[nk] = ns
                        end
                        s.v, s.changed_at = v, NOW
                    end
                end
            end
        end
    end
end
coop.us_fmt = function(v)
    if v == math.floor(v) then return tostring(math.floor(v)) end
    return string.format("%.2f", v)
end
coop.us_payload = function(st, room)
    room = room or 360
    local U = coop.us
    if coop_life.spec or coop_life.dead or coop_life.spec_hold then return nil end
    local fresh, old = {}, {}
    for _, o in ipairs(U.near) do
        local S = U.st[o.k]
        if S and valid(o.a) then
            for _, p in ipairs(o.info.list) do
                local s = S[p.h]
                local ns = U.noisy[o.cname .. "." .. p.h]
                if s and s.moved_at > -1000 and not (ns and ns.off) then
                    local age = math.min(9999, math.floor((NOW - s.moved_at) * 10))
                    local piece = o.k .. "." .. p.h .. "=" .. coop.us_fmt(s.v) .. "." .. age
                    if age < 60 then fresh[#fresh + 1] = piece else old[#old + 1] = piece end
                end
            end
        end
    end
    if #fresh == 0 and #old == 0 then return nil end
    local out, len = {}, 0
    for _, pc in ipairs(fresh) do
        if len + #pc + 1 > room then break end
        out[#out + 1] = pc; len = len + #pc + 1
    end
    -- os mais antigos vao em rodizio (o amigo que recarregou/chegou depois tambem recebe)
    if #old > 0 then
        for _ = 1, #old do
            if U.sent_rr > #old then U.sent_rr = 1 end
            local pc = old[U.sent_rr]
            if len + #pc + 1 > room then break end
            out[#out + 1] = pc; len = len + #pc + 1
            U.sent_rr = U.sent_rr + 1
        end
    end
    if #out == 0 then return nil end
    U.n_sent = (U.n_sent or 0) + #out
    return table.concat(out, "+")
end
coop.us_apply = function(o, p, v, age, from)
    local U = coop.us
    local nk = o.cname .. "." .. p.h
    local ns = U.noisy[nk]
    if ns and ns.off then return false end
    local S = U.st[o.k] or {}
    U.st[o.k] = S
    local s = S[p.h]
    local cur = coop.us_read(o.a, p)
    if cur == nil then return false end
    if not s then s = { v = cur, moved_at = -1000 }; S[p.h] = s end
    if coop.us_same(p, cur, v) then s.mis_at = nil; return false end
    -- voce mexeu nisso depois do amigo: o seu manda
    local mine_age = math.floor((NOW - s.moved_at) * 10)
    if age >= mine_age or (age + 5 >= mine_age and (remote.my_id or 0) < from) then return false end
    -- espera o valor do amigo assentar e a acao dele (com animacao/som) chegar antes
    if age < 25 then return false end
    if NOW - ((ev.touched or {})[o.k] or -100) < 3 then return false end
    s.mis_at = s.mis_at or NOW
    if NOW - s.mis_at < 2.5 then return false end
    local w = (p.k == "b") and (v ~= 0) or v
    if not OBJ.set(o.a, p.n, w) then return false end
    s.av, s.v, s.applied_at, s.mis_at = v, v, NOW, nil
    U.applied = (U.applied or 0) + 1
    coop_log("us_ap_" .. nk, "Sincronizador universal: " .. obj_name(o.a) .. "." .. p.n .. " = " .. coop.us_fmt(v) .. " (igual ao amigo).")
    return true
end
-- 4.3.2: as cenas que o amigo viu enquanto voce assistia/estava morto nao tocavam aqui; o que elas mudam no mapa
-- (parede quebrada, porta, objetos, o Huggy em outro lugar) ficava diferente para sempre. Ao voltar a jogar, o
-- fim de cada uma e aplicado (GoToEndAndStop do proprio jogo) sem tocar a cena.
coop.seq_catchup_update = function(st)
    if not coop.seq_catchup or not coop.seq_catchup_at or NOW < coop.seq_catchup_at then return end
    if coop_life.spec or coop_life.dead or coop_life.spec_hold or coop_life.ev_held then return end
    local n = 0
    for k, a in pairs(coop.seq_catchup) do
        if n >= 4 then return end
        n = n + 1
        coop.seq_catchup[k] = nil
        if valid(a) then
            local okp, pl = pcall(function() return a.SequencePlayer:IsPlaying() end)
            if not (okp and pl == true) then
                ev.applying = true
                local ok = pcall(function() a.SequencePlayer:GoToEndAndStop() end)
                ev.applying = false
                if ok then log("Cena que o amigo viu enquanto voce assistia: o fim dela foi aplicado aqui (" .. obj_name(a) .. ").") end
            end
        end
    end
    if next(coop.seq_catchup) == nil then coop.seq_catchup, coop.seq_catchup_at = nil, nil end
end
coop.us_update = function(st)
    pcall(coop.seq_catchup_update, st)
    if cfg.UniversalSync == false then return end
    local U = coop.us
    if (NOW - (U.list_at or -100) > 30 or #U.list == 0 and NOW - (U.list_at or -100) > 5) and heavy_due("us_list", 5) then
        pcall(coop.us_refresh, st)
        pcall(coop.us_near, st)
    elseif NOW - (U.near_at or -100) > 3 then
        pcall(coop.us_near, st)
    end
    if NOW - U.at < 0.25 then return end
    U.at = NOW
    pcall(coop.us_scan)
    if NOW - (U.stat_at or 0) > 60 then
        U.stat_at = NOW
        if (U.n_own or 0) + (U.n_sent or 0) + (U.applied or 0) + (U.n_recv or 0) > 0 then
            log(string.format("Sincronizador universal (ultimo minuto): %d por perto, %d mudancas suas, %d valores enviados, %d recebidos, %d copiados do amigo%s",
                #U.near, U.n_own or 0, U.n_sent or 0, U.n_recv or 0, U.applied or 0, (U.no_room or 0) > 0 and (", " .. U.no_room .. " vezes sem espaco no pacote") or ""))
        end
        U.n_own, U.n_sent, U.applied, U.n_recv, U.no_room = 0, 0, 0, 0, 0
    end
    if coop_life.spec or coop_life.dead or coop_life.spec_hold then return end
    local budget = 8
    for _, pl in ipairs(remote.players) do
        local r = coop.remote_extra[pl.id]
        if pl.id ~= remote.my_id and r and r.us and NOW - (r.at or -100) < 3 and pl.chapter == CHAPTER and pl.level == st.level then
            for piece in r.us:gmatch("[^+]+") do
                U.n_recv = (U.n_recv or 0) + 1
                if budget <= 0 then return end
                local k, h, v, age = piece:match("^(%x+)%.(%x+)=(%-?[%d%.]+)%.(%d+)$")
                local o = k and U.byk[k]
                local p = o and o.info.byh[h]
                if p and valid(o.a) then
                    local okp, did = pcall(coop.us_apply, o, p, tonumber(v), tonumber(age), pl.id)
                    if okp and did then budget = budget - 1 end
                end
            end
        end
    end
end

-- ---------- 4.3.3 (lido do Machine_Puzzle_Bridge_One do Cap. 1): as pontes da fabrica que se baixa puxando ----------
-- Puxar a ponte com a mao (segurando 0,2 s) toca a animacao da ponte caindo (SkeletalMesh.Play) e apaga o ponto de
-- agarrar (ExtendoGrab_Component/Hand_SnapPoint). Tudo dentro do evento da mao: nada ia para o amigo e no PC dele a
-- ponte continuava levantada (nao dava para passar). Agora a ponte baixa nos dois.
coop.br = { st = {}, at = -100 }
coop.br_list = function()
    local B = coop.br
    if NOW - (B.list_at or -100) > 5 then
        B.list_at = NOW
        B.list = {}
        for _, cn in ipairs({ "Machine_Puzzle_Bridge_One_C", "Machine_Puzzle_Bridge_Two_C", "Machine_Puzzle_Bridge_Three_C",
            "Machine_Puzzle_Bridge_C", "BreakerDoorBP_C", "BP_PullLever_C", "GarageLever_C", "BendPipe_C" }) do
            for _, a in pairs(find_all(cn)) do
                if valid(a) then
                    local kind = (cn == "BreakerDoorBP_C" and "door") or ((cn == "BP_PullLever_C" or cn == "GarageLever_C") and "lever")
                        or (cn == "BendPipe_C" and "pipe") or "bridge"
                    B.list[#B.list + 1] = { a = a, k = actor_key(a), door = (kind == "door"), kind = kind }
                end
            end
        end
    end
    return B.list or {}
end
-- 4.3.5 (lido do BP_PullLever e GarageLever do Cap. 2): a alavanca puxada fica baixada (as que nao voltam sozinhas)
-- so no PC de quem puxou: no amigo so o RunAll chegava, a alavanca ficava em cima e dava para puxar de novo.
-- ForcePullDown e o caminho do proprio jogo para baixar sem rodar o RunAll outra vez.
-- Cano de tinta dobrado com a mao (BendPipe, sala dos moldes): idem; FullyPulled/HasPipe + UpdateRotation.
coop.br_held = function(a)
    local okg, g = OBJ.get(a, "ExtendoGrab_Component")
    if not (okg and g and OBJ.live(g)) then return false end
    local okh, h = OBJ.get(g, "Attached Extendo Hand")
    return okh and h ~= nil and OBJ.live(h) and true or false
end
coop.br_lever_down = function(a)
    local okp, par = pcall(function() return a:GetParentActor() end)
    if okp and par and valid(par) then return false end       -- alavanca de uma maquina (elevador...): tem sincronia propria
    local ok1, ar = OBJ.get(a, "AutoReset")
    local ok2, ars = OBJ.get(a, "AutoResets")
    if (ok1 and ar == true) or (ok2 and ars == true) then return false end
    local okd, down = OBJ.get(a, "PulledState")
    if not (okd and down == true) then return false end
    local oku, used = OBJ.get(a, "HasBeenUsed")
    local okr, ran = OBJ.get(a, "HasRunAll")
    local okf, forced = OBJ.get(a, "ForcePulledDown")
    return (oku and used == true) or (okr and ran == true) or (okf and forced == true)
end
coop.br_state = function(o)
    local a = o.a
    if o.kind == "lever" then return coop.br_lever_down(a) and not coop.br_held(a) end
    if o.kind == "pipe" then
        local okf, f = OBJ.get(a, "FullyPulled")
        return okf and f == true and not coop.br_held(a)
    end
    return coop.br_down(a)
end
coop.br_is_down = function(o)
    if o.kind == "lever" then local okd, d = OBJ.get(o.a, "PulledState"); return okd and d == true end
    if o.kind == "pipe" then local okf, f = OBJ.get(o.a, "FullyPulled"); return okf and f == true end
    return coop.br_down(o.a)
end
coop.br_down = function(a)
    -- 4.3.4 (lido do BreakerDoorBP do Cap. 1): a tampa do quadro de energia arrancada com a mao vira objeto solto
    -- (SetSimulatePhysics) so no PC de quem puxou
    local okd, d = OBJ.get(a, "BreakerDoor")
    if okd and d and OBJ.live(d) then
        local okp, ph = pcall(function() return d:IsSimulatingPhysics() end)
        return okp and ph == true
    end
    local okg, g = OBJ.get(a, "ExtendoGrab_Component")
    return not (okg and g and OBJ.live(g))
end
coop.br_payload = function()
    local out = {}
    local B = coop.br
    B.since = B.since or {}
    for _, o in ipairs(coop.br_list()) do
        if valid(o.a) and coop.br_state(o) then
            -- alavanca/cano: so depois de 2 s parado la embaixo (soltou a mao, nao voltou sozinho)
            if o.kind == "lever" or o.kind == "pipe" then
                B.since[o.k] = B.since[o.k] or NOW
                if NOW - B.since[o.k] >= 2 then out[#out + 1] = o.k end
            else
                out[#out + 1] = o.k
            end
        elseif o.k then
            B.since[o.k] = nil
        end
    end
    if #out == 0 then return nil end
    return table.concat(out, "+")
end
coop.br_update = function(st)
    local B = coop.br
    if NOW - B.at < 0.5 then return end
    B.at = NOW
    local byk
    for _, p in ipairs(remote.players) do
        local r = coop.remote_extra[p.id]
        if p.id ~= remote.my_id and r and r.br and NOW - (r.at or -100) < 3 and p.chapter == CHAPTER and p.level == st.level then
            if not byk then byk = {}; for _, o in ipairs(coop.br_list()) do byk[o.k] = o end end
            for k in r.br:gmatch("[^+]+") do
                local o = byk[k]
                if o and valid(o.a) and not coop.br_is_down(o) and not B.st[k] then
                    B.st[k] = NOW
                    local a = o.a
                    if o.kind == "lever" then
                        ev.applying = true
                        pcall(function() a:ForcePullDown() end)
                        ev.applying = false
                        log("Alavanca: o amigo puxou " .. obj_name(a) .. " - baixou aqui tambem.")
                    elseif o.kind == "pipe" then
                        OBJ.set(a, "FullyPulled", true)
                        OBJ.set(a, "HasPipe", true)
                        OBJ.set(a, "PullAmount", 1)
                        pcall(function() a:UpdateRotation() end)
                        log("Cano de tinta: o amigo dobrou " .. obj_name(a) .. " - dobrou aqui tambem.")
                    elseif o.door then
                        local okd, d = OBJ.get(a, "BreakerDoor")
                        if okd and d then
                            pcall(function() d:SetVisibility(false, false) end)
                            pcall(function() d:SetCollisionEnabled(0) end)
                        end
                        -- 4.5.0 (lido do BreakerDoorBP): no jogo a tampa arrancada vira a do BreakerDoorBP_Physics
                        -- (aparece, ganha colisao e cai solta). Antes ela so sumia no amigo.
                        local fell = false
                        for _, ph in pairs(find_all("BreakerDoorBP_Physics_C")) do
                            local okp, pd = OBJ.get(ph, "BreakerDoor")
                            if okp and pd and OBJ.live(pd) then
                                pcall(function() pd:SetVisibility(true, false) end)
                                pcall(function() pd:SetCollisionEnabled(2) end)
                                pcall(function() pd:SetCollisionResponseToChannel(14, 1) end)
                                fell = pcall(function() pd:SetSimulatePhysics(true) end) or fell
                            end
                        end
                        log("Quadro de energia: o amigo arrancou a tampa (" .. obj_name(a) .. ") - " ..
                            (fell and "caiu aqui tambem." or "sumiu aqui tambem."))
                    else
                    pcall(function() a.SkeletalMesh:Play(false) end)
                    for _, cn in ipairs({ "ExtendoGrab_Component", "Hand_SnapPoint" }) do
                        local okc, c = OBJ.get(a, cn)
                        if okc and c and OBJ.live(c) then pcall(function() c:K2_DestroyComponent(a) end) end
                    end
                    log("Ponte da fabrica: o amigo baixou " .. obj_name(a) .. " - baixou aqui tambem.")
                    end
                end
            end
        end
    end
end

-- ---------- 4.2.7: o VALOR que o jogo usa para mexer as coisas do Cap. 2 (lido dos arquivos do jogo) ----------
-- Porta do chao das Estatuas (BP_FloorDoor): depois de quebrar (Break -> DoBreak), cada quadro o jogo soma a
-- forca das duas maos puxando em CurrentPosition e leva a porta ate la: so abria no PC de quem puxava.
-- Elevador dos brinquedos do Bunzo (BP_ConveyorControlLift): as alavancas ligam PowerUp/PowerDown e o jogo so sobe
-- a altura (CurrentHeight) se o jogador DAQUELE PC estiver dentro do elevador: no amigo o elevador ficava parado.
-- Desvios das esteiras (StateFlipper: CurrentlyOn) e pontes que giram (RotatingPlatform: TargetRotation): se uma
-- chamada do amigo se perdesse ou dobrasse, cada PC ficava com o desvio/a ponte de um jeito. Agora quem mexeu por
-- ultimo manda o valor; o outro PC copia pelo caminho do jogo (a porta: o maior valor - ela so abre).
coop.VS = {
    { cls = "BP_FloorDoor_C", prop = "CurrentPosition", mode = "max", need = "DoBreak", sc = 10, tol = 20,
        msg = "Porta do chao das Estatuas: abrindo junto com a do amigo." },
    { cls = "BP_ConveyorControlLift_C", prop = "CurrentHeight", mode = "last", sc = 10, tol = 20, lift = true,
        msg = "Elevador dos brinquedos do Bunzo: na mesma altura do elevador do amigo." },
    { cls = "StateFlipper_C", prop = "CurrentlyOn", mode = "last", kind = "bool", evd = true, apply = "ElectricalInterface",
        msg = "Esteiras do Bunzo: o desvio ficou do mesmo lado do desvio do amigo." },
    { cls = "RotatingPlatform_C", prop = "TargetRotation", mode = "last", sc = 1, tol = 2, evd = true, apply = "rotate",
        msg = "Ponte que gira (Bunzo): na mesma posicao da ponte do amigo." },
    -- 4.2.10 (lido do BP_FurnaceDoor): a porta da fornalha que voce abre puxando com a mao: o angulo (CurrentAngle)
    -- so mudava no PC de quem puxava
    { cls = "BP_FurnaceDoor_C", prop = "CurrentAngle", mode = "last", sc = 10, tol = 20, settle = 1.5, zero = { "CurrentSpeed" },
        msg = "Porta da fornalha: aberta igual a do amigo." },
}
coop.vs = { st = {}, at = -100 }
coop.vs_list = function()
    local V = coop.vs
    if NOW - (V.list_at or -100) > 2 then
        V.list_at = NOW
        V.list = {}
        for i, sp in ipairs(coop.VS) do
            local ok, all = pcall(find_all, sp.cls)
            if ok and all then
                for _, a in pairs(all) do if valid(a) then V.list[#V.list + 1] = { a = a, i = i, k = actor_key(a) } end end
            end
        end
    end
    return V.list or {}
end
coop.vs_get = function(a, sp)
    local ok, v = OBJ.get(a, sp.prop)
    if not ok or v == nil then return nil end
    if sp.kind == "bool" then return v == true and 1 or 0 end
    v = tonumber(v)
    if not v then return nil end
    return math.floor(v * (sp.sc or 1) + 0.5)
end
-- diferenca entre dois valores (ponte que gira: 0 e 360 sao a mesma posicao)
coop.vs_diff = function(sp, v, mine)
    if sp.apply == "rotate" then
        local full = 360 * (sp.sc or 1)
        local d = (v - mine) % full
        return d, math.min(d, full - d)
    end
    return v - mine, math.abs(v - mine)
end
coop.vs_scan = function()
    local V = coop.vs
    for _, o in ipairs(coop.vs_list()) do
        if valid(o.a) then
            local sp = coop.VS[o.i]
            local v = coop.vs_get(o.a, sp)
            local s = V.st[o.k] or { moved_at = -1000 }
            V.st[o.k] = s
            if v then
                -- elevador: alavanca de subir/descer puxada AQUI (nao a que o mod copiou do amigo)
                local mirrored = false
                if sp.lift then
                    s.fl = coop.vs_lift_flags(o.a)
                    if s.fl ~= 0 and s.fl ~= (s.fl_set or 0) then
                        if s.fl_local ~= s.fl then log("Elevador dos brinquedos: alavanca puxada aqui (" .. s.fl .. "), altura " .. v / 10) end
                        s.moved_at = NOW
                    end
                    mirrored = s.fl ~= 0 and s.fl == s.fl_set
                    s.fl_local = s.fl
                end
                if s.pv and v ~= s.pv then
                    -- mudou pelo mod (valor do amigo) ou por uma acao do amigo repetida aqui: nao e "seu"
                    local by_mod = s.av and select(2, coop.vs_diff(sp, v, s.av)) <= (sp.tol or 0)
                    local by_ev = sp.evd and NOW - (ev.last_applied_at or -100) < 1.5
                    local by_settle = sp.settle and NOW - (s.applied_at or -100) < sp.settle
                    if not by_mod and not by_ev and not mirrored and not by_settle then s.moved_at = NOW end
                    s.changed_at = NOW
                end
                s.pv = v
            end
        end
    end
end
coop.vs_payload = function(st)
    local out = {}
    for _, o in ipairs(coop.vs_list()) do
        local s = coop.vs.st[o.k]
        local sp = coop.VS[o.i]
        if #out < 16 and s and s.pv and valid(o.a) and (s.moved_at > -1000 or (sp.mode == "max" and s.pv > 0)) then
            local x, y, z = actor_pos(o.a)
            if x and dist3(x, y, z, st.x, st.y, st.z) < 8000 then
                out[#out + 1] = string.format("%s,%d,%d", o.k, s.pv, math.min(9999, math.floor((NOW - s.moved_at) * 10))) ..
                    (sp.lift and ("," .. (s.fl or 0)) or "")
            end
        end
    end
    if #out == 0 then return nil end
    return table.concat(out, "+")
end
coop.vs_apply_one = function(o, s, v, age)
    local sp = coop.VS[o.i]
    local mine = s.pv
    local d, ad = coop.vs_diff(sp, v, mine)
    if ad <= (sp.tol or 0) then s.mis_at = nil return end
    if sp.mode == "max" then
        if v <= mine then return end
        if sp.need then
            local okn, nv = OBJ.get(o.a, sp.need)
            if not (okn and nv == true) then return end
        end
    else
        local mine_age = math.floor((NOW - s.moved_at) * 10)
        if age >= mine_age then return end          -- voce mexeu depois do amigo: o seu manda
        if sp.evd then
            -- estado que muda por acao (botao): espera a acao do amigo chegar e o estado assentar
            if age < 10 then return end
            s.mis_at = s.mis_at or NOW
            if NOW - s.mis_at < 2 or NOW - (s.changed_at or -100) < 2 then return end
        end
    end
    s.mis_at = nil
    local ok = false
    if sp.apply == "ElectricalInterface" then
        ev.applying = true
        ok = call_default(o.a, "ElectricalInterface", false)
        ev.applying = false
        s.av = v
    elseif sp.apply == "rotate" then
        local okm, mv = OBJ.get(o.a, "Moving?")
        if okm and mv == true then return end
        ev.applying = true
        ok = call_default(o.a, "AddTargetRotation", d / (sp.sc or 1))
        ev.applying = false
        s.av = mine + d
    else
        ok = OBJ.set(o.a, sp.prop, v / (sp.sc or 1))
        for _, zp in ipairs(sp.zero or {}) do OBJ.set(o.a, zp, 0) end
        s.av = v
        s.applied_at = NOW
    end
    if ok then coop_log("vs_" .. o.k, sp.msg) end
end
-- Elevador dos brinquedos (lido do BP_ConveyorControlLift): as alavancas ligam PowerUp/PowerDown (BndEvt ...
-- OnActivation/OnDetach) e a cada quadro o jogo soma a altura (CurrentHeight) SO se o jogador daquele PC estiver
-- dentro do elevador (PlayerInBoundsBox). Agora: as alavancas de quem mexeu por ultimo ficam iguais aqui (o seu
-- jogo sobe o elevador junto, liso, com voce em cima) e a altura e corrigida pela do amigo.
coop.LIFT_EV = {
    up_on = "BndEvt__BP_ConveyorControlLift_PowerUpLever_K2Node_ComponentBoundEvent_3_OnActivation__DelegateSignature",
    down_on = "BndEvt__BP_ConveyorControlLift_PowerDownLever_K2Node_ComponentBoundEvent_4_OnActivation__DelegateSignature",
    up_off = "BndEvt__BP_ConveyorControlLift_PowerUpLever_K2Node_ComponentBoundEvent_5_OnDetach__DelegateSignature",
    down_off = "BndEvt__BP_ConveyorControlLift_PowerDownLever_K2Node_ComponentBoundEvent_6_OnDetach__DelegateSignature",
}
coop.vs_lift_flags = function(a)
    local oku, u = OBJ.get(a, "PowerUp")
    local okd, d = OBJ.get(a, "PowerDown")
    return ((oku and u == true) and 1 or 0) + ((okd and d == true) and 2 or 0)
end
coop.vs_lift_set = function(a, want)
    local E = coop.LIFT_EV
    ev.applying = true
    for _, b in ipairs({ { 1, "PowerUp", "up_on", "up_off" }, { 2, "PowerDown", "down_on", "down_off" } }) do
        local cur = coop.vs_lift_flags(a)
        local w, c = (want & b[1]) ~= 0, (cur & b[1]) ~= 0
        if w ~= c then
            call_default(a, w and E[b[3]] or E[b[4]])          -- o caminho do jogo (seta, som)
            if ((coop.vs_lift_flags(a) & b[1]) ~= 0) ~= w then OBJ.set(a, b[2], w) end
        end
    end
    ev.applying = false
end
coop.vs_apply_lift = function(o, s, v, age, fl)
    local sp = coop.VS[o.i]
    local mine_age = math.floor((NOW - s.moved_at) * 10)
    if age >= mine_age then                         -- voce mexeu depois do amigo: o seu manda
        if v ~= s.pv and NOW - (s.why_at or -100) > 10 then
            s.why_at = NOW
            log(string.format("Elevador dos brinquedos: o seu manda (voce mexeu ha %.1f s, o amigo ha %.1f s): aqui %.1f, amigo %.1f",
                mine_age / 10, age / 10, s.pv / 10, v / 10))
        end
        return
    end
    if (s.fl_set or 0) ~= fl or coop.vs_lift_flags(o.a) ~= fl then
        coop.vs_lift_set(o.a, fl)
        if (s.fl_set or 0) ~= fl then
            log("Elevador dos brinquedos: alavancas iguais as do amigo (" .. fl .. "), altura dele " .. v / 10 .. ", aqui " .. s.pv / 10)
        end
        s.fl_set = fl
        s.fl, s.fl_local = fl, fl
    end
    local _, ad = coop.vs_diff(sp, v, s.pv)
    -- subindo/descendo com voce dentro: o seu jogo anda junto, so corrige se ficar longe; parado ou voce fora
    -- do elevador: fica na altura do amigo
    local okb, inb = OBJ.get(o.a, "PlayerInBoundsBox")
    local tol = (fl ~= 0 and okb and inb == true) and 400 or (sp.tol or 0)
    if ad > tol then
        if OBJ.set(o.a, sp.prop, v / (sp.sc or 1)) then
            s.av, s.pv = v, v
            coop_log("vs_" .. o.k, sp.msg)
        end
    end
end
coop.vs_update = function(st)
    local V = coop.vs
    if NOW - V.at < 0.1 then return end
    V.at = NOW
    pcall(coop.vs_scan)
    local byk
    for _, p in ipairs(remote.players) do
        local r = coop.remote_extra[p.id]
        if p.id ~= remote.my_id and r and r.vs and NOW - (r.at or -100) < 3 and p.chapter == CHAPTER and p.level == st.level then
            if not byk then
                byk = {}
                for _, o in ipairs(coop.vs_list()) do byk[o.k] = o end
            end
            for piece in r.vs:gmatch("[^+]+") do
                local k, v, age, fl = piece:match("^(%x+),(%-?%d+),(%d+),?(%d*)$")
                v, age = tonumber(v), tonumber(age)
                local o = k and byk[k]
                local s = o and V.st[k]
                if o and s and s.pv and v and valid(o.a) then
                    if coop.VS[o.i].lift then
                        local okl, el = pcall(coop.vs_apply_lift, o, s, v, age, tonumber(fl) or 0)
                        if not okl then coop_log("vs_err", "Elevador dos brinquedos: erro " .. tostring(el)) end
                    else
                        pcall(coop.vs_apply_one, o, s, v, age)
                    end
                end
            end
        end
    end
end

-- ---------- 4.2.3: Whack-a-Wuggy cooperativo (Cap. 2, lido do Whack-A-Mole_Controller e do WAM_HuggySpawnPoint) ----------
-- Cada PC sorteava ONDE e QUANDO cada Huggy sai do buraco (Spawn Huggy Zone -> Appear). Um Huggy que sai e nao
-- leva tapa a tempo ataca o jogador daquele PC (Attack -> DeathScreenUI). So os pontos (Add Hit) eram somados: o
-- amigo que nao estava batendo morria com os Huggys do PC dele. Agora o jogo de UM PC manda (o de menor numero
-- com o jogo ligado): os Huggys que saem la saem igual no PC do amigo, os que o jogo do amigo sorteia sozinho
-- voltam para o buraco, e o tapa de qualquer um devolve o mesmo Huggy para o buraco nos dois PCs.
coop.wm = { seq = 0, ev = {}, applied = {}, hooks = {} }
coop.wm_ctl = function()
    local W = coop.wm
    if W.ctl and valid(W.ctl) then return W.ctl end
    if NOW - (W.find_at or -100) < 2 then return nil end
    W.find_at = NOW
    W.ctl = nil
    local ok, all = pcall(find_all, "Whack-A-Mole_Controller_C")
    if ok and all then for _, a in pairs(all) do if valid(a) then W.ctl = a break end end end
    return W.ctl
end
coop.wm_points = function()
    local W = coop.wm
    if NOW - (W.pts_at or -100) > 3 then
        W.pts_at = NOW
        W.pts = {}
        local ok, all = pcall(find_all, "WAM_HuggySpawnPoint_C")
        if ok and all then for _, a in pairs(all) do if valid(a) then W.pts[actor_key(a)] = a end end end
    end
    return W.pts or {}
end
coop.wm_active = function(ctl)
    local ok, v = OBJ.get(ctl, "Game Active")
    local okw, won = OBJ.get(ctl, "Won Game")
    return ok and v == true and not (okw and won == true)
end
-- quem manda: o PC de menor numero com o jogo ligado
coop.wm_leader = function(st)
    local W = coop.wm
    local ctl = coop.wm_ctl()
    local best = (ctl and coop.wm_active(ctl)) and remote.my_id or nil
    for _, p in ipairs(remote.players) do
        local r = coop.remote_extra[p.id]
        if p.id ~= remote.my_id and r and r.wm and NOW - (r.at or -100) < 3 and p.chapter == CHAPTER and p.level == st.level then
            if r.wm:sub(1, 1) == "1" and (not best or p.id < best) then best = p.id end
        end
    end
    return best
end
coop.wm_hook = function()
    local W = coop.wm
    if W.hooked and W.hook_cls and valid(W.hook_cls) then return end
    for _, h in ipairs(W.hooks) do pcall(UnregisterHook, h[1], h[2], h[3]) end
    W.hooks, W.hooked = {}, false
    local pt
    for _, a in pairs(coop.wm_points()) do pt = a break end
    if not pt or type(RegisterHook) ~= "function" then return end
    local okc, cls = pcall(function() return pt:GetClass() end)
    if not okc then return end
    W.hook_cls = cls
    local function hook(fn, cb)
        local fp = find_function_path(cls, fn)
        if not fp then return false end
        local ok, pre, post = pcall(RegisterHook, fp, cb)
        if ok then W.hooks[#W.hooks + 1] = { fp, pre, post } end
        return ok
    end
    local function note(ctx, kind)
        if W.applying then return end
        local okx, self = pcall(function() return ctx:get() end)
        if not (okx and self and valid(self)) then return end
        local k = actor_key(self)
        if kind == "x" then
            if NOW - (W.x_at or -100) < 5 then return end      -- (um ataque so por vez)
            W.x_at = NOW
            log("Whack-a-Wuggy: um Huggy te pegou - pega o amigo tambem.")
        end
        if kind == "a" and W.follower then
            -- o SEU jogo sorteou este Huggy sozinho: quem manda e o jogo do amigo - volta para o buraco
            W.applying = true
            call_default(self, "Reset Huggy")
            W.applying = false
            return
        end
        if kind == "h" then W.hit_at = W.hit_at or {}; W.hit_at[k] = NOW end
        W.seq = W.seq + 1
        W.ev[#W.ev + 1] = { s = W.seq, k = k, e = kind }
        while #W.ev > 12 do table.remove(W.ev, 1) end
    end
    local a1 = hook("Appear", function(ctx) pcall(note, ctx, "a") end)
    -- 4.2.4: o Huggy que ataca (Attack -> susto -> morte) ataca os dois: morrem juntos e recomecam juntos (antes
    -- so um morria; ele voltava do checkpoint com o jogo zerado e o outro continuava sozinho, cada um num ponto)
    hook("Attack", function(ctx) pcall(note, ctx, "x") end)
    local a2 = hook("BndEvt__WAM_HuggySpawnPoint_ExtendoGrab_Component_K2Node_ComponentBoundEvent_0_On Attached__DelegateSignature",
        function(ctx) pcall(note, ctx, "h") end)
    W.hooked = a1 or a2
    if W.hooked then log("Whack-a-Wuggy: modo cooperativo ligado (os mesmos Huggys nos dois PCs; o tapa de um vale nos dois).") end
end
-- o Huggy pega VOCE (o mesmo ataque do jogo: susto e morte) - usado quando o amigo morreu no Whack-a-Wuggy
coop.wm_attack_me = function(why)
    local W = coop.wm
    local ctl = coop.wm_ctl()
    if not (ctl and coop.wm_active(ctl)) then return false end
    if NOW - (W.x_at or -100) < 5 or coop_life.spec or coop_life.dead then return false end
    local pt
    for _, a in pairs(coop.wm_points()) do
        local okv, act = OBJ.get(a, "Activated?")
        if okv and act == true then pt = a break end
        pt = pt or a
    end
    if not pt then return false end
    W.x_at = NOW
    W.applying = true
    call_default(pt, "Attack")
    W.applying = false
    log("Whack-a-Wuggy: " .. tostring(why) .. " - o Huggy pega voce tambem (morrem juntos e recomecam juntos).")
    return true
end
coop.wm_friend_died = function(id, st)
    local p
    for _, q in ipairs(remote.players) do if q.id == id then p = q end end
    if not p or not st or p.level ~= st.level then return end
    local r = coop.remote_extra[id]
    -- so se o jogo do amigo estava ligado tambem (ele morreu no Whack-a-Wuggy, nao em outro lugar)
    if not (r and r.wm and r.wm:sub(1, 1) == "1") then return end
    coop.wm_attack_me(tostring(p.name) .. " morreu no Whack-a-Wuggy")
end
coop.wm_payload = function(st)
    local ctl = coop.wm_ctl()
    if not ctl then return nil end
    local t = {}
    for _, e in ipairs(coop.wm.ev) do t[#t + 1] = e.s .. ":" .. e.k .. ":" .. e.e end
    -- 4.2.6: e os buracos com Huggy de fora AGORA (o amigo copia esse estado, nao so os avisos)
    local up = {}
    for k, a in pairs(coop.wm_points()) do
        local okv, act = OBJ.get(a, "Activated?")
        if okv and act == true then up[#up + 1] = k end
    end
    return (coop.wm_active(ctl) and "1" or "0") .. "|" .. table.concat(t, ",") .. "|" .. table.concat(up, ",")
end
coop.wm_update = function(st)
    local W = coop.wm
    if NOW - (W.at or -100) < 0.1 then return end
    W.at = NOW
    local ctl = coop.wm_ctl()
    if not ctl then return end
    pcall(coop.wm_hook)
    local mine = coop.wm_active(ctl)
    local leader = coop.wm_leader(st)
    W.follower = mine and leader ~= nil and leader ~= remote.my_id
    if W.follower and not W.said then
        W.said = true
        log("Whack-a-Wuggy: os Huggys deste PC seguem os do amigo (o mesmo jogo para os dois).")
    end
    local pts = coop.wm_points()
    for _, p in ipairs(remote.players) do
        local r = coop.remote_extra[p.id]
        if p.id ~= remote.my_id and r and r.wm and NOW - (r.at or -100) < 3 and p.chapter == CHAPTER and p.level == st.level then
            local list = {}
            local evs = r.wm:match("^[01]|([^|]*)") or ""
            for sq, k, e in evs:gmatch("(%d+):(%x+):(%a)") do list[#list + 1] = { s = tonumber(sq), k = k, e = e } end
            table.sort(list, function(a, b) return a.s < b.s end)
            if W.applied[p.id] == nil then
                local mx = 0
                for _, it in ipairs(list) do mx = math.max(mx, it.s) end
                W.applied[p.id] = mx                                -- o que aconteceu antes de voce chegar nao conta
            end
            for _, it in ipairs(list) do
                if it.s > W.applied[p.id] then
                    W.applied[p.id] = it.s
                    local a = pts[it.k]
                    if a and valid(a) and mine then
                        W.applying = true
                        if it.e == "a" and W.follower and p.id == leader then
                            local okv, act = OBJ.get(a, "Activated?")
                            if not (okv and act == true) then call_default(a, "Appear") end
                            W.mirror_at = W.mirror_at or {}
                            W.mirror_at[it.k] = NOW
                            coop_log("wm_a", "Whack-a-Wuggy: Huggy saiu do mesmo buraco que no PC do amigo.")
                        elseif it.e == "x" then
                            -- o Huggy pegou o amigo: o mesmo ataque pega voce (morrem juntos, recomecam juntos)
                            W.applying = false
                            coop.wm_attack_me("um Huggy pegou " .. tostring(p.name))
                        elseif it.e == "h" then
                            local okv, act = OBJ.get(a, "Activated?")
                            if okv and act == true then
                                call_default(a, "Reset Huggy")
                                coop_log("wm_h", "Whack-a-Wuggy: o tapa do amigo devolveu o Huggy para o buraco aqui tambem.")
                            end
                        end
                        W.applying = false
                    end
                end
            end
            -- 4.2.6: o PC de quem manda diz quais buracos tem Huggy agora: o seu fica IGUAL (sai o que falta, volta o
            -- que sobra). Antes so os avisos "saiu"/"tapa" valiam: um aviso perdido deixava um Huggy so num PC - ele
            -- atacava la e os dois morriam a cada 3 tapas, e o jogo nunca acabava.
            if W.follower and p.id == leader and mine then
                local upset = {}
                local ups = r.wm:match("^[01]|[^|]*|(.*)$")
                if ups then for k in ups:gmatch("%x+") do upset[k] = true end end
                W.hit_at = W.hit_at or {}
                for k, a in pairs(pts) do
                    if valid(a) then
                        local okv, act = OBJ.get(a, "Activated?")
                        act = okv and act == true
                        if act and not upset[k] and NOW - (W.mirror_at and W.mirror_at[k] or -100) > 0.6 then
                            W.applying = true
                            call_default(a, "Reset Huggy")
                            W.applying = false
                        elseif not act and upset[k] and NOW - (W.hit_at[k] or -100) > 1.5 then
                            W.applying = true
                            call_default(a, "Appear")
                            W.applying = false
                            W.mirror_at = W.mirror_at or {}
                            W.mirror_at[k] = NOW
                            coop_log("wm_a", "Whack-a-Wuggy: Huggy saiu do mesmo buraco que no PC do amigo.")
                        end
                    end
                end
            end
        end
    end
end

-- ---------- 3.9.3: mao direita de cada jogador (Cap. 2, lido do PlayerBP) ----------
-- Na cena da Mommy o jogo quebra a mao direita SO de quem estava com ela esticada (HideExtendoHandOnActivation:
-- "Broke Right Hand? = true" e some a mao); a mao verde da maquina e dada por "Set RightHand(1)" a quem pega.
-- Cada PC manda o estado da SUA mao direita; o outro faz a mesma coisa com as funcoes do proprio jogo.
coop.rh_state = function(pawn)
    local okt, t = OBJ.get(pawn, "CurrentRight Extendo Hand")
    local okb, b = OBJ.get(pawn, "Broke Right Hand?")
    if not (okt and tonumber(t)) or not (okb and type(b) == "boolean") then return nil end
    return math.floor(tonumber(t)), b
end
coop.rh_payload = function(st)
    local t, b = coop.rh_state(st.pawn)
    if not t then return nil end
    return t .. "," .. (b and "1" or "0")
end
coop.rh_update = function(st)
    if NOW - (coop.rh_at or -100) < 1 then return end
    coop.rh_at = NOW
    if coop_life.dead or coop_life.spec or NOW - (coop.level_at or -100) < 8 or coop.quiet_now() then return end
    local lt, lb = coop.rh_state(st.pawn)
    if not lt then return end
    for _, p in ipairs(remote.players) do
        local r = coop.remote_extra[p.id]
        if r and r.rh and NOW - (r.at or -100) < 3 and p.chapter == CHAPTER and p.level == st.level then
            local rt, rb = r.rh:match("^(%d+),([01])$")
            rt, rb = tonumber(rt), rb == "1"
            local pawn = st.pawn
            if rt and rb and not lb and rt == lt then
                -- a mao do amigo quebrou na cena da Mommy: a sua tambem
                local ok = call_default(pawn, "Break Hand", true)
                if not ok then
                    OBJ.set(pawn, "Broke Right Hand?", true)
                    local okc, rig = OBJ.get(pawn, "RHand Rig")
                    if okc and rig then pcall(function() rig:SetVisibility(false, true) end) end
                end
                log("Mao direita: quebrou para o amigo na cena, quebrou aqui tambem.")
                toast("Você perdeu a mão junto com " .. p.name)
                return
            end
            if rt and rt ~= 0 and not rb and (lt ~= rt or lb) then
                -- o amigo pegou a mao nova (ex.: a verde): voce tambem ganha
                call_default(pawn, "Set RightHand", rt, false)
                OBJ.set(pawn, "Broke Right Hand?", false)
                OBJ.set(pawn, "Cant Extend RHand?", false)
                OBJ.set(pawn, "hasRightHand?", true)
                local okc, rig = OBJ.get(pawn, "RHand Rig")
                if okc and rig then pcall(function() rig:SetVisibility(true, true) end) end
                log("Mao direita: o amigo pegou a mao " .. rt .. ", voce ganhou tambem.")
                toast(p.name .. " pegou a mão nova: você também ganhou")
                return
            end
        end
    end
end

-- ---------- 3.9.2: o monstro da perseguicao do amigo aparece para voce (so a imagem) ----------
-- Cada PC roda o seu monstro de perseguicao (a IA corre ate quem joga naquele PC). Quem comecava a perseguicao
-- via o Huggy; o amigo nao (o Huggy dele continuava escondido, esperando). Agora cada PC manda o SEU monstro
-- quando ele esta visivel e andando (modelo, lugar, giro e tamanho, lidos do proprio jogo) e o outro PC desenha
-- uma copia so de imagem (sem colisao e sem IA: nao pega nem empurra ninguem), andando com a animacao do jogo.
-- Se o monstro do proprio PC estiver ativo (perseguicao dele), a copia some.
coop.mh = { last = {}, ghosts = {}, active = {} }
coop.MH_ANIMS = {   -- animacoes lidas dos arquivos do Cap. 1
    HuggyCharacter_BP_C = "/Game/Assets/Characters/Huggie/Scary/Huggy_AI/HuggyReveal_FBX/HuggyReveal/HuggyFinal/HuggyRig/Animations/Huggy_walk_cycle_Anim.Huggy_walk_cycle_Anim",
    HuggyVent_Character_C = "/Game/Assets/Characters/Huggie/Scary/Anims/Huggy_Crawl_Cycle_Anim_Anim.Huggy_Crawl_Cycle_Anim_Anim",
    -- Cap. 2 (Mommy da perseguicao, lida de MommyGoAlongSpline)
    MommyGoAlongSpline_C = "/Game/Assets/Characters/Mommy_LongLegs/Anim/mommy_crawl_CHASE_Anim.mommy_crawl_CHASE_Anim",
    MommyGoAlongSpline_ConveyorAccessRoom_C = "/Game/Assets/Characters/Mommy_LongLegs/Anim/mommy_crawl_CHASE_Anim.mommy_crawl_CHASE_Anim",
}
coop.mh_payload = function(st)
    local out = {}
    for _, m in ipairs(coop_life.chase and coop_life.chase.mons or {}) do
        if #out < 2 and valid(m) and npc.is_scripted(m) then
            local okm, mesh = OBJ.get(m, "Mesh")
            -- a Mommy do Cap. 2 nao e Character: o corpo dela e o componente "SkeletalMesh"
            if not (okm and mesh and OBJ.live(mesh)) then okm, mesh = OBJ.get(m, "SkeletalMesh") end
            if okm and mesh and OBJ.live(mesh) then
                local okh, hid = OBJ.get(mesh, "bHiddenInGame")
                local okc, cls = pcall(function() return m:GetClass() end)
                local cname = (okc and cls and valid(cls)) and obj_name(cls) or "?"
                local x, y, z = actor_pos(m)
                local k = full_name(m)
                local L = coop.mh.last[k]
                if x and not L then L = { x = x, y = y, z = z, t = NOW, moved_at = -100 }; coop.mh.last[k] = L end
                if x and NOW - L.t > 0.3 then
                    if dist3(x, y, z, L.x, L.y, L.z) > 20 then L.moved_at = NOW end
                    L.x, L.y, L.z, L.t = x, y, z, NOW
                end
                local active = x and not (okh and hid == true) and NOW - L.moved_at < 3
                if active then
                    coop.mh.active[cname] = NOW
                    local okl, l = pcall(function() return mesh:K2_GetComponentLocation() end)
                    local okr, r = pcall(function() return mesh:K2_GetComponentRotation() end)
                    local oks, sc = pcall(function() return mesh:K2_GetComponentScale() end)
                    local okk, skm = OBJ.get(mesh, "SkeletalMesh")
                    local mp = (okk and skm and valid(skm)) and path_of(full_name(skm)) or ""
                    if okl and l and okr and r and mp:find("^/[%w_/%.%-]+$") and #mp <= 140 then
                        out[#out + 1] = string.format("%s,%s,%d,%d,%d,%d,%d,%d,%d", cname, mp:gsub("/", ":"), I(l.X), I(l.Y), I(l.Z),
                            I(r.Pitch), I(r.Yaw), I(r.Roll), I(((oks and sc and tonumber(sc.X)) or 1) * 100))
                    end
                end
            end
        end
    end
    return table.concat(out, "+")
end
coop.mh_drop = function(key)
    local g = coop.mh.ghosts[key]
    if g then destroy_actor(g.a) end
    coop.mh.ghosts[key] = nil
end
coop.mh_clear = function()
    for k in pairs(coop.mh.ghosts) do coop.mh_drop(k) end
    coop.mh.last, coop.mh.active = {}, {}
end
coop.mh_update = function(st, dt)
    local want = {}
    for _, p in ipairs(remote.players) do
        local r = coop.remote_extra[p.id]
        if r and r.mh and r.mh ~= "" and NOW - (r.at or -100) < 1.5 and p.level == st.level and p.chapter == CHAPTER then
            for ent in r.mh:gmatch("[^+]+") do
                local cname, mp, x, y, z, pi, yw, rl, sc = ent:match("^([%w_]+),([%w_:%.%-]+),(%-?%d+),(%-?%d+),(%-?%d+),(%-?%d+),(%-?%d+),(%-?%d+),(%d+)$")
                -- o monstro do SEU PC esta na perseguicao com voce: nao desenha a copia
                if cname and NOW - (coop.mh.active[cname] or -100) > 2 then
                    want[p.id .. ":" .. cname] = { mp = mp:gsub(":", "/"), cname = cname, x = tonumber(x), y = tonumber(y), z = tonumber(z),
                        p = tonumber(pi), yw = tonumber(yw), r = tonumber(rl), sc = tonumber(sc) / 100 }
                end
            end
        end
    end
    for k in pairs(coop.mh.ghosts) do if not want[k] then coop.mh_drop(k) end end
    local alpha = math.min(1, 1 - math.exp(-(dt or 0.05) * 10))
    for k, t in pairs(want) do
        local g = coop.mh.ghosts[k]
        if g and not valid(g.a) then coop.mh_drop(k); g = nil end
        if not g then
            local world = st.world
            local a = world and spawn_actor(world, "/Script/Engine.SkeletalMeshActor", t.x, t.y, t.z, { Pitch = t.p, Yaw = t.yw, Roll = t.r })
            if a then
                local comp = a.SkeletalMeshComponent
                local mesh = resolve_asset(t.mp)
                local okm = valid(mesh) and comp and pcall(function() comp:SetSkeletalMesh(mesh, true) end)
                if okm then
                    pcall(function() a:SetActorEnableCollision(false) end)
                    pcall(function() comp:SetCollisionEnabled(0) end)
                    pcall(function() a:SetActorScale3D({ X = t.sc, Y = t.sc, Z = t.sc }) end)
                    local an = coop.MH_ANIMS[t.cname] and resolve_asset(coop.MH_ANIMS[t.cname])
                    if valid(an) then pcall(function() comp:PlayAnimation(an, true) end) end
                    g = { a = a, cx = t.x, cy = t.y, cz = t.z, cyaw = t.yw }
                    coop.mh.ghosts[k] = g
                    coop_log("mh_" .. t.cname, "Perseguicao do amigo: o " .. t.cname:gsub("_C$", "") .. " dele aparece para voce (so a imagem).")
                else
                    destroy_actor(a)
                end
            end
        end
        if g then
            if dist3(t.x, t.y, t.z, g.cx, g.cy, g.cz) > 1500 then
                g.cx, g.cy, g.cz, g.cyaw = t.x, t.y, t.z, t.yw
            else
                g.cx, g.cy, g.cz = g.cx + (t.x - g.cx) * alpha, g.cy + (t.y - g.cy) * alpha, g.cz + (t.z - g.cz) * alpha
                g.cyaw = lerp_angle(g.cyaw, t.yw, alpha)
            end
            pcall(function()
                g.a:K2_SetActorLocationAndRotation({ X = g.cx, Y = g.cy, Z = g.cz }, { Pitch = t.p, Yaw = g.cyaw, Roll = t.r }, false, {}, true)
            end)
        end
    end
end

local function extra_send(st)
    if NOW - coop.extra_sent < (1 / cfg.NetHz) then return end
    local parts = { "d:" .. (coop_life.dead and "1" or (coop_life.spec and "2" or "0")) }
    -- lanterna e agachado
    parts[#parts + 1] = "f:" .. (coop_life.flash_on(st) and "1" or "0")
    do
        -- 4.2.6: o servico corta o pacote em 1300 letras. O Musical Memory (gs) fica no mesmo mapa do Whack-a-Wuggy
        -- e da garra e e grande (plano de 100 numeros): ia antes e empurrava para fora do pacote os avisos do
        -- Whack-a-Wuggy e da garra - eles chegavam 10-15 s depois (ou nunca). Agora os pequenos e urgentes vao
        -- primeiro e o Musical Memory por ultimo, so perto dele e encurtado se precisar.
        local okwm, wm = pcall(coop.wm_payload, st)
        if okwm and wm then parts[#parts + 1] = "wm:" .. wm end
        local okcr, cr = pcall(coop.cr_payload, st)
        if okcr and cr then parts[#parts + 1] = "cr:" .. cr end
        local okvs, vs = pcall(coop.vs_payload, st)
        if okvs and vs then parts[#parts + 1] = "vs:" .. vs end
        local okmm, mm = pcall(coop.mm_payload, st)
        if okmm and mm then parts[#parts + 1] = "mm:" .. mm end
        local okbr, br = pcall(coop.br_payload)
        if okbr and br then parts[#parts + 1] = "br:" .. br end
        local oktc, tc = pcall(coop.tc_payload, st)
        if oktc and tc then parts[#parts + 1] = "tc:" .. tc end
        local oktg, tg = pcall(coop.tg_payload, st)
        if oktg and tg then parts[#parts + 1] = "tg:" .. tg end
        local okrh, rh = pcall(coop.rh_payload, st)
        if okrh and rh then parts[#parts + 1] = "rh:" .. rh end
        local okmh, mh = pcall(coop.mh_payload, st)
        if okmh and mh and mh ~= "" then parts[#parts + 1] = "mh:" .. mh end
    end
    if cfg.HandSync and #cfg.HandClasses > 0 then
        hands_scan()
        local hs = local_hands(st)
        local any = false
        for _, side in ipairs({ "l", "r", "L", "R" }) do
            local h = hs[side]
            if h and not (side == "L" and hs.l) and not (side == "R" and hs.r) then
                any = true
                local inf = h.info
                if (side == "l" or side == "r") and h.mx then
                    -- lancada: exatamente onde a malha esta, com o mesmo giro e tamanho
                    parts[#parts + 1] = string.format("%s:%d,%d,%d,%d,%d,%d,0,%d,%s,%d", side, I(h.mx), I(h.my), I(h.mz),
                        I(h.mp), I(h.myw), I(h.mrl), (h.msx or 1) < 0 and -1 or 1, sanitize(inf and inf.name or "", 60),
                        I((h.ms or 1) * 100))
                else
                    parts[#parts + 1] = string.format("%s:%d,%d,%d,%d,%d,%d,%d,%d,%s", side, I(h.x), I(h.y), I(h.z),
                        I(h.p), I(h.yw), I(h.rl), I(inf and inf.ry or 0), inf and inf.sx or 1, sanitize(inf and inf.name or "", 60))
                end
            end
        end
        for _, side in ipairs({ "l", "r", "L", "R" }) do
            local h = hs[side]
            if h and h.info and valid(h.info.comp) then
                local cd = coop.mat_desc(h.info.comp)
                if cd ~= "" then parts[#parts + 1] = "c" .. side .. ":" .. cd end
            end
        end
        -- maos guardadas relativas ao encaixe da arma (o amigo coloca no encaixe da arma do Hazmat)
        for _, pr in ipairs({ { "L", "A" }, { "R", "B" } }) do
            local h = hs[pr[1]]
            if h and h.rel and not hs[pr[1]:lower()] then
                local rl = h.rel
                parts[#parts + 1] = string.format("%s:%d,%d,%d,%d,%d,%d,0,%d,%s,%d", pr[2], I(rl.x), I(rl.y), I(rl.z),
                    I(rl.p), I(rl.yw), I(rl.rl), (h.msx or 1) < 0 and -1 or 1, sanitize(h.info and h.info.name or "", 60),
                    I((rl.s or h.ms or 1) * 100))
            end
        end
        -- tem GrabPack? (o modelo de primeira pessoa visivel, ou alguma mao equipada/lancada)
        local fpi = coop_life.fp and coop_life.fp.info
        if not any and fpi and valid(fpi.comp) then
            local okv, vis = pcall(function() return fpi.comp:IsVisible() end)
            if okv and vis == true then any = true end
        end
        if any then coop_life.gp_seen, coop_life.gp_seen_level = NOW, current_level end
        -- so avisa "sem GrabPack" depois de 3 s seguidos sem nada (evita piscar ao carregar)
        -- 4.4.0: depois de ter a GrabPack neste mapa, so avisa depois de 60 s sem ver as maos (cena, duto, troca
        -- de mao: o seu jogo esconde as maos por uns segundos e o amigo via a sua GrabPack piscar)
        local hold = (coop_life.gp_seen_level == current_level) and 60 or 3
        local has = any or (NOW - (coop_life.gp_seen or -100) < hold)
        parts[#parts + 1] = "g:" .. (has and "1" or "0")
    end
    local payload = table.concat(parts, ";")
    do
        local okgs, gs = pcall(coop.gs_payload, st)
        if okgs and gs then
            if #payload + #gs + 4 > 1250 then
                -- sem o plano das rodadas (cada PC ja sorteia igual; o resto cabe)
                gs = gs:gsub("^([^|]*|[^|]*|[^|]*|)[^|]*", "%1", 1)
            end
            if #payload + #gs + 4 <= 1250 then payload = payload .. ";gs:" .. gs end
        end
    end
    -- 3.9.5: sorteios do Cap. 5 por ultimo e so se couber (o servico corta o pacote em 1300 letras)
    do
        local okrm, rm = pcall(coop.rm_payload, st)
        if okrm and rm and #payload + #rm + 4 <= 1250 then payload = payload .. ";rm:" .. rm end
    end
    -- 4.3.0: sincronizador universal: o que couber (o servico corta o pacote em 1300 letras)
    do
        local room = math.min(360, 1250 - #payload - 4)
        if room > 40 then
            local okus, us = pcall(coop.us_payload, st, room)
            if okus and us then payload = payload .. ";us:" .. us end
        else
            coop.us.no_room = (coop.us.no_room or 0) + 1
        end
    end
    if payload == coop.extra_last and NOW - coop.extra_sent < 1 then return end
    coop.extra_last = payload
    coop.extra_sent = NOW
    coop.extra_seq = coop.extra_seq + 1
    chan_write(EXTRA_OUT_FILE, coop.extra_seq, st.level, payload)
end

local function extra_read(st)
    local s, entries = chan_read(EXTRA_IN_FILE, coop.extra_in, st.level)
    if not s then return end
    coop.extra_in = s
    for _, e in ipairs(entries) do
        local r = coop.remote_extra[e.from] or {}
        local dead = pfield(e.payload, "d") == "1"
        local spec = pfield(e.payload, "d") == "2"
        if dead and not r.dead then
            -- 4.2.10: guarda quando o amigo morreu (os dois morreram -> ninguem fica assistindo)
            coop_life.fdied_at = coop_life.fdied_at or {}
            coop_life.fdied_at[e.from] = NOW
            toast(player_name(e.from) .. " morreu! Ele volta ao seu lado.")
            -- 4.2.5: no Whack-a-Wuggy o jogo e um so: o amigo morreu -> voce morre junto (recomecam juntos)
            pcall(coop.wm_friend_died, e.from, st)
            -- 4.2.7: nas Estatuas tambem (o PJ pega voce)
            pcall(coop.tg_friend_died, e.from, st)
            r.died_at = NOW            -- o jogo dele vai recarregar o checkpoint: ignora o "eco" disso aqui
        end
        if spec then r.died_at = NOW end
        if spec and not r.spec then toast(player_name(e.from) .. " está assistindo você até a perseguição acabar") end
        r.dead, r.spec = dead, spec
        remote.busy = remote.busy or {}
        remote.busy[e.from] = (dead or spec) and NOW or nil
        r.flash = pfield(e.payload, "f") == "1"
        for _, side in ipairs({ "l", "r", "L", "R", "A", "B" }) do
            local v = pfield(e.payload, side)
            local x, y, z, rest = (v or ""):match("^(%-?%d+),(%-?%d+),(%-?%d+),?(.*)$")
            if x then
                local h = { x = tonumber(x), y = tonumber(y), z = tonumber(z) }
                local p, yw, rl, ry, sx, mesh, msc = (rest or ""):match("^(%-?%d+),(%-?%d+),(%-?%d+),(%-?%d+),(%-?%d+),?([%w_%-]*),?(%d*)$")
                if p then
                    h.p, h.yw, h.rl, h.ry, h.sx, h.mesh = tonumber(p), tonumber(yw), tonumber(rl), tonumber(ry), tonumber(sx), mesh
                    if msc and msc ~= "" then h.scale = tonumber(msc) / 100 end   -- mao lancada: tamanho exato
                end
                r[side] = h
            else
                r[side] = nil
            end
        end
        for _, side in ipairs({ "l", "r", "L", "R" }) do r["c" .. side] = pfield(e.payload, "c" .. side) end
        -- sem o campo (versao antiga): considera que tem GrabPack
        r.gp = pfield(e.payload, "g") ~= "0"
        r.mh = pfield(e.payload, "mh")
        r.rh = pfield(e.payload, "rh")
        r.gs = pfield(e.payload, "gs")
        r.tc = pfield(e.payload, "tc")
        r.cr = pfield(e.payload, "cr")
        r.vs = pfield(e.payload, "vs")
        r.mm = pfield(e.payload, "mm")
        r.br = pfield(e.payload, "br")
        r.us = pfield(e.payload, "us")
        r.wm = pfield(e.payload, "wm")
        r.tg = pfield(e.payload, "tg")
        r.rm = pfield(e.payload, "rm")
        r.at = NOW
        coop.remote_extra[e.from] = r
    end
end

local SPHERE, CYLINDER = "/Engine/BasicShapes/Sphere", "/Engine/BasicShapes/Cylinder"

local function spawn_mesh_actor(world, kind, mesh, x, y, z, rot)
    if kind == "sk" then
        local a = spawn_actor(world, "/Script/Engine.SkeletalMeshActor", x, y, z)
        if a then
            local comp = a.SkeletalMeshComponent
            local ok = valid(comp) and (pcall(function() comp:SetSkeletalMeshAsset(mesh) end)
                or pcall(function() comp:SetSkeletalMesh(mesh, true) end))
            if ok then
                pcall(function() a:SetActorEnableCollision(false) end)
                return a
            end
            destroy_actor(a)
        end
        return nil
    end
    local a = spawn_actor(world, "/Script/Engine.StaticMeshActor", x, y, z, rot)
    if not a then return nil end
    local comp = a.StaticMeshComponent
    if valid(comp) then
        -- movel (sem isso a Unreal 5 nao deixa mexer nem girar: o cabo ficava em pe, parado)
        pcall(function() comp:SetMobility(2) end)
        pcall(function() if comp.Mobility ~= 2 then comp.Mobility = 2 end end)
        pcall(function() comp:SetStaticMesh(mesh) end)
        pcall(function() a:SetActorEnableCollision(false) end)
        return a
    end
    destroy_actor(a)
    return nil
end

-- Girar pecas do mod (mao e cabo do amigo). No Cap. 5 (Unreal 5.6) o giro pode nao pegar por um
-- caminho; o mod confere (direcao da peca depois de girar) e troca de caminho sozinho.
coop.rot_quat = function(r)
    local p, y, ro = math.rad(r.Pitch or 0) / 2, math.rad(r.Yaw or 0) / 2, math.rad(r.Roll or 0) / 2
    local SP, CP, SY, CY, SR, CR = math.sin(p), math.cos(p), math.sin(y), math.cos(y), math.sin(ro), math.cos(ro)
    return { X = CR * SP * SY - SR * CP * CY, Y = -CR * SP * CY - SR * CP * SY,
             Z = CR * CP * SY - SR * SP * CY, W = CR * CP * CY + SR * SP * SY }
end
coop.rot_fwd = function(r)
    local p, y = math.rad(r.Pitch or 0), math.rad(r.Yaw or 0)
    return math.cos(p) * math.cos(y), math.cos(p) * math.sin(y), math.sin(p)
end
coop.ROT_METHODS = {
    function(a, loc, rot) a:K2_SetActorLocationAndRotation(loc, rot, false, {}, true) end,
    function(a, loc, rot) a:K2_SetActorLocation(loc, false, {}, true) a:K2_SetActorRotation(rot, true) end,
    function(a, loc, rot)
        local sc = a:GetActorScale3D()
        a:K2_SetActorTransform({ Translation = loc, Rotation = coop.rot_quat(rot), Scale3D = { X = sc.X, Y = sc.Y, Z = sc.Z } }, false, {}, true)
    end,
    function(a, loc, rot) a:K2_GetRootComponent():K2_SetWorldLocationAndRotation(loc, rot, false, {}, true) end,
    function(a, loc, rot)
        local r = a:K2_GetRootComponent()
        local sc = r:K2_GetComponentScale()
        r:K2_SetWorldTransform({ Translation = loc, Rotation = coop.rot_quat(rot), Scale3D = { X = sc.X, Y = sc.Y, Z = sc.Z } }, false, {}, true)
    end,
}
coop.rot_m, coop.rot_ok, coop.rot_good = 1, false, 0
-- Cap. 5: sem cabo (pedido do jogador: no Unreal 5.6 o cabo nao ficava certo). Mao lancada continua.
coop.cable_on = function() return CHAPTER ~= "ch5_pro" or cfg.CableCh5 == true end
coop.hide_cable = function(h)
    if valid(h.cable) then set_hidden(h.cable, true) end
    for _, bd in ipairs(h.beads or {}) do if valid(bd) then set_hidden(bd, true) end end
end
coop.place = function(a, loc, rot)
    local m = coop.rot_m
    local okc = pcall(coop.ROT_METHODS[m], a, loc, rot)
    if not okc and m ~= 1 then pcall(coop.ROT_METHODS[1], a, loc, rot) end
    if coop.rot_ok or NOW - (coop.rot_checked or -100) < 0.3 then return end
    local fx, fy, fz = coop.rot_fwd(rot)
    if fx > 0.9 then return end                     -- quase sem giro: nao da para conferir
    local okf, f = pcall(function() return a:GetActorForwardVector() end)
    if not (okf and f and tonumber(f.X)) then return end
    coop.rot_checked = NOW
    local dot = f.X * fx + f.Y * fy + f.Z * fz
    if okc and dot > 0.97 then
        coop.rot_good = coop.rot_good + 1
        if coop.rot_good >= 3 then
            coop.rot_ok = true
            log("Giro da mao/cabo do amigo: caminho " .. m .. " funciona.")
        end
    else
        coop.rot_good = 0
        if m < #coop.ROT_METHODS then
            coop.rot_m = m + 1
            log(string.format("Giro da mao/cabo do amigo: caminho %d nao girou (%.2f); tentando o %d.", m, dot, m + 1))
        else
            coop.rot_ok, coop.rot_broken, coop.rot_m = true, true, 1
            log("Giro da mao/cabo do amigo: nenhum caminho girou; cabo desenhado com contas (sem giro).")
        end
    end
end

local function ghost_pack_origin(g)
    if valid(g.pack) then
        local x, y, z = actor_pos(g.pack)
        if x then return x, y, z end
    end
    -- sem mochila: um pouco atras e acima do centro do corpo
    local yaw = math.rad(g.cyaw or 0)
    return g.cx - math.cos(yaw) * 20, g.cy - math.sin(yaw) * 20, g.cz + 40
end

local function ghost_cable_origin(g, side)
    local gf = g.gun_front and g.gun_front[side]
    if gf and NOW - (gf.at or -100) < 1 then return gf.x, gf.y, gf.z end
    if g.kind == "hazmat" and valid(g.comp) then
        local function bone_at(bone)
            -- osso que nao existe devolve o centro do boneco: confere antes
            local oke, ex = pcall(function() return g.comp:DoesSocketExist(FName(bone)) end)
            if not oke or ex == true then
                local ok, l = pcall(function() return g.comp:GetSocketLocation(FName(bone)) end)
                if ok and l and (l.X ~= 0 or l.Y ~= 0 or l.Z ~= 0) then return l end
            end
            return nil
        end
        for _, pair in ipairs({ { "hand_l", "hand_r" }, { "lowerarm_l", "lowerarm_r" } }) do
            local L, R = bone_at(pair[1]), bone_at(pair[2])
            if L and R then
                -- lado pela posicao (o mesmo criterio de quem atira): a mao a direita do corpo e a "r"
                -- (assim nao importa se o modelo veio espelhado de um capitulo para o outro)
                local yr = math.rad(g.cyaw or 0)
                local rx, ry = -math.sin(yr), math.cos(yr)
                local dl = (L.X - g.cx) * rx + (L.Y - g.cy) * ry
                local dr = (R.X - g.cx) * rx + (R.Y - g.cy) * ry
                local right, left = R, L
                if dl > dr then right, left = L, R end
                local b = side == "l" and left or right
                return b.X, b.Y, b.Z
            end
            local one = side == "l" and L or R
            if one then return one.X, one.Y, one.Z end
        end
    elseif g.kind == "proc" and g.hz then
        local c = g.hz[side == "l" and "lowerarm_l" or "lowerarm_r"]
        if c then
            local ok, l = pcall(function() return c:K2_GetComponentLocation() end)
            if ok and l then
                -- o pulso fica na ponta do antebraco (que balanca ao andar)
                local oku, u = pcall(function() return c:GetUpVector() end)
                if oku and u and u.Z then return l.X - u.X * 26, l.Y - u.Y * 26, l.Z - u.Z * 26 end
                return l.X, l.Y, l.Z - 26
            end
        end
    end
    return ghost_pack_origin(g)
end

-- direcao do antebraco do amigo (cotovelo -> mao); sem esqueleto: braco caido
local function ghost_arm_dir(g, side, hx, hy, hz)
    local ex, ey, ez = nil, nil, nil
    if g.kind == "hazmat" and valid(g.comp) then
        local ok, l = pcall(function() return g.comp:GetSocketLocation(FName(side == "l" and "lowerarm_l" or "lowerarm_r")) end)
        if ok and l and (l.X ~= 0 or l.Y ~= 0 or l.Z ~= 0) then ex, ey, ez = l.X, l.Y, l.Z end
    elseif g.kind == "proc" and g.hz then
        local c = g.hz[side == "l" and "lowerarm_l" or "lowerarm_r"]
        local ok, l = pcall(function() return c:K2_GetComponentLocation() end)
        if ok and l then ex, ey, ez = l.X, l.Y, l.Z end
    end
    if ex then
        local dx, dy, dz = hx - ex, hy - ey, hz - ez
        local n = math.sqrt(dx * dx + dy * dy + dz * dz)
        if n > 2 then return dx / n, dy / n, dz / n end
    end
    return 0, 0, -1
end

-- de que lado da malha ficam os dedos e qual o comprimento da mao (lido dos limites da malha)
local function hand_axis(hm, ry, sx)
    hm.axis_cache = hm.axis_cache or {}
    local ck = tostring(ry) .. "/" .. tostring(sx)
    if hm.axis_cache[ck] then return hm.axis_cache[ck] end
    local ax, ay, az, len = 0, 0, 1, 60          -- padrao: dedos para +Z (como no Cap. 5)
    local okb, b = pcall(function() return hm.mesh:GetBounds() end)
    if not (okb and b and b.BoxExtent) then okb, b = pcall(function() return hm.mesh:GetImportedBounds() end) end
    if okb and b and b.BoxExtent and b.Origin then
        local e, o = b.BoxExtent, b.Origin
        local best, bv = "Z", e.Z or 0
        if (e.X or 0) > bv then best, bv = "X", e.X end
        if (e.Y or 0) > bv then best, bv = "Y", e.Y end
        local sign = ((o[best] or 0) < 0) and -1 or 1     -- o pulso fica na origem: os dedos vao para o lado do centro
        ax, ay, az = 0, 0, 0
        if best == "X" then ax = sign elseif best == "Y" then ay = sign else az = sign end
        len = math.max(10, bv * 2)
    end
    -- giro/espelho do componente da mao (o mesmo que o jogo usa)
    ax = ax * (sx or 1)
    local r = math.rad(ry or 0)
    local vx, vy = ax * math.cos(r) - ay * math.sin(r), ax * math.sin(r) + ay * math.cos(r)
    local res = { x = vx, y = vy, z = az, len = len }
    hm.axis_cache[ck] = res
    return res
end

-- giro do ator que faz o eixo "a" (dos dedos) apontar para a direcao d
local function rot_along(a, dx, dy, dz, face_yaw)
    local h = math.sqrt(dx * dx + dy * dy)
    if math.abs(a.z) >= math.abs(a.x) and math.abs(a.z) >= math.abs(a.y) then
        if a.z < 0 then dx, dy, dz = -dx, -dy, -dz end
        local yaw = (h < 0.15) and (face_yaw + 180) or math.deg(math.atan(-dy, -dx))
        return { Pitch = math.deg(math.atan(h, dz)), Yaw = yaw, Roll = 0 }
    elseif math.abs(a.x) >= math.abs(a.y) then
        if a.x < 0 then dx, dy, dz = -dx, -dy, -dz end
        return { Pitch = math.deg(math.atan(dz, h)), Yaw = (h < 0.05) and face_yaw or math.deg(math.atan(dy, dx)), Roll = 0 }
    else
        if a.y < 0 then dx, dy, dz = -dx, -dy, -dz end
        return { Pitch = 0, Yaw = math.deg(math.atan(-dx, dy)), Roll = math.deg(math.atan(-dz, h)) }
    end
end

local DOCKED_HAND_LEN = 30     -- cm: tamanho da mao guardada no braco do Hazmat

local function update_hands(st, dt)
    if not cfg.HandSync then return end
    for id, g in pairs(ghosts) do
        local ex = coop.remote_extra[id]
        g.hands = g.hands or {}
        for _, side in ipairs({ "l", "r" }) do
            local h = g.hands[side]
            if not h then h = {}; g.hands[side] = h end
            -- mao lancada aparece sempre; guardada so com a GrabPack desenhada
            local fresh = ex and (NOW - (ex.at or -100)) < 1.5 and not ex.spec and (not cfg.ShowGrabpack or coop_life.has_gp(g.id))
            local target = fresh and ex[side] or nil
            local docked = false
            local gf = g.gun_front and g.gun_front[side]
            local akey = (side == "l") and "A" or "B"
            if not target and fresh and ex[akey] and ex[akey].p and gf and gf.rows and NOW - (gf.at or -100) < 1 and not g.gp3_shown then
                -- mao guardada (ou trocando): no encaixe da arma, exatamente como no jogo do amigo
                local a = ex[akey]
                -- no jogo a mao guardada fica bem colada no encaixe: limita a distancia a 25 cm
                local ax, ay, az = a.x, a.y, a.z
                local al = math.sqrt(ax * ax + ay * ay + az * az)
                if al > 25 then ax, ay, az = ax * 25 / al, ay * 25 / al, az * 25 / al end
                local wx, wy, wz, wr = coop_life.anchor_world(gf, { x = ax, y = ay, z = az, p = a.p, yw = a.yw, rl = a.rl },
                    cfg.GunScale or 1)
                target = { x = wx, y = wy, z = wz, p = wr.Pitch, yw = wr.Yaw, rl = wr.Roll, ry = 0, sx = a.sx,
                           mesh = a.mesh, scale = a.scale }
                docked = "socket"
            elseif not target and fresh and ex[side:upper()] and gf and NOW - (gf.at or -100) < 1 and cfg.ShowDockedHands then
                -- mao guardada: presa no encaixe da arma, igual ao jogo
                local d = ex[side:upper()]
                target = { x = gf.x, y = gf.y, z = gf.z, p = gf.rot.Pitch, yw = gf.rot.Yaw, rl = gf.rot.Roll,
                           ry = d.ry, sx = d.sx, mesh = d.mesh }
                docked = "socket"
            elseif not target and fresh and ex[side:upper()] and cfg.ShowDockedHands then
                -- mao guardada: aparece no braco do Hazmat (sem cabo)
                local d = ex[side:upper()]
                local ox, oy, oz = ghost_cable_origin(g, side)
                target = { x = ox, y = oy, z = oz, p = 0, yw = (g.cyaw or 0), rl = 0, ry = d.ry, sx = d.sx, mesh = d.mesh }
                docked = true
            end
            if target and valid(g.body) then
                -- o modelo da mao que o amigo esta usando (azul, roxa, sinalizador...)
                local hm = nil
                if target.mesh and target.mesh ~= "" then
                    hm = coop.mesh_by_name and coop.mesh_by_name[target.mesh]
                    if not hm then
                        coop.mesh_try = coop.mesh_try or {}
                        if not coop.mesh_try[target.mesh] then
                            coop.mesh_try[target.mesh] = true
                            for _, dir in ipairs({ "/PoppyCore/PoppyGrabPack/Hands/Meshes/" }) do
                                local m = resolve_asset(dir .. target.mesh)
                                if m then
                                    coop.mesh_by_name = coop.mesh_by_name or {}
                                    coop.mesh_by_name[target.mesh] = { kind = "sk", mesh = m, name = target.mesh, ry = target.ry or 0, sx = target.sx or 1 }
                                    hm = coop.mesh_by_name[target.mesh]
                                end
                            end
                        end
                    end
                end
                hm = hm or coop.hand_mesh[side] or coop.hand_mesh[side == "l" and "r" or "l"]
                if hm and not valid(hm.mesh) then hm = nil end
                if not hm and valid(st.pawn) then
                    coop.rig_mesh = coop.rig_mesh or {}
                    if coop.rig_mesh[side] == nil then
                        coop.rig_mesh[side] = false
                        for _, cn in ipairs(side == "l" and { "LHand Rig", "RHand Rig" } or { "RHand Rig", "LHand Rig" }) do
                            local okc, rc = pcall(function() return st.pawn[cn] end)
                            local kind, m = mesh_of_component(okc and rc or nil)
                            if m and not coop.rig_mesh[side] then
                                local mats = {}
                                for i = 0, 5 do
                                    local okm, mt = pcall(function() return rc:GetMaterial(i) end)
                                    if okm and valid(mt) then mats[i] = mt end
                                end
                                coop.rig_mesh[side] = { kind = kind, mesh = m, name = obj_name(m) .. "#" .. cn, ry = 0, sx = 1, mats = mats }
                            end
                        end
                    end
                    hm = coop.rig_mesh[side] or nil
                end
                if valid(h.hand) and ((h.sphere and hm) or (hm and h.mesh_name and h.mesh_name ~= hm.name)) then
                    -- troca a bolinha (ou a mao antiga) pelo modelo certo
                    destroy_actor(h.hand)
                    h.hand, h.retry = nil, -100
                    h.r_per_sc, h.scale_now = nil, nil
                end
                if not valid(h.hand) and NOW >= (h.retry or -100) then
                    h.retry = NOW + 3
                    h.sphere = false
                    h.mesh_name = nil
                    if hm then
                        h.hand = spawn_mesh_actor(st.world, hm.kind, hm.mesh, target.x, target.y, target.z)
                        if valid(h.hand) then
                            h.mesh_name = hm.name
                            -- 3.9.3: tamanho do MODELO (o asset), antes de mostrar: a medida do desenho as vezes vinha
                            -- velha/zerada logo depois de trocar o modelo e a mao aparecia gigante
                            h.r_asset = nil
                            local okb, b = pcall(function() return hm.mesh:GetBounds() end)
                            if okb and b then
                                local r = tonumber(b.SphereRadius)
                                if not r and b.BoxExtent then
                                    local e = b.BoxExtent
                                    r = math.sqrt((e.X or 0) ^ 2 + (e.Y or 0) ^ 2 + (e.Z or 0) ^ 2)
                                end
                                if r and r > 0.5 then h.r_asset = r; h.r_per_sc = r end
                            end
                            set_hidden(h.hand, true)
                            h.hidden = true
                            -- mesmo giro/espelho que o jogo usa no modelo da mao
                            local comp = h.hand.SkeletalMeshComponent or h.hand.StaticMeshComponent
                            local ry = target.ry or hm.ry or 0
                            local sx = target.sx or hm.sx or 1
                            pcall(function() comp:K2_SetRelativeRotation({ Pitch = 0, Yaw = ry, Roll = 0 }, false, {}, true) end)
                            pcall(function() comp:SetRelativeScale3D({ X = sx, Y = 1, Z = 1 }) end)
                        end
                    end
                    if not valid(h.hand) then
                        local sph = resolve_asset(SPHERE)
                        if sph then
                            h.hand = spawn_mesh_actor(st.world, "sm", sph, target.x, target.y, target.z)
                            h.sphere = valid(h.hand)
                            if h.sphere then pcall(function() h.hand:SetActorScale3D({ X = 0.25, Y = 0.25, Z = 0.25 }) end) end
                        end
                    end
                    h.cx, h.cy, h.cz = target.x, target.y, target.z
                    h.hidden = nil
                end
                if docked then h.cx, h.cy, h.cz = target.x, target.y, target.z end
                if not docked and coop.cable_on() and not valid(h.cable) and NOW >= (h.cable_retry or -100) then
                    h.cable_retry = NOW + 3
                    local cyl = resolve_asset(CYLINDER)
                    if cyl then h.cable = spawn_mesh_actor(st.world, "sm", cyl, target.x, target.y, target.z) end
                    if valid(h.cable) then
                        -- cabo cinza-claro (aparece mesmo em lugares escuros)
                        local mat = resolve_asset("/Engine/BasicShapes/BasicShapeMaterial")
                        if mat then pcall(function()
                            local mid = h.cable.StaticMeshComponent:CreateDynamicMaterialInstance(0, mat, FName("None"))
                            if valid(mid) then mid:SetVectorParameterValue(FName("Color"), { R = 0.75, G = 0.78, B = 0.82, A = 1 }) end
                        end) end
                        pcall(function() h.cable.StaticMeshComponent:SetCollisionEnabled(0) end)
                    end
                end
                -- suaviza a mao ate a posicao recebida
                local a = math.min(1, dt * 18)
                h.cx = (h.cx or target.x) + (target.x - (h.cx or target.x)) * a
                h.cy = (h.cy or target.y) + (target.y - (h.cy or target.y)) * a
                h.cz = (h.cz or target.z) + (target.z - (h.cz or target.z)) * a
                local ox, oy, oz = ghost_cable_origin(g, side)
                local dx, dy, dz = h.cx - ox, h.cy - oy, h.cz - oz
                local len = math.sqrt(dx * dx + dy * dy + dz * dz)
                -- mao voltando para o braco: some quando chega no pulso (como no jogo)
                local close = (not docked) and len < 45
                if h.close_hidden ~= close then
                    h.close_hidden = close
                    if valid(h.hand) then set_hidden(h.hand, close) end
                    if valid(h.cable) and close then coop.hide_cable(h) h.cable_shown = false end
                end
                local yaw = math.deg(math.atan(dy, dx))
                local pitch = math.deg(math.atan(dz, math.sqrt(dx * dx + dy * dy)))
                if valid(h.hand) then
                    -- giro da mao: o mesmo da mao do amigo (presa na parede, voando...)
                    local hr = target.p and { Pitch = target.p, Yaw = target.yw, Roll = target.rl } or { Pitch = pitch, Yaw = yaw, Roll = 0 }
                    -- mao lancada um pouco menor que a de primeira pessoa (fica proporcional ao Hazmat)
                    -- lancada: exatamente o tamanho da mao no jogo do amigo; guardada: o da arma
                    local sc = target.scale or cfg.LaunchedHandScale or 1
                    if not docked then
                        sc = math.max(0.05, math.min(sc, (cfg.HandSpawnPaths and #cfg.HandSpawnPaths > 0) and 1.0 or 1.2))
                    end
                    -- guardada: a MESMA proporcao mao/arma do jogo do amigo (o jogo encolhe a mao guardada
                    -- para ~10% do modelo; a arma fica em 100%) x o tamanho da arma no Hazmat
                    if docked then
                        local ratio = target.scale or 0.1
                        if docked ~= "socket" then ratio = 1 end
                        sc = math.max(0.03, math.min(1.5, ratio)) * (cfg.DockedHandScale or 1) * (cfg.GunScale or 1)
                        -- 4.5.0: Caps. 1/2 com a arma de verdade do jogo (escala 0.45 no Hazmat): o jogo do amigo
                        -- deixa a mao guardada em 100% (so a arma de primeira pessoa e grande), entao aqui ela ficava
                        -- GIGANTE na ponta da arma. Agora segue o tamanho da arma de verdade.
                        if g.ggp and (valid(g.ggp.gun_l) or valid(g.ggp.gun_r)) then
                            sc = math.max(0.03, math.min(1, ratio)) * (tonumber(cfg.GameGrabpackScale) or 0.45)
                        end
                    end
                    -- giro/espelho do componente (guardada usa o do jogo; lancada ja vem pronta)
                    local hcomp = h.hand.SkeletalMeshComponent or h.hand.StaticMeshComponent
                    if hcomp and hm and hm.mats and h.mats_for ~= hm.name then
                        h.mats_for = hm.name
                        for i, mt in pairs(hm.mats) do
                            if valid(mt) then pcall(function() hcomp:SetMaterial(i, mt) end) end
                        end
                        h.cdesc = nil         -- 3.9.0: o material padrao apagava a cor do amigo: aplica a cor de novo

                    end
                    -- a cor da mao que o amigo lancou (o modelo pode ser o mesmo para todas as cores)
                    local cdesc = ex and (docked and (ex["c" .. side:upper()] or ex["c" .. side])
                        or (ex["c" .. side] or ex["c" .. side:upper()])) or nil
                    if hcomp and not h.sphere and cdesc and cdesc ~= "" and (h.cdesc ~= cdesc or h.cdesc_hand ~= h.hand) then
                        h.cdesc, h.cdesc_hand = cdesc, h.hand
                        local okm, res = pcall(coop.apply_mat_desc, hcomp, cdesc)
                        if okm and res then coop_log("handcolor", "Maos do amigo: com a cor da mao que ele lancou.") end
                    end
                    local want_ry, want_sx = target.ry or 0, target.sx or 1
                    if hcomp and not h.sphere and (h.ry_now ~= want_ry or h.sx_now ~= want_sx) then
                        h.ry_now, h.sx_now = want_ry, want_sx
                        pcall(function() hcomp:K2_SetRelativeRotation({ Pitch = 0, Yaw = want_ry, Roll = 0 }, false, {}, true) end)
                        pcall(function() hcomp:SetRelativeScale3D({ X = want_sx, Y = 1, Z = 1 }) end)
                    end
                    local px, py, pz = h.cx, h.cy, h.cz
                    if docked == "socket" then
                        h.cx, h.cy, h.cz = target.x, target.y, target.z
                        px, py, pz = target.x, target.y, target.z
                        hr = { Pitch = target.p, Yaw = target.yw, Roll = target.rl }
                    elseif docked and hm and not h.sphere then
                        -- guardada: pequena, no pulso do Hazmat, dedos seguindo o antebraco
                        local dx2, dy2, dz2 = ghost_arm_dir(g, side, h.cx, h.cy, h.cz)
                        local ax = hand_axis(hm, target.ry or hm.ry or 0, target.sx or hm.sx or 1)
                        sc = math.max(0.15, math.min(1, DOCKED_HAND_LEN / ax.len))
                        hr = rot_along(ax, dx2, dy2, dz2, g.cyaw or 0)
                        px, py, pz = h.cx - dx2 * 4, h.cy - dy2 * 4, h.cz - dz2 * 4
                    end
                    if hcomp and not h.sphere then
                        -- 3.8.6: mede o tamanho de verdade da mao desenhada (a cada 0,5 s) e nunca deixa passar do
                        -- limite (antes media uma vez so; com a medida errada a mao ficava gigante as vezes)
                        if h.scale_now and h.scale_now > 0 and NOW - (h.r_meas_at or -100) > 0.5 then
                            h.r_meas_at = NOW
                            local okb, br = pcall(function() return hcomp.Bounds.SphereRadius end)
                            -- nunca menor que o tamanho do modelo (medida velha/zerada deixava a mao gigante)
                            if okb and tonumber(br) and br > 0.5 then h.r_per_sc = math.max(br / h.scale_now, h.r_asset or 0) end
                        end
                        local maxr = (cfg.HandMaxRadius or 30) * (docked and 0.6 or 1)
                        if h.r_per_sc and h.r_per_sc > 0 then sc = math.min(sc, maxr / h.r_per_sc)
                        else sc = math.min(sc, 0.25) end          -- sem medida ainda: pequena (nunca gigante)
                        sc = math.min(sc, 1.5)
                    end
                    if h.scale_now ~= sc and not h.sphere then
                        h.scale_now = sc
                        pcall(function() h.hand:SetActorScale3D({ X = sc, Y = sc, Z = sc }) end)
                    end
                    coop.place(h.hand, { X = px, Y = py, Z = pz }, hr)
                    if h.hidden ~= false then set_hidden(h.hand, false) end
                end
                if valid(h.cable) and (docked or not coop.cable_on()) then
                    if h.cable_shown ~= false then coop.hide_cable(h) end
                    h.cable_shown = false
                elseif valid(h.cable) then
                    local was_off = h.cable_shown == false
                    h.cable_shown = true
                    if was_off then set_hidden(h.cable, false) end
                    -- cilindro de 100 cm em pe: deita na direcao da mao e estica ate ela
                    local mid = { X = ox + dx / 2, Y = oy + dy / 2, Z = oz + dz / 2 }
                    local crot = { Pitch = pitch - 90, Yaw = yaw, Roll = 0 }
                    if h.cable_stuck then
                        -- este jogo nao deixa mover o cilindro: cria de novo ja no lugar certo
                        -- (so quando o cabo mudou de verdade)
                        local k = math.floor(mid.X / 4) .. "," .. math.floor(mid.Y / 4) .. "," .. math.floor(mid.Z / 4)
                            .. "," .. math.floor(yaw) .. "," .. math.floor(pitch)
                        if h.cable_key ~= k and NOW - (h.cable_respawn or -100) > 0.05 then
                            h.cable_key, h.cable_respawn = k, NOW
                            local cyl = resolve_asset(CYLINDER)
                            local nc = cyl and spawn_mesh_actor(st.world, "sm", cyl, mid.X, mid.Y, mid.Z, crot)
                            if valid(nc) then
                                pcall(function() nc.StaticMeshComponent:SetCollisionEnabled(0) end)
                                local mat = resolve_asset("/Engine/BasicShapes/BasicShapeMaterial")
                                if mat then pcall(function()
                                    local mi = nc.StaticMeshComponent:CreateDynamicMaterialInstance(0, mat, FName("None"))
                                    if valid(mi) then mi:SetVectorParameterValue(FName("Color"), { R = 0.75, G = 0.78, B = 0.82, A = 1 }) end
                                end) end
                                destroy_actor(h.cable)
                                h.cable = nc
                            end
                        end
                    else
                        coop.place(h.cable, mid, crot)
                        -- confere se mexeu mesmo (uma vez por segundo)
                        if NOW - (h.cable_check or -100) > 1 and len > 60 then
                            h.cable_check = NOW
                            local okl, l = pcall(function() return h.cable:K2_GetActorLocation() end)
                            if okl and l and l.X and dist3(l.X, l.Y, l.Z, mid.X, mid.Y, mid.Z) > 25 then
                                h.cable_stuck = true
                                coop_log("cabo_preso", "Cabo da GrabPack: este capitulo nao deixa mover o cilindro; usando o modo alternativo.")
                            end
                        end
                    end
                    pcall(function() h.cable:SetActorScale3D({ X = 0.035, Y = 0.035, Z = math.max(0.01, len / 100) }) end)
                    if coop.rot_broken then
                        -- nada gira neste jogo: cabo feito de contas (bolinhas) do braco ate a mao
                        set_hidden(h.cable, true)
                        h.beads = h.beads or {}
                        local nb = math.max(2, math.min(40, math.floor(len / 25)))
                        local sph = resolve_asset(SPHERE)
                        for i = 1, nb do
                            if not valid(h.beads[i]) and sph then
                                h.beads[i] = spawn_mesh_actor(st.world, "sm", sph, ox, oy, oz)
                                if valid(h.beads[i]) then
                                    pcall(function() h.beads[i].StaticMeshComponent:SetCollisionEnabled(0) end)
                                    pcall(function() h.beads[i]:SetActorScale3D({ X = 0.045, Y = 0.045, Z = 0.045 }) end)
                                end
                            end
                            local bd = h.beads[i]
                            if valid(bd) then
                                local u = i / (nb + 1)
                                pcall(function() bd:K2_SetActorLocation({ X = ox + dx * u, Y = oy + dy * u, Z = oz + dz * u }, false, {}, true) end)
                                set_hidden(bd, false)
                            end
                        end
                        for i = nb + 1, #h.beads do if valid(h.beads[i]) then set_hidden(h.beads[i], true) end end
                    end
                    if h.hidden ~= false then set_hidden(h.cable, false) end
                end
                h.hidden = false
            elseif h.hidden == false then
                if valid(h.hand) then set_hidden(h.hand, true) end
                if valid(h.cable) then coop.hide_cable(h) end
                h.hidden = true
                h.cx = nil
            end
        end
    end
end

-- ---------- mochila simples (caixa escura nas costas) ----------
-- No Cap. 5 o amigo usa o Hazmat do jogo; se a mochila de verdade nao puder
-- ser copiada do seu personagem, poe uma mochila simples nas costas dele.
local BOXPACK = { loc = { 0, -22, 122 }, scale = { 0.36, 0.17, 0.44 } }   -- (malha virada para +Y)
-- mochilas de verdade do Cap. 5 (caminhos achados no indice de arquivos do jogo)
local REAL_PACKS = {
    "/Game/ch5_pro/Characters/FirstPersonPlayer/Mesh/SK_Grabpack3",
    "/Game/ch5_pro/Characters/FirstPersonPlayer/Mesh/SK_CinematicGrabpack",
}
-- tenta vestir a mochila de verdade no esqueleto do Hazmat (segue o corpo osso a osso);
-- so fica se os ossos baterem com os do Hazmat
local function try_real_pack(st, g)
    if not cfg.TryGamePacks then return nil end
    coop.real_pack_bad = coop.real_pack_bad or {}
    for _, path in ipairs(REAL_PACKS) do
        if not coop.real_pack_bad[path] then
            local mesh = resolve_asset(path)
            if not mesh then
                coop.real_pack_bad[path] = true
            else
                local a = spawn_mesh_actor(st.world, "sk", mesh, g.cx, g.cy, g.cz)
                local comp = a and a.SkeletalMeshComponent
                if valid(comp) then
                    pcall(function() comp:K2_AttachToComponent(g.comp, FName("None"), 2, 2, 2, false) end)
                    local shared = 0
                    for _, bone in ipairs({ "pelvis", "spine_01", "spine_03", "spine_05", "clavicle_l", "clavicle_r" }) do
                        local ok1, b1 = pcall(function() return comp:GetBoneIndex(FName(bone)) end)
                        local ok2, b2 = pcall(function() return g.comp:GetBoneIndex(FName(bone)) end)
                        if ok1 and ok2 and tonumber(b1) and tonumber(b1) >= 0 and tonumber(b2) and tonumber(b2) >= 0 then
                            shared = shared + 1
                        end
                    end
                    local led = shared >= 3 and (pcall(function() comp:SetLeaderPoseComponent(g.comp, true, false) end)
                        or pcall(function() comp:SetLeaderPoseComponent(g.comp) end)
                        or pcall(function() comp:SetMasterPoseComponent(g.comp) end))
                    if led then
                        coop_log("realpack", "Mochila do amigo: " .. path:match("[^/]+$") .. " vestida no esqueleto do Hazmat.")
                        return a
                    end
                    coop_log("realpack_bad" .. path, "Mochila " .. path:match("[^/]+$") .. " nao serve no Hazmat (ossos diferentes).")
                end
                destroy_actor(a)
                coop.real_pack_bad[path] = true
            end
        end
    end
    return nil
end

-- ---------- armas da GrabPack nos antebracos (modelo GrabPack2.fbx -> grabpack_mesh.lua) ----------
-- Cada arma fica no antebraco do Hazmat: o gatilho no pulso, o corpo da arma seguindo o
-- antebraco (cotovelo -> pulso) e o topo virado para frente (como segurar um gatilho com o
-- braco solto). A mangueira sai de tras da arma e vai ate as costas, na altura do ombro.
coop_life.gp_data = function()
    if coop_life.gp == nil then
        local ok, d = pcall(require, "grabpack_mesh")
        coop_life.gp = (ok and type(d) == "table" and d.gun_l) and d or false
        if not coop_life.gp then log("GrabPack: grabpack_mesh.lua nao encontrado (fica so a mochila).") end
    end
    return coop_life.gp or nil
end
local function v3(x, y, z) return { x = x, y = y, z = z } end
local function vnorm(a)
    local n = math.sqrt(a.x * a.x + a.y * a.y + a.z * a.z)
    if n < 1e-6 then return nil end
    return v3(a.x / n, a.y / n, a.z / n)
end
local function vdot(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end
local function vcross(a, b) return v3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) end
-- giro da Unreal a partir da frente (F) e do topo (U)
local function rot_xz(F, U)
    local pitch = math.deg(math.asin(math.max(-1, math.min(1, F.z))))
    local yaw = math.deg(math.atan(F.y, F.x))
    local sp, cp = math.sin(math.rad(pitch)), math.cos(math.rad(pitch))
    local sy, cy = math.sin(math.rad(yaw)), math.cos(math.rad(yaw))
    local Y0 = v3(-sy, cy, 0)
    local Z0 = v3(-sp * cy, -sp * sy, cp)
    return { Pitch = pitch, Yaw = yaw, Roll = math.deg(math.atan(vdot(U, Y0), vdot(U, Z0))) }
end
-- cotovelo, pulso e ombro do amigo (no mundo)
coop_life.arm_points = function(g, side)
    if g.kind == "hazmat" and valid(g.comp) then
        local function bone(n)
            local oke, ex = pcall(function() return g.comp:DoesSocketExist(FName(n)) end)
            if oke and ex == false then return nil end
            local ok, l = pcall(function() return g.comp:GetSocketLocation(FName(n)) end)
            if ok and l and (l.X ~= 0 or l.Y ~= 0 or l.Z ~= 0) then return v3(l.X, l.Y, l.Z) end
            return nil
        end
        local E, W = bone("lowerarm_" .. side), bone("hand_" .. side)
        local S = bone("upperarm_" .. side) or bone("clavicle_" .. side)
        if E and W and S then return E, W, S end
        return nil
    elseif g.kind == "proc" and g.hz then
        local lc, uc = g.hz["lowerarm_" .. side], g.hz["upperarm_" .. side]
        local d = coop_life.gp_data()
        if not (lc and uc and d and d.hazmat and d.hazmat[side]) then return nil end
        local okl, l = pcall(function() return lc:K2_GetComponentLocation() end)
        local oku, u = pcall(function() return uc:K2_GetComponentLocation() end)
        local okf, f = pcall(function() return lc:GetForwardVector() end)
        local okr, r = pcall(function() return lc:GetRightVector() end)
        local oku2, up = pcall(function() return lc:GetUpVector() end)
        if not (okl and l and oku and u and okf and f and okr and r and oku2 and up) then return nil end
        local o = d.hazmat[side].wrist
        local W = v3(l.X + o[1] * f.X + o[2] * r.X + o[3] * up.X,
                     l.Y + o[1] * f.Y + o[2] * r.Y + o[3] * up.Y,
                     l.Z + o[1] * f.Z + o[2] * r.Z + o[3] * up.Z)
        return v3(l.X, l.Y, l.Z), W, v3(u.X, u.Y, u.Z)
    end
    return nil
end
-- ===== GrabPack de primeira pessoa do proprio jogo, com os ossos posicionados pelo mod =====
-- O modelo que o jogador ve nos braços (ex.: SK_FirstPersonPlayer_Grabpack_02) tem um osso por
-- arma, gatilho, encaixe da mao e pedaco de tubo. Ele vira um PoseableMesh no amigo: cada arma
-- vai para o antebraco do Hazmat (gatilho no pulso) e os tubos fazem uma curva ate as costas.
local function m_rows(R) return { v3(R[1].x, R[1].y, R[1].z), v3(R[2].x, R[2].y, R[2].z), v3(R[3].x, R[3].y, R[3].z) } end
local function rot_rows(r)
    local P, Y, R = math.rad(r.Pitch or 0), math.rad(r.Yaw or 0), math.rad(r.Roll or 0)
    local SP, CP, SY, CY, SR, CR = math.sin(P), math.cos(P), math.sin(Y), math.cos(Y), math.sin(R), math.cos(R)
    return { v3(CP * CY, CP * SY, SP), v3(SR * SP * CY - CR * SY, SR * SP * SY + CR * CY, -SR * CP),
             v3(-(CR * SP * CY + SR * SY), CY * SR - CR * SP * SY, CR * CP) }
end
-- gira o vetor a em volta do eixo k (unitario) pelo angulo cujo cos/sin sao c/s
local function rodrigues(a, k, c, s)
    local kx = vcross(k, a)
    local kd = vdot(k, a) * (1 - c)
    return v3(a.x * c + kx.x * s + k.x * kd, a.y * c + kx.y * s + k.y * kd, a.z * c + kx.z * s + k.z * kd)
end
coop_life.fp = { tried = {}, info = nil }
-- encaixe da mao na SUA arma (no mundo)
coop_life.my_anchor = function(side)
    local info = coop_life.fp.info
    if not info or not valid(info.comp) then return nil end
    local sd = info.sides[side]
    if not sd or not sd.anchor then return nil end
    local okl, l = pcall(function() return info.comp:GetSocketLocation(FName(sd.anchor)) end)
    local okr, r = pcall(function() return info.comp:GetSocketRotation(FName(sd.anchor)) end)
    if not (okl and l and okr and r) then return nil end
    local oks, sc = pcall(function() return info.comp:K2_GetComponentScale() end)
    local s = (oks and sc and math.abs(sc.Y or 1)) or 1
    if s < 0.01 then s = 1 end
    return { p = v3(l.X, l.Y, l.Z), rows = rot_rows(r), s = s }
end
-- mao em relacao ao encaixe (posicao e giro no espaco do encaixe)
coop_life.anchor_rel = function(rec, anc)
    local R = anc.rows
    local dp = v3(rec.mx - anc.p.x, rec.my - anc.p.y, rec.mz - anc.p.z)
    local H = rot_rows({ Pitch = rec.mp, Yaw = rec.myw, Roll = rec.mrl })
    local function loc(a) return v3(vdot(a, R[1]), vdot(a, R[2]), vdot(a, R[3])) end
    local r = rot_xz(loc(H[1]), loc(H[3]))
    local lp = loc(dp)
    local s = anc.s or 1
    -- posicao e tamanho divididos pela escala da arma: no amigo a arma tem o tamanho do modelo
    rec.rel = { x = lp.x / s, y = lp.y / s, z = lp.z / s, p = r.Pitch, yw = r.Yaw, rl = r.Roll, s = (rec.ms or 1) / s }
    if not coop_life.scale_logged then
        coop_life.scale_logged = true
        log(string.format("GrabPack: escala da arma %.2f, escala da mao %.2f (mao/arma = %.2f)", s, rec.ms or 1, (rec.ms or 1) / s))
    end
end
-- do espaco do encaixe do Hazmat para o mundo
coop_life.anchor_world = function(gf, rel, sc)
    local R = gf.rows
    local function wv(a) return v3(a.x * R[1].x + a.y * R[2].x + a.z * R[3].x,
                                   a.x * R[1].y + a.y * R[2].y + a.z * R[3].y,
                                   a.x * R[1].z + a.y * R[2].z + a.z * R[3].z) end
    local p = wv(v3(rel.x * sc, rel.y * sc, rel.z * sc))
    local H = rot_rows({ Pitch = rel.p, Yaw = rel.yw, Roll = rel.rl })
    local r = rot_xz(wv(H[1]), wv(H[3]))
    return gf.x + p.x, gf.y + p.y, gf.z + p.z, r
end
-- acha o modelo da GrabPack do SEU jogador e os ossos de cada lado
coop_life.fp_find = function(st)
    local fp = coop_life.fp
    if fp.info ~= nil or fp.searched_at and NOW - fp.searched_at < 10 then return fp.info end
    fp.searched_at = NOW
    local skc = find_object("/Script/Engine.SkeletalMeshComponent")
    local comps = {}
    pcall(function() comps[#comps + 1] = st.pawn.Mesh end)
    if skc then
        local ok, list = pcall(function() return st.pawn:K2_GetComponentsByClass(skc) end)
        if ok and list then pcall(function() for _, c in pairs(list) do comps[#comps + 1] = c end end) end
    end
    for _, c in ipairs(comps) do
        local okm, mesh = pcall(function() return c.SkeletalMesh or c.SkinnedAsset end)
        if not (okm and valid(mesh)) then okm, mesh = pcall(function() return c:GetSkeletalMeshAsset() end) end
        if okm and valid(mesh) and not fp.tried[full_name(mesh)] then
            fp.tried[full_name(mesh)] = true
            local okn, n = pcall(function() return c:GetNumBones() end)
            local names = {}
            if okn and tonumber(n) then
                for i = 0, n - 1 do
                    local okb, bn = pcall(function() return c:GetBoneName(i) end)
                    if okb and bn then names[#names + 1] = (type(bn) == "string") and bn or bn:ToString() end
                end
            end
            local sides = {}
            for _, S in ipairs({ "L", "R" }) do
                local sd = { tubes = {} }
                for _, bn in ipairs(names) do
                    local low = bn:lower()
                    local mine = bn:find("_" .. S .. "_", 1, true) or bn:find("^" .. S .. "_") or bn:find("_" .. S .. "$")
                    if mine then
                        if low:find("gun", 1, true) and not low:find("tube", 1, true) then sd.gun = sd.gun or bn end
                        if low:find("trigger", 1, true) then sd.trigger = bn end
                        if low:find("handattachment_pivot", 1, true) then sd.front = bn
                        elseif low:find("handattachment", 1, true) and low:sub(1, 4) == "sct_" then sd.socket = bn
                        elseif low:find("handattachment", 1, true) then sd.attach = bn end
                        local tn = low:match("tube_(%d+)")
                        if tn then sd.tubes[#sd.tubes + 1] = { n = tonumber(tn) + (low:find("end", 1, true) and 0.5 or 0), name = bn } end
                    end
                end
                table.sort(sd.tubes, function(a, b) return a.n < b.n end)
                sd.front = sd.front or sd.attach
                sd.anchor = sd.attach or sd.front     -- osso onde o jogo prende a mao (SCT_ e soquete, nao osso)
                if sd.gun and sd.front and #sd.tubes >= 2 then sides[S == "L" and "l" or "r"] = sd end
            end
            if sides.l and sides.r then
                fp.info = { mesh = mesh, sides = sides, comp = c }
                log("GrabPack do jogo encontrada no seu personagem: " .. obj_name(mesh) .. " (" .. #names .. " ossos).")
                return fp.info
            end
        end
    end
    if NOW - (fp.first or NOW) > 60 then fp.info = false end
    fp.first = fp.first or NOW
    return nil
end
coop_life.fp_spawn = function(g, info)
    local pcls = find_object("/Script/Engine.PoseableMeshComponent")
    if not pcls then return nil end
    local IDT = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = 0, Y = 0, Z = 0 }, Scale3D = { X = 1, Y = 1, Z = 1 } }
    local ok, comp = pcall(function() return g.body:AddComponentByClass(pcls, false, IDT, false) end)
    if not ok or not valid(comp) then return nil end
    local set = pcall(function() comp:SetSkinnedAssetAndUpdate(info.mesh, true) end)
        or pcall(function() comp:SetSkeletalMesh(info.mesh, true) end)
        or pcall(function() comp:SetSkeletalMeshAsset(info.mesh) end)
    if not set then pcall(function() comp:K2_DestroyComponent(comp) end) return nil end
    pcall(function() comp:SetCollisionEnabled(0) end)
    pcall(function() comp:SetCastShadow(true) end)
    pcall(function() comp:SetBoundsScale(4) end)            -- nao some da tela com os ossos longe
    pcall(function() comp:SetHiddenInGame(true, false) end)  -- aparece depois de posicionado
    return comp
end
-- le a pose original (espaco do componente) dos ossos usados
coop_life.fp_bind = function(comp, sd)
    local function bl(n)
        local okl, l = pcall(function() return comp:GetBoneLocationByName(FName(n), 1) end)
        local okr, r = pcall(function() return comp:GetBoneRotationByName(FName(n), 1) end)
        if okl and l and okr and r then return { p = v3(l.X, l.Y, l.Z), r = rot_rows(r) } end
        return nil
    end
    local b = { gun = bl(sd.gun), front = bl(sd.front), tubes = {} }
    b.anchor = (sd.anchor and bl(sd.anchor)) or b.front
    -- osso sem posicao (0,0,0) = nao existe neste modelo: usa a frente da arma
    if not b.anchor or (math.abs(b.anchor.p.x) + math.abs(b.anchor.p.y) + math.abs(b.anchor.p.z)) < 1 then b.anchor = b.front end
    if sd.trigger then b.trigger = bl(sd.trigger) end
    for i, t in ipairs(sd.tubes) do b.tubes[i] = bl(t.name) end
    if not (b.gun and b.front and b.tubes[1] and b.tubes[2]) then return nil end
    local X = vnorm(v3(b.front.p.x - b.tubes[1].p.x, b.front.p.y - b.tubes[1].p.y, b.front.p.z - b.tubes[1].p.z))
    if not X or (math.abs(b.front.p.x) + math.abs(b.front.p.y) + math.abs(b.front.p.z)) < 1 then return nil end
    local Z = vnorm(v3(-X.x * X.z, -X.y * X.z, 1 - X.z * X.z)) or v3(0, 0, 1)
    b.G = { X, vcross(Z, X), Z }                       -- referencia da arma na pose original
    b.O = b.front.p
    b.grip = b.trigger and b.trigger.p or b.front.p
    return b
end
-- pose de cada quadro. Devolve a posicao/giro do encaixe da mao (para a mao e o cabo)
coop_life.fp_pose = function(g, comp, sd, b, W, F, U, S, fwd, sc)
    local Y = vcross(U, F)
    local Gw = { F, Y, U }
    local function to_g(v) return v3(vdot(v, b.G[1]), vdot(v, b.G[2]), vdot(v, b.G[3])) end
    local function from_g(c) return v3(c.x * Gw[1].x + c.y * Gw[2].x + c.z * Gw[3].x,
                                        c.x * Gw[1].y + c.y * Gw[2].y + c.z * Gw[3].y,
                                        c.x * Gw[1].z + c.y * Gw[2].z + c.z * Gw[3].z) end
    local gc = to_g(v3(b.grip.x - b.O.x, b.grip.y - b.O.y, b.grip.z - b.O.z))
    local gw = from_g(gc)
    local O = v3(W.x - gw.x * sc, W.y - gw.y * sc, W.z - gw.z * sc)
    local function place(p)
        local c = from_g(to_g(v3(p.x - b.O.x, p.y - b.O.y, p.z - b.O.z)))
        return v3(O.x + c.x * sc, O.y + c.y * sc, O.z + c.z * sc)
    end
    local function rot_of(rows) local r = { from_g(to_g(rows[1])), from_g(to_g(rows[2])), from_g(to_g(rows[3])) } return r end
    local function set_bone(name, pos, rows)
        local rr = rot_xz(rows[1], rows[3])
        pcall(function() comp:SetBoneRotationByName(FName(name), rr, 0) end)
        pcall(function() comp:SetBoneLocationByName(FName(name), { X = pos.x, Y = pos.y, Z = pos.z }, 0) end)
    end
    -- arma (leva junto gatilho, lanterna, encaixe da mao)
    set_bone(sd.gun, place(b.gun.p), rot_of(b.gun.r))
    pcall(function() comp:SetBoneScaleByName(FName(sd.gun), { X = sc, Y = sc, Z = sc }, 0) end)
    -- tubos: o primeiro preso na arma; os outros numa curva ate as costas
    local t1 = place(b.tubes[1].p)
    set_bone(sd.tubes[1].name, t1, rot_of(b.tubes[1].r))
    local P3 = v3(S.x - fwd.x * 16, S.y - fwd.y * 16, S.z - 4)
    local P1 = v3(t1.x - F.x * 18 + U.x * 4, t1.y - F.y * 18 + U.y * 4, t1.z - F.z * 18 + U.z * 4)
    local n = #sd.tubes
    local prev = t1
    for i = 2, n do
        local u = (i - 1) / (n - 1)
        local a, bq, c = (1 - u) * (1 - u), 2 * (1 - u) * u, u * u
        local pos = v3(a * t1.x + bq * P1.x + c * P3.x, a * t1.y + bq * P1.y + c * P3.y, a * t1.z + bq * P1.z + c * P3.z)
        local bt = b.tubes[i]
        if bt then
            local rows = rot_of(bt.r)
            -- vira o osso para seguir a curva (a partir da direcao que ele tinha na pose original)
            local bprev = b.tubes[i - 1]
            local d0 = vnorm(from_g(to_g(v3(bt.p.x - bprev.p.x, bt.p.y - bprev.p.y, bt.p.z - bprev.p.z))))
            local d1 = vnorm(v3(pos.x - prev.x, pos.y - prev.y, pos.z - prev.z))
            if d0 and d1 then
                local k = vcross(d0, d1)
                local sn = math.sqrt(vdot(k, k))
                local cs = vdot(d0, d1)
                if sn > 1e-4 then
                    k = v3(k.x / sn, k.y / sn, k.z / sn)
                    rows = { rodrigues(rows[1], k, cs, sn), rodrigues(rows[2], k, cs, sn), rodrigues(rows[3], k, cs, sn) }
                end
            end
            set_bone(sd.tubes[i].name, pos, rows)
            pcall(function() comp:SetBoneScaleByName(FName(sd.tubes[i].name), { X = sc, Y = sc, Z = sc }, 0) end)
        end
        prev = pos
    end
    -- encaixe da mao (onde o jogo prende a mao guardada e de onde sai o cabo)
    local fr = place(b.anchor.p)
    local rows = rot_of(b.anchor.r)
    return fr, rot_xz(rows[1], rows[3]), rows
end

-- mostra/esconde tudo da GrabPack de um amigo (ele ainda nao pegou a GrabPack no jogo)
coop_life.gp_visible = function(g, vis)
    if g.gp_vis == vis then return end
    g.gp_vis = vis
    local function comp_vis(c)
        if valid(c) then pcall(function() c:SetHiddenInGame(not vis, false) end) end
    end
    if not vis or g.fp_shown then comp_vis(g.fpcomp) end
    if not vis or g.gp3_shown then comp_vis(g.gp3) end
    if g.guns then comp_vis(g.guns.l) comp_vis(g.guns.r) end
    comp_vis(g.hz_pack)
    comp_vis(g.nicepack)
    for _, a in ipairs({ g.pack, g.hoses and g.hoses.l, g.hoses and g.hoses.r,
                         (g.boxpack ~= g.body) and g.boxpack or nil }) do
        if valid(a) then set_hidden(a, not vis) end
    end
    for _, a in ipairs(coop_life.game_gp_actors(g)) do set_hidden(a, (not vis) or g.spec_hidden == true) end
    for _, sd in ipairs({ "l", "r" }) do
        local h = g.hands and g.hands[sd]
        if h and not vis then
            if valid(h.hand) then set_hidden(h.hand, true) end
            if valid(h.cable) then coop.hide_cable(h) end
            h.hidden, h.cable_shown, h.close_hidden = true, false, nil
        end
    end
    log((vis and "GrabPack do amigo aparece (ele tem a GrabPack)." or "GrabPack do amigo escondida (ele ainda nao tem a GrabPack)."))
end
coop_life.has_gp = function(id)
    local ex = coop.remote_extra[id]
    if not ex or NOW - (ex.at or -100) > 3 then return true end
    if ex.gp ~= false then
        ex.gp_off_since = nil
        return true
    end
    ex.gp_off_since = ex.gp_off_since or NOW
    return NOW - ex.gp_off_since < 6
end


-- ---------- GrabPack de terceira pessoa de verdade (SK_Grabpack3 do Cap. 5) ----------
-- Mochila nas costas do Hazmat, tubos ate os antebracos, armas nos antebracos e as maos na ponta.
-- A mao some da arma quando o amigo a lanca (a mao voando e o cabo sao desenhados a parte).
coop_life.gp3_mesh = function()
    if coop_life.gp3_asset and valid(coop_life.gp3_asset) then return coop_life.gp3_asset end
    if coop_life.gp3_asset == false or NOW - (coop_life.gp3_tried or -100) < 10 then return nil end
    coop_life.gp3_tried = NOW
    for _, p in ipairs(cfg.Grabpack3Paths or {}) do
        local m = resolve_asset(p)
        if m then
            coop_life.gp3_asset = m
            log("GrabPack do amigo: modelo de verdade (" .. p .. ").")
            return m
        end
    end
    coop_life.gp3_fail = (coop_life.gp3_fail or 0) + 1
    if coop_life.gp3_fail >= 3 then
        coop_life.gp3_asset = false
        log("GrabPack do amigo: modelo de verdade nao encontrado neste capitulo (so a mao lancada aparece).")
    end
    return nil
end

coop_life.gp3_bind = function(comp)
    local function bl(n)
        local okl, l = pcall(function() return comp:GetBoneLocationByName(FName(n), 1) end)
        local okr, r = pcall(function() return comp:GetBoneRotationByName(FName(n), 1) end)
        if okl and l and okr and r then return { p = v3(l.X, l.Y, l.Z), r = rot_rows(r) } end
        return nil
    end
    local b = { pelvis = bl("pelvis"), sides = {} }
    if not b.pelvis then return nil end
    for _, S in ipairs({ "l", "r" }) do
        local sd = { chain = {} }
        for _, n in ipairs({ "arm_01_", "arm_02_", "arm_03_", "arm_04_", "arm_05_", "arm_06_", "arm_end_" }) do
            local bb = bl(n .. S)
            if bb then sd.chain[#sd.chain + 1] = { name = n .. S, b = bb } end
        end
        sd.forearm, sd.wrist, sd.hand = bl("forearm_" .. S), bl("wrist_01_" .. S), bl("hand_01_" .. S)
        if not (sd.forearm and sd.wrist and #sd.chain >= 3) then return nil end
        b.sides[S] = sd
    end
    return b
end

coop_life.gp3_pose = function(g, comp, b)
    local okl, cl = pcall(function() local v = comp:K2_GetComponentLocation() return v3(v.X, v.Y, v.Z) end)
    local okr, cr = pcall(function() local r = comp:K2_GetComponentRotation() return { Pitch = r.Pitch, Yaw = r.Yaw, Roll = r.Roll } end)
    if not (okl and cl and okr and cr) then return false end
    local oks, cs = pcall(function() return comp:K2_GetComponentScale().X end)
    local s = (oks and tonumber(cs)) or 1
    local R = rot_rows(cr)
    local function wdir(a) return v3(a.x * R[1].x + a.y * R[2].x + a.z * R[3].x,
                                     a.x * R[1].y + a.y * R[2].y + a.z * R[3].y,
                                     a.x * R[1].z + a.y * R[2].z + a.z * R[3].z) end
    local function wpos(a) local d = wdir(a) return v3(cl.x + d.x * s, cl.y + d.y * s, cl.z + d.z * s) end
    local function wrows(rows) return { wdir(rows[1]), wdir(rows[2]), wdir(rows[3]) } end
    local function sub(a, c) return v3(a.x - c.x, a.y - c.y, a.z - c.z) end
    local function sock(n)
        -- osso que nao existe devolve o centro do boneco: confere antes
        local oke, ex = pcall(function() return g.comp:DoesSocketExist(FName(n)) end)
        if oke and ex == false then return nil end
        local ok, l = pcall(function() local v = g.comp:GetSocketLocation(FName(n)) return v3(v.X, v.Y, v.Z) end)
        if ok and l and (l.x ~= 0 or l.y ~= 0 or l.z ~= 0) then return l end
        return nil
    end
    local function turn(rows, d0, d1)
        -- gira a pose original para que a direcao d0 vire d1
        d0, d1 = vnorm(d0), vnorm(d1)
        if not d0 or not d1 then return rows end
        local k = vcross(d0, d1)
        local sn = math.sqrt(vdot(k, k))
        if sn < 1e-4 then return rows end
        k = v3(k.x / sn, k.y / sn, k.z / sn)
        local c = vdot(d0, d1)
        return { rodrigues(rows[1], k, c, sn), rodrigues(rows[2], k, c, sn), rodrigues(rows[3], k, c, sn) }
    end
    local function set_bone(name, pos, rows)
        pcall(function() comp:SetBoneRotationByName(FName(name), rot_xz(rows[1], rows[3]), 0) end)
        pcall(function() comp:SetBoneLocationByName(FName(name), { X = pos.x, Y = pos.y, Z = pos.z }, 0) end)
    end
    -- mochila: no meio das costas (acompanha o balanco do corpo)
    local sp = sock("spine_04") or sock("spine_03")
    if not sp then return false end
    local off = wdir(v3(0, cfg.GP3Back or 20, cfg.GP3Up or -4))
    local P = v3(sp.x + off.x * s, sp.y + off.y * s, sp.z + off.z * s)
    set_bone("pelvis", P, wrows(b.pelvis.r))
    local pshift = sub(P, wpos(b.pelvis.p))
    local gsc = cfg.GP3GunScale or 0.8
    local exg = coop.remote_extra[g.id or -1]
    local fresh = exg and NOW - (exg.at or -100) < 1.5
    g.gun_front = g.gun_front or {}
    for _, gs in ipairs({ "l", "r" }) do
        local sd = b.sides[gs]
        local hs = cfg.GP3SwapSides and (gs == "l" and "r" or "l") or gs
        local E, H = sock("lowerarm_" .. hs), sock("hand_" .. hs)
        if E and H then
            local dir = vnorm(sub(H, E)) or wdir(v3(0, 0, -1))
            local L0 = math.sqrt(vdot(sub(sd.wrist.p, sd.forearm.p), sub(sd.wrist.p, sd.forearm.p))) * s * gsc
            local tip = v3(H.x + dir.x * (cfg.GP3TipOut or 6), H.y + dir.y * (cfg.GP3TipOut or 6), H.z + dir.z * (cfg.GP3TipOut or 6))
            local start = v3(tip.x - dir.x * L0, tip.y - dir.y * L0, tip.z - dir.z * L0)
            -- tubos: da lateral da mochila ate o comeco da arma, numa curva para tras e para baixo
            local a1 = wpos(sd.chain[1].b.p)
            a1 = v3(a1.x + pshift.x, a1.y + pshift.y, a1.z + pshift.z)
            local bk = wdir(v3(0, 10, -14))
            local C = v3((a1.x + start.x) / 2 + bk.x * s, (a1.y + start.y) / 2 + bk.y * s, (a1.z + start.z) / 2 + bk.z * s)
            local n = #sd.chain
            local prev = a1
            for i = 2, n do
                local u = (i - 1) / (n - 1)
                local q0, q1, q2 = (1 - u) * (1 - u), 2 * (1 - u) * u, u * u
                local pos = v3(q0 * a1.x + q1 * C.x + q2 * start.x, q0 * a1.y + q1 * C.y + q2 * start.y, q0 * a1.z + q1 * C.z + q2 * start.z)
                local ref = sd.chain[i].b
                local d0 = wdir(sub(ref.p, sd.chain[i - 1].b.p))
                set_bone(sd.chain[i].name, pos, turn(wrows(ref.r), d0, sub(pos, prev)))
                prev = pos
            end
            -- arma no antebraco (leva junto o pulso e a mao)
            local frows = turn(wrows(sd.forearm.r), wdir(sub(sd.wrist.p, sd.forearm.p)), dir)
            set_bone("forearm_" .. gs, start, frows)
            pcall(function() comp:SetBoneScaleByName(FName("forearm_" .. gs), { X = gsc, Y = gsc, Z = gsc }, 1) end)
            -- mao lancada pelo amigo: some da ponta da arma
            local flying = fresh and exg[hs] and exg[hs].x
            local hsc = flying and 0.001 or 1
            if sd.hand and g["gp3_hand_" .. gs] ~= hsc then
                g["gp3_hand_" .. gs] = hsc
                pcall(function() comp:SetBoneScaleByName(FName("hand_01_" .. gs), { X = hsc, Y = hsc, Z = hsc }, 1) end)
            end
            g.gun_front[hs] = { x = tip.x, y = tip.y, z = tip.z, rot = rot_xz(frows[1], frows[3]), rows = frows, at = NOW }
        end
    end
    return true
end

coop_life.gp3_update = function(st)
    if not cfg.ShowGrabpack or not cfg.Grabpack3 then return false end
    local mesh = coop_life.gp3_mesh()
    if not mesh then return false end
    for _, g in pairs(ghosts) do
        if valid(g.body) and g.kind == "hazmat" and valid(g.comp) and not g.spec_hidden then
            if not valid(g.gp3) and NOW >= (g.gp3_retry or -100) then
                g.gp3_retry = NOW + 10
                local pcls = find_object("/Script/Engine.PoseableMeshComponent")
                local IDT = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = 0, Y = 0, Z = 0 }, Scale3D = { X = 1, Y = 1, Z = 1 } }
                local ok, comp = false, nil
                if pcls then ok, comp = pcall(function() return g.body:AddComponentByClass(pcls, false, IDT, false) end) end
                if ok and valid(comp) then
                    local set = pcall(function() comp:SetSkinnedAssetAndUpdate(mesh, true) end)
                        or pcall(function() comp:SetSkeletalMesh(mesh, true) end)
                        or pcall(function() comp:SetSkeletalMeshAsset(mesh) end)
                    if set then
                        pcall(function() comp:SetCollisionEnabled(0) end)
                        pcall(function() comp:SetBoundsScale(4) end)
                        pcall(function() comp:SetHiddenInGame(true, false) end)
                        pcall(assets.game_material, comp, "grabpack")
                        g.gp3, g.gp3_bind, g.gp3_shown = comp, nil, false
                        g.gp3_hand_l, g.gp3_hand_r = nil, nil
                    else
                        pcall(function() comp:K2_DestroyComponent(comp) end)
                    end
                end
            end
            local comp = g.gp3
            if valid(comp) then
                if not g.gp3_bind then
                    g.gp3_bind = coop_life.gp3_bind(comp)
                    if not g.gp3_bind and not g.gp3_bad then
                        g.gp3_bad = true
                        log("GrabPack do amigo: os ossos do modelo nao sao os esperados.")
                    end
                end
                if g.gp3_bind and g.gp_vis ~= false then
                    local okp, posed = pcall(coop_life.gp3_pose, g, comp, g.gp3_bind)
                    if okp and posed and not g.gp3_shown then
                        g.gp3_shown = true
                        pcall(function() comp:SetHiddenInGame(false, false) end)
                        coop_log("gp3", "GrabPack do amigo: mochila, tubos, armas e maos do Cap. 5.")
                    end
                end
            end
        end
    end
    return true
end

-- ---------- 4.4.0: GrabPack do amigo feita com as pecas do PROPRIO jogo (Caps. 1 e 2) ----------
-- Os Caps. 1 e 2 tem a GrabPack da mesa em pecas separadas (hand_launcher_backpack, _L_gun, _R_gun), todas no
-- mesmo espaco: frente = +Y, esquerda = +X, cima = +Z; o tanque nas costas no centro, as alcas indo para a frente
-- sobre os ombros e as armas na frente (Y 79..168). Medido dos arquivos do jogo e do corpo do Hazmat (costas a
-- ~12 cm da coluna, peito a ~17 cm): escala 0.45 encaixa as alcas no peito.
coop_life.GAME_GP_DEF = {
    pack = "/Game/Assets/Meshes/hand_launcher/hand_launcher_backpack",
    gun = { l = "/Game/Assets/Meshes/hand_launcher/hand_launcher_L_gun", r = "/Game/Assets/Meshes/hand_launcher/hand_launcher_R_gun" },
    -- 4.5.0: o cano (por onde sai o cabo) fica em Z = 0 na peca (medido: a boca do cano vai de Z -7.6 a 7.6 em
    -- Y 165..168); o -15 de antes era o meio da caixa inteira (com o cabo de segurar) e o cabo saia ~7 cm abaixo
    gx = { l = 65, r = -65 }, gun_front_y = 168, gun_rear_y = 79, gun_z = 0,
}
coop_life.GAME_GP = { Poppy_Playtime = true, Playtime_Prototype4 = true }
coop_life.game_gp_actors = function(g)
    local t = {}
    local q = g.ggp
    if q then
        for _, k in ipairs({ "pack", "gun_l", "gun_r", "hose_l", "hose_r" }) do
            if valid(q[k]) then t[#t + 1] = q[k] end
        end
    end
    return t
end
coop_life.game_gp_mesh = function(path)
    coop_life.ggp_mesh = coop_life.ggp_mesh or {}
    local m = coop_life.ggp_mesh[path]
    if m == nil then
        m = resolve_asset(path) or false
        coop_life.ggp_mesh[path] = m
        if not m then log("GrabPack do amigo: peca do jogo nao carregou (" .. path .. ").") end
    end
    return m or nil
end
coop_life.game_gp_update = function(st)
    if cfg.GameGrabpack == false or not coop_life.GAME_GP[CHAPTER] then return false end
    local D = coop_life.GAME_GP_DEF
    local S = tonumber(cfg.GameGrabpackScale) or 0.45
    for id, g in pairs(ghosts) do
        -- tambem no boneco montado pelo mod (proc): a mochila vai no tronco dele (frente = +X)
        local proc_torso = (g.kind == "proc" and g.hz and g.hz.torso and OBJ.live(g.hz.torso)) and g.hz.torso or nil
        if valid(g.body) and ((g.kind == "hazmat" and valid(g.comp)) or proc_torso) then
            g.ggp = g.ggp or {}
            local q = g.ggp
            local hide = (g.gp_vis == false) or g.spec_hidden == true
            -- mochila: presa no corpo, atras do osso da coluna
            if proc_torso and not valid(q.pack) and NOW >= (q.pack_retry or -100) then
                q.pack_retry = NOW + 10
                local mesh = coop_life.game_gp_mesh(D.pack)
                local a = mesh and spawn_mesh_actor(st.world, "sm", mesh, g.cx or 0, g.cy or 0, g.cz or 0)
                if a then
                    pcall(function() a:SetActorEnableCollision(false) end)
                    local okat = pcall(function() a:K2_AttachToComponent(proc_torso, FName("None"), 2, 2, 1, false) end)
                    -- a peca tem a frente em +Y; o tronco do boneco montado tem a frente em +X: gira -90
                    pcall(function() a:K2_SetActorRelativeLocation({ X = -20, Y = 0, Z = 38 }, false, {}, true) end)
                    pcall(function() a:K2_SetActorRelativeRotation({ Pitch = 0, Yaw = -90, Roll = 0 }, false, {}, true) end)
                    pcall(function() a:SetActorRelativeScale3D({ X = S, Y = S, Z = S }) end)
                    if okat then
                        q.pack = a
                        if hide then set_hidden(a, true) end
                        coop_log("ggp_pack_proc", "GrabPack do amigo: mochila de verdade do jogo nas costas do boneco montado.")
                    else
                        destroy_actor(a)
                    end
                end
            end
            if g.kind == "hazmat" and valid(g.comp) and not valid(q.pack) and NOW >= (q.pack_retry or -100) then
                q.pack_retry = NOW + 10
                local mesh = coop_life.game_gp_mesh(D.pack)
                local sx, sy, sz = nil, nil, nil
                for _, bone in ipairs({ "spine_03", "spine_04", "spine_02", "spine_05" }) do
                    local oke, ex = pcall(function() return g.comp:DoesSocketExist(FName(bone)) end)
                    if not sx and (not oke or ex == true) then
                        local okt, t = pcall(function() return g.comp:GetSocketTransform(FName(bone), 2) end)
                        local tr = okt and t and (t.Translation or (t.GetLocation and t:GetLocation())) or nil
                        if tr and tr.Z and (tr.X ~= 0 or tr.Y ~= 0 or tr.Z ~= 0) then sx, sy, sz = tr.X, tr.Y, tr.Z end
                    end
                end
                if not sx then sx, sy, sz = 0, 0, 135 end          -- altura da coluna do Hazmat (medida do modelo)
                if mesh then
                    local a = spawn_mesh_actor(st.world, "sm", mesh, g.cx or 0, g.cy or 0, g.cz or 0)
                    if a then
                        pcall(function() a:SetActorEnableCollision(false) end)
                        local okat = pcall(function() a:K2_AttachToComponent(g.comp, FName("None"), 2, 2, 1, false) end)
                        pcall(function() a:K2_SetActorRelativeLocation({ X = sx, Y = sy - 19, Z = sz + 6 }, false, {}, true) end)
                        pcall(function() a:K2_SetActorRelativeRotation({ Pitch = 0, Yaw = 0, Roll = 0 }, false, {}, true) end)
                        pcall(function() a:SetActorRelativeScale3D({ X = S, Y = S, Z = S }) end)
                        if okat then
                            q.pack = a
                            if hide then set_hidden(a, true) end
                            coop_log("ggp_pack", "GrabPack do amigo: mochila de verdade do jogo nas costas do Hazmat.")
                        else
                            destroy_actor(a)
                        end
                    end
                end
            end
            -- armas nos antebracos (seguem o braco a cada quadro) + mangueira ate as costas
            local yr = math.rad(g.cyaw or 0)
            local fwd = v3(math.cos(yr), math.sin(yr), 0)
            g.gun_front = g.gun_front or {}
            for _, side in ipairs({ "l", "r" }) do
                local gk, hk = "gun_" .. side, "hose_" .. side
                if not valid(q[gk]) and NOW >= (q[gk .. "_retry"] or -100) then
                    q[gk .. "_retry"] = NOW + 10
                    local mesh = coop_life.game_gp_mesh(D.gun[side])
                    local a = mesh and spawn_mesh_actor(st.world, "sm", mesh, g.cx or 0, g.cy or 0, g.cz or 0)
                    if a then
                        pcall(function() a:SetActorEnableCollision(false) end)
                        pcall(function() a:SetActorScale3D({ X = S, Y = S, Z = S }) end)
                        if hide then set_hidden(a, true) end
                        q[gk] = a
                        if side == "r" then coop_log("ggp_guns", "GrabPack do amigo: armas de verdade do jogo nos antebracos.") end
                    end
                end
                local E, W, Sh = coop_life.arm_points(g, side)
                local a = q[gk]
                if E and valid(a) then
                    local F = vnorm(v3(W.x - E.x, W.y - E.y, W.z - E.z)) or v3(0, 0, -1)
                    local U = vnorm(v3(fwd.x - F.x * vdot(fwd, F), fwd.y - F.y * vdot(fwd, F), fwd.z - F.z * vdot(fwd, F)))
                        or vnorm(v3(-F.x * F.z, -F.y * F.z, 1 - F.z * F.z)) or v3(0, 0, 1)
                    -- mao lancada: a arma aponta para ela (o cabo sai na direcao certa)
                    local exg = coop.remote_extra[id]
                    local hl = exg and NOW - (exg.at or -100) < 1.5 and exg[side]
                    if hl and hl.x then
                        -- a arma gira no pulso do amigo e aponta para a mao lancada (o cabo sai da boca do cano)
                        local A = vnorm(v3(hl.x - W.x, hl.y - W.y, hl.z - W.z))
                        if A then
                            F = A
                            U = vnorm(v3(-F.x * F.z, -F.y * F.z, 1 - F.z * F.z)) or fwd
                        end
                    end
                    local X = vcross(F, U)                    -- a peca tem a frente em +Y: o X dela fica de lado
                    local function to_world(o, lx, ly, lz)
                        return v3(o.x + S * (lx * X.x + ly * F.x + lz * U.x), o.y + S * (lx * X.y + ly * F.y + lz * U.y),
                            o.z + S * (lx * X.z + ly * F.z + lz * U.z))
                    end
                    local front = v3(W.x + F.x * 8, W.y + F.y * 8, W.z + F.z * 8)
                    local gx = D.gx[side]
                    local org = to_world(front, -gx, -D.gun_front_y, -D.gun_z)
                    pcall(function()
                        a:K2_SetActorLocationAndRotation({ X = org.x, Y = org.y, Z = org.z }, rot_xz(X, U), false, {}, true)
                    end)
                    g.gun_front[side] = { x = front.x, y = front.y, z = front.z, rot = rot_xz(F, U),
                        rows = { F, vcross(U, F), U }, at = NOW }
                    -- mangueira
                    local rear = to_world(org, gx, D.gun_rear_y, D.gun_z)
                    local bx, by, bz = Sh.x - fwd.x * 16, Sh.y - fwd.y * 16, Sh.z - 4
                    if not valid(q[hk]) and NOW >= (q[hk .. "_retry"] or -100) then
                        q[hk .. "_retry"] = NOW + 10
                        local cyl = resolve_asset(CYLINDER)
                        local hz = cyl and spawn_mesh_actor(st.world, "sm", cyl, rear.x, rear.y, rear.z)
                        if hz then
                            local mat = resolve_asset("/Engine/BasicShapes/BasicShapeMaterial")
                            if mat then pcall(function()
                                local mid = hz.StaticMeshComponent:CreateDynamicMaterialInstance(0, mat, FName("None"))
                                if valid(mid) then mid:SetVectorParameterValue(FName("Color"), { R = 0.10, G = 0.08, B = 0.05, A = 1 }) end
                            end) end
                            pcall(function() hz:SetActorEnableCollision(false) end)
                            if hide then set_hidden(hz, true) end
                            q[hk] = hz
                        end
                    end
                    local hz = q[hk]
                    if valid(hz) then
                        local dx, dy, dz = bx - rear.x, by - rear.y, bz - rear.z
                        local len = math.sqrt(dx * dx + dy * dy + dz * dz)
                        local yaw = math.deg(math.atan(dy, dx))
                        local pitch = math.deg(math.atan(dz, math.sqrt(dx * dx + dy * dy)))
                        pcall(function()
                            hz:K2_SetActorLocationAndRotation({ X = (rear.x + bx) / 2, Y = (rear.y + by) / 2, Z = (rear.z + bz) / 2 },
                                { Pitch = pitch - 90, Yaw = yaw, Roll = 0 }, false, {}, true)
                            hz:SetActorScale3D({ X = 0.04, Y = 0.04, Z = math.max(0.01, len / 100) })
                        end)
                    end
                end
            end
        end
    end
    return true
end

coop_life.update_guns = function(st)
    for id, g in pairs(ghosts) do coop_life.gp_visible(g, coop_life.has_gp(id)) end
    if coop_life.gp3_update(st) then return end
    if coop_life.game_gp_update(st) then return end
    if not cfg.ShowGrabpack or not cfg.GrabpackGuns or not cfg.OldGrabpack then return end
    -- 1) GrabPack de primeira pessoa do proprio jogo (preferido)
    local info = cfg.GrabpackFirstPerson and coop_life.fp_find(st) or nil
    local d = (not info) and coop_life.gp_data() or nil
    if info then
        for _, g in pairs(ghosts) do
            if valid(g.body) and (g.kind == "hazmat" or g.kind == "proc") and not g.spec_hidden then
                if not valid(g.fpcomp) and NOW >= (g.fp_retry or -100) then
                    g.fp_retry = NOW + 10
                    g.fpcomp = coop_life.fp_spawn(g, info)
                    g.fpbind = nil
                    if g.fpcomp then coop_log("fpgp", "GrabPack do amigo: modelo de primeira pessoa do jogo, presa nos antebracos.") end
                end
                local comp = g.fpcomp
                if valid(comp) and g.gp_vis ~= false then
                    if not g.fpbind then
                        g.fpbind = { l = coop_life.fp_bind(comp, info.sides.l), r = coop_life.fp_bind(comp, info.sides.r) }
                        if not (g.fpbind.l and g.fpbind.r) then g.fpbind = nil end
                    end
                    if g.fpbind then
                        local yr = math.rad(g.cyaw or 0)
                        local fwd = v3(math.cos(yr), math.sin(yr), 0)
                        g.gun_front = g.gun_front or {}
                        local okall = true
                        local exg = coop.remote_extra[g.id or -1]
                        for _, side in ipairs({ "l", "r" }) do
                            local E, W, S = coop_life.arm_points(g, side)
                            if E then
                                local F = vnorm(v3(W.x - E.x, W.y - E.y, W.z - E.z)) or v3(0, 0, -1)
                                local U = vnorm(v3(fwd.x - F.x * vdot(fwd, F), fwd.y - F.y * vdot(fwd, F), fwd.z - F.z * vdot(fwd, F)))
                                    or v3(0, 0, 1)
                                -- mao lancada: o braco aponta para ela (o cabo sai na direcao certa)
                                local hl = exg and NOW - (exg.at or -100) < 1.5 and exg[side]
                                if hl and hl.x then
                                    local A = vnorm(v3(hl.x - S.x, hl.y - S.y, hl.z - S.z))
                                    if A then
                                        if g.kind == "proc" then
                                            g.aim = g.aim or {}
                                            g.aim[side] = { dir = A, at = NOW }
                                        end
                                        if g.kind ~= "proc" or not g.aim_ok then
                                            -- boneco do jogo (sem como dobrar o braco): a arma vai para a frente do ombro
                                            F = A
                                            W = v3(S.x + A.x * 48, S.y + A.y * 48, S.z + A.z * 48)
                                            local up = v3(0, 0, 1)
                                            U = vnorm(v3(up.x - F.x * F.z, up.y - F.y * F.z, up.z - F.z * F.z)) or fwd
                                        end
                                    end
                                end
                                local fr, frot, frows = coop_life.fp_pose(g, comp, info.sides[side], g.fpbind[side], W, F, U, S, fwd,
                                    cfg.GunScale or 1)
                                g.gun_front[side] = { x = fr.x, y = fr.y, z = fr.z, rot = frot, rows = frows, at = NOW }
                            else
                                okall = false
                            end
                        end
                        if okall and not g.fp_shown and g.gp_vis ~= false then
                            g.fp_shown = true
                            pcall(function() comp:SetHiddenInGame(false, false) end)
                        end
                    end
                end
            end
        end
        return
    end
    if not d then return end
    for _, g in pairs(ghosts) do
        if valid(g.body) and (g.kind == "hazmat" or g.kind == "proc") and not g.spec_hidden then
            g.guns = g.guns or {}
            g.hoses = g.hoses or {}
            local yr = math.rad(g.cyaw or 0)
            local fwd = v3(math.cos(yr), math.sin(yr), 0)
            for _, side in ipairs({ "l", "r" }) do
                local gd = d["gun_" .. side]
                if not valid(g.guns[side]) and NOW >= (g.gun_retry or -100) then
                    g.guns[side] = hz_proc.custom_mesh(g.body, gd.sections, d.colors)
                    if not g.guns[side] then
                        g.gun_retry = NOW + 10
                    elseif side == "r" then
                        coop_log("guns", "GrabPack do amigo: armas nos dois antebracos.")
                    end
                end
                local E, W, S = coop_life.arm_points(g, side)
                local comp = g.guns[side]
                if E and valid(comp) then
                    local F = vnorm(v3(W.x - E.x, W.y - E.y, W.z - E.z)) or v3(0, 0, -1)
                    -- topo da arma para a frente do corpo (sem frente util: para cima)
                    local U = vnorm(v3(fwd.x - F.x * vdot(fwd, F), fwd.y - F.y * vdot(fwd, F), fwd.z - F.z * vdot(fwd, F)))
                        or vnorm(v3(-F.x * F.z, -F.y * F.z, 1 - F.z * F.z)) or v3(0, 0, 1)
                    local Y = vcross(U, F)
                    local sc = cfg.GunScale or 1
                    local gp = gd.grip
                    -- origem da arma = pulso - (gatilho girado e escalado)
                    local ox = W.x - sc * (gp[1] * F.x + gp[2] * Y.x + gp[3] * U.x)
                    local oy = W.y - sc * (gp[1] * F.y + gp[2] * Y.y + gp[3] * U.y)
                    local oz = W.z - sc * (gp[1] * F.z + gp[2] * Y.z + gp[3] * U.z)
                    pcall(function()
                        comp:K2_SetWorldLocationAndRotation({ X = ox, Y = oy, Z = oz }, rot_xz(F, U), false, {}, true)
                    end)
                    if g.gun_scale_now ~= sc then
                        pcall(function() comp:SetWorldScale3D({ X = sc, Y = sc, Z = sc }) end)
                    end
                    -- mangueira: de tras da arma ate as costas, na altura do ombro
                    local tb = gd.tube
                    local ax = ox + sc * (tb[1] * F.x + tb[2] * Y.x + tb[3] * U.x)
                    local ay = oy + sc * (tb[1] * F.y + tb[2] * Y.y + tb[3] * U.y)
                    local az = oz + sc * (tb[1] * F.z + tb[2] * Y.z + tb[3] * U.z)
                    local bx, by, bz = S.x - fwd.x * 16, S.y - fwd.y * 16, S.z - 4
                    g.hose_retry = g.hose_retry or {}
                    if not valid(g.hoses[side]) and NOW >= (g.hose_retry[side] or -100) then
                        g.hose_retry[side] = NOW + 5
                        local cyl = resolve_asset(CYLINDER)
                        local hz = cyl and spawn_mesh_actor(st.world, "sm", cyl, ax, ay, az)
                        if hz then
                            local mat = resolve_asset("/Engine/BasicShapes/BasicShapeMaterial")
                            local c = d.tube_color or { 0.2, 0.25, 0.3 }
                            if mat then pcall(function()
                                local mid = hz.StaticMeshComponent:CreateDynamicMaterialInstance(0, mat, FName("None"))
                                if valid(mid) then mid:SetVectorParameterValue(FName("Color"), { R = c[1], G = c[2], B = c[3], A = 1 }) end
                            end) end
                            pcall(function() hz:SetActorEnableCollision(false) end)
                            g.hoses[side] = hz
                        end
                    end
                    local hz = g.hoses[side]
                    if valid(hz) then
                        local dx, dy, dz = bx - ax, by - ay, bz - az
                        local len = math.sqrt(dx * dx + dy * dy + dz * dz)
                        local yaw = math.deg(math.atan(dy, dx))
                        local pitch = math.deg(math.atan(dz, math.sqrt(dx * dx + dy * dy)))
                        pcall(function()
                            hz:K2_SetActorLocationAndRotation({ X = (ax + bx) / 2, Y = (ay + by) / 2, Z = (az + bz) / 2 },
                                { Pitch = pitch - 90, Yaw = yaw, Roll = 0 }, false, {}, true)
                            hz:SetActorScale3D({ X = 0.045, Y = 0.045, Z = math.max(0.01, len / 100) })
                        end)
                    end
                end
            end
            g.gun_scale_now = cfg.GunScale or 1
        end
    end
end

-- ---------- lanterna ----------
-- A sua lanterna (luz presa no seu personagem) ligada = a lanterna do amigo acende no
-- boneco dele, apontando para onde ele olha.
coop_life.flash_on = function(st)
    local fl = coop_life.flash or { at = -100 }
    coop_life.flash = fl
    if NOW - fl.at > 4 and heavy_due("flash_scan", 4) then
        fl.at = NOW
        fl.comps = {}
        for _, cn in ipairs({ "SpotLightComponent", "PointLightComponent" }) do
            for _, c in pairs(find_all(cn)) do
                local oko, own = pcall(function() return c:GetOwner() end)
                if oko and valid(own) and full_name(own) == coop.pawn_full then fl.comps[#fl.comps + 1] = c end
            end
        end
    end
    for _, c in ipairs(fl.comps or {}) do
        if valid(c) then
            local okv, vis = pcall(function() return c:IsVisible() end)
            local oki, it = pcall(function() return c.Intensity end)
            if okv and vis == true and not (oki and tonumber(it) and tonumber(it) <= 0) then return true end
        end
    end
    return false
end
coop_life.update_lights = function(st)
    for id, g in pairs(ghosts) do
        local ex = coop.remote_extra[id]
        local on = ex and ex.flash and NOW - (ex.at or -100) < 3 and not g.spec_hidden and valid(g.body)
        if on and not valid(g.light) and NOW >= (g.light_retry or -100) then
            g.light_retry = NOW + 10
            local lc = find_object("/Script/Engine.SpotLightComponent")
            local IDT = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = 0, Y = 0, Z = 0 }, Scale3D = { X = 1, Y = 1, Z = 1 } }
            local ok, l = false, nil
            if lc then ok, l = pcall(function() return g.body:AddComponentByClass(lc, false, IDT, false) end) end
            if ok and valid(l) then
                pcall(function() l:SetIntensity(cfg.FlashIntensity or 6000) end)
                pcall(function() l:SetAttenuationRadius(2500) end)
                pcall(function() l:SetOuterConeAngle(28) end)
                pcall(function() l:SetInnerConeAngle(14) end)
                pcall(function() l:SetLightColor({ R = 1, G = 0.95, B = 0.85, A = 1 }, true) end)
                g.light = l
            end
        end
        if valid(g.light) then
            if g.light_on ~= (on and true or false) then
                g.light_on = on and true or false
                pcall(function() g.light:SetVisibility(g.light_on, false) end)
            end
            if on then
                local gf = g.gun_front and g.gun_front.r
                local x, y, z = g.cx, g.cy, g.cz + 150
                if gf and NOW - (gf.at or -100) < 1 then x, y, z = gf.x, gf.y, gf.z end
                pcall(function()
                    g.light:K2_SetWorldLocationAndRotation({ X = x, Y = y, Z = z },
                        { Pitch = g.cpitch or 0, Yaw = g.cyaw or 0, Roll = 0 }, false, {}, true)
                end)
            end
        end
        -- agachado (o boneco montado dos Cap. 1-4 abaixa)
        g.crouch = ((tonumber(g.flags) or 0) & 1) == 1
    end
end

local function ensure_box_pack(st)
    if not cfg.GrabpackAuto or not cfg.ShowGrabpack or not cfg.OldGrabpack then return end
    for _, g in pairs(ghosts) do
        if g.kind == "hazmat" and valid(g.body) and not valid(g.pack) and not valid(pack_mesh())
            and not valid(g.boxpack) and NOW >= (g.boxpack_retry or -100) then
            g.boxpack_retry = NOW + 5
            g.boxpack = valid(g.comp) and try_real_pack(st, g) or nil
        end
        if g.kind == "hazmat" and valid(g.body) and not valid(g.pack) and not valid(pack_mesh())
            and not valid(g.boxpack) and NOW >= (g.boxpack_retry2 or -100) then
            g.boxpack_retry2 = NOW + 5
            if valid(g.comp) and not g.nicepack_tried then
                g.nicepack_tried = true
                -- posicao do osso da coluna NO ESPACO DO BONECO (frente = +Y, como todo boneco da Unreal)
                local sx, sy, sz = nil, nil, nil
                for _, bone in ipairs({ "spine_03", "spine_04", "spine_02", "spine_05" }) do
                    local oke, ex = pcall(function() return g.comp:DoesSocketExist(FName(bone)) end)
                    if not sx and (not oke or ex == true) then
                        local okt, t = pcall(function() return g.comp:GetSocketTransform(FName(bone), 2) end)
                        local tr = okt and t and (t.Translation or (t.GetLocation and t:GetLocation())) or nil
                        if tr and tr.Z and (tr.X ~= 0 or tr.Y ~= 0 or tr.Z ~= 0) then
                            sx, sy, sz = tr.X, tr.Y, tr.Z
                            g.pack_bone = bone
                        end
                    end
                end
                if not sx then sx, sy, sz, g.pack_bone = 0, 0, 135, "corpo" end
                if sx then
                    -- desenho da mochila: +X = frente; no boneco a frente e +Y -> gira 90
                    local comp = hz_proc.pack(g.body, g.comp, { sx, sy - 13, sz + 2 }, { 0, 90, 0 })
                    if comp then
                        g.boxpack = g.body        -- marca que ja tem mochila (fica no proprio corpo)
                        g.nicepack = comp
                        coop_log("nicepack", "Mochila do amigo desenhada nas costas do Hazmat (osso " .. g.pack_bone .. ").")
                    end
                end
            end
        end
        if g.kind == "hazmat" and valid(g.body) and not valid(g.pack) and not valid(pack_mesh())
            and not valid(g.boxpack) and NOW >= (g.boxpack_retry3 or -100) and g.nicepack_tried then
            g.boxpack_retry3 = NOW + 5
            local cube = resolve_asset("/Engine/BasicShapes/Cube")
            local mat = resolve_asset("/Engine/BasicShapes/BasicShapeMaterial")
            if cube then
                local a = spawn_mesh_actor(st.world, "sm", cube, g.cx, g.cy, g.cz)
                if a then
                    pcall(function() a:K2_AttachToActor(g.body, FName("None"), 2, 2, 2, false) end)
                    pcall(function()
                        a:K2_SetActorRelativeLocation({ X = BOXPACK.loc[1], Y = BOXPACK.loc[2], Z = BOXPACK.loc[3] }, false, {}, true)
                    end)
                    pcall(function() a:K2_SetActorRelativeRotation({ Pitch = 0, Yaw = 0, Roll = 0 }, false, {}, true) end)
                    pcall(function() a:SetActorRelativeScale3D({ X = BOXPACK.scale[1], Y = BOXPACK.scale[2], Z = BOXPACK.scale[3] }) end)
                    if mat then
                        pcall(function()
                            local mid = a.StaticMeshComponent:CreateDynamicMaterialInstance(0, mat, FName("None"))
                            if valid(mid) then mid:SetVectorParameterValue(FName("Color"), { R = 0.06, G = 0.06, B = 0.07, A = 1 }) end
                        end)
                    end
                    g.boxpack = a
                end
            end
        elseif valid(g.boxpack) and g.boxpack ~= g.body and (valid(g.pack) or g.kind ~= "hazmat") then
            destroy_actor(g.boxpack)
            g.boxpack = nil
        end
    end
end

-- ---------- mochila: copia a posicao da sua propria GrabPack ----------
local function calibrate_pack(st)
    if not cfg.GrabpackAuto or cfg.GrabpackMesh ~= "" or assets.pack_cal then return end
    if NOW - (assets.pack_cal_at or -100) < 10 then return end
    assets.pack_cal_at = NOW
    -- componentes de malha do SEU personagem (busca por dono: funciona em todas as versoes)
    local list = {}
    local pn = full_name(st.pawn)
    for _, c in pairs(find_all("SkeletalMeshComponent")) do
        if valid(c) then
            local oko, o = pcall(function() return c:GetOwner() end)
            if oko and valid(o) and full_name(o) == pn then list[#list + 1] = c end
        end
    end
    if #list == 0 then
        local skc = find_object("/Script/Engine.SkeletalMeshComponent")
        local ok, comps = false, nil
        if skc then ok, comps = pcall(function() return st.pawn:K2_GetComponentsByClass(skc) end) end
        if ok and comps then
            pcall(function() comps:ForEach(function(_, e) list[#list + 1] = e:get() end) end)
            if #list == 0 and type(comps) == "table" then list = comps end
        end
    end
    local report = {}
    for _, c in ipairs(list) do
        local _, mesh = mesh_of_component(c)
        local mname = mesh and obj_name(mesh) or "?"
        report[#report + 1] = obj_name(c) .. "=" .. mname
        if mesh and mname:lower():find("grabpack", 1, true) then
            local okp, parent = pcall(function() return c:GetAttachParent() end)
            local _, pmesh = mesh_of_component(okp and parent or nil)
            local pname = pmesh and obj_name(pmesh) or "?"
            local oks, sock = pcall(function() return c:GetAttachSocketName():ToString() end)
            local okl, l = pcall(function() return c.RelativeLocation end)
            local okr, r = pcall(function() return c.RelativeRotation end)
            local okc, sc = pcall(function() return c.RelativeScale3D end)
            local body = (cfg.ModelKeyword ~= "" and pname:lower():find(cfg.ModelKeyword:lower(), 1, true))
                or (valid(assets.mesh) and pmesh == assets.mesh)
            if body then
                assets.pack_cal = {
                    mesh = mesh, socket = (oks and sock and sock ~= "None") and sock or "",
                    x = okl and l and l.X or 0, y = okl and l and l.Y or 0, z = okl and l and l.Z or 0,
                    pitch = okr and r and r.Pitch or 0, yaw = okr and r and r.Yaw or 0, roll = okr and r and r.Roll or 0,
                    sx = okc and sc and sc.X or 1, sy = okc and sc and sc.Y or 1, sz = okc and sc and sc.Z or 1,
                }
                log(string.format("Mochila dos outros jogadores: %s presa em %s/%s (copiada do seu personagem).",
                    mname, pname, assets.pack_cal.socket))
                -- recria as mochilas ja existentes com a posicao certa
                for _, g in pairs(ghosts) do
                    destroy_actor(g.pack)
                    g.pack, g.pack_retry = nil, -100
                end
                return
            end
            coop_log("pack_fp", "Mochila do seu personagem esta presa em " .. pname ..
                " (nao e o corpo Hazmat): os outros jogadores ficam sem mochila.")
        end
    end
    coop_log("pack_report", "Mochila: componentes do seu personagem: " .. table.concat(report, ", "))
end



-- ---------- diagnostico automatico (GrabPack, maos, progresso) ----------
-- Escreve diag_coop.txt na pasta do mod: tudo que o mod precisa saber do seu
-- personagem para desenhar a mochila/maos do amigo do jeito certo.
local diag = { level = nil, hooked = {}, events = 0, hands = {} }

local function dvec(v)
    if not v then return "?" end
    local ok, sres = pcall(function() return string.format("%.1f,%.1f,%.1f", v.X or 0, v.Y or 0, v.Z or 0) end)
    return ok and sres or "?"
end
local function drot(r)
    if not r then return "?" end
    local ok, sres = pcall(function() return string.format("p%.1f y%.1f r%.1f", r.Pitch or 0, r.Yaw or 0, r.Roll or 0) end)
    return ok and sres or "?"
end
local function cls_name(o)
    local ok, c = pcall(function() return o:GetClass() end)
    return ok and valid(c) and obj_name(c) or "?"
end

local function diag_write(lines, append)
    local path = MOD_DIR .. MOD_SEP .. "diag_coop.txt"
    local f = io.open(path, append and "a" or "w")
    if not f then return nil end
    f:write(table.concat(lines, "\n") .. "\n")
    f:close()
    return path
end

local function owned_components(pawn, cls)
    local pn = full_name(pawn)
    local out = {}
    for _, c in pairs(find_all(cls)) do
        if valid(c) then
            local ok, o = pcall(function() return c:GetOwner() end)
            if ok and valid(o) and full_name(o) == pn then out[#out + 1] = c end
        end
    end
    return out
end

local function comp_line(c)
    local _, mesh = mesh_of_component(c)
    local okp, parent = pcall(function() return c:GetAttachParent() end)
    local oks, sock = pcall(function() return c:GetAttachSocketName():ToString() end)
    local okl, l = pcall(function() return c.RelativeLocation end)
    local okr, r = pcall(function() return c.RelativeRotation end)
    local okc, sc = pcall(function() return c.RelativeScale3D end)
    local okw, wl = pcall(function() return c:K2_GetComponentLocation() end)
    local okv, vis = pcall(function() return c:IsVisible() end)
    local oko, ons = pcall(function() return c.bOwnerNoSee end)
    local oku, oos = pcall(function() return c.bOnlyOwnerSee end)
    local okh, hid = pcall(function() return c.bHiddenInGame end)
    return string.format("  %s [%s] malha=%s | preso em %s / osso %s | rel %s %s escala %s | mundo %s | visivel=%s escondido=%s ownerNoSee=%s onlyOwnerSee=%s",
        obj_name(c), cls_name(c), mesh and full_name(mesh) or "-",
        (okp and valid(parent)) and (obj_name(parent) .. "[" .. cls_name(parent) .. "]") or "-", oks and tostring(sock) or "-",
        okl and dvec(l) or "?", okr and drot(r) or "?", okc and dvec(sc) or "?", okw and dvec(wl) or "?",
        tostring(okv and vis), tostring(okh and hid), tostring(oko and ons), tostring(oku and oos))
end

local function hand_line(h, st)
    local x, y, z = actor_pos(h)
    local okslot, slot = pcall(function() return h.HandSlot end)
    local okls, ls = pcall(function() return h.LaunchStatus end)
    local okm, mc = pcall(function() return h.HandMesh end)
    local _, mesh = mesh_of_component(okm and mc or nil)
    local okpa, pa = pcall(function() return h:GetAttachParentActor() end)
    local okhid, hid = pcall(function() return h.bHidden end)
    return string.format("  %s [%s] pos %s dist %.0f | slot=%s lancamento=%s escondida=%s | malha=%s | presa em %s",
        obj_name(h), cls_name(h), x and string.format("%.0f,%.0f,%.0f", x, y, z) or "?",
        x and dist3(x, y, z, st.x, st.y, st.z) or -1, tostring(okslot and slot), tostring(okls and ls),
        tostring(okhid and hid), mesh and full_name(mesh) or "-", (okpa and valid(pa)) and obj_name(pa) or "-")
end

local function hook_hand_events(st)
    local okc, cls = pcall(function() return st.pawn:GetClass() end)
    if not okc or not valid(cls) or type(RegisterHook) ~= "function" then return end
    local cp = path_of(full_name(cls))
    if diag.hooked[cp] then return end
    diag.hooked[cp] = true
    local found = {}
    pcall(function()
        cls:ForEachFunction(function(fn)
            local n = obj_name(fn)
            if n:find("OnHandActionEvent", 1, true) or n:find("OnHandChangeEvent", 1, true) then found[#found + 1] = fn end
        end)
    end)
    for _, fn in ipairs(found) do
        local fpath = path_of(full_name(fn))
        local short = obj_name(fn):match("(OnHand%a+Event)") or "?"
        pcall(RegisterHook, fpath, function(ctx, hand)
            if diag.events >= 60 then return end
            diag.events = diag.events + 1
            local okh, hv = pcall(function() return hand:get() end)
            local lines = { string.format("[evento %d, t=%.1f] %s mao=%s", diag.events, NOW, short, tostring(okh and hv)) }
            local px, py, pz = 0, 0, 0
            local okp, pawn = pcall(function() return ctx:get() end)
            if okp and valid(pawn) then px, py, pz = actor_pos(pawn) end
            for _, h in ipairs(diag.hands) do
                if valid(h) then
                    local x, y, z = actor_pos(h)
                    local okls, lsv = pcall(function() return h.LaunchStatus end)
                    if x and px then
                        lines[#lines + 1] = string.format("    %s dist %.0f lancamento=%s", obj_name(h), dist3(x, y, z, px, py, pz), tostring(okls and lsv))
                    end
                end
            end
            diag_write(lines, true)
        end)
    end
end

coop_diag = function(st, manual)
    if not manual then
        if diag.level == st.level or NOW - coop.level_at < 20 then return end
    end
    diag.level = st.level
    local out = { "PoppyMP " .. VERSION .. " - diagnostico | capitulo " .. CHAPTER .. " | mapa " .. tostring(st.level) ..
        " | " .. ((os.date and os.date("%Y-%m-%d %H:%M:%S")) or ""), "",
        "PERSONAGEM: " .. obj_name(st.pawn) .. " [" .. cls_name(st.pawn) .. "] pos " .. string.format("%.0f,%.0f,%.0f", st.x, st.y, st.z), "",
        "MALHAS DO PERSONAGEM (SkeletalMesh):" }
    for _, c in ipairs(owned_components(st.pawn, "SkeletalMeshComponent")) do out[#out + 1] = comp_line(c) end
    out[#out + 1] = "MALHAS DO PERSONAGEM (StaticMesh):"
    for _, c in ipairs(owned_components(st.pawn, "StaticMeshComponent")) do out[#out + 1] = comp_line(c) end
    out[#out + 1] = ""
    out[#out + 1] = "MAOS DA GRABPACK (PoppyGrabPackHand):"
    diag.hands = {}
    for _, h in pairs(find_all("PoppyGrabPackHand")) do
        if valid(h) then
            diag.hands[#diag.hands + 1] = h
            out[#out + 1] = hand_line(h, st)
            local okm, mc = pcall(function() return h.HandMesh end)
            if okm and valid(mc) then out[#out + 1] = "    malha da mao:" .. comp_line(mc) end
        end
    end
    for _, cls in ipairs(cfg.HandClasses) do
        local n = 0
        for _ in pairs(find_all(cls)) do n = n + 1 end
        out[#out + 1] = "  (busca por " .. cls .. ": " .. n .. ")"
    end
    local okg, gp = pcall(function() return st.pawn.PoppyGrabPackComponent end)
    if okg and valid(gp) then
        local n = 0
        pcall(function() gp.GrabPackHands:ForEach(function() n = n + 1 end) end)
        local okv, vis = pcall(function() return gp.bVisibility end)
        out[#out + 1] = "  GrabPackComponent: maos na lista=" .. n .. " visivel=" .. tostring(okv and vis)
        local okd, data = pcall(function() return gp.GrabPackData end)
        if okd and valid(data) then
            out[#out + 1] = "  GrabPackData: " .. full_name(data)
            pcall(function()
                local okc, dc = pcall(function() return data:GetClass() end)
                if okc and valid(dc) then
                    dc:ForEachProperty(function(pr)
                        local pn = obj_name(pr)
                        local okval, val = pcall(function() return data[pn] end)
                        local txt = "?"
                        if okval then
                            if type(val) == "userdata" and valid(val) then txt = full_name(val) else txt = tostring(val) end
                        end
                        out[#out + 1] = "    " .. pn .. " = " .. txt
                    end)
                end
            end)
        end
    end
    out[#out + 1] = ""
    out[#out + 1] = "PROGRESSO (GameTagsSubsystem):"
    local oks, sub = pcall(FindFirstOf, "GameTagsSubsystem")
    if oks and valid(sub) then
        local okc, cls = pcall(function() return sub:GetClass() end)
        local depth = 0
        while okc and valid(cls) and depth < 4 do
            local names = {}
            pcall(function() cls:ForEachFunction(function(fn) names[#names + 1] = obj_name(fn) end) end)
            out[#out + 1] = "  funcoes de " .. path_of(full_name(cls)) .. ": " .. table.concat(names, ", ")
            local okp, sup = pcall(function() return cls:GetSuperStruct() end)
            cls = okp and sup or nil
            depth = depth + 1
        end
        local tags = {}
        pcall(function() sub.GameTagsArray:ForEach(function(_, e)
            local okn, n = pcall(function() return e:get().TagName:ToString() end)
            tags[#tags + 1] = okn and n or "?"
        end) end)
        out[#out + 1] = "  tags agora (" .. #tags .. "): " .. table.concat(tags, ", ")
    else
        out[#out + 1] = "  (nao encontrado)"
    end
    for _, lib in ipairs({ "/Script/PoppyCore.Default__PoppyFunctionLibrary", "/Script/MobAbilitySystem.Default__MobAbilitiesFunctionLibrary" }) do
        local okl, o = pcall(StaticFindObject, lib)
        if okl and valid(o) then
            local names = {}
            pcall(function() o:GetClass():ForEachFunction(function(fn)
                local n = obj_name(fn)
                if n:lower():find("tag", 1, true) then names[#names + 1] = n end
            end) end)
            out[#out + 1] = "  " .. lib .. " (com 'tag'): " .. table.concat(names, ", ")
        end
    end
    out[#out + 1] = ""
    out[#out + 1] = "EVENTOS DAS MAOS (lance as maos algumas vezes):"
    local path = diag_write(out, false)
    hook_hand_events(st)
    log("Diagnostico do coop salvo em " .. tostring(path))
end

-- ---------- protecao do teleporte ----------
-- Se a parte do mapa onde o amigo esta ainda nao carregou no seu PC, voce
-- cairia no vazio: nesse caso volta para onde estava.
coop_after_teleport = function(st, dest_z)
    if coop_life.spec then coop_life.spec_stop(st, false) end     -- teleporte tambem sai do modo espectador
    coop_life.tp_guard = { x = st.x, y = st.y, z = st.z, dest_z = dest_z, ["until"] = NOW + 4 }
end

local function teleport_guard(st)
    local g = coop_life.tp_guard
    if not g then return end
    if NOW > g["until"] then coop_life.tp_guard = nil return end
    if st.z < g.dest_z - 1200 then
        coop_life.tp_guard = nil
        coop_life.mod_tp_at = NOW
        pcall(function() st.pawn:K2_TeleportTo({ X = g.x, Y = g.y, Z = g.z + 10 }, { Pitch = 0, Yaw = st.yaw, Roll = 0 }) end)
        toast("A área do seu amigo ainda não carregou aqui: você voltou para onde estava")
    end
end

-- ---------- morte e renascer ao lado do amigo ----------
-- 3.9.1 (lido dos arquivos de cada capitulo): a tela de morte tem um nome em cada capitulo. So o do Cap. 4/5
-- era procurado: no Cap. 1 (Huggy pegou voce -> DeathCam -> DeathScreen) o mod nao via a morte e nao entrava
-- no modo espectador.
local DEATH_WIDGETS = { "DeathScreen_C", "DeathScreenLimon_C", "UI_DeathScreen_C", "BPW_DeathScreen_C", "WBP_PPDeathScreen_C" }
local function death_screen_visible()
    local names = { cfg.DeathWidget }
    for _, n in ipairs(DEATH_WIDGETS) do if n ~= cfg.DeathWidget then names[#names + 1] = n end end
    for _, wn in ipairs(names) do
    for _, w in pairs(find_all(wn)) do
        if valid(w) then
            -- telas do CommonUI (Cap. 4/5) sao "ativadas" numa pilha, nao postas no viewport
            local oka, act = pcall(function() return w:IsActivated() end)
            if oka and act == true then return true end
            local ok, v = pcall(function() return w:IsInViewport() end)
            if ok and v == true then return true end
        end
    end
    end
    return false
end

local function friend_target(st, prefer_id)
    local best = nil
    for _, p in ipairs(remote.players) do
        if p.chapter == CHAPTER and p.level == st.level and p.id ~= remote.my_id then
            local ex = coop.remote_extra[p.id]
            if not (ex and ex.dead) then
                if p.id == prefer_id then return p end
                if not best then best = p end
            end
        end
    end
    return best
end

-- ---------- partes do mapa (level streaming) ----------
-- Antes de levar voce ate o amigo, carrega no seu PC as partes do mapa que estao
-- carregadas no dele (senao voce chega num lugar vazio e cai).
coop_life.lv = { list = {}, at = -100 }
local function streaming_levels()
    local lv = coop_life.lv
    if NOW - lv.at < 2 then return lv.list end
    lv.at = NOW
    local out, seen = {}, {}
    for _, cn in ipairs({ "LevelStreamingDynamic", "LevelStreamingKismet", "LevelStreamingAlwaysLoaded", "LevelStreaming" }) do
        for _, l in pairs(find_all(cn)) do
            local fn = valid(l) and full_name(l) or nil
            if fn and not seen[fn] then
                seen[fn] = true
                local okn, pk = pcall(function() return l:GetWorldAssetPackageFName():ToString() end)
                local name = (okn and pk and pk ~= "" and pk ~= "None") and pk or obj_name(l)
                local okv, vis = pcall(function() return l:IsLevelVisible() end)
                local key = crc32_hex(sanitize(name:match("[^/]+$") or name, 120))
                vis = okv and vis == true
                -- 4.1.1: parte que o SEU jogo ja abriu e depois fechou sozinho (voce passou dela)
                lv.seen = lv.seen or {}
                lv.gone = lv.gone or {}
                if vis then lv.seen[key] = true
                elseif lv.seen[key] and not lv.gone[key] then lv.gone[key] = NOW end
                out[#out + 1] = { obj = l, key = key, vis = vis }
            end
        end
    end
    lv.list = out
    return out
end

-- quantas partes que o amigo tem carregadas ainda faltam aqui (e pede para carregar)
local function prepare_friend_levels(id, follow)
    local r = coop.remote_prog[id]
    if not r or not r.s then return 0 end
    local missing = 0
    local gone = coop_life.lv.gone or {}
    for _, l in ipairs(streaming_levels()) do
        -- (so seguindo o amigo: nao reabre uma parte que o seu jogo ja fechou - reabrir roda o comeco dela de
        -- novo, ex.: o Huggy da entrada do Cap. 5 voltava a correr - "a perseguicao reiniciou quando acabei")
        if r.s[l.key] and not l.vis and valid(l.obj) and not (follow and gone[l.key]) then
            missing = missing + 1
            coop_life.lv_requested = true
            pcall(function() l.obj:SetShouldBeLoaded(true) end)
            pcall(function() l.obj:SetShouldBeVisible(true) end)
        end
    end
    return missing
end

local function levels_payload()
    local keys = {}
    for _, l in ipairs(streaming_levels()) do if l.vis then keys[#keys + 1] = l.key end end
    table.sort(keys)
    local all, trunc = join_budget(keys, 420)
    if not trunc then return all end
    -- 3.8.6: mapa com muitas partes (Cap. 2): manda em pedacos que se revezam (o amigo junta tudo);
    -- antes as que nao cabiam nunca chegavam e ele caia no vazio ao ser levado ate voce
    local per = 46
    coop_life.lv_off = ((coop_life.lv_off or 0) + per) % #keys
    local part = {}
    for i = 0, per - 1 do part[#part + 1] = keys[(coop_life.lv_off + i) % #keys + 1] end
    return (join_budget(part, 420))
end

-- Partes do mapa que o amigo tem carregadas e voce nao: quando ele esta perto (ou acabou de
-- abrir algo para voce), carrega aqui tambem. Ex.: porta principal do Cap. 1 aberta pelo amigo
-- (o jogo so carrega a outra area no PC de quem abriu).
coop_life.level_follow = function(st)
    if not cfg.LevelFollow or NOW - (coop_life.lf_at or -100) < 1.0 then return end
    coop_life.lf_at = NOW
    if coop_life.chase_any and coop_life.chase_any() then return end
    if coop_life.spec or coop_life.dead then return end
    local recent = NOW - (ev and ev.last_applied_at or -100) < 40
    local total = 0
    for _, p in ipairs(remote.players) do
        local ex = coop.remote_extra[p.id]
        -- 4.1.1: o amigo esta assistindo/morto (ou acabou de voltar): as partes abertas no mundo DELE ficaram
        -- para tras (o boneco escondido dele vem atras de voce) - nao copia
        local busy = ex and (ex.dead or ex.spec or NOW - (ex.died_at or -100) < 90)
        if p.id ~= remote.my_id and p.chapter == CHAPTER and p.level == st.level and p.x and not busy then
            local d = dist3(p.x, p.y, p.z, st.x, st.y, st.z)
            if d < 6000 or (recent and d < 15000) then
                local n = prepare_friend_levels(p.id, true)
                if n > 0 then
                    total = total + n
                    coop_life.lv.at = -100
                end
            end
        end
    end
    if total > 0 then
        coop_log("lvfollow", "Carregando " .. total .. " parte(s) do mapa que o seu amigo ja abriu.")
    end
end

-- 3.8.6: carrega de uma vez as partes do mapa pedidas (o jogo trava um instante, mas ninguem cai)
coop_life.flush_streaming = function(st)
    local gs = find_object("/Script/Engine.Default__GameplayStatics")
    if gs and valid(st.world) then
        local ok = pcall(function() gs:FlushLevelStreaming(st.world) end)
        if ok then coop_log("flush", "Partes do mapa do amigo carregadas antes de levar voce.") end
    end
end
-- tem chao (colisao) embaixo de voce?  true / false / nil (nao deu para saber)
coop_life.ground_below = function(st, dist)
    local ksl = find_object("/Script/Engine.Default__KismetSystemLibrary")
    if not ksl or not valid(st.pawn) then return nil end
    local a = { X = st.x, Y = st.y, Z = st.z + 20 }
    local b = { X = st.x, Y = st.y, Z = st.z - (dist or 4000) }
    local col = { R = 0, G = 0, B = 0, A = 0 }
    local hit = {}
    local okt, res = pcall(function() return ksl:LineTraceSingle(st.pawn, a, b, 0, false, { st.pawn }, 0, hit, true, col, col, 0) end)
    if not okt or type(res) ~= "boolean" then return nil end
    return res
end
-- depois de levar voce ate o amigo: fica parado no ar ate a area dele ter chao aqui (ate 15 s); se nao
-- carregar, volta para onde estava. Antes voce caia no vazio quando a area "se recusava a carregar".
coop_life.land_start = function(st, back)
    local okm, cm = pcall(function() return st.pawn.CharacterMovement end)
    coop_life.land = { ["until"] = NOW + 15, back = back, cm = okm and valid(cm) and cm or nil, pawn = full_name(st.pawn) }
end
coop_life.land_update = function(st)
    local L = coop_life.land
    if not L then return end
    local function release(stale)
        -- 3.9.0: boneco trocado (morreu/mapa recarregou): o componente antigo pode ja ter sido apagado
        -- pela Unreal; mexer nele derrubava o jogo. So devolve a gravidade no boneco atual.
        if L.frozen and L.cm and not stale then OBJ.set(L.cm, "GravityScale", L.grav or 1) end
        coop_life.land = nil
    end
    if L.pawn ~= full_name(st.pawn) then return release(true) end
    if coop_life.spec then return release() end
    if NOW - (L.check_at or -100) < 0.2 then
        if L.frozen and L.cm then OBJ.set(L.cm, "Velocity", { X = 0, Y = 0, Z = 0 }) end
        return
    end
    L.check_at = NOW
    local g = coop_life.ground_below(st, 4000)
    if g ~= false then
        if L.frozen then log("Area do amigo carregou: chao encontrado.") end
        return release()
    end
    if not L.frozen and L.cm and OBJ.live(L.cm) then
        local okg, gs = OBJ.get(L.cm, "GravityScale")
        L.grav = (okg and tonumber(gs)) or 1
        OBJ.set(L.cm, "GravityScale", 0)
        L.frozen = true
        toast("Esperando a área do seu amigo carregar...")
    end
    if L.cm then OBJ.set(L.cm, "Velocity", { X = 0, Y = 0, Z = 0 }) end
    if NOW > L["until"] then
        release()
        if L.back then
            coop_life.mod_tp_at = NOW
            pcall(function() st.pawn:K2_TeleportTo({ X = L.back.x, Y = L.back.y, Z = L.back.z + 10 }, { Pitch = 0, Yaw = st.yaw, Roll = 0 }) end)
            toast("A área do seu amigo não carregou aqui: você voltou para onde estava")
            log("Teleporte: a area do amigo nao carregou em 15 s; voltou.")
        end
    end
end

local function teleport_now(st, p)
    coop_life.mod_tp_at = NOW
    if coop_life.spec then coop_life.spec_stop(st, false) end
    local back = { x = st.x, y = st.y, z = st.z }
    if coop_life.lv_requested then
        coop_life.lv_requested = nil
        coop_life.flush_streaming(st)
    end
    local dest = { X = p.x, Y = p.y, Z = p.z + 10 }
    local rot = { Pitch = 0, Yaw = p.yaw, Roll = 0 }
    local ok = pcall(function() st.pawn:K2_TeleportTo(dest, rot) end)
    if not ok then
        ok = pcall(function() st.pawn:K2_SetActorLocation(dest, false, {}, true) end)
    end
    if ok then
        coop_after_teleport(st, dest.Z)
        coop_life.land_start(st, back)
    end
    return ok
end

local function teleport_to_player(st, p)
    if prepare_friend_levels(p.id) > 0 then
        -- espera a area carregar (ate 6 s) antes de levar voce
        coop_life.tp_pending = { id = p.id, until_t = NOW + 6, next = NOW + 0.5 }
        coop_log("tp_wait", "Carregando a area do seu amigo antes de levar voce ate ele...")
        return true
    end
    return teleport_now(st, p)
end

local function tp_pending_update(st)
    local tp = coop_life.tp_pending
    if not tp or NOW < tp.next then return end
    tp.next = NOW + 0.5
    local p = nil
    for _, q in ipairs(remote.players) do if q.id == tp.id and q.level == st.level then p = q end end
    if not p then coop_life.tp_pending = nil return end
    coop_life.lv.at = -100      -- rele quais partes ja carregaram
    if prepare_friend_levels(p.id) == 0 or NOW > tp.until_t then
        coop_life.tp_pending = nil
        teleport_now(st, p)
    end
end

-- ---------- caiu no vazio: volta para o ultimo chao firme ----------
local function void_guard(st, dt)
    if coop_life.spec then return end
    local vg = coop_life.vg
    if not vg or vg.level ~= st.level then
        vg = { level = st.level, since = NOW, fall = 0 }
        coop_life.vg = vg
    end
    local on_ground = nil
    local okm, cm = pcall(function() return st.pawn.CharacterMovement end)
    if okm and valid(cm) then
        local ok, v = pcall(function() return cm:IsMovingOnGround() end)
        if ok and type(v) == "boolean" then on_ground = v end
    end
    if on_ground == nil then on_ground = vg.lz ~= nil and math.abs(st.z - vg.lz) < 3 end
    -- o jogo te levou para outro lugar (cena, elevador, fase): esquece o chao antigo
    if vg.lx and dist3(st.x, st.y, st.z, vg.lx, vg.ly, vg.lz or st.z) > 2500 and NOW - (coop_life.mod_tp_at or -1000) > 3 then
        vg.ground, vg.fall = nil, 0
    end
    vg.lx, vg.ly = st.x, st.y
    vg.lz = st.z
    if on_ground or coop_life.dead then
        vg.fall = 0
        if on_ground and NOW - (vg.gt or -100) > 0.5 then
            vg.gt = NOW
            vg.ground = { x = st.x, y = st.y, z = st.z, yaw = st.yaw }
        end
        return
    end
    vg.fall = vg.fall + dt
    local after_tp = NOW - (coop_life.mod_tp_at or -1000) < 120
    if vg.ground and after_tp and vg.fall > 4 and st.z < vg.ground.z - 3000 and NOW - vg.since > 5 then
        vg.fall = 0
        local gp = vg.ground
        local ok = pcall(function() st.pawn:K2_TeleportTo({ X = gp.x, Y = gp.y, Z = gp.z + 30 }, { Pitch = 0, Yaw = gp.yaw or 0, Roll = 0 }) end)
        if ok then
            toast("Você caiu para fora do mapa: voltou para o último chão firme")
            log("Caiu no vazio: voltou para " .. I(gp.x) .. "," .. I(gp.y) .. "," .. I(gp.z))
        end
    end
end

-- ---------- perseguicoes ----------
-- O monstro de cada PC e independente (o jogo nao foi feito para dois). Para nao
-- estragar a perseguicao de ninguem: enquanto um de voces esta sendo perseguido o mod
-- NAO puxa ninguem, NAO leva quem morreu ate o amigo e SEGURA as acoes do outro PC
-- (portas, volumes, puzzles); tudo isso volta quando a perseguicao acaba.
local CHASE_NOT = { "player", "firstperson", "poppycharacter", "hazmat", "ghost", "spectator", "pawn_default" }
coop_life.chase = { mons = {}, t = -100, last = {} }
coop_life.chase_mine = function()
    return NOW - coop_life.chase.t < 8
end
coop_life.chase_any = function()
    if coop_life.chase_mine() then return true end
    for _, r in pairs(coop.remote_prog) do
        if r.c and NOW - (r.at or -100) < 5 then return true end
    end
    return false
end
coop_life.chase_update = function(st)
    local ch = coop_life.chase
    if heavy_due("chase_scan", 5) then
        local list = {}
        for _, c in pairs(find_all("Character")) do
            if valid(c) and full_name(c) ~= coop.pawn_full and not lower_has_any(obj_name(c):lower(), CHASE_NOT)
                and not coop.prop_like(c) then
                list[#list + 1] = c
            end
        end
        local seen = {}
        for _, cn in ipairs(npc.CHASE_ACTORS) do
            for _, c in pairs(find_all(cn)) do
                local k = valid(c) and full_name(c)
                if k and not seen[k] then seen[k] = true; list[#list + 1] = c end
            end
        end
        ch.mons = list
    end
    if NOW - (ch.sample or -100) < 0.5 then return end
    local dt = NOW - (ch.sample or NOW)
    ch.sample = NOW
    local was = coop_life.chase_mine()
    for _, m in ipairs(ch.mons) do
        local hid = false
        if valid(m) and coop_life.loco_off and coop_life.loco_off[full_name(m)] then hid = true end
        if valid(m) and not hid then
            local okh, h = OBJ.get(m, "bHidden")
            hid = okh and h == true
        end
        if valid(m) and not hid then
            local x, y, z = actor_pos(m)
            if x then
                local k = full_name(m)
                local l = ch.last[k]
                if l and dt > 0 and dt < 2 then
                    local speed = dist3(x, y, z, l.x, l.y, l.z) / dt
                    local d = dist3(x, y, z, st.x, st.y, st.z)
                    local dprev = dist3(l.x, l.y, l.z, st.x, st.y, st.z)
                    -- monstro perto, correndo e vindo na sua direcao (ou ja colado)
                    -- 4.2.8: a Mommy (perseguicao do Cap. 2) corre ATRAS de voce na mesma velocidade: a distancia nao
                    -- diminui e a perseguicao nunca contava (morrer nela nao virava modo espectador)
                    local known = coop_life.catch_def and coop_life.catch_def(m)
                    if d < 2500 and speed > 180 and (d < dprev - 20 or d < 700 or (known and known.chase and d < 2200)) then
                        ch.t = NOW
                        ch.who = obj_name(m)
                    end
                end
                -- 4.2.8: monstro de perseguicao conhecido (Mommy...) correndo no seu mundo, mesmo longe: se voce
                -- morrer agora (ex.: a zona de morte da Mommy mata direto, de longe), foi na perseguicao
                if l and dt > 0 and dt < 2 and coop_life.catch_def then
                    local kd = coop_life.catch_def(m)
                    if kd and kd.chase and dist3(x, y, z, l.x, l.y, l.z) / dt > 180 and dist3(x, y, z, st.x, st.y, st.z) < 8000 then
                        ch.kt = NOW
                    end
                end
                ch.last[k] = { x = x, y = y, z = z }
            end
        end
    end
    local now_on = coop_life.chase_mine()
    if now_on and not was then
        log("Perseguicao comecou (" .. tostring(ch.who) .. "): sem puxar/teleportar ate acabar.")
    elseif was and not now_on then
        log("Perseguicao acabou: sincronizacao normal de novo.")
    end
end


-- ---------- 3.9.7: o SEU monstro da perseguicao para quando voce morre e assiste (lido do Cap. 5) ----------
-- Cap. 5 (BP_GenericLocomotion / 01_LabsChase_Main): o Huggy corre num trilho e, com "IsSpringChaseEnabled",
-- acelera ate GetPlayerCharacter(0) - quem joga NAQUELE PC - e da o susto (jumpscareActive + JumpscareCollider).
-- O mapa ainda tem "Huggy Kill Timer" (30 s / 15 s) que da o susto direto. Quem morria recarregava o checkpoint:
-- o Huggy DELE recomecava a perseguicao. Ao voltar para o lado do amigo, esse Huggy acelerava ate ele e matava
-- de novo ("a perseguicao comecou de novo"). Agora, enquanto voce esta morto/assistindo e logo depois de voltar,
-- o seu Huggy de perseguicao para (EndManageChaseSpring, sem susto, escondido) e os timers de morte do mapa param.
-- Se o jogo comecar uma perseguicao NOVA com ele depois (StartManageChaseSpring), ele volta ao normal.
coop_life.loco_off = {}
-- timers de morte do mapa (01_LabsChase_Main: "Huggy Kill Timer" 30 s / "Huggy Kill Timer 2" 15 s -> StartJumpscare).
-- NAO chama "Stop Huggy Kill Timer 1/2" do mapa: lido dos arquivos, o "Stop 1" LIGA o timer de 15 s e o "Stop 2"
-- solta o Huggy no trilho. Limpa o timer direto (K2_ClearAndInvalidateTimerHandle), como o proprio mapa faz.
coop_life.kill_timers_clear = function(st)
    local KSL = find_object("/Script/Engine.Default__KismetSystemLibrary")
    if not valid(KSL) then return 0 end
    local n = 0
    local list = {}
    local okl, lvl = OBJ.get(st and st.world, "PersistentLevel")
    local oka, lsa0 = OBJ.get(okl and lvl or nil, "LevelScriptActor")
    if oka and valid(lsa0) then list[#list + 1] = lsa0 end
    for _, a in pairs(find_all("LevelScriptActor")) do list[#list + 1] = a end
    for _, lsa in ipairs(list) do
        if valid(lsa) then
            for _, pn in ipairs({ "Huggy Kill Timer", "Huggy Kill Timer 2" }) do
                local okh, h = OBJ.get(lsa, pn)
                if okh and h ~= nil then
                    if pcall(function() KSL:K2_ClearAndInvalidateTimerHandle(lsa, h) end) then n = n + 1 end
                end
            end
        end
    end
    return n
end
coop_life.loco_stop_one = function(m)
    if coop_life.catch_def and coop_life.catch_def(m) then
        -- Cap. 1/2: o monstro anda e mata pelo Tick (MoveTo/trilho, KillPlayer): congela
        pcall(function() m:SetActorTickEnabled(false) end)
        OBJ.set(m, "CustomTimeDilation", 0)
    else
        call_default(m, "EndManageChaseSpring")
        OBJ.set(m, "jumpscareActive", false)
    end
    set_hidden(m, true)
    pcall(function() m:SetActorEnableCollision(false) end)
end
coop_life.loco_start_one = function(m)
    -- 4.3.9: voltou a correr sem o escudo ligado: a caixa do susto volta (senao ele passava reto sem matar)
    local S = coop_life.shield
    if S and not S.on and S.orig and S.orig[full_name(m)] ~= nil then pcall(coop_life.shield_col, m, true) end
    if coop_life.catch_def and coop_life.catch_def(m) then
        pcall(function() m:SetActorTickEnabled(true) end)
        OBJ.set(m, "CustomTimeDilation", 1)
    else
        OBJ.set(m, "jumpscareActive", true)
    end
    set_hidden(m, false)
    pcall(function() m:SetActorEnableCollision(true) end)
end
coop_life.loco_neutralize = function(st, why)
    local n = 0
    for _, m in ipairs(coop_life.chase and coop_life.chase.mons or {}) do
        if valid(m) then
            local oks, spring = OBJ.get(m, "IsSpringChaseEnabled")
            local k = full_name(m)
            -- 3.9.8: assistindo o amigo, o SEU Huggy do checkpoint (mesmo o que so corre no trilho, sem "spring")
            -- corria pelo seu mundo atras do seu boneco escondido: parecia que a perseguicao tinha recomecado.
            -- Assistindo: todos os monstros de perseguicao do seu mundo somem (voce ve o do amigo).
            local okj, ja = OBJ.get(m, "jumpscareActive")
            local hid = false
            if why == "assistindo" and okj and ja ~= nil and not coop_life.loco_off[k] then
                local okh, h = OBJ.get(m, "bHidden")
                -- so o que esta andando (o da perseguicao); o parado de uma cena mais a frente fica como esta
                coop_life.loco_pos = coop_life.loco_pos or {}
                local l = coop_life.loco_pos[k]
                local x, y, z = actor_pos(m)
                local moving = l and x and dist3(x, y, z, l.x, l.y, l.z) > 30
                if x then coop_life.loco_pos[k] = { x = x, y = y, z = z } end
                coop_life.loco_seen = coop_life.loco_seen or {}
                if moving then coop_life.loco_seen[k] = NOW end
                hid = not (okh and h == true) and NOW - (coop_life.loco_seen[k] or -100) < 3
            end
            -- Cap. 1/2: o monstro de perseguicao andando no seu mundo enquanto voce assiste tambem para
            if why == "assistindo" and not hid and not coop_life.loco_off[k] and coop_life.catch_def(m) then
                for _, x in ipairs(coop_life.loco_mons()) do
                    if x.m == m and x.ja then hid = true end
                end
            end
            if (oks and spring == true) or hid then
                coop_life.loco_stop_one(m)
                coop_life.loco_off[k] = { a = m, at = NOW }
                n = n + 1
            end
        end
    end
    if n > 0 then
        coop_life.kill_timers_clear(st)
        coop_log("loco_off_" .. tostring(why), "Perseguicao: o seu monstro parou (" .. tostring(why) .. ") - ele nao corre atras de voce agora.")
    end
    return n
end
coop_life.loco_update = function(st)
    if NOW - (coop_life.loco_at or -100) < 0.5 then return end
    coop_life.loco_at = NOW
    -- 3.9.7: o mapa da o susto em quem fica parado 30 s/15 s numa area da perseguicao - no coop, quem espera o
    -- amigo morria. Com o amigo longe (ainda vindo), esse timer nao mata quem esta esperando.
    if NOW - (coop_life.kt_at or -100) > 1 then
        coop_life.kt_at = NOW
        local far = false
        for _, p in ipairs(remote.players) do
            if p.id ~= remote.my_id and p.level == st.level and p.chapter == CHAPTER and p.x and dist3(p.x, p.y, p.z, st.x, st.y, st.z) > 2000 then far = true end
        end
        if far and coop_life.kill_timers_clear(st) > 0 then
            coop_log("kt_clear", "Perseguicao: o timer de morte do mapa (ficar parado) nao conta enquanto o amigo esta longe.")
        end
    end
    local hold = coop_life.spec ~= nil or coop_life.spec_hold == true
        or (coop_life.died_in_chase and (coop.level_at or -100) > (coop_life.death_at or -100) and NOW - (coop.level_at or -100) < 60)
    if hold then
        -- 3.9.9: qualquer cena que o jogo tocar depois de recarregar o checkpoint (o comeco da perseguicao de novo)
        -- e pulada enquanto voce vai assistir o amigo - nao so as que o mod ja conhecia
        if coop_life.death_at and (coop.level_at or -100) > coop_life.death_at and NOW - (coop.level_at or -100) < 60 then
            for _, a in pairs(find_all("LevelSequenceActor")) do
                if valid(a) then
                    local okp, pl = pcall(function() return a.SequencePlayer:IsPlaying() end)
                    if okp and pl == true then
                        if not pcall(function() a.SequencePlayer:GoToEndAndStop() end) then pcall(function() a.SequencePlayer:Stop() end) end
                        coop_log("cena_pula2", "Voce morreu na perseguicao: a cena do checkpoint foi pulada (voce vai assistir o amigo).")
                    end
                end
            end
        end
        if NOW - (coop.level_at or -100) < 3 then return end      -- mapa acabou de recarregar: espera assentar
        coop_life.loco_neutralize(st, "assistindo")
        coop_life.loco_until = NOW + 12
        return
    end
    -- depois de voltar: o seu Huggy daquela perseguicao so volta a correr se o do amigo tambem estiver correndo
    -- atras dele (perseguicao nova, os dois juntos) ou se nao houver amigo no mapa
    if next(coop_life.loco_off) == nil and not coop_life.stale_chase then return end
    local friend_in, friend_cls = false, {}
    for _, p in ipairs(remote.players) do
        local r = coop.remote_extra[p.id]
        if p.id ~= remote.my_id and p.level == st.level and p.chapter == CHAPTER then
            friend_in = true
            if r and r.mh and NOW - (r.at or -100) < 2 then
                for cn, fx, fy, fz in r.mh:gmatch("([%w_]+),[^,]*,(%-?%d+),(%-?%d+),(%-?%d+)") do
                    friend_cls[cn] = friend_cls[cn] or {}
                    local t = friend_cls[cn]
                    t[#t + 1] = { tonumber(fx), tonumber(fy), tonumber(fz) }
                end
            end
        end
    end
    for k, rec in pairs(coop_life.loco_off) do
        local m = rec.a
        if not valid(m) then
            coop_life.loco_off[k] = nil
        else
            local oks, spring = OBJ.get(m, "IsSpringChaseEnabled")
            local okc, cls = pcall(function() return m:GetClass() end)
            local cn = (okc and cls and valid(cls)) and obj_name(cls) or "?"
            local mx, my, mz = actor_pos(m)
            local near = mx and dist3(mx, my, mz, st.x, st.y, st.z) < 4000
            local after = not (coop_life.loco_until and NOW < coop_life.loco_until)
            -- 4.0.0: so volta se o Huggy do AMIGO esta no mesmo lugar que o seu (o mesmo pedaco da perseguicao).
            -- O seu podia ser jogado de volta ao comeco de um trilho (BP_Teleport_Trigger, quando voce passa por
            -- ele) que o amigo ja tinha passado: a perseguicao "comecava de novo" depois de acabar.
            local same = false
            for _, fp in ipairs(friend_cls[cn] or {}) do
                if mx and dist3(mx, my, mz, fp[1], fp[2], fp[3]) < 1500 then same = true end
            end
            if after and (not friend_in or (same and near)) and not (oks and spring == true) then
                -- perseguicao nova perto de voce junto com o amigo (ou voce sozinho no mapa): o monstro volta
                coop_life.loco_start_one(m)
                coop_life.loco_off[k] = nil
                log("Perseguicao nova junto com o amigo: o seu monstro voltou ao normal (" .. obj_name(m) .. ").")
            elseif oks and spring == true then
                if not friend_in or (same and after) then
                    coop_life.loco_start_one(m)
                    coop_life.loco_off[k] = nil
                    log("Perseguicao nova junto com o amigo: o seu monstro voltou ao normal (" .. obj_name(m) .. ").")
                else
                    coop_life.loco_stop_one(m)
                    rec.at = NOW
                    coop_log("loco_keep", "Perseguicao: o seu monstro do checkpoint continua parado (o amigo ja passou dessa parte).")
                end
            end
        end
    end
    if coop_life.loco_until and NOW >= coop_life.loco_until then coop_life.loco_until = nil end
    -- 4.0.0: depois de voltar, um Huggy SEU que comecar a correr longe de onde esta o do amigo e um pedaco da
    -- perseguicao que o amigo ja passou (o gatilho do seu mundo jogou ele ao comeco do trilho): fica parado
    if coop_life.stale_chase and friend_in then
        coop_life.loco_pos2 = coop_life.loco_pos2 or {}
        for _, x in ipairs(coop_life.loco_mons()) do
            local m = x.m
            local k = full_name(m)
            local mx, my, mz = actor_pos(m)
            local l = coop_life.loco_pos2[k]
            if mx then coop_life.loco_pos2[k] = { mx, my, mz } end
            if mx and l and not coop_life.loco_off[k] and dist3(mx, my, mz, l[1], l[2], l[3]) > 30 then
                local okc, cls = pcall(function() return m:GetClass() end)
                local cn = (okc and cls and valid(cls)) and obj_name(cls) or "?"
                local same = false
                for _, fp in ipairs(friend_cls[cn] or {}) do
                    if dist3(mx, my, mz, fp[1], fp[2], fp[3]) < 1500 then same = true end
                end
                if not same then
                    coop_life.loco_stop_one(m)
                    coop_life.loco_off[k] = { a = m, at = NOW }
                    coop_log("loco_stale", "Perseguicao: um pedaco que o amigo ja passou ia comecar de novo no seu mundo - o Huggy ficou parado.")
                end
            end
        end
    end
    -- recem-voltado: tambem para os que o jogo ligou agora (o checkpoint recomecando)
    if coop_life.loco_until then coop_life.loco_neutralize(st, "voltou") end
end

-- ---------- 3.9.9: pego pelo Huggy no coop = assiste o amigo SEM recarregar (lido do Cap. 5) ----------
-- Antes, quem era pego morria de verdade: o jogo DELE recarregava o checkpoint (cena de novo, Huggy de novo,
-- portas fechadas...) e, ao voltar para o lado do amigo, a perseguicao "recomecava" no mundo dele. Agora, com um
-- amigo ainda vivo na perseguicao, o susto do SEU Huggy (BP_GenericLocomotion: JumpscareCollider + Jumpscare) nao
-- mata: quando ele te alcanca, voce vai direto para o modo espectador, sem recarregar nada. Se TODOS forem pegos,
-- o ultimo morre normal e quem estava assistindo tambem toma o susto do proprio Huggy (todos voltam ao checkpoint,
-- como no jogo). Os timers de "ficar parado" do mapa tambem nao matam enquanto o escudo esta ligado.
coop_life.shield = { cols = {}, armed = {}, orig = {}, on = false }
coop_life.friend_alive = function(st)
    for _, p in ipairs(remote.players) do
        local r = coop.remote_extra[p.id]
        if p.id ~= remote.my_id and p.level == st.level and p.chapter == CHAPTER and not (r and NOW - (r.at or -100) < 3 and (r.dead or r.spec)) then
            return p
        end
    end
    return nil
end
-- Cap. 1 e 2 (lido dos arquivos): como cada monstro de perseguicao mata
--  HuggyCharacter_BP (Cap. 1, Huggy que corre atras de voce): "Capsule" encosta no jogador e isRevealed? -> susto
--  HuggyVent_Character (Cap. 1, perseguicao final nos dutos): "Capsule" encosta no jogador -> susto
--  MommyGoAlongSpline (Cap. 2, perseguicao da Mommy): "Box" encosta (Use Kill Box) ou ela passa de voce no
--      trilho -> KillPlayer
coop_life.CATCH = {
    HuggyCharacter_BP_C = { comp = "Capsule", armed = "isRevealed?", margin = 90 },
    HuggyVent_Character_C = { comp = "Capsule", margin = 90 },
    -- 4.2.8 (lido do MommyGoAlongSpline): ela mata tambem pela "Chase Box" (Use Kill Box), pela "Sphere" + distancia
    -- do "Jumpscare Center" (Jumpscare Size) e, na zona de morte, direto ("Kill Instead of Seek and Destroy")
    MommyGoAlongSpline_C = { comp = "Box", extra = { "Chase Box", "Sphere" }, center = "Jumpscare Center", size = "Jumpscare Size",
        nokill = "Kill Instead of Seek and Destroy", margin = 260, kill = "KillPlayer", chase = true },
    MommyGoAlongSpline_ConveyorAccessRoom_C = { comp = "Box", extra = { "Chase Box", "Sphere" }, center = "Jumpscare Center",
        size = "Jumpscare Size", nokill = "Kill Instead of Seek and Destroy", margin = 260, kill = "KillPlayer", chase = true },
    -- Cap. 3 (lido dos arquivos): DogDay, CatNap e o Huggy do pesadelo matam pela "DeathCollision"
    BP_DogDay_Chase_C = { comp = "DeathCollision", margin = 120, kill = "ForceJumpscare" },
    BP_CatNap_Chase_C = { comp = "DeathCollision", margin = 120 },
    BP_NightmareHuggyChaseUpdated_C = { comp = "DeathCollision", margin = 120 },
    BP_NightmareHuggyChase_FurChild_C = { comp = "DeathCollision", margin = 120 },
    -- Cap. 4 (lido dos arquivos): corrida do Doutor ("KillVolume") e o Yarnaby da cena ("JumpscareTrigger")
    BP_Doctor_WraithRun_C = { comp = "KillVolume", margin = 120 },
    BP_Yarnaby_Cinematic_C = { comp = "JumpscareTrigger", margin = 120 },
}
coop_life.catch_def = function(m)
    local okc, cls = pcall(function() return m:GetClass() end)
    if not (okc and cls and valid(cls)) then return nil end
    local d = coop_life.CATCH[obj_name(cls)]
    if d == nil then
        -- (subclasse de um deles)
        pcall(function()
            local sup = cls:GetSuperStruct()
            if sup and valid(sup) then d = coop_life.CATCH[obj_name(sup)] end
        end)
    end
    return d
end
coop_life.loco_mons = function()
    local out = {}
    for _, m in ipairs(coop_life.chase and coop_life.chase.mons or {}) do
        if valid(m) then
            local d = coop_life.catch_def(m)
            if d then
                local armed = true
                if d.armed then
                    local oka, a = OBJ.get(m, d.armed)
                    armed = oka and a == true
                end
                -- so conta quem esta andando (perseguindo), nao o parado de uma cena
                coop_life.catch_pos = coop_life.catch_pos or {}
                local k = full_name(m)
                local x, y, z = actor_pos(m)
                local l = coop_life.catch_pos[k]
                if x then
                    if not l or dist3(x, y, z, l[1], l[2], l[3]) > 15 then coop_life.catch_pos[k] = { x, y, z, NOW }
                    else coop_life.catch_pos[k] = { l[1], l[2], l[3], l[4] } end
                end
                local moving = l and NOW - (l[4] or -100) < 1.5
                out[#out + 1] = { m = m, ja = armed and moving or false, def = d }
            else
                local okj, ja = OBJ.get(m, "jumpscareActive")
                if okj and ja ~= nil then out[#out + 1] = { m = m, ja = ja } end
            end
        end
    end
    return out
end
coop_life.shield_col = function(m, on)
    local d = coop_life.catch_def(m)
    -- 4.2.8: as outras pecas que matam (Mommy: "Chase Box", "Sphere") e o "mata direto" da zona de morte
    if d and d.extra then
        local S = coop_life.shield
        S.orig2 = S.orig2 or {}
        local k0 = full_name(m)
        for _, cn in ipairs(d.extra) do
            local okx, cx = OBJ.get(m, cn)
            if okx and cx and OBJ.live(cx) then
                local kk = k0 .. "|" .. cn
                if not on then
                    if S.orig2[kk] == nil then
                        local okg, ce = pcall(function() return cx:GetCollisionEnabled() end)
                        S.orig2[kk] = (okg and tonumber(ce)) or 1
                    end
                    pcall(function() cx:SetGenerateOverlapEvents(false) end)
                    pcall(function() cx:SetCollisionEnabled(0) end)
                elseif S.orig2[kk] ~= nil then
                    local o = S.orig2[kk]
                    if o == 0 then o = 1 end
                    pcall(function() cx:SetGenerateOverlapEvents(true) end)
                    pcall(function() cx:SetCollisionEnabled(o) end)
                    S.orig2[kk] = nil
                end
            end
        end
        if d.nokill then
            local kk = k0 .. "|nokill"
            if not on then
                if S.orig2[kk] == nil then
                    local okn, nv = OBJ.get(m, d.nokill)
                    if okn and nv ~= nil then S.orig2[kk] = nv end
                end
                OBJ.set(m, d.nokill, false)
            elseif S.orig2[kk] ~= nil then
                OBJ.set(m, d.nokill, S.orig2[kk])
                S.orig2[kk] = nil
            end
        end
    end
    local okc, col = OBJ.get(m, d and d.comp or "JumpscareCollider")
    if okc and col and OBJ.live(col) then
        local S = coop_life.shield
        local k = full_name(m)
        if not on then
            if S.orig[k] == nil then
                local okg, ce = pcall(function() return col:GetCollisionEnabled() end)
                S.orig[k] = (okg and tonumber(ce)) or 1
            end
            pcall(function() col:SetCollisionEnabled(0) end)
            -- 4.2.0: o Huggy do Cap. 1 (HuggyCharacter_BP) LIGA a "Capsule" de novo a cada passo da corrida
            -- (MoveTo -> SetCollisionEnabled): desligar uma vez so nao bastava e ele matava 1 s depois de pegar.
            -- Sem eventos de encostar, a capsula nao mata mesmo ligada (o jogo nao mexe nisso).
            pcall(function() col:SetGenerateOverlapEvents(false) end)
        else
            local o = S.orig[k] or 1
            if o == 0 then o = 1 end
            pcall(function() col:SetGenerateOverlapEvents(true) end)
            pcall(function() col:SetCollisionEnabled(o) end)
            S.orig[k] = nil
        end
        return true
    end
    return false
end
-- a caixa do susto do jogo (JumpscareCollider) encostou em voce - o mesmo teste que o jogo faz (sobreposicao)
coop_life.in_jumpscare_box = function(m, st, mx, my, mz)
    local d = coop_life.catch_def(m)
    -- 4.2.8: Mommy: o teste do jogo e a distancia (sem altura) do "Jumpscare Center" ate voce <= "Jumpscare Size",
    -- ou voce dentro da "Chase Box": pega um pouco ANTES (com folga)
    if d and d.center then
        local okj, jc = OBJ.get(m, d.center)
        local oks, js = OBJ.get(m, d.size)
        js = (oks and tonumber(js)) or 0
        if okj and jc and OBJ.live(jc) then
            local okl, c = pcall(function() return jc:K2_GetComponentLocation() end)
            if okl and c and c.X then
                local dx, dy = st.x - c.X, st.y - c.Y
                local r = js + (d.margin or 260)
                if dx * dx + dy * dy <= r * r and math.abs(st.z - c.Z) < 400 then return true end
            end
        end
        for _, cn in ipairs(d.extra or {}) do
            local okx, cx = OBJ.get(m, cn)
            if okx and cx and OBJ.live(cx) then
                local okl, c = pcall(function() return cx:K2_GetComponentLocation() end)
                local oke, e = pcall(function() return cx:GetScaledBoxExtent() end)
                if okl and c and c.X and oke and e and e.X then
                    local mg = 120
                    if math.abs(st.x - c.X) <= e.X + mg and math.abs(st.y - c.Y) <= e.Y + mg and math.abs(st.z - c.Z) <= e.Z + 150 then
                        return true
                    end
                end
            end
        end
    end
    local okc, col = OBJ.get(m, d and d.comp or "JumpscareCollider")
    if d then
        -- Cap. 1/2: a caixa/capsula de pegar (com folga: pega ANTES do jogo matar)
        local margin = d.margin or 100
        if okc and col and OBJ.live(col) then
            local okl, c = pcall(function() return col:K2_GetComponentLocation() end)
            local okb, b = pcall(function() return col.Bounds end)
            if okl and c and c.X then
                local r = (okb and b and b.SphereRadius and tonumber(b.SphereRadius)) or 60
                local dd = dist3(st.x, st.y, st.z, c.X, c.Y, c.Z)
                return dd <= r + margin
            end
        end
        return dist3(mx, my, mz, st.x, st.y, st.z) < 150 + margin
    end
    if okc and col and OBJ.live(col) then
        local okl, c = pcall(function() return col:K2_GetComponentLocation() end)
        local oke, e = pcall(function() return col:GetScaledBoxExtent() end)
        if okl and c and c.X and oke and e and e.X then
            local r = math.max(e.X, e.Y) + 45
            local dx, dy = st.x - c.X, st.y - c.Y
            return dx * dx + dy * dy <= r * r and math.abs(st.z - c.Z) <= e.Z + 100
        end
    end
    return dist3(mx, my, mz, st.x, st.y, st.z) < 220
end
coop_life.catch_update = function(st)
    if NOW - (coop_life.catch_at or -100) < 0.2 then return end
    coop_life.catch_at = NOW
    local S = coop_life.shield
    -- foi pego (sem morrer) e o modo espectador acabou
    local cg = coop_life.caught
    if cg and not coop_life.spec then
        coop_life.caught = nil
        if not coop_life.friend_alive(st) then
            -- todos foram pegos: voce toma o susto do seu Huggy e volta ao checkpoint como no jogo
            local m = cg.mon
            if not valid(m) then
                for _, x in ipairs(coop_life.loco_mons()) do m = x.m break end
            end
            if valid(m) then
                coop_life.loco_off[full_name(m)] = nil
                coop_life.loco_start_one(m)
                coop_life.shield_col(m, true)
                OBJ.set(m, "JumpscareStarted", false)
                log("Todos foram pegos: o seu monstro da o susto (volta ao checkpoint como no jogo).")
                coop_life.all_caught_at = NOW
                local d = coop_life.catch_def(m)
                local done = false
                if d and d.kill then done = call_default(m, d.kill)
                elseif not d then done = call_default(m, "Jumpscare", st.pawn) end
                if not done then
                    local x, y, z = actor_pos(m)
                    if x then pcall(function() st.pawn:K2_SetActorLocation({ X = x, Y = y, Z = z }, false, {}, true) end) end
                end
            end
        elseif NOW - (coop_life.revived_at or -100) < 2 then
            log("Perseguicao: de volta ao lado do amigo; o seu monstro continua parado (o do amigo e so imagem aqui).")
        else
            log("Perseguicao acabou: voce continua de onde o amigo esta (sem recarregar o checkpoint).")
        end
        return
    end
    local mons = coop_life.loco_mons()
    local alive_friend = coop_life.friend_alive(st)
    local want = cfg.Spectate and #mons > 0 and alive_friend ~= nil and not coop_life.dead and not coop_life.spec
        and not coop_life.spec_hold and valid(st.pawn)
    if want then
        if not S.on then
            S.on = true
            coop_log("shield_on", "Perseguicao no coop: se o Huggy te pegar, voce assiste o amigo (sem recarregar o checkpoint).")
        end
        for _, x in ipairs(mons) do
            local m = x.m
            local k = full_name(m)
            -- 4.2.0: a cada passo (o jogo liga a capsula de novo sozinho)
            if not coop_life.loco_off[k] and coop_life.shield_col(m, false) then S.cols[k] = m end
            if x.ja == true then S.armed[k] = NOW end
            -- o Huggy com susto ligado (do jogo) te alcancou: pego
            local mx, my, mz = actor_pos(m)
            local okh, h = OBJ.get(m, "bHidden")
            if x.ja == true and mx and not (okh and h == true) and coop_life.in_jumpscare_box(m, st, mx, my, mz) then
                local p = alive_friend
                if coop_life.spec_start(st, p) then
                    coop_life.caught = { at = NOW, mon = m }
                    -- os outros monstros que estao correndo no seu mundo tambem param (nao matam o boneco escondido)
                    for _, y in ipairs(mons) do
                        local ky = full_name(y.m)
                        if y.def and y.ja and not coop_life.loco_off[ky] then
                            coop_life.loco_stop_one(y.m)
                            coop_life.loco_off[ky] = { a = y.m, at = NOW }
                        end
                    end
                    coop_life.died_in_chase = false
                    log("Pego pelo Huggy (" .. obj_name(m) .. "): assistindo " .. tostring(p.name) .. " sem recarregar.")
                    toast("O monstro te pegou: assistindo " .. tostring(p.name) .. " até a perseguição acabar")
                    break
                end
            end
        end
        if NOW - (S.kt_at or -100) > 1 then S.kt_at = NOW; coop_life.kill_timers_clear(st) end
    elseif S.on and not coop_life.spec then
        -- escudo desligado (sozinho, amigo morto/assistindo, voce morto): o susto volta ao normal
        S.on = false
        for k, m in pairs(S.cols) do
            -- 4.3.9: tambem o monstro que estava parado (loco_off): antes a caixa do susto dele ficava desligada e,
            -- quando ele voltava a correr (o amigo morreu na parte do fogo), passava reto por voce sem matar
            if valid(m) then coop_life.shield_col(m, true) end
            S.cols[k] = nil
        end
        coop_log("shield_off", "Perseguicao: o susto do Huggy voltou ao normal (nenhum amigo vivo na perseguicao).")
    end
end

-- ---------- modo espectador ----------
-- Quem morre numa perseguicao (ou enquanto o amigo esta numa) nao volta no meio dela:
-- fica assistindo o amigo por uma camera atras dele. Quando a perseguicao acaba,
-- volta a jogar ao lado do amigo.
-- Espectador SEM trocar a camera do jogo (trocar a camera para outro ator travava o jogo no
-- Cap. 5): o seu proprio boneco fica escondido, sem colisao e sem andar, e o mod o leva a cada
-- quadro para tras do amigo, olhando para ele. A camera do jogo continua sendo a sua.
coop_life.spec_cam_pos = function(g)
    local yr = math.rad(g.cyaw or 0)
    return { X = g.cx - math.cos(yr) * 260, Y = g.cy - math.sin(yr) * 260, Z = g.cz + 60 },
           { Pitch = -15, Yaw = g.cyaw or 0, Roll = 0 }
end
-- Marca no disco "entrando no modo espectador": se o jogo fechar (crash) no meio, na proxima vez
-- o mod ve a marca e nao usa mais o espectador neste capitulo (volta no checkpoint do jogo).
coop_life.spec_mark_path = MOD_DIR .. "/espectador2_" .. CHAPTER .. ".txt"
coop_life.spec_mark = function(txt)
    local f = io.open(coop_life.spec_mark_path, "w")
    if f then f:write(txt) f:close() end
end
coop_life.spec_broken = (function()
    local f = io.open(coop_life.spec_mark_path, "r")
    if not f then return false end
    local t = f:read("*a") or ""
    f:close()
    return t:find("entrando", 1, true) ~= nil or t:find("desligado", 1, true) ~= nil
end)()
if coop_life.spec_broken then
    coop_life.spec_mark("desligado: o jogo fechou entrando no modo espectador. Apague este arquivo para tentar de novo.")
    log("Modo espectador DESLIGADO neste capitulo: da ultima vez o jogo fechou ao entrar nele.")
end
coop_life.spec_freeze = function(st, on)
    local pawn, pc = st.pawn, st.pc
    if not valid(pawn) then return end
    if on then log("Modo espectador: passo 1 (esconder)") end
    set_hidden(pawn, on)
    -- a GrabPack de primeira pessoa (bracos) e as maos sao pecas separadas: esconde tambem
    pcall(function() pawn.Mesh:SetVisibility(not on, true) end)
    for _, cn in ipairs({ "CharacterMesh0", "LHand Rig", "RHand Rig", "GrabPack", "Grabpack" }) do
        pcall(function()
            local c = pawn[cn]
            if c and valid(c) then c:SetVisibility(not on, true) end
        end)
    end
    if on then
        coop_life.spec_hidden_hands = {}
        for _, h in ipairs(coop.hands or {}) do
            if valid(h) then
                local okh, wh = pcall(function() return h.bHidden end)
                if not (okh and wh == true) then
                    set_hidden(h, true)
                    coop_life.spec_hidden_hands[#coop_life.spec_hidden_hands + 1] = h
                end
            end
        end
    else
        for _, h in ipairs(coop_life.spec_hidden_hands or {}) do
            if valid(h) then set_hidden(h, false) end
        end
        coop_life.spec_hidden_hands = nil
    end
    if on then log("Modo espectador: passo 2 (sem colisao)") end
    pcall(function() pawn:SetActorEnableCollision(not on) end)    -- nao aciona gatilhos/monstros
    if on then log("Modo espectador: passo 3 (sem controle)") end
    if valid(pc) then
        if on then pcall(function() pawn:DisableInput(pc) end)
        else pcall(function() pawn:EnableInput(pc) end) end
    end
    if on then log("Modo espectador: passo 4 (sem gravidade)") end
    -- sem gravidade enquanto assiste (NAO troca o modo de movimento: isso travava o jogo)
    local okm, cm = OBJ.get(pawn, "CharacterMovement")
    if okm and OBJ.live(cm) then
        if on then
            local okg, gs = OBJ.get(cm, "GravityScale")
            coop_life.spec_gravity = (okg and tonumber(gs)) or 1
            OBJ.set(cm, "GravityScale", 0)
        else
            OBJ.set(cm, "GravityScale", coop_life.spec_gravity or 1)
        end
        OBJ.set(cm, "Velocity", { X = 0, Y = 0, Z = 0 })
    end
end
coop_life.spec_start = function(st, p)
    local g = ghosts[p.id]
    if not g or not valid(g.body) or not valid(st.pawn) or not valid(st.pc) then return false end
    if coop_life.spec_broken then return false end
    local okb, back = pcall(function() return st.pawn:K2_GetActorLocation() end)
    coop_life.spec_mark("entrando " .. os.date("%Y-%m-%d %H:%M:%S"))
    coop_life.spec_freeze(st, true)
    local ce0, since = {}, NOW
    local rs = coop_life.spec_resume
    if rs and NOW - rs.at < 60 then
        ce0, since = rs.ce0, rs.since              -- o jogo recarregou no meio: continua assistindo
    else
        for id, r in pairs(coop.remote_prog) do ce0[id] = r.ce or 0 end
    end
    coop_life.spec_resume = nil
    coop_life.spec = { id = p.id, name = p.name, since = since, calm = nil, level = st.level, ce0 = ce0,
                       pawn_full = full_name(st.pawn), back = okb and back or nil }
    toast("Você morreu na perseguição: assistindo " .. p.name .. " até ela acabar   (setas ← → trocam de amigo)")
    log("Modo espectador: assistindo " .. p.name .. " ate a perseguicao acabar.")
    return true
end
coop_life.spec_stop = function(st, go_to_friend, won, stay)
    local sp = coop_life.spec
    if not sp then return end
    coop_life.spec = nil
    coop.seq_catchup_at = NOW + 3        -- 4.3.2: aplica o fim das cenas que o amigo viu enquanto voce assistia
    -- 4.0.0: o SEU mundo ficou para tras na perseguicao (ou recarregou): ate trocar de mapa, os pedacos dela que
    -- o seu jogo "comecar de novo" (voce passando pelos gatilhos) nao valem
    coop_life.stale_chase = true
    -- 3.8.6: o amigo VENCEU a perseguicao: depois de levar voce ate ele, encerra a SUA perseguicao
    -- tambem (cada PC roda a sua: senao o seu monstro continuava correndo atras de voce)
    if won then coop_life.end_chase_at = NOW + 2.5 end
    coop_life.spec_freeze(st, false)
    if not sp.ok_mark then coop_life.spec_mark("ok") end
    log("Modo espectador: fim.")
    local p = friend_target(st, sp.id)
    if stay then p = nil end              -- 4.2.10: o amigo nao esta jogando (morto/assistindo): fica onde esta
    if p and p.id == sp.id then
        -- volta ao lado do amigo (sem amigo: fica onde a camera estava, que e perto dele)
        if teleport_to_player(st, p) and go_to_friend then toast("De volta ao jogo, ao lado de " .. p.name) end
    end
end
coop_life.spec_update = function(st)
    local sp = coop_life.spec
    if not sp then return end
    -- o jogo recarregou o mapa ou trocou o boneco (renascer): sai sem tocar em nada antigo
    if sp.level ~= st.level or not valid(st.pawn) or full_name(st.pawn) ~= sp.pawn_full then
        -- o jogo recarregou (renasceu no checkpoint): volta a assistir assim que assentar
        coop_life.spec = nil
        -- (o boneco novo nasceu normal: NAO mexe nele agora, isso fechava o jogo)
        coop_life.spec_hidden_hands = nil
        if not sp.ok_mark then coop_life.spec_mark("ok") end
        coop_life.spec_resume = { ce0 = sp.ce0, since = sp.since, at = NOW }
        coop_life.died_in_chase = true
        coop_life.respawn_at, coop_life.respawn_deadline = NOW + 1, NOW + 40
        log("Modo espectador: o jogo recarregou; voltando a assistir.")
        return
    end
    local g = ghosts[sp.id]
    local ex = coop.remote_extra[sp.id]
    local p = friend_target(st, sp.id)
    if not p or p.id ~= sp.id or not g or not valid(g.body) or (ex and ex.dead) then
        -- o amigo assistido saiu ou morreu: passa a assistir outro; sem ninguem, volta a jogar
        if not coop_life.spec_switch(st, 1, true) then
            coop_life.spec_stop(st, false)
        end
        return
    end
    -- 3.9.8: as partes do mapa carregam pelos gatilhos que o SEU boneco toca - escondido e sem colisao, ele nao
    -- toca em nada e as areas nao carregavam para quem assiste. Carrega aqui as partes que o amigo tem abertas.
    if NOW - (sp.lv_at or -100) > 1 then
        sp.lv_at = NOW
        local nl = prepare_friend_levels(sp.id)
        if nl > 0 then coop_log("spec_lv", "Modo espectador: carregando as partes do mapa que o amigo esta vendo.") end
    end
    -- leva o seu boneco (escondido) para tras do amigo e vira a camera para ele
    local loc, rot = coop_life.spec_cam_pos(g)
    if not sp.moved then log("Modo espectador: passo 5 (camera atras do amigo)") end
    pcall(function() st.pawn:K2_SetActorLocation(loc, false, {}, true) end)
    if not sp.moved then
        sp.moved = true
        log("Modo espectador: passo 6 (ok)")
    end
    if NOW - (sp.rehide or -100) > 1 then
        -- o jogo pode mostrar a GrabPack/maos de novo (trocar de mao, renascer): esconde de novo
        sp.rehide = NOW
        pcall(function() st.pawn.Mesh:SetVisibility(false, true) end)
        for _, h in ipairs(coop.hands or {}) do
            if valid(h) then
                local okh, wh = pcall(function() return h.bHidden end)
                if not (okh and wh == true) then
                    set_hidden(h, true)
                    coop_life.spec_hidden_hands = coop_life.spec_hidden_hands or {}
                    coop_life.spec_hidden_hands[#coop_life.spec_hidden_hands + 1] = h
                end
            end
        end
    end
    if not sp.ok_mark and NOW - sp.since > 5 then
        sp.ok_mark = true
        coop_life.spec_mark("ok")             -- passou dos primeiros segundos sem travar
    end
    pcall(function() st.pawn.CharacterMovement.Velocity = { X = 0, Y = 0, Z = 0 } end)
    pcall(function() st.pc:SetControlRotation(rot) end)
    -- 4.2.10: ninguem mais esta jogando (o amigo tambem morreu ou tambem esta assistindo): os dois assistiam um ao
    -- outro para sempre e depois "voltavam" para o lado do outro e caiam no vazio. Volta a jogar daqui.
    if not coop_life.friend_alive(st) and not coop_life.caught then
        sp.alone = sp.alone or NOW
        if NOW - sp.alone > 4 then
            log("Modo espectador: ninguem mais esta jogando (o amigo tambem morreu/assiste) - voltando a jogar daqui.")
            toast("Ninguém mais está jogando: você volta a jogar")
            coop_life.spec_stop(st, false, false, true)
            return
        end
    else
        sp.alone = nil
    end
    if coop_life.chase_any() then sp.calm = nil
    else sp.calm = sp.calm or NOW end
    -- volta a jogar SO quando a perseguicao acabou:
    --  * o jogo do amigo terminou a perseguicao (evento de fim de perseguicao), ou
    --  * 25 s seguidos sem ninguem sendo perseguido (capitulos sem esse evento)
    local won = false
    for id, r in pairs(coop.remote_prog) do
        if (r.ce or 0) > (sp.ce0[id] or 0) then won = true end
    end
    if won or (sp.calm and NOW - sp.calm > 25) or NOW - sp.since > 600 then
        coop_life.spec_stop(st, true, won)
        return
    end
    -- 4.5.0: perseguicao mais coop: pego pelo monstro, voce assiste so uns segundos e volta a correr AO LADO do
    -- amigo (o seu monstro continua parado: so o do amigo corre, e no seu PC ele e so a imagem). Antes voce
    -- assistia ate a perseguicao inteira acabar (mais de 1 minuto no Huggy do Cap. 1).
    local rv = tonumber(cfg.ChaseReviveSeconds) or 8
    if rv > 0 and coop_life.caught and NOW - sp.since > rv and coop_life.friend_alive(st) then
        log("Perseguicao: voce volta a correr ao lado de " .. tostring(sp.name) .. " (" .. rv .. " s depois de ser pego).")
        coop_life.revived_at = NOW
        coop_life.spec_stop(st, true, false)
        toast("Back in the chase - run with " .. tostring(sp.name) .. "!")
        return
    end
    if NOW - (sp.remind or sp.since) > 20 then
        sp.remind = NOW
        toast("Assistindo " .. sp.name .. ": você volta quando a perseguição acabar")
    end
end

-- troca de amigo assistido (setas <- e ->)
coop_life.spec_switch = function(st, dir, quiet)
    local sp = coop_life.spec
    if not sp then return false end
    local list = {}
    for _, p in ipairs(remote.players) do
        local ex = coop.remote_extra[p.id]
        if p.chapter == CHAPTER and p.level == st.level and p.id ~= remote.my_id and not (ex and ex.dead)
            and ghosts[p.id] and valid(ghosts[p.id].body) then
            list[#list + 1] = p
        end
    end
    if #list == 0 then return false end
    table.sort(list, function(a, b) return a.id < b.id end)
    local cur = 0
    for i, p in ipairs(list) do if p.id == sp.id then cur = i end end
    local nxt = list[((cur - 1 + dir) % #list) + 1]
    if cur == 0 then nxt = list[1] end
    if nxt.id == sp.id and not quiet then
        UI_toast("Só " .. nxt.name .. " para assistir")
        return true
    end
    sp.id, sp.name = nxt.id, nxt.name
    UI_toast("Assistindo " .. nxt.name .. "   (setas ← → trocam)")
    log("Modo espectador: assistindo " .. nxt.name)
    return true
end

-- 4.2.10: alguem (alem de voce) ainda esta jogando: vivo, sem estar assistindo, e nao "todos foram pegos" agora
coop_life.someone_playing = function(st)
    if NOW - (coop_life.all_caught_at or -100) < 20 then return false end
    return st ~= nil and coop_life.friend_alive(st) ~= nil
end
-- o amigo tambem morreu perto da sua morte, ou esta assistindo/esperando para assistir: ninguem assiste ninguem
coop_life.both_died = function(p, ex)
    if ex and NOW - (ex.at or -100) < 3 and (ex.spec or ex.dead) then return true end
    local fd = (coop_life.fdied_at or {})[p.id]
    if fd and math.abs(fd - (coop_life.death_at or -1000)) < 30 then return true end
    if NOW - (coop_life.all_caught_at or -100) < 40 then return true end
    return false
end
local function death_update(st)
    -- morte vista por gancho (Cap. 1/2: volume de morte): o renascer ja foi agendado
    if coop_life.hook_dead_until then
        if NOW >= coop_life.hook_dead_until then
            coop_life.dead, coop_life.hook_dead_until = false, nil
        end
    elseif heavy_due("death", 1) then
        local vis = death_screen_visible()
        if vis and not coop_life.dead then
            coop_life.dead = true
            coop_life.death_at = NOW
            coop_life.respawn_at = nil
            -- (monstro correu atras de voce ha pouco, ou o amigo esta sendo perseguido)
            coop_life.died_in_chase = coop_life.chase_any() or NOW - (coop_life.chase.t or -100) < 20
                or NOW - (coop_life.chase.kt or -100) < 20
            -- 4.2.10: todos morreram (o amigo ja estava morto/assistindo, ou "todos foram pegos"): ninguem assiste,
            -- os dois voltam ao checkpoint como no jogo (antes os dois ficavam assistindo um ao outro)
            coop_life.nospec_death = nil
            if (coop_life.died_in_chase or coop_life.chase_any()) and not coop_life.someone_playing(st) then
                coop_life.died_in_chase = false
                coop_life.nospec_death = NOW
                log("Voce morreu. (perseguicao: todos foram pegos - voltam juntos ao checkpoint)")
            end
            log("Voce morreu." .. (coop_life.died_in_chase and " (durante uma perseguicao)" or ""))
        elseif not vis and coop_life.dead then
            coop_life.dead = false
            if cfg.RespawnNearFriend or coop_life.died_in_chase then
                coop_life.respawn_at = NOW + 2.0         -- espera o jogo terminar de renascer
                coop_life.respawn_deadline = NOW + 30
            end
        end
    end
    if coop_life.respawn_at and NOW >= coop_life.respawn_at then
        if NOW > coop_life.respawn_deadline then
            coop_life.respawn_at = nil
            return
        end
        local p = friend_target(st)
        local ex = p and coop.remote_extra[p.id]
        local nospec = coop_life.nospec_death and NOW - coop_life.nospec_death < 90
        if p and not nospec and (coop_life.died_in_chase or coop_life.chase_any()) and coop_life.both_died(p, ex) then
            coop_life.died_in_chase = false
            coop_life.spec_hold = nil
            coop_life.spec_resume = nil
            coop_life.nospec_death = NOW
            nospec = true
            log("Perseguicao: " .. tostring(p.name) .. " tambem morreu - ninguem fica assistindo, os dois jogam do checkpoint.")
        end
        if nospec then
            coop_life.spec_hold = nil
            if p and NOW - (coop.level_at or -100) < 6 then
                coop_life.respawn_at = NOW + 0.5
            else
                coop_life.respawn_at = nil
            end
        elseif p and (coop_life.died_in_chase or coop_life.chase_any()) and NOW - (coop.level_at or -100) < 7 then
            -- renasceu recarregando o mapa: NAO deixa jogar (sem controle e escondido) mas so entra de
            -- vez no espectador (mexer o boneco) depois que o mapa terminar de carregar: mexer antes
            -- derrubava o jogo nos PCs mais lentos
            -- NAO mexe no boneco aqui (nem esconder nem tirar o controle): mexer nele logo depois do
            -- mapa recarregar fechava o jogo (Cap. 5, ~2 s depois de renascer). So avisa.
            if not coop_life.spec_hold and NOW - (coop.level_at or -100) > 1 then
                coop_life.spec_hold = true
                toast("Você morreu na perseguição: entrando no modo espectador...")
            end
            coop_life.respawn_at = NOW + 0.5
        elseif p and (coop_life.died_in_chase or coop_life.chase_any()) then
            coop_life.respawn_at = nil
            coop_life.died_in_chase = false
            coop_life.spec_hold = nil
            if cfg.Spectate and not (ex and ex.dead) and coop_life.spec_start(st, p) then
                -- assistindo o amigo ate a perseguicao acabar
            else
                toast("Perseguição em andamento: continue do checkpoint do jogo")
                log("Morreu durante uma perseguicao: continua do checkpoint do jogo.")
            end
        elseif p and NOW - (coop.level_at or -100) < 6 then
            coop_life.respawn_at = NOW + 0.5     -- mapa acabou de recarregar: espera assentar antes de mexer
        elseif p then
            coop_life.respawn_at = nil
            if teleport_to_player(st, p) then toast("Você voltou ao lado de " .. p.name) end
        else
            coop_life.respawn_at = NOW + 1       -- amigo ainda carregando: tenta de novo
        end
    end
end

-- ---------- puxar quem ficou para tras ----------
coop_on_friend_cp = function(from, cp, st)
    if not cfg.AutoPull or cp == "" or coop.reached[cp] then return false end
    local p = nil
    for _, q in ipairs(remote.players) do if q.id == from then p = q end end
    if not p or p.level ~= st.level then return false end
    if dist3(p.x, p.y, p.z, st.x, st.y, st.z) < cfg.PullDistance then return false end
    local ex = coop.remote_extra[from]
    if ex and ex.dead then return false end
    coop.pull = { id = from, at = NOW + cfg.PullDelay }
    toast(p.name .. " passou por um checkpoint: você será levado até ele em " .. tostring(cfg.PullDelay) .. " s")
    return true
end

coop_mark_reached = function(cp)
    if cp and cp ~= "" then coop.reached[cp] = true end
end

local function pull_update(st)
    local pl = coop.pull
    if not pl or NOW < pl.at then return end
    if coop_life.chase_any() then
        pl.at = NOW + 2                    -- espera a perseguicao acabar
        pl.held = true
        return
    end
    coop.pull = nil
    if coop_life.dead then return end
    local p = friend_target(st, pl.id)
    if not p or p.id ~= pl.id then return end
    if dist3(p.x, p.y, p.z, st.x, st.y, st.z) < cfg.PullDistance * 0.5 then return end  -- ja alcancou
    if teleport_to_player(st, p) then toast("Levado até " .. p.name) end
end


local function applied_note(what)
    -- 4.2.0: ate 30 por minuto (antes eram 30 por mapa: depois disso o log ficava mudo e nao dava para ver o resto)
    if NOW - (coop.applied_log_at or -100) > 60 then coop.applied_log, coop.applied_log_at = 0, NOW end
    coop.applied_log = coop.applied_log + 1
    if coop.applied_log <= 30 then log("Sincronizado do outro jogador: " .. what) end
end
coop.applied_note = applied_note

-- ---------- eventos sincronizados (capitulos 1 a 3) ----------
-- Quando o jogo chama uma dessas funcoes num objeto do mapa (ex.: ElectricalInterface
-- num portao), o mod repete a mesma chamada, no mesmo objeto, no PC do amigo.
-- Cada funcao e identificada pelo nome (igual nos dois PCs).
ev = { hooked = {}, checked = {}, actors = {}, mine = {}, applied = {}, applying = false, scans = 0, quiet = {},
       byfid = {}, auto_n = 0, burst = {}, burst_actor = {}, noisy_n = 0 }

local function ev_fid(entry)
    -- 4.5.0: "Key" separa entradas com o mesmo nome de funcao em classes diferentes (ex.: On Interact da porta
    -- comum, do botao da musica e da porta da Poppy) - antes a ultima da lista valia para todas
    if not entry.fid then entry.fid = crc32_hex(entry.Key or entry.Func or entry.FuncMatch or "?"):sub(1, 6) end
    return entry.fid
end
for _, e in ipairs(cfg.EventSync) do if not e.Local then ev.byfid[ev_fid(e)] = e end end

-- nunca repetidos no amigo (mesmo que o config.lua troque a lista): monstros e perseguicoes
-- (cada um ve a sua), e o carregamento de partes do mapa (descarregar a area onde o amigo
-- esta derrubava ele no vazio)
local EVENT_DENY_ALWAYS = { "huggy", "mommy", "kissy", "catnap", "doey", "monster", "creature", "enemy", "chase",
    -- 4.3.3: conteudo dos plugins do Cap. 5 que e de cada PC (personagens/IA, camera, audio, interface, testes)
    "_loco", "locomotion", "npc", "cheat", "pso_", "soundscape", "musicmanager", "musictrigger", "audionotify",
    "camerashake", "gameinstance", "gamemode", "playercontroller", "cameramanager", "interactionui",
    "poppyprojectile", "ldk_",
    "stream", "levelload", "loadlevel", "teleport",
    -- 3.8.7: Cap. 1 "UnloadEntranceFromPowerRoom" recebe DoorClose e DESCARREGA a entrada: repetido no amigo,
    -- descarregava a area onde ele estava (caia no vazio e o jogo fechava depois). Nada que carrega/descarrega.
    "unload", "load", "soundstaysahead", "jumpscare", "cutscene", "sequence",
    -- 3.8.9: o circuito da sala de energia (PowerConnector_Master) liga TODOS os alvos dele, inclusive o
    -- UnloadEntranceFromPowerRoom. Repetido no amigo, descarregava a area dele. Os alvos (Huggy do saguao,
    -- luzes, arco, leitor de mao) ja vao um por um, entao o circuito em si nao vai.
    "powerconnector_master",
    -- 3.9.0: o boneco da Make a Friend (DollSpline) nasce quando a maquina conta 3 pecas: cada PC faz o seu
    "dollspline",
    -- 3.9.1: tudo que a alavanca da Make a Friend liga (o amigo liga sozinho ao repetir a alavanca)
    "toymachinebp", "machineroomtoyconveyor", "part_tube", "toy_machine_a", "toy_machine_c", "dollpartstrack",
    "toypartsspline",
    -- 3.9.5: Whack-a-Wuggy: o resto do controlador e os Huggys (sorteados em cada PC) sao de cada PC
    "whack-a-mole", "wam_huggyspawn",
    -- 3.9.5: Estatuas (luz sincronizada por coop.tg; o resto e de cada PC)
    "togglegamecontroller", "statuescaterpillar", "statuesdoll", "lighttoggleinterface",
    "soundtrigger", "musictrigger", "ambientsound", "audiovolume", "reverb",
    -- checkpoint (salva o jogo), volumes de dano/morte e gatilhos genericos: nunca no outro PC
    "checkpoint", "damagevolume", "knockback", "killvolume", "deathvolume", "notifytrigger",
    -- 4.2.7: caixas do Bunzo que o emissor solta na esteira (cada PC tem as suas; o nome igual no amigo e outra
    -- caixa: DontSimulate/DestroyBoxIfTooLow do amigo parava/apagava uma caixa qualquer aqui)
    "bunzobox", "genericactoremitter" }
local EVENT_DENY_NOCUT = {}
for _, w in ipairs(EVENT_DENY_ALWAYS) do
    if w ~= "cutscene" and w ~= "sequence" then EVENT_DENY_NOCUT[#EVENT_DENY_NOCUT + 1] = w end
end
EVENT_DENY_NOCUT[#EVENT_DENY_NOCUT + 1] = "tutorial"
EVENT_DENY_NOCUT[#EVENT_DENY_NOCUT + 1] = "tooltip"
-- 3.8.6: objetos com nome de monstro que NAO sao o monstro (o Huggy de papelao do comeco do Cap. 2,
-- cartazes, estatuas, pelucias): os nomes dos monstros nao bloqueiam esses
-- 3.8.9: cenario com nome de monstro (Huggy de pose do saguao, mao do Huggy): ver npc.prop_like
coop.prop_like = npc.prop_like
local function ev_denied(name, prop)
    local low = name:lower()
    -- 3.9.4: Musical Memory tem sincronizacao propria (coop.gs): os botoes, o boneco e o controlador nao vao soltos
    if low:find("^simonbutton_c") or low:find("^simonbutton%d") or low:find("standupsimon", 1, true) or low:find("slideoutsimon", 1, true)
        or low:find("gameshowcontroller", 1, true) or low:find("simondoll", 1, true) then return true end
    if prop then
        -- "huggy_male_rig_Skeleton_Sequence_Blueprint": e o nome do ator de pose (animacao), nao uma cena
        low = low:gsub("skeleton_sequence_blueprint", ""):gsub("_sequence_blueprint", "")
        for _, w in ipairs({ "huggy", "mommy", "kissy", "catnap", "doey", "monster", "creature", "enemy" }) do low = low:gsub(w, "") end
    end
    low = coop.strip_monsters(low)
    return lower_has_any(low, cfg.EventDeny) or lower_has_any(low, cfg.SyncCutscenes and EVENT_DENY_NOCUT or EVENT_DENY_ALWAYS)
end

-- objetos do proprio jogador (maos e cabo da GrabPack, inventario...) nunca sao repetidos
-- melhorias da GrabPack (mao verde, roxa, sinalizador...): cada um precisa pegar a sua,
-- entao NAO somem para o amigo quando um pega
local UPGRADE_WORDS = { "hand", "upgrade", "grabpack", "flare", "omni", "gun", "launcher", "wire" }
local function is_upgrade(a)
    local okc, cls = pcall(function() return a:GetClass() end)
    local low = ((okc and obj_name(cls) or "") .. " " .. obj_name(a)):lower()
    if lower_has_any(low, coop.PROP_WORDS) then return false end      -- "Huggy_Grabpack_cutout": papelao, nao mao
    return lower_has_any(low, UPGRADE_WORDS)
end

local function ev_player_owned(a)
    local oko, own = pcall(function() return a:GetOwner() end)
    if oko and valid(own) then
        local on = obj_name(own):lower()
        if on:find("player", 1, true) or on:find("character", 1, true) or full_name(own) == coop.pawn_full then return true end
    end
    local low = obj_name(a):lower()
    if lower_has_any(low, coop.PROP_WORDS) then return false end
    -- 4.3.5: maquinas do cenario com "GrabPack" no nome (estacao da mao verde, vidro da GrabPack) nao sao do jogador
    if lower_has_any(low, { "station", "door" }) then return false end
    for _, w in ipairs({ "extendohand", "extendorope", "handrope", "grabpack", "wiredhand", "hand_c_" }) do
        if low:find(w, 1, true) then return true end
    end
    return low:sub(-6) == "hand_c"
end

local function ev_entry_ok(entry, cname)
    if not entry.Classes then return true end
    for _, c in ipairs(entry.Classes) do
        if c == cname then return true end
    end
    return false
end

-- chave do objeto: ator pelo nome; componente pelo "dono/componente"
-- atores-filho (ex.: as folhas da porta dentro do DoorBP) tem nome gerado na hora,
-- que pode mudar entre os PCs: usa o nome do ator-pai + o nome do componente
ev.skey = function(a)
    local n = obj_name(a)
    if n:find("ChildActor_GEN_VARIABLE", 1, true) then
        local okp, par = pcall(function() return a:GetParentActor() end)
        if okp and valid(par) then
            local okc, pc = pcall(function() return a:GetParentComponent() end)
            local cn = (okc and valid(pc)) and obj_name(pc) or n:gsub("_CAT_%d+$", "")
            return crc32_hex(sanitize(obj_name(par) .. "/" .. cn, 160))
        end
    end
    return actor_key(a)
end

-- caixas automaticas: classe com cara de objeto solto + corpo com fisica ligada
local CRATE_YES = { "crate", "box", "barrel", "chair", "pillow", "cube", "bb_", "moveable", "movable", "physics", "pull_",
    "cutout", "cardboard", "plush", "doll", "statue", "poster", "key",
    "grabbable", "cart", "bucket", "tank", "bottle", "computer", "toy", "prop", "debris", "block", "plank", "can_", "bin" }
local CRATE_NO = { "reflection", "trigger", "volume", "collision", "door", "gate", "lever", "pivot", "spline", "track",
    "conveyor", "spawner", "lightbox", "breakable", "character", "player", "hand", "camera", "sequence", "machine",
    "randomboxes", "vent", "piston", "receiver", "power", "scanner", "magnet", "brush", "decal", "light",
    -- 4.2.7 (Cap. 2): Barry e a garra tem sincronia propria (coop.cr, trilho); as caixas do Bunzo (bunzobox_conveyor)
    -- nascem sozinhas em cada PC (GenericActorEmitter): cada PC tem as suas, nao vao para o amigo
    "moveablecart", "moveablecrane", "bunzobox" }
-- classes que SAO caixas/objetos de empurrar com certeza (Cap. 4/5 usam fisica propria,
-- entao nem sempre respondem que "simulam fisica")
local CRATE_SURE = { "moveablecrate", "bp_moveable", "moveableball", "physicsobject", "pullable", "/physics/",
    "physicsmoveable", "pickupbattery", "crate", "barrel", "battery", "carriable", "liquidcannister",
    -- 4.2.3 (Cap. 2): o Bron (BP_Crane-ableDino) que a garra tira do mini elevador: vai para onde esta no PC de quem
    -- mexeu (antes era "peca movel" e ficava em cima do elevador no PC do amigo: o elevador dizia "pesado demais")
    "crane-abledino" }
ev.crate_cls = {}
ev.crate_neg = {}
ev.crate_check = function(a, cls, cname)
    local ok_c = ev.crate_cls[cname]
    if ok_c == nil then
        local low = (cname .. " " .. path_of(full_name(cls))):lower()
        if cname:lower():find("breakablebar", 1, true) then
            ok_c = "sure"           -- grade da ventilacao arrancada: vai para onde caiu no PC de quem puxou
        elseif lower_has_any(cname:lower(), CRATE_NO) then
            ok_c = false
        elseif lower_has_any(low, CRATE_SURE) then
            ok_c = "sure"
        elseif lower_has_any(low, CRATE_YES) or cname == "StaticMeshActor" then
            ok_c = "phys"           -- so se o corpo estiver com fisica ligada
        else
            ok_c = false
        end
        ev.crate_cls[cname] = ok_c
    end
    if not ok_c then return end
    local k = actor_key(a)
    coop.crate_auto = coop.crate_auto or {}
    if coop.crate_auto[k] then return end
    if ok_c == "phys" then
        if NOW - (ev.crate_neg[k] or -1000) < 60 then return end     -- ja olhado ha pouco
        local okr, root = pcall(function() return a:K2_GetRootComponent() end)
        local oks, sim = false, false
        if okr and valid(root) then oks, sim = pcall(function() return root:IsSimulatingPhysics(FName("None")) end) end
        if not (oks and sim == true) then
            ev.crate_neg[k] = NOW
            -- 3.9.3: parado agora (fisica dormindo): fica na lista de candidatos, olhada a cada 1 s perto de voce
            coop.crate_cand = coop.crate_cand or {}
            coop.crate_cand[k] = a
            return
        end
    end
    coop.crate_auto[k] = a
    coop.crate_auto_n = (coop.crate_auto_n or 0) + 1
    ev.crate_logged = ev.crate_logged or {}
    if not ev.crate_logged[cname] and (ev.crate_logged_n or 0) < 25 then
        ev.crate_logged[cname] = true
        ev.crate_logged_n = (ev.crate_logged_n or 0) + 1
        log("Caixa/objeto sincronizado: tipo " .. cname)
    end
    if coop.crate_auto_n == 1 or coop.crate_auto_n % 50 == 0 then
        log("Caixas/objetos soltos sincronizados neste mapa: " .. coop.crate_auto_n .. " (ex.: " .. obj_name(a) .. ")")
    end
end

local function ev_key(obj, entry)
    if entry.Outer then
        local oko, out = pcall(function() return obj:GetOuter() end)
        if oko and valid(out) then return ev.skey(out), out end
    end
    if entry.Comp or entry.Hide == "owner" then
        local oko, own = pcall(function() return obj:GetOwner() end)
        if oko and valid(own) then
            if entry.Hide == "owner" then return ev.skey(own), own end
            return crc32_hex(sanitize(obj_name(own) .. "/" .. obj_name(obj), 160)), obj
        end
    end
    return ev.skey(obj), obj
end

local function ev_local(entry, obj, args)
    -- so conta se quem encostou foi o SEU personagem
    if entry.PlayerParam then
        local okp, who = pcall(function() return args[entry.PlayerParam]:get() end)
        if not okp or not valid(who) or full_name(who) ~= coop.pawn_full then return end
    end
    if entry.Local == "checkpoint" then
        world.cp_override = "cp-" .. actor_key(obj)
    elseif entry.Local == "death" then
        coop_life.died_in_chase = coop_life.chase_any() or NOW - (coop_life.chase.t or -100) < 20
                or NOW - (coop_life.chase.kt or -100) < 20
        coop_life.nospec_death = nil
        if (coop_life.died_in_chase or coop_life.chase_any()) and not coop_life.someone_playing(st) then
            coop_life.died_in_chase = false
            coop_life.nospec_death = NOW
        end
        coop_life.death_at = NOW
        coop_life.dead, coop_life.hook_dead_until = true, NOW + 3
        coop_life.respawn_at, coop_life.respawn_deadline = NOW + 6, NOW + 45
        log("Voce morreu.")
    elseif entry.Local == "chase_end" then
        coop.chase_end_n = (coop.chase_end_n or 0) + 1
        log("Perseguicao vencida aqui (fim da perseguicao do jogo).")
    elseif entry.Local == "respawn" and cfg.RespawnNearFriend and coop_life.respawn_ok() then
        coop_life.respawn_at, coop_life.respawn_deadline = NOW + 1.5, NOW + 30
    end
end

-- o que o SEU jogo faz sozinho ao (re)carregar o mapa, ou enquanto voce esta morto/assistindo,
-- nao e acao de jogador: nao vai para o amigo (senao a fase dele "reiniciava" quando voce morria)
-- 3.9.5 (Cap. 5, "novo jogo"): logo depois de carregar o mapa o jogo troca/renasce o boneco da abertura - sem
-- ter morrido, isso nao e renascer: levar voce ate o amigo (ainda no lugar da cena de abertura) jogava no vazio
coop_life.respawn_ok = function()
    if NOW - (coop_life.death_at or -100) < 60 then return true end
    return NOW - (coop.level_at or -100) > 12 and not UI.barrier
end
coop.quiet_now = function()
    -- morto, assistindo, ou nos 25 s depois de morrer (o jogo recarrega o checkpoint nesse tempo)
    return coop_life.dead or coop_life.spec ~= nil or coop_life.spec_hold == true
        or (coop_life.death_at ~= nil and NOW - coop_life.death_at < 25)
end
world.quiet = coop.quiet_now
local function ev_record(entry, ctx, ...)
    if ev.applying then
        -- 4.2.7: o que o JOGO fez sozinho por causa da acao do amigo que acabou de ser repetida aqui (ex.: o
        -- ActivationHandler.RunAll do botao liga o StateFlipper e gira a ponte). O amigo manda essas mesmas
        -- chamadas tambem; repetir de novo fazia tudo DUAS vezes (StateFlipper troca de estado: voltava ao contrario)
        if ev.capture then pcall(coop.ev_capture, entry, ctx) end
        return
    end
    if not entry.Local and coop.quiet_now() then return end
    local okg, obj = pcall(function() return ctx:get() end)
    if not okg or not valid(obj) then return end
    if entry.Local then
        ev_local(entry, obj, { ... })
        return
    end
    local a1 = ...
    local key, target = ev_key(obj, entry)
    if not entry.Hide and ev_player_owned(target) then return end
    -- 4.2.0: gatilho que so vale para o SEU personagem (o jogo confere quem encostou)
    if entry.MineParam then
        local pr = select(entry.MineParam, ...)
        local okp, who = pcall(function() return pr:get() end)
        if not okp or not valid(who) or full_name(who) ~= coop.pawn_full then return end
    end
    if entry.NeedTrue then
        local okn, nv = OBJ.get(target, entry.NeedTrue)
        if not (okn and nv == true) then return end
    end
    if entry.Once and ev.mine[key .. "." .. ev_fid(entry)] then return end
    if entry.Custom == "huggy_vol" then coop.hv_mine = coop.hv_mine or {}; coop.hv_mine[key] = true end
    if not entry.Force then  -- funcao herdada pode ser chamada tambem por uma cena/video: ignora esses
        local okc, cls = pcall(function() return target:GetClass() end)
        local cnm = okc and obj_name(cls) or ""
        if ev_denied(cnm .. " " .. obj_name(target), coop.prop_like(target, cnm)) then return end
    end
    -- objeto que acabou de receber uma acao do amigo: o que ele faz logo depois
    -- (fim de animacao etc.) nao volta para o amigo (sem "pingue-pongue")
    -- (passos por peca, ex.: cada bateria: so a MESMA funcao fica quieta, as outras baterias ainda vao)
    if entry.Steps or entry.Count then
        if (ev.quiet[key .. "." .. ev_fid(entry)] or 0) > NOW then return end
    elseif (ev.quiet[key] or 0) > NOW then return end
    if entry.auto then
        if entry.noisy then return end
        local b = ev.burst[entry] or { t = NOW, n = 0 }
        if NOW - b.t > 3 then b.t, b.n = NOW, 0 end
        b.n = b.n + 1
        ev.burst[entry] = b
        local per = ev.burst_actor[key .. "." .. ev_fid(entry)] or { t = NOW, n = 0 }
        if NOW - per.t > 3 then per.t, per.n = NOW, 0 end
        per.n = per.n + 1
        ev.burst_actor[key .. "." .. ev_fid(entry)] = per
        if b.n > 30 or per.n > 6 then
            entry.noisy = true      -- chamada o tempo todo: e efeito/animacao, nao acao
            local fidn = ev_fid(entry)
            for id in pairs(ev.mine) do if id:sub(-#fidn - 1) == "." .. fidn then ev.mine[id] = nil end end
            if ev.noisy_n < 30 then log("Ignorando (chamada demais, nao e acao): " .. tostring(entry.Func)) end
            if type(UnregisterHook) == "function" and type(ExecuteWithDelay) == "function" then   -- solta o gancho: nao pesa no jogo
                ExecuteWithDelay(0, function()
                    for fp, h in pairs(ev.hooked) do
                        if type(h) == "table" and h.entry == entry and h.pre then
                            pcall(UnregisterHook, fp, h.pre, h.post)
                            h.pre = nil
                        end
                    end
                end)
            end
            ev.noisy_n = ev.noisy_n + 1
            return
        end
    end
    if entry.Hide == "owner" and entry.OwnerHas then
        local okc, cls = pcall(function() return target:GetClass() end)
        local low = ((okc and obj_name(cls) or "") .. " " .. obj_name(target)):lower()
        if not lower_has_any(low, entry.OwnerHas) then return end
    end
    -- valor do parametro: o que o UE4SS entrega no gancho nem sempre e confiavel
    -- (vinha sempre "desligado"); o valor certo e lido do objeto logo depois
    local arg = "-"
    if entry.Arg == "bool" then
        local okv, v = pcall(function() return a1:get() end)
        if okv and v == true then arg = "1" end
    elseif entry.Arg == "byte" or entry.Arg == "int" then
        local okv, v = pcall(function() return a1:get() end)
        if okv and tonumber(v) then arg = tostring(math.floor(tonumber(v) + 0.5)) end
    end
    local id = key .. "." .. ev_fid(entry)
    local e = ev.mine[id] or { n = 0 }
    e.n, e.a, e.t = e.n + 1, arg, NOW
    e.actor, e.entry = target, entry
    ev.mine[id] = e
    ev.actors[key] = target
end

-- le o estado atual do objeto (propriedade), para mandar o valor certo
local function ev_state(e)
    local entry = e.entry
    if not entry or not entry.StateProps then return nil end
    -- 3.9.0: so le o estado logo depois da acao (ate 20 s): objeto que se apagou (ex.: o Huggy do saguao)
    -- seria lido depois de a Unreal liberar a memoria dele, e isso derrubava o jogo
    if NOW - (e.t or -100) > 20 or not OBJ.live(e.actor) then return nil end
    for _, prop in ipairs(entry.StateProps) do
        local ok, v = OBJ.get(e.actor, prop)
        if ok and type(v) == "boolean" then return v and "1" or "0" end
        if ok and type(v) == "number" then return tostring(math.floor(v)) end
    end
    return nil
end

local function ev_hook(fpath, entry)
    if ev.hooked[fpath] then return 0 end
    local okh, pre, post = pcall(RegisterHook, fpath, function(ctx, ...) ev_record(entry, ctx, ...) end)
    if okh and pre then
        ev.hooked[fpath] = { pre = pre, post = post, entry = entry }
        return 1
    end
    return 0
end

-- acha a funcao (nome exato ou trecho do nome) na classe e nas classes-pai
local function ev_find(cls, entry)
    if entry.Seq then return nil end
    if entry.Func then return find_function_path(cls, entry.Func) end
    local sub = entry.FuncMatch
    local depth = 0
    while valid(cls) and depth < 8 do
        local found = nil
        pcall(function()
            cls:ForEachFunction(function(fn)
                if not found and obj_name(fn):find(sub, 1, true) then found = fn end
            end)
        end)
        if found then return path_of(full_name(found)) end
        local ok, sup = pcall(function() return cls:GetSuperStruct() end)
        cls = ok and sup or nil
        depth = depth + 1
    end
    return nil
end

-- ---- aprendizado automatico (Cap. 3) ----
local AUTO_YES = { "open", "unlock", "activate", "poweron", "power on", "turnon", "turn on", "complete", "solve",
    "collect", "pickup", "pick up", "insert", "place", "press", "release", "enable", "lower", "raise", "break" }
local AUTO_NO = { "sound", "fx", "sfx", "audio", "tick", "update", "overlap", "sequence", "cinematic", "widget",
    "hud", "anim", "timeline", "camera", "fade", "jumpscare", "debug", "print", "music", "light", "_ui", "ui_",
    "can", "check", "calculate", "find", "init", "setup", "construct", "close", "deactivate", "lock", "input",
    "checkpoint", "respawn", "save", "damage", "kill" }
local AUTO_SKIP_START = { "Get", "Is", "Can", "Has", "BndEvt", "InpAct", "ExecuteUbergraph", "Receive", "User", "OnRep", "K2_" }

-- modo "sincronizar tudo": o que nunca e acao de jogo (so visual, som, consulta, cena)
local ALL_NO = { "tick", "update", "sound", "audio", "sfx", "vfx", "fx_", "_fx", "particle", "niagara", "debug", "print",
    "widget", "hud", "_ui", "ui_", "tooltip", "subtitle", "anim", "camera", "fade", "music", "flicker", "hum", "footstep",
    "material", "decal", "emissive", "glow", "highlight", "outline", "calc", "check", "find", "trace", "distance", "spline",
    "construct", "init", "setup", "bind", "input", "sequence", "cinematic", "cutscene", "jumpscare", "video", "media",
    "movie", "credits", "save", "load", "stream", "player", "camera", "random", "timer", "delay", "loop", "pool", "spawn",
    "destroyactor", "rumble", "shake", "haptic", "voice", "dialog", "lore", "achievement", "stat", "telemetry", "log",
    "cheat", "test", "rotation", "location", "transform", "velocity", "physics", "ragdoll", "hover", "look", "aim", "gyro",
    "locomotion", "ai_", "_ai", "behavior", "blackboard", "perception", "patrol", "chase", "attack", "kill", "death",
    "time", "prereq", "needed", "rope", "extend", "retract", "render", "points", "charge", "discharge", "keyaction",
    -- 4.2.2: luz que pisca sozinha (RedGreen_IndicatorLight:ToggleLight a cada 1 s): repetir trocava a luz do amigo
    "togglelight", "blink",
    -- 4.2.7: o emissor de caixas do Bunzo (GenericActorEmitter:EmitOnce) solta uma caixa a cada 2 s em cada PC;
    -- repetir no amigo dobrava as caixas na esteira. "Puxando com as duas maos" e conta do jogo de cada PC
    "emitonce", "emitloop", "beingpulled" }
local ALL_SKIP_START = { "Get", "Is", "Can", "Has", "Should", "Was", "Did", "On Rep", "OnRep", "BndEvt", "InpAct", "InpAxis",
    "ExecuteUbergraph", "Receive", "User", "K2_", "BP_On", "Set" }

-- Cap. 5: as "reacoes" do jogo (Notify_Algo: acender luz, abrir, ativar objetivo...) sao o que
-- o proprio jogo chama para fazer a coisa acontecer: repetidas no amigo (sem gatilhos/dano/reset)
local NOTIFY_NO = { "trigger", "volume", "damage", "collision", "hand", "sound", "fx", "audio", "music", "jumpscare",
    "camera", "widget", "tutorial", "tooltip", "subtitle", "player", "character", "save", "load", "checkpoint", "kill",
    "death", "reset", "disable", "deactivate", "close", "perma", "detach", "breakable", "physics", "debug", "print",
    "hud", "_ui", "ui_", "tick", "update", "spawn", "destroy", "magnet", "push", "input", "teleport", "stream" }
local function auto_candidate(fn)
    local n = obj_name(fn)
    if n:find("__", 1, true) then return nil end
    local low = n:lower()
    if low:find("toymachine", 1, true) then return nil end      -- contagem da Make a Friend (ver acima)
    if lower_has_any(low, { "emitonce", "emitloop", "beingpulled" }) then return nil end   -- 4.2.7 (ver ALL_NO)
    if cfg.NotifyAuto and n:sub(1, 7) == "Notify_" then
        if lower_has_any(low, NOTIFY_NO) or (low:find("lock", 1, true) and not low:find("unlock", 1, true)) then return nil end
        local params, kind = 0, nil
        pcall(function()
            fn:ForEachProperty(function(pr)
                local pn = obj_name(pr)
                for _, pre in ipairs(LOCAL_PREFIXES) do if pn:sub(1, #pre) == pre then return end end
                params = params + 1
                local okt, tn = pcall(function() return pr:GetClass():GetFName():ToString() end)
                kind = okt and tn or "?"
            end)
        end)
        local near = lower_has_any(low, { "play", "sequence", "cinematic", "scare", "event" }) or nil
        if params == 0 then return { Func = n, NearOnly = near } end
        if params == 1 and kind == "BoolProperty" then return { Func = n, Arg = "bool", NearOnly = near } end
        return nil
    end
    if cfg.SyncAll then
        for _, p in ipairs(ALL_SKIP_START) do if n:sub(1, #p) == p then return nil end end
        if lower_has_any(low, ALL_NO) then return nil end
    else
        for _, p in ipairs(AUTO_SKIP_START) do if n:sub(1, #p) == p then return nil end end
        if lower_has_any(low, AUTO_NO) or not lower_has_any(low, AUTO_YES) then return nil end
    end
    -- so funcoes sem parametro ou com um valor simples (sim/nao, numero)
    local params, kind = 0, nil
    pcall(function()
        fn:ForEachProperty(function(pr)
            local pn = obj_name(pr)
            for _, pre in ipairs(LOCAL_PREFIXES) do if pn:sub(1, #pre) == pre then return end end
            params = params + 1
            local okt, tn = pcall(function() return pr:GetClass():GetFName():ToString() end)
            kind = okt and tn or "?"
        end)
    end)
    if params == 0 then return { Func = n } end
    if params == 1 and kind == "BoolProperty" then return { Func = n, Arg = "bool" } end
    if cfg.SyncAll and params == 1 then
        if kind == "ByteProperty" or kind == "EnumProperty" then return { Func = n, Arg = "byte" } end
        if kind == "IntProperty" or kind == "FloatProperty" or kind == "DoubleProperty" then return { Func = n, Arg = "int" } end
    end
    return nil
end

-- classes de C++ do proprio jogo (Cap. 3 a 5 tem muita logica nelas) entram; as da Unreal nao
local ENGINE_MODULES = { "/Script/Engine.", "/Script/CoreUObject.", "/Script/UMG.", "/Script/AIModule.", "/Script/Niagara",
    "/Script/MovieScene", "/Script/LevelSequence", "/Script/MediaAssets", "/Script/Chaos", "/Script/Physics",
    "/Script/Navigation", "/Script/GameplayTags", "/Script/GameplayAbilities", "/Script/EnhancedInput", "/Script/Landscape",
    "/Script/Foliage", "/Script/Paper2D", "/Script/CinematicCamera", "/Script/AudioMixer", "/Script/Synthesis",
    "/Script/MetasoundEngine", "/Script/Water", "/Script/ProceduralMeshComponent", "/Script/AnimGraphRuntime",
    "/Script/ControlRig", "/Script/GeometryCollectionEngine", "/Script/FieldSystemEngine", "/Script/Wwise", "/Script/Ak",
    "/Script/FMOD", "/Script/OnlineSubsystem", "/Script/Slate", "/Script/InputCore", "/Script/DeveloperSettings" }
local function game_class_path(cp)
    if cp:find("^/Game/") then return true end
    -- 4.3.3 (lido dos arquivos do Cap. 5): quase todas as maquinas do Cap. 5 (portas, botoes, alavancas, teclados,
    -- elevadores, paineis, baterias, valvulas, gerentes de puzzle) ficam no conteudo dos plugins do jogo
    -- (/LDToolkit/..., /PoppyCore/..., /PoppyInteraction/...), nao em /Game/: o aprendizado automatico pulava todas
    -- (no Cap. 5 so 3 a 12 funcoes eram observadas por mapa)
    if cp:sub(1, 1) == "/" and not cp:find("^/Script/") and not cp:find("^/Engine/") then return true end
    if not (cfg.SyncAll and cp:find("^/Script/")) then return false end
    for _, m in ipairs(ENGINE_MODULES) do if cp:sub(1, #m) == m then return false end end
    return true
end

local function auto_learn(cls, cname, prop)
    local limit = cfg.SyncAll and 900 or 150
    if ev.auto_n >= limit then return false end
    local low = cname:lower()
    if prop then
        for _, w in ipairs({ "huggy", "mommy", "kissy", "catnap", "doey", "monster", "creature", "enemy", "character" }) do low = low:gsub(w, "") end
    end
    if lower_has_any(low, { "player", "character", "controller", "gamemode", "gamestate", "hud", "widget", "camera",
        "manager", "subsystem", "loco", "_ai", "monster", "enemy", "sequence", "cinematic", "cutscene",
        "extendo", "rope", "grabpack", "cable", "hand_", "_hand", "handbase", "huggy", "stream", "inventory",
        "sound", "music", "audio", "ambient", "reverb", "subtitle",
        -- nunca repetir no outro PC: checkpoint (salva o jogo), volumes de dano/morte, gatilhos e
        -- teleportes da fase (repetidos depois de renascer travavam o jogo / matavam o amigo)
        "checkpoint", "damage", "knockback", "kill", "notifytrigger", "teleport", "volume", "respawn",
        "save" }) then return false end
    local any, okf = false, true
    -- a classe e as classes-pai do jogo (ex.: portas do Cap. 3 herdam de C++ do jogo)
    local depth = 0
    while valid(cls) and depth < (cfg.SyncAll and 5 or 1) do
        local cp = path_of(full_name(cls))
        local is_game = game_class_path(cp)
        local is_engine = cp:find("^/Script/") and not is_game
        if is_engine or cp:find("^/Engine/") then break end
        okf = (not is_game) or pcall(function()
            cls:ForEachFunction(function(fn)
                local e = auto_candidate(fn)
                if e then
                    e.auto = true
                    local fpath = path_of(full_name(fn))
                    if not ev.hooked[fpath] and ev.auto_n < limit then
                        local fid = ev_fid(e)
                        ev.byfid[fid] = ev.byfid[fid] or e
                        if ev_hook(fpath, ev.byfid[fid]) == 1 then
                            ev.auto_n = ev.auto_n + 1
                            if ev.auto_n <= 40 then log("Aprendizado automatico: vou repetir " .. cname .. ":" .. e.Func) end
                        end
                    end
                    if ev.hooked[fpath] then any = true end
                end
            end)
        end) and okf
        local oks, sup = pcall(function() return cls:GetSuperStruct() end)
        cls = oks and sup or nil
        depth = depth + 1
    end
    return okf and any
end

-- cenas (LevelSequenceActor): o jogo as toca por C++ (sem funcao de Blueprint para observar),
-- entao o mod olha 3x por segundo quais comecaram a tocar no SEU jogo e manda para o amigo
coop.seq_entry = nil
for _, e in ipairs(cfg.EventSync) do if e.Seq then coop.seq_entry = e end end
coop.seq_list, coop.seq_state = {}, {}
coop.seq_track = function(a)
    if not coop.seq_entry then return end
    -- 3.9.5: o mesmo mapa recarregado porque voce morreu: lembra as cenas que ja tocaram (nao tocam de novo)
    local pv = coop.seq_prev
    if pv and current_level then
        coop.seq_prev = nil
        if pv.level == current_level and NOW - (coop_life.death_at or -100) < 120 then
            for k in pairs(pv.played) do coop.seq_played[k] = true end
        end
    end
    coop.seq_level = current_level
    local k = ev.skey(a)
    ev.actors[k] = a
    if not coop.seq_list[k] then
        coop.seq_list[k] = a
        local okp, pl = pcall(function() return a.SequencePlayer:IsPlaying() end)
        coop.seq_state[k] = okp and pl == true      -- ja tocando ao carregar o mapa: nao conta
        if coop.seq_state[k] then coop.seq_played[k] = true end
    end
end
coop.seq_played = coop.seq_played or {}
coop.seq_poll = function(st)
    local entry = coop.seq_entry
    if not entry or NOW - (coop.seq_polled or -100) < 0.33 then return end
    coop.seq_polled = NOW
    for k, a in pairs(coop.seq_list) do
        if not valid(a) then
            coop.seq_list[k], coop.seq_state[k] = nil, nil
        else
            local okp, pl = pcall(function() return a.SequencePlayer:IsPlaying() end)
            local playing = okp and pl == true
            local was = coop.seq_state[k]
            coop.seq_state[k] = playing
            if playing then coop.seq_played[k] = true end
            local low = obj_name(a):lower()
            -- 4.3.9: o amigo passou por um lugar que tocou esta cena (voce viu junto ou estava longe) e depois o SEU
            -- jogo comecou a mesma cena quando voce passou pelo gatilho: ela "comecava de novo". Agora vai direto para o
            -- fim (o que a cena muda no mapa fica igual) - menos cena que o jogo repete sempre (o amigo tocou 3+ vezes)
            local sf = coop.seq_friend and coop.seq_friend[k]
            if playing and not was and sf and sf.n <= 2 and not coop_life.spec
                and not lower_has_any(low, { "jumpscare", "death", "dead", "kill", "gameover" }) then
                if not pcall(function() a.SequencePlayer:GoToEndAndStop() end) then pcall(function() a.SequencePlayer:Stop() end) end
                log("Cena que o amigo ja tinha visto comecou de novo aqui: pulada para o fim (" .. obj_name(a) .. ").")
                playing = false
                coop.seq_state[k] = false
            end
            if playing and not was and coop.seq_skip_later and coop.seq_skip_later[k] and not coop_life.spec then
                coop.seq_skip_later[k] = nil
                if not pcall(function() a.SequencePlayer:GoToEndAndStop() end) then pcall(function() a.SequencePlayer:Stop() end) end
                log("Cena que o amigo ja passou (enquanto voce assistia) foi pulada aqui: " .. obj_name(a))
                playing = false
                coop.seq_state[k] = false
            end
            -- 3.9.7: voce morreu na perseguicao e o jogo recarregou o checkpoint: a cena do checkpoint (o comeco da
            -- perseguicao de novo) nao toca - voce vai assistir o amigo
            if playing and not was and coop_life.death_at and NOW - (coop.level_at or -100) < 60 and (coop.level_at or -100) > coop_life.death_at
                and (coop_life.spec ~= nil or coop_life.spec_hold == true or (coop_life.died_in_chase and NOW - (coop_life.death_at or -100) < 90)) then
                local okx = pcall(function() a.SequencePlayer:GoToEndAndStop() end)
                if not okx then pcall(function() a.SequencePlayer:Stop() end) end
                coop_log("cena_pula", "Voce morreu na perseguicao: a cena do checkpoint foi pulada (voce vai assistir o amigo).")
                playing = false
                coop.seq_state[k] = false
            end
            if playing and not was and not coop.quiet_now()
                and not lower_has_any(low, { "jumpscare", "death", "dead", "kill", "gameover" }) then
                local id = k .. "." .. ev_fid(entry)
                local e = ev.mine[id] or { n = 0 }
                e.n, e.a, e.t, e.actor, e.entry = e.n + 1, "-", NOW, a, entry
                ev.mine[id] = e
                ev.actors[k] = a
                coop_log("cena_envia", "Cenas: a cena que tocou aqui vai tocar no amigo tambem (se ele estiver perto).")
            end
        end
    end
end

local function ev_scan()
    if (#cfg.EventSync == 0 and not cfg.EventAuto) or type(RegisterHook) ~= "function" then return end
    local early = coop.want_rescan and NOW - (heavy_last["events"] or -100) > 8
    if early then coop.want_rescan = nil; heavy_last["events"] = -100 end
    if not heavy_due("events", ev.scans < 3 and 15 or 45) then return end
    ev.scans = ev.scans + 1
    local new_hooks = 0
    -- atores do mapa
    for _, a in pairs(find_all("Actor")) do
        if valid(a) then
            local okc, cls = pcall(function() return a:GetClass() end)
            if okc and valid(cls) then
                local cname = obj_name(cls)
                local info = ev.checked[cname]
                if info == nil then
                    info = false
                    -- entradas "Force" (ex.: eventos do mapa do Cap. 5, cujo nome tem "Chase") valem mesmo
                    -- em classes que a lista de bloqueio pegaria
                    for _, entry in ipairs(cfg.EventSync) do
                        if (entry.Force or entry.Local) and not entry.Comp and entry.Hide ~= "owner" and ev_entry_ok(entry, cname) then
                            local fpath = ev_find(cls, entry)
                            if fpath then
                                info = "force"
                                new_hooks = new_hooks + ev_hook(fpath, entry)
                            end
                        end
                    end
                    local prop = coop.prop_like(a, cname)
                    if not ev_denied(cname, prop) then
                        if info == "force" then info = true end
                        for _, entry in ipairs(cfg.EventSync) do
                            if not entry.Comp and entry.Hide ~= "owner" and ev_entry_ok(entry, cname) then
                                local fpath = ev_find(cls, entry)
                                if fpath then
                                    info = true
                                    new_hooks = new_hooks + ev_hook(fpath, entry)
                                end
                            end
                        end
                        if cfg.EventAuto and auto_learn(cls, cname, prop) then info = true end
                    end
                    ev.checked[cname] = info
                end
                if info == "force" or (info and not ev_denied(obj_name(a), coop.prop_like(a, cname))) then ev.actors[ev.skey(a)] = a end
                if cname == "LevelSequenceActor" then coop.seq_track(a) end
                if cfg.CrateSync then ev.crate_check(a, cls, cname) end
                if cfg.MoverSync then coop.mover_check(a, cname) end
                if cfg.StateSync then coop.state_check(a, cname) end
                if cfg.VisSync then coop.vis_check(a, cls, cname) end
            end
        end
    end
    -- componentes (PickUp_Component, ActivationHandler...)
    for _, entry in ipairs(cfg.EventSync) do
        if (entry.Comp or entry.Hide == "owner") and entry.Classes then
            for _, cname in ipairs(entry.Classes) do
                for _, comp in pairs(find_all(cname)) do
                    if valid(comp) then
                        local okc, cls = pcall(function() return comp:GetClass() end)
                        local fpath = okc and ev_find(cls, entry) or nil
                        if fpath then new_hooks = new_hooks + ev_hook(fpath, entry) end
                        local key, target = ev_key(comp, entry)
                        local oko, own = pcall(function() return comp:GetOwner() end)
                        if not (oko and valid(own) and ev_denied(obj_name(own))) then ev.actors[key] = target end
                    end
                end
            end
        end
    end
    if new_hooks > 0 then log("Eventos sincronizados: " .. new_hooks .. " funcoes do jogo observadas neste mapa.") end
end

-- fim da perseguicao do jogo AQUI (ex.: "End Huggy Chase" do mapa do Cap. 5), chamado pelo mod quando
-- quem estava assistindo volta ao lado do amigo que ja venceu a perseguicao
coop_life.end_local_chase = function()
    local n = 0
    for _, entry in ipairs(cfg.EventSync) do
        if entry.Local == "chase_end" and entry.Func then
            for _, a in pairs(ev.actors) do
                if valid(a) then
                    local okc, cls = pcall(function() return a:GetClass() end)
                    if okc and valid(cls) and ev_find(cls, entry) then
                        ev.applying = true
                        local ok = call_default(a, entry.Func)
                        ev.applying = false
                        if ok then n = n + 1 end
                    end
                end
            end
        end
    end
    if n > 0 then log("Perseguicao encerrada aqui tambem (o amigo ja tinha vencido).") end
    return n
end

local function ev_payload(budget)
    local list = {}
    for id, e in pairs(ev.mine) do
        -- objeto cujo estado muda no fim da animacao: espera assentar antes de mandar
        if not (e.entry and e.entry.StateDelay and NOW - e.t < e.entry.StateDelay) then
            list[#list + 1] = { id = id, e = e }
        end
    end
    -- primeiro o que o amigo ainda nao recebeu (rajadas de energia nao se perdem), depois os mais novos
    table.sort(list, function(a, b)
        local na, nb = a.e.n > (a.e.sent or 0), b.e.n > (b.e.sent or 0)
        if na ~= nb then return na end
        return a.e.t > b.e.t
    end)
    local parts, used = {}, 0
    ev.pending_sent = {}
    for _, it in ipairs(list) do
        local st_val = ev_state(it.e)
        if st_val then it.e.a = st_val end
        local s = it.id .. "=" .. it.e.n .. "." .. it.e.a
        if used + #s + 1 <= budget then
            parts[#parts + 1] = s
            used = used + #s + 1
            ev.pending_sent[#ev.pending_sent + 1] = { it.e, it.e.n }
        end
    end
    return table.concat(parts, ",")
end

local DOOR_WORDS = { "door", "gate", "shutter", "barrier", "blocker" }
coop.open_queue = {}
coop.open_near = function(src, radius)
    local sx, sy, sz = actor_pos(src)
    if not sx then return end
    local n = 0
    for _, a in pairs(find_all("Actor")) do
        if valid(a) and a ~= src then
            local okc, cls = pcall(function() return a:GetClass() end)
            local cname = (okc and obj_name(cls) or obj_name(a)):lower()
            if lower_has_any(cname, DOOR_WORDS) and not lower_has_any(cname, { "trigger", "volume", "sound" }) then
                local x, y, z = actor_pos(a)
                if x and dist3(x, y, z, sx, sy, sz) < radius then
                    for _, fn in ipairs({ "Notify_ForceOpen", "OpenGate", "Notify_ForceUnlockandOpenBackwards",
                        "Notify_UnlockDoor", "Notify_OpenDoorForward" }) do
                        pcall(function() a[fn](a) end)
                    end
                    coop.open_queue[#coop.open_queue + 1] = { a = a, at = NOW + 1.5 }
                    n = n + 1
                end
            end
        end
    end
    if n > 0 then log("Leitor de mao do amigo: " .. n .. " porta(s) perto dele abertas aqui (somem se nao abrirem).") end
end
coop.open_queue_update = function()
    if #coop.open_queue == 0 then return end
    local keep = {}
    for _, q in ipairs(coop.open_queue) do
        if NOW >= q.at then
            if valid(q.a) then
                set_hidden(q.a, true)
                pcall(function() q.a:SetActorEnableCollision(false) end)
            end
        else
            keep[#keep + 1] = q
        end
    end
    coop.open_queue = keep
end

local function ev_call(actor, entry, a, st)
    if entry.Seq then
        -- cena (LevelSequence) que comecou no PC do amigo: toca a mesma aqui
        coop.seq_state = coop.seq_state or {}
        local sk = ev.skey(actor)
        -- 3.9.0: cena que JA tocou aqui (ou voce esta no meio de outra cena): nao toca de novo.
        -- "Play" numa cena que ja terminou recomeca do inicio: o amigo chegava e a sua cena reiniciava.
        if coop.seq_played[sk] then return "ja tocou aqui (nao repete)" end
        for k2, a2 in pairs(coop.seq_list or {}) do
            if k2 ~= sk and coop.seq_state[k2] and valid(a2) then return "voce esta numa cena agora (nao interrompe)" end
        end
        coop.seq_state[sk] = true          -- nao devolve para o amigo
        coop.seq_played[sk] = true
        local ok = pcall(function() actor.SequencePlayer:Play() end)
        return ok and "Play" or nil
    end
    local args = {}
    if entry.Arg == "bool" then args[1] = (a ~= "0") end     -- "-" (desconhecido) = ligar
    if entry.Arg == "byte" or entry.Arg == "int" then
        if not tonumber(a) then return nil end                -- estado desconhecido: nao mexe
        args[1] = tonumber(a)
    end
    if entry.ApplyArgs then for i, v in ipairs(entry.ApplyArgs) do args[i] = v end end
    if entry.PawnArg then args[entry.PawnArg] = st.pawn end
    local names = entry.Apply or { entry.Func }
    if entry.ApplyBy then
        names = entry.ApplyBy[a]
        if not names then return "ja estava assim" end      -- estado desconhecido: nao mexe
    end
    if entry.SkipIf then
        for k, v in pairs(entry.SkipIf) do
            local okv, cur = OBJ.get(actor, k)
            if okv and cur == v then return "ja estava assim" end
        end
    end
    if entry.PreSet then for k, v in pairs(entry.PreSet) do OBJ.set(actor, k, v) end end
    if entry.Custom == "huggy_vol" then
        -- 4.2.0: o amigo passou pelo gatilho do Huggy (Cap. 1): faz aqui o que o gatilho do jogo faz
        local k = ev.skey(actor)
        coop.hv_mine = coop.hv_mine or {}
        if coop.hv_mine[k] then return "ja estava assim (voce ja passou por ele)" end
        OBJ.set(actor, "dollScanned?", true)
        if coop_life.spec or coop_life.dead or coop_life.caught or not (st and st.x) then
            return "gatilho pronto (voce esta assistindo: o Huggy nao vem agora)"
        end
        local ax, ay, az = actor_pos(actor)
        local near = ax and dist3(ax, ay, az, st.x, st.y, st.z) <= (cfg.HuggyChaseRange or 3000)
        if not near then return "gatilho pronto: o seu Huggy aparece quando voce passar por ali" end
        coop.hv_mine[k] = true
        ev.applying = true
        local n = 0
        local okd, dirs = pcall(find_all, "LevelStreamDirector_C")
        if okd and dirs then
            for _, d in pairs(dirs) do
                if valid(d) then call_default(d, "LoadHuggyVentArea") break end
            end
        end
        for _, pn in ipairs({ "ActortoActivate", "ActorToActivate" }) do
            local oka, arr = OBJ.get(actor, pn)
            if oka and arr then
                local list = {}
                pcall(function() arr:ForEach(function(_, e) list[#list + 1] = e:get() end) end)
                for _, t in ipairs(list) do
                    if t and valid(t) and call_default(t, "ElectricalInterface", false) then n = n + 1 end
                end
            end
        end
        local oks, snd = OBJ.get(actor, "SoundToActivate")
        if oks and snd and OBJ.live(snd) then pcall(function() snd:SetActive(true, false) end) end
        -- o SEU gatilho nao dispara de novo quando voce passar (ligaria o Huggy duas vezes)
        local okb, box = OBJ.get(actor, "Box")
        if okb and box and OBJ.live(box) then pcall(function() box:SetCollisionEnabled(0) end) end
        ev.applying = false
        log("Perseguicao do Huggy: o amigo passou pelo gatilho perto de voce -> o SEU Huggy corre atras de voce tambem.")
        toast("O Huggy apareceu: corre!")
        return "o seu Huggy apareceu (" .. n .. ")"
    end
    if entry.Custom == "cartridge" then
        local okf, full = OBJ.get(actor, "Slot is Full")
        if okf and full == true then return "encaixe ja cheio aqui" end
        local ax, ay, az = actor_pos(actor)
        local best, bd = nil, 2500
        for _, c in pairs(find_all("PaintCartridge_C")) do
            if valid(c) and ax then
                local cx, cy, cz = actor_pos(c)
                local okb, broken = OBJ.get(c, "Broken")
                if cx and not (okb and broken == true) then
                    local d = dist3(ax, ay, az, cx, cy, cz)
                    if d < bd then best, bd = c, d end
                end
            end
        end
        ev.applying = true
        local done = nil
        if best then
            OBJ.set(best, "Force Insert No Matter What", true)
            local okm, comp = OBJ.get(best, "Cylinder")
            if not (okm and comp) then
                local smc = find_object("/Script/Engine.StaticMeshComponent")
                if smc then okm, comp = pcall(function() return best:GetComponentByClass(smc) end) end
            end
            if okm and comp and call_default(actor, "Force Insert Cartridge", comp) then done = "Force Insert Cartridge (o seu cartucho)" end
        end
        if not done then
            OBJ.set(actor, "Can Send Catridge", true)
            if call_default(actor, "Send Cartridge") then done = "Send Cartridge" end
        end
        ev.applying = false
        return done
    end
    if entry.Custom == "dome_state" then
        local v = tonumber(a)
        if not v then return nil end
        local okg, cur = pcall(function() return actor:GetDomeState() end)
        cur = okg and tonumber(cur) or nil
        if cur and cur >= v then return "ja estava assim" end
        ev.applying = true
        local ok = pcall(function() actor:SetDomeState(v) end)
        ev.applying = false
        return ok and ("SetDomeState " .. v) or nil
    end
    if entry.Custom == "catwalk" then
        local left = entry.Func == "Left"
        OBJ.set(actor, "isLeft?", left)
        local okm, m = OBJ.get(actor, "SkeletalMesh_Bridge")
        if not (okm and m and OBJ.live(m)) then return nil end
        local key = left and "Temp_bool_IsClosed_Variable" or "Temp_bool_IsClosed_Variable_1"
        local okc, closed = OBJ.get(actor, key)
        local okh, initd = OBJ.get(actor, left and "Temp_bool_Has_Been_Initd_Variable_1" or "Temp_bool_Has_Been_Initd_Variable")
        if okc and closed == true and okh and initd == true then return "ja estava assim" end
        local base = "/Game/Assets/Blueprints/QuestSystem/FactoryRoom/Animations/DoublePullBridge/"
        local an = left and "PuzzleBridge_Backward_anim_Anim" or "PuzzleBridge_Foward_anim_Anim"
        local anim = find_object(base .. an .. "." .. an)
        if not anim then pcall(function() anim = LoadAsset(base .. an .. "." .. an) end) end
        if not (anim and valid(anim)) then return nil end
        ev.applying = true
        local ok = pcall(function() m:SetAnimation(anim) end) and pcall(function() m:Play(false) end)
        ev.applying = false
        if not ok then return nil end
        -- as mesmas travas do jogo (so mexe de novo quando o lado muda)
        OBJ.set(actor, left and "Temp_bool_IsClosed_Variable" or "Temp_bool_IsClosed_Variable_1", true)
        OBJ.set(actor, left and "Temp_bool_IsClosed_Variable_1" or "Temp_bool_IsClosed_Variable", false)
        OBJ.set(actor, left and "Temp_bool_Has_Been_Initd_Variable_1" or "Temp_bool_Has_Been_Initd_Variable", true)
        return left and "passarela puxada (para tras)" or "passarela puxada (para frente)"
    end
    if entry.Custom == "poppy_door" then
        local want = (a == "1") and true or ((a == "0") and false or nil)
        if want == nil then return nil end
        local okv, cur = OBJ.get(actor, "Door Open?")
        if okv and cur == want then return "ja estava assim" end
        OBJ.set(actor, "Cant Interact", false)
        ev.applying = true
        local okc, comp = OBJ.get(actor, "StaticMesh")
        local ok = pcall(function() actor["On Interact"](actor, okc and comp or nil, st and st.pawn or nil, nil) end)
        ev.applying = false
        return ok and (want and "porta aberta" or "porta fechada") or nil
    end
    if entry.Custom == "repair_lever" then
        ev.applying = true
        local ok = pcall(function() actor:HasRepairLever() end)
        ev.applying = false
        if not ok then return nil end
        for _, b in pairs(find_all("HandleBox_C")) do
            if valid(b) then pcall(function() b:K2_DestroyActor() end) end
        end
        return "HasRepairLever + caixa da manivela"
    end
    if entry.Custom == "self_arg" then
        ev.applying = true
        local ok = pcall(function() actor[entry.Func](actor, actor) end)
        ev.applying = false
        return ok and entry.Func or nil
    end
    if entry.Custom == "gear_door" then
        -- encaixa a engrenagem pelo proprio jogo SEM rodar de novo o ActivationHandler (o amigo ja mandou o
        -- RunAll dele): On Interact com DebugInsertGear -> HasGear, engrenagem visivel, GearInsert -> porta abre
        ev.applying = true
        local done = nil
        OBJ.set(actor, "DebugInsertGear", true)
        pcall(function() actor["On Interact"](actor, nil, nil, nil) end)
        OBJ.set(actor, "DebugInsertGear", false)
        local okh, hg = OBJ.get(actor, "HasGear")
        if okh and hg == true then
            done = "engrenagem encaixada (a porta abre)"
        elseif call_default(actor, "ForcePlace") then
            done = "ForcePlace (engrenagem encaixada)"
        end
        ev.applying = false
        return done
    end
    if entry.Steps then
        -- passos do proprio jogo: { componente ("" = o ator), funcao, argumentos... }
        ev.applying = true
        local n_ok = 0
        for _, stp in ipairs(entry.Steps) do
            local target = actor
            if stp[1] ~= "" then
                local okc, comp = OBJ.get(actor, stp[1])
                target = okc and comp or nil
            end
            if target and OBJ.live(target) then
                -- argumentos: "@comp:Nome" = componente do ator, "@pawn" = o seu personagem
                local sargs, sn = {}, 0
                for i = 3, #stp do
                    local v = stp[i]
                    sn = i - 2
                    if type(v) == "string" and v:sub(1, 6) == "@comp:" then
                        local okc, cv = OBJ.get(actor, v:sub(7))
                        v = okc and cv or nil
                    elseif v == "@pawn" then
                        v = st and st.pawn or nil
                    end
                    sargs[sn] = v
                end
                local ok = pcall(function()
                    local f = target[stp[2]]
                    f(target, table.unpack(sargs, 1, sn))
                end)
                if not ok and stp[1] == "" then ok = call_default(actor, stp[2], table.unpack(sargs, 1, sn)) end
                if ok then n_ok = n_ok + 1 end
            end
        end
        ev.applying = false
        return n_ok > 0 and ("passos do jogo (" .. n_ok .. "/" .. #entry.Steps .. ")") or nil
    end
    ev.applying = true
    local done = nil
    for _, fname in ipairs(names) do
        if call_default(actor, fname, table.unpack(args, 1, math.max(#args, entry.PawnArg or 0))) then
            done = fname
            break
        end
    end
    -- leitor de mao lido pelo amigo: as portas/portoes perto dele abrem aqui tambem; se o jogo
    -- nao abrir (a porta e ligada por dentro, sem funcao para chamar), elas somem para voce passar
    if entry.OpenNear then pcall(coop.open_near, actor, entry.OpenNear) end
    if entry.PostSet then for k, v in pairs(entry.PostSet) do OBJ.set(actor, k, v) end end
    ev.applying = false
    return done
end

coop.ev_capture = function(entry, ctx)
    local okg, obj = pcall(function() return ctx:get() end)
    if not okg or not valid(obj) then return end
    local key = ev_key(obj, entry)
    local id = key .. "." .. ev_fid(entry)
    -- 4.3.0: o sincronizador universal sabe que essa mudanca veio da acao do amigo
    ev.touched = ev.touched or {}
    pcall(function() ev.touched[actor_key(obj)] = NOW end)
    if id == ev.capture then return end
    ev.cascade = ev.cascade or {}
    local c = ev.cascade[id]
    if not c or NOW - c.at > 2.5 then c = { n = 0 } end
    c.n, c.at = c.n + 1, NOW
    ev.cascade[id] = c
end
-- a chamada que o amigo mandou ja aconteceu aqui (o jogo fez sozinho, ver acima): conta como feita
coop.ev_cascaded = function(id, entry)
    if entry.Count or entry.Hide then return false end
    local c = (ev.cascade or {})[id]
    if c and c.n > 0 and NOW - c.at < 2.5 then
        c.n = c.n - 1
        return true
    end
    return false
end
local function ev_apply(st, from, list)
    -- mapa acabou de (re)carregar (ex.: renasceu no checkpoint): espera o jogo assentar antes de
    -- repetir qualquer coisa do amigo (repetir logo no carregamento travava o Cap. 5)
    if NOW - (coop.level_at or -100) < 8 then return end
    -- perseguicao em andamento: segura as acoes de um amigo LONGE de voce ate acabar.
    -- Amigo perto (na mesma perseguicao): aplica na hora (leitor de mao, portoes...).
    local sender_near = false
    for _, p in ipairs(remote.players) do
        if p.id == from and p.x and p.level == st.level
            and dist3(p.x, p.y, p.z, st.x, st.y, st.z) < (cfg.CutsceneRange or 3500) then sender_near = true end
    end
    if coop_life.chase_any() and not sender_near then
        if not coop_life.ev_held then
            coop_life.ev_held = true
            log("Acoes do outro PC seguradas durante a perseguicao.")
        end
        return
    end
    if coop_life.ev_held then
        coop_life.ev_held = false
        log("Perseguicao acabou: aplicando as acoes seguradas do outro PC.")
    end
    if not list or list == "" then return end
    local budget = 4
    -- 4.2.7: primeiro os RunAll (o que liga/desliga um grupo de coisas): o que eles fazem aqui sozinhos nao e
    -- repetido de novo quando chega a chamada do amigo para cada coisa (ver coop.ev_capture)
    local items, later = {}, {}
    for key, fid, n, a in list:gmatch("([0-9a-f]+)%.([0-9a-f]+)=(%d+)%.([%d%-]+)") do
        local en = ev.byfid[fid]
        local it = { key, fid, n, a }
        if en and en.Func == "RunAll" then items[#items + 1] = it else later[#later + 1] = it end
    end
    for _, it in ipairs(later) do items[#items + 1] = it end
    for _, it in ipairs(items) do
        local key, fid, n, a = it[1], it[2], it[3], it[4]
        if budget <= 0 then return end
        n = tonumber(n)
        local entry = ev.byfid[fid]
        local akey = from .. ":" .. key .. "." .. fid
        -- leitor de mao: o jogo chama Track Time a cada segundo com a mao no leitor; so a MUDANCA vale
        if entry and entry.OnceState and (ev.applied[akey] or 0) < n then
            ev.applied_st = ev.applied_st or {}
            if ev.applied_st[akey] == a then ev.applied[akey] = n end
        end
        if entry and not entry.noisy and (ev.applied[akey] or 0) < n then
            local actor = ev.actors[key]
            -- 4.3.9: o amigo ja tocou esta cena (passou pelo gatilho dela): guardado para o SEU jogo nao comecar
            -- ela de novo quando voce passar pelo mesmo lugar
            if entry.Seq then
                coop.seq_friend = coop.seq_friend or {}
                local sf = coop.seq_friend[key] or { n = 0 }
                sf.n, sf.t = sf.n + 1, NOW
                coop.seq_friend[key] = sf
            end
            -- cena (cutscene) do amigo: so roda aqui se voce estiver perto dele
            local far_cut = false
            if valid(actor) and (cfg.SyncCutscenes or entry.NearOnly) then
                local an = (obj_name(actor) .. " " .. (entry.Func or "")):lower():gsub("_sequence_blueprint", "")
                if entry.NearOnly or an:find("cutscene", 1, true) or an:find("sequence", 1, true) or an:find("cinematic", 1, true) then
                    local near_ok = false
                    for _, p in ipairs(remote.players) do
                        if p.id == from and p.x and (p.level == nil or p.level == st.level)
                            and dist3(p.x, p.y, p.z, st.x, st.y, st.z) <= (cfg.CutsceneRange or 3500) then near_ok = true end
                    end
                    if not near_ok then far_cut = true end
                    -- cena de quem acabou de morrer (susto/morte) nunca toca aqui
                    local exf = coop.remote_extra[from]
                    if entry.Seq and exf and (exf.dead or exf.spec or (exf.died_at and NOW - exf.died_at < 30)) then far_cut = true end
                end
            end
            -- 3.9.5: voce morreu/esta assistindo (o seu jogo recarregou o checkpoint): a cena do amigo nao toca
            -- aqui - tocava de novo a cena que voce ja tinha visto
            if entry.Seq and coop.quiet_now() then far_cut = true end
            if entry.Seq and far_cut and (coop_life.spec or coop_life.spec_hold or coop_life.caught) then
                -- 4.0.0: o amigo ja passou por essa cena enquanto voce assistia: se o SEU jogo tocar ela depois
                -- (voce passando pelo gatilho dela), ela e pulada - nao "recomeca" a perseguicao
                coop.seq_skip_later = coop.seq_skip_later or {}
                coop.seq_skip_later[key] = true
                -- 4.3.2: e quando voce voltar ao jogo, o fim dessa cena e aplicado aqui (o que ela mudou no mapa:
                -- parede quebrada, porta, Huggy em outro lugar...) sem tocar a cena
                coop.seq_catchup = coop.seq_catchup or {}
                coop.seq_catchup[key] = actor
            end
            if far_cut then
                ev.applied[akey] = n
                applied_note("cena do amigo longe de voce (nao roda aqui): " .. obj_name(actor))
            elseif valid(actor) and n - (ev.applied[akey] or 0) == 1 and coop.ev_cascaded(key .. "." .. fid, entry) then
                ev.applied[akey] = n
                applied_note((entry.Func or "?") .. " em " .. obj_name(actor) .. " -> ja feito aqui pelo jogo (nao repete 2 vezes)")
            elseif valid(actor) and not (not entry.Hide and ev_player_owned(actor)) then
                budget = budget - 1
                -- 3.9.5: contador (ex.: pontos do Whack-a-Wuggy): cada batida conta, mesmo varias no mesmo pacote
                local reps = 1
                if entry.Count then reps = math.max(1, math.min(15, n - (ev.applied[akey] or 0))) end
                ev.applied[akey] = n
                if entry.OnceState then ev.applied_st = ev.applied_st or {}; ev.applied_st[akey] = a end
                -- 3.9.5: contador (botoes, batidas): os dois apertam juntos; o aperto do amigo nao trava os seus
                if entry.Count then
                    ev.quiet[key .. "." .. fid] = NOW + 0.05
                elseif entry.Steps then ev.quiet[key .. "." .. fid] = NOW + 8 else ev.quiet[key] = NOW + 8 end
                ev.last_applied_at = NOW
                local done = nil
                if entry.Hide and is_upgrade(actor) then
                    done = "melhoria da GrabPack: fica para voce pegar tambem"
                elseif entry.Hide then
                    local given = coop.give_item and coop.give_item(actor)
                    set_hidden(actor, true)
                    pcall(function() actor:SetActorEnableCollision(false) end)
                    done = given or "sumiu"
                else
                    ev.capture = key .. "." .. fid
                    ev.touched = ev.touched or {}
                    pcall(function() ev.touched[actor_key(actor)] = NOW end)
                    pcall(function() local ow = actor:GetOwner(); if ow and valid(ow) then ev.touched[actor_key(ow)] = NOW end end)
                    local okc, dc = pcall(ev_call, actor, entry, a, st)
                    done = okc and dc or nil
                    for _ = 2, reps do pcall(ev_call, actor, entry, a, st) end
                    ev.capture = nil
                    if not okc then ev.applying = false end
                    -- 4.2.10 (lido do BP_ToyMachineGear): o item encaixado (o RunAll "OnItemInsert") aparece no amigo
                    if done and entry.Func == "RunAll" and obj_name(actor) == "OnItemInsert_ActivationHandler" then
                        pcall(function()
                            local ow = actor:GetOwner()
                            local okp, pl = OBJ.get(ow, "Placed")
                            if okp and pl then pl:SetHiddenInGame(false, false) end
                        end)
                    end
                    -- 4.3.5 (lido do BP_PullOffSpiderWeb do Cap. 2): a teia arrancada com a mao roda o RunAll e se
                    -- destroi; no amigo so o RunAll chegava e a teia continuava la
                    if done and entry.Func == "RunAll" then
                        pcall(function()
                            local ow = actor:GetOwner()
                            if ow and valid(ow) and obj_name(ow:GetClass()) == "BP_PullOffSpiderWeb_C" then
                                ow:K2_DestroyActor()
                                done = done .. " + teia"
                            end
                        end)
                    end
                    if reps > 1 and done then done = done .. " x" .. reps end
                    -- grupo de encaixes (ex.: 4 pecas coloridas): com todos, completa o puzzle
                    if done and entry.CountTo then
                        ev.counts = ev.counts or {}
                        local ck = entry.CountTo.group .. ":" .. key
                        ev.counts[ck] = ev.counts[ck] or {}
                        ev.counts[ck][fid] = true
                        local cnt = 0
                        for _ in pairs(ev.counts[ck]) do cnt = cnt + 1 end
                        if cnt >= entry.CountTo.n and not ev.counts[ck].done then
                            ev.counts[ck].done = true
                            if call_default(actor, entry.CountTo.Apply) then done = done .. " + " .. entry.CountTo.Apply end
                        end
                    end
                end
                if done then
                    applied_note((entry.Func or "?") .. " em " .. obj_name(actor) .. " -> " .. done ..
                        (entry.Arg == "bool" and (" (" .. a .. ")") or ""))
                else
                    applied_note("FALHOU: " .. (entry.Func or "?") .. " em " .. obj_name(actor))
                end
            end
        end
    end
end


-- ---------- marcador (F9): mostra para o amigo o lugar para onde voce esta olhando ----------
coop_life.ping_target = function(st)
    local pc = st.pc
    if not valid(pc) then return nil end
    local okc, cam = pcall(function() return pc.PlayerCameraManager end)
    if not okc or not valid(cam) then return nil end
    local okl, l = pcall(function() local v = cam:GetCameraLocation() return { X = v.X, Y = v.Y, Z = v.Z } end)
    local okr, r = pcall(function() local v = cam:GetCameraRotation() return { Pitch = v.Pitch, Yaw = v.Yaw } end)
    if not (okl and l and okr and r) then return nil end
    local yr, pr = math.rad(r.Yaw or 0), math.rad(r.Pitch or 0)
    local dx, dy, dz = math.cos(pr) * math.cos(yr), math.cos(pr) * math.sin(yr), math.sin(pr)
    local far = { X = l.X + dx * 6000, Y = l.Y + dy * 6000, Z = l.Z + dz * 6000 }
    -- tenta achar a parede/chao de verdade; se nao der, marca 8 m a frente
    local hitp
    pcall(function()
        local ksl = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
        if not valid(ksl) then return end
        local hit = {}
        local col = { R = 0, G = 0, B = 0, A = 0 }
        local okt, res = pcall(function()
            return ksl:LineTraceSingle(st.pawn, l, far, 0, false, { st.pawn }, 0, hit, true, col, col, 0)
        end)
        if okt and res then
            local p = hit.ImpactPoint or hit.Location
            if p and p.X then hitp = { X = p.X, Y = p.Y, Z = p.Z } end
        end
    end)
    return hitp or { X = l.X + dx * 800, Y = l.Y + dy * 800, Z = l.Z + dz * 800 }
end

coop_life.ping_show = function(st, x, y, z, who, mine)
    coop_life.pings = coop_life.pings or {}
    local key = mine and "me" or tostring(who)
    local old = coop_life.pings[key]
    if old then destroy_actor(old.ball) destroy_actor(old.tag) end
    local p = { at = NOW, x = x, y = y, z = z, name = mine and "Você marcou aqui" or (player_name(who) .. " marcou aqui") }
    local sphere = resolve_asset("/Engine/BasicShapes/Sphere")
    local mat = resolve_asset("/Engine/BasicShapes/BasicShapeMaterial")
    if sphere and spawn_mesh_actor then
        local a = spawn_mesh_actor(st.world, "sm", sphere, x, y, z + 20)
        if a then
            pcall(function() a:SetActorEnableCollision(false) end)
            pcall(function() a:SetActorScale3D({ X = 0.35, Y = 0.35, Z = 0.35 }) end)
            if mat then
                pcall(function()
                    local mid = a.StaticMeshComponent:CreateDynamicMaterialInstance(0, mat, FName("None"))
                    if valid(mid) then mid:SetVectorParameterValue(FName("Color"), { R = 1, G = 0.75, B = 0.05, A = 1 }) end
                end)
            end
            p.ball = a
        end
    end
    local t = spawn_actor(st.world, "/Script/Engine.TextRenderActor", x, y, z + 80)
    if t then
        pcall(function()
            local tc = t.TextRender
            tc:SetMobility(2)
            tc:K2_SetText(FText(p.name))
            tc:SetWorldSize(22)
            tc:SetHorizontalAlignment(1)
            tc:SetTextRenderColor({ R = 255, G = 190, B = 20, A = 255 })
        end)
        pcall(function() t:SetActorEnableCollision(false) end)
        p.tag = t
    end
    coop_life.pings[key] = p
    if not mine then toast(p.name .. " (marcador amarelo)") end
end

coop_life.ping_update = function(st)
    for key, p in pairs(coop_life.pings or {}) do
        if NOW - p.at > 10 or not valid(p.ball) and not valid(p.tag) then
            destroy_actor(p.ball)
            destroy_actor(p.tag)
            coop_life.pings[key] = nil
        else
            local bob = math.sin((NOW - p.at) * 4) * 10
            if valid(p.ball) then pcall(function() p.ball:K2_SetActorLocation({ X = p.x, Y = p.y, Z = p.z + 20 + bob }, false, {}, true) end) end
            if valid(p.tag) then
                local face = math.deg(math.atan(st.y - p.y, st.x - p.x))
                local dm = math.floor(dist3(st.x, st.y, st.z, p.x, p.y, p.z) / 100 + 0.5)
                pcall(function()
                    p.tag:K2_SetActorLocationAndRotation({ X = p.x, Y = p.y, Z = p.z + 80 + bob },
                        { Pitch = 0, Yaw = face, Roll = 0 }, false, {}, true)
                end)
                if dm ~= p.dm then
                    p.dm = dm
                    pcall(function() p.tag.TextRender:K2_SetText(FText(p.name .. "  " .. dm .. " m")) end)
                end
            end
        end
    end
end

coop_life.ping_clear = function()
    for _, p in pairs(coop_life.pings or {}) do
        destroy_actor(p.ball)
        destroy_actor(p.tag)
    end
    coop_life.pings = {}
end

-- ---------- canal de progresso (T): reacoes, puzzles, itens, tags ----------
local function prog_send(st, api)
    if NOW - coop.prog_sent < 0.3 then return end
    local budget = 1250
    local a = join_budget(keys_sorted(coop.recv_active), 400)
    local v = join_budget(keys_sorted(coop.done), 250)
    local i = join_budget(keys_sorted(coop.picked), 150)
    local head = "a:" .. a .. ";v:" .. v .. ";i:" .. i .. ";c:" .. (coop_life.chase_mine() and "1" or "0")
        .. ";k:" .. tostring(coop_life.call_seq or 0)
        .. (coop_life.ping_mine and (";p:" .. coop_life.ping_mine) or "")
    if #cfg.EventSync > 0 or cfg.EventAuto then head = head .. ";x:" .. ev_payload(650) end
    head = head .. ";s:" .. levels_payload() .. ";ce:" .. tostring(coop.chase_end_n or 0)
    if cfg.VisSync then head = head .. ";h:" .. coop.vis_payload("h", 300) .. ";u:" .. coop.vis_payload("u", 150) end
    if cfg.ShareInventory then
        local okn, inv = pcall(coop.inv_payload, st)
        if okn and inv and inv ~= "" then head = head .. ";n:" .. inv end
    end
    local g, trunc = "", false
    -- recarregando o checkpoint / morto / assistindo: o progresso do jogo volta ao do save por um
    -- tempo; manda "nao sei" (x) para o amigo nao perder progresso junto (a fase dele "reiniciava")
    local quiet = coop.quiet_now()
    if api and not quiet then
        g, trunc = join_budget(coop.my_tags_order or {}, budget - #head - 12)
    end
    local payload = head .. ";g:" .. g .. ";gt:" .. ((api and not quiet) and (trunc and "1" or "0") or "x")
    if payload == coop.prog_last and NOW - coop.prog_sent < 1 then return end
    coop.prog_last = payload
    coop.prog_sent = NOW
    coop.prog_seq = coop.prog_seq + 1
    chan_write(PROG_OUT_FILE, coop.prog_seq, st.level, payload)
    for _, ps in ipairs(ev.pending_sent or {}) do ps[1].sent = ps[2] end   -- so conta como mandado depois de escrito
end


local function prog_read(st, api)
    local s, entries = chan_read(PROG_IN_FILE, coop.prog_in, st.level)
    if not s then return end
    coop.prog_in = s
    local settle = NOW - coop.level_at > 8    -- o mapa acabou de carregar: espera o jogo assentar
    for _, e in ipairs(entries) do
        local r = coop.remote_prog[e.from] or {}
        coop.remote_prog[e.from] = r
        r.a = list_set(pfield(e.payload, "a"))
        r.v = list_set(pfield(e.payload, "v"))
        r.i = list_set(pfield(e.payload, "i"))
        r.x = pfield(e.payload, "x")
        r.n = pfield(e.payload, "n")
        r.ce = tonumber(pfield(e.payload, "ce") or "") or 0
        r.c = pfield(e.payload, "c") == "1"
        r.at = NOW
        local kc = pfield(e.payload, "k")
        if kc and r.k and kc ~= r.k and kc ~= "0" then
            toast(player_name(e.from) .. " está chamando você!")
            remote.called_by = remote.called_by or {}
            remote.called_by[e.from] = NOW
        end
        r.k = kc
        local pg = pfield(e.payload, "p")
        if pg and pg ~= r.p then
            local ps, px, py, pz = pg:match("^(%d+),(%-?%d+),(%-?%d+),(%-?%d+)$")
            if ps and r.p ~= nil and coop_life.ping_show then
                pcall(coop_life.ping_show, st, tonumber(px), tonumber(py), tonumber(pz), e.from, false)
            end
            r.p = pg
        end
        if pfield(e.payload, "s") then
            -- (a lista de partes do mapa pode vir em pedacos que se revezam: junta os ultimos 6 s)
            r.s_seen = r.s_seen or {}
            for k in pairs(list_set(pfield(e.payload, "s"))) do r.s_seen[k] = NOW end
            local cur = {}
            for k, t in pairs(r.s_seen) do if NOW - t < 6 then cur[k] = true else r.s_seen[k] = nil end end
            r.s = cur
        end
        if pfield(e.payload, "h") then r.h = list_set(pfield(e.payload, "h")) end
        if pfield(e.payload, "u") then r.u = list_set(pfield(e.payload, "u")) end
        -- tags: na chegada (r.tags == nil) copia o que falta; depois so o que ele ganhou/perdeu
        local gt = pfield(e.payload, "gt") or "x"
        local tags = list_set(pfield(e.payload, "g"), "[%w%._%-]+")
        if cfg.TagSync and api and gt ~= "x" then
            if settle then
                local prev = r.tags
                for t in pairs(tags) do
                    if not tag_ignored(t) and not coop.my_tags[t] and (prev == nil or not prev[t]) then
                        if change_tag(api, api.add, t) then
                            coop.my_tags[t] = true
                            applied_note("progresso " .. t)
                        end
                    end
                end
                if prev and gt == "0" and r.gt == "0" then
                    for t in pairs(prev) do
                        if not tags[t] and coop.my_tags[t] and not tag_ignored(t) then
                            if change_tag(api, api.remove, t) then
                                coop.my_tags[t] = nil
                                applied_note("progresso removido " .. t)
                            end
                        end
                    end
                end
                r.tags, r.gt = tags, gt
            end
            -- (mapa recem-carregado: nao aplica e nao "consome" a chegada)
        else
            r.tags, r.gt = tags, gt
        end
    end
end

local function prog_apply(st)
    if NOW - (coop.level_at or -100) < 8 then return end     -- mapa recem-carregado: espera assentar
    local budget = 3
    for from, r in pairs(coop.remote_prog) do
        if r.x then ev_apply(st, from, r.x) end
        if cfg.VisSync then pcall(coop.vis_apply, st, from, r) end
        for k in pairs(r.v or {}) do
            if budget <= 0 then return end
            local e = coop.puzzles[k]
            if e and not coop.done[k] and not coop.tried[k] and valid(e.actor) then
                coop.tried[k] = true
                budget = budget - 1
                if puzzle_is_done(e.actor, e.t) == true then
                    coop.done[k] = true
                else
                    local fname = apply_list(e.actor, e.t.Apply)
                    if fname then
                        coop.done[k] = true
                        applied_note("puzzle " .. obj_name(e.actor) .. " (" .. fname .. ")")
                    else
                        report_error("puzzle", "nao consegui completar " .. obj_name(e.actor))
                    end
                end
            end
        end
        for k in pairs(r.a or {}) do
            if budget <= 0 then return end
            local e = coop.receivers[k]
            if e and not coop.recv_active[k] and not coop.tried["a" .. k] and valid(e.comp) and valid(e.owner) then
                coop.tried["a" .. k] = true
                budget = budget - 1
                local ok, names = activate_receiver(e)
                if ok then applied_note("reacao " .. obj_name(e.owner) .. " (" .. table.concat(names, ",") .. ")") end
            end
        end
        for k in pairs(r.i or {}) do
            if budget <= 0 then return end
            local e = coop.items[k]
            if e and not coop.picked[k] and not coop.tried[k] then
                coop.tried[k] = true
                budget = budget - 1
                if valid(e.actor) and is_upgrade(e.actor) then
                    applied_note("melhoria " .. obj_name(e.actor) .. " fica para voce pegar tambem")
                elseif valid(e.actor) then
                    -- Cap. 3/4/5: tenta colocar o item no SEU inventario (o proprio item faz isso
                    -- quando alguem interage com ele); se nao der, so some
                    local given = cfg.ShareInventory and coop.give_item_event and coop.give_item_event(e.actor, st)
                    set_hidden(e.actor, true)
                    pcall(function() e.actor:SetActorEnableCollision(false) end)
                    pcall(function() e.actor.bPickupEnabled = false end)
                    applied_note("item " .. obj_name(e.actor) .. (given and " (foi para o seu inventario)" or " (pego pelo outro jogador)"))
                end
                coop.picked[k] = true
                coop.items[k] = nil
            end
        end
    end
end

coop_update = function(st, dt)
    teleport_guard(st)
    tp_pending_update(st)
    -- personagem recriado no mesmo mapa (o jogo renasceu voce): volta ao lado do amigo
    local pf = full_name(st.pawn)
    if pf ~= coop.pawn_full then
        local old_cls = coop_life.pawn_cls
        local okc, c = pcall(function() return st.pawn:GetClass() end)
        local cls = okc and obj_name(c) or "?"
        if coop.pawn_full and coop_life.pawn_level == st.level and old_cls == cls and cfg.RespawnOnNewPawn
            and cfg.RespawnNearFriend and not coop_life.respawn_at and coop_life.respawn_ok() then
            coop_life.respawn_at, coop_life.respawn_deadline = NOW + 2.5, NOW + 30
        end
        coop.pawn_full, coop_life.pawn_cls, coop_life.pawn_level = pf, cls, st.level
    end
    local in_room = remote.connected and (NOW - remote.changed_at) < 3
    if not in_room then return end
    coop.heavy_used = false
    npc.paused = (coop_life.dead or coop_life.spec ~= nil) and true or false
    coop.my_pos = { st.x, st.y, st.z }
    pcall(coop_life.level_follow, st)
    if coop_life.pings and next(coop_life.pings) then pcall(coop_life.ping_update, st) end
    coop_life.chase_update(st)
    coop_life.spec_update(st)
    pcall(coop.mh_update, st, dt)
    pcall(coop.rh_update, st)
    pcall(coop.gs_update, st)
    pcall(coop.tctg_update, st)
    pcall(coop.cr_update, st)
    pcall(coop.vs_update, st)
    pcall(coop.mm_update, st)
    pcall(coop.br_update, st)
    pcall(coop.us_update, st)
    pcall(coop.wm_update, st)
    pcall(coop.rm_update, st)
    if coop_life.end_chase_at and NOW >= coop_life.end_chase_at then
        coop_life.end_chase_at = nil
        pcall(coop_life.end_local_chase)
    end
    pcall(coop_life.loco_update, st)
    pcall(coop_life.catch_update, st)
    for id, g in pairs(ghosts) do
        local ex = coop.remote_extra[id]
        local sp = (ex and ex.spec and NOW - (ex.at or -100) < 3) and true or false
        if g.spec_hidden ~= sp then
            g.spec_hidden = sp
            if valid(g.body) then set_hidden(g.body, sp) end
            if valid(g.tag) then set_hidden(g.tag, sp) end
            if valid(g.pack) then set_hidden(g.pack, sp) end
            for _, a in ipairs(coop_life.game_gp_actors(g)) do set_hidden(a, sp or g.gp_vis == false) end
        end
    end
    void_guard(st, dt)
    pcall(coop_life.land_update, st)
    death_update(st)
    calibrate_pack(st)
    coop_scan()
    if cfg.PuzzleSync then puzzles_poll() end
    if cfg.ReceiverSync then receivers_poll() end
    if cfg.ItemSync then items_poll(st) end
    if cfg.CrateSync then crates_poll(st) end
    if cfg.MoverSync then coop.mover_poll(st) end
    if cfg.StateSync then coop.state_poll(st) end
    if cfg.VisSync then coop.vis_poll(st) end
    ev_scan()
    coop.seq_poll(st)
    coop.open_queue_update()
    pcall(coop.inv_apply, st)
    extra_send(st)
    extra_read(st)
    local api = nil
    if cfg.TagSync then
        api = tags_api()
        if api and NOW - coop.tags_read_at >= 1 then
            coop.tags_read_at = NOW
            coop.my_tags, coop.my_tags_order = read_tags(api)
        end
    end
    prog_send(st, api)
    prog_read(st, api)
    prog_apply(st)
    update_hands(st, dt)
    ensure_box_pack(st)
    coop_life.update_guns(st)
    coop_life.update_lights(st)
    pull_update(st)
end
end
build_coop()


-- ------------------------------------------------------------
-- Gravacao automatica (capitulos 1 a 4): sem apertar nada, grava como o
-- capitulo funciona (pecas do mapa, funcoes com parametros, propriedades e
-- o que acontece enquanto voce joga). Serve para eu programar a
-- sincronizacao de cada capitulo lendo os arquivos depois.
-- ------------------------------------------------------------
local auto = { done = {}, level = nil, since = 0, active = false, started = 0, usmap_tried = false }

function auto.detail(st)
    local stamp = (os.date and os.date("%Y%m%d_%H%M%S")) or tostring(os.time())
    local path = MOD_DIR .. MOD_SEP .. "detalhes_" .. stamp .. ".txt"
    local out = { "PoppyMP - detalhes | capitulo " .. CHAPTER .. " | mapa " .. tostring(st.level), "" }
    local list = {}
    for cp, cls in pairs(disc.class_objs or {}) do
        if is_game_class(cp) and interesting(cp, disc.extra) then list[#list + 1] = cp end
    end
    table.sort(list, function(a, b) return (disc.counts[a] or 0) > (disc.counts[b] or 0) end)
    local seen = {}
    for i, cp in ipairs(list) do
        if i > 120 then break end
        local cls = disc.class_objs[cp]
        out[#out + 1] = string.format("== %s  (%d no mapa)", cp, disc.counts[cp] or 0)
        local depth = 0
        while valid(cls) and depth < 8 do
            local fp = path_of(full_name(cls))
            if seen[fp] then
                out[#out + 1] = "   herda de " .. fp .. " (ja listado)"
                break
            end
            if fp:find("^/Script/CoreUObject") or fp == "/Script/Engine.Actor" or fp == "/Script/Engine.Object"
                or fp == "/Script/Engine.ActorComponent" or fp == "/Script/Engine.SceneComponent" or fp == "/Script/Engine.Pawn"
                or fp == "/Script/Engine.Character" then break end
            seen[fp] = true
            local props, funcs = {}, {}
            pcall(function()
                cls:ForEachProperty(function(pr)
                    local pn = obj_name(pr)
                    if not pn:find("^UberGraphFrame") and not pn:find("^K2Node_") and not pn:find("^CallFunc_") and not pn:find("^Temp_") then
                        props[#props + 1] = prop_desc(pr)
                    end
                end)
            end)
            pcall(function()
                cls:ForEachFunction(function(fn)
                    local n = obj_name(fn)
                    if not n:find("^ExecuteUbergraph") then
                        local params = {}
                        pcall(function() fn:ForEachProperty(function(pr)
                            local pn = obj_name(pr)
                            if not pn:find("^CallFunc_") and not pn:find("^K2Node_") and not pn:find("^Temp_") then
                                params[#params + 1] = prop_desc(pr)
                            end
                        end) end)
                        funcs[#funcs + 1] = n .. "(" .. table.concat(params, ", ") .. ")"
                    end
                end)
            end)
            table.sort(funcs)
            out[#out + 1] = (depth == 0 and "   classe " or "   herda de ") .. fp
            if #props > 0 then out[#out + 1] = "     propriedades: " .. table.concat(props, ", ") end
            for _, f in ipairs(funcs) do out[#out + 1] = "     " .. f end
            local oks, sup = pcall(function() return cls:GetSuperStruct() end)
            cls = oks and sup or nil
            depth = depth + 1
        end
        out[#out + 1] = ""
    end
    disc_write(path, table.concat(out, "\n") .. "\n")
    log("Gravacao automatica: detalhes salvos em " .. path)
end

function auto.update(st)
    if not cfg.AutoRecord or CHAPTER == "ch5_pro" or CHAPTER:lower():find("launcher", 1, true) then return end
    if st.level ~= auto.level then
        if auto.active and disc.active then disc_stop() end
        auto.active = false
        auto.level = st.level
        auto.since = NOW
    end
    -- mapeamento dos arquivos do jogo, uma vez por capitulo
    if not auto.usmap_tried and NOW - auto.since > 25 and type(DumpUSMAP) == "function" then
        auto.usmap_tried = true
        local mark = MOD_DIR .. MOD_SEP .. "mapeamento_feito.txt"
        local f = io.open(mark, "r")
        if f then f:close() else
            log("Gravacao automatica: gerando o mapeamento dos arquivos do jogo (pode travar 1 ou 2 segundos)...")
            if pcall(DumpUSMAP) then disc_write(mark, "ok\n") end
        end
    end
    if not auto.active and not disc.active and not auto.done[st.level] and NOW - auto.since > 40 then
        auto.done[st.level] = true
        auto.active = true
        auto.started = NOW
        local ok, err = xpcall(disc_start, debug.traceback, st)
        if not ok then report_error("gravacao automatica", err) auto.active = false return end
        local okd, errd = xpcall(auto.detail, debug.traceback, st)
        if not okd then report_error("gravacao automatica (detalhes)", errd) end
        log("Gravacao automatica ligada neste mapa (por " .. tostring(cfg.AutoRecordMinutes) .. " min). Jogue normalmente.")
    elseif auto.active and NOW - auto.started > cfg.AutoRecordMinutes * 60 then
        auto.active = false
        if disc.active then disc_stop() end
    end
end

-- ------------------------------------------------------------
-- Loop principal
-- ------------------------------------------------------------
-- estado do tick (numa tabela: o arquivo ja usa quase 200 variaveis locais)
local tk = { last_net = -100, pause_checked_at = -100, pause_warned = false, last_remote_ok = nil }

local function tick()
    local dt = advance_clock()
    local now = NOW
    if dt > 0.25 then dt = 0.25 end

    if pending.usmap then
        pending.usmap = false
        if type(DumpUSMAP) == "function" then
            log("Gerando o mapeamento dos arquivos do jogo (o jogo pode travar alguns segundos)...")
            local okm, errm = pcall(DumpUSMAP)
            if okm then
                log("Mapeamento gerado (Mappings.usmap).")
                if UI_toast then UI_toast("Mapeamento gerado! Pode fechar o jogo.") end
            else
                log("ERRO ao gerar o mapeamento: " .. tostring(errm))
            end
        else
            log("Esta versao do UE4SS nao tem DumpUSMAP.")
        end
    end

    local net_due = (now - tk.last_net) >= (1 / cfg.NetHz)

    if net_due then
        tk.last_net = now
        local ok_read, state = pcall(read_local_player)
        if ok_read then
            local_state = state
        else
            local_state = nil
            cached_pc = nil
            report_error("ler jogador local", state)
        end
        write_local(local_state)
        read_remote()
        read_status()
        ensure_service()
        check_service_version()
        track_players()

        local ok_now = ((now - remote.changed_at) < 3.0) and remote.connected
        if ok_now ~= tk.last_remote_ok then
            tk.last_remote_ok = ok_now
            log(ok_now and "Conectado a sala." or "Fora de uma sala (aperte " .. cfg.MenuKey .. " para abrir o menu).")
        end
    end

    local st = local_state
    if not st or not valid(st.pawn) or not valid(st.world) then
        if next(ghosts) ~= nil then clear_ghosts(false) end
        local_state = nil
        -- menu principal sem personagem (Cap. 5): o menu do multiplayer e o INICIAR funcionam mesmo assim
        local okp, pc = pcall(FindFirstOf, "PlayerController")
        if okp and valid(pc) then
            local mst = { pc = pc, menu_only = true }
            pcall(function() mst.world = pc:GetWorld() end)
            local okm, errm = xpcall(update_ui, debug.traceback, mst)
            if not okm then report_error("menu (menu principal)", errm) end
            pcall(UI.start_poll, mst)
            if pending.discovery then pending.discovery = false end
            return
        end
        if UI.open then UI.open = false; UI.menu = nil end
        UI.hud = nil
        return
    end

    if st.level ~= current_level then
        -- trocou de mapa: os atores antigos ja foram destruidos pelo jogo
        clear_ghosts(false)
        current_level = st.level
        assets.searched_at = -100
        if assets.drop_map_assets then assets.drop_map_assets() end
        log("Mapa atual: " .. st.level)
        pcall(UI.remember_map, st)
        pcall(UI.barrier_on_level, st)
        -- gravacao (Ctrl+F10) ligada: continua no mapa novo (arquivos novos, pecas do mapa novo)
        if disc.active then disc.restart_at = NOW + 6 end
    end

    local need_assets = (not valid(assets.mesh)) or
        (cfg.FallbackShape and not valid(assets.fallback_mesh)) or
        (cfg.GrabpackMesh ~= "" and not valid(assets.grabpack))
    if need_assets and (now - assets.searched_at) > 5.0 then
        search_assets()
    end

    pending.toggle = nil      -- 4.5.0: a tecla de esconder os outros jogadores (F7) foi removida
    if pending.status then
        pending.status = false
        do_status()
    end
    if pending.teleport then
        pending.teleport = false
        do_teleport(st)
    end
    if pending.ping then
        pending.ping = false
        local L = remote.life
        local okt, t = pcall(L.ping_target, st)
        if okt and t then
            L.ping_seq = (L.ping_seq or 0) + 1
            L.ping_mine = string.format("%d,%d,%d,%d", L.ping_seq, I(t.X), I(t.Y), I(t.Z))
            pcall(L.ping_show, st, t.X, t.Y, t.Z, remote.my_id, true)
        end
    end
    if pending.spec_prev or pending.spec_next then
        local dir = pending.spec_prev and -1 or 1
        pending.spec_prev, pending.spec_next = false, false
        if remote.life.spec then pcall(remote.life.spec_switch, st, dir) end
    end
    if pending.call then
        pending.call = false
        remote.life.call_seq = (remote.life.call_seq or 0) + 1
        toast("Chamando seus amigos...")
    end

    check_tuning(now)
    update_ghosts(st, dt)
    local ok_npc, err_npc = pcall(npc_update, st, dt)
    if not ok_npc then report_error("monstros", err_npc) end
    local ok_w, err_w = pcall(world_update, st)
    if not ok_w then report_error("portas/checkpoint", err_w) end
    local ok_c, err_c = xpcall(coop_update, debug.traceback, st, dt)
    if not ok_c then report_error("coop", err_c) end
    local ok_a, err_a = xpcall(auto.update, debug.traceback, st)
    if not ok_a then report_error("gravacao automatica", err_a) end
    if CHAPTER == "ch5_pro" or pending.diag then
        local man = pending.diag
        pending.diag = false
        local ok_d, err_d = xpcall(coop_diag, debug.traceback, st, man)
        if not ok_d then report_error("diagnostico", err_d) end
    end

    -- botao de pausa do jogo: com o menu aberto (e o mundo rodando) devolve a pausa um instante
    -- para o proprio jogo fechar o menu; depois de abrir, tira a pausa na hora
    tk.world_ref = st.world
    local keep_run = cfg.KeepRunningWhenPaused and CHAPTER ~= "Playtime_Prototype4"
    if keep_run and type(RegisterHook) == "function" and valid(st.pawn)
        and (now - (tk.pause_scan_at or -100)) > 5 then
        tk.pause_scan_at = now
        tk.pause_paths = tk.pause_paths or {}
        local okc, cls = pcall(function() return st.pawn:GetClass() end)
        local depth = 0
        while okc and valid(cls) and depth < 4 do
            pcall(function()
                cls:ForEachFunction(function(fn)
                    local n = obj_name(fn)
                    if n:find("^InpActEvt_Pause") or n:find("^InpActEvt_Escape") then
                        local path = path_of(full_name(fn))
                        if not tk.pause_paths[path] then
                            tk.pause_paths[path] = true
                            local function gs_obj() return find_object("/Script/Engine.Default__GameplayStatics") end
                            local okh = pcall(RegisterHook, path, function()
                                if not (remote.connected and (NOW - remote.changed_at) < 3) then return end
                                local gs, w = gs_obj(), tk.world_ref
                                if not gs or not valid(w) then return end
                                local okp, paused = pcall(function() return gs:IsGamePaused(w) end)
                                local cursor = nil
                                pcall(function() cursor = FindFirstOf("PlayerController").bShowMouseCursor end)
                                if okp and paused == false and tk.menu_unpaused and cursor ~= false then
                                    pcall(function() gs:SetGamePaused(w, true) end)
                                    tk.menu_closing = true
                                end
                                tk.menu_unpaused = nil
                            end, function()
                                if not (remote.connected and (NOW - remote.changed_at) < 3) then return end
                                if tk.menu_closing then tk.menu_closing = false return end
                                local gs, w = gs_obj(), tk.world_ref
                                if not gs or not valid(w) then return end
                                local okp, paused = pcall(function() return gs:IsGamePaused(w) end)
                                if okp and paused == true then
                                    pcall(function() gs:SetGamePaused(w, false) end)
                                    tk.menu_unpaused = NOW
                                end
                            end)
                            if okh then log("Pausa do jogo encontrada (" .. n .. "): no multiplayer o mundo continua rodando.") end
                        end
                    end
                end)
            end)
            local oks, sup = pcall(function() return cls:GetSuperStruct() end)
            cls = oks and sup or nil
            depth = depth + 1
        end
    end
    -- numa sala, a pausa nao congela o mundo (os outros continuam jogando)
    if keep_run and remote.connected and (now - remote.changed_at) < 3 and
        (now - (tk.pause_checked_at or -100)) > 0.25 then
        tk.pause_checked_at = now
        local gs = find_object("/Script/Engine.Default__GameplayStatics")
        if gs then
            local okp, paused = pcall(function() return gs:IsGamePaused(st.world) end)
            if okp and paused == true and not tk.menu_closing then
                pcall(function() gs:SetGamePaused(st.world, false) end)
                tk.menu_unpaused = now
                if not tk.pause_warned then
                    tk.pause_warned = true
                    log("Pausa ignorada: no multiplayer o jogo continua rodando com o menu aberto.")
                end
            end
        end
    end

    if pending.funcs then
        pending.funcs = false
        local okf, errf = xpcall(dump_functions, debug.traceback, st)
        if not okf then report_error("listar funcoes", errf) end
    end

    if pending.discovery then
        pending.discovery = false
        if disc.active then disc_stop() else
            local okd, errd = xpcall(disc_start, debug.traceback, st)
            if not okd then report_error("descoberta", errd) end
        end
    end
    if disc.active and disc.restart_at and NOW >= disc.restart_at then
        disc.restart_at = nil
        disc_stop()
        local okr, errr = xpcall(disc_start, debug.traceback, st)
        if not okr then report_error("descoberta (mapa novo)", errr) end
    end
    if disc.active then disc_flush(false) end

    local ok_ui, err_ui = xpcall(update_ui, debug.traceback, st)
    if not ok_ui then report_error("menu", err_ui) end
    pcall(UI.start_poll, st)
end

local started = false
local load_time = os.time()

local function safe_tick()
    if not started then
        -- espera o jogo terminar de abrir antes de tocar em qualquer objeto dele
        if os.time() - load_time < cfg.StartDelay then return end
        started = true
        trace("inicio dos ticks")
        log("Iniciando (espera de " .. tostring(cfg.StartDelay) .. " s concluida).")
    end
    local ok, err = xpcall(tick, debug.traceback)
    if not ok then report_error("tick", err) end
end

-- ------------------------------------------------------------
-- Inicializacao
-- ------------------------------------------------------------
local function start_loop()
    if type(LoopInGameThreadWithDelay) == "function" then
        -- UE4SS novo (experimental): timer direto na thread do jogo
        LoopInGameThreadWithDelay(cfg.TickMs, safe_tick)
        return "LoopInGameThreadWithDelay"
    end
    -- UE4SS 3.0.x: loop assincrono que agenda o tick na thread do jogo
    local queued = false
    LoopAsync(cfg.TickMs, function()
        if not queued then
            queued = true
            ExecuteInGameThread(function()
                queued = false
                safe_tick()
            end)
        end
        return false
    end)
    return "LoopAsync"
end

local function bind_key(name, action)
    if type(RegisterKeyBind) ~= "function" or type(Key) ~= "table" then return end
    local code = Key[name]
    if not code then
        log("Tecla desconhecida no config.lua: " .. tostring(name))
        return
    end
    pcall(RegisterKeyBind, code, function() pending[action] = true end)
end

-- Quando o jogo troca de mapa, esquece as referencias antigas.
for _, hook_name in ipairs({ "RegisterLoadMapPreHook", "RegisterInitGameStatePreHook" }) do
    local register = _G[hook_name]
    if type(register) == "function" then
        pcall(register, function() invalidate_caches() end)
    end
end

bind_key(cfg.MenuKey, "menu")
if type(RegisterKeyBind) == "function" and type(Key) == "table" and Key.F10 and type(ModifierKey) == "table" then
    pcall(RegisterKeyBind, Key.F10, { ModifierKey.CONTROL }, function() pending.discovery = true end)
    if Key.F11 then
        pcall(RegisterKeyBind, Key.F11, { ModifierKey.CONTROL }, function() pending.usmap = true end)
    end
    if Key.F12 then
        pcall(RegisterKeyBind, Key.F12, { ModifierKey.CONTROL }, function() pending.funcs = true end)
    end
    if Key.F9 then
        pcall(RegisterKeyBind, Key.F9, { ModifierKey.CONTROL }, function() pending.diag = true end)
    end
end
bind_key(cfg.CallKey, "call")
bind_key("LEFT_ARROW", "spec_prev")
bind_key("RIGHT_ARROW", "spec_next")
bind_key(cfg.PingKey, "ping")
bind_key(cfg.StatusKey, "status")

if type(RegisterConsoleCommandHandler) == "function" then
    pcall(RegisterConsoleCommandHandler, "poppymp", function()
        pending.status = true
        return true
    end)
end

-- O loop so e criado depois da espera inicial: durante a abertura do jogo o
-- mod nao agenda NADA na thread do jogo.
local loop_kind = "aguardando"
if type(ExecuteWithDelay) == "function" and cfg.StartDelay > 0 then
    ExecuteWithDelay(math.floor(cfg.StartDelay * 1000), function()
        load_time = os.time() - cfg.StartDelay - 1
        local kind = start_loop()
        log("Loop iniciado (" .. kind .. ") depois de " .. tostring(cfg.StartDelay) .. " s.")
    end)
else
    loop_kind = start_loop()
end
log("v" .. VERSION .. " carregado | capitulo: " .. CHAPTER .. " | loop: " .. loop_kind)
log("pasta de dados: " .. IPC_DIR)
log(string.format("teclas: %s menu | %s chamar amigo | %s status", cfg.MenuKey, cfg.CallKey, cfg.StatusKey))
