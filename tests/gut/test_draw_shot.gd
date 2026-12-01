extends GutTest
## M69b (PLAN 0.14.1 item 1, 0.14.2): Arcade's draw shot, quick-draw you can see. While the card in
## hand fires, the holstered card charges (a ring around its slot); full, a switch makes that card's
## next shot its draw shot, a signature version per card (the laser: one beam through the room). A
## switch onto a ring that is not full is today's quick-draw only. A path basic (`draw_shot`) the
## genre show adds once the hand holds two cards: absent before, never on the other paths. Every look
## draws the ring (Pixel, Minimal, Splat; FLAT as text). Also M69b: Survival's dock reads RELOAD once.
## Hosts here are tool hosts on an inert save (never live, no window change).

const Fixtures := preload("res://tests/gut/fixtures.gd")
const RailState := preload("res://ui/rail/rail_state.gd")
const AmmoWidget := preload("res://paths/survival/ammo_widget.gd")
const S8 := &"s2_02_day_one"
const SHOW := &"s1_genre_show"
const TEST_LOG := "user://m69b_test/t.jsonl"
const TICK := 1.0 / 60.0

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
	await _drop_host()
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
	Main.next_seed = -1
	RunState.reset(0)
	RunState.world = null


func _drop_host() -> void:
	if host != null and is_instance_valid(host):
		host.queue_free()
	if game != null and is_instance_valid(game) and game.get_parent() == self:
		game.queue_free()
	host = null
	game = null
	await wait_physics_frames(3)
	CampaignDB.active = false
	CampaignDB.jumped = false
	SaveGame.go_inert()
	RunState.reset(0)


func _on_shot(p: Node) -> void:
	shots.append(p)


func _engine_note() -> void:
	for e in get_errors():
		if e.contains_text("Camera2D overridden to physics process mode"):
			e.handled = true


## S8 on `path` in a tool host, seeded, an input that does nothing, no enemies. The draw shot is NOT
## live (S8 never adds it): `live` adds the basic as the show does. Arcade: the cards basic too.
func _hosted(path := &"path_arsenal", live := true) -> void:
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
	if path == &"path_arsenal":
		RunState.add_basic(&"cards")
	if live:
		RunState.add_basic(&"draw_shot")
	await wait_physics_frames(2)
	if not EventBus.projectile_fired.is_connected(_on_shot):
		EventBus.projectile_fired.connect(_on_shot)


func _lo() -> Loadout:
	return runner.loadout()


## The hand: the pistol in hand (slot 0), `other` holstered (slot 1).
func _hand(other: StringName) -> Loadout:
	var lo := _lo()
	lo.slots = [Weapon.new(WeaponDB.get_weapon(&"pistol"), 1, lo.curve), Weapon.new(WeaponDB.get_weapon(other), 1, lo.curve)]
	lo.active = 0
	return lo


## Fires the card in hand on every physics frame for `frames` frames (its own cooldown).
func _fire_for(lo: Loadout, frames: int) -> void:
	for f in frames:
		lo.try_fire(Vector2.RIGHT)
		await wait_physics_frames(1)


# --- The sim --------------------------------------------------------------------------------------

func test_tuning_and_one_draw_shot_per_card() -> void:
	assert_eq([Tuning.draw_charge_s, Tuning.draw_shot_damage_mult], [3.0, 2.0])
	var names := {}
	for id: StringName in [&"pistol", &"shotgun", &"laser", &"launcher", &"prism", &"cluster"]:
		names[DrawShot.shape_name(id)] = id
	assert_eq(names.size(), 6, "six Arcade cards, six draw shots: %s" % [names.keys()])
	var p := DrawShot.params(Weapon.new(WeaponDB.get_weapon(&"pistol"), 1))
	assert_eq([p[&"pellets"], p[&"spread_deg"], p[&"draw_shot"]], [5, 40.0, true], "the pistol draws a fan")
	var sg := DrawShot.params(Weapon.new(WeaponDB.get_weapon(&"shotgun"), 1))
	assert_eq(sg[&"pellets"], 10, "the shotgun draws a wall (twice the pellets)")
	assert_almost_eq(float(sg[&"spread_deg"]), 28.0 * 1.6, 0.001)
	var ls := DrawShot.params(Weapon.new(WeaponDB.get_weapon(&"laser"), 1))
	assert_eq(ls[&"pierce_left"], 99, "the laser draws one beam through the whole room")
	assert_almost_eq(float(ls[&"speed"]), 1600.0 * 1.6, 0.001)
	assert_false(ls.has(&"pellets"), "one beam")
	var lc := DrawShot.params(Weapon.new(WeaponDB.get_weapon(&"launcher"), 1))
	assert_almost_eq(float(lc[&"blast_radius"]), 1.6 * Tuning.TILE * 2.0, 0.001, "the launcher draws a big shell")
	assert_eq(DrawShot.params(Weapon.new(WeaponDB.get_weapon(&"prism"), 1))[&"pellets"], 9)
	assert_eq(DrawShot.shape_name(&"minigun"), "heavy", "any other card: the default")


