extends GutTest
## M117.6 (owner feedback 2026-12-13, Grapple): the hook reels in what lies on the floor (a heart
## taken as it arrives, a chip and the core brought to the player's feet); YEET's crate is held over
## the head and a click throws it at the aim for Tuning.card_yeet_damage (5 now); IDENTITY THEFT's
## crown makes the player bigger and keeps CROWN RUSH while it is worn. Every test here fails on the
## tree before M117.6 (the hook passed over pickups, grab_crate threw the crate itself with 3
## damage, the crown changed neither the size nor the rush).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m117_6_check/runs.jsonl"
const DT := 1.0 / 60.0

var game: CardGame
var _taken: Array[StringName] = []


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	_taken = []


func after_each() -> void:
	if EventBus.pickup_taken.is_connected(_on_taken):
		EventBus.pickup_taken.disconnect(_on_taken)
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


func _on_taken(kind: StringName, _id: StringName) -> void:
	_taken.append(kind)


func _boot(seed_n := 7) -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = seed_n
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


## Every enemy dies, then the floor is swept (their bits must not stand in the hook's way).
func _clear_room() -> void:
	for round_n in 3:
		for e in get_tree().get_nodes_in_group(&"enemy"):
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
		await wait_physics_frames(4)
	for p in get_tree().get_nodes_in_group(&"enemy_projectile"):
		p.queue_free()
	for p in get_tree().get_nodes_in_group(&"pickup"):
		p.queue_free()
	await wait_physics_frames(2)


func _at(id: String, bay: int, state := 0) -> CardModule:
	assert_true(game.card.slot_in(id, bay, state), "slot %s in bay %d" % [id, bay])
	return game.card.module(id)


func _pin() -> PlayerInput:
	return game.player.get(&"input") as PlayerInput


func _me() -> Vector2:
	return game.player.global_position


func _hook_gone(gr: CardModule) -> void:
	for i in 80:
		if not is_instance_valid(gr.get(&"hook")):
			break
		await wait_physics_frames(1)


func _throw(gr: CardModule, dir: Vector2) -> void:
	gr.set(&"cooldown", 0.0)
	assert_true(bool(gr.call(&"throw", dir)), "the hook flies")


# --- 1. the hook grabs things -------------------------------------------------------------------

func test_the_hook_reels_a_heart_in_and_it_is_taken_as_it_arrives() -> void:
	await _boot()
	await _clear_room()
	var gr := _at("grapple", 0)
	game.drop_heart(_me() + Vector2(260, -6))
	await wait_physics_frames(2)
	var hearts := get_tree().get_nodes_in_group(&"pickup")
	assert_eq(hearts.size(), 1, "a heart lies out of the pickup's own pull")
	var heart := hearts[0] as Pickup
	EventBus.pickup_taken.connect(_on_taken)
	_throw(gr, Vector2.RIGHT)
	var rode := false
	for i in 80:
		if not is_instance_valid(gr.get(&"hook")):
			break
		var h := gr.get(&"hook") as GrappleHook
		if h.phase == "reel" and is_instance_valid(heart):
			rode = rode or heart.global_position.distance_to(h.head) < 1.0
		await wait_physics_frames(1)
	assert_true(rode, "the heart rides the hook")
	assert_eq(int(gr.get(&"reels")), 1, "reeled")
	assert_false(is_instance_valid(heart) and not heart.is_queued_for_deletion(), "it is gone...")
	assert_true(&"heal" in _taken, "...taken through the normal pickup path")
	assert_eq(int(gr.get(&"zips")), 0, "the hook caught it, no wall pull")


