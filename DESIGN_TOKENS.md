# Poise — Design Tokens (forensically sampled from `inspiration.webp`)

Source image: `inspiration.webp`, 1024×768 RGB. Every hex below was sampled
from image pixels with Python/Pillow (median/common-colour over defined
regions + row/column scans). No colours were guessed. Where the sampling
median and the purest glyph-interior pixel differ (anti-aliased text/fills),
both are listed and the implemented value is named.

## Sampled palette

| Token | Sampled evidence | Implemented |
|---|---|---|
| Canvas (outside phones, grid) | corners `#000000`, top-mid `#1D1D1D` | — (app fills screen; see bg) |
| Phone screen base | centre phone right-edge column ≈ `#1F2125` (y560), `#202226` top bar, `#212325` mid; dominant chip colour `#1F2125` (5607 px in chip row) | `--bg: #1F2125` |
| Deep matte edge | bottom of onboarding `#1F2124`, phone shadow areas `#131315`-range per brief | `--bg-deep: #131315` |
| Card/chip surface | chip dominant `#1F2125`, chip median `#1F2125`; brief range `#232327/#2A2A2E` for raised surfaces | `--surface: #232327`, `--surface-2: #2A2A2E` |
| Onboarding gradient (top→bottom, sampled at x≈86–96 inside left phone) | `#B1300E` (top dominant region) → `#932C14` (y180) → `#8E2A13` → `#702619` (y300) → `#49221F` (y390) → `#2C2022` (y480) → `#232122` (y540) → `#1F2125` (y600+) | `linear-gradient(180deg,#B1300E 0%,#952C12 22%,#702619 42%,#48231F 62%,#2C2022 80%,#1F2125 100%)` |
| Headline white | text pixels median `#FFFBFB` | `#FFFFFF` on `#FFFBFB`-white |
| Headline accent (“Perfect”) | orange glyph pixels: median `#DF5A24`, common interior `#E85B22` | `--accent-coral: #E85B22` |
| Feed Reject circle (×) | region median `#DA370F`, saturated centre `#EB4B00`/`#EC4F00` | gradient `#F04E00 → #D93808` |
| Feed Recreate circle (center) | region median `#7B32C8`, highlight `#8038CD` | gradient `#8B3DDE → #7B32C8` |
| Feed Wishlist circle (♥) | region median `#72A632`, highlight `#86B337` | gradient `#86B337 → #6FA02E` |
| Onboarding CTA inner circle | region median `#DF340A` | same red-orange gradient as Reject |
| Onboarding floating badges | red `#DC3508`, blue `#2B89F3`, purple `#8237CD` | `--badge-red:#DC3508; --badge-blue:#2B89F3; --badge-purple:#8237CD` |
| Status green dot | `#40D648` | `--status-green:#40D648` |
| Muted label gray | subtitle text median `#9A989C` | `--muted:#9A989C`, `--faint:#6E6E73` |
| Hairline border | chip/phone edges ≈ white 12% (brief) | `rgba(255,255,255,0.12)` |
| Translucent badge pill on photo | region median `#0D0606` (near-black) | `rgba(8,8,10,0.55)` + `backdrop-filter: blur(8px)` |
| Hero photo backgrounds (in-content, not UI chrome) | centre card saturated median `#F75903`, right card `#E6051B` | n/a (photography) |
| Bottom rust glow (outside phones) | `#6D1704`–`#7C2711` | `--glow-rust: rgba(124,39,17,.55)` radial behind onboarding |

## Geometry (measured in the 1024×768 reference, then scaled)

Centre phone screen ≈270px wide in the image → scale to a 411 CSS-px
Android viewport ≈ ×1.52.

| Element | Measured in reference | Implemented (CSS px) |
|---|---|---|
| Feed action circles (×/camera/♥) | saturated run ≈23×35px at (454,512,569; y≈533), centres 57–58px apart → ≈53px at ×1.52 | **60px** circles (brief spec 58–62px), `border-radius:50%` |
| Top-bar circular icon buttons | ≈27px dia. → ≈41px | **42px** (feed header), **40px** (detail/settings header), `border-radius:50%`, 1px `rgba(255,255,255,.12)` outline |
| Onboarding CTA inner circle | saturated run 107–131px (≈25px) → ≈38px | **48px** (brief spec 46–48px), `border-radius:50%` |
| Onboarding CTA pill | full-width pill, height ≈44px in image → ≈67px | height **64px**, `border-radius:9999px` |
| Main feed card | screen-filling card ≈245px wide, radius ≈18px in-image → ≈27px | **28px** |
| Hero detail card | ≈235px wide, radius ≈18px → ≈27px | **28px** |
| Onboarding tilted cards | radius ≈17px → ≈26px | **26px**, tilts **−10° / +8°** |
| Floating badges (purple/blue/red) | ≈20px dia. → ≈30px | **34px** circles, white glyph |
| “Match 86%”→pose badge, chips, interests | pill ≈64×16px in-image | `border-radius:9999px`, padding 6px 12px, 12px text |
| Right-edge vertical indicator | thin white bar on card right edge | 4×56px, `border-radius:9999px`, white 85% |
| Card bottom scrim | near-black `#070604` at card bottom | `linear-gradient(transparent, rgba(0,0,0,.72))` |
| Avatar/top-left thumb circle | ≈18px dia. | **42px** circle button containing thumbnail |

Shadows: soft `0 12px 32px rgba(0,0,0,.45)` on cards; coloured buttons get a
same-hue glow `0 8px 24px rgba(<hue>,.35)`. Icon strokes 2px (1.8–2.2 range).

## Typography (geometric sans — system stack, Roboto on Android)

| Role | Size / weight / tracking |
|---|---|
| Wordmark “Poise” | 15px / 700, white, centred |
| Onboarding headline | 34px / 800, line-height 1.12, centred; accent word coral |
| Subtitle | 14px / 400, `--muted`, line-height 1.45, centred |
| Feed header eyebrow (“Active Deck”) | 11px / 600, `--muted` |
| Feed header count (“N poses left”) | 15px / 700, white |
| Card title (“Pose #4”) | 21px / 700, white + 8px status dot |
| Card subtitle | 12.5px / 400, `rgba(255,255,255,.72)` |
| Badge/chip text | 12px / 600 |
| Micro-heading (“OVERLAY DEFAULTS”…) | 11px / 700, uppercase, letter-spacing .14em, `--muted` |
| Body | 14px / 400, `#EDEDEF` |
| Bottom nav labels | none in reference (icons only) — icons 23px, active `#FFFFFF`, inactive `#8E8E93`-ish (`--faint` lightened to `#7C7C82` for legibility) |

Safe areas: top padding `max(14px, env(safe-area-inset-top))`, bottom nav
padding-bottom `max(10px, env(safe-area-inset-bottom))`; `viewport-fit=cover`.

## Intentional adaptations (PRD-required, documented in UI_DIFF_REPORT.md)

- Wordmark `Connexa` → `Poise`; headline `Find Your Perfect Match` →
  `Frame Your Perfect Pose` (same split-accent structure).
- No person names anywhere (FEED-07): card titles are `Pose #N`, onboarding
  card labels are `Pose #1/#2`, subtitles are functional (`Swipe up to line up`).
- Centre purple gift glyph → camera/frame glyph (Recreate); mail glyph in
  bottom nav → Import/Library image glyph; verified-badge glyph on detail
  title → overlay-ready indicator. Shapes/colours unchanged.
