extends SceneTree
## M94: captures of the live HUD hardware in the real card run (never the save: the run scene does
## not open it). A real window.
##
##   godot --path . -s tools/card_m94_shots.gd -- [out_dir] [--seed=N] [--small]
##
## Slots Infinite ammo, Auto-fire, Quick-draw and Flask (two snaps: the sandwich), waits for the
## banner to dock, then takes a hit, picks up bits and starts Quick-draw's boost. Writes
## shot_*.png into out_dir (default res://.check/m94). --small: the smallest art frame (534 x 300),
## where the status bar touches the rack. A hard timer quits it.

const HARD_QUIT := 240.0
const MODULES := ["anticipation", "auto_fire", "quick_draw", "champion"]   # M95.1: cyan, red, cyan (RAPID LINK x2); Champion's flat bottom edge   # M94.4: two snaps the right way up, one pair that is not
var _dir := "res://.check/m94"
var _seed := 7
var _small := false
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif a == "--small":
			_small = true
		elif not a.begins_with("--"):
			_dir = a
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m94_shots] hard quit")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _real(s: float) -> void:
	var until := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


## The art frame, sampled back to native art px, then `scale` times bigger.
func _shot(name: String, crop := Rect2i(), scale := 3) -> void:
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	var k := int(_game.k)
	var at := Vector2i(_game._ui.position)
	var art: Vector2i = _game.art
	var out := Image.create(art.x, art.y, false, Image.FORMAT_RGBA8)
	for y in art.y:
		for x in art.x:
			out.set_pixel(x, y, shot.get_pixel(mini(at.x + x * k + k / 2, shot.get_width() - 1), mini(at.y + y * k + k / 2, shot.get_height() - 1)))
	if crop.size != Vector2i.ZERO:
		out = out.get_region(crop.intersection(Rect2i(Vector2i.ZERO, art)))
	out.resize(out.get_width() * scale, out.get_height() * scale, Image.INTERPOLATE_NEAREST)
	var tag := "small_" if _small else ""
	var p := "%s/shot_%s%s.png" % [_dir, tag, name]
	print("[m94_shots] %s (%d)" % [p, out.save_png(p)])


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	await _wait(6)
	root.get_node("RunState").call(&"clear_pauses")
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = _seed
	script.dev_keys_override = 0
	if _small:
		script.force_art = script.ART_MIN
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	_game.loadout().give(&"shotgun")
	_game.loadout().select_slot(0)
	var art: Vector2i = _game.art
	var top := Rect2i(60, 0, mini(art.x - 60, 400), 60)
	var rack := Rect2i(0, 60, 104, art.y - 60)
	await _real(0.6)
	await _shot("0_idle_top", top, 4)
	for i in MODULES.size():
		_game.card.slot_in(String(MODULES[i]), i, 1)
	# The installs, the snaps, the banner, its dock.
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 12000 and (int(_game.buff_bar.chips.size()) < 2 or not _game.combo_banner.queue.is_empty()):
		await process_frame
	print("[m94_shots] chips docked = %d" % int(_game.buff_bar.chips.size()))
	await _wait(2)
	await _shot("1_dock_pulse_top", top, 4)
	await _real(1.2)
	await _shot("2_rack_pins", rack, 4)
	await _shot("2b_bays_zoom", Rect2i(64, 76, 36, 130), 8)
	await _shot("3_full", Rect2i(), 2)
	# A hit: the spark at the plug.
	var info: GDScript = load("res://core/damage_info.gd")
	var p: Node2D = _game.player
	_game.hud.health.take(info.make(1.0, &"contact", &"enemy", p.global_position + Vector2(-60, 0)))
	await _wait(4)
	await _shot("4_spark_top", top, 4)
	await _real(1.2)
	# A pickup: the surge down the lead.
	_game.bits += 5
	await _wait(3)
	await _shot("5_surge_top", top, 4)
	await _real(0.5)
	# Quick-draw's boost: a timed chip; then the pointer on a snap's chip.
	var qd: RefCounted = _game.card.module("quick_draw")
	qd.call(&"_start", 6.0)
	await _real(1.5)
	await _shot("6_timed_top", top, 4)
	_game._mouse_ui = _game.buff_bar.position + Vector2(8 + 8, 10)
	await _wait(4)
	await _shot("7_hover_top", Rect2i(60, 0, mini(art.x - 60, 400), 80), 4)
	print("[m94_shots] done")
	quit()
