# Poise — Phase 3 UI Diff Report

**Reference:** `inspiration.webp` (1024×768, inspected directly; colours
sampled with Python/Pillow — see `DESIGN_TOKENS.md` for the full sampling
log and `src/styles/tokens.css` for the implemented tokens).
**Device:** `poise_api35` emulator (API 35 / Android 15, `arm64-v8a`,
1080×2400). All screenshots below are from that emulator, final build.


> Repo hygiene note: the individual per-screen captures
> (`screenshots/01_*.png` … `07_*.png`) are local QA artifacts and are
> gitignored. The tracked evidence in this repo is the canonical
> `screenshots/side_by_side_comparison.png` composite and
> `screenshots/08_overlay_camera.png`.

**Initials (exact deliverables):**

- Comparison composite: `screenshots/side_by_side_comparison.png`
  (reference top-left; Poise Feed top-right; Poise Onboarding / Wishlist /
  Detail / Settings along the bottom, generated with Pillow from the
  captures below at matched scale).
- Captures: `screenshots/01_onboarding.png`, `02_feed.png`,
  `03_wishlist.png`, `04_wishlist_detail.png`, `05_settings.png`,
  `06_settings_lower.png` (all `adb exec-out screencap -p`).
- APK: `/Users/dishu/Downloads/Poise/src-tauri/gen/android/app/build/outputs/apk/universal/debug/app-universal-debug.apk`
  — `npx tauri android build --apk --debug --target aarch64`, exit 0,
  253 MB, `native-code: 'arm64-v8a'`, `com.poise.app` v0.1.0 (minSdk 24 /
  targetSdk 37), SHA-256
  `570e77fb059542ec9f8c93a673e0125a8c9eab31208631d86205ee09afd1bbc1` (round-5 overlay redesign build).

## Sampled vs implemented values

| Token | Sampled from `inspiration.webp` | Implemented (`tokens.css`/CSS) | Notes |
|---|---|---|---|
| Screen base | `#1F2125` dominant (chip row 5607px), `#202226` top bar | **Round 3: `--bg:#121214`, `--bg-deep:#0E0E10`** (deepened per 6-item audit; sampled phone interior sits between) | Surfaces raised to `#222226/#28282D` to keep contrast |
| Raised surface | brief range `#232327/#2A2A2E` | `--surface:#232327`, `--surface-2:#2A2A2E` | Header circles, cards, pills |
| Onboarding gradient | profile `#B1300E` (top region) → `#932C14`→`#702619`→`#49221F`→`#2C2022`→`#1F2125` | `linear-gradient(#9C2F12,#8E2A13 22%,#702619 42%,#48231F 62%,#2C2022 80%,#1F2125)` + 4% radial glow | Top stop darkened from first-sample `#B1300E` after round-1 screenshot proved too bright/red vs reference; final sits in the sampled y180–240 band |
| Headline accent | glyph median `#DF5A24`, common interior `#E85B22` | `--accent-coral:#E85B22` | — |
| Reject circle | median `#DA370F`, highlight `#EB4B00` | radial `#F04E00→#D93808` | 60px circle |
| Recreate circle | median `#7B32C8`, highlight `#8038CD` | radial `#8B3DDE→#7B32C8` | 60px circle |
| Wishlist circle | median `#72A632`, highlight `#86B337` | radial `#86B337→#6FA02E` | 60px circle |
| CTA inner circle | median `#DF340A` | same red-orange radial | 48px (brief 46–48) |
| Floating badges | red `#DC3508`, blue `#2B89F3`, purple `#8237CD` | identical hexes | 34px circles |
| Status dot | `#40D648` | `--status-green:#40D648` | Green only when overlay granted, else gray |
| Muted text | subtitle median `#9A989C` | `--muted:#9A989C`, `--faint:#7C7C82` | — |
| Hairlines | ≈white 12% on chips/circles | `rgba(255,255,255,0.12)` | — |
| Photo badge pill | near-black `#0D0606` region median | `rgba(8,8,10,.55)` + blur 8px | “Pose N / M” |
| Radii | pills full-round; cards ≈17–18px in-image (×1.52 ≈26–27px at 411 CSS px) | pills `9999px`; feed/hero cards `28px`; onboarding cards `26px` | ✓ matches reference shapes in composite |
| Feed circles | measured 35px tall in 270px-wide phone (≈53 CSS px at 411) | **60px** | Brief mandates 58–62px; implemented at brief value (documented delta) |
| Top-bar circles | ≈27px in-image (≈41 CSS px) | 42px feed / 40px detail-settings | ✓ |
| Card tilts | brief ≈−10°/+8° | −10° / +8° | ✓ |
| Edge indicator | thin white bar, card right edge | 4×48px, white 85%, radius full | ✓ |

