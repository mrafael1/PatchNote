extends SceneTree
## M77: the hitch run of the weapons milestone. Boot; Fusion, Evolve and Level-up slotted; each
## new gun fired a while (the Packet SMG's spray, the Overflow railgun charged and released, the
## Firewall's burning floor, the fused guns); a fusion with G; an evolution; an epic dropped and
## taken with E; M77d: Evolve overclocked (it evolves itself and Level-up) and an evolved
## Teleport's decoy, an evolved Swarm's allies in a fight room; the armory's wall by rarity. Prints per phase the frames, the longest frame, the
## frames over 33 ms and the slowest texture builds (KitArt.profile).
##
##   godot --path . -s tools/card_m77_hitch.gd -- [--seed=N]
##
## Windowed and without --fixed-fps: real frame times. Never opens the save (the run scene does
## not). A hard timer quits the tool whatever happens.

const HARD_QUIT := 170.0
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)
var _phase := ""
var _frames := {}
var _last_us := -1
var _kit: GDScript
var _lines: Array[String] = []


func _log(s: String) -> void:
	_lines.append(s)


func _flush() -> void:
	for s in _lines:
		print(s)


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		_flush()
		print("[m77_hitch] hard quit")
		quit(1))
	_run.call_deferred()


func _tick() -> void:
	var now := Time.get_ticks_usec()
	if _last_us >= 0 and (now - _last_us) > 30000:
		_log("[m77_hitch]   long frame %.1f ms in %s at %d (process %.1f, physics %.1f ms)" % [(now - _last_us) / 1000.0, _phase, Time.get_ticks_msec(),
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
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
	_log("[m77_hitch] %-11s frames %4d  max %6.1f ms  >33ms %3d  builds>=2ms %3d  %s" % [_phase, f.size(), worst, over, slow.size(), ", ".join(top)])
	_phase = ""


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	await _real(0.05)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await _real(0.15)


func _hand(ids: Array, ranks: Array = []) -> void:
	var lo: Object = _game.loadout()
	lo.call(&"clear")
	for i in ids.size():
		var r := int(ranks[i]) if i < ranks.size() else 1
		if i == 0:
			lo.call(&"replace_slot", 0, StringName(ids[i]), r)
		else:
			lo.call(&"set_weapon", StringName(ids[i]), r)
	lo.set(&"active", 0)
	_game.lend_magazines()


func _fire(seconds: float) -> void:
	var p: Vector2 = _game.player.get_global_transform_with_canvas().origin
	Input.warp_mouse(p + Vector2(300, 40))
	Input.action_press(&"shoot")
	await _real(seconds)
	Input.action_release(&"shoot")
	await _real(0.2)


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
	_game.card.slot_in("level_up", -1, 2)
	await _real(0.8)
	_game.card.slot_in("fusion", -1, 1)
	await _real(0.8)
	_game.card.slot_in("evolve", -1, 1)
	await _real(1.2)
	_end()

	for gun: String in ["packet_smg", "firewall", "overflow_rail", "bit_gun", "ram_launcher", "tesla_gun", "glitch_gun"]:
		_begin(gun.left(11))
		_hand([gun], [6])
		await _real(0.2)
		await _fire(1.4 if gun != "overflow_rail" else 1.0)
		if gun == "overflow_rail":
			await _fire(1.0)
		await _real(0.6)
		_end()

	# The hand is set before the phase: a gun put straight at rank 5 (a tool's shortcut, never
	# play: ranks come one at a time) builds its rank curve once, 12-30 ms, before M77 too.
	_hand(["pistol", "laser"], [4, 5])
	await _real(0.5)
	_begin("fuse")
	await _key(KEY_G)
	await _real(1.2)
	_end()

	# M77c: Evolve evolves the gun in hand at once and each gun drawn after: a new hand, then Q.
	_begin("evolve")
	_hand(["shotgun", "revolver"], [5, 1])
	await _real(0.6)
	await _key(KEY_Q)
	await _real(1.2)
	_end()

	_begin("epic_drop")
	_game.drop_epic(_game.player.global_position + Vector2(80, 0), Vector2.ZERO)
	await _real(1.0)
	_game.player.global_position = _game.floor_guns.guns[0]["spot"] if not _game.floor_guns.guns.is_empty() else _game.player.global_position
	await _real(0.2)
	await _key(KEY_E)
	await _real(0.8)
	_end()

	# M77c: a full hand: E swaps the floor gun with the gun in hand, which drops.
	_begin("swap")
	_game.drop_epic(_game.player.global_position + Vector2(80, 0), Vector2.ZERO)
	await _real(0.6)
	_game.player.global_position = _game.floor_guns.guns[-1]["spot"] if not _game.floor_guns.guns.is_empty() else _game.player.global_position
	await _real(0.2)
	await _key(KEY_E)
	await _real(0.8)
	_end()

	# M77d: Evolve overclocked evolves itself (the holstered gun too) and Level-up (overclocked);
	# an evolved Teleport leaves its decoy; an evolved Swarm's extras fight for the player.
	_begin("evolved")
	_game.card.upgrade(_game.card.find("evolve"))
	await _real(0.8)
	_game.card.slot_in("teleport", -1, 2)
	var tp: Object = _game.card.module("teleport")
	tp.call(&"set_evolved", true)
	tp.call(&"blink", Vector2.LEFT)
	await _real(0.8)
	_game.card.eject(_game.card.find("teleport"))
	_game.card.slot_in("swarm", -1, 2)
	_game.card.module("swarm").call(&"set_evolved", true)
	for r in _game.stage.rooms:
		if String(r.kind) == "normal" and not r.cleared and r.index != _game.current:
			_game.enter_room(r.index, "")
			break
	await _real(1.6)
	_end()

	_begin("armory")
	_game.dev_room("terminal")
	await _real(1.5)
	_game.bits = 999
	_game.terminal.call(&"buy", 0)
	await _real(1.0)
	_end()
	_log("[m77_hitch] KitArt built %.0f ms in all this process" % (int(_kit.get(&"built_us")) / 1000.0))
	_flush()
	quit()
