extends GutTest
## M110b (v21 stages_design.md 3, owner 2026-12-10 "build stages"): stage 4's elite and boss, and
## the stage in the normal run. THE THROTTLER pulses on a fixed cycle (a WALL BAR, then the whole
## floor burns but the cool circles of its running fans; the fan the player used is off for the
## next pulse) and drops the key card. VSYNC.SYS: SCAN (a beam with two gaps shown ahead, fans
## between sweeps), DOUBLE BUFFER at 65% (only the FRONT copy is real; they trade on the 4th tick
## of the SWAP beat; the BACK copy's shots are outlines), FRAME DROP at 30% (the beam and the boss
## move in steps, the next two shown). ROOT is a mid-run boss; the run ends at VSYNC.SYS.
## Every test here fails on 204c5c1 (no ThrottlerElite, no VsyncBoss; Tuning.card_stages was 3 and
## stage 4's rooms held the KEYLOGGER and ROOT as stand-ins).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m110b_check/runs.jsonl"

var game: CardGame
var _saved := {}


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	for k: String in _saved:
		Tuning.set(k, _saved[k])
	_saved.clear()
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


func _tune(key: String, value: Variant) -> void:
	if not _saved.has(key):
		_saved[key] = Tuning.get(key)
	Tuning.set(key, value)


func _boot(seed_n := 7, stage_n := 4, room := "") -> void:
	CardGame.next_seed = seed_n
	CardGame.next_stage_no = stage_n
	CardGame.next_room = room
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


func _shots() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy_projectile"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


func _clear() -> void:
	for e in _foes():
		e.queue_free()
	for s in _shots():
		s.queue_free()
	await wait_physics_frames(3)


func _kill(e: Node) -> void:
	var h := Component.find(e, Health) as Health
	h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))


func _hp(e: Node) -> Health:
	return Component.find(e, Health) as Health


func _mid() -> Vector2:
	return StageRoom.floor_rect().get_center()


## The start room emptied, THE THROTTLER in its middle, the player `at`.
func _throttler(at: Vector2) -> ThrottlerElite:
	await _boot()
	await _clear()
	game.player.global_position = at
	var t := CardFoes.spawn(StageRoom.ELITE, _mid(), 4) as ThrottlerElite
	await wait_physics_frames(2)
	assert_not_null(t, "THE THROTTLER is stage 4's elite")
	return t


## Runs until the throttler's state is `want` (at most `frames`); the player is held `at`.
## Returns the physics ticks it took (a GUT wait can last more than one tick: the engine counts).
func _heat(t: ThrottlerElite, want: int, at: Vector2, frames := 900) -> int:
	var f0 := Engine.get_physics_frames()
	while int(t.heat) != want and Engine.get_physics_frames() - f0 < frames:
		game.player.global_position = at
		await get_tree().physics_frame
	return Engine.get_physics_frames() - f0


## VSYNC.SYS in its room, booted (past its entrance).
func _vsync() -> VsyncBoss:
	await _boot(7, 4, "boss")
	await wait_physics_frames(3)
	var v := game.boss as VsyncBoss
	assert_not_null(v, "VSYNC.SYS is stage 4's boss")
	var n := 0
	while v.act == VsyncBoss.Act.ENTER and n < 300:
		await get_tree().physics_frame
		n += 1
	return v


## Runs until the boss's act is `want`; returns the boss's own ticks it took.
func _until_act(v: VsyncBoss, want: int, frames := 1200) -> int:
	var t0 := v.tick_n
	while int(v.act) != want and v.tick_n - t0 < frames:
		await get_tree().physics_frame
	return v.tick_n - t0


var _fired := 0


func _on_fired(shot: Node) -> void:
	if shot.is_in_group(&"enemy_projectile") or shot.get(&"faction") == &"enemy":
		_fired += 1


## Phase `n` entered and its shift over.
func _to_phase(v: VsyncBoss, n: int) -> void:
	_hp(v).hp_ratio = (Tuning.raster_vsync_phase2 if n == 2 else Tuning.raster_vsync_phase3) - 0.02
	var i := 0
	while (v.phase != n or v.act == VsyncBoss.Act.SHIFT) and i < 300:
		await get_tree().physics_frame
		i += 1


# --- THE THROTTLER ---------------------------------------------------------------------------------

