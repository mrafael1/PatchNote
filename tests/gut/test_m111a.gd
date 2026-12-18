extends GutTest
## M111a (v21 stages_design.md 2 and 4, owner 2026-12-10 "build stages"): stage 5 is THE NETWORK
## (shown as STAGE 6), reachable by a dev boot only: a 13-room stage on the KERNEL's 5 x 4 map in
## the network's look; its five enemies (ping, botnet, firewall, phisher, lagspike) do what the
## design says; two fight rooms a stage are LAG rooms (the player's ghost 1 s behind; a hit on it
## is a hit on the player after a 0.3 s red flash); enemy shots travel x1.2 there; a normal run
## ended at VSYNC.SYS until M111b (which put the stage in the run, Tuning.card_stages 5, and its
## own elite and boss in place of the stand-ins; test_m111b). Plus the two M110b fixes: the boss's name on a dark plate, VSYNC.SYS's posts
## clear of the minimap.
## Every test here fails on 19dfab3 (no NetworkPlan, NetworkFoes, LagEvent, KitNetwork; stage 5
## was a copy of stage 1 that a boot could not reach; the name had no plate, the right post stood
## under the minimap).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m111a_check/runs.jsonl"

var game: CardGame
var _saved := {}


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	for k: String in _saved:
		Tuning.set(k, _saved[k])
	_saved.clear()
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


## A Tuning value for this test only (put back after it).
func _tune(key: String, value: Variant) -> void:
	if not _saved.has(key):
		_saved[key] = Tuning.get(key)
	Tuning.set(key, value)


func _boot(seed_n := 7, stage_n := 5, room := "") -> void:
	CardGame.next_seed = seed_n
	CardGame.next_stage_no = stage_n
	CardGame.next_room = room
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _foes() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


func _shots() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy_projectile"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


func _baits() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(NetworkBait.GROUP):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


func _clear() -> void:
	for round_n in 3:
		for e in _foes():
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
		for s in _shots():
			s.queue_free()
		await wait_physics_frames(3)


func _kill(e: Node) -> void:
	var h := Component.find(e, Health) as Health
	h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))


func _mid() -> Vector2:
	return StageRoom.floor_rect().get_center()


## One stage 5 enemy at `at` from the room's middle, the player `off` from the middle; the room
## has nothing else.
func _one(id: String, off := Vector2(300, 0), at := Vector2.ZERO) -> Node:
	await _clear()
	game.player.global_position = _mid() + off
	var e := CardFoes.spawn(id, _mid() + at, 5)
	await wait_physics_frames(2)
	assert_not_null(e, "spawned %s" % id)
	return e


func _gen(seed_n: int, stage_n := 5) -> Stage:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	return StageGen.generate(rng, -1, stage_n)


func _php() -> Health:
	return Component.find(game.player, Health) as Health


## The player can be hurt from now on (the room's grace is over).
func _mortal() -> void:
	for i in 200:
		if not RunState.in_grace():
			break
		await wait_physics_frames(1)
	RunState.invincible = false


## Waits until `node`'s `prop` is `value` (at most `frames`).
func _until(node: Object, prop: StringName, value: int, frames := 600) -> void:
	for i in frames:
		if not is_instance_valid(node) or int(node.get(prop)) == value:
			return
		await wait_physics_frames(1)


# --- the stage -------------------------------------------------------------------------------------

func test_stage_5_is_the_network_solvable_and_the_same_from_a_seed() -> void:
	for s in [1, 2, 3, 7, 11, 42]:
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		var st := StageGen.generate(rng, -1, 5)
		assert_eq(st.stage_no, 5)
		assert_eq(st.biome, "network")
		assert_eq(st.rooms.size(), 13, "13 rooms (seed %d)" % s)
		assert_eq(st.rooms.size(), Tuning.card_stage_rooms[4])
		assert_eq(st.grid, StageGen.KERNEL_GRID, "the KERNEL's 5 x 4 map")
		assert_true(st.connected() and st.solvable(), "seed %d can be finished" % s)
		assert_true(st.elite >= 0 and st.fountain >= 0 and st.boss >= 0)
		for r in st.rooms:
			assert_eq(r.stage_no, 5)
		var rng2 := RandomNumberGenerator.new()
		rng2.seed = s
		var again := StageGen.generate(rng2, -1, 5)
		assert_eq(again.text(), st.text(), "the same stage from the same seed (%d)" % s)
		assert_eq(rng2.state, rng.state, "...and the same draws")
		assert_ne(_gen(s + 100).text(), st.text(), "another seed, another stage")
		assert_true(st.gravity_rooms().is_empty(), "no GRAVITY BUG here")


func test_lag_is_in_exactly_two_fight_rooms_never_the_first() -> void:
	for s in range(1, 25):
		var st := _gen(s)
		var ev := st.event_rooms()
		assert_eq(ev.size(), Tuning.card_s5_lag_rooms, "seed %d" % s)
		assert_eq(ev.size(), 2)
		var first := KernelPlan.fights(st)[0]
		for i in ev:
			assert_eq(st.rooms[i].kind, StageRoom.NORMAL, "a fight room")
			assert_eq(st.rooms[i].event, "lag")
			assert_ne(i, first.index, "never the first fight room")
			assert_true(st.rooms[i].text().ends_with(" event=lag"), "in the stage's text (the digest)")
	for r in _gen(7, 4).rooms:
		assert_ne(r.event, "lag", "THE RASTER keeps its tear")


