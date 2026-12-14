extends GutTest
## M134.1 (owner 2026-12-15): in STRATEGY MODE every module with a mechanic of its own is an ACTION
## or a BONUS. Module actions (CardStrategy.MOD_ACTIONS: BLINK, HOOK, SLASH, STANCE, DRINK, REWIND,
## PACK, FORM / LEAP, CAPTURE, FUSE) sit in the turn panel's second row (keys 4-9), cost 1 of the
## turn's 3 actions and do the module's thing on your turn; passives keep working (a damage bonus on
## a SHOT; Auto-fire fires once at END TURN). PIGGYBACK forms with Bank + Level-up too (a second
## TABLE row, one name). The Lucky Charm's icon is a four-leaf clover.
## These fail on the M134 tree (9046779): no CardStrategy.mod_ids / mod_pick / mod_act / rows /
## auto_shots, no Parry.turn_stance, Grapple.turn_throw, Undo.turn_rewind, Transform.turn_swipe;
## PIGGYBACK needs the Trainer; the Lucky Charm's icon is a red horseshoe.

const TEST_LOG := "user://m134_1_check/runs.jsonl"
const PROJECTILE := preload("res://entities/projectile.tscn")

var game: CardGame


func before_each() -> void:
	SaveGame.go_inert()
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardProfile.clear_discovered()


func after_each() -> void:
	if is_instance_valid(game):
		if game.strategy != null:
			game.strategy.leave()
		await wait_physics_frames(2)
		game.free()
	game = null
	HumanInput.turn_hold = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	CardProfile.clear_discovered()


func _boot() -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = 7
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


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


## STRATEGY MODE in bays 0 2 3 (its showcase seen) and module `id` in bay 1 (its state `state`).
func _combo(id := "", state := CardModule.PROTOTYPE) -> CardModule:
	game.legends_shown[CardCombos.STRATEGY_MODE] = true
	game.legends_shown[CardCombos.STRATEGY_SQUAD] = true
	for i in 3:
		assert_true(game.card.slot_in(["slow_motion", "anticipation", "path"][i], [0, 2, 3][i]))
	if id == "":
		return null
	assert_true(game.card.slot_in(id, 1, state))
	return game.card.module(id)


## A fight: a tough beetle at `off` from the player; then your turn.
func _fight(off := Vector2(330, 0)) -> Node2D:
	await _kill_all()
	game.room().cleared = false
	var foe := CardFoes.spawn("beetle", game.player.global_position + off) as Node2D
	await wait_physics_frames(2)
	var h := Component.find(foe, Health) as Health
	h.base_max_hp = 500.0
	h.hp_ratio = 1.0
	await _until_your_turn()
	return foe


func _until_your_turn() -> void:
	for i in 200:
		if game.strategy.your_turn():
			return
		await wait_physics_frames(1)


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.keycode = code
	ev.physical_keycode = code
	game._unhandled_input(ev)


func _toward_mid(from: Vector2, d: float) -> Vector2:
	var mid := StageRoom.floor_rect().get_center()
	var dir := (mid - from).normalized() if mid.distance_to(from) > 1.0 else Vector2.DOWN
	return from + dir * d


func _hp(n: Node) -> float:
	return (Component.find(n, Health) as Health).hp()


func _button(id: String) -> Dictionary:
	for b: Dictionary in game.strategy.buttons():
		if String(b["id"]) == id:
			return b
	return {}


# --- 1. the module actions -------------------------------------------------------------------------------

func test_a_blink_is_a_module_action_in_the_second_row_and_costs_one_action() -> void:
	await _boot()
	var tele := _combo("teleport")
	await _fight()
	var s := game.strategy
	assert_eq(s.mod_ids(), ["teleport"] as Array[String], "the module action on the card")
	assert_eq(s.button_ids(), [CardStrategy.MOVE, CardStrategy.DASH, CardStrategy.SHOT, CardStrategy.RELOAD, CardStrategy.END] as Array[String], "your row as before")
	var b := _button("teleport")
	assert_false(b.is_empty(), "BLINK is in the panel")
	assert_eq(String(b["label"]), "BLINK")
	assert_eq(String(b["key"]), "4", "its key cap: 4")
	assert_true(bool(b["mod"]))
	assert_gt((b["rect"] as Rect2).position.y, (_button(CardStrategy.END)["rect"] as Rect2).position.y, "a second row, under yours")
	assert_eq(s.readout("teleport"), "%d TILES" % roundi(Tuning.card_teleport_distance / Tuning.TILE))
	var room := Rect2(Vector2(game.room_at), Vector2(StageRoom.art_size()))
	assert_true(room.encloses(s.panel_rect()), "the panel stays in the room")
	for bb: Dictionary in s.buttons():
		assert_true(s.panel_rect().encloses(bb["rect"] as Rect2), "%s inside the panel" % bb["id"])
	# Key 4 picks it (it aims: a click in the room takes it).
	_key(KEY_4)
	assert_eq(s.mode, "teleport")
	var from: Vector2 = game.player.global_position
	var to := _toward_mid(from, 150.0)
	assert_true(s.act(to), "the click blinks")
	assert_almost_eq(game.player.global_position.distance_to(from), 150.0, 2.0, "to the click, inside its ring")
	assert_eq(int(tele.get(&"used")), 1, "the module's own blink")
	assert_eq(s.actions, Tuning.card_strategy_actions - 1, "one action")
	assert_true(s.off("teleport"), "its charge is spent: dark while it cools")
	assert_eq(s.readout("teleport"), "COOLING")


