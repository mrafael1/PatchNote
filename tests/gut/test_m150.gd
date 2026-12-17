extends GutTest
## M150 (owner 2026-12-17: "contamination & props is only done on 1st stage right now"): M148's live
## rooms in every stage. THE BOARD, THE HEAP, THE KERNEL, RASTER, NETWORK and SOURCE: a fight room is
## contaminated (magenta, more the deeper) and its clear cleanses it in the stage's own colour; the
## floor props are drawn standing in the stage's look and break after their shots (KitLive,
## CardGame.cover_hp), staying broken for the stage; the north wall keeps a slot for the status
## plate (KitLive.slots / wall_bits; THE SOURCE's tabs leave the bar's right end bare); the rooms with
## no fight stay clean; the tutorial and the training ground (RoomView.live false) stay as before.
## All fail on M149 (THE BOOT SECTOR only: no KitLive, no RoomView.live, no CardGame.cover_hp).

var game: CardGame

## The stages after THE BOOT SECTOR (next_stage_no -> its look and its cleanse colour).
const STAGES := {1: ["", "gold"], 2: ["heap", "cyan"], 3: ["kernel", "violet"], 4: ["raster", "orange"],
	5: ["network", "lime"], 6: ["source", "gold"]}


func before_each() -> void:
	SaveGame.go_inert()
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	await _drop()
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_stage_no = 0


func after_all() -> void:
	await wait_seconds(0.5)   # CardModules.warm's thread loads end before the process does (test_m149)


func _drop() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null


func _boot(stage_no: int) -> void:
	await _drop()
	RunState.reset(1)
	CardGame.next_seed = 7
	CardGame.next_stage_no = stage_no
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


## The first plain fight room (with floor props when `props`), or -1.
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


func test_every_stage_contaminates_its_fights_and_not_the_rest() -> void:
	for n: int in STAGES:
		await _boot(n)
		var look: String = STAGES[n][0]
		assert_eq(game.stage.biome, look, "stage %d's look" % n)
		assert_true(game.room_view.live, "a run's rooms are live")
		var c := game.room_view.contam
		assert_false(c.active, "%s: the start room has no fight" % look)
		var calm := 0
		for r: StageRoom in game.stage.rooms:
			if r.spawns.is_empty() and r.index != game.stage.start and calm < 2:
				calm += 1
				await _go(r.index)
				assert_false(c.active, "%s: a %s room with no fight is clean" % [look, r.kind])
		var i := _fight_room()
		assert_gt(i, -1, "%s has a fight room" % look)
		await _go(i)
		assert_true(c.active, "%s: a fight room is contaminated" % look)
		assert_gt(c.pixel_count(), 0, "%s: corruption pixels" % look)
		assert_eq(c.biome, look)
		assert_eq(String(Contamination.RAMPS[c.biome]), String(STAGES[n][1]), "%s: its cleanse colour" % look)
		assert_false(c.plate_ok(), "%s: its plate reads ERR" % look)


func test_every_stage_cleanses_at_the_clear() -> void:
	for n: int in STAGES:
		await _boot(n)
		await _go(_fight_room())
		var c := game.room_view.contam
		await _kill_all()
		assert_true(game.room().cleared, "stage %d: cleared" % n)
		assert_eq(c.cleansed, 1, "stage %d: the clear started the cleanse" % n)
		await wait_seconds(1.6)
		assert_false(c.active, "stage %d: the corruption is gone" % n)
		assert_true(c.plate_ok(), "stage %d: the plate reads OK" % n)


func test_every_stage_has_props_that_break_and_stay_broken() -> void:
	for n: int in STAGES:
		await _boot(n)
		var look: String = STAGES[n][0]
		var i := _fight_room(true)
		if i < 0:
			for r: StageRoom in game.stage.rooms:
				if not r.props.is_empty() and r.kind != StageRoom.BOSS:
					i = r.index
					break
		assert_gt(i, -1, "%s: a room with floor props" % look)
		await _go(i)
		assert_true(game.room_view.props_break(), "%s: its props break" % look)
		var r := game.room()
		var walls := r.wall_rects().size()
		var hp := CardGame.cover_hp(look, String(r.props[0][0]))
		for k in hp - 1:
			_hit(r.prop_rect(0).get_center())
		assert_true(r.broken.is_empty(), "%s: still standing after %d shots" % [look, hp - 1])
		_hit(r.prop_rect(0).get_center())
		assert_eq(r.broken, [0] as Array[int], "%s: shot %d breaks it" % [look, hp])
		assert_eq(r.wall_rects().size(), walls - 1, "%s: its body is gone" % look)
		var scraps := 0
		for m: Array in game.room_view.marks.marks_of(r.index):
			if String(m[2]) == FloorMarks.SCRAP:
				scraps += 1
				assert_eq(String(m[3]), KitLive.scrap_ramp(look), "%s: the scraps in its props' ramp" % look)
		assert_eq(scraps, 1, "%s: it leaves scraps" % look)
		var debris := 0
		for d in game.world.get_children():
			if d is PropDebris:
				debris += 1
		assert_eq(debris, 1, "%s: it bursts in pieces" % look)
		await _go(game.stage.start)
		await _go(i)
		assert_eq(game.room().broken, [0] as Array[int], "%s: kept broken for the stage" % look)
		assert_eq(game.room().wall_rects().size(), walls - 1)


