extends GutTest
## M145.2 (pre-playtest fixes, the card game's own): the last boss's arena stays shut until its
## eject ends the run, and leaving it anyway ends the run (no won run without an end); GUN LOCKER's
## gun never deletes the gun in hand; E on a copy of an installed module keeps its starter kit; the
## rank-6 traits' mines, caltrops, beams and burn zones and Teleport's decoy stay in their room; the
## run's end lets go of the modules' slow-downs; a module key waits for a fresh press after a
## HOTFIX pick. Every test here fails without M145.2.
## The logs are redirected; no test writes a save.

const TEST_DIR := "user://m145_2_check"
const TEST_LOG := "user://m145_2_check/runs.jsonl"
const TEST_CARD_LOG := "user://m145_2_check/card_runs.jsonl"

var game: CardGame
var _saved := {}


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	Telemetry.log_path = TEST_LOG
	Telemetry.card_log_path = TEST_CARD_LOG
	SaveGame.go_inert()
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardProfile.clear_upgrades()


func after_each() -> void:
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
	CardProfile.clear_upgrades()
	SaveGame.go_inert()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	Telemetry.card_log_path = Telemetry.CARD_PATH


func after_all() -> void:
	for id: String in CardModules.DEFS:
		var path := String(CardModules.DEFS[id]["script"])
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ResourceLoader.load_threaded_get(path)


func _tune(key: String, value: Variant) -> void:
	if not _saved.has(key):
		_saved[key] = Tuning.get(key)
	Tuning.set(key, value)


func _boot(seed_n := 7, stage_n := 0, room := "") -> void:
	CardGame.next_seed = seed_n
	CardGame.next_stage_no = stage_n
	CardGame.next_room = room
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)


func _kill(e: Node) -> void:
	(Component.find(e, Health) as Health).kill(DamageInfo.make(9999.0, &"projectile", &"player", (e as Node2D).global_position))


## The last boss (the run cut at stage 2) down, two ticks on: its eject is playing.
func _last_boss_down() -> void:
	_tune("card_stages", 2)
	await _boot(7, 2, "boss")
	RunState.invincible = true
	await wait_physics_frames(3)
	_kill(game.boss)
	await wait_physics_frames(3)
	assert_true(game.shipped, "the last boss")
	assert_not_null(game.world.get_node_or_null(^"BossDeath"), "its eject plays")


# --- the last boss (findings 0, 3, 30) ----------------------------------------------------------

func test_the_last_bosss_arena_stays_shut_while_it_ejects() -> void:
	await _last_boss_down()
	var r := game.room()
	assert_true(r.cleared, "the room cleared")
	for s: String in r.sides():
		assert_true(game.room_view.door_shut(s), "door %s stays shut" % s)


func test_leaving_the_last_bosss_room_before_the_eject_ends_the_run_as_won() -> void:
	await _last_boss_down()
	var r := game.room()
	var side: String = String(r.doors.keys()[0])
	game.enter_room(int(r.doors[side]), Stage.OPPOSITE[side])
	assert_eq(game.ended, &"clean", "the run ends")
	assert_eq(game.current, game.stage.boss, "in the boss's room")


func test_a_mid_run_boss_still_opens_its_arena() -> void:
	await _boot(7, 2, "boss")
	RunState.invincible = true
	await wait_physics_frames(3)
	_kill(game.boss)
	await wait_physics_frames(3)
	assert_false(game.shipped)
	var r := game.room()
	var open := 0
	for s: String in r.sides():
		if not game.room_view.door_shut(s):
			open += 1
	assert_gt(open, 0, "the arena unseals")


# --- GUN LOCKER (finding 1) ------------------------------------------------------------------

func _starter_guns() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d in game.floor_guns.guns:
		if bool(d.get("starter", false)):
			out.append(d)
	return out


func _floor_has(id: String) -> bool:
	for d in game.floor_guns.guns:
		if String(d.gun) == id and not bool(d.get("starter", false)):
			return true
	return false


func test_gun_locker_v01_drops_a_gun_that_is_not_the_pistol() -> void:
	CardProfile.upgrades = {CardUpgrades.GUN: 0}
	await _boot()
	var lo := game.loadout()
	lo.slots[0] = Weapon.new(WeaponDB.get_weapon(&"laser"), 3, lo.curve)   # the pistol swapped for an epic
	var g := _starter_guns()
	assert_true(game.floor_guns.take(game.floor_guns.guns.find(g[0])))
	assert_not_null(lo.held(StringName(g[0].gun)), "the pick is in the hand")
	assert_true(lo.held(&"laser") != null or _floor_has("laser"), "the laser is kept (the free slot) or dropped, not deleted")


