extends GutTest
## M71a (PLAN 0.16): the Game Card run's foundation. The stage generator (deterministic per
## seed, always connected), a room's clear and its lit doors, the transition through a door, the
## minimap's three states, the two weapon slots, the tower's parts and the art kit's grids.

var game: CardGame


func before_each() -> void:
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN


func after_each() -> void:
	if is_instance_valid(game):
		game.free()
	game = null
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO


func _rng(seed_n: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_n
	return r


func _boot(seed_n := 7) -> void:
	CardGame.next_seed = seed_n
	CardGame.next_stage_no = maxi(1, CardGame.next_stage_no)   # M85: stage 1, the old first stage, unless a later one is asked (the run starts at the KEY STAGE, 0)
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)


func _kill_all() -> void:
	for round_n in 3:   # a glitch leaves two halves behind
		for e in get_tree().get_nodes_in_group(&"enemy"):
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(99.0, &"projectile", &"player", (e as Node2D).global_position))
		await wait_physics_frames(4)


func _go(side: String) -> void:
	game.player.global_position = StageRoom.door_gap(side).get_center() + Vector2(Stage.DIRS[side]) * 20.0
	await wait_physics_frames(3)


# --- the stage ---------------------------------------------------------------------------------

func test_same_seed_same_layout_and_spawn_list() -> void:
	for size: Vector2i in [Vector2i(27, 18), Vector2i(33, 21)]:
		StageRoom.set_size(size.x, size.y)
		for seed_n in [1, 7, 42, 2026]:
			var a := StageGen.generate(_rng(seed_n))
			var b := StageGen.generate(_rng(seed_n))
			assert_eq(a.text(), b.text(), "seed %d builds one stage at %s" % [seed_n, size])
	assert_ne(StageGen.generate(_rng(1)).text(), StageGen.generate(_rng(2)).text(), "another seed, another stage")


## M71c: nine rooms (Tuning.card_rooms), the stage ends in the boss room; test_m71c checks the specials.
func test_every_stage_is_nine_connected_rooms_with_one_start_and_one_way_out() -> void:
	for seed_n in range(1, 201):
		var s := StageGen.generate(_rng(seed_n))
		assert_eq(s.rooms.size(), 9, "seed %d: 9 rooms" % seed_n)
		assert_true(s.connected(), "seed %d: every room is reached" % seed_n)
		var kinds := {}
		var cells := {}
		for r in s.rooms:
			kinds[r.kind] = int(kinds.get(r.kind, 0)) + 1
			cells[r.cell] = true
			for side: String in r.doors:
				var other := s.rooms[r.doors[side]]
				assert_eq(other.cell, r.cell + Stage.DIRS[side], "a door leads to the neighbour on its side")
				assert_eq(other.doors.get(Stage.OPPOSITE[side], -1), r.index, "and that room has the door back")
		assert_eq(cells.size(), 9, "one room per cell")
		assert_eq(kinds.get(StageRoom.START, 0), 1)
		assert_eq(kinds.get(StageRoom.BOSS, 0), 1)
		assert_eq(kinds.get(StageRoom.NORMAL, 0), 5)
		assert_ne(s.start, s.exit)
		assert_eq(s.exit, s.boss, "the stage ends in the boss room")