func test_the_holstered_card_charges_while_the_other_fires_and_only_then() -> void:
	await _hosted()
	var lo := _hand(&"laser")
	var laser := lo.slots[1]
	await wait_physics_frames(60)
	assert_eq(laser.charge, 0.0, "nothing fires: nothing charges")
	var f0 := Engine.get_physics_frames()
	await _fire_for(lo, 40)
	var ticks := Engine.get_physics_frames() - f0
	# A tick charges while the pistol is on its cooldown; the test fires once an await (two ticks), so
	# a tick a shot may idle off it (the player fires every tick).
	assert_lte(laser.charge, ticks / 60.0 + 0.0001, "never more than the ticks fired (%d)" % ticks)
	assert_gte(laser.charge, ticks * 0.85 / 60.0, "about every tick of firing charges it (%d ticks)" % ticks)
	assert_lt(laser.charge, Tuning.draw_charge_s, "not full yet")
	assert_eq(lo.slots[0].charge, 0.0, "the card in hand never charges")
	assert_almost_eq(float(DrawShot.ring(lo, 1).ring), laser.charge / 3.0, 0.001)
	assert_eq(float(DrawShot.ring(lo, 0).ring), -1.0, "no ring on the card in hand")
	var held := laser.charge
	await wait_physics_frames(90)
	assert_lte(laser.charge - held, 0.18 + 0.02, "stopped: at most the last shot's cooldown counted")
	var still := laser.charge
	await wait_physics_frames(30)
	assert_eq(laser.charge, still, "not firing: the ring holds")
	await _fire_for(lo, 240)
	assert_true(DrawShot.full(laser), "three seconds of firing: full")
	assert_eq(laser.charge, Tuning.draw_charge_s, "it stops at full")
	assert_eq(lo.rings_filled, 1)
	assert_true(DrawShot.ring(lo, 1).full)


func test_a_full_switch_fires_the_draw_shot_per_card() -> void:
	await _hosted()
	RunState.add_basic(&"quick_draw")
	await wait_physics_frames(1)
	var want := {&"pistol": [5, 1], &"shotgun": [10, 0], &"laser": [1, 99], &"launcher": [1, 0], &"prism": [9, 99],
			&"cluster": [1, 0]}
	for id: StringName in want:
		var lo := _hand(&"shotgun" if id == &"pistol" else id)
		if id == &"pistol":   # the pistol holstered, the shotgun in hand
			lo.slots.reverse()
		var w := lo.slots[1]
		assert_eq(w.def.id, id)
		w.charge = Tuning.draw_charge_s
		w.ready_in = 0.0
		assert_true(lo.select_slot(1), "%s: switch" % id)
		assert_true(lo.draw_armed, "%s: armed" % id)
		assert_true(DrawShot.ring(lo, 1).armed)
		shots.clear()
		assert_true(lo.try_fire(Vector2.RIGHT))
		assert_eq(shots.size(), int(want[id][0]), "%s: its draw shot's pellets" % id)
		var p: Node = shots[0]
		assert_true(bool(p.get(&"draw_shot")), "%s: a draw shot" % id)
		if int(want[id][1]) > 0:
			assert_eq(int(p.get(&"pierce_left")), int(want[id][1]), "%s: pierce" % id)
		var dmg := float(w.value(&"damage")) * Tuning.draw_shot_damage_mult
		assert_almost_eq(float(p.get(&"damage")), dmg, 0.001, "%s: x2, not stacked with quick-draw" % id)
		assert_eq(w.charge, 0.0, "%s: the ring empties" % id)
		assert_false(lo.draw_armed)
		w.ready_in = 0.0
		shots.clear()
		lo.try_fire(Vector2.RIGHT)
		assert_false(bool(shots[0].get(&"draw_shot")), "%s: one draw shot, then the card" % id)
		for s in shots:
			s.queue_free()
	assert_eq(_lo().draw_shots, 6)
	var logged := RunState.run_log.filter(func(e: Dictionary) -> bool: return e.event == &"draw_shot").map(
			func(e: Dictionary) -> String: return e.shape)
	assert_eq(logged, ["fan", "wall", "beam", "big shell", "spectrum", "carpet"])


