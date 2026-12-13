extends GutTest
## M115 (owner 2026-12-10, mockup look A, mint / orange traces, pit stop P3): stage 1 is THE BOOT
## SECTOR. Its own BIOS look ("boot", KitBoot); the west wing is the hardware wing (its fight room
## carries a module offer), the east wing the weapons wing (its fight room drops a gun when clear),
## the south room the pit stop (a fight, then a restore point); the start room is open floor and
## each stage key lights its wing's trace to the armory door. All fail on M113.6 (stage 1 wore the
## board's look, no wings, no traces, no gun, no restore point).

const TEST_LOG := "user://m115_check/runs.jsonl"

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
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _boot() -> void:
	CardGame.next_seed = 7
	CardGame.next_stage_no = 0
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _room_of(wing: String, kind: String) -> StageRoom:
	for r in game.stage.rooms:
		if r.wing == wing and r.kind == kind:
			return r
	return null


## Clears the room on screen (its enemies gone) and lets the game see it.
func _clear_here() -> void:
	for i in 6:
		await wait_physics_frames(20)   # the room's enemies arrive (pending spawns)
		for e in get_tree().get_nodes_in_group(&"enemy"):
			e.queue_free()
		if game.room().cleared:
			break
	await wait_physics_frames(4)


func test_the_key_stage_is_the_boot_sector_with_its_wings() -> void:
	for seed_n in [1, 7, 23]:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_n
		var before := rng.state
		var st := StageGen.generate(rng, -1, 0)
		assert_eq(rng.state, before, "the KEY STAGE still winds the stream back")
		assert_eq(st.biome, "boot")
		var wings: Array[String] = []
		for r in st.rooms:
			wings.append(r.wing)
		assert_eq(wings, ["", "w", "w", "e", "e", "s"] as Array[String])
		assert_true(st.rooms[st.start].blocks.is_empty(), "the start room is open floor (its traces)")
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 7
	assert_eq(StageGen.generate(rng2, -1, 1).biome, "", "stage 2 keeps THE BOARD")


func test_the_room_view_wears_the_boot_look_and_the_tutorial_does_not() -> void:
	await _boot()
	assert_eq(game.room_view.biome, "boot")
	var t := KitBoot.tile("floor_a")
	var bios := KitArt.ramp("bios")
	var found := false
	for y in t.h:
		for x in t.w:
			if bios.has(t.at(x, y)):
				found = true
	assert_true(found, "the floor tile is BIOS blue")
	assert_eq(CardTutorial.stage().biome, "", "the tutorial keeps the board's look (M117: lit by its lessons)")


func test_each_key_lights_its_wings_trace_once() -> void:
	await _boot()
	var start := game.stage.start
	assert_true(game.room_view.key_wires_on, "the start room draws its traces")
	assert_true(game.room_view.key_wires.is_empty(), "both dim")
	var west := _room_of("w", StageRoom.ELITE)
	game.enter_room(west.index, "")
	assert_false(game.room_view.key_wires_on, "only the start room has them")
	game._on_pickup(&"gem", CardGame.STAGE_KEY)
	assert_eq(game.keys_from, ["w"] as Array[String])
	game.enter_room(start, "")
	assert_true(game.room_view.key_wires.has("w"))
	assert_false(game.room_view.key_wires.has("e"), "the east one stays dim")
	assert_gt(int(game.room_view.key_wires["w"]), 0, "the first view lights it up")
	game.enter_room(west.index, "")
	game.enter_room(start, "")
	assert_eq(int(game.room_view.key_wires["w"]), 0, "lit already on the next view")
	var east := _room_of("e", StageRoom.ELITE)
	game.enter_room(east.index, "")
	game._on_pickup(&"gem", CardGame.STAGE_KEY)
	game.enter_room(start, "")
	assert_eq(game.keys_from, ["w", "e"] as Array[String])
	assert_true(game.room_view.key_wires.has("e"))
	game.next_stage()
	assert_true(game.keys_from.is_empty(), "a new stage forgets them")
	assert_false(game.room_view.key_wires_on)


func test_the_traces_run_from_the_wing_doors_to_the_armory_door() -> void:
	for side in ["w", "e"]:
		var pts := KitBoot.trace_points(side, StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
		assert_eq(pts[0], KitArt.door_front(side, StageRoom.BASE_COLS, StageRoom.BASE_ROWS)[0], "from its door")
		var n: Vector2i = KitArt.door_front("n", StageRoom.BASE_COLS, StageRoom.BASE_ROWS)[0]
		assert_eq(pts[-1].y, n.y, "to the armory door")
		assert_lt(absi(pts[-1].x - n.x), 16, "beside its middle")
		for i in range(1, pts.size()):
			assert_lte((pts[i] - pts[i - 1]).abs().x + (pts[i] - pts[i - 1]).abs().y, 2, "one pixel line")
	assert_ne(KitBoot.trace_ramp("w")[1], KitBoot.trace_ramp("e")[1], "mint west, orange east")


func test_the_west_fight_room_carries_an_offer_the_east_one_drops_a_gun() -> void:
	await _boot()
	var west := _room_of("w", StageRoom.NORMAL)
	var east := _room_of("e", StageRoom.NORMAL)
	assert_true(west.offer, "the hardware wing's fight carries a module")
	assert_false(east.offer)
	game.enter_room(east.index, "")
	assert_eq(game.floor_guns.count_in(east.index), 0)
	await _clear_here()
	assert_true(east.cleared)
	assert_eq(game.floor_guns.count_in(east.index), 1, "the weapons wing drops a gun when clear")
	game.enter_room(game.stage.start, "")
	game.enter_room(east.index, "")
	await wait_physics_frames(3)
	assert_eq(game.floor_guns.count_in(east.index), 1, "only once")


func test_the_pit_stop_is_a_fight_then_a_restore_point() -> void:
	await _boot()
	var pit := _room_of("s", StageRoom.NORMAL)
	game.enter_room(pit.index, "")
	assert_false(pit.spawns.is_empty(), "a fight first")
	assert_false(is_instance_valid(game.station), "no station during it")
	assert_eq(game.hud.map_kind(pit), StageRoom.NORMAL, "a fight room on the minimap")
	await _clear_here()
	assert_true(is_instance_valid(game.station), "the restore point comes on")
	assert_eq(game.hud.map_kind(pit), StageRoom.FOUNTAIN, "then the fountain on the minimap")
	assert_string_contains(game.perch.line, "RESTORE POINT")
	var h := Component.find(game.player, Health) as Health
	RunState.invincible = false
	h.take(DamageInfo.make(3.0, &"projectile", &"enemy", Vector2.ZERO))
	RunState.invincible = true
	assert_lt(h.hp(), h.max_hp(), "hurt")
	var hp := h.hp()
	assert_true(game.use_station())
	assert_eq(h.hp(), minf(h.max_hp(), hp + Tuning.card_pit_stop_hearts))
	assert_false(game.use_station(), "once")
	game.enter_room(game.stage.start, "")
	assert_false(is_instance_valid(game.station))
	game.enter_room(pit.index, "")
	assert_true(is_instance_valid(game.station) and game.station.used, "it stays, spent")
