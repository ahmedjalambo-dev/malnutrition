# Malnutrition z-score calculator (Gaza, children 5–17 years)

حاسبة سوء التغذية للأطفال 5–17 سنة حسب دليل غزة للعيادات الخارجية (مايو 2026). تعمل بدون إنترنت.

An offline Flutter app for nurses. From sex, date of birth, weight, height,
MUAC, oedema and winter clothes it gives the BMI, the BMI-for-age z-score,
the weight-for-age z-score (5–10 years), the MUAC category, and the overall
result (SAM / MAM / normal) with programme eligibility and referral notices.
Arabic (right-to-left) with an English toggle.

**Web version (iPhone, installable, works offline):**
https://ahmedjalambo-dev.github.io/malnutrition/
Open it in Safari → Share → *Add to Home Screen* → open it once while online.

> Decision support tool. Clinical judgement comes first.

## Source of truth

"Outpatient acute malnutrition screening and management guidelines for
children 5–17 years, Gaza, May 2026". Its printed z-score tables decide the
category; they are stored exactly as printed in
`packages/malnutrition_zscore/assets/guideline/`. The guideline PDF itself is
not in this repository. Rules for working on the code are in
[CLAUDE.md](CLAUDE.md).

## Layout

- `packages/malnutrition_zscore/` – the tested calculation package (pure Dart
  plus JSON tables). See its [README](packages/malnutrition_zscore/README.md),
  including the decisions still waiting for the nutrition team.
- `lib/` – the Flutter app (UI only, no clinical logic).
- `web/` – web shell and the offline service worker (`sw.js`).
- `tool/` – release build scripts and the logo generator (`make_icons.py`).
- `lib/install/` – web only: detects iPhone Safari for the
  "Add to Home Screen" guide. On the first visit `web/index.html` shows the
  same guide before anything is downloaded.

## Commands

```sh
cd packages/malnutrition_zscore && flutter test   # calculation tests
flutter test                                      # app tests
flutter analyze

# Android: small APKs per phone type (arm64 for everyone, armeabi-v7a for old phones)
powershell -ExecutionPolicy Bypass -File tool\build_release.ps1

# Web (PWA): output in build/web
powershell -ExecutionPolicy Bypass -File tool\build_web.ps1 -BaseHref /malnutrition/
```

The first download (about 4 MB) continues after a dropped connection: the two
large files are saved in small parts (`web/sw.js`), and licences and icons are
fetched after the app has opened.

Every push to `main` runs all tests and, if they pass, publishes the web
version to GitHub Pages (`.github/workflows/pages.yml`).

## Privacy

No internet permission on Android, no network calls, no analytics, and no
children's data is stored. The web version needs the internet only to install
and to update.
The only links in the app are the developer's profile pages in the footer;
they open in the browser or the platform's app only when tapped.
