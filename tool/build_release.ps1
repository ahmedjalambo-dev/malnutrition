# Builds the small release APKs for the nurses' phones.
#
#   app-arm64-v8a-release.apk     -> modern phones (send this one to everyone)
#   app-armeabi-v7a-release.apk   -> old 32-bit phones ("App not installed")
#
# No emulator (x86_64) copy, and debug symbols are kept out of the APK in
# build/debug-info (keep that folder if you ever need to read a stack trace).
#
# Run from the project root:  powershell -ExecutionPolicy Bypass -File tool\build_release.ps1

$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')

flutter build apk --release `
    --split-per-abi `
    --target-platform android-arm,android-arm64 `
    --split-debug-info=build/debug-info `
    --obfuscate
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host ''
Write-Host 'Release APKs:'
Get-ChildItem build\app\outputs\flutter-apk\app-*-release.apk | ForEach-Object {
    '{0,-32} {1,6:N1} MB' -f $_.Name, ($_.Length / 1MB)
}
