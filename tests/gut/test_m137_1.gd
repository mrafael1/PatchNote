extends GutTest
## M137.1 (owner feedback 2026-12-15): UNDO's GHOST stands where the key would take you (the logged
## point the window back, walking your path behind you; hidden while it cools; steady under
## reduce_flashing; in STRATEGY MODE REWIND's turn-start mark). PORT FORWARDING re-split: 1.0 = the
## ports last for ever (no x1.25); OVERCLOCKED = enemy shots forwarded and walking into a port
## carries you; evolved = a shot of yours out of a port is overcharged (x1.5, +1 pierce). STRATEGY
## SQUAD is no legendary any more: STRATEGY MODE with the Trainer on the card is the squad.
## Every test fails on the M137 tree: no Undo ghost_at / UndoFx ghost; 1.0 boosted x1.25 and never
## carried at OVERCLOCKED; evolved shots kept their damage; STRATEGY SQUAD was a TABLE row (and the
## buff bar listed it).

const TEST_LOG := "user://m137_1_check/runs.jsonl"
const TEST_SAVE := "user://m137_1_check/save.json"
const PROJECTILE := preload("res://entities/projectile.tscn")
const PORT := "port_forwarding"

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
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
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
	game.legend_show.manual = true
	await _kill_all()
	await wait_physics_frames(1)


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
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position, &""))
		await wait_physics_frames(4)
	for p in get_tree().get_nodes_in_group(&"enemy_projectile"):
		p.queue_free()
	await wait_physics_frames(1)


func _slot(id: String, bay: int, state := 0) -> CardModule:
	assert_true(game.card.slot_in(id, bay, state), "slot %s in bay %d" % [id, bay])
	return game.card.module(id)


func _me() -> Vector2:
	return game.player.global_position


## The player walked by hand, `step` px right a frame (set at each physics frame's start).
func _walk(frames: int, step := 0.5) -> Vector2:
	var base := _me()
	var f0 := Engine.get_physics_frames()
	var move := func() -> void:
		if is_instance_valid(game) and is_instance_valid(game.player):
			game.player.global_position = base + Vector2(step * (Engine.get_physics_frames() - f0), 0)
			game.player.velocity = Vector2.ZERO
	get_tree().physics_frame.connect(move)
	await wait_physics_frames(frames)
	get_tree().physics_frame.disconnect(move)
	return base


func _undo_fx() -> Node:
	var all := get_tree().get_nodes_in_group(&"card_undo_fx")
	return all[0] if not all.is_empty() else null


## STRATEGY MODE in bays 0 2 3 (its showcase seen).
func _strategy(other: String) -> CardModule:
	game.legends_shown[CardCombos.STRATEGY_MODE] = true
	var ids := ["slow_motion", other, "anticipation", "path"]
	for i in 4:
		assert_true(game.card.slot_in(ids[i], i))
	return game.card.module(other)


## A fight: a tough beetle at `off`; then your turn.
func _fight(off := Vector2(330, 0)) -> Node2D:
	game.room().cleared = false
	var foe := CardFoes.spawn("beetle", _me() + off) as Node2D
	await wait_physics_frames(2)
	var h := Component.find(foe, Health) as Health
	h.base_max_hp = 500.0
	h.hp_ratio = 1.0
	for i in 200:
		if game.strategy.your_turn():
			break
		await wait_physics_frames(1)
	return foe


## The free spot nearest `p` for a port.
func _free(o: CardModule, p: Vector2) -> Vector2:
	for r in range(0, 200, 6):
		for i in 16:
			var q := p + Vector2.RIGHT.rotated(TAU * i / 16.0) * r
			if bool(o.call(&"free_at", q)):
				return q.round()
	return Vector2.INF


func _pair(o: CardModule, gap := 240.0) -> Array[Vector2]:
	var mid := StageRoom.floor_rect().get_center()
	var a := _free(o, mid + Vector2(-gap / 2.0, 40))
	var b := _free(o, Vector2(a.x + gap, a.y))
	assert_true(bool(o.call(&"place", a)) and bool(o.call(&"place", b)), "both placed")
	return [a, b] as Array[Vector2]


func _shot(at: Vector2, vel: Vector2, enemy := false, dmg := 4.0) -> Node2D:
	return RunState.spawn(PROJECTILE, at, {&"kind": &"enemy_projectile" if enemy else &"player_projectile",
		&"faction": &"enemy" if enemy else &"player", &"velocity": vel, &"damage": dmg, &"lifetime": 3.0}) as Node2D


