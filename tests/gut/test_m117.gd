extends GutTest
## M117 (mockup v35; the owner's mini-boss pick A): the first-run tutorial, its fixed rooms that
## light up as their lessons are done, INSTALLER.EXE, the one-heart floor, and the way out (the run,
## or the hub when the hub's TUTORIAL folder opened it). M146: four rooms now (POWER ON, FIRST BLOOD,
## FIRST MODULE, MINI-BOSS; rooms 2 and 3 in test_m146), and the way out hands over to BOOT SECTOR
## in place. Every disk test uses a scratch path.

const TEST_DIR := "user://m117_check"
const TEST_SAVE := "user://m117_check/save.json"
const TEST_LOG := "user://m117_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	SaveGame.go_inert()
	RunState.difficulty = Difficulty.EASY
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardGame.next_difficulty = -1
	CardGame.next_tutorial = false
	CardGame.force_title = false
	CardGame.title_shown = false
	CardGame.tutorial_to_hub = false
	CardGame.next_hub = false
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	_wipe()


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	RunState.invincible = false
	RunState.clear_pauses()
	RunState.difficulty = Difficulty.EASY
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardGame.next_difficulty = -1
	CardGame.next_tutorial = false
	CardGame.force_title = false
	CardGame.title_shown = false
	CardGame.tutorial_to_hub = false
	CardGame.next_hub = false
	CardGame.next_title = false
	CardProfile.force = false
	CardProfile.path = SaveGame.DEFAULT_PATH
	CardProfile.loaded = false
	CardProfile.writable = false
	_wipe()
	SaveGame.go_inert()
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _wipe() -> void:
	for f: String in [TEST_SAVE, TEST_SAVE + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)


func _boot(tut := true, seed_n := 7) -> void:
	CardGame.next_seed = seed_n
	CardGame.next_tutorial = tut
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)


func _foes() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


func _kill_all() -> void:
	for round_n in 3:
		for e in _foes():
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
		await wait_physics_frames(4)
	for p in get_tree().get_nodes_in_group(&"enemy_projectile"):
		p.queue_free()
	await wait_physics_frames(1)


func _put(at: Vector2) -> void:
	game.player.global_position = at
	game.player.velocity = Vector2.ZERO
	await wait_physics_frames(1)


func _mover() -> Mover:
	return Component.find(game.player, Mover) as Mover


## Every queued tutorial line said (the console's bubbles skipped).
func _flush_lines() -> void:
	for i in 16:
		game.perch.line = ""
		game.tutorial._pump()


## Room 1 done: walked, then a dash through the firewall.
func _room1() -> void:
	var y := game.player.global_position.y
	var x := CardTutorial.beam_x() - 6.0 * Tuning.TILE
	for i in 5:
		await _put(Vector2(x + i * Tuning.TILE, y))
	_mover().dash(Vector2(600, 0), 0.08)
	await _put(Vector2(CardTutorial.beam_x() + 30.0, y))


# --- the map --------------------------------------------------------------------------------------

func test_the_map_is_four_fixed_rooms_and_draws_nothing() -> void:
	var states := [RunState.director_rng.state, RunState.gameplay_rng.state, RunState.loot_rng.state, RunState.pick_rng.state]
	var a := CardTutorial.stage()
	var b := CardTutorial.stage()
	assert_eq(a.text(), b.text(), "hand-built: the same every time")
	assert_eq([RunState.director_rng.state, RunState.gameplay_rng.state, RunState.loot_rng.state, RunState.pick_rng.state], states,
		"no stream is drawn")
	assert_eq(a.rooms.size(), 4)
	assert_eq(a.grid, Vector2i(4, 1))
	assert_true(a.connected())
	assert_eq(a.rooms[CardTutorial.POWER].spawns.size(), 0, "room 1: no enemies")
	assert_eq(a.rooms[CardTutorial.FIGHT_ROOM].spawns.size(), CardTutorial.FOES.size(), "room 2: a short fight")
	for i: int in [CardTutorial.FIGHT_ROOM, CardTutorial.MODULE]:
		for s: Array in a.rooms[i].spawns:
			assert_true(String(s[0]) in CardFoes.IDS, "stage-1 commons only: %s" % s[0])
	assert_eq(a.rooms[CardTutorial.BOSS_ROOM].spawns, [[CardTutorial.BOSS_ID, StageRoom.cols / 2, 5]], "room 4: the mini-boss alone")
	assert_eq(a.rooms[CardTutorial.BOSS_ROOM].exit_side, "e", "room 4's east wall is the way out")
	assert_eq(a.keys_needed, 0)
	assert_eq(a.boss, -1, "no boss room: the run's boss beats (key, terminal, core) stay out")


