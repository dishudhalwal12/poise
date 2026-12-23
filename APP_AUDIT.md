# Poise — Read-Only Codebase & Build Audit

Snapshot: branch `integration/ml-pose-matcher` @ `0cf3a50`, working tree clean.
`main` @ `fbc2bdc` untouched. This branch contains **two apps side by side**:
the Tauri app at the repo root, and Vishi's Flutter port in `poise_flutter/`
(+ `poise_client/`, `poise_server/`). Sections below audit both and say which is which.
No code was modified for this audit.

Status legend: **Verified** = exercised on emulator/device in this project ·
**Wired, Untested** = connected end-to-end in code, not exercised ·
**Stub / Placeholder** = cosmetic, fake, dead, or intentionally inert.

---

## 1. Git & Build Snapshot

Recent history (integration branch, newest first):

```
0cf3a50 fix(flutter): make the merged Flutter app buildable, persistent, UI-consistent
b2fcf4e Merge remote-tracking branch 'origin/feat/flutter-ml-skeleton' into integration/ml-pose-matcher
40fa982 feat: port poise UI to Flutter with live ML Kit skeleton painter, tilt leveler & green tick   (Vishi, orphan root-history branch)
bcaf2f6 Docs: iPhone 18 Pro Max simulator onboarding capture
f463a94 fix(release): keep WorkManager/Room/ML Kit classes under R8
e9132c4 Merge branch 'feat/ml-pose-matcher-tilt-leveler' into integration/ml-pose-matcher
90734d8 fix: remove opaque gray backdrop behind camera overlay photo   (Vishi)
fe7093a feat: add on-device ML pose matcher math, tilt leveler & ML Kit helpers   (Vishi)
fbc2bdc Docs: iPhone 18 Pro Max simulator onboarding capture          (= main HEAD)
794e1e5 iOS: Swift Poise plugin + generated Xcode project, simulator verified
```

Branches: `main`, `integration/ml-pose-matcher` (current), `origin/feat/ml-pose-matcher-tilt-leveler`, `origin/feat/flutter-ml-skeleton`.
Working tree: **clean**, nothing untracked (generated outputs are gitignored).

APK inventory (sizes in MB decimal; cert = signing certificate SHA-256 prefix):

| File | Size | Package / versionCode | ABIs | Cert | Notes |
|---|---|---|---|---|---|
| `src-tauri/…/apk/universal/debug/app-universal-debug.apk` | 265.4 MB | `com.poise.app` / 1000 | arm64-v8a | debug `d26d6d46…` | Stale: built before the ML merge (19:36) |
| `src-tauri/…/apk/universal/release/app-universal-release.apk` | 38.9 MB | `com.poise.app` / 1000 | arm64-v8a | release `aedefb5a…` | **Current Tauri ML-test build** (22:40, with ML Kit models + `libxeno_native.so`) |
| `poise_flutter/build/…/app-arm64-v8a-release.apk` | 44.8 MB | `space.serverpod.poise` / 2001 | arm64-v8a | release `aedefb5a…` | **Current Flutter build** (split-per-abi) |
| `poise_flutter/build/…/app-release.apk` | 62.6 MB | `space.serverpod.poise` / 1 | arm64 + armv7 + x86_64 | release `aedefb5a…` | Superseded universal build, do not ship |
| `~/Downloads/Poise-release-arm64.apk` | 6.6 MB | `com.poise.app` / 1000 | arm64-v8a | release `aedefb5a…` | Canonical **v0.1.0 GitHub Release asset** (CI-built, pre-ML) |
| `~/Downloads/Poise-ml-test-arm64.apk` | 38.9 MB | `com.poise.app` / 1000 | arm64-v8a | release `aedefb5a…` | Byte-identical to the Tauri ML-test release above |
| `~/Downloads/Poise-flutter-ml-test-arm64.apk` | 44.8 MB | `space.serverpod.poise` / 2001 | arm64-v8a | release `aedefb5a…` | Byte-identical to the Flutter arm64 release above |
| `~/Downloads/Poise-debug.apk` | 265.4 MB | `com.poise.app` / 1000 | arm64-v8a | debug `d26d6d46…` | Copy of the stale debug build; superseded |

## 2. Screen & Navigation Map

### Tauri app (`src/App.tsx`, state-driven `tab`, no router)

