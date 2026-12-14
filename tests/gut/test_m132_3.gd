extends GutTest
## M132.3 (owner feedback 2026-12-14 on STRATEGY MODE): STRATEGY DECK (STRATEGY MODE + Booster, the
## hand of cards) is gone; STRATEGY SQUAD (STRATEGY MODE + Trainer, card-wide) takes its row: in a
## turn fight each awake monster gets 1 MOVE + 1 ACTION on your turn (Tab or a click selects it) and
## never acts on its own while the fight runs. The turn plate and the panel on top sit lower, T's
## tag gives its cap a margin and centres "REAL TIME". These fail on the M132.2 tree (d14d16a): no
## STRATEGY_SQUAD, STRATEGY DECK still in the table, no CardStrategy.unit / unit_move / unit_attack,
## no Trainer turn_attack, no CardStrategy.PLATE_Y / tag_text_at (the plate at 6, the tag 14 high).

const TEST_LOG := "user://m132_3_check/runs.jsonl"
const TEST_SAVE := "user://m132_3_check/save.json"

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
	CardProfile.force = false
	CardProfile.path = SaveGame.DEFAULT_PATH
	CardProfile.loaded = false
	CardProfile.writable = false
	CardProfile.existed = false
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


## STRATEGY MODE in bays 0 2 3, Trainer in bay 1 (STRATEGY SQUAD); both showcases seen. Returns the Trainer.
func _squad() -> CardModule:
	game.legends_shown[CardCombos.STRATEGY_MODE] = true
	game.legends_shown[CardCombos.STRATEGY_SQUAD] = true
	var ids := ["slow_motion", "trainer", "anticipation", "path"]
	for i in 4:
		assert_true(game.card.slot_in(ids[i], i))
	return game.card.module("trainer")


## A clean room, a beetle beside the player captured into the team (any HP). Returns the team size.
func _monster(tr: CardModule, off := Vector2(-90, 0)) -> int:
	await _kill_all()
	var e := CardFoes.spawn("beetle", game.player.global_position + off) as Node2D
	await wait_physics_frames(2)
	assert_true(bool(tr.call(&"capture", e, true)), "captured")
	await wait_physics_frames(2)
	return (tr.get(&"team") as Array).size()


## A fight in the room: a tough beetle at `off` from the player; then your turn.
func _fight(off := Vector2(330, 0)) -> Node2D:
	game.room().cleared = false
	var foe := CardFoes.spawn("beetle", game.player.global_position + off) as Node2D
	await wait_physics_frames(2)
	var h := Component.find(foe, Health) as Health
	h.base_max_hp = 500.0
	h.hp_ratio = 1.0
	for i in 200:
		if game.strategy.your_turn():
			break
		await wait_physics_frames(1)
	return foe


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.keycode = code
	ev.physical_keycode = code
	game._unhandled_input(ev)


# --- 1. STRATEGY DECK is gone, STRATEGY SQUAD has its row --------------------------------------------

func test_strategy_deck_is_gone_and_an_old_save_naming_it_still_loads() -> void:
	for row: Array in CardCombos.TABLE:
		assert_ne(String(row[0]), "STRATEGY DECK", "gone from the table")
	assert_false((CardCombos as Script).get_script_constant_map().has("STRATEGY_DECK"))
	assert_false(CardCombos.formed(["slow_motion", "anticipation", "path", "booster"]).has("STRATEGY DECK"))
	var s := CardStrategy.new()
	for m: StringName in [&"deck_on", &"draw", &"deck", &"select_card", &"deal_frac", &"shape_shot"]:
		assert_false(s.has_method(m), "the hand's code is gone: %s" % m)
	for key: String in ["card_strategy_draw", "card_strategy_play", "card_strategy_deal_s"]:
		assert_eq(Tuning.get(key), null, "its Tuning key is gone: %s" % key)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://m132_3_check"))
	var raw := SaveGame.new_state()
	raw[CardProfile.DISCOVERED] = {"modules": [], "guns": [], "combos": ["BULLET TIME", "STRATEGY DECK"]}
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(raw))
	f.close()
	CardProfile.path = TEST_SAVE
	CardProfile.force = true
	CardProfile.load_profile()
	assert_true("STRATEGY DECK" in CardProfile.found("combos"), "the old name stays in the save")
	assert_eq(CardGame.combo_counts().x, 1, "only BULLET TIME counts as found")
	var b := PatchBoard.new()
	b.setup("M132.3")
	add_child_autofree(b)
	assert_false(b.entries.any(func(e: Dictionary) -> bool: return String(e["name"]) == "STRATEGY DECK"), "no cell for it")
	assert_true(b.entries.any(func(e: Dictionary) -> bool: return String(e["name"]) == CardCombos.STRATEGY_SQUAD), "SQUAD's cell")


