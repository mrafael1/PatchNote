extends SceneTree
## M132: windowed captures of the Overheat module and its pairs COOLANT and RED HOT, to look at.
##
##   godot --path . -s tools/card_overheat_m132_shots.gd -- [out_dir]
##
## 00: a sheet of the module's art (x4 / x2): its icon, its three chips, its widget in each state
## (PROTOTYPE cold / warm / venting; 1.0 hot with the boost lamp / COOLANT's drink; overclocked with the
## free vent / venting), its install plate. The CODEX board (hub, PATCH NOTES) with every combo found
## and the two new ones NEW (board 2, COOLANT and RED HOT read). In play (seed 7, stage 1): the heat bar
## under the player after one dash and after three, a full bar costing a heart (mortal for that shot),
## the overclocked vent blast, COOLANT's drink, RED HOT's burning return (and the heat bar under
## reduce_flashing). The profile is off under -s: the save is never opened. A hard timer quits the
## tool whatever happens.

const HARD_QUIT := 200.0
const NEW: Array[String] = ["COOLANT", "RED HOT"]
var _dir := "res://.check/m132"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m132_shots] hard quit")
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
	print("[m132_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


func _rs() -> Node:
	return root.get_node(^"RunState")


func _boot(title := false) -> void:
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = 7
	script.next_stage_no = 1
	script.force_title = title
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(40)
	_rs().set(&"invincible", true)
	if not title:
		_game.legend_show.manual = true


func _end_game() -> void:
	_rs().set(&"invincible", true)
	_game.queue_free()
	await _wait(4)
	_rs().call(&"clear_pauses")


## The art sheet: every piece at x4 (the 1.0 / overclocked widgets x2) on a dark ground.
func _sheet() -> void:
	var kc: GDScript = load("res://systems/skins/art/kit_card.gd")
	var ifx: GDScript = load("res://card/install_fx.gd")
	var ka: GDScript = load("res://systems/skins/art/kit_art.gd")
	var big := Image.create(560, 680, false, Image.FORMAT_RGBA8)
	big.fill(ka.call(&"c", "ink", 1))
	var put := func(b: Object, x: int, y: int, k: int) -> void:
		var src: Image = (b.get(&"img") as Image).duplicate()
		src.resize(src.get_width() * k, src.get_height() * k, Image.INTERPOLATE_NEAREST)
		big.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(x, y))
	put.call(kc.call(&"icon", "overheat", "RISK"), 6, 6, 4)
	for st in 3:
		put.call(kc.call(&"chip", "overheat", "RISK", st, 2), 80 + st * 100, 6, 4)
	var states := [
		[{"heat": 0.0}, 0, 4, Vector2i(6, 116)], [{"heat": 0.55}, 0, 4, Vector2i(280, 116)],
		[{"heat": 1.0, "vent": true}, 0, 2, Vector2i(6, 300)], [{"heat": 0.7, "hot": true}, 1, 2, Vector2i(186, 300)],
		[{"heat": 0.0, "cool": true}, 1, 2, Vector2i(366, 300)],
		[{"heat": 0.35, "free": true}, 2, 4, Vector2i(6, 484)], [{"heat": 1.0, "hot": true, "vent": true}, 2, 4, Vector2i(280, 484)]]
	for row: Array in states:
		put.call(kc.call(&"widget", "overheat", row[0], 0.3, int(row[1])), (row[3] as Vector2i).x, (row[3] as Vector2i).y, int(row[2]))
	put.call(ifx.call(&"plate_buf", "overheat", 3, false, 1), 6, 400, 2)
	var path := "%s/00_art_sheet.png" % _dir
	print("[m132_shots] %s (%d)" % [path, big.save_png(path)])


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
		if not n in NEW:
			seen.append(n)
	seen.sort()
	prof.set(&"combos_seen", seen)
	await _boot(true)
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
	await _wait(60)
	await _shot("01_codex_board_1")
	var board: Node = _game.patch_board
	board.set(&"calm", true)
	for name: String in NEW:
		for i in (board.get(&"entries") as Array).size():
			if String(board.get(&"entries")[i]["name"]) == name:
				board.call(&"flip", int(board.get(&"entries")[i]["page"]))
				await _wait(20)
				board.set(&"sel", i)
		await _wait(3)
		await _shot("02_codex_%s" % name.to_lower().replace(" ", "_"))
	await _end_game()
	(load("res://card/card_game.gd") as GDScript).set(&"force_title", false)