func test_spawn_rules_debuts_and_the_mix() -> void:
	var seen := {}
	var own_n := 0
	var all_n := 0
	for s in range(1, 31):
		var st := _gen(s)
		var fights := KernelPlan.fights(st)
		var debuted: Array[String] = []
		for i in fights.size():
			var r := fights[i]
			var ids: Array[String] = []
			for q: Array in r.spawns:
				ids.append(String(q[0]))
				assert_true(NetworkFoes.has(q[0]) or RasterFoes.has(q[0]) or KernelFoes.has(q[0]) or HeapFoes.has(q[0])
					or String(q[0]) in CardFoes.IDS or q[0] == "racers", "a known id: %s" % q[0])
				assert_ne(String(q[0]), "bot", "a bot is never a room's spawn: its master makes it")
			if i < NetworkPlan.KINDS.size():
				assert_eq(ids.slice(1), ["beetle", "beetle"] as Array[String], "a debut room: the new kind and two beetles")
				assert_true(ids[0] in NetworkPlan.KINDS)
				debuted.append(ids[0])
				continue
			var kinds := {}
			var bodies := 0
			for id in ids:
				kinds[id] = true
				seen[id] = true
				bodies += NetworkPlan.bodies(id)
				all_n += 1
				if id in NetworkPlan.KINDS:
					own_n += 1
			assert_lte(kinds.size(), NetworkPlan.MAX_KINDS, "at most 4 kinds a room")
			assert_lte(ids.count("botnet"), 1, "one botnet")
			assert_lte(ids.count("phisher"), 1, "one phisher")
			for id in NetworkPlan.TWO_EACH:
				assert_lte(ids.count(id), 2, "at most two %s" % id)
			assert_lte(ids.count("deadpx"), 1, "the earlier stages' rules hold")
			assert_lte(bodies, Tuning.card_s5_enemies_max + NetworkPlan.BOTNET - 1, "the cap (a botnet may end a room)")
			assert_gte(bodies, 3)
		debuted.sort()
		var want := NetworkPlan.KINDS.duplicate()
		want.sort()
		assert_eq(debuted, want, "each of the five debuts once (seed %d)" % s)
		assert_eq(st.rooms[st.elite].spawns[0][0], StageRoom.ELITE)
		assert_eq(st.rooms[st.boss].spawns, [["boss", StageRoom.cols / 2, (StageRoom.rows + 1) / 2 - 2]])
	for id in NetworkPlan.KINDS:
		assert_true(seen.has(id), "%s shows up in mixed rooms" % id)
	var raster := false
	var kernel := false
	var heap := false
	for id: String in seen:
		raster = raster or id in RasterPlan.KINDS
		kernel = kernel or id in KernelPlan.KINDS
		heap = heap or id in KernelPlan.HEAP_KINDS
	assert_true(raster and kernel and heap, "RASTER, KERNEL and HEAP kinds stay in the mix")
	var share := float(own_n) / float(all_n)
	assert_between(share, 0.3, 0.6, "about half the mixed rooms' enemies are the stage's own (%.2f)" % share)
	assert_eq(NetworkPlan.bodies("botnet"), 4, "a botnet counts its bots")


func test_a_boot_reaches_stage_5_in_the_normal_run() -> void:
	assert_eq(Tuning.card_stages, 6, "M112b: the run's last stage is THE SOURCE; THE NETWORK is number 5, inside it")
	assert_eq(Tuning.card_stages_built, 6, "M112a: stage 6 (THE SOURCE) is built too, for a dev boot")
	await _boot(7, 5)
	assert_eq(game.stage_no, 5)
	assert_eq(CardGame.shown_stage(game.stage_no), 6, "shown as STAGE 6")
	assert_eq(game.stage.stage_no, 5)
	assert_eq(game.stage.biome, "network")
	assert_eq(game.room_view.biome, "network", "baked in the network's look")
	assert_eq(game.stage.rooms.size(), 13)
	assert_not_null(game.network_marks)
	# M111b: the stage's own elite and boss (the stand-ins are gone).
	var elite := CardFoes.spawn(StageRoom.ELITE, _mid(), 5)
	var boss := CardFoes.spawn("boss", _mid() + Vector2(0, -150), 5)
	await wait_physics_frames(2)
	assert_true(elite is MitmElite, "MAN-IN-THE-MIDDLE is the stage's elite")
	assert_true(boss is DdosBoss, "DDOS.EXE is the stage's boss")


func test_past_the_built_stages_a_boot_stops_at_the_last_one() -> void:
	await _boot(7, 9)
	assert_eq(game.stage_no, Tuning.card_stages_built, "never past the last stage built")
	assert_eq(game.stage_no, 6, "M112a: THE SOURCE")


## M112b: DDOS.EXE is a mid-run boss (Tuning.card_stages 6; test_m112b). With the run cut at THE
## NETWORK, as it was before M112b, its boss still ends it.
func test_a_run_cut_at_stage_5_ends_at_its_boss() -> void:
	_tune("card_stages", 5)
	await _boot(7, 5, "boss")
	await wait_physics_frames(3)
	assert_eq(game.stage.biome, "network")
	assert_true(game.boss is DdosBoss, "DDOS.EXE")
	_kill(game.boss)
	await wait_physics_frames(2)
	assert_true(game.shipped, "the run's last stage: its boss ends the run")
	assert_eq(game.reward, "", "no module offer")


# --- the numbers -----------------------------------------------------------------------------------

func test_enemy_shots_are_a_step_faster_than_the_rasters() -> void:
	assert_eq(CardFoes.shot_speed(5), Tuning.card_shot_speed[5])
	assert_eq(CardFoes.shot_speed(5), 1.2)
	assert_gt(CardFoes.shot_speed(5), CardFoes.shot_speed(4))
	for n in 4:
		assert_eq(CardFoes.shot_speed(n), 1.0, "exactly 1.0 in stage %d" % n)
	await _boot(7, 5)
	await _clear()
	var fast := CardFoes.shoot(_mid(), Vector2.RIGHT, 400.0)
	assert_almost_eq((fast.get(&"velocity") as Vector2).x, 480.0, 0.01, "stage 5: x1.2")
	var ring := NetworkFoe.ring_at(_mid() + Vector2(0, 100), Vector2.LEFT)
	assert_true(ring.has_meta(&"card_ring"), "the stage's shot shape: a hollow ring")
	assert_almost_eq((ring.get(&"velocity") as Vector2).x, -Tuning.network_ring_speed * 1.2, 0.01)
	await wait_physics_frames(2)   # the shots join the world (it frees them): no orphan at exit


