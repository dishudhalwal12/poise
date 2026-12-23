# POISE — Product Requirements Document

**Document version:** 1.1 (engineering review update)  
**Prepared:** 23 December 2026  
**Product:** Poise (pronounced like “pose”)  
**Platform:** Android-first  
**Implementation target:** Tauri 2 + React + TypeScript + native Kotlin Android plugin/service  
**Primary validation device:** Samsung Galaxy S23 5G  
**Distribution:** Signed APK shared directly with trip participants (only the primary camera phone needs Poise installed)

---

## 1. Executive summary

Poise helps a group of friends recreate photography poses and compositions during a trip. The group collects inspiration images in a shared Pinterest board. The person holding the phone with the best camera imports that board into Poise, reviews the images in a Tinder-style feed, and chooses which photographs to recreate.

A swipe up on a chosen image should launch the phone's native camera in still-image mode using Android's `MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA` action as the first-choice launch path, then display that selected image as a bounded Android system overlay above the camera preview. The user can drag, resize, and adjust the image opacity, lock its position, and take the actual photograph with the native camera shutter. The resulting photograph is saved by the camera application to the device's normal gallery. The exact camera UI and behavior must be verified on the target Samsung Galaxy S23; Android intents do not guarantee identical OEM behavior.

Poise is not a camera replacement, a social network, a Pinterest clone, or an AI pose-generation product. Its core value is connecting inspiration selection to real-world photo capture with minimal friction.

## 2. Product vision and goals

### 2.1 Vision

**Find a pose. Super-like it. Line it up. Capture it.**

### 2.2 Primary goals

1. Import photography inspiration from a Pinterest board using an official, authorized integration where available.
2. Allow multiple local images to be imported as a reliable fallback.
3. Present every imported image in one randomly shuffled feed.
4. Support three distinct gestures: reject, wishlist, and recreate now.
5. Launch the native Android camera and show the selected reference image in a system-level overlay.
6. Make overlay adjustment practical: opacity, drag, pinch-to-scale, lock, reset, hide/show, and close.
7. Preserve all feed decisions locally on the device.
8. Produce an installable Android APK that can be shared directly.

### 2.3 Non-goals for this MVP

- Building a replacement camera or implementing manual camera controls.
- Building a social network, group chat, friend accounts, or cloud synchronization.
- AI pose detection, skeleton matching, automatic pose scoring, or automatic camera-angle analysis.
- Editing, filtering, or compositing the captured photograph.
- Requiring every friend to install Poise.
- iOS feature parity. The required cross-app system overlay workflow is Android-specific for this product version.
- Uploading the group's images to a Poise server.

## 3. Users and usage context

### Primary user

One person in a traveling friend group operates the phone with the best camera. That person is the only required Poise user for the trip.

### Other contributors

Friends contribute inspiration images to a shared Pinterest board. They do not need Poise accounts and do not need to install the app.

### Usage context

- Outdoors and while travelling.
- Often in bright sunlight or low-light conditions.
- The user may have limited or unreliable connectivity.
- The user is switching between inspiration images and the native camera quickly.
- The camera's shutter, zoom, focus, ratio, and other native controls must remain usable.

## 4. Product decisions established during brainstorming

| Area | Decision |
|---|---|
| Product name | Poise |
| Framework | Tauri 2 |
| Frontend | React + TypeScript |
| Native Android integration | Kotlin plugin and Android-native service/window implementation |
| Development machine | macOS |
| Android Studio | Not installed yet; user is comfortable with Android Studio |
| Primary device | Samsung Galaxy S23 5G |
| Primary platform | Android |
| App installation | One phone in the group; direct APK distribution |
| Main import method | Paste a Pinterest board URL |
| Fallback import | Select multiple image files from device storage |
| Additional intake | Accept Android Sharesheet content via `ACTION_SEND` and `ACTION_SEND_MULTIPLE` (images and shared text/URLs) |
| Feed | One combined, randomly shuffled feed |
| Contributor display | Do not show who added a pin |
| Swipe left | Reject / skip permanently from the active feed |
| Swipe right | Save to Wishlist for later |
| Swipe up | Super Like / recreate now; immediately open native camera with selected image overlay |
| Camera | Use the phone's native/default camera application, not a camera built inside Poise |
| Overlay | Android system-level overlay over the camera application |
| Overlay controls | Opacity, drag, scale, lock, reset, hide/show, close |
| Persistence | Local device storage; no Poise account or cloud sync in MVP |

## 5. Main user journey

### 5.1 First launch and import

1. User opens Poise.
2. The first-run screen offers two import paths:
   - **Import Pinterest board** (primary path): paste a board URL and authorize Pinterest if required.
   - **Add images from device** (fallback): select multiple images at once using Android's system file/photo picker.
   - **Share to Poise** (additional intake): accept one or more images, or shared text/URLs, from Android Sharesheet when another app exposes supported content.
3. Poise imports all supported image references that the authorized Pinterest integration can access and/or copies user-selected local files into Poise's private local storage.
4. Imported images from all sources are merged into one feed.
5. Poise creates a randomized order and opens the inspiration feed.