func test_spawns_sit_on_free_floor_and_only_in_fight_rooms() -> void:
	for seed_n in range(1, 121):
		var big := seed_n > 60   # the second half at the 1080p frame's room
		StageRoom.set_size(33 if big else 27, 21 if big else 18)
		var s := StageGen.generate(_rng(seed_n))
		for r in s.rooms:
			if r.kind == StageRoom.START or r.kind == StageRoom.FOUNTAIN:
				assert_eq(r.spawns.size(), 0, "no enemy in the %s room" % r.kind)
				continue
			if r.kind == StageRoom.NORMAL:
				assert_between(r.spawns.size(), 1, Tuning.card_room_enemies_max + 1)   # M103: THE BOARD's cap is one more
			var walls := r.wall_rects()
			for sp: Array in r.spawns:
				assert_true(String(sp[0]) in CardFoes.IDS or String(sp[0]) in ["elite", "boss"], "a known enemy: %s" % sp[0])
				var p := StageRoom.tile_center(sp[1], sp[2])
				assert_true(StageRoom.floor_rect().has_point(p))
				for w in walls:
					assert_false(w.grow(8.0).has_point(p), "seed %d: a spawn inside a wall" % seed_n)
			for side: String in r.doors:
				for b: Array in r.blocks:
					assert_true(Rect2i(1, 2, StageRoom.cols - 2, StageRoom.rows - 3).encloses(Rect2i(b[0], b[1], b[2], b[3])), "a block on the floor")
					var block := Rect2(b[0] * 48.0, b[1] * 48.0, b[2] * 48.0, b[3] * 48.0)
					assert_false(block.intersects(Rect2(StageRoom.entry_point(side) - Vector2(30, 30), Vector2(60, 60))),
							"seed %d: a block in front of a door" % seed_n)


func test_the_six_looks_map_onto_existing_behaviours() -> void:
	assert_eq(CardFoes.IDS, KitArt.ENEMIES)
	for id in CardFoes.IDS:
		assert_true(Spawner.SCENES.has(CardFoes.BASE[id]), "%s rides an existing enemy scene" % id)
	assert_not_null(EnemyDB.variant(CardFoes.SPLITTER))


# --- the run -----------------------------------------------------------------------------------

func test_the_game_boots_into_the_card_run_and_leaves_the_save_alone() -> void:
	# M142: the main scene is our boot screen, which loads and hands over to the card run.
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"), "res://card/boot_screen.tscn")
	assert_eq(BootScreen.GAME, "res://card/card_game.tscn")
	await _boot()
	assert_false(SaveGame.persist, "the run never opens the save")
	assert_eq(game.current, game.stage.start)
	assert_true(game.room().cleared, "the start room has nothing to fight")
	assert_true(game.room_view.doors_lit())
	assert_eq(game.hud.hearts(), Tuning.card_hearts)
	assert_eq(game.hud.hearts_max(), Tuning.card_hearts)
	assert_true(game.player.has_node(^"Kit"), "the player wears the kit's sprite")


func test_two_weapon_slots_the_pistol_alone_at_the_start() -> void:
	await _boot()
	var loadout := Component.find(game.player, Loadout) as Loadout
	assert_eq(loadout.max_slots, 2)
	# M71c.1: the raw start is the pistol alone; slot 2 is an honest empty card.
	assert_eq(loadout.slots.size(), 1)
	assert_eq(loadout.slots[0].def.id, &"pistol")
	assert_eq(loadout.slots[0].rank, 1)
	assert_true(game.tower.card(1).is_empty(), "slot 2 is empty")
	assert_gt(KitTower.empty_card(2).count(), 200, "and drawn as an empty seat")
	assert_ne(KitTower.empty_card(2).img.get_data(), KitTower.weapon_card("pistol", false, 2, 1, 6, 6).img.get_data())
	assert_eq(loadout.active, 0)
	assert_true(game.tower.card(0)["active"])
	loadout.give(&"shotgun")
	assert_eq(loadout.slots[1].def.id, &"shotgun", "a second weapon takes the empty slot")
	loadout.select_slot(1)
	assert_false(game.tower.card(0)["active"], "the tower's cards follow the hand")
	assert_true(game.tower.card(1)["active"])
	assert_eq(game.tower.card(1)["id"], "shotgun")
	loadout.give(&"revolver")
	assert_eq(loadout.slots.size(), 2, "never a third slot")


