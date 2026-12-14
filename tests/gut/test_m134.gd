extends GutTest
## M134 (owner go 2026-12-15, FUTURE_MODULES "Second brainstorm"): the CURSOR module (CONTROL, keyed):
## the mouse pointer is a body in the room. PROTOTYPE it pokes what it touches (1, each enemy once a
## second); 1.0 a poke stuns 0.3 s (never a boss) and the drag key moves pickups and crates;
## OVERCLOCKED the drag lifts a common enemy (never an elite or a boss); evolved a dragged box pokes
## and stuns every enemy inside, then waits. Nothing over the HUD, nothing in a STRATEGY MODE turn
## fight. Every test fails on the M133 tree (no cursor module, no KEYED entry, no CursorFx, no
## CardGame.hud_at).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m134_check/runs.jsonl"


## A boss's body: an "enemy" that says card_boss.
class FakeBoss:
	extends Node2D
	var card_boss := true


var game: CardGame
var _follow: Node2D          ## the pointer sits on this enemy every physics frame
var _follow_o: CardModule


func before_each() -> void:
	SaveGame.go_inert()
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	_follow = null
	if get_tree().physics_frame.is_connected(_pin_pointer):
		get_tree().physics_frame.disconnect(_pin_pointer)
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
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
	game.legend_show.manual = true
	await _kill_all()
	for p in get_tree().get_nodes_in_group(&"pickup"):
		p.get_parent().remove_child(p)
		p.queue_free()
	get_tree().physics_frame.connect(_pin_pointer)
	await wait_physics_frames(1)


func _pin_pointer() -> void:
	if is_instance_valid(_follow) and _follow_o != null:
		_follow_o.set(&"pointer", _follow.global_position)


func _foes() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


func _kill_all() -> void:
	for round_n in 3:
		for e in _foes():
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position, &""))
		await wait_physics_frames(4)
	for p in get_tree().get_nodes_in_group(&"enemy_projectile"):
		p.queue_free()
	await wait_physics_frames(1)


func _slot(id: String, bay: int, state := 0) -> CardModule:
	assert_true(game.card.slot_in(id, bay, state), "slot %s in bay %d" % [id, bay])
	return game.card.module(id)


func _me() -> Vector2:
	return game.player.global_position


## A tough beetle at `off` from the player (500 HP).
func _foe(off: Vector2, kind := "beetle") -> Node2D:
	game.room().cleared = false
	var foe := CardFoes.spawn(kind, _me() + off) as Node2D
	await wait_physics_frames(2)
	var h := Component.find(foe, Health) as Health
	h.base_max_hp = 500.0
	h.hp_ratio = 1.0
	return foe


func _hp(n: Node) -> float:
	return (Component.find(n, Health) as Health).hp()


func _drop(off: Vector2) -> Pickup:
	var before := get_tree().get_nodes_in_group(&"pickup").size()
	game._drop(&"gem", _me() + off)
	await wait_physics_frames(1)
	var nodes := get_tree().get_nodes_in_group(&"pickup")
	assert_eq(nodes.size(), before + 1, "the pickup lies on the floor")
	return nodes[nodes.size() - 1] as Pickup


# --- 1. the module, its key and its art ----------------------------------------------------------