func test_strategy_squad_forms_with_the_four_modules_anywhere() -> void:
	var n := CardCombos.STRATEGY_SQUAD
	assert_eq(n, "STRATEGY SQUAD")
	assert_eq(CardCombos.members(n), ["slow_motion", "anticipation", "path", "trainer"])
	var on := CardCombos.formed(["trainer", "path", "", "anticipation", "slow_motion"])
	assert_true(n in on and CardCombos.STRATEGY_MODE in on, "apart, any order: both form")
	assert_false(n in CardCombos.formed(["slow_motion", "anticipation", "path"]), "three chips: STRATEGY MODE only")
	assert_false(n in CardCombos.formed(["slow_motion", "anticipation", "trainer", "booster"]), "Path is a member")
	assert_true(n in CardCombos.ANYWHERE)
	assert_true(CardCombos.legendary(n))
	assert_false(CardCombos.snaps(n))
	assert_lte(String(CardCombos.DESC[n]).length(), 22)
	assert_eq(CardCombos.legend_lines(n)[0], "YOUR MONSTERS TAKE TURNS")
	assert_eq(CardCombos.source(n), "trainer")
	assert_true(KitRoute.GLYPHS.has(n), "its glyph")
	assert_false(KitRoute.GLYPHS.has("STRATEGY DECK"))
	# The table keeps its size and its six legendaries (SQUAD in DECK's place).
	assert_eq(CardCombos.TABLE.size(), 38)


# --- 2. your monsters' turns ---------------------------------------------------------------------------

func test_in_a_squad_turn_a_monster_gets_one_move_and_one_action_then_is_spent() -> void:
	await _boot()
	var tr := _squad()
	assert_eq(await _monster(tr), 1)
	var foe := await _fight()
	var s := game.strategy
	assert_true(s.your_turn())
	assert_true(s.squad_on())
	assert_eq(s.unit, -1, "your turn starts on you")
	assert_eq(s.squad_units(), [0] as Array[int])
	# Tab selects the monster, MOVE picked.
	_key(KEY_TAB)
	assert_eq(s.unit, 0)
	assert_eq(s.mode, CardStrategy.MOVE)
	assert_false(s.can_move(), "the player's MOVE is not the selected unit's")
	var body := s.unit_body(0)
	var from := body.global_position
	assert_true(s.unit_move(0, from + Vector2(2000, 0)))
	assert_lte(body.global_position.distance_to(from), Tuning.card_squad_move + 1.0, "never past its ring")
	assert_gt(body.global_position.distance_to(from), Tuning.card_squad_move * 0.5, "it walked toward the click")
	assert_false(s.unit_move(0, from), "one move a turn")
	assert_eq(s.mode, CardStrategy.ATTACK, "then its action")
	# The foe beside it: its bite (BITE: melee), at once, while the world is held.
	foe.global_position = body.global_position + Vector2(50, 0)
	var h := Component.find(foe, Health) as Health
	var hp0 := h.hp()
	assert_false(s.unit_attack(0, foe.global_position + Vector2(0, 400)), "nothing there: refused")
	assert_eq(s.said, "OUT OF REACH")
	assert_true(s.unit_attack(0, foe.global_position))
	assert_lt(h.hp(), hp0, "its hit landed")
	assert_almost_eq(hp0 - h.hp(), float(tr.call(&"damage_at", 1)), 0.01, "its own damage at LV 1")
	assert_false(s.unit_left(0), "1 move + 1 action: spent")
	assert_false(s.unit_attack(0, foe.global_position), "no second action")
	assert_eq(s.unit, -1, "spent: the turn passes back to you")
	assert_eq(s.unit_moves, 1)
	assert_eq(s.unit_attacks, 1)
	assert_true(get_tree().paused, "still your turn")
	# Next turn: it has both again.
	s.end_turn()
	for i in 200:
		if s.your_turn():
			break
		await wait_physics_frames(1)
	assert_true(s.unit_left(0) and s.can_unit_move(0) and s.can_unit_act(0), "refilled on your next turn")


func test_a_monster_kill_levels_it_as_usual() -> void:
	await _boot()
	var tr := _squad()
	await _monster(tr)
	await _fight()
	var s := game.strategy
	var weak := CardFoes.spawn("beetle", s.unit_body(0).global_position + Vector2(40, 0)) as Node2D
	await wait_physics_frames(1)
	var team: Array = tr.get(&"team")
	(team[0] as Dictionary)["kills"] = 1   # one kill from LV 2
	var hw := Component.find(weak, Health) as Health
	hw.base_max_hp = 1.0
	hw.hp_ratio = 1.0
	assert_true(s.select_unit(0))
	s.mode = CardStrategy.ATTACK
	assert_true(s.unit_attack(0, weak.global_position))
	assert_true(hw.dead, "its bite killed it")
	assert_eq(int((team[0] as Dictionary)["lv"]), 2, "and the kill levelled it")


func test_monsters_cannot_act_on_the_enemy_turn_with_squad() -> void:
	await _boot()
	var tr := _squad()
	await _monster(tr)
	var foe := await _fight(Vector2(200, 0))
	var s := game.strategy
	var body := s.unit_body(0)
	var at := body.global_position
	var h := Component.find(foe, Health) as Health
	var hp0 := h.hp()
	s.end_turn()
	assert_false(s.unit_move(0, at + Vector2(60, 0)), "no orders on the enemy turn")
	assert_false(s.select_unit(0))
	await wait_physics_frames(30)
	assert_false(s.your_turn())
	assert_eq(body.global_position, at, "it does not walk on its own")
	assert_eq(h.hp(), hp0, "nor attack")
	assert_eq(int(tr.get(&"team_shots")), 0)