func test_the_throttler_pulses_on_a_fixed_cycle_a_wall_bar_then_the_burn() -> void:
	var safe := ThrottlerElite.fans()[0]
	var t := await _throttler(safe)
	assert_true(t.get(&"card_elite") == true and t.get(&"kit_bar") == true)
	assert_eq(CardFoes.look_of(t), "throttler")
	assert_eq(int(t.heat), ThrottlerElite.Heat.WALK, "it walks at the player between pulses")
	assert_eq(String((t.heap_marks()[0] as Dictionary)["kind"]), "heat", "the fans show from the start")
	assert_eq(int((t.heap_marks()[0] as Dictionary)["state"]), 0)
	await _heat(t, ThrottlerElite.Heat.TELL, safe)
	assert_eq(t.pulses, 0, "the WALL BAR first: nothing burns yet")
	assert_gt(t.visual.telegraph, 0.0, "frame 2 is the tell")
	var tell := await _heat(t, ThrottlerElite.Heat.BURN, safe)
	assert_almost_eq(tell / 60.0, KernelFoe.ktell(Tuning.raster_throttler_tell), 0.06, "the bar lasts the tell (x kernel_tell)")
	assert_eq(t.pulses, 1)
	assert_eq(int((t.heap_marks()[0] as Dictionary)["state"]), 2, "the floor burns")
	assert_eq(t.mover.wish, Vector2.ZERO, "it stands while it burns")
	var burn := await _heat(t, ThrottlerElite.Heat.WALK, safe)
	assert_almost_eq(burn / 60.0, Tuning.raster_throttler_burn_s, 0.06, "the burn lasts 1.2 s")
	var walk := await _heat(t, ThrottlerElite.Heat.TELL, safe)
	assert_almost_eq((tell + burn + walk) / 60.0, Tuning.raster_throttler_every, 0.1, "a pulse every 6 s")
	await _heat(t, ThrottlerElite.Heat.BURN, safe)
	assert_eq(t.pulses, 2)
	assert_eq(t.burns, 0, "a player by a running fan is never hurt")


func test_the_floor_burns_but_the_cool_circles_and_one_hit_a_pulse() -> void:
	var fans := ThrottlerElite.fans()
	assert_eq(fans.size(), 4, "4 floor fans")
	var r := Tuning.raster_throttler_cool_r
	for i in 4:
		assert_eq(ThrottlerElite.cool_fan(fans[i], -1), i, "on a fan: cool")
		assert_eq(ThrottlerElite.cool_fan(fans[i] + Vector2(r - 4.0, 0), -1), i, "inside its circle")
		assert_eq(ThrottlerElite.cool_fan(fans[i] + Vector2(r + 6.0, 0), -1), -1, "outside it: the burning floor")
		assert_eq(ThrottlerElite.cool_fan(fans[i] + Vector2(0, r * 0.8 + 6.0), -1), -1, "the circle is an ellipse, x0.8 tall")
		assert_true(StageRoom.floor_rect().grow(-r).has_point(fans[i]), "a whole circle fits on the floor")
	assert_eq(ThrottlerElite.cool_fan(_mid(), -1), -1, "the middle of the room burns")
	# In the open: the pulse lands one hit, and only once it burns.
	var open := _mid() + Vector2(0, 200)
	var t := await _throttler(open)
	(t as Node2D).global_position = _mid() + Vector2(0, -250)   # its touch is out of reach
	t.set_physics_process(true)
	await _heat(t, ThrottlerElite.Heat.TELL, open)
	RunState.invincible = false
	var h := _hp(game.player)
	var hp0 := h.hp()
	var n := 0
	while int(t.heat) == ThrottlerElite.Heat.TELL and n < 200:
		game.player.global_position = open
		(t as Node2D).global_position = _mid() + Vector2(0, -250)
		await get_tree().physics_frame
		n += 1
	assert_eq(h.hp(), hp0, "the WALL BAR hurts nobody")
	while int(t.heat) == ThrottlerElite.Heat.BURN and n < 600:
		game.player.global_position = open
		(t as Node2D).global_position = _mid() + Vector2(0, -250)
		await get_tree().physics_frame
		n += 1
	RunState.invincible = true
	assert_eq(t.burns, 1, "one hit a pulse, however long the player stands in it")
	assert_almost_eq(hp0 - h.hp(), 1.0, 0.01, "one heart")


