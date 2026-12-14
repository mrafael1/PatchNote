extends GutTest
## M131 (owner picks 2026-12-14): the TRACE module (MOVE): the dash lays a copper trace, a closed loop
## zaps what is inside; its legendary SHORT CIRCUIT (Trainer + Grapple).
## M132.2 (owner 2026-12-14, after playing it): the trace is a LIVE WIRE (2 damage to an enemy
## touching it, once every 0.5 s an enemy, never an ally), loops are easier (the end meets an older
## piece within 2 tiles, a chain lives 4 s / 5 s), a loop zaps EVERY enemy inside at every state, and
## a Teleport blink lays its line as the module's own behaviour: the pair JUMPER is gone.
## The M132.2 tests fail on the M132.1 tree (no wire, a prototype loop zaps 2, a triangle of dashes
## stays open, JUMPER in the table).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m131_check/runs.jsonl"
const TEST_SAVE := "user://m131_check/save.json"
const DT := 1.0 / 60.0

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


## A held-still enemy `off` from the player (40 HP).
func _foe(off: Vector2) -> Node2D:
	var foe := CardFoes.spawn("trojan", _me() + off) as Node2D
	await wait_physics_frames(2)
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	foe.global_position = _me() + off
	var h := Component.find(foe, Health) as Health
	h.min_max_hp = 40.0
	h.hp_ratio = 1.0
	return foe


func _hp(foe: Node) -> float:
	return (Component.find(foe, Health) as Health).hp()


func _gone(n: Variant) -> bool:
	return not is_instance_valid(n) or (n as Node).is_queued_for_deletion()


## A square of side `s` round point `c`, laid as four straight lines (the player's moves).
func _square(t: CardModule, c: Vector2, s: float) -> void:
	var h := s / 2.0
	var corners: Array[Vector2] = [c + Vector2(-h, -h), c + Vector2(h, -h), c + Vector2(h, h), c + Vector2(-h, h), c + Vector2(-h, -h - 10.0)]
	for i in 4:
		t.call(&"lay_line", corners[i], corners[i + 1])


# --- 1. the module and the table ----------------------------------------------------------------

func test_trace_is_a_move_module_with_teeth_art_and_three_widgets() -> void:
	assert_true(CardModules.has("trace"))
	assert_eq(CardModules.tag_of("trace"), "MOVE")
	assert_eq(CardModules.title_of("trace"), "Trace")
	assert_false(CardModules.replaces_dash("trace"), "it rides the dash, never takes its place")
	assert_eq(CardCombos.edge_colours("trace"), ["orange", "mint"] as Array[String])
	assert_true(KitStates.COLOUR.has("trace") and KitStates.PLATES.has("trace") and "trace" in KitStates.BY_LEVEL)
	assert_gt(KitCard.icon("trace", "MOVE").count(), 40, "its icon draws")
	var a := KitCard.widget("trace", {"n": 2, "lay": true}, 0.2, 0).img.get_data()
	var b := KitCard.widget("trace", {"n": 2, "lay": true}, 0.2, 1).img.get_data()
	var c := KitCard.widget("trace", {"n": 2, "lay": true}, 0.2, 2).img.get_data()
	assert_ne(a, b)
	assert_ne(b, c)
	assert_ne(KitCard.widget("trace", {"zap": true}, 0.0, 1).img.get_data(), KitCard.widget("trace", {}, 0.0, 1).img.get_data(), "a zap lights it")
	assert_ne(KitCard.widget("trace", {"hold": true}, 0.0, 2).img.get_data(), KitCard.widget("trace", {}, 0.0, 2).img.get_data(), "the walk lamp")
	assert_ne(KitCard.widget("trace", {"wire": true}, 0.0, 0).img.get_data(), KitCard.widget("trace", {}, 0.0, 0).img.get_data(), "the live wire's bug")


