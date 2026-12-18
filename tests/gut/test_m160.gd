extends GutTest
## M160 (owner 2026-12-18): FULL STAGE CLEAR. Every fight room of a stage cleared (not the boss's
## arena) pays once: bits by stage, a heart (or, at full health, more bits); a beat on the map, the
## floor and the banner. All fail before M160 (no CardGame.full_clear).

const TEST_LOG := "user://test_m160_card.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardGame.next_variant = ""


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null


func _boot(stage_no := 1) -> void:
	CardGame.next_seed = 7
	CardGame.next_stage_no = stage_no
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _hp() -> Health:
	return Component.find(game.player, Health) as Health


## Every fight room cleared but the last (returned, not entered).
func _all_but_one() -> StageRoom:
	var rooms := game.fight_rooms()
	for i in rooms.size() - 1:
		rooms[i].cleared = true
	return rooms[rooms.size() - 1]


func _expected(full_hp: bool) -> int:
	return Tuning.card_full_clear_bits_base + Tuning.card_full_clear_bits_per_stage * game.stage_no \
			+ (Tuning.card_full_clear_full_hp_bonus if full_hp else 0)


func test_the_fight_rooms_are_every_room_with_spawns_but_the_boss() -> void:
	await _boot()
	var rooms := game.fight_rooms()
	assert_gt(rooms.size(), 2)
	for r in rooms:
		assert_ne(r.kind, StageRoom.BOSS)
		assert_false(r.spawns.is_empty())
	for r in game.stage.rooms:
		if r.kind == StageRoom.START:
			assert_false(r in rooms, "the start room holds no fight")


func test_not_with_one_room_left() -> void:
	await _boot()
	_all_but_one()
	var before := game.bits
	assert_false(game.full_clear())
	assert_false(game.full_clear_done)
	assert_eq(game.bits, before)
	assert_eq(game.hud.full_clear_at, -1)


func test_the_last_room_cleared_pays_once_at_full_health() -> void:
	await _boot()
	var last := _all_but_one()
	var before := game.bits
	assert_eq(_hp().hp(), _hp().max_hp())
	game.enter_room(last.index, String(last.doors.keys()[0]))
	await wait_physics_frames(3)
	for e in get_tree().get_nodes_in_group(&"enemy"):
		e.free()
	await wait_physics_frames(4)
	assert_true(last.cleared)
	assert_true(game.full_clear_done, "the room-clear path fires it")
	assert_eq(game.bits - before, _expected(true), "bits by stage, plus the full-health bonus")
	assert_gte(game.hud.full_clear_at, 0, "the map lights")
	assert_not_null(_fx(), "the banner")
	var mid := game.bits
	assert_false(game.full_clear(), "once")
	game.enter_room(game.stage.start, "")
	await wait_physics_frames(2)
	game.enter_room(last.index, String(last.doors.keys()[0]))
	await wait_physics_frames(4)
	assert_eq(game.bits, mid, "not again on re-entry")


func _fx() -> Node:
	for n in game.find_children("FullClear", "FullClearFx", true, false):
		return n
	return null


func test_hurt_it_heals_a_heart_instead_of_the_bonus() -> void:
	await _boot()
	_all_but_one().cleared = true
	RunState.invincible = false
	RunState.set(&"_grace_until", -1.0)
	_hp().take(DamageInfo.make(2.0, &"projectile", &"enemy", game.player.global_position))
	var hp := _hp().hp()
	assert_lt(hp, _hp().max_hp())
	var before := game.bits
	assert_true(game.full_clear())
	assert_eq(game.bits - before, _expected(false))
	assert_eq(_hp().hp(), hp + Tuning.card_full_clear_hearts, "a heart back")
	assert_true(_fx().healed)


func test_it_resets_on_the_next_stage() -> void:
	await _boot()
	_all_but_one().cleared = true
	assert_true(game.full_clear())
	game.next_stage()
	await wait_physics_frames(3)
	assert_false(game.full_clear_done)
	assert_eq(game.hud.full_clear_at, -1)
	assert_false(game.full_clear(), "the new stage's rooms are not cleared")


func test_never_in_the_tutorial_or_a_stage_without_fights() -> void:
	await _boot()
	for r in game.stage.rooms:
		r.cleared = true
	for r in game.stage.rooms:
		r.spawns = []
	assert_eq(game.fight_rooms().size(), 0)
	assert_false(game.full_clear(), "0 fight rooms: nothing")


func test_reduce_flashing_shows_steady_states() -> void:
	await _boot()
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	_all_but_one().cleared = true
	assert_true(game.full_clear())
	assert_null(game.world.get_node_or_null("FullClearPulse"), "no floor pulse")
	var fx := _fx() as FullClearFx
	assert_not_null(fx)
	fx.time_shift = 1000
	assert_lt(fx.since(), FullClearFx.LIFE)
	await wait_frames(2)
	assert_true(is_instance_valid(fx), "it shows still and goes at its end")