func test_cursor_is_a_keyed_control_module_with_teeth_art_and_three_widgets() -> void:
	assert_true(CardModules.has("cursor"))
	assert_eq(CardModules.tag_of("cursor"), "CONTROL")
	assert_eq(CardModules.title_of("cursor"), "Cursor")
	assert_false(CardModules.replaces_dash("cursor"), "the dash stays the dash (right click)")
	assert_true("cursor" in CardGame.KEYED, "its drag takes a module key")
	assert_eq(CardCombos.edge_colours("cursor"), ["cyan", "mint"] as Array[String])
	assert_true(KitStates.COLOUR.has("cursor") and KitStates.PLATES.has("cursor") and "cursor" in KitStates.BY_LEVEL)
	assert_true(KitStates.KEYS.has("cursor"), "the overclock keeps its key cap")
	assert_gt(KitCard.icon("cursor", "CONTROL").count(), 40, "its icon draws")
	var s := {"on": true}
	var a := KitCard.widget("cursor", s, 0.2, 0).img.get_data()
	var b := KitCard.widget("cursor", s, 0.2, 1).img.get_data()
	var c := KitCard.widget("cursor", s, 0.2, 2).img.get_data()
	assert_ne(a, b, "1.0 adds the hand lamp")
	assert_ne(b, c, "OVERCLOCKED adds the lift lamp")
	assert_ne(KitCard.widget("cursor", {"on": true, "grab": "item"}, 0.0, 1).img.get_data(), KitCard.widget("cursor", {"on": true}, 0.0, 1).img.get_data(), "the hand lamp lights on a drag")
	assert_ne(KitCard.widget("cursor", {"on": true, "grab": "foe"}, 0.0, 2).img.get_data(), KitCard.widget("cursor", {"on": true}, 0.0, 2).img.get_data(), "the lift lamp lights")
	assert_ne(KitCard.widget("cursor", {"on": true, "evo": true}, 0.0, 2).img.get_data(), KitCard.widget("cursor", {"on": true}, 0.0, 2).img.get_data(), "the selection box")
	assert_ne(KitCard.widget("cursor", {"on": true, "poke": true}, 0.0, 0).img.get_data(), KitCard.widget("cursor", {"on": true}, 0.0, 0).img.get_data(), "a poke shows")


# --- 2. the poke ---------------------------------------------------------------------------------

func test_the_pointer_over_an_enemy_pokes_it_once_a_second() -> void:
	await _boot()
	var o := _slot("cursor", 0)
	var foe := await _foe(Vector2(220, 0))
	_follow = foe
	_follow_o = o
	await wait_physics_frames(3)
	assert_eq(_hp(foe), 499.0, "a poke: 1")
	assert_eq(int(o.get(&"pokes")), 1)
	assert_eq(get_tree().get_nodes_in_group(&"card_cursor_fx").size(), 1, "the pointer's looks")
	await wait_physics_frames(40)
	assert_eq(_hp(foe), 499.0, "not again within the second")
	await wait_physics_frames(25)
	assert_eq(_hp(foe), 498.0, "a second later: again")
	assert_false(bool(o.call(&"stunned", foe)), "PROTOTYPE never stuns")
	_follow = null
	o.set(&"pointer", _me() + Vector2(-200, 0))
	await wait_physics_frames(70)
	assert_eq(_hp(foe), 498.0, "away from it: nothing")


func test_one_point_oh_stuns_a_poked_enemy_briefly_and_never_a_boss() -> void:
	await _boot()
	var o := _slot("cursor", 0, CardModule.ONE)
	var foe := await _foe(Vector2(220, 0))
	o.set(&"pointer", foe.global_position)
	await wait_physics_frames(2)
	assert_eq(_hp(foe), 499.0)
	assert_true(bool(o.call(&"stunned", foe)), "1.0: the poke stuns")
	assert_eq(foe.process_mode, Node.PROCESS_MODE_DISABLED, "it stops")
	o.set(&"pointer", _me() + Vector2(-200, 0))
	await wait_physics_frames(roundi(Tuning.card_cursor_stun_s * 60.0) + 3)
	assert_false(bool(o.call(&"stunned", foe)), "0.3 s later it wakes")
	assert_ne(foe.process_mode, Node.PROCESS_MODE_DISABLED)
	var boss := FakeBoss.new()
	game.world.add_child(boss)
	boss.add_to_group(&"enemy")
	o.call(&"_stun", boss, 1.0)
	assert_false(bool(o.call(&"stunned", boss)), "never a boss")
	assert_false(bool(o.call(&"liftable", boss)), "nor is a boss lifted")
	boss.remove_from_group(&"enemy")
	boss.free()


