extends GutTest
## M112b (v21 stages_design.md 5 and "Owner review, 2026-12-10"; owner "build stages"): stage 6's
## elite and boss, and the stage in the normal run. THE LINTER enforces one rule at a time on a
## fixed cycle (1.5 s free, 3 s NO STANDING STILL / NO DASH / NO FIRING); a breach is a squiggle
## and a LANE, then a zap; after NO FIRING it takes x2 for 1.5 s; it drops the key card. Stage 6's
## elite room holds it and one elite of an earlier stage that carries no key. THE COMPILER reads
## the card as a build log (a line a module, a plate an overclocked one), LEX (a fan shape a
## glyph), LINK at 65% (a BUILD bar ships waves of 3 by the first module's tag; the gear stalls it
## 3 s), RELEASE at 30% (no adds, two counter-turning rings, a 3-LANE fan, a dash). DDOS.EXE is a
## mid-run boss; the run ends at THE COMPILER; seven pips.
## Every test here fails on 86cad62 (no LinterElite, no CompilerBoss, no CompilerGear;
## Tuning.card_stages was 5 and stage 6's rooms held MAN-IN-THE-MIDDLE and DDOS.EXE as stand-ins).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m112b_check/runs.jsonl"

var game: CardGame
var _saved := {}


class FakeShot:
	extends Node2D
	var faction: StringName = &"player"
	var weapon_id: StringName = &"pistol"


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


func _tune(key: String, value: Variant) -> void:
	if not _saved.has(key):
		_saved[key] = Tuning.get(key)
	Tuning.set(key, value)


func _boot(seed_n := 7, stage_n := 6, room := "") -> void:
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


func _clear() -> void:
	for e in _foes():
		e.queue_free()
	for s in get_tree().get_nodes_in_group(&"enemy_projectile"):
		s.queue_free()
	await wait_physics_frames(3)


func _kill(e: Node) -> void:
	var h := Component.find(e, Health) as Health
	h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))


func _hp(e: Node) -> Health:
	return Component.find(e, Health) as Health


func _mid() -> Vector2:
	return StageRoom.floor_rect().get_center()


func _hit(e: Node2D, amount := 1.0) -> bool:
	return _hp(e).take(DamageInfo.make(amount, &"projectile", &"player", e.global_position + Vector2(0, 60)))


## Runs until `cond` is true; returns the physics ticks it took.
func _until(cond: Callable, frames := 900) -> int:
	var n := 0
	while not bool(cond.call()) and n < frames:
		await get_tree().physics_frame
		n += 1
	return n


## The start room emptied, THE LINTER in its middle (it does not walk), the player `off` from it.
func _linter(off := Vector2(-300, 60)) -> LinterElite:
	_tune("source_linter_speed", 0.0)
	await _boot()
	await _clear()
	game.player.global_position = _mid() + off
	var l := CardFoes.spawn(StageRoom.ELITE, _mid(), 6) as LinterElite
	await wait_physics_frames(2)
	assert_not_null(l, "THE LINTER is stage 6's elite")
	return l


## The player walks a small circle for `frames` ticks (never standing still), or until `cond`.
func _walk(frames: int, cond := Callable()) -> int:
	var c := game.player.global_position
	var n := 0
	while n < frames and not (cond.is_valid() and bool(cond.call())):
		n += 1
		game.player.global_position = c + Vector2.from_angle(n * 0.12) * 50.0
		await get_tree().physics_frame
	return n


## THE COMPILER in a cleared start room (so the card can be set first), past its entrance.
func _compiler(mods: Array = [], wait := true) -> CompilerBoss:
	_tune("source_compiler_line_s", 0.1)
	_tune("source_compiler_log_hold", 0.1)
	await _boot()
	await _clear()
	for m: Array in mods:
		game.card.slot_in(String(m[0]), -1, int(m[1]))
	game.player.global_position = _mid() + Vector2(-350, 250)
	var c := CardFoes.spawn("boss", _mid() + Vector2(0, -96), 6) as CompilerBoss
	await wait_physics_frames(2)
	assert_not_null(c, "THE COMPILER is stage 6's boss")
	if wait:
		await _until(func() -> bool: return c.act != CompilerBoss.Act.ENTER)
	return c


## Phase `n` entered and its shift over.
func _to_phase(c: CompilerBoss, n: int) -> void:
	c.plates = 0
	_hp(c).hp_ratio = (Tuning.source_compiler_phase2 if n == 2 else Tuning.source_compiler_phase3) - 0.02
	await _until(func() -> bool: return c.phase == n and c.act != CompilerBoss.Act.SHIFT, 400)


# --- THE LINTER ------------------------------------------------------------------------------------

func test_the_linter_runs_three_rules_on_a_fixed_cycle() -> void:
	var l := await _linter()
	assert_true(l.card_elite)
	assert_eq(CardFoes.look_of(l), "linter")
	assert_eq(LinterElite.RULES, ["NO STANDING STILL", "NO DASH", "NO FIRING"] as Array[String])
	assert_almost_eq(Tuning.source_linter_rule_s, 3.0, 0.001)
	assert_almost_eq(Tuning.source_linter_free_s, 1.5, 0.001)
	assert_false(l.on, "it starts free")
	for want in [0, 1, 2, 0]:
		assert_eq(l.rule, want, "the next rule shows while it is free")
		var free := await _walk(400, func() -> bool: return l.on)
		assert_almost_eq(free / 60.0, Tuning.source_linter_free_s, 0.1, "1.5 s free")
		assert_eq(l.rule, want)
		var held := await _walk(400, func() -> bool: return not l.on)
		assert_almost_eq(held / 60.0, Tuning.source_linter_rule_s, 0.1, "the rule holds 3 s")
	assert_eq(l.breaches, 0, "a player who walks, never dashes and never fires breaks nothing")
	assert_eq(l.cycles, 4)


