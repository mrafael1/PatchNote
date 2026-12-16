extends GutTest
## M138 (owner approved mockup v46 2026-12-15): the QUANTIZE legendary (Timer + Clock + Infinite ammo,
## card-wide). A fight room snaps to its tiles on the CLOCK's first tick: one step a beat inside the
## window (a MISS off it), the gun fires by itself on each tick, the enemies step on telegraphed
## patterns, the combo multiplies the shot, Timer's par counts in beats. Every test here fails on the
## M137.2 tree (no CardCombos.QUANTIZE, no CardQuantize, no CardGame.quantize, no RunState.CLOCK_HOLDS).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m138_check/runs.jsonl"
const IDS: Array[String] = ["timer", "clock", "infinite_ammo"]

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
	HumanInput.turn_hold = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


## A run (stage 1, seed 7), the start room's foes gone; `ids` slotted in bays 0.. (the showcase counts
## as shown).
func _boot(ids: Array[String] = IDS) -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = 7
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true
	game.legend_show.manual = true
	game.legends_shown[CardCombos.QUANTIZE] = true
	for i in ids.size():
		assert_true(game.card.slot_in(ids[i], i), "slot %s" % ids[i])
	await wait_physics_frames(2)
	for e in _foes():
		_kill(e)
	await wait_physics_frames(4)


func _foes() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


func _kill(e: Node) -> void:
	var h := Component.find(e, Health) as Health
	if h != null and not h.dead:
		h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position, &"test"))


func _room_of(kind: String, n := 2) -> int:
	for r: StageRoom in game.stage.rooms:
		if r.kind != kind or r.index == game.current or r.cleared:
			continue
		if kind == StageRoom.NORMAL and r.spawns.filter(func(s: Array) -> bool: return String(s[0]) in CardFoes.IDS).size() < n:
			continue
		return r.index
	return -1


## Walks into a normal fight room and waits for the snap (at most `frames`). True when it snapped.
func _snap(frames := 90) -> bool:
	game.enter_room(_room_of(StageRoom.NORMAL), "w")
	for i in frames:
		await wait_physics_frames(1)
		if game.quantize.snapped:
			return true
	return false


## Snapped, then one enemy kept (huge HP: the gun never ends the fight), the others gone, the clock held
## at the snap's tick (test_t), the pointer up into the wall (the gun misses everything).
func _arena() -> Dictionary:
	assert_true(await _snap(), "the room snapped")
	var q := game.quantize
	var keep: Node = (q.foes[0] as Dictionary)["node"]
	(Component.find(keep, Health) as Health).base_max_hp = 99999.0
	for e in _foes():
		if e != keep:
			_kill(e)
	q.test_t = q.ticked * CardQuantize.period()
	await wait_physics_frames(3)
	q._adopt()
	q.pointer = game.player.global_position + Vector2(0, -2000)
	assert_eq(q.foes.size(), 1, "one enemy on the grid")
	return q.foes[0]


## Puts the player and enemy `f` on tiles, `f` playing `pat` (phase `ph`).
func _put(f: Dictionary, me: Vector2i, at: Vector2i, pat: String, ph := 0) -> void:
	var q := game.quantize
	q.tile = me
	q._place(game.player, me)
	q._move(f, at)
	f["pat"] = pat
	f["ph"] = ph
	f["st"] = "walk"
	f["dizzy"] = 0
	f["cdir"] = Vector2i.ZERO
	q._plan_all(q.ticked + 1)


## Runs the grid to beat `n`'s window closing (tick n, then its resolve).
func _beat(n: int) -> void:
	var q := game.quantize
	q.test_t = n * CardQuantize.period() + CardQuantize.window() + 0.001
	q.advance_to(q.test_t)


## Steps `d` right on beat `n`, then runs its window closing. Polish 2026-12-15 (owner): only a beat
## you acted on fires the gun, so the gun tests act on each beat they want a shot from.
func _act_beat(n: int, d := Vector2i(1, 0)) -> void:
	var q := game.quantize
	assert_ne(q.step(d, n * CardQuantize.period()), "miss", "the step is on beat %d" % n)
	_beat(n)


