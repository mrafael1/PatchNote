extends SceneTree
## Same-run hash (PLAN v5 M26 gate): plays invincible bot runs and hashes the world once
## per second of game time, so a refactor that must not change play can be checked
## against a recording made before it.
##
##   godot --headless --path . --fixed-fps 60 -s tools/run_hash.gd -- --out=<file> [--seconds=120] 1 2 3 4
##   godot --headless --path . --fixed-fps 60 -s tools/run_hash.gd -- --compare=<file> 1 2 3 4
##   ... --stages=gauntlet   every run plays that stage set (PLAN v6 M34: the 3-stage hash)
##
## Each second hashes: the player position (to 0.01 px), every live entity's group
## kind and position (sorted), kills, the build number and the stack ids. Cards are
## picked by a generator seeded with the run seed, as in tools/bot_runs.gd. With
## --compare the run fails at the first second that differs and names it.
##
## Campaign sessions (PLAN v9, before M43: the m42.2 reference):
##   ... --campaign [--session=<id>[,<id>...]] [--out=<file> | --compare=<file>] 1 2 3 4
## Each seed plays each session once, jumped to on an inert save, invincible, from its
## start to its debrief (at most --seconds, default 300 here). Every fork is answered by
## the tool itself before the jump (mascot, dash, dash aim, enemy, all picked from the
## seed), so a later change to how a jump answers forks cannot move the hash. Without
## --session it plays Stage 1, s1_00_nothing to s1_06_playground (M47.6c1: S0-S2 carry the
## gate and the endings now; before, S3-S6). One line per session and seed: {"session",
## "seed", "hashes"}. M47.6c1: a session with a `clear` ending that is still playing when
## the loop stops (--seconds) is a failure line, not a silent pass.
##
## M47 (PLAN v9 5, C2.8): --frames=<n> hashes every n unpaused game ticks instead of once
## per second (ticks under an open pick panel or card never count), the loop then bounded
## by game_time < --seconds. --answer=<fork>=<change> (repeatable) overrides the seed's
## answer, after the Stage 1 ones; a fork:fork_path session with no --answer gets option 0
## (Arsenal). In path sessions only (a tryout or a session with a path), open pick panels
## are chosen as bot_runs' _choose_pick does (pick_card on pick_rng), and the hash adds the
## live path, Loadout.summary(), the pick log and the pickups (count and positions);
## Stage 1 hashes are unchanged (G3/G4 refs stay valid).
##
## M47.3 (PLAN 1.16, pause determinism): --menu=<at>:<hold>[,<at>:<hold>...] opens the pause
## menu at unpaused tick `at` (or `pick`: the first moment a pick panel is open, before it
## is chosen), holds it `hold` physics frames, then closes it. A refused open (can_open())
## is tried again next tick. Each seed's line ends "menus=<opened>/<wanted>"; a menu that
## never opened is a failure. The hash must equal the run without --menu.
##
## M47.5a (PLAN v9.3, always on): --shell (campaign only) plays each session inside a tool
## GameHost (GameHost.host_for_tools: the game in the 1280x720-rect SubViewport, PAUSABLE, never
## live); --viewport=<w>x<h> sets the SubViewport's on-screen size (the 2D rect stays 1280x720);
## --handoff=<frames> holds the host's handoff that many physics frames before the first tick.
## Every hash must equal the unhosted run's.
##
## M47.6c2 (PLAN v9.4 0.8, design 2.7): --start=<x>,<y> starts every listed session at that
## spot instead of the arena's player_start (a carried start, as a [botrun] or campaign line
## prints it; a blocked spot falls back as in the game). --chain (campaign only) plays the
## sessions one after the other in ONE tool host, each seed: after a session's debrief opens,
## the next one starts where the player stood (GameHost.capture_start, the game's own capture,
## then the host's swap), the save answered and jumped as a cold run is. One line per session
## and seed with its "start"; a chained session must equal the cold run of that session
## from the same --start (the gates replay each).
##
## M47.7b (PLAN 0.9.1): the start point's optional tried direction (the handover slide).
## --start=<x>,<y>,<dx>,<dy> (each of dx, dy is -1, 0 or 1) also starts the session with that
## direction; --chain carries it as the game does (GameHost.capture_tried) and prints it in
## "start" when it is not zero, so the same text replays the session cold.
##
## M62b: --hud=<player|panel|plate> puts that HUD style's change (hud_<style>) in the save with no
## version bump (a picked style, as A4 ships it, minus the bump an --answer= adds), so a cold run
## draws that style. Presentation only: every hash must equal the run without it.
##
## M62c: --hud-layout=<bottom|top|side>, --hud-at=<piece>:<place>,... (hp, count, dash, ammo to
## on_player, in_panel, plate_tl, plate_tr, plate_bl, plate_br) and --hud-genre=<strip|panel> set
## the player's HUD settings in the run's inert save (HudStyle). Presentation only, the same rule.
## M64.14: --hud-panel-look=<hearts|camcorder> sets how the panel draws its pieces, the same way.