func test_a_fourth_action_is_refused_a_module_action_too() -> void:
	await _boot()
	_combo("teleport")
	var foe := await _fight(Vector2(240, 0))
	var s := game.strategy
	s.mode = CardStrategy.SHOT
	for k in 3:
		assert_true(s.shoot_at(foe.global_position))
		await wait_physics_frames(2)
	assert_eq(s.actions, 0)
	var at: Vector2 = game.player.global_position
	assert_true(s.off("teleport"), "dark with no action left")
	assert_false(s.mod_pick("teleport"), "refused")
	assert_eq(s.said, "NO ACTION LEFT")
	assert_false(s.mod_act("teleport", _toward_mid(at, 150.0)))
	assert_eq(game.player.global_position, at, "no blink")


func test_drink_heals_at_once_for_one_action() -> void:
	await _boot()
	var flask := _combo("flask")
	await _fight()
	var s := game.strategy
	var h := Component.find(game.player, Health) as Health
	assert_eq(s.readout("flask"), "FULL HP", "full hearts: dark")
	assert_true(s.off("flask"))
	h.hp_ratio = 0.5
	var hp0 := h.hp()
	assert_false(s.off("flask"))
	_key(KEY_4)   # it does not aim: the key drinks at once
	assert_gt(h.hp(), hp0, "healed")
	assert_eq(int(flask.get(&"drinks")), 1)
	assert_eq(s.actions, Tuning.card_strategy_actions - 1)
	assert_eq(s.mode, CardStrategy.SHOT, "then SHOT is offered")


func test_the_hook_runs_to_its_end_at_once_and_pulls() -> void:
	await _boot()
	var hook := _combo("grapple")
	var foe := await _fight(Vector2(220, 0))
	var s := game.strategy
	var d0 := foe.global_position.distance_to(game.player.global_position)
	assert_true(s.mod_pick("grapple"))
	assert_eq(s.mode, "grapple", "it aims")
	assert_true(s.act(foe.global_position))
	assert_eq(int(hook.get(&"pulls")), 1, "the beetle is pulled")
	assert_lt(foe.global_position.distance_to(game.player.global_position), d0 - 60.0, "to the player, on your turn")
	var h: Variant = hook.get(&"hook")
	assert_true(not is_instance_valid(h) or (h as Node).is_queued_for_deletion(), "the hook is done")
	assert_true(s.your_turn() and get_tree().paused, "the world still held")
	assert_eq(s.actions, Tuning.card_strategy_actions - 1)
	assert_true(s.off("grapple"), "cooling")


func test_stance_runs_through_the_enemy_turn_and_parries_its_first_shot() -> void:
	await _boot()
	var parry := _combo("parry")
	await _fight(Vector2(330, 0))
	var s := game.strategy
	assert_true(s.mod_pick("parry"), "STANCE at once")
	assert_true(s.parry_armed)
	assert_eq(s.readout("parry"), "ARMED")
	assert_true(s.off("parry"), "once a turn")
	assert_false(bool(parry.call(&"in_stance")), "it waits for the enemies' turn")
	var me: Vector2 = game.player.global_position
	RunState.spawn(PROJECTILE, me + Vector2(-150, 0), {&"kind": &"enemy_projectile", &"faction": &"enemy", &"velocity": Vector2(300, 0), &"damage": 1.0})
	await wait_physics_frames(1)
	s.end_turn()
	await wait_physics_frames(2)
	assert_true(bool(parry.call(&"in_stance")) or int(parry.get(&"parries")) > 0, "the stance runs on the enemies' turn")
	await _until_your_turn()
	assert_gte(int(parry.get(&"parries")), 1, "the shot was parried")
	assert_gte(int(parry.get(&"returned")), 1, "and sent back")
	assert_false(bool(parry.call(&"in_stance")), "the stance ended at it")
	assert_false(s.parry_armed)