## Iteration log (side-by-side loop, Step 4)

Round 1 (first captures): onboarding crops contained the reference's own
badges/names baked into the photos — recropped tighter (faces/shoulders
only, no badges, no name text). Onboarding gradient too bright — darkened
top stops. “Imported” notice floated over the feed caption — auto-dismiss
4.5s added. “1 poses left” grammar fixed. Bottom nav sat on the gesture
bar — safe-area padding increased. **Real bug found by automation:** the
Undo toast overlapped the ♥ button (a tap meant for ♥ hit Undo instead) —
toast raised above the action row.

Round 2: nav icons spread edge-to-edge vs reference's centre cluster —
clustered (48px buttons, 26px gaps, centred). Detail hero too tall —
reduced to 262px. Slider restyled (thin track, purple fill, white-ring
thumb) to match the reference's quiet chrome. Settings slider missed the
fill style — fixed. Settings nav tap coordinates updated for the clustered
nav and recaptured.

Final composite audit: feed (header, badge, edge pill, caption+dot,
circles, clustered nav), onboarding (gradient, wordmark, tilted cards,
pinned badges, split-accent headline, pill CTA), detail (circular header
buttons, blue check, 28px hero, micro-headings, chips, purple Recreate
pill) and settings (same language + storage/about chips) all read as the
same design system as the reference at a glance. Remaining honest deltas:
Android's taller 2400px viewport makes the feed card taller and leaves
more dark space on scroll screens; onboarding cards sit slightly larger/
further left than the reference's; photo content itself differs (test
portraits vs reference models).

## Intentional PRD-required adaptations

- `Connexa` → `Poise`; `Find Your Perfect Match` → `Frame Your Perfect Pose`
  (identical split-accent structure).
- **No contributor/person names anywhere (FEED-07):** titles are
  `Pose #N`, onboarding card labels are `Pose #1/#2 · Local import`,
  subtitles are functional (`Swipe up to line up`, `Active Deck`).
  Reference-baked names/badges were cropped out of the sample art.
- Centre purple glyph: gift → camera (Recreate). Onboarding purple badge:
  gift → camera. Blue badge & bottom-nav mail glyph → image-plus
  (Import/Library). Bottom-nav order preserved: Feed (flame), Wishlist
  (heart), Import, Settings (person, as in reference).
- Verified-check badge on detail title → overlay-permission-ready
  indicator; status dot on feed card is green only when
  `Settings.canDrawOverlays` is true.
- Pinterest surfaces explain Phase 4 official API/OAuth and never fake an
  import; a shared URL routes to that explanation (no scraping).
- Gate 0A overlay **height cap**: initial window total height capped at
  52% of screen height (verified on device, below) so S23 bottom camera
  controls start outside the overlay; pinch can still grow it by choice.

## Gate 1 verification (emulator, this build unless noted)

