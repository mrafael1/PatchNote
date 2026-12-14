extends SceneTree
## M138.2: windowed captures of the four new pairs and the hook through the ports, to look at.
##
##   godot --path . -s tools/card_m138_2_shots.gd -- [out_dir]
##
## In play (seed 7, stage 1): 10 / 11 MUTAGEN: RUSH HOUR's banner and the player's plate under the
## feet, then ICE FLOOR's plate with a chilled beetle; 20 / 21 GUN DOG: the Fusion key's cap over the
## monster beside the player, then the monster holding the fed shotgun and firing it at a beetle;
## 30 / 31 BLOWBACK: the blast at the spot a rewind left (the ghost runs back), normal then
## reduce_flashing; 40 / 41 CTRL+Z: two crates broken, then rebuilt (see-through) after the rewind;
## 50 / 51 the hook going in port A and out of port B to a beetle beyond, then the beetle pulled back
## through; 60 / 61 the CODEX's board 2 with the four new cells NEW, and MUTAGEN's read. Default out:
## .check/m138_2. The profile is off under -s: the save is never opened. A hard timer quits the tool.

const HARD_QUIT := 300.0
var _dir := "res://.check/m138_2"
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m138_2_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
	await process_frame


func _shot(name: String) -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s.png" % [_dir, name]
	print("[m138_2_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])
	return image


func _rs() -> Node:
	return root.get_node(^"RunState")


func _settings() -> Dictionary:
	return (load("res://core/save_game.gd") as GDScript).call(&"state").settings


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
	if _game.get(&"legend_show") != null:
		_game.legend_show.manual = true


func _end_game() -> void:
	if _game.strategy != null:
		_game.strategy.leave()
	_game.queue_free()
	await _wait(4)
	_rs().call(&"clear_pauses")


func _comp(n: Node, cls: String) -> Node:
	for c in n.get_children():
		var s: Script = c.get_script()
		if s != null and s.get_global_name() == cls:
			return c
	return null


func _dmg(n: float, at: Vector2) -> Object:
	return (load("res://core/damage_info.gd") as GDScript).call(&"make", n, &"projectile", &"player", at, &"tool")


func _kill_all() -> void:
	for round_n in 3:
		for e in get_nodes_in_group(&"enemy"):
			var h: Node = _comp(e, "Health")
			if h != null and not h.get(&"dead"):
				h.call(&"kill", _dmg(999.0, (e as Node2D).global_position))
		await _wait(4)
	for p in get_nodes_in_group(&"enemy_projectile"):
		p.queue_free()
	await _wait(2)


func _me() -> Vector2:
	return _game.player.global_position


func _clear_pickups() -> void:
	for p in get_nodes_in_group(&"pickup"):
		p.get_parent().remove_child(p)
		p.queue_free()


## A run with `ids` slotted in bays 0.. at `states`, its room emptied.
func _play(ids: Array, states: Dictionary = {}) -> void:
	await _boot()
	for i in ids.size():
		if String(ids[i]) != "":
			_game.card.call(&"slot_in", String(ids[i]), i, int(states.get(ids[i], 0)))
	await _wait(150)
	await _kill_all()
	_clear_pickups()
	_game.combo_banner.call(&"clear")
	_game.legend_show.call(&"clear")
	_game.room().cleared = false


## A tough beetle at `at`, standing still.
func _foe(at: Vector2, hp := 500.0) -> Node2D:
	var foe := (load("res://card/card_foes.gd") as GDScript).call(&"spawn", "beetle", at) as Node2D
	await _wait(2)
	var h: Node = _comp(foe, "Health")
	h.set(&"base_max_hp", hp)
	h.set(&"hp_ratio", 1.0)
	foe.set(&"disable_mode", 2)   # DISABLE_MODE_KEEP_ACTIVE
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	foe.global_position = at
	return foe


# --- 10-11: MUTAGEN ------------------------------------------------------------------------------------

func _mutagen() -> void:
	await _play(["evolve", "", "", "mutation"])
	var mut: Object = _game.card.call(&"module", "mutation")
	await _foe(_me() + Vector2(260, -60))
	mut.call(&"_start", "rush", true)
	await _wait(20)
	await _shot("10_mutagen_rush_banner_and_your_plate")
	mut.call(&"_stop")
	await _wait(2)
	var foe := await _foe(_me() + Vector2(180, 40))
	foe.process_mode = Node.PROCESS_MODE_INHERIT
	mut.call(&"_start", "ice", false)
	var input: Object = _game.player.get(&"input")
	_game.call(&"loadout").call(&"try_fire", (foe.global_position - _me()).normalized())
	await _wait(30)
	print("[m138_2_shots] chilled: %d" % (mut.call(&"chilled") as Array).size())
	await _shot("11_mutagen_ice_your_hits_chill")
	print("[m138_2_shots] input %s" % input)
	await _end_game()


# --- 20-21: GUN DOG ------------------------------------------------------------------------------------

func _gun_dog() -> void:
	await _play(["fusion", "", "", "trainer"])
	var tr: Object = _game.card.call(&"module", "trainer")
	var fu: Object = _game.card.call(&"module", "fusion")
	var pup := await _foe(_me() + Vector2(60, 30), 3.0)
	tr.call(&"capture", pup, true)
	await _wait(4)
	var lo: Object = _game.call(&"loadout")
	lo.call(&"give", &"shotgun", 2)
	lo.call(&"select_slot", 0)
	var target := await _foe(_me() + Vector2(300, -40))
	await _wait(10)
	await _shot("20_gun_dog_the_fusion_key_over_the_monster")
	fu.call(&"on_action", &"card_fuse")
	print("[m138_2_shots] fed: %s" % tr.call(&"gun_of", 0))
	await _wait(50)
	var n: Node2D = tr.call(&"body", 0)
	tr.call(&"fire_gun", 0, n, (target.global_position - n.global_position).normalized())
	await _wait(3)
	await _shot("21_gun_dog_the_monster_holds_and_fires_the_shotgun")
	print("[m138_2_shots] dog shots %d, target hp %s" % [int(tr.get(&"dog_shots")), _comp(target, "Health").call(&"hp")])
	await _end_game()


# --- 30-31: BLOWBACK -----------------------------------------------------------------------------------

func _blowback(calm: bool) -> void:
	_settings()["reduce_flashing"] = calm
	await _play(["undo", "", "", "overheat"])
	var undo: Object = _game.card.call(&"module", "undo")
	var hot: Object = _game.card.call(&"module", "overheat")
	var start := _me()
	for i in 24:
		_game.player.global_position = start + Vector2(8.0 * i, -3.0 * i)
		await _wait(1)
	await _wait(10)
	await _foe(_me() + Vector2(40, 30))
	await _foe(_me() + Vector2(-50, -20))
	await _foe(_me() + Vector2(10, -70))
	hot.set(&"heat", 0.9)
	undo.set(&"cooldown", 0.0)
	undo.set(&"pressed", true)
	await _wait(5)
	print("[m138_2_shots] blowback %s" % [hot.get(&"last_blowback")])
	await _shot("31_blowback_reduce_flashing" if calm else "30_blowback_at_the_spot_left")
	await _end_game()
	_settings()["reduce_flashing"] = false


# --- 40-41: CTRL+Z -------------------------------------------------------------------------------------

func _ctrl_z() -> void:
	await _play(["undo", "", "", "crates"], {"crates": 1})
	var undo: Object = _game.card.call(&"module", "undo")
	var crates: Object = _game.card.call(&"module", "crates")
	var list: Array = crates.call(&"crates_of", _game.room())
	list.clear()
	var t := Vector2i((_me() / 48.0).floor())
	list.append([t.x + 3, t.y - 2, "bits", false])
	list.append([t.x + 3, t.y + 1, "bits", false])
	crates.call(&"_show", _game.room())
	await _wait(30)
	for c: Node in (crates.call(&"standing") as Array):
		crates.call(&"break_crate", c)
	await _wait(10)
	_clear_pickups()
	await _wait(2)
	await _shot("40_ctrl_z_two_crates_broken")
	undo.set(&"pressed", true)
	await _wait(12)
	print("[m138_2_shots] rebuilt %d" % int(crates.get(&"rebuilt")))
	await _shot("41_ctrl_z_rebuilt_after_the_rewind")
	await _end_game()


# --- 50-51: the hook through the ports -----------------------------------------------------------------

func _hook() -> void:
	await _play(["grapple", "", "", "port_forwarding"], {"port_forwarding": 1})
	var gr: Object = _game.card.call(&"module", "grapple")
	var port: Object = _game.card.call(&"module", "port_forwarding")
	port.call(&"place", _me() + Vector2(150, -6))
	port.call(&"place", _me() + Vector2(-140, 170))
	var foe := await _foe(_me() + Vector2(120, 176))
	await _wait(4)
	gr.call(&"throw", Vector2.RIGHT)
	await _wait(11)
	await _shot("50_hook_in_port_a_out_of_port_b")
	await _wait(40)
	await _shot("51_hook_pulled_it_back_through")
	print("[m138_2_shots] hooks through %d, foe at %s (me %s)" % [int(port.get(&"hooks")), foe.global_position, _me()])
	await _end_game()


# --- 60-61: the CODEX ----------------------------------------------------------------------------------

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
		if not n in ["MUTAGEN", "GUN DOG", "BLOWBACK", "CTRL+Z"]:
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
	var board: Node = _game.patch_board
	board.set(&"calm", true)
	board.call(&"flip", 1)
	await _wait(20)
	await _shot("60_codex_board_2")
	for i in (board.get(&"entries") as Array).size():
		if String(board.get(&"entries")[i]["name"]) == "MUTAGEN":
			board.set(&"sel", i)
	await _wait(2)
	await _shot("61_codex_mutagen_read")
	await _end_game()
	(load("res://card/card_game.gd") as GDScript).set(&"force_title", false)
	prof.call(&"clear_discovered")


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_settings()["reduce_flashing"] = false
	await _mutagen()
	await _gun_dog()
	await _blowback(false)
	await _blowback(true)
	await _ctrl_z()
	await _hook()
	await _board()
	quit(0)
