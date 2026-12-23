# Poise — Gate 0 Report

**Scope:** Gate 0 only (native Android overlay proof of concept, PRD.md §11/§16).
No Pinterest, feed, Wishlist, SQLite, Sharesheet, or iOS work was built.

Split as requested:

- **Gate 0A — Build & Emulator Check:** verified below on a locally created
  ARM64 emulator.
- **Gate 0B — Physical S23 Check:** `PENDING (no physical S23 connected)`.
  Nothing in 0B is claimed as passed.

---

## Gate 0A — Build & Emulator Check

### Build output (verified)

- **APK (exact path):**
  `/Users/dishu/Downloads/Poise/src-tauri/gen/android/app/build/outputs/apk/universal/debug/app-universal-debug.apk`
- Build command (exit 0):
  `npx tauri android build --apk --debug --target aarch64`
- Size: 253 MB (debug). SHA-256:
  `feae6f9aafdc3cfdec17cbb53878f87b9868e36be6e8cf2a9d8f9fb78d322ab9`
- `aapt dump badging`: `package: name='com.poise.app' versionCode='1000' versionName='0.1.0'`,
  `sdkVersion:'24'`, `targetSdkVersion:'37'`, `application-label:'Poise'`,
  `native-code: 'arm64-v8a'` (only ARM64 native lib in the APK, despite the
  `universal` filename Tauri assigns to a single-target build).
- Installs/launches on the emulator via `adb install -r` + `am start`
  (`LaunchState: COLD`, `TotalTime: ~719–977ms`, no crash).

### Tool / SDK versions (verified on this Mac)

| Tool | Version / location |
|---|---|
| macOS | `arm64` (`uname -m`), macOS 27.4 (26D5036g) |
| Node / npm | v22.24.0 / 10.9.9 (pnpm not used, per approval) |
| Rust | rustc/cargo 1.100.1, rustup 1.29.4, stable `aarch64-apple-darwin` |
| Rust Android target | `aarch64-linux-android` added (only Android target built for) |
| Tauri CLI | 2.13.1 (`@tauri-apps/cli` ^2, via npm scaffold) |
| Java | OpenJDK 17.0.21.1 (Homebrew), `JAVA_HOME=/opt/homebrew/opt/openjdk@17/...` |
| Android SDK root | `/opt/homebrew/share/android-commandlinetools` (Option A, Brew) |
| Platforms / build-tools | android-35, android-36, android-37.0 / build-tools 36.0.0, 37.0.0 |
| NDK | 28.2.13676358 (side-by-side), `NDK_HOME` wired in `~/.zshrc` |
| adb | 1.0.41 / platform-tools 37.0.3 |
| Emulator | 37.3.10.0; AVD `poise_api35`, `system-images;android-35;google_apis;arm64-v8a`, Pixel 6 profile, 1080×2400 |

`~/.zshrc` (Option A) now exports `ANDROID_HOME`, `ANDROID_SDK_ROOT`,
`NDK_HOME=$ANDROID_HOME/ndk/28.2.13676358`, and prepends `platform-tools` to
`PATH`. Android Studio was **not** installed (per approval).

### Emulator (verified)

- `adb shell getprop ro.product.cpu.abi` → `arm64-v8a`
- `ro.build.version.release` → `15`, SDK → `35` (Android 15)
- `cmd package resolve-activity --brief -a android.media.action.STILL_IMAGE_CAMERA`
  → `com.android.camera2/com.android.camera.CameraActivity` (**AOSP emulator
  camera — this is not Samsung Camera; see 0B**)

### Manifest / service / window verification (from the built APK + `dumpsys`)

Merged manifest (`aapt2 dump xmltree`) contains:

- `app.tauri.poise.OverlayService`, `exported=false`,
  `foregroundServiceType=0x40000000` (= `specialUse`),
  `<property android:name="android.app.PROPERTY_SPECIAL_USE_FGS_SUBTYPE">`
  with the Poise pose-reference subtype text.
- Permissions: `SYSTEM_ALERT_WINDOW`, `FOREGROUND_SERVICE`,
  `FOREGROUND_SERVICE_SPECIAL_USE`, `POST_NOTIFICATIONS`.
- `<queries><intent><action android:name="android.media.action.STILL_IMAGE_CAMERA"/>`
  (see Bug 2).

Live `dumpsys window windows` for the Poise overlay (tall test image):

```
mAttrs={(206,480)(668x1644) gr=TOP START CENTER ty=APPLICATION_OVERLAY fmt=TRANSLUCENT
  fl=NOT_FOCUSABLE NOT_TOUCH_MODAL LAYOUT_IN_SCREEN HARDWARE_ACCELERATED
```