func test_short_circuit_is_in_the_table_and_jumper_is_gone() -> void:
	assert_eq(CardCombos.members(CardCombos.SHORT_CIRCUIT), ["trace", "trainer", "grapple"])
	var name := CardCombos.SHORT_CIRCUIT
	assert_true(CardCombos.DESC.has(name) and String(CardCombos.DESC[name]).length() <= 22)
	assert_eq(CardCombos.source(name), "trace")
	assert_true(KitRoute.GLYPHS.has(name))
	assert_false(CardCombos.snaps(name), "card-wide")
	assert_true(CardCombos.legendary(CardCombos.SHORT_CIRCUIT), "three chips: a legendary")
	assert_true(CardCombos.SHORT_CIRCUIT in CardCombos.ANYWHERE)
	assert_true(CardCombos.LEGEND.has(CardCombos.SHORT_CIRCUIT))
	assert_true(CardCombos.SHORT_CIRCUIT in CardCombos.formed(["trace", "gold", "trainer", "grapple"]), "SHORT CIRCUIT anywhere")
	assert_false(CardCombos.SHORT_CIRCUIT in CardCombos.formed(["trace", "trainer", "", ""]), "it needs all three")
	# M132.2: the blink line is the module's own: no JUMPER row, const, line, source or glyph.
	for row: Array in CardCombos.TABLE:
		assert_ne(String(row[0]), "JUMPER", "gone from the table")
	assert_false((CardCombos as Script).get_script_constant_map().has("JUMPER"))
	assert_false(CardCombos.DESC.has("JUMPER") or CardCombos.SOURCE.has("JUMPER") or KitRoute.GLYPHS.has("JUMPER"))
	assert_eq(CardCombos.formed(["trace", "teleport", "", ""]).size(), 0, "Trace + Teleport form nothing")
	assert_eq(CardCombos.TABLE.size(), 38)


func test_an_old_save_naming_jumper_still_loads() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://m131_check"))
	var raw := SaveGame.new_state()
	raw[CardProfile.DISCOVERED] = {"modules": [], "guns": [], "combos": ["BULLET TIME", "JUMPER"]}
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(raw))
	f.close()
	CardProfile.path = TEST_SAVE
	CardProfile.force = true
	CardProfile.load_profile()
	assert_true("JUMPER" in CardProfile.found("combos"), "the old name stays in the save")
	assert_eq(CardGame.combo_counts().x, 1, "only BULLET TIME counts as found")
	var b := PatchBoard.new()
	b.setup("M132.2")
	add_child_autofree(b)
	assert_false(b.entries.any(func(e: Dictionary) -> bool: return String(e["name"]) == "JUMPER"), "no cell for it")


# --- 2. the loop ----------------------------------------------------------------------------------

