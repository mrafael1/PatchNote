# Project check (M100, the card run): import, boot the game headless twice (the start screen, then
# the tutorial), run every GUT test (the lints included: tests/gut/test_lint.gd), scan the logs, and
# compare the card run's seeded digest with its local ref. Passes only if exit codes are 0, the
# expected lines are present AND no error line appears: headless Godot can exit 0 on a broken script,
# so the log scan is the real gate.
#
# Usage (from anywhere):  powershell -ExecutionPolicy Bypass -File tools\check.ps1
# The hash ref is local (.check/ is ignored): .check/ref_<milestone>/card_a.jsonl, the newest one.
# A fresh clone or a worktree without it reports "hash gate not run". Every step must leave the
# real save folder exactly as it was.

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$logDir = Join-Path $root '.check'
New-Item -ItemType Directory -Force $logDir | Out-Null

$errorPattern = 'SCRIPT ERROR|Parse Error|^\s*ERROR:|Could not find type|Failed to load script'
$failures = @()

# The real save (SaveGame.DEFAULT_PATH) lives here. Nothing the check runs may create, change or
# remove a file in it: tests and boots are inert.
$saveDir = Join-Path $env:APPDATA 'Godot\app_userdata\Patch Notes\save'
function Get-SaveSnapshot {
    if (-not (Test-Path $saveDir)) { return '(no save folder)' }
    $files = Get-ChildItem -Path $saveDir -File | Sort-Object Name |
        ForEach-Object { '{0}|{1}|{2}' -f $_.Name, $_.Length, $_.LastWriteTimeUtc.Ticks }
    if (-not $files) { return '(empty save folder)' }
    return ($files -join "`n")
}
$saveBefore = Get-SaveSnapshot

function Invoke-Godot([string]$name, [string]$godotArgs) {
    $log = Join-Path $logDir "$name.log"
    # cmd handles the redirection so stderr is captured as plain text.
    cmd /c "godot --headless --path `"$root`" $godotArgs > `"$log`" 2>&1"
    return @{ Code = $LASTEXITCODE; Log = $log; Text = (Get-Content $log -Raw) }
}

function Test-Errors([string]$name, $run) {
    $hits = Select-String -Path $run.Log -Pattern $errorPattern
    if ($hits) {
        $script:failures += "${name}: error lines in log"
        $hits | Select-Object -First 15 | ForEach-Object { Write-Host "    $($_.Line)" }
    }
    if ($run.Code -ne 0) { $script:failures += "${name}: exit code $($run.Code)" }
}

$version = (cmd /c "godot --version 2>&1" | Select-Object -Last 1)
Write-Host "Godot $version"
if ($version -notmatch '^4\.7') { $failures += "Godot 4.7.x required, found $version" }

Write-Host '[1/5] import'
$import = Invoke-Godot 'import' '--import'
if ($import.Code -ne 0) { $failures += "import: exit code $($import.Code)" }
Test-Errors 'import' $import

Write-Host '[2/5] boot (start screen, inert save)'
$boot = Invoke-Godot 'boot' '--quit-after 240 -- --inert-save'
Test-Errors 'boot' $boot
if ($boot.Text -match '(\[boot\] Patch Notes [^\r\n]*start screen[^\r\n]*)') { Write-Host "    $($Matches[1])" }
else { $failures += 'boot: start screen banner missing' }
if ($boot.Text -notmatch 'start screen, inert save') { $failures += 'boot: not on an inert save' }

Write-Host '[3/5] boot (tutorial, inert save)'
$tut = Invoke-Godot 'boot_tutorial' '--quit-after 240 -- --inert-save --tutorial'
Test-Errors 'boot_tutorial' $tut

Write-Host '[4/5] GUT'
$gut = Invoke-Godot 'gut' '--fixed-fps 60 -s addons/gut/gut_cmdln.gd -gdir=res://tests/gut -ginclude_subdirs -gexit'
Test-Errors 'gut' $gut
Select-String -Path $gut.Log -Pattern '^(Scripts|Tests|Passing Tests|Failing Tests|Risky)' | ForEach-Object { Write-Host "    $($_.Line)" }
if ($gut.Text -notmatch '(?m)^Tests\s+\d+') { $failures += 'gut: summary missing' }
if ($gut.Text -match '(?m)^Failing Tests\s+(\d+)') { $failures += "gut: $($Matches[1]) failing tests" }

Write-Host '[5/5] card run hash'
$ref = Get-ChildItem (Join-Path $logDir 'ref_*\card_a.jsonl') -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1
if ($ref) {
    $rel = $ref.FullName.Substring($root.Length + 1).Replace('\', '/')
    $hash = Invoke-Godot 'card_hash' "--fixed-fps 60 -s tools/card_hash.gd -- --compare=$rel 1 2 3"
    Test-Errors 'card_hash' $hash
    Select-String -Path $hash.Log -Pattern 'summary' | ForEach-Object { Write-Host "    $($_.Line) ($rel)" }
    if ($hash.Text -notmatch 'summary: 0 failures') { $failures += "card_hash: the card run moved off $rel" }
} else { Write-Host '    hash gate not run: no .check/ref_*/card_a.jsonl' }

if ((Get-SaveSnapshot) -ne $saveBefore) { $failures += 'the real save folder changed during the check (is the game running? a playtest writes it too)' }

if ($failures.Count -gt 0) {
    Write-Host ''
    Write-Host 'CHECK FAILED' -ForegroundColor Red
    $failures | ForEach-Object { Write-Host "  - $_" }
    Write-Host "Logs: $logDir"
    exit 1
}
Write-Host 'CHECK PASSED' -ForegroundColor Green
exit 0
