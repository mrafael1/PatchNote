extends SceneTree
## M76: the hitch run of the Path module and Anticipation's new door plates. Boot and a walk,
## then Path and Anticipation slotted overclocked, the walk out into a fresh room (the route
## screen opens), the choice moved and rerolled with the keys, an ELITE (or RESTORE) card taken
## after a second (its room baked meanwhile), then a second route screen closed at once (the
## fallback: the room baked when it is shown). Prints per phase the frames, the longest frame,
## the frames over 33 ms and the slowest texture builds (KitArt.profile).
##
##   godot --path . -s tools/card_m76_hitch.gd -- [--seed=N] [--no-antic]
##
## Windowed and without --fixed-fps: real frame times. Never opens the save (the run scene does
## not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 120.0
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)
var _phase := ""
var _frames := {}
var _last_us := -1
var _kit: GDScript
const ACTION := {"n": &"move_up", "s": &"move_down", "w": &"move_left", "e": &"move_right"}


var _lines: Array[String] = []


## Lines are kept and printed at the end: a console print inside the run cost a ~35 ms frame on
## Windows (it showed up as a long frame at each phase's end).
func _log(s: String) -> void:
	_lines.append(s)


func _flush() -> void:
	for s in _lines:
		print(s)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		_flush()
		print("[m76_hitch] hard quit")
		quit(1))
	_run.call_deferred()


func _tick() -> void:
	var now := Time.get_ticks_usec()
	if _last_us >= 0 and (now - _last_us) > 30000:
		_log("[m76_hitch]   long frame %.1f ms in %s at %d (process %.1f, physics %.1f ms; objects %d)" % [(now - _last_us) / 1000.0, _phase, Time.get_ticks_msec(),
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.OBJECT_COUNT)])
	if _last_us >= 0 and _phase != "":
		(_frames[_phase] as Array).append((now - _last_us) / 1000.0)
	_last_us = now


func _real(s: float) -> void:
	var until := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame
		_tick()


func _begin(name: String) -> void:
	_phase = name
	_frames[name] = []
	_kit.set(&"slow", [])


func _end() -> void:
	var f: Array = _frames[_phase]
	var worst := 0.0
	var over := 0
	for ms: float in f:
		worst = maxf(worst, ms)
		over += int(ms > 33.4)
	var slow: Array = (_kit.get(&"slow") as Array).duplicate()
	slow.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))
	var top: Array = []
	for s: Array in slow.slice(0, 5):
		top.append("%s %.1f" % [String(s[0]).left(48), float(s[1])])
	_log("[m76_hitch] %-11s frames %4d  max %6.1f ms  >33ms %3d  builds>=2ms %3d  %s" % [_phase, f.size(), worst, over, slow.size(), ", ".join(top)])
	_phase = ""


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	await _real(0.05)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await _real(0.15)


## Walks out of the room shown into a room Path deals (the route screen opens). False: none.
func _walk_to_route() -> bool:
	var path: RefCounted = _game.card.module("path")
	for side: String in ["n", "e", "s", "w"]:
		var r: Object = _game.room()
		if r.doors.has(side) and bool(path.call(&"deals", r.doors[side])):
			_game.player.global_position = load("res://card/stage_room.gd").call(&"entry_point", side)
			Input.action_press(ACTION[side])
			var until := Time.get_ticks_msec() + 2000
			while not is_instance_valid(_game.route) and Time.get_ticks_msec() < until:
				await process_frame
				_tick()
			Input.action_release(ACTION[side])
			return is_instance_valid(_game.route)
	return false


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
	_kit = load("res://systems/skins/art/kit_art.gd")
	_kit.set(&"profile", true)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	for i in 6:
		await process_frame
	var script: GDScript = load("res://card/card_game.gd")
	script.next_seed = _seed
	_begin("boot")
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _real(0.5)
	root.get_node("RunState").invincible = true
	await _real(1.5)
	_end()

	_begin("slot")
	var t0 := Time.get_ticks_usec()
	_game.card.slot_in("path", -1, 2)
	_log("[m76_hitch]   slot path itself %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	await _real(1.2)
	if not "--no-antic" in OS.get_cmdline_user_args():
		_game.card.slot_in("anticipation", -1, 2)
	await _real(1.5)
	_end()

	_begin("plates")   # the door plates step with the clock
	Input.action_press(&"move_right")
	await _real(0.8)
	Input.action_release(&"move_right")
	await _real(0.8)
	_end()

	_begin("route_open")
	var ok := await _walk_to_route()
	_log("[m76_hitch]   route open %s" % ok)
	await _real(0.6)
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_R)
	await _real(0.4)
	_end()

	_begin("route_go")   # a card that changes the room's art, taken after the screen was read
	var path: RefCounted = _game.card.module("path")
	var hand: Array = path.get(&"hand")
	var pick := maxi(hand.find("elite"), hand.find("restore"))
	if ok:
		_game.route.sel = maxi(0, pick)
		_log("[m76_hitch]   taking %s" % String(hand[maxi(0, pick)]))
		await _real(0.3)
		var tg := Time.get_ticks_usec()
		_game.route_go(_game.route.sel)
		_log("[m76_hitch]   route_go itself %.1f ms at %d" % [(Time.get_ticks_usec() - tg) / 1000.0, Time.get_ticks_msec()])
	await _real(1.5)
	_end()

	_begin("route_fast")   # the next route screen closed at once: the room baked as it is shown
	for e in get_nodes_in_group(&"enemy"):
		for c in e.get_children():
			if c.has_method(&"kill") and c.has_method(&"heal"):
				c.call(&"kill", load("res://core/damage_info.gd").call(&"make", 9999.0, &"projectile", &"player", Vector2.ZERO))
	await _real(0.5)
	ok = await _walk_to_route()
	_log("[m76_hitch]   second route open %s" % ok)
	if ok:
		hand = path.get(&"hand")
		pick = maxi(hand.find("elite"), hand.find("restore"))
		_game.route.sel = maxi(0, pick)
		_log("[m76_hitch]   taking %s at once" % String(hand[maxi(0, pick)]))
		var tf := Time.get_ticks_usec()
		_game.route_go(_game.route.sel)
		_log("[m76_hitch]   route_go itself %.1f ms" % ((Time.get_ticks_usec() - tf) / 1000.0))
	await _real(1.5)
	_end()
	_log("[m76_hitch] KitArt built %.0f ms in all this process" % (int(_kit.get(&"built_us")) / 1000.0))
	_flush()
	quit()
