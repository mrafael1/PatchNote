extends SceneTree
## M117.6 (mockup v36h): windowed captures of the in-run shop: the room (the tail out of its floor
## gland), the dialogue open (BUY, then SELL), the HIGH ROLLER slot machine after a spin, CHEATER at
## half suspicion, and the caught state (security in, the racks locked).
## M117.6.1: the price tag up close, the bits spilling out of the machine, the caught room with its
## alarm and the tail sunk, the overclocked dialogue with a LINK LV UP.
##
##   godot --path . -s tools/card_shop_shots.gd -- [out_dir]      (default res://.check/m117_6/shop)
##
## Real window at 1602 x 900. Never opens the save (the run scene does not). The player is
## invincible. A hard timer quits the tool whatever happens.

const HARD_QUIT := 150.0
var _dir := "res://.check/m117_6/shop"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[card_shop_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[card_shop_shots] %s (%d)" % [path, image.save_png(path)])


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	_game._unhandled_input(ev)


## Under the racks, where E spins.
func _to_slots(shop: Object) -> void:
	var r: Rect2 = shop.call(&"slots_rect")
	_game.player.global_position = Vector2(r.get_center().x, r.end.y - 8) * 3.0


func _spin(shop: Object, settle: bool) -> void:
	shop.call(&"spin")
	if settle:
		await _wait(80)
		shop.call(&"_settle")


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	DisplayServer.window_set_size(Vector2i(1602, 900))
	for i in 6:
		await process_frame
	var card_game: GDScript = load("res://card/card_game.gd")
	card_game.next_seed = 7
	card_game.next_stage_no = 1
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(30)
	root.get_node("RunState").invincible = true
	_game.card.slot_in("shop", 0, 1)
	_game.card.slot_in("timer", 1, 1)
	var shop: Object = _game.card.module("shop")
	_game.enter_room(int(shop.call(&"room_index")), "s")
	_game.bits = 60
	await _wait(40)
	# 1: the room: the tail in the middle, the player close (it leans, the E cap over it).
	var foot: Vector2 = Vector2(shop.call(&"tail_foot"))
	_game.player.global_position = (foot + Vector2(26, 22)) * 3.0
	await _wait(30)
	await _shot("1_room")
	# 2: E: the dialogue (BUY), the second cell chosen; then Q: SELL.
	_game.player.global_position = (foot + Vector2(0, 18)) * 3.0
	await _wait(6)
	shop.call(&"open_panel")
	_key(KEY_D)
	await _wait(10)
	await _shot("2_dialogue_buy")
	_key(KEY_Q)
	await _wait(10)
	await _shot("3_dialogue_sell")
	_key(KEY_ESCAPE)
	await _wait(10)
	# 4: HIGH ROLLER (Shop + Gold): the racks wake up; a spin, the reels stopped, the word over them.
	_game.card.slot_in("gold", 2, 1)
	_game.bits = 60
	_to_slots(shop)
	await _wait(20)
	await _shot("4_slots_idle")
	await _spin(shop, false)
	await _wait(20)
	await _shot("5_slots_spinning")
	await _wait(60)
	shop.call(&"_settle")
	await _wait(6)
	await _shot("6_slots_normal")
	# 7: the price tag up close (a crop is made from this shot).
	await _shot("7_price_tag")
	# 8: a win's bits spilling out of the machine in arcs (the player stands off the fan).
	var fr: Rect2 = load("res://card/stage_room.gd").floor_rect()
	_game.card.slot_in("lucky_7", 3, 0)
	_game.bits = 60
	await _wait(80)
	_game.player.global_position = fr.end - Vector2(40, 40)
	shop.call(&"spin")
	await _wait(70)
	await _wait(8)
	await _shot("8_bits_spilling")
	await _wait(60)
	await _shot("9_bits_landed")
	# 10: CHEATER: three more wins (no meter shows), then caught: CHEATER DETECTED, the alarm, the
	# tail sinking into its gland.
	_to_slots(shop)
	await _wait(4)
	for i in 4:
		await _spin(shop, true)
	await _wait(30)
	await _shot("10_caught_alarm")
	await _wait(40)
	await _shot("11_caught_alarm_later")
	# 12: overclocked: a stock with a LINK LV UP (forced for the shot), the dialogue on it.
	for e in get_nodes_in_group(&"enemy"):
		e.queue_free()
	_game.card.eject(_game.card.find("lucky_7"))
	_game.card.eject(_game.card.find("gold"))
	(_game.memo["shop"] as Dictionary).erase("slots")   # a fresh machine (the tail back up)
	_game.card.upgrade(_game.card.find("shop"))
	await _wait(30)
	(_game.memo["shop"] as Dictionary)["link"] = "SWIFT LINK"
	_game.player.global_position = (Vector2(shop.call(&"tail_foot")) + Vector2(0, 18)) * 3.0
	await _wait(6)
	shop.call(&"open_panel")
	for i in 4:
		_key(KEY_D)
	await _wait(10)
	await _shot("12_oc_link_lv_up")
	quit(0)
