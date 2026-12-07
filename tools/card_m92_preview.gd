extends SceneTree
## M92 (readability pass): the review preview. Boots the real card run (never the save: the run
## scene does not open it) with three mockups laid over it, each on a key, and the pass's real
## changes (the hit feedback, the see-through minimap, the combo banner) live under them.
## A real window.
##
##   godot --path . -s tools/card_m92_preview.gd                      (interactive)
##   godot --path . -s tools/card_m92_preview.gd -- --shots [out_dir]  (captures, then quits)
##
## Keys (interactive):
##   F1  install a module (the slot's own pop + the BOOT mockup on the whole screen)
##   F2  SECRET COMBO alone            F3  SNAP alone
##   F4  SECRET COMBO + SNAP together (one banner, the snap as its tab)
##   F5  take a hit (from the left, then the right, ...)      F6  heal
##   F7  +5 bits                       F8  +1 key (of 2, then back to 0)
##   F9  the status bar mockup <-> the game's own hearts / bits / keys
##   F10 reduce flashing on / off (memory only)                Esc quits
## The mockups (BootFx, StatusBar) are added here only: the game never creates them.
## --shots writes shot_*.png into out_dir (default res://.check/m92). A hard timer quits it.

const HARD_QUIT := 240.0
const MODULES := ["grapple", "auto_fire", "slow_motion", "anticipation"]
var _dir := "res://.check/m92"
var _shots := false
var _seed := 7
var _game: Node          # a CardGame (untyped: a tool script compiles before the autoloads exist)
var _boot: Node2D        # BootFx
var _bar: Node2D         # StatusBar
var _legend: Label
var _down := {}
var _hit_side := -1.0
var _next := 0
var _mock_keys := 0
var _calm := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--shots":
			_shots = true
		elif a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif not a.begins_with("--"):
			_dir = a
	if _shots:
		create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
			print("[m92_preview] hard quit")
			quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _real(s: float) -> void:
	var until := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


func _start() -> void:
	root.get_node("RunState").call(&"clear_pauses")
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = _seed
	script.dev_keys_override = 0
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(10)
	_game.loadout().give(&"shotgun")
	_game.loadout().select_slot(0)
	# The mockups, over the run.
	_boot = (load("res://card/boot_fx.gd") as GDScript).new()
	_boot.name = "BootFxMock"
	_boot.frame = Vector2(_game.art)
	_game._ui.add_child(_boot)
	_bar = (load("res://card/status_bar.gd") as GDScript).new()
	_bar.name = "StatusBarMock"
	_bar.position = Vector2(_game.hud.position.x + 5, 4)   # owner 2026-12-07: 4 px under the frame's top edge
	_bar.z_index = 3
	_bar.keys_needed = 2
	_game._ui.add_child(_bar)
	_game.hud.status_hidden = true
	_game.tower.seated.connect(_on_seated)
	if not _shots:
		var layer := CanvasLayer.new()
		layer.layer = 50
		_legend = Label.new()
		_legend.text = "M92 preview   F1 install+boot   F2 secret combo   F3 snap   F4 combo+snap   F5 hit   F6 heal   F7 +bits   F8 +key   F9 status bar on/off   F10 reduce flashing   Esc quit"
		_legend.add_theme_font_size_override(&"font_size", 13)
		_legend.position = Vector2(8, root.size.y - 24)
		layer.add_child(_legend)
		root.add_child(layer)


func _on_seated(_index: int, id: String) -> void:
	var states: GDScript = load("res://systems/skins/art/kit_states.gd")
	_boot.k = int(_game.k)
	_boot.frame = Vector2(_game.art)
	_boot.boot((states.ramp(id) as Array)[3])


func _sync() -> void:
	if not is_instance_valid(_game) or _bar == null:
		return
	_bar.hearts_max = _game.hud.hearts_max()
	_bar.hearts = _game.hud.hearts()
	_bar.bits = _game.bits
	_bar.keys = _mock_keys


func _install() -> void:
	var card: RefCounted = _game.card
	if card.free_slot() < 0:
		for i in card.size():
			card.eject(i)
		_game.secrets_said.clear()
		_game.combos_said.clear()
		_next = 0
		return
	card.slot_in(String(MODULES[_next % MODULES.size()]), -1, 0)
	_next += 1


func _banner(secret: String, snap: String) -> void:
	_game.combo_banner.clear()
	if secret != "":
		_game.combo_banner.secret(secret)
	if snap != "":
		_game.combo_banner.snap(snap)


func _pair_snap() -> String:
	var combos: GDScript = load("res://card/card_combos.gd")
	return String(combos.boost_of("grapple", "auto_fire"))


func _hit() -> void:
	var info: GDScript = load("res://core/damage_info.gd")
	var p: Node2D = _game.player
	_game.hud.health.take(info.make(1.0, &"contact", &"enemy", p.global_position + Vector2(_hit_side * 60.0, -10.0)))
	_hit_side = -_hit_side


func _pressed(key: Key) -> bool:
	var now := Input.is_physical_key_pressed(key)
	var was := bool(_down.get(key, false))
	_down[key] = now
	return now and not was


