extends GutTest
## M113 (owner 2026-12-10, QOL pass): the mascot recompiles one module a stage into three new
## chips on the floor (taking one scraps the other two); a carried chip takes no shot while the
## room's fight is on; the end screen lists the passives; the status bar's fingers sit half in
## their socket. All fail on M112b (no recompile, a chip shot apart mid-fight, no passives on the
## end screen, the socket beside the fingers).

const TEST_LOG := "user://m113_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _boot() -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = 7
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _reroll_drops() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d in game.dropped:
		if int(d.get("reroll", 0)) > 0:
			out.append(d)
	return out


# --- the mascot's recompile ----------------------------------------------------------------------

func test_a_module_dropped_on_the_mascot_is_recompiled_into_three() -> void:
	await _boot()
	assert_true(game.card.slot_in("gold", 0, CardModule.ONE))
	game.tower.time_shift += 5000   # the install settles
	await wait_physics_frames(2)
	assert_true(game.can_recompile(), "out of a fight, once a stage")
	assert_true(game.grab(0, Tower.chip_rect(0).get_center()), "the chip in the hand")
	assert_eq(game.perch.lure, 1, "the mascot's frame shows while a chip is held")
	game.drag_to(game.perch_rect().get_center())
	assert_eq(game.perch.lure, 2, "brighter over it")
	assert_true(game.recompile(int(game.held["bay"])))
	assert_false(game.card.has("gold"), "the module left the card")
	var picks := _reroll_drops()
	assert_eq(picks.size(), CardGame.RECOMPILE_N, "three new chips on the floor")
	var ids := {}
	for d in picks:
		assert_ne(String(d["id"]), "gold", "never the same module")
		assert_false(game.card.has(String(d["id"])))
		assert_eq(int(d["state"]), CardModule.ONE, "at the module's state")
		ids[String(d["id"])] = true
	assert_eq(ids.size(), 3, "three different modules")
	assert_eq(game.recompiles, 1)
	assert_false(game.can_recompile(), "once a stage")
	# Taking one scraps the other two.
	var take := game.dropped.find(picks[1])
	game.dropped[take]["lock"] = 0
	assert_true(game.take_drop(take))
	assert_true(game.card.has(String(picks[1]["id"])), "the one taken is slotted")
	assert_eq(_reroll_drops().size(), 0, "the others are scrapped")


func test_the_recompile_waits_for_a_clear_and_comes_back_next_stage() -> void:
	await _boot()
	assert_true(game.card.slot_in("gold"))
	game.tower.time_shift += 5000
	await wait_physics_frames(2)
	game._recompile_stage = game.stage_no
	game._recompile_n = Tuning.card_recompiles
	assert_false(game.can_recompile(), "used this stage")
	assert_false(game.recompile(0))
	assert_true(game.card.has("gold"), "nothing happens")
	game._recompile_stage = game.stage_no - 1
	assert_true(game.can_recompile(), "a new stage: one more")
	game.terminal.is_open = true
	assert_false(game.can_recompile(), "not in the armory")
	game.terminal.is_open = false
	# A live enemy: no recompile in a fight.
	var foe := Node2D.new()
	foe.add_to_group(&"enemy")
	game.world.add_child(foe)
	if game.enemies_left() > 0:
		assert_false(game.can_recompile(), "not in a fight")
	foe.queue_free()


func test_a_release_over_the_mascot_recompiles() -> void:
	await _boot()
	assert_true(game.card.slot_in("gold"))
	game.tower.time_shift += 5000
	await wait_physics_frames(2)
	var at := Tower.chip_rect(0).get_center()
	assert_true(game.grab(0, at))
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = game.perch_rect().get_center() * game.k + game._ui.position
	assert_true(game._rearrange_input(up), "the release is used")
	assert_false(game.card.has("gold"))
	assert_eq(_reroll_drops().size(), CardGame.RECOMPILE_N)
	assert_eq(game.perch.lure, 0, "the frame goes")


# --- a carried chip in a fight -------------------------------------------------------------------

