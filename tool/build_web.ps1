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
#    canvaskit\chromium is a second engine only for Chrome; the app always uses
#    the full one (canvasKitVariant in flutter_bootstrap.js).
foreach ($d in 'experimental_webparagraph', 'chromium') {
    $dir = Join-Path "$out\canvaskit" $d
    if (Test-Path $dir) { Remove-Item $dir -Recurse -Force }
}

#    Font Awesome "Regular": Flutter would load it at every start, but no icon
#    in the app uses it. Kept if an icon ever does (its name is then in the code).
$iconFont = 'packages/font_awesome_flutter/lib/fonts/Font-Awesome-7-Free-Regular-400.otf'
if ([IO.File]::ReadAllText("$out\main.dart.js").Contains('FontAwesomeRegular')) {
    Write-Warning 'An icon uses Font Awesome Regular: the font stays in the build.'
} else {
    $manifest = "$out\assets\FontManifest.json"
    # Two steps: Windows PowerShell passes a JSON list on as one object.
    $fonts = Get-Content $manifest -Raw -Encoding UTF8 | ConvertFrom-Json
    $kept = @($fonts | Where-Object { $_.fonts.asset -notcontains $iconFont })
    if ($kept.Count -ne @($fonts).Count - 1) { throw "FontManifest.json: $iconFont not found once" }
    [IO.File]::WriteAllText($manifest, (ConvertTo-Json $kept -Depth 5 -Compress), (New-Object Text.UTF8Encoding $false))
    Remove-Item "$out\assets\$iconFont" -Force
}

# 3. Offline checks: the engine and fallback fonts must come from this site.
$bootstrap = Get-Content "$out\flutter_bootstrap.js" -Raw
$required = @(
    '"useLocalCanvasKit":true',
    "canvasKitBaseUrl: 'canvaskit/'",
    "canvasKitVariant: 'full'",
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
#    Per file: path, SHA-256, size, compressed size (what the phone downloads;
#    the loading screen counts its progress with it).
#    The large files are also written in parts, which sw.js downloads instead,
#    so a dropped connection costs one part and not the whole file. The parts
#    keep the file extension: the host compresses by it. The originals stay
#    published for browsers without a service worker (private browsing).
$splitFiles = 'canvaskit/canvaskit.wasm', 'main.dart.js'
$partSize = 512KB
$sha = [Security.Cryptography.SHA256]::Create()

function Get-Sha256([byte[]]$bytes) {
    return ([BitConverter]::ToString($sha.ComputeHash($bytes)) -replace '-', '').ToLower()
}
function Get-GzipSize([byte[]]$bytes) {
    $ms = New-Object IO.MemoryStream
    $gz = New-Object IO.Compression.GZipStream($ms, [IO.Compression.CompressionMode]::Compress)
    $gz.Write($bytes, 0, $bytes.Length); $gz.Close()
    return $ms.ToArray().Length
}
function Split-AppFile([string]$path) {
    $bytes = [IO.File]::ReadAllBytes((Join-Path $out $path))
    $extension = [IO.Path]::GetExtension($path)
    $stem = $path.Substring(0, $path.Length - $extension.Length)
    for ($i = 0; $i * $partSize -lt $bytes.Length; $i++) {
        $part = New-Object byte[] ([Math]::Min($partSize, $bytes.Length - $i * $partSize))
        [Array]::Copy($bytes, $i * $partSize, $part, 0, $part.Length)
        $name = '{0}.part-{1:000}{2}' -f $stem, $i, $extension
        [IO.File]::WriteAllBytes((Join-Path $out $name), $part)
        [pscustomobject]@{ Path = $name; Hash = Get-Sha256 $part; Size = $part.Length; Gzip = Get-GzipSize $part }
    }
}
$files = @(Get-ChildItem $out -Recurse -File | Where-Object { $_.FullName -ne "$out\sw.js" } | ForEach-Object {
    $path = $_.FullName.Substring($out.Length + 1) -replace '\\', '/'
    $bytes = [IO.File]::ReadAllBytes($_.FullName)
    [pscustomobject]@{
        Path = $path; Hash = Get-Sha256 $bytes; Size = $bytes.Length; Gzip = Get-GzipSize $bytes; Parts = @()
    }
} | Sort-Object Path)
foreach ($path in $splitFiles) {
    $file = $files | Where-Object { $_.Path -eq $path }
    if (-not $file) { throw "File to split not found: $path" }
    $file.Parts = @(Split-AppFile $path)
    $file.Gzip = ($file.Parts | Measure-Object Gzip -Sum).Sum  # what is downloaded
}
$summary = ($files | ForEach-Object { "$($_.Path) $($_.Hash)" }) -join "`n"
$version = (Get-Sha256 ([Text.Encoding]::UTF8.GetBytes($summary))).Substring(0, 12)

function Format-Entry($file) { "'$($file.Path)', '$($file.Hash)', $($file.Size), $($file.Gzip)" }
$list = '[' + (($files | ForEach-Object {
    $parts = ''
    if ($_.Parts.Count -gt 0) {
        $parts = ", [" + (($_.Parts | ForEach-Object { "`n    [$(Format-Entry $_)]" }) -join ',') + "`n  ]"
    }
    "`n  [$(Format-Entry $_)$parts]"
}) -join ',') + "`n]"
$sw = (Get-Content 'web\sw.js' -Raw -Encoding UTF8).Replace('__CACHE_VERSION__', $version).Replace('__PRECACHE__', $list)
if ($sw.Contains('__PRECACHE__') -or $sw.Contains('__CACHE_VERSION__')) { throw 'sw.js placeholders not filled' }
[IO.File]::WriteAllText("$out\sw.js", $sw, (New-Object Text.UTF8Encoding $false))

# 5. Report: what an iPhone downloads the first time. Which files the app
#    waits for is decided in sw.js (OPTIONAL).
if ($sw -notmatch 'const OPTIONAL = /(.+)/;') { throw 'OPTIONAL not found in sw.js' }
$optionalPattern = $Matches[1]
$optional = @($files | Where-Object { $_.Path -cmatch $optionalPattern })
$required = @($files | Where-Object { $_.Path -cnotmatch $optionalPattern })
$raw = ($required | Measure-Object Size -Sum).Sum
$gzip = ($required | Measure-Object Gzip -Sum).Sum
$later = ($optional | Measure-Object Gzip -Sum).Sum
$folder = (Get-ChildItem $out -Recurse -File | Measure-Object Length -Sum).Sum
$partCount = ($files | ForEach-Object { $_.Parts.Count } | Measure-Object -Sum).Sum

Write-Host ''
Write-Host "Web build ready: $out"
Write-Host ('  version             {0}' -f $version)
Write-Host ('  before opening      {0} files, {1:N2} MB ({2:N1} MB uncompressed), large files in {3} parts' -f $required.Count, ($gzip / 1MB), ($raw / 1MB), $partCount)
Write-Host ('  after opening       {0} files, {1:N2} MB' -f $optional.Count, ($later / 1MB))
Write-Host ('  folder to upload    {0:N1} MB' -f ($folder / 1MB))