func test_a_square_closes_and_an_open_zigzag_does_not() -> void:
	var s := 120.0
	var sq: Array = [Vector2(0, 0), Vector2(s, 0), Vector2(s, s), Vector2(0, s)]
	var mod := load("res://card/modules/mod_trace.gd")
	assert_eq(mod.close_of(sq).size(), 0, "three sides: open")
	var closed: Array = sq.duplicate()
	closed.append(Vector2(0, -10))   # the fourth side crosses the first
	var poly: PackedVector2Array = mod.close_of(closed)
	assert_gt(poly.size(), 3, "the fourth side closes it")
	assert_true(Geometry2D.is_point_in_polygon(Vector2(s / 2, s / 2), poly), "its middle is inside")
	# A side ending near the start (no crossing) also closes it.
	var near: Array = sq.duplicate()
	near.append(Vector2(0, 14))
	assert_gt(mod.close_of(near).size(), 3, "meeting its start closes it")
	# An open zigzag never closes, however long.
	var zig: Array = []
	for i in 12:
		zig.append(Vector2(i * 60.0, 0.0 if i % 2 == 0 else 80.0))
	for j in range(2, zig.size() + 1):
		assert_eq(mod.close_of(zig.slice(0, j)).size(), 0, "zigzag of %d points" % j)
	# M132.2: one straight dash (a point every 6 px) never closes on itself, however long.
	var line: Array = []
	for i in 80:
		line.append(Vector2(i * 6.0, 0.0))
		assert_eq(mod.close_of(line).size(), 0, "a straight line of %d points" % (i + 1))
	# M132.2: three dashes round a triangle: the third closes it while still 2 tiles from the start.
	var side := Tuning.dash_distance
	var tri_a := Vector2.ZERO
	var tri_b := Vector2(side, 0)
	var tri_c := Vector2(side / 2.0, side * 0.866)
	var tri: Array = []
	var closed_at := -1.0
	var tri_poly := PackedVector2Array()
	for leg: Array in [[tri_a, tri_b], [tri_b, tri_c], [tri_c, tri_a]]:
		var n := int(side / 6.0)
		for i in n + 1:
			tri.append((leg[0] as Vector2).lerp(leg[1], float(i) / n))
			var got: PackedVector2Array = mod.close_of(tri)
			if got.size() > 0 and closed_at < 0.0:
				closed_at = (tri[-1] as Vector2).distance_to(tri_a)
				tri_poly = got
	assert_gt(closed_at, Tuning.TILE, "it closed before the end reached the start")
	assert_lte(closed_at, Tuning.card_trace_meet * 1.3, "...within the 2 tile meet")
	assert_eq(Tuning.card_trace_meet, 2.0 * Tuning.TILE)
	assert_true(Geometry2D.is_point_in_polygon((tri_a + tri_b + tri_c) / 3.0, tri_poly), "the triangle's middle is inside")
	# Two legs of it stay open.
	assert_eq(mod.close_of(tri.slice(0, 2 * (int(side / 6.0) + 1))).size(), 0, "two dashes of a triangle: open")
	# A loop too small is no loop.
	var tiny: Array = [Vector2(0, 0), Vector2(10, 0), Vector2(10, 10), Vector2(0, 10), Vector2(0, -2)]
	assert_eq(mod.close_of(tiny).size(), 0, "smaller than card_trace_min_area")


# --- 3. the dash lays it ------------------------------------------------------------------------

func test_the_dash_lays_a_trace_and_an_eject_clears_it() -> void:
	await _boot()
	var dasher := Component.find(game.player, Dasher) as Dasher
	assert_not_null(dasher)
	assert_true(dasher.try_dash(Vector2.RIGHT))
	await wait_physics_frames(20)
	var t := _slot("trace", 0)
	assert_eq(int(t.call(&"points")), 0, "nothing laid before it was slotted")
	await wait_physics_frames(50)   # the cooldown
	var from := _me()
	assert_true(dasher.try_dash(Vector2.LEFT))
	await wait_physics_frames(20)
	assert_gt(int(t.call(&"points")), 4, "the dash laid points along its path")
	var c: Dictionary = (t.get(&"chains") as Array)[0]
	assert_lt(((c["pts"] as Array)[0] as Vector2).distance_to(from), 30.0, "from where it started")
	assert_lt(((c["pts"] as Array)[-1] as Vector2).distance_to(_me()), 20.0, "to where it ended (the body slides a little after)")
	# Walking does not lay it (not overclocked).
	var n := int(t.call(&"points"))
	game.player.global_position += Vector2(0, 30)
	await wait_physics_frames(3)
	assert_eq(int(t.call(&"points")), n, "a walk lays nothing")
	game.card.eject(0)
	assert_eq((t.get(&"chains") as Array).size(), 0, "an eject clears the traces")


func test_the_trace_fades_after_its_life() -> void:
	await _boot()
	var t := _slot("trace", 0)
	t.call(&"lay_line", _me(), _me() + Vector2(100, 0))
	assert_eq((t.get(&"chains") as Array).size(), 1)
	await wait_physics_frames(roundi(Tuning.card_trace_life * 60.0) + 10)
	assert_eq((t.get(&"chains") as Array).size(), 0, "gone after card_trace_life")
	t.upgrade()
	t.call(&"lay_line", _me(), _me() + Vector2(100, 0))
	await wait_physics_frames(roundi(Tuning.card_trace_life * 60.0) + 10)
	assert_eq((t.get(&"chains") as Array).size(), 1, "1.0: it lasts longer")