func test_without_squad_running_monsters_act_on_their_own_as_before() -> void:
	# Trainer + STRATEGY MODE always form SQUAD, so the case is the same team with turns off (T): real
	# time, the monster walks to the foe and bites on its own (the tick's old path).
	await _boot()
	var tr := _squad()
	await _monster(tr)
	var foe := await _fight(Vector2(260, 0))
	var s := game.strategy
	assert_true(s.squad())
	s.toggle()
	assert_false(s.fighting())
	assert_false(s.squad(), "no turn fight: the monsters are their own")
	var body := s.unit_body(0)
	var d0 := body.global_position.distance_to(foe.global_position)
	await wait_physics_frames(40)
	assert_lt(body.global_position.distance_to(foe.global_position), d0, "it walks to the foe by itself")
	# A run without the Trainer: STRATEGY MODE alone deals no squad.
	await _kill_all()
	game.card.eject(1)
	await wait_physics_frames(2)
	assert_false(s.squad_on())


func test_a_click_selects_a_unit_and_the_panel_shows_its_buttons() -> void:
	await _boot()
	var tr := _squad()
	await _monster(tr)
	await _fight()
	var s := game.strategy
	var ids: Array = s.buttons().map(func(b: Dictionary) -> String: return String(b["id"]))
	assert_eq(ids, [CardStrategy.MOVE, CardStrategy.DASH, CardStrategy.SHOT, CardStrategy.RELOAD, CardStrategy.END], "yours")
	assert_true(s.act(s.unit_body(0).global_position + Vector2(0, -12)), "a click on the monster selects it")
	assert_eq(s.unit, 0)
	ids = s.buttons().map(func(b: Dictionary) -> String: return String(b["id"]))
	assert_eq(ids, [CardStrategy.MOVE, CardStrategy.ATTACK, CardStrategy.NEXT, CardStrategy.END], "the monster's")
	var keys: Array = s.buttons().map(func(b: Dictionary) -> String: return String(b["key"]))
	assert_eq(keys, ["1", "2", "TAB", "SPACE"])
	var room := Rect2(Vector2(game.room_at), Vector2(StageRoom.art_size()))
	assert_true(room.encloses(s.panel_rect()), "the panel stays in the room")
	assert_eq(s.readout(CardStrategy.ATTACK), "BITE")
	assert_eq(s.readout(CardStrategy.MOVE), "4 TILES")
	_key(KEY_2)
	assert_eq(s.mode, CardStrategy.ATTACK, "2: ATTACK")
	_key(KEY_TAB)
	assert_eq(s.unit, -1, "Tab: back to you")
	assert_eq(Tuning.card_squad_move, 4.0 * Tuning.TILE)


# --- 3. the plate and the tag -----------------------------------------------------------------------------

func test_the_plate_and_the_top_panel_sit_lower_and_the_tag_centres_its_text() -> void:
	assert_gt(CardStrategy.PLATE_Y, 6.0, "the plate lower than M128.2's 6 px")
	assert_gt(CardStrategy.TOP_Y, 4.0, "the panel on top lower than M128.2's 4 px")
	assert_gte(CardStrategy.TAG_CAP.y, 2.0, "T's cap clear of the tag's top rim (it sat on it)")
	assert_lte(CardStrategy.TAG_CAP.y + 12.0, CardStrategy.TAG_H - 2.0, "and of its bottom rim")
	var what := "REAL TIME"
	var at := CardStrategy.tag_text_at(what)
	var left := at.x - (CardStrategy.TAG_CAP.x + CardStrategy.cap_w(CardStrategy.toggle_cap()))
	var right := (CardStrategy.tag_w(what) - 1.0) - (at.x + KitArt.text_width(what))
	assert_lte(absf(left - right), 1.0, "centred across (cap to rim): %d / %d" % [left, right])
	var top := at.y - 1.0
	var bottom := (CardStrategy.TAG_H - 1.0) - (at.y + CardStrategy.TEXT_ROWS)
	assert_lte(absf(top - bottom), 1.0, "centred up and down: %d / %d" % [top, bottom])
	await _boot()
	game.legends_shown[CardCombos.STRATEGY_MODE] = true
	for i in 3:
		assert_true(game.card.slot_in(["slow_motion", "anticipation", "path"][i], [0, 2, 3][i]))
	await _kill_all()
	await _fight()
	var s := game.strategy
	assert_eq(s.plate_y(), game.room_at.y + CardStrategy.PLATE_Y)
	# The player low in the room: the panel goes on top, TOP_Y under the room's top.
	var fl := StageRoom.floor_rect()
	game.player.global_position = Vector2(fl.get_center().x, fl.end.y - 40)
	assert_true(s.on_top())
	assert_eq(s.panel_rect().position.y, game.room_at.y + CardStrategy.TOP_Y)