func _keys() -> void:
	if _pressed(KEY_F1):
		_install()
	if _pressed(KEY_F2):
		_banner("PARRY BLINK", "")
	if _pressed(KEY_F3):
		_banner("", "OVERVOLT")
	if _pressed(KEY_F4):
		_banner("FISHING BOT", _pair_snap())
	if _pressed(KEY_F5):
		_hit()
	if _pressed(KEY_F6):
		_game.hud.health.heal(99.0)
	if _pressed(KEY_F7):
		_game.bits += 5
	if _pressed(KEY_F8):
		_mock_keys = (_mock_keys + 1) % 3
	if _pressed(KEY_F9):
		_bar.visible = not _bar.visible
		_game.hud.status_hidden = _bar.visible
		_game.hud.queue_redraw()
	if _pressed(KEY_F10):
		_calm = not _calm
		((load("res://core/save_game.gd") as GDScript).call(&"state").settings as Dictionary)["reduce_flashing"] = _calm
	if _pressed(KEY_ESCAPE):
		quit()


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
	var p := "%s/shot_%s.png" % [_dir, name]
	print("[m92_preview] %s (%d)" % [p, out.save_png(p)])


func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dir))
	var art: Vector2i = _game.art
	var room := Rect2i(Vector2i(_game.room_at), art - Vector2i(_game.room_at))
	var top_left := Rect2i(_game.room_at.x, 0, 190, 40)
	var strip := Rect2i(_game.room_at.x, 0, art.x - _game.room_at.x, 60)
	var top_right := Rect2i(art.x - 150, 0, 150, 90)
	var banner := Rect2i(_game.room_at.x + 60, _game.room_at.y + 10, art.x - _game.room_at.x - 120, 80)
	await _real(0.8)
	# 1. The status bar: the game's own row, then the mockup; a heart lost; the pickups.
	_bar.visible = false
	_game.hud.status_hidden = false
	_game.hud.queue_redraw()
	await _wait(3)
	await _shot("status_0_today", top_left, 5)
	_bar.visible = true
	_game.hud.status_hidden = true
	_game.hud.queue_redraw()
	_sync()
	await _wait(3)
	await _shot("status_1_mock", top_left, 5)
	await _shot("status_4_top_strip", strip, 3)
	_game.bits += 5
	_mock_keys = 1
	_sync()
	await _wait(2)
	await _shot("status_2_pickup", top_left, 5)
	await _real(0.5)
	# 2. The minimap: clear, then the player behind it.
	await _shot("map_0_clear", top_right, 4)
	var p: Node2D = _game.player
	var home := p.global_position
	var box: Rect2 = _game.hud.map_rect()
	p.global_position = (box.get_center() + _game.hud.position - Vector2(_game.room_at) + Vector2(0, 8)) * 3.0
	await _real(0.5)
	print("[m92_preview] map alpha behind = %.2f" % float(_game.hud.map_alpha))
	await _shot("map_1_behind", top_right, 4)
	p.global_position = home
	await _real(0.5)
	print("[m92_preview] map alpha clear = %.2f" % float(_game.hud.map_alpha))
	# 3. The hit: the first frames, the middle, the blink.
	_hit()
	_sync()
	await _wait(2)
	await _shot("hit_0_first", Rect2i(), 2)
	await _shot("status_3_heart_lost", top_left, 5)
	await _real(0.12)
	await _shot("hit_1_mid", Rect2i(), 2)
	await _real(0.2)
	await _shot("hit_2_blink", room, 2)
	await _real(1.0)
	_hit()
	await _wait(3)
	await _shot("hit_3_other_side", room, 2)
	await _real(1.2)
	# 4. The banner: the secret combo, the snap alone, both.
	_banner("PARRY BLINK", "")
	await _real(0.8)
	await _shot("combo_0_secret", banner, 4)
	_banner("", "OVERVOLT")
	await _real(0.8)
	await _shot("combo_1_snap", banner, 4)
	_banner("FISHING BOT", _pair_snap())
	await _real(0.24)
	await _shot("combo_2_both_landing", banner, 4)
	await _real(0.8)
	await _shot("combo_3_both", banner, 4)
	_game.combo_banner.clear()
	# 5. The install's boot, on the real slot: three moments, then the real pair (banner + tab).
	_install()
	var t0 := Time.get_ticks_msec()
	while int(_boot.boots) == 0 and Time.get_ticks_msec() - t0 < 6000:
		await process_frame
	await _wait(1)
	await _shot("boot_0_flash", Rect2i(), 2)
	await _real(0.1)
	await _shot("boot_1_sweep", Rect2i(), 2)
	await _real(0.18)
	await _shot("boot_2_late", Rect2i(), 2)
	await _real(1.5)
	_install()
	t0 = Time.get_ticks_msec()
	while int(_game.snap_lines) == 0 and Time.get_ticks_msec() - t0 < 8000:
		await process_frame
	await _real(0.5)
	await _shot("install_pair_live", Rect2i(), 2)
	print("[m92_preview] done")
	quit()


func _run() -> void:
	await _wait(6)
	await _start()
	if _shots:
		_capture.call_deferred()
	while true:
		await process_frame
		_sync()
		if not _shots:
			_keys()
