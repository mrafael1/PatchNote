extends GutTest
## M74b (owner 2026-12-03, the v14 armory): the terminal is a room the player walks in (no
## pause, no enemies, the tower live); E buys what the player stands at (both weapons, the
## heart, the module: onto the floor, not slotted; DEPLOY); a price too high is refused; the
## upgrade machine (RANDOM 100, CHOOSE by drag and drop then CONFIRM 250, cancel free, an
## overclocked chip refused) pops the chip out onto the floor one state up, to be taken and
## slotted in that state; the overclocked chip's design A; the acquiring effect on every slot,
## short and plain under reduce_flashing.
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m74c_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	Input.action_release(&"move_right")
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


func _boot(seed_n := 7, room := "terminal") -> void:
	CardGame.next_stage_no = maxi(1, CardGame.next_stage_no)   # M85: stage 1, the old first stage, unless a later one is asked (the run starts at the KEY STAGE, 0)
	CardGame.next_seed = seed_n
	CardGame.next_room = room
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


## Stands the player at art px `p` of the armory.
func _stand(p: Vector2) -> void:
	game.player.global_position = p * CardGame.WORLD_PX
	game.player.velocity = Vector2.ZERO


## Under the wall, below item `i`.
func _under(i: int) -> void:
	_stand(Vector2(game.terminal.item_rect(i).get_center().x, KitTerm.WALL_H + 10))


## Beside the serpent's pedestal (the old upgrade machine's corner).
func _by_machine() -> void:
	_stand(Vector2(KitTerm.machine_at(game.terminal.size.x)) + Vector2(-14, 20))


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	return e