# --- 4. the zap per state -----------------------------------------------------------------------

func test_a_prototype_loop_zaps_all_inside_and_1_0_stuns_them() -> void:
	await _boot()
	var t := _slot("trace", 0)
	var foes: Array[Node2D] = []
	for off: Vector2 in [Vector2(-30, -20), Vector2(30, -20), Vector2(0, 30)]:
		foes.append(await _foe(off))
	var out := await _foe(Vector2(0, 160))
	var hp := _hp(foes[0])
	_square(t, _me(), 150.0)
	assert_eq(int(t.get(&"closed")), 1, "the square closed")
	assert_eq(int(t.get(&"zapped")), 3, "a prototype loop zaps every one inside")
	for f in foes:
		assert_almost_eq(_hp(f), hp - Tuning.card_trace_zap_damage, 0.001)
		assert_false(bool(t.call(&"stunned", f)), "PROTOTYPE: no stun")
	assert_eq(_hp(out), hp, "outside: untouched")
	assert_null(Tuning.get(&"card_trace_zap_max"), "the 2-enemy cap is gone")
	# 1.0: all of them, stunned.
	t.upgrade()
	for f in foes:
		f.process_mode = Node.PROCESS_MODE_INHERIT
	_square(t, _me() + Vector2(0, 2), 150.0)
	assert_eq(int(t.get(&"zapped")), 6, "1.0 zaps every one inside")
	for f in foes:
		assert_true(bool(t.call(&"stunned", f)), "stunned")
		assert_eq(f.process_mode, Node.PROCESS_MODE_DISABLED)
	await wait_physics_frames(roundi(Tuning.card_trace_stun_s * 60.0) + 6)
	for f in foes:
		assert_false(bool(t.call(&"stunned", f)), "the stun wears off")


func test_three_real_dashes_round_a_group_close_a_prototype_loop_and_one_dash_closes_nothing() -> void:
	await _boot()
	var t := _slot("trace", 0)
	var dasher := Component.find(game.player, Dasher) as Dasher
	var d0 := _tri_dir()
	assert_ne(d0, Vector2.ZERO, "room for a triangle of dashes")
	var a := _me()
	var mid := a + (d0 + d0.rotated(TAU / 6.0)) * Tuning.dash_distance / 3.0   # the triangle's middle
	var foes: Array[Node2D] = []
	for off: Vector2 in [Vector2(-14, 0), Vector2(14, 0), Vector2(0, 16)]:
		foes.append(await _foe(mid + off - _me()))
	for i in 3:
		assert_true(dasher.try_dash(d0.rotated(TAU / 3.0 * i)), "dash %d" % (i + 1))
		await wait_physics_frames(roundi((Tuning.dash_time + Tuning.dash_cooldown) * 60.0) + 4)
		if i == 0:
			assert_eq(int(t.get(&"closed")), 0, "a single straight dash closes nothing")
			assert_eq((t.get(&"chains") as Array).size(), 1)
		elif i == 1:
			assert_eq(int(t.get(&"closed")), 0, "two dashes: still open")
	assert_eq(int(t.get(&"closed")), 1, "the third dash closed the triangle")
	assert_eq(int(t.get(&"zapped")), 3, "PROTOTYPE: all three inside zapped")
	for f in foes:
		assert_almost_eq(_hp(f), 40.0 - Tuning.card_trace_zap_damage, 0.001)


## A direction a triangle of three dashes (d, d turned 120, d turned 240) has room for, from the player.
func _tri_dir() -> Vector2:
	var space := game.player.get_world_2d().direct_space_state
	var side := Tuning.dash_distance + 30.0
	for d: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
		var a := _me()
		var b := a + d * side
		var c := b + d.rotated(TAU / 3.0) * side
		var ok := true
		for seg: Array in [[a, b], [b, c], [c, a]]:
			if not StageRoom.floor_rect().grow(-30.0).has_point(seg[1]) or not space.intersect_ray(PhysicsRayQueryParameters2D.create(seg[0], seg[1], Tuning.LAYER_WORLD)).is_empty():
				ok = false
		if ok:
			return d
	return Vector2.ZERO


