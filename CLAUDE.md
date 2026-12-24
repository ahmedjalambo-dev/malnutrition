# Malnutrition z-score app (Gaza, children 5-17 years)

Offline Flutter app for nurses. Inputs: sex, date of birth, measurement date,
weight (kg), height (cm), MUAC (mm), oedema, winter clothes. Outputs:
BMI, BMI-for-age z-score, weight-for-age z-score (5-10 years only), MUAC
category, overall category (SAM / MAM / normal), enrolment and referral flags.

## Source of truth

`docs/guideline.pdf`: "Outpatient acute malnutrition screening and management
guidelines for children 5-17 years, Gaza, May 2026". Above all its z-score
tables on pages 7-14 (BMI-for-age, boys 7-10, girls 11-14), then pages 15-18
(weight-for-age 5-10 years) and Table 2 on page 3 (MUAC cut-offs).
If code, comments or anything else disagrees with the PDF, the PDF wins.

## Hard rules

1. The printed guideline tables decide the category. They are stored exactly
   as printed in `packages/malnutrition_zscore/assets/guideline/`.
   - value < printed -3 SD  -> SAM
   - value < printed -2 SD  -> MAM
   - otherwise              -> normal
2. BMI and weight are rounded to one decimal (half up) before comparing with
   the table, because the table has one decimal.
3. The WHO LMS equation (`assets/who/`) only produces the z-score number shown
   to the nurse. If it disagrees with the table on a cut-off line, the table
   wins and the app shows the "on the cut-off line" notice.
4. Never edit any file in `assets/guideline/`, `assets/who/` or
   `assets/muac_cutoffs.json`, and never change a cut-off, age range or
   clinical rule, without asking the user first.
5. Fully offline: no internet permission, no network calls, no analytics.
6. Do not store children's data in version 1.
7. Age = completed months (5:3 = 63 months). Programme ages: 60-215 months.
   BMI-for-age from 61 months; weight-for-age 61-120 months only.
8. When the guideline is unclear, ask the user. Do not guess.
9. Weight or height not measured: MUAC is required and is enough for
   admission (guideline page 3). BMI-for-age is then left out and the result
   says so; weight-for-age still counts if the weight is known.

## Layout

- `packages/malnutrition_zscore/`: tested calculation package (pure Dart logic
  plus JSON assets). The app depends on it with a path dependency.
- `lib/`: the Flutter app (UI only; no clinical logic here).
- `docs/guideline.pdf`: the guideline.

## Branches

`feature/...` -> `dev` -> `main`. A push to `main` publishes to
the nurses at once (GitHub Pages), so merge `dev` into `main` only after the
user has tested and agreed.

The user tests locally; there is no published test version (user's decision,
no Cloudflare and no second repository).

- Web: `flutter run -d chrome --dart-define=APP_CHANNEL=dev`
- Web, with the loading screen and offline copy (not active in `flutter run`):
  `tool\build_web.ps1 -Dev`, then `python -m http.server 8080 -d build/web`
  and open http://localhost:8080
- Android phone over USB: `flutter run --dart-define=APP_CHANNEL=dev`
  (installs "Malnutrition DEV" next to the real app)
- Do not publish a test version on ahmedjalambo-dev.github.io: it would share
  browser storage with the nurses' version, and `web/sw.js` would delete their
  offline copy.

## Commands

- `cd packages/malnutrition_zscore && flutter test`: calculation tests
- `flutter test`: app tests
- `flutter analyze`
- `powershell -ExecutionPolicy Bypass -File tool\build_release.ps1`: release
  APKs for phones (arm64 for everyone, armeabi-v7a for old 32-bit phones),
  split per ABI with debug symbols kept out in `build/debug-info`
- `powershell -ExecutionPolicy Bypass -File tool\build_web.ps1 [-BaseHref /path/]`:
  offline web version (PWA) for iPhone "Add to Home Screen". Output
  `build/web`, upload as-is to a static HTTPS host. The engine is bundled (no
  CDN); `web/sw.js` saves the files on first open, one by one, so a dropped
  download continues instead of starting again; the script fills its file
  list (with SHA-256 and sizes) and fails if an external address appears.
  `web/index.html` shows the progress and starts the app when all required
  files are saved. Internet is needed only for the first install and updates.
  - `canvaskit.wasm` and `main.dart.js` are also published in 512 KB parts
    (`*.part-000.wasm`, `*.part-000.js`). `sw.js` downloads the parts, checks
    and saves each one, then joins them. Keep the originals published too:
    browsers without a service worker (private browsing) use them. The parts
    must keep the file extension, or GitHub Pages sends them uncompressed.
  - Files the app opens without (`OPTIONAL` in `sw.js`: NOTICES, OFL.txt,
    `icons/`, favicon, manifest) are fetched quietly after the first frame and
    are not in the progress total.
  - On iPhone/iPad in a browser with nothing saved yet, `web/index.html`
    shows the "Add to Home Screen" guide before the download. Its texts,
    browser rules and "seen" flag are copies of `lib/l10n/strings.dart` and
    `lib/install/`; `test/install_guide_test.dart` fails if they differ.
  - The unused Font Awesome "Regular" font is removed from the build; it stays
    by itself if an icon ever uses it.
- `node tool/sw_test.mjs`: tests of `web/sw.js` (also run before publishing)
- `python -I tool/subset_fonts.py check`: every character the app uses is in
  the bundled fonts; run it after adding text with new symbols (Inter is cut
  down to Latin, digits and symbols; `make` rebuilds it)
- `python -I tool/make_icons.py generate`: redraws the logo (measuring tape)
  into every Android/web icon size and `assets/brand/logo.png`;
  `preview <out.png>` renders a review sheet first.

## Open decisions (waiting for the nutrition team)

See `packages/malnutrition_zscore/README.md`: clothes correction at exactly
10 years.

Approved by the nutrition team (December 2026): SAM below -3 SD, "borderline"
MUAC for boys 14+ (less than 5 mm above the cut-off), rounding to one decimal,
MUAC only at age 60 months.