func test_gun_locker_v01_still_swaps_the_pistol() -> void:
	CardProfile.upgrades = {CardUpgrades.GUN: 0}
	await _boot()
	var g := _starter_guns()
	assert_true(game.floor_guns.take(game.floor_guns.guns.find(g[0])))
	assert_eq(game.loadout().slots.size(), 1)
	assert_eq(String(game.loadout().current().def.id), String(g[0].gun))
	assert_false(_floor_has("pistol"), "the pistol is gone, not dropped")


func test_gun_locker_v1_on_a_full_hand_drops_the_gun_in_hand() -> void:
	CardProfile.upgrades = {CardUpgrades.GUN: 1}
	await _boot()
	var lo := game.loadout()
	lo.slots.append(Weapon.new(WeaponDB.get_weapon(&"launcher"), 2, lo.curve))
	lo.select_slot(1)
	assert_true(lo.hand_full())
	var g := _starter_guns()
	assert_true(game.floor_guns.take(game.floor_guns.guns.find(g[0])))
	assert_not_null(lo.held(StringName(g[0].gun)), "the pick is in the hand")
	assert_not_null(lo.held(&"pistol"), "the pistol stays")
	assert_true(_floor_has("launcher"), "the launcher drops, not deleted")


# --- STARTER KIT (finding 2) -----------------------------------------------------------------

func test_e_on_a_copy_of_an_installed_module_keeps_the_rest_of_the_kit() -> void:
	CardProfile.upgrades = {CardUpgrades.KIT: 0}
	await _boot()
	var s: Array[Dictionary] = []
	for d in game.dropped:
		if int(d.get("reroll", 0)) == CardGame.STARTER:
			s.append(d)
	assert_eq(s.size(), 2)
	assert_true(game.card.slot_in(String(s[0].id)), "installed another way (a carrier)")
	assert_false(game.take_drop(game.dropped.find(s[0])), "nothing taken")
	assert_eq(game.dropped.find(s[0]), -1, "the copy goes")
	assert_ne(game.dropped.find(s[1]), -1, "the other starter chip stays")


# --- the traits' leftovers (finding 22) ------------------------------------------------------

func test_mines_caltrops_beams_zones_and_the_decoy_stay_in_their_room() -> void:
	await _boot()
	var left: Array[Node2D] = []
	for g: StringName in [&"mine", &"caltrop", &"overcharge_beam", &"burn_line_zone", &"card_decoy"]:
		var n := Node2D.new()
		n.add_to_group(g)
		game.world.add_child(n)
		left.append(n)
	var r := game.room()
	var side: String = String(r.doors.keys()[0])
	game.enter_room(int(r.doors[side]), Stage.OPPOSITE[side])
	await wait_physics_frames(1)
	for i in left.size():
		assert_false(is_instance_valid(left[i]), "group %d left behind" % i)


# --- the run's end and the time factors (finding 31) ------------------------------------------

func test_the_runs_end_lets_go_of_the_modules_slow_downs() -> void:
	await _boot()
	RunState.set_time_factor(&"card_slow", 0.4)
	RunState.set_player_factor(&"card_slow", 0.7)
	RunState.set_time_factor(&"card_antic", 0.5)
	RunState.set_time_factor(&"card_katana_slow", 0.3)
	game._finish(&"crashed")
	for id: StringName in [&"card_slow", &"card_antic", &"card_katana_slow"]:
		assert_false(RunState.has_time_factor(id), "%s cleared" % id)
	await wait_physics_frames(2)
	assert_eq(RunState.player_rate(), 1.0, "the player's factor too")
	assert_almost_eq(RunState.felt_time_scale(), RunState.rules.time_scale, 0.001, "the end card's sounds at full pitch")


# --- the module keys after a HOTFIX pick (econ_ui's deferred change) ----------------------------

func test_a_module_key_waits_for_a_fresh_press_after_a_hotfix_pick() -> void:
	await _boot()
	assert_true(game.card.slot_in("booster"))
	var act := StringName(CardGame.MODULE_ACTION % game.module_key("booster"))
	assert_true(InputMap.has_action(act))
	await get_tree().process_frame
	Input.action_press(act)   # outside the physics tick: just pressed in this frame
	game._route_frame = -1
	assert_true(game.module_key_pressed("booster"), "control: a fresh press works")
	game._route_frame = Engine.get_physics_frames()
	assert_false(game.module_key_pressed("booster"), "the press that took the line uses no module")
	Input.action_release(act)