func test_standing_still_is_a_squiggle_a_lane_then_a_zap() -> void:
	var l := await _linter()
	await _walk(400, func() -> bool: return l.on)
	assert_eq(l.rule, LinterElite.STILL)
	var n := await _until(func() -> bool: return l.breach == LinterElite.Breach.TELL, 200)
	assert_almost_eq(n / 60.0, Tuning.source_linter_grace + Tuning.source_linter_still_s, 0.12, "after the grace and the still time")
	assert_eq(l.breaches, 1)
	assert_eq(l.why, LinterElite.STILL)
	var marks := l.source_marks()
	assert_eq(marks.size(), 1, "the squiggle")
	assert_almost_eq((marks[0]["at"] as Vector2).x, game.player.global_position.x, 0.5, "under the player")
	assert_gt((marks[0]["at"] as Vector2).y, game.player.global_position.y)
	var lane := l.heap_marks()
	assert_eq(String(lane[0]["kind"]), "lane")
	assert_true(KernelFoe.near_line(game.player.global_position, lane[0]["from"], lane[0]["to"], 2.0), "the LANE runs through the player")
	RunState.invincible = false
	var hp0 := _hp(game.player).hp()
	var tell := await _until(func() -> bool: return l.breach == LinterElite.Breach.ZAP, 200)
	assert_almost_eq(tell / 60.0, l.tell_len(), 0.06, "0.4 s (x kernel_tell, its floor)")
	await _until(func() -> bool: return l.breach == LinterElite.Breach.NONE, 200)
	RunState.invincible = true
	assert_eq(l.zaps, 1)
	assert_eq(l.zap_hits, 1, "the zap lands on a player who stays in the LANE")
	assert_almost_eq(_hp(game.player).hp(), hp0 - 1.0, 0.01, "one heart")


func test_the_lane_locks_before_the_zap_so_a_step_aside_dodges_it() -> void:
	var l := await _linter()
	await _walk(400, func() -> bool: return l.on)
	await _until(func() -> bool: return l.breach == LinterElite.Breach.TELL, 200)
	# It follows the player until the lock...
	game.player.global_position += Vector2(0, 120)
	await wait_physics_frames(2)
	assert_true(KernelFoe.near_line(game.player.global_position, l.lane_from, l.lane_to, 4.0), "the LANE follows")
	await _until(func() -> bool: return l._b_left <= Tuning.source_linter_lock, 100)
	# ...then it is fixed: a step out of it is safe.
	var to := l.lane_to
	game.player.global_position += Vector2(0, 150)
	RunState.invincible = false
	await _until(func() -> bool: return l.breach == LinterElite.Breach.NONE and l.zaps == 1, 200)
	RunState.invincible = true
	assert_eq(l.lane_to, to, "the LANE did not move after the lock")
	assert_eq(l.zap_hits, 0, "the zap missed")


func test_a_dash_or_a_move_module_breaks_no_dash() -> void:
	var l := await _linter()
	await _walk(900, func() -> bool: return l.on and l.rule == LinterElite.DASH)
	assert_eq(l.breaches, 0)
	await _walk(30)   # past the grace
	assert_true(l.biting())
	EventBus.player_dashed.emit()
	await _walk(2)
	assert_eq(l.breaches, 1, "the dash")
	assert_eq(l.why, LinterElite.DASH)
	assert_eq(l.breach, LinterElite.Breach.TELL)
	# What counts as the dash: every move that takes its place or moves like it.
	var m0 := l.moves_now()
	EventBus.player_teleported.emit(Vector2.ZERO, Vector2.ONE)
	EventBus.player_hooked.emit(Vector2.ZERO)
	EventBus.player_hook_missed.emit(Vector2.ZERO, Vector2.ONE)
	assert_eq(l.moves_now(), m0 + 3, "Teleport's blink, Grapple's hook")
	game.card.slot_in("slow_motion")
	game.card.slot_in("transform")
	game.card.slot_in("katana")
	var m1 := l.moves_now()
	game.card.module("slow_motion").set(&"used", int(game.card.module("slow_motion").get(&"used")) + 1)
	game.card.module("transform").set(&"leaps", 1)
	game.card.module("katana").set(&"strike_dashes", 1)
	assert_eq(l.moves_now(), m1 + 3, "Slow motion's hold, Transform's leap, ONE CUT's dash")
	var f0 := l.fires_now()
	game.card.module("katana").set(&"lunges", 3)
	assert_eq(l.moves_now(), m1 + 3, "the slash's own lunge is not the dash")
	assert_eq(l.fires_now(), f0, "and a dash is not a shot")


func test_a_dash_in_the_free_time_or_the_grace_breaks_nothing() -> void:
	var l := await _linter()
	await _walk(900, func() -> bool: return not l.on and l.rule == LinterElite.DASH)
	EventBus.player_dashed.emit()
	await _walk(400, func() -> bool: return l.on)
	EventBus.player_dashed.emit()   # the rule just came in
	await _walk(5)
	assert_false(l.biting())
	await _walk(60)
	assert_eq(l.breaches, 0)


func test_firing_breaks_no_firing_and_allies_do_not() -> void:
	var l := await _linter()
	await _walk(1200, func() -> bool: return l.on and l.rule == LinterElite.FIRE)
	await _walk(30)
	# Not the player's own hand: a shot with no gun behind it (an ally, a parried shot), an enemy's.
	var ally := FakeShot.new()
	ally.weapon_id = &""
	var foe := FakeShot.new()
	foe.faction = &"enemy"
	l._on_fired(ally)
	l._on_fired(foe)
	await _walk(3)
	assert_eq(l.breaches, 0, "allies and enemies fire as they like")
	ally.free()
	foe.free()
	# The held gun, for real.
	var f0 := l.fires_now()
	assert_true(game.loadout().try_fire(Vector2.UP), "the gun fires")
	await _walk(3)
	assert_gt(l.fires_now(), f0, "a gun's shot counts")
	assert_eq(l.breaches, 1)
	assert_eq(l.why, LinterElite.FIRE)
	# A slash and a swipe count too.
	game.card.slot_in("katana")
	game.card.slot_in("transform")
	var f1 := l.fires_now()
	game.card.module("katana").set(&"swings", int(game.card.module("katana").get(&"swings")) + 1)
	game.card.module("transform").set(&"swipes", 1)
	assert_eq(l.fires_now(), f1 + 2)


