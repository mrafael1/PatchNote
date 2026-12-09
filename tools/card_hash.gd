extends SceneTree
## M100 (cleanup): the card run's determinism gate (replaces run_hash.gd, which drove the old
## game). For each seed: the stage generator's digest for stages 0..3, then a live run (stage 1,
## booted in the elite room, a fixed card, the player invincible and still) with one digest line a
## second for 20 s: the four RunState streams, the player, the foes, bits, kills, the card and the
## hand. Same tree, same seed: same lines.
##
##   godot --headless --path . --fixed-fps 60 -s tools/card_hash.gd -- --out=<file.jsonl> 1 2 3
##   godot --headless --path . --fixed-fps 60 -s tools/card_hash.gd -- --compare=<ref.jsonl> 1 2 3
##
## --verbose prints each state line.
## Prints "summary: <n> failures" (compare: lines that differ or are missing). Quits 1 on a failure.
## Under -s the run log and the profile stay off (CardRunLog.on, CardProfile.on): no user:// write.

const CARD := [["auto_fire", 2], ["evolve", 2], ["level_up", 0], ["gold", 1]]
const SECONDS := 20

var _lines: Array[String] = []
var _game: Node


func _initialize() -> void:
	create_timer(900.0, true, false, true).timeout.connect(func() -> void:
		printerr("card_hash: timed out")
		quit(1))
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _run() -> void:
	var out := ""
	var compare := ""
	var seeds: Array[int] = []
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--compare="):
			compare = a.substr(10)
		elif a.is_valid_int():
			seeds.append(int(a))
	if seeds.is_empty():
		seeds = [1, 2, 3]
	var rs: Node = root.get_node("RunState")
	for s in seeds:
		for stage_no in 4:
			var rng := RandomNumberGenerator.new()
			rng.seed = s
			var st: Object = load("res://card/stage_gen.gd").generate(rng, -1, stage_no)
			_emit({"seed": s, "kind": "stage", "stage": stage_no, "h": "%s:%d" % [String(st.call(&"text")).md5_text(), rng.state]})
		await _live(s, rs)
	var failures := 0
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f == null:
			printerr("card_hash: cannot write ", out)
			quit(1)
			return
		for l in _lines:
			f.store_line(l)
		f.close()
		print("card_hash: wrote %d lines to %s" % [_lines.size(), out])
	if compare != "":
		var ref := FileAccess.get_file_as_string(compare).strip_edges().split("\n")
		for i in maxi(ref.size(), _lines.size()):
			var a := ref[i] if i < ref.size() else "<missing>"
			var b := _lines[i] if i < _lines.size() else "<missing>"
			if a != b:
				failures += 1
				if failures <= 5:
					print("card_hash: line %d differs\n  ref %s\n  now %s" % [i + 1, a, b])
	print("summary: %d failures (%d lines)" % [failures, _lines.size()])
	quit(1 if failures > 0 else 0)


func _live(s: int, rs: Node) -> void:
	rs.call(&"clear_pauses")
	rs.call(&"reset", 1)
	var cg: GDScript = load("res://card/card_game.gd")
	cg.set(&"next_seed", s)
	cg.set(&"next_stage_no", 1)
	cg.set(&"next_room", load("res://card/stage_room.gd").get(&"ELITE"))
	cg.set(&"dev_keys_override", 0)
	cg.set(&"force_art", cg.get(&"ART_MIN"))
	_game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	await _wait(3)
	rs.set(&"invincible", true)
	for i in CARD.size():
		_game.card.slot_in(String(CARD[i][0]), i, int(CARD[i][1]))
	for t in SECONDS:
		await _wait(60)
		var st := _state(rs)
		if "--verbose" in OS.get_cmdline_user_args():
			print("[card_hash] seed %d t %d %s" % [s, t + 1, st])
		_emit({"seed": s, "kind": "run", "t": t + 1, "h": st.md5_text()})
	_game.queue_free()
	await _wait(3)
	rs.set(&"invincible", false)
	rs.call(&"clear_pauses")
	cg.set(&"next_room", "")
	cg.set(&"next_stage_no", 0)
	cg.set(&"force_art", Vector2i.ZERO)


func _state(rs: Node) -> String:
	var parts: Array[String] = []
	for k: StringName in [&"director_rng", &"gameplay_rng", &"loot_rng", &"pick_rng"]:
		parts.append(str((rs.get(k) as RandomNumberGenerator).state))
	var p: Node2D = _game.player
	parts.append("%s" % p.global_position.round() if is_instance_valid(p) else "-")
	var foes: Array[String] = []
	for e in get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion() and e is Node2D:
			foes.append("%s@%s" % [e.name, (e as Node2D).global_position.round()])
	foes.sort()
	parts.append(";".join(foes))
	parts.append("bits %d kills %d" % [int(_game.bits), int(_game.kills)])
	var mods: Array[String] = []
	for m in _game.card.slots:
		mods.append("-" if m == null else "%s:%d:%d" % [m.id, m.state, int(m.evolved())])
	parts.append(",".join(mods))
	var guns: Array[String] = []
	for w in _game.loadout().slots:
		guns.append("%s:%d" % [w.def.id, w.rank])
	parts.append(",".join(guns))
	return "|".join(parts)


func _emit(d: Dictionary) -> void:
	_lines.append(JSON.stringify(d))
