extends GutTest
## M79c (owner playtest 2026-12-04 on DEFRAG): "the boss leaves the room and never comes back" and
## "its movement is not smooth, it looks like a slow effect / lag". A long seeded DEFRAG fight in
## the real boss room (every phase, every attack, the player moved round the corners so the bite
## aims at the walls): the head and every block stay on the floor, every part on screen moves
## every frame while it is meant to move, and no part jumps. Stage 1's VIRUS is held to the same
## room bounds. Every DEFRAG test here fails on 89d283a (M79b).

const TEST_LOG := "user://m79_check/runs.jsonl"
const HEAD_PAD := 40.0                 ## the head's centre stays this far inside the floor (half 48)
const BLOCK_PAD := 24.0                ## a block's centre (half 30)
const JUMP := 40.0                     ## world px in one watched frame: more is a teleport
const STALL := 4                       ## frames in a row without a move while it is meant to move
const MOVING: Array[int] = [DefragBoss.Act.CRAWL, DefragBoss.Act.VOLLEY, DefragBoss.Act.BITE,
	DefragBoss.Act.SWEEP, DefragBoss.Act.WORMS]

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


## Into the stage's boss room (the owner's `-- --stage=2 --room=boss`).
func _boot(stage_n: int) -> void:
	CardGame.next_seed = 7
	CardGame.next_stage_no = stage_n
	CardGame.next_room = "boss"
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(6)
	RunState.invincible = true


func _boss() -> Node2D:
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e.get(&"card_boss") == true and not e.is_queued_for_deletion():
			return e as Node2D
	return null


## The player hops round the room (corners, edges, the middle) so the bite and the aim sweep every
## wall. A fixed list: no draw.
func _player_spot(frame: int) -> Vector2:
	var fr := StageRoom.floor_rect().grow(-60.0)
	var spots: Array[Vector2] = [fr.position, fr.end, Vector2(fr.end.x, fr.position.y), Vector2(fr.position.x, fr.end.y),
		fr.get_center(), Vector2(fr.get_center().x, fr.position.y), Vector2(fr.position.x, fr.get_center().y)]
	return spots[(frame / 100) % spots.size()]


func _parts(d: DefragBoss) -> Array[Node2D]:
	var out: Array[Node2D] = []
	if d.phase != 3 and not (d.in_pile and not d.peeking):
		out.append(d)
	for b in d.blocks:
		if is_instance_valid(b) and not b.is_queued_for_deletion():
			out.append(b as Node2D)
	return out


## Watches DEFRAG for `frames` physics frames and fills `st`.
func _watch(d: DefragBoss, frames: int, st: Dictionary) -> void:
	var fr := StageRoom.floor_rect()
	var last := {}
	for f in frames:
		game.player.global_position = _player_spot(int(st["frame"]))
		st["frame"] = int(st["frame"]) + 1
		await wait_physics_frames(1)
		if not is_instance_valid(d) or d.health.dead:
			return
		var acts: Dictionary = st["acts"]
		acts[d.act] = true
		var shown := _parts(d)
		if not d in shown:
			last.erase(d.get_instance_id())   # hidden in the pile: it shows again where the pile is
		for n in shown:
			var pad := HEAD_PAD if n == d else BLOCK_PAD
			var p := n.global_position
			if not fr.grow(-pad).has_point(p):
				st["out"] = int(st["out"]) + 1
				if String(st["first_out"]) == "":
					st["first_out"] = "%s %s phase %d act %s at %s (floor %s)" % [
						"head" if n == d else "block", n.name, d.phase, DefragBoss.Act.keys()[d.act], p, fr]
				st["worst_out"] = maxf(float(st["worst_out"]), _outside(p, fr.grow(-pad)))
			var id := n.get_instance_id()
			if last.has(id):
				var moved := p.distance_to(last[id])
				if moved > JUMP:
					st["jumps"] = int(st["jumps"]) + 1
					st["max_jump"] = maxf(float(st["max_jump"]), moved)
					if String(st["first_jump"]) == "":
						st["first_jump"] = "%s phase %d act %s: %.1f px" % [n.name, d.phase, DefragBoss.Act.keys()[d.act], moved]
				var still: Dictionary = st["still"]
				if int(d.act) in MOVING and int(last.get("act", -1)) == int(d.act):
					st["moving_frames"] = int(st["moving_frames"]) + 1
					if moved < 0.05:
						st["still_frames"] = int(st["still_frames"]) + 1
						still[id] = int(still.get(id, 0)) + 1
						if int(still[id]) == STALL:
							st["frozen"] = int(st["frozen"]) + 1
							if String(st["first_frozen"]) == "":
								st["first_frozen"] = "%s phase %d act %s" % [n.name, d.phase, DefragBoss.Act.keys()[d.act]]
					else:
						still[id] = 0
				else:
					still[id] = 0
			last[id] = p
		last["act"] = int(d.act)


