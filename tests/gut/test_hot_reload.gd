extends GutTest
## M69a (PLAN 0.14.1 item 3, 0.14.2): Survival's hot reload. When the revolver's cylinder empties a
## sweep runs over its reload with a gold zone (a fixed tick window, no RNG). The reload action in
## the gold: a perfect reload (instant, the next two shots hot: a small blast). Outside it: a jam
## (+0.45 s). No press: today's plain 1.2 s. Firing while empty does nothing. It is a path basic
## (`hot_reload`) the genre show adds at the first empty cylinder: absent before, absent on the other
## paths. The dock counts perfect / missed; every look draws the sweep (Pixel, Minimal, Splat, FLAT).
## Hosts here are tool hosts on an inert save (never live, no window change).

const Fixtures := preload("res://tests/gut/fixtures.gd")
const RailState := preload("res://ui/rail/rail_state.gd")
const AmmoWidget := preload("res://paths/survival/ammo_widget.gd")
const S8 := &"s2_02_day_one"
const SHOW := &"s1_genre_show"
const TEST_LOG := "user://m69a_test/t.jsonl"

var _was: ArtSkin
var host: GameHost
var game: Main
var runner: PathRunner
var shots: Array = []


func before_each() -> void:
	_was = Skins.current
	Telemetry.log_path = TEST_LOG
	shots.clear()


func after_each() -> void:
	if EventBus.projectile_fired.is_connected(_on_shot):
		EventBus.projectile_fired.disconnect(_on_shot)
	if host != null and is_instance_valid(host):
		host.queue_free()
	if game != null and is_instance_valid(game) and game.get_parent() == self:
		game.queue_free()
	host = null
	game = null
	await wait_physics_frames(3)
	assert_false(FileAccess.file_exists(TEST_LOG), "no telemetry written")
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	Skins.disabled = false
	Skins.use(_was)
	Skins.reset_reveal(false)
	Main.carried_lines.clear()
	Main.clear_start()
	RunState.invincible = false
	RunState.clear_pauses()
	RunState.session = null
	CampaignDB.active = false
	CampaignDB.jumped = false
	SaveGame.go_inert()
	Main.next_seed = -1
	RunState.reset(0)
	RunState.world = null


func _on_shot(p: Node) -> void:
	shots.append(p)


func _engine_note() -> void:
	for e in get_errors():
		if e.contains_text("Camera2D overridden to physics process mode"):
			e.handled = true


## S8 on `path` in a tool host, seeded, an input that does nothing. The hot reload is NOT live:
## S8 never adds it (`hot` adds the basic as the show does).
func _hosted(path := &"path_survival", hot := true) -> void:
	SaveGame.go_inert()
	Skins.use(null)
	Main.next_seed = 3
	assert_true(CampaignDB.answer_fork(&"fork_path", path))
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(S8))
	game = load("res://main.tscn").instantiate()
	host = GameHost.host_for_tools(game)
	add_child(host)
	if game.stage_card != null:
		game.stage_card.skip()
	await wait_physics_frames(2)
	RunState.invincible = true
	host.skip_handoff()
	game.spawner.enabled = false
	for e in get_tree().get_nodes_in_group(&"enemy"):
		e.queue_free()
	game.player.set_input(Fixtures.ScriptedInput.new())
	runner = game.path_runner
	if hot:
		RunState.add_basic(&"hot_reload")
	await wait_physics_frames(2)
	if not EventBus.projectile_fired.is_connected(_on_shot):
		EventBus.projectile_fired.connect(_on_shot)


func _lo() -> Loadout:
	return runner.loadout()


## Empties the revolver in hand (six shots, cooldowns skipped): the reload starts at tick 0.
func _empty() -> Weapon:
	var lo := _lo()
	var w := lo.current()
	assert_eq(w.def.id, &"revolver")
	w.mag_left = 1
	w.ready_in = 0.0
	assert_true(lo.try_fire(Vector2.RIGHT))
	assert_true(w.reloading())
	assert_eq(w.reload_ticks, 0)
	return w


## The reload as if it had run `n` ticks (its clock and its time left moved together; the frames
## a test awaits after this keep running it for real).
func _to_tick(w: Weapon, n: int) -> void:
	assert_true(w.reloading())
	w.reload_ticks = n
	w.reload_left = w.reload_total - n / 60.0


# --- The sim --------------------------------------------------------------------------------------

