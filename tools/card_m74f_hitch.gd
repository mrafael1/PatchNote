extends SceneTree
## M74f: the M74e hitch run (the owner's "globally a lot of small freezes") plus the M74f beats:
## the Swarm / Champion transforms, a Lucky 7 pop and a gold seven, the crate buffs, the
## overclocked cache's gun on the floor, the PAR beat and the combo ring. It times every
## frame and every cached-texture build, phase by phase: the boot, walking and shooting, three
## level-ups, a Booster pack opened and a card taken, a boss kill (and its upgrade core taken
## when the run has one), the armory with the DEPLOY ask blinking. Prints per phase the frames,
## the longest frame, the frames over 33 ms and the slowest texture builds (KitArt.profile).
##
##   godot --path . -s tools/card_m74f_hitch.gd -- [--seed=N] [--cold]
##
## Windowed and without --fixed-fps: real frame times. `--cold` skips the run's pre-warm (when
## the tree has one) to see what it saves. Never opens the save (the run scene does not). A hard
## timer quits the tool whatever happens.

const HARD_QUIT := 150.0
var _seed := 7
var _game: Node   # a CardGame (untyped: a tool script compiles before the autoloads exist)
var _phase := ""
var _frames := {}
var _last_us := -1
var _kit: GDScript


func _initialize() -> void:
	create_timer(HARD_QUIT, true, false, true).timeout.connect(func() -> void:
		print("[m74f_hitch] hard quit")
		quit(1))
	_run.call_deferred()


func _tick() -> void:
	var now := Time.get_ticks_usec()
	if _last_us >= 0 and (now - _last_us) > 30000:
		print("[m74f_hitch]   long frame %.1f ms in %s at %d" % [(now - _last_us) / 1000.0, _phase, Time.get_ticks_msec()])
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
	var over50 := 0
	for ms: float in f:
		worst = maxf(worst, ms)
		over += int(ms > 33.4)
		over50 += int(ms > 50.0)
	var slow: Array = (_kit.get(&"slow") as Array).duplicate()
	slow.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))
	var total := 0.0
	for s: Array in slow:
		total += float(s[1])
	var top: Array = []
	for s: Array in slow.slice(0, 6):
		top.append("%s %.1f" % [String(s[0]).left(48), float(s[1])])
	print("[m74f_hitch] %-9s frames %4d  max %6.1f ms  >33ms %3d  >50ms %3d  builds>=2ms %3d (%.0f ms)  %s" % [_phase, f.size(), worst, over, over50,
		slow.size(), total, ", ".join(top)])
	_phase = ""