| Screen | Entry / transition |
|---|---|
| Onboarding | Initial tab iff DB loads empty; also after Clear library. No bottom nav. |
| Feed | Default tab when library non-empty; bottom-nav Feed; after import; after Detail→Back to feed |
| Wishlist | Bottom-nav Wishlist; Feed empty-state button |
| Import / Library | Bottom-nav Import; Feed header `+`; Wishlist `+` |
| Detail (pushed-style) | Grid card tap in Wishlist/Import (`setDetailId` + `setDetailBack`); back chevron returns to `detailBack` |
| Settings | Bottom-nav Settings; Feed empty-state restore link |
| ML Matcher modal (`src/ml/PoseMatcherModal.tsx`) | Detail → “ML Match & Level” button; overlays Detail, close returns to Detail |
| Undo toast | Transport overlay above action row on reject/wishlist/move-back; auto-dismiss 6s |
| Native overlay pill | System window over any app (Kotlin), not a route |

Initial load (`useEffect` in `App`): `dbLoadState()` → `feed` if items exist else `onboarding`; `checkOverlayPermission()` + `getLastDiagnostics()` + `getPendingShares()`; re-checked on window `focus`/`visibilitychange` and shares polled every 3s.

### Flutter app (`poise_flutter/lib/features/home/poise_shell_screen.dart`)

Tabs (`_PoiseTab`): `feed → PoseDeckScreen`, `wishlist → WishlistScreen`, `importLib → ImportLibraryScreen`, `settings → SettingsScreen`, `detail → PoseDetailScreen` (state tab like Tauri, `_detailBack` remembered). Onboarding (`OnboardingScreen`) replaces shell when deck-only state says so. Pushed routes: `PoseCameraScreen` (Navigator.push from shell `_recreateInApp`), capture-preview dialog, create-template bottom sheet, sign-in bottom sheet (`SignInScreen` gate inside Settings/Import flows). **Unreachable dead screens:** `PoseFeedScreen` (templates feed) and `GreetingsScreen` — defined, never instantiated anywhere.

## 3. Button-by-Button & Gesture Inventory

### Tauri — Onboarding (`tab === "onboarding"`)

| Element | Label/Icon | Handler | Status | Edge cases |
|---|---|---|---|---|
| CTA pill | Heart circle + “Get Started”/“Add Photos” + chevrons | `importFromPicker()` → `pick_multiple_images` | Verified | Disabled while `busy` or DB not yet loaded; cancelled pick shows notice only |

(There is no Pinterest control on onboarding any more; it was removed in round 3 and lives on the Import tab.)

### Tauri — Feed (`PoseDeckScreen` equivalent in `src/App.tsx`)

| Element | Label/Icon | Handler | Status | Edge cases |
|---|---|---|---|---|
| Header thumb | current item thumbnail | none (display) | — | Falls back to flame icon before previews load |
| Header `+` circle | `+` (`aria-label="Import more photos"`) | `setTab("import")` | Verified | — |
| Card gesture ← | drag left | `endCardDrag`: `doReject` → `mutate(status=rejected)` + Undo toast | Verified | Threshold 105 CSS px; stamp badge fades in after 24px offset |
| Card gesture → | drag right | `doWishlist` → `mutate(status=wishlisted)` | Verified | Same threshold; Undo restores prior status (6s window) |
| Card gesture ↑ | drag up | `recreate(current)` | Wired, Button-Verified | The purple **button** path to the same handler is verified (below); a literal swipe-up was not separately exercised in the final pass |
| Reject circle | `×`, red-orange | `doReject(current)` | Verified | No confirmation, per PRD |
| Recreate circle | camera, purple | `recreate(current)`: permission check → `start_overlay_session` → poll `get_last_diagnostics` until `overlayAttached` (60×50ms) → `launch_still_image_camera` → `mutate(status=recreate_selected)` | Verified | If permission missing, opens Settings first and does **not** auto-resume (tap again after granting) |
| Wishlist circle | heart, green | `doWishlist(current)` | Verified | — |
| Empty-state buttons | Wishlist(n) / Import more / New shuffled pass / Restore rejected in Settings | `setTab(wishlist)`, `importFromPicker()`, `newShuffledPass()`, `setTab(settings)` | Wired, partially verified | New-shuffled-pass exercised after a recreate-selected item stranded the deck; full all-rejected empty state not separately captured |

### Tauri — Wishlist / Import