func test_the_gold_zone_is_a_fixed_tick_window_from_tuning() -> void:
	assert_eq([Tuning.hot_reload_gold_at_s, Tuning.hot_reload_gold_s, Tuning.hot_reload_jam_s, Tuning.hot_rounds],
			[0.5, 0.2, 0.45, 2])
	assert_eq([HotReload.gold_from(), HotReload.gold_to()], [30, 42], "ticks 30-41 of the reload, at 60 ticks a second")
	var w := Weapon.new(WeaponDB.get_weapon(&"revolver"), 1)
	assert_false(HotReload.in_gold(w), "not reloading")
	w.mag_left = 1
	w.spend_round()
	for t in [0, 29, 42, 60]:
		w.reload_ticks = t
		assert_false(HotReload.in_gold(w), "tick %d" % t)
	for t in [30, 35, 41]:
		w.reload_ticks = t
		assert_true(HotReload.in_gold(w), "tick %d" % t)


func test_r_in_the_gold_is_instant_with_two_hot_rounds() -> void:
	await _hosted()
	var lo := _lo()
	assert_true(lo.hot_reload, "added (as the show does)")
	var w := _empty()
	_to_tick(w, HotReload.gold_from() + 3)
	assert_true(HotReload.in_gold(w))
	assert_eq(lo.press_reload(), &"perfect")
	assert_false(w.reloading(), "instant")
	assert_eq([w.mag_left, w.hot_left, lo.perfect_reloads, lo.missed_reloads], [6, 2, 1, 0])
	assert_eq(lo.press_reload(), &"", "one press a reload")
	shots.clear()
	for i in 3:
		w.ready_in = 0.0
		assert_true(lo.try_fire(Vector2.RIGHT), "shot %d" % (i + 1))
	assert_eq(shots.size(), 3)
	for i in 2:
		assert_true(bool(shots[i].get(&"hot")), "shot %d is hot" % (i + 1))
		assert_almost_eq(float(shots[i].blast_radius), Tuning.hot_round_blast_tiles * Tuning.TILE, 0.01, "a small blast")
		assert_almost_eq(float(shots[i].damage), float(w.value(&"damage")) * Tuning.hot_round_damage_mult, 0.001)
	assert_false(bool(shots[2].get(&"hot")), "the third is a plain round")
	assert_eq(float(shots[2].blast_radius), 0.0)
	assert_eq([w.hot_left, w.mag_left], [0, 3])
	var ev := RunState.run_log.filter(func(e: Dictionary) -> bool: return e.event == &"hot_reload")
	assert_eq(ev.size(), 1)
	assert_eq([ev[0].perfect, ev[0].tick], [true, HotReload.gold_from() + 3])


func test_a_hot_round_blows_where_it_lands() -> void:
	await _hosted()
	var lo := _lo()
	var w := _empty()
	_to_tick(w, HotReload.gold_from())
	assert_eq(lo.press_reload(), &"perfect")
	var blasts: Array = []
	var on_blast := func(pos: Vector2, r: float) -> void: blasts.append([pos, r])
	EventBus.explosion.connect(on_blast)
	w.ready_in = 0.0
	assert_true(lo.try_fire(Vector2.RIGHT))
	for f in 120:
		if not blasts.is_empty():
			break
		await wait_physics_frames(1)
	EventBus.explosion.disconnect(on_blast)
	assert_eq(blasts.size(), 1, "the hot round blew (on the wall or a body)")
	assert_almost_eq(float(blasts[0][1]), Tuning.hot_round_blast_tiles * Tuning.TILE, 0.01, "a small blast")


func test_r_outside_the_gold_jams_the_reload_045_s() -> void:
	await _hosted()
	var lo := _lo()
	var w := _empty()
	_to_tick(w, 10)
	var left := w.reload_left
	assert_eq(lo.press_reload(), &"jam")
	assert_almost_eq(w.reload_left, left + 0.45, 0.001, "+0.45 s")
	assert_eq([lo.perfect_reloads, lo.missed_reloads, w.hot_left], [0, 1, 0])
	_to_tick(w, HotReload.gold_from() + 2)
	assert_eq(lo.press_reload(), &"", "one press a reload: the gold is gone after a jam")
	# 1.2 + 0.45 s in all.
	_to_tick(w, roundi(1.6 * 60))
	assert_true(w.reloading(), "1.6 s: still jammed")
	for f in 10:
		await wait_physics_frames(1)
	assert_false(w.reloading())
	assert_eq([w.mag_left, w.hot_left], [6, 0], "full, nothing hot")
	var late := _empty()
	_to_tick(late, HotReload.gold_to())
	assert_eq(lo.press_reload(), &"jam", "after the gold: a jam too")
	assert_eq(lo.missed_reloads, 2)


