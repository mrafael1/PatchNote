extends SceneTree
## M75: the M74f hitch run cut to the boot and the walk, plus the third batch of modules: the
## slot of all six (the Shop's room baked again at slot time), a fight room with a room rule
## (its banner, the badges by the doors, the ice floor), grapple throws, a quick-draw switch, a
## flask drink with its shield, the piggy shooting with crypto rounds, a ranter hit, the walk
## into the shop room and two purchases, the armory. Prints per phase the frames, the longest
## frame, the frames over 33 ms and the slowest texture builds (KitArt.profile).
##
##   godot --path . -s tools/card_m75_hitch.gd -- [--seed=N] [--cold]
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
		print("[m75_hitch] hard quit")
		quit(1))
	_run.call_deferred()


func _tick() -> void:
	var now := Time.get_ticks_usec()
	if _last_us >= 0 and (now - _last_us) > 30000:
		print("[m75_hitch]   long frame %.1f ms in %s at %d" % [(now - _last_us) / 1000.0, _phase, Time.get_ticks_msec()])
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
	print("[m75_hitch] %-9s frames %4d  max %6.1f ms  >33ms %3d  >50ms %3d  builds>=2ms %3d (%.0f ms)  %s" % [_phase, f.size(), worst, over, over50,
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
		script.set(&"prewarm_on", false)
	script.next_seed = _seed
	_begin("boot")
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _real(0.5)
	root.get_node("RunState").invincible = true
	await _real(1.5)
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

	_game.loadout().give(&"shotgun", 1)
	_game.loadout().select_slot(0)
	# One slot at a time, as in play; old modules first for a baseline (the install's own cost).
	for spec: String in ["gold:2", "timer:2", "swarm:2", "crates:2", "eject", "bank:2", "shop:2", "eject", "quick_draw:2", "grapple:2", "flask:2", "mutation:2"]:
		if spec == "eject":
			for i in 8:
				_game.card.eject(i)
			await _real(0.6)
			continue
		var part := spec.split(":")
		_begin("slot_" + part[0])
		var t0 := Time.get_ticks_usec()
		_game.card.slot_in(part[0], -1, int(part[1]))
		print("[m75_hitch]   slot %s itself %.1f ms" % [part[0], (Time.get_ticks_usec() - t0) / 1000.0])
		await _real(1.2)
		_end()

	_begin("rule_room")   # a fight room: its rule's banner, the badges, maybe the ice
	var shop_room := int((_game.memo.get("shop", {}) as Dictionary).get("room", -1))
	var mu: RefCounted = _game.card.module("mutation")
	for r in _game.stage.rooms:
		if r.kind == "normal" and not r.cleared and r.index != shop_room:
			(_game.card.module("mutation").call(&"_memo") as Dictionary)[r.index] = "ice"
			_game.enter_room(r.index, "")
			_game.player.global_position = r.middle()
			break
	print("[m75_hitch]   rule %s" % String(mu.get(&"rule")))
	await _real(1.8)
	_end()

	_begin("fight")   # grapple throws, a quick-draw switch, the piggy, a flask drink, a ranter hit
	var gr: RefCounted = _game.card.module("grapple")
	var qd: RefCounted = _game.card.module("quick_draw")
	(qd.get(&"_charge") as Dictionary)[_game.loadout().slots[1]] = 1.0
	Input.action_press(&"shoot")
	for i in 3:
		gr.set(&"cooldown", 0.0)
		var foes := get_nodes_in_group(&"enemy")
		var dir := Vector2.RIGHT
		if not foes.is_empty():
			dir = ((foes[0] as Node2D).global_position - _game.player.global_position).normalized()
		gr.call(&"throw", dir)
		await _real(0.5)
	Input.action_press(&"weapon_prev")
	await _real(0.1)
	Input.action_release(&"weapon_prev")
	await _real(0.5)
	Input.action_release(&"shoot")
	var h: Node = null
	for c in _game.player.get_children():
		if c.has_method(&"kill") and c.has_method(&"heal"):
			h = c
	if h != null:
		h.set(&"hp_ratio", 0.5)
	(_game.card.module("flask") as RefCounted).call(&"drink")
	await _real(0.5)
	_game.card.eject(_game.card.find("flask"))
	_game.card.slot_in("bank", -1, 2)
	(_game.card.module("bank") as RefCounted).set(&"balance", 1200)
	await _real(1.5)
	print("[m75_hitch]   throws %d, draws %d, piggy shots %d" % [int(gr.get(&"throws")), int(qd.get(&"draws")),
		int(((_game.card.module("bank") as RefCounted).get(&"piggy") as Node).get(&"shots"))])
	for e in get_nodes_in_group(&"enemy"):
		for c in e.get_children():
			if c.has_method(&"kill") and c.has_method(&"heal"):
				c.call(&"kill", load("res://core/damage_info.gd").call(&"make", 9999.0, &"projectile", &"player", Vector2.ZERO))
	await _real(0.8)
	_end()

	_begin("shop")   # into the shop room, under the heart's kiosk, two purchases
	_game.card.eject(_game.card.find("grapple"))
	_game.card.slot_in("shop", -1, 2)
	await _real(0.3)
	if shop_room >= 0:
		_game.bits = 200
		_game.enter_room(shop_room, "s")
		await _real(0.8)
		var sh: RefCounted = _game.card.module("shop")
		sh.call(&"buy", "mod")
		await _real(0.4)
		sh.call(&"buy", "reroll")
		await _real(0.8)
	_end()

	_begin("armory")
	print("[m75_hitch]   armory opened at %d" % Time.get_ticks_msec())
	_game.open_terminal()
	await _real(1.5)
	_end()
	_begin("deploy")   # the next stage starts (its rooms baked up front: the M74e pre-warm)
	print("[m75_hitch]   deploy at %d" % Time.get_ticks_msec())
	var td := Time.get_ticks_usec()
	_game.terminal.call(&"_deploy")
	print("[m75_hitch]   _deploy itself %.1f ms" % ((Time.get_ticks_usec() - td) / 1000.0))
	await _real(2.0)
	_end()
	print("[m75_hitch] KitArt built %.0f ms in all this process" % (int(_kit.get(&"built_us")) / 1000.0))
	quit()
