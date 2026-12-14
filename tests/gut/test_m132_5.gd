extends GutTest
## M132.5 (owner 2026-12-15): Trace is drawn by holding the dash key at every state (OVERCLOCKED draws
## whenever the player moves, no key), Trace + Slow motion draws (a held key both slows and lays),
## SHORT CIRCUIT is parked (gone from the table; an old save naming it loads), BLADE DANCE's chain
## teleports the player to each queued attacker in turn (it ends at the last one; nothing hurts
## meanwhile; a dead one is skipped).
## Every test here fails on the M132.4 tree: the hold laid nothing below OVERCLOCKED (so with Slow
## motion, which takes the dash's place, nothing was ever laid below it), an OVERCLOCKED walk needed
## the key, SHORT CIRCUIT was in the table, and the chain's strikes landed from where the player stood.

const TEST_LOG := "user://m132_5_check/runs.jsonl"
const TEST_SAVE := "user://m132_5_check/save.json"
const DT := 1.0 / 60.0
const TOUGH := 400.0

var game: CardGame


func before_each() -> void:
	SaveGame.go_inert()
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	Input.action_release(&"dash")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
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
	game.legends_shown[CardCombos.BLADE_DANCE] = true
	await _kill_all()
	await wait_physics_frames(1)


func _foes() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


func _kill(e: Node) -> void:
	var h := Component.find(e, Health) as Health
	if h != null and not h.dead:
		h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position, &""))


func _kill_all() -> void:
	for round_n in 3:
		for e in _foes():
			_kill(e)
		await wait_physics_frames(4)
	for p in get_tree().get_nodes_in_group(&"enemy_projectile"):
		p.queue_free()
	await wait_physics_frames(1)


func _slot(id: String, bay: int, state := 0) -> CardModule:
	assert_true(game.card.slot_in(id, bay, state), "slot %s in bay %d" % [id, bay])
	return game.card.module(id)


func _me() -> Vector2:
	return game.player.global_position


## A held-still enemy `off` from the player (TOUGH HP).
func _foe(off: Vector2) -> Node2D:
	var foe := CardFoes.spawn("trojan", _me() + off) as Node2D
	await wait_physics_frames(2)
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	foe.global_position = _me() + off
	var h := Component.find(foe, Health) as Health
	h.min_max_hp = TOUGH
	h.hp_ratio = 1.0
	return foe


func _hp(foe: Node) -> float:
	return (Component.find(foe, Health) as Health).hp()


## The player walks `n` steps of `step` (one physics tick each).
func _walk(n: int, step: Vector2) -> void:
	for i in n:
		game.player.global_position += step
		await wait_physics_frames(1)


# --- 1. the hold draws at every state ------------------------------------------------------------

func test_holding_the_dash_key_lays_the_walk_at_prototype_and_1_0() -> void:
	await _boot()
	var t := _slot("trace", 0)
	await _walk(6, Vector2(10, 0))
	assert_eq(int(t.call(&"points")), 0, "PROTOTYPE, no key: a walk lays nothing")
	t.set(&"held", true)
	await _walk(6, Vector2(10, 0))
	assert_gt(int(t.call(&"points")), 3, "PROTOTYPE: the held key lays the walk")
	assert_true(bool(t.widget_state()["hold"]), "the widget's key cap is lit")
	t.set(&"held", false)
	await wait_physics_frames(1)
	var n := int(t.call(&"points"))
	await _walk(4, Vector2(0, 10))
	assert_eq(int(t.call(&"points")), n, "released: nothing more")
	t.upgrade()
	assert_eq(t.state, CardModule.ONE)
	n = int(t.call(&"points"))
	await _walk(4, Vector2(-10, 0))
	assert_eq(int(t.call(&"points")), n, "1.0, no key: nothing")
	t.set(&"held", true)
	await _walk(6, Vector2(-10, 0))
	assert_gt(int(t.call(&"points")), n + 3, "1.0: the held key lays the walk")


func test_overclocked_draws_whenever_the_player_moves_with_no_key() -> void:
	await _boot()
	var t := _slot("trace", 0, CardModule.OVERCLOCKED)
	assert_false(bool(t.get(&"held")))
	await _walk(6, Vector2(10, 0))
	assert_gt(int(t.call(&"points")), 3, "OVERCLOCKED: the walk lays trace, no key held")
	assert_true(bool(t.widget_state()["auto"]), "the widget shows the always-on trail")
	await wait_physics_frames(4)
	assert_false(bool(t.widget_state()["lay"]), "standing still: nothing is being laid")
	var n := int(t.call(&"points"))
	await _walk(4, Vector2(0, 10))
	assert_gt(int(t.call(&"points")), n, "moving again: it carries on")
	assert_eq((t.get(&"chains") as Array).size(), 1, "one chain: the stop did not split it")


