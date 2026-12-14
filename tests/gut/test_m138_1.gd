extends GutTest
## M138.1 (owner feedback 2026-12-15): the Clock's OVERCLOCKED pips inside their lamp; CURSOR (1.0 up)
## moves the tower's chips in a fight; UNDO's icons (a heart, a magazine) for what comes back; QUANTIZE's
## track on the beat; IN TIME's beat windows on the reload bar; CLICK TO HOOK's claw reaching the
## pointer; COPY PASTE's crate drag from PROTOTYPE; QUANTIZE's MISS sign living a beat. Every test here
## fails on the M138 tree (the third pip on the lamp's edge, no CardGame.can_swap_units, no
## UndoFx.last_icons, no QuantizeTrack, no Time-reload beat_marks, the targeted hook capped at its range,
## no Cursor crates_early, no CardQuantize.miss_life_ms).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m138_1_check/runs.jsonl"
const QIDS: Array[String] = ["timer", "clock", "infinite_ammo"]

var game: CardGame


func before_each() -> void:
	SaveGame.go_inert()
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	HumanInput.turn_hold = false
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
	for p in get_tree().get_nodes_in_group(&"pickup"):
		p.get_parent().remove_child(p)
		p.queue_free()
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


## A tough beetle at `off` from the player, standing still.
func _foe(off: Vector2) -> Node2D:
	game.room().cleared = false
	var foe := CardFoes.spawn("beetle", _me() + off) as Node2D
	await wait_physics_frames(2)
	var h := Component.find(foe, Health) as Health
	h.base_max_hp = 500.0
	h.hp_ratio = 1.0
	foe.global_position = _me() + off
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	return foe


func _settle() -> void:
	game.tower.time_shift += 5000
	await wait_process_frames(3)
	await wait_physics_frames(2)


# --- 1. the Clock's OVERCLOCKED pips ------------------------------------------------------------

func test_the_clock_streak_pips_sit_inside_their_lamp_and_the_burst_stays_three() -> void:
	assert_eq(Tuning.card_clock_streak, 3, "the layout fits: the burst keeps 3 on-beat shots")
	var gd := KitArt.ramp("gold")
	var ink := KitArt.ink()
	for burst: bool in [false, true]:
		var g := KitBuf.new(KitCard.WW, KitCard.WH)
		KitMods6.widget(g, "clock", {"level": 2, "streak": 3, "on": false, "burst": burst}, 0.0)
		var lit := 0
		for y in range(30, 41):
			for x in range(40, KitCard.WW):
				var c := g.at(x, y)
				if c == gd[4] or c == gd[1] or c == Color.WHITE:
					lit += 1
					assert_true(x >= KitMods6.LAMP_X + 2 and x <= KitMods6.LAMP_X + KitMods6.LAMP_W - 3,
						"a pip px at x %d sits inside the lamp with a dark px either side" % x)
		assert_eq(lit, 3 * 3 * 5, "three pips of 3 x 5")
		for y in range(31, 40):
			assert_eq(g.at(KitMods6.LAMP_X, y), ink, "the lamp's left ink edge is whole")
			assert_eq(g.at(KitMods6.LAMP_X + KitMods6.LAMP_W - 1, y), ink, "...its right edge too (the third pip stood on it)")
			assert_eq(g.at(KitMods6.LAMP_X + 1, y), KitArt.c("ink", 1), "dark inside, left")
			assert_eq(g.at(KitMods6.LAMP_X + KitMods6.LAMP_W - 2, y), KitArt.c("ink", 1), "dark inside, right")


# --- 2. CURSOR moves the tower's chips in a fight ------------------------------------------------

