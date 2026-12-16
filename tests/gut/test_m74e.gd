extends GutTest
## M74e (owner playtest 2026-12-03): no freezes. A level shows a short "LVL UP" beat on the player
## and nothing stops; taking a bullet-mod card stops nothing; the tower's blinks no longer stall
## the frame they start in; no hit-stop at a chip's seat or a boss's death, and the slow-down
## only for a module just acquired from an offer. The weapon cards show their rank cells without
## Level-up. The boss drops an upgrade core that the player walks onto: one pick_rng draw then,
## a flight to the bay, the upgrade and its plate (bits when nothing can go up). The armory's way
## on is a door in its wall that the player walks into from the entry (real input), guarded by
## a chip left on the floor. Driven with the movement actions where a player would move.
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m74e_check/runs.jsonl"
const MOVES: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right", &"interact", &"open_pack"]

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	for a in MOVES:
		if InputMap.has_action(a):
			Input.action_release(a)
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _boot(seed_n := 7, room := "") -> void:
	CardGame.next_stage_no = maxi(1, CardGame.next_stage_no)   # M85: stage 1, the old first stage, unless a later one is asked (the run starts at the KEY STAGE, 0)
	CardGame.next_seed = seed_n
	CardGame.next_room = room
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _art() -> Vector2:
	return game.player.global_position / CardGame.WORLD_PX


## Holds `action` until the player's art x (axis 0) or y (axis 1) passes `goal` (a negative goal:
## until it is under -goal), `stop` says so, or `frames` run out.
func _walk(action: StringName, axis: int, goal: float, frames := 240, stop := Callable()) -> void:
	Input.action_press(action)
	for i in frames:
		await wait_physics_frames(1)
		if stop.is_valid() and bool(stop.call()):
			break
		var v := _art()[axis]
		if (goal >= 0.0 and v >= goal) or (goal < 0.0 and v <= -goal):
			break
	Input.action_release(action)
	await wait_physics_frames(2)


## True when no RunState time factor slows the game (no hit-stop, no slow-down).
func _full_speed() -> bool:
	return RunState._time_factors.is_empty()


## The longest of `n` real frames (ms).
func _worst_frame(n := 4) -> float:
	var worst := 0.0
	for i in n:
		var t0 := Time.get_ticks_usec()
		await wait_process_frames(1)
		worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0)
	return worst


# --- the level-up beat, no freezes ---------------------------------------------------------------

func test_a_level_pops_lvl_up_over_the_player_and_nothing_stops() -> void:
	await _boot()
	var lv := game.card.slot_in("level_up", -1, CardModule.ONE)
	assert_true(lv)
	await wait_physics_frames(2)
	var m := game.card.module("level_up")
	var rank := game.loadout().current().rank
	m.set(&"waiting", 1)   # what the XP bar's callback does when a level is reached
	await wait_physics_frames(2)
	assert_eq(game.loadout().current().rank, rank + 1, "the level ranked the gun up")
	var beat := game.get_node_or_null(^"Machine/Art/LevelBeat") as LevelBeat
	assert_not_null(beat, "a LVL UP beat over the player")
	assert_true(beat.ring_shown(), "a ring rises from the feet")
	assert_eq(beat.alpha(), 1.0, "the text shows whole")
	assert_lt(beat.position.distance_to(game.player_art()), 1.5, "it follows the player")
	assert_true(_full_speed(), "no time factor: nothing freezes")
	assert_false(get_tree().paused)
	assert_lt(await _worst_frame(), 150.0, "no stalled frame (the rank cell's blink once stalled 0.4 s)")
	beat.time_shift = int(LevelBeat.LIFE * 1000.0) + 20
	await wait_process_frames(2)
	assert_false(is_instance_valid(beat), "short: gone after its life")


func test_reduce_flashing_keeps_the_lvl_up_text_only() -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	await _boot()
	game.card.slot_in("level_up", -1, CardModule.ONE)
	await wait_physics_frames(2)
	game.card.module("level_up").set(&"waiting", 1)
	await wait_physics_frames(2)
	var beat := game.get_node_or_null(^"Machine/Art/LevelBeat") as LevelBeat
	assert_not_null(beat)
	assert_false(beat.ring_shown(), "no ring")
	assert_false(beat.sparks_shown(), "no sparkles")
	assert_gt(beat.alpha(), 0.0, "the text shows")