func test_stage_5_numbers() -> void:
	assert_eq(Tuning.card_s5_enemies, 2.0)
	assert_eq(Tuning.card_s5_enemies_max, 13)
	assert_eq(Tuning.card_stage_hp[5], 2.05)   # M120: the flatter ramp (2.0 before); M155: 1.75 -> 2.05
	assert_eq(Tuning.card_s5_share, [50, 25, 15] as Array[int])
	assert_eq(Tuning.card_stage_hp.slice(0, 5), [1.0, 1.15, 1.3, 1.5, 1.7] as Array[float], "the earlier stages' ramp (M120: the flatter one; M155)")
	assert_eq(Tuning.card_shot_speed.slice(0, 5), [1.0, 1.0, 1.0, 1.0, 1.1] as Array[float])
	await _boot(7, 5)
	await _clear()
	var b4 := CardFoes.spawn("beetle", _mid() + Vector2(0, 100), 4)
	var b5 := CardFoes.spawn("beetle", _mid() + Vector2(0, -100), 5)
	var f5 := CardFoes.spawn("firewall", _mid() + Vector2(200, 0), 5)
	var o5 := CardFoes.spawn("overheat", _mid() + Vector2(-200, 0), 5)
	var k5 := CardFoes.spawn("jammer", _mid() + Vector2(-200, 150), 5)
	var p5 := CardFoes.spawn("ping", _mid() + Vector2(200, 150), 5)
	var k3 := CardFoes.spawn("jammer", _mid() + Vector2(-300, -150), 3)
	await wait_physics_frames(2)
	var hp := func(e: Node) -> float: return (Component.find(e, Health) as Health).max_hp()
	assert_almost_eq(hp.call(b5), Tuning.chaser_hp * Tuning.card_s5_hp * Tuning.card_hp_all * Tuning.card_stage_hp[5] * Tuning.card_beetle_hp, 0.001)
	assert_gt(hp.call(b5), hp.call(b4), "tougher than in THE RASTER")
	assert_almost_eq(hp.call(f5), Tuning.network_firewall_hp * Tuning.card_hp_all * Tuning.card_stage_hp[5], 0.001)
	assert_almost_eq(hp.call(o5), Tuning.raster_overheat_hp * Tuning.card_s5_hp_raster * Tuning.card_hp_all * Tuning.card_stage_hp[5], 0.001, "a RASTER kind: its own ramp")
	assert_almost_eq(float(hp.call(k5)) / float(hp.call(k3)), Tuning.card_s5_hp_kernel * Tuning.card_stage_hp[5] / Tuning.card_stage_hp[3], 0.001, "a KERNEL kind: its own ramp")
	assert_eq(hp.call(p5), 2.0, "a PING is a shot with 2 HP: no ramp")
	assert_eq(KernelFoe.ktell(1.0), maxf(Tuning.kernel_tell_min, Tuning.kernel_tell * RunState.rules.enemy_pause_mult), "the tell time is the KERNEL's")


func test_bits_are_x2_every_kill_drops_one_more() -> void:
	await _boot(7, 5)
	await _clear()
	for p in get_tree().get_nodes_in_group(&"pickup"):
		p.queue_free()
	await wait_physics_frames(2)
	game.player.global_position = _mid() + Vector2(0, 250)
	game.kills = 0
	for i in 4:
		var b := CardFoes.spawn("beetle", _mid() + Vector2(-300 + i * 200, -150), 5)
		await wait_physics_frames(2)
		_kill(b)
		await wait_physics_frames(2)
	var bits := 0
	for p in get_tree().get_nodes_in_group(&"pickup"):
		if not p.is_queued_for_deletion() and StringName(p.get(&"pickup_kind")) != &"heal":
			bits += 1
	assert_eq(bits, 4 * Tuning.card_bits_per_kill + 4, "4 kills: 4 extra bits")


# --- the enemies -----------------------------------------------------------------------------------

