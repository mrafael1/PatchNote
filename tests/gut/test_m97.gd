extends GutTest
## M97 (playtest bug fixes): a fused hand takes a floor gun into its free slot at once; a room
## left before it was cleared keeps its dead dead; a dropped module keeps what it was building.
## Built on M77c's harness:
## M77c: the owner's playtest of M77 (2026-12-04). A replaced gun drops to the floor (kept as it
## was) and E on a floor gun swaps it with the gun in hand, everywhere: a floor gun, the Locked
## room's cache gun, the armory and the Shop (both drop what they sell). Fusion has no rank
## condition; Evolve's prototype evolves the gun in hand at once, its 1.0 speeds the dash's
## recovery. Danger as red bars on the Mutation banner, Gold's coin and Lucky 7's red icon, the
## offer line, the Evolve breadboard's "D". Real input where it can be (E, G, the dash key).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m97_check/runs.jsonl"
const KEYS: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right", &"interact", &"shoot", &"dash"]

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	for a in KEYS:
		if InputMap.has_action(a):
			Input.action_release(a)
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


func _boot(seed_n := 7) -> void:
	CardGame.next_stage_no = maxi(1, CardGame.next_stage_no)   # M85: stage 1, the old first stage, unless a later one is asked (the run starts at the KEY STAGE, 0)
	CardGame.next_seed = seed_n
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _slot(id: String, state := 0) -> CardModule:
	assert_true(game.card.slot_in(id, -1, state), "slot %s" % id)
	return game.card.module(id)


func _lo() -> Loadout:
	return game.loadout()


func _hand(ids: Array, ranks: Array = []) -> void:
	var lo := _lo()
	lo.clear()
	for i in ids.size():
		var r := int(ranks[i]) if i < ranks.size() else 1
		if i == 0:
			lo.replace_slot(0, StringName(ids[i]), r)
		else:
			lo.set_weapon(StringName(ids[i]), r)
	lo.active = 0
	game.lend_magazines()


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	await wait_physics_frames(2)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await wait_physics_frames(2)


## The floor gun `id` of the room shown now (-1 none).
func _floor(id: String) -> int:
	for i in game.floor_guns.guns.size():
		var d: Dictionary = game.floor_guns.guns[i]
		if String(d["gun"]) == id and int(d["room"]) == game.here():
			return i
	return -1


func _unlock() -> void:
	for d in game.floor_guns.guns:
		d["lock"] = 0


# --- 1. fusion then a floor gun ------------------------------------------------------------------

func test_after_a_fusion_e_fills_the_free_slot_in_the_same_room() -> void:
	await _boot()
	_slot("fusion", CardModule.PROTOTYPE)
	_hand(["pistol", "laser"], [1, 1])
	await wait_physics_frames(2)
	await _key(CardGame.MODULE_KEYS[game.module_key("fusion")])
	assert_eq(_lo().slots.size(), 1, "fused")
	var spot := game.player.global_position + Vector2(40, 0)
	game.floor_guns.place("revolver", game.current, spot)
	game.player.global_position = spot
	await wait_physics_frames(2)
	await _key(KEY_E)
	assert_eq(_lo().slots.size(), 2, "the revolver fills the second slot")
	assert_eq(String(_lo().slots[1].def.id), "revolver")
	await _key(KEY_2)
	assert_eq(_lo().active, 1, "and it can be drawn")


# --- 2. a room left before it is cleared keeps its dead dead -------------------------------------

func _foes() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


## The first fight room with at least `n` spawns (-1 none).
func _fight_room(n: int) -> int:
	for r: StageRoom in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and r.spawns.size() >= n and r.index != game.current:
			return r.index
	return -1


func test_walking_out_and_back_in_does_not_respawn_the_killed() -> void:
	await _boot()
	var fight := _fight_room(3)
	assert_gt(fight, -1, "a fight room")
	var home := game.current
	game.enter_room(fight, "")
	await wait_physics_frames(3)
	var foes := _foes()
	var n := foes.size()
	assert_gt(n, 2)
	for e in foes.slice(0, 2):
		var h := Component.find(e, Health) as Health
		h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
	await wait_physics_frames(3)
	assert_false(game.room().cleared, "not cleared yet")
	assert_eq(game.room().killed.size(), 2, "two kills remembered")
	var kills := game.kills
	game.enter_room(home, "")
	await wait_physics_frames(3)
	game.enter_room(fight, "")
	await wait_physics_frames(3)
	assert_eq(_foes().size(), n - 2, "only the survivors come back")
	assert_eq(game.kills, kills)


# --- 3. a dropped module keeps what it was building ---------------------------------------------

func test_a_dropped_bank_comes_back_with_its_balance() -> void:
	await _boot()
	game.card.slot_in("bank", 0)
	game.bits = 1000
	await wait_physics_frames(1)
	var bank := game.card.module("bank")
	bank.set(&"balance", 120)
	bank.set(&"banked", 150)
	var wallet := game.bits
	game.offer = {"id": "flask", "flavour": "drop", "state": 0}
	assert_true(game._swap_offer(0, Vector2.ZERO), "the flask takes the bank's bay")
	assert_eq(game.bits, wallet, "dropping it pays nothing out")
	var i := -1
	for j in game.dropped.size():
		if String(game.dropped[j]["id"]) == "bank":
			i = j
	assert_gt(i, -1, "the bank's chip lies in the room")
	game.dropped[i]["lock"] = 0
	game.card.eject(0)
	assert_true(game.take_drop(i), "taken back")
	bank = game.card.module("bank")
	assert_eq(int(bank.get(&"balance")), 120, "its balance came back")
	assert_eq(int(bank.get(&"banked")), 150)
	assert_true(game.card.carried.is_empty())


func test_a_dropped_level_up_keeps_its_level() -> void:
	await _boot()
	game.card.slot_in("level_up", 0)
	var lv := game.card.module("level_up")
	(lv.get(&"meter") as RefCounted).set(&"level", 4)
	(lv.get(&"meter") as RefCounted).set(&"gems", 7)
	game.offer = {"id": "flask", "flavour": "drop", "state": 0}
	assert_true(game._swap_offer(0, Vector2.ZERO))
	game.card.eject(0)
	game.dropped.back()["lock"] = 0
	assert_true(game.take_drop(game.dropped.size() - 1))
	lv = game.card.module("level_up")
	assert_eq(int((lv.get(&"meter") as RefCounted).get(&"level")), 4, "the level stays")
	assert_eq(int((lv.get(&"meter") as RefCounted).get(&"gems")), 7)