func test_the_tower_blinks_no_longer_stall_the_frame() -> void:
	await _boot()
	assert_lt(await _worst_frame(), 150.0)
	game.tower.rank_flash(0)
	assert_lt(await _worst_frame(), 150.0, "a rank cell's blink (it ran the whole 0.45 s inside one frame)")
	game.tower.stamp(0)
	assert_lt(await _worst_frame(), 150.0, "a weapon card's sweep (0.4 s)")
	game.card.slot_in("gold", -1, 0)
	game.tower.state_flash(0)
	assert_lt(await _worst_frame(), 150.0, "a bay's state blink (0.6 s)")


func test_taking_a_bullet_mod_card_stops_nothing() -> void:
	await _boot()
	game.card.slot_in("booster", -1, CardModule.PROTOTYPE)
	await wait_physics_frames(2)
	var bo := game.card.module("booster")
	bo.call(&"add_pack")
	Input.action_press(&"open_pack")
	await wait_physics_frames(2)
	Input.action_release(&"open_pack")
	var cards: Array = bo.get(&"cards")
	assert_eq(cards.size(), 1, "the pack dealt its card on the floor")
	var c := cards[0] as ModCard
	c.time_shift = int(ModCard.LAND * 1000.0) + 20
	# Walk onto it: from beside it, with the movement actions.
	game.player.global_position = c.spot + Vector2(-90, 0)
	game.player.velocity = Vector2.ZERO
	await wait_physics_frames(2)
	await _walk(&"move_right", 0, c.spot.x / CardGame.WORLD_PX + 4.0, 120, func() -> bool: return int(bo.get(&"taken")) > 0)
	assert_eq(int(bo.get(&"taken")), 1, "walked onto the card: its mod is on the gun")
	assert_true(_full_speed(), "no time factor")
	assert_false(get_tree().paused)
	assert_lt(await _worst_frame(), 150.0, "no stalled frame (the card's stamp once stalled 0.4 s)")


func test_no_hit_stop_and_the_slow_down_only_for_a_new_module_from_an_offer() -> void:
	await _boot()
	# A chip retaken from the floor: no slow-down, no hit-stop.
	game.drop_chip("gold", -1, game.current, CardModule.ONE)
	var d: Dictionary = game.dropped.back()
	d["lock"] = 0
	game.player.global_position = Vector2(d["spot"])
	game.press(&"interact")
	assert_true(game.card.has("gold"))
	game.tower.time_shift += int((Tower.FLY + 0.05) * 1000.0)
	await wait_process_frames(3)
	assert_eq(game.installs, 1, "it seated")
	assert_true(_full_speed(), "no hit-stop, no slow-down for a chip taken back")
	# A module offered in the room: the short slow-down (and no hit-stop).
	game._show_offer({"id": "timer", "flavour": "plain", "line": "Take it?"})
	game.player.global_position = game.offer_spot
	game.press(&"interact")
	assert_true(game.card.has("timer"))
	game.tower.time_shift += int((Tower.FLY + 0.05) * 1000.0)
	await wait_process_frames(3)
	assert_eq(game.installs, 2)
	assert_true(RunState.has_time_factor(CardGame.INSTALL_SLOW), "the acquiring slow-down stays for a new module")
	assert_false(RunState.has_time_factor(CardGame.HITSTOP), "no hit-stop")


# --- the weapon cards' rank ------------------------------------------------------------------------

func test_the_weapon_cards_show_their_rank_without_level_up() -> void:
	await _boot()
	assert_null(game.card.module("level_up"))
	var c := game.tower.card(0)
	assert_eq(int(c["rank"]), 1)
	assert_eq(int(c["pips"]), 0, "M74f (owner): no rank cells without Level-up at rank 1")
	var one := KitTower.weapon_card("pistol", true, 1, 1, 6, 6, false, 5).img.get_data()
	var two := KitTower.weapon_card("pistol", true, 1, 2, 6, 6, false, 5).img.get_data()
	assert_ne(one, two, "the rank shows on the card")


# --- the boss's upgrade core -----------------------------------------------------------------------

func _boss() -> Node:
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e is CardBoss:
			return e
	return null


func _kill_boss() -> Vector2:
	var boss := _boss()
	assert_not_null(boss)
	var at := (boss as Node2D).global_position
	(Component.find(boss, Health) as Health).kill(DamageInfo.make(9999.0, &"projectile", &"player", at))
	await wait_physics_frames(6)
	return at