### 5.2 Feed decisions

- One large image is the primary focus of the screen.
- The user can swipe left, right, or up.
- Visible action buttons must mirror the three gestures for discoverability and accessibility.
- No contributor name is shown.
- All imported images participate in the same feed, regardless of source.

### 5.3 Recreate flow

1. User swipes up on the image they want to recreate. This is confirmation; no additional confirmation screen is shown.
2. Poise verifies that overlay special access is enabled.
3. If access is not enabled, Poise explains why it is required and opens the relevant Android settings screen. After the user grants access, Poise resumes the selected action.
4. Poise starts the native overlay component while its own activity is visible, then launches the device's default/native camera action.
5. The selected reference image appears over the camera preview.
6. User adjusts opacity, position, and size; then locks the overlay.
7. The native camera shutter remains unobstructed and usable.
8. The user captures the photo with the native camera app.
9. The camera app saves the captured photo to its normal gallery/DCIM location.
10. User can return to Poise and choose another pose.

**Important:** Poise must not claim it captured or saved a photo unless the native camera workflow confirms it. Different camera apps may return control differently. The MVP's minimum requirement is to verify that the actual camera app saves photos successfully to the phone gallery during device testing.

## 6. Functional requirements

Priority labels: **P0** = release blocker; **P1** = important MVP; **P2** = optional enhancement if stable.

### 6.1 Onboarding and import

| ID | Priority | Requirement | Acceptance criteria |
|---|---|---|---|
| IMP-01 | P0 | First-run import screen | On first launch, user can choose Pinterest board import or local multi-image import. |
| IMP-02 | P0 | Paste Pinterest board URL | User can paste a Pinterest board URL into an input field. |
| IMP-03 | P0* | Authorized Pinterest import | Use an official Pinterest API flow only; import supported image Pins from a board the authenticated account is authorized to read. |
| IMP-04 | P0 | Multi-image local import | User can select multiple images using Android Photo Picker or Storage Access Framework; no broad storage permission should be requested unnecessarily. |
| IMP-05 | P0 | Unified feed | Pinterest-sourced and locally imported images appear in one combined feed. |
| IMP-06 | P1 | Duplicate handling | Avoid duplicates when the same Pin is imported repeatedly; use stable Pin IDs where available and file hashes for local files. |
| IMP-07 | P1 | Import feedback | Show progress, imported count, skipped unsupported items, and actionable errors. |
| IMP-08 | P1 | Offline readiness | Locally imported files remain usable offline. Pinterest-sourced items should be cached only to the extent permitted by applicable Pinterest terms and API rules. |
| IMP-09 | P1 | Re-import / refresh | User can refresh a board or add more images without losing prior reject/wishlist decisions. |
| IMP-10 | P1 | Android Sharesheet intake | Register for `ACTION_SEND` and `ACTION_SEND_MULTIPLE` for supported image MIME types and shared text/URLs. Copy/read incoming `content://` URIs using granted URI permissions. A Pinterest share may provide only a URL rather than image bytes; route URLs through the official authorized import path and never assume a shared URL contains an image. |

*IMP-03 is subject to Pinterest developer access, authorization, board permissions, and terms. It is a release dependency, not permission to scrape Pinterest pages.*

### 6.2 Inspiration feed and gestures

| ID | Priority | Requirement | Acceptance criteria |
|---|---|---|---|
| FEED-01 | P0 | Single-card feed | Show one large inspiration image at a time. |
| FEED-02 | P0 | Random shuffle | Combine imported images and shuffle them into a randomized order. Persist the active queue so rerenders do not reshuffle the feed. |
| FEED-03 | P0 | Swipe left rejects | Left swipe removes the current image from future active-feed sessions and stores status `rejected`. |
| FEED-04 | P0 | Swipe right wishlists | Right swipe stores status `wishlisted` and removes the item from the current decision queue. |
| FEED-05 | P0 | Swipe up recreates | Up swipe immediately starts the camera/overlay flow for the current image. Do not insert a confirmation screen. |
| FEED-06 | P0 | Button equivalents | Provide visible Reject, Wishlist, and Recreate actions for users who do not swipe. |
| FEED-07 | P0 | No contributor labels | Do not show the Pinterest contributor, board contributor, or friend who submitted a pin. |
| FEED-08 | P1 | Wishlist view | Provide a separate screen/section to review wishlisted images and activate one for recreation. |
| FEED-09 | P1 | Empty-state behavior | When no pending images remain, offer clear routes to Wishlist, add/import more photos, or start a new randomized pass. |
| FEED-10 | P1 | Undo last gesture | Offer a short-lived undo for accidental swipes. Undo must restore the previous status and position. This does not change the meaning of a deliberate reject. |

**State semantics**

- `pending`: not yet actioned in the current review cycle.
- `rejected`: permanently excluded from active feed unless the user explicitly restores it from a management/recovery screen.
- `wishlisted`: saved for later and excluded from the current pass; remains visible in Wishlist.
- `recreate_selected`: currently selected for an overlay session.
- `recreated`: optional manual status the user can set after returning from the camera. Do not infer this automatically from an external camera app unless a reliable callback is available.