var seconds := 120
var out_path := ""
var compare_path := ""
var campaign := false
var seconds_set := false
var session_ids: Array[StringName] = []
var frames_every := 0                ## --frames (M47): 0 = once per second
var answers := {}                    ## --answer (M47): fork id -> change id
var answer_seq := {}                 ## M62a: --answer=fork=a,b: fork id -> its asks' answers in turn
var menus: Array = []                ## --menu (M47.3): [at tick (-1 = pick), hold frames]
var _menu_done: Array[bool] = []
var _menu_opened := 0
var shell := false                   ## --shell (M47.5a)
var handoff_frames := 0              ## --handoff (M47.5a)
var viewport_size := Vector2i.ZERO   ## --viewport (M47.5a)
var start_at := Vector2.INF          ## --start (M47.6c2): INF = the arena's player_start
var start_tried := Vector2.ZERO      ## --start's dx,dy (M47.7b): ZERO = no tried direction
var chain := false                   ## --chain (M47.6c2)
var hud_style := &""                ## --hud (M62b): a picked HUD style, no bump
var hud_layout := &""               ## --hud-layout (M62c)
var hud_at := {}                    ## --hud-at (M62c): piece -> place
var hud_genre := &""                ## --hud-genre (M62c)
var hud_panel_look := &""           ## --hud-panel-look=<hearts|camcorder> (M64.14)
## M62a: s1_look (the look, after X1 on the assets road): cold for every seed; a chain plays it only
## for a seed whose X1 answer is the assets road (on_seed_road). M63a: s1_genre (G1-G2, the gameplay
## branch's chapter, road `both`): cold for every seed, and in every seed's chain.
## M63b: s1_enemies, s1_map, s1_dash (G3-G5, the gameplay items): cold for every seed.
## M64.2 (PLAN v10.1 0.11.2): the list is the game's own: the dash, the enemies, then on the gameplay
## road the look (s1_look_late), then the genre's show; a chain plays it in that order (no G2 order
## any more) and leaves out the off-road sessions (s1_map, S4), which keep their cold runs here.
const CAMPAIGN_SESSIONS: Array[StringName] = [&"s1_00_nothing", &"s1_01_move", &"s1_02_enemies",
		&"s1_03_shooting", &"s1_look", &"s1_genre", &"s1_dash", &"s1_enemies", &"s1_map", &"s1_look_late",
		&"s1_genre_show", &"s1_explore", &"s1_tryout_1", &"s1_tryout_2", &"s1_tryout_3", &"s1_genre_hud",
		&"s1_doors", &"s1_boss", &"s1_04_level", &"s1_05_wrong", &"s1_06_playground"]
## M65a (PLAN 0.13): + s1_boss (The Count, after the doors on the newcomer's road).
## M68 (PLAN 0.12): + s1_doors (the doors chapter, after s1_genre_hud on the newcomer's road).
## M64.9 (PLAN v10.5 0.15.4): + the newcomer's road (s1_explore, the three tryouts, s1_genre_hud). A
## chain with no --answer=fork_road= plays that road (S3, the look, the enemies, the tryouts, P4);
## --answer=fork_road=road_gameplay (or road_assets) plays an older save's order. The tryouts' order
## is fixed (each ask takes its first card left: Arcade, Auto, Survival), the genre is the seed's
## (fork_path's live ask, as G1's), the enemies the seed's one (fork_enemy +1); a many ask takes a
## "+" list as one answer (--answer=fork_enemy=enemy_tank+enemy_bomber).
const CAMPAIGN_SECONDS := 300


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var seeds: Array[int] = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_path = arg.trim_prefix("--out=")
		elif arg.begins_with("--compare="):
			compare_path = arg.trim_prefix("--compare=")
		elif arg.begins_with("--stages="):
			load("res://levels/stage_set.gd").call(&"use_override", StringName(arg.trim_prefix("--stages=")))
		elif arg.begins_with("--seconds="):
			seconds = int(arg.trim_prefix("--seconds="))
			seconds_set = true
		elif arg == "--campaign":
			campaign = true
		elif arg.begins_with("--session="):
			for id in arg.trim_prefix("--session=").split(",", false):
				session_ids.append(StringName(id))
		elif arg.begins_with("--frames="):
			frames_every = int(arg.trim_prefix("--frames="))
		elif arg.begins_with("--look=") or arg == "--skins=off":
			pass   # read by main at boot (Skins.read_args: the Pixel preview / M48b's off switch, visual only)
		elif arg.begins_with("--menu="):
			for entry in arg.trim_prefix("--menu=").split(",", false):
				var at_hold := entry.split(":")
				if at_hold.size() == 2:
					menus.append([-1 if at_hold[0] == "pick" else int(at_hold[0]), int(at_hold[1])])
		elif arg.begins_with("--hud="):
			hud_style = StringName(arg.trim_prefix("--hud="))
		elif arg.begins_with("--hud-layout="):
			hud_layout = StringName(arg.trim_prefix("--hud-layout="))
		elif arg.begins_with("--hud-at="):
			for entry in arg.trim_prefix("--hud-at=").split(",", false):
				var kv := entry.split(":")
				if kv.size() == 2:
					hud_at[StringName(kv[0])] = StringName(kv[1])
		elif arg.begins_with("--hud-genre="):
			hud_genre = StringName(arg.trim_prefix("--hud-genre="))
		elif arg.begins_with("--hud-panel-look="):
			hud_panel_look = StringName(arg.trim_prefix("--hud-panel-look="))
		elif arg == "--shell":
			shell = true
		elif arg == "--chain":
			chain = true
		elif arg.begins_with("--start="):
			var xy := arg.trim_prefix("--start=").split(",")
			if xy.size() == 2 or xy.size() == 4:
				start_at = Vector2(float(xy[0]), float(xy[1]))
			if xy.size() == 4:   # M47.7b: 8 ways, as SessionRunner.last_tried
				start_tried = Vector2(signf(float(xy[2])), signf(float(xy[3]))).normalized()
		elif arg.begins_with("--handoff="):
			handoff_frames = int(arg.trim_prefix("--handoff="))
		elif arg.begins_with("--viewport="):
			var wh := arg.trim_prefix("--viewport=").split("x")
			if wh.size() == 2:
				viewport_size = Vector2i(int(wh[0]), int(wh[1]))
		elif arg.begins_with("--answer="):
			var pair := arg.trim_prefix("--answer=").split("=")
			if pair.size() == 2:
				var seq := pair[1].split(",", false)   # M62a: fork=a,b answers its asks in turn
				answers[StringName(pair[0])] = StringName(seq[0] if not seq.is_empty() else "")
				if seq.size() > 1:
					answer_seq[StringName(pair[0])] = seq
		else:
			seeds.append(int(arg))
	if seeds.is_empty():
		seeds = [1, 2, 3, 4]
	if campaign:
		if chain:
			await _run_chain(seeds)
		else:
			await _run_campaign(seeds)
		return
	if chain or start_at.is_finite():
		print("[runhash] FAILED: --chain and --start are for campaign sessions")
		quit(1)
		return
	if shell:
		print("[runhash] FAILED: --shell hosts campaign sessions only (the v6 loop is never hosted)")
		quit(1)
		return
	var expected := {}
	if compare_path != "":
		for line in FileAccess.get_file_as_string(compare_path).strip_edges().split("\n"):
			var d: Variant = JSON.parse_string(line)
			if d is Dictionary:
				expected[int(d.seed)] = d.hashes
	# Never the real playtest log or the real save: the runs are inert, as in M25.
	var telemetry: GDScript = load("res://systems/telemetry.gd")
	telemetry.log_path = "user://playtest/run_hash.jsonl"
	var start_script: GDScript = load("res://ui/start_screen.gd")
	start_script.save_live = false
	start_script.legacy_loop = true   # the v6 run loop (PLAN v8 1.2.7)
	load("res://core/save_game.gd").call(&"go_inert")
	var start: Node = load("res://ui/start_screen.tscn").instantiate()
	root.add_child(start)
	current_scene = start
	await process_frame
	start.seed_field.text = str(seeds[0])
	start.start()
	var lines: Array[String] = []
	var failures := 0
	for i in seeds.size():
		var game := await _wait_for_game(null if i == 0 else current_scene)
		if game == null:
			print("[runhash] seed=%d FAILED: no game" % seeds[i])
			quit(1)
			return
		_menus_reset()
		var hashes := await _play(game, seeds[i])
		lines.append(JSON.stringify({"seed": seeds[i], "hashes": hashes}))
		if _menus_missing(str(seeds[i])):
			failures += 1
		if compare_path != "":
			var want: Array = expected.get(seeds[i], [])
			var diverged := -1
			for s in mini(want.size(), hashes.size()):
				if String(want[s]) != hashes[s]:
					diverged = s
					break
			if diverged < 0 and want.size() != hashes.size():
				diverged = mini(want.size(), hashes.size())
			if diverged >= 0:
				failures += 1
				print("[runhash] seed=%d FAILED: diverges at second %d" % [seeds[i], diverged + 1])
			else:
				print("[runhash] seed=%d same run over %d s" % [seeds[i], hashes.size()])
		else:
			print("[runhash] seed=%d recorded %d s" % [seeds[i], hashes.size()])
		if i + 1 < seeds.size():
			game.start_new_build(seeds[i + 1])
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string("\n".join(lines) + "\n")
		f.close()
	print("[runhash] summary: %d runs, %d failures" % [seeds.size(), failures])
	quit(1 if failures > 0 else 0)


