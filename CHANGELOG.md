# Changelog

All notable changes to Poise are recorded here, following
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versions follow
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.1.0] - 2026-12-23

First shared build. This is the Gate 0A + Phase 3 + release milestone:
the overlay proof of concept, the local-only app, and a signed release
APK, all verified on the API 35 emulator.

### Added

- Native Android overlay: bounded `TYPE_APPLICATION_OVERLAY` window owned
  by a `specialUse` foreground service, with drag, pinch-to-scale,
  opacity slider (default 50%), lock, hide/show, reset and close.
  Initial height capped at 52% of screen height so camera controls stay
  outside the window.
- Still-image camera handoff via
  `android.media.action.STILL_IMAGE_CAMERA`, after the overlay attaches.
- Local library: multi-image import from the system picker (and sharesheet
  intake for `ACTION_SEND`/`ACTION_SEND_MULTIPLE`), SHA-256 dedup,
  app-private copies with thumbnails, SQLite persistence for every
  `PhotoItem` and the overlay opacity preference.
- Swipe feed with reject / wishlist / recreate, button equivalents,
  Undo toast, shuffled deck that persists across restarts.
- Wishlist grid and detail screen, import/library tab, settings
  (overlay permission, default opacity, restore rejected, clear library,
  diagnostics).
- UI built to match `inspiration.webp`: colours and geometry sampled
  pixel by pixel (`DESIGN_TOKENS.md`), verified with side-by-side
  emulator screenshots (`UI_DIFF_REPORT.md`, `screenshots/`).
- Signed release APK (6.5 MB, arm64 only) with R8 keeps for the Tauri
  reflection bridge (`RELEASE_REPORT.md`).

### Known limitations

- Physical Galaxy S23 verification is still pending (Gate 0B in
  `GATE0_REPORT.md`). All current verification is on the AOSP emulator.
- Pinterest board import is not implemented yet. It will use the
  official Pinterest API with OAuth; shared Pinterest links currently
  explain that instead of importing.
- Pinch-to-scale needs a manual two-finger test on hardware.