func test_ping_flies_three_bounces_out_and_the_same_path_back() -> void:
	_tune("network_ping_fly", 1800.0)
	await _boot(7, 5)
	var p := await _one("ping", Vector2(250, 120), Vector2(-250, -60))
	var body := p as Node2D
	var start := body.global_position
	assert_eq((Component.find(p, Health) as Health).max_hp(), 2.0)
	await _until(p, &"fly", 1)
	assert_eq(int(p.get(&"fly")), 1, "it aims first")
	var path: Array = (p.get(&"path") as Array).duplicate()
	assert_eq(path.size(), 1 + Tuning.network_ping_bounces, "where it stands, then 3 wall bounces")
	assert_eq(path[0], start)
	var aim: Vector2 = ((path[1] as Vector2) - (path[0] as Vector2)).normalized()
	assert_gt(aim.dot((game.player.global_position - start).normalized()), 0.99, "the first leg is at the player")
	var floor_r := StageRoom.floor_rect()
	for q: Vector2 in path:
		assert_true(floor_r.has_point(q), "the path stays on the floor")
	for i in range(1, path.size()):
		assert_gt((path[i] as Vector2).distance_to(path[i - 1]), 40.0, "a real leg")
	var marks: Array = p.call(&"network_marks")
	assert_eq(String(marks[0]["kind"]), "echo", "the dashed echo line shows the path")
	assert_eq((marks[0]["points"] as Array).size(), path.size())
	assert_eq((p.call(&"card_tells") as Array).size(), path.size() - 1, "Anticipation gets the legs as lanes")
	assert_eq(body.global_position, start, "it stands while it tells")
	assert_false(bool(p.call(&"lag_hits")))
	await _until(p, &"fly", 2)
	assert_true(bool(p.call(&"lag_hits")), "in flight it is a shot (LAG)")
	assert_eq(int(p.get(&"flights")), 1)
	# It goes through its path's far end, then comes back to where it started.
	var far := 99999.0
	var seen_back := false
	for i in 900:
		await wait_physics_frames(1)
		far = minf(far, body.global_position.distance_to(path[-1]))
		seen_back = seen_back or int(p.get(&"fly")) == 3
		if int(p.get(&"returns")) >= 1:
			break
	assert_lt(far, 40.0, "it reached the third bounce")
	assert_true(seen_back, "then flew back")
	assert_eq(int(p.get(&"returns")), 1)
	assert_lt(body.global_position.distance_to(start), 2.0, "back where it started")
	assert_eq(int(p.get(&"fly")), 0, "it rests")
	assert_true((p.call(&"network_marks") as Array).is_empty(), "no line while it rests")
	# It hurts the player in its way.
	await _mortal()
	var hp0 := _php().hp()
	for i in 600:
		if int(p.get(&"fly")) == 1:
			var pth: Array = p.get(&"path")
			game.player.global_position = ((pth[0] as Vector2) + (pth[1] as Vector2)) / 2.0
		await wait_physics_frames(1)
		if _php().hp() < hp0:
			break
	assert_lt(_php().hp(), hp0, "the ping is the shot: it hits the player on its path")
	RunState.invincible = true
	# Two HP: two plain hits.
	var h := Component.find(p, Health) as Health
	assert_true(h.take(DamageInfo.make(1.0, &"projectile", &"player", body.global_position)))
	assert_false(h.dead)
	h.take(DamageInfo.make(1.0, &"projectile", &"player", body.global_position))
	assert_true(h.dead, "2 HP")


func test_botnet_holds_bots_on_beams_that_hurt_and_they_come_back() -> void:
	_tune("network_botnet_back", 0.6)
	_tune("network_botnet_speed", 0.0)
	_tune("network_bot_speed", 0.0)
	await _boot(7, 5)
	var m := await _one("botnet", Vector2(0, 330), Vector2(0, -150))
	var master := m as Node2D
	await wait_physics_frames(4)
	var want := int(m.call(&"bots_at", master.global_position))
	assert_between(want, 3, 4, "3-4 bots")
	assert_eq(int(m.get(&"want")), want)
	assert_eq(int(m.call(&"alive_bots")), want)
	assert_eq(String(m.get(&"card_look")), "botmaster")
	var bots: Array = (m.get(&"bots") as Array).duplicate()
	for b: Node in bots:
		assert_eq(String(b.get(&"card_look")), "bot")
		assert_true(b.get(&"card_no_bits") and b.get(&"card_plain"), "a bot drops nothing")
		assert_eq((Component.find(b, Health) as Health).max_hp(), Tuning.network_bot_hp)
	var beams: Array = m.call(&"network_marks")
	assert_eq(beams.size(), want, "a link beam to each bot")
	assert_eq(String(beams[0]["kind"]), "beam")
	# A beam hurts the player standing on its line (once the bot is armed).
	var bot0 := bots[0] as Node2D
	bot0.global_position = master.global_position + Vector2(0, 260)
	await _mortal()
	var hp0 := _php().hp()
	for i in 120:
		game.player.global_position = master.global_position + Vector2(0, 130)
		await wait_physics_frames(1)
		if int(m.get(&"beam_hits")) > 0:
			break
	assert_gte(int(m.get(&"beam_hits")), 1, "the link beam hurts")
	assert_lt(_php().hp(), hp0)
	RunState.invincible = true
	game.player.global_position = _mid() + Vector2(0, 330)
	# A dead bot is back network_botnet_back later, on a SPOT shown first; until the master dies.
	_kill(bot0)
	await wait_physics_frames(3)
	assert_eq(int(m.call(&"alive_bots")), want - 1)
	assert_eq((m.get(&"backs") as Array).size(), 1, "it is on its way back")
	var spot_seen := false
	for i in 90:
		await wait_physics_frames(1)
		for mk: Dictionary in m.call(&"heap_marks"):
			spot_seen = spot_seen or String(mk["kind"]) == "spot"
		if int(m.call(&"alive_bots")) == want:
			break
	assert_true(spot_seen, "a red SPOT shows where it comes back")
	assert_eq(int(m.call(&"alive_bots")), want, "the bot is back")
	assert_eq(int(m.get(&"made")), want + 1)
	_kill(m)
	await wait_physics_frames(4)
	for e in _foes():
		assert_ne(String(e.get(&"heap_kind")), "bot", "the net dies with its master")


