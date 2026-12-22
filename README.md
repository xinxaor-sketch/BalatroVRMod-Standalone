# Balatro in VR

This fork is for the implementation of hand tracking for meta quest 3(s):
I use chatgpt to try to understand how godot work and help with the code.


-New hand model made with blender (just some little modifications of the default godot hand model)

-pinch & grab with your fingers

-possibility to aim a joker and take it (like the glove in hl:alyx)

-change and add some animations

-change the reroll machine

-change the overlay to better fit the hand tracking

-add some QOL things : Number of hands played per type added to the board, the name of the last tarot/planet card played is displayed. You can now see the bosses you previously beat in your run (up to 12) and your voucher on the board.

-For performance reasons, planets had their geometry and maximum magnification reduced (which made the game unplayable with a large number of large planets)


-begin the game in passtrough (or dark mode if passtrough not available). I make that because the game is laggy in the casino.


--

Play [Balatro](https://www.playbalatro.com/) in virtual reality, standalone on a Meta Quest. Balatro runs on the headset itself (the **Balatro VR Host** app, built from your own copy of the game); a small mod (**BalatroVRBridge**) sends the whole game to a VR client built with Godot, which shows it around you in a virtual casino:

- your cards in your hand – grab them, play them on the stake chip, throw them over your shoulder to discard
- jokers as 3D models on the table, booster packs to tear open, a reroll machine with a lever
- a shop counter where you grab what you buy, a real Wheel of Fortune, boss blinds that change the room
- a score tower and chip mountains that grow with your run
- the casino table as the main menu, Solatro – a solo card game on the table – and VR achievements


Watch the Showcase Trailer here: https://youtu.be/jdWvll1mY_0 (from alextreumer)

You need your own copy of Balatro: **no game files are included** in this repository or in the release APKs. You pick your own `Balatro.exe` on the headset, and the Host app prepares the game there. Fan project, not affiliated with LocalThunk or Playstack.

## Install

You need a **Meta Quest 3 / 3S** in developer mode, a computer to copy the files, and **Balatro** from Steam (`Balatro.exe`, version 1.0.1o).

1. Download `BalatroVRHost-generic.apk` and `BalatroInVR-Quest.apk` from [Releases](https://github.com/xinxaor-sketch/BalatroVRMod-Standalone/releases).
2. Install both with SideQuest (or `adb install`).
3. Copy your `Balatro.exe` to the headset's `Download` folder.
4. On the headset, open **Balatro VR Host** (Unknown sources) and choose `Balatro.exe`. The game starts and opens **Balatro in VR**.

You only need to choose the file once.

If you can't select the file, copy it to `Android/data/io.github.balaurent.balatrovr.host/files/` and reopen the app.

**[INSTALL.md](INSTALL.md) has every step in detail** (exact SDK packages, where the settings go, updating, troubleshooting).

## Build it yourself

- `client/` – the Godot 4.8 VR client (see `client/README.md` for all controls and features)
- `BalatroMod/` – the Balatro mod, injected into the host app by `quest/host/build_host.py`
- `quest/` – build scripts for the two Quest apps
- `Docs/` – the protocol between mod and client, architecture notes

Everything is built with the scripts in `quest/` (details in `INSTALL.md`): Godot 4.8, JDK 17, the Android SDK and `adb` are required.

1. `quest/fetch_deps.sh` – Godot Android export templates, OpenXR vendors plugin, signing keystore (once).
2. `quest/build_client.sh [--install]` – exports the VR client to `Release/BalatroInVR-Quest.apk`.
3. `python3 quest/host/build_host.py --generic [--install]` – builds `Release/BalatroVRHost-generic.apk`, which contains no game files and can be shared.
   With `--balatro <path>/Balatro.exe` instead, it builds `Release/BalatroVRHost.apk` with your game inside: **never share that one**.

Before building the client, open Godot and go to Project → Project Settings → XR → OpenXR:
- set the environment blend mode to Alpha;
- under Extensions, enable all hand tracking options except "Hand Tracking Controller Data Source";
- under Meta, enable Passthrough and all hand tracking options.


For development, set `TEST_TOOLS := true` in `client/scripts/main.gd` (joker gallery and boss preview in the VR menu) and `TEST_MONEY = true` in `BalatroVRBridge.lua` (money and test buttons in Balatro).

Running Godot without a headset (scripts, imports, test renders): always pass `--xr-mode off`, otherwise OpenXR fails and Godot shows a "headset missing" message that blocks the run, e.g. `godot --headless --xr-mode off --path client -s res://tools/shrink_ai_models.gd -- ...`. Without `--headless` it opens a non-VR camera view for a quick look.

### Reporting bugs

Open an [issue] (https://github.com/xinxaor-sketch/BalatroVRMod-Standalone/issues) and attach, if you can:

- the log lines from the headset: `adb logcat -s godot SDL/APP BalatroVRHost` (the mod's lines start with `[BalatroVR]`), and your headset model

## License

GPL-3.0 – see [LICENSE](LICENSE). Balatro and its art belong to LocalThunk and Playstack and are not covered by this license.

By [Under the VRadar](https://www.youtube.com/@UnderTheVRadar).
