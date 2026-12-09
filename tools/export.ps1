# The owner's playtest build (M100: the card run, as export_friends.ps1 builds it). Exports the
# release build to builds\windows\ (always overwritten), boots it headless twice on an inert save
# (the start screen's banner, then the tutorial) and scans the logs.
#
# Usage:  powershell -ExecutionPolicy Bypass -File tools\export.ps1
# Output: builds\windows\PatchNotes.exe (+ PatchNotes.console.exe).
# The boots pass -- --inert-save: they never read or write the save or the run log in user://.

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$logDir = Join-Path $root '.check\export'
$outDir = Join-Path $root 'builds\windows'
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

    $size = (Get-Item (Join-Path $outDir 'PatchNotes.exe')).Length / 1MB
    Write-Host ("    builds\windows\PatchNotes.exe {0:N1} MB" -f $size)
}

if ($failures.Count -gt 0) {
    Write-Host 'EXPORT FAILED' -ForegroundColor Red
    $failures | ForEach-Object { Write-Host "  - $_" }
    exit 1
}
Write-Host 'EXPORT PASSED' -ForegroundColor Green
exit 0