func test_with_slow_motion_on_the_card_a_held_dash_key_slows_and_lays_the_trace() -> void:
	await _boot()
	var t := _slot("trace", 0)
	var slow := _slot("slow_motion", 1)
	assert_eq(game.card.dash_owner(), slow, "Slow motion owns the dash key")
	Input.action_press(&"dash")
	await wait_physics_frames(2)
	assert_true(bool(slow.get(&"active")), "the held key slows time")
	await _walk(6, Vector2(10, 0))
	assert_true(bool(slow.get(&"active")), "still slowed")
	assert_gt(int(t.call(&"points")), 3, "and the same held key lays the trace")
	Input.action_release(&"dash")
	await wait_physics_frames(2)
	assert_false(bool(slow.get(&"active")))
	var n := int(t.call(&"points"))
	await _walk(4, Vector2(0, 10))
	assert_eq(int(t.call(&"points")), n, "released: neither")


func test_the_widget_shows_the_key_cap_below_overclocked_and_the_trail_at_it() -> void:
	for lv in [0, 1]:
		var off := KitCard.widget("trace", {"hold": false}, 0.0, lv).img.get_data()
		var on := KitCard.widget("trace", {"hold": true}, 0.0, lv).img.get_data()
		assert_true(off != on, "state %d: the key cap lights while held" % lv)
	var oc := KitCard.widget("trace", {"auto": true}, 0.3, 2).img.get_data()
	var oc_hold := KitCard.widget("trace", {"auto": true, "hold": true}, 0.3, 2).img.get_data()
	assert_true(oc == oc_hold, "OVERCLOCKED: no key cap, the key changes nothing")
	assert_true(oc != KitCard.widget("trace", {"hold": true}, 0.3, 1).img.get_data(), "the trail lamp, not the 1.0 one")


# --- 2. SHORT CIRCUIT is parked --------------------------------------------------------------------

func test_short_circuit_is_gone_and_an_old_save_naming_it_loads() -> void:
	for row: Array in CardCombos.TABLE:
		assert_ne(String(row[0]), "SHORT CIRCUIT", "gone from the table")
	assert_false((CardCombos as Script).get_script_constant_map().has("SHORT_CIRCUIT"))
	assert_false(CardCombos.DESC.has("SHORT CIRCUIT") or CardCombos.SOURCE.has("SHORT CIRCUIT") or CardCombos.LEGEND.has("SHORT CIRCUIT"))
	assert_false("SHORT CIRCUIT" in CardCombos.ANYWHERE)
	assert_false(KitRoute.GLYPHS.has("SHORT CIRCUIT"))
	assert_eq(CardCombos.formed(["trace", "trainer", "grapple", ""]), [] as Array[String], "Trace + Trainer + Grapple form nothing")
	assert_eq(CardCombos.TABLE.size(), 46)   # M138.2: MUTAGEN, GUN DOG, BLOWBACK, CTRL+Z; M138: QUANTIZE; M137.2: CLICK TO HOOK, COPY PASTE, IN TIME; M137.1: STRATEGY SQUAD folded into STRATEGY MODE; M137: HOTFIX; M134.1: PIGGYBACK's second row (Bank + Level-up)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://m132_5_check"))
	var raw := SaveGame.new_state()
	raw[CardProfile.DISCOVERED] = {"modules": [], "guns": [], "combos": ["BULLET TIME", "SHORT CIRCUIT"]}
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(raw))
	f.close()
	CardProfile.path = TEST_SAVE
	CardProfile.force = true
	CardProfile.load_profile()
	assert_true("SHORT CIRCUIT" in CardProfile.found("combos"), "the old name stays in the save")
	assert_eq(CardGame.combo_counts().x, 1, "only BULLET TIME counts as found")
	var b := PatchBoard.new()
	b.setup("M132.5")
	add_child_autofree(b)
	assert_false(b.entries.any(func(e: Dictionary) -> bool: return String(e["name"]) == "SHORT CIRCUIT"), "no cell for it")


