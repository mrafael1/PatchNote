extends SceneTree
## M128: windowed captures of STRATEGY MODE (mockup v43), for the builder to look at.
##
##   godot --path . -s tools/card_strategy_shots.gd -- [out_dir] [--small]
##
## A run (seed 7, stage 1): the showcase at 2.4 s; a fight (two beetles, two spies, two enemy shots
## in the air): your turn with the MOVE ring, the forecast and the ghost's "!", the DASH ring, a
## shot landing, the enemy turn; then the stage's boss room on your turn. M128.1: with Booster too,
## the STRATEGY DECK showcase and the hand (both gone in M132.3).
## M128.2: the turn panel (key caps), an empty magazine with RELOAD lit, T's OFF state (the plate, the
## greyed chip and its tip), the panel on top when the player stands low.
## M132.3: with Trainer too, the STRATEGY SQUAD showcase (M137.1: gone, the squad is STRATEGY MODE with the Trainer); a squad turn (two monsters: your panel with
## TAB TEAM, a monster selected with its MOVE ring, its ATTACK reach and targets, its bite landed,
## the second monster selected); the CODEX board with SQUAD (no DECK) and its read.
## M132.4: the ACTIONS pips after 1 and 3 actions (04b, 05b); the squad plays in its SQUAD phase
## after END TURN (15-18: the first monster, then the second); T's big key cap on every tag. Default
## out: .check/m132_4.
## --small boots the smallest art frame (534 x 300). Never opens the save (the run scene does not).
## A hard timer quits the tool whatever happens.

const HARD_QUIT := 180.0
var _dir := "res://.check/m132_4"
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
	if _game.get(&"legend_show") != null:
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
	await _wait(2)
	await _shot("04b_one_action")   # M132.4: RELOAD took 1 of the 3 actions
	s.call(&"shoot_at", target.global_position)
	await _phys(1)
	await _shot("05_reloaded_shot")
	s.call(&"shoot_at", target.global_position)
	await _phys(1)
	await _wait(2)
	await _shot("05b_no_actions")   # 3 actions taken: the pips out, END TURN gold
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
	# M132.3: the squad (Trainer as the 4th chip; M137.1: no showcase of its own, STRATEGY MODE's plays): two monsters, a squad turn.
	await _fresh()
	await _form("STRATEGY MODE", ["slow_motion", "trainer", "anticipation", "path"], [0, 1, 2, 3], "")
	var tr: Object = _game.card.call(&"module", "trainer")
	tr.set(&"state", 1)   # a second cage
	await _kill_all()
	me = _game.player.global_position
	var foes := load("res://card/card_foes.gd")
	for f: Array in [["beetle", Vector2(-110, 70)], ["spy", Vector2(120, 80)]]:
		var e: Node = foes.call(&"spawn", String(f[0]), me + Vector2(f[1]))
		await _phys(2)
		tr.call(&"capture", e, true)
		await _phys(2)
	await _wait(30)
	await _fight()
	s = _game.strategy
	s.set(&"mode", "SHOT")
	s.set(&"pointer", _foes()[0].global_position)
	await _wait(3)
	await _shot("14_squad_your_panel")
	s.call(&"end_turn")   # M132.4: the SQUAD phase, the first monster up (its panel rises: 160 ms)
	await _wait(20)
	var body: Node2D = s.call(&"unit_body", 0)
	s.set(&"pointer", body.global_position + Vector2(-160, -110))
	await _wait(3)
	await _shot("15_squad_move")
	s.call(&"unit_move", 0, body.global_position + Vector2(-160, -110))
	var prey: Node2D = _foes()[0]
	prey.global_position = body.global_position + Vector2(56, -6)
	s.set(&"mode", "ATTACK")   # key 2 (none was in reach when it moved: MOVE stayed picked)
	s.set(&"pointer", prey.global_position)
	await _wait(3)
	await _shot("16_squad_attack")
	s.call(&"unit_attack", 0, prey.global_position)   # its 2nd action: spent, the second monster is up
	await _wait(2)
	await _shot("17_squad_hit")
	s.set(&"pointer", (s.call(&"unit_body", 1) as Node2D).global_position + Vector2(0, -150))
	await _wait(2)
	await _shot("18_squad_second")
	_game.strategy.leave()
	_game.queue_free()
	await _wait(4)
	root.get_node(^"RunState").call(&"clear_pauses")
	await _board()
	quit(0)


## M132.3: the CODEX (hub, PATCH NOTES) with every combo found, STRATEGY SQUAD new; its read (M137.1: STRATEGY MODE new, the squad has no cell).
func _board() -> void:
	var prof: GDScript = load("res://core/card_profile.gd")
	prof.call(&"clear_discovered")
	var all: Array[String] = []
	for row: Array in (load("res://card/card_combos.gd") as GDScript).get(&"TABLE"):
		if not String(row[0]) in all:
			all.append(String(row[0]))
	for n: String in all:
		prof.call(&"discover", "combos", n)
	var seen: Array[String] = []
	for n: String in all:
		if n != "STRATEGY MODE":   # M137.1: STRATEGY SQUAD is no combo now
			seen.append(n)
	seen.sort()
	prof.set(&"combos_seen", seen)
	var script: GDScript = load("res://card/card_game.gd")
	script.force_title = true
	await _boot()
	_game.title.zoomed = true
	_game.call(&"_on_title", "play")
	await _wait(40)
	var hub: Node = _game.hub
	var icons: Array = (load("res://card/card_hub.gd") as GDScript).get_script_constant_map()["ICONS"]
	for i in icons.size():
		if String(icons[i].id) == "patch_notes":
			hub.call(&"set_sel", i)
	await _wait(50)
	hub.call(&"confirm")
	for i in 600:
		if _game.get(&"patch_board") != null:
			break
		await _wait(1)
	await _wait(40)
	await _shot("20_codex_board_1")
	var board: Node = _game.patch_board
	board.set(&"calm", true)
	for i in (board.get(&"entries") as Array).size():
		if String(board.get(&"entries")[i]["name"]) == "STRATEGY MODE":
			board.set(&"sel", i)
	await _wait(2)
	await _shot("21_codex_squad_read")
	_game.queue_free()
	await _wait(4)
	root.get_node(^"RunState").call(&"clear_pauses")