func test_rewind_puts_you_back_where_your_last_turn_started() -> void:
	await _boot()
	var undo := _combo("undo")
	await _fight(Vector2(330, -100))
	var s := game.strategy
	var a: Vector2 = game.player.global_position
	assert_true(s.move_to(_toward_mid(a, 100.0)))
	s.end_turn()
	await _until_your_turn()
	var b: Vector2 = game.player.global_position
	assert_ne(b, a)
	assert_true(s.move_to(_toward_mid(b, 60.0)))
	assert_eq(s.readout("undo"), "1 TURN")
	assert_true(s.mod_pick("undo"), "REWIND at once")
	assert_eq(game.player.global_position, a, "back where the last turn started")
	assert_eq(int(undo.get(&"used")), 1)
	assert_eq(s.actions, 1, "a move and the rewind")
	assert_true(s.off("undo"), "its cooldown")
	assert_false(bool(undo.call(&"rewind")), "its key still does nothing in a turn fight")


func test_capture_takes_a_weak_enemy_in_reach() -> void:
	await _boot()
	var tr := _combo("trainer")
	var foe := await _fight(Vector2(60, 0))
	var s := game.strategy
	assert_eq(s.readout("trainer"), "NONE NEAR", "a strong one: nothing to take")
	(Component.find(foe, Health) as Health).hp_ratio = 0.05
	assert_eq(s.capture_targets(), [foe] as Array[Node2D])
	assert_true(s.mod_pick("trainer"))
	assert_eq(s.mode, "trainer", "it aims at an enemy")
	assert_true(s.act(foe.global_position))
	assert_eq((tr.get(&"team") as Array).size(), 1, "captured")
	assert_eq(s.actions, Tuning.card_strategy_actions - 1)


func test_form_then_shot_is_the_claws() -> void:
	await _boot()
	var beast := _combo("transform")
	var foe := await _fight(Vector2(70, 0))
	var s := game.strategy
	assert_eq(s.readout("transform"), "CHARGING")
	beast.set(&"gauge", Tuning.card_beast_kills)
	assert_true(s.mod_pick("transform"), "FORM at once")
	assert_true(bool(beast.call(&"in_form")))
	assert_eq(s.mod_label("transform"), "LEAP")
	assert_eq(s.readout("transform"), "IN FORM", "no leap at PROTOTYPE")
	var hp0 := _hp(foe)
	assert_true(s.shoot_at(foe.global_position), "SHOT in form")
	assert_eq(int(beast.get(&"swipes")), 1, "a swipe")
	assert_lt(_hp(foe), hp0)
	assert_eq(s.actions, 1)


func test_many_module_actions_wrap_into_rows_inside_the_room() -> void:
	await _boot()
	_combo()
	game.card.slots.resize(9)
	var ids := ["teleport", "flask", "parry", "booster", "undo", "fusion"]
	for i in ids.size():
		assert_true(game.card.slot_in(ids[i], 3 + i if i > 0 else 1))
	await _fight()
	var s := game.strategy
	assert_eq(s.mod_ids().size(), 6)
	var rows := s.rows()
	assert_gte(rows.size(), 3, "your row and at least two of module actions")
	for r: Array in rows.slice(1):
		assert_lte(s.row_w(r), s.row_w(rows[0]), "a module row is no wider than yours")
	var room := Rect2(Vector2(game.room_at), Vector2(StageRoom.art_size()))
	assert_true(room.encloses(s.panel_rect()))
	var keys: Array = s.buttons().filter(func(b: Dictionary) -> bool: return bool(b["mod"])).map(func(b: Dictionary) -> String: return String(b["key"]))
	assert_eq(keys, ["4", "5", "6", "7", "8", "9"])


# --- 2. bonuses -----------------------------------------------------------------------------------------

func test_a_passive_damage_bonus_applies_to_a_turn_shot() -> void:
	await _boot()
	var qd := _combo("quick_draw")
	var foe := await _fight(Vector2(240, 0))
	var s := game.strategy
	assert_eq(s.mod_ids(), [] as Array[String], "Quick-draw is a bonus, not an action")
	s.mode = CardStrategy.SHOT
	var hp0 := _hp(foe)
	assert_true(s.shoot_at(foe.global_position))
	await wait_physics_frames(2)
	var plain := hp0 - _hp(foe)
	assert_gt(plain, 0.0)
	qd.set(&"boost_left", 5.0)   # a switch's boost (game time: it waits on your turn)
	var hp1 := _hp(foe)
	assert_true(s.shoot_at(foe.global_position))
	await wait_physics_frames(2)
	assert_almost_eq(hp1 - _hp(foe), plain * float(qd.call(&"mult")), 0.05, "the boosted shot hits x mult")


