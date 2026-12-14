extends SceneTree
## M138: windowed captures of the QUANTIZE legendary, to look at (compare with mockup v46).
##
##   godot --path . -s tools/card_quantize_m138_shots.gd -- [out_dir] [--small]
##
## 00 QUANTIZE's showcase at 2.4 s. In play (seed 7, stage 1, Timer + Clock + Infinite ammo, the player
## invincible): 01 the snap-in (the seams lit row by row); 02 a fight on the beat (the window open: the
## gold blocks, the violet AIM, a chaser's bracket, a shooter's aim lane, a charger's tell, a grid shot,
## the combo plate, the beat bar, PAR n BEATS, the Clock's needle) and 03 between two beats; 04 a MISS
## (the red bar, MISS over the player); 05 the combo at x3 (the dither, the gold plate, a shot's tracer);
## 06 / 07 the fight and x3 under reduce_flashing; 08 the room cleared (free again, the bits flying in);
## 09 a boss room (the BOSS: REAL TIME plate); 10 the CODEX's board with QUANTIZE, 11 its read.
## Default out: .check/m138. --small boots the smallest art frame (534 x 300). The profile is off under
## -s: the save is never opened. A hard timer quits the tool whatever happens.

const HARD_QUIT := 300.0
const IDS: Array[String] = ["timer", "clock", "infinite_ammo"]
var _dir := "res://.check/m138"
var _small := false
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m138_shots] hard quit")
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
	print("[m138_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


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


func _kill(e: Node) -> void:
	var h: Node = _comp(e, "Health")
	if h != null:
		h.call(&"kill", _dmg(999.0, (e as Node2D).global_position))


## A run with QUANTIZE on the card (its showcase counts as shown), the start room emptied.
func _play() -> void:
	await _boot()
	_game.legends_shown["QUANTIZE"] = true
	for i in IDS.size():
		_game.card.call(&"slot_in", IDS[i], i)
	await _wait(120)
	for e in _foes():
		_kill(e)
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


## Walks into the fight room and waits for the snap.
func _enter() -> Object:
	_game.call(&"enter_room", _fight_room(), "w")
	var q: Object = _game.quantize
	for i in 120:
		await _wait(1)
		if bool(q.get(&"snapped")):
			break
	print("[m138_shots] snapped %s at beat %d, %d foes" % [str(q.get(&"snapped")), int(q.get(&"snap_beat")), (q.get(&"foes") as Array).size()])
	return q


func _period() -> float:
	return float(root.get_node(^"Tuning").get(&"card_clock_period"))


## The clock held at game time `t` (the quantize, the Clock's widget); the seams' last tick `since_ms` ago.
func _hold(q: Object, t: float, since_ms := 400) -> void:
	q.set(&"test_t", t)
	var clock: Object = _game.card.call(&"module", "clock")
	if clock != null:
		clock.set(&"test_t", t)
	q.set(&"beat_ms", Time.get_ticks_msec() - since_ms)


## The fight staged: three enemies on the mockup's three patterns round the player, a grid shot on its way.
func _stage(q: Object) -> void:
	var P := _period()
	_hold(q, int(q.get(&"ticked")) * P)
	await _wait(2)
	var foes: Array = q.get(&"foes")
	while foes.size() > 3:
		_kill((foes.pop_back() as Dictionary)["node"])
	await _wait(3)
	q.call(&"_adopt")
	foes = q.get(&"foes")
	for f: Dictionary in foes:
		var h: Node = _comp(f["node"], "Health")
		if h != null:
			h.set(&"base_max_hp", 99999.0)
	var me := Vector2i(9, 9)
	q.set(&"tile", me)
	q.call(&"_place", _game.player, me)
	var spots := [Vector2i(13, 9), Vector2i(9, 4), Vector2i(19, 9)]
	var pats := ["chase", "shoot", "charge"]
	var n := int(q.get(&"ticked")) + 1
	# Each spot to a foe that has that pattern of its own when the room has one (its art matches).
	var left: Array = foes.duplicate()
	var order: Array = []
	for pat: String in pats:
		var pick: Variant = null
		for f: Dictionary in left:
			if String(f["pat"]) == pat:
				pick = f
				break
		if pick == null and not left.is_empty():
			pick = left[0]
		if pick != null:
			left.erase(pick)
			order.append(pick)
	foes = order
	for i in mini(3, foes.size()):
		var f: Dictionary = foes[i]
		q.call(&"_move", f, spots[i])
		f["pat"] = pats[i]
		f["st"] = "walk"
		f["dizzy"] = 0
		f["ph"] = posmod(-n, 2) if i == 0 else (posmod(1 - n, 3) if i == 1 else 0)
	# The charger shares your row: it tells this beat; put the chaser above your row so it is not in the lane.
	if foes.size() > 0:
		q.call(&"_move", foes[0], Vector2i(12, 8))
	q.call(&"_plan_all", n)
	(q.get(&"shots") as Array).append({"at": Vector2i(5, 12), "prev": Vector2i(4, 12), "d": Vector2i(1, 0), "ms": 0})
	_aim(q, Vector2i(12, 6))
	q.set(&"combo", 3)
	await _wait(2)


## The pointer (the gun's aim and the AIM drawn) on tile `c`.
func _aim(q: Object, c: Vector2i) -> void:
	q.set(&"pointer", (load("res://card/stage_room.gd") as GDScript).call(&"tile_center", c.x, c.y))
	var ui := Vector2(_game.room_at) + (q.get(&"pointer") as Vector2) / 3.0
	_game.set(&"_mouse_ui", ui)
	Input.warp_mouse(ui * Vector2(root.size) / Vector2(640, 360))


func _fight() -> void:
	await _play()
	var q := await _enter()
	await _wait(45)   # past the snap-in sweep
	await _stage(q)
	var P := _period()
	var n := int(q.get(&"ticked")) + 1
	_hold(q, n * P - 0.05, 30)
	await _wait(2)
	await _shot("02_fight_on_the_beat")
	_hold(q, n * P - 0.3, 400)
	await _wait(2)
	await _shot("03_fight_between_beats")
	q.call(&"step", Vector2i(1, 0), n * P - 0.3)
	await _wait(2)
	await _shot("04_miss")
	# x3: nine steps on the beat, a beat's shot at the chaser.
	q.set(&"stumble", -100)
	q.set(&"combo", 9)
	q.set(&"best", 9)
	_aim(q, Vector2i(15, 9))
	_hold(q, (n + 1) * P + 0.01, 20)
	q.call(&"advance_to", (n + 1) * P + 0.01)
	await _wait(2)
	await _shot("05_combo_x3")
	_settings()["reduce_flashing"] = true
	_hold(q, (n + 2) * P - 0.05, 20)
	await _wait(2)
	await _shot("07_combo_x3_reduce_flashing")
	q.set(&"combo", 2)
	await _wait(2)
	await _shot("06_fight_reduce_flashing")
	_settings()["reduce_flashing"] = false
	q.set(&"test_t", -1.0)
	var clock: Object = _game.card.call(&"module", "clock")
	clock.set(&"test_t", -1.0)
	for e in _foes():
		_kill(e)
	await _wait(25)
	await _shot("08_cleared_free_again")
	await _end_game()


func _snap_in() -> void:
	await _play()
	await _enter()
	await _wait(12)
	await _shot("01_snap_in")
	await _end_game()


func _boss() -> void:
	await _play()
	var boss := -1
	for r: Object in _game.stage.rooms:
		if String(r.get(&"kind")) == "boss":
			boss = int(r.get(&"index"))
	_game.call(&"enter_room", boss, "w")
	await _wait(80)
	await _shot("09_boss_real_time")
	await _end_game()


func _legend(t: float, tag: String) -> void:
	await _boot()
	for i in IDS.size():
		_game.card.call(&"slot_in", IDS[i], [0, 1, 3][i])
	await _wait(150)
	_game.legend_show.call(&"clear")
	_game.combo_banner.call(&"clear")
	_game.buff_bar.call(&"clear")
	_game.legends_shown.clear()
	_game.call(&"call_out_legend", "QUANTIZE")
	_game.legend_show.call(&"advance", 0.0)
	_game.legend_show.set(&"age", t)
	_game.legend_show.call(&"advance", 0.0)
	await _wait(3)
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
		if n != "QUANTIZE":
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
	await _shot("10_codex_board_2")
	for i in (board.get(&"entries") as Array).size():
		if String(board.get(&"entries")[i]["name"]) == "QUANTIZE":
			board.set(&"sel", i)
	await _wait(2)
	await _shot("11_codex_quantize_read")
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
	await _legend(2.4, "00_showcase_2_4")
	await _snap_in()
	await _fight()
	await _boss()
	await _board()
	quit(0)