func test_the_hook_reels_a_chip_to_the_players_feet_for_e() -> void:
	await _boot()
	await _clear_room()
	var gr := _at("grapple", 0)
	game.drop_at("booster", game.here(), 0, _me() + Vector2(270, 0))
	var d := game.dropped.back() as Dictionary
	d["lock"] = 0
	assert_eq(game.drop_near(), -1, "out of reach")
	_throw(gr, Vector2.RIGHT)
	await _hook_gone(gr)
	assert_eq(int(gr.get(&"reels")), 1, "reeled")
	var feet := (_me() + Tuning.card_hook_drop_at).round()
	assert_almost_eq(Vector2(d["spot"]).distance_to(feet), 0.0, 1.0, "the chip lies at the player's feet")
	assert_eq(game.drop_near(), game.dropped.find(d), "E takes it from here")
	var view: ChipDrop = null
	for v in game._drop_views:
		if v.id == "booster":
			view = v
	assert_not_null(view)
	assert_eq(view.position, Vector2(game.room_at) + (feet / CardGame.WORLD_PX).round(), "its view came along")


func test_the_hook_brings_the_core_in_and_it_is_taken_at_the_feet() -> void:
	await _boot()
	await _clear_room()
	var gr := _at("grapple", 0)
	game.core = {"room": game.here(), "spot": (_me() + Vector2(0, 260)).round(), "lock": 0}
	game.call(&"_show_core")
	await wait_physics_frames(1)
	var cores := game.cores_taken
	_throw(gr, Vector2.DOWN)
	await _hook_gone(gr)
	await wait_physics_frames(2)
	assert_eq(int(gr.get(&"reels")), 1)
	assert_eq(game.cores_taken, cores + 1, "walked onto at the feet: taken")


func test_an_enemy_met_first_still_wins_over_a_pickup_behind_it() -> void:
	await _boot()
	await _clear_room()
	var gr := _at("grapple", 0)
	var foe := CardFoes.spawn("beetle", _me() + Vector2(150, -6)) as Node2D
	await wait_physics_frames(2)
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	foe.global_position = _me() + Vector2(150, -6)
	game.drop_heart(_me() + Vector2(300, -6))
	await wait_physics_frames(2)
	_throw(gr, Vector2.RIGHT)
	await _hook_gone(gr)
	assert_eq(int(gr.get(&"hits")), 1, "the enemy is bitten")
	assert_eq(int(gr.get(&"reels")), 0, "the heart behind it stays")


# --- 2. YEET: hold the crate, click to throw it ---------------------------------------------------

func test_yeet_holds_the_crate_and_a_click_throws_it_at_the_cursor_for_five() -> void:
	await _boot()
	await _clear_room()
	var gr := _at("grapple", 0)
	var cr := _at("crates", 1)
	assert_true(game.card.has_combo(CardCombos.YEET))
	assert_eq(Tuning.card_yeet_damage, 5.0, "owner: the thrown crate hits harder")
	var p := Vector2i((_me() / Tuning.TILE).floor())
	(game.memo.get_or_add("crates", {}) as Dictionary)[game.current] = [[p.x + 4, p.y, "", false]]
	cr.call(&"_show", game.room())
	var crate := (cr.call(&"standing") as Array)[0] as CardCrate
	var foe := CardFoes.spawn("beetle", _me() + Vector2(0, -220)) as Node2D
	await wait_physics_frames(2)
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	foe.global_position = _me() + Vector2(0, -220)
	var h := Component.find(foe, Health) as Health
	h.base_max_hp = 500.0
	h.hp_ratio = 1.0
	var hp := h.hp()
	_throw(gr, (crate.position - (_me() + Vector2(0, -6))).normalized())
	await _hook_gone(gr)
	var held := cr.get(&"held") as CrateThrow
	assert_true(is_instance_valid(held), "reeled in and held")
	assert_eq(held.phase, "held")
	assert_eq(int(cr.get(&"broken")), 0, "not thrown by itself")
	assert_eq((cr.call(&"in_air") as Array).size(), 0)
	assert_true(bool(game.player.get(&"fire_locked")), "the guns wait while it is held")
	await wait_physics_frames(3)
	assert_almost_eq(held.global_position.distance_to(_me() + CrateThrow.HOLD), 0.0, 2.0, "over the head, following")
	# The click: fire pressed with the aim up (the real input rewrites it every tick: set, then tick).
	_pin().fire = false
	cr.tick(DT)
	_pin().fire = true
	_pin().aim_dir = Vector2.UP
	cr.tick(DT)
	assert_eq((cr.call(&"in_air") as Array).size(), 1, "the click throws it")
	assert_lt(held.dir.distance_to(Vector2.UP), 0.001, "toward the cursor")
	assert_true(bool(game.player.get(&"fire_locked")), "the throwing click shoots nothing")
	_pin().fire = false
	cr.tick(DT)
	assert_false(bool(game.player.get(&"fire_locked")), "let go: the guns are back")
	for i in 40:
		if int(cr.get(&"broken")) > 0:
			break
		await wait_physics_frames(1)
	assert_eq(int(cr.get(&"thrown_hits")), 1, "it broke on the enemy")
	assert_almost_eq(h.hp(), hp - 5.0, 0.001, "for 5")