func test_a_door_leads_to_the_next_room_and_the_minimap_follows() -> void:
	await _boot()
	var from := game.current
	var side: String = game.room().doors.keys()[0]
	var to: int = game.room().doors[side]
	assert_eq(game.hud.room_state(from), "current")
	assert_eq(game.hud.room_state(to), "unseen")
	await _go(side)
	assert_eq(game.current, to, "through the door: the next room")
	assert_eq(game.hud.room_state(to), "current")
	assert_eq(game.hud.room_state(from), "visited")
	assert_eq(game.room_view.room, game.stage.rooms[to])
	var back: String = Stage.OPPOSITE[side]
	assert_almost_eq(game.player.global_position.distance_to(StageRoom.entry_point(back)), 0.0, 30.0,
			"the player stands just inside the door they came through")
	assert_eq(game.room().leaving_side(game.player.global_position), "", "and is not sent straight back")
	var unseen := 0
	for r in game.stage.rooms:
		unseen += int(game.hud.room_state(r.index) == "unseen")
	assert_eq(unseen, 7)


func test_a_room_clears_when_its_enemies_are_dead_and_lights_its_doors() -> void:
	await _boot()
	RunState.invincible = true
	var side: String = game.room().doors.keys()[0]
	await _go(side)
	var r := game.room()
	assert_eq(r.kind, StageRoom.NORMAL)
	assert_eq(game.enemies_left(), r.spawns.size(), "the room's spawn list is in")
	assert_false(r.cleared)
	assert_false(game.room_view.doors_lit(), "doors stay dark while something lives")
	for e in get_tree().get_nodes_in_group(&"enemy"):
		assert_true(e.has_node(^"Kit"), "every enemy wears a kit look")
		assert_true((e as CollisionObject2D).collision_mask & CardFoes.PLUG_LAYER != 0, "and stops at the doors")
	var said := game.perch.lines_said
	await _kill_all()
	await wait_physics_frames(3)
	assert_true(r.cleared, "all dead: cleared")
	assert_true(game.room_view.doors_lit())
	assert_eq(game.perch.lines_said, said + 1, "the mascot says one line")
	assert_ne(game.perch.line, "")
	assert_gt(RunState.count(&"pickup") + RunState.pending_count(&"pickup"), 0, "the dead drop bits")
	# Back and in again: a cleared room stays empty.
	await _go(Stage.OPPOSITE[side])
	await _go(side)
	assert_eq(game.enemies_left(), 0)
	assert_true(game.room().cleared)


func test_an_uncleared_room_respawns_its_whole_list() -> void:
	await _boot()
	RunState.invincible = true
	var side: String = game.room().doors.keys()[0]
	await _go(side)
	var n := game.room().spawns.size()
	var fight := game.current
	await _go(Stage.OPPOSITE[side])
	assert_eq(game.current, fight, "M153: the way in is shut behind the player mid-fight")
	game.enter_room(game.stage.start, "")   # left another way (a jump): the fight is not kept
	await wait_physics_frames(3)
	assert_eq(game.enemies_left(), 0, "the start room is empty")
	await _go(side)
	assert_eq(game.enemies_left(), n)


func test_bits_are_counted_and_the_terminal_ends_the_run() -> void:
	await _boot()
	EventBus.pickup_taken.emit(&"gem", CardGame.BIT)
	EventBus.pickup_taken.emit(&"gem", CardGame.BIT)
	EventBus.pickup_taken.emit(&"gem", &"")   # M71b: a Level-up gem is not a bit
	assert_eq(game.bits, 2)
	assert_eq(game.ended, &"")
	game.enter_room(game.stage.exit, "n")
	await wait_physics_frames(3)
	assert_eq(game.ended, &"", "M71c: the last room is the boss's; the run ends at the terminal")
	game.stage_no = Tuning.card_stages   # M73: DEPLOY ends the run after the last stage
	game.open_terminal()
	game.terminal.buy(game.terminal.deploy_index())
	assert_eq(game.ended, &"clean", "DEPLOY ends the run")
	assert_true(get_tree().paused)
	RunState.clear_pauses()


func test_the_player_dying_ends_the_run() -> void:
	await _boot()
	var h := Component.find(game.player, Health) as Health
	h.kill(DamageInfo.make(99.0, &"contact", &"enemy", Vector2.ZERO))
	assert_eq(game.ended, &"crashed")
	RunState.clear_pauses()


# --- the machine and the art -------------------------------------------------------------------

