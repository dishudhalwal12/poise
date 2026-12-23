# Poise — Release APK Report (Gate 3 prep)

**Deliverable:** `/Users/dishu/Downloads/Poise-release-arm64.apk`
(copy of `src-tauri/gen/android/app/build/outputs/apk/universal/release/app-universal-release.apk`)

- **Size:** 6,597,223 bytes (6.6 MB) — down from the 253 MB debug APK
- **SHA-256:** `96ec15090e25d65205bbf0ae373a708230414bc0f5f0f7f5ed79e9617e9cd7aa`
- **ABI:** `arm64-v8a` only (`native-code: 'arm64-v8a'`; release build was
  `--target aarch64` only, no armv7/x86/x86_64 bundled)
- **Package:** `com.poise.app` v0.1.0 (versionCode 1000, minSdk 24, targetSdk 37)
- **Signature:** `apksigner verify` ✅ V2 signer
  `CN=Poise, OU=Poise, O=Poise, L=Unknown, ST=Unknown, C=US`,
  cert SHA-256 `aedefb5a2d5ad4dfa458ed28da219e5f79f213bf74d2e0bca9247c49c8904a54`

## How it was shrunk

- **Cargo `[profile.release]`:** `strip=true`, `opt-level="s"`, `lto=true`,
  `codegen-units=1`, `panic="abort"` (was `opt-level=3`).
- **Gradle R8:** `isMinifyEnabled=true`, `isShrinkResources=true` on the
  release build type, with explicit keeps in `app/proguard-rules.pro` for
  `app.tauri.**`, `com.poise.app.**`, `app.tauri.poise.**` (plugin,
  `@Command`/`@ActivityCallback`/`@InvokeArg` reflection), the
  `OverlayService`, JNI natives, WebView JS interfaces, and Jackson
  databind. R8 mapping confirms `app.tauri.poise.OverlayService` etc. are
  kept unobfuscated.
- **Assets were already small:** onboarding JPEGs 31–41 KB, icons ~200 KB
  total — no multi-MB payloads in `src/`/`public/`.

### Largest entries in the APK (`unzip -l`, uncompressed sizes)

| Entry | Bytes |
|---|---|
| `lib/arm64-v8a/libtauri_app_lib.so` | 4,588,016 |
| `classes.dex` | 2,387,908 |
| `resources.arsc` | 543,880 |
| `kotlin/kotlin.kotlin_builtins` | 29,399 |
| `res/as.png` (new launcher icon) | 26,366 |
| `res/Lf.png` | 18,967 |
| `META-INF/FastDoubleParser-LICENSE` | 11,358 |
| `META-INF/androidx/lifecycle/lifecycle-common/LICENSE.txt` | 10,175 |
| `META-INF/androidx/annotation/annotation/LICENSE.txt` | 10,175 |
| `AndroidManifest.xml` | 9,044 |
| **Total uncompressed** | **8,140,696** (683 files; APK file is 6,597,223 bytes compressed) |

## Signing (secrets never in git)

- **Keystore (back this up!):** `~/.android/poise-release.jks`
  (RSA-2048, validity 10,000 days, alias `poise-release`)
- **Credentials backup:** `~/.android/poise-release-keystore.properties`
  (chmod 600, outside the repo)
- **Build wiring:** `src-tauri/gen/android/keystore.properties`
  (gitignored — verified with `git check-ignore` and `git ls-files`:
  zero `.jks`/`.keystore`/`keystore.properties`/`.apk` tracked),
  read by `signingConfigs.release` in `app/build.gradle.kts` only when
  present (a clone without it builds unsigned rather than failing).
- Root `.gitignore` now also ignores `*.jks`, `*.keystore`,
  `keystore.properties`, `*.apk`.

⚠️ **Losing `~/.android/poise-release.jks` means future updates cannot be
signed with the same key** and installs would require uninstalling first.
Copy it (and the properties backup) somewhere safe, e.g. a password manager.

## Release-build verification on `poise_api35` (Gate 3 rule)

Debug build uninstalled, signed release installed (`adb install`, Success). The published asset was built by CI from tag `v0.1.0` with the same keystore (certificate digest above), downloaded, re-verified with `apksigner`, installed over the local release build on the emulator and launched cleanly. A local pre-tag build of the same code (`b5e6c44c…`) differs only in zip timestamps:

1. **Launches cleanly** — `am start` Complete, no FATAL/AndroidRuntime
   reflection crash in logcat (R8 keeps worked).
2. **Picker imports into SQLite + renders Feed/Wishlist** — two photos
   imported via the system picker; Feed shows `Pose 1 / 2`, `2 poses left`;
   swipe-right wishlists Pose #1; Wishlist tab shows it saved. (DB rows
   can't be pulled via `run-as` on a non-debuggable release build — verified
   through the UI instead.)
3. **Recreate → bounded overlay + native camera** — tap Recreate:
   `CameraActivity` foreground, overlay window
   `(71,480)(937×1076)` = 44.8% of screen height (≤52% cap), `Pose 2 / 2`
   badge visible. Controls re-verified on release: opacity slider
   50%→91%, drag moves window, Lock blocks drag (purple Unlock state) /
   Unlock restores, Hide shrinks window to 157px / Show restores, Close
   removes window + foreground service.

Build command for future releases (same keystore):
`npx tauri android build --apk --target aarch64`
