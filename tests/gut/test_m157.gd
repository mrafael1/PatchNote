extends GutTest
## M157 (owner 2026-12-18: "stage clarity for network, less light one effect & improve scene
## readability"): NETWORK's packets are its one light. The trays no longer glow, a packet wears no
## halo (a white spark read as a shot), and fewer are sent. Fails on M156.2: the trays added a
## segment each, every packet a halo, one every 0.16 s up to 28.

const TEST_LOG := "user://test_m157_card.jsonl"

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


func test_networks_packets_are_its_one_light() -> void:
	CardGame.next_seed = 7
	CardGame.next_stage_no = 5
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true
	var room: StageRoom = null
	for r in game.stage.rooms:
		if r.kind == StageRoom.NORMAL and not r.cleared and room == null:
			room = r
	game.enter_room(room.index, "")
	var light: RoomLight = game.room_view.light
	light.awake_t = 5.0
	for f in 40:
		light.tick(0.05, game.room_view)
	assert_gt(light.packets.size(), 2, "packets still run the trays")
	assert_lte(light.packets.size(), RoomLight.MAX_PACKETS)
	assert_lte(RoomLight.MAX_PACKETS, 14, "fewer at once (was 28)")
	assert_gte(RoomLight.PACKET_EVERY, 0.3, "sent less often (was 0.16 s)")
	for tr: Array in light.trays:
		for s: Vector4 in light.segs:
			var along := absf(s.y - float(tr[1])) < 0.5 and absf(s.w - float(tr[1])) < 0.5 if bool(tr[0]) \
					else absf(s.x - float(tr[1])) < 0.5 and absf(s.z - float(tr[1])) < 0.5
			assert_false(along, "a tray does not glow")
	for p: Dictionary in light.packets:
		var at: Variant = light.packet_at(p)
		if at == null:
			continue
		for h: Array in light.halos:
			assert_gt((Vector2(h[0]) - (at as Vector2)).length(), 1.0, "a packet wears no halo")
	assert_gt(light.points.size(), 0, "the packets still light the floor")
