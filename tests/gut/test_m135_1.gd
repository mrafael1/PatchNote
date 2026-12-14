extends GutTest
## M135.1 (owner 2026-12-15): (1) the game's own mouse pointer, mockup v45 set A "bone and gold"
## (GamePointer: POINT / TAKE / GRAB / AIM / ON TARGET / RELOAD / NO, drawn in code from the art
## ramps, set as the hardware cursor at the run's art scale); (2) Trace: a closed circuit clears the
## rest of its chain's copper at once and stays lit card_trace_circuit_s, never joining or closing
## anything, so a new loop drawn beside it closes.
## Every test fails on the M135 tree (no GamePointer, no CardGame.pointer; a closed loop left its
## chain's copper on the floor and showed 0.8 s).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m135_1_check/runs.jsonl"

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


## The pointer's state once the mouse sits at art px `ui` of the frame.
func _state_at(ui: Vector2) -> StringName:
	game.set(&"_mouse_ui", ui)
	await wait_process_frames(2)
	return game.pointer.state


## World px `w` on the art frame.
func _ui_of(w: Vector2) -> Vector2:
	return w / CardGame.WORLD_PX + Vector2(game.room_at)


# --- 1. the pointer's art (set A) ---------------------------------------------------------------

func test_set_a_glyphs_have_the_mockup_sizes_hotspots_and_palette_colours() -> void:
	var sizes := {GamePointer.POINT: Vector2i(11, 16), GamePointer.TAKE: Vector2i(11, 16), GamePointer.GRAB: Vector2i(13, 8),
		GamePointer.AIM: Vector2i(13, 13), GamePointer.ON_TARGET: Vector2i(11, 11), GamePointer.RELOAD: Vector2i(13, 13),
		GamePointer.NO: Vector2i(11, 11)}
	var allowed: Array[Color] = [KitArt.ink(), Color.WHITE, KitArt.c("bone", 4), KitArt.c("bone", 2), KitArt.c("gold", 4),
		KitArt.c("gold", 2), KitArt.c("gold", 1), KitArt.c("red", 3), KitArt.c("grey", 1)]
	for st: StringName in GamePointer.STATES:
		var g := GamePointer.glyph_of(st, 8)
		var img: Image = g["img"]
		var want: Vector2i = sizes[st]
		if st == GamePointer.AIM:
			img = GamePointer.glyph_of(st, 0)["img"]
		assert_eq(img.get_size(), want, "%s: the mockup's size" % st)
		var seen := {}
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a > 0.0:
					seen[c.to_html()] = true
					assert_true(allowed.has(c), "%s: (%d, %d) is a ramp colour" % [st, x, y])
		assert_true(seen.has(KitArt.ink().to_html()), "%s: the ink outline" % st)
	# The arrow points with its white tip, the ink round it; the gold one is the same arrow.
	var point: Image = GamePointer.glyph_of(GamePointer.POINT)["img"]
	assert_eq(GamePointer.glyph_of(GamePointer.POINT)["hot"], Vector2i(1, 1))
	assert_eq(point.get_pixel(1, 1), Color.WHITE)
	assert_eq(point.get_pixel(0, 0), KitArt.ink())
	assert_eq(point.get_pixel(2, 3), KitArt.c("bone", 4), "the cream body")
	var take: Image = GamePointer.glyph_of(GamePointer.TAKE)["img"]
	assert_eq(take.get_pixel(2, 3), KitArt.c("gold", 4), "TAKE: the gold body")
	# The aim: four gold ticks round the white dot, the hotspot on the dot; a shot kicks them out.
	var aim := GamePointer.glyph_of(GamePointer.AIM, 0)
	var ai: Image = aim["img"]
	assert_eq(aim["hot"], Vector2i(6, 6))
	assert_eq(ai.get_pixel(6, 6), Color.WHITE, "the dot")
	assert_eq(ai.get_pixel(6 + 3, 6), KitArt.c("gold", 4), "a tick 2 px clear of the dot")
	assert_eq(ai.get_pixel(6 + 1, 6), KitArt.ink(), "the dot's ink between it and the tick")
	assert_eq(ai.get_pixel(6 + 2, 6 + 2).a, 0.0, "clear between the ticks")
	assert_eq((GamePointer.glyph_of(GamePointer.AIM, 2)["img"] as Image).get_size(), Vector2i(17, 17), "the kick: 2 px out")
	var hot: Image = GamePointer.glyph_of(GamePointer.ON_TARGET)["img"]
	assert_eq(hot.get_pixel(5 + 2, 5), KitArt.c("red", 3), "ON TARGET: red, tighter")
	# The reload ring fills with the reload.
	var golds := func(a: int) -> int:
		var im: Image = GamePointer.glyph_of(GamePointer.RELOAD, a)["img"]
		var n := 0
		for y in im.get_height():
			for x in im.get_width():
				if im.get_pixel(x, y) == KitArt.c("gold", 4):
					n += 1
		return n
	assert_lt(int(golds.call(2)), int(golds.call(8)))
	assert_lt(int(golds.call(8)), int(golds.call(GamePointer.RING_STEPS)))
	# At the run's art scale: whole pixels, the hotspot on the tip or the dot's middle.
	var big := GamePointer.image_of(GamePointer.AIM, 0, 3)
	assert_eq(big.get_size(), Vector2i(39, 39))
	assert_eq(GamePointer.hot_of(aim, GamePointer.AIM, 3), Vector2i(19, 19), "the dot's middle")
	assert_eq(big.get_pixel(19, 19), Color.WHITE)
	assert_eq(GamePointer.hot_of(GamePointer.glyph_of(GamePointer.POINT), GamePointer.POINT, 2), Vector2i(2, 2), "the tip's corner")