func _wait_for_game(previous: Node) -> Node:
	for f in 300:
		await process_frame
		var scene := current_scene
		if scene != null and scene != previous and scene.get(&"run_loop") != null:
			await physics_frame
			return scene
	return null


func _play(game: Node, run_seed: int) -> Array[String]:
	var run_state := root.get_node("RunState")
	run_state.invincible = true
	game.player.set_bot(true)
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed
	var hashes: Array[String] = []
	var next_second := 1.0
	var ticks := 0
	while hashes.size() < seconds and not game.report.is_open():
		await _menu_step(game, ticks)
		if game.prompt_panel.can_choose():
			game.prompt_panel.choose(rng.randi_range(0, game.prompt_panel.offer.cards.size() - 1))
		if run_state.game_time >= next_second:
			next_second += 1.0
			hashes.append(_hash(game, run_state))
		await physics_frame
		if not paused:
			ticks += 1
	return hashes


func _hash(game: Node, run_state: Node) -> String:
	var parts: Array[String] = []
	var p: Vector2 = game.player.global_position
	parts.append("p%.2f,%.2f" % [p.x, p.y])
	var ents: Array[String] = []
	for e: Node in run_state.live_entities():
		var pos: Vector2 = (e as Node2D).global_position
		var kind := "?"
		for g in [&"player", &"enemy", &"enemy_projectile", &"player_projectile"]:
			if e.is_in_group(g):
				kind = String(g)
		ents.append("%s%.2f,%.2f" % [kind, pos.x, pos.y])
	ents.sort()
	parts.append_array(ents)
	parts.append("k%d b%d" % [run_state.kills, run_state.build_number])
	if game.run_loop.stages != null and game.run_loop.stages.size() > 1:
		parts.append("s%d" % game.run_loop.stage_index)   # absent on one-stage runs: M33 hashes hold
	for m: Resource in run_state.stack:
		parts.append(String(m.id))
	return "|".join(parts).md5_text()


# --- Campaign sessions (PLAN v9: the m42.2 campaign hash) -----------------------------