# --- room 1: POWER ON -----------------------------------------------------------------------------

func test_room_1_a_walk_is_held_at_the_firewall_and_a_dash_goes_through() -> void:
	await _boot()
	assert_eq(game.current, CardTutorial.POWER)
	assert_true(game.room_view.door_shut("e"), "the way on is shut")
	_flush_lines()
	assert_true(CardTutorial.walk_line() in game.tutorial.said, "move")
	assert_eq(CardTutorial.walk_line(), "WASD TO MOVE. YOUR STEPS POWER THE ROOM.", "headless: the physical keys")
	var dark := game.room_view.light.lesson
	assert_between(dark, 0.0, 0.3, "the room starts powered down")
	var y := game.player.global_position.y
	var x := CardTutorial.beam_x()
	for i in 5:
		await _put(Vector2(x - (6 - i) * Tuning.TILE, y))
	_flush_lines()
	assert_true(InputSetup.expand_caps(CardTutorial.L_DASH) in game.tutorial.said, "then: the firewall, dash")
	assert_gt(game.room_view.light.lesson, dark, "the steps power the room")
	await _put(Vector2(x + 30.0, y))
	assert_lt(game.player.global_position.x, x, "a walk is put back on its side")
	assert_false(game.tutorial.beam_crossed)
	assert_true(game.room_view.door_shut("e"))
	_mover().dash(Vector2(600, 0), 0.08)
	await _put(Vector2(x + 30.0, y))
	assert_true(game.tutorial.beam_crossed, "a dash goes through")
	assert_false(game.room_view.door_shut("e"), "the door opens")
	_flush_lines()
	var beam := InputSetup.expand_caps(CardTutorial.L_BEAM)
	assert_eq(game.tutorial.said.filter(func(l: String) -> bool: return l != beam),
			[CardTutorial.walk_line(), InputSetup.expand_caps(CardTutorial.L_DASH)],
			"M146 review: two lines in room 1 (the walk's L_BEAM aside)")
	await wait_physics_frames(60)
	assert_almost_eq(game.room_view.light.lesson, 1.0, 0.01, "the room is lit")


# --- room 2: FIRST BLOOD (M146; its sleepers and room 3's Parry: test_m146) -----------------------

func test_normal_does_not_crowd_the_tutorial_fight() -> void:
	CardGame.next_difficulty = Difficulty.NORMAL
	await _boot()
	game.enter_room(CardTutorial.FIGHT_ROOM, "w")
	await wait_physics_frames(4)
	assert_eq(_foes().size(), CardTutorial.FOES.size())


# --- room 4: INSTALLER.EXE ------------------------------------------------------------------------

func test_room_4_installer_fills_its_bar_then_fires_and_cannot_kill() -> void:
	await _boot()
	game.enter_room(CardTutorial.BOSS_ROOM, "w")
	await wait_physics_frames(3)
	var boss := game.boss as InstallerBoss
	assert_not_null(boss, "INSTALLER.EXE is the room's boss")
	assert_eq(KitStage.boss_title(game.stage.stage_no), "INSTALLER.EXE", "its name under the bar")
	assert_gte(game.hud.boss_frac, 0.0, "the boss bar shows")
	assert_true(game.room_view.door_shut("e"))
	boss._left = 0.0
	await wait_physics_frames(2)
	assert_eq(boss.act, InstallerBoss.Act.FILL, "the install starts")
	await wait_seconds(Tuning.tut_boss_fill * 0.5)
	assert_between(boss.bar, 0.2, 0.9, "the bar fills")
	assert_gt(boss.tell_progress(), 0.0, "the brownout reads it")
	assert_false(boss.card_tells().is_empty(), "Anticipation marks the ring")
	assert_ne(boss.card_look, "installer_0", "the sprite's bar fills with it")
	await wait_seconds(Tuning.tut_boss_fill * 0.6)
	assert_eq(boss.attacks_done, [InstallerBoss.RING], "at 100% it fires a ring")
	assert_gt(get_tree().get_nodes_in_group(&"enemy_projectile").size(), Tuning.tut_boss_ring / 2, "the ring flies")
	# The one-heart floor.
	var hp := Component.find(game.player, Health) as Health
	for i in Tuning.card_hearts + 2:
		hp._invuln_until = -1.0
		hp.take(DamageInfo.make(1.0, &"projectile", &"enemy", boss.global_position))
	assert_almost_eq(hp.hp(), 1.0, 0.001, "the tutorial keeps one heart")
	assert_false(hp.dead)