# --- 2. the pointer in the run ------------------------------------------------------------------

func test_the_room_aims_an_enemy_is_on_target_the_rack_takes_and_a_menu_points() -> void:
	await _boot()
	assert_not_null(game.pointer, "the run has a game pointer")
	var mid := _ui_of(Vector2(StageRoom.art_size()) * CardGame.WORLD_PX / 2.0 + Vector2(0, 90))
	assert_eq(await _state_at(mid), GamePointer.AIM, "the room: the aim")
	assert_eq(game.pointer.scale_k, game.k, "drawn at the run's art scale")
	assert_eq(game.pointer.hotspot, GamePointer.hot_of(GamePointer.glyph_of(GamePointer.AIM), GamePointer.AIM, game.k))
	var foe := await _foe(Vector2(90, 0))
	assert_eq(await _state_at(_ui_of(foe.global_position)), GamePointer.ON_TARGET, "over an enemy")
	# The rack: a chip that cannot move while a fight is on, one that can once the room is clear.
	assert_true(game.card.slot_in("trace", 0, 0))
	var chip := Vector2(KitTower.UX + 6, KitTower.unit_y(0) + 8)
	assert_eq(game.tower.bay_at(chip), 0)
	assert_eq(await _state_at(chip), GamePointer.NO, "a fight is on: the chip cannot move")
	await _kill_all()
	assert_eq(await _state_at(chip), GamePointer.TAKE, "a clear room: the chip can be taken")
	assert_eq(await _state_at(Vector2(4, 4)), GamePointer.POINT, "the case: the arrow")
	assert_eq(game.pointer.want_at(chip, true)[0], GamePointer.GRAB, "a press on the chip: the claw")
	# The reload.
	var w := game.loadout().current()
	if w.has_magazine():
		w.reload_total = 1.0
		w.reload_left = 0.5
		assert_eq(await _state_at(mid), GamePointer.RELOAD)
		assert_eq(game.pointer.arg, roundi(w.reload_frac() * GamePointer.RING_STEPS), "the ring fills with the reload")
		assert_between(game.pointer.arg, 1, GamePointer.RING_STEPS - 1)
		w.reload_left = 0.0
	# The pause menu: the arrow; gold over a button.
	game.open_menu()
	assert_eq(await _state_at(mid + Vector2(0, 80)), GamePointer.POINT, "a menu: the arrow")
	var b := CardTitle.board_rect(0) if game.menu.board else CardTitle.button_rect(0)
	assert_eq(await _state_at(game.menu.position + b.get_center()), GamePointer.TAKE, "over a menu button")
	game.close_menu()
	assert_eq(await _state_at(mid), GamePointer.AIM, "back in the room")