# --- 1. the combo -----------------------------------------------------------------------------

func test_quantize_is_a_card_wide_legendary_of_timer_clock_and_infinite_ammo() -> void:
	var n := CardCombos.QUANTIZE
	assert_eq(CardCombos.members(n), ["timer", "clock", "infinite_ammo"])
	assert_true(CardCombos.legendary(n))
	assert_true(n in CardCombos.ANYWHERE)
	assert_false(CardCombos.snaps(n), "card-wide, no run")
	assert_true(n in CardCombos.formed(["infinite_ammo", "gold", "timer", "clock"]), "anywhere on the card")
	assert_true(n in CardCombos.formed(["clock", "", "timer", "", "infinite_ammo"]), "bays apart")
	assert_false(n in CardCombos.formed(["clock", "", "timer", ""]), "needs every chip")
	assert_true(String(CardCombos.DESC[n]).length() <= 22)
	assert_eq(CardCombos.legend_lines(n), ["THE FIGHT SNAPS TO THE GRID", "ONE TILE PER BEAT. THE GUN KEEPS TIME."] as Array[String])
	assert_eq(CardCombos.source(n), "clock")
	assert_true(KitRoute.GLYPHS.has(n), "a glyph for its chip and CODEX cell")
	# It cannot share a card with STRATEGY MODE: six different modules, five bays at most.
	var both: Array = (CardCombos.members(n) + CardCombos.members(CardCombos.STRATEGY_MODE))
	assert_eq(both.size(), 6)
	assert_eq(both.filter(func(m: String) -> bool: return both.count(m) > 1).size(), 0)


func test_run_clock_goes_on_under_quantize_hold_alone() -> void:
	RunState.set_pause(CardQuantize.PAUSE, true)
	var t0 := RunState.game_time
	await wait_physics_frames(6)
	assert_gt(RunState.game_time, t0 + 0.05, "the beat's clock runs while the world is held")
	RunState.set_pause(RunState.MENU, true)
	var t1 := RunState.game_time
	await wait_physics_frames(6)
	assert_almost_eq(RunState.game_time, t1, 0.0001, "the pause menu stops it as before")
	RunState.clear_pauses()


# --- 2. the snap ------------------------------------------------------------------------------

func test_a_fight_room_snaps_on_its_first_tick_and_every_body_stands_on_a_tile() -> void:
	await _boot()
	assert_true(game.quantize.on())
	assert_false(game.quantize.snapped, "the cleared start room never snaps")
	assert_true(await _snap(), "the fight room snapped")
	var q := game.quantize
	assert_true(RunState.is_paused_for(CardQuantize.PAUSE), "the world is held")
	assert_eq(fposmod(q.snap_beat * CardQuantize.period(), CardQuantize.period()), 0.0)
	assert_true(RunState.game_time >= q.snap_beat * CardQuantize.period() - 0.0001, "on the tick, not before")
	assert_eq(game.player.global_position, CardQuantize.center(q.tile))
	assert_gt(q.foes.size(), 0)
	var seen := {}
	for f: Dictionary in q.foes:
		assert_eq((f["node"] as Node2D).global_position, CardQuantize.center(Vector2i(f["tile"])))
		assert_true(q.walkable(Vector2i(f["tile"])))
		assert_false(seen.has(f["tile"]), "one body a tile")
		seen[f["tile"]] = true
	assert_false(seen.has(q.tile), "never on your tile")
	assert_eq(game.quantize_views.size(), 3)