func test_after_no_firing_it_takes_double_for_a_second_and_a_half() -> void:
	var l := await _linter()
	assert_almost_eq(_hp(l).max_hp(), Tuning.source_linter_hp, 0.01)
	var hp0 := _hp(l).hp()
	_hit(l, 2.0)
	assert_almost_eq(_hp(l).hp(), hp0 - 2.0, 0.01, "a plain hit at any other time")
	await _walk(1200, func() -> bool: return l.on and l.rule == LinterElite.FIRE)
	assert_eq(l.weak_left, 0.0)
	await _walk(400, func() -> bool: return not l.on)
	assert_almost_eq(l.weak_left, Tuning.source_linter_weak_s, 0.05, "the window opens as NO FIRING ends")
	assert_almost_eq(Tuning.source_linter_weak_s, 1.5, 0.001)
	await _walk(2)
	hp0 = _hp(l).hp()
	_hit(l, 2.0)
	assert_almost_eq(_hp(l).hp(), hp0 - 4.0, 0.01, "x2")
	var open := await _walk(400, func() -> bool: return l.weak_left <= 0.0)
	assert_almost_eq(open / 60.0, Tuning.source_linter_weak_s, 0.1)
	await _walk(2)
	hp0 = _hp(l).hp()
	_hit(l, 2.0)
	assert_almost_eq(_hp(l).hp(), hp0 - 2.0, 0.01, "and shuts")
	var plates := l.raster_marks()
	assert_eq(plates.size(), 4, "three rule plates and the rule's icon over the player")


func test_the_rule_is_shown_as_a_plate_and_an_icon_over_the_player() -> void:
	var l := await _linter()
	var marks := l.raster_marks()
	assert_true(String(marks[0]["key"]).begins_with("linter_rule|0|2"), "free: the next rule's plate is outlined")
	assert_true(String(marks[1]["key"]).begins_with("linter_rule|1|1"), "the others are dim")
	assert_true(String(marks[3]["key"]).begins_with("linter_icon|0|0"))
	await _walk(400, func() -> bool: return l.on)
	marks = l.raster_marks()
	assert_true(String(marks[0]["key"]).begins_with("linter_rule|0|0"), "in force: red")
	assert_true(String(marks[3]["key"]).begins_with("linter_icon|0|1"))
	assert_almost_eq((marks[3]["at"] as Vector2).x, game.player.global_position.x, 0.5, "the icon rides over the player")
	for i in 3:
		assert_false(SourceFoe.under_hud(LinterElite.plate_at(i)), "plate %d is under no HUD corner" % i)
		assert_true(StageRoom.floor_rect().has_point(LinterElite.plate_at(i)))
	assert_false(SourceFoe.under_hud(LinterElite.plate_at(2) + Vector2((KitArt.text_width(LinterElite.RULES[2]) + 12) * 1.5, 0)), "the last plate's right end too")
	for r in 3:
		for lit: bool in [false, true]:
			assert_gt(KitSource.rule_icon(r, lit).count(), 100)
	assert_ne(KitSource.rule_icon(0, true).img.get_data(), KitSource.rule_icon(1, true).img.get_data())
	assert_ne(KitSource.rule_icon(1, true).img.get_data(), KitSource.rule_icon(2, true).img.get_data())
	await wait_frames(3)   # everything draws


func test_the_linter_stops_short_of_the_player() -> void:
	_tune("source_linter_speed", 60.0)
	await _boot()
	await _clear()
	game.player.global_position = _mid() + Vector2(-300, 60)
	var l := CardFoes.spawn(StageRoom.ELITE, _mid() + Vector2(200, 0), 6) as LinterElite
	await wait_physics_frames(2)
	l.set_meta(EnemyCommon.SLEEP_META, 0.0)
	var d0 := l.global_position.distance_to(game.player.global_position)
	await _walk(240)
	var d1 := l.global_position.distance_to(_mid() + Vector2(-300, 60))
	assert_lt(d1, d0 - 60.0, "it walks at the player")
	await _walk(600)
	var d2 := l.global_position.distance_to(game.player.global_position)
	assert_between(d2, Tuning.source_linter_keep - 105.0, Tuning.source_linter_keep + 5.0, "and stops a few tiles off: it never covers them")


# --- the elite pair --------------------------------------------------------------------------------

func test_stage_6s_elite_room_holds_the_linter_and_one_earlier_elite() -> void:
	assert_eq(CardFoes.PAIR_ELITES, ["warden", "keylogger", "mitm"] as Array[String])
	assert_false("throttler" in CardFoes.PAIR_ELITES, "THE THROTTLER needs its floor fans: not in this room")
	var seen := {}
	for s in 12:
		var rng := RandomNumberGenerator.new()
		rng.seed = s + 1
		var st := StageGen.generate(rng, -1, 6)
		var ids: Array[String] = []
		for sp: Array in st.rooms[st.elite].spawns:
			ids.append(String(sp[0]))
		assert_eq(ids.count(StageRoom.ELITE), 1, "one LINTER")
		var pairs := ids.filter(func(id: String) -> bool: return id in CardFoes.PAIR_ELITES)
		assert_eq(pairs.size(), 1, "one earlier elite")
		seen[pairs[0]] = true
		var rng2 := RandomNumberGenerator.new()
		rng2.seed = s + 1
		assert_eq(StageGen.generate(rng2, -1, 6).text(), st.text(), "the same seed, the same stage")
	assert_gt(seen.size(), 1, "the stage's stream draws which one")
	for s in 6:
		var rng := RandomNumberGenerator.new()
		rng.seed = s + 1
		var st5 := StageGen.generate(rng, -1, 5)
		for sp: Array in st5.rooms[st5.elite].spawns:
			assert_false(String(sp[0]) in CardFoes.PAIR_ELITES, "no pair before stage 6")