func test_cursor_one_point_oh_swaps_tower_chips_in_a_fight_and_not_without_it() -> void:
	await _boot()
	await _settle()
	_slot("gold", 0)
	_slot("shop", 1)
	await _settle()
	await _foe(Vector2(300, 0))
	assert_false(game.can_rearrange(), "an enemy is alive")
	assert_false(game.can_swap_units(), "no Cursor: no swap in a fight")
	assert_false(game.grab(0, game.tower.bay_chip_at(0)), "the grab does nothing")
	# CURSOR at PROTOTYPE: still no (its drag is 1.0's).
	_slot("cursor", 2, CardModule.PROTOTYPE)
	await _settle()
	assert_false(game.can_swap_units(), "a PROTOTYPE Cursor: no")
	game.card.eject(2)
	_slot("cursor", 2, CardModule.ONE)
	await _settle()
	assert_true(game.can_swap_units(), "CURSOR 1.0: the chips move in a fight")
	assert_true(game.grab(0, game.tower.bay_chip_at(0)), "the chip lifts")
	game.drag_to(game.tower.bay_chip_at(1))
	assert_false(game.tower.lift.is_empty(), "it rides the pointer (M78a's lift and preview)")
	await wait_physics_frames(2)
	assert_false(game.held.is_empty(), "held on through the fight's frames (no cancel)")
	assert_true(game.drop(game.tower.bay_chip_at(1)), "dropped on bay 1: the swap")
	assert_eq(game.card.ids(), ["shop", "gold", "cursor", ""] as Array[String], "the two traded places")
	assert_eq(game.swaps, 1)


# --- 3. UNDO's icons ------------------------------------------------------------------------------

func _walk(frames: int, step := 0.5) -> void:
	var base := _me()
	var f0 := Engine.get_physics_frames()
	var move := func() -> void:
		if is_instance_valid(game) and is_instance_valid(game.player):
			game.player.global_position = base + Vector2(step * (Engine.get_physics_frames() - f0), 0)
			game.player.velocity = Vector2.ZERO
	get_tree().physics_frame.connect(move)
	await wait_physics_frames(frames)
	get_tree().physics_frame.disconnect(move)


func _risen(tex: Texture2D) -> int:
	var n := 0
	for c in game.world.get_children():
		if c is KitFx and not (c as KitFx).frames.is_empty() and (c as KitFx).frames[0] == tex:
			n += 1
	return n


func test_undo_raises_a_heart_and_a_magazine_icon_and_no_text_for_what_comes_back() -> void:
	await _boot()
	var w := game.loadout().current()
	var o := _slot("undo", 0, CardModule.OVERCLOCKED)
	await wait_physics_frames(2)
	RunState.invincible = false
	var h := Component.find(game.player, Health) as Health
	h.set(&"_invuln_until", -1.0)
	h.hp_ratio = 1.0
	var hp := h.hp()
	await _walk(60)
	h.hp_ratio = (hp - 1.0) / h.max_hp()
	w.mag_left = 1
	await _walk(10)
	assert_true(bool(o.call(&"rewind")))
	var fx := o.get(&"fx") as UndoFx
	assert_eq(fx.last_icons, ["heart", "ammo"] as Array[String], "the hearts and the magazine came back: two icons")
	var heart := KitArt.tex_of("undo_icon|heart|1", func() -> KitBuf: return UndoFx.icon("heart", 1))
	var ammo := KitArt.tex_of("undo_icon|ammo|1", func() -> KitBuf: return UndoFx.icon("ammo", 1))
	assert_eq(_risen(heart), 1, "the heart icon rises")
	assert_eq(_risen(ammo), 1, "the magazine icon rises")
	var words := KitArt.tex_of("m109sign|HEART BACK|red", func() -> KitBuf: return KitMods4.sign("HEART BACK", "red"))
	assert_eq(_risen(words), 0, "no HEART BACK text")
	# The icons are drawn (ink outlined), different, the heart's carries its +n.
	assert_gt(UndoFx.icon("heart", 1).count(), 40)
	assert_gt(UndoFx.icon("ammo").count(), 40)
	assert_ne(UndoFx.icon("heart", 1).img.get_data(), UndoFx.icon("heart", 2).img.get_data(), "+1 and +2 differ")
	assert_eq(UndoFx.icon("ammo").at(0, 0).a, 0.0, "a cut-out icon, not a plate")
	# 1.0 alone: the magazine only; nothing back: no icon.
	game.card.eject(0)
	o = _slot("undo", 0, CardModule.ONE)
	await wait_physics_frames(2)
	w.mag_left = w.magazine()
	await _walk(60)
	w.mag_left = 1
	await _walk(10)
	assert_true(bool(o.call(&"rewind")))
	assert_eq((o.get(&"fx") as UndoFx).last_icons, ["ammo"] as Array[String])
	o.set(&"cooldown", 0.0)
	await _walk(60)
	assert_true(bool(o.call(&"rewind")))
	assert_eq((o.get(&"fx") as UndoFx).last_icons, [] as Array[String], "nothing came back: no icon")