func test_installer_stalls_at_99_in_phase_2_then_fires_twice() -> void:
	await _boot()
	game.enter_room(CardTutorial.BOSS_ROOM, "w")
	await wait_physics_frames(3)
	var boss := game.boss as InstallerBoss
	var h := Component.find(boss, Health) as Health
	h.take(DamageInfo.make(h.max_hp() * 0.55, &"projectile", &"player", boss.global_position))
	await wait_seconds(InstallerBoss.SHIFT_S + 0.2)
	assert_eq(boss.phase, 2)
	boss._left = 0.0
	await wait_seconds(Tuning.tut_boss_fill2 + 0.15)
	assert_eq(boss.act, InstallerBoss.Act.STALL, "stuck")
	assert_almost_eq(boss.bar, 0.99, 0.001, "at 99%")
	await wait_seconds(Tuning.tut_boss_stall + InstallerBoss.SECOND + 0.15)
	assert_eq(boss.attacks_done.size(), 1)
	var shots := get_tree().get_nodes_in_group(&"enemy_projectile").size()
	assert_gt(shots, InstallerBoss.ring_angles(0.0, 0.0).size(), "two rings")


func test_the_boss_down_opens_the_way_out_with_no_core_and_leads_into_the_run() -> void:
	await _boot()
	game.tutorial.said.clear()   # room 1's line said at boot
	game.enter_room(CardTutorial.BOSS_ROOM, "w")
	await wait_physics_frames(3)
	await _kill_all()
	await wait_seconds(1.2)
	assert_true(game.core.is_empty(), "no core in the tutorial")
	assert_false(game.room_view.door_shut("e"), "the way out opens")
	_flush_lines()
	assert_true(CardTutorial.L_TO_RUN in game.tutorial.said)
	var tab := InputSetup.expand_caps(CardTutorial.L_TAB)
	assert_eq(game.tutorial.said, [CardTutorial.L_BOSS, CardTutorial.L_TO_RUN, tab],
			"Polish (owner 2026-12-16): the Tab line is the corridor's last")
	var ends: Array = []
	game.tutorial.finished.connect(func(skipped: bool) -> void: ends.append(skipped))
	var gap := StageRoom.door_gap("e")
	await _put(Vector2(gap.position.x + Tuning.TILE * 0.8, gap.get_center().y))
	await wait_physics_frames(1)
	assert_eq(ends, [false], "the door ends the tutorial")
	assert_null(game.tutorial, "M146: handed over in place (the node is freed)")
	assert_eq(game.stage.biome, "boot", "BOOT SECTOR's start room")
	assert_eq(game.restarts, 0, "no reload")
	assert_false(CardGame.next_tutorial, "the real run next")
	assert_false(CardGame.next_hub)
	assert_false(game.perch.line.contains(tab), "said after the boss: the handoff does not repeat it")


func test_from_the_hubs_folder_the_way_out_goes_back_to_the_hub() -> void:
	CardGame.tutorial_to_hub = true
	await _boot()
	assert_true(game.tutorial.to_hub)
	game.enter_room(CardTutorial.BOSS_ROOM, "w")
	await wait_physics_frames(3)
	await _kill_all()
	await wait_seconds(1.2)
	_flush_lines()
	assert_true(CardTutorial.L_TO_HUB in game.tutorial.said)
	game.tutorial.finish()
	assert_true(CardGame.next_hub, "back on the hub")
	assert_false(CardGame.tutorial_to_hub, "once")


# --- the art --------------------------------------------------------------------------------------

