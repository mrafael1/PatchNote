# Project check: import, boot the game headless, run the GUT tests, scan the logs.
# Passes only if exit codes are 0 AND the expected banner/summary lines are present
# AND no error lines appear. Headless Godot can exit 0 on a broken script, so the
# log scan is the real gate.
#
# Usage (from anywhere):  powershell -ExecutionPolicy Bypass -File tools\check.ps1 [-BotRuns]
# -BotRuns adds the M6 gate: five full-length seeded bot runs (about two minutes), plus
# one run of the parked turn-based genre through the big-slot seam (PLAN v5 M25), plus
# four runs chained through a scratch save (PLAN v5 M27, M29).
# Every step must leave the real save folder exactly as it was (PLAN v5 1.5, 6).

param([switch]$BotRuns)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$logDir = Join-Path $root '.check'
New-Item -ItemType Directory -Force $logDir | Out-Null

$errorPattern = 'SCRIPT ERROR|Parse Error|^\s*ERROR:|Could not find type|Failed to load script'
$failures = @()

# The real save (SaveGame.DEFAULT_PATH) lives here. Nothing the check runs may create,
# change or remove a file in it: tests, boots and bots are inert or use scratch paths.
$saveDir = Join-Path $env:APPDATA 'Godot\app_userdata\Patch Notes\save'
function Get-SaveSnapshot {
    if (-not (Test-Path $saveDir)) { return '(no save folder)' }
    $files = Get-ChildItem -Path $saveDir -File | Sort-Object Name |
        ForEach-Object { '{0}|{1}|{2}' -f $_.Name, $_.Length, $_.LastWriteTimeUtc.Ticks }
    if (-not $files) { return '(empty save folder)' }
    return ($files -join "`n")
}
$saveBefore = Get-SaveSnapshot

# PLAN v9 4 (M43): the campaign's end is read from data, by id: the session order from
# campaign.tres (the ExtResource ids after the `](` of its sessions line, kept only when
# they name a campaign/sessions/<id>.tres), and the reaction count from its folder.
$campaignText = Get-Content (Join-Path $root 'campaign\campaign.tres') -Raw
$sessionRids = @{}
foreach ($m in [regex]::Matches($campaignText, '\[ext_resource type="Resource" path="res://campaign/sessions/(\w+)\.tres" id="([^"]+)"\]')) {
    $sessionRids[$m.Groups[2].Value] = $m.Groups[1].Value
}
$sessionsList = [regex]::Match($campaignText, '(?m)^sessions = Array\[ExtResource\("[^"]+"\)\]\(\[(.*)\]\)').Groups[1].Value
$sessionIds = @([regex]::Matches($sessionsList, 'ExtResource\("([^"]+)"\)') | ForEach-Object { $sessionRids[$_.Groups[1].Value] } | Where-Object { $_ })
$sessionCount = $sessionIds.Count
$lastSession = if ($sessionCount -gt 0) { $sessionIds[-1] } else { '' }
$reactionCount = @(Get-ChildItem (Join-Path $root 'campaign\reactions') -Filter '*.tres').Count
Write-Host "campaign: $sessionCount sessions, last $lastSession; $reactionCount reactions"
# M43.2: a session with a `cooking` list is not played by the flow (the cooking screen
# shows it); the chain plays the sessions before the first one.
$cookingIds = @($sessionIds | Where-Object { (Get-Content (Join-Path $root "campaign\sessions\$($_).tres") -Raw) -match '(?m)^cooking = PackedStringArray\(' })
$firstCooking = if ($cookingIds.Count -gt 0) { $cookingIds[0] } else { '' }
$playable = @(if ($firstCooking -ne '') { $sessionIds[0..([array]::IndexOf($sessionIds, $firstCooking) - 1)] } else { $sessionIds })
$playableCount = $playable.Count
$lastPlayable = if ($playableCount -gt 0) { $playable[-1] } else { '' }
# M62a: a road chapter (`road = &"..."`, the look's) plays only on its road; the invincible
# campaign chain (1i) takes the gameplay road, so it passes the assets one by.
$assetsRoad = @($playable | Where-Object { (Get-Content (Join-Path $root "campaign\sessions\$($_).tres") -Raw) -match '(?m)^road = &"assets"' })
$chainCount = $playableCount - $assetsRoad.Count
# M63a: a session a branch chapter replaces (`replaced_by`, S7 after G1) is passed by in that chain too.
$replacedIds = @($playable | Where-Object { (Get-Content (Join-Path $root "campaign\sessions\$($_).tres") -Raw) -match '(?m)^replaced_by = &"' })
$chainCount -= $replacedIds.Count
# M64.2: a session off the road (`off_road`: the map's chapter; S4 is counted above) is not in the chain.
$offRoadIds = @($playable | Where-Object { $t = Get-Content (Join-Path $root "campaign\sessions\$($_).tres") -Raw; $t -match '(?m)^off_road = true' -and $t -notmatch '(?m)^replaced_by = &"' })
$chainCount -= $offRoadIds.Count
Write-Host "campaign: $playableCount playable ($chainCount on the gameplay road), cooking: $($cookingIds -join ', ')"
if ($sessionCount -eq 0) { $failures += 'campaign.tres: no sessions read' }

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

Write-Host '[1/4] import'
$import = Invoke-Godot 'import' '--import'
if ($import.Code -ne 0) { $failures += "import: exit code $($import.Code)" }

Write-Host '[2/4] boot (start screen)'
$boot = Invoke-Godot 'boot' '--quit-after 120 -- --inert-save'
Test-Errors 'boot' $boot
if ($boot.Text -notmatch '\[boot\] Patch Notes .*start screen') { $failures += 'boot: start screen banner missing' }

Write-Host '[3/4] boot (game scene)'
$game = Invoke-Godot 'boot_game' 'res://main.tscn --quit-after 120'
Test-Errors 'boot_game' $game
if ($game.Text -notmatch '\[boot\] Patch Notes .*Godot') { $failures += 'boot_game: game banner missing' }
# PLAN v8: the game scene straight into a campaign session (inert save, nothing written).
$session = Invoke-Godot 'boot_session' 'res://main.tscn --quit-after 120 -- --session=s1_03_shooting'
Test-Errors 'boot_session' $session
if ($session.Text -notmatch '\[boot\] Patch Notes .*session s1_03_shooting') { $failures += 'boot_session: no campaign session banner' }
if ($session.Text -notmatch '\[campaign\] \d+ sessions') { $failures += 'boot_session: the campaign did not load' }