func test_props_are_drawn_standing_not_baked() -> void:
	for n: int in STAGES:
		var look: String = STAGES[n][0]
		for kind: String in ["crate", "crate_cyan", "can_cyan", "can_lime", "can_orange"]:
			# Drawn standing where the kit drew it baked: the sprite's top-left at (x, y) - PAD.
			var baked := KitBuf.new(60, 60)
			_kit_prop(baked, look, kind, 30, 30)
			var stood := KitBuf.new(60, 60)
			stood.blit(KitLive.prop_buf(look, kind), 30 - KitLive.PAD.x, 30 - KitLive.PAD.y)
			var same := 0
			var solid := 0
			for y in 60:
				for x in 60:
					if baked.at(x, y).a > 0.9:
						solid += 1
						same += int(stood.at(x, y).is_equal_approx(baked.at(x, y)))
			assert_gt(solid, 12, "%s %s: its sprite" % [look, kind])
			assert_eq(same, solid, "%s %s: every pixel where the bake had it" % [look, kind])
	# A live room bakes without its props; the tutorial's look (live false) bakes them as before.
	await _boot(1)
	var i := _fight_room(true)
	assert_gt(i, -1)
	var r: StageRoom = game.stage.rooms[i]
	var rv := RoomView.new()
	var job: Array = [r, 0, null]
	while not rv._step(job):
		pass
	var live_img := (job[2] as KitBuf).img.get_data()
	rv.live = false
	job = [r, 0, null]
	while not rv._step(job):
		pass
	assert_ne((job[2] as KitBuf).img.get_data(), live_img, "the props are not in a live room's art")
	rv.free()


## The stage kit's own floor prop at (x, y), as the M149 bake drew it.
func _kit_prop(g: KitBuf, look: String, kind: String, x: int, y: int) -> void:
	match look:
		"heap":
			KitHeap.floor_prop(g, kind, x, y)
		"kernel":
			KitKernel.floor_prop(g, kind, x, y)
		"raster":
			KitRaster.floor_prop(g, kind, x, y)
		"network":
			KitNetwork.floor_prop(g, kind, x, y)
		"source":
			KitSource.floor_prop(g, kind, x, y)
		_:
			KitProps.floor_prop(g, kind, x, y)


func test_the_north_wall_keeps_a_plate_slot_in_every_stage() -> void:
	for n: int in STAGES:
		await _boot(n)
		var look: String = STAGES[n][0]
		var found := false
		for r: StageRoom in game.stage.rooms:
			if r.spawns.is_empty() or r.kind == StageRoom.BOSS:
				continue
			await _go(r.index)
			if game.room_view.plate_x >= 0:
				found = true
				assert_gt(game.room_view.plate_x, KitProps.HUD_KEEP - 1, "%s: off the hearts' corner" % look)
				assert_lt(game.room_view.plate_x + 22, StageRoom.cols * 16 - KitProps.MAP_KEEP + 1, "%s: off the minimap's" % look)
				assert_eq(game.room_view.contam.plate_x, game.room_view.plate_x, "%s: the plate shows there" % look)
				break
		assert_true(found, "%s: a fight room has its status plate" % look)
	var cols := StageRoom.BASE_COLS
	assert_gt(KitLive.slots(cols, ["n", "s"], "normal").size(), 2, "the later stages' bare slots")
	var end := KitSource.tabs_end(cols, ["n", "s"])
	assert_lt(end, cols * 16 / 2 + 40, "THE SOURCE's tabs take the bar's left half")
	assert_gt(KitLive.slots(cols, ["n", "s"], "normal", end).size(), 0, "and leave slots on its right")
	assert_eq(KitLive.slots(cols, [], "boss").filter(func(x: int) -> bool: return absi(x + 8 - cols * 8) < 140), [],
			"nothing under the boss's bar")


func test_cover_hp_by_kind() -> void:
	for look: String in ["", "boot", "heap", "kernel", "raster", "network", "source"]:
		assert_eq(CardGame.cover_hp(look, "crate"), CardGame.COVER_CRATE_HP)
		assert_eq(CardGame.cover_hp(look, "can_lime"), CardGame.COVER_CAN_HP)
	assert_eq(CardGame.cover_hp("heap", "crate_cyan"), 2, "THE HEAP's freed-block stack")
	assert_eq(CardGame.cover_hp("kernel", "can_orange"), 1, "THE KERNEL's broken HUD shard")
	assert_eq(CardGame.cover_hp("", "crate_cyan"), CardGame.COVER_CRATE_HP)


func test_a_room_that_is_not_live_stays_clean_and_solid() -> void:
	await _boot(2)
	game.room_view.live = false
	game.room_view.forget()
	var i := _fight_room(true)
	await _go(i)
	assert_false(game.room_view.contam.active, "no contamination")
	assert_eq(game.room_view.plate_x, -1, "no plate slot")
	assert_false(game.room_view.props_break())
	var r := game.room()
	for k in 6:
		_hit(r.prop_rect(0).get_center())
	assert_true(r.broken.is_empty(), "its props do not break")