- Window type `2038` (`TYPE_APPLICATION_OVERLAY`), flags `0x1000128`
  = `FLAG_NOT_FOCUSABLE | FLAG_NOT_TOUCH_MODAL | FLAG_LAYOUT_IN_SCREEN`.
  **No `FLAG_NOT_TOUCHABLE`. Bounded window (668×1644 on 1080×2400), never
  `MATCH_PARENT`.**
- `LayoutParams.alpha = 1.0` always; user slider drives only
  `ImageView.alpha` (initial `0.5`). Both recorded in diagnostics.
- `dumpsys activity services`: `OverlayService … isForeground=true
  foregroundId=4101 types=0x40000000`, channel `poise_overlay`,
  `startForegroundCount=1`, `startCommandResult=2` (`START_NOT_STICKY`).

For a 1392×1856 (aspect 0.75) captured reference the same code produced
`(76,480)(927x1432)` — size tracks aspect ratio, centred, same flags.

### Flow results on emulator (screenshots + logcat + dumpsys captured)

| Gate 0A check | Result | Evidence |
|---|---|---|
| Minimal Poise screen opens | ✅ PASS | Screenshot; logcat `Tauri/Plugin: pluginId: poise, command: getLastDiagnostics/checkOverlayPermission` |
| Pick one local image via system picker, no storage permission | ✅ PASS | `PhotoPickerActivity` foregrounds; selection copied to `/data/user/0/com.poise.app/files/poise/reference.jpg` (e.g. 274,507 bytes, `1200×2666`, aspect 0.450; later 1392×1856 aspect 0.750). UI shows preview + dimensions/path. `run-as ls files/poise/` confirms app-private copy. |
| Downsample safely, preserve aspect | ✅ PASS (after fix, Bug 3) | Power-of-two sampling to ≤2048px longest edge; EXIF rotation applied. |
| `checkOverlayPermission` false → explanation + deep-link to `ACTION_MANAGE_OVERLAY_PERMISSION` for this package | ✅ PASS | Initial UI `NOT GRANTED`; tap opens `com.android.settings` “Display over other apps” → Poise row → “Allow display over other apps” switch → checked=true; `cmd appops get` → `SYSTEM_ALERT_WINDOW: allow`; Poise resume re-checks → `GRANTED` (diagnostics `overlayPermissionGranted: true`). |
| Start bounded overlay while Poise foregrounded, **before** camera | ✅ PASS | JS polls `getLastDiagnostics` until `overlayAttached=true`, then launches camera. Logcat sequence `startOverlaySession` → `getLastDiagnostics` → `launchStillImageCamera`. |
| Launch native still-image camera (`STILL_IMAGE_CAMERA`, emulator handler) | ✅ PASS (after fix, Bug 2) | `topResumedActivity=com.android.camera2/com.android.camera.CameraActivity`; logcat `Displayed com.android.camera2…CameraActivity … +198ms`. No `ACTION_IMAGE_CAPTURE`, no in-app camera. |
| Overlay visible over camera, multiple consecutive shots, no return to Poise | ✅ PASS (emulator camera) | Screenshot: translucent reference + pill over AOSP camera preview. Two shutter taps → `IMG_20261223_172227.jpg`, `IMG_20261223_172229.jpg` in MediaStore (`Pictures/` — AOSP camera2's emulator destination); pulled file is a valid 1392×1856 JPEG. Camera stayed foreground; overlay still attached afterwards. |
| Taps outside overlay reach camera (shutter/top bar) | ✅ PASS (emulator) | Camera onboarding NEXT button tap (y=2280, below window bottom 2124) advanced the camera UI; shutter tap at (540,2225) captured photos. Window bounds keep shutter/Options outside the overlay hit area. |
| Drag (single finger) | ✅ PASS | `dumpsys`: (206,480) → (362,244) → unlocked drag (264,342), exact swipe deltas. |
| Lock / Unlock | ✅ PASS | Locked drag: coordinates unchanged. Unlock: drag moves again. |
| Opacity slider 0–100%, default ~50% | ✅ PASS | Slider drag changed label 50% → 100% and image became fully opaque (screenshot); initial `imageAlpha=0.5`, `windowAlpha=1`. |
| Hide / Show (compact restore without restarting camera) | ✅ PASS | Hide: window height 1644 → 158 (pill only). Show: restored to 1644. |
| Reset (position/scale/opacity) | ✅ PASS | Tap Reset returned window to initial centred `(206,480)`, opacity 50%. |
| Pinch-to-scale | ⚠️ **NOT VERIFIED (automation blocked)** | Implemented with `ScaleGestureDetector`, aspect-preserved clamp (120dp…92% width). Automated MT `sendevent` is permission-denied for shell on this emulator (`sendevent: Permission denied`), so pinch still needs a manual GUI test (see instructions below). Code path is compiled into the APK but I am not claiming an on-device pass. |
| Close (remove views, stop service, release bitmap) | ✅ PASS | After Close tap: overlay window absent from `dumpsys window windows`, `OverlayService` absent from `dumpsys activity services`. |
| Revoked permission mid-session, no orphan | ✅ PASS (after fix, Bug 4) | `appops set … ignore` now tears down immediately (window + service gone, verified). Before the fix the window survived until Poise resumed — see Bug 4. Re-grant + restart session verified. |
| App restart / process death, no orphan | ✅ PASS | `am force-stop com.poise.app` with an active session over the camera: window gone, service gone, process gone. Relaunch shows `overlayAttached:false`, `serviceRunning:false`. |
| Rotation / re-centring | ⚠️ INCONCLUSIVE on emulator | AOSP `CameraActivity` locks portrait, so forced `user_rotation` did not rotate the display; window stayed correctly bounded throughout and restored cleanly. `Service.onConfigurationChanged` re-centres/clamps (code present) — needs manual rotation test (below / 0B). |

### Bugs found *by* emulator testing (all fixed + re-verified)

1. **Bounds-decode null bug:** first pick failed with
   `IllegalArgumentException: Could not open picked image` at
   `ImageUtils.copyAndDownsample(ImageUtils.kt:79)`. Cause: with
   `inJustDecodeBounds=true`, `decodeStream()` returns null *by design*
   while filling bounds; the elvis treated that as failure. Fixed to check
   stream-open separately. Re-pick then succeeded.
2. **Camera intent “No handler resolved”:** Poise's `resolveActivity()`
   returned null on Android 11+ package visibility (`AppsFilter … BLOCKED`
   in logcat; diagnostics `lastError: "No handler resolved for
   android.media.action.STILL_IMAGE_CAMERA"`) even though
   `cmd package resolve-activity` (shell) found the handler. Fixed by
   declaring `<queries>` for `STILL_IMAGE_CAMERA` in the plugin manifest,
   launching from the presenting activity with `FLAG_ACTIVITY_NEW_TASK`.
   Afterwards Poise successfully foregrounded the camera itself.
3. **Downsample threshold:** initial sampling allowed a 2666px longest edge
   (> 2048 target). Tightened to halve until longest edge ≤ 2048.
4. **Revocation orphan:** after `appops set SYSTEM_ALERT_WINDOW ignore`,
   the existing overlay window + service initially survived (system does
   not remove it); cleanup only happened on Poise resume. Fixed with an
   `AppOpsManager` `OnOpChangedListener` watcher in the service that
   tears down immediately on revocation. Re-test: window + service gone
   within seconds of revocation, no Poise resume needed.

Incident note: `create-tauri-app -f` deleted the untracked `PRD.md` during
scaffolding; it was restored byte-identical (45,683 bytes, blob
`1e579dbe…`) from the Orca checkpoint before any code work continued.

### What to run manually in your emulator (5 minutes)

1. Install the APK above, launch Poise.
2. **Pick local image** → choose any photo → confirm preview/path shows.
3. If needed, **Request overlay permission…** → toggle Poise on → back to Poise → status `GRANTED`.
4. **Show overlay + open native camera** → confirm overlay appears over the camera.
5. **Pinch** the reference with two fingers (the one automated-unverified item) — it should resize preserving aspect ratio; slider/Lock/Hide/Reset/Close are on the pill below the image.
6. Drag the reference, rotate the emulator (device rotation in the emulator toolbar) — overlay should re-centre/clamp, never stretch.
7. Tap the camera shutter (below the overlay) twice; confirm both shots land in Gallery; tap **Close** on the pill and confirm the overlay disappears.

---

## Gate 0B — Physical S23 Check — Deferred

**Status: `PENDING (no physical S23 connected)`** — no S23 was connected at
any point in this run (`adb devices` showed only the emulator), so none of
the following have been verified and none are claimed as passed:

| Check | Status |
|---|---|
| S23 Android / One UI version | `PENDING (no physical S23 connected)` |
| Samsung Camera version (`dumpsys package com.sec.android.app.camera \| grep versionName`) | `PENDING (no physical S23 connected)` |
| Resolved component for `android.media.action.STILL_IMAGE_CAMERA` on S23 | `PENDING (no physical S23 connected)` |
| Samsung Camera full UI opens (not a limited intent handler/mode), multi-shot without returning to Poise | `PENDING (no physical S23 connected)` |
| Overlay over Samsung Camera; shutter/zoom/ratio/top-bar touches reach Samsung Camera | `PENDING (no physical S23 connected)` |
| Captures saved to Gallery/DCIM on S23 | `PENDING (no physical S23 connected)` |
| Drag/pinch/opacity/lock/hide/reset/close over Samsung Camera | `PENDING (no physical S23 connected)` |
| Rotation/re-centring on S23 | `PENDING (no physical S23 connected)` |
| Restart + permission revocation/re-grant recovery on S23 | `PENDING (no physical S23 connected)` |

When the S23 is available: connect USB debugging, run
`adb shell getprop ro.product.cpu.abi` (expect `arm64-v8a`), install this
same APK, repeat the manual sequence above against Samsung Camera, capture
`adb logcat` (app + WindowManager/ActivityTaskManager) and the versions
above, and append the results to this file. **Gate 0 is not fully passed
until 0B passes** — per PRD, do not start the feed/store work before that.

---

## Files changed (Gate 0)

- `~/.zshrc` — Option A Android env exports (system file, not in repo).
- `package.json`, `package-lock.json`, `index.html`, `tsconfig*.json`,
  `vite.config.ts`, `public/`, `.gitignore`, `.vscode/` — Tauri 2 + React + TS scaffold (`npm`).
- `src/App.tsx`, `src/App.css`, `src/poise.ts` — minimal Gate 0 UI + typed
  bridge (`pickLocalImage`, `check/requestOverlayPermission`,
  `start/stopOverlaySession`, `launchStillImageCamera`, `getLastDiagnostics`).
  Opacity slider (default 50%), permission explanation + Settings deep-link,
  diagnostics JSON panel, resume re-check on window focus/visibility.
- `src-tauri/Cargo.toml`, `src-tauri/src/lib.rs`, `src-tauri/tauri.conf.json`
  (`Poise`, asset scope), `src-tauri/capabilities/default.json`
  (`poise:default`), `src-tauri/gen/android/**` (`tauri android init`,
  `com.poise.app`, compile/target SDK 37, app label “Poise”).
- `plugins/tauri-plugin-poise/` — local Tauri plugin:
  - `Cargo.toml`, `build.rs`, `src/lib.rs` — Rust commands proxied to Kotlin.
  - `permissions/**` — ACL allow-permissions for the seven commands + `default`.
  - `android/build.gradle.kts`, `settings.gradle`, `consumer-rules.pro` —
    library module (`app.tauri.poise`, compileSdk 36, minSdk 24).
  - `android/src/main/AndroidManifest.xml` — permissions, `<queries>`,
    `OverlayService` (`specialUse` + subtype property).
  - `…/PoisePlugin.kt` — picker (`ACTION_PICK_IMAGES` API 33+ /
    `ACTION_OPEN_DOCUMENT` fallback, ActivityCallback), permission flow,
    FGS start/stop, camera handoff, diagnostics, `onResume` revocation check.
  - `…/OverlayService.kt` — bounded `TYPE_APPLICATION_OVERLAY` window
    (`FLAG_NOT_FOCUSABLE|FLAG_NOT_TOUCH_MODAL|FLAG_LAYOUT_IN_SCREEN`,
    `LayoutParams.alpha=1.0`), drag + `ScaleGestureDetector` pinch
    (aspect-preserved), opacity seekbar (`ImageView.alpha`), Lock/Hide/Reset/
    Close pill, AppOps revocation watcher, rotation re-centre/clamp,
    `START_NOT_STICKY` cleanup, shared `OverlayDiagnostics`.
  - `…/ImageUtils.kt` — immediate app-private copy
    (`filesDir/poise/reference.jpg`), bounds-first downsampling (≤2048px),
    EXIF rotation, WebView preview data URL.
- `PRD.md` — restored unchanged (see incident note above).
- `GATE0_REPORT.md` — this file.

Known Gate 0 limitations (by design, not oversights): picked-image UI state
is in-memory only (the copied file persists; the selection is not restored
in the UI after activity recreation); `targetSdk 37` is the generated
Tauri template default (runs correctly on the API 35 emulator; FGS typed
`specialUse` handling covers API 34+ rules); debug APK is debug-signed and
~253 MB — release signing/sizing is Gate 3 work.