The phrase “never come on the feed again” means rejected items must not automatically reappear after app restart or feed reshuffle. An explicit restore action may exist in a secondary management screen, but it must not happen automatically.

### 6.3 System overlay

| ID | Priority | Requirement | Acceptance criteria |
|---|---|---|---|
| OVL-01 | P0 | Native Android overlay | Render the selected reference using an Android-native `TYPE_APPLICATION_OVERLAY` window, not a normal React element inside the Poise activity. |
| OVL-02 | P0 | Overlay permission flow | Check `Settings.canDrawOverlays`; if missing, explain and deep-link to overlay settings. Resume the chosen image after permission is granted. |
| OVL-03 | P0 | Persist over camera | Overlay remains visible when the native camera application is foregrounded. |
| OVL-04 | P0 | Opacity slider | Provide continuous opacity adjustment from 0% to 100%. The default may be set around 50%, subject to usability testing. |
| OVL-05 | P0 | Drag | User can reposition the reference image with a single-finger drag. |
| OVL-06 | P0 | Scale | User can resize with a two-finger pinch gesture. |
| OVL-07 | P0 | Lock | User can lock the image after alignment to prevent accidental movement. |
| OVL-08 | P0 | Camera-safe placement | Keep the reference image/control chrome away from the native camera's shutter and important top/bottom controls. |
| OVL-09 | P0 | Hide/show | User can temporarily hide the reference and restore it without restarting the camera. |
| OVL-10 | P0 | Close overlay | User can dismiss the overlay cleanly; overlay service must stop and release resources. |
| OVL-11 | P1 | Reset | Reset position, scale, and opacity to defaults. |
| OVL-12 | P1 | Aspect-ratio preservation | Never stretch the source image. Use fit/contain behavior by default. |
| OVL-13 | P1 | Orientation handling | Overlay remains positioned sensibly across portrait/landscape changes or is explicitly re-centered when orientation changes. |
| OVL-14 | P2 | Rotate / mirror | Optional rotation and horizontal flip controls if core gestures remain reliable. |
| OVL-15 | P2 | Alignment guides | Optional centerline/grid guides that can be toggled on/off. |
| OVL-16 | P0 | Bounded overlay window | The Android `TYPE_APPLICATION_OVERLAY` window must be sized to the reference image plus compact overlay controls, not `MATCH_PARENT`/full-screen. Keep it constrained to the camera preview-safe region. |
| OVL-17 | P0 | Camera touch preservation | Use a touchable overlay for drag/scale/control interactions and allow pointer events outside its bounds to reach the camera (for example, with `FLAG_NOT_TOUCH_MODAL` and a non-focusable window as appropriate). Do not use `FLAG_NOT_TOUCHABLE` as the normal interactive design. Do not assume a visually transparent view permits safe touch pass-through on Android 12+. |

**Overlay layout:** Use a compact, bounded `WindowManager` window containing the reference image and a small floating control pill. Do not create a full-screen transparent window. Keep the image inside the central preview-safe region, visually between the camera application's top settings area and bottom shutter/control area. The shutter and other essential controls must remain outside the overlay window's bounds. A touchable window can receive drag/scale/control gestures inside its bounds while `FLAG_NOT_TOUCH_MODAL` (or the equivalent validated configuration) lets outside pointer events reach the camera. Android 12+ blocks certain touches passing through non-touchable obscuring overlays based on window opacity; a child image alpha slider is not a substitute for correct window bounds and touch flags. Camera UI geometry varies by manufacturer and version, so validate on the Samsung Galaxy S23 5G first. Other Android camera apps are best-effort until tested.

### 6.4 Native camera handoff and gallery

| ID | Priority | Requirement | Acceptance criteria |
|---|---|---|---|
| CAM-01 | P0 | Launch native/default camera | Use Android's still-image camera intent first. Verify the Samsung Camera handler and multi-shot behavior on the S23; isolate any device-specific fallback. Do not build a Poise camera. |
| CAM-02 | P0 | Overlay stays above camera | Selected reference remains visible after camera launch and while the user frames the shot. |
| CAM-03 | P0 | Native shutter remains usable | Capture using the camera application's own shutter; the overlay must not cover the shutter. |
| CAM-04 | P0 | Gallery save verification | A captured test image appears in the device's normal Gallery/Photos app. |
| CAM-05 | P1 | Return to Poise | User can return to Poise after capture/camera exit and continue reviewing images without losing state. |
| CAM-06 | P1 | Camera fallback | If the preferred camera app cannot be launched, show a clear error and allow the user to select another installed camera handler where Android permits. |

Do not hard-code Samsung private activity names as the only camera path. If an explicit Samsung package launch is explored to obtain the full Samsung Camera UI, isolate it as an optional device adapter and keep a standard Android camera-intent fallback.

### 6.5 Local persistence and settings