func test_only_the_linter_drops_the_key_and_the_room_clears_when_both_are_dead() -> void:
	await _boot(7, 6, StageRoom.ELITE)
	await wait_physics_frames(4)
	var linter: LinterElite = null
	var pair: Node = null
	for e in _foes():
		if e is LinterElite:
			linter = e
		elif e.has_meta(CardFoes.NO_KEY):
			pair = e
	assert_not_null(linter, "THE LINTER")
	assert_not_null(pair, "and one elite of an earlier stage")
	assert_true(pair.get(&"card_elite") == true)
	assert_true(CardFoes.look_of(pair).begins_with("nokey_"), "its key card is greyed out")
	assert_gt(_hp(pair).max_hp(), 40.0, "its own HP x1.5")
	for e in _foes():
		if e != linter and e != pair:
			e.queue_free()
	await wait_physics_frames(3)
	_kill(pair)
	await wait_physics_frames(4)
	assert_eq(game.key, &"none", "the earlier elite carries no key card")
	assert_eq(game.perch.line, "NO KEY ON THAT ONE.\nTHE LINTER HOLDS IT.")
	assert_false(game.room().cleared, "the room is not clear while THE LINTER stands")
	_kill(linter)
	await wait_physics_frames(6)
	assert_eq(game.key, &"floor", "THE LINTER drops the key card")
	assert_true(game.room().cleared, "both dead: the room is clear")


func test_the_key_still_drops_when_the_linter_falls_first() -> void:
	await _boot(7, 6, StageRoom.ELITE)
	await wait_physics_frames(4)
	var linter: LinterElite = null
	var pair: Node = null
	for e in _foes():
		if e is LinterElite:
			linter = e
		elif e.has_meta(CardFoes.NO_KEY):
			pair = e
		else:
			e.queue_free()
	await wait_physics_frames(3)
	_kill(linter)
	await wait_physics_frames(4)
	assert_eq(game.key, &"floor")
	assert_false(game.room().cleared, "the other elite still stands")
	_kill(pair)
	await wait_physics_frames(6)
	assert_eq(game.key, &"floor", "the key card is where it fell")
	assert_true(game.room().cleared)


func test_a_pair_elites_sprite_has_no_gold() -> void:
	var gold := KitArt.ramp("gold")
	for id: String in ["elite", "keylogger", "mitm"]:
		assert_eq(KitArt.frames("nokey_" + id), 3)
		var b := KitArt.sprite("nokey_" + id, 0)
		var src := KitArt.sprite(id, 0)
		assert_eq(b.count(), src.count(), "the same shape")
		var n := 0
		for y in b.h:
			for x in b.w:
				for g: Color in gold:
					if b.at(x, y).a > 0.0 and b.at(x, y).is_equal_approx(g):
						n += 1
		assert_eq(n, 0, "%s: the key card is grey" % id)


# --- THE COMPILER: the entrance --------------------------------------------------------------------

func test_the_build_log_has_a_line_a_module_then_the_kills() -> void:
	var c := await _compiler([["booster", 0], ["gold", 2], ["level_up", 1]], false)
	assert_eq(KitStage.boss_title(6), "THE COMPILER")
	assert_eq(CardFoes.look_of(c), "compiler")
	assert_true(c.card_boss)
	assert_eq(c.act, CompilerBoss.Act.ENTER)
	assert_eq(c.log_rows.size(), 4, "three modules and the kill count")
	assert_eq(String(c.log_rows[0][0]), "booster.gd")
	assert_eq(String(c.log_rows[0][1]), "OK")
	assert_eq(String(c.log_rows[1][0]), "gold.gd")
	assert_eq(String(c.log_rows[1][1]), "WARN: OC +1", "an overclocked module")
	assert_eq(String(c.log_rows[2][1]), "OK")
	assert_eq(String(c.log_rows[3][0]), "kills: %d" % game.kills)
	assert_eq(c.plates, 1, "one plate an overclocked module")
	assert_false(c.targetable(), "no target while it reads")
	assert_false(_hit(c, 5.0), "nothing lands")
	# One line at a time; the bay of the newest line is framed on the card.
	var bays: Array[int] = []
	var shown := 0
	var n := 0
	while c.act == CompilerBoss.Act.ENTER and n < 300:
		if c.log_shown != shown:
			assert_eq(c.log_shown, shown + 1, "one line at a time")
			shown = c.log_shown
			bays.append(game.offline_veil.build_bay)
		await get_tree().physics_frame
		n += 1
	assert_eq(shown, 4)
	assert_eq(bays, [0, 1, 2, -1] as Array[int], "each module's bay in bay order, none for the kills")
	assert_almost_eq(n / 60.0, c.entrance_s(), 0.1)
	assert_eq(game.offline_veil.build_bay, -1)
	assert_true(c.targetable())
	assert_ne(KitSource.build_log(c.header, c.log_rows, 4).img.get_data(), KitSource.build_log(c.header, c.log_rows, 1).img.get_data(), "a line more, a picture more")


func test_a_plate_soaks_the_hits_first() -> void:
	var c := await _compiler([["gold", 2], ["booster", 2]])
	assert_eq(c.plates, 2)
	assert_almost_eq(_hp(c).max_hp(), Tuning.source_compiler_hp, 0.01)
	_hit(c, Tuning.source_compiler_plate_hp - 1.0)
	assert_eq(c.plates, 2)
	assert_almost_eq(_hp(c).hp_ratio, 1.0, 0.0001, "the HP behind takes nothing")
	_hit(c, 1.0)
	assert_eq(c.plates, 1, "a plate breaks")
	_hit(c, Tuning.source_compiler_plate_hp)
	assert_eq(c.plates, 0)
	assert_eq(c.plates_broken, 2)
	assert_true(_hit(c, 5.0), "then the hits land")
	assert_lt(_hp(c).hp_ratio, 1.0)


func test_an_empty_card_reads_as_the_kills_alone() -> void:
	var c := await _compiler([], false)
	assert_eq(c.log_rows.size(), 1)
	assert_eq(c.plates, 0)
	assert_eq(c.most_used(), {"id": "", "tag": "GUN"})
	assert_eq(c.wave_kinds(), CompilerBoss.FALLBACK)


# --- THE COMPILER: LEX -----------------------------------------------------------------------------

