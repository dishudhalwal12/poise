<p align="center">
  <img src="assets/logo.png" width="112" alt="Poise logo">
</p>

<h1 align="center">Poise</h1>

<p align="center">Find a pose. Super-like it. Line it up. Capture it.</p>

<p align="center">
  <a href="https://github.com/dishudhalwal12/poise/actions/workflows/ci.yml"><img src="https://github.com/dishudhalwal12/poise/actions/workflows/ci.yml/badge.svg" alt="CI status"></a>
  <a href="https://github.com/dishudhalwal12/poise/releases"><img src="https://img.shields.io/github/v/release/dishudhalwal12/poise" alt="Latest release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="License: MIT"></a>
</p>

<p align="center">
  <img src="screenshots/side_by_side_comparison.png" width="900" alt="Poise screens next to the design reference they were built from">
</p>

Poise is for that moment on a trip when someone finds a photo they want to recreate and everyone else is standing around holding phones. One person, usually whoever has the best camera, collects the inspiration shots, then works through them one at a time. Pick the pose, line the real scene up against it, take the photo with the stock camera.

The trick is in the second step. Poise puts your reference photo in a floating window over the phone's own camera app. You drag it around, pinch it bigger or smaller, fade it down until you can see the scene through it, then lock it in place and press the camera shutter like normal. Nothing about the camera changes. The overlay is a bounded native Android window, deliberately small, so the shutter, zoom and mode controls stay outside it and keep working.

Only one phone in the group needs Poise installed. Everyone else just sends photos.

## Download