## Runs `shot` until the module forwarded it once (or 40 frames).
func _until_forwarded(o: CardModule, n0: int) -> void:
	for i in 40:
		await wait_physics_frames(1)
		if int(o.get(&"forwarded")) > n0:
			return


# --- 1. UNDO's ghost ----------------------------------------------------------------------------------

func test_undo_ghost_stands_where_the_key_takes_you_and_follows_your_path() -> void:
	await _boot()
	var o := _slot("undo", 0)
	assert_true(o.has_method(&"ghost_at"), "the module says where a rewind would land")
	await wait_physics_frames(2)
	await _walk(180)
	var left := _me()
	var g: Vector2 = o.call(&"ghost_at")
	assert_between(left.x - g.x, 57.0, 60.5, "two seconds back along the path")
	await wait_physics_frames(2)
	var fx := _undo_fx()
	assert_not_null(fx)
	# (Standing still, the target still runs on along the path: a frame at most between the two reads.)
	assert_lte((fx.get(&"ghost") as Vector2).distance_to(o.call(&"ghost_at") as Vector2), 0.51, "UndoFx draws the ghost there")
	# It follows: walk on, it moves along the same path.
	await _walk(60)
	var g2: Vector2 = o.call(&"ghost_at")
	assert_between(g2.x - g.x, 29.0, 33.0, "a second (and the two still frames) later it stood ~31 px further on")
	assert_almost_eq(g2.y, g.y, 0.5, "on the path")
	# The key takes you exactly there.
	assert_true(bool(o.call(&"rewind")))
	assert_lt(_me().distance_to(g2), 0.01, "the rewind lands on the ghost")
	# Cooling: hidden.
	assert_eq(o.call(&"ghost_at"), Vector2.INF, "cooling: no ghost")
	await wait_physics_frames(2)
	assert_eq(fx.get(&"ghost"), Vector2.INF)
	assert_eq(float(fx.get(&"ghost_a")), 0.0)
	# Ready again: it fades in (no pop, no blink).
	o.set(&"cooldown", 0.0)
	var seen: Array[float] = []
	var sample := func() -> void: seen.append(float(fx.get(&"ghost_a")))
	get_tree().process_frame.connect(sample)
	await _walk(150)
	get_tree().process_frame.disconnect(sample)
	assert_ne(fx.get(&"ghost"), Vector2.INF, "ready: shown again")
	assert_true(seen.any(func(v: float) -> bool: return v > 0.0 and v < 1.0), "it faded in")
	assert_eq(seen[seen.size() - 1], 1.0, "then stays")


func test_undo_ghost_is_steady_under_reduce_flashing_and_hides_on_the_player() -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	await _boot()
	_slot("undo", 0, CardModule.ONE)
	await wait_physics_frames(2)
	await _walk(240)
	await wait_physics_frames(200)   # standing still 3 s: the log's window back is where the player stands
	var fx := _undo_fx()
	assert_eq(fx.get(&"ghost"), Vector2.INF, "standing still: the ghost is on the player, hidden")
	await _walk(240)
	var seen: Array[float] = []
	for i in 12:
		await wait_physics_frames(1)
		seen.append(float(fx.get(&"ghost_a")))
	assert_ne(fx.get(&"ghost"), Vector2.INF, "reduce_flashing still shows it")
	for v in seen.slice(seen.size() - 4):
		assert_eq(v, 1.0, "steady: no flicker")


func test_strategy_mode_shows_the_ghost_on_rewinds_turn_start_mark() -> void:
	await _boot()
	var o := _strategy("undo")
	await _fight()
	var s := game.strategy
	assert_true(s.your_turn())
	var marks: Array = s.rewind_marks()
	assert_false(marks.is_empty(), "this turn's start")
	var mark: Vector2 = marks[0]["at"]
	game.player.global_position = mark + Vector2(0, -90)
	assert_eq(o.call(&"ghost_at"), mark, "the ghost stands on REWIND's mark")
	assert_true(s.mod_act("undo"))
	assert_lt(_me().distance_to(mark), 0.01, "REWIND lands there")
	assert_eq(o.call(&"ghost_at"), Vector2.INF, "cooling: hidden")


# --- 2. PORT FORWARDING re-split -----------------------------------------------------------------------

