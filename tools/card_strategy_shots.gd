extends SceneTree
## M128: windowed captures of STRATEGY MODE (mockup v43), for the builder to look at.
##
##   godot --path . -s tools/card_strategy_shots.gd -- [out_dir] [--small]
##
## A run (seed 7, stage 1): the showcase at 2.4 s; a fight (two beetles, two spies, two enemy shots
## in the air): your turn with the MOVE ring, the forecast and the ghost's "!", the DASH ring, a
## shot landing, the enemy turn; then the stage's boss room on your turn. M128.1: with Booster too,
## the STRATEGY DECK showcase and the hand of four with one card selected.
## M128.2: the turn panel (key caps), an empty magazine with RELOAD lit, T's OFF state (the plate, the
## greyed chip and its tip), the panel on top when the player stands low, the hand mid-deal (the
## booster opening), the dealt hand, the hand on an empty gun. Default out: .check/m128_2.
## --small boots the smallest art frame (534 x 300). Never opens the save (the run scene does not).
## A hard timer quits the tool whatever happens.

const HARD_QUIT := 180.0
var _dir := "res://.check/m128_2"
var _small := false
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[strategy_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
	await process_frame


func _phys(frames: int) -> void:
	for i in frames:
		await physics_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s%s.png" % [_dir, name, "_small" if _small else ""]
	print("[strategy_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


func _boot() -> void:
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = 7
	script.next_stage_no = 1
	if _small:
		script.force_art = Vector2i(534, 300)
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(40)
	root.get_node(^"RunState").set(&"invincible", true)
	_game.legend_show.manual = true


func _fresh() -> void:
	_game.strategy.leave()
	_game.queue_free()
	await _wait(4)
	root.get_node(^"RunState").call(&"clear_pauses")
	await _boot()


## Slots `ids` into `bays`; the showcase of `name` at `t` seconds is captured as `tag`, then it ends.
func _form(name: String, ids: Array, bays: Array, tag: String, t := 2.4) -> void:
	for i in ids.size():
		_game.card.call(&"slot_in", String(ids[i]), int(bays[i]))
	await _wait(150)
	_game.legend_show.call(&"clear")
	_game.combo_banner.call(&"clear")
	_game.buff_bar.call(&"clear")
	_game.legends_shown.clear()
	_game.call(&"call_out_legend", name)
	_game.legend_show.call(&"advance", 0.0)
	_game.legend_show.set(&"age", t)
	_game.legend_show.call(&"advance", 0.0)
	await _wait(3)
	if tag != "":
		await _shot(tag)
	for i in 4:
		_game.legend_show.call(&"advance", 4.0)
	await _wait(3)


func _foes() -> Array:
	var out: Array = []
	for e in root.get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


func _kill_all() -> void:
	for round_n in 3:
		for e in _foes():
			var h: Node = e.get_node_or_null(^"Health")
			if h != null and not h.get(&"dead"):
				h.call(&"kill", load("res://core/damage_info.gd").call(&"make", 999.0, &"projectile", &"player", (e as Node2D).global_position))
		await _phys(4)
	for p in root.get_tree().get_nodes_in_group(&"enemy_projectile"):
		p.queue_free()
	await _phys(2)


## The mockup's fight: two beetles and two spies round the player, two spy shots in the air.
func _fight() -> void:
	await _kill_all()
	_game.room().cleared = false
	var me: Vector2 = _game.player.global_position
	var foes := load("res://card/card_foes.gd")
	var made: Array = []
	for f: Array in [["beetle", Vector2(-380, -300)], ["beetle", Vector2(420, -250)], ["spy", Vector2(-20, -380)], ["spy", Vector2(520, 30)]]:
		made.append(foes.call(&"spawn", String(f[0]), me + Vector2(f[1])))
	await _phys(2)
	for e: Node in made:
		var h: Node = e.get_node_or_null(^"Health")
		if h != null:
			h.set(&"base_max_hp", 40.0)
			h.set(&"hp_ratio", 1.0)
	var rs := root.get_node(^"RunState")
	for f: Array in [[Vector2(-20, -330), Vector2(0, 1)], [Vector2(470, 30), Vector2(-1, -0.3)]]:
		var from: Vector2 = me + Vector2(f[0])
		rs.call(&"spawn", load("res://entities/projectile.tscn"), from, {&"kind": &"enemy_projectile", &"faction": &"enemy",
			&"velocity": Vector2(f[1]).normalized() * 260.0, &"damage": 1.0})
	for i in 200:
		if _game.strategy.your_turn():
			break
		await _phys(1)
	await _wait(4)


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a == "--small":
			_small = true
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var settings: Dictionary = (load("res://core/save_game.gd") as GDScript).call(&"state").settings
	settings["reduce_flashing"] = false
	await _boot()
	await _form("STRATEGY MODE", ["slow_motion", "path", "anticipation"], [0, 2, 3], "")
	await _fight()
	var s: RefCounted = _game.strategy
	var me: Vector2 = _game.player.global_position
	# The turn panel: MOVE picked, the ghost where the spy's shot comes down (its "!").
	s.set(&"mode", "MOVE")
	s.set(&"pointer", me + Vector2(-20, -140))
	await _wait(12)
	await _shot("01_panel_move")
	s.set(&"mode", "DASH")
	s.set(&"pointer", me + Vector2(-420, 60))
	await _wait(3)
	await _shot("02_panel_dash")
	s.set(&"mode", "SHOT")
	var target: Node2D = _foes()[0]
	s.set(&"pointer", target.global_position)
	await _wait(2)
	await _shot("03_panel_shot")
	# An empty magazine: SHOT dark ("EMPTY"), RELOAD lit gold.
	var w: Object = _game.call(&"loadout").call(&"current")
	w.set(&"mag_left", 0)
	s.call(&"shoot_at", target.global_position)   # refused: "EMPTY: RELOAD" in the panel's top row
	await _wait(3)
	await _shot("04_empty_reload")
	s.call(&"reload")
	s.call(&"shoot_at", target.global_position)
	await _phys(1)
	await _shot("05_reloaded_shot")
	s.call(&"end_turn")
	await _phys(24)
	await _shot("06_enemy_turn")
	for i in 120:
		if s.call(&"your_turn"):
			break
		await _phys(1)
	# T: real time, the OFF plate; the chip greyed, its tip under the pointer.
	s.call(&"toggle")
	await _phys(20)
	await _shot("07_toggle_off")
	var bar: Node2D = _game.get(&"buff_bar")
	var at: Vector2 = bar.position + Vector2(load("res://systems/skins/art/kit_route.gd").call(&"slot_at", int(bar.call(&"index_of", "STRATEGY MODE")))) + Vector2(6, 6)
	_game.set(&"_mouse_ui", at)
	await _wait(3)
	await _shot("07b_toggle_off_tip")
	s.call(&"toggle")
	await _phys(2)
	_game.set(&"_mouse_ui", Vector2.INF)
	# The player low in the room: the panel sits under the plate.
	var fl: Rect2 = load("res://card/stage_room.gd").call(&"floor_rect")
	_game.player.global_position = Vector2(fl.get_center().x - 60, fl.end.y - 40)
	s.set(&"mode", "MOVE")
	s.set(&"pointer", _game.player.global_position + Vector2(160, -40))
	await _wait(4)
	await _shot("08_panel_top")
	# The boss on your turn.
	s.call(&"leave")
	_game.call(&"dev_room", "boss")
	for i in 400:
		if s.call(&"your_turn"):
			break
		await _phys(1)
	await _wait(12)
	s.set(&"mode", "MOVE")
	s.set(&"pointer", _game.player.global_position + Vector2(160, -60))
	await _wait(3)
	await _shot("09_boss_turn")
	# M128.1 / M128.2: the hand (Booster as the 4th chip), dealt out of a pack.
	await _fresh()
	await _form("STRATEGY DECK", ["slow_motion", "path", "anticipation", "booster"], [0, 1, 2, 3], "")
	var lo: Node = _game.call(&"loadout")
	var gun: Object = lo.call(&"current")
	var bullets := load("res://card/card_bullets.gd")
	bullets.call(&"give", gun, "pierce", false, 1)
	await _fight()
	s = _game.strategy
	for frac: float in [0.25, 0.4, 0.62]:
		s.set(&"deal_shift", int(s.get(&"dealt_at")) + roundi(frac * 600.0) - Time.get_ticks_msec())
		await _wait(1)
		await _shot("10_deal_%d" % roundi(frac * 100.0))
	s.set(&"deal_shift", 0)
	s.call(&"finish_deal")
	s.set(&"hand", [{"c": "MOVE", "used": false}, {"c": "PIERCE", "used": false},
		{"c": "SHOT", "used": false}, {"c": "DASH", "used": false}])
	s.call(&"select_card", 1)
	s.set(&"pointer", _foes()[1].global_position)
	var cards: Array = (s.call(&"buttons") as Array).filter(func(b: Dictionary) -> bool: return b.has("card"))
	_game.set(&"_mouse_ui", (cards[2]["rect"] as Rect2).get_center() + Vector2(4, 0))
	await _wait(3)
	await _shot("11_hand")
	# A card played leaves the hand; the gun empty: the shot cards dark, RELOAD lit.
	s.call(&"shoot_at", _foes()[1].global_position)
	(lo.call(&"current") as Object).set(&"mag_left", 0)
	_game.set(&"_mouse_ui", Vector2.INF)
	await _phys(1)
	await _wait(3)
	await _shot("12_hand_empty")
	_game.strategy.leave()
	_game.queue_free()
	await _wait(4)
	root.get_node(^"RunState").call(&"clear_pauses")
	quit(0)