func _outside(p: Vector2, r: Rect2) -> float:
	var c := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
	return p.distance_to(c)


func _stats() -> Dictionary:
	return {"frame": 0, "acts": {}, "out": 0, "first_out": "", "worst_out": 0.0, "jumps": 0, "max_jump": 0.0,
		"first_jump": "", "moving_frames": 0, "still_frames": 0, "still": {}, "frozen": 0, "first_frozen": ""}


func _report(what: String, st: Dictionary) -> void:
	gut.p("%s: out %d (first: %s, worst %.0f px), jumps %d (max %.1f, first: %s), still %d of %d moving part-frames, stalls of %d+ frames %d (first: %s)" % [
		what, st["out"], st["first_out"], st["worst_out"], st["jumps"], st["max_jump"], st["first_jump"],
		st["still_frames"], st["moving_frames"], STALL, st["frozen"], st["first_frozen"]])


# --- DEFRAG --------------------------------------------------------------------------------------

func test_defrag_phase_1_crawl_volley_and_bite_stay_in_the_room_and_move_smoothly() -> void:
	await _boot(2)
	var d := _boss() as DefragBoss
	assert_not_null(d, "DEFRAG in the boss room")
	var st := _stats()
	await _watch(d, 2400, st)   # 40 s of phase 1: several bites at every wall
	_report("phase 1", st)
	assert_eq(d.phase, 1)
	assert_gte(d.attacks_done.count(DefragBoss.BITE), 4, "it keeps biting (a bite always ends)")
	assert_true(d.attacks_done.has(DefragBoss.VOLLEY))
	assert_eq(int(st["out"]), 0, "head and blocks stay on the floor: " + String(st["first_out"]))
	assert_eq(int(st["jumps"]), 0, "no part jumps: " + String(st["first_jump"]))
	assert_eq(int(st["frozen"]), 0, "while it crawls or bites no part stalls: " + String(st["first_frozen"]))


func test_defrag_phases_2_and_3_stay_in_the_room_and_move_smoothly() -> void:
	await _boot(2)
	var d := _boss() as DefragBoss
	var st := _stats()
	await _watch(d, 300, st)
	d.health.hp_ratio = 0.59
	await _watch(d, 1500, st)   # the shift, gather, bar, sweeps, piles
	assert_eq(d.phase, 2)
	assert_gte(d.sweeps, 2, "it sweeps")
	d.health.hp_ratio = 0.24
	await _watch(d, 1500, st)   # the shift and the worms
	_report("phases 1-3", st)
	assert_eq(d.phase, 3)
	assert_eq(d.worms_alive(), 4)
	assert_true((st["acts"] as Dictionary).has(DefragBoss.Act.SWEEP))
	assert_true((st["acts"] as Dictionary).has(DefragBoss.Act.WORMS))
	assert_eq(int(st["out"]), 0, "head and blocks stay on the floor: " + String(st["first_out"]))
	assert_eq(int(st["jumps"]), 0, "no part jumps: " + String(st["first_jump"]))
	assert_eq(int(st["frozen"]), 0, "while it sweeps or crawls no part stalls: " + String(st["first_frozen"]))