func _run_campaign(seeds: Array[int]) -> void:
	if session_ids.is_empty():
		session_ids = CAMPAIGN_SESSIONS.duplicate()
	if not seconds_set:
		seconds = CAMPAIGN_SECONDS
	var expected := {}   ## "<session>:<seed>" -> hashes
	if compare_path != "":
		for line in FileAccess.get_file_as_string(compare_path).strip_edges().split("\n"):
			var d: Variant = JSON.parse_string(line)
			if d is Dictionary:
				expected["%s:%d" % [d.session, int(d.seed)]] = d.hashes
	var telemetry: GDScript = load("res://systems/telemetry.gd")
	telemetry.log_path = "user://playtest/run_hash.jsonl"
	var save: GDScript = load("res://core/save_game.gd")
	var db: Node = root.get_node("CampaignDB")
	db.set(&"_arg_read", true)   # this tool jumps itself; the game's own --session= reader stays off
	var main_script: GDScript = load("res://main.gd")
	var run_state := root.get_node("RunState")
	var lines: Array[String] = []
	var failures := 0
	var runs := 0
	for id in session_ids:
		if db.call(&"get_session", id) == null:
			print("[runhash] FAILED: no session %s" % id)
			quit(1)
			return
		for run_seed in seeds:
			save.call(&"go_inert")
			_answer_forks(save, run_seed, db.call(&"get_session", id))
			_answer_more(save, db.call(&"get_session", id))
			db.set(&"active", true)
			db.call(&"jump_to", id)
			main_script.set(&"next_seed", run_seed)
			if start_at.is_finite():   # M47.6c2: a carried start, replayed cold
				main_script.set(&"next_start", start_at)
				main_script.set(&"next_tried", start_tried)
			var game: Node = load("res://main.tscn").instantiate()
			var host: Node = null
			if shell:   # M47.5a: the game inside a tool host (never live)
				host = load("res://ui/always_on/game_host.gd").call(&"host_for_tools", game, viewport_size)
				root.add_child(host)
				current_scene = host
			else:
				root.add_child(game)
				current_scene = game
			await physics_frame
			var card: Node = game.get(&"stage_card")   # PLAN v9 2: a stage card pauses the tree
			if card != null and card.call(&"is_open"):
				card.call(&"skip")
			if host != null:
				if handoff_frames > 0:   # the ready moment, held: no tick may move
					host.call(&"hold")
					for f in handoff_frames:
						await physics_frame
				host.call(&"skip_handoff")
			if run_state.session == null or run_state.session.id != id:
				print("[runhash] session=%s seed=%d FAILED: the game runs another session" % [id, run_seed])
				quit(1)
				return
			_menus_reset()
			var hashes := await _play_session(game, run_state)
			runs += 1
			if _menus_missing("session=%s seed=%d" % [id, run_seed]):
				failures += 1
			var entry := {"session": String(id), "seed": run_seed, "hashes": hashes}
			if start_at.is_finite():
				entry["start"] = _start_of(game)
			lines.append(JSON.stringify(entry))
			var tag := "session=%s seed=%d" % [id, run_seed]
			if not game.call(&"session_over") and run_state.session != null and run_state.session.has_end(&"clear"):
				failures += 1   # M47.6c1: a fixed set the loop stopped before it cleared
				print("[runhash] %s FAILED: still playing a clear session after %d s" % [tag, hashes.size()])
			if compare_path != "":
				var want: Array = expected.get("%s:%d" % [id, run_seed], [])
				var diverged := _diverged(want, hashes)
				if diverged >= 0:
					failures += 1
					print("[runhash] %s FAILED: diverges at second %d (%d recorded, %d now)" % [tag,
							diverged + 1, want.size(), hashes.size()])
				else:
					print("[runhash] %s same run over %d s" % [tag, hashes.size()])
			else:
				print("[runhash] %s recorded %d s kills=%d" % [tag, hashes.size(), run_state.kills])
			if game.debrief.is_open():
				game.debrief.close()
			var top: Node = host if host != null else game
			root.remove_child(top)
			top.free()
			await process_frame
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string("\n".join(lines) + "\n")
		f.close()
	print("[runhash] summary: campaign%s, %d runs, %d failures" % [
			(" shell" + (" viewport=%dx%d" % [viewport_size.x, viewport_size.y] if viewport_size != Vector2i.ZERO else "")
			+ (" handoff=%d" % handoff_frames if handoff_frames > 0 else "")) if shell else "", runs, failures])
	quit(1 if failures > 0 else 0)


## The first second two hash lists differ at (a length difference counts), or -1.
static func _diverged(want: Array, hashes: Array[String]) -> int:
	for s in mini(want.size(), hashes.size()):
		if String(want[s]) != hashes[s]:
			return s
	if want.size() != hashes.size():
		return mini(want.size(), hashes.size())
	return -1


## "x,y" to 0.01: the run's start point (RunLoop.start_point), as --start reads it back.
static func _start_of(game: Node) -> String:
	var p: Vector2 = game.run_loop.start_point
	var d: Vector2 = game.run_loop.start_tried   # M47.7b: ",dx,dy" when a direction came with it
	if d != Vector2.ZERO:
		return "%.2f,%.2f,%d,%d" % [p.x, p.y, roundi(signf(roundf(d.x * 1.4))), roundi(signf(roundf(d.y * 1.4)))]
	return "%.2f,%.2f" % [p.x, p.y]