func test_the_fan_the_player_used_is_off_for_the_next_pulse_only() -> void:
	var fans := ThrottlerElite.fans()
	var t := await _throttler(fans[2])
	assert_eq(t.off_fan, -1, "all four run at first")
	await _heat(t, ThrottlerElite.Heat.BURN, fans[2])
	await _heat(t, ThrottlerElite.Heat.WALK, fans[2])
	assert_eq(t.off_fan, 2, "the fan the player stood by is off")
	assert_eq(t.burns, 0)
	assert_eq(int((t.heap_marks()[0] as Dictionary)["off"]), 2, "and shown off")
	assert_eq(ThrottlerElite.cool_fan(fans[2], t.off_fan), -1, "its circle is gone")
	var spots := 0
	t.set(&"_next", 0.5)
	for m: Dictionary in t.card_tells():
		spots += 1
		assert_ne(m["at"], fans[2], "Anticipation marks the running fans only")
	assert_eq(spots, 3)
	# The next pulse: standing by the dead fan burns; then it runs again.
	await _heat(t, ThrottlerElite.Heat.TELL, fans[2])
	RunState.invincible = false
	await _heat(t, ThrottlerElite.Heat.BURN, fans[2])
	await _heat(t, ThrottlerElite.Heat.WALK, fans[2])
	RunState.invincible = true
	assert_eq(t.burns, 1, "the fan that is off keeps nobody cool")
	assert_eq(t.off_fan, -1, "no fan was used this pulse: all four run again")
	# Two fans in one pulse: the one stood by longest goes off.
	await _heat(t, ThrottlerElite.Heat.BURN, fans[1])
	for i in 20:
		game.player.global_position = fans[1]
		await get_tree().physics_frame
	await _heat(t, ThrottlerElite.Heat.WALK, fans[3])
	assert_eq(t.off_fan, 3)


func test_the_throttler_stands_in_stage_4s_elite_room_and_drops_the_key_card() -> void:
	await _boot(7, 4, StageRoom.ELITE)
	await wait_physics_frames(3)
	assert_eq(game.room().kind, StageRoom.ELITE)
	var t: ThrottlerElite = null
	for e in _foes():
		if e is ThrottlerElite:
			t = e
	assert_not_null(t, "it is the room's elite")
	# The 4 fans stand on free floor, clear of the walls' props and of the room's doors.
	var fronts := CardFoes.door_fronts(game.room())
	for c in KitRaster.fan_tiles(StageRoom.cols, StageRoom.rows):
		assert_true(CardFoes._floor(game.room(), c), "a fan on the floor: %s" % c)
		for q: Array in game.room().props:
			assert_false(Rect2i(int(q[1]) - 4, int(q[2]) - 4, 26, 26).intersects(Rect2i(c.x * 16, c.y * 16, 16, 16)), "no prop on a fan")
		for f in fronts:
			assert_gt(Vector2(c - f).length(), 3.0, "not in a doorway")
	assert_eq(game.key, &"none")
	_kill(t)
	await wait_physics_frames(3)
	assert_eq(game.key, &"floor", "the key card lies where it fell")


func test_the_elite_room_bakes_its_fans_and_the_art_is_no_stand_in() -> void:
	var a := KitRaster.throttler(0)
	assert_eq(Vector2i(a.w, a.h), Vector2i(40, 42))
	assert_ne(a.img.get_data(), KitRaster.throttler(2).img.get_data(), "frame 2 is the tell")
	assert_eq(KitArt.frames("throttler"), 3)
	var plain := KitBuf.new(27 * 16, 18 * 16)
	var elite := KitBuf.new(27 * 16, 18 * 16)
	KitRaster.dress(plain, 27, 18, [], 0, "fountain")
	KitRaster.dress(elite, 27, 18, [], 0, "elite")
	assert_eq(plain.count(), 0)
	assert_eq(elite.count(), 4 * 16 * 16, "4 floor fans baked into the elite room's floor")
	assert_ne(KitRaster.fan(1, true).img.get_data(), KitRaster.fan(1, false).img.get_data(), "a fan that is off looks off")


# --- VSYNC.SYS -------------------------------------------------------------------------------------