| Element | Label/Icon | Handler | Status | Edge cases |
|---|---|---|---|---|
| Wishlist header `+` | `+` | `setTab("import")` | Wired, code-identical to Feed `+` | — |
| Wishlist empty CTA | “Browse the deck” | `setTab("feed")` | Verified (seen on emulator) | — |
| Grid card tap | thumbnail + status chip | `setDetailId(id); setDetailBack(tab); setTab("detail")` | Verified | — |
| Import CTA pill | “Add Photos” | `importFromPicker()` | Verified | One-by-one returns under emulator picker automation; multi-select is enabled (`EXTRA_ALLOW_MULTIPLE`) |
| Pinterest row | “Pinterest board URL” + Phase 4 chip | toggles `pinterestOpen` panel; `<input disabled>` | **Stub / Placeholder** | Intentionally inert (see §6) |
| Import header refresh | refresh icon | `refreshDiag()` only (update diagnostics state) | Wired, Untested (cosmetic) | Does not re-read DB |

### Tauri — Detail

| Element | Label/Icon | Handler | Status | Edge cases |
|---|---|---|---|---|
| Back chevron (left) | `<` | `setTab(detailBack)` | Verified | Only pushed screen that keeps `<` |
| Camera circle (right) | camera | `recreate(detailItem)` | Verified | Same permission/settings detour as Feed |
| Recreate pill | “Recreate” (purple) | same `recreate(detailItem)` | Verified | Sets `recreate_selected` |
| ML Match & Level pill | text | `setMlItem(detailItem)` → opens `PoseMatcherModal` | Wired (screen opens) | See ML modal below |
| Mark recreated pill | text | `mutate(status=recreated)` + toast → wishlist | Wired, Untested end-to-end | Not exercised in final passes |
| Back to feed pill | text | `mutate(status=pending)` (undoable) → feed | Verified | Used repeatedly during testing |

### Tauri — ML Matcher modal (`src/ml/PoseMatcherModal.tsx`, from Vishi's first branch)

| Element | Label/Icon | Handler | Status | Edge cases |
|---|---|---|---|---|
| Close × | `×` | `onClose()` | Verified | Stream tracks stopped on unmount |
| Reference image | photo at local opacity | `<img>` over `<video>` | Verified (renders) | `object-fit: contain` over the video stage |
| Opacity slider | slider + % | local `opacityPct` state (clamped 5–85) | Wired, Untested as persisted (never written to DB/settings) | Resets from `initialOpacityPct` each open |
| **Test Lock Frame** | button | `simulateFrame(90)` — sets score 90%, advances debouncer | **Stub / Placeholder (fake)** | 3 taps ⇒ “POSE LOCKED & LEVEL” with **no detection** (camera was denied) |
| Native Camera Overlay | purple pill | `onLaunchNativeOverlay` → `recreate(target)` | Verified (escape hatch works) | Closes modal first |
| Live score/hint/tilt | % pill, dots, tilt bar | `computeMatchScore` vs `DEFAULT_STANDING_ANGLES`; `useTiltLeveler` (`devicemotion`) | **Stub scoring, tilt Verified** | Target is hardcoded standing pose, not extracted from the reference; hint is computed against a hardcoded fake frame. Tilt works on emulator (LEVEL) |

### Tauri — Settings

| Element | Label/Icon | Handler | Status | Edge cases |
|---|---|---|---|---|
| Refresh circle (right) | refresh icon | `refreshDiag()` | Wired, Untested (cosmetic) | Does not refresh permission |
| Open overlay settings | pill | `requestOverlayPermission()` → `ACTION_MANAGE_OVERLAY_PERMISSION` for `package:<pkg>`; re-checks on return | Verified | Permission state also re-checked on app focus |
| Default opacity slider | slider + % chip | `onOpacity` → `dbSetOverlayOpacity` on **every** change event | Verified | Fires many DB writes while dragging; value feeds next `startOverlaySession` |
| Stop overlay session | pill | `stopOverlaySession()` + notice | Wired, Untested in final pass (same command verified via overlay Close) | Errors swallowed to notice only |
| Restore rejected (n) | pill | `restoreRejected()`: rejected→pending, new batch, appended positions | Wired, Untested end-to-end | Disabled at 0 |
| Clear local library | pill (two-tap confirm) | `dbClearAll()` → DB rows deleted + `filesDir/library/` deleted natively; state→onboarding | Wired, Untested end-to-end | Second tap required; community/Serverpod concepts don't exist here |
| Pinterest row / diagnostics text | chips + `<pre>` | display only (`getLastDiagnostics` summary) | Stub (Pinterest row) | Diagnostics render only when `diag != null` |

### Tauri — Native overlay pill (Kotlin, `OverlayService`)