func test_installer_art_its_bar_fills_and_turns_red_on_the_tell() -> void:
	assert_eq(KitTutorial.look(0.0), "installer_0")
	assert_eq(KitTutorial.look(1.0), "installer_%d" % KitTutorial.STEPS)
	assert_eq(KitTutorial.look(0.99), "installer_%d" % (KitTutorial.STEPS - 1), "99% is a step short")
	var bar_px := Vector2i(8 + KitTutorial.BAR - 2, 36)   # near the bar's right end (no outline offset)
	var empty := KitTutorial.installer(0, 0)
	var full := KitTutorial.installer(KitTutorial.STEPS, 0)
	var tell := KitTutorial.installer(KitTutorial.STEPS, 2)
	assert_eq(empty.at(bar_px.x, bar_px.y), KitArt.ramp("grey")[1], "empty: the track")
	assert_eq(full.at(bar_px.x, bar_px.y), KitArt.c("mint", 3), "installing: mint")
	assert_eq(tell.at(bar_px.x, bar_px.y), KitArt.c("red", 3), "the tell: red")
	assert_eq(KitArt.frames("installer_4"), 3, "registered with the kit")
	assert_not_null(KitArt.sprite("installer_4", 2))
	assert_eq(InstallerBoss.ring_angles(0.0, 0.0).size(), Tuning.tut_boss_ring - 2 * Tuning.card_boss_ring_gap, "two gaps")


# --- M117.1: the banner ---------------------------------------------------------------------------

func test_sysops_line_shows_on_the_room_too() -> void:
	await _boot()
	game.perch.line = ""
	game.tutorial.say("A FIREWALL. DASH THROUGH IT.")
	await wait_process_frames(2)
	var line := game.perch.spoken()
	assert_ne(line, "", "SYSOP talks")
	assert_eq(game.tutorial.banner_line, line, "the banner shows the console's line")
	assert_true(game.tutorial.banner.visible and game.tutorial.banner.is_inside_tree())
	var art := CardTutorial.banner_art(CardTutorial.L_PARRY % "SPACE")
	assert_lte(art.w, CardTutorial.BANNER_W + 10, "wrapped to the banner's width")
	# Polish (owner 2026-12-16): every key in a corridor line as a key cap, not its word.
	var capped := CardTutorial.banner_art(CardTutorial.L_PARRY % "SPACE", CardTutorial.BANNER_W, {1: ["SPACE"]})
	assert_eq(capped.h, art.h + 4, "2 px more above and below for the 12 px cap")
	assert_lte(capped.w, art.w, "the cap is narrower than the word")
	assert_eq(CardTutorial.banner_art("NO KEY HERE.", CardTutorial.BANNER_W, {}).h, CardTutorial.banner_art("NO KEY HERE.").h)
	var tut: CardTutorial = game.tutorial
	assert_eq(tut.banner_caps(tut.parry_line()).keys(), [1], "Parry's key")
	var reload := InputSetup.expand_caps(CardTutorial.L_RELOAD)
	assert_eq(tut.banner_caps(reload), {1: [reload.split(" ")[1].rstrip(".")]}, "R for reload")
	var tab := InputSetup.expand_caps(CardTutorial.L_TAB)
	assert_eq(tut.banner_caps(tab), {1: [tab.split(" ")[1]]}, "Tab for the links")
	assert_eq((tut.banner_caps(CardTutorial.walk_line())[0] as Array).size(), 4, "one cap per move key")
	assert_eq(tut.banner_caps(CardTutorial.L_BOSS), {}, "no key: words")
	var long := CardTutorial.banner_art("WORD " .repeat(60))
	assert_gt(long.h, 20, "a long line takes more rows")
	game.perch.line = ""
	await wait_process_frames(2)
	assert_eq(game.tutorial.banner_line, "", "gone with the console's line")


# --- M117.2: the hints, the gold SYSOP ---------------------------------------------------------------

func test_a_hint_points_after_a_pause_and_sysop_sits_by_the_line() -> void:
	await _boot()
	await _room1()
	game.enter_room(CardTutorial.FIGHT_ROOM, "w")
	await wait_physics_frames(3)
	assert_false(game.perch.visible, "SYSOP leaves its spot in the corridor")
	assert_true(game.tutorial.face_shown())
	game.tutorial.idle = 0.0
	assert_true(game.tutorial.hint().is_empty(), "no hint while the player is busy")
	game.tutorial.idle = CardTutorial.HINT_IDLE + 0.1
	var h := game.tutorial.hint()
	assert_true(h.has("at") and h.has("aim"), "M146: then the aim at the nearest sleeping bug")