func test_vsync_boots_then_scans_two_gaps_shown_ahead_and_fans_between_sweeps() -> void:
	await _boot(7, 4, "boss")
	await wait_physics_frames(3)
	var v := game.boss as VsyncBoss
	assert_not_null(v)
	assert_eq(KitStage.boss_title(4), "VSYNC.SYS")
	assert_eq(CardFoes.look_of(v), "vsync")
	assert_eq(v.act, VsyncBoss.Act.ENTER)
	assert_false(EnemyCommon.targetable(v), "no target while it boots")
	var h := _hp(v)
	assert_false(h.take(DamageInfo.make(5.0, &"projectile", &"player", v.global_position)), "nothing lands while it boots")
	assert_almost_eq(v.phase_mark, Tuning.raster_vsync_phase2, 0.001, "the bar's mark: 65%")
	await _until_act(v, VsyncBoss.Act.GAP_TELL)
	assert_true(EnemyCommon.targetable(v))
	assert_eq(v.gaps.size(), 2, "two gaps")
	assert_eq(v.gaps, VsyncBoss.gaps_of(0, 1), "a fixed cycle: no draw")
	assert_ne(VsyncBoss.gaps_of(1, 1), VsyncBoss.gaps_of(0, 1), "the next sweep's gaps are elsewhere")
	var fr := StageRoom.floor_rect()
	for q in v.gaps:
		assert_almost_eq(q.y, Tuning.raster_vsync_gap_w, 0.01)
		assert_true(q.x >= fr.position.x and q.x + q.y <= fr.end.x, "a gap on the floor")
	var m: Dictionary = v.heap_marks()[0]
	assert_eq(String(m["kind"]), "scan")
	assert_false(bool(m["live"]), "the gaps show before the beam runs")
	assert_eq(v.sweeps, 0)
	var tell := await _until_act(v, VsyncBoss.Act.SWEEP)
	assert_almost_eq(tell / 60.0, KernelFoe.ktell(Tuning.raster_vsync_gap_tell), 0.06, "shown 0.9 s ahead (x kernel_tell)")
	assert_eq(v.sweeps, 1)
	var y0 := v.beam_y
	var t0 := v.tick_n
	while v.tick_n - t0 < 30:
		await get_tree().physics_frame
	assert_gt(v.beam_y, y0 + 100.0, "the beam runs down the room")
	assert_true(bool((v.heap_marks()[0] as Dictionary)["live"]))
	await _until_act(v, VsyncBoss.Act.IDLE)
	assert_almost_eq((v.tick_n - t0) / 60.0, Tuning.raster_vsync_sweep_s, 0.1, "in raster_vsync_sweep_s")
	assert_eq(v.beam_y, INF, "the beam is gone at the south wall")
	assert_eq(v.attacks_done, [VsyncBoss.SCAN] as Array[StringName])
	# Then the fans: told (frame 2), then triangle fragments round the player.
	EventBus.projectile_fired.connect(_on_fired)
	for i in Tuning.raster_vsync_fans:
		await _until_act(v, VsyncBoss.Act.FAN_TELL)
		_fired = 0
		assert_gt(v.visual.telegraph, 0.0, "frame 2 is the tell")
		await _until_act(v, VsyncBoss.Act.IDLE)
		assert_eq(_fired, Tuning.raster_vsync_fan_n, "a fan of fragments")
	EventBus.projectile_fired.disconnect(_on_fired)
	assert_eq(v.fans, Tuning.raster_vsync_fans)
	for s in _shots():
		assert_true(s.has_meta(&"card_frag"), "triangle fragments")
	await _until_act(v, VsyncBoss.Act.GAP_TELL)
	assert_eq(v.gaps, VsyncBoss.gaps_of(1, 1), "then the next SCAN")
	assert_eq(v.tells_shown.count(VsyncBoss.SCAN), 2)


func test_the_beam_hurts_outside_its_gaps_only_and_once_a_sweep() -> void:
	var v := await _vsync()
	await _until_act(v, VsyncBoss.Act.GAP_TELL)
	var fr := StageRoom.floor_rect()
	var gap: Vector2 = v.gaps[0]
	var safe := Vector2(gap.x + gap.y / 2.0, fr.end.y - 150.0)
	# The rule itself, at every column of the floor.
	var y := fr.position.y + 200.0
	for x in range(int(fr.position.x) + 6, int(fr.end.x) - 6, 12):
		var in_gap := false
		for q in v.gaps:
			in_gap = in_gap or (x >= q.x and x <= q.x + q.y)
		assert_eq(v.beam_covers(Vector2(x, y + 4.0), y), not in_gap, "x %d" % x)
	assert_false(v.beam_covers(Vector2(fr.position.x + 10.0, y - 6.0), y), "above the beam")
	assert_false(v.beam_covers(Vector2(fr.position.x + 10.0, y + v.beam_th() + 6.0), y), "under it")
	# Standing in a gap: the sweep passes.
	RunState.invincible = false
	var h := _hp(game.player)
	var hp0 := h.hp()
	while v.act == VsyncBoss.Act.GAP_TELL or v.act == VsyncBoss.Act.SWEEP:
		game.player.global_position = safe
		await get_tree().physics_frame
	assert_eq(v.beam_hits, 0, "a gap is safe")
	assert_eq(h.hp(), hp0)
	# Outside the gaps: one hit as it crosses.
	RunState.invincible = true
	await _until_act(v, VsyncBoss.Act.GAP_TELL)
	var open := Vector2(fr.position.x + 30.0, fr.end.y - 150.0)
	for q in v.gaps:
		assert_false(open.x >= q.x and open.x <= q.x + q.y)
	RunState.invincible = false
	for s in _shots():
		s.queue_free()
	while v.act == VsyncBoss.Act.GAP_TELL or v.act == VsyncBoss.Act.SWEEP:
		game.player.global_position = open
		await get_tree().physics_frame
	RunState.invincible = true
	assert_eq(v.beam_hits, 1, "the beam hurts outside the gaps, once a sweep")
	assert_almost_eq(hp0 - h.hp(), 1.0, 0.01)