func test_lex_throws_one_fan_shape_a_glyph() -> void:
	var c := await _compiler()
	assert_eq(c.phase, 1)
	assert_almost_eq(c.phase_mark, 0.65, 0.001)
	for i in 3:
		var tell := await _until(func() -> bool: return c.act == CompilerBoss.Act.LEX_TELL, 400)
		assert_lt(tell, 400)
		assert_eq(c.told, CompilerBoss.LEX_ORDER[i])
		assert_true(c.telling())
		var t := await _until(func() -> bool: return c.act != CompilerBoss.Act.LEX_TELL, 200)
		assert_almost_eq(t / 60.0, KernelFoe.ktell(Tuning.source_compiler_tell), 0.06, "every volley is told")
		await _until(func() -> bool: return c.act == CompilerBoss.Act.IDLE, 200)
	assert_eq(c.glyphs_fired[";"], Tuning.source_compiler_semi_bursts * 3, "\";\": three quick aimed fans of three")
	assert_eq(c.glyphs_fired["{"], Tuning.source_compiler_open_n, "\"{\": one wide fan")
	assert_eq(c.glyphs_fired["}"], Tuning.source_compiler_close_n, "\"}\": a full ring")
	assert_eq(c.attacks_done, [CompilerBoss.SEMI, CompilerBoss.OPEN, CompilerBoss.CLOSE] as Array[StringName])
	var chars := {}
	for s in get_tree().get_nodes_in_group(&"enemy_projectile"):
		if s.has_meta(&"card_glyph"):
			chars[String(s.get_meta(&"card_glyph"))] = true
	assert_true(chars.has("}"), "the shots are glyph key-caps")
	assert_eq(c.adds_made, 0)
	assert_null(c.gear, "no belt in phase 1")


# --- THE COMPILER: LINK ----------------------------------------------------------------------------

func test_link_starts_at_65_percent_with_a_belt_and_a_gear() -> void:
	var c := await _compiler()
	_hp(c).hp_ratio = 0.66
	await wait_physics_frames(3)
	assert_eq(c.phase, 1)
	_hp(c).hp_ratio = 0.649
	await wait_physics_frames(2)
	assert_eq(c.phase, 2, "65%")
	assert_eq(c.act, CompilerBoss.Act.SHIFT)
	assert_false(_hit(c, 5.0), "nothing lands while it shifts")
	await _until(func() -> bool: return c.act != CompilerBoss.Act.SHIFT, 300)
	assert_almost_eq(c.phase_mark, 0.30, 0.001)
	assert_true(c.gear is CompilerGear)
	assert_almost_eq((c.gear as Node2D).global_position.distance_to(c.gear_at()), 0.0, 1.0)
	assert_eq(String(c.source_marks()[0]["kind"]), "belt")
	for p in c.belt():
		assert_false(SourceFoe.under_hud(p), "the belt is under no HUD corner")
		assert_true(StageRoom.floor_rect().grow(-20.0).has_point(p))
	for i in Tuning.source_compiler_wave:
		assert_false(SourceFoe.under_hud(c.wave_spot(i)))
	assert_false(SourceFoe.under_hud(c.post))


func test_the_build_bar_ships_a_wave_of_three_at_each_quarter() -> void:
	_tune("source_compiler_build_s", 1.0)
	var c := await _compiler()
	await _to_phase(c, 2)
	assert_eq(c.waves, 0)
	assert_almost_eq(c.next_mark(), 0.25, 0.001)
	var t := await _until(func() -> bool: return c.waves == 1, 300)
	assert_almost_eq(t / 60.0, 1.0, 0.15, "a quarter of the bar")
	assert_eq(c.adds.size(), 3, "a wave of 3")
	assert_almost_eq(c.build, 0.25, 0.01)
	assert_true(c.wave_told() or c.wave_in() > 0.0)
	for a in c.adds:
		assert_true(a is SourceTodo, "an empty card: the fallback kind")
		assert_true(a.get(&"card_no_bits") == true, "what it builds drops nothing")
		assert_true((a as Node2D).global_position.distance_to(c.wave_spot(0)) < 300.0, "at the belt's end")
	await _until(func() -> bool: return c.waves == 2, 300)
	assert_eq(c.alive_adds(), 6)
	# With source_compiler_adds_max standing the bar waits at its mark.
	await wait_seconds(1.5)
	assert_eq(c.waves, 2, "it waits")
	assert_true(c.waiting)
	assert_almost_eq(c.build, 0.75, 0.01)
	_kill(c.adds[0])
	await _until(func() -> bool: return c.waves == 3, 120)
	assert_eq(c.waves, 3, "room again: the wave ships")
	assert_eq(c.attacks_done.count(CompilerBoss.WAVE), 3)


func test_the_wave_is_built_from_the_first_modules_tag() -> void:
	_tune("source_compiler_build_s", 0.5)
	var c := await _compiler([["booster", 0], ["teleport", 0]])
	assert_eq(c.most_used(), {"id": "booster", "tag": "LOOT"}, "the first slotted module in bay order")
	assert_eq(c.wave_kinds(), ["phisher"])
	await _to_phase(c, 2)
	await _until(func() -> bool: return c.waves == 1, 300)
	for a in c.adds:
		assert_eq(String(a.get(&"heap_kind")), "phisher", "LOOT builds phishers")
		assert_eq(String(a.get_meta(&"card_built")), "LOOT")
	for tag: String in ["LOOT", "FORGE", "CONTROL", "TIME", "MOVE", "RISK", "MAP", "CHAOS"]:
		assert_true(CompilerBoss.BY_TAG.has(tag), "a wave for %s" % tag)
		for id: String in CompilerBoss.BY_TAG[tag]:
			assert_true(RasterFoes.has(id) or NetworkFoes.has(id) or SourceFoes.has(id), "%s is a kind of stages 5-7" % id)