func test_sysop_glows_gold_while_a_reroll_is_ready() -> void:
	var body := KitSysop.body("happy", "", 1, 0, true, 0)
	var rim := Perch.gold_rim(body)
	assert_eq(rim.w, body.w + 4)
	var gold := KitArt.ramp("gold")
	var found := false
	for x in rim.w:
		if rim.at(x, rim.h / 2) == gold[4] or rim.at(x, rim.h / 2) == gold[2]:
			found = true
	assert_true(found, "a gold rim")


# --- M117.3: a secret combo shows its modules; a gold SYSOP --------------------------------------

func test_a_secret_combo_names_the_modules_on_the_card() -> void:
	assert_eq(CardCombos.members_on(CardCombos.FOCUS, ["katana", "slow_motion"]), ["katana", "slow_motion"] as Array[String], "FOCUS's second row")
	assert_eq(CardCombos.members_on(CardCombos.FOCUS, ["katana", "anticipation"]), ["katana", "anticipation"] as Array[String])
	assert_eq(CardCombos.members_on(CardCombos.YEET, ["grapple", "crates", "timer"]), ["grapple", "crates"] as Array[String])


func test_the_secret_plate_shows_its_modules_icons_under_the_name() -> void:
	var plain := KitReadout.combo_size(CardCombos.YEET)
	var with := KitReadout.combo_size(CardCombos.YEET, 2)
	assert_eq(with.y, plain.y + KitReadout.ICON_ROW, "a row for the icons")
	var icons: Array = [KitCard.icon("grapple", CardModules.tag_of("grapple")), KitCard.icon("crates", CardModules.tag_of("crates"))]
	var g := KitReadout.combo_plate(CardCombos.YEET, CardCombos.source(CardCombos.YEET), icons)
	assert_eq(g.h, with.y)
	var found := 0
	var x := (g.w - KitReadout.icons_width(2)) / 2
	for i in 2:
		var ic: KitBuf = icons[i]
		for yy in 16:
			for xx in 16:
				if ic.at(xx, yy).a > 0.0 and g.at(x + xx, 30 + yy) == ic.at(xx, yy):
					found += 1
					break
		x += 16 + KitReadout.ICON_GAP
	assert_gt(found, 20, "both icons drawn in the row")


func test_hovering_a_secret_combo_shows_its_modules_by_its_name() -> void:
	var bar := BuffBar.new()
	add_child_autofree(bar)
	bar.add("secret", CardCombos.YEET, "", "", 0.0, 1, ["grapple", "crates"])
	bar.add("snap", "RAPID LINK", "+15% FIRE RATE", "auto_fire")
	assert_eq(bar.chips[0]["mods"], ["grapple", "crates"])
	assert_eq(bar.chips[1]["mods"], [], "a link keeps none")
	assert_eq(bar.size(), KitRoute.bar_size(BuffBar.MIN_SLOTS), "the chips stay one slot each")
	var tex := BuffBar.mods_tex(["grapple", "crates"])
	assert_eq(tex.get_width(), 4 + 2 * 16 + 7)
	var img := tex.get_image()
	var icon := KitCard.icon("grapple", CardModules.tag_of("grapple"))
	var same := 0
	for y in 16:
		for x in 16:
			if icon.at(x, y).a > 0.0 and img.get_pixel(2 + x, 2 + y).is_equal_approx(icon.at(x, y)):
				same += 1
	assert_gt(same, 20, "Grapple's icon drawn whole")


func test_sysop_is_gold_while_a_reroll_is_ready() -> void:
	var body := KitSysop.body("happy", "", 1, 0, true, 0)
	var gold := Perch.golden(body)
	var g3: Color = KitArt.ramp("gold")[3]
	var b3 := KitSysop.beige(3)
	var beige_n := 0
	var gold_n := 0
	for y in body.h:
		for x in body.w:
			if body.at(x, y).to_html(false) == b3.to_html(false):
				beige_n += 1
				if gold.at(x, y).to_html(false) == g3.to_html(false):
					gold_n += 1
	assert_gt(beige_n, 50)
	assert_eq(gold_n, beige_n, "every beige pixel of the case is gold")