func test_no_press_is_todays_plain_reload() -> void:
	await _hosted()
	var lo := _lo()
	var w := _empty()
	assert_almost_eq(w.reload_left, 1.2, 0.001)
	_to_tick(w, roundi(1.1 * 60))
	assert_true(w.reloading())
	for f in 8:
		await wait_physics_frames(1)
	assert_eq([w.mag_left, w.reloading(), w.hot_left, w.reload_ticks], [6, false, 0, -1], "1.2 s: six plain rounds")
	assert_eq([lo.perfect_reloads, lo.missed_reloads], [0, 0])


func test_firing_while_empty_does_nothing_and_r_off_a_reload_does_nothing() -> void:
	await _hosted()
	var lo := _lo()
	var w := lo.current()
	assert_eq(lo.press_reload(), &"", "a full cylinder: nothing")
	assert_eq([w.mag_left, w.hot_left], [6, 0])
	w = _empty()
	shots.clear()
	for i in 5:
		w.ready_in = 0.0
		assert_false(lo.try_fire(Vector2.RIGHT), "empty: no shot")
		await wait_physics_frames(1)
	assert_eq(shots.size(), 0)
	assert_eq([w.reload_try, lo.perfect_reloads, lo.missed_reloads], [&"", 0, 0], "firing is not a press")
	# A found gun in hand: R does nothing (the revolver reloads in the pocket).
	assert_true(lo.give(&"shotgun"))
	assert_eq(lo.press_reload(), &"")
	assert_eq(lo.missed_reloads, 0)


func test_the_reload_key_reaches_the_loadout_through_the_input() -> void:
	assert_true(InputMap.has_action(&"reload"))
	assert_true(&"reload" in InputSetup.ACTIONS)
	var keys := InputMap.action_get_events(&"reload").filter(func(e: InputEvent) -> bool: return e is InputEventKey)
	assert_eq((keys[0] as InputEventKey).physical_keycode, KEY_R)
	assert_true(InputMap.action_get_events(&"reload").any(func(e: InputEvent) -> bool: return e is InputEventJoypadButton))
	for other: StringName in InputSetup.ACTIONS:
		if other == &"reload":
			continue
		for e in InputMap.action_get_events(other):
			assert_false(e is InputEventKey and (e as InputEventKey).physical_keycode == KEY_R, "R is %s's too" % other)
	await _hosted()
	var w := _empty()
	_to_tick(w, HotReload.gold_from() + 1)
	var input: PlayerInput = game.player.input
	input.reload_pressed = true
	await wait_physics_frames(1)
	input.reload_pressed = false
	assert_eq([w.reload_try, w.hot_left], [&"perfect", 2], "the player pressed it")


# --- Nothing on by default ------------------------------------------------------------------------

func test_absent_until_added_and_never_on_the_other_paths() -> void:
	await _hosted(&"path_survival", false)
	var lo := _lo()
	assert_false(lo.hot_reload, "S8 never adds it")
	var w := _empty()
	_to_tick(w, HotReload.gold_from() + 2)
	assert_eq(lo.press_reload(), &"", "not live: R does nothing")
	assert_false(HotReload.sweep(lo).on, "no sweep drawn")
	assert_false(AmmoWidget.line_for(lo).contains("perfect"), "no count")
	RunState.add_basic(&"hot_reload")
	await wait_physics_frames(1)
	assert_true(lo.hot_reload, "added live: on mid-reload")
	assert_true(HotReload.sweep(lo).on)
	assert_eq(lo.press_reload(), &"perfect")
	assert_true(&"hot_reload" in PathDB.get_def(&"survival").basics)
	for p: StringName in [&"arsenal", &"auto"]:
		assert_false(&"hot_reload" in PathDB.get_def(p).basics, "%s's basics" % p)


func test_the_other_paths_ignore_the_basic() -> void:
	for p: StringName in [&"path_arsenal", &"path_auto"]:
		await _hosted(p)
		assert_false(_lo().hot_reload, "%s: never live" % p)
		assert_eq(_lo().press_reload(), &"")
		host.queue_free()
		host = null
		await wait_physics_frames(3)
		CampaignDB.active = false
		CampaignDB.jumped = false
		SaveGame.go_inert()
		RunState.reset(0)