## M47.6c2 (--chain): each seed plays the listed sessions in one tool host, carrying the
## player's spot from one session to the next exactly as the game does (Main._end_session:
## GameHost.capture_start, then the host's swap). Main._end_session never reloads in a tool
## host, so this is the chain's own loop. The save is answered and jumped per session as a
## cold run's is, so a chained session differs from its cold run only by its start.
func _run_chain(seeds: Array[int]) -> void:
	if session_ids.is_empty():
		session_ids = CAMPAIGN_SESSIONS.duplicate()
	if not seconds_set:
		seconds = CAMPAIGN_SECONDS
	var expected := {}   ## "<session>:<seed>" -> hashes
	if compare_path != "":
		for line in FileAccess.get_file_as_string(compare_path).strip_edges().split("\n"):
			var d: Variant = JSON.parse_string(line)
			if d is Dictionary:
				expected["%s:%d" % [d.session, int(d.seed)]] = d.hashes
	var telemetry: GDScript = load("res://systems/telemetry.gd")
	telemetry.log_path = "user://playtest/run_hash.jsonl"
	var save: GDScript = load("res://core/save_game.gd")
	var db: Node = root.get_node("CampaignDB")
	db.set(&"_arg_read", true)
	var main_script: GDScript = load("res://main.gd")
	var host_script: GDScript = load("res://ui/always_on/game_host.gd")
	var run_state := root.get_node("RunState")
	var lines: Array[String] = []
	var failures := 0
	var runs := 0
	for id in session_ids:
		if db.call(&"get_session", id) == null:
			print("[runhash] FAILED: no session %s" % id)
			quit(1)
			return
	for run_seed in seeds:
		var host: Node = null
		var game: Node = null
		var ids := _seed_ids(db, run_seed)   # M62a: a road chapter only on the seed's road
		for i in ids.size():
			var id := ids[i]
			save.call(&"go_inert")
			_answer_forks(save, run_seed, db.call(&"get_session", id))
			_answer_more(save, db.call(&"get_session", id))
			db.set(&"active", true)
			db.call(&"jump_to", id)
			main_script.set(&"next_seed", run_seed)
			if host == null:
				main_script.call(&"clear_start")
				if start_at.is_finite():
					main_script.set(&"next_start", start_at)
					main_script.set(&"next_tried", start_tried)
				game = load("res://main.tscn").instantiate()
				host = host_script.call(&"host_for_tools", game, viewport_size)
				root.add_child(host)
				current_scene = host
			else:
				var old := game
				host.call(&"next_session")
				game = null
				for f in 60:
					await process_frame
					var g: Variant = host.get(&"game")
					if g is Node and is_instance_valid(g) and g != old:
						game = g
						break
				if game == null:
					print("[runhash] session=%s seed=%d FAILED: the chain's swap never came" % [id, run_seed])
					quit(1)
					return
			await physics_frame
			var card: Node = game.get(&"stage_card")
			if card != null and card.call(&"is_open"):
				card.call(&"skip")
			if handoff_frames > 0:
				host.call(&"hold")
				for f in handoff_frames:
					await physics_frame
			host.call(&"skip_handoff")
			if run_state.session == null or run_state.session.id != id:
				print("[runhash] session=%s seed=%d FAILED: the game runs another session" % [id, run_seed])
				quit(1)
				return
			_menus_reset()
			var hashes := await _play_session(game, run_state)
			runs += 1
			var tag := "session=%s seed=%d" % [id, run_seed]
			if _menus_missing(tag):
				failures += 1
			var start := _start_of(game)
			lines.append(JSON.stringify({"session": String(id), "seed": run_seed, "start": start, "hashes": hashes}))
			if not game.call(&"session_over"):
				failures += 1   # a chain needs every debrief (and a clear set cleared)
				print("[runhash] %s FAILED: still playing after %d s" % [tag, hashes.size()])
			if compare_path != "":
				var diverged := _diverged(expected.get("%s:%d" % [id, run_seed], []), hashes)
				if diverged >= 0:
					failures += 1
					print("[runhash] %s FAILED: diverges at second %d (start=%s)" % [tag, diverged + 1, start])
				else:
					print("[runhash] %s same run over %d s start=%s" % [tag, hashes.size(), start])
			else:
				print("[runhash] %s recorded %d s kills=%d start=%s" % [tag, hashes.size(), run_state.kills, start])
			if i + 1 < ids.size():
				# The game's own capture, read while the debrief is open (as Main._end_session).
				main_script.set(&"next_start", host_script.call(&"capture_start", game,
						db.call(&"get_session", ids[i + 1])))
				main_script.set(&"next_tried", host_script.call(&"capture_tried", game,
						db.call(&"get_session", ids[i + 1])))   # M47.7b
			if game.debrief.is_open():
				game.debrief.close()
		root.remove_child(host)
		host.free()
		main_script.call(&"clear_start")
		await process_frame
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string("\n".join(lines) + "\n")
		f.close()
	print("[runhash] summary: campaign chain%s, %d runs, %d failures" % [
			(" viewport=%dx%d" % [viewport_size.x, viewport_size.y] if viewport_size != Vector2i.ZERO else "")
			+ (" handoff=%d" % handoff_frames if handoff_frames > 0 else ""), runs, failures])
	quit(1 if failures > 0 else 0)


