# Builds the offline web version (PWA) for iPhone "Add to Home Screen".
#
# Output: build\web  -> upload this folder as-is to any static HTTPS host.
#
#   -BaseHref  the path the site is served from, e.g. "/malnutrition/" for a
#              GitHub Pages project site. Default "/" (site root).
#   -Dev       test version (dev branch): marked DEV in the app name, the
#              browser tab and the footer. Never publish it for nurses, and
#              never on the same address (sw.js would delete their copies).
#
# Run from anywhere:
#   powershell -ExecutionPolicy Bypass -File tool\build_web.ps1
#   powershell -ExecutionPolicy Bypass -File tool\build_web.ps1 -BaseHref /malnutrition/

param([string]$BaseHref = '/', [switch]$Dev)

$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')

# 1. Build. --no-web-resources-cdn keeps the rendering engine in the app
#    (by default Flutter downloads it from Google, which breaks offline use).
#    build\web is removed first: Flutter's incremental build can drop files
#    such as manifest.json when the build settings change between builds.
if (Test-Path 'build\web') { Remove-Item 'build\web' -Recurse -Force }
$flutterArgs = @('build', 'web', '--release', '--no-web-resources-cdn')
if ($BaseHref -ne '/') { $flutterArgs += @('--base-href', $BaseHref) }
if ($Dev) { $flutterArgs += '--dart-define=APP_CHANNEL=dev' }
flutter @flutterArgs
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$out = (Resolve-Path 'build\web').Path

foreach ($f in 'index.html', 'manifest.json', 'flutter_bootstrap.js', 'main.dart.js', 'canvaskit\canvaskit.wasm') {
    if (-not (Test-Path (Join-Path $out $f))) { throw "Build output incomplete: $f missing" }
}

# Test version: DEV in every name a tester sees, and hidden from search.
if ($Dev) {
    $changes = @(
        @('manifest.json', '"name": "', '"name": "DEV '),
        @('manifest.json', '"short_name": "Malnutrition"', '"short_name": "Malnutrition DEV"'),
        @('index.html', 'apple-mobile-web-app-title" content="Malnutrition"', 'apple-mobile-web-app-title" content="Malnutrition DEV"'),
        @('index.html', '<title>', '<meta name="robots" content="noindex"><title>DEV '),
        @('index.html', '<div class="name">', '<div class="name">DEV ')
    )
    foreach ($c in $changes) {
        $path = Join-Path $out $c[0]
        $text = [IO.File]::ReadAllText($path)
        if (-not $text.Contains($c[1])) { throw "DEV name not applied: '$($c[1])' missing in $($c[0])" }
        [IO.File]::WriteAllText($path, $text.Replace($c[1], $c[2]), (New-Object Text.UTF8Encoding $false))
    }
}

# Flutter still generates its own service worker; we use sw.js instead.
Remove-Item (Join-Path $out 'flutter_service_worker.js') -Force -ErrorAction SilentlyContinue
# Hidden build files are not app files, and some hosts (GitHub Pages) do
# not serve dot-files: one missing file would stop the offline save.
Get-ChildItem $out -Recurse -Force -File | Where-Object { $_.Name.StartsWith('.') } | Remove-Item -Force

# 2. Remove files this build never loads (dart2js + CanvasKit renderer):
#    debug symbols and the engines used only by WebAssembly builds.
Get-ChildItem "$out\canvaskit" -Recurse -Filter '*.symbols' | Remove-Item -Force
Get-ChildItem "$out\canvaskit" -File |
    Where-Object { $_.Name -like 'skwasm*' -or $_.Name -like 'wimp*' } |
    Remove-Item -Force
$exp = Join-Path $out 'canvaskit\experimental_webparagraph'
if (Test-Path $exp) { Remove-Item $exp -Recurse -Force }

# 3. Offline checks: the engine and fallback fonts must come from this site.
$bootstrap = Get-Content "$out\flutter_bootstrap.js" -Raw
$required = @(
    '"useLocalCanvasKit":true',
    "canvasKitBaseUrl: 'canvaskit/'",
    "fontFallbackBaseUrl: 'assets/no-font-fallback/'"
)
foreach ($r in $required) {
    if (-not $bootstrap.Contains($r)) { throw "Offline check failed: '$r' missing in flutter_bootstrap.js" }
}
# Google addresses left in the code must be only the two defaults that the
# settings above replace; anything new fails the build.
$allowed = @('https://www.gstatic.com/flutter-canvaskit', 'https://fonts.gstatic.com/s/')
$found = Get-ChildItem $out -Recurse -Include *.js, *.html, *.json |
    Select-String -Pattern 'https?://[A-Za-z0-9./_-]*(gstatic|googleapis|google-analytics|googletagmanager)[A-Za-z0-9./_-]*' -AllMatches |
    ForEach-Object { $_.Matches } | ForEach-Object { $_.Value } | Sort-Object -Unique
$unexpected = @($found | Where-Object { $allowed -notcontains $_ })
if ($unexpected.Count -gt 0) { throw "Offline check failed, external addresses: $($unexpected -join ', ')" }

# 4. Fill sw.js with the file list and a version from the file contents.
#    canvaskit/chromium is only for Chrome; it is saved the first time it
#    is used instead of being downloaded on every iPhone.
$files = Get-ChildItem $out -Recurse -File | Where-Object {
    $rel = $_.FullName.Substring($out.Length + 1) -replace '\\', '/'
    $rel -ne 'sw.js' -and -not $rel.StartsWith('canvaskit/chromium/')
}
$paths = @('./') + ($files | ForEach-Object { $_.FullName.Substring($out.Length + 1) -replace '\\', '/' } | Sort-Object)
$hashes = ($files | Sort-Object FullName | ForEach-Object { (Get-FileHash $_.FullName -Algorithm SHA256).Hash }) -join ''
$sha = [Security.Cryptography.SHA256]::Create()
$version = ([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::ASCII.GetBytes($hashes))) -replace '-', '').Substring(0, 12).ToLower()

$list = '[' + (($paths | ForEach-Object { "`n  '$_'" }) -join ',') + "`n]"
$sw = (Get-Content 'web\sw.js' -Raw -Encoding UTF8).Replace('__CACHE_VERSION__', $version).Replace('__PRECACHE__', $list)
if ($sw.Contains('__PRECACHE__') -or $sw.Contains('__CACHE_VERSION__')) { throw 'sw.js placeholders not filled' }
[IO.File]::WriteAllText("$out\sw.js", $sw, (New-Object Text.UTF8Encoding $false))

# 5. Report: what an iPhone downloads the first time.
function Get-GzipSize([string]$path) {
    $bytes = [IO.File]::ReadAllBytes($path)
    $ms = New-Object IO.MemoryStream
    $gz = New-Object IO.Compression.GZipStream($ms, [IO.Compression.CompressionMode]::Compress)
    $gz.Write($bytes, 0, $bytes.Length); $gz.Close()
    return $ms.ToArray().Length
}
$raw = ($files | Measure-Object Length -Sum).Sum
$gzip = ($files | ForEach-Object { Get-GzipSize $_.FullName } | Measure-Object -Sum).Sum
$folder = (Get-ChildItem $out -Recurse -File | Measure-Object Length -Sum).Sum

Write-Host ''
Write-Host "Web build ready: $out"
Write-Host ('  version            {0}' -f $version)
Write-Host ('  files saved offline {0}' -f $paths.Count)
Write-Host ('  first download     {0:N1} MB ({1:N1} MB uncompressed)' -f ($gzip / 1MB), ($raw / 1MB))
Write-Host ('  folder to upload   {0:N1} MB' -f ($folder / 1MB))