| ID | Priority | Requirement | Acceptance criteria |
|---|---|---|---|
| DATA-01 | P0 | Persist imported items | Feed items and their local statuses survive app restart. |
| DATA-02 | P0 | Persist images locally where allowed | Local-file images are copied into app-private storage. Pinterest cache behavior must respect applicable terms. |
| DATA-03 | P0 | Persist decisions | Reject and Wishlist decisions survive app restart. |
| DATA-04 | P1 | Persist overlay preferences | Remember last opacity/scale/position per device or image, with a reset option. |
| DATA-05 | P1 | Clear local content | User can clear imported images and local metadata from Settings. |
| DATA-06 | P1 | Graceful file errors | Missing or corrupted local images show a recoverable placeholder and do not crash the feed. |

## 7. UX and visual design direction

The final visual identity has not yet been confirmed. The previous design discussion was interrupted while describing the first launch screen, so the coding agent must not treat a specific logo, color palette, or home-screen composition as final.

Recommended working direction:

- Minimal, premium, photography-first UI.
- One dominant image per feed card.
- Minimal text and chrome; the photo should occupy most of the screen.
- Clear three-action affordances and gesture hints on first use.
- Dark or neutral interface is a reasonable starting hypothesis but is not yet an approved brand decision.
- Avoid imitating Pinterest's visual layout or branding. Poise may use a photo-card interaction, but should have its own identity.

### Suggested screens

1. **First-run import:** Pinterest board URL input, Connect Pinterest / Import board action, Add images from device fallback.
2. **Feed:** One large photo, progress indicator, Reject / Wishlist / Recreate actions.
3. **Wishlist:** Grid or card list of saved ideas, with a Recreate action.
4. **Permissions/setup:** Overlay permission state and short explanation.
5. **Settings:** Re-import, clear local data, overlay defaults, and about/version.

## 8. Technical architecture

### 8.1 High-level architecture

- **UI layer:** React + TypeScript running in Tauri's WebView.
- **Application shell:** Tauri 2.
- **Local state/data:** SQLite (or an equivalent well-supported local database) for image metadata, feed status, source references, and preferences.
- **Local image files:** App-private storage for user-selected images and any Pinterest-sourced assets that are lawfully and contractually permitted to be cached.
- **Android-native integration:** Custom Tauri Android plugin written in Kotlin.
- **Overlay runtime:** Android `WindowManager` with `TYPE_APPLICATION_OVERLAY`; use a lifecycle-safe Android service/foreground-service pattern where required by the target OS.
- **Camera handoff:** Android camera intents and/or a tested, isolated device-specific adapter.
- **Pinterest integration:** Official Pinterest API + OAuth only. Never scrape HTML or embed a client secret in the APK.

Tauri 2 supports platform-native mobile plugins; Android plugin functionality can be implemented in Kotlin and exposed to JavaScript/Rust through Tauri's plugin interface. (See official Tauri references in Section 15.)

### 8.2 Suggested native plugin responsibilities

Expose a small, typed API to the React frontend. Names below are suggestions; the agent may refine them without changing behavior:

- `checkOverlayPermission()`
- `requestOverlayPermission()`
- `startOverlay(imageUri, opacity, initialBounds)`
- `updateOverlayOpacity(opacity)`
- `updateOverlayTransform(x, y, scale, rotation)`
- `lockOverlay(locked)`
- `hideOverlay()` / `showOverlay()`
- `stopOverlay()`
- `launchStillImageCamera()`
- `getCameraLaunchStatus()` where a reliable status is available

The Android plugin owns native window creation, drag/pinch handling if more reliable natively, service lifecycle, permission checks, and camera handoff. React owns the feed, import UI, wishlist, and local data orchestration.

### 8.3 Suggested data model

### PhotoItem

- `id`: stable internal UUID
- `sourceType`: `pinterest` | `local`
- `sourceId`: Pinterest Pin ID or local file identifier
- `sourceUrl`: optional source link
- `imageUri`: local URI/path used for rendering
- `thumbnailUri`: optional thumbnail URI
- `aspectRatio`: numeric width/height ratio
- `status`: `pending` | `rejected` | `wishlisted` | `recreate_selected` | `recreated`
- `importedAt`: timestamp
- `lastActionAt`: timestamp
- `shuffleBatchId` / `queuePosition`: current feed-cycle ordering

### OverlayPreferences

- `opacity`: 0.0–1.0
- `scale`: positive number
- `x`, `y`: normalized position values
- `rotation`: degrees, default 0
- `locked`: boolean

### 8.4 Service lifecycle requirements

1. User triggers Recreate while Poise is foregrounded.
2. Verify overlay special access.
3. Prepare and show the overlay while Poise is visible.
4. Start/maintain any required service in a way compliant with the device's Android version and target SDK.
5. Launch the selected native camera handler.
6. Keep the overlay active while the camera is foregrounded.
7. Stop service and release the overlay when the user closes it or the session terminates.
8. Handle activity destruction, camera crashes, screen rotation, app process recreation, and permission revocation without leaving a stuck overlay.

For Android 15-targeting apps, the order of operations matters when starting a foreground service under the `SYSTEM_ALERT_WINDOW` exemption: Android documents that a visible overlay must already be present in the relevant background-start scenario. The implementation must validate its exact lifecycle against the target SDK and OS version.