| Element | Label/Icon | Handler | Status | Edge cases |
|---|---|---|---|---|
| Drag image | single-finger move | `attachGestures` ACTION_MOVE → `updateViewLayout` (clamped, ≥48dp kept visible) | Verified | Ignored when locked or hidden |
| Pinch | two-finger scale | `ScaleGestureDetector.onScale` → `applyImageSize` (aspect-preserved, 120dp…92%W, ≤75%H) | **Wired, Untested** | Automated multi-touch is permission-blocked on the emulator; never exercised on hardware |
| Opacity slider | SeekBar + % chip | `ImageView.alpha = progress/100` only | Verified | `LayoutParams.alpha` stays 1.0; at 0% the photo frame border also fades out (border alpha tracks opacity) |
| Lock / Unlock | pill (purple when locked) | toggles `locked` | Verified | Locked blocks drag+pinch only; controls stay live |
| Hide / Show | pill | `applyHiddenState`: image+seekrow `GONE`, window shrinks to pill, top-margin→0 | Verified | Show restores image+badge; window height recomputed |
| Reset | pill | `resetSession`: unlock, opacity 50%, initial size, re-centre | Verified | If hidden, also un-hides; control-pill top margin not restored (6dp cosmetic) |
| Close | red-orange pill | `cleanup()` + `stopSelf()` | Verified | Also stops the foreground service; bitmap recycled |

### Flutter app (parallel port, `poise_flutter/`)

| Screen / Element | Handler | Status | Edge cases |
|---|---|---|---|
| Shell tabs Feed/Wishlist/Import/Settings + Detail state | `_PoiseTab` switch | Verified (launch, feed) | Leaderboard tab **removed by audit fix** (was broken, §6/§7) |
| Onboarding Get Started / Explore pose deck | `_importLocalPhotos()` / dismiss onboarding | Verified (import works) | Copies picks to app storage, extracts angles eagerly |
| Deck reject/recreate/wishlist circles | provider `reject`/`_recreateInApp`/wishlist (tooltips verified in dump) | Recreate Verified (opens camera screen); swipe gestures Wired, Untested | Recreate goes to **in-app camera**, not the Android overlay |
| Detail (Flutter) | open from grids; recreate pushes `PoseCameraScreen` | Wired, Untested end-to-end in final pass | — |
| Camera screen: Enable Camera & Start | `_requestAndInitCamera` → `CameraController.initialize` + `startImageStream` | Verified (preview renders after texture init) | Permission rationale shown first; denial has error view + gallery fallback |
| Camera: skeleton toggle, flip, pick reference, opacity slider, capture shutter | `PoseMlService` stream detector; `takePicture` → capture dialog (“Keep Shooting”) | Wired; capture dialog Verified | Skeleton/green-tick need a real person in a camera frame — emulator's virtual scene has none, so tick **never visually confirmed** |
| Settings: opacity slider, sign in/out, restore, clear | deck provider / Serverpod auth | Wired, Untested | Sign-in and community sync need the separate Serverpod server (`localhost:8080`) |
| Import: Add Photos, Upload to Community, Sync poses | `image_picker` / Serverpod client | Add Photos Verified; community actions **Stub offline** (server absent) | `SignInScreen` gates community sections when unauthenticated |
| Templates: `PoseFeedScreen`, `GreetingsScreen` | — | **Dead code** (never instantiated) | `CreateTemplateSheet` is reachable from Import's upload flow (server-gated) |

## 4. End-to-End User Flows (observed/implemented)

**1. Fresh install → onboarding → first import (Tauri)**
`dbLoadState()` empty → `onboarding`. CTA `importFromPicker()` → `pickMultipleImages` (SAF `ACTION_OPEN_DOCUMENT`, `image/*`, `EXTRA_ALLOW_MULTIPLE`) → Kotlin copies+downsamples each file (SHA-256 id) on a background thread → `addStoredItems()` upserts rows, loads previews → `setTab("feed")`, notice “Imported N photos…”. On Flutter: shell `_importLocalPhotos()` → `pickMultiImage` → copy to `documents/library/` → ML Kit angle extraction per photo (failures counted in notice) → provider add (front of queue).

**2. Local multi-image import & Sharesheet (Tauri)**
Picker path as above; duplicates (same SHA-256, or id already in DB) are counted and skipped with feedback. Sharesheet: `MainActivity` intent filters for `SEND`/`SEND_MULTIPLE` (`image/*`, `text/plain`) → `PoisePlugin.onNewIntent` → `handleShareIntent` copies streams immediately (also collects `ClipData`/`intent.data` URIs) → pending queue → JS polls `getPendingShares()` on mount/focus/visibility **and every 3s** → images enter the deck as `sourceType=share`; shared text/URLs only set a notice (“…arrives in Phase 4”). Verified for image and text shares on emulator.