func test_no_snap_without_quantize_nor_in_a_boss_room() -> void:
	await _boot(["timer", "clock"] as Array[String])
	assert_false(game.quantize.on())
	game.enter_room(_room_of(StageRoom.NORMAL), "w")
	await wait_physics_frames(80)
	assert_false(game.quantize.snapped)
	assert_eq(game.quantize.snaps, 0)
	assert_false(RunState.is_paused_for(CardQuantize.PAUSE))
	assert_true(game.quantize_views.is_empty(), "no node in a run without it")
	game.free()
	game = null
	RunState.clear_pauses()
	await _boot()
	var boss := _room_of(StageRoom.BOSS)
	assert_gt(boss, -1)
	game.enter_room(boss, "w")
	await wait_physics_frames(80)
	assert_false(game.quantize.snapped, "boss rooms stay real time in M138")
	assert_true(game.quantize.boss_real_time(), "the plate says so")


func test_the_room_lets_go_when_cleared_and_play_is_free_again() -> void:
	await _boot()
	assert_true(await _snap())
	for e in _foes():
		_kill(e)
	await wait_physics_frames(4)
	assert_false(game.quantize.snapped, "cleared: free movement")
	assert_false(RunState.is_paused_for(CardQuantize.PAUSE))
	assert_false(HumanInput.turn_hold)
	await wait_physics_frames(60)
	assert_false(game.quantize.snapped, "a cleared room never snaps again")


# --- 3. your step -----------------------------------------------------------------------------

func test_an_on_beat_step_moves_one_tile_an_off_beat_one_is_a_miss() -> void:
	await _boot()
	var f := await _arena()
	var q := game.quantize
	var p := CardQuantize.period()
	var me := Vector2i(8, 8)
	_put(f, me, Vector2i(20, 12), CardQuantize.CHASE, 1)
	var n := q.ticked + 1
	q.combo = 5
	assert_eq(q.step(Vector2i(1, 0), n * p - 0.1), "step", "0.1 s early: on the beat")
	assert_eq(q.tile, me + Vector2i(1, 0), "exactly one tile")
	assert_eq(game.player.global_position, CardQuantize.center(me + Vector2i(1, 0)))
	assert_eq(q.combo, 6)
	assert_eq(q.step(Vector2i(1, 0), n * p + 0.05), "used", "one action a window")
	assert_eq(q.tile, me + Vector2i(1, 0))
	assert_eq(q.step(Vector2i(0, 1), (n + 1) * p - 0.2), "miss", "0.2 s off: a MISS")
	assert_eq(q.tile, me + Vector2i(1, 0), "a miss does not step")
	assert_eq(q.combo, 0, "a miss resets the combo")
	assert_eq(q.stumble, n + 1)
	assert_eq(q.step(Vector2i(0, 1), (n + 1) * p), "used", "the missed beat takes nothing more")


func test_a_wall_or_a_body_is_a_bump_not_a_miss() -> void:
	await _boot()
	var f := await _arena()
	var q := game.quantize
	var p := CardQuantize.period()
	var me := Vector2i(1, 8)
	assert_true(q.walkable(me))
	assert_false(q.walkable(Vector2i(0, 8)))
	_put(f, me, Vector2i(2, 8), CardQuantize.CHASE, 1)
	var n := q.ticked + 1
	assert_eq(q.step(Vector2i(-1, 0), n * p), "bump", "the wall")
	assert_eq(q.step(Vector2i(1, 0), (n + 1) * p), "bump", "the enemy's tile")
	assert_eq(q.tile, me)
	assert_eq(q.misses, 0)
	assert_eq(q.combo, 2, "a bump is an action on the beat")


# --- 4. the gun ---------------------------------------------------------------------------------

func test_the_gun_fires_once_a_tick_and_not_on_a_missed_beat() -> void:
	await _boot()
	var f := await _arena()
	var q := game.quantize
	var p := CardQuantize.period()
	_put(f, Vector2i(6, 6), Vector2i(20, 12), CardQuantize.CHASE)
	var n := q.ticked + 1
	var shots0 := q.auto_shots
	_act_beat(n)
	assert_eq(q.auto_shots, shots0 + 1, "one shot on the tick")
	_act_beat(n + 1)
	assert_eq(q.auto_shots, shots0 + 2)
	assert_eq(q.step(Vector2i(1, 0), (n + 2) * p - 0.3), "miss")
	assert_eq(q.step(Vector2i(1, 0), (n + 2) * p), "used", "the missed beat takes no action")
	_beat(n + 2)
	assert_eq(q.auto_shots, shots0 + 2, "the missed beat's shot is skipped")
	assert_false((n + 2) in q.shot_beats)
	_act_beat(n + 3)
	assert_eq(q.auto_shots, shots0 + 3, "the next beat fires again")
	_beat(n + 4)
	assert_eq(q.auto_shots, shots0 + 3, "a beat with no action fires nothing (polish 2026-12-15)")