func test_the_tower_has_two_weapon_cards_and_four_empty_bays() -> void:
	await _boot()
	assert_eq(game.tower.card_count(), 2)
	assert_eq(game.tower.bay_count(), 4)
	var base := KitTower.base()
	assert_eq(Vector2i(base.w, base.h), Vector2i(102, 300))
	for i in 4:
		assert_true(Rect2i(0, 0, 102, 300).encloses(KitTower.bay_rect(i)))
		assert_true(Rect2i(0, 0, 102, 300).encloses(KitTower.mount_rect(i)))
		assert_false(KitTower.bay_rect(i).intersects(KitTower.mount_rect(i)))
		if i > 0:
			assert_false(KitTower.bay_rect(i).intersects(KitTower.bay_rect(i - 1)))
	assert_gt(KitTower.lights(0.0).size() + KitTower.lights(0.5).size(), 0, "the board is live")
	assert_gt(KitTower.weapon_card("pistol", true, 1, 1, 6, 6).count(), 1000)
	assert_ne(KitTower.weapon_card("shotgun", true, 2, 1, 4, 4).img.get_data(), KitTower.weapon_card("shotgun", false, 2, 1, 4, 4).img.get_data(),
			"held and in hand do not look the same")
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"), "res://card/boot_screen.tscn")
	assert_eq(BootScreen.GAME, "res://card/card_game.tscn", "the boot screen hands over to the card run")


func test_every_kit_sprite_draws_in_palette_colours() -> void:
	var allowed := {}
	for name: String in KitArt.PAL:
		for c: Color in KitArt.ramp(name):
			allowed[c.to_html(false)] = true
	allowed["ffffff"] = true
	for name: String in KitArt.FRAMES:
		for f in int(KitArt.FRAMES[name]):
			var b := KitArt.sprite(name, f)
			assert_not_null(b, "%s frame %d" % [name, f])
			assert_gt(b.count(), 0, "%s frame %d drew nothing" % [name, f])
			var off := 0
			for y in b.h:
				for x in b.w:
					var c := b.at(x, y)
					if c.a >= 1.0 and not allowed.has(c.to_html(false)):
						off += 1
			assert_eq(off, 0, "%s frame %d: every opaque pixel is a palette colour" % [name, f])
	for id in KitArt.ENEMIES:
		assert_ne(KitArt.sprite(id, 0).img.get_data(), KitArt.sprite(id, 2).img.get_data(), "%s has a tell frame" % id)
	for mood in 4:
		for other in mood:
			assert_ne(KitArt.sprite("blob", mood).img.get_data(), KitArt.sprite("blob", other).img.get_data(), "four moods")
	assert_ne(KitArt.sprite("player", 0).img.get_data(), KitArt.sprite("player", 6).img.get_data(), "the dash frame")
	assert_ne(KitArt.sprite("player", 0).img.get_data(), KitArt.sprite("player", 7).img.get_data(), "the hit frame")


func test_tiles_doors_and_rooms_are_whole_grids() -> void:
	for name in KitArt.TILES:
		var t := KitArt.tile(name)
		var side := 7 if name == "wall_post" else 16   # the corner post is a 7 px cap
		assert_eq(Vector2i(t.w, t.h), Vector2i(side, side), name)
		assert_eq(t.count(), side * side, "%s is a full tile" % name)
	for side in KitArt.SIDES:
		for kind in KitArt.DOOR_KINDS:
			assert_gt(KitArt.door(side, kind).count(), 0, "door %s %s" % [side, kind])
		assert_ne(KitArt.door(side, "open").img.get_data(), KitArt.door(side, "locked").img.get_data())
		assert_gt(KitProps.door_lit(side, StageRoom.cols, StageRoom.rows, 0).count(), 0, "the cleared light, %s" % side)
	var s := StageGen.generate(_rng(7))
	var r := s.rooms[1]
	var room := KitArt.room(StageRoom.cols, StageRoom.rows, r.doors.keys(), r.blocks, r.salt)
	assert_eq(Vector2i(room.w, room.h), Vector2i(432, 288), "27 x 18 tiles of 16")
	assert_eq(StageRoom.art_size(), Vector2i(432, 288))
	KitProps.dress(room, StageRoom.cols, StageRoom.rows, r.doors.keys(), r.blocks, r.props, r.salt)
	assert_eq(room.count(), 432 * 288)
	var cells: Array = []
	var kinds: Array = []
	for q in s.rooms:
		cells.append(q.cell)
		kinds.append(q.kind)
	var a := KitProps.minimap(4, 3, cells, kinds, s.links, 0, [0])
	var b := KitProps.minimap(4, 3, cells, kinds, s.links, 1, [0, 1])
	assert_ne(a.img.get_data(), b.img.get_data(), "the minimap shows where you are and where you have been")
	assert_gt(KitProps.dash_ring(1.0, 0).count(), 0)
	assert_ne(KitProps.dash_ring(1.0, 0).img.get_data(), KitProps.dash_ring(0.3, 0).img.get_data(), "ready and cooling differ")