func test_the_bots_are_the_hunters_they_rush_the_player_on_a_leash() -> void:
	_tune("network_botnet_speed", 0.0)
	await _boot(7, 5)
	var m := await _one("botnet", Vector2(150, 150), Vector2(-150, -100))
	var master := m as Node2D
	await wait_physics_frames(4)
	var bots: Array = (m.get(&"bots") as Array).duplicate()
	var d0 := 99999.0
	for b: Node2D in bots:
		d0 = minf(d0, b.global_position.distance_to(game.player.global_position))
	assert_gt(Tuning.network_bot_speed, Tuning.chaser_speed, "faster than a beetle")
	await wait_seconds(0.8)
	var d1 := 99999.0
	for b: Node2D in bots:
		if is_instance_valid(b):
			d1 = minf(d1, b.global_position.distance_to(game.player.global_position))
	assert_lt(d1, d0 - 100.0, "they come for the player, they do not orbit")
	# The player far away: a bot stops at the end of its beam.
	game.player.global_position = Vector2(StageRoom.floor_rect().end.x - 60.0, StageRoom.floor_rect().end.y - 60.0)
	master.global_position = StageRoom.floor_rect().position + Vector2(120, 120)
	await wait_seconds(2.5)
	assert_gt(master.global_position.distance_to(game.player.global_position), Tuning.network_botnet_leash + 200.0)
	for b in bots:
		if is_instance_valid(b) and not b.is_queued_for_deletion():
			var d := (b as Node2D).global_position.distance_to(master.global_position)
			assert_lt(d, Tuning.network_botnet_leash + 40.0, "never past its leash")
			assert_gt(d, Tuning.network_botnet_leash * 0.6, "but as far toward the player as it lets")


func test_firewall_stops_shots_on_its_front_and_is_open_from_behind() -> void:
	_tune("network_firewall_speed", 0.0)
	await _boot(7, 5)
	var fw := await _one("firewall", Vector2(300, 0), Vector2.ZERO)
	var body := fw as Node2D
	await wait_physics_frames(5)
	var front: Vector2 = fw.get(&"front")
	assert_gt(front.dot(Vector2.RIGHT), 0.95, "its front faces the player")
	var h := Component.find(fw, Health) as Health
	var hp0 := h.hp()
	assert_false(h.take(DamageInfo.make(1.0, &"projectile", &"player", body.global_position + Vector2(45, 0))), "a shot stops on its front")
	assert_eq(int(fw.get(&"stopped")), 1)
	assert_eq(h.hp(), hp0)
	var marks: Array = fw.call(&"network_marks")
	assert_eq(String(marks[0]["kind"]), "front", "the front is drawn")
	assert_eq(String(marks[-1]["kind"]), "spark", "the stopped shot sparks")
	assert_false(h.take(DamageInfo.make(1.0, &"projectile", &"player", body.global_position + Vector2(30, 30))), "from the front's side too")
	assert_true(h.take(DamageInfo.make(1.0, &"projectile", &"player", body.global_position + Vector2(-45, 0))), "it is open from behind")
	var pierce := DamageInfo.make(1.0, &"projectile", &"player", body.global_position + Vector2(45, 0))
	pierce.pierces = true
	assert_true(h.take(pierce), "a piercing shot goes through")
	assert_true(h.take(DamageInfo.make(1.0, &"explosion", &"player", body.global_position + Vector2(45, 0))), "a blast is not a shot")
	assert_eq(int(fw.get(&"stopped")), 2)
	# It turns slower than the player runs: flank it.
	game.player.global_position = _mid() + Vector2(-300, 0)
	await wait_physics_frames(12)
	assert_false(bool(fw.call(&"covers", game.player.global_position)), "the player is behind it for a while")
	assert_true(h.take(DamageInfo.make(1.0, &"projectile", &"player", body.global_position + Vector2(-45, 0))))
	await wait_seconds(180.0 / Tuning.network_firewall_turn + 0.3)
	assert_true(bool(fw.call(&"covers", game.player.global_position)), "then it has turned")
	assert_eq(String(fw.get(&"card_look")), "firewall")


func test_phisher_drops_fakes_that_bite_and_never_move() -> void:
	_tune("network_phisher_every", 0.5)
	_tune("network_phisher_speed", 0.0)
	await _boot(7, 5)
	var ph := await _one("phisher", Vector2(0, 330), Vector2(0, -200))
	for p in get_tree().get_nodes_in_group(&"pickup"):
		p.queue_free()
	await wait_physics_frames(2)
	for i in 300:
		await wait_physics_frames(1)
		if int(ph.get(&"dropped")) >= 1:
			break
	assert_eq(int(ph.get(&"dropped")), 1)
	var baits := _baits()
	assert_eq(baits.size(), 1, "a fake lies on the floor")
	var first := baits[0] as NetworkBait
	assert_eq(first.look, "heart", "a heart first")
	assert_false(first.is_in_group(&"pickup"), "not a pickup: no module, magnet or floor memory touches it")
	assert_eq(get_tree().get_nodes_in_group(&"pickup").size(), 0, "nothing real was dropped")
	assert_gt(KitNetwork.bait("heart").h, KitArt.sprite("heart", 0).h, "it wears a hook stub")
	var at0 := first.global_position
	# The next is a bit; at most network_phisher_max lie about.
	(ph as Node2D).global_position += Vector2(120, 0)
	for i in 300:
		await wait_physics_frames(1)
		if int(ph.get(&"dropped")) >= 2:
			break
	assert_eq((_baits()[-1] as NetworkBait).look, "bit", "then a bit")
	assert_eq(first.global_position, at0, "a fake never bobs, never flies to the player")
	for i in 600:
		(ph as Node2D).global_position = _mid() + Vector2(-300 + (int(ph.get(&"dropped")) % 6) * 100, -200)
		await wait_physics_frames(1)
		if int(ph.get(&"dropped")) >= 5:
			break
	assert_eq(_baits().size(), Tuning.network_phisher_max, "the oldest goes")
	assert_false(is_instance_valid(first) and not first.is_queued_for_deletion())
	assert_eq((ph.call(&"card_tells") as Array).size(), Tuning.network_phisher_max, "Anticipation marks the fakes")
	# A fake bites one heart and is gone.
	_tune("network_phisher_every", 100.0)
	ph.set(&"_left", 100.0)
	ph.set(&"fish", 0)
	await _mortal()
	var hp0 := _php().hp()
	var bait := _baits()[0] as NetworkBait
	game.player.global_position = bait.global_position
	await wait_physics_frames(3)
	assert_eq(_php().hp(), hp0 - Tuning.network_phisher_bite, "it bites 1 heart")
	assert_false(is_instance_valid(bait) and not bait.is_queued_for_deletion(), "and is gone")
	RunState.invincible = true
	game.player.global_position = _mid() + Vector2(0, 330)
	# The fakes go with their phisher.
	assert_gt(_baits().size(), 0)
	_kill(ph)
	await wait_physics_frames(3)
	assert_eq(_baits().size(), 0, "they go with it")