func test_a_carried_chip_takes_no_shot_while_the_fight_is_on() -> void:
	await _boot()
	var spot := Vector2(400, 300)
	game.drop_at("gold", game.current, 0, spot)
	game.dropped.back()["carrier"] = true
	game.dropped.back()["hits"] = 0
	game.room().cleared = false
	for i in Tuning.card_reject_hits + 1:
		var s := Node2D.new()
		s.add_to_group(&"player_projectile")
		game.world.add_child(s)
		s.global_position = spot - Vector2(0, 51)
		game._reject_tick()
		s.queue_free()
	assert_eq(game.dropped.size(), 1, "still whole mid-fight")
	assert_eq(int(game.dropped[0]["hits"]), 0, "no crack either")
	assert_eq(game.rejects, 0)


# --- the end screen's passives -------------------------------------------------------------------

func test_the_end_screen_lists_the_passives_with_their_level() -> void:
	await _boot()
	game.buff_bar.add("snap", "RAPID LINK", "+15% FIRE RATE", "gold")
	game.buff_bar.add("secret", "HAIR TRIGGER", "", "")
	game.buff_bar.add("timed", "CRATE BUFF", "+1", "crates", 5.0)
	game.buff_bar.extras["RAPID LINK"] = Tuning.card_term_link_step * 2.0
	var pas := game.end_passives()
	assert_eq(pas.size(), 2, "the links and the secret combos, not the timed buffs")
	assert_eq(String(pas[0]["name"]), "RAPID LINK")
	assert_eq(int(pas[0]["lv"]), 2, "its LV")
	assert_eq(int(pas[1]["lv"]), 0)
	var img := CardGame.end_passive(pas[0])
	assert_eq(Vector2i(img.w, img.h), Vector2i(KitTerm.PASSIVE_SLOT, KitTerm.PASSIVE_SLOT_H + 1 + KitTerm.PASSIVE_LEVEL_H))
	assert_eq(img.at(10, KitTerm.PASSIVE_SLOT_H + 2), KitArt.c("gold", 3), "the LV plate in gold")


# --- the status bar's socket ---------------------------------------------------------------------

func test_the_fingers_sit_half_in_their_socket() -> void:
	await _boot()
	await wait_process_frames(2)
	var links := game.hud_links
	var px := links.plug_x()
	var covered := links.slot_x() + HudLinks.PORT.x - px
	assert_eq(covered, HudLinks.SEAT)
	assert_between(covered, 2, HudLinks.PLUG.x - 2, "about half the fingers are in the socket, the rest shows")
	assert_lt(links.slot_x(), CardGame.TOWER_W, "the socket sits on the rack's side")


func test_the_mascot_plate_reads_used_of_max() -> void:
	await _boot()
	assert_true(game.card.slot_in("gold"))
	game.tower.time_shift += 5000
	await wait_physics_frames(2)
	await wait_process_frames(1)
	assert_eq(game.perch.recompile_max, Tuning.card_recompiles, "the plate shows")
	assert_eq(game.perch.recompile_used, 0, "0/1")
	assert_true(game.recompile(0))
	await wait_process_frames(1)
	assert_eq(game.perch.recompile_used, 1, "1/1 when done")
	# M116.1: the plate is gone; the lamp on SYSOP's base says if one is left.
	var gold := KitSysop.body("happy", "", 1, 1, 0, true, 0, false)
	var grey := KitSysop.body("happy", "", 0, 1, 0, true, 0, false)
	assert_eq(gold.at(KitSysop.RR_X + 3, KitSysop.RR_Y + 1), KitArt.ramp("gold")[3], "a lit gold lamp while one is left")
	assert_eq(grey.at(KitSysop.RR_X + 3, KitSysop.RR_Y + 1), KitArt.ramp("grey")[0], "dark once spent")
	var saved := Tuning.card_recompiles
	Tuning.card_recompiles = 2
	game.tower.time_shift += 5000   # the eject's flight is over
	assert_true(game.can_recompile(), "a second one when the tuning allows it")
	Tuning.card_recompiles = saved