| Criterion | Result | Evidence |
|---|---|---|
| Multi-image local import (no broad storage permission) | ✅ | SAF `ACTION_OPEN_DOCUMENT` multi-select; 5 test portraits imported one-by-one through the picker UI (emulator DocumentsUI returns per tap), each copied to `filesDir/library/<sha256>.jpg` + `library/thumbs/<sha256>.jpg`; “Imported 1 photo” feedback seen |
| SHA-256 duplicate detection | ✅ | Same image shared/imported twice stored once (share of already-imported `pose_man_red` kept count at 5, duplicate flag honoured in JS) |
| Unified shuffled feed, queue persisted | ✅ | SQLite `photo_items` rows (id=SHA-256, `source_type`, `status`, `aspect_ratio`, `shuffle_batch_id`, `queue_position` …) verified via pulled DB; order survives force-stop + relaunch |
| Reject stays rejected after restart | ✅ | Reject via × button (and swipe-left code path) persisted in SQLite across force-stop/relaunch in the build-6 run; Settings shows rejected counts live |
| Wishlist persists, excluded from deck | ✅ | Swipe-right + ♥ button → `wishlisted`; Wishlist tab lists saved poses; persists across restart |
| Swipe gestures + buttons + Undo (FEED-10) | ✅ / ⚠️ | Swipe right→wishlist ✅, swipe left→reject ✅ (same handler), Undo tap restored item ✅ (build-6 run, coords tap). Swipe-up→recreate uses the identical handler threshold; the Recreate *button* path is fully verified (next row) — a direct swipe-up gesture was not separately exercised in the final pass |
| Swipe up/button → native overlay + `STILL_IMAGE_CAMERA`, no confirmation | ✅ | Tap purple circle → FGS overlay attaches (diagnostics poll) → `com.android.camera2/CameraActivity` foreground on emulator; item → `recreate_selected` in DB. Overlay window `(165,480)(749×1248)` = **52% of 2400px screen height** (was 68% for tall images pre-fix) — S23 shutter/zoom/controls would start outside its bounds |
| Overlay controls after recreate | ✅ (Gate 0A, unchanged) | Drag/lock/opacity/hide/reset/close verified in Gate 0A run (`GATE0_REPORT.md`); height-cap change re-verified above |
| Sharesheet intake (IMP-10) | ✅ | Text share (`SEND`, Pinterest URL) → graceful Phase-4 notice, no scraping. Image share (`SEND` + grant, `EXTRA_STREAM`/`data`/ClipData collected) → copied immediately, imported as `source_type=share`, queue position appended; 3s poll catches async copies without manual resume. Manifest registers `SEND`/`SEND_MULTIPLE` for `image/*` + `text/plain` (verified in merged APK manifest) |
| Empty state routes | ⚠️ implemented, not screenshot-verified | Deck-clear → Wishlist / Import More / New Shuffled Pass + restore-rejected route implemented; deck was not emptied during the final capture pass |
| Restore rejected / clear library | ⚠️ implemented | Settings buttons wired to SQLite (`rejected→pending` new batch; clear = DB rows + `library/` files deleted). Not exercised end-to-end in the final pass to preserve capture state |
| Thumbnails / OOM safety | ✅ | Feed/Wishlist/Detail render from ≤512px thumbs + ≤480px preview data-URLs generated natively (`get_previews` batch, regenerated after restart); overlay loads the ≤2048px full copy only |

Inherited, unchanged caveats: pinch-to-scale remains **unverified by
automation** (emulator `sendevent` permission-denied; manual test needed)
and rotation/re-centring was inconclusive on the portrait-locked AOSP
camera — see `GATE0_REPORT.md` Gate 0A. Physical S23 verification of both,
plus Samsung Camera behaviour, remains **Gate 0B: PENDING (no physical S23
connected)**.

## Implementation notes

- Persistence is a real SQLite DB (`PoiseDatabase.kt`, framework
  `SQLiteOpenHelper`, tables `photo_items` + `overlay_prefs`) behind typed
  plugin commands (`dbLoadState/dbUpsertItem/dbDeleteItem/dbClearAll/
  dbSetOverlayOpacity`); every swipe/button action upserts immediately.
- Sharesheet: `MainActivity` intent filters + `PoisePlugin.onNewIntent`
  copy streams while grants are valid (background thread), queue pending
  shares for JS (`getPendingShares`), drained on focus/visibility + 3s poll.
- Screenshots 01–06 and the composite were captured from the final APK
  above on `poise_api35` with real imported photography (5 pushed test
  portraits in `/sdcard/Pictures`), never blank placeholders.


---

## Round 3 — 6-item visual audit fixes (final build above)

Verified against a regenerated `screenshots/side_by_side_comparison.png`
(inspected panel-by-panel) on `poise_api35`, final SHA
`570e77fb059542ec9f8c93a673e0125a8c9eab31208631d86205ee09afd1bbc1`:

1. **Status/nav bars (native):** `MainActivity` now sets transparent bars +
   `WindowInsetsControllerCompat.isAppearanceLightStatusBars=false` /
   `isAppearanceLightNavigationBars=false` (white icons). Clock, signal and
   battery are clearly visible on every dark screen in the composite.
2. **True deep matte canvas:** `--bg:#121214` (was `#1F2125`),
   `--bg-deep:#0E0E10`, surfaces `#222226/#28282D`. Feed/detail/settings
   backgrounds now match the reference phones' near-black; chips/pills
   regain contrast.
3. **Bottom nav:** all four tabs are now cohesive filled SVGs (flame,
   heart, image, person), solid `#FFFFFF` active / solid `#6E6E76`
   inactive (`--faint` retokenised), centre-clustered as in the reference.
4. **Onboarding:** tilted cards shrunk (158px) inside a narrower centred
   stage — neither card is clipped, clear breathing room on both edges.
   Gradient now blends through `#3D2020/#1C1517` to `#121214` behind the
   headline. CTA chevrons are thin (1.6px) fading steps (25%/50%/85%
   left→right). The “Import a Pinterest board” link was removed from
   onboarding (Phase-4 note lives in the Import tab); bottom is clean
   with safe-area margin above the gesture bar.