func test_double_buffer_at_65_only_the_front_copy_is_real() -> void:
	var v := await _vsync()
	_hp(v).hp_ratio = Tuning.raster_vsync_phase2 + 0.03
	await wait_physics_frames(3)
	assert_eq(v.phase, 1, "above 65%: still SCAN")
	_hp(v).hp_ratio = Tuning.raster_vsync_phase2 - 0.02
	await wait_physics_frames(2)
	assert_eq(v.phase, 2, "DOUBLE BUFFER at 65%")
	assert_eq(v.act, VsyncBoss.Act.SHIFT)
	assert_false(_hp(v).take(DamageInfo.make(5.0, &"projectile", &"player", v.global_position)), "no damage while it shifts")
	assert_almost_eq(v.phase_mark, Tuning.raster_vsync_phase3, 0.001, "the bar's mark moves to 30%")
	await _to_phase(v, 2)
	assert_eq(v.act, VsyncBoss.Act.BEAT)
	assert_eq(game.perch.line, "TWO OF THEM! ONE IS A PICTURE.", "the mascot names the phase, not the plain line")
	assert_true(v.back, "a BACK copy stands")
	assert_eq(v.beam_y, INF, "no beam")
	# The BACK copy is a picture: one boss body, one target, and its post is the other one.
	var bosses := 0
	for e in _foes():
		if e.get(&"card_boss") == true:
			bosses += 1
	assert_eq(bosses, 1, "the BACK copy is no enemy: nothing to aim at, nothing to capture, nothing to hook")
	assert_true(EnemyCommon.targetable(v), "the FRONT one is the target")
	assert_gt(absf(v.back_at().x - VsyncBoss.point_at(VsyncBoss.POSTS[v.post]).x), 300.0, "on the other post")
	var kinds := {}
	for m in v.raster_marks():
		kinds[String(m["kind"])] = true
	assert_true(kinds.has("holo") and kinds.has("swap") and kinds.has("plate"), "the BACK copy, the SWAP meter and the plates show")
	# A hit on the real body lands; where the BACK copy stands there is nothing to hit.
	var hp0 := _hp(v).hp()
	assert_true(_hp(v).take(DamageInfo.make(2.0, &"projectile", &"player", v.global_position)), "the FRONT takes damage")
	assert_lt(_hp(v).hp(), hp0)
	var q := PhysicsPointQueryParameters2D.new()
	q.position = v.back_at()
	q.collision_mask = 4
	assert_eq(game.world.get_world_2d().direct_space_state.intersect_point(q).size(), 0, "no body where the BACK copy shows")