func test_a_hit_on_the_lit_gear_stalls_the_bar_three_seconds() -> void:
	_tune("source_compiler_build_s", 8.0)
	var c := await _compiler()
	await _to_phase(c, 2)
	var gear := c.gear as CompilerGear
	assert_true(gear.targetable(), "lit: a target")
	var hp0 := _hp(gear).hp()
	await wait_physics_frames(20)
	var b0 := c.build
	assert_gt(b0, 0.0)
	_hit(gear, 3.0)
	assert_almost_eq(_hp(gear).hp(), hp0, 0.001, "nothing hurts it")
	assert_eq(c.stalls, 1)
	assert_eq(gear.hits, 1)
	assert_almost_eq(c.stalled_left, 3.0, 0.02)
	assert_false(gear.targetable(), "dark: no target")
	await wait_physics_frames(60)
	_hit(gear, 3.0)
	assert_eq(c.stalls, 1, "a hit on the dark gear does nothing")
	assert_almost_eq(c.build, b0, 0.0001, "the bar does not move")
	assert_eq(CardFoes.look_of(gear), "gear_off")
	var texts: Array = c.raster_marks().filter(func(m: Dictionary) -> bool: return String(m["kind"]) == "plate").map(func(m: Dictionary) -> String: return String(m["text"]))
	assert_true("STALLED 2 S" in texts, "the plate counts down: %s" % [texts])
	var t := await _until(func() -> bool: return c.build > b0 + 0.001, 400)
	assert_almost_eq((t + 60) / 60.0, 3.0, 0.1, "3 s")
	assert_false(gear.targetable(), "it spins up again first")
	_hit(gear, 3.0)
	assert_eq(c.stalls, 1)
	await _until(func() -> bool: return c.gear_lit(), 400)
	assert_almost_eq(c.gear_cool, 0.0, 0.001)
	_hit(gear, 3.0)
	assert_eq(c.stalls, 2, "lit again")
	assert_eq(c.waves, 0, "no wave shipped meanwhile")


# --- THE COMPILER: RELEASE -------------------------------------------------------------------------

func test_release_at_30_percent_has_no_adds_no_gear_and_no_wave() -> void:
	_tune("source_compiler_build_s", 0.5)
	var c := await _compiler()
	await _to_phase(c, 2)
	await _until(func() -> bool: return c.waves == 1, 300)
	assert_eq(c.alive_adds(), 3)
	var kills := game.kills
	_hp(c).hp_ratio = 0.31
	await wait_physics_frames(3)
	assert_eq(c.phase, 2)
	_hp(c).hp_ratio = 0.299
	await wait_physics_frames(3)
	assert_eq(c.phase, 3, "30%")
	await _until(func() -> bool: return c.act != CompilerBoss.Act.SHIFT, 300)
	await wait_physics_frames(3)
	assert_eq(_foes().size(), 1, "the gear and everything it built are gone")
	assert_true(_foes()[0] == c)
	assert_eq(game.kills, kills, "they count as no kill")
	assert_eq(CardFoes.look_of(c), "compiler_release", "the clean 1.0 build")
	assert_eq((c.get_node(^"Kit") as KitActor).look, "compiler_release")
	assert_almost_eq(c.global_position.distance_to(CompilerBoss.middle()), 0.0, 1.0, "in the room's middle")
	assert_almost_eq(c.phase_mark, 0.0, 0.001)
	var made := c.adds_made
	await wait_seconds(4.0)
	assert_eq(c.adds_made, made, "no adds in phase 3")
	assert_eq(c.waves, 1)
	for e in _foes():
		assert_true(e == c)
	assert_eq(c.source_marks().filter(func(m: Dictionary) -> bool: return String(m["kind"]) == "belt").size(), 0, "no belt")
	assert_false(RunState.rules.gravity_enabled, "no room bug")


func test_the_two_rings_turn_opposite_ways_and_hurt_once_they_are_in() -> void:
	_tune("source_compiler_idle", 99.0)   # the rings alone: no fan, no dash
	var c := await _compiler()
	await _to_phase(c, 3)
	assert_almost_eq(c.rings_u, 0.0, 0.1, "they come in as outlines")
	var a0 := c.ring_angle[0]
	var a1 := c.ring_angle[1]
	await wait_physics_frames(10)
	var d0 := angle_difference(a0, c.ring_angle[0])
	var d1 := angle_difference(a1, c.ring_angle[1])
	assert_gt(d0, 0.0, "the outer ring turns one way")
	assert_lt(d1, 0.0, "the inner ring the other")
	assert_almost_eq(d0, Tuning.source_compiler_ring_turn * 10.0 / 60.0, 0.01)
	assert_almost_eq(d1, -1.4 * d0, 0.01)
	assert_eq(c.ring_points(0).size(), 20, "28 slots, 2 of every 7 a gap")
	assert_eq(c.ring_points(1).size(), 14)
	for r in 2:
		for p in c.ring_points(r):
			assert_true(StageRoom.floor_rect().has_point(p), "the rings stay on the floor")
	# Outlines do not hurt...
	RunState.invincible = false
	var hp0 := _hp(game.player).hp()
	game.player.global_position = c.ring_points(0)[5]
	await wait_physics_frames(2)
	assert_eq(c.ring_hits, 0, "not while they come in")
	# ...the rings do.
	await _until(func() -> bool: return c.rings_u >= 1.0, 200)
	for i in 30:
		game.player.global_position = c.ring_points(0)[5]
		await get_tree().physics_frame
		if c.ring_hits > 0:
			break
	RunState.invincible = true
	assert_eq(c.ring_hits, 1)
	assert_almost_eq(_hp(game.player).hp(), hp0 - 1.0, 0.01)
	assert_eq(c.source_marks().filter(func(m: Dictionary) -> bool: return String(m["kind"]) == "oval").size(), 2, "their paths on the floor")