## The body keeps its spacing along its path: block to block never more than
## Tuning.heap_defrag_gap (a bend only shortens the straight line), and about the gap on the
## straight edges of the crawl (M79b's nearest trail point gave 60 to 78).
func test_defrag_blocks_keep_their_spacing() -> void:
	await _boot(2)
	var d := _boss() as DefragBoss
	var longest := 0.0
	var sum := 0.0
	var n := 0
	for f in 1200:
		game.player.global_position = _player_spot(f)
		await wait_physics_frames(1)
		if d.phase != 1 or f < 60:
			continue
		var prev: Node2D = d
		for b in d.blocks:
			var gap := (b as Node2D).global_position.distance_to(prev.global_position)
			longest = maxf(longest, gap)
			if d.act == DefragBoss.Act.CRAWL:
				sum += gap
				n += 1
			prev = b
	gut.p("spacing: longest %.2f px, mean while crawling %.2f px" % [longest, sum / maxf(n, 1)])
	assert_lt(longest, Tuning.heap_defrag_gap + 0.5, "never stretched")
	assert_gt(sum / maxf(n, 1), Tuning.heap_defrag_gap * 0.85, "about the gap")


## The bite's wind-up then its strike: it ends on its lane's end, inside the room.
func test_defrag_bite_ends_on_its_lane_end_inside_the_room() -> void:
	await _boot(2)
	var d := _boss() as DefragBoss
	var fr := StageRoom.floor_rect()
	var bites := 0
	var to := Vector2.ZERO
	var was := -1
	var mid := fr.get_center()
	for f in 2400:
		# The player stands off the head toward its nearest corner: every bite aims slant-wise at
		# two walls, so its reach is clamped (M79b then missed its lane's end and flew off).
		var toward := Vector2(signf(d.global_position.x - mid.x), signf(d.global_position.y - mid.y))
		game.player.global_position = HeapFoe.inside(d.global_position + toward * Vector2(150, 110), 30.0)
		await wait_physics_frames(1)
		if not fr.has_point(d.global_position):
			assert_true(false, "the head left the floor at %s (act %s)" % [d.global_position, DefragBoss.Act.keys()[d.act]])
			break
		if d.act == DefragBoss.Act.BITE and d.lane.size() == 2:
			to = d.lane[1]
		if was == DefragBoss.Act.BITE and d.act != DefragBoss.Act.BITE:
			bites += 1
			assert_lt(d.global_position.distance_to(to), 2.0, "the bite ends where its lane ends")
			assert_true(fr.grow(-HEAD_PAD).has_point(to), "the lane ends on the floor")
		was = d.act
	assert_gte(bites, 4)


# --- the VIRUS (stage 1) -------------------------------------------------------------------------

func test_virus_stays_in_the_room() -> void:
	await _boot(1)
	var v := _boss()
	assert_true(v is CardBoss, "the VIRUS in stage 1's boss room")
	var fr := StageRoom.floor_rect()
	var out := 0
	var max_jump := 0.0
	var last := v.global_position
	for f in 2400:
		game.player.global_position = _player_spot(f)
		if f == 1200:
			(v as CardBoss).health.hp_ratio = 0.45
		await wait_physics_frames(1)
		if not is_instance_valid(v):
			break
		if not fr.grow(-20.0).has_point(v.global_position):
			out += 1
		max_jump = maxf(max_jump, v.global_position.distance_to(last))
		last = v.global_position
	gut.p("VIRUS: out %d, max step %.1f px" % [out, max_jump])
	assert_eq(out, 0, "the VIRUS stays on the floor")
	assert_lt(max_jump, JUMP, "no jump")