## 9. Technical constraints and feasibility gates

### 9.1 Android overlay permission and touch behavior

- `SYSTEM_ALERT_WINDOW` is special app access; the user must explicitly authorize it in Android settings.
- The app must explain why overlay access is necessary before sending the user to Settings.
- Android 12 and later restrict touch events passing through certain obscuring windows. The documented default maximum obscuring opacity is 0.8, but applications should query the system value where appropriate rather than hard-code it.
- Prefer a touchable, tightly bounded overlay window for the image and compact controls. `FLAG_NOT_TOUCH_MODAL` allows pointer events outside the window to reach windows behind it; keep the native shutter and critical camera controls outside the overlay bounds.
- Do not make the normal overlay `FLAG_NOT_TOUCHABLE`: the user needs to drag and resize the reference. A fully transparent or translucent visual alone does not guarantee touch pass-through.
- Keep the image alpha/opacity control separate from the window touch model. Validate the actual window flags, bounds, and touches using Logcat on the S23.
- Include a hide-overlay action so the user can temporarily use camera controls in the preview area that the reference occupies.
- Validate opacity, lock behavior, touch interactions, orientation, and repeated camera launches on a real Samsung device.

### 9.2 Native camera compatibility

- Use `MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA` (`android.media.action.STILL_IMAGE_CAMERA`) as the first-choice action to launch a camera in still-image mode. Android documents this action specifically for starting a still-image camera.
- Do not use `MediaStore.ACTION_IMAGE_CAPTURE` / `ACTION_IMAGE_CAPTURE` as the primary path when the product requires the user to stay in the normal camera UI for multiple shots; that action is a capture-request workflow and may return control to Poise after one image. It can be evaluated only as a fallback, not treated as equivalent.
- The still-image-camera action is a request, not a guarantee that every OEM will open the exact full-featured camera UI, preserve every lens/control, or behave identically. Confirm the resolved handler and test the Samsung Camera app, multi-shot behavior, overlay persistence, and Gallery saving on the S23 firmware in use.
- The first release must be proven on the Samsung Galaxy S23 5G.
- “Any Android brand” is a compatibility goal, not a guaranteed fact. Add more device/camera adapters only after the baseline is stable.
- Do not silently fall back to a Poise-built camera preview. That would violate the product requirement.

### 9.3 Pinterest API access and data rights

- Pinterest API requests require authenticated, authorized access and scopes.
- The documented List Pins on Board endpoint requires `boards:read` and `pins:read` and is scoped to boards owned by the authorized account or group boards shared with that account.
- A public board URL by itself does not guarantee that the app can retrieve its pins through the official API.
- Pinterest API OAuth token generation uses the app ID and client secret. Never put the client secret in the Android package or frontend bundle.
- A small secure token-exchange backend/serverless function may be required even though the Poise product otherwise has no backend.
- Review the Pinterest Developer/API Terms before implementing image collection, caching, and display. No scraping, hidden endpoints, Pinterest cookies, or credential collection.
- If API access, required board permissions, or terms approval cannot be established, ship the local multi-image import path as the reliable source. Do not fake a successful Pinterest import.

### 9.4 Device setup on macOS

The development machine is macOS. Android Studio is not currently installed. Follow the current official Tauri Android prerequisites and install the required Android Studio/JDK, SDK Platform and Platform Tools, NDK side-by-side, Build Tools, Command-line Tools, environment variables, and Rust target. For development on the physical Galaxy S23, verify its supported ABI with `adb shell getprop ro.product.cpu.abi` and initially build only the matching `aarch64-linux-android` target if it reports `arm64-v8a`. Add emulator/other ABIs only when needed. Do not promise a fixed setup duration: download sizes, Mac architecture, SDK versions, and network speed vary.

## 10. Non-functional requirements

| Area | Requirement |
|---|---|
| Reliability | No crash or stuck overlay during repeated feed-to-camera transitions. |
| Performance | Feed interactions feel immediate; imported local images should display without avoidable network waits. |
| Battery | Overlay service should run only during an active recreation session and stop cleanly afterward. |
| Memory | Large imported boards must not decode every full-resolution image simultaneously; use thumbnails in the feed and load full-resolution image for the overlay. |
| Offline | Local imports and prior decisions work without internet. Pinterest refresh/import requires connectivity unless previously cached and permitted. |
| Privacy | No Poise account, no friend tracking, no background upload of local photos. |
| Security | Store OAuth tokens securely using Android Keystore-backed storage; never expose secrets in the APK. |
| Accessibility | Provide buttons in addition to gestures, sufficient contrast, and clear permission explanations. |
| Compatibility | First validate Samsung Galaxy S23 5G; document Android version, camera app version, and device settings used. |

## 11. Acceptance criteria and release gates

### Gate 0 — Native overlay proof of concept (must pass first)