func test_the_beats_shot_lands_at_once_on_the_enemy_in_its_line() -> void:
	await _boot()
	var f := await _arena()
	var q := game.quantize
	_put(f, Vector2i(5, 8), Vector2i(12, 8), CardQuantize.CHASE, 1)
	q.pointer = CardQuantize.center(Vector2i(12, 8))
	var h := Component.find(f["node"], Health) as Health
	var hp0 := h.hp()
	_act_beat(q.ticked + 1)   # a step right: still in the enemy's line
	await wait_physics_frames(2)   # CardGame's tick lands the beat's shots
	assert_lt(h.hp(), hp0, "the shot hit the enemy on the tick, the world still held")
	assert_true(RunState.is_paused_for(CardQuantize.PAUSE))


func test_the_combo_multiplies_the_shot_x2_from_4_and_x3_from_8() -> void:
	assert_eq(CardQuantize.mult_of(0), 1)
	assert_eq(CardQuantize.mult_of(3), 1)
	assert_eq(CardQuantize.mult_of(4), 2)
	assert_eq(CardQuantize.mult_of(7), 2)
	assert_eq(CardQuantize.mult_of(8), 3)
	await _boot()
	var f := await _arena()
	var q := game.quantize
	_put(f, Vector2i(6, 6), Vector2i(20, 12), CardQuantize.CHASE)
	var dmg: Array[float] = []
	var grab := func(s: Node) -> void:
		if StringName(s.get(&"faction")) == &"player":
			dmg.append(float(s.get(&"damage")))
	EventBus.projectile_fired.connect(grab, CONNECT_DEFERRED)
	var n := q.ticked + 1
	for c: int in [0, 4, 8]:
		assert_ne(q.step(Vector2i(1, 0), n * CardQuantize.period()), "miss")   # only an acted beat fires
		q.combo = c   # after the step (it counts one)
		_beat(n)
		n += 1
		await wait_physics_frames(1)
	EventBus.projectile_fired.disconnect(grab)
	assert_eq(dmg.size(), 3)
	assert_almost_eq(dmg[1], dmg[0] * 2.0, 0.001, "x2")
	assert_almost_eq(dmg[2], dmg[0] * 3.0, 0.001, "x3 (the Clock's x1.25 waits)")


# --- 5. the enemies -----------------------------------------------------------------------------

func test_a_chaser_steps_toward_you_every_other_beat_and_bites_on_your_tile() -> void:
	await _boot()
	var f := await _arena()
	var q := game.quantize
	var n := q.ticked + 1
	var ph := posmod(n, 2)   # it steps on beat n
	_put(f, Vector2i(6, 8), Vector2i(10, 8), CardQuantize.CHASE, ph)
	assert_eq(String(f["plan"]["k"]), "step")
	assert_eq(Vector2i(f["plan"]["at"]), Vector2i(9, 8), "its next tile, marked a beat ahead")
	_beat(n)
	assert_eq(Vector2i(f["tile"]), Vector2i(9, 8))
	assert_eq(String(f["plan"]["k"]), "idle", "every other beat")
	_beat(n + 1)
	assert_eq(Vector2i(f["tile"]), Vector2i(9, 8))
	_beat(n + 2)
	assert_eq(Vector2i(f["tile"]), Vector2i(8, 8))
	_beat(n + 3)
	_beat(n + 4)
	assert_eq(Vector2i(f["tile"]), Vector2i(7, 8))
	var hits0 := q.hits
	_beat(n + 5)
	_beat(n + 6)   # its step is onto your tile: a bite when the window closes
	assert_eq(Vector2i(f["tile"]), Vector2i(7, 8), "it never stands on you")
	assert_eq(q.hits, hits0 + 1, "the bite")