func test_a_switch_without_a_full_ring_is_quick_draw_only() -> void:
	await _hosted()
	RunState.add_basic(&"quick_draw")
	await wait_physics_frames(1)
	var lo := _hand(&"laser")
	assert_eq(lo.quick_draw_mult, 2.0)
	var laser := lo.slots[1]
	laser.charge = Tuning.draw_charge_s * 0.5
	assert_true(lo.select_slot(1))
	assert_false(lo.draw_armed, "half a ring arms nothing")
	shots.clear()
	assert_true(lo.try_fire(Vector2.RIGHT))
	assert_eq(shots.size(), 1)
	assert_false(bool(shots[0].get(&"draw_shot")))
	assert_eq(int(shots[0].get(&"pierce_left")), 3, "the laser's own pierce")
	assert_almost_eq(float(shots[0].get(&"damage")), 2.0 * 2.0, 0.001, "today's quick-draw (x2)")
	assert_eq(laser.charge, Tuning.draw_charge_s * 0.5, "the ring keeps its charge")
	assert_eq(lo.draw_shots, 0)
	assert_eq(RunState.run_log.filter(func(e: Dictionary) -> bool: return e.event == &"quick_draw").size(), 1)


func test_absent_until_added_and_never_on_the_other_paths() -> void:
	await _hosted(&"path_arsenal", false)
	var lo := _hand(&"laser")
	assert_false(lo.draw_shot, "S8 never adds it")
	await _fire_for(lo, 240)
	assert_eq(lo.slots[1].charge, 0.0, "not live: nothing charges")
	assert_eq(float(DrawShot.ring(lo, 1).ring), -1.0, "no ring drawn")
	lo.slots[1].charge = Tuning.draw_charge_s
	lo.select_slot(1)
	assert_false(lo.draw_armed, "not live: no draw shot")
	RunState.add_basic(&"draw_shot")
	await wait_physics_frames(1)
	assert_true(lo.draw_shot, "added live")
	assert_true(&"draw_shot" in PathDB.get_def(&"arsenal").basics)
	for p: StringName in [&"auto", &"survival"]:
		assert_false(&"draw_shot" in PathDB.get_def(p).basics, "%s's basics" % p)
	for p: StringName in [&"path_auto", &"path_survival"]:
		await _drop_host()
		await _hosted(p, true)
		assert_false(_lo().draw_shot, "%s: never live" % p)


