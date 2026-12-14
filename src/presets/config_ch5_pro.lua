-- ============================================================
--  PoppyMP - settings
--  Edit this file with Notepad. The installer does NOT
--  overwrite this file when you update the mod.
-- ============================================================
return {
    -- How many times per second your position is sent/received.
    NetHz = 20,

    -- Interval (ms) of the visual update of the other players.
    TickMs = 16,

    -- Show the multiplayer status in the corner of the screen.
    ShowHud = true,

    -- Show the name above the other players' heads.
    ShowNameTags = true,
    NameTagHeight = 120,   -- cm above the player's center
    NameTagSize = 18,

    -- ---------- PLAYER 3D MODEL (Hazmat) ----------
    -- Paths (inside the game) where the mod looks for the model.
    -- The first one that exists is used.
    ModelPaths = {
        "/Game/ch5_pro/Characters/Hazmat/Meshes/SK_HazmatSuit",   -- Chapter 5's own suit
        "/Game/Mods/PoppyMP/SK_HazmatSuit",
    },

    -- If none of the paths above exist, the mod looks for any
    -- already loaded SkeletalMesh whose name contains this text.
    -- (In Chapter 5 the Hazmat suit is already part of the game.)
    ModelKeyword = "Hazmat",

    -- Optional animations (leave "" if you have none).
    AnimIdle = "/Game/ch5_pro/Characters/Hazmat/Animations/A_Idle",
    AnimWalk = "/Game/ch5_pro/Characters/Hazmat/Animations/A_Walk_Fwd",
    AnimRun  = "/Game/ch5_pro/Characters/Hazmat/Animations/A_Run_Fwd",
    WalkSpeed = 30,    -- cm/s above this = walking
    RunSpeed  = 420,   -- cm/s above this = running

    -- Backpack (GrabPack) attached to the other players' backs.
    -- Leave "" to not use it. Position/rotation relative to the GrabpackSocket bone.
    GrabpackMesh = "",   -- SK_Grabpack3 exists, but its position still needs adjusting
    GrabpackSocket = "spine_05",
    GrabpackX = 0, GrabpackY = 0, GrabpackZ = 0,
    GrabpackPitch = 0, GrabpackYaw = 0, GrabpackRoll = 0,
    GrabpackScale = 1.0,

    -- In a room, pressing Esc opens the game menu but does NOT freeze the world.
    KeepRunningWhenPaused = true,

    -- Same monsters for everyone: whoever has the lowest number in the room (on the same
    -- map) decides where each monster is; on the other PCs the monster follows.
    SyncNPCs = true,

    -- Scripted chases (Huggy at the start of Ch. 5, monsters that run on a
    -- track): false = each PC runs its own whole chase, everyone starting together
    -- (the mod syncs the start, whoever dies watches a friend, and the end). true = old behavior.
    SyncScriptedChase = false,

    -- Doors and checkpoints synced (when a door opens for someone,
    -- it opens for everyone). Each chapter has its own door types.
    WorldSync = true,
    DoorTypes = {
        { Class = "BP_InteractableDoor_C", IsOpen = "bIsOpen", DirProp = "bIsOpenForward",
          Open = "Notify_ForceUnlockAndOpenForward", OpenBack = "Notify_ForceUnlockandOpenBackwards" },
        { Class = "BaseDoor", IsOpen = "IsOpen()", Open = "Open", Unlock = "SetLocked" },
    },
    CheckpointClass = "CheckpointSubsystem",
    NPCClasses = { "BP_GenericLocomotion_C" },

    -- Fine-tuning of the model relative to the player.
    MeshYawOffset = -90,   -- degrees (Unreal models face +Y)
    MeshZOffset   = -90,   -- cm (from the capsule center to the floor)
    MeshScale     = 1.0,

    -- If the Hazmat model is not found, shows a cylinder
    -- in place of the player (better than nothing).
    FallbackShape = true,

    -- Keys
    MenuKey     = "F1",   -- opens/closes the multiplayer menu
    StatusKey   = "F8",   -- writes the status to UE4SS.log

    -- Folder used to exchange data with PoppyMP.exe.
    -- Leave "" to use %LOCALAPPDATA%\PoppyMP
    IpcDir = "",

    -- ---------- CO-OP ----------
    -- Already on with the right values for each chapter. Only change this if you
    -- want to turn something OFF (remove the "--" at the start of the line):
    -- HandSync = false,          -- other players' GrabPack hands and cables
    -- GrabpackAuto = false,      -- backpack on the other players' backs
    -- PuzzleSync = false,        -- scanners, valves, power receivers
    -- ReceiverSync = false,      -- gates/lights/machines that react to puzzles
    -- TagSync = false,           -- story progress
    -- ItemSync = false,          -- an item picked up by one disappears for everyone
    -- CrateSync = false,         -- boxes in the same place for everyone
    -- RespawnNearFriend = false, -- whoever dies comes back next to a friend
    -- AutoPull = false,          -- whoever fell behind is brought along at checkpoints
    -- PullDistance = 2500,       -- distance (cm) that counts as "fell behind"
    -- PullDelay = 5,             -- seconds of warning before bringing you along

    -- Wait (seconds) after the game opens before the mod starts.
    StartDelay = 12,

    -- true = writes every step to trace.txt in the data folder (diagnostics).
    Trace = false,
}