func test_port_one_point_oh_ports_last_for_ever_and_give_no_boost() -> void:
	assert_eq(Tuning.get("card_port_mult"), null, "1.0's x1.25 is gone")
	await _boot()
	var o := _slot(PORT, 0, CardModule.ONE)
	var pr := _pair(o)
	await wait_physics_frames(roundi(Tuning.card_port_life * 60.0) * 2)
	assert_true(bool(o.call(&"linked")), "1.0: still there after twice the prototype's life")
	var shot := _shot(pr[0] + Vector2(-70, 0), Vector2(420, 0))
	await _until_forwarded(o, 0)
	assert_eq(int(o.get(&"forwarded")), 1)
	assert_eq(float(shot.get(&"damage")), 4.0, "no boost")
	assert_eq(int(shot.get(&"pierce_left")), 0)
	assert_false(shot.has_meta(&"card_port_hot"))


func test_port_carry_and_enemy_shots_are_overclocked_only() -> void:
	await _boot()
	for st in [CardModule.PROTOTYPE, CardModule.ONE, CardModule.OVERCLOCKED]:
		var o := _slot(PORT, 0, st)
		var pr := _pair(o)
		var shot := _shot(pr[0] + Vector2(-70, 0), Vector2(420, 0), true)
		await wait_physics_frames(20)
		assert_eq(int(o.get(&"foe_forwarded")), 1 if st == CardModule.OVERCLOCKED else 0, "state %d: enemy shots" % st)
		if is_instance_valid(shot):
			shot.queue_free()
		game.player.global_position = pr[0] + Vector2(-80, 0)
		await wait_physics_frames(2)
		game.player.global_position = pr[0] + Vector2(-5, 0)
		await wait_physics_frames(2)
		if st == CardModule.OVERCLOCKED:
			assert_eq(int(o.get(&"carries")), 1, "OVERCLOCKED: carried")
			assert_lt(_me().distance_to(pr[1]), 1.0, "to B")
		else:
			assert_eq(int(o.get(&"carries")), 0, "state %d: never carried" % st)
		game.player.global_position = StageRoom.floor_rect().get_center() + Vector2(0, -120)
		game.card.eject(0)
		await wait_physics_frames(2)


func test_port_evolved_overcharges_your_shots_once() -> void:
	await _boot()
	var o := _slot(PORT, 0, CardModule.OVERCLOCKED)
	var pr := _pair(o)
	var plain := _shot(pr[0] + Vector2(-70, 0), Vector2(420, 0))
	await _until_forwarded(o, 0)
	assert_eq(float(plain.get(&"damage")), 4.0, "OVERCLOCKED: no overcharge")
	plain.queue_free()
	o.set_evolved(true)
	await wait_physics_frames(1)
	var n0 := int(o.get(&"forwarded"))
	var shot := _shot(pr[0] + Vector2(-70, 0), Vector2(420, 0))
	await _until_forwarded(o, n0)
	assert_almost_eq(float(shot.get(&"damage")), 4.0 * Tuning.card_port_evo_mult, 0.001, "x1.5")
	assert_eq(int(shot.get(&"pierce_left")), Tuning.card_port_evo_pierce, "pierces one more")
	assert_eq(int(o.get(&"boosted")), 1)
	assert_true(bool(o.widget_state()["hot"]), "the widget's overcharge lamp")
	shot.queue_free()
	# Twice through (a loop): overcharged once only.
	var n1 := int(o.get(&"forwarded"))
	var loop := _shot((pr[0] + pr[1]) / 2.0, Vector2(-600, 0))
	await wait_physics_frames(90)
	assert_eq(int(o.get(&"forwarded")) - n1, Tuning.card_port_hops)
	if is_instance_valid(loop):
		assert_almost_eq(float(loop.get(&"damage")), 4.0 * Tuning.card_port_evo_mult, 0.001, "once a shot")
	# An enemy shot is never overcharged.
	var foe_shot := _shot(pr[0] + Vector2(-70, 0), Vector2(420, 0), true)
	await wait_physics_frames(20)
	if is_instance_valid(foe_shot):
		assert_eq(float(foe_shot.get(&"damage")), 4.0, "enemy shots keep their damage")