- Install a minimal Tauri 2 test app on the Samsung Galaxy S23 5G.
- Select one image from local storage.
- Request and grant overlay special access.
- Display the image above another app using an Android-native overlay window.
- Launch the phone's still-image camera using `MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA`.
- Confirm the expected Samsung Camera UI opens and supports taking multiple photos without returning to Poise after each shot.
- Confirm the overlay remains visible above the camera.
- Confirm the overlay window is bounded to the reference/control area (not full-screen), and taps on the shutter/top controls reach the camera.
- Drag and pinch-resize the image.
- Change opacity.
- Lock and hide/show the overlay.
- Capture a photo using the camera's shutter.
- Confirm the photo is saved in Gallery/Photos.
- Confirm closing Poise/ending the overlay session does not leave an orphaned window or service.

**Stop condition:** If this flow does not work on the S23, do not build the full feed. Diagnose the native Android architecture first.

### Gate 1 — Local-only complete flow

- Select multiple local images.
- See them in one randomized feed.
- Reject one and verify it stays rejected after restart.
- Wishlist one and verify it appears in Wishlist but not the current decision queue.
- Swipe up on one and launch camera with the correct image overlay.
- Capture and verify the image in Gallery.
- Return to Poise and confirm feed/wishlist state remains correct.

### Gate 2 — Pinterest integration

- Register a Pinterest developer app and confirm an approved/test access tier.
- Complete an OAuth authorization flow using only documented methods.
- Paste an accessible board URL.
- Resolve the URL to a supported board ID without HTML scraping.
- Retrieve its supported image Pins using authorized API scopes.
- Merge imported Pins with local images.
- Verify inaccessible/private/non-collaborator boards fail clearly.
- Verify expired tokens, rate limits, unsupported media, and network errors are handled.

### Gate 3 — APK handoff

- Generate a release APK using Tauri's Android build flow.
- Sign the APK with a stable release key.
- Install it on the target Samsung device from the APK file.
- Verify the overlay and camera flow in the release build (not only debug mode).
- Share the APK through a file-sharing channel such as Drive or WhatsApp.
- Document the Android install permission prompt users may see for sideloading.

### Suggested regression checklist

- 20 consecutive left/right/up feed actions without duplicate state transitions.
- 10 repeated camera launch/close sessions without a stuck overlay.
- Overlay remains usable after portrait/landscape changes or gracefully resets.
- Permission denied and permission revoked states are handled.
- Incoming call, notification shade, screen lock, and camera crash do not leave an orphan overlay.
- At least one imported Pinterest image and one local image both work as overlays.

## 12. Implementation plan for the coding agent

**The coding agent must work in this order and must not skip Gate 0.**

### Phase 1 — Environment and Tauri scaffold

1. Check macOS architecture and installed tools.
2. Install/configure Android Studio and required Android SDK components.
3. Install Rust and Tauri CLI prerequisites.
4. Initialize Tauri 2 with React + TypeScript.
5. Configure Android target and run a blank app on the S23.
6. Create release/debug build scripts.

### Phase 2 — Native overlay proof of concept

1. Create a custom Android Kotlin Tauri plugin.
2. Implement overlay permission status/request flow.
3. Implement native image overlay window.
4. Implement opacity, drag, pinch-scale, lock, hide/show, and close.
5. Launch the camera with `MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA` first; verify the Samsung Camera handler, full still-image UI, multi-shot flow, and Gallery save behavior on the S23. Evaluate other intents only as explicitly documented fallbacks.
6. Validate shutter and Gallery save behavior.
7. Record device/OS/camera-app versions and known limitations.

### Phase 3 — Local data and feed

1. Implement local database and image-file storage.
2. Implement multi-select image import.
3. Implement randomized unified feed.
4. Implement left/right/up gestures and button equivalents.
5. Implement Wishlist and empty states.
6. Add undo and persistence tests.

### Phase 4 — Pinterest integration

1. Confirm Pinterest developer-app registration/access tier and use-case eligibility.
2. Implement OAuth securely; keep client secret outside the APK.
3. Resolve pasted board URL to an accessible board using documented API capabilities.
4. Fetch supported image Pins and map them to `PhotoItem` records.
5. Implement compliant cache behavior and error handling.
6. Keep local import available if Pinterest integration is unavailable.

### Phase 5 — Polish and release

1. Finalize visual identity and onboarding.
2. Tune overlay placement for the S23 camera UI.
3. Test edge cases and regressions.
4. Build and sign the release APK.
5. Install and test the release APK on the real device.
6. Prepare a short installation note for the trip group.

## 13. Open decisions / assumptions to confirm later

These details were not fully decided during brainstorming. The coding agent should use the stated defaults and avoid blocking the first technical proof of concept:

1. **Visual design:** Exact logo, color palette, typography, and home-screen design are not finalized. The user's last description of the first-run screen was cut off.
2. **Pinterest authorization:** Confirm whether the shared board is a group/collaborative board and whether the account on the S23 is a collaborator with API-accessible permissions.
3. **Pinterest offline behavior:** Confirm whether and how Pinterest-sourced images may be cached locally under the applicable developer terms.
4. **Camera compatibility:** First target is Samsung Galaxy S23 5G. “Any brand” support needs a device test matrix; it cannot be guaranteed by one test.
5. **Wishlist return behavior:** Current default is a separate Wishlist view, with wishlisted items excluded from the current review pass.
6. **Post-capture marking:** The user may manually mark an item as recreated after returning to Poise. Automatic shutter detection is not a requirement unless a reliable cross-camera method is discovered.
7. **Overlay defaults:** Initial opacity around 50%, centered placement, and scale-to-fit are provisional defaults.
8. **Rotation/mirror/grid:** Optional enhancements; do not delay the core flow for these.
9. **iOS:** Out of scope for this MVP. Do not imply that the Android system-overlay flow is portable to iOS.