func test_nothing_over_the_hud_or_off_the_floor() -> void:
	await _boot()
	var o := _slot("cursor", 0)
	var floor_p := _me() + Vector2(220, 0)
	assert_true(bool(o.call(&"acts_at", floor_p)), "the room's floor")
	var tower := (Vector2(4, 40) - Vector2(game.room_at)) * CardGame.WORLD_PX
	assert_false(bool(o.call(&"acts_at", tower)), "the tower")
	assert_false(bool(o.call(&"acts_at", Vector2(20, 20))), "the wall")
	# The passives bar over the floor: the HUD wins.
	game.buff_bar.position = Vector2(game.room_at) + floor_p / CardGame.WORLD_PX - Vector2(2, 2)
	assert_true(game.hud_at(Vector2(game.room_at) + floor_p / CardGame.WORLD_PX), "the bar there")
	assert_false(bool(o.call(&"acts_at", floor_p)), "under the HUD: no body")


## M134.1 (owner 2026-12-15): Cursor is a BONUS in STRATEGY MODE: nothing while your turn holds the
## world (it lets go), its pokes on the enemies' turn (real time).
func test_a_bonus_in_a_strategy_mode_turn_fight_on_the_enemies_turn_only() -> void:
	await _boot()
	game.legends_shown[CardCombos.STRATEGY_MODE] = true
	var ids := ["slow_motion", "anticipation", "path"]
	var bays := [0, 2, 3]
	for i in 3:
		assert_true(game.card.slot_in(ids[i], int(bays[i])))
	var o := _slot("cursor", 1, CardModule.OVERCLOCKED)
	var foe := await _foe(Vector2(300, 0))
	for i in 200:
		if game.strategy.your_turn():
			break
		await wait_physics_frames(1)
	assert_true(game.turn_fight())
	var hp := _hp(foe)
	o.set(&"pointer", foe.global_position)
	o.set(&"held", true)
	await wait_physics_frames(5)
	assert_eq(_hp(foe), hp, "your turn: no poke")
	assert_eq(String(o.get(&"grab_kind")), "", "and no lift")
	assert_eq(int(o.get(&"pokes")), 0)
	o.set(&"held", false)
	game.strategy.end_turn()
	for i in 30:
		await wait_physics_frames(1)
		o.set(&"pointer", foe.global_position)
		if int(o.get(&"pokes")) > 0:
			break
	assert_gt(int(o.get(&"pokes")), 0, "the enemies' turn: it pokes")
	assert_lt(_hp(foe), hp)


# --- 3. the drag ---------------------------------------------------------------------------------

func test_prototype_cannot_drag_one_point_oh_drags_a_pickup_onto_free_floor() -> void:
	await _boot()
	var o := _slot("cursor", 0)
	var bit := await _drop(Vector2(260, 0))
	var from := bit.global_position
	o.set(&"pointer", from)
	o.set(&"held", true)
	await wait_physics_frames(2)
	o.set(&"pointer", from + Vector2(0, 60))
	await wait_physics_frames(2)
	assert_eq(String(o.get(&"grab_kind")), "", "PROTOTYPE: no drag")
	assert_eq(bit.global_position, from, "the bit stays")
	o.set(&"held", false)
	await wait_physics_frames(1)
	game.card.eject(0)
	o = _slot("cursor", 0, CardModule.ONE)
	o.set(&"pointer", from)
	o.set(&"held", true)
	await wait_physics_frames(2)
	assert_eq(String(o.get(&"grab_kind")), "item", "1.0: the drag takes the bit")
	var to := from + Vector2(0, 60)
	assert_true(bool(o.call(&"free_floor", to)))
	o.set(&"pointer", to)
	await wait_physics_frames(2)
	assert_almost_eq(bit.global_position.distance_to(to), 0.0, 0.5, "it follows the pointer")
	# Over a wall it waits at the last free spot.
	o.set(&"pointer", Vector2(to.x, 10.0))
	await wait_physics_frames(2)
	assert_almost_eq(bit.global_position.distance_to(to), 0.0, 0.5, "never off the free floor")
	o.set(&"pointer", to)
	o.set(&"held", false)
	await wait_physics_frames(2)
	assert_eq(String(o.get(&"grab_kind")), "", "let go")
	assert_ne(bit.process_mode, Node.PROCESS_MODE_DISABLED, "its own life again")
	assert_almost_eq(bit.global_position.distance_to(to), 0.0, 1.0, "where it was let go")
	assert_eq(int(o.get(&"drags")), 1)