func test_lag_spike_marks_your_ghost_and_five_rings_land_there() -> void:
	_tune("network_lagspike_every", 100.0)
	_tune("network_lagspike_speed", 0.0)
	await _boot(7, 5)
	var ls := await _one("lagspike", Vector2(-200, 250), Vector2(-350, -150))
	# The player walks east; the spike remembers the path.
	var spots: Array[Vector2] = []
	for i in 80:
		game.player.global_position = _mid() + Vector2(-200 + i * 4.0, 250)
		spots.append(game.player.global_position)
		await get_tree().physics_frame   # exactly one tick
	ls.call(&"mark")
	var marks: Array = ls.get(&"marks")
	assert_eq(marks.size(), 1)
	var at: Vector2 = marks[0]["at"]
	var lag_frames := int(Tuning.network_lagspike_lag * 60.0)
	assert_lt(at.distance_to(spots[spots.size() - lag_frames]), 9.0, "the mark is where the player stood 1 s ago")
	assert_gt(at.distance_to(game.player.global_position), 200.0, "not where the player is")
	assert_eq(String((ls.call(&"heap_marks") as Array)[0]["kind"]), "cross", "a crosshair on the floor")
	assert_eq(String((ls.call(&"network_marks") as Array)[0]["kind"]), "ghost", "and the player's ghost on it")
	# 5 rings; the first reaches the mark network_lagspike_land after it was placed.
	var landed_at := -1
	for i in 150:
		await get_tree().physics_frame
		if landed_at < 0:
			for s in _shots():
				if s.has_meta(&"card_ring") and (s as Node2D).global_position.distance_to(at) < 26.0:
					landed_at = i + 1
		if (ls.get(&"marks") as Array).is_empty():
			break
	assert_eq(int(ls.get(&"rings")), Tuning.network_lagspike_rings, "5 rings")
	assert_eq(int(ls.get(&"rings")), 5)
	assert_almost_eq(landed_at / 60.0, Tuning.network_lagspike_land, 0.12, "they land 1.5 s after the mark")
	assert_true((ls.get(&"marks") as Array).is_empty(), "the mark goes once they are through")
	assert_eq(int(ls.get(&"bursts")), 1)
	for s in _shots():
		s.queue_free()
	await wait_physics_frames(2)


func test_no_network_body_is_red_or_gold_and_the_art_is_drawn() -> void:
	var red := {}
	var gold := {}
	for c: Color in KitArt.ramp("red"):
		red[c.to_rgba32()] = true
	for c: Color in KitArt.ramp("gold"):
		gold[c.to_rgba32()] = true
	for look: String in ["ping", "botmaster", "bot", "firewall", "phisher", "lagspike"]:
		assert_eq(KitArt.frames(look), 3, "%s: two moves and the tell" % look)
		for f in 2:
			var b := KitArt.sprite(look, f)
			assert_not_null(b)
			var reds := 0
			var golds := 0
			for y in b.h:
				for x in b.w:
					if gold.has(b.at(x, y).to_rgba32()):
						golds += 1
					if red.has(b.at(x, y).to_rgba32()):
						reds += 1
			assert_eq(golds, 0, "%s frame %d has no gold" % [look, f])
			if look == "phisher":
				assert_lt(reds, 20, "the phisher's only red is the small bait on its hook")
			else:
				assert_eq(reds, 0, "%s frame %d has no red" % [look, f])
		assert_ne(KitArt.sprite(look, 2).img.get_data(), KitArt.sprite(look, 0).img.get_data(), "%s has a tell frame" % look)
	assert_eq(KitArt.frames("pingring"), 2)
	assert_eq(KitArt.sprite("pingring", 0).at(3, 3).a, 0.0, "the ring is hollow")
	var room := KitHeap.room(27, 18, ["n", "e"], [[5, 5, 3, 2]], 3, "network")
	assert_eq(Vector2i(room.w, room.h), Vector2i(27 * 16, 18 * 16))
	var steel := {}
	for c: Color in KitArt.ramp("network"):
		steel[c.to_rgba32()] = true
	var n := 0
	for y in range(40, 260, 7):
		for x in range(24, 400, 5):
			if steel.has(room.at(x, y).to_rgba32()):
				n += 1
	assert_gt(n, 800, "a steel plate floor")
	assert_eq(room.at(100, 4 * 16 + 5), KitArt.ink(), "a cable tray crosses it")
	assert_ne(room.img.get_data(), KitHeap.room(27, 18, ["n", "e"], [[5, 5, 3, 2]], 3, "raster").img.get_data())
	assert_eq(KitHeap.dress(room, 27, 18, ["n", "e"], [[5, 5, 3, 2]], StageGen.cluster("tl"), 3, "normal", true, "network", 2), [] as Array[int])
	assert_gt(KitNetwork.lag_mark(9, 9).count(), 15)
	assert_ne(KitRaster.event_mark("lag", 9, 9).img.get_data(), KitRaster.event_mark("tear", 9, 9).img.get_data())
	assert_ne(KitNetwork.ghost(KitArt.sprite("player", 0), true).img.get_data(), KitNetwork.ghost(KitArt.sprite("player", 0)).img.get_data(), "the ghost goes red")
	var trainer: GDScript = load("res://card/modules/mod_trainer.gd")
	assert_eq(trainer.attack_of("lagspike"), "shot", "the Trainer knows the new kinds' attacks")
	assert_eq(trainer.attack_of("ping"), "lunge")
	assert_eq(trainer.attack_of("bot"), "melee")