## 14. Scope guardrails for the AI coding agent

- Treat this PRD as the source of truth for the MVP.
- Do not build a custom camera preview. The user explicitly wants the native camera app.
- Do not replace the Android system overlay with a React modal or an in-app preview.
- Do not implement Pinterest scraping, undocumented endpoints, or Pinterest-cookie extraction.
- Do not hardcode OAuth client secrets in JavaScript, Rust, Kotlin resources, or the APK.
- Do not add authentication/accounts/cloud sync for Poise.
- Do not display contributor names.
- Do not add AI pose estimation, chat, social features, filters, or editing tools to the MVP.
- Do not silently mark a photo as captured; use a manual completion action if needed.
- Build and test the smallest end-to-end vertical slice before adding polish.
- If a requirement is technically blocked, report the exact Android/Pinterest limitation and propose a compliant alternative. Never fake the behavior.

## 15. Official technical references

These references were checked on 23 December 2026. The coding agent must re-check the latest documentation during implementation.

1. **Tauri Android prerequisites:** https://v2.tauri.app/start/prerequisites/  
   Covers Android Studio, Java, SDK/NDK, environment variables, and Rust targets.
2. **Tauri mobile plugin development:** https://v2.tauri.app/develop/plugins/develop-mobile/  
   Covers native Kotlin Android plugin implementation and invoking plugin commands from the Tauri app.
3. **Tauri CLI / Android build:** https://v2.tauri.app/reference/cli/  
   The `tauri android build` command can generate APK and AAB outputs; `--apk` requests APK output.
4. **Android `SYSTEM_ALERT_WINDOW` permission:** https://developer.android.com/reference/android/Manifest.permission#SYSTEM_ALERT_WINDOW  
   Describes special access for `TYPE_APPLICATION_OVERLAY` windows and explicit user approval.
5. **Android 12 touch restrictions:** https://developer.android.com/about/versions/12/behavior-changes-all#untrusted-touch-events  
   Describes restrictions on untrusted touch events through obscuring overlays.
6. **Android 15 overlay/foreground-service behavior:** https://developer.android.com/about/versions/15/behavior-changes-15  
   Documents the visible-overlay requirement in the applicable foreground-service background-start scenario.
7. **Android camera intents:** https://developer.android.com/guide/components/intents-common#Camera  
   Describes camera intents for delegating capture to another camera application.
8. **Pinterest OAuth:** https://developer.pinterest.com/docs/getting-started/set-up-authentication-and-authorization/  
   Covers authenticated API requests, app ID/client secret, OAuth redirects, access tokens, and scopes.
9. **Pinterest List Pins on Board:** https://developer.pinterest.com/docs/api/v5/boards-list_pins/  
   Documents board-pin retrieval, required scopes, and board access conditions.
10. **Pinterest API access tiers:** https://developer.pinterest.com/docs/key-concepts/access-tiers/  
    Covers Trial and Standard access and differences in limits.
11. **Pinterest Developer/API Terms:** https://developers.pinterest.com/terms/  
    Governs permitted use of Pinterest developer materials and Pinterest data.



## 16. Engineering review addendum (version 1.1)

This section incorporates a technical review and supersedes earlier generic camera/overlay instructions wherever they conflict.

### 16.1 Camera launch strategy

- First-choice Android action: `MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA`, whose action string is `android.media.action.STILL_IMAGE_CAMERA`.
- This action is documented by Android for launching a camera in still-image mode. It is a better fit for Poise's desired normal camera session than the one-shot `ACTION_IMAGE_CAPTURE` request/return workflow.
- Do not claim that this guarantees Samsung's full camera UI, all lenses, or every vendor control. The S23's actual resolved activity and behavior must be verified on-device. Store the tested Android version, One UI version, Samsung Camera version, and handler package in the Gate 0 report.
- Keep the standard Android intent route as the default implementation. If an explicit Samsung package route is needed after testing, isolate it behind a device adapter and retain the standard intent fallback. Do not hard-code a private Samsung activity as the only route.

### 16.2 Bounded overlay and touch model