## A mouse button at art px `art` of the frame.
func _mouse(art: Vector2, button: MouseButton, pressed: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	e.position = game._ui.position + art * game.k
	return e


func _unlock() -> void:
	for d in game.dropped:
		d["lock"] = 0


func _hearts() -> int:
	return ceili((Component.find(game.player, Health) as Health).hp() - 0.001)


# --- the room ------------------------------------------------------------------------------------

func test_the_armory_is_a_room_the_player_walks_in() -> void:
	await _boot()
	var t := game.terminal
	assert_true(t.is_open)
	assert_false(get_tree().paused, "nothing is paused")
	assert_eq(t.get_parent(), game.world, "the room is in the world, under the player")
	assert_lt(t.z_index, game.player.z_index)
	assert_false(game.room_view.visible, "the stage's room is gone")
	assert_false(game.hud.visible)
	assert_false(game.player.shooting_locked, "M84: the armory is a test range: the gun fires")
	assert_eq(get_tree().get_nodes_in_group(&"enemy").size(), 0, "no enemies")
	assert_eq(game.here(), CardGame.TERMINAL_ROOM)
	assert_true(t.floor_world().has_point(game.player.global_position), "the player stands on its floor")
	var x0 := game.player.global_position.x
	Input.action_press(&"move_right")
	await wait_physics_frames(20)
	Input.action_release(&"move_right")
	assert_gt(game.player.global_position.x, x0 + 20.0, "the normal controls walk")
	# The wall stops the player.
	_stand(Vector2(100, KitTerm.WALL_H + 20))
	Input.action_press(&"move_up")
	await wait_physics_frames(30)
	Input.action_release(&"move_up")
	assert_gt(game.player.global_position.y / CardGame.WORLD_PX, KitTerm.WALL_H - 8.0, "the wall of machines is solid")
	# DEPLOY: the room goes, the stage comes back.
	_under(t.deploy_index())
	game.press(&"interact")
	assert_false(t.is_open)
	assert_eq(game.stage_no, 2)
	assert_true(game.room_view.visible)
	assert_true(game.hud.visible)
	assert_false(game.player.shooting_locked)
	assert_eq(game.here(), game.current)


func test_e_buys_both_weapons_the_heart_and_the_module_onto_the_floor() -> void:
	await _boot()
	var t := game.terminal
	var lo := game.loadout()
	game.bits = 1000
	assert_eq(t.near_item(), -1, "the entry is near nothing")
	game.press(&"interact")
	assert_eq(game.bits, 1000, "E in the middle buys nothing")
	# M77c: both weapons drop on the armory's floor, paid at once (no "which slot" panel).
	_under(0)
	assert_eq(t.near_item(), 0)
	var first := t.weapon_ids[0]
	game.press(&"interact")
	assert_eq(lo.slots.size(), 1, "on the floor, not in the hand")
	assert_eq(game.bits, 1000 - CardTerminal.gun_price(first))
	_under(1)
	var second := t.weapon_ids[1]
	game.press(&"interact")
	assert_eq(game.panels.mode, &"")
	assert_eq(game.bits, 1000 - CardTerminal.gun_price(first) - CardTerminal.gun_price(second))
	assert_eq(game.floor_guns.count_in(CardGame.TERMINAL_ROOM), 2)
	# E on the first fills the free slot; E on the second swaps it with the gun in hand.
	game.floor_guns.take(0)
	assert_eq(String(lo.slots[1].def.id), first)
	lo.active = 1
	game.floor_guns.take(0)
	assert_eq(String(lo.slots[1].def.id), second)
	assert_eq(String(game.floor_guns.guns[0]["gun"]), first, "the gun in hand dropped")
	game.floor_guns.clear()
	# The heart, while one is missing.
	var h := Component.find(game.player, Health) as Health
	h.hp_ratio = (h.max_hp() - 1.0) / h.max_hp()
	var hearts := _hearts()
	_under(t.weapon_ids.size())
	game.press(&"interact")
	assert_eq(_hearts(), hearts + 1)
	assert_true("heal" in t.bought)
	# The module: onto the floor under the hatch, a prototype, not slotted.
	var id := t.module_id
	_under(t.module_index())
	assert_eq(t.near_item(), t.module_index())
	var bits := game.bits
	game.press(&"interact")
	assert_eq(game.bits, bits - Tuning.card_term_module_price)
	assert_false(game.card.has(id), "not slotted")
	var d := game.drops_in(CardGame.TERMINAL_ROOM)
	assert_eq(d.size(), 1)
	assert_eq(String(d[0]["id"]), id)
	assert_eq(int(d[0]["state"]), CardModule.PROTOTYPE)
	assert_lt(Vector2(d[0]["spot"]).distance_to(Vector2(KitTerm.land_at(t.size.x)) * CardGame.WORLD_PX), 1.0, "under the hatch")
	assert_eq(game._drop_views.size(), 1, "shown on the armory's floor")
	assert_ne(game._drop_views[0].from, Vector2.ZERO, "it falls out of the hatch")
	# Taken with E like any floor chip.
	_unlock()
	_stand(Vector2(d[0]["spot"]) / CardGame.WORLD_PX)
	assert_eq(game.drop_near(), 0)
	game.press(&"interact")
	assert_true(game.card.has(id))
	assert_eq(game.card.module(id).state, CardModule.PROTOTYPE)
	# DEPLOY by E.
	_under(t.deploy_index())
	game.press(&"interact")
	assert_false(t.is_open)
	assert_eq(game.stage_no, 2)


func test_a_price_too_high_is_refused_and_flashes_the_count() -> void:
	await _boot()
	var t := game.terminal
	var price := CardTerminal.gun_price(t.weapon_ids[0])
	game.bits = price - 1
	_under(0)
	assert_false(t.interact())
	assert_true(t.denied(), "the bits count flashes red")
	assert_eq(game.floor_guns.guns.size(), 0)
	assert_eq(game.bits, price - 1)
	var st := {"bits": 5, "weapons": [], "heal": {}, "module": {}, "stage_no": 1}
	assert_ne(KitTerm.wall(t.size.x, st).img.get_data(), KitTerm.wall(t.size.x, st.merged({"deny": true}, true)).img.get_data())
	# A click buys only within reach.
	game.bits = 1000
	_stand(Vector2(KitTerm.entry_at(t.size.x, t.size.y)))
	assert_false(t.click(t.item_rect(0).get_center()))
	assert_eq(game.floor_guns.guns.size(), 0)
	_under(0)
	assert_true(t.click(t.item_rect(0).get_center()))
	assert_eq(game.floor_guns.guns.size(), 1, "M77c: bought onto the floor")
	game.floor_guns.clear()
	# Keys 1-7 are gone.
	assert_false(t.key(_key(KEY_1)))
	assert_false(t.key(_key(KEY_1 + t.deploy_index())))
	assert_true(t.is_open)
	# A chip on the floor: the first DEPLOY asks, the second goes.
	game.drop_chip("gold", -1, CardGame.TERMINAL_ROOM, 0)
	_under(t.deploy_index())
	assert_false(t.interact())
	assert_true(t.is_open)
	assert_true(t.interact())
	assert_false(t.is_open)


# --- the upgrade machine -------------------------------------------------------------------------

func test_random_costs_150_and_hands_the_chip_back_one_state_up() -> void:
	await _boot()
	var t := game.terminal
	game.card.slot_in("gold", -1, 0)
	game.card.slot_in("timer", -1, 2)
	game.bits = 1000
	_by_machine()
	assert_eq(t.near_item(), t.serpent_index())
	game.press(&"interact")
	assert_true(t.rewire, "E by the serpent opens its overlay: the dice is in it")
	var draws := RunState.pick_rng.state
	assert_true(t.click(Vector2(KitTerm.dice_rect(t.size.x).get_center())))
	assert_ne(RunState.pick_rng.state, draws, "one pick_rng draw")
	assert_eq(game.bits, 1000 - Tuning.card_term_up_random_price)
	assert_false(game.card.has("gold"), "pulled from its bay into the socket")
	assert_false(t.flashing.is_empty())
	assert_eq(game.tower.pull_to, Vector2.ZERO, "the tower flew it there")
	assert_eq(t.flash_time(), CardTerminal.FLASH)
	t.time_shift = int((CardTerminal.PULL + CardTerminal.FLASH) * 1000.0) + 50
	await wait_process_frames(3)
	assert_true(t.flashing.is_empty(), "the flash ran out")
	assert_eq(game.card.find("gold"), 0, "the overlay is open: handed straight back into its bay")
	assert_eq(game.card.module("gold").state, CardModule.ONE, "one state up")
	assert_true(game.drops_in(CardGame.TERMINAL_ROOM).is_empty(), "nothing on the floor")
	assert_true("upgrade:gold" in t.bought)
	# Nothing below overclocked: RANDOM has nothing to sell.
	game.card.module("timer").state = CardModule.OVERCLOCKED
	game.card.module("gold").state = CardModule.OVERCLOCKED
	assert_eq(int(t.rows()[t.random_index()]["price"]), -1)


func test_drag_drop_then_confirm_costs_200_cancel_is_free_overclocked_is_refused() -> void:
	await _boot()
	var t := game.terminal
	game.card.slot_in("gold", -1, 0)
	game.card.slot_in("timer", -1, 2)
	game.card.slot_in("booster", -1, 1)
	game.bits = 1000
	_by_machine()
	# The overlay shut: there is no socket, a press on a bay starts no armory drag.
	game._terminal_input(_mouse(game.tower.bay_chip_at(2), MOUSE_BUTTON_LEFT, true))
	assert_false(t.drag_active())
	game._terminal_input(_mouse(game.tower.bay_chip_at(2), MOUSE_BUTTON_LEFT, false))
	game.press(&"interact")
	assert_true(t.rewire)
	var w := t.size.x
	var room := Vector2(game.room_at)
	var sock := Vector2(KitTerm.socket_rect(w).get_center())
	# The mouse takes bay 3's chip: its bay shows empty, the socket lights.
	game._terminal_input(_mouse(game.tower.bay_chip_at(2), MOUSE_BUTTON_LEFT, true))
	assert_true(t.drag_active())
	assert_eq(game.tower.hold_bay, 2)
	assert_true(game.card.has("booster"), "still slotted while it is carried")
	assert_eq(String(t._machine_state(0)["mode"]), "target")
	# Dropped elsewhere: back to its bay.
	game._terminal_input(_mouse(room + Vector2(60, 200), MOUSE_BUTTON_LEFT, false))
	assert_false(t.drag_active())
	assert_eq(game.tower.hold_bay, -1)
	assert_true(t.loaded.is_empty())
	# Dropped on the socket: it waits there with the price and CONFIRM.
	game._terminal_input(_mouse(game.tower.bay_chip_at(2), MOUSE_BUTTON_LEFT, true))
	game._terminal_input(_mouse(room + sock, MOUSE_BUTTON_LEFT, false))
	assert_eq(String(t.loaded.get("id", "")), "booster")
	assert_eq(game.bits, 1000, "nothing paid yet")
	assert_eq(String(t._machine_state(0)["mode"]), "loaded")
	# Right click: back, free.
	game._terminal_input(_mouse(room + sock, MOUSE_BUTTON_RIGHT, true))
	assert_true(t.loaded.is_empty())
	assert_eq(game.tower.hold_bay, -1)
	assert_eq(game.bits, 1000)
	# Esc: the same.
	assert_true(t.load_bay(2))
	assert_true(t.key(_key(KEY_ESCAPE)))
	assert_true(t.loaded.is_empty())
	# Leaving the overlay (E): the same.
	assert_true(t.load_bay(2))
	game.press(&"interact")
	assert_false(t.rewire)
	assert_true(t.loaded.is_empty(), "the overlay shut: it goes back")
	assert_eq(game.tower.hold_bay, -1)
	assert_eq(game.bits, 1000)
	game.press(&"interact")
	assert_true(t.rewire)
	# Overclocked: refused, back to its bay.
	assert_false(t.load_bay(1))
	assert_true(t.denied())
	assert_eq(game.tower.hold_bay, -1)
	# CONFIRM (a click on it): 200 (M113.6), the flash, the chip back in its bay one state up.
	assert_true(t.load_bay(2))
	assert_true(t.click(Vector2(KitTerm.confirm_rect(w).get_center())))
	assert_eq(game.bits, 1000 - Tuning.card_term_up_pick_price)
	assert_eq(Tuning.card_term_up_pick_price, 200)   # M113.6: 150 -> 200
	assert_false(game.card.has("booster"))
	assert_false(t.flashing.is_empty())
	t.finish_flash()
	assert_eq(game.card.find("booster"), 2)
	assert_eq(game.card.module("booster").state, CardModule.OVERCLOCKED)
	game.bits = 1000
	# CONFIRM by a click, too dear: refused.
	game.bits = Tuning.card_term_up_pick_price - 1
	assert_true(t.load_bay(0))
	assert_false(t.click(Vector2(KitTerm.confirm_rect(w).get_center())))
	assert_true(t.denied())
	assert_true(game.card.has("gold"))
	game.bits = 1000
	assert_true(t.click(Vector2(KitTerm.confirm_rect(w).get_center())))
	assert_eq(game.bits, 1000 - Tuning.card_term_up_pick_price)


func test_the_upgraded_chip_is_taken_and_slotted_in_its_new_state() -> void:
	await _boot()
	var t := game.terminal
	game.card.slot_in("gold", -1, 0)
	game.card.slot_in("booster", -1, 1)
	game.bits = 1000
	_by_machine()
	assert_true(t.load_bay(1))
	assert_true(t.buy(t.pick_index()))   # the serpent's overlay shut: the chip lands on the floor
	t.finish_flash()
	# Another chip takes bay 1 meanwhile? No: it stays empty; the chip goes back into it.
	var d: Dictionary = game.dropped.back()
	_unlock()
	_stand(Vector2(d["spot"]) / CardGame.WORLD_PX)
	game.press(&"interact")
	assert_eq(game.card.find("booster"), 1, "back into its own bay")
	assert_eq(game.card.module("booster").state, CardModule.OVERCLOCKED, "in its new state")
	assert_true(game.drops_in(CardGame.TERMINAL_ROOM).is_empty())
	assert_true(is_instance_valid(game.install_fx) and game.install_fx.id == "booster", "re-slotting from the floor plays the acquiring effect")


func test_a_boss_upgrade_is_still_free_and_in_place() -> void:
	await _boot(7, "")
	game.card.slot_in("gold", -1, 0)
	var bits := game.bits
	assert_eq(game.upgrade_random(), 0)
	assert_eq(game.card.module("gold").state, CardModule.ONE, "in its bay, no machine")
	assert_eq(game.bits, bits)


# --- the overclocked chip and the acquiring effect -------------------------------------------------

func test_the_overclocked_chip_is_gold_with_a_heat_line_and_the_prototype_tape_is_small() -> void:
	var cold := KitCard.chip("gold", "RISK", 2)
	var hot := KitCard.chip("gold", "RISK", 2, 3)
	# M82 (v17 batch 2, the one OC chip rule): the heat line is gone (the tube and the comb carry the tier).
	assert_eq(cold.img.get_data(), hot.img.get_data(), "no heat line over the die")
	var gd := KitArt.ramp("gold")
	var pins := 0
	for x in range(1, 21):
		for col: Color in gd:
			if cold.at(x, 23).is_equal_approx(col):
				pins += 1
	assert_gt(pins, 10, "a gold comb of pins")
	assert_ne(cold.img.get_data(), KitCard.chip("gold", "RISK", 1).img.get_data())
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	assert_eq(Tower.heat_of(2, 0), -1, "no heat line under reduce_flashing")
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	assert_eq(Tower.heat_of(1, 0), -1, "only an overclocked chip runs hot")
	# The prototype's tape is a corner strip: the icon's middle shows.
	var proto := KitCard.chip("gold", "RISK", 0)
	var bone := KitArt.ramp("bone")
	var taped := 0
	for y in range(3, 17):
		for x in range(3, 19):
			if proto.at(x, y).is_equal_approx(bone[3]):
				taped += 1
	assert_eq(taped, 0, "no tape over the icon")


func test_the_acquiring_effect_starts_on_every_slot_for_every_module() -> void:
	await _boot(7, "")
	for id in CardModules.ids():
		assert_true(game.card.slot_in(id, 0, 0), "slot %s" % id)
		var fx := game.install_fx
		assert_true(is_instance_valid(fx), "%s: an effect" % id)
		assert_eq(fx.id, id)
		assert_eq(fx.bay, 0)
		assert_almost_eq(fx.duration(), 2.0, 0.26, "M74d: about two seconds")
		assert_false(fx.plain)
		fx.time_shift = int((fx.delay + 0.05) * 1000.0)
		assert_eq(fx.frame(), 0, "%s: the plate opens" % id)
		assert_eq(fx.typed(), "")
		fx.time_shift = int((fx.delay + 0.3) * 1000.0)
		assert_eq(fx.frame(), 1)
		assert_true(fx.typed().length() > 0 and fx.typed().length() < CardModules.title_of(id).length(), "%s: the name types" % id)
		fx.time_shift = int((fx.delay + 0.6) * 1000.0)
		assert_eq(fx.frame(), 2)
		assert_eq(fx.typed(), CardModules.title_of(id).to_upper())
		if id in ["time_reload", "auto_fire", "infinite_ammo", "slow_motion", "teleport", "booster", "lucky_7"]:
			assert_true(fx.hint_shown(), "%s: its hint plays in the room" % id)
		fx.time_shift = int((fx.delay + 1.5) * 1000.0)
		assert_eq(fx.frame(), 2, "M74d: it holds")
		assert_false(fx.hint_shown(), "the room's hint is over")
		fx.time_shift = int((fx.delay + fx.duration() - 0.1) * 1000.0)
		assert_eq(fx.frame(), 3, "then it breaks up")
		fx.time_shift = int((fx.delay + fx.duration() + 0.05) * 1000.0)
		assert_eq(fx.frame(), -1, "and is gone")
		var plate := InstallFx.plate_buf(id, 2, false)
		assert_lt(plate.w, 140, "a small plate: the room's middle stays clear")
		game.card.eject(0)
	assert_false(get_tree().paused, "the fight is never paused")
	# A swap plays it too.
	game.card.slot_in("gold", 0, 0)
	game.card.swap(0, "timer", 0)
	assert_eq(game.install_fx.id, "timer")


func test_under_reduce_flashing_the_plate_just_shows_and_the_room_shows_nothing() -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	await _boot(7, "")
	game.card.slot_in("time_reload", 0, 0)
	var fx := game.install_fx
	assert_true(fx.plain)
	assert_almost_eq(fx.duration(), 2.0, 0.26, "M74d: up about two seconds")
	for age: float in [0.0, 0.2, 0.5, 0.75, 1.5, 1.9]:
		fx.time_shift = int((fx.delay + age) * 1000.0)
		assert_eq(fx.frame(), 2, "no typing, no break-up")
		assert_eq(fx.typed(), "TIME-RELOAD")
		assert_false(fx.hint_shown(), "no room hint")
	fx.time_shift = int((fx.delay + fx.duration() + 0.05) * 1000.0)
	assert_eq(fx.frame(), -1)
	# The machine's flash is short too.
	game.free()
	await _boot()
	assert_eq(game.terminal.flash_time(), CardTerminal.PLAIN_FLASH)
	assert_lt(CardTerminal.PLAIN_FLASH, CardTerminal.FLASH)