## A run with `ids` slotted in bays 0.. at `states`, its room emptied.
func _play(ids: Array, states: Dictionary = {}) -> void:
	await _boot()
	for i in ids.size():
		_game.card.call(&"slot_in", String(ids[i]), i, int(states.get(ids[i], 0)))
	await _wait(150)
	for e in get_nodes_in_group(&"enemy"):
		var h: Node = _comp(e, "Health")
		if h != null:
			h.call(&"kill", _dmg(999.0, (e as Node2D).global_position))
	await _wait(20)
	for p in get_nodes_in_group(&"pickup"):
		p.get_parent().remove_child(p)
		p.queue_free()
	_game.combo_banner.call(&"clear")


func _comp(n: Node, cls: String) -> Node:
	for c in n.get_children():
		var s: Script = c.get_script()
		if s != null and s.get_global_name() == cls:
			return c
	return null


func _dmg(n: float, at: Vector2) -> Object:
	return (load("res://core/damage_info.gd") as GDScript).call(&"make", n, &"projectile", &"player", at, &"tool")


func _me() -> Vector2:
	return _game.player.global_position


func _foe(off: Vector2, id := "trojan", hp := 60.0) -> Node2D:
	var foe: Node2D = (load("res://card/card_foes.gd") as GDScript).call(&"spawn", id, _me() + off)
	await _wait(2)
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	foe.global_position = _me() + off
	var h: Node = _comp(foe, "Health")
	if h != null:
		h.set(&"min_max_hp", hp)
		h.set(&"hp_ratio", 1.0)
	return foe


func _heat() -> Object:
	return _game.card.call(&"module", "overheat")


func _dash(d: Vector2) -> void:
	var dasher: Node = _comp(_game.player, "Dasher")
	dasher.call(&"try_dash", d)


func _rising() -> void:
	await _play(["overheat"], {"overheat": 1})
	_dash(Vector2.RIGHT)
	await _wait(16)
	await _shot("10_heat_after_one_dash")
	_dash(Vector2.LEFT)
	await _wait(14)
	_dash(Vector2.DOWN)
	await _wait(14)
	await _shot("11_heat_after_three_dashes")
	await _end_game()


func _heart() -> void:
	await _play(["overheat"])
	var o := _heat()
	o.set(&"heat", 0.9)
	_rs().set(&"invincible", false)
	_dash(Vector2.RIGHT)
	for i in 60:
		await _wait(1)
		if int(o.get(&"hearts")) > 0:
			break
	await _wait(3)
	await _shot("12_full_bar_costs_a_heart")
	await _end_game()


func _vent() -> void:
	await _play(["overheat"], {"overheat": 2})
	for off: Vector2 in [Vector2(-70, -30), Vector2(80, 10), Vector2(10, 90), Vector2(260, 0)]:
		await _foe(off)
	var o := _heat()
	o.set(&"heat", 1.0)
	await _wait(3)
	await _shot("13_overclocked_vent_blast")
	await _wait(30)
	await _shot("14_after_the_vent")
	await _end_game()


func _coolant() -> void:
	await _play(["overheat", "flask"])
	var o := _heat()
	var h: Node = _comp(_game.player, "Health")
	h.set(&"hp_ratio", 0.5)
	o.set(&"heat", 0.85)
	await _wait(10)
	await _shot("15_coolant_before")
	_game.card.call(&"module", "flask").call(&"drink")
	await _wait(5)
	await _shot("16_coolant_drink")
	await _end_game()


func _red_hot(calm: bool) -> void:
	var settings: Dictionary = (load("res://core/save_game.gd") as GDScript).call(&"state").settings
	settings["reduce_flashing"] = calm
	await _play(["overheat", "parry"], {"overheat": 1})
	await _foe(Vector2(300, 0))
	var o := _heat()
	var parry: Object = _game.card.call(&"module", "parry")
	o.set(&"heat", 0.8)
	parry.call(&"start")
	var input: Object = _game.player.get(&"input")
	input.set(&"aim_dir", Vector2.RIGHT)   # at the trojan
	parry.call(&"guard_hit", (load("res://core/damage_info.gd") as GDScript).call(&"make", 2.0, &"projectile", &"enemy", _me() + Vector2(120, 0), &""))
	await _wait(7)
	await _shot("18_red_hot_reduce_flashing" if calm else "17_red_hot_burning_return")
	settings["reduce_flashing"] = false
	await _end_game()


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var settings: Dictionary = (load("res://core/save_game.gd") as GDScript).call(&"state").settings
	settings["reduce_flashing"] = false
	_sheet()
	await _board()
	await _rising()
	await _heart()
	await _vent()
	await _coolant()
	await _red_hot(false)
	await _red_hot(true)
	quit(0)