Write-Host '[4/4] tests'
$testWatch = [System.Diagnostics.Stopwatch]::StartNew()
$tests = Invoke-Godot 'tests' '--fixed-fps 60 -s addons/gut/gut_cmdln.gd -gdir=res://tests/gut -ginclude_subdirs -gexit'
$testWatch.Stop()
# PLAN v4 11: the suite's budget is 8 min; over it is a known issue.
Write-Host ("    suite duration: {0:N1} s wall" -f $testWatch.Elapsed.TotalSeconds)
Test-Errors 'tests' $tests
if ($tests.Text -notmatch 'All tests passed') { $failures += 'tests: "All tests passed" summary missing' }
$summary = Select-String -Path $tests.Log -Pattern '^\s*(Scripts|Tests|Passing|Failing|Asserts)\s' | ForEach-Object { $_.Line.Trim() }
if ($summary) { Write-Host ("    " + ($summary -join ' | ')) }

if ($BotRuns) {
    Write-Host '[+] bot runs'
    $bots = Invoke-Godot 'bot_runs' '--fixed-fps 60 -s tools/bot_runs.gd -- 1 2 3 4i 5i'
    Test-Errors 'bot_runs' $bots
    Select-String -Path $bots.Log -Pattern '^\[botrun\]' | ForEach-Object { Write-Host "    $($_.Line)" }
    if ($bots.Text -notmatch '\[botrun\] summary: \d+ runs, 0 failures') { $failures += 'bot_runs: summary missing or failures' }
    # The parked turn-based genre still plays a full run through the big-slot seam
    # (PLAN v5 1.3, M25 gate), until Phase 5 ports it into the genre interface.
    $parked = Invoke-Godot 'bot_runs_parked' '--fixed-fps 60 -s tools/bot_runs.gd -- --big=turn_mode 9i'
    Test-Errors 'bot_runs_parked' $parked
    Select-String -Path $parked.Log -Pattern '^\[botrun\]' | ForEach-Object { Write-Host "    $($_.Line)" }
    if ($parked.Text -notmatch '\[botrun\] summary: 1 runs, 0 failures') { $failures += 'bot_runs_parked: summary missing or failures' }
    # Four mortal runs chained through a fresh scratch save (PLAN v5 M27): the file counts them.
    $chain = Invoke-Godot 'bot_runs_save' '--fixed-fps 60 -s tools/bot_runs.gd -- --save=user://save_check/save.json --keep-save --fresh 1 2 3 4'
    Test-Errors 'bot_runs_save' $chain
    Select-String -Path $chain.Log -Pattern '^\[botrun\] (save|session|summary)' | ForEach-Object { Write-Host "    $($_.Line)" }
    if ($chain.Text -notmatch '\[botrun\] summary: 4 runs, 0 failures') { $failures += 'bot_runs_save: summary missing or failures' }
    if ($chain.Text -notmatch '\[botrun\] save: user://save_check/save.json runs=4 ') { $failures += 'bot_runs_save: the save does not count 4 runs' }
    # Between runs the report opens the dev session (PLAN v5 M29, 4.8): the first two
    # ship the basics after two smoke tests, the third is the look mockup (v0.1.0).
    if ($chain.Text -notmatch '\[botrun\] session=1 after_run=1 kind=basic .*ai_ship=basic_movement .*version=v0\.0\.0->v0\.0\.1') { $failures += 'bot_runs_save: session 1 did not ship movement' }
    if ($chain.Text -notmatch '\[botrun\] session=2 after_run=2 kind=basic .*ai_ship=basic_world .*version=v0\.0\.1->v0\.0\.2') { $failures += 'bot_runs_save: session 2 did not ship enemies and the level' }
    if ($chain.Text -notmatch '\[botrun\] session=3 after_run=3 kind=fork fork=look_1 .*shelved=\["look_1_\w+", "look_1_\w+"\] .*version=v0\.0\.2->v0\.1\.0') { $failures += 'bot_runs_save: no look mockup session shipping v0.1.0' }
    if ($chain.Text -notmatch '\[botrun\] save: user://save_check/save.json runs=4 wins=\d+ version=v0\.1\.0 ') { $failures += 'bot_runs_save: the save is not at v0.1.0' }
    # PLAN v8 4: the campaign (S0 to the last session), invincible on a fresh scratch save,
    # then mortal in memory.
    # M47 (D22): the invincible chain answers fork_path with Arsenal, the mortal one with Survival.
    $camp = Invoke-Godot 'bot_campaign' '--fixed-fps 60 -s tools/bot_runs.gd -- --campaign --save=user://save_check_campaign/save.json --keep-save --fresh --answer=fork_path=path_arsenal 1i'
    Test-Errors 'bot_campaign' $camp
    Select-String -Path $camp.Log -Pattern '^\[botrun\] (session|save|summary)' | ForEach-Object { Write-Host "    $($_.Line)" }
    if ($camp.Text -notmatch '\[botrun\] summary: campaign, 0 failures') { $failures += 'bot_campaign: summary missing or failures' }
    if ($camp.Text -notmatch '\[botrun\] session=s1_00_nothing attempt=1 \(invincible\) outcome=stopped .*version=v0\.0\.0->v0\.1\.0') { $failures += 'bot_campaign: S0 did not stop and ship v0.1.0' }
    # PLAN v9 1.14 (M43): the save points at the next session by id. M43.2: the chain ends
    # with the last playable session done and the save pointing at the cooking one (S7).
    $nextId = if ($firstCooking -ne '') { $firstCooking } else { '' }
    if ($camp.Text -notmatch ('"next":"' + $nextId + '"') -or $camp.Text -notmatch ('"done":\[[^\]]*"' + $lastPlayable + '"\]')) { $failures += 'bot_campaign: the save did not reach the end of the playable campaign' }
    # PLAN v8 M39: from S3 on the AI reacts live. M63b: S4 is passed by in the chain (the items
    # built its level, dash and enemy), so the chain checks S5's; S4's own run is bot_s4 below.
    if ($camp.Text -notmatch '\[botrun\] session=s1_05_wrong .*reactions=[1-9]') { $failures += 'bot_campaign: no live reactions in S5' }
    if ($camp.Text -match 'session=s1_04_level ') { $failures += 'bot_campaign: S4 played (M64.2: off the road)' }
    if ($camp.Text -match 'session=s1_map ') { $failures += 'bot_campaign: the map''s chapter played (M64.2: off the road)' }
    # M63b (PLAN v10 0.10.2 G3-G5): the three gameplay items, each its own chapter, in the G2 order the
    # chain gave; each asks its fork(s) as cards and bumps its version (the map S4's minor).
    # M64.2 (PLAN v10.1 0.11): no G2. The order is fixed: the dash, the enemies, the look, the show.
    if ($camp.Text -match '(pick=\S*|")order_(enemies|map|dash|genre)') { $failures += 'bot_campaign: G2 was asked (M64.2: the order is fixed)' }
    else {
        # M63c: YOUR GENRE plays its own chapter (s1_genre_show) in its G2 slot too.
        $itemSeen = @([regex]::Matches($camp.Text, '\[botrun\] session=s1_(enemies|map|dash|look_late|genre_show) attempt=1 ') | ForEach-Object { $_.Groups[1].Value -replace '^genre_show$', 'genre' })
        if (($itemSeen -join ',') -ne 'dash,enemies,look_late,genre') { $failures += "bot_campaign: the road played as $($itemSeen -join ',') (M64.2: dash, enemies, look_late, genre)" }
    }
    if ($camp.Text -notmatch '\[botrun\] session=s1_enemies attempt=1 \(invincible\) outcome=won .*kills=4 .*pick=enemy_(tank|bomber|lancer) .*end=cleared ') { $failures += 'bot_campaign: G3 did not build its four enemies and ask which one stays' }
    if ($camp.Text -notmatch '\[botrun\] session=s1_dash attempt=1 \(invincible\) outcome=won .*pick=dash_(classic|grapple|teleport),dashdir_(aim|move) .*end=cleared ') { $failures += 'bot_campaign: G5 did not hand over the dashes and ask fork_dash then fork_dash_aim' }
    if ($camp.Text -notmatch '\[botrun\] session=s1_05_wrong attempt=1 \(invincible\) .*version=v0\.5\.4->v0\.6\.0 ') { $failures += 'bot_campaign: S5 did not start at v0.5.4 (M64.2: four patches after the genre, no map minor) and bump to v0.6.0' }
    # M63c (PLAN v10 0.10.2 G6): YOUR GENRE's chapter shows Arcade (the rigged packs: a fuse), then
    # its free play clears the chapter's set; S8 is passed by (replaced_by), so the look opens Stage 2.
    if ($camp.Text -notmatch '\[botrun\] session=s1_genre_show attempt=1 \(invincible\) outcome=won .*path=arsenal .*picks=([4-9]|\d\d) .*end=cleared spawned=45/45 ') { $failures += 'bot_campaign: G6 did not show Arcade (its four rigged packs) and clear its free play' }
    if ($camp.Text -match 'session=s2_02_day_one ') { $failures += 'bot_campaign: S8 played after the genre''s show (M63c: replaced_by s1_genre_show)' }
    # PLAN v8 M41: S5 plays wrong_variable; three gravity flips land through the rule book (the speed is the event's own).
    # M47.6c1 (PLAN v9.4 0.8): S5 clears its set or ends 4.5 s after the gravity (script).
    # M64 (PLAN v10 0.10.2 "Glitches"): the gravity steps are the map chapter's glitch now (once per
    # save), and the flip with its slow motion the dash chapter's; S5 then plays without wrong_variable
    # (bot_event still plays it cold) and S6 without its flip (bot_s6_flip still plays it cold).
    # M64.2: no map chapter on the road, so its gravity glitch is not played and S5 keeps its own
    # gravity (wrong_variable), as on a save that never played G4.
    if ($camp.Text -notmatch '\[botrun\] session=s1_dash attempt=1 \(invincible\) outcome=won .*edits=2 events=glitch_inverted .*landed=edit_inverted,edit_slowmo ') { $failures += 'bot_campaign: G5 did not play the inversion glitch (the flip and its slow motion)' }
    if (([regex]::Matches($camp.Text, 'events=glitch_\w+')).Count -gt 3) { $failures += 'bot_campaign: more than three glitches in the campaign' }
    if ($camp.Text -notmatch '\[botrun\] session=s1_05_wrong attempt=1 \(invincible\) outcome=(won|stopped) .*edits=3 events=wrong_variable .* end=(cleared|script) ') { $failures += 'bot_campaign: S5 did not play its own gravity (M64.2: no map glitch before it)' }
    # PLAN v8 M42: S5 now offers Next; S6 ends Stage 1 at v0.7.0. M43: S6 offers Next too.
    # M43.2 (G13b): S6 is 40 kills and slow-mo lands with the flip (a quiet cue): the gift,
    # the big enemies, inverted, slow-mo = 4 edits. Then the cooking screen, not S7.
    if ($camp.Text -notmatch '\[botrun\] session=s1_05_wrong attempt=1 \(invincible\) outcome=(won|stopped) .*choice=next_session') { $failures += 'bot_campaign: S5 is no longer the last session' }
    # M47.6c1: S3 is three kills (a clear set: two at 0.5 s, the third on the second kill).
    if ($camp.Text -notmatch '\[botrun\] session=s1_03_shooting attempt=1 \(invincible\) outcome=won .*kills=3 .* end=cleared spawned=0/0 ') { $failures += 'bot_campaign: S3 did not clear its three' }
    # M47.6c2 (PLAN v9.4 0.8): no reload between Stage 1 sessions: S2 starts where S1 ended
    # (the chain's start= is the carried spot, not the arena's player_start 1584,672). M60b: S3
    # (B5) respawns at player_start after B4's scripted death, so the carry is checked at S2, and
    # S2 (B3-B4) ends on that death and moves on with no ask.
    if ($camp.Text -notmatch '(?m)\[botrun\] session=s1_02_enemies attempt=1 \(invincible\) .* start=(?!1584\.00,672\.00)\d+\.\d\d,\d+\.\d\d(,-?\d,-?\d)?\r?$') { $failures += 'bot_campaign: the chain did not carry the player into S2' }
    if ($camp.Text -notmatch '\[botrun\] session=s1_02_enemies attempt=1 \(invincible\) outcome=died .*choice=next ') { $failures += 'bot_campaign: S2 did not end on its scripted death and move on' }
    if ($camp.Text -notmatch '(?m)\[botrun\] session=s1_03_shooting attempt=1 \(invincible\) .* start=1584\.00,672\.00\r?$') { $failures += 'bot_campaign: S3 did not respawn at player_start' }
    if ($camp.Text -notmatch '\[botrun\] session=s1_06_playground attempt=1 \(invincible\) outcome=won .*choice=next_session .*edits=2 .*landed=edit_gift_explode,edit_big_enemies .*version=v0\.6\.0->v0\.7\.0 .*end=cleared spawned=28/28 ') { $failures += 'bot_campaign: S6 did not end Stage 1 with its 2 edits (M64: the flip is the dash chapter''s glitch) and its 28 cleared (M64.2: v0.7.0, no map minor)' }
    # M47: S7 is real now (the cooking screen's asserts became S7's): the three tastes at their
    # seconds, nothing left behind, Stage 2's card (with the cook beat), fork_path asked
    # (Arsenal), v0.8.0; then S8 on Arsenal, the last playable session, v0.8.1, no card.
    # M47.6d1: S7 quicker (tastes at 4 / 40 / 76 s), ended by its script at 117.1 s (was 152.0).
    if ($camp.Text -match '\[botrun\] cooking:') { $failures += 'bot_campaign: a cooking screen played (nothing cooks after M47)' }
    # M63a (PLAN v10 0.10.2 G1-G2): the gameplay branch's chapter right after X1 asks the genre (the
    # chain's --answer=fork_path=, Arcade) then the order of the four items (4, 3, 2 cards, the last
    # implied), bumps the minor S7 bumped; S7's tastes are then passed by (`replaced_by`), so S8 opens
    # Stage 2 with the card (S7's own asserts moved to bot_s7's jump and the door fixtures below).
    if ($camp.Text -notmatch '\[botrun\] session=s1_genre attempt=1 \(invincible\) outcome=won .*pick=path_arsenal version=v0\.4\.0->v0\.5\.0') { $failures += 'bot_campaign: the genre chapter did not ask G1 alone after X1 (v0.4.0->v0.5.0)' }
    if ($camp.Text -match 'session=s2_01_tryout ') { $failures += 'bot_campaign: S7 played after G1 picked the genre' }
    # M48b: S8 now leads to S9 ("Fresh paint", the transformation), the last playable session.
    # M47.6d2 (PLAN v9.4 0.8): S8 and S9 clear a fixed set per path (Arcade 100 / 120), no clock;
    # S8 starts where S7 ended (the carry reaches Stage 2), S9 always at player_start (fresh_start).
    # M63a: with S7 passed by, S8 opens Stage 2 after the stage card, at player_start (as S7 did).
    # M63c: S8 is passed by after G6 (checked above); the look's chapter opens Stage 2 with the card.
    # M64.2: the look is Stage 1's (s1_look_late, before G6), so S9 opens Stage 2 with the card and
    # asks the layout (no map chapter answered it), as on a save that never played G4.
    if ($camp.Text -match 'session=s2_look ') { $failures += 'bot_campaign: the look was asked twice (M64.2: s2_look is replaced by s1_look_late)' }
    if ($camp.Text -notmatch '(?m)\[botrun\] session=s2_03_paint attempt=1 \(invincible\) outcome=won t=\d+\.\d .*choice=next_session .*pick=layout_(rooms|gauntlet|shifting) version=v0\.7\.0->v0\.7\.1 card=2 path=arsenal .* end=cleared spawned=120/120 start=1584\.00,672\.00\r?$') { $failures += 'bot_campaign: S9 did not open Stage 2 (its card, the layout asked) and clear its 120 on Arsenal to v0.7.1 from player_start' }
    # M50.3c: S9 now leads to S10 ("Level one": three parts, three new enemies).
    # M51: S10 now leads to S11 ("Depth": the three mixed in, the orbit), the last playable session.
    if ($camp.Text -notmatch '\[botrun\] session=s2_04_levels attempt=1 \(invincible\) outcome=won .*choice=next_session .*version=v0\.7\.1->v0\.7\.2 path=arsenal .* end=cleared ') { $failures += 'bot_campaign: S10 did not clear its level on Arsenal to v0.7.2 and offer Next' }
    if ($camp.Text -notmatch '\[botrun\] session=s2_05_depth attempt=1 \(invincible\) outcome=won .*choice=to_be_continued .*version=v0\.7\.2->v0\.7\.3 path=arsenal .* end=cleared ') { $failures += 'bot_campaign: S11 did not clear its level on Arsenal as the last session (v0.7.3)' }
    if ($camp.Text -notmatch "\[botrun\] chain: sessions=$chainCount ") { $failures += 'bot_campaign: no chain total' }
    # M62a (PLAN v10 0.10.2 A1-A3): on the gameplay road the look lands before S9 (s2_look): A1
    # Pixel, A2 the landing, A3 asked; the save ships the look, never a like answer.
    if ($camp.Text -notmatch '\[botrun\] session=s1_look_late attempt=1 \(invincible\) outcome=won .*pick=look_(pixel|flat).*version=v0\.5\.2->v0\.5\.3') { $failures += 'bot_campaign: the look chapter did not land a look before G6 (M64.2)' }
    if ($camp.Text -match 'session=s1_look ') { $failures += 'bot_campaign: the assets road chapter played on the gameplay road' }
    if ($camp.Text -notmatch '"look_(pixel|flat)"' -or $camp.Text -match '"like_(yes|no)"') { $failures += 'bot_campaign: the save did not ship the look alone' }
    # M64.3 (PLAN v10.1 0.11.1 decisions 4-5): the presets left the flow and the HUD passes ship nothing
    # (where the pieces sit is the player's settings): no preset, no pass answer in the save.
    if ($camp.Text -match '"hud_(player|panel|plate)"') { $failures += 'bot_campaign: the save shipped a HUD preset (M64.3: no preset in the flow)' }
    if ($camp.Text -match '"hud_(base_done|player_done|genre_done|perfect|rework)') { $failures += 'bot_campaign: the save shipped a HUD pass answer' }
    if ($camp.Text -match '"hud_(keep|another)"') { $failures += 'bot_campaign: the save shipped a keep-or-another answer' }
    Select-String -Path $camp.Log -Pattern '^\[botrun\] chain:' | ForEach-Object { Write-Host "    $($_.Line)" }
    # PLAN v8 M38: S3's debrief asks fork_mascot; the pick gives the AI its body.
    # M42.1: then fork_dash. The chains pick by seed: this invincible chain (1i) has
    # pick_seed 5 at S3 -> mascot index 2 (blob), dash index floor(5/3) mod 3 = 1 (grapple);
    # the mortal chain (2) has pick_seed 6 -> mascot 0, dash 2 (teleport). So the S4-S6
    # checks below run under the two new dashes, on purpose. M42.2: then fork_dash_aim,
    # index floor(pick_seed / 9) mod 2 = 0 for both (aim): grapple+aim and teleport+aim.
    # The forced S4 runs below play move (unanswered), plus one classic+aim.
    # M47.6b (owner, design 10 Q9): fork_mascot moved to S2's end (the chat's header names the
    # body); the bot keeps the dash forks' divisors (3 and 9), so the dashes above still hold.
    # M60b (PLAN v10 0.10.4): fork_mascot is no longer asked (the blob is the default body).
    if ($camp.Text -match 'pick=mascot_') { $failures += 'bot_campaign: fork_mascot was asked' }
    # M61: S3 (B6's chapter) asks on its empty arena, as choice cards: X1's road first, then the dash.
    # M63b: the dash moved to G5 (s1_dash, checked above): S3 asks X1 alone.
    if ($camp.Text -notmatch '\[botrun\] session=s1_03_shooting .*pick=road_(assets|gameplay) ') { $failures += 'bot_campaign: S3 did not ask fork_road alone' }
    if ($camp.Text -notmatch '"road_(assets|gameplay)"') { $failures += 'bot_campaign: the save shipped no road' }
    if ($camp.Text -notmatch '"dash_(classic|grapple|teleport)"') { $failures += 'bot_campaign: the save shipped no dash' }
    if ($camp.Text -notmatch '"dashdir_(aim|move)"') { $failures += 'bot_campaign: the save shipped no dash direction' }
    $campMortal = Invoke-Godot 'bot_campaign_mortal' '--fixed-fps 60 -s tools/bot_runs.gd -- --campaign --answer=fork_path=path_survival 2'
    Test-Errors 'bot_campaign_mortal' $campMortal
    Select-String -Path $campMortal.Log -Pattern '^\[botrun\] (session|summary)' | ForEach-Object { Write-Host "    $($_.Line)" }
    if ($campMortal.Text -notmatch '\[botrun\] summary: campaign, 0 failures') { $failures += 'bot_campaign_mortal: summary missing or failures' }
    # PLAN v9 1.14 (M43): an M42.2 save at the end of Stage 1 and the owner-shaped save that
    # played the old S7 stub (fixtures, read-only snapshots: nothing is written; M47 also
    # hashes their bytes). M47 (D3): both land on the real S7 with the Stage 2 card; the
    # owner's stays v0.8.0 (the bump never happens twice), then S8 bumps to v0.8.1, no card.
    foreach ($fixture in @('save_m42_2_stage1_end', 'save_m43_owner_shape')) {
        $fixturePath = Join-Path $root "tests\gut\$fixture.json"
        $fixtureHash = (Get-FileHash $fixturePath -Algorithm SHA256).Hash
        $door = Invoke-Godot "campaign_door_$fixture" "--fixed-fps 60 -s tools/bot_runs.gd -- --campaign --save=res://tests/gut/$fixture.json --max-sessions=2 1i"
        Test-Errors "campaign_door_$fixture" $door
        Select-String -Path $door.Log -Pattern '^\[botrun\] (session|cooking|chain|summary)' | ForEach-Object { Write-Host "    $($_.Line)" }
        if ((Get-FileHash $fixturePath -Algorithm SHA256).Hash -ne $fixtureHash) { $failures += "campaign_door ($fixture): the fixture file changed" }
        $doorFirst = Select-String -Path $door.Log -Pattern '^\[botrun\] (session=|cooking:)' | Select-Object -First 1
        $doorVersion = if ($fixture -eq 'save_m43_owner_shape') { 'v0\.8\.0->v0\.8\.0' } else { 'v0\.7\.0->v0\.8\.0' }
        if (-not $doorFirst -or $doorFirst.Line -notmatch ('^\[botrun\] session=s2_01_tryout attempt=1 \(invincible\) outcome=stopped t=117\.1 .*version=' + $doorVersion + ' card=2 ')) { $failures += "campaign_door ($fixture): the save did not play S7 with its card at $doorVersion" }
        if ($door.Text -notmatch '(?m)\[botrun\] session=s2_02_day_one attempt=1 .*version=v0\.8\.0->v0\.8\.1 path=') { $failures += "campaign_door ($fixture): S8 did not follow at v0.8.0->v0.8.1" }
        if ($door.Text -match '\[botrun\] session=s2_02_day_one .* card=') { $failures += "campaign_door ($fixture): S8 showed a stage card" }
        if ($door.Text -match '\[botrun\] cooking:') { $failures += "campaign_door ($fixture): a cooking screen played" }
        if ($door.Text -notmatch '\[botrun\] chain: sessions=2 attempts=2 ') { $failures += "campaign_door ($fixture): not a 2-session chain" }
        if ($door.Text -notmatch '\[botrun\] summary: campaign, 0 failures') { $failures += "campaign_door ($fixture): summary missing or failures" }
    }
    # M63b: S4 cold (a jump; the chain passes it by): it reacts live, its walls bend at 12 s through
    # the rule book, and it clears its 14 (the walls grow in at 0.8 s).
    $s4 = Invoke-Godot 'bot_s4' '--fixed-fps 60 -s tools/bot_runs.gd -- --campaign --only=s1_04_level 3i'
    Test-Errors 'bot_s4' $s4
    Select-String -Path $s4.Log -Pattern '^\[botrun\] session=s1_04_level' | ForEach-Object { Write-Host "    $($_.Line)" }
    if ($s4.Text -notmatch '\[botrun\] session=s1_04_level seed=3 \(invincible\) .*outcome=win .*edit_bouncy_walls') { $failures += 'bot_s4: S4 did not land its wall edit' }
    if ($s4.Text -notmatch '\[botrun\] session=s1_04_level seed=3 .* reactions=[1-9]') { $failures += 'bot_s4: no live reactions in S4' }
    if ($s4.Text -notmatch 'end=cleared spawned=14/14 ') { $failures += 'bot_s4: S4 did not clear its 14' }
    if ($s4.Text -notmatch '\[botrun\] summary: s1_04_level x1, .* 0 failures') { $failures += 'bot_s4: run failed' }
    # M42.1: S4 with each new dash forced: it wins (invincible) and the dash is used.
    foreach ($style in @('grapple', 'teleport')) {
        $dashRun = Invoke-Godot "bot_dash_$style" "--fixed-fps 60 -s tools/bot_runs.gd -- --campaign --only=s1_04_level --dash=$style 3i"
        Test-Errors "bot_dash_$style" $dashRun
        Select-String -Path $dashRun.Log -Pattern '^\[botrun\] (session|summary)' | ForEach-Object { Write-Host "    $($_.Line)" }
        if ($dashRun.Text -notmatch "outcome=win .*dash=$style uses=[1-9]") { $failures += "bot_dash_${style}: not won, or the $style was never used" }
        if ($dashRun.Text -notmatch '\[botrun\] summary: .*, 0 failures') { $failures += "bot_dash_${style}: summary missing or failures" }
    }
    # M42.2: S4 with the classic dash going where the bot aims.
    $aimRun = Invoke-Godot 'bot_dash_classic_aim' '--fixed-fps 60 -s tools/bot_runs.gd -- --campaign --only=s1_04_level --dash=classic --dash-aim=aim 3i'
    Test-Errors 'bot_dash_classic_aim' $aimRun
    Select-String -Path $aimRun.Log -Pattern '^\[botrun\] (session|summary)' | ForEach-Object { Write-Host "    $($_.Line)" }
    if ($aimRun.Text -notmatch 'outcome=win .*dash=classic uses=[1-9].* aim=aim') { $failures += 'bot_dash_classic_aim: not won, the dash never used, or not aimed' }
    if ($aimRun.Text -notmatch '\[botrun\] summary: .*, 0 failures') { $failures += 'bot_dash_classic_aim: summary missing or failures' }
    # PLAN v8 M40: each rule edit forced into S4 lands through the rule book.
    $edits = Invoke-Godot 'bot_edits' '--fixed-fps 60 -s tools/bot_runs.gd -- --campaign --only=s1_04_level --lift=30 --edits=edit_bouncy_walls,edit_big_enemies,edit_tiny_enemies,edit_inverted,edit_slowmo,edit_gift_explode 3i'
    Test-Errors 'bot_edits' $edits
    Select-String -Path $edits.Log -Pattern '^\[botrun\] edits:' | ForEach-Object { Write-Host "    $($_.Line)" }
    if (([regex]::Matches($edits.Text, '\[botrun\] summary: s1_04_level x1, .* 0 failures')).Count -ne 6) { $failures += 'bot_edits: a forced edit run failed' }
    if (([regex]::Matches($edits.Text, 'edit=edit_\w+ landed=edit_\w+@13\.5')).Count -ne 6) { $failures += 'bot_edits: a forced edit did not land at 13.5 s' }
    # PLAN v8 M41: wrong_variable plays every step in S5 (invincible seed) and the session is still won.
    # M43.3 (owner): a 20-kill goal, the event at 20 s, 2.5 s longer per direction (19 s).
    $ev = Invoke-Godot 'bot_event' '--fixed-fps 60 -s tools/bot_runs.gd -- --campaign --only=s1_05_wrong 3i'
    Test-Errors 'bot_event' $ev
    Select-String -Path $ev.Log -Pattern '^\[botrun\] events:' | ForEach-Object { Write-Host "    $($_.Line)" }
    # M47.6c1: S5 ends on its script (4.5 s after the gravity) or its set; never before 39 s.
    if ($ev.Text -notmatch '(?m)outcome=(stopped|win) t=(\d+\.\d) enemy=\w+ event=wrong_variable@20\.0-39\.0 steps=6/6 .* end=(script|cleared) spawned=\S+ start=\S+\r?$' -or [double]$Matches[2] -lt 39.0) { $failures += 'bot_event: wrong_variable did not play fully' }
    if ($ev.Text -notmatch '\[botrun\] summary: s1_05_wrong x1, .* 0 failures') { $failures += 'bot_event: run failed' }
    # M43.2 (G13b): S6's slow-mo lands with the flip (a quiet cue at the same kill count:
    # 1-3 ticks after it, within the printed 0.1 s), replacing M42's "hp 2" cue.
    $flip = Invoke-Godot 'bot_s6_flip' '--fixed-fps 60 -s tools/bot_runs.gd -- --campaign --only=s1_06_playground 3i'
    Test-Errors 'bot_s6_flip' $flip
    Select-String -Path $flip.Log -Pattern '^\[botrun\] session=s1_06_playground' | ForEach-Object { Write-Host "    $($_.Line)" }
    if ($flip.Text -notmatch 'landed=edit_gift_explode@[\d.]+,edit_big_enemies@[\d.]+,edit_inverted@(\d+\.\d),edit_slowmo@(\d+\.\d)' -or ([double]$Matches[2] - [double]$Matches[1]) -lt 0 -or ([double]$Matches[2] - [double]$Matches[1]) -gt 0.11) { $failures += 'bot_s6_flip: slow-mo did not land with the flip' }
    if ($flip.Text -notmatch '\[botrun\] summary: s1_06_playground x1, .* 0 failures') { $failures += 'bot_s6_flip: run failed' }
    # M47: the real S7: three tastes (Arsenal, Survival, Auto) at their seconds, nothing left behind.
    $s7 = Invoke-Godot 'bot_s7' '--fixed-fps 60 -s tools/bot_runs.gd -- --campaign --only=s2_01_tryout 3i'
    Test-Errors 'bot_s7' $s7
    Select-String -Path $s7.Log -Pattern '^\[botrun\] (session=s2_01_tryout|tryout:)' | ForEach-Object { Write-Host "    $($_.Line)" }
    # M47.6d1 (PLAN v9.4 0.8): a quicker S7 (tastes at 4 / 40 / 76 s, off at 110 s), ended by its
    # script 5 s after the last line (was stop 150 + 2: t=152.0, swaps 14.5 / 57.5 / 100.5 / 144.5).
    if ($s7.Text -notmatch '(?m)outcome=stopped t=117\.1 .* swaps=arsenal@5\.5,survival@41\.5,auto@77\.5,off@111\.5 leftovers=0 end=script spawned=\S+ start=\S+\r?$') { $failures += 'bot_s7: the three tastes did not swap in place, or something was left behind' }
    if ($s7.Text -notmatch '\[botrun\] summary: s2_01_tryout x1, .* 0 failures') { $failures += 'bot_s7: run failed' }
    # M44-M46's Auto-taste stub lives on as a draft (M47 D5): the same play as before (its
    # !answer:path_auto reactions now read the live path, D30, and the tryout fields follow).
    $s7stub = Invoke-Godot 'bot_s7_auto_stub' '--fixed-fps 60 -s tools/bot_runs.gd -- --campaign --draft=s7_auto_stub --only=s7_auto_stub 3i'
    Test-Errors 'bot_s7_auto_stub' $s7stub
    Select-String -Path $s7stub.Log -Pattern '^\[botrun\] session=s7_auto_stub' | ForEach-Object { Write-Host "    $($_.Line)" }
    if ($s7stub.Text -notmatch '(?m)outcome=win .* weapons=pistol:\d(,shotgun:\d)? path=auto level=2 picks=1 pickups=\d+ swaps=auto@14\.5 leftovers=0 end=\w+ spawned=\S+ start=\S+\r?$') { $failures += 'bot_s7_auto_stub: not won, or no Auto taste (path=auto level=2 picks=1)' }
    if ($s7stub.Text -notmatch '\[botrun\] summary: s7_auto_stub x1, .* 0 failures') { $failures += 'bot_s7_auto_stub: run failed' }
    # M47: S8 on each path wins (invincible) on its own path. (M47.2's Survival 90 s and
    # Arsenal / Auto 120 s clocks are gone since M47.6d2.)
    foreach ($p in @('arsenal', 'auto', 'survival')) {
        $s8 = Invoke-Godot "bot_s8_$p" "--fixed-fps 60 -s tools/bot_runs.gd -- --campaign --only=s2_02_day_one --answer=fork_path=path_$p --save=user://m47_check/s8_$p.json --log=user://m47_check/s8_$p.jsonl 3i"
        Test-Errors "bot_s8_$p" $s8
        Select-String -Path $s8.Log -Pattern '^\[botrun\] session=s2_02_day_one' | ForEach-Object { Write-Host "    $($_.Line)" }
        # M47.6d2 (PLAN v9.4 0.8): no clock; each path clears its own fixed set (Arcade 100,
        # Auto 180, Survival 55), the S9 teaser at 80 / 86 s (Survival 74 / 80) before the end.
        $n = (@{ arsenal = 100; auto = 180; survival = 55 })[$p]
        if ($s8.Text -notmatch "outcome=win t=(\d+\.\d) .*path=$p .* end=cleared spawned=$n/$n " -or [double]$Matches[1] -lt 87.0) { $failures += "bot_s8_${p}: did not clear its $n on $p after the teaser" }
        if ($s8.Text -notmatch '\[botrun\] summary: s2_02_day_one x1, .* 0 failures') { $failures += "bot_s8_${p}: run failed" }
    }
    # M48b: S9 (the transformation) wins on each path (M47.6d2: by clearing its set, not at 150 s).
    foreach ($p in @('arsenal', 'auto', 'survival')) {
        $s9 = Invoke-Godot "bot_s9_$p" "--fixed-fps 60 -s tools/bot_runs.gd -- --campaign --only=s2_03_paint --answer=fork_path=path_$p --save=user://m48b_check/s9_$p.json --log=user://m48b_check/s9_$p.jsonl 3i"
        Test-Errors "bot_s9_$p" $s9
        Select-String -Path $s9.Log -Pattern '^\[botrun\] session=s2_03_paint' | ForEach-Object { Write-Host "    $($_.Line)" }
        # M47.6d2: S9 clears its set per path (Arcade 120, Auto 220, Survival 70) after the
        # transformation (74 s); on Arcade the fusion lands before the clear.
        $n = (@{ arsenal = 120; auto = 220; survival = 70 })[$p]
        if ($s9.Text -notmatch "outcome=win t=(\d+\.\d) .*path=$p .* end=cleared spawned=$n/$n " -or [double]$Matches[1] -lt 75.0) { $failures += "bot_s9_${p}: did not clear its $n on $p after the transformation" }
        if ($p -eq 'arsenal' -and $s9.Text -notmatch 'fusions=@[\d.]+:\w+') { $failures += 'bot_s9_arsenal: no fusion before the clear' }
        if ($s9.Text -notmatch '\[botrun\] summary: s2_03_paint x1, .* 0 failures') { $failures += "bot_s9_${p}: run failed" }
        # M50.4c1: on Auto the one seed evolves the pistol, the live nerf lands and its line is said in the run.
        if ($p -eq 'auto' -and $s9.Text -notmatch '\[botrun\] auto_depth: s2_03_paint evolved=1/1 .*nerf_landed=1/1 nerfed_before_clear=1/1 ') { $failures += "bot_s9_auto: no evolution, nerf or nerf line" }
    }
    # M50.3c: S10 (the level in three parts) is cleared on each path; an invincible run never hits the hidden cap.
    foreach ($p in @('arsenal', 'auto', 'survival')) {
        $s10 = Invoke-Godot "bot_s10_$p" "--fixed-fps 60 -s tools/bot_runs.gd -- --campaign --only=s2_04_levels --answer=fork_path=path_$p --save=user://m50_3c_check/s10_$p.json --log=user://m50_3c_check/s10_$p.jsonl 3i"
        Test-Errors "bot_s10_$p" $s10
        Select-String -Path $s10.Log -Pattern '^\[botrun\] session=s2_04_levels' | ForEach-Object { Write-Host "    $($_.Line)" }
        if ($s10.Text -notmatch "outcome=win t=(\d+\.\d) .*path=$p .* end=cleared spawned=(\d+)/(\d+) " -or $Matches[2] -ne $Matches[3]) { $failures += "bot_s10_${p}: did not clear its three parts on $p" }
        if ($s10.Text -match 'session=s2_04_levels .* end=limit') { $failures += "bot_s10_${p}: an invincible run ended on the hidden cap" }
        if ($s10.Text -notmatch '\[botrun\] summary: s2_04_levels x1, .* 0 failures') { $failures += "bot_s10_${p}: run failed" }
    }
    # M51: S11 (Depth: the three mixed in, the orbit, the flee edit) is cleared on each path; an
    # invincible run never hits the hidden cap.
    foreach ($p in @('arsenal', 'auto', 'survival')) {
        $s11 = Invoke-Godot "bot_s11_$p" "--fixed-fps 60 -s tools/bot_runs.gd -- --campaign --only=s2_05_depth --answer=fork_path=path_$p --save=user://m51_check/s11_$p.json --log=user://m51_check/s11_$p.jsonl 3i"
        Test-Errors "bot_s11_$p" $s11
        Select-String -Path $s11.Log -Pattern '^\[botrun\] session=s2_05_depth' | ForEach-Object { Write-Host "    $($_.Line)" }
        if ($s11.Text -notmatch "outcome=win t=(\d+\.\d) .*path=$p .* end=cleared spawned=(\d+)/(\d+) " -or $Matches[2] -ne $Matches[3]) { $failures += "bot_s11_${p}: did not clear its three parts on $p" }
        if ($s11.Text -match 'session=s2_05_depth .* end=limit') { $failures += "bot_s11_${p}: an invincible run ended on the hidden cap" }
        if ($s11.Text -notmatch '\[botrun\] summary: s2_05_depth x1, .* 0 failures') { $failures += "bot_s11_${p}: run failed" }
    }
    # M47.5a (PLAN v9.3): the campaign hosted in the always-on GameHost hashes as the M43.3 refs,
    # and S8 hosted at a 1560x878 view with the handoff held matches the M50.1b ref (Arsenal's
    # packs moved it off M47's; merge). The refs are local (.check/ is ignored): a fresh clone
    # skips these two.
    if (Test-Path (Join-Path $root '.check/ref_m50_6/s8_arsenal_hash.jsonl')) {
    # M47.6c1: Stage 1's cold refs moved once (S0-S6, the endings): ref_m47_6c1. M60b: S0-S3 are
    # the basics (B1-B6), so their lines moved again (S4-S6 kept): ref_m60b. M61: S3 asks X1 and the
    # dash on its empty arena (the cards), so S3 moved again (S0-S2, S4-S6 kept): ref_m61. M62a: plus\r
    # s1_look (the look after X1 on the assets road): ref_m62a (every other line kept). M62b: s1_look
    # asks the HUD after the look (A4-A5), so its lines moved: ref_m62b (every other line kept). M63a:
    # plus s1_genre (G1-G2): ref_m63a (every other line kept). M63b: plus s1_enemies, s1_map, s1_dash
    # (G3-G5), and S3 asks X1 alone (its lines moved): ref_m63b (every other line kept). M63c: plus
    # s1_genre_show (G6), and the items' lines at play pace (G3-G5 moved): ref_m63c. M64.2 (with M64's
    # glitches in s1_map and s1_dash): no G2 (s1_genre), the look without the frame (s1_look), the show's
    # packs open (s1_genre_show), plus s1_look_late: ref_m64_2 (every other line kept).
    $shell =Invoke-Godot 'hash_shell_campaign' '--fixed-fps 60 -s tools/run_hash.gd -- --campaign --shell --compare=.check/ref_m64_3/campaign_hash.jsonl 1 2'
    Test-Errors 'hash_shell_campaign' $shell
    if ($shell.Text -notmatch '\[runhash\] summary: campaign shell, 28 runs, 0 failures') { $failures += 'hash_shell_campaign: hosted campaign hashes differ' }
    # M47.6c2: S0-S6 chained in one host with the carried start (the chain ref, born in M47.6c2).
    # M47.7b: the chain ref moved once (the bot slides in S1, on purpose): ref_m47_7b. M60b: and
    # again with the basics (B2's slide on the first input, B4's death: S3 starts cold): ref_m60b.
    # M61: and again with S3's asks (S3 runs longer, so S4-S6 start later): ref_m61. M62a: seed 2\r
    # takes the assets road, so it plays s1_look and its S4-S6 start after it: ref_m62a (seed 1 kept).
    # M62b: s1_look runs longer (the HUD's asks and landing), so seed 2 moved again: ref_m62b. M63a:
    # both seeds play s1_genre after X1 (or the look), so S4-S6 start after it: ref_m63a. M63b: then
    # the three items in each seed's G2 order, S4 passed by: ref_m63b. M63c: G6 in each seed's G2 slot,
    # the items' lines at play pace: ref_m63c. M64.2: the fixed road (the dash, the enemies, the look
    # before the show on the gameplay seed; no map, no S4): ref_m64_2.
    if (Test-Path (Join-Path $root '.check/ref_m64_3/chain_hash.jsonl')) {
    $chainHash = Invoke-Godot 'hash_chain' '--fixed-fps 60 -s tools/run_hash.gd -- --campaign --chain --compare=.check/ref_m64_3/chain_hash.jsonl 1 2'
    Test-Errors 'hash_chain' $chainHash
    if ($chainHash.Text -notmatch '\[runhash\] summary: campaign chain, 22 runs, 0 failures') { $failures += 'hash_chain: the chained Stage 1 hashes differ' }
    }
    # M47.6d2: S8's ref moved once (the clear endings): ref_m47_6d2. M50.5: and again with
    # Arcade's pack tuning (M50.2a) on the rework: ref_m50_5.
    # M50.6: and again with the stacked packs and weapon rarity (Arsenal only): ref_m50_6.
    $shellS8 = Invoke-Godot 'hash_shell_s8' '--fixed-fps 60 -s tools/run_hash.gd -- --campaign --session=s2_02_day_one --frames=10 --shell --viewport=1560x878 --handoff=120 --answer=fork_path=path_arsenal --compare=.check/ref_m50_6/s8_arsenal_hash.jsonl 1'
    Test-Errors 'hash_shell_s8' $shellS8
    if ($shellS8.Text -notmatch '\[runhash\] summary: campaign shell viewport=1560x878 handoff=120, 1 runs, 0 failures') { $failures += 'hash_shell_s8: hosted S8 hash differs' }
    }
}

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