# --- 4. QUANTIZE's track -----------------------------------------------------------------------

func test_the_track_steps_on_the_half_beats_kick_on_each_tick_and_stops() -> void:
	var tr := QuantizeTrack.new()
	add_child_autofree(tr)
	var p := Tuning.card_clock_period
	assert_almost_eq(60.0 / p, 100.0, 0.001, "100 BPM, the CLOCK's")
	var t := 20.0 * p
	while t < 24.0 * p:
		tr.update(t, true)
		t += 1.0 / 60.0
	assert_true(tr.on)
	assert_eq(tr.kicks.size(), 4, "a kick a beat")
	for k: Array in tr.kicks:
		var tick := float(k[0]) * p
		assert_true(float(k[1]) >= tick - 0.0001 and float(k[1]) < tick + 1.0 / 60.0 + 0.0001, "kick %d lands on its tick (within its frame)" % int(k[0]))
	assert_eq(tr.hats, 4, "a hat between two ticks")
	assert_eq(tr.ends, 0)
	tr.update(t, false, true)
	assert_false(tr.on, "the clear stops it")
	assert_eq(tr.ends, 1, "with its last hit")
	var kicks := tr.kicks.size()
	tr.update(t + 1.0, false, false)
	assert_eq(tr.kicks.size(), kicks, "stopped: no more steps")
	assert_eq(tr.ends, 1, "left (not cleared): no last hit")
	# Rendered in code: the mix has a kick's attack right on each tick.
	var mix := QuantizeTrack.render_mix(20.0 * p, 2.0 * p)
	assert_eq(mix.size(), int(2.0 * p * QuantizeTrack.RATE))
	var peak := 0.0
	for i in 200:
		peak = maxf(peak, absf(mix[i]))
	assert_gt(peak, 0.2, "the kick at the tick")


func test_quantize_plays_its_track_from_the_snap_and_stops_on_the_clear() -> void:
	await _boot()
	game.legends_shown[CardCombos.QUANTIZE] = true
	for i in QIDS.size():
		_slot(QIDS[i], i)
	await wait_physics_frames(2)
	await _kill_all()
	var room := -1
	for r: StageRoom in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and r.index != game.current and not r.cleared \
				and r.spawns.filter(func(s: Array) -> bool: return String(s[0]) in CardFoes.IDS).size() >= 2:
			room = r.index
			break
	game.enter_room(room, "w")
	var snapped := false
	for i in 120:
		await wait_physics_frames(1)
		if game.quantize.snapped:
			snapped = true
			break
	assert_true(snapped, "the room snapped")
	await wait_physics_frames(80)
	var tr := game.ears.track
	assert_not_null(tr, "the track is made once QUANTIZE is on the card")
	assert_true(tr.on, "it plays while snapped")
	assert_gt(tr.kicks.size(), 0)
	var p := Tuning.card_clock_period
	assert_eq(int(tr.kicks[0][0]), game.quantize.snap_beat, "the first kick is the snap's tick")
	for k: Array in tr.kicks:
		var tick := float(k[0]) * p
		assert_true(float(k[1]) >= tick - 0.0001 and float(k[1]) < tick + 0.05, "kick on tick %d (%.4f vs %.4f)" % [int(k[0]), float(k[1]), tick])
	assert_eq(game.sound.count_of(&"reel_tick"), 0, "snapped: the kick is the tick (no CLOCK click)")
	await _kill_all()
	await wait_physics_frames(4)
	assert_false(game.quantize.snapped)
	assert_false(tr.on, "the clear stops it")
	assert_eq(tr.ends, 1, "its last hit")