func test_network_kinds_are_tallied_and_targetable_as_every_kind() -> void:
	await _boot(7, 5)
	var fw := await _one("firewall", Vector2(0, 330), Vector2(0, -150))
	assert_true(EnemyCommon.targetable(fw))
	assert_eq(CardFoes.look_of(fw), "firewall")
	game.tally.clear()
	_kill(fw)
	await wait_physics_frames(3)
	assert_eq(int(game.tally.get("firewall", 0)), 1, "kills are tallied by look (ROOT's echoes, the run log)")
	var m := await _one("botnet", Vector2(0, 330), Vector2(0, -150))
	await wait_physics_frames(4)
	var bot: Node = (m.get(&"bots") as Array)[0]
	_kill(bot)
	await wait_physics_frames(3)
	assert_false(game.tally.has("bot"), "a bot counts in no tally")
	assert_eq(game.top_kills(3), ["firewall"] as Array[String])


# --- LAG -------------------------------------------------------------------------------------------

func _lag() -> LagEvent:
	var l := LagEvent.new()
	l.game = game
	game.world.add_child(l)
	return l


## The player walks east `frames` physics frames, `step` px each, from where it is. Returns its spots.
func _walk(frames: int, step := 4.0) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in frames:
		game.player.global_position += Vector2(step, 0)
		out.append(game.player.global_position)
		await get_tree().physics_frame   # exactly one tick (GUT's wait_physics_frames(1) is two)
	return out


func test_the_ghost_follows_one_second_behind_on_the_players_path() -> void:
	await _boot(7, 5)
	await _clear()
	game.player.global_position = _mid() + Vector2(-400, 100)
	var l := _lag()
	await _walk(20)
	assert_false(l.out(), "no ghost before a full second of path")
	assert_eq(l.ghost_at(), Vector2.INF)
	var spots := await _walk(80)
	assert_true(l.out())
	assert_eq(LagEvent.keep(), 60, "1 s of physics frames")
	assert_lt(l.ghost_at().distance_to(spots[spots.size() - 60]), 9.0, "where the player was 1 s ago")
	assert_gt(l.ghost_at().distance_to(game.player.global_position), 200.0)
	assert_false(l.merged())
	# Standing still, the ghost comes to the player: nothing hits it there.
	await wait_seconds(1.1)
	assert_lt(l.ghost_at().distance_to(game.player.global_position), 2.0)
	assert_true(l.merged())
	var shot := CardFoes.shoot(l.ghost_at() + Vector2(0, 14), Vector2.DOWN, 1.0)
	await wait_physics_frames(3)
	assert_eq(l.hits, 0, "a shot that would hit both hits once: not through the ghost")
	if is_instance_valid(shot):
		shot.queue_free()
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	await wait_process_frames(3)   # it draws under reduce_flashing too
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	l.queue_free()
	await wait_physics_frames(2)


func test_a_hit_on_the_ghost_flashes_then_is_a_hit_on_the_player() -> void:
	await _boot(7, 5)
	await _clear()
	game.player.global_position = _mid() + Vector2(-500, 100)
	var l := _lag()
	await _walk(70)
	await _mortal()
	var hp0 := _php().hp()
	var shot := CardFoes.shoot(l.ghost_at() + Vector2(8, 0), Vector2.UP, 1.0)
	await _walk(3)
	assert_eq(l.hits, 1, "the shot hit the ghost")
	assert_eq(l.state, LagEvent.Lag.FLASH, "it flashes red first")
	assert_false(is_instance_valid(shot) and not shot.is_queued_for_deletion(), "the shot is used up")
	await _walk(int(Tuning.network_lag_flash * 60.0) - 8)
	assert_eq(_php().hp(), hp0, "0.3 s to react: no hurt yet")
	assert_eq(l.state, LagEvent.Lag.FLASH)
	await _walk(10)
	assert_eq(_php().hp(), hp0 - 1.0, "then it is a hit on the player")
	assert_eq(l.landed, 1)
	assert_eq(l.state, LagEvent.Lag.CALM)
	# Nothing hits the ghost right after.
	var again := CardFoes.shoot(l.ghost_at() + Vector2(8, 0), Vector2.UP, 1.0)
	await _walk(3)
	assert_eq(l.hits, 1, "safe for a moment")
	if is_instance_valid(again):
		again.queue_free()
	RunState.invincible = true
	l.queue_free()
	await wait_physics_frames(2)


func test_a_dash_at_the_flashs_end_lets_the_hit_pass() -> void:
	await _boot(7, 5)
	await _clear()
	game.player.global_position = _mid() + Vector2(-500, 100)
	var l := _lag()
	await _walk(70)
	await _mortal()
	var hp0 := _php().hp()
	CardFoes.shoot(l.ghost_at() + Vector2(8, 0), Vector2.UP, 1.0)
	await _walk(3)
	assert_eq(l.state, LagEvent.Lag.FLASH)
	_php().grant_invulnerability(0.6)   # what a dash gives
	await _walk(30)
	assert_eq(l.state, LagEvent.Lag.CALM)
	assert_eq(_php().hp(), hp0, "the hit passed")
	assert_eq(l.landed, 0)
	RunState.invincible = true
	l.queue_free()
	await wait_physics_frames(2)


