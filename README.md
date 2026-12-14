# PoppyMP — Poppy Playtime Multiplayer (Public Alpha 1.0.0)

A co-op multiplayer mod for **Poppy Playtime** on PC (Steam), Chapters 1 to 5.
Play the chapters together with your friends: you see each other as a Hazmat worker,
and doors, puzzles, power, items, keys, levers, elevators and chases are shared.

> **Alpha:** this is an early public version. Things will break. Please report bugs
> (see [Reporting bugs](#reporting-bugs)) — that is how the mod gets finished.

## Download

Get **`PoppyMP-public-alpha-1.0.0.zip`** from the [Releases](../../releases) page.
Do not download the source code unless you want to build it yourself.

## Install

1. Close Poppy Playtime.
2. Extract the zip anywhere (keep `PoppyMP.exe` and the `Model` folder together).
3. Run `PoppyMP.exe` and choose **1) Install / update everything**.
   It finds every chapter you own on Steam and installs UE4SS, the mod and the player model.
   - If something fails: close the game and try again. If it keeps failing,
     right-click `PoppyMP.exe` > *Run as administrator*.
4. Everyone who plays needs the same version of PoppyMP.

To remove it: run `PoppyMP.exe` and choose **5) Uninstall**.

## Play

1. Open Poppy Playtime (any chapter) and stay in the main menu.
2. Press **F1** to open the multiplayer menu.
   - **Host:** type a room name (and a code if you want it private) > **CREATE ROOM**.
     The first time, click *Allow* in the Windows Firewall.
   - **Friends:** the room shows up in **ROOMS FOUND**. Click it (type the code if it is
     private) > **JOIN SELECTED ROOM**.
   - When everyone is in the room, the host presses **NEW GAME** or **CONTINUE** in the mod menu
     (or just clicks in the game's own menu: the same click happens for everyone).
3. **Over the internet:** keep Steam open. Rooms show up for anyone with PoppyMP (marked "Steam"),
   no VPN and no port forwarding. In **INVITE A STEAM FRIEND**, click your friend: they get the
   invite in the Steam chat. Without Steam, use the same network / Radmin VPN, or **JOIN BY IP**.

| Key | What it does |
| --- | --- |
| F1 | Multiplayer menu |
| TAB (hold) | Who is in the room and where |
| F5 | Call your friend |
| F9 | Mark the spot you are looking at |
| F8 | Write the status to the log |

Caught in a chase? You watch your friend for a few seconds and then you are back in the chase,
next to them (arrows ← → switch who you watch).

## What is shared

- Your friends appear as a Hazmat worker with their name and distance above them, with the GrabPack,
  launched hands and cables.
- Doors, gates, elevators, platforms, levers, puzzles, power, items and keys are the same for everyone.
- Story progress and cutscenes stay in step; whoever dies comes back next to a friend;
  whoever falls behind is brought along when someone passes a checkpoint.

## Settings

`config.lua` is in each chapter's `Binaries\Win64\ue4ss\Mods\PoppyMP\Scripts` folder
(the installer never overwrites it):

- `Language = "en"` — `"pt"` for Portuguese
- `ChaseReviveSeconds = 8` — seconds you watch after being caught in a chase (`0` = until the chase ends)
- `GameGrabpack = true` — Chapters 1/2: your friend's GrabPack made of the game's own pieces

## Reporting bugs

1. Play until the bug happens, then **close the game**.
2. Open a [new issue](../../issues/new/choose) and attach **`mod.log` from every player**:
   `C:\Users\<you>\AppData\Local\PoppyMP\mod.log`
3. Say the chapter, what you did and what happened on each PC.

Do not open the game again before copying `mod.log`: it is overwritten every time the game starts.
(The log is currently written in Portuguese — that is fine, it is read by the developer.)

## Building from source

See [BUILDING.md](BUILDING.md).

## Credits and legal

PoppyMP is a fan-made mod. It is **not** affiliated with or endorsed by Mob Entertainment.
Poppy Playtime and its assets belong to Mob Entertainment. See [NOTICE.md](NOTICE.md).
The mod's own code is under the [MIT License](LICENSE).
