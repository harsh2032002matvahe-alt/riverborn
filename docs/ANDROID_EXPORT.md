# Exporting Riverborn to an Android APK (Godot 4.3+)

This project ships with a preconfigured [`export_presets.cfg`](../export_presets.cfg) targeting:
- **Orientation:** Portrait (`720×1280` logical, `canvas_items` + `expand`)
- **Architecture:** `arm64-v8a`
- **Min / Target SDK:** `21` / `34` (Godot 4.3 prebuilt template default; overrides require Gradle build)
- **Texture Import:** `textures/vram_compression/import_etc2_astc=true`
- **Permissions:** None requested (`internet=false`) for true offline play in the prototype.

## Prerequisites

1. **Godot 4.3+** (Standard build, no .NET required).
2. **Export Templates:** In Godot, open `Editor → Manage Export Templates… → Download and Install`.
3. **OpenJDK 17** (required for Android signing & Gradle/APK tooling).
4. **Android SDK Command-Line Tools** (via Android Studio or standalone `sdkmanager`), with:
   - `platform-tools`
   - `build-tools;34.0.0`
   - `platforms;android-34`

In Godot, set paths under **Editor → Editor Settings → Export → Android**:
- `Android SDK Path`: e.g. `~/Android/Sdk`
- `Java SDK Path`: path to OpenJDK 17

## Option A — Export via Godot Editor UI

1. Launch Godot 4 and click **Import**, selecting `riverborn/project.godot`.
2. Open **Project → Export…** and select the **Android** preset.
3. For a quick installable **Debug APK**:
   - Keep **Export With Debug** checked.
   - Click **Export Project…** → save as `build/riverborn-debug.apk`.
4. For a **Release APK** (sideload or Play Store internal test):
   - Generate a keystore once:
     ```bash
     keytool -v -genkey -keystore riverborn-release.keystore \
       -alias riverborn -keyalg RSA -keysize 2048 -validity 10000
     ```
   - Fill `Keystore → Release`, `Release User`, and `Release Password` in the Android export preset (do **not** commit the keystore to git).
   - Uncheck **Export With Debug** and export to `build/riverborn-release.apk`.

## Option B — Headless CLI Export

```bash
mkdir -p build
godot4 --headless --path . --export-debug "Android" build/riverborn-debug.apk
```

## Installing on a Device

```bash
adb install -r build/riverborn-debug.apk
```

## When Adding Optional Rewarded Ads Later

Only when integrating a real SDK (such as the Poing Godot AdMob plugin):
1. Enable `permissions/internet=true` and `permissions/access_network_state=true` in `export_presets.cfg`.
2. Turn on `gradle_build/use_gradle_build=true` and install the Android Build Template (`Project → Install Android Build Template…`).
3. Replace `_run_mock_ad()` in [`scripts/autoload/ad_service.gd`](../scripts/autoload/ad_service.gd) with the rewarded-ad callback.
4. Keep gameplay 100% playable offline when no ad is available or requested.
