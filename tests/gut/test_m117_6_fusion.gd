extends GutTest
## M117.6 (owner 2026-12-13: "I used fusion 3 times and I wasn't sure that all weapons were inside
## the merged one"; picked KEEP BOTH + SHOW IT). A fusion keeps both parents' bullet mods (before:
## slot 1's only); a merge keeps the absorbed gun's; the card state, the beat and the mascot name
## every gun inside. Real input: G (the Fusion module's key) fuses and merges.
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m117_6_check/runs.jsonl"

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


func _lo() -> Loadout:
	return game.loadout()


func _hand(ids: Array) -> void:
	var lo := _lo()
	lo.clear()
	for i in ids.size():
		if i == 0:
			lo.replace_slot(0, StringName(ids[i]), 2)
		else:
			lo.set_weapon(StringName(ids[i]), 2)
	lo.active = 0
	game.lend_magazines()


func _g() -> void:
	var code: Key = CardGame.MODULE_KEYS[game.module_key("fusion")]
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	await wait_physics_frames(2)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await wait_physics_frames(2)


func _mod_ids(w: Weapon) -> Array[String]:
	var out: Array[String] = []
	for m in w.card_mods:
		out.append(String(m["id"]))
	out.sort()
	return out


func test_fusing_keeps_slot_twos_mods() -> void:
	await _boot()
	assert_true(game.card.slot_in("fusion", -1, CardModule.PROTOTYPE))
	_hand(["laser", "pistol"])
	CardBullets.give(_lo().slots[0], "pierce", false, 1)
	CardBullets.give(_lo().slots[1], "big_mag", true, 1)
	await _g()
	var w := _lo().slots[0]
	assert_eq(String(w.def.id), "bit_gun")
	assert_eq(_mod_ids(w), ["big_mag", "pierce"] as Array[String], "both parents' mods stay")
	assert_eq(CardBullets.level(w, "big_mag"), 2, "slot 2's gold roll stays gold")
	assert_eq(w.card_mag_scale, Tuning.card_mod_mag_gold, "its big magazine still counts")


func test_a_mod_on_both_parents_stays_once_at_the_stronger_roll() -> void:
	await _boot()
	assert_true(game.card.slot_in("fusion", -1, CardModule.PROTOTYPE))
	_hand(["laser", "pistol"])
	CardBullets.give(_lo().slots[0], "ricochet", false, 1)
	CardBullets.give(_lo().slots[1], "ricochet", true, 1)
	await _g()
	var w := _lo().slots[0]
	assert_eq(w.card_mods.size(), 1, "never a stack: one entry")
	assert_eq(CardBullets.level(w, "ricochet"), 2, "the gold roll wins")


func test_merging_three_times_keeps_every_parent_and_every_mod() -> void:
	await _boot()
	assert_true(game.card.slot_in("fusion", -1, CardModule.OVERCLOCKED))
	_hand(["laser", "pistol"])
	CardBullets.give(_lo().slots[0], "pierce", false, 1)
	CardBullets.give(_lo().slots[1], "ricochet", false, 1)
	await _g()
	var w := _lo().slots[0]
	_lo().set_weapon(&"shotgun", 1)
	CardBullets.give(_lo().slots[1], "split", false, 1)
	await _g()
	_lo().set_weapon(&"revolver", 1)
	CardBullets.give(_lo().slots[1], "explosive", true, 1)
	await _g()
	assert_eq(_lo().slots.size(), 1, "every gun went in")
	assert_eq(_lo().slots[0], w, "the legendary stayed itself")
	var parents: Array[String] = []
	for p in w.card_parents:
		parents.append(String(p))
	assert_eq(parents, ["laser", "pistol", "shotgun", "revolver"] as Array[String], "every parent, in order")
	assert_eq(_mod_ids(w), ["explosive", "pierce", "ricochet", "split"] as Array[String], "every mod")
	assert_eq(CardBullets.level(w, "explosive"), 2)
	# A new mod later never pushes the kept ones out: each gun inside brings its room.
	CardBullets.give(w, "chain", false, 1)
	assert_eq(w.card_mods.size(), 4, "room 1 x 4 guns: the oldest goes, three kept mods stay")
	CardBullets.give(w, "big_mag", false, 2)
	assert_eq(w.card_mods.size(), 5, "room 2 x 4 guns: nothing goes")


func test_the_gun_card_and_the_mascot_name_every_gun_inside() -> void:
	await _boot()
	assert_true(game.card.slot_in("fusion", -1, CardModule.OVERCLOCKED))
	_hand(["laser", "pistol"])
	await _g()
	var c: Dictionary = game.tower.card(0)
	assert_eq(c.get("inside", []), ["laser", "pistol"] as Array[String], "the card state lists the parents")
	assert_eq(CardGuns.inside_line(_lo().slots[0]), "BIT GUN: LASER + PISTOL.")
	_lo().set_weapon(&"shotgun", 1)
	await _g()
	assert_eq(game.tower.card(0).get("inside", []), ["laser", "pistol", "shotgun"] as Array[String])
	assert_eq(CardGuns.inside_line(_lo().slots[0]), "3 GUNS IN ONE: LASER + PISTOL + SHOTGUN.")
	_hand(["pistol"])
	assert_eq(game.tower.card(0).get("inside", []), [] as Array[String], "a plain gun holds none")


func test_the_fused_beat_flies_both_parents_in_and_lists_them() -> void:
	await _boot()
	assert_true(game.card.slot_in("fusion", -1, CardModule.PROTOTYPE))
	_hand(["laser", "pistol"])
	await _g()
	var beat: LevelBeat = null
	for n in game.find_children("LevelBeat", "", true, false):
		beat = n as LevelBeat
	assert_not_null(beat, "a FUSED beat")
	assert_eq(beat.word, "FUSED")
	assert_eq(beat.fly, ["laser", "pistol"] as Array[String], "both parents fly in")
	assert_eq(beat.inside, ["laser", "pistol"] as Array[String], "the row lists them")
	assert_lt(beat.life(), 1.5, "short: no long reveal")