## Walks onto the core from beside it (a free straight line on its left or right), real input.
func _walk_onto_core() -> void:
	var spot := game.core_spot()
	var from_left := not game._on_block(spot + Vector2(-100, 0), 20.0) and StageRoom.floor_rect().grow(-30.0).has_point(spot + Vector2(-100, 0))
	game.player.global_position = spot + Vector2(-100 if from_left else 100, 0)
	game.player.velocity = Vector2.ZERO
	game.core["lock"] = 0
	await wait_physics_frames(2)
	await _walk(&"move_right" if from_left else &"move_left", 0, (spot.x + (8.0 if from_left else -8.0)) / CardGame.WORLD_PX * (1.0 if from_left else -1.0),
			120, func() -> bool: return game.cores_taken > 0)


func test_the_boss_drops_a_core_and_walking_onto_it_upgrades_a_module() -> void:
	await _boot(11, "boss")
	game.card.slot_in("gold", -1, CardModule.PROTOTYPE)
	game.card.slot_in("timer", -1, CardModule.ONE)
	game.card.slot_in("swarm", -1, CardModule.OVERCLOCKED)
	var at := await _kill_boss()
	# M143 (owner 2026-12-15): the boss's death has a short eased slow-motion (CardGame.BOSS_SLOW).
	# M145 (owner 2026-12-16, mockup v50): before it, the boss's kill stops the world
	# Tuning.card_boss_kill_stop drawn frames (M74e had "no hit-stop at the boss's death").
	assert_eq(game.kill_stop_frames, Tuning.card_boss_kill_stop, "M145: the boss's kill hit-stop")
	assert_true(RunState.has_time_factor(CardGame.BOSS_SLOW), "M143: its slow-motion")
	assert_gt(RunState.motion_factor(), 0.0, "never a full freeze")
	await wait_physics_frames(Tuning.card_boss_kill_stop + 2)
	assert_eq(RunState._time_factors.keys(), [CardGame.BOSS_SLOW], "the stop is over: only the slow-motion stays")
	var spot := game.core_spot()
	assert_ne(spot, Vector2.INF, "the core lies in the room")
	assert_lt(spot.distance_to(at), 300.0, "where the boss died")
	assert_true(StageRoom.floor_rect().has_point(spot))
	assert_false(game._on_block(spot, 0.0), "on free floor")
	assert_true(is_instance_valid(game.core_view), "it is drawn")
	assert_eq(game.upgrades, 0, "nothing upgraded yet")
	# The draw is made when it is taken: replay it on a copy of the stream.
	var copy := RandomNumberGenerator.new()
	copy.state = RunState.pick_rng.state
	var open := game.card.upgradable(CardModule.ONE)   # M113.6: a core raises a prototype only
	var want: int = open[copy.randi_range(0, 9999) % open.size()]
	var view := game.core_view
	await _walk_onto_core()
	assert_eq(game.cores_taken, 1, "walked onto it")
	assert_eq(RunState.pick_rng.state, copy.state, "one pick_rng draw, at the pickup")
	assert_true(is_instance_valid(view) and view.flying(), "it flies to the tower")
	assert_eq(game.core_spot(), Vector2.INF, "gone from the floor")
	var before := game.card.at(want).state
	assert_eq(game.upgrades, 0, "the upgrade waits for the flight")
	view.time_shift = int(CoreDrop.FLY * 1000.0) + 20
	await wait_process_frames(3)
	assert_eq(game.upgrades, 1)
	assert_eq(game.last_upgrade, want, "the drawn module")
	assert_eq(game.card.at(want).state, before + 1, "one state up")
	assert_true(game.tower.state_flashing(want), "its bay and pips blink")
	assert_string_contains(game.perch.line, CardModule.STATE_NAMES[before + 1])
	var fx := game.install_fx
	assert_true(is_instance_valid(fx) and fx.upgrade and fx.bay == want and fx.state == before + 1, "the install plate shows the new state")
	assert_false(fx.hint_shown(), "no room hint")
	assert_true(_full_speed())


func test_a_core_with_nothing_to_upgrade_pays_bits() -> void:
	await _boot(11, "boss")
	game.card.slot_in("gold", -1, CardModule.OVERCLOCKED)
	await _kill_boss()
	var bits := game.bits
	await _walk_onto_core()
	assert_eq(game.cores_taken, 1)
	assert_eq(game.upgrades, 0)
	assert_eq(game.core_bits, Tuning.card_core_bits, "bits instead")
	assert_gte(game.bits, bits + Tuning.card_core_bits, "paid (the boss's own bits on the way count too)")
	assert_eq(game.perch.line, CardGame.CORE_CAP_LINE)   # M113.6: why there is nothing