Grab the current build from [Releases](https://github.com/dishudhalwal12/poise/releases/latest). The APK is about 6.6 MB, arm64 only (Galaxy S23 class hardware and newer), and signed with the project's own release key, so later builds update in place.

To install it:

1. Copy the APK to the phone and open it. Android will ask you to allow installs from that source the first time. That's normal for anything outside the Play Store.
2. Open Poise, add some photos, and when it asks for **Display over other apps**, turn it on for Poise. iOS cannot do this overlay trick, so this is Android only by necessity, not by preference.

## How a session goes

1. Add photos from the gallery, or share them straight into Poise from another app's share sheet. Copies land in the app's own storage, with thumbnails for the feed and a full-size copy kept for the overlay.
2. Swipe left to reject, right to save to the Wishlist, up to recreate that pose right now. The three buttons under the card do the same things if swiping isn't your thing. Changed your mind? There's an Undo toast for a few seconds.
3. Swipe up and the camera opens with your reference floating over the preview. Drag, pinch, adjust opacity, lock it, hide it if you need the controls it covers. Close it from the pill when you're done.

Rejected poses stay rejected across restarts. You can bring them back from Settings if you were hasty.

## Building it yourself

You need Node 22, Rust, JDK 17, and the Android SDK (platform 37, build-tools 37, NDK 28.x). On this project's Mac those live under Homebrew's command-line tools, so the environment looks like this. Adjust paths if your SDK lives somewhere else.

```bash
export ANDROID_HOME=/opt/homebrew/share/android-commandlinetools
export ANDROID_SDK_ROOT=$ANDROID_HOME
export NDK_HOME=$ANDROID_HOME/ndk/28.2.13676358
export PATH=$ANDROID_HOME/platform-tools:$PATH

rustup target add aarch64-linux-android
npm install
```

The generated Android project is committed, so there's no init step. A debug build (what you want for tinkering, it installs over the release only after uninstalling because the signing keys differ) is:

```bash
npm run tauri android build --apk --debug --target aarch64
```

For the signed release build, drop a `keystore.properties` next to `src-tauri/gen/android/` and the Gradle config will pick it up. `RELEASE_REPORT.md` explains the setup and why the keystore itself must stay out of git.

Run the frontend on its own with `npm run dev`, and check the Rust side with `cargo check --manifest-path src-tauri/Cargo.toml`.

For iOS, the same Tauri commands run against a Swift plugin
(`plugins/tauri-plugin-poise/ios/`). On a Mac with Xcode, a simulator
build needs no signing identity:

```bash
rustup target add aarch64-apple-ios aarch64-apple-ios-sim
npx tauri ios init --ci   # once; the generated project is committed
npx tauri ios build --target aarch64-sim --debug
```

The iOS side covers the picker, previews and the SQLite library. The
overlay and camera handoff stay Android-only because iOS has no system
overlay API. A physical iPhone build additionally needs a signing team
set in Xcode (or `APPLE_DEVELOPMENT_TEAM`) and Developer Mode enabled
on the phone.

## Where things live

```
src/                        React UI (feed, wishlist, import, settings)
src/styles/tokens.css       Colours and geometry sampled from the design reference
plugins/tauri-plugin-poise/ Rust commands + Kotlin plugin (picker, SQLite, overlay, camera)
src-tauri/                  Tauri app; gen/android is the generated Android project
screenshots/                Side-by-side comparison composite + overlay capture
                            (per-screen captures are local QA artifacts, gitignored)
DESIGN_TOKENS.md            Where every colour and radius came from, pixel by pixel
GATE0_REPORT.md             Overlay proof-of-concept results (emulator + deferred S23 checks)
UI_DIFF_REPORT.md           Visual comparison notes and remaining differences
RELEASE_REPORT.md           Release APK size, signing, and verification results
```

## Stack

Tauri 2 with a React and TypeScript frontend. Android work lives in a small Kotlin plugin next to the Rust commands that expose it to the web layer. The library is a SQLite database through the framework's `SQLiteOpenHelper`, no server, no account, no sync. The overlay is a `TYPE_APPLICATION_OVERLAY` window owned by a `specialUse` foreground service, and the camera is always the stock app reached through `android.media.action.STILL_IMAGE_CAMERA`.

## Status

This is a working pre-1.0 build, `0.1.0`. Done so far:

- [x] Native overlay proof of concept, verified on the API 35 emulator (`GATE0_REPORT.md`)
- [x] Local library, swipe feed, wishlist, sharesheet intake, SQLite persistence
- [x] Signed 6.5 MB release APK, verified on the emulator after installing release (not just debug)
- [x] iOS simulator launch. The app builds with `tauri ios` and runs on the iPhone 18 Pro Max simulator (iOS 27.3); picker, SQLite and previews are implemented in Swift, overlay and camera handoff report Android-only on iOS
- [ ] Physical Galaxy S23 pass. The emulator uses AOSP Camera; Samsung Camera behaviour, One UI version and the exact resolved component still need a real device (`GATE0_REPORT.md` Gate 0B)
- [ ] Pinch-to-scale on real hardware. Drag and the other overlay controls are verified; automated multi-touch input is blocked on the emulator, so pinch still needs a two-finger test on a phone
- [ ] Pinterest board import. When it lands it will use Pinterest's official API with OAuth sign-in. There will be no scraping, and a shared Pinterest link today just gets a polite explanation

The short version: everything local works today. The Pinterest import and the S23 sign-off are the remaining milestones before calling it 1.0.

## Testing on an emulator

The project was developed against an ARM64 emulator. To recreate it:

```bash
sdkmanager "emulator" "system-images;android-35;google_apis;arm64-v8a"
avdmanager create avd -n poise_api35 -k "system-images;android-35;google_apis;arm64-v8a" -d pixel_6
emulator -avd poise_api35
adb install -r path/to/Poise-release-arm64.apk
```

`GATE0_REPORT.md`, `UI_DIFF_REPORT.md` and `RELEASE_REPORT.md` record what was actually run and what passed, including the failures we hit on the way (a bounds-decode bug, Android 11 package-visibility hiding the camera handler, an overlay that survived permission revocation until we added an AppOps watcher). They are worth reading if you plan to touch the overlay code.

## License

MIT. See [LICENSE](LICENSE).
