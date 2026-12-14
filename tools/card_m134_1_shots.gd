extends SceneTree
## M134.1: windowed captures of STRATEGY MODE's module actions, PIGGYBACK with Level-up and the
## Lucky Charm's clover, for the builder to look at.
##
##   godot --path . -s tools/card_m134_1_shots.gd -- [out_dir]
##
## A run (seed 7, stage 1), STRATEGY MODE in bays 0 2 3 and EXPANSION BAY's 5th bay: Teleport and
## Grapple in bays 1 and 4 (the panel's second row: BLINK 4, HOOK 5); BLINK picked (its ring and the
## ghost), blinked; HOOK picked, a beetle pulled; Parry's STANCE armed; Trainer's CAPTURE aimed at a
## weak beetle; nine bays with six module actions (the rows wrap). Then Bank + Level-up (PIGGYBACK, no
## Trainer: the piggy in the room) and the CODEX read; the Lucky Charm's clover on the offer card, the
## chip and widget, its icon, chip window and install plate enlarged. Default out: .check/m134_1.
## Never opens the save (the run scene does not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 200.0
var _dir := "res://.check/m134_1"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m134_1_shots] hard quit")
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
	var path := "%s/%s.png" % [_dir, name]
	print("[m134_1_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


func _boot() -> void:
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = 7
	script.next_stage_no = 1
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(40)
	root.get_node(^"RunState").set(&"invincible", true)
	if _game.get(&"legend_show") != null:
		_game.legend_show.manual = true


func _fresh() -> void:
	if _game.strategy != null:
		_game.strategy.leave()
	_game.queue_free()
	await _wait(4)
	root.get_node(^"RunState").call(&"clear_pauses")
	await _boot()


func _quiet() -> void:
	_game.legend_show.call(&"clear")
	_game.combo_banner.call(&"clear")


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


## Two beetles and a spy round the player; then your turn.
func _fight(hp := 40.0) -> void:
	await _kill_all()
	_game.room().cleared = false
	var me: Vector2 = _game.player.global_position
	var foes := load("res://card/card_foes.gd")
	var made: Array = []
	for f: Array in [["beetle", Vector2(-380, -260)], ["beetle", Vector2(300, -40)], ["spy", Vector2(-40, -380)]]:
		made.append(foes.call(&"spawn", String(f[0]), me + Vector2(f[1])))
	await _phys(2)
	for e: Node in made:
		var h: Node = e.get_node_or_null(^"Health")
		if h != null:
			h.set(&"base_max_hp", hp)
			h.set(&"hp_ratio", 1.0)
	await _until_yours()
	await _wait(30)   # the panel's rise (160 ms) done


func _until_yours() -> void:
	for i in 300:
		if _game.strategy.your_turn():
			break
		await _phys(1)


func _strategy(extra: Dictionary, bays := 5) -> void:
	_game.legends_shown["STRATEGY MODE"] = true
	_game.card.slots.resize(bays)
	_game.tower.call(&"set_units", mini(bays, 5))
	for i in 3:
		_game.card.call(&"slot_in", ["slow_motion", "anticipation", "path"][i], [0, 2, 3][i])
	for b: int in extra:
		_game.card.call(&"slot_in", String(extra[b]), b)
	await _wait(120)
	_quiet()
	_game.buff_bar.call(&"clear")


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var settings: Dictionary = (load("res://core/save_game.gd") as GDScript).call(&"state").settings
	settings["reduce_flashing"] = false
	await _boot()
	# 1. Teleport + Grapple: two module actions in the second row.
	await _strategy({1: "teleport", 4: "grapple"})
	await _fight()
	var s: RefCounted = _game.strategy
	var me: Vector2 = _game.player.global_position
	s.set(&"mode", "SHOT")
	s.set(&"pointer", (_foes()[1] as Node2D).global_position)
	await _wait(4)
	await _shot("01_bar_two_actions")
	s.call(&"mod_pick", "teleport")
	var to := me + Vector2(-150, 60)
	s.set(&"pointer", to)
	await _wait(4)
	await _shot("02_blink_aim")
	s.call(&"act", to)
	await _wait(3)
	await _shot("03_blink_done")
	s.call(&"mod_pick", "grapple")
	var prey: Node2D = _foes()[1]
	prey.global_position = _game.player.global_position + Vector2(240, -60)   # inside the hook's 8 tiles
	s.set(&"pointer", prey.global_position)
	await _wait(3)
	await _shot("04_hook_aim")
	s.call(&"act", prey.global_position)
	await _wait(3)
	await _shot("05_hook_done")
	# 2. Parry + Trainer: STANCE armed, CAPTURE aimed.
	await _fresh()
	await _strategy({1: "parry", 4: "trainer"})
	await _fight()
	s = _game.strategy
	s.call(&"mod_pick", "parry")
	var weak: Node2D = _foes()[1]
	weak.global_position = _game.player.global_position + Vector2(56, 10)
	(weak.get_node(^"Health")).set(&"hp_ratio", 0.1)
	s.call(&"mod_pick", "trainer")
	s.set(&"pointer", weak.global_position)
	await _wait(4)
	await _shot("06_stance_armed_capture_aim")
	# 3. Nine bays, six module actions: the rows wrap.
	await _fresh()
	await _strategy({1: "teleport", 4: "flask", 5: "grapple", 6: "booster", 7: "undo", 8: "transform"}, 9)
	await _fight()
	s = _game.strategy
	s.set(&"mode", "SHOT")
	s.set(&"pointer", (_foes()[1] as Node2D).global_position)
	await _wait(4)
	await _shot("07_bar_six_actions")
	var fl: Rect2 = load("res://card/stage_room.gd").call(&"floor_rect")
	_game.player.global_position = Vector2(fl.get_center().x - 60, fl.end.y - 40)
	await _wait(4)
	await _shot("08_bar_six_on_top")
	# 4. PIGGYBACK with Bank + Level-up (no Trainer).
	await _fresh()
	await _kill_all()
	_game.card.call(&"slot_in", "bank", 0)
	_game.card.call(&"slot_in", "level_up", 1)
	await _wait(150)
	await _shot("10_piggyback_banner")
	_quiet()
	await _wait(60)
	await _shot("11_piggyback_room")
	# 5. The clover: the offer card, then slotted (chip, widget).
	await _fresh()
	await _kill_all()
	_game.call(&"_show_offer", {"id": "lucky_7", "flavour": "plain", "line": "Try this?"})
	_game.player.global_position = _game.get(&"offer_spot") + Vector2(60, 40)
	await _wait(170)
	await _shot("20_clover_offer")
	_game.call(&"take_offer")
	await _wait(200)
	_quiet()
	await _wait(10)
	await _shot("21_clover_slotted")
	_enlarged()
	_game.strategy.leave()
	_game.queue_free()
	await _wait(4)
	root.get_node(^"RunState").call(&"clear_pauses")
	await _board()
	quit(0)


## The icon (16 px), a few install-plate frames, enlarged x8 side by side.
func _enlarged() -> void:
	var kc: GDScript = load("res://systems/skins/art/kit_card.gd")
	var ifx: GDScript = load("res://card/install_fx.gd")
	var parts: Array = [kc.call(&"icon", "lucky_7", "LOOT"), kc.call(&"icon", "gold", "LOOT")]
	for f in [0, 2, 4]:
		var p: Object = ifx.call(&"plate_buf", "lucky_7", f, false)
		if p != null:
			parts.append(p)
	var w := 8
	for b: Object in parts:
		w += (b.get(&"img") as Image).get_width() * 8 + 8
	var hh := 0
	for b: Object in parts:
		hh = maxi(hh, (b.get(&"img") as Image).get_height() * 8)
	var out := Image.create(w, hh + 16, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.1, 0.1, 0.12))
	var x := 8
	for b: Object in parts:
		var im: Image = (b.get(&"img") as Image).duplicate()
		im.resize(im.get_width() * 8, im.get_height() * 8, Image.INTERPOLATE_NEAREST)
		out.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(x, 8))
		x += im.get_width() + 8
	var path := "%s/22_clover_enlarged.png" % _dir
	print("[m134_1_shots] %s (%d)" % [path, out.save_png(path)])


## The CODEX (hub, PATCH NOTES) with every combo found; PIGGYBACK's read (BANK + TRAINER OR LEVEL-UP).
func _board() -> void:
	var prof: GDScript = load("res://core/card_profile.gd")
	prof.call(&"clear_discovered")
	var all: Array[String] = []
	for row: Array in (load("res://card/card_combos.gd") as GDScript).get(&"TABLE"):
		if not String(row[0]) in all:
			all.append(String(row[0]))
	for n: String in all:
		prof.call(&"discover", "combos", n)
	all.sort()
	prof.set(&"combos_seen", all)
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
	var board: Node = _game.patch_board
	board.set(&"calm", true)
	for i in (board.get(&"entries") as Array).size():
		if String(board.get(&"entries")[i]["name"]) == "PIGGYBACK":
			board.set(&"sel", i)
	await _wait(4)
	await _shot("12_codex_piggyback_read")
	prof.call(&"clear_discovered")
	_game.queue_free()
	await _wait(4)
	root.get_node(^"RunState").call(&"clear_pauses")
