# poise

> **LightHouse × Serverpod Hackathon** — *Track 02: Superpowers in Your Pocket*

A real-time aesthetic pose-matching camera app powered by **Flutter**, **Riverpod**, **on-device ML Kit Pose Detection**, **accelerometer tilt-leveling**, and a **Serverpod 4** backend with embedded **PostgreSQL**, authentication, and file storage.

---

## Current Project Status

| Feature | Status | Details |
| :--- | :--- | :--- |
| **Feature 1 — Pose Templates & Community Feed** | ✅ **Complete & Verified** | `PoseTemplate` model, PostgreSQL migration, auto-seeded 6 starter poses (`builtin://` vector blueprints), category filtering, auth-gated upload flow (`getUploadDescription` → `FileUploader` → `verifyUpload` → `createTemplate`), and Riverpod feed UI. |
| **Feature 2 — Live Pose Matcher Camera & Tilt Leveler** | ✅ **Complete & Verified (Android)** | Camera permission rationale screen, `PoseDetectionMode.stream` (`base`) with `_isBusy` lock + 180ms throttle, 8-joint angle comparison (`likelihood >= 0.6`), 3-frame lock debounce (`>= 85%`) with green tick + haptic pulse, `sensors_plus` horizon leveler (100ms throttle), local gallery reference picker, and real `PoseDetectionMode.single` (`accurate`) angle extraction on upload. |
| **Feature 4 — Publish & Live Leaderboard** | 🟡 **Code Complete (Migration Pending)** | `PoseMatch` model, `PoseMatchEndpoint`, WebP compression (`flutter_image_compress`, quality 75, max 1080px, Web fallback), `PublishMatchSheet`, `LeaderboardScreen` (`Top Scores` / `Recent` toggle), and `PoiseShellScreen` bottom navigation bar are all written and formatted. **Needs `Ctrl+M` (Create & Apply Migration) + `Ctrl+Shift+R` (Full Restart) in Serverpod App Studio** to regenerate `PoseMatch` / `client.poseMatch` and create the `pose_match` table. |
| **Feature 3 — Reel Shot-List & Animated Preview** | 🟡 **Core Engine Complete (UI Pending)** | Pure-Dart `ReelCutDetector` engine (Wasserstein-1 / CDF histogram cut detection, `< 3s` & zero-cut even-spacing fallbacks, gapless segment timing, `segmentIndexAt` sync helper) is built and unit-tested (`5/5` passing). **Next up:** UI screens for local MP4 import, sequential shot-list capture, and native animated preview synced to original video audio. |

---

## Architecture & Package Structure

```text
poise/
├── poise_server/          # Serverpod 4.2 backend (models, endpoints, migrations, auth, storage)
│   └── lib/src/
│       ├── models/
│       │   ├── pose_template.spy.yaml
│       │   ├── pose_match.spy.yaml
│       │   ├── upload_descriptor.spy.yaml
│       │   └── poise_exception.spy.yaml
│       └── endpoints/
│           ├── pose_template_endpoint.dart
│           └── pose_match_endpoint.dart
├── poise_client/          # Auto-generated type-safe Dart RPC client (NEVER hand-edit)
└── poise_flutter/         # Flutter app (Riverpod, ML Kit, Camera, Sensors, Web-safe stubs)
    ├── lib/
    │   ├── core/
    │   │   ├── constants/pose_constants.dart
    │   │   ├── theme/poise_theme.dart
    │   │   └── utils/
    │   │       ├── pose_angle_math.dart            # 8-joint atan2 math, NaN guards, PoseMatchDebouncer
    │   │       ├── pose_ml_service*.dart           # Conditional import (ML Kit on mobile, safe stub on Web)
    │   │       ├── image_compress_service*.dart    # Conditional import (WebP on mobile, pass-through on Web)
    │   │       └── reel_cut_detector.dart          # CDF/Earth-Mover cut detection & segment timing engine
    │   ├── providers/
    │   │   ├── client_provider.dart                # Serverpod Client + reactive auth state
    │   │   ├── pose_templates_provider.dart        # AsyncNotifier for reference library
    │   │   ├── captured_shot_provider.dart         # Local captured shots ready to publish
    │   │   └── leaderboard_provider.dart           # AsyncNotifier for Top / Recent leaderboard
    │   ├── widgets/
    │   │   ├── pose_silhouette_view.dart           # Built-in vector blueprint painter + network image loader
    │   │   ├── tilt_level_indicator.dart           # Live horizon bar (green within ±3°)
    │   │   └── match_score_badge.dart              # Live % score, 3-frame lock dots, coaching hint
    │   └── features/
    │       ├── home/poise_shell_screen.dart        # Bottom nav: Library | Leaderboard
    │       ├── templates/
    │       │   ├── pose_feed_screen.dart
    │       │   └── create_template_sheet.dart
    │       ├── camera/pose_camera_screen.dart
    │       └── leaderboard/
    │           ├── publish_match_sheet.dart
    │           └── leaderboard_screen.dart
    └── test/
        ├── pose_angle_math_test.dart               # 8/8 passing
        └── reel_cut_detector_test.dart             # 5/5 passing
```

> **Strict rule:** Never hand-edit `lib/src/generated/` or `lib/src/protocol/`, and never commit `config/passwords.yaml` or API keys (ignored in `.gitignore`).

---

## End-to-End Pipelines & Flow

### 1. Request Flow
```mermaid
flowchart LR
    A[Flutter UI + Riverpod] --> B[Generated poise_client]
    B --> C[Serverpod Endpoint]
    C --> D[(PostgreSQL)]
    C --> E[Serverpod Public Storage]
```