func test_release_fires_a_three_lane_fan_then_dashes() -> void:
	var c := await _compiler()
	await _to_phase(c, 3)
	game.player.global_position = CompilerBoss.middle() + Vector2(380, 300)   # outside both rings
	await _until(func() -> bool: return c.act == CompilerBoss.Act.LANE_TELL, 400)
	assert_eq(c.lanes.size(), 3, "three LANEs")
	assert_eq(c.heap_marks().filter(func(m: Dictionary) -> bool: return String(m["kind"]) == "lane").size(), 3)
	assert_true(KernelFoe.near_line(game.player.global_position, c.lanes[1][0], c.lanes[1][1], 3.0), "the middle one through the player")
	var mid: Vector2 = (c.lanes[1][1] as Vector2) - (c.lanes[1][0] as Vector2)
	var side: Vector2 = (c.lanes[0][1] as Vector2) - (c.lanes[0][0] as Vector2)
	assert_almost_eq(absf(mid.angle_to(side)), Tuning.source_compiler_lane_arc, 0.01)
	RunState.invincible = false
	await _until(func() -> bool: return c.act == CompilerBoss.Act.IDLE, 300)
	RunState.invincible = true
	assert_eq(c.lane_hits, 1, "a LANE zaps who stands in it")
	game.player.global_position = CompilerBoss.middle() + Vector2(-420, -250)   # the dash's way is not the mascot's corner
	await _until(func() -> bool: return c.act == CompilerBoss.Act.DASH_TELL, 400)
	assert_eq(c.told, CompilerBoss.DASH_A)
	var to := c.lane_to
	assert_false(SourceFoe.under_hud(to))
	await _until(func() -> bool: return c.act == CompilerBoss.Act.REST, 300)
	assert_almost_eq(c.global_position.distance_to(to), 0.0, 1.0, "it dashes down its LANE")
	assert_eq(c.dashes, 1)
	await _until(func() -> bool: return c.act == CompilerBoss.Act.IDLE, 600)
	assert_almost_eq(c.global_position.distance_to(CompilerBoss.middle()), 0.0, 1.0, "and walks back")
	assert_eq(c.attacks_done.slice(-2), [CompilerBoss.LANE3, CompilerBoss.DASH_A] as Array[StringName])


func test_a_dash_never_ends_under_the_mascot_or_the_minimap() -> void:
	var f := StageRoom.floor_rect()
	for y in range(int(f.position.y) + 10, int(f.end.y), 60):
		for x in range(int(f.position.x) + 10, int(f.end.x), 60):
			var end := CompilerBoss.dash_end(CompilerBoss.middle(), Vector2(x, y))
			assert_false(SourceFoe.under_hud(end), "a dash at (%d, %d) ends at %s" % [x, y, end])
			var roll := DdosBoss.roll_end(DdosBoss.socket(), Vector2(x, y))
			assert_false(SourceFoe.under_hud(roll), "DDOS.EXE's ball at (%d, %d) is stuck at %s" % [x, y, roll])
	assert_true(SourceFoe.under_hud(Vector2(f.position.x + 60.0, f.end.y - 40.0)), "the mascot's corner")
	assert_true(SourceFoe.under_hud(Vector2(f.end.x - 60.0, f.position.y + 40.0)), "the minimap")
	assert_false(SourceFoe.under_hud(f.get_center()))


func test_the_release_build_is_white_and_mint_never_gold() -> void:
	var gold := KitArt.ramp("gold")
	var rel := KitSource.compiler(0, true, false)
	var grey := KitSource.compiler(0, false, false)
	assert_ne(rel.img.get_data(), grey.img.get_data())
	assert_ne(KitSource.compiler(2, false, false).img.get_data(), grey.img.get_data(), "frame 2 is the tell")
	assert_ne(KitSource.compiler(0, true, true).img.get_data(), rel.img.get_data(), "its screen dark at the end")
	var mint := 0
	var white := 0
	for y in rel.h:
		for x in rel.w:
			var col := rel.at(x, y)
			for g: Color in gold:
				assert_false(col.a > 0.0 and col.is_equal_approx(g), "no gold")
			if col.is_equal_approx(KitArt.c("mint", 2)) or col.is_equal_approx(KitArt.c("mint", 4)):
				mint += 1
			if col.is_equal_approx(KitArt.WHITE):
				white += 1
	assert_gt(mint, 100, "mint trim")
	assert_gt(white, 150, "a white case")
	for name: String in ["linter", "compiler", "compiler_release", "compiler_off", "compiler_release_off", "gear", "gear_off"]:
		assert_gt(KitArt.frames(name), 0, name)
		assert_gt(KitArt.sprite(name, 0).count(), 60, name)
	assert_ne(KitSource.linter(0).img.get_data(), KitSource.linter(2).img.get_data(), "the linter's frame 2 is the tell")
	assert_gt(KitSource.build_bar(0.62, false).count(), 500)
	assert_ne(KitSource.build_bar(0.62, false).img.get_data(), KitSource.build_bar(0.62, true).img.get_data(), "stalled: another colour")


func test_the_compiler_hears_targetable_and_end_look() -> void:
	var c := await _compiler()
	assert_true(EnemyCommon.targetable(c))
	assert_eq(c.end_look(), "compiler_off")
	await _to_phase(c, 3)
	assert_eq(c.end_look(), "compiler_release_off")
	assert_eq(c.phase_line(), "THE CLEAN BUILD. V1.0.\nNO BUGS LEFT. JUST IT.")
	assert_eq(c.sound_of(CompilerBoss.DASH_A), "charge")


# --- the run ---------------------------------------------------------------------------------------

func test_ddos_mid_run_gives_its_reward_and_the_armory_leads_to_the_source() -> void:
	assert_eq(Tuning.card_stages, 6, "the run's last stage is THE SOURCE")
	assert_eq(Tuning.card_stages_built, 6)
	await _boot(7, 5, "boss")
	await wait_physics_frames(3)
	assert_true(game.boss is DdosBoss)
	_kill(game.boss)
	await wait_physics_frames(2)
	var gone := game.world.get_node_or_null(^"BossDeath") as BossDeath
	assert_not_null(gone)
	assert_false(gone.eject, "a mid-run boss glitches out: no eject")
	assert_false(game.shipped, "the run does not end at DDOS.EXE any more")
	for e in _foes():
		assert_false(e is DdosNode, "its nodes go with it")
	var i := 0
	while not game.room().cleared and i < 120:
		await get_tree().physics_frame
		i += 1
	await wait_physics_frames(2)
	assert_true(game.perch.line.begins_with("DDOS.EXE IS DOWN.\nTHE BUG IS IN THE SOURCE."), "Blob: %s" % game.perch.line)
	await wait_seconds(2.5)
	assert_eq(game.ended, &"", "the run goes on")
	assert_ne(game.reward, "", "DDOS.EXE gives a module")
	assert_true(game.reward_taken, "it dropped on the floor")
	assert_false(game.core.is_empty(), "and its core")
	assert_true(game.tele_ready(), "the teleporter stands")
	game.open_terminal()
	await wait_physics_frames(2)
	assert_eq(game.perch.line, CardGame.ARMORY_LINES[6], "the mascot's armory line before stage 7")
	assert_eq(game.perch.line, "THIS IS WHERE I AM WRITTEN.\nIT IS REWRITING US.")
	game._on_deployed()
	await wait_physics_frames(3)
	assert_eq(game.stage_no, 6)
	assert_eq(game.stage.biome, "source")
	assert_eq(game.ended, &"")
	assert_eq(game.stage.rooms.size(), 15)