func test_only_the_show_adds_it_on_arcade_once_the_hand_holds_two() -> void:
	var show := CampaignDB.get_session(SHOW)
	assert_eq(show.problems(), [] as Array[String])
	var adds: Array[String] = []
	for c in show.cue_list():
		if c.action == &"add" and c.target == &"draw_shot":
			adds.append(c.source)
	assert_eq(adds, ["answer:path_arsenal hand 2: add draw_shot"] as Array[String])
	assert_true(Array(show.cues).has("answer:path_arsenal charged 1: say guilty: switching cards always had a trick. nobody knew. it was invisible. my fault."))
	assert_true(Array(show.cues).has("answer:path_arsenal drawn 1: say proud: that was its draw shot. every card has its own."))
	for i in CampaignDB.size():
		var s := CampaignDB.session(i)
		if s.id == SHOW or s.tryout_slot > 0:   # M64.9: a tryout plays the show's own cues
			continue
		assert_false(&"draw_shot" in s.basics, "%s lists it" % s.id)
		for c in s.cue_list():
			assert_false(c.action == &"add" and c.target == &"draw_shot", "%s adds it" % s.id)
	assert_true(Cue.parse("hand 2: say a.").due({"hand": 2}))
	assert_false(Cue.parse("hand 2: say a.").due({"hand": 1}))
	assert_true(Cue.parse("charged 1: say a.").due({"charged": 1}))
	assert_false(Cue.parse("drawn 1: say a.").due({"drawn": 0}))


## The real show on Arcade: no draw shot with one card; a second card adds it; a full ring, the line;
## the first draw shot, the next line.
func test_the_show_teaches_it_live() -> void:
	SaveGame.go_inert()
	assert_true(CampaignDB.answer_fork(&"fork_path", &"path_arsenal"))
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
	if lo.slots.size() < 2:
		assert_false(lo.draw_shot, "not with one card")
		lo.give(&"laser")
	for f in 30:
		if lo.draw_shot:
			break
		await wait_physics_frames(1)
	assert_true(lo.draw_shot, "the show added it once the hand held two")
	lo.active = 0
	var line := "switching cards always had a trick. nobody knew. it was invisible. my fault."
	for f in 900:
		if sr.said.has(line):
			break
		lo.try_fire(Vector2.RIGHT)
		await wait_physics_frames(1)
	assert_true(sr.said.has(line), "a full ring: the AI says it")
	var other := 1 - lo.active
	assert_true(DrawShot.full(lo.slots[other]))
	lo.select_slot(other)
	lo.current().ready_in = 0.0
	assert_true(lo.try_fire(Vector2.RIGHT))
	var drawn := "that was its draw shot. every card has its own."
	for f in 900:
		if sr.said.has(drawn):
			break
		await wait_physics_frames(1)
	assert_true(sr.said.has(drawn), "the first draw shot: the next line")


# --- Replays and the bot --------------------------------------------------------------------------

func test_it_draws_no_rng_and_a_seed_replays() -> void:
	var runs: Array = []
	for k in 2:
		await _hosted()
		var lo := _hand(&"laser")
		var before := [RunState.gameplay_rng.state, RunState.loot_rng.state, RunState.pick_rng.state, RunState.director_rng.state]
		await _fire_for(lo, 200)
		lo.select_slot(1)
		await _fire_for(lo, 5)
		var after := [RunState.gameplay_rng.state, RunState.loot_rng.state, RunState.pick_rng.state, RunState.director_rng.state]
		assert_eq(after, before, "no stream moved")
		runs.append([lo.slots[0].charge, lo.slots[1].charge, lo.draw_shots, lo.rings_filled])
		await _drop_host()
	assert_eq(runs[0][2], 1, "one draw shot")
	assert_eq(runs[1], runs[0], "the same firing, the same rings")


func test_the_bot_switches_on_a_full_ring() -> void:
	await _hosted()
	var lo := _hand(&"laser")
	assert_eq(BotInput.full_ring(lo), &"", "nothing full")
	lo.slots[1].charge = Tuning.draw_charge_s
	assert_eq(BotInput.full_ring(lo), &"laser", "a full holstered ring is the card")
	lo.slots[0].charge = Tuning.draw_charge_s
	lo.active = 1
	assert_eq(BotInput.full_ring(lo), &"pistol", "never the card in hand")
	lo.draw_shot = false
	assert_eq(BotInput.full_ring(lo), &"", "not live: today's choice")


# --- The looks ------------------------------------------------------------------------------------