func test_only_the_show_adds_it_on_survival_at_the_first_empty_cylinder() -> void:
	var show := CampaignDB.get_session(SHOW)
	assert_eq(show.problems(), [] as Array[String])
	var adds: Array[String] = []
	for c in show.cue_list():
		if c.action == &"add" and c.target == &"hot_reload":
			adds.append(c.source)
	assert_eq(adds, ["answer:path_survival reload 1: add hot_reload"] as Array[String])
	var says := Array(show.cues).filter(func(s: String) -> bool: return s.begins_with("answer:path_survival reload 1 [laser]: say"))
	assert_eq(says.size(), 1)
	assert_string_contains(says[0], "{key:reload} in the gold")
	assert_true(Array(show.cues).has("answer:path_survival perfect 1: say proud: perfect. those next two rounds are hot."))
	for i in CampaignDB.size():
		var s := CampaignDB.session(i)
		if s.id == SHOW or s.tryout_slot > 0:   # M64.9: a tryout plays the show's own cues
			continue
		assert_false(&"hot_reload" in s.basics, "%s lists it" % s.id)
		for c in s.cue_list():
			assert_false(c.action == &"add" and c.target == &"hot_reload", "%s adds it" % s.id)
	assert_true(Cue.parse("perfect 1: say a.").due({"perfect": 1}))
	assert_false(Cue.parse("perfect 2: say a.").due({"perfect": 1}))


## The real show on Survival: no hot reload until the first empty cylinder; then the tip, the basic.
func test_the_show_teaches_it_live_at_the_first_empty_cylinder() -> void:
	SaveGame.go_inert()
	assert_true(CampaignDB.answer_fork(&"fork_path", &"path_survival"))
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(SHOW))
	Main.next_seed = 11
	game = load("res://main.tscn").instantiate()
	add_child(game)
	if game.stage_card != null:
		game.stage_card.skip()
	await wait_physics_frames(3)
	RunState.invincible = true
	game.player.set_input(Fixtures.ScriptedInput.new())
	runner = game.path_runner
	var sr := game.session_runner
	for f in 2400:
		if game.flow_asks.is_open():
			game.flow_asks.answer(0)
		if sr.free_play:
			break
		await wait_physics_frames(1)
	var lo := _lo()
	assert_false(lo.hot_reload, "not before the first empty cylinder")
	var w := _empty()
	var tip := "empty. it reloads by itself. or hit %s in the gold: instant." % InputSetup.key_label(&"reload")
	for f in 600:
		if lo.hot_reload and sr.said.has(tip):
			break
		await wait_physics_frames(1)
	assert_true(lo.hot_reload, "the show added it")
	assert_true(sr.said.has(tip), "the AI says it")
	assert_true(w.reloading() or w.mag_left == 6)


# --- Replays --------------------------------------------------------------------------------------

func test_it_draws_no_rng_and_a_seed_replays() -> void:
	var runs: Array = []
	for k in 2:
		await _hosted()
		var lo := _lo()
		var before := [RunState.gameplay_rng.state, RunState.loot_rng.state, RunState.pick_rng.state, RunState.director_rng.state]
		var w := _empty()
		_to_tick(w, HotReload.gold_from() + 4)
		lo.press_reload()
		var w2 := _empty()
		_to_tick(w2, 12)
		lo.press_reload()
		var after := [RunState.gameplay_rng.state, RunState.loot_rng.state, RunState.pick_rng.state, RunState.director_rng.state]
		assert_eq(after, before, "no stream moved")
		runs.append(RunState.run_log.filter(func(e: Dictionary) -> bool: return e.event == &"hot_reload").map(
				func(e: Dictionary) -> Array: return [e.perfect, e.tick]))
		host.queue_free()
		host = null
		await wait_physics_frames(3)
		CampaignDB.active = false
		CampaignDB.jumped = false
		SaveGame.go_inert()
		RunState.reset(0)
	assert_eq(runs[0], [[true, 34], [false, 12]])
	assert_eq(runs[1], runs[0], "the same presses, the same result")


func test_the_bot_presses_into_the_gold_three_reloads_in_four() -> void:
	await _hosted()
	var lo := _lo()
	var bot := BotInput.new()
	game.player.set_input(bot)
	await wait_physics_frames(1)
	for i in 4:
		var w := _empty()
		for f in 160:
			if not w.reloading():
				break
			await wait_physics_frames(1)
		assert_false(w.reloading(), "reload %d done" % (i + 1))
	assert_eq([lo.perfect_reloads, lo.missed_reloads], [3, 1], "a set perfect rate: 3 in 4 (a bot number)")


# --- The looks and the dock -----------------------------------------------------------------------