func test_one_point_oh_drags_a_crate_as_a_body() -> void:
	await _boot()
	var crates := _slot("crates", 1)
	var o := _slot("cursor", 0, CardModule.ONE)
	for n: CardCrate in crates.call(&"standing"):
		n.queue_free()
	(crates.get(&"_nodes") as Array).clear()
	var crate := CardCrate.new()
	crate.position = (_me() + Vector2(-220, 0)).round()
	game.world.add_child(crate)
	(crates.get(&"_nodes") as Array).append(crate)
	await wait_physics_frames(2)
	var from := crate.position
	o.set(&"pointer", from)
	o.set(&"held", true)
	await wait_physics_frames(2)
	assert_eq(String(o.get(&"grab_kind")), "crate")
	o.set(&"pointer", from + Vector2(0, 50))
	await wait_physics_frames(2)
	assert_almost_eq(crate.position.distance_to(from + Vector2(0, 50)), 0.0, 1.5, "it follows the pointer")
	# Into the wall: it stops against it, never inside.
	o.set(&"pointer", Vector2(crate.position.x, -200.0))
	await wait_physics_frames(2)
	assert_gt(crate.position.y - CardCrate.SIZE.y / 2.0, StageRoom.floor_rect().position.y - Tuning.TILE, "stopped by the wall")
	o.set(&"held", false)
	await wait_physics_frames(1)
	assert_eq(String(o.get(&"grab_kind")), "")
	assert_eq(crate.collision_mask, 0, "the crate is a plain crate again")


func test_overclocked_lifts_a_common_enemy_and_refuses_an_elite() -> void:
	await _boot()
	var o := _slot("cursor", 0, CardModule.ONE)
	var foe := await _foe(Vector2(220, 0))
	o.set(&"pointer", foe.global_position)
	o.set(&"held", true)
	await wait_physics_frames(1)
	assert_eq(String(o.get(&"grab_kind")), "", "1.0: enemies stay put")
	o.set(&"held", false)
	await wait_physics_frames(2)
	game.card.eject(0)
	o = _slot("cursor", 0, CardModule.OVERCLOCKED)
	await wait_physics_frames(1)
	o.set(&"pointer", foe.global_position)
	o.set(&"held", true)
	await wait_physics_frames(2)
	assert_eq(String(o.get(&"grab_kind")), "foe", "OVERCLOCKED: lifted")
	assert_eq(o.get(&"grabbed"), foe)
	assert_eq(foe.process_mode, Node.PROCESS_MODE_DISABLED, "it does nothing while held")
	var to := foe.global_position + Vector2(0, 60)
	o.set(&"pointer", to)
	await wait_physics_frames(2)
	assert_almost_eq(foe.global_position.distance_to(to), 0.0, 2.0, "it follows the pointer")
	# Still a body: a hit lands on it.
	var hp := _hp(foe)
	(Component.find(foe, Health) as Health).take(DamageInfo.make(3.0, &"projectile", &"player", to, &"test"))
	assert_eq(_hp(foe), hp - 3.0, "it still takes damage")
	o.set(&"held", false)
	await wait_physics_frames(2)
	assert_eq(String(o.get(&"grab_kind")), "")
	assert_ne(foe.process_mode, Node.PROCESS_MODE_DISABLED, "dropped: it wakes")
	assert_false(bool(o.call(&"liftable", foe)), "not lifted again at once")
	# An elite: never.
	var elite := CardFoes.spawn(KitStage.ELITE, _me() + Vector2(-240, 0)) as Node2D
	await wait_physics_frames(2)
	assert_false(bool(o.call(&"liftable", elite)), "never an elite")
	o.set(&"pointer", elite.global_position)
	o.set(&"held", true)
	await wait_physics_frames(2)
	assert_ne(o.get(&"grabbed"), elite, "the drag leaves the elite")