### 2. Live Pose Matching Pipeline (Feature 2)
```mermaid
flowchart TD
    A[Pick Reference Pose\nCommunity Template OR Local Gallery] --> B[Target 8 Joint Angles\nML Kit single/accurate on mobile]
    B --> C[Camera Permission Rationale Screen]
    C --> D[Live Camera Stream]
    D --> E{_isBusy lock &\n180ms throttle}
    E --> F[ML Kit stream/base\nFilter likelihood >= 0.6]
    F --> G[PoseAngleMath.computeMatchScore\nNaN-safe 8-joint comparison]
    G --> H{PoseMatchDebouncer\n>= 85% x 3 frames?}
    H -- Yes --> I[Green Tick + Haptic Pulse\nCapture Shot + Tilt Level State]
    H -- No --> J[Live % Score + Coaching Hint]
```
In parallel, `sensors_plus` updates `TiltLevelIndicator` (throttled to `100ms`), turning green (`LEVEL`) when roll is within `±3°`. `WidgetsBindingObserver` pauses/resumes the image stream cleanly when backgrounding the app.

### 3. Secure Upload & Publish Pipeline (Features 1 & 4)
```mermaid
flowchart LR
    A[CapturedPoseShot] --> B[WebP Compress\nquality 75, max 1080px\nmobile only]
    B --> C[getMatchUploadDescription\nauth required, scoped path]
    C --> D[FileUploader.uploadByteData]
    D --> E[verifyMatchUpload\nownership check]
    E --> F[publishMatch\nscore 0–100 validated]
    F --> G[(PostgreSQL pose_match)]
    G --> H[LeaderboardScreen\nTop Scores / Recent]
```

### 4. Reel Cut-Detection Engine (Feature 3 — Core Ready)
- Computes a normalized 16-bin grayscale luminance histogram per sampled frame.
- Measures **normalized 1D Earth-Mover (Wasserstein-1 / CDF) distance** between consecutive frames (immune to small lighting drift crossing bin edges).
- Caps shot lists to **3–4 gapless segments** with minimum spacing enforcement.
- Automatically falls back to **evenly spaced segments** for short (`< 3s`) or single-take (zero-cut) videos.
- Exposes `segmentIndexAt(segments, position)` for drift-free audio/visual playback sync.

---

## Backend Endpoints & Authorization

### `PoseTemplateEndpoint`
| Method | Auth | Notes |
| :--- | :--- | :--- |
| `listTemplates` | Public | Optional `category` filter, auto-seeds 6 starter poses if empty |
| `getTemplate` | Public | Fetches a single template by ID |
| `getUploadDescription` | Required | Server-scoped path `templates/$userId/<uuid>.<ext>`, ext allowlist (`png/jpg/jpeg/webp`) |
| `verifyUpload` | Required | Verifies path prefix matches caller, returns public URL |
| `createTemplate` | Required | Validates title, category, URL scheme (`http/https/builtin`), and finite `0–180°` `anglesJson` |
| `deleteTemplate` | Owner only | Deletes only if `createdByUserId == caller` |

### `PoseMatchEndpoint`
| Method | Auth | Notes |
| :--- | :--- | :--- |
| `getMatchUploadDescription` | Required | Server-scoped path `matches/$userId/<uuid>.webp` |
| `verifyMatchUpload` | Required | Verifies path prefix matches caller, returns public URL |
| `publishMatch` | Required | Validates name, finite score `0–100`, URL scheme, and optional `templateId` existence |
| `listLeaderboard` | Public | `sortBy: 'top'` (`matchScore DESC`) or `'recent'` (`createdAt DESC`), optional `templateId` |
| `deleteMatch` | Owner only | Deletes only if `createdByUserId == caller` |

---

## Verification Status

- **`flutter test`** (`poise_flutter/test/`): **13 / 13 passed**
  - `pose_angle_math_test.dart`: 8/8 passed (exact match, occluded landmarks ignored, empty/`NaN`/`Infinity` safety, `parseAnglesJson`, right-angle math, 3-frame lock debounce & reset).
  - `reel_cut_detector_test.dart`: 5/5 passed (sharp cut detection, `< 3s` fallback, zero-cut fallback, zero-duration safety, `segmentIndexAt` sync).
- **`dart format`**: All server, Flutter, and test files formatted cleanly.
- **`dart analyze`**: **0 warnings / 0 code bugs.** Only pending symbols are generated `PoseMatch` / `client.poseMatch` until you run `Ctrl+M` + `Ctrl+Shift+R` in Serverpod App Studio.

---

## Teammate Quickstart Checklist

1. Open the repo in **Serverpod App Studio** (manages the runner, embedded PostgreSQL, and Web preview automatically).
2. Press **`Ctrl+M`** (Server → Create & Apply Migration) to regenerate `PoseMatch` / `client.poseMatch` and create the `pose_match` table.
3. Press **`Ctrl+Shift+R`** (Full Restart) to launch the preview with `flutter_image_compress` and the updated client.
4. For real-phone testing (Android `minSdk >= 21`, required for live ML Kit + camera + accelerometer):
   - Connect your Android phone and run against your PC's LAN Serverpod URL:
     `--dart-define=SERVER_URL=http://<YOUR_PC_LAN_IP>:8080/`
5. Run unit tests anytime with:
   ```bash
   flutter test poise_flutter/test
   ```

### Next Steps for the Team
1. Run `Ctrl+M` + `Ctrl+Shift+R` and verify Feature 4 end-to-end (capture → compress → upload → Leaderboard).
2. Build **Feature 3 UI screens** (local MP4 picker → `ReelCutDetector` shot list → sequential camera capture → native animated preview synced to original video audio).
3. Publish to **Serverpod Cloud** from Serverpod App Studio's side panel before the 3-minute hackathon demo.