func test_a_held_crate_goes_back_to_its_tile_when_yeet_breaks() -> void:
	await _boot()
	await _clear_room()
	var gr := _at("grapple", 0)
	var cr := _at("crates", 1)
	var p := Vector2i((_me() / Tuning.TILE).floor())
	(game.memo.get_or_add("crates", {}) as Dictionary)[game.current] = [[p.x + 4, p.y, "", false]]
	cr.call(&"_show", game.room())
	var crate := (cr.call(&"standing") as Array)[0] as CardCrate
	var held: Variant = gr.call(&"grab_crate", crate, Vector2.RIGHT)
	gr.call(&"crate_arrived", held)
	assert_true(is_instance_valid(cr.get(&"held")))
	game.card.eject(0)
	cr.tick(DT)
	assert_false(is_instance_valid(cr.get(&"held")), "Grapple ejected: put down")
	assert_eq((cr.call(&"standing") as Array).size(), 1, "back on its tile, unbroken")
	assert_eq(int(cr.get(&"broken")), 0)
	assert_false(bool(game.player.get(&"fire_locked")), "the guns are back")


# --- 3. IDENTITY THEFT: the crown makes the player bigger and keeps the rush --------------------

func test_the_stolen_crown_makes_the_player_bigger_and_rushes_until_it_falls() -> void:
	await _boot()
	await _clear_room()
	_at("grapple", 0)
	var champ := _at("champion", 1)
	var kit := game.player.get_node(^"Kit") as KitActor
	assert_eq(kit.px, KitActor.PX)
	champ.set(&"_want", 1)
	var foe := CardFoes.spawn("beetle", _me() + Vector2(150, 0)) as Node2D
	await wait_physics_frames(2)
	assert_true(bool(champ.call(&"steal", foe)), "the crown is stolen")
	assert_eq(kit.px, 4.0, "drawn as big as a champion")
	assert_almost_eq(game.crown_rush(), Tuning.card_crown_rush, 0.0001, "CROWN RUSH")
	RunState.game_time += Tuning.card_crown_rush_s + 2.0
	champ.tick(DT)
	assert_almost_eq(game.crown_rush(), Tuning.card_crown_rush, 0.0001, "still on past its 3 s while worn")
	assert_true(champ.guard_hit(DamageInfo.make(1.0, &"contact", &"enemy", _me())), "a hit knocks it off")
	assert_eq(kit.px, KitActor.PX, "back to size")
	RunState.game_time += Tuning.card_crown_rush_s + 0.5
	champ.tick(DT)
	assert_eq(game.crown_rush(), 0.0, "the rush ends after the bounty's own")
	# Ejected with a crown on: both go at once.
	champ.set(&"_want", 1)
	var foe2 := CardFoes.spawn("beetle", _me() + Vector2(-150, 0)) as Node2D
	await wait_physics_frames(2)
	assert_true(bool(champ.call(&"steal", foe2)))
	assert_eq(kit.px, 4.0)
	game.card.eject(1)
	assert_eq(kit.px, KitActor.PX, "ejected: back to size")
	assert_eq(game.crown_rush(), 0.0, "and no rush")