func _run() -> void:
	var cold := "--cold" in OS.get_cmdline_user_args()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
	_kit = load("res://systems/skins/art/kit_art.gd")
	_kit.set(&"profile", true)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	for i in 6:
		await process_frame
	var script: GDScript = load("res://card/card_game.gd")
	if cold:
		script.set(&"prewarm_on", false)   # a tree without the pre-warm just ignores it
	script.next_seed = _seed
	_begin("boot")
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _real(0.5)
	root.get_node("RunState").invincible = true
	for spec: String in ["level_up:1", "booster:1", "gold:1", "timer:2"]:
		var part := spec.split(":")
		_game.card.slot_in(part[0], -1, int(part[1]))
	await _real(2.0)
	_end()

	_begin("walk")
	Input.action_press(&"move_right")
	Input.action_press(&"shoot")
	await _real(1.2)
	Input.action_release(&"move_right")
	Input.action_press(&"move_left")
	await _real(1.2)
	Input.action_release(&"move_left")
	Input.action_release(&"shoot")
	await _real(0.6)
	_end()

	_begin("level")
	var lv: RefCounted = _game.card.module("level_up")
	for i in 3:
		var t0 := Time.get_ticks_usec()
		lv.call(&"level_now")
		print("[m74f_hitch] level_now itself %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
		await _real(0.7)
	_end()

	_begin("booster")
	var bo: RefCounted = _game.card.module("booster")
	bo.call(&"add_pack")
	_game.press(&"open_pack")
	await _real(0.5)
	var cards: Array = bo.get(&"cards")
	if not cards.is_empty():
		_game.player.global_position = (cards[0] as Node).get(&"spot")
	await _real(1.0)
	_end()

	_begin("boss")
	var tb := Time.get_ticks_usec()
	_game.dev_room("boss")
	print("[m74f_hitch]   boss room entered in %.1f ms (at %d)" % [(Time.get_ticks_usec() - tb) / 1000.0, Time.get_ticks_msec()])
	await _real(0.6)
	print("[m74f_hitch]   boss killed at %d" % Time.get_ticks_msec())
	for e in get_nodes_in_group(&"enemy"):
		if e.get(&"card_boss") == true:
			var h: Node = null
			for c in e.get_children():
				if c.has_method(&"kill") and c.has_method(&"heal"):
					h = c
			if h != null:
				h.call(&"kill", load("res://core/damage_info.gd").call(&"make", 9999.0, &"projectile", &"player", Vector2.ZERO))
	await _real(3.0)
	if _game.has_method(&"core_spot") and _game.call(&"core_spot") != Vector2.INF:
		_game.player.global_position = _game.call(&"core_spot")
		await _real(2.0)
	_end()

	_begin("setup_a")
	for i in 8:
		_game.card.eject(i)
	for spec: String in ["swarm:2", "champion:2", "crates:2", "lucky_7:1"]:
		var part := spec.split(":")
		_game.card.slot_in(part[0], -1, int(part[1]))
	await _real(0.3)
	_end()
	_begin("transform")
	for r in _game.stage.rooms:
		if r.kind == "normal" and not r.cleared:
			_game.enter_room(r.index, "")
			_game.player.global_position = r.middle()
			break
	await _real(1.0)
	_end()
	_begin("fx_a")   # the transforms are above; now the pops, the buffs, the par beat
	var cr: RefCounted = _game.card.module("crates")
	cr.call(&"start_buff", "feet")
	cr.call(&"start_buff", "hands")
	_game.lucky_pop(_game.player.global_position + Vector2(80, 0))
	_game.reel_pop(_game.player.global_position + Vector2(-80, 0), 1, "+154")
	_game.par_fx(12, "0:07", 2)
	await _real(1.0)
	for e in get_nodes_in_group(&"enemy"):
		for c in e.get_children():
			if c.has_method(&"kill") and c.has_method(&"heal"):
				c.call(&"kill", load("res://core/damage_info.gd").call(&"make", 9999.0, &"projectile", &"player", Vector2.ZERO))
	await _real(0.6)
	_end()
	_begin("setup_b")
	for i in 8:
		_game.card.eject(i)
	for spec: String in ["locked_room:2", "infinite_ammo:1", "time_reload:1", "timer:2"]:
		var part := spec.split(":")
		_game.card.slot_in(part[0], -1, int(part[1]))
	for r in _game.stage.rooms:
		if r.kind == "normal" and not r.cleared:
			_game.enter_room(r.index, "")
			_game.player.global_position = r.middle()
			break
	await _real(0.5)
	_end()
	_begin("fx_b")   # the combo tick, the kills, the cache's gun
	(_game.card.module("time_reload") as RefCounted).set(&"ring_t", 2.9)
	await _real(1.0)
	for e in get_nodes_in_group(&"enemy"):
		for c in e.get_children():
			if c.has_method(&"kill") and c.has_method(&"heal"):
				c.call(&"kill", load("res://core/damage_info.gd").call(&"make", 9999.0, &"projectile", &"player", Vector2.ZERO))
	await _real(0.6)
	var lr: RefCounted = _game.card.module("locked_room")
	if lr != null and lr.get(&"_cache") != null:
		lr.call(&"open_cache")
	await _real(1.2)
	_end()

	_begin("armory")
	_game.open_terminal()
	await _real(1.5)
	_game.drop_chip("swarm", -1, -1, 1)
	await _real(0.7)
	_game.terminal.call(&"_deploy")
	await _real(2.5)
	_end()
	print("[m74f_hitch] KitArt built %.0f ms in all this process" % (int(_kit.get(&"built_us")) / 1000.0))
	quit()