func test_a_shooter_idles_aims_fires_and_its_shot_steps_one_tile_a_beat() -> void:
	await _boot()
	var f := await _arena()
	var q := game.quantize
	var n := q.ticked + 1
	var ph := posmod(1 - n, 3)   # (n + ph) % 3 == 1: it aims on beat n
	_put(f, Vector2i(4, 8), Vector2i(12, 8), CardQuantize.SHOOT, ph)
	assert_eq(String(f["plan"]["k"]), "aim")
	assert_eq(Vector2i(f["plan"]["d"]), Vector2i(-1, 0), "down your row")
	_beat(n)
	assert_eq(String(f["plan"]["k"]), "fire")
	assert_eq(q.shots.size(), 0)
	_beat(n + 1)
	assert_eq(q.shots.size(), 1, "fired")
	assert_eq(Vector2i(q.shots[0]["at"]), Vector2i(11, 8))
	assert_eq(String(f["plan"]["k"]), "idle", "a 3-beat loop")
	assert_eq(Vector2i(f["tile"]), Vector2i(12, 8), "it stands still")
	_beat(n + 2)
	assert_eq(Vector2i(q.shots[0]["at"]), Vector2i(10, 8), "one tile a beat")
	_beat(n + 3)
	assert_eq(Vector2i(q.shots[0]["at"]), Vector2i(9, 8))
	var hits0 := q.hits
	for k in range(4, 9):
		_beat(n + k)
	assert_eq(q.hits, hits0 + 1, "it reached your tile")
	assert_eq(q.shots.filter(func(b: Dictionary) -> bool: return Vector2i(b["at"]).x <= 4).size(), 0, "the shot is spent on you")


func test_a_charger_tells_then_charges_three_tiles_a_beat_then_is_dizzy() -> void:
	await _boot()
	var f := await _arena()
	var q := game.quantize
	var n := q.ticked + 1
	_put(f, Vector2i(4, 8), Vector2i(13, 8), CardQuantize.CHARGE)
	assert_eq(String(f["plan"]["k"]), "tell", "your row: the tell, a beat ahead")
	assert_gt((f["plan"]["lane"] as Array).size(), 9, "the whole lane dotted")
	_beat(n)
	assert_eq(Vector2i(f["tile"]), Vector2i(13, 8), "the tell beat: it waits")
	assert_eq(String(f["plan"]["k"]), "charge")
	_beat(n + 1)
	assert_eq(Vector2i(f["tile"]), Vector2i(10, 8), "3 tiles")
	_beat(n + 2)
	assert_eq(Vector2i(f["tile"]), Vector2i(7, 8))
	var hits0 := q.hits
	_beat(n + 3)
	assert_eq(Vector2i(f["tile"]), Vector2i(5, 8), "it stops at you")
	assert_eq(q.hits, hits0 + 1, "the charge hit")
	assert_eq(int(f["dizzy"]), 2)
	assert_eq(String(f["plan"]["k"]), "dizzy")
	_beat(n + 4)
	_beat(n + 5)
	assert_eq(Vector2i(f["tile"]), Vector2i(5, 8), "dizzy 2 beats")
	assert_eq(int(f["dizzy"]), 0)


func test_a_charger_off_your_lines_walks_its_row() -> void:
	await _boot()
	var f := await _arena()
	var q := game.quantize
	_put(f, Vector2i(4, 4), Vector2i(14, 10), CardQuantize.CHARGE)
	assert_eq(String(f["plan"]["k"]), "step")
	_beat(q.ticked + 1)
	assert_eq(Vector2i(f["tile"]).y, 10)
	assert_eq(absi(Vector2i(f["tile"]).x - 14), 1, "one tile along its row")


