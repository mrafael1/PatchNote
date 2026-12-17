extends GutTest
## M148 (owner 2026-12-17, mockup v52 "living rooms"): THE BOOT SECTOR's fight rooms are contaminated
## (Contamination: blooms, veins, spores, tears, an ERR plate), more the deeper the room; the clear
## cleanses it from the last kill (the plate reads OK); its floor props are cover that breaks (a crate
## takes 3 shots, a canister 2, a blast breaks them) and stays broken for the stage. M150: the other
## stages are live too (test_m150). All fail on M147.2 (no Contamination, no StageRoom.broken, no
## CardGame.break_prop).

var game: CardGame


func before_each() -> void:
	SaveGame.go_inert()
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
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_stage_no = 0


func _boot(stage_no := 0) -> void:
	CardGame.next_seed = 7
	CardGame.next_stage_no = stage_no
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


## The first fight room (with floor props when `props`), or -1.
func _fight_room(props := false) -> int:
	for r: StageRoom in game.stage.rooms:
		if not r.spawns.is_empty() and r.kind == StageRoom.NORMAL and (not props or not r.props.is_empty()):
			return r.index
	return -1


func _go(index: int) -> void:
	game.enter_room(index, "")
	await wait_physics_frames(3)
	await wait_process_frames(2)


func _kill_all() -> void:
	for round_n in 3:
		for e in get_tree().get_nodes_in_group(&"enemy"):
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
		await wait_physics_frames(4)
	await wait_process_frames(2)


func _hit(at: Vector2) -> void:
	EventBus.projectile_hit_wall.emit(null, at, Vector2.UP)


func test_a_fight_room_is_contaminated_the_start_is_not() -> void:
	await _boot()
	var c := game.room_view.contam
	assert_false(c.active, "the start room has no fight")
	var i := _fight_room()
	assert_gt(i, -1)
	await _go(i)
	assert_true(c.active, "a fight room is contaminated")
	assert_gt(c.pixel_count(), 0)
	assert_false(c.plate_ok(), "its plate reads ERR")


func test_deeper_rooms_are_more_contaminated() -> void:
	await _boot()
	var i := _fight_room()
	await _go(i)
	var c := game.room_view.contam
	var r := game.room()
	c.show_room(r, true, 0.0, -1, null)
	var shallow := c.blooms
	var shallow_px := c.pixel_count()
	c.show_room(r, true, 1.0, -1, null)
	assert_gt(c.blooms, shallow, "more blooms at the deepest")
	assert_gt(c.pixel_count(), shallow_px, "and more corruption")
	assert_between(game.depth_level(r), 0.0, 1.0)
	c.show_room(r, true, 1.0, -1, null)
	var again := c.pixel_count()
	c.show_room(r, true, 1.0, -1, null)
	assert_eq(c.pixel_count(), again, "the same room looks the same every time")


func test_the_clear_cleanses_from_the_last_kill() -> void:
	await _boot()
	await _go(_fight_room())
	var c := game.room_view.contam
	await _kill_all()
	assert_true(game.room().cleared)
	assert_eq(c.cleansed, 1, "the clear started the cleanse")
	assert_eq(game.sound.count_of(&"cleanse"), 1, "and its sound")
	await wait_seconds(2.0)
	assert_false(c.active, "the corruption is gone")
	assert_true(c.plate_ok(), "the plate reads OK")
	# Walked back into, a cleared room is clean.
	var r := game.room()
	await _go(game.stage.rooms[0].index)
	await _go(r.index)
	assert_false(c.active)


## M150: THE BOARD (and every later stage, test_m150) is live too: was "no contamination and solid
## props in other stages".
func test_other_stages_are_live_too() -> void:
	await _boot(1)
	await _go(_fight_room())
	assert_true(game.room_view.contam.active, "THE BOARD's fight room is contaminated (M150)")
	var i := _fight_room(true)
	if i < 0:
		pass_test("no props on this board")
		return
	await _go(i)
	var r := game.room()
	for k in CardGame.cover_hp("", String(r.props[0][0])):
		_hit(r.prop_rect(0).get_center())
	assert_eq(r.broken, [0] as Array[int], "its props break (M150)")


func test_a_crate_takes_three_shots_a_blast_breaks_the_rest() -> void:
	await _boot()
	var i := _fight_room(true)
	assert_gt(i, -1, "a fight room with props")
	await _go(i)
	var r := game.room()
	var walls := r.wall_rects().size()
	var p := -1
	for k in r.props.size():
		if String(r.props[k][0]).begins_with("crate"):
			p = k
	if p < 0:
		p = 0
	var hp := CardGame.COVER_CRATE_HP if String(r.props[p][0]).begins_with("crate") else CardGame.COVER_CAN_HP
	for k in hp - 1:
		_hit(r.prop_rect(p).get_center())
	assert_true(r.broken.is_empty(), "still standing")
	assert_eq(int(r.prop_hits[p]), hp - 1, "it took the shots")
	_hit(r.prop_rect(p).get_center())
	assert_eq(r.broken, [p] as Array[int], "the last shot breaks it")
	assert_eq(r.wall_rects().size(), walls - 1, "its body is gone")
	assert_eq(game.props_broken, 1)
	assert_eq(game.sound.count_of(&"prop_break"), 1)
	var scraps := 0
	for m: Array in game.room_view.marks.marks_of(r.index):
		if String(m[2]) == FloorMarks.SCRAP:
			scraps += 1
	assert_eq(scraps, 1, "it leaves scraps")
	var debris := 0
	for n in game.world.get_children():
		if n is PropDebris:
			debris += 1
	assert_eq(debris, 1, "it bursts in pieces")
	for k in r.props.size():
		if k != p:
			EventBus.explosion.emit(r.prop_rect(k).get_center(), 20.0)
	assert_eq(r.broken.size(), r.props.size(), "a blast breaks a prop")
	# The stage keeps it broken.
	await _go(game.stage.rooms[0].index)
	await _go(i)
	assert_eq(game.room().broken.size(), r.props.size())
	assert_eq(game.room().wall_rects().size(), walls - r.props.size())


func test_the_wall_details_keep_a_plate_slot() -> void:
	await _boot()
	var found := false
	for r: StageRoom in game.stage.rooms:
		if r.spawns.is_empty():
			continue
		await _go(r.index)
		if game.room_view.plate_x >= 0:
			found = true
			break
	assert_true(found, "a BOOT SECTOR fight room has its status plate")
	var empties: Array = []
	var buf := KitBuf.new(StageRoom.cols * 16, StageRoom.rows * 16)
	KitProps.dress(buf, StageRoom.cols, StageRoom.rows, ["n", "s"], [], [], 11, "normal", false, true, [], empties)
	assert_gt(empties.size(), 0, "KitProps.dress lists its bare wall slots")