func test_the_swap_beat_fans_on_three_ticks_then_they_trade_and_outlines_cannot_hit() -> void:
	var v := await _vsync()
	await _to_phase(v, 2)
	for s in _shots():
		s.queue_free()
	await get_tree().physics_frame
	var post0 := v.post
	var back0 := v.back_at()
	# Ticks 1 to 3: both fire; the FRONT's are projectiles, the BACK's outlines.
	EventBus.projectile_fired.connect(_on_fired)
	for tick in [1, 2, 3]:
		_fired = 0
		var fans0 := v.fans
		var lines0 := v.outlines.size()
		var n := 0
		while v.beat < tick and n < 200:
			await get_tree().physics_frame
			n += 1
		assert_eq(v.beat, tick)
		assert_eq(v.fans, fans0 + 1, "the FRONT fires on tick %d" % tick)
		assert_eq(v.outline_fans, tick, "and so does the BACK")
		assert_eq(_fired, Tuning.raster_vsync_fan_n + (tick - 1) * 2, "the FRONT's are real fragments, a wider fan each tick")
		assert_gte(v.outlines.size() - lines0, 1, "the BACK's are outlines")
		assert_eq(v.post, post0, "no swap before the 4th tick")
	_fired = 0
	assert_gt(v.outlines.size(), 0, "the BACK copy's fragments are outlines")
	var marks := v.raster_marks()
	var seen := false
	for m in marks:
		if String(m["kind"]) == "outlines":
			seen = true
		if String(m["kind"]) == "swap":
			assert_eq(int(m["beat"]), 3, "the meter shows 3 of 4")
	assert_true(seen, "drawn as outlines")
	# The outlines are no projectiles: the player standing in their path is never hurt.
	RunState.invincible = false
	var h := _hp(game.player)
	for s in _shots():
		s.queue_free()
	await get_tree().physics_frame
	var hp0 := h.hp()
	for i in 12:
		if v.outlines.is_empty():
			break
		game.player.global_position = v.outlines[0]["at"]
		await get_tree().physics_frame
		for s in _shots():
			s.queue_free()
	assert_eq(h.hp(), hp0, "an outline cannot hit")
	RunState.invincible = true
	game.player.global_position = _mid() + Vector2(0, 250)
	# The 4th tick: they trade. The real body now stands where the BACK copy was.
	var n2 := 0
	while v.swaps == 0 and n2 < 200:
		await get_tree().physics_frame
		n2 += 1
	assert_eq(v.swaps, 1)
	assert_eq(v.beat, 0, "the beat starts again")
	assert_eq(v.post, 1 - post0)
	assert_almost_eq(v.global_position.x, back0.x, 2.0, "the FRONT is on the other post")
	assert_eq(v.attacks_done.back(), VsyncBoss.SWAP)
	assert_eq(_fired, 0, "the swap fires nothing")
	EventBus.projectile_fired.disconnect(_on_fired)
	# The beat is steady: a tick every raster_vsync_tick, 4 ticks a swap.
	var t0 := v.tick_n
	while v.swaps == 1 and v.tick_n - t0 < 600:
		await get_tree().physics_frame
	assert_almost_eq((v.tick_n - t0) / 60.0, 4.0 * Tuning.raster_vsync_tick, 0.1, "a swap every 4 ticks")


func test_a_swap_onto_the_player_does_not_hurt_at_once() -> void:
	var v := await _vsync()
	await _to_phase(v, 2)
	RunState.invincible = false
	var h := _hp(game.player)
	var hp0 := h.hp()
	v.beat = 3
	v.set(&"_left", 0.05)
	game.player.global_position = v.back_at()
	for i in 6:
		game.player.global_position = v.back_at() if v.swaps == 0 else game.player.global_position
		for s in _shots():
			s.queue_free()
		await get_tree().physics_frame
	assert_eq(v.swaps, 1)
	assert_eq(h.hp(), hp0, "its touch hurts nobody just after a swap")
	assert_eq(v.touches, 0)
	RunState.invincible = true