# --- 4b. M132.2: the live wire -------------------------------------------------------------------

func test_a_live_trace_hurts_an_enemy_on_it_once_every_half_second_and_never_an_ally() -> void:
	await _boot()
	var t := _slot("trace", 0)
	var on := await _foe(Vector2(60, 4))
	var ally := await _foe(Vector2(100, -4))
	ally.set_meta(&"card_ally", true)
	var off := await _foe(Vector2(60, 90))
	var me_hp := (Component.find(game.player, Health) as Health).hp()
	RunState.invincible = false
	t.call(&"lay_line", _me(), _me() + Vector2(160, 0))
	await wait_physics_frames(2)
	assert_almost_eq(_hp(on), 40.0 - Tuning.card_trace_wire_damage, 0.001, "the wire bites what touches it: 2")
	assert_eq(Tuning.card_trace_wire_damage, 2.0)
	assert_eq(_hp(ally), 40.0, "never an ally")
	assert_eq(_hp(off), 40.0, "not one that is off it")
	assert_eq((Component.find(game.player, Health) as Health).hp(), me_hp, "never the player (standing on its end)")
	await wait_physics_frames(20)
	assert_almost_eq(_hp(on), 38.0, 0.001, "once every 0.5 s an enemy")
	assert_eq(int(t.get(&"wire_hits")), 1)
	await wait_physics_frames(14)
	assert_almost_eq(_hp(on), 36.0, 0.001, "again after 0.5 s")
	assert_eq(int(t.get(&"closed")), 0, "no loop needed")
	# An enemy stepping across the wire in one tick is hit too.
	off.global_position = _me() + Vector2(120, -90)   # from under the line to over it, far from it both times
	await wait_physics_frames(2)
	assert_almost_eq(_hp(off), 38.0, 0.001, "crossing it counts")
	# The trace gone, the wire is gone.
	game.card.eject(0)
	await wait_physics_frames(40)
	assert_almost_eq(_hp(on), 36.0, 0.001)


# --- 5. overclocked: the walk trace -------------------------------------------------------------

func test_overclocked_the_held_key_lays_the_walk() -> void:
	await _boot()
	var t := _slot("trace", 0, CardModule.ONE)
	t.set(&"held", true)
	for i in 6:
		game.player.global_position += Vector2(10, 0)
		await wait_physics_frames(1)
	assert_eq(int(t.call(&"points")), 0, "1.0: the key lays nothing")
	t.upgrade()
	for i in 6:
		game.player.global_position += Vector2(10, 0)
		await wait_physics_frames(1)
	assert_gt(int(t.call(&"points")), 3, "overclocked: the walk lays trace while held")
	t.set(&"held", false)
	await wait_physics_frames(1)
	var n := int(t.call(&"points"))
	game.player.global_position += Vector2(30, 0)
	await wait_physics_frames(2)
	assert_eq(int(t.call(&"points")), n, "released: nothing more")


# --- 6. evolved: the fence ----------------------------------------------------------------------

func test_evolved_a_loop_stays_a_fence_that_zaps_crossers() -> void:
	await _boot()
	var t := _slot("trace", 0, CardModule.OVERCLOCKED)
	t.set_evolved(true)
	var foe := await _foe(Vector2(0, 120))
	var hp := _hp(foe)
	_square(t, _me(), 120.0)
	assert_eq((t.get(&"fences") as Array).size(), 1, "the loop stays as a fence")
	await wait_physics_frames(2)
	assert_eq(_hp(foe), hp, "outside, it is not zapped yet")
	foe.global_position = _me()
	await wait_physics_frames(2)
	assert_eq(int(t.get(&"fence_zaps")), 1, "crossing in zaps it")
	assert_lt(_hp(foe), hp)
	await wait_physics_frames(roundi(Tuning.card_trace_fence_s * 60.0) + 4)
	assert_eq((t.get(&"fences") as Array).size(), 0, "the fence goes after card_trace_fence_s")
	t.set_evolved(false)
	_square(t, _me() + Vector2(3, 0), 120.0)
	assert_eq((t.get(&"fences") as Array).size(), 0, "not evolved: no fence")