func test_the_core_waits_in_the_boss_room_and_a_new_stage_forgets_it() -> void:
	await _boot(11, "boss")
	await _kill_boss()
	var spot := game.core_spot()
	assert_ne(spot, Vector2.INF)
	var boss_room := game.current
	var other := int(game.room().doors.values()[0])
	game.enter_room(other, "")
	assert_eq(game.core_spot(), Vector2.INF, "not in another room")
	assert_false(is_instance_valid(game.core_view))
	game.enter_room(boss_room, "")
	assert_eq(game.core_spot(), spot, "still there when the player comes back")
	game.next_stage()
	assert_true(game.core.is_empty(), "a new stage forgets it")


# --- the armory's door ---------------------------------------------------------------------------

## From the entry, with the movement actions only: right under the door, then up into it.
func _walk_into_door() -> void:
	var gap := Rect2(KitTerm.passage_rect(game.terminal.size.x))
	await _walk(&"move_right", 0, gap.get_center().x, 300)
	await _walk(&"move_up", 1, -(KitTerm.WALL_H - KitTerm.DOOR_GO - 3.0), 300, func() -> bool: return not game.terminal.is_open)


func _door_trip(art_frame: Vector2i) -> void:
	CardGame.force_art = art_frame
	await _boot(7, "terminal")
	var t := game.terminal
	assert_true(t.is_open)
	var gap := Rect2(KitTerm.passage_rect(t.size.x))
	assert_false(gap.intersects(Rect2(KitTerm.machine_rect(t.size.x)).grow(4.0)), "the machine is not in the door")
	assert_gt(float(KitTerm.door_at(t.size.x).x), float(KitTerm.HEARTS_END), "right of the hearts' row")
	assert_lt(KitTerm.deploy_rect(t.size.x).end.x, KitTerm.station_at(t.size.x).x, "left of the socket")
	await _walk_into_door()
	assert_false(t.is_open, "walked from the entry into the door: deployed (stopped at %s)" % str(_art()))
	assert_eq(game.stage_no, 2, "the next stage loaded")
	assert_true(game.room_view.visible)


func test_walking_from_the_entry_into_the_door_deploys() -> void:
	await _door_trip(CardGame.ART_MIN)


func test_the_door_is_reachable_on_the_widest_room_too() -> void:
	StageRoom.set_size(CardGame.room_tiles(CardGame.ART_MAX).x, CardGame.room_tiles(CardGame.ART_MAX).y)
	await _door_trip(CardGame.ART_MAX)


func test_a_chip_on_the_floor_stops_the_first_walk_in_and_the_door_blinks() -> void:
	await _boot(7, "terminal")
	var t := game.terminal
	game.drop_chip("gold", -1, CardGame.TERMINAL_ROOM, 0)
	await _walk_into_door()
	assert_true(t.is_open, "the first walk-in warns")
	assert_true(t.in_door(), "the player stands in the door")
	assert_true(t.asking(), "the door blinks red")
	assert_string_contains(game.perch.line, "FLOOR")
	# Standing there does nothing more; stepping out and in again within 3 s goes.
	await wait_physics_frames(10)
	assert_true(t.is_open)
	await _walk(&"move_down", 1, KitTerm.WALL_H + 4.0, 120)
	assert_false(t.in_door())
	await _walk(&"move_up", 1, -(KitTerm.WALL_H - KitTerm.DOOR_GO - 3.0), 120, func() -> bool: return not t.is_open)
	assert_false(t.is_open, "in again: it goes")
	assert_eq(game.stage_no, 2)


func test_the_door_on_the_last_stage_says_exit_and_a_click_still_deploys() -> void:
	var s2 := KitTerm.exit_door({"stage_no": 1, "last": false, "k": 0}).img.get_data()
	var ex := KitTerm.exit_door({"stage_no": Tuning.card_stages, "last": true, "k": 0}).img.get_data()
	assert_ne(s2, ex, "STAGE n / EXIT")
	assert_ne(KitTerm.exit_door({"stage_no": 1, "ask": 1}).img.get_data(), KitTerm.exit_door({"stage_no": 1}).img.get_data(), "it blinks red")
	await _boot(7, "terminal")
	var t := game.terminal
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = game._ui.position + (Vector2(game.room_at) + Vector2(KitTerm.door_rect(t.size.x).get_center())) * game.k
	Input.parse_input_event(e)
	var up := e.duplicate() as InputEventMouseButton
	up.pressed = false
	Input.parse_input_event(up)
	await wait_physics_frames(3)
	assert_false(t.is_open, "a click on the door deploys from anywhere")
