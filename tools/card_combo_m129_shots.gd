extends SceneTree
## M129: windowed captures of the nine new secret pairs and the two new legendaries, to look at.
##
##   godot --path . -s tools/card_combo_m129_shots.gd -- [out_dir] [--small]
##
## The CODEX board (hub, PATCH NOTES) with every combo found and the eleven new ones NEW: board 1,
## board 2 (STAMPEDE and BLADE DANCE), a new pair read; STAMPEDE's and BLADE DANCE's showcases at
## 2.4 s; in play (seed 7, stage 1, the player invincible): SPIN CYCLE mid-swing and its 360 cut,
## STAMPEDE's charge (two monsters), BLADE DANCE's queued strikes in the slow and the chain landing. --small boots
## the smallest art frame (534 x 300). The profile is off under -s: the found combos live in memory
## only, the save is never opened. A hard timer quits the tool whatever happens.

const HARD_QUIT := 180.0
const NEW: Array[String] = ["SPIN CYCLE", "LAST CALL", "HIVE MIND", "PATIENT ZERO", "RICOCHET", "PIGGYBACK", "TIME BOMB",
	"DOUBLE OR NOTHING", "SPEED LOADER", "STAMPEDE", "BLADE DANCE"]
var _dir := "res://.check/m129"
var _small := false
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m129_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s%s.png" % [_dir, name, "_small" if _small else ""]
	print("[m129_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


func _rs() -> Node:
	return root.get_node(^"RunState")


func _boot(title := false) -> void:
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = 7
	script.next_stage_no = 1
	script.force_title = title
	if _small:
		script.force_art = Vector2i(534, 300)
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(40)
	_rs().set(&"invincible", true)
	if not title:
		_game.legend_show.manual = true


func _end_game() -> void:
	_game.queue_free()
	await _wait(4)
	_rs().call(&"clear_pauses")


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
	for i in (board.get(&"entries") as Array).size():
		if String(board.get(&"entries")[i]["name"]) == "SPIN CYCLE":
			board.set(&"sel", i)
	await _wait(2)
	await _shot("02_codex_spin_cycle_read")
	board.call(&"flip", 1)
	await _wait(20)
	await _shot("03_codex_board_2")
	for i in (board.get(&"entries") as Array).size():
		if String(board.get(&"entries")[i]["name"]) == "BLADE DANCE":
			board.set(&"sel", i)
	await _wait(2)
	await _shot("04_codex_blade_dance_read")
	await _end_game()
	(load("res://card/card_game.gd") as GDScript).set(&"force_title", false)


## Legendary `name`'s showcase from a clean slate, held at `t` s.
func _legend(name: String, ids: Array, bays: Array, t: float, tag: String) -> void:
	await _boot()
	for i in ids.size():
		_game.card.call(&"slot_in", String(ids[i]), int(bays[i]))
	await _wait(150)
	_game.legend_show.call(&"clear")
	_game.combo_banner.call(&"clear")
	_game.buff_bar.call(&"clear")
	_game.legends_shown.clear()
	_game.call(&"call_out_legend", name)
	_game.legend_show.call(&"advance", 0.0)
	var ls: Node = _game.legend_show
	ls.set(&"age", t)
	ls.call(&"advance", 0.0)
	await _wait(3)
	await _shot(tag)
	await _end_game()


## A run with `ids` slotted (the showcases count as shown), its room emptied.
func _play(ids: Array, states: Dictionary = {}) -> void:
	await _boot()
	_game.legends_shown["STAMPEDE"] = true
	_game.legends_shown["BLADE DANCE"] = true
	for i in ids.size():
		_game.card.call(&"slot_in", String(ids[i]), i, int(states.get(ids[i], 0)))
	await _wait(150)
	for e in get_nodes_in_group(&"enemy"):
		var h: Node = _comp(e, "Health")
		if h != null:
			h.call(&"kill", _dmg(999.0, (e as Node2D).global_position))
	await _wait(20)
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


func _spin() -> void:
	await _play(["grapple", "katana"])
	await _foe(Vector2(170, 0))
	await _foe(Vector2(190, 70))
	await _foe(Vector2(150, -80))
	var hook: Object = _game.card.call(&"module", "grapple")
	var k: Object = _game.card.call(&"module", "katana")
	hook.call(&"throw", Vector2.RIGHT)
	for i in 40:
		await _wait(1)
		if int(k.get(&"spins")) > 0:
			break
	await _wait(9)
	await _shot("20_spin_cycle_swing")
	for i in 30:
		await _wait(1)
		if int(k.get(&"spin_cuts")) > 0:
			break
	await _shot("21_spin_cycle_cut")
	await _end_game()


func _stampede() -> void:
	await _play(["trainer", "swarm", "grapple"], {"trainer": 2})   # overclocked: a team of three
	var tr: Object = _game.card.call(&"module", "trainer")
	for off: Vector2 in [Vector2(-60, -30), Vector2(-60, 40)]:
		var pet := await _foe(off, "beetle", 3.0)
		var h: Node = _comp(pet, "Health")
		h.call(&"take", _dmg(2.0, _me()))
		tr.call(&"capture", pet)
	await _wait(10)
	await _foe(Vector2(160, 0), "trojan")
	await _foe(Vector2(240, 20), "trojan")
	await _foe(Vector2(300, -90), "trojan")
	var hook: Object = _game.card.call(&"module", "grapple")
	hook.call(&"throw", Vector2.RIGHT)
	await _wait(11)
	await _shot("30_stampede_charge")
	await _wait(20)
	await _shot("31_stampede_after")
	await _end_game()


func _dance() -> void:
	await _play(["katana", "parry", "slow_motion"])
	var foes: Array[Node2D] = []
	foes.append(await _foe(Vector2(140, 0)))
	foes.append(await _foe(Vector2(-140, 30)))
	foes.append(await _foe(Vector2(40, -140)))
	var slow: Object = _game.card.call(&"module", "slow_motion")
	var p: Object = _game.card.call(&"module", "parry")
	slow.set(&"held", true)
	await _wait(3)
	for f in foes:
		var to: Vector2 = (_me() - f.global_position).normalized()
		_rs().call(&"spawn", load("res://entities/projectile.tscn"), _me() - to * 30.0, {&"kind": &"enemy_projectile",
			&"faction": &"enemy", &"velocity": to * 30.0, &"damage": 1.0, &"origin": f.global_position})
		await _wait(2)
		p.set(&"stance_left", 0.0)
		p.set(&"cool_left", 0.0)
		p.set(&"pressed", true)
		await _wait(2)
	await _wait(4)
	await _shot("40_blade_dance_queued")
	slow.set(&"held", false)
	await _wait(9)
	await _shot("41_blade_dance_chain")
	await _end_game()


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a == "--small":
			_small = true
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var settings: Dictionary = (load("res://core/save_game.gd") as GDScript).call(&"state").settings
	settings["reduce_flashing"] = false
	await _board()
	await _legend("STAMPEDE", ["trainer", "swarm", "grapple"], [0, 1, 3], 2.4, "10_stampede_showcase_240")
	await _legend("BLADE DANCE", ["katana", "parry", "slow_motion"], [0, 2, 3], 2.4, "11_blade_dance_showcase_240")
	await _spin()
	await _stampede()
	await _dance()
	quit(0)