func test_frame_drop_at_30_the_beam_and_the_boss_move_in_steps_the_next_two_shown() -> void:
	var v := await _vsync()
	await _to_phase(v, 2)
	_hp(v).hp_ratio = Tuning.raster_vsync_phase3 + 0.03
	await wait_physics_frames(3)
	assert_eq(v.phase, 2, "above 30%: still DOUBLE BUFFER")
	await _to_phase(v, 3)
	assert_eq(v.phase, 3, "FRAME DROP at 30%")
	assert_false(v.back, "one copy again")
	assert_eq(v.outlines.size(), 0)
	assert_almost_eq(v.beam_th(), Tuning.raster_vsync_beam * 3.0, 0.01, "the beam x3")
	# Afterimages on its next two spots.
	var holos: Array = []
	for m in v.raster_marks():
		if String(m["kind"]) == "holo":
			holos.append(m["at"])
	assert_eq(holos, v.next_spots() as Array, "afterimages show the next two positions")
	assert_ne(holos[0], holos[1])
	await _until_act(v, VsyncBoss.Act.GAP_TELL)
	assert_eq(v.gaps.size(), 1, "one gap")
	assert_almost_eq(v.gaps[0].y, Tuning.raster_vsync_gap3_w, 0.01)
	await _until_act(v, VsyncBoss.Act.SWEEP)
	# The beam holds, then jumps a band: never a glide.
	var ys := {}
	var jumps := 0
	var last := v.beam_y
	var spot0 := v.spot
	var at0 := v.global_position
	var next0 := v.next_spots()[0]
	var t0 := v.tick_n
	while v.tick_n - t0 < int(Tuning.raster_vsync_step * 60.0 * 4.0) + 2:
		await get_tree().physics_frame
		if v.beam_y != last:
			assert_almost_eq(v.beam_y - last, v.beam_th(), 0.01, "a step is one band: the bands tile the floor")
			jumps += 1
			last = v.beam_y
		ys[v.beam_y] = true
	assert_eq(jumps, 4, "a step every raster_vsync_step")
	assert_eq(ys.size(), 5, "it stands still between steps")
	var m: Dictionary = v.heap_marks()[0]
	assert_eq((m["next"] as Array).size(), 2, "the next two bands show")
	assert_almost_eq(float(m["next"][0]), v.beam_y + v.beam_th(), 0.01)
	assert_almost_eq(float(m["next"][1]), v.beam_y + 2.0 * v.beam_th(), 0.01)
	# The boss hopped (every raster_vsync_hop steps) to the spot its first afterimage showed.
	assert_eq(v.hops, 4 / Tuning.raster_vsync_hop)
	assert_ne(v.spot, spot0)
	assert_ne(v.global_position, at0, "it moved")
	assert_eq(VsyncBoss.point_at(VsyncBoss.SPOTS[(spot0 + 1) % VsyncBoss.SPOTS.size()]), next0)
	# The stepped beam hurts in its band outside the gap, and the gap is safe.
	assert_true(v.beam_covers(Vector2(v.gaps[0].x - 20.0, v.beam_y + 10.0), v.beam_y))
	assert_false(v.beam_covers(Vector2(v.gaps[0].x + 20.0, v.beam_y + 10.0), v.beam_y))
	await _until_act(v, VsyncBoss.Act.IDLE, 1200)
	await _until_act(v, VsyncBoss.Act.FAN_TELL)
	EventBus.projectile_fired.connect(_on_fired)
	_fired = 0
	await _until_act(v, VsyncBoss.Act.IDLE)
	EventBus.projectile_fired.disconnect(_on_fired)
	assert_eq(_fired, Tuning.raster_vsync_fan_n * 3, "a triple fan")


func test_vsync_draws_from_no_stream() -> void:
	var v := await _vsync()
	var states := [RunState.gameplay_rng.state, RunState.director_rng.state, RunState.loot_rng.state, RunState.pick_rng.state]
	await _until_act(v, VsyncBoss.Act.SWEEP)
	await _until_act(v, VsyncBoss.Act.FAN_TELL)
	await _to_phase(v, 2)
	await wait_seconds(Tuning.raster_vsync_tick * 4.5)
	await _to_phase(v, 3)
	await _until_act(v, VsyncBoss.Act.SWEEP)
	await wait_seconds(1.0)
	assert_eq([RunState.gameplay_rng.state, RunState.director_rng.state, RunState.loot_rng.state, RunState.pick_rng.state], states,
		"fixed cycles: no stream moved through its three phases")


func test_reduce_flashing_keeps_the_tells_and_the_art_has_its_frames() -> void:
	assert_eq(KitArt.frames("vsync"), 3)
	assert_eq(KitArt.frames("vsync_off"), 1)
	var a := KitRaster.vsync(0)
	assert_eq(Vector2i(a.w, a.h), Vector2i(78, 62))
	assert_ne(a.img.get_data(), KitRaster.vsync(2).img.get_data(), "frame 2 is the tell")
	assert_ne(a.img.get_data(), KitRaster.vsync(0, true).img.get_data(), "the screen off is its own frame")
	assert_ne(KitRaster.swap_meter(1, false).img.get_data(), KitRaster.swap_meter(3, false).img.get_data(), "the meter counts")
	assert_gt(KitRaster.frag_outline(0).count(), 8)
	assert_lt(KitRaster.frag_outline(0).count(), KitRaster.frag(0).count(), "an outline: hollow")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	var v := await _vsync()
	await _until_act(v, VsyncBoss.Act.GAP_TELL)
	assert_eq(v.heap_marks().size(), 1, "the gaps and the beam still show")
	await wait_frames(3)   # the marks draw without an error
	await _to_phase(v, 2)
	await wait_frames(3)
	assert_true(v.back)


# --- the run ---------------------------------------------------------------------------------------