func test_a_lunge_through_the_ghost_hits_it_a_walk_does_not() -> void:
	_tune("network_firewall_speed", 0.0)
	await _boot(7, 5)
	await _clear()
	game.player.global_position = _mid() + Vector2(-500, 100)
	var l := _lag()
	var e := CardFoes.spawn("firewall", _mid() + Vector2(0, -250), 5) as Node2D
	await _walk(70)
	for i in 10:
		e.global_position = l.ghost_at()
		await _walk(1)
	assert_eq(l.hits, 0, "a walking enemy's touch on the ghost is nothing")
	(Component.find(e, Mover) as Mover).dash(Vector2(1, 0), 0.5)
	for i in 4:
		e.global_position = l.ghost_at()
		await _walk(1)
	assert_eq(l.hits, 1, "a lunge through it is a hit")
	l.queue_free()
	await wait_physics_frames(2)


func test_a_lag_room_starts_the_event_and_the_clear_ends_it() -> void:
	await _boot(7, 5)
	assert_null(game.stage_event, "the start room has none")
	var ev := game.stage.event_rooms()
	assert_eq(ev.size(), 2)
	var r := game.stage.rooms[ev[0]]
	game.enter_room(r.index, String(r.doors.keys()[0]))
	await wait_physics_frames(3)
	assert_true(game.stage_event is LagEvent, "the fight room lags")
	assert_null(game.gravity_bug)
	assert_true(game.lag_said, "Blob speaks of the first one")
	var l := game.stage_event as LagEvent
	await wait_seconds(1.1)
	assert_true(l.out(), "the ghost is out")
	await _clear()
	await wait_physics_frames(3)
	assert_true(r.cleared)
	assert_null(game.stage_event, "it ends with the fight")
	assert_false(is_instance_valid(l) and not l.is_queued_for_deletion())
	game.enter_room(r.index, String(r.doors.keys()[0]))
	await wait_physics_frames(2)
	assert_null(game.stage_event, "a cleared room is calm")


func test_lag_is_marked_on_the_minimap_and_the_door_plate() -> void:
	await _boot(7, 5)
	var ev := game.stage.event_rooms()
	var r := game.stage.rooms[ev[0]]
	var before: StageRoom = null
	var out_side := ""
	for q in game.stage.rooms:
		for d: String in q.doors:
			if int(q.doors[d]) == r.index and q.kind != StageRoom.BOSS:
				before = q
				out_side = d
	assert_not_null(before)
	game.enter_room(before.index, "")
	game.room_view.signs = game.stage
	await wait_physics_frames(2)
	assert_eq(String(game.room_view.sign_of(out_side)["event"]), "lag", "the door plate says it")
	r.cleared = true
	assert_eq(String(game.room_view.sign_of(out_side)["event"]), "", "not once its fight is over")
	r.cleared = false
	var cells: Array = []
	var kinds: Array = []
	var seen: Array = []
	for q in game.stage.rooms:
		cells.append(q.cell)
		kinds.append(q.kind)
		seen.append(q.index)
	var plain := KitProps.minimap(5, 4, cells, kinds, game.stage.links, before.index, [], 5, seen)
	var marked := KitProps.minimap(5, 4, cells, kinds, game.stage.links, before.index, [], 5, seen, [], false, false, [], {r.index: "lag"})
	var torn := KitProps.minimap(5, 4, cells, kinds, game.stage.links, before.index, [], 5, seen, [], false, false, [], {r.index: "tear"})
	assert_ne(marked.img.get_data(), plain.img.get_data(), "the minimap cell wears the mark")
	assert_ne(marked.img.get_data(), torn.img.get_data(), "its own mark, not the tear's")
	assert_ne(KitRaster.event_plate("lag").img.get_data(), KitRaster.event_plate("tear").img.get_data())
	var at := KitProps.minimap_cell(r.cell)
	var red := KitArt.c("red", 3)
	var found := false
	for y in range(at.y, at.y + KitProps.MAP_CH):
		for x in range(at.x, at.x + KitProps.MAP_CW):
			if marked.at(x, y) == red:
				found = true
	assert_true(found, "in the tell's red")


# --- the two M110b fixes ---------------------------------------------------------------------------

func test_the_boss_name_stands_on_a_dark_plate() -> void:
	for sn in [1, 2, 3, 4]:
		var t := KitArt.text_buf(KitStage.boss_title(sn), KitArt.c("bone", 4)).outlined(KitArt.ink())
		var b := KitStage.boss_name(sn)
		assert_eq(b.w, t.w + 2 * KitStage.NAME_PAD, "a plate wider than the text (stage %d)" % sn)
		assert_gt(b.count(), b.w * b.h - 3, "every cell is filled: no wall shows through")
		assert_eq(b.at(1, 1), KitArt.ink(), "dark beside the letters")
		var bone := 0
		for y in b.h:
			for x in b.w:
				if b.at(x, y) == KitArt.c("bone", 4):
					bone += 1
		assert_gt(bone, 20, "the name is on it")


func test_vsyncs_posts_stand_clear_of_the_minimap() -> void:
	await _boot(7, 4, "boss")
	await wait_physics_frames(3)
	var map_left := game.hud.map_rect().position.x * CardGame.WORLD_PX   # the HUD's left is the room's
	var half := KitArt.size("vsync").x * CardGame.WORLD_PX / 2.0
	for share: float in VsyncBoss.POSTS:
		var x := VsyncBoss.point_at(share).x
		assert_lt(x + half, map_left, "the copy on post %.2f is not under the minimap" % share)
		assert_gt(x - half, StageRoom.floor_rect().position.x, "nor in the west wall")
	assert_gt(absf(VsyncBoss.point_at(VsyncBoss.POSTS[0]).x - VsyncBoss.point_at(VsyncBoss.POSTS[1]).x), 300.0, "still two posts apart")