# --- M71a.1: the art frame follows the screen --------------------------------------------------

func test_the_art_frame_and_the_room_follow_the_screen() -> void:
	assert_eq(CardGame.frame_for(Vector2i(1920, 1080)), Vector2i(640, 360), "1080p: 640 x 360 at 3")
	assert_eq(CardGame.frame_for(Vector2i(1602, 900)), Vector2i(534, 300), "the mockup's window")
	assert_eq(CardGame.frame_for(Vector2i(2560, 1440)), Vector2i(640, 360), "1440p: the same frame at 4")
	assert_eq(CardGame.frame_for(Vector2i(1280, 720)), Vector2i(640, 360))
	assert_eq(CardGame.frame_for(Vector2i(800, 480)), Vector2i(640, 360), "a small window: the frame at 1")
	assert_eq(CardGame.frame_for(Vector2i(500, 280)), Vector2i(534, 300), "never under the mockup's frame")
	assert_eq(CardGame.room_tiles(Vector2i(640, 360)), Vector2i(33, 21))
	assert_eq(CardGame.room_tiles(Vector2i(534, 300)), Vector2i(27, 18))


func test_a_1080p_run_has_a_bigger_room_the_same_tower_and_true_aim() -> void:
	CardGame.force_art = Vector2i(640, 360)
	await _boot()
	assert_eq(Vector2i(StageRoom.cols, StageRoom.rows), Vector2i(33, 21))
	assert_eq(game.room_view.room, game.room())
	var room_px := StageRoom.art_size()
	assert_eq(room_px, Vector2i(528, 336))
	assert_true(Rect2i(Vector2i(CardGame.TOWER_W, 0), game.art - Vector2i(CardGame.TOWER_W, 0)).encloses(Rect2i(game.room_at, room_px)),
			"the room sits in the view, right of the tower")
	assert_eq(game.tower.height, 360)
	assert_eq(game.tower.bay_count(), 4)
	assert_eq(KitTower.base(360).h, 360)
	assert_eq(game.hud.view_w, 528)
	assert_true(Rect2i(Vector2i.ZERO, room_px).encloses(Rect2i(game.hud.map_origin(), KitProps.minimap_size(Stage.GRID.x, Stage.GRID.y))),
			"the minimap stays in the view's top-right")
	# The aim: the screen point of a world point maps back onto it, and it is what the engine
	# gives the player for the mouse.
	for p: Vector2 in [Vector2.ZERO, Vector2(700, 400), Vector2(room_px) * 3.0]:
		var screen: Vector2 = game.get_viewport().get_canvas_transform() * p
		assert_almost_eq(game.screen_to_world(screen), p, Vector2(0.01, 0.01), "the cursor and the aim point agree")
	var at_room := game.get_viewport().get_canvas_transform() * Vector2.ZERO
	assert_almost_eq(at_room, game._ui.position + Vector2(game.room_at * game.k), Vector2(0.01, 0.01), "the world's origin is the room's corner on the frame")
	# The doors and the way through them follow the room's size.
	var side: String = game.room().doors.keys()[0]
	var to: int = game.room().doors[side]
	await _go(side)
	assert_eq(game.current, to)
	assert_true(StageRoom.floor_rect().has_point(game.player.global_position))