# --- 7. the blink (M132.2: the module's own, no pair) ---------------------------------------------

func test_a_blink_lays_its_whole_line_as_a_live_wire_with_no_jumper_pair() -> void:
	await _boot()
	var t := _slot("trace", 0)
	var tp := _slot("teleport", 3)
	assert_eq(game.card.combos().size(), 0, "Trace + Teleport: no combo")
	var d := _clear_dir(Tuning.teleport_distance + 20.0)
	assert_ne(d, Vector2.ZERO, "a clear line in the room")
	var from := _me()
	var foe := await _foe(d * 80.0)
	assert_true(bool(tp.call(&"blink", d)))
	var to := _me()
	assert_gt(from.distance_to(to), Tuning.TILE)
	await wait_physics_frames(2)
	assert_eq(int(t.get(&"jumps")), 1)
	var c: Dictionary = (t.get(&"chains") as Array)[0]
	var pts: Array = c["pts"]
	assert_lt((pts[0] as Vector2).distance_to(from), 1.0, "from where it started")
	assert_lt((pts[-1] as Vector2).distance_to(to), 1.0, "to where it landed: one straight piece")
	assert_eq(pts.size(), 2)
	assert_true(c.has("blink"), "lit at once (TraceFx)")
	assert_almost_eq(_hp(foe), 40.0 - Tuning.card_trace_wire_damage, 0.001, "the enemy on the blink's line takes the wire")
	assert_eq(int(t.get(&"closed")), 0)


func _clear_dir(dist: float) -> Vector2:
	var space := game.player.get_world_2d().direct_space_state
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		var to := _me() + d * dist
		if StageRoom.floor_rect().grow(-20.0).has_point(to) and space.intersect_ray(PhysicsRayQueryParameters2D.create(_me(), to, Tuning.LAYER_WORLD)).is_empty():
			return d
	return Vector2.ZERO


# --- 8. SHORT CIRCUIT --------------------------------------------------------------------------------

func test_short_circuit_a_loop_captures_what_the_team_has_room_for_and_zaps_the_rest() -> void:
	await _boot()
	var t := _slot("trace", 0)
	var tr := _slot("trainer", 1)
	_slot("grapple", 2)
	assert_true(game.card.has_combo(CardCombos.SHORT_CIRCUIT), "the legendary forms")
	var a := await _foe(Vector2(-30, 0))
	var b := await _foe(Vector2(30, 0))
	assert_eq(int(tr.call(&"cap")), 1, "a prototype team holds one")
	_square(t, _me(), 150.0)
	assert_eq(int(t.get(&"captured")), 1, "captured at full HP: the loop skips the HP test")
	assert_eq((tr.get(&"team") as Array).size(), 1)
	assert_true(_gone(a), "the first inside joined the team")
	assert_false(_gone(b))
	assert_lt(_hp(b), 40.0, "the team is full: the rest is zapped")
	assert_eq(int(t.get(&"zapped")), 1)


func test_short_circuit_never_takes_a_carrier() -> void:
	await _boot()
	var t := _slot("trace", 0)
	var tr := _slot("trainer", 1)
	_slot("grapple", 2)
	var a := await _foe(Vector2(0, 0))
	a.set_meta(CardGame.CARRY_META, true)
	_square(t, _me(), 150.0)
	assert_eq((tr.get(&"team") as Array).size(), 0, "never a carrier (nor an elite, a boss)")
	assert_false(_gone(a))
	assert_eq(int(t.get(&"zapped")), 1, "zapped instead")