func test_a_trace_loop_with_trainer_and_grapple_only_zaps() -> void:
	await _boot()
	var t := _slot("trace", 0)
	var tr := _slot("trainer", 1)
	_slot("grapple", 2)
	var a := await _foe(Vector2(-30, 0))
	var h := _hp(a)
	var c := _me()
	var s := 75.0
	for leg: Array in [[Vector2(-s, -s), Vector2(s, -s)], [Vector2(s, -s), Vector2(s, s)], [Vector2(s, s), Vector2(-s, s)], [Vector2(-s, s), Vector2(-s, -s - 10.0)]]:
		t.call(&"lay_line", c + (leg[0] as Vector2), c + (leg[1] as Vector2))
	assert_eq(int(t.get(&"closed")), 1)
	assert_eq((tr.get(&"team") as Array).size(), 0, "nothing captured")
	assert_almost_eq(_hp(a), h - Tuning.card_trace_zap_damage, 0.001, "zapped")
	assert_false(t.has_method(&"hook_line") or t.has_method(&"hook_trace"), "the hook's line is no trace")


# --- 3. BLADE DANCE teleports ------------------------------------------------------------------------

func test_blade_dance_teleports_to_each_queued_attacker_in_order_and_ends_at_the_last() -> void:
	await _boot()
	var k := _slot("katana", 0)
	_slot("parry", 1)
	var slow := _slot("slow_motion", 2)
	var a := await _foe(Vector2(110, -20))
	var b := await _foe(Vector2(0, 100))
	var c := await _foe(Vector2(-110, -20))
	var start := _me()
	slow.set(&"held", true)
	await wait_physics_frames(2)
	assert_true(bool(k.call(&"dance_slowing")))
	for f: Node2D in [a, b, c]:
		assert_true(bool(k.call(&"dance_queue", f)), "queued")
	assert_eq((k.call(&"dance_queued") as Array).size(), 3)
	# B dies before its turn.
	_kill(b)
	await wait_physics_frames(2)
	var at_a := a.global_position
	var at_c := c.global_position
	var health := Component.find(game.player, Health) as Health
	slow.set(&"held", false)
	var stops: Array[Vector2] = []
	var guarded := true
	var seen := 0
	for i in 90:
		await wait_physics_frames(1)
		var hits := int(k.get(&"dance_hits"))
		if hits > seen:
			seen = hits
			stops.append(_me())
		if bool(k.call(&"dancing")) and not health.is_invulnerable():
			guarded = false
		if seen >= 2 and not bool(k.call(&"dancing")):
			break
	assert_eq(int(k.get(&"dance_hits")), 2, "two strikes: the dead one is skipped")
	assert_eq(stops.size(), 2)
	var reach := Tuning.card_onecut_behind + 4.0
	assert_lte(stops[0].distance_to(at_a), reach, "the first strike: the player appears at A")
	assert_lte(stops[1].distance_to(at_c), reach, "the second: at C")
	assert_gt(stops[0].distance_to(start), 40.0, "it moved the player")
	assert_lte(_me().distance_to(at_c), reach + 2.0, "the chain ends at the last one")
	assert_true(guarded, "nothing hurts during the chain")
	var base := float(k.get(&"blade").value(&"damage"))
	assert_almost_eq(_hp(a), TOUGH - base * Tuning.card_dance_mult, 0.01, "A hit once")
	assert_almost_eq(_hp(c), TOUGH - base * Tuning.card_dance_mult, 0.01, "C hit once")
	assert_eq(int(k.get(&"dance_skips")), 1, "B skipped")


func test_blade_dance_under_reduce_flashing_still_teleports() -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	await _boot()
	var k := _slot("katana", 0)
	_slot("parry", 1)
	var slow := _slot("slow_motion", 2)
	var a := await _foe(Vector2(100, 0))
	slow.set(&"held", true)
	await wait_physics_frames(2)
	assert_true(bool(k.call(&"dance_queue", a)))
	slow.set(&"held", false)
	for i in 30:
		await wait_physics_frames(1)
		if int(k.get(&"dance_hits")) > 0:
			break
	assert_eq(int(k.get(&"dance_hits")), 1)
	assert_lte(_me().distance_to(a.global_position), Tuning.card_onecut_behind + 4.0)
	var fx := get_tree().get_nodes_in_group(&"card_dance_fx")
	assert_eq(fx.size(), 1, "the sword path draws (steady, no white)")