func test_port_widget_per_state() -> void:
	var s := {"a": true, "b": true, "life": 1.0}
	var one := KitCard.widget(PORT, s, 0.0, 1).img.get_data()
	var oc := KitCard.widget(PORT, s, 0.0, 2).img.get_data()
	var evo := s.duplicate()
	evo["evo"] = true
	assert_ne(one, oc, "OVERCLOCKED: the enemy-shot lamp and the runner")
	assert_ne(oc, KitCard.widget(PORT, evo, 0.0, 2).img.get_data(), "evolved: the overcharge lamp")
	var hot := evo.duplicate()
	hot["hot"] = true
	assert_ne(KitCard.widget(PORT, evo, 0.0, 2).img.get_data(), KitCard.widget(PORT, hot, 0.0, 2).img.get_data(), "it lights on an overcharged shot")
	# 1.0's lamps: screws only (the x1.25 lamp is gone): its upper window equals PROTOTYPE's.
	var p := KitCard.widget(PORT, s, 0.0, 0)
	var w1 := KitCard.widget(PORT, s, 0.0, 1)
	for y in range(19, 27):
		for x in range(49, 60):
			assert_eq(w1.img.get_pixel(x, y), p.img.get_pixel(x, y), "1.0's upper window is PROTOTYPE's (%d, %d)" % [x, y])
			if w1.img.get_pixel(x, y) != p.img.get_pixel(x, y):
				return


# --- 3. STRATEGY SQUAD folded into STRATEGY MODE ---------------------------------------------------------

func test_strategy_squad_is_no_combo_and_an_old_save_naming_it_loads() -> void:
	for row: Array in CardCombos.TABLE:
		assert_ne(String(row[0]), "STRATEGY SQUAD", "gone from the table")
	assert_false((CardCombos as Script).get_script_constant_map().has("STRATEGY_SQUAD"))
	assert_false(CardCombos.DESC.has("STRATEGY SQUAD") or CardCombos.SOURCE.has("STRATEGY SQUAD") or CardCombos.LEGEND.has("STRATEGY SQUAD"))
	assert_false("STRATEGY SQUAD" in CardCombos.ANYWHERE)
	assert_false(KitRoute.GLYPHS.has("STRATEGY SQUAD"))
	assert_false(CardCombos.legendary("STRATEGY SQUAD"))
	var four := CardCombos.formed(["slow_motion", "trainer", "anticipation", "path"]).filter(func(n: String) -> bool: return CardCombos.legendary(n))
	assert_eq(four, [CardCombos.STRATEGY_MODE], "the four chips form one legendary: STRATEGY MODE")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://m137_1_check"))
	var raw := SaveGame.new_state()
	raw[CardProfile.DISCOVERED] = {"modules": [], "guns": [], "combos": ["BULLET TIME", "STRATEGY SQUAD"]}
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(raw))
	f.close()
	CardProfile.path = TEST_SAVE
	CardProfile.force = true
	CardProfile.load_profile()
	assert_true("STRATEGY SQUAD" in CardProfile.found("combos"), "the old name stays in the save")
	assert_eq(CardGame.combo_counts().x, 1, "only BULLET TIME counts as found")
	var b := PatchBoard.new()
	b.setup("M137.1")
	add_child_autofree(b)
	assert_false(b.entries.any(func(e: Dictionary) -> bool: return String(e["name"]) == "STRATEGY SQUAD"), "no CODEX cell")


func test_the_squad_turn_still_runs_with_strategy_mode_and_the_trainer() -> void:
	await _boot()
	var tr := _strategy("trainer")
	await _kill_all()
	var e := CardFoes.spawn("beetle", _me() + Vector2(-90, 0)) as Node2D
	await wait_physics_frames(2)
	assert_true(bool(tr.call(&"capture", e, true)), "captured")
	await wait_physics_frames(2)
	assert_eq(CardCombos.formed(game.card.ids()).filter(func(n: String) -> bool: return CardCombos.legendary(n)), [CardCombos.STRATEGY_MODE], "no squad combo on the card")
	assert_false(game.card.has_combo("STRATEGY SQUAD"))
	for q: Variant in game.legend_show.queue:
		assert_false(str(q).contains("STRATEGY SQUAD"), "no showcase queued for it")
	await _fight()
	var s := game.strategy
	assert_true(s.squad_on(), "STRATEGY MODE + the Trainer: the squad")
	assert_eq(s.squad_count(), 1)
	assert_eq(game.strategy_notes().keys(), [CardCombos.STRATEGY_MODE], "one buff-bar chip: STRATEGY MODE's")
	assert_eq(s.readout(CardStrategy.END), "SQUAD PLAYS")
	assert_true(s.end_turn())
	assert_true(s.squad_turn(), "END TURN: the squad's turn")
	assert_eq(s.unit, 0)