## M62a: the chain's sessions for one seed: a road chapter (the look's) only when the seed's X1
## answer is that chapter's road (M64.8: X1 is not asked any more; its --answer=, else gameplay). Every other listed session plays, in list order (M64.2: the
## game's fixed order), the off-road ones and the ones a listed chapter replaces left out.
func _seed_ids(db: Node, _run_seed: int) -> Array[StringName]:
	var change_db: Node = root.get_node("ChangeDB")
	# M64.8 (PLAN v10.4 0.15.3 item 1): S3 no longer asks fork_road, so every seed takes the gameplay
	# road; only an --answer=fork_road= (an older save's answer, shipped before the run) picks one.
	var newcomer := not answers.has(&"fork_road")   # M64.9: the newcomer's road unless one is named
	var road_id: StringName = answers.get(&"fork_road", &"road_gameplay")
	var road: Resource = change_db.call(&"get_change", road_id)
	var assets: bool = road != null and road.get(&"take") != null and road.get(&"take").get(&"id") == &"assets"
	var out: Array[StringName] = []
	for id in session_ids:
		var s: Resource = db.call(&"get_session", id)
		var r: StringName = s.get(&"road")
		if bool(s.get(&"off_road")):
			continue   # M64.2: out of the flow (the map's chapter, S4): cold runs only
		if newcomer:
			if r == &"" or bool(s.call(&"on_newcomer_road")):
				out.append(id)
			continue
		if r == &"newcomer":
			continue
		if r == &"" or r == &"both" or (r == &"assets") == assets:   # M63a: `both` plays on either road
			out.append(id)
	var kept: Array[StringName] = []
	for id in out:
		var by: StringName = db.call(&"get_session", id).get(&"replaced_by")
		if by == &"" or not by in out:
			kept.append(id)
	return kept


## Answers every Stage 1 fork from the seed, the way a debrief pick would (shipped, and
## the mascot's body set), so the jump answers nothing itself. M61: never a fork the session
## asks live (a flow chapter's cards: _answer_asks answers it on a tick, the same option).
func _answer_forks(save: GDScript, run_seed: int, session: Resource = null) -> void:
	var change_db: Node = root.get_node("ChangeDB")
	var picks := {&"fork_mascot": run_seed + 2, &"fork_dash": run_seed, &"fork_dash_aim": run_seed,
			&"fork_enemy": run_seed + 1}
	var live := live_forks(session)
	for fork_id: StringName in picks:
		if fork_id in live:
			continue
		var f: Resource = change_db.call(&"get_fork", fork_id)
		var opts: Array = f.call(&"changes")
		var pick: Resource = opts[posmod(int(picks[fork_id]), opts.size())]
		save.call(&"ship", pick.get(&"id"), &"patch")
		if fork_id == &"fork_mascot":
			save.call(&"set_mascot", pick.get(&"take").get(&"id"))


## M47: the --answer overrides, then fork_path for a fork:fork_path session (option 0).
func _answer_more(save: GDScript, session: Resource) -> void:
	var change_db: Node = root.get_node("ChangeDB")
	var live := live_forks(session)
	for fork_id: StringName in answers:
		var f: Resource = change_db.call(&"get_fork", fork_id)
		if f == null or fork_id in live:
			continue   # M61: a live ask takes its --answer= on a tick (_answer_asks)
		for c: Resource in f.call(&"changes"):
			(save.call(&"state").shipped as Array).erase(String(c.get(&"id")))
		for one: String in String(answers[fork_id]).split("+"):   # M64.9: a many fork's "+" list
			save.call(&"ship", StringName(one), &"patch")
	var path := String(session.get(&"path"))
	if path.begins_with("fork:") and "@" in path:
		# M64.9: a tryout (fork:fork_tryout@n): the first n places in the fixed order (the asks'
		# own: option order, or an --answer=fork_tryout=a,b list), the last one implied.
		var f: Resource = change_db.call(&"get_fork", StringName(path.trim_prefix("fork:").get_slice("@", 0)))
		var n := path.get_slice("@", 1).to_int()
		if f != null and bool(f.get(&"series")):
			var order: Array[StringName] = []
			for id: String in answer_seq.get(f.get(&"id"), PackedStringArray()):
				order.append(StringName(id))
			for c: Resource in f.call(&"placing_order"):   # M64.16: the fork's own fixed order, then the rest
				if not c.get(&"id") in order:
					order.append(c.get(&"id"))
			for i in mini(n, order.size()):
				save.call(&"ship", order[i], &"patch")
			if n == order.size() - 1:
				save.call(&"ship", order[n], &"patch")
	elif path.begins_with("fork:"):
		var f: Resource = change_db.call(&"get_fork", StringName(path.trim_prefix("fork:")))
		if f != null and f.call(&"answer") == null:
			save.call(&"ship", (f.call(&"changes") as Array)[0].get(&"id"), &"patch")
	if hud_style != &"" and change_db.call(&"get_change", StringName("hud_%s" % hud_style)) != null:
		var shipped: Array = save.call(&"state").shipped
		if not shipped.has("hud_%s" % hud_style):
			shipped.append("hud_%s" % hud_style)   # M62b: --hud, no bump (presentation only)
	# M62c: the player's HUD settings (the layout, each piece's place, the genre's UI).
	var hs: GDScript = load("res://systems/skins/hud_style.gd")
	if hud_layout != &"":
		hs.call(&"set_layout", hud_layout)
	for piece: StringName in hud_at:
		hs.call(&"set_place", piece, hud_at[piece])
	if hud_genre != &"":
		hs.call(&"set_genre_ui", &"in_panel" if hud_genre == &"panel" else hud_genre)
	if hud_panel_look != &"":   # M64.14: the panel's look (presentation only, the same rule)
		hs.call(&"set_panel_look", hud_panel_look)


static func _path_session(run_state: Node) -> bool:
	var s: Resource = run_state.session
	return s != null and (bool(s.get(&"tryout")) or String(s.get(&"path")) != "")