# --- 5. IN TIME's bar --------------------------------------------------------------------------

func test_in_time_marks_the_beat_windows_on_the_reload_bar() -> void:
	await _boot()
	var tr := _slot("time_reload", 3)
	var w := game.loadout().current()
	w.spend_round()
	assert_true(game.reload_now())
	w.reload_ticks = 2
	assert_eq(tr.call(&"beat_marks", w), [], "no Clock: no beat on the bar")
	var clock := _slot("clock", 0)
	clock.set(&"test_t", 20.0 * Tuning.card_clock_period)
	var marks: Array = tr.call(&"beat_marks", w)
	assert_gt(marks.size(), 0, "IN TIME: the beat windows on the bar")
	var total := float(HotReload.ticks(w.reload_total))
	var per_s := 60.0 / total
	var pos := 2.0 / total
	for m: Vector2 in marks:
		assert_true(m.x >= 0.0 and m.y <= 1.0 and m.y > m.x)
	# The tick at the clock's now lies on the marker: a window round the bar's position now.
	var at_now := false
	for m: Vector2 in marks:
		if m.x <= pos and m.y >= pos:
			at_now = true
			assert_almost_eq(m.y - pos, Tuning.card_clock_window * per_s, 0.01, "the window's half after the tick")
	assert_true(at_now, "on the beat now: the marker in a window")
	await wait_physics_frames(1)
	var kit := game.player.get_node(^"Kit") as KitActor
	assert_true(kit.reload_bar_shown())
	assert_false(kit.ammo_beats.is_empty(), "the bar over the player carries them")
	assert_ne(KitCard.reload_bar("pistol", 0.1, 0.5, 0.6, false, [Vector2(0.2, 0.3)]).img.get_data(),
		KitCard.reload_bar("pistol", 0.1, 0.5, 0.6).img.get_data(), "drawn on the bar (violet)")
	clock.set(&"test_t", -1.0)


# --- 6. CLICK TO HOOK's claw -----------------------------------------------------------------------

func test_click_to_hook_beyond_its_range_flies_its_claw_all_the_way_to_the_pointer() -> void:
	await _boot()
	var cur := _slot("cursor", 0, CardModule.ONE)
	var gr := _slot("grapple", 3)
	var off := Vector2.ZERO
	var fr := StageRoom.floor_rect().grow(-40.0)
	for c: Vector2 in [Vector2(470, 0), Vector2(-470, 0), Vector2(440, 150), Vector2(-440, 150), Vector2(440, -150), Vector2(-440, -150)]:
		if fr.has_point(_me() + c) and not game._on_block(_me() + c, 30.0):
			off = c
			break
	assert_ne(off, Vector2.ZERO, "a far spot on the floor")
	assert_gt(off.length(), Tuning.card_hook_range + 20.0, "farther than the plain hook's range")
	var far := await _foe(off)
	var point := far.global_position + Vector2(6, -6)
	cur.set(&"pointer", point)
	assert_true(bool(gr.call(&"throw")))
	var hook := gr.get(&"hook") as GrappleHook
	var end := Vector2.INF
	for i in 60:
		await wait_physics_frames(1)
		if not is_instance_valid(hook):
			break
		if hook.phase != "out" and end == Vector2.INF:
			end = hook.draw_head()
			break
	assert_ne(end, Vector2.INF, "the flight ended")
	assert_eq(String(hook.phase), "pull", "it caught the enemy at the pointer (no wall)")
	assert_lt(end.distance_to(point), 1.0, "the claw is drawn on the pointer's point (it stopped 8 tiles out before)")
	assert_eq(hook.draw_head(), hook.head, "the drawn claw is the real head")
	assert_eq(hook.caught, far)


