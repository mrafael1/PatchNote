extends SceneTree
## M61 (PLAN v10 0.10.3, "Choice cards and tapes"): records a tape, the preview a choice card
## plays. A seeded, invincible bot plays one campaign session on an inert save (jumped to and
## answered as tools/run_hash.gd does); from --from to --from + --seconds of game time the live
## entities (kind, position, rotation, hit flash) and the camera are sampled --rate times a
## second into campaign/tapes/<id>.tres (a Tape: data, no image file).
##
##   godot --headless --path . --fixed-fps 60 -s tools/record_tape.gd -- --id=fight
##       --session=s1_04_level [--seed=3] [--from=2] [--seconds=6] [--rate=10]
##       [--answer=<fork>=<change> ...] [--vitals] [--mortal] [--only-enemy=<kind>]
##
## M64.9 (PLAN v10.5 0.15.4 item 2, the enemy cards' previews): --only-enemy=tank keeps that enemy
## alone on the tape (every other enemy and every enemy shot dropped; the player and its shots kept).
## The window then starts when that enemy first shows (--from is ignored) and the bot stands still and
## holds its fire through it (BotInput's afk probe), so the card shows the enemy walking, charging or
## popping at the player rather than dying at once.
##
## M62b: --vitals also samples the HUD's reading (RailState: hp, the dash, the count) into the
## tape's `vitals`, for the HUD cards' overlay. --mortal plays the bot mortal (it can take hits, so
## the hearts move; the bot never dies in a short window of a tame session).
##
## M63a (the genre cards, G1): --genre also samples the path's own UI into the tape: its gauge per
## frame (RailState: Arcade's pack meter, Auto's level and XP, Survival's revolver rounds and
## reload) and its moments (a pack opened and its cards, a level-up and its choices, a fuse, an
## evolve, a reload starting, a pickup taken), so TapePlayer can draw them over the bodies.
## --scan prints every moment of the run from 0 to --from + --seconds with its time (to choose a
## window) and writes nothing.
##
## The session's Stage 1 forks are answered from the seed (as run_hash), --answer= overrides
## them, a fork:fork_path session with no answer gets option 0. Open pick panels are chosen the
## bot's way (pick_rng; nothing here draws an RNG of its own), a card ask is answered with its
## first option (M63b: or its --answer=, the fork then left unanswered before the jump). Never the
## real save or the real log. The file is rewritten each time.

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
var with_genre := false   ## M63a: --genre
var scan := false         ## M63a: --scan
var only_enemy := ""       ## M64.9: --only-enemy=<kind>
## M63a: the moments seen so far: [{f, kind, text, t}], and the run log / pickups / reload read last.
var _moments: Array[Dictionary] = []
var _log_seen := 0
var _pickups_seen := {}
var _reloading := false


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
		elif arg == "--genre":
			with_genre = true
		elif arg.begins_with("--only-enemy="):
			only_enemy = arg.trim_prefix("--only-enemy=")
		elif arg == "--scan":
			scan = true
			with_genre = true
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
	var meters := PackedFloat32Array()
	if only_enemy != "":
		from_s = 1.0e9   # M64.9: set when the enemy shows
	var limit := 60.0 * 60.0 * 4.0
	while run_state.game_time < from_s + seconds and frames < int(limit):
		if only_enemy != "" and from_s > 1.0e8:
			for e: Node in get_nodes_in_group(&"enemy"):
				var rec := _record(e as Node2D, &"enemy") if e is Node2D else {}
				if not rec.is_empty() and only_enemy in String(rec.kind):
					from_s = run_state.game_time + 0.1
					next_at = from_s
					(game.player.get(&"input") as Object).set(&"probe", &"afk")
					tape.source = "%s seed %d, %.1f-%.1f s, %s alone, the player still" % [session_id, run_seed,
							from_s, from_s + seconds, only_enemy]
					break
		if with_genre:
			_note_moments(game, run_state, cams.size())
		_pick(game, bot, run_state)
		var asks: Node = game.get(&"flow_asks")
		if asks != null and bool(asks.call(&"is_open")) and int(asks.get(&"open_ticks")) >= int(asks.get(&"TOOL_TICKS")):
			# M63b: a live ask takes its --answer= (G4's layout tapes), else its first option.
			var open_id: StringName = (asks.get(&"fork") as Resource).get(&"id")
			if not (answers.has(open_id) and bool(asks.call(&"answer_id", answers[open_id]))):
				asks.call(&"answer", 0)
		if game.call(&"session_over"):
			break
		if run_state.game_time >= next_at and (scan or run_state.game_time < from_s):
			next_at += 1.0 / rate
		elif run_state.game_time >= next_at:
			next_at += 1.0 / rate
			if with_genre:
				meters.append_array(_meter(game, rail_state, peak))
			if cams.is_empty():
				_arena(game, tape)   # the level as it stands at the first frame (S4's walls grow in first)
			var cam: Node = game.get(&"camera")
			cams.append(_center(cam, tape.view) if cam != null else game.player.global_position)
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
					if only_enemy != "" and (g == &"enemy_projectile" or (g == &"enemy" and not only_enemy in String(rec.kind))):
						continue   # M64.9: that enemy alone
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
	if scan:   # M63a: the run's moments and their times, to choose a window; nothing written
		for m in _moments:
			print("[tape] scan t=%.1f %s %s" % [m.t, m.kind, m.text])
		print("[tape] scan: %d moments to %.1f s" % [_moments.size(), run_state.game_time])
		root.remove_child(game)
		game.free()
		quit(0)
		return
	offsets.append(data.size())
	if with_genre:
		var runner: Node = game.get(&"path_runner")
		tape.genre = StringName(String(runner.get(&"path_id")).trim_prefix("path_")) if runner != null else &""
		tape.meters = meters
		var mf := PackedInt32Array()
		var mk := PackedStringArray()
		var mt := PackedStringArray()
		for m in _moments:
			if float(m.t) >= from_s and int(m.f) < cams.size():
				mf.append(int(m.f))
				mk.append(String(m.kind))
				mt.append(String(m.text))
		tape.moment_frames = mf
		tape.moment_kinds = mk
		tape.moment_texts = mt
		print("[tape] genre %s: %d moments (%s)" % [tape.genre, mf.size(), ",".join(mk)])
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