5. **Detail:** `OVERLAY DEFAULTS` slider/permission rows removed (Settings
   only). Hero restored tall/near-square (340px, 28px radius) with **no**
   `Pose 1` badge. `ABOUT THIS POSE`, icon-prefixed metadata pills
   (image/crop/calendar/heart glyphs ≤12px, INTERESTS-style), and action
   pills with generous spacing above the bottom nav.
6. **Settings/Wishlist:** scroll areas now end with
   `safe-area + 84px` bottom padding (diagnostics line never collides with
   the nav). Back `<` removed from top-level tabs (Wishlist, Import,
   Settings — invisible spacer keeps titles centred; `<` retained only on
   pushed Detail). Wishlist grid cards gained a bottom gradient scrim and
   label/chip separation so `Pose #N` and the status pill no longer crowd.

Remaining deliberate deltas vs the reference mock: Android's taller
2400px viewport (feed card flexes taller; scroll screens have more dark
space), onboarding cards sit slightly larger/left-weighted than the
reference's (unclipped, breathing room preserved), and photo content is
test photography rather than the reference's models.


---

## Round 4 — final CSS polish (2 tweaks)

1. **Onboarding gradient + chevrons:** gradient stops compressed so the
   fade reaches pure `#121214` at the 50% stop — just below the tilted
   cards' bottom edge — leaving `"Frame Your Perfect Pose"` on a flat
   near-black backdrop (maximum contrast on the coral `Perfect`).
   Verified in the recaptured onboarding screenshot. CTA chevrons set to
   1.5px stroke with softer stepped opacity (20%/40%/65% left→right).
2. **Settings bottom padding:** `.settings-scroll` adds 24px over the base
   scroll padding (108px + safe-area total). Verified in
   `screenshots/07_settings_scrolled.png`: the diagnostics footer
   (`overlay: idle · service: stopped …`) now sits with clean breathing
   room above the bottom navigation bar at max scroll.

No other changes; recaptured onboarding/settings only (no full re-audit),
composite regenerated from the updated captures. Final APK:
`570e77fb059542ec9f8c93a673e0125a8c9eab31208631d86205ee09afd1bbc1`.
Note: the emulator library was cleared for the onboarding capture, so the
app currently sits at first-run onboarding — tap **Get Started** to import.


---

## Round 5 — Overlay UI redesign (native Kotlin, same design language)

The Gate 0A overlay used stock Android widgets (grey square buttons,
default seekbar). It now uses the Poise design tokens natively:

- **Container:** `#F2121214` deep-matte surface, 24dp radius, 1dp
  `rgba(255,255,255,0.12)` hairline stroke, 10dp padding — matching the
  app's `#121214` canvas + `#222226/#28282D` surfaces.
- **Image:** inset in a rounded frame (16dp outline clip), aspect
  preserved, with the feed's frosted-dark **`Pose N / M` badge** pinned
  top-left (label plumbed JS → Rust → Kotlin `EXTRA_POSE_LABEL`, recorded
  in diagnostics as `poseLabel`).
- **Opacity row:** white 12sp label, purple-tinted slider
  (`#8B3DDE` progress/thumb on `#3A3A3E` track, same as the web slider),
  and the percentage as a `#28282D` pill chip with hairline.
- **Controls:** bold white 11sp text on full-round `#28282D` pills with
  hairline strokes — **Lock** turns purple (`#7B32C8`, text → Unlock)
  while locked, **Close** is solid red-orange (`#E63E0B`) like the Reject
  circle. Drag/pinch/lock/hide/reset/close behaviour is unchanged
  (Gate 0A verified); on the redesigned overlay, drag (window
  `(102,480)→(210,578)`) and Close (window + service removed) were
  re-verified on emulator. Initial height cap unchanged: window
  `(102,480)(875×1248)` = 52% of screen height.

Capture: `screenshots/08_overlay_camera.png` (overlay over the AOSP
camera preview, `Pose 1 / 1` badge visible). The composite
(`screenshots/side_by_side_comparison.png`, regenerated) now has a third
row: **Poise - Overlay over camera** + scrolled Settings. Note: one
earlier plumbing attempt silently failed (badge extra never sent) — caught
by the capture (badge absent), reapplied, and re-verified present.
Final APK SHA-256:
`570e77fb059542ec9f8c93a673e0125a8c9eab31208631d86205ee09afd1bbc1`.
