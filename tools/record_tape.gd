extends SceneTree
## M61 (PLAN v10 0.10.3, "Choice cards and tapes"): records a tape, the preview a choice card
## plays. A seeded, invincible bot plays one campaign session on an inert save (jumped to and
## answered as tools/run_hash.gd does); from --from to --from + --seconds of game time the live
## entities (kind, position, rotation, hit flash) and the camera are sampled --rate times a
## second into campaign/tapes/<id>.tres (a Tape: data, no image file).
##
##   godot --headless --path . --fixed-fps 60 -s tools/record_tape.gd -- --id=fight
##       --session=s1_04_level [--seed=3] [--from=2] [--seconds=6] [--rate=10]
##       [--answer=<fork>=<change> ...] [--vitals] [--mortal]
##
## M62b: --vitals also samples the HUD's reading (RailState: hp, the dash, the count) into the
## tape's `vitals`, for the HUD cards' overlay. --mortal plays the bot mortal (it can take hits, so
## the hearts move; the bot never dies in a short window of a tame session).
##
## The session's Stage 1 forks are answered from the seed (as run_hash), --answer= overrides
## them, a fork:fork_path session with no answer gets option 0. Open pick panels are chosen the
## bot's way (pick_rng; nothing here draws an RNG of its own), a card ask is answered with its
## first option. Never the real save or the real log. The file is rewritten each time.

const OUT_DIR := "res://campaign/tapes/"
const GROUPS: Array[StringName] = [&"player", &"enemy", &"enemy_projectile", &"player_projectile", &"pickup"]
const PICKUP_KINDS: Array[StringName] = [&"gem", &"weapon", &"ammo", &"heal", &"battery", &"crate"]

var tape_id := ""
var session_id := &"s1_04_level"
var run_seed := 3
var from_s := 2.0
var seconds := 6.0
var rate := 10.0
var answers := {}
var with_vitals := false
var mortal := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--id="):
			tape_id = arg.trim_prefix("--id=")
		elif arg.begins_with("--session="):
			session_id = StringName(arg.trim_prefix("--session="))
		elif arg.begins_with("--seed="):
			run_seed = int(arg.trim_prefix("--seed="))
		elif arg.begins_with("--from="):
			from_s = float(arg.trim_prefix("--from="))
		elif arg.begins_with("--seconds="):
			seconds = float(arg.trim_prefix("--seconds="))
		elif arg.begins_with("--rate="):
			rate = float(arg.trim_prefix("--rate="))
		elif arg == "--vitals":
			with_vitals = true
		elif arg == "--mortal":
			mortal = true
		elif arg.begins_with("--answer="):
			var pair := arg.trim_prefix("--answer=").split("=")
			if pair.size() == 2:
				answers[StringName(pair[0])] = StringName(pair[1])
	if tape_id == "" or rate <= 0.0 or seconds <= 0.0:
		print("[tape] FAILED: --id=<name> is required (and --rate, --seconds > 0)")
		quit(1)
		return
	var telemetry: GDScript = load("res://systems/telemetry.gd")
	telemetry.log_path = "user://playtest/run_hash.jsonl"   # never the real log (run_hash's scratch)
	var save: GDScript = load("res://core/save_game.gd")
	save.call(&"go_inert")
	var db: Node = root.get_node("CampaignDB")
	db.set(&"_arg_read", true)
	var session: Resource = db.call(&"get_session", session_id)
	if session == null:
		print("[tape] FAILED: no session %s" % session_id)
		quit(1)
		return
	_answer(save, session)
	db.set(&"active", true)
	db.call(&"jump_to", session_id)
	load("res://main.gd").set(&"next_seed", run_seed)
	var game: Node = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await physics_frame
	var card: Node = game.get(&"stage_card")
	if card != null and card.call(&"is_open"):
		card.call(&"skip")
	var run_state := root.get_node("RunState")
	run_state.invincible = not mortal
	game.player.set_bot(true)
	var tape: Resource = load("res://campaign/tape.gd").new()
	tape.id = StringName(tape_id)
	tape.source = "%s seed %d, %.1f-%.1f s" % [session_id, run_seed, from_s, from_s + seconds]
	tape.rate = rate
	tape.tile = float(root.get_node("Tuning").get(&"TILE"))
	var kind_index := {}
	var kinds := PackedStringArray()
	var sizes := PackedVector2Array()
	var colors := PackedColorArray()
	var cams := PackedVector2Array()
	var offsets := PackedInt32Array()
	var data := PackedFloat32Array()
	var vitals := PackedFloat32Array()
	var peak := {}
	var rail_state: GDScript = load("res://ui/rail/rail_state.gd")
	var next_at := from_s
	var frames := 0
	var bot: GDScript = load("res://tools/bot_runs.gd")
	while run_state.game_time < from_s + seconds and frames < int((from_s + seconds) * 60.0 * 4.0):
		_pick(game, bot, run_state)
		var asks: Node = game.get(&"flow_asks")
		if asks != null and bool(asks.call(&"is_open")) and int(asks.get(&"open_ticks")) >= int(asks.get(&"TOOL_TICKS")):
			asks.call(&"answer", 0)
		if game.call(&"session_over"):
			break
		if run_state.game_time >= next_at:
			next_at += 1.0 / rate
			if cams.is_empty():
				_arena(game, tape)   # the level as it stands at the first frame (S4's walls grow in first)
			var cam: Node = game.get(&"camera")
			cams.append(cam.call(&"get_screen_center_position") if cam != null else game.player.global_position)
			offsets.append(data.size())
			if with_vitals:
				var snap: Dictionary = rail_state.call(&"read", game, peak)
				vitals.append_array(PackedFloat32Array([float(snap.hp.hp), float(snap.hp.max),
						float(snap.dash.frac) if bool(snap.dash.on) else -1.0, 1.0 if bool(snap.dash.ready) else 0.0,
						float(snap.count.n) if bool(snap.count.on) else -1.0]))
			for g in GROUPS:
				for e: Node in get_nodes_in_group(g):
					if not is_instance_valid(e) or e.is_queued_for_deletion() or not e is Node2D:
						continue
					var rec := _record(e as Node2D, g)
					if rec.is_empty():
						continue
					var key: String = rec.kind
					if not kind_index.has(key):
						kind_index[key] = kinds.size()
						kinds.append(key)
						sizes.append(rec.size)
						colors.append(rec.color)
					data.append_array(PackedFloat32Array([float(kind_index[key]), rec.pos.x, rec.pos.y, rec.rot,
							1.0 if rec.flash else 0.0]))
		await physics_frame
		frames += 1
	offsets.append(data.size())
	tape.kinds = kinds
	tape.sizes = sizes
	tape.colors = colors
	tape.cams = cams
	tape.offsets = offsets
	tape.data = data
	tape.vitals = vitals
	var problems: Array = tape.call(&"problems")
	if not problems.is_empty():
		print("[tape] FAILED: %s" % "; ".join(problems))
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var path := OUT_DIR + "%s.tres" % tape_id
	var err := ResourceSaver.save(tape, path)
	print("[tape] %s: %d frames (%.1f s), %d kinds (%s), %d records -> %s (%s)" % [tape_id, cams.size(),
			cams.size() / rate, kinds.size(), ",".join(kinds), data.size() / 5, path, error_string(err)])
	root.remove_child(game)
	game.free()
	quit(0 if err == OK else 1)