func test_ddos_unplugged_mid_run_also_gives_its_reward() -> void:
	await _boot(7, 5, "boss")
	await wait_physics_frames(3)
	var d := game.boss as DdosBoss
	await _until(func() -> bool: return d.act != DdosBoss.Act.ENTER, 300)
	_hp(d).hp_ratio = Tuning.network_ddos_phase2 - 0.02
	await _until(func() -> bool: return d.phase == 2 and d.act != DdosBoss.Act.SHIFT, 400)
	_hp(d).hp_ratio = Tuning.network_ddos_phase3 - 0.02
	await _until(func() -> bool: return d.phase == 3 and d.act != DdosBoss.Act.SHIFT, 400)
	_kill(d)
	await wait_physics_frames(2)
	var gone := game.world.get_node_or_null(^"BossDeath") as BossDeath
	assert_false(gone.eject)
	await wait_seconds(2.5)
	assert_false(game.shipped)
	assert_ne(game.reward, "")
	assert_false(game.core.is_empty())
	assert_true(StageRoom.floor_rect().has_point(game.core["at"] as Vector2) if game.core.has("at") else true)


func test_the_run_ends_as_v1_at_the_compiler() -> void:
	_tune("source_compiler_line_s", 0.05)
	_tune("source_compiler_log_hold", 0.05)
	await _boot(7, 6, "boss")
	await wait_physics_frames(3)
	var c := game.boss as CompilerBoss
	assert_not_null(c, "THE COMPILER is in stage 6's boss room")
	assert_false(SourceFoe.under_hud(c.global_position))
	await _until(func() -> bool: return c.act != CompilerBoss.Act.ENTER, 300)
	await _to_phase(c, 3)
	_kill(c)
	assert_eq(c.card_look, "compiler_release_off", "its screen goes dark")
	await wait_physics_frames(2)
	var gone := game.world.get_node_or_null(^"BossDeath") as BossDeath
	assert_not_null(gone)
	assert_true(gone.eject, "the last boss ejects")
	assert_true(game.shipped)
	assert_eq(game.perch.line, "PATCHED. ...SHIP IT.")
	assert_eq(game.reward, "", "no module offer")
	assert_true(game.core.is_empty(), "no core")
	assert_eq(game.offline_veil.build_bay, -1)
	for i in int((BossDeath.EJECT_TIME + 0.5) * 60.0):
		if game.ended != &"":
			break
		await wait_frames(1)   # the end pauses the tree: count frames, not seconds
	assert_eq(game.ended, &"clean", "the run ends")
	assert_eq(String(game.end_rows()[0]), "THE COMPILER PATCHED", "the end names the last boss")
	assert_false(CardGame.BOSS_DOWN_LINES.has(6), "the last boss ends the run instead")
	assert_false(CardGame.ARMORY_LINES.has(7))


func test_the_minimap_shows_seven_stage_pips() -> void:
	assert_eq(KitProps.STAGE_PIPS, 7)
	assert_eq(CardGame.shown_stage(Tuning.card_stages), 7, "the run shows 7 stages")
	var gold := KitArt.c("gold", 3)
	for grid: Vector2i in [Vector2i(4, 3), Vector2i(5, 3), Vector2i(5, 4)]:
		var sz := KitProps.minimap_size(grid.x, grid.y)
		var at6 := KitProps.minimap(grid.x, grid.y, [], [], [], -1, [], 6)
		var at5 := KitProps.minimap(grid.x, grid.y, [], [], [], -1, [], 5)
		var seventh := Vector2i(6 + 6 * KitProps.PIP_PITCH + 1, sz.y - 7)
		assert_eq(at6.at(seventh.x, seventh.y).to_html(), gold.to_html(), "stage 7's pip is lit in THE SOURCE")
		assert_ne(at5.at(seventh.x, seventh.y).to_html(), gold.to_html(), "and dark in THE NETWORK")
		var lit := 0
		for i in KitProps.STAGE_PIPS:
			if at6.at(6 + i * KitProps.PIP_PITCH + 1, sz.y - 7).to_html() == gold.to_html():
				lit += 1
		assert_eq(lit, 7, "seven pips")
		assert_lt(5 + KitProps.STAGE_PIPS * KitProps.PIP_PITCH, sz.x - 15, "the pips stop before the key's slot")


func test_ddos_walls_node_stands_clear_of_the_mascots_corner() -> void:
	assert_eq(DdosNode.IDS[2], "wall")
	for i in DdosBoss.POSTS.size():
		assert_false(SourceFoe.under_hud(DdosBoss.post_at(i)), "node %d's post is under no HUD corner" % i)
		assert_false(SourceFoe.under_hud(DdosBoss.post_at(i) + Vector2(0, 60)), "nor its name plate")
		assert_gt(DdosBoss.post_at(i).distance_to(DdosBoss.socket()), 200.0, "off the core")


func test_the_marks_draw_under_reduce_flashing() -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	_tune("source_compiler_build_s", 0.5)
	var c := await _compiler([["gold", 2]], false)
	await wait_frames(3)   # the log and the plate draw without an error
	await _until(func() -> bool: return c.act != CompilerBoss.Act.ENTER)
	await _to_phase(c, 2)
	await _until(func() -> bool: return c.waves == 1, 300)
	await wait_frames(3)
	assert_gt(c.raster_marks().size(), 3, "the bar, the wave on the belt, the tags")
	await _to_phase(c, 3)
	await wait_frames(3)
	assert_eq(c.raster_marks().size(), 35, "34 ring glyphs and the V1.0 plate")
	var keys := {}
	for m in c.raster_marks():
		if m.has("key"):
			keys[String(m["key"])] = true
	assert_eq(keys.size(), 2, "the glyphs do not blink: one frame a ring")