## M63a: the camera's centre for the tape's view (1280x720, the game's), not the headless window's
## (square, 1280x1280: every arena taller than 720 px pinned the centre to its middle row).
func _center(cam: Node, view: Vector2) -> Vector2:
	var z: Vector2 = cam.get(&"zoom")
	var half := view / Vector2(maxf(z.x, 0.01), maxf(z.y, 0.01)) * 0.5
	var p: Vector2 = cam.get(&"global_position") + cam.get(&"offset")
	var lo := Vector2(float(cam.get(&"limit_left")), float(cam.get(&"limit_top"))) + half
	var hi := Vector2(float(cam.get(&"limit_right")), float(cam.get(&"limit_bottom"))) - half
	return Vector2(clampf(p.x, lo.x, maxf(lo.x, hi.x)) if hi.x >= lo.x else (lo.x + hi.x) * 0.5,
			clampf(p.y, lo.y, maxf(lo.y, hi.y)) if hi.y >= lo.y else (lo.y + hi.y) * 0.5)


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
	var live: Array = session.call(&"asked_forks") if bool(session.get(&"flow")) else []
	for fork_id: StringName in answers:
		if not fork_id in live:   # M63b: a fork the chapter asks live takes its answer on the card
			save.call(&"ship", answers[fork_id], &"patch")
	if String(session.get(&"path")).begins_with("fork:"):
		var f: Resource = change_db.call(&"get_fork", StringName(String(session.get(&"path")).trim_prefix("fork:")))
		if f != null and f.call(&"answer") == null:
			save.call(&"ship", (f.call(&"changes") as Array)[0].get(&"id"), &"patch")