## M47: the path fields of a path session's hash.
func _path_hash(game: Node, run_state: Node) -> String:
	var runner: Node = game.get(&"path_runner")
	var parts: Array[String] = ["path=%s" % run_state.call(&"live_path")]
	var lo: Node = runner.call(&"loadout") if runner != null else null
	parts.append("lo=%s" % (lo.call(&"summary") if lo != null else "-"))
	if lo != null and not (lo.get(&"items") as Array).is_empty():
		parts.append("items=%s" % lo.call(&"items_summary"))   # M50.4b: only once an item is held
	var picks: Array[String] = []
	for e: Dictionary in run_state.run_log:
		if e.get("event") == &"pick":
			picks.append(String(e.get("pick", "")))
	parts.append("picks=%s" % ",".join(picks))
	# M68 (PLAN 0.12): the doors walked into and the prizes taken, once a door was offered (so a run
	# with no door hashes as before M68).
	var doors: Array[String] = []
	for e: Dictionary in run_state.run_log:
		if e.get("event") == &"door":
			doors.append("%s>%s" % ["+".join(e.get("offer", [])), e.get("pick", "")])
		elif e.get("event") == &"door_prize":
			doors.append("=%s" % e.get("id", ""))
	if not doors.is_empty():
		parts.append("doors=%s" % ",".join(doors))
	# M65a (PLAN 0.13): the boss's phase and HP, in a boss session only.
	var genre_node: Variant = game.get(&"genre")
	var fight: Variant = genre_node.get(&"count_fight") if genre_node is Node else null
	if fight != null and is_instance_valid(fight):
		var b: Variant = fight.get(&"boss")
		parts.append("count=%s:%.2f" % [fight.get(&"phase"), float(b.call(&"hp")) if b != null and is_instance_valid(b) else -1.0])
		var battle: Variant = fight.get(&"battle")   # M65b: the turns
		if battle != null:
			parts.append("turns=%s" % battle.call(&"digest"))
	var pk: Array[String] = []
	for p: Node in run_state.get_tree().get_nodes_in_group(&"pickup"):
		var pos: Vector2 = (p as Node2D).global_position
		pk.append("%.2f,%.2f" % [pos.x, pos.y])
	pk.sort()
	parts.append("pk%d:%s" % [pk.size(), ";".join(pk)])
	# M64.7 (PLAN v10.3 0.15.1 item 8): a pack path's stack by tier, once a pack ever merged (so a
	# run with no merge hashes as before M64.7).
	if runner != null and runner.get(&"golds_made") != null and int(runner.get(&"golds_made")) > 0:
		parts.append("tiers=%s" % ",".join(Array(runner.get(&"tiers")).map(func(n: int) -> String: return str(n))))
	return "|".join(parts)


## M61 (PLAN v10 0.10.3): the forks session asks live (a flow chapter's cards), in order.
static func live_forks(session: Resource) -> Array[StringName]:
	var out: Array[StringName] = []
	if session != null and bool(session.get(&"flow")):
		out.assign(session.call(&"asked_forks"))
		# M64.6 (PLAN v10.3 0.15.1 item 4): a chapter that teaches the dash in its P3 (DashLesson:
		# it asks P3 and lists no dash) ships the dash itself, so the dash forks are not answered first.
		if &"fork_hud_player" in out and not &"dash" in (session.get(&"basics") as Array):
			out.append_array([&"fork_dash", &"fork_dash_aim"] as Array[StringName])
	return out


## M61 (PLAN v10 0.10.3, "Answers are inputs"): an open card ask is answered TOOL_TICKS unpaused
## ticks after it opened: its --answer= when given, else option posmod(seed + offset, n), the
## option _answer_forks would have shipped for it.
func _answer_asks(game: Node) -> void:
	var asks: Node = game.get(&"flow_asks")
	if asks == null or not bool(asks.call(&"is_open")) or int(asks.get(&"open_ticks")) < int(asks.get(&"TOOL_TICKS")):
		return
	var f: Resource = asks.get(&"fork")
	var id: StringName = f.get(&"id")
	# M62a: an ask can come back in its chapter (A3's "no" asks the look again). The k-th time
	# (0 first) takes the k-th --answer= of a list (fork=a,b), a plain --answer= the first time
	# only, else the seed's option among the pickable cards (unbuilt ones skipped):
	# posmod(floor(seed / 2^k) + offset, n). k = 0 and no unbuilt card: M61's rule, unchanged.
	var k := int(asks.call(&"times_asked", id)) - 1
	var seq: PackedStringArray = answer_seq.get(id, PackedStringArray())
	# M64.9: a many ask (fork_enemy) takes a "+" list as one answer.
	var named: String = seq[k] if k < seq.size() else (String(answers[id]) if seq.is_empty() and k == 0 and answers.has(id) else "")
	if bool(f.get(&"many")) and "+" in named:
		if bool(asks.call(&"answer_ids", Array(named.split("+")))):
			return
	if bool(f.get(&"series")):
		# M64.9: the tryouts' order is fixed: the --answer= list's next place still open, else the
		# first card left (option order).
		var left: Array = _tool_pickable(asks.call(&"pickable"))
		for id_s: String in seq:
			for c: Resource in left:
				if String(c.get(&"id")) == id_s:
					asks.call(&"answer", (asks.get(&"options") as Array).find(c))
					return
		asks.call(&"answer", (asks.get(&"options") as Array).find(left[0]))
		return
	if k < seq.size() and bool(asks.call(&"answer_id", StringName(seq[k]))):
		return
	if seq.is_empty() and k == 0 and answers.has(id) and bool(asks.call(&"answer_id", answers[id])):
		return
	var options: Array = asks.get(&"options")
	var pickable: Array = _tool_pickable(asks.call(&"pickable"))
	var seed_k := floori(int(root.get_node("RunState").get(&"run_seed")) / float(1 << k))
	var pick: Resource = pickable[posmod(seed_k + int(ASK_OFFSETS.get(id, 0)), pickable.size())]
	asks.call(&"answer", options.find(pick))