func test_auto_fire_fires_once_by_itself_at_end_turn() -> void:
	await _boot()
	var auto := _combo("auto_fire")
	var foe := await _fight(Vector2(240, 0))
	var s := game.strategy
	assert_eq(s.mod_ids(), [] as Array[String], "a bonus")
	var hp0 := _hp(foe)
	s.end_turn()
	assert_eq(s.auto_shots, 1, "END TURN fired the held gun")
	await _until_your_turn()
	assert_lt(_hp(foe), hp0, "and it hit")
	assert_eq(int(auto.get(&"shots")), 0, "its own fire still waits in turn fights")


# --- 3. PIGGYBACK with Level-up -----------------------------------------------------------------------

func test_piggyback_forms_with_bank_and_level_up_and_still_with_the_trainer() -> void:
	assert_true(CardCombos.PIGGYBACK in CardCombos.formed(["bank", "level_up", "", ""]), "Bank + Level-up")
	assert_true(CardCombos.PIGGYBACK in CardCombos.formed(["bank", "", "trainer", ""]), "Bank + Trainer")
	assert_false(CardCombos.PIGGYBACK in CardCombos.formed(["bank", "gold", "", ""]))
	assert_false(CardCombos.PIGGYBACK in CardCombos.formed(["level_up", "trainer", "", ""]), "the Bank is needed")
	assert_eq(CardCombos.formed(["bank", "level_up", "trainer", ""]).count(CardCombos.PIGGYBACK), 1, "both: once")
	assert_eq(CardCombos.members_on(CardCombos.PIGGYBACK, ["bank", "level_up"]), ["bank", "level_up"] as Array[String])
	var e: Dictionary = PatchBoard.entries_of(CardCombos.TABLE).filter(func(x: Dictionary) -> bool: return x["name"] == CardCombos.PIGGYBACK)[0]
	assert_eq(e["mem"], ["bank", "trainer"] as Array[String])
	assert_eq(e["alt"], "level_up", "the CODEX reads BANK + TRAINER OR LEVEL-UP")
	assert_eq(KitBoard.sockets(e), ["bank", "trainer", "level_up"] as Array[String])


func test_with_level_up_the_piggy_levels_on_its_kills_and_shoots_its_own_target() -> void:
	await _boot()
	await _kill_all()
	assert_true(game.card.slot_in("bank", 0))
	assert_true(game.card.slot_in("level_up", 1))
	var bank := game.card.module("bank")
	assert_true(game.card.has_combo(CardCombos.PIGGYBACK), "formed without a Trainer")
	assert_null(bank.call(&"team_focus"), "no team: no team target (its own nearest)")
	assert_eq(int(bank.get(&"pig_lv")), 1)
	for k in Tuning.card_trainer_levels[0]:
		bank.call(&"on_kill", null, DamageInfo.make(1.0, &"projectile", &"player", Vector2.ZERO, Bank_PIGGY()))
	assert_eq(int(bank.get(&"pig_lv")), 2, "a level on its own kills (Trainer's steps)")
	assert_almost_eq(float(bank.call(&"piggyback_mult")), 1.0 + Tuning.card_trainer_damage_lv, 0.0001)
	# With the Trainer instead: still PIGGYBACK.
	game.card.eject(1)
	assert_false(game.card.has_combo(CardCombos.PIGGYBACK))
	assert_true(game.card.slot_in("trainer", 1))
	assert_true(game.card.has_combo(CardCombos.PIGGYBACK), "Bank + Trainer as before")


func Bank_PIGGY() -> StringName:
	return &"card_piggy"


# --- 4. the clover ---------------------------------------------------------------------------------------

func test_the_lucky_charm_icon_is_a_green_clover_that_fits_the_chip() -> void:
	var ic := KitCard.icon("lucky_7", "LOOT")
	var lime := 0
	var red := 0
	for y in 16:
		for x in 16:
			if not ic.filled(x, y):
				continue
			var c := ic.at(x, y)
			if c.is_equal_approx(KitArt.c("lime", 2)) or c.is_equal_approx(KitArt.c("lime", 1)):
				lime += 1
			if c.is_equal_approx(KitArt.c("red", 3)):
				red += 1
	assert_gt(lime, 40, "green leaves")
	assert_eq(red, 0, "no red horseshoe")
	var r := ic.img.get_used_rect()
	assert_eq(r, Rect2i(1, 1, 13, 13), "13 x 13 inside the chip's window (rows 0..14)")
	# Four leaves: the ink gaps on the diagonals between them, the lit middle.
	assert_false(ic.filled(1 + 4, 1 + 4) or ic.filled(1 + 8, 1 + 4) or ic.filled(1 + 4, 1 + 8), "the gaps between the leaves")
	assert_true(ic.at(1 + 6, 1 + 6).is_equal_approx(KitArt.c("lime", 3)), "the middle")
	var plate := InstallFx.plate_buf("lucky_7", 2, false)
	assert_not_null(plate)