- The overlay must not be a full-screen transparent window. Its `WindowManager.LayoutParams` dimensions should track the reference image bounds plus compact controls.
- Keep the overlay bounded to the central camera preview area. The Samsung shutter, zoom, ratio, and top-row controls must remain outside the overlay window's hit-test bounds wherever the camera layout permits.
- The overlay must be touchable inside its own bounds so the user can drag, scale, lock, and operate controls.
- Use a validated non-modal touch configuration (such as `FLAG_NOT_TOUCH_MODAL`; `FLAG_NOT_FOCUSABLE` also implies non-modal behavior) so pointer events outside the overlay window can reach the camera behind it.
- Do not use `FLAG_NOT_TOUCHABLE` as the standard interactive overlay implementation. Android 12+ restricts touches passing through untrusted application overlays; the documented maximum obscuring opacity defaults to 0.8, and combined overlay opacity matters. Query the system maximum where relevant and test the actual `LayoutParams.alpha` behavior.
- Distinguish the image's visual alpha from the overlay window's `LayoutParams.alpha`. The user-facing opacity slider should change the image's visual opacity; it must not be treated as proof that system-level touch occlusion rules are satisfied.
- If the reference overlaps a native camera control, the control may not be tappable. The app must let the user move/resize or hide the overlay rather than promising transparent touch-through.

### 16.3 Android Sharesheet as another intake path

Add an additional, low-friction way to send content into Poise from another Android app:

- Register an Android `ACTION_SEND` intent filter for supported image MIME types and shared text/URLs.
- Register `ACTION_SEND_MULTIPLE` for multiple images and, where the sender supports it, multiple shared items.
- Handle `EXTRA_STREAM`, `EXTRA_TEXT`, and `ClipData` safely; copy/read content URIs while the granted URI permissions are valid.
- When a user shares an image file from Gallery or another app, import it into the local Poise library and add it to the same unified feed.
- When Pinterest shares only a URL, treat it as a URL. Do not assume the Pinterest app will share the underlying image bytes. Send the URL through the official, authenticated Pinterest integration if supported; otherwise explain that the pin could not be imported and preserve the multi-file local picker fallback.
- Sharesheet intake supplements the required pasted-board URL and local multi-image picker. It does not replace either one and does not authorize scraping Pinterest.

### 16.4 macOS Android build scope

- Install Android Studio and the current SDK/NDK components required by the current Tauri 2 documentation.
- Confirm the physical S23 ABI before choosing targets. For an `arm64-v8a` device, add `aarch64-linux-android` and initially build only that Android ABI to reduce compile work.
- Do not add `armv7`, `x86`, or `x86_64` targets until emulator testing or distribution requirements justify them.
- Do not treat a 30–60 minute setup estimate as a requirement or guarantee; installation time varies by machine, SDK downloads, licenses, and network.

### 16.5 Revised Gate 0 pass criteria

Gate 0 passes only when the following full sequence works on the physical Samsung Galaxy S23 5G:

1. Start Poise and select one local reference image.
2. Grant Android's special draw-over-other-apps permission through the system Settings flow.
3. Start a bounded, touchable Android-native overlay window containing the image and a compact control pill.
4. Launch `MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA`.
5. Verify the Samsung Camera UI appears and remains in a normal still-camera session for multiple captures.
6. Drag, pinch-scale, adjust image opacity, lock/unlock, hide/show, and close the overlay.
7. Verify camera touches outside overlay bounds—including the shutter—are delivered to the camera.
8. Capture multiple photos using Samsung Camera and verify each appears in Gallery/DCIM.
9. Close the session and verify that the overlay/service is removed cleanly.
10. Repeat the sequence after app restart and after revoking/re-granting overlay permission.

If any pass criterion fails, report the exact device state, Android/One UI/camera versions, permission state, intent resolved component, overlay flags/dimensions/alpha, Logcat errors, and reproducible steps. Do not start feed polish or Pinterest API work until the blocker is understood.

### 16.6 Updated official references

12. **Android MediaStore reference — `INTENT_ACTION_STILL_IMAGE_CAMERA`:** https://developer.android.com/reference/android/provider/MediaStore#INTENT_ACTION_STILL_IMAGE_CAMERA
13. **Android common intents — start a camera in still-image mode:** https://developer.android.com/guide/components/intents-common#StartStillImageCamera
14. **Android `WindowManager.LayoutParams` — `FLAG_NOT_TOUCH_MODAL`, `FLAG_NOT_TOUCHABLE`, and obscuring opacity:** https://developer.android.com/reference/android/view/WindowManager.LayoutParams
15. **Android 12 behavior changes — untrusted touch events:** https://developer.android.com/about/versions/12/behavior-changes-all#untrusted-touch-events
16. **Android receiving shared content:** https://developer.android.com/training/sharing/receive
17. **Android `Intent.ACTION_SEND_MULTIPLE`:** https://developer.android.com/reference/android/content/Intent#ACTION_SEND_MULTIPLE
18. **Tauri 2 prerequisites:** https://v2.tauri.app/start/prerequisites/


---

## Final product definition

Poise is an Android trip-photography companion. It turns a shared set of pose inspirations into a randomized three-action feed. The user rejects images they do not want, saves interesting images to a Wishlist, or super-likes an image to launch the native camera with that image displayed as an adjustable system overlay. The user then aligns the real scene with the reference and captures the photograph using the phone's native camera.

**The first engineering milestone is not the Pinterest feed. It is proving that a Tauri 2 app can keep a properly authorized Android system overlay visible above the Samsung Galaxy S23 5G's native camera while preserving reliable camera capture.**