func test_every_look_draws_the_ring() -> void:
	await _hosted()
	var lo := _hand(&"laser")
	lo.slots[1].charge = Tuning.draw_charge_s * 0.5
	await wait_physics_frames(1)
	# FLAT: text over the card and in the hand's text.
	var widget: Node = runner.call(&"widget")
	assert_true(String(widget.call(&"ring_text", 1)).begins_with("ring "), "FLAT: the ring as text")
	assert_eq(String(widget.call(&"ring_text", 0)), "", "no ring on the card in hand")
	assert_string_contains(String(widget.call(&"text")), "ring ")
	var hand: Dictionary = RailState._hand(runner, lo)
	assert_almost_eq(float(hand.cards[1].ring), 0.5, 0.01, "the reading every look draws")
	assert_true(bool(hand.draw_live))
	for skin: ArtSkin in [Skins.pixel(), Skins.minimal(), Skins.splat()]:
		Skins.use(skin)
		_engine_note()
		assert_true(host.rail is CabinetFrame)
		var cab := host.rail as CabinetFrame
		host.relayout(Vector2(1600, 900))
		await wait_process_frames(2)
		cab.refresh()
		var sl := cab.dock.slots()
		assert_eq(sl.size(), 2, "%s: two slots" % skin.name)
		assert_almost_eq(float(sl[1].ring), 0.5, 0.01, "%s: the holstered card's ring" % skin.name)
		assert_eq(float(sl[0].ring), -1.0, "%s: none on the card in hand" % skin.name)
		assert_false(bool(sl[1].full))
		var rr := cab.dock.ring_rect(1)
		assert_true(cab.dock.slot_rect(1).encloses(rr), "%s: the ring is round the slot's body, inside its grid" % skin.name)
		cab.dock.queue_redraw()
		await wait_process_frames(2)
	lo.slots[1].charge = Tuning.draw_charge_s
	await wait_physics_frames(1)
	assert_eq(String(widget.call(&"ring_text", 1)), "DRAW READY", "FLAT: full")
	for skin: ArtSkin in [Skins.pixel(), Skins.minimal(), Skins.splat()]:
		Skins.use(skin)
		_engine_note()
		var cab := host.rail as CabinetFrame
		await wait_process_frames(2)
		cab.refresh()
		assert_true(bool(cab.dock.slots()[1].full), "%s: full, it glows" % skin.name)
		cab.dock.queue_redraw()
		await wait_process_frames(2)
	SaveGame.set_setting("reduce_flashing", true)
	assert_eq(CabinetDock.ring_glow(), 1.0, "steady under reduce flashing")
	SaveGame.set_setting("reduce_flashing", false)
	lo.select_slot(1)
	var cab2 := host.rail as CabinetFrame
	Skins.use(Skins.pixel())
	await wait_process_frames(2)
	cab2.refresh()
	assert_eq(String(cab2.dock.slots()[1].tab), "DRAW!", "Pixel: the armed card's tab")
	assert_eq(String(widget.call(&"ring_text", 1)), "DRAW!", "FLAT: armed")


# --- Survival's dock: RELOAD once -----------------------------------------------------------------

func test_survivals_dock_reads_reload_once() -> void:
	await _hosted(&"path_survival", false)
	RunState.add_basic(&"hot_reload")
	await wait_physics_frames(1)
	var lo := _lo()
	var w := lo.current()
	w.mag_left = 1
	w.ready_in = 0.0
	assert_true(lo.try_fire(Vector2.RIGHT))
	assert_true(w.reloading())
	for skin: ArtSkin in [Skins.pixel(), Skins.minimal(), Skins.splat()]:
		Skins.use(skin)
		_engine_note()
		var cab := host.rail as CabinetFrame
		host.relayout(Vector2(1600, 900))
		await wait_process_frames(2)
		cab.refresh()
		var words: Array[String] = [String(cab.survival_dock.rounds().text)]
		for p: Dictionary in cab.survival_dock.pickups():
			words.append(String(p.label))
			words.append(String(p.value))
		var n := words.filter(func(t: String) -> bool: return t.to_upper().contains("RELOAD")).size()
		assert_eq(n, 1, "%s: RELOAD reads once while reloading: %s" % [skin.name, words])
		cab.survival_dock.queue_redraw()
		await wait_process_frames(2)
	var flat := AmmoWidget.line_for(lo)
	assert_eq(flat.to_lower().count("reload"), 1, "FLAT: once: %s" % flat)