func test_the_hub_points_and_takes_over_an_icon() -> void:
	await _boot()
	game.open_title()
	await wait_process_frames(2)
	assert_eq(await _state_at(Vector2(2, 2)), GamePointer.POINT, "the title: the arrow")
	game.title.zoomed = true
	game.open_hub(false, true)
	await wait_process_frames(2)
	var hub := game.hub
	assert_not_null(hub)
	var at := hub.position + hub.icon_rect(0).get_center()
	assert_eq(hub.icon_at(at - hub.position), 0)
	assert_eq(await _state_at(at), GamePointer.TAKE, "a hub icon")
	assert_true(game.pointer.applied >= 2, "the cursor was set")


# --- 3. Trace: a closed circuit clears its old trace --------------------------------------------

## A square of side `s` round point `c`, laid as four straight lines; `tail` lays a lead-in first.
func _square(t: CardModule, c: Vector2, s: float, tail := false) -> void:
	var h := s / 2.0
	var corners: Array[Vector2] = [c + Vector2(-h, -h), c + Vector2(h, -h), c + Vector2(h, h), c + Vector2(-h, h), c + Vector2(-h, -h - 10.0)]
	if tail:
		t.call(&"lay_line", corners[0] + Vector2(-90, 0), corners[0])
	for i in 4:
		t.call(&"lay_line", corners[i], corners[i + 1])


func _copper(t: CardModule) -> int:
	var n := 0
	for c: Dictionary in t.get(&"chains"):
		if (c["pts"] as Array).size() >= 2:
			n += 1
	return n


func test_a_closed_circuit_clears_its_chain_and_stays_lit_then_a_new_loop_beside_it_closes() -> void:
	await _boot()
	assert_true(game.card.slot_in("trace", 0, 0))
	var t := game.card.module("trace")
	var c0 := _me() + Vector2(-90, 0)
	var inside := await _foe(c0 - _me())
	_square(t, c0, 120.0, true)
	assert_eq(int(t.get(&"closed")), 1, "the square closed")
	assert_eq(_copper(t), 0, "no old copper of that chain is left: not the tail, not the loop")
	assert_eq((t.get(&"loops") as Array).size(), 1, "the circuit is lit")
	assert_lt(_hp(inside), 40.0, "it zapped what was inside")
	# The lit circuit is no wire: an enemy standing on its edge takes nothing.
	var edge := await _foe(c0 + Vector2(60, 0) - _me())
	await wait_physics_frames(10)
	assert_eq(_hp(edge), 40.0, "the lit circuit does not hurt")
	edge.queue_free()
	# A straight line across the lit circuit joins nothing and closes nothing.
	t.call(&"lay_line", c0 + Vector2(-100, 30), c0 + Vector2(100, 30))
	assert_eq(int(t.get(&"closed")), 1, "a line over the circuit closes nothing")
	# A new loop beside it closes.
	var c1 := c0 + Vector2(180, 0)
	var other := await _foe(c1 - _me())
	_square(t, c1, 120.0)
	assert_eq(int(t.get(&"closed")), 2, "a new loop drawn beside it closes")
	assert_lt(_hp(other), 40.0)
	# Lit for its time, then gone.
	await wait_physics_frames(roundi((Tuning.card_trace_circuit_s - 0.4) * 60.0))
	assert_gt((t.get(&"loops") as Array).size(), 0, "still lit before card_trace_circuit_s")
	await wait_physics_frames(roundi(0.6 * 60.0))
	assert_eq((t.get(&"loops") as Array).size(), 0, "gone after card_trace_circuit_s")
	assert_eq(Tuning.card_trace_circuit_s, 2.0)


func test_under_reduce_flashing_the_circuit_still_clears_and_stays() -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	await _boot()
	assert_true(game.card.slot_in("trace", 0, 0))
	var t := game.card.module("trace")
	_square(t, _me() + Vector2(-90, 0), 120.0, true)
	assert_eq(_copper(t), 0)
	await wait_physics_frames(60)
	assert_eq((t.get(&"loops") as Array).size(), 1, "lit 1 s after")