## M63a (--genre): the genre's moments since the last call, at frame `f` (the next one sampled): an
## open pick panel (a pack or a level-up, before the bot chooses it), the run log's fuses and
## evolves, a reload starting, a pickup taken.
func _note_moments(game: Node, run_state: Node, f: int) -> void:
	var t: float = run_state.game_time
	var panel: Node = game.get(&"pick_panel")
	if panel != null and panel.call(&"can_choose"):
		var offer: RefCounted = panel.get(&"offer")
		if offer != null and not bool(offer.get(&"give_step")):
			var names: Array[String] = []
			for card: Dictionary in offer.get(&"cards"):
				names.append(_card_title(card))
			if not (offer.get(&"evolve") as Dictionary).is_empty():
				names.append("EVOLVE")
			if not (offer.get(&"fuse") as Dictionary).is_empty():
				names.append("FUSE")
			_moment(f, t, &"pack" if bool(offer.get(&"pack")) else &"level", "|".join(names))
	var log: Array = run_state.get(&"run_log")
	while _log_seen < log.size():
		var e: Dictionary = log[_log_seen]
		_log_seen += 1
		match e.get("event"):
			&"fused":
				_moment(f, t, &"fuse", _weapon_title(StringName(String(e.get("weapon", "")))))
			&"evolved":
				_moment(f, t, &"evolve", _weapon_title(StringName(String(e.get("weapon", "")))))
	var runner: Node = game.get(&"path_runner")
	if runner == null:
		return
	var kinds: Dictionary = runner.get(&"pickup_kinds")
	for k: String in kinds:
		var was := int(_pickups_seen.get(k, 0))
		if int(kinds[k]) > was and k != "gem":   # gems feed Auto's XP bar (the gauge), not a moment each
			_moment(f, t, &"pickup", k)
		_pickups_seen[k] = int(kinds[k])
	var lo: Object = runner.call(&"loadout")
	var w: Object = lo.call(&"current") if lo != null else null
	var now := w != null and bool(w.call(&"has_magazine")) and bool(w.call(&"reloading"))
	if now and not _reloading:
		_moment(f, t, &"reload", String(w.get(&"def").get(&"title")))
	_reloading = now


func _moment(f: int, t: float, kind: StringName, text: String) -> void:
	if not _moments.is_empty() and is_equal_approx(float(_moments.back().t), t) and _moments.back().kind == kind \
			and String(_moments.back().text) == text:
		return   # the same panel still open (its replace step): one moment
	_moments.append({"f": f, "t": t, "kind": kind, "text": text})


## M63a (--genre): the path's gauge now (Tape.METER_STRIDE floats; see Tape.meters).
func _meter(game: Node, rail_state: GDScript, peak: Dictionary) -> PackedFloat32Array:
	var snap: Dictionary = rail_state.call(&"read", game, peak)
	var path: Dictionary = snap.path
	match path.get("kind", &""):
		&"hand":
			var pack: Dictionary = path.pack
			return PackedFloat32Array([float(pack.x), float(pack.every), float(pack.stack)])
		&"items":
			var items: Dictionary = path.items
			return PackedFloat32Array([float(items.level), float(items.xp), 0.0])
		&"ammo":
			var ammo: Dictionary = path.ammo
			if int(ammo.magazine) <= 0 and int(ammo.total) > 0:   # a found gun: its ammo running dry
				return PackedFloat32Array([float(ammo.left), -float(ammo.total), -1.0])
			return PackedFloat32Array([float(ammo.mag), float(ammo.magazine), float(ammo.reload)])
	return PackedFloat32Array([0.0, 0.0, 0.0])


static func _card_title(card: Dictionary) -> String:
	if String(card.get("title", "")) != "":
		return String(card.title)
	var id := StringName(String(card.get("id", "")))
	if id == &"hp":
		return "+1 HP"
	if id == &"boost":
		return "+DMG"
	return _weapon_title(id)


static func _weapon_title(id: StringName) -> String:
	var db: GDScript = load("res://weapons/weapon_db.gd")   # by path: a tool compiles before the autoloads
	var w: Object = db.call(&"get_weapon", id)
	if w != null:
		return String(w.get(&"title"))
	var it: Object = db.call(&"item", id)
	return String(it.get(&"title")) if it != null else String(id).capitalize()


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
