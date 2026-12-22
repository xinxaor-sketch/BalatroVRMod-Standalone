# Balatro in VR – Installation Guide (Meta Quest, standalone)

You need: a **Meta Quest 3 / 3S** in developer mode, a computer to copy the files once, and your own copy of **Balatro** from Steam (`Balatro.exe`, version 1.0.1o). No game files are included.

Everything runs on the headset, no PC while playing. Two apps are installed:

- **Balatro VR Host** – prepares your own copy of Balatro on the headset, adds the VR mod and runs the game in the background.
- **Balatro in VR** – the VR client that shows the game around you.

## Step 1: Prepare the headset (once)

1. Enable **developer mode** for your Quest: in the Meta Horizon phone app → Devices → your headset → Developer Mode (needs a free Meta developer account/organisation).
2. Connect the Quest to the computer with a USB-C cable, put it on and accept **Allow USB debugging** (tick "Always allow").
3. On the computer, `adb devices` must list the headset as `device` (not `unauthorized`).

## Step 2: Install the two apps

Download `BalatroVRHost-generic.apk` and `BalatroInVR-Quest.apk` from [Releases](https://github.com/xinxaor-sketch/BalatroVRMod-Standalone/releases), then install both with SideQuest, or with adb:

```
adb install -r BalatroInVR-Quest.apk
adb install -r BalatroVRHost-generic.apk
```

If you built the Host yourself before, Android may refuse the update because the signing key differs. Uninstalling the old app **erases your Balatro progress on the headset**.

## Step 3: Copy your Balatro.exe to the headset

On your PC, find it with Steam → right-click Balatro → Manage → Browse local files. Copy `Balatro.exe` to the headset's `Download` folder (file explorer over USB, SideQuest, or `adb push "<path>/Balatro.exe" /sdcard/Download/`).

## Step 4: Import the game

1. In the app library choose **Unknown sources** and open **Balatro VR Host**.
2. Press **Choisir Balatro.exe** and select the file in `Download`.
3. Wait while the game is prepared. You only do this once.

If you can't select the file, copy it to `Android/data/io.github.balaurent.balatrovr.host/files/` and reopen the app.

## Step 5: Play

1. Put on the headset and turn on both controllers (the VR app refuses to start without them).
2. After the import the game starts by itself. Next time, choose **Unknown sources** and open **Balatro VR Host**.
3. Balatro starts in the background and brings up **Balatro in VR** by itself. After a few seconds the game appears around you, with the card table in the middle of the casino.
4. Sitting somewhere else? Press **Recenter** in the VR menu (≡): the table and the room come to you.
5. Tap the Host icon again at any time to come back to the VR app. When you close the VR app, Balatro quits by itself after 30 seconds.

Balatro starts with a fresh profile on the headset (your PC save is not copied).

---

## Your first steps in VR

- A small hint above the game table points to **How To Play**. Press the **X button** on the left controller (left-handed: **A** on the right one) or the **≡ button** and choose **How To Play**.
- This button also opens the VR menu: adjust the layout, sitting/standing, background, sound, floor height, your **Achievements** and more.
- In VR the casino table is the main menu: slap the red **PLAY** buzzer to start, or try **SOLATRO**, the solo card game.
- Use **Adjust VR Layout** to move everything to where you want it.

---

## If something does not work

| Problem | Solution |
|---|---|
| The VR app says "Waiting for Balatro …" | Open **Balatro VR Host** from the app library. |
| Nothing opens and the headset shows a "controllers required" dialog | Turn on the Touch controllers. |
| Everything is in strange places | In the VR menu (≡) open **Adjust VR Layout**, then press **Y** (left-handed: **B**). Everything returns to the default positions. |
| The import says the version is not supported | Only Balatro 1.0.1o works. |
| Anything else | `adb logcat -s godot SDL/APP BalatroVRHost`: the mod's lines start with `[BalatroVR]`. |

Your own joker figures go in `Android/data/io.github.balaurent.balatroinvr/files/Documents/custom_jokers` on the headset. Photos are saved in the headset's `Pictures/Balatro in VR` folder.

---

## Building from source (developers)

| Tool | Version | Notes |
|---|---|---|
| [Godot](https://godotengine.org/download/archive/4.7.2-stable/) | **4.8** exactly | the `godot` command must be on your PATH |
| JDK | **17** | e.g. `/usr/lib/jvm/java-17-openjdk` (newer JDKs break the Android builds) |
| Android SDK | platform-tools, `platforms;android-34` and `android-36`, a recent `build-tools`, **`ndk;25.2.9519653`** | install with `sdkmanager`, e.g. `sdkmanager "platform-tools" "platforms;android-34" "platforms;android-36" "build-tools;35.0.0" "ndk;25.2.9519653"`; if a build asks for another component, install that one too |
| `git`, `python3`, `curl`, `unzip`, `keytool`, `apksigner`, `adb` | any | `keytool` comes with the JDK, `apksigner` with the build-tools |

Tell Godot where the SDK and JDK are. Close Godot, then in `~/.config/godot/editor_settings-4.7.tres` (Linux; on Windows `%APPDATA%\Godot\editor_settings-4.7.tres`) set:

```
export/android/android_sdk_path = "/path/to/android-sdk"
export/android/java_sdk_path = "/usr/lib/jvm/java-17-openjdk"
```

(or set the same two fields in the Godot editor: Editor → Editor Settings → Export → Android). Before building the host, `export JAVA_HOME=/path/to/jdk-17` (the script also finds `/usr/lib/jvm/java-17-openjdk[-amd64]` by itself) and, if the SDK is not at `/opt/android-sdk`, `export ANDROID_HOME=/path/to/android-sdk`.

Before building the client, open Godot and go to Project → Project Settings → XR → OpenXR:

- set the environment blend mode to Alpha;
- under Extensions, enable all hand tracking options except "Hand Tracking Controller Data Source";
- under Meta, enable Passthrough and all hand tracking options.

Then, from the repository root:

```
quest/fetch_deps.sh
quest/build_client.sh
python3 quest/host/build_host.py --generic
```

- `fetch_deps.sh` downloads the Android export templates and the OpenXR vendors plugin, and creates a signing keystore at `~/.local/share/godot/keystores/debug.keystore` (or `$BALATRO_VR_KEYSTORE`). Back it up: updates must be signed with the same key.
- `build_client.sh` → `Release/BalatroInVR-Quest.apk`.
- `build_host.py --generic` → `Release/BalatroVRHost-generic.apk`, with no game files. Add `--install` to either build command to install directly.
- With `--balatro "<path>/Balatro.exe"` instead of `--generic`, it builds `Release/BalatroVRHost.apk` with your game inside. **Never share that file.**

The scripts are written for Linux. On Windows, build inside WSL2 (Ubuntu), without `--install`, then install the APKs from Windows with adb. Native Windows is not supported yet.