func test_root_mid_run_ejects_gives_its_reward_and_the_armory_leads_to_the_raster() -> void:
	assert_eq(Tuning.card_stages, 6, "M112b: the run's last stage is THE SOURCE")
	await _boot(7, 3, "boss")
	await wait_physics_frames(3)
	assert_true(game.boss is RootBoss)
	_kill(game.boss)
	await wait_physics_frames(2)
	var gone := game.world.get_node_or_null(^"BossDeath") as BossDeath
	assert_true(gone != null and gone.eject, "ROOT still ejects")
	assert_false(game.shipped)
	assert_ne(game.perch.line, "PATCHED. ...SHIP IT.")
	await wait_seconds(BossDeath.EJECT_TIME + 0.6)
	assert_eq(game.ended, &"", "the run goes on")
	assert_ne(game.reward, "", "ROOT gives a module")
	assert_false(game.core.is_empty(), "and its core")
	assert_true(game.tele_ready(), "the teleporter stands")
	game.open_terminal()
	await wait_physics_frames(2)
	assert_eq(game.perch.line, CardGame.ARMORY_LINES[4], "the mascot's armory line before stage 5")
	assert_true(game.perch.line.begins_with("IT GOT OUT THROUGH THE SCREEN."))
	game._on_deployed()
	await wait_physics_frames(3)
	assert_eq(game.stage_no, 4)
	assert_eq(game.stage.biome, "raster")
	assert_eq(game.ended, &"")


func test_the_armory_line_is_the_plain_one_before_the_other_stages() -> void:
	await _boot(7, 2, "boss")
	await wait_physics_frames(3)
	_kill(game.boss)
	await wait_seconds(2.0)
	game.open_terminal()
	await wait_physics_frames(2)
	assert_eq(game.perch.line, "THE ARMORY. SHOP, THEN TAKE THE TELEPORTER.")


## M111b: VSYNC.SYS is a mid-run boss (Tuning.card_stages 5; test_m111b). With the run cut at THE
## RASTER it still ends it as v1.0, its screen off.
func test_with_the_run_cut_at_the_raster_vsync_ends_it_as_v1_with_its_screen_off() -> void:
	_tune("card_stages", 4)
	var v := await _vsync()
	assert_eq(v.end_look(), "vsync_off")
	_kill(v)
	assert_eq(v.card_look, "vsync_off", "the screen goes off")
	await wait_physics_frames(2)
	var gone := game.world.get_node_or_null(^"BossDeath") as BossDeath
	assert_not_null(gone)
	assert_true(gone.eject, "the last boss ejects")
	assert_true(game.shipped)
	assert_eq(game.perch.line, "PATCHED. ...SHIP IT.")
	assert_eq(game.reward, "", "no module offer")
	assert_true(game.core.is_empty(), "no core")
	for i in int((BossDeath.EJECT_TIME + 0.5) * 60.0):
		if game.ended != &"":
			break
		await wait_frames(1)   # the end pauses the tree: count frames, not seconds
	assert_eq(game.ended, &"clean", "the run ends")
	assert_eq(String(game.end_rows()[0]), "VSYNC.SYS PATCHED", "the end names the last boss")


func test_the_minimap_lights_the_fifth_stage_pip_in_stage_4() -> void:
	assert_eq(KitProps.STAGE_PIPS, 7, "M112b: seven pips (STAGE 1-7)")
	assert_eq(CardGame.shown_stage(Tuning.card_stages), 7, "M112b: the run shows 7 stages")
	await _boot(7, 4)
	assert_eq(game.stage_no, 4)
	# The minimap's pips: the 5th lights in stage 4 only, and it clears the key's slot.
	var gold := KitArt.c("gold", 3)
	for grid: Vector2i in [Vector2i(4, 3), Vector2i(5, 3), Vector2i(5, 4)]:
		var sz := KitProps.minimap_size(grid.x, grid.y)
		var at4 := KitProps.minimap(grid.x, grid.y, [], [], [], -1, [], 4)
		var at3 := KitProps.minimap(grid.x, grid.y, [], [], [], -1, [], 3)
		var fifth := Vector2i(6 + 4 * KitProps.PIP_PITCH + 1, sz.y - 7)   # M111b: a pip every PIP_PITCH px
		assert_eq(at4.at(fifth.x, fifth.y).to_html(), gold.to_html(), "stage 5's pip is lit in THE RASTER")
		assert_ne(at3.at(fifth.x, fifth.y).to_html(), gold.to_html(), "and dark in THE KERNEL")
		assert_lt(5 + KitProps.STAGE_PIPS * KitProps.PIP_PITCH, sz.x - 15, "the pips stop before the key's slot")
	assert_eq(KitStage.boss_title(3), "ROOT")
	assert_eq(KitStage.boss_title(2), "DEFRAG.EXE")