func test_the_patterns_map_the_enemy_kinds() -> void:
	await _boot()
	var at := StageRoom.middle()
	var made: Array[Node] = []
	for id: String in ["beetle", "worm", "trojan", "glitch", "spy", "bomb"]:
		made.append(CardFoes.spawn(id, at, 1))
	await wait_physics_frames(2)
	var want := [CardQuantize.CHASE, CardQuantize.CHARGE, CardQuantize.CHARGE, CardQuantize.CHASE, CardQuantize.SHOOT, CardQuantize.CHASE]
	for i in made.size():
		assert_eq(CardQuantize.pattern_of(made[i]), want[i], "%d" % i)
		_kill(made[i])


# --- 6. Timer's part ----------------------------------------------------------------------------

func test_timer_par_counts_in_beats_and_pays_times_the_best_combo() -> void:
	await _boot()
	await _arena()
	var q := game.quantize
	var t := game.card.module("timer")
	assert_true(bool(t.get(&"running")), "the par clock runs")
	var left := float(t.get(&"left"))
	var par := q.par_beats()
	assert_eq(par, ceili(left / CardQuantize.period() - 0.001))
	_beat(q.ticked + 1)
	assert_almost_eq(float(t.get(&"left")), left - CardQuantize.period(), 0.0001, "one period a beat")
	assert_eq(q.par_beats(), par - 1)
	# A par beaten with a best combo of x3: Timer's pay again twice on top.
	q.best = 9
	for e in _foes():
		_kill(e)
	await wait_physics_frames(6)
	assert_eq(String(t.get(&"clock")), "won")
	var pay := int(t.get(&"last_pay"))
	assert_gt(pay, 0)
	assert_eq(q.bonus, pay * 2, "x3: two more pays")


# --- 7. no RNG, the same each time ---------------------------------------------------------------

func test_steps_and_plans_draw_no_rng_and_replay_the_same() -> void:
	await _boot()
	var f := await _arena()
	var q := game.quantize
	var runs: Array = []
	for r in 2:
		_put(f, Vector2i(5, 6), Vector2i(15, 9), CardQuantize.CHASE)
		q.combo = 0
		q.used = -100
		q.stumble = -100
		var states := [RunState.gameplay_rng.state, RunState.pick_rng.state, RunState.director_rng.state]
		var log: Array = []
		var n := q.ticked + 1
		for k in 8:
			q.step([Vector2i(1, 0), Vector2i(0, 1)][k % 2], (n + k) * CardQuantize.period() + (0.3 if k == 5 else 0.0))
			for e: Dictionary in q.foes:
				e["plan"] = q.plan(e, n + k)
			log.append([q.tile, Vector2i(f["tile"]), String(f["plan"]["k"]), q.combo])
			f["tile"] = Vector2i(f["tile"]) + (Vector2i(-1, 0) if String(f["plan"]["k"]) == "step" else Vector2i.ZERO)
		assert_eq([RunState.gameplay_rng.state, RunState.pick_rng.state, RunState.director_rng.state], states, "no draw")
		runs.append(log)
	assert_eq(runs[0], runs[1], "same inputs, same result")


# --- 8. the looks -------------------------------------------------------------------------------

func test_the_clock_widget_and_the_pointer_read_the_snapped_beat() -> void:
	await _boot()
	await _arena()
	var q := game.quantize
	var clock := game.card.module("clock")
	var p := CardQuantize.period()
	q.combo = 8
	q.test_t = (q.ticked + 1) * p - 0.12   # inside QUANTIZE's 0.15 s, outside Clock's 0.1 s
	clock.set(&"test_t", q.test_t)
	var st: Dictionary = clock.widget_state()
	assert_eq(float(st["mult"]), 3.0, "the widget's x3")
	assert_true(bool(st["on"]), "QUANTIZE's window")
	assert_true(game.pointer.beat(), "the AIM ticks violet in the window")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	assert_false(game.pointer.beat(), "never under reduce_flashing")
	clock.set(&"test_t", -1.0)
