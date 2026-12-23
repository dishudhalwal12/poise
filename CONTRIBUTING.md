# Contributing to Poise

Thanks for looking. This file says how the project is put together so
your first change doesn't break the parts that are easy to break.

## Setting up

Follow the build section in the README. The short version:

```bash
rustup target add aarch64-linux-android
npm install
npm run build                        # frontend typecheck + bundle
cargo check --manifest-path src-tauri/Cargo.toml
npm run tauri android build --apk --debug --target aarch64
```

CI runs the same checks on every push and pull request to `main`
(`.github/workflows/ci.yml`): frontend build, Rust check, and a debug
APK build. If CI is red, fix it before asking for a review.

## Ground rules that matter here

- **Keep commits small and say why.** One change per commit where you
  can. The history in this repo is a sequence of gates; please keep it
  readable that way.
- **Never commit secrets or binaries.** Keystores, `keystore.properties`
  and APKs are gitignored. If `git status` shows any of them, stop.
- **Don't fake a verification.** If you changed the overlay, the camera
  handoff, or anything native, say which device or emulator you ran it
  on. "Works on my emulator" is a finding. "Should work" is a guess,
  label it as one.
- **Pinterest means the official API.** No scraping, no hidden
  endpoints, no cookies. If a board can't be read through the
  documented API, the app should say so plainly.
- **No in-app camera.** The stock camera is reached by intent, and the
  reference floats over it as a native Android window. Please don't
  replace either half with a preview inside Poise.

## Pull requests

Open against `main`, keep the description concrete (what changed, what
you ran, what you saw), and add screenshots for anything visual. For
native changes, paste the relevant logcat lines instead of summarising
them from memory.

## Reporting bugs

Include the device and Android version, the Poise version from Settings,
and `adb logcat` output around the failure. Overlay problems are much
easier to think about with the window flags and dimensions in hand;
the Settings screen shows the last diagnostics we recorded.
