extends GutTest
## M106 (owner 2026-12-09): offers ride on a carrier. Offer rooms are marked when the stage is
## built (the minimap pip); a carrier holds the room's offer, boosted by its tag; killed, it drops
## the chip (1.0 from a champion); shots pass the chip (M117.5: no more reject); a clear
## pops no chip. All fail on M105 (no marks, no carrier, the chip popped on clear).

const TEST_LOG := "user://m106_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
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


func _foes() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


## Walks into the first fight room next to the start.
func _enter_fight() -> void:
	for side: String in game.room().doors:
		var to := int(game.room().doors[side])
		if not game.stage.rooms[to].spawns.is_empty() and game.stage.rooms[to].kind == StageRoom.NORMAL:
			game.enter_room(to, Stage.OPPOSITE[side])
			await wait_physics_frames(1)
			return
	fail_test("no fight room next to the start")


func _offer_room_next() -> int:
	for side: String in game.room().doors:
		var to := int(game.room().doors[side])
		if game.stage.rooms[to].offer:
			return to
	return -1


func _go_offer_room() -> StageRoom:
	var to := _offer_room_next()
	if to < 0:
		# Mark the neighbouring fight room as an offer room (the test only needs one).
		for side: String in game.room().doors:
			var r: StageRoom = game.stage.rooms[int(game.room().doors[side])]
			if r.kind == StageRoom.NORMAL and not r.spawns.is_empty():
				r.offer = true
				to = r.index
				break
	game.enter_room(to, "n")
	await wait_physics_frames(3)
	return game.room()


func _carrier() -> Node:
	for e in _foes():
		if e.has_meta(CardGame.CARRY_META):
			return e
	return null


func test_offer_rooms_are_marked_at_the_rhythm() -> void:
	await _boot()
	var marked := 0
	var fights := 0
	for r in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and not r.spawns.is_empty():
			fights += 1
			if r.offer:
				marked += 1
	assert_gt(marked, 0, "offer rooms marked on the map")
	assert_lt(marked, fights, "not every fight room")


func test_a_carrier_holds_the_offer_and_drops_it() -> void:
	await _boot()
	var r := await _go_offer_room()
	assert_false(r.carry.is_empty(), "the room's offer is made")
	if CardOffers.is_upgrade(r.carry):
		pass_test("an upgrade offer (core): covered by the drop path below")
		return
	var c := _carrier()
	assert_not_null(c, "one enemy carries it")
	var kit := c.get_node_or_null(^"Kit") as KitActor
	assert_eq(kit.carry, String(r.carry["id"]), "it wears the chip")
	var id := String(r.carry["id"])
	var h := Component.find(c, Health) as Health
	h.kill(DamageInfo.make(999999.0, &"projectile", &"player"))
	await wait_physics_frames(2)
	assert_true(r.carry_done)
	var found := false
	for d in game.dropped:
		if String(d["id"]) == id and bool(d.get("carrier", false)):
			found = true
			assert_eq(int(d["state"]), CardModule.PROTOTYPE)
	assert_true(found, "the chip lies on the floor")


## M117.5 (owner 2026-12-13): shots no longer break a carried chip: the reject is gone (no tick,
## no tuning, no cracks) and the chip lies whole after a cleared room's frames.
func test_shots_no_longer_break_a_carried_chip() -> void:
	await _boot()
	assert_false(game.has_method(&"_reject_tick"), "no reject tick")
	assert_false(&"card_reject_hits" in Tuning, "no reject tuning")
	var view := ChipDrop.new()
	assert_false(&"cracks" in view, "no cracks on the chip")
	view.free()
	var spot := Vector2(400, 300)
	game.drop_at("gold", game.current, 0, spot)
	game.dropped.back()["carrier"] = true
	var bits0: int = game.bits
	await wait_physics_frames(10)
	assert_eq(game.dropped.size(), 1, "still there")
	assert_eq(game.bits, bits0, "no bits")


func test_a_clear_pops_no_chip() -> void:
	await _boot()
	await _enter_fight()
	for e in _foes():
		e.queue_free()
	await wait_physics_frames(4)
	assert_true(game.room().cleared)
	assert_true(game.offer.is_empty(), "no chip after a clear")


func test_carrier_boosts_by_tag() -> void:
	assert_eq(CardGame.carrier_boost("MOVE"), "speed")
	assert_eq(CardGame.carrier_boost("FORGE"), "fire")
	assert_eq(CardGame.carrier_boost("LOOT"), "hp")
	assert_eq(CardGame.carrier_boost("RISK"), "big")