func test_the_dock_counts_perfect_and_missed() -> void:
	await _hosted()
	var lo := _lo()
	var d := RailState._ammo(runner, lo)
	assert_true(d.sweep.live)
	assert_eq([d.sweep.perfect, d.sweep.missed], [0, 0])
	var w := _empty()
	_to_tick(w, HotReload.gold_from())
	lo.press_reload()
	w = _empty()
	_to_tick(w, 3)
	lo.press_reload()
	d = RailState._ammo(runner, lo)
	assert_eq([d.sweep.perfect, d.sweep.missed], [1, 1])
	assert_string_contains(AmmoWidget.line_for(lo), "in the gold 1 · miss 1", "FLAT: the corner's line")
	Skins.use(Skins.pixel())
	_engine_note()
	assert_true(host.rail is CabinetFrame)
	var cab := host.rail as CabinetFrame
	host.relayout(Vector2(1600, 900))
	await wait_process_frames(2)
	cab.refresh()
	var row := cab.survival_dock.pickups()
	var tile: Array = row.filter(func(p: Dictionary) -> bool: return p.slot == &"reload")
	assert_eq(tile.size(), 1, "the RELOAD tile")
	assert_eq([tile[0].label, tile[0].n, tile[0].value, tile[0].low], ["GOLD", 1, "MISS 1", true])
	var rs: Dictionary = cab.survival_dock.tile_rects()
	assert_false((rs[&"reload"] as Rect2).intersects(rs[&"crates"]))
	cab.survival_dock.queue_redraw()
	await wait_process_frames(2)


func test_every_look_draws_the_sweep_over_the_player() -> void:
	await _hosted()
	var lo := _lo()
	var w := _empty()
	_to_tick(w, 20)
	# FLAT: the text bar over the head.
	var flat: Node2D = game.player.get_node_or_null(^"AmmoOverhead")
	var t: Array = flat.call(&"sweep_text")
	assert_eq(String(t[0]).length(), 14)
	assert_true(String(t[0]).contains("=") and String(t[0]).contains("|"), "the gold zone and the cursor: %s" % t[0])
	for skin: ArtSkin in [Skins.pixel(), Skins.minimal(), Skins.splat()]:
		Skins.use(skin)
		_engine_note()
		assert_true(host.rail is CabinetFrame)
		var cab := host.rail as CabinetFrame
		host.relayout(Vector2(1600, 900))
		await wait_process_frames(2)
		cab.refresh()
		var s: Dictionary = cab.player_hud.sweep()
		assert_true(s.on, "%s: the sweep rides the player" % skin.name)
		assert_almost_eq(float(s.from), 30.0 / 72.0, 0.001)
		assert_almost_eq(float(s.to), 42.0 / 72.0, 0.001)
		assert_gt(float(s.at), 0.0)
		var r: Rect2i = cab.player_hud.sweep_rect()
		assert_false(r.intersects(cab.player_hud.rounds_rect()), "clear of the rounds")
		assert_false(r.intersects(cab.player_hud.ring_rect()), "clear of the dash ring")
		cab.player_hud.queue_redraw()
		cab.survival_dock.queue_redraw()
		assert_eq(cab.survival_dock.hint()[0].t, "%s in the gold:" % InputSetup.key_label(&"reload"))
		await wait_process_frames(2)
	_to_tick(w, 10)
	lo.press_reload()
	assert_eq(w.reload_try, &"jam")
	assert_eq(HotReload.sweep(lo).try, &"jam", "a jam shows")
	assert_true(String(flat.call(&"sweep_text")[0]).contains("x"))
	for f in 120:
		if not w.reloading():
			break
		await wait_physics_frames(1)
	assert_false(HotReload.sweep(lo).on, "the sweep goes with the reload")


func test_hot_rounds_show_in_the_rounds() -> void:
	await _hosted()
	var lo := _lo()
	var w := _empty()
	_to_tick(w, HotReload.gold_from())
	lo.press_reload()
	var flat: Node2D = game.player.get_node_or_null(^"AmmoOverhead")
	assert_eq(flat.call(&"readout")[0], "6 hot 2", "FLAT")
	Skins.use(Skins.pixel())
	_engine_note()
	var cab := host.rail as CabinetFrame
	host.relayout(Vector2(1600, 900))
	await wait_process_frames(2)
	cab.refresh()
	var r: Dictionary = cab.player_hud.rounds()
	assert_eq([r.lit, r.hot], [6, 2], "the last two lit pips are hot")
	w.ready_in = 0.0
	lo.try_fire(Vector2.RIGHT)
	cab.refresh()
	assert_eq([cab.player_hud.rounds().lit, cab.player_hud.rounds().hot], [5, 1])
