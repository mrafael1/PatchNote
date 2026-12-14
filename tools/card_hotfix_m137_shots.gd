extends SceneTree
## M137: windowed captures of the HOTFIX legendary, to look at.
##
##   godot --path . -s tools/card_hotfix_m137_shots.gd -- [out_dir] [--small]
##
## 00-01 HOTFIX's showcase at 1.1 s and 2.4 s. In play (seed 7, stage 1, Mutation + Path + Lucky
## Charm, the player invincible): 02 the PATCH NOTES card as it opens in a fight room (its own draw);
## 03 a card with the lucky line on REMOVED (the room's rule) and a TRADE's cost; 04 the same card under
## reduce_flashing; 05 the room after REMOVED 1 ENEMY (the tag top-left, one enemy fewer); 06 after the
## NERF (-25% HP) with the fight on; 07 after TRADE +2 BITS A KILL, a kill's bits on the floor; 08 the
## CODEX's second board with HOTFIX found and NEW, 09 its read. Default out: .check/m137. --small boots
## the smallest art frame (534 x 300). The profile is off under -s: the save is never opened. A hard
## timer quits the tool whatever happens.

const HARD_QUIT := 240.0
const IDS: Array[String] = ["mutation", "path", "lucky_7"]
var _dir := "res://.check/m137"
var _small := false
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m137_shots] hard quit")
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
	print("[m137_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


func _rs() -> Node:
	return root.get_node(^"RunState")


func _settings() -> Dictionary:
	return (load("res://core/save_game.gd") as GDScript).call(&"state").settings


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


func _comp(n: Node, cls: String) -> Node:
	for c in n.get_children():
		var s: Script = c.get_script()
		if s != null and s.get_global_name() == cls:
			return c
	return null


func _dmg(n: float, at: Vector2) -> Object:
	return (load("res://core/damage_info.gd") as GDScript).call(&"make", n, &"projectile", &"player", at, &"tool")


func _foes() -> Array:
	var out: Array = []
	for e in get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


## A run with HOTFIX on the card (its showcase counts as shown), the start room emptied.
func _play() -> void:
	await _boot()
	_game.legends_shown["HOTFIX"] = true
	for i in IDS.size():
		_game.card.call(&"slot_in", IDS[i], i)
	await _wait(120)
	for e in _foes():
		var h: Node = _comp(e, "Health")
		if h != null:
			h.call(&"kill", _dmg(999.0, (e as Node2D).global_position))
	await _wait(20)
	_game.combo_banner.call(&"clear")


## The first normal fight room with 3 commons or more.
func _fight_room() -> int:
	var ids: Array = (load("res://card/card_foes.gd") as GDScript).get(&"IDS")
	for r: Object in _game.stage.rooms:
		if String(r.get(&"kind")) != "normal" or int(r.get(&"index")) == int(_game.current):
			continue
		if (r.get(&"spawns") as Array).filter(func(s: Array) -> bool: return String(s[0]) in ids).size() >= 3:
			return int(r.get(&"index"))
	return -1


## Walks into the fight room; `lines` forces its card's lines (lucky `luck`), `rule` its Mutation rule.
func _enter(lines: Array = [], luck := -1, rule := "") -> void:
	var i := _fight_room()
	if rule != "":
		if not _game.memo.has("mutation"):
			_game.memo["mutation"] = {}
		(_game.memo["mutation"] as Dictionary)[i] = rule
	_game.call(&"enter_room", i, "w")
	await _wait(6)
	var hf: Object = _game.hotfix
	if not lines.is_empty():
		var e: Dictionary = hf.call(&"entry", i)
		e["lines"] = lines
		e["lucky"] = luck
		hf.get(&"view").set(&"rows", hf.call(&"rows_of", e))
		hf.get(&"view").queue_redraw()
	await _wait(20)


func _legend(t: float, tag: String) -> void:
	await _boot()
	for i in IDS.size():
		_game.card.call(&"slot_in", IDS[i], [0, 1, 3][i])
	await _wait(150)
	_game.legend_show.call(&"clear")
	_game.combo_banner.call(&"clear")
	_game.buff_bar.call(&"clear")
	_game.legends_shown.clear()
	_game.call(&"call_out_legend", "HOTFIX")
	_game.legend_show.call(&"advance", 0.0)
	_game.legend_show.set(&"age", t)
	_game.legend_show.call(&"advance", 0.0)
	await _wait(3)
	await _shot(tag)
	await _end_game()


func _cards() -> void:
	await _play()
	await _enter()
	var hf: Object = _game.hotfix
	print("[m137_shots] drawn: %s" % str(hf.call(&"entry", _game.current)))
	await _shot("02_card_its_own_draw")
	await _end_game()
	await _play()
	await _enter(["slow", "rule", "heart"], 1, "rush")
	hf = _game.hotfix
	hf.get(&"view").set(&"sel", 2)
	hf.get(&"view").queue_redraw()
	await _wait(2)
	await _shot("03_card_lucky_rule_and_a_trade")
	await _end_game()
	_settings()["reduce_flashing"] = true
	await _play()
	_game.call(&"enter_room", _fight_room(), "w")
	await _wait(1)
	await _shot("04_card_reduce_flashing_first_frame")
	await _end_game()
	_settings()["reduce_flashing"] = false


func _after(lines: Array, i: int, tag: String, kill := false) -> void:
	await _play()
	await _enter(lines, -1, "bounce")
	var before := _foes().size()
	_game.hotfix.call(&"pick", i)
	await _wait(50)
	print("[m137_shots] %s: enemies %d -> %d, removed %d" % [tag, before, _foes().size(), int(_game.hotfix.get(&"removed"))])
	if kill:
		var e: Node = _foes()[0]
		var h: Node = _comp(e, "Health")
		h.call(&"kill", _dmg(999.0, (e as Node2D).global_position))
		await _wait(12)
	await _shot(tag)
	await _end_game()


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
		if n != "HOTFIX":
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
	await _shot("08_codex_board_2")
	for i in (board.get(&"entries") as Array).size():
		if String(board.get(&"entries")[i]["name"]) == "HOTFIX":
			board.set(&"sel", i)
	await _wait(2)
	await _shot("09_codex_hotfix_read")
	await _end_game()
	(load("res://card/card_game.gd") as GDScript).set(&"force_title", false)


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a == "--small":
			_small = true
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	_settings()["reduce_flashing"] = false
	await _legend(1.1, "00_showcase_1_1")
	await _legend(2.4, "01_showcase_2_4")
	await _cards()
	await _after(["hp", "one", "bits"], 1, "05_after_removed_one_enemy")
	await _after(["hp", "one", "bits"], 0, "06_after_nerf_hp")
	await _after(["hp", "one", "bits"], 2, "07_after_trade_bits_a_kill", true)
	await _board()
	quit(0)
