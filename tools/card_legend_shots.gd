extends SceneTree
## M127: windowed captures of a legendary combo's showcase (mockup v44), for the builder to look at.
##
##   godot --path . -s tools/card_legend_shots.gd -- [out_dir] [--small]
##
## A run (seed 7): CHEATER (3 chips: Shop, Gold, Lucky 7 in bays 0, 1, 3) and STRATEGY MODE (M128,
## was HOUSE EDGE: 3 chips, bays 0, 2, 3) each formed, their showcase held at 0.1, 0.6, 1.1, 1.6, 2.4, 3.0 s and 0.3 s after it
## (3.6: play resumed, the gold chip in the buff bar), then CHEATER at 1.6 s under reduce_flashing.
## --small boots the smallest art frame (534 x 300). Never opens the save (the run scene does not).
## A hard timer quits the tool whatever happens.

const HARD_QUIT := 150.0
const TIMES: Array[float] = [0.1, 0.6, 1.1, 1.6, 2.4, 3.0, 3.6]
var _dir := "res://.check/m127"
var _small := false
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[legend_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
	await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s/%s%s.png" % [_dir, name, "_small" if _small else ""]
	print("[legend_shots] %s (%d) %dx%d" % [path, image.save_png(path), image.get_width(), image.get_height()])


func _boot() -> void:
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = 7
	if _small:
		script.force_art = Vector2i(534, 300)
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(40)
	root.get_node(^"RunState").set(&"invincible", true)
	_game.legend_show.manual = true


## Slots `ids` into `bays`, lets the installs play out, then plays legendary `name`'s showcase from
## a clean slate (nothing queued, an empty buff bar).
func _form(name: String, ids: Array, bays: Array) -> void:
	for i in ids.size():
		_game.card.call(&"slot_in", String(ids[i]), int(bays[i]))
	await _wait(150)
	_game.legend_show.call(&"clear")
	_game.combo_banner.call(&"clear")
	_game.buff_bar.call(&"clear")
	_game.legends_shown.clear()
	_game.call(&"call_out_legend", name)
	_game.legend_show.call(&"advance", 0.0)


func _seek(t: float) -> void:
	var ls: Node = _game.legend_show
	var now: float = float(ls.get(&"age")) if ls.get(&"on") else 3.3
	if t < 3.3:
		ls.set(&"age", t)
		ls.call(&"advance", 0.0)
	else:
		ls.call(&"advance", 3.3 - now + 0.001)
		ls.call(&"advance", t - 3.3)
	await _wait(3)


func _series(tag: String) -> void:
	for t in TIMES:
		await _seek(t)
		await _shot("%s_%03d" % [tag, roundi(t * 100.0)])


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a == "--small":
			_small = true
		elif not a.begins_with("--"):
			_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	await _boot()
	var settings: Dictionary = (load("res://core/save_game.gd") as GDScript).call(&"state").settings
	settings["reduce_flashing"] = false
	await _form("CHEATER", ["shop", "gold", "lucky_7"], [0, 1, 3])
	await _series("cheater")
	var until := Time.get_ticks_msec() + 400   # the bar's landing flash is over: the gold chip
	while Time.get_ticks_msec() < until:
		await process_frame
	await _shot("cheater_440")
	# STRATEGY MODE on a fresh run (M128; three sockets, card-wide).
	_game.queue_free()
	await _wait(4)
	root.get_node(^"RunState").call(&"clear_pauses")
	await _boot()
	await _form("STRATEGY MODE", ["slow_motion", "path", "anticipation"], [0, 2, 3])
	await _series("strategy_mode")
	# reduce_flashing: CHEATER again, complete at once.
	_game.queue_free()
	await _wait(4)
	root.get_node(^"RunState").call(&"clear_pauses")
	await _boot()
	settings["reduce_flashing"] = true
	await _form("CHEATER", ["shop", "gold", "lucky_7"], [0, 1, 3])
	await _seek(0.6)
	await _shot("cheater_calm_060")
	settings["reduce_flashing"] = false
	_game.queue_free()
	await _wait(4)
	root.get_node(^"RunState").call(&"clear_pauses")
	quit(0)