func test_overclocked_a_held_enemy_wriggles_free_and_a_drop_on_another_thuds() -> void:
	await _boot()
	var o := _slot("cursor", 0, CardModule.OVERCLOCKED)
	var a := await _foe(Vector2(220, 0))
	var b := await _foe(Vector2(220, 120))
	o.call(&"_stun", a, 100.0)   # (they stand still for the test: the cursor's own stun, which it may lift)
	o.call(&"_stun", b, 100.0)
	o.set(&"pointer", a.global_position)
	o.set(&"held", true)
	await wait_physics_frames(2)
	assert_eq(o.get(&"grabbed"), a)
	o.set(&"pointer", b.global_position + Vector2(0, -20))
	await wait_physics_frames(2)
	var ha := _hp(a)
	var hb := _hp(b)   # (read over it: the pointer may have poked b on its way)
	assert_eq(int(o.get(&"thuds")), 0)
	o.set(&"held", false)
	await wait_physics_frames(1)
	assert_eq(int(o.get(&"thuds")), 1, "dropped onto another")
	assert_eq(_hp(a), ha - Tuning.card_cursor_thud)
	assert_eq(_hp(b), hb - Tuning.card_cursor_thud)
	# Held too long: it wriggles free.
	RunState.game_time += Tuning.card_cursor_regrab + 0.1
	o.set(&"pointer", a.global_position + Vector2(0, -60))
	await wait_physics_frames(1)
	o.set(&"pointer", a.global_position)
	o.set(&"held", true)
	await wait_physics_frames(2)
	assert_eq(o.get(&"grabbed"), a, "lifted again")
	o.set(&"pointer", a.global_position + Vector2(0, -80))
	await wait_physics_frames(roundi(Tuning.card_cursor_hold_s * 60.0) + 4)
	assert_eq(String(o.get(&"grab_kind")), "", "it wriggled free")


# --- 4. evolved: the box -------------------------------------------------------------------------

func test_evolved_a_dragged_box_pokes_and_stuns_everything_inside_then_waits() -> void:
	await _boot()
	var o := _slot("cursor", 0, CardModule.OVERCLOCKED)
	o.set_evolved(true)
	var a := await _foe(Vector2(200, -40))
	var b := await _foe(Vector2(260, 40))
	var out := await _foe(Vector2(-260, 0))
	for f: Node2D in [a, b, out]:
		f.process_mode = Node.PROCESS_MODE_DISABLED
	var start := _me() + Vector2(150, -100)
	var end := _me() + Vector2(320, 100)
	o.set(&"pointer", start)
	await wait_physics_frames(1)
	o.set(&"held", true)
	await wait_physics_frames(1)
	assert_ne(o.get(&"box_from"), Vector2.INF, "a press on nothing starts a box")
	o.set(&"pointer", end)
	await wait_physics_frames(1)
	o.set(&"held", false)
	await wait_physics_frames(1)
	assert_eq(int(o.get(&"boxes")), 1)
	assert_eq(int(o.get(&"box_hits")), 2, "both inside")
	assert_eq(_hp(a), 500.0 - Tuning.card_cursor_box_damage)
	assert_eq(_hp(b), 500.0 - Tuning.card_cursor_box_damage)
	assert_eq(_hp(out), 500.0, "the one outside untouched")
	assert_gt(float(o.get(&"box_cool")), 0.0, "the box waits")
	# Again at once: refused (no box starts).
	o.set(&"pointer", start)
	await wait_physics_frames(1)
	o.set(&"held", true)
	await wait_physics_frames(1)
	assert_eq(o.get(&"box_from"), Vector2.INF, "still waiting")
	o.set(&"held", false)
	await wait_physics_frames(1)
	# A click is not a box.
	o.set(&"box_cool", 0.0)
	o.set(&"held", true)
	await wait_physics_frames(1)
	o.set(&"held", false)
	await wait_physics_frames(1)
	assert_eq(int(o.get(&"boxes")), 1, "a click: no box, nothing spent")
	assert_eq(float(o.get(&"box_cool")), 0.0)


func test_without_the_evolution_a_press_on_nothing_draws_no_box() -> void:
	await _boot()
	var o := _slot("cursor", 0, CardModule.OVERCLOCKED)
	o.set(&"pointer", _me() + Vector2(150, -100))
	await wait_physics_frames(1)
	o.set(&"held", true)
	await wait_physics_frames(1)
	assert_eq(o.get(&"box_from"), Vector2.INF)
