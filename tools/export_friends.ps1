# M87 (PLAN 0.18): the friends playtest build. Exports the release build to its OWN folder,
# builds\friends\ (never builds\windows\, the owner's playtest exe), boots it headless twice on an
# inert save (the start screen's banner: dev keys off, run log off under --inert-save; then the
# tutorial's map) and scans the logs, then copies the friends' sheet next to the exe.
#
# Usage:  powershell -ExecutionPolicy Bypass -File tools\export_friends.ps1
# Output: builds\friends\PatchNotes.exe (+ PatchNotes.console.exe, FRIENDS.txt); zip the folder.
# The boots pass -- --inert-save: they never read or write the save or the run log in user://.

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$logDir = Join-Path $root '.check\friends'
$outDir = Join-Path $root 'builds\friends'
New-Item -ItemType Directory -Force $logDir, $outDir | Out-Null
$errorPattern = 'SCRIPT ERROR|Parse Error|^\s*ERROR:|Could not find type|Failed to load script'
$failures = @()

Write-Host '[1/3] export (release)'
$exportLog = Join-Path $logDir 'export.log'
cmd /c "godot --headless --path `"$root`" --export-release `"Windows Desktop`" `"$outDir\PatchNotes.exe`" > `"$exportLog`" 2>&1"
if ($LASTEXITCODE -ne 0) { $failures += "export: exit code $LASTEXITCODE" }
if (Select-String -Path $exportLog -Pattern $errorPattern) { $failures += 'export: error lines in log' }
$exe = Join-Path $outDir 'PatchNotes.console.exe'
if (-not (Test-Path (Join-Path $outDir 'PatchNotes.exe'))) { $failures += 'export: PatchNotes.exe missing' }
if (-not (Test-Path $exe)) { $failures += 'export: console executable missing' }

if ($failures.Count -eq 0) {
    Write-Host '[2/3] boot: the start screen'
    $bootLog = Join-Path $logDir 'boot_title.log'
    cmd /c "`"$exe`" --headless --quit-after 240 -- --inert-save > `"$bootLog`" 2>&1"
    $text = Get-Content $bootLog -Raw
    if ($LASTEXITCODE -ne 0) { $failures += "boot: exit code $LASTEXITCODE" }
    if (Select-String -Path $bootLog -Pattern $errorPattern) { $failures += 'boot: error lines in log' }
    if ($text -match '(\[boot\] Patch Notes [^\r\n]*start screen[^\r\n]*)') { Write-Host "    $($Matches[1])" }
    else { $failures += 'boot: start screen banner missing' }
    if ($text -notmatch 'start screen, inert save') { $failures += 'boot: not on an inert save' }
    if ($text -notmatch 'dev keys off') { $failures += 'boot: the dev keys (F1 / F2) are on in the release build' }

    Write-Host '[3/3] boot: the tutorial'
    $tutLog = Join-Path $logDir 'boot_tutorial.log'
    cmd /c "`"$exe`" --headless --quit-after 240 -- --inert-save --tutorial > `"$tutLog`" 2>&1"
    if ($LASTEXITCODE -ne 0) { $failures += "boot tutorial: exit code $LASTEXITCODE" }
    if (Select-String -Path $tutLog -Pattern $errorPattern) { $failures += 'boot tutorial: error lines in log' }
    else { Write-Host '    tutorial: clean log' }

    $sheet = Join-Path $root 'tools\friends_readme.txt'
    if (Test-Path $sheet) { Copy-Item $sheet (Join-Path $outDir 'FRIENDS.txt') -Force }
    $size = (Get-Item (Join-Path $outDir 'PatchNotes.exe')).Length / 1MB
    Write-Host ("    builds\friends\PatchNotes.exe {0:N1} MB" -f $size)
}

if ($failures.Count -gt 0) {
    Write-Host 'FRIENDS EXPORT FAILED' -ForegroundColor Red
    $failures | ForEach-Object { Write-Host "  - $_" }
    exit 1
}
Write-Host 'FRIENDS EXPORT PASSED' -ForegroundColor Green
exit 0