func test_short_circuit_the_hooks_line_closes_a_loop_across_a_u() -> void:
	await _boot()
	var t := _slot("trace", 0)
	_slot("trainer", 1)
	_slot("grapple", 2)
	var c := _me()
	# A U of trace open at the top: a line across its arms closes it.
	t.call(&"lay_line", c + Vector2(-80, -80), c + Vector2(-80, 80))
	t.call(&"lay_line", c + Vector2(-80, 80), c + Vector2(80, 80))
	t.call(&"lay_line", c + Vector2(80, 80), c + Vector2(80, -80))
	assert_eq(int(t.get(&"closed")), 0, "a U is open")
	var poly: PackedVector2Array = t.call(&"hook_line", c + Vector2(-140, -60), c + Vector2(140, -60))
	assert_gt(poly.size(), 3, "the hook's line crossed both arms: a loop")
	assert_true(Geometry2D.is_point_in_polygon(c + Vector2(0, 20), poly))


func test_short_circuit_a_thrown_hook_closes_the_loop_in_play() -> void:
	await _boot()
	var t := _slot("trace", 0)
	var tr := _slot("trainer", 1, CardModule.ONE)
	var g := _slot("grapple", 2)
	var d := _clear_dir(5.0 * Tuning.TILE)
	assert_ne(d, Vector2.ZERO, "a clear line in the room")
	var n := d.orthogonal()
	var c := _me()
	# A U lying across the hook's path, open toward the player: the hook crosses both arms.
	t.call(&"lay_line", c + d * 70.0 + n * 70.0, c + d * 70.0 - n * 70.0)
	t.call(&"lay_line", c + d * 70.0 - n * 70.0, c + d * 180.0 - n * 70.0)   # M132.2: arms over 2 tiles apart (the meet)
	t.call(&"lay_line", c + d * 180.0 - n * 70.0, c + d * 180.0 + n * 70.0)
	assert_eq(int(t.get(&"closed")), 0)
	var foe := await _foe(d * 125.0 - n * 40.0)
	assert_true(bool(g.call(&"throw", d)))
	for i in 40:
		await wait_physics_frames(1)
		if int(t.get(&"hook_loops")) > 0:
			break
	assert_eq(int(t.get(&"hook_loops")), 1, "the flying hook's line closed the loop")
	assert_true(_gone(foe), "and what was inside was captured")
	assert_eq((tr.get(&"team") as Array).size(), 1)
	assert_eq(int(t.get(&"captured")), 1)


func test_without_the_legendary_the_hook_is_no_trace() -> void:
	await _boot()
	var t := _slot("trace", 0)
	var g := _slot("grapple", 2)
	var d := _clear_dir(5.0 * Tuning.TILE)
	var n := d.orthogonal()
	var c := _me()
	t.call(&"lay_line", c + d * 70.0 + n * 70.0, c + d * 70.0 - n * 70.0)
	t.call(&"lay_line", c + d * 70.0 - n * 70.0, c + d * 180.0 - n * 70.0)   # M132.2: arms over 2 tiles apart (the meet)
	t.call(&"lay_line", c + d * 180.0 - n * 70.0, c + d * 180.0 + n * 70.0)
	assert_true(bool(g.call(&"throw", d)))
	await wait_physics_frames(20)
	assert_eq(int(t.get(&"hook_loops")), 0, "no SHORT CIRCUIT: the hook closes nothing")
	assert_eq(int(t.get(&"closed")), 0)


# --- 9. STRATEGY MODE -------------------------------------------------------------------------------

func test_a_turn_move_lays_trace_on_its_line() -> void:
	await _boot()
	var t := _slot("trace", 0)
	t.call(&"turn_lay", _me(), _me() + Vector2(120, 0))
	assert_eq((t.get(&"chains") as Array).size(), 1, "a straight trace")
	var src := FileAccess.get_file_as_string("res://card/card_strategy.gd")
	assert_true(src.contains("\"turn_lay\""), "CardStrategy.move_to calls it")