**3. Feed decisions, Undo, empty state (Tauri)**
`pending` sorted by `queuePosition` in the current `shuffleBatchId`. Swipe/button left → `rejected`, right → `wishlisted`, up/button → `recreate`. Every transition goes through `mutate()` = in-memory update + `dbUpsertItem`, with an Undo snapshot toast (6s) where undoable. Queue positions/badge (`Pose N / M`) derive from the current batch. Deck empty → empty-state card with Wishlist / Import more / New shuffled pass (recreates `recreate_selected`+`recreated` into a fresh shuffled batch; wishlisted stay out) / Restore-rejected shortcut to Settings.

**4. Wishlist → Detail → Recreate → return (Tauri)**
Wishlist grid tap → Detail (`detailBack=wishlist`). Recreate (header camera, pill, or ML modal's Native Camera Overlay) → `recreate()`: permission gate → `startForegroundService` while Poise is foreground → service attaches window → JS polls diagnostics until `overlayAttached` → `launchStillImageCamera()` (`MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA`, resolved component recorded) → item marked `recreate_selected`. Camera saves to Gallery/DCIM itself. Returning to Poise re-checks permission/diagnostics on focus; status stays `recreate_selected` until manually marked `recreated` or sent back to the deck — the app never infers capture success.

**5. Settings controls (Tauri)**
Permission row reflects live `Settings.canDrawOverlays` (re-checked on focus and after the Settings round-trip via activity result). Opacity slider persists via `dbSetOverlayOpacity` and seeds the next session's `ImageView.alpha`. Stop session calls `stopOverlaySession`. Restore rejected reshuffles rejected→pending in a new appended batch. Clear library (two-tap) wipes DB rows and `filesDir/library/` files natively, then returns to onboarding.

## 5. Data Layer & Native Bridge

### Tauri storage
- **SQLite** `poise.db` via Kotlin `PoiseDatabase` (`SQLiteOpenHelper`, v1):
  - `photo_items(id TEXT PK, source_type TEXT, source_id TEXT, image_path TEXT, thumbnail_path TEXT, aspect_ratio REAL, status TEXT, imported_at INTEGER, last_action_at INTEGER, shuffle_batch_id TEXT, queue_position INTEGER)` — no secondary indexes; ordering is `shuffle_batch_id DESC, queue_position ASC, imported_at ASC` at load.
  - `overlay_prefs(id INTEGER PK, opacity REAL)` — single row id=1.
- **Files:** `filesDir/library/<sha256>.jpg` (full, ≤2048px JPEG) and `filesDir/library/thumbs/<sha256>.jpg` (≤512px); legacy single-pick path `filesDir/poise/reference.jpg`. Picker/shared URIs are copied immediately because grants are temporary. Previews reach the WebView as ≤480px JPEG data-URLs (`get_previews`, regenerated after restart), not file URLs.
- **Flutter storage:** SharedPreferences key `poise_deck_v1` holding JSON metadata for every deck item (incl. `anglesJson`) + `defaultOpacity` + `showOnboarding`; images copied to `<appDocuments>/library/<ts>_<i>.jpg` at import. No SQLite. Community template items (Serverpod) are merged into the same deck when the server is reachable.

### Bridge commands (15, identical names Tauri↔Kotlin↔Swift)

Rust (`plugins/tauri-plugin-poise/src/lib.rs` `generate_handler!`) → Kotlin `PoisePlugin` (`@Command`) / Swift `PoisePlugin` (`@objc`):

`pick_local_image`, `pick_multiple_images`, `get_previews(paths[])`, `db_load_state`, `db_upsert_item(11 fields)`, `db_delete_item`, `db_clear_all`, `db_set_overlay_opacity`, `get_pending_shares`, `check_overlay_permission`, `request_overlay_permission`, `start_overlay_session(imagePath, opacity, poseLabel)`, `stop_overlay_session`, `launch_still_image_camera`, `get_last_diagnostics`.

Notes: `pick_local_image` and its Kotlin/Swift implementations are **not called by the current Tauri UI** (multi-pick replaced it). Swift `stopOverlaySession` returns an ack struct without the JS-expected `stopped` field (ignored by callers). Kotlin-only helpers with **no bridge**: `PoseAngleExtractor` (ML Kit accurate extraction, likelihood ≥ 0.6 gating) and `TiltMonitor` (100ms accelerometer throttle, ±3° level) — zero callers in the Tauri app; the Flutter app has its own Dart ML service instead.

### Gate / release status
- **Gate 0A (emulator): PASS** — overlay over camera, multi-shot, drag/opacity/lock/hide/reset/close, permission flow (`GATE0_REPORT.md`). Pinch-to-scale implemented, never device-verified. Rotation inconclusive (AOSP camera locks portrait).
- **Gate 0B (physical S23): PENDING** — no S23 has ever been connected; Samsung Camera component/version, shutter-zone geometry, and revocation recovery on One UI are all unverified.
- **Gate 1 (local flow): PASS on emulator** (`UI_DIFF_REPORT.md`) with the caveats in §3.
- **Gate 3 (release): DONE for Tauri v0.1.0** — CI-published signed APK (6.6 MB). The ML-test Tauri build (38.9 MB, with ML Kit) and the Flutter build (44.8 MB) exist only as local/Downloads artifacts on the integration branch, not as GitHub Releases. iOS: simulator-only build verified; physical-device build needs a signing team + Developer Mode (none configured).

### Overlay defaults (current shipped behaviour)
Window: `TYPE_APPLICATION_OVERLAY (2038)`, flags `FLAG_NOT_FOCUSABLE | FLAG_NOT_TOUCH_MODAL | FLAG_LAYOUT_IN_SCREEN` (`0x1000128`), `PixelFormat.TRANSLUCENT`, gravity TOP|START, initial width 82% of screen, **total initial height capped at 52% of screen height**, centred horizontally at y=20%, transparent-root variant on the ML branch (photo fades straight to the camera feed; controls in a separate floating pill). `LayoutParams.alpha` is always 1.0; the slider drives `ImageView.alpha` only (default 50% from persisted prefs). Foreground service: `specialUse` type (`0x40000000`), notification id 4101, `START_NOT_STICKY`, AppOps revocation watcher + on-resume permission check for orphan cleanup.

## 6. Pinterest Readiness Check

Everything Pinterest-shaped in the repo today is **placeholder UI plus one type**:

- `src/poise.ts`: `SourceType = "local" | "share" | "pinterest"` — `"pinterest"` is **never assigned** anywhere (grep: no construction site). The SQLite `source_type` column is free-form TEXT, so a future Pinterest import needs no migration.
- Import tab (`src/App.tsx`): “Pinterest board URL” row toggles a panel with a **disabled** URL `<input>` and Phase-4 explanation text. (Onboarding's Pinterest link was removed in round 3.)
- Settings: a “Pinterest board / Phase 4 · official API” row and explanatory text. No handler.
- Sharesheet text path: shared URLs produce the Phase-4 notice in `pollShares()`; no fetch, no scraping.
- **Absent:** no Pinterest OAuth client, no HTTP/API code, no URL parsing, no `client_id`/secret handling, no dependencies in `package.json`, `src-tauri/Cargo.toml`, or `poise_flutter/pubspec.yaml`; no backend/token-exchange code (the Flutter `poise_server` is an unrelated Serverpod template with greeting/template endpoints). PRD §9.3 constraints (official API only, `boards:read`+`pins:read`, secret kept out of the APK) are documented but entirely unimplemented.

**Clean extension points if built later:** `addStoredItems()` already ingests `{id, sourceType, sourceId, imagePath, thumbnailPath, aspectRatio}` records, `dbUpsertItem` persists any `sourceType`, and the Import tab panel is the natural home for the board-URL field once enabled.

---

*Audit method: read-only inspection of the working tree at `0cf3a50` (branch `integration/ml-pose-matcher`), `git ls-files`, APK metadata via `aapt`/`apksigner`, and handler-level tracing in source. “Verified” reflects emulator/device runs recorded in `GATE0_REPORT.md`, `UI_DIFF_REPORT.md` and `RELEASE_REPORT.md`; anything not exercised there is marked Wired/Untested or Stub above.*

---

**Update (same day, later):** Pinterest readiness has since changed — live
public board RSS sync (`BoardSyncService` + `BoardSyncProvider`) is now
implemented on branch `feat/ml-pose-matcher-pinterest` in the Flutter app
(`poise_flutter/lib/core/utils/board_sync_service.dart`), with linked-board
persistence, dedup-by-pin-id merge, and Import/Onboarding/Settings UI.
The audit snapshot above describes the code as it was before that work.