## M66: the cards a tool picks among on its own: the pickable ones but a `tools_skip` card (a look
## newer than the refs, Minimal), so every recorded run keeps its answer; --answer= still names it.
static func _tool_pickable(pickable: Array) -> Array:
	var out := pickable.filter(func(c: Resource) -> bool: return not bool(c.get(&"tools_skip")))
	return out if not out.is_empty() else pickable


## The seed offsets _answer_forks uses (fork_mascot +2, fork_enemy +1; the dash forks +0).
const ASK_OFFSETS := {&"fork_mascot": 2, &"fork_enemy": 1}

## One session, invincible bot, a hash per second of game time until the debrief opens.
func _play_session(game: Node, run_state: Node) -> Array[String]:
	run_state.invincible = true
	game.player.set_bot(true)
	if frames_every > 0:
		return await _play_session_frames(game, run_state)
	var hashes: Array[String] = []
	var next_second := 1.0
	var frames := 0
	var ticks := 0
	# M63c: a path session (G6, the genre's show, in the campaign) chooses its pick panels as --frames
	# does and hashes the path too. No ref'd per-second run before it was a path session.
	var path_session := _path_session(run_state)
	while hashes.size() < seconds and not game.call(&"session_over") and frames < seconds * 60 * 4:
		await _menu_step(game, ticks)
		_answer_asks(game)
		if path_session:
			_choose_panel(game, run_state)
		if run_state.game_time >= next_second:
			next_second += 1.0
			var h := _hash(game, run_state)
			if path_session:
				h = (h + "|" + _path_hash(game, run_state)).md5_text()
			hashes.append(h)
		await physics_frame
		frames += 1
		if not paused:
			ticks += 1
	return hashes


## M47 (--frames): a hash every frames_every unpaused ticks while game_time < seconds; open
## pick panels chosen in path sessions; path fields in the hash there.
func _play_session_frames(game: Node, run_state: Node) -> Array[String]:
	var hashes: Array[String] = []
	var ticks := 0
	var frames := 0
	var path_session := _path_session(run_state)
	while run_state.game_time < seconds and not game.call(&"session_over") and frames < seconds * 60 * 4:
		await _menu_step(game, ticks)
		_answer_asks(game)
		if path_session:
			_choose_panel(game, run_state)
		await physics_frame
		frames += 1
		if paused:
			continue
		ticks += 1
		if ticks % frames_every == 0:
			var h := _hash(game, run_state)
			if path_session:
				h = (h + "|" + _path_hash(game, run_state)).md5_text()
			hashes.append(h)
	return hashes


## M47: an open pick panel chosen by the bot's rules (packs: its pack rule; level-ups: a pick_rng
## draw, then its level-up rule). M63c: shared by both loops.
func _choose_panel(game: Node, run_state: Node) -> void:
	var bot: GDScript = load("res://tools/bot_runs.gd")
	var panel: Node = game.get(&"pick_panel")
	if panel == null or not panel.call(&"can_choose"):
		return
	if bool(panel.get(&"offer").get(&"pack")):
		bot.call(&"choose_pack", panel, game, "")   # M50.1a: the bot's own pack rule
	else:
		var n: int = (panel.get(&"offer").get(&"cards") as Array).size()
		var drawn: int = bot.call(&"pick_card", run_state.get(&"pick_rng"), n, "")
		var p: Node = game.get(&"player")
		var lo: Node = p.get_node_or_null(^"Loadout") if is_instance_valid(p) else null
		# M50.4b: the bot's own level-up rule after the draw (the drawn card when no
		# item card shows, so every offer before the first item is the draw).
		panel.call(&"choose", bot.call(&"auto_choice", panel, lo, "", drawn))


# --- M47.3: the pause menu in a replay ---------------------------------------------------

func _menus_reset() -> void:
	_menu_done.clear()
	for m in menus:
		_menu_done.append(false)
	_menu_opened = 0


## Prints "menus=<opened>/<wanted>"; true when one never opened.
func _menus_missing(tag: String) -> bool:
	if menus.is_empty():
		return false
	print("[runhash] %s menus=%d/%d" % [tag, _menu_opened, menus.size()])
	return _menu_opened < menus.size()


## Called at the top of a play loop, inside physics_frame (before any node's physics): opens
## the first due menu, holds it `hold` frames, closes it. One menu per call.
func _menu_step(game: Node, ticks: int) -> void:
	if menus.is_empty():
		return
	var pm: Node = game.get(&"pause_menu")
	if pm == null:
		return
	for i in menus.size():
		if _menu_done[i]:
			continue
		var at: int = menus[i][0]
		var due := false
		if at < 0:
			var panel: Node = game.get(&"pick_panel")
			due = panel != null and bool(panel.call(&"is_open"))
		else:
			due = ticks >= at
		if not due:
			continue
		if not pm.call(&"can_open"):
			return   # refused (a transition, a turn...): next tick
		pm.call(&"open")
		_menu_done[i] = true
		_menu_opened += 1
		if at >= 0 and ticks > at:
			print("[runhash] menu due at tick %d opened at tick %d" % [at, ticks])
		for f in int(menus[i][1]):
			await physics_frame
		pm.call(&"close")
		return