## The arena's bounds and blocks, in world px (the arena's own rects sit at its position).
func _arena(game: Node, tape: Resource) -> void:
	var arena: Node = game.get(&"arena")
	if arena == null:
		return
	var at: Vector2 = (arena as Node2D).global_position
	var b: Rect2 = arena.get(&"bounds")
	tape.bounds = Rect2(b.position + at, b.size)
	var blocks: Array[Rect2] = []
	for r: Rect2 in arena.get(&"blocks"):
		blocks.append(Rect2(r.position + at, r.size))
	tape.blocks = blocks


## {kind, pos, rot, flash, size, color} of a live entity, or {} for one with nothing to draw.
func _record(e: Node2D, group: StringName) -> Dictionary:
	if group == &"pickup":
		var pk: StringName = &"crate" if bool(e.get(&"crate")) else StringName(String(e.get(&"pickup_kind")))
		if not pk in PICKUP_KINDS:
			return {}
		var gem := pk == &"gem"
		var palette: GDScript = load("res://systems/palette.gd")
		var c: Color = palette.get(&"CRATE") if pk == &"crate" else (palette.get(&"GEM") if gem else palette.get(&"PICKUP"))
		var r := 7.0 if gem else 10.0
		return {"kind": String(pk), "pos": e.global_position, "rot": 0.0, "flash": false,
				"size": Vector2(22, 22) if pk == &"crate" else Vector2(r * 1.4, r * 2.0), "color": c}
	var visual := e.get_node_or_null(^"Visual") as Node2D
	if visual == null or visual.get(&"size") == null:
		return {}
	var skins: GDScript = load("res://systems/skins/skins.gd")
	var id: StringName = skins.call(&"id_for", visual)
	if id == &"":
		return {}
	return {"kind": String(id), "pos": visual.global_position, "rot": visual.global_rotation,
			"flash": bool(visual.call(&"is_flashing")), "size": visual.get(&"size"), "color": visual.get(&"color")}


## run_hash's answers: the Stage 1 forks from the seed, the --answer= overrides, fork_path's
## option 0 for a fork:fork_path session.
func _answer(save: GDScript, session: Resource) -> void:
	var change_db: Node = root.get_node("ChangeDB")
	var picks := {&"fork_mascot": run_seed + 2, &"fork_dash": run_seed, &"fork_dash_aim": run_seed,
			&"fork_enemy": run_seed + 1}
	for fork_id: StringName in picks:
		var f: Resource = change_db.call(&"get_fork", fork_id)
		var opts: Array = f.call(&"changes")
		var pick: Resource = opts[posmod(int(picks[fork_id]), opts.size())]
		if answers.has(fork_id):
			continue
		save.call(&"ship", pick.get(&"id"), &"patch")
	for fork_id: StringName in answers:
		save.call(&"ship", answers[fork_id], &"patch")
	if String(session.get(&"path")).begins_with("fork:"):
		var f: Resource = change_db.call(&"get_fork", StringName(String(session.get(&"path")).trim_prefix("fork:")))
		if f != null and f.call(&"answer") == null:
			save.call(&"ship", (f.call(&"changes") as Array)[0].get(&"id"), &"patch")


func _pick(game: Node, bot: GDScript, run_state: Node) -> void:
	var panel: Node = game.get(&"pick_panel")
	if panel == null or not panel.call(&"can_choose"):
		return
	if bool(panel.get(&"offer").get(&"pack")):
		bot.call(&"choose_pack", panel, game, "")
		return
	var n: int = (panel.get(&"offer").get(&"cards") as Array).size()
	var drawn: int = bot.call(&"pick_card", run_state.get(&"pick_rng"), n, "")
	var p: Node = game.get(&"player")
	var lo: Node = p.get_node_or_null(^"Loadout") if is_instance_valid(p) else null
	panel.call(&"choose", bot.call(&"auto_choice", panel, lo, "", drawn))