# --- 7. COPY PASTE from PROTOTYPE ------------------------------------------------------------------

func test_copy_paste_drags_a_crate_with_a_prototype_cursor_but_not_a_pickup() -> void:
	await _boot()
	var cur := _slot("cursor", 0, CardModule.PROTOTYPE)
	assert_false(bool(cur.call(&"crates_early")), "no Crates: no pair")
	var crates := _slot("crates", 3, CardModule.ONE)
	assert_true(bool(cur.call(&"crates_early")), "COPY PASTE: the PROTOTYPE drag takes crates")
	var list: Array = crates.call(&"crates_of", game.room())
	list.clear()
	var t := Vector2i((_me() / Tuning.TILE).floor()) + Vector2i(3, -2)
	list.append([t.x, t.y, "", false])
	crates.call(&"_show", game.room())
	var crate := (crates.call(&"standing") as Array)[0] as CardCrate
	var from := crate.position
	cur.set(&"pointer", crate.global_position)
	await wait_physics_frames(1)
	cur.set(&"held", true)
	await wait_physics_frames(2)
	assert_eq(String(cur.get(&"grab_kind")), "crate", "the PROTOTYPE drag holds the crate")
	cur.set(&"pointer", from + Vector2(0, 2 * Tuning.TILE))
	await wait_physics_frames(3)
	cur.set(&"held", false)
	await wait_physics_frames(2)
	assert_eq(int(cur.get(&"pastes")), 1, "its copy left behind")
	# A pickup: not at PROTOTYPE (crates only).
	game._drop(&"gem", _me() + Vector2(0, 120))
	await wait_physics_frames(1)
	var gem: Node2D = null
	for p in get_tree().get_nodes_in_group(&"pickup"):
		gem = p as Node2D
	cur.set(&"pointer", gem.global_position)
	await wait_physics_frames(1)
	assert_eq(cur.call(&"grab_target"), [], "a pickup waits for 1.0")


# --- 8. QUANTIZE's MISS sign -----------------------------------------------------------------------

func test_a_miss_sign_lives_a_beat_and_a_good_step_takes_it_off() -> void:
	await _boot()
	game.legends_shown[CardCombos.QUANTIZE] = true
	for i in QIDS.size():
		_slot(QIDS[i], i)
	await wait_physics_frames(2)
	await _kill_all()
	var room := -1
	for r: StageRoom in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and r.index != game.current and not r.cleared \
				and r.spawns.filter(func(s: Array) -> bool: return String(s[0]) in CardFoes.IDS).size() >= 2:
			room = r.index
			break
	game.enter_room(room, "w")
	for i in 120:
		await wait_physics_frames(1)
		if game.quantize.snapped:
			break
	var q := game.quantize
	assert_true(q.snapped)
	var p := CardQuantize.period()
	assert_lte(q.miss_life_ms(), roundi(p * 1000.0), "a MISS lives a beat at most")
	var n := q.ticked + 2
	assert_eq(q.step(Vector2i(1, 0), n * p + p * 0.4), "miss")
	var miss := q.signs.filter(func(e: Dictionary) -> bool: return String(e["s"]) == "MISS")
	assert_eq(miss.size(), 1)
	assert_eq(int(miss[0]["life"]), q.miss_life_ms())
	# The next on-beat action (a bump or a step) takes it off at once.
	var out := q.step(Vector2i(1, 0), (n + 1) * p)
	assert_true(out == "step" or out == "bump", out)
	assert_eq(q.signs.filter(func(e: Dictionary) -> bool: return String(e["s"]) == "MISS").size(), 0, "the good beat cleared it")
