extends GutTest
## M64 (PLAN v10 0.10.2 "Glitches"): the gravity steps and the inversion with its slow motion as
## accidents between a flow chapter's beats. A glitch is a ScriptedEvent with `glitch` on, cued by
## the campaign's data (s1_map: glitch_gravity; s1_dash: glitch_inverted). The EventPlayer keeps it
## inside 15 seconds, never starts it during an ask, plays three per save at most, and takes
## back everything it changed. S5 and S6 drop their own gravity and flip once the glitch showed them.

const MAP := &"s1_map"
const DASH := &"s1_dash"
const S5 := &"s1_05_wrong"
const S6 := &"s1_06_playground"
const GRAVITY := &"glitch_gravity"
const INVERTED := &"glitch_inverted"
const STUCK := &"glitch_stuck"
const TEST_LOG := "user://m64_test/t.jsonl"
const TEST_SAVE := "user://m64_test/save.json"
const OLD_SAVE := "res://tests/gut/save_m43_owner_shape.json"


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	SaveGame.go_inert()


func after_each() -> void:
	Main.carried_lines.clear()
	Main.clear_start()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	for p in [TEST_LOG, TEST_SAVE]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	RunState.clear_pauses()
	CampaignDB.active = false
	CampaignDB.jumped = false
	SaveGame.go_inert()
	RunState.invincible = false
	RunState.reset(0)
	RunState.world = null
	Engine.time_scale = 1.0
	EventDB.reload()   # the stuck fixture goes
	Skins.use(null)


func _game(id: StringName) -> Main:
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(id))
	Main.next_seed = 7
	var game: Main = load("res://main.tscn").instantiate()
	add_child_autofree(game)
	await wait_physics_frames(1)
	game.session_runner.muted = true   # the script on the goal clock (the pacing: test_genre_show)
	RunState.invincible = true
	return game


func _kill_all() -> void:
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(999.0, &"projectile", &"player"))


## Every exported rule, by name: what "reverts exactly" compares.
func _rules() -> Dictionary:
	var out := {}
	for p: Dictionary in RunState.rules.get_property_list():
		if int(p.usage) & PROPERTY_USAGE_STORAGE and int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			out[p.name] = RunState.rules.get(p.name)
	return out


func _ai_ids() -> Array[String]:
	var out: Array[String] = []
	for m in RunState.ai:
		out.append(String(m.id))
	return out


## Moves the chapter's clock to `at` and waits for a glitch to start.
func _to_glitch(g: Main, at: float) -> bool:
	g.run_loop.goal_clock = at
	for i in 20:
		await wait_physics_frames(1)
		if g.event_player.glitching():
			return true
	return false


## Plays the running glitch to its end. Returns {ticks (physics frames it took), dirs, flipped,
## slowed, asked, held}.
func _watch(g: Main, limit := 1500) -> Dictionary:
	var seen := {"ticks": 0, "dirs": [], "flipped": false, "slowed": false, "asked": false, "held": true}
	var from := Engine.get_physics_frames()
	while g.event_player.glitching() and int(seen.ticks) < limit:
		var r := RunState.rules
		if r.gravity_enabled and not r.gravity_dir in (seen.dirs as Array):
			(seen.dirs as Array).append(r.gravity_dir)
		if is_equal_approx(r.input_rotation_deg, 180.0):
			seen.flipped = true
			if r.time_scale < 1.0:
				seen.slowed = true
		seen.asked = bool(seen.asked) or g.flow_asks.is_open()
		seen.held = bool(seen.held) and g.event_player.clock_held()
		await wait_physics_frames(1)
		seen.ticks = Engine.get_physics_frames() - from
	return seen


func _until_open(g: Main, frames := 900) -> int:
	for f in frames:
		if g.flow_asks.is_open():
			return f
		_kill_all()
		await wait_physics_frames(1)
	return -1


func _stuck_event() -> ScriptedEvent:
	var ev: ScriptedEvent = (load("res://tests/gut/glitch_stuck.gd") as GDScript).new()
	ev.id = STUCK
	ev.glitch = true
	ev.once_per_save = true
	ev.steps = 2
	EventDB.all()   # loaded first, then the fixture joins
	EventDB._by_id[STUCK] = ev
	EventDB._all.append(ev)
	return ev


# --- data ---------------------------------------------------------------------------------------

func test_the_glitches_are_data_the_campaign_cues() -> void:
	var glitches := EventDB.all().filter(func(e: ScriptedEvent) -> bool: return e.glitch)
	assert_eq(glitches.map(func(e: ScriptedEvent) -> StringName: return e.id), [GRAVITY, INVERTED])
	for ev: ScriptedEvent in glitches:
		assert_eq(EventDB.problems(ev), [] as Array[String])
		assert_true(ev.once_per_save, "%s: once per save" % ev.id)
		assert_true(ev.photosensitive, "%s: gentle under reduce flashing" % ev.id)
		assert_true(ev.lines.has(&"fixed"), "%s: the AI fixes it and says so" % ev.id)
	assert_false(EventDB.get_event(&"wrong_variable").glitch, "S5's event is no glitch")
	assert_eq(CampaignDB.glitch_cues(), [[DASH, INVERTED], [MAP, GRAVITY]] as Array[Array], "list order (M64.2: the dash first)")
	assert_between(CampaignDB.glitch_cues().size(), 2, EventPlayer.MAX_GLITCHES, "two or three in the whole campaign")
	assert_eq(EventPlayer.MAX_GLITCHES, 3)
	assert_eq(EventPlayer.GLITCH_SECONDS, 15.0)
	assert_eq(CampaignDB.glitch_problems(), [] as Array[String])
	for id: StringName in [MAP, DASH]:
		var s := CampaignDB.get_session(id)
		assert_true(s.flow, "%s: a flow chapter" % id)
		assert_eq(s.problems(), [] as Array[String])
		var cue: Cue = s.cue_list().filter(func(c: Cue) -> bool: return c.action == &"event")[0]
		assert_eq(cue.when, &"at", "on the script, before the chapter's ask")
		# Two chasers come half a second before it (something to dodge), and only with it.
		var before: Cue = s.cue_list()[s.cue_list().find(cue) - 1]
		assert_eq([before.action, before.archetype, before.count, before.value], [&"spawn", &"chaser", 2, cue.value - 0.5])
		assert_string_contains(before.cond, "!seen:%s" % cue.target)
	# Nothing exists by default: no other session cues a glitch.
	for s in CampaignDB.campaign.sessions:
		if not s.id in [MAP, DASH]:
			assert_eq(s.glitch_ids(), [] as Array[StringName], String(s.id))


func test_a_campaign_cues_three_glitches_at_most_each_once() -> void:
	var many := CampaignDB.get_session(MAP).duplicate() as SessionDef
	many.cues = PackedStringArray(["at 1: event glitch_gravity", "at 2: event glitch_inverted",
			"at 3: event glitch_gravity", "at 4: event glitch_inverted"])
	var c := CampaignDef.new()
	c.sessions = [many] as Array[SessionDef]
	var text := "\n".join(CampaignDB.glitch_problems(c))
	assert_string_contains(text, "4 glitches are cued (3 at most)")
	assert_string_contains(text, "glitch glitch_gravity is cued twice")
	var three := CampaignDB.get_session(MAP).duplicate() as SessionDef
	three.cues = PackedStringArray(["at 1: event glitch_gravity", "at 2: event glitch_inverted"])
	c.sessions = [three] as Array[SessionDef]
	assert_eq(CampaignDB.glitch_problems(c), [] as Array[String])
	# A glitch belongs to a flow chapter's script: never a kills cue, never an old session.
	var on_kills := CampaignDB.get_session(MAP).duplicate() as SessionDef
	on_kills.cues = PackedStringArray(["kills 2: event glitch_gravity"])
	assert_string_contains("\n".join(on_kills.problems()), "a glitch plays in a flow chapter, on an `at` cue")
	var old := CampaignDB.get_session(S5).duplicate() as SessionDef
	old.cues = PackedStringArray(["at 20: event glitch_gravity"])
	assert_string_contains("\n".join(old.problems()), "a glitch plays in a flow chapter, on an `at` cue")
	var typo := CampaignDB.get_session(MAP).duplicate() as SessionDef
	typo.cues = PackedStringArray(["!seen:no_such_event at 10: event glitch_gravity"])
	assert_string_contains("\n".join(typo.problems()), "unknown event no_such_event")
	var loose := ScriptedEvent.new()
	loose.glitch = true
	loose.once_per_save = false
	assert_string_contains("\n".join(EventDB.problems(loose)), "a glitch plays once per save")


func test_the_seen_condition() -> void:
	var l := Line.parse("stopped&!seen:glitch_gravity happy: x")
	assert_eq(l.problem, "")
	assert_true(l.passes({"outcome": &"stopped", "seen": []}))
	assert_false(l.passes({"outcome": &"stopped", "seen": ["glitch_gravity"]}))
	assert_false(l.passes({"outcome": &"stopped"}), "no key: it fails")
	var c := Cue.parse("!seen:glitch_gravity at 20: event wrong_variable")
	assert_eq([c.problem, c.cond, c.when, c.target], ["", "!seen:glitch_gravity", &"at", &"wrong_variable"])
	assert_false((CampaignDB.line_context(CampaignDB.get_session(S5)).seen as Array).has("glitch_gravity"))
	SaveGame.mark_event_seen(GRAVITY)
	assert_true((CampaignDB.line_context(CampaignDB.get_session(S5)).seen as Array).has("glitch_gravity"))


# --- the two glitches ---------------------------------------------------------------------------

func test_the_gravity_glitch_plays_between_beats_and_reverts_exactly() -> void:
	var g := await _game(MAP)
	var rules := _rules()
	var ai := _ai_ids()
	assert_gt(rules.size(), 20, "every rule is compared")
	assert_true(await _to_glitch(g, 10.0), "the glitch starts on the script's cue")
	assert_gte(RunLoop.enemies_left(), 2, "with something to dodge")
	assert_true(SaveGame.event_seen(GRAVITY), "seen when it starts")
	assert_false(g.flow_asks.is_open())
	var seen := await _watch(g)
	assert_eq(seen.dirs, [Vector2.LEFT, Vector2.DOWN, Vector2.UP], "the three gravity steps (up last: clear of the cards)")
	assert_false(seen.asked, "no ask while it plays")
	assert_true(seen.held, "the chapter's clock is held: the script picks up where it was")
	var rec: Dictionary = g.event_player.played[0]
	assert_eq([rec.id, rec.completed, rec.aborted, rec.capped, rec.steps_done], ["glitch_gravity", true, false, false, 5])
	assert_lte(float(rec.lasted), EventPlayer.GLITCH_SECONDS, "15 s at most")
	assert_gt(float(rec.lasted), 8.0, "long enough to play with")
	assert_almost_eq(float(rec.lasted), int(seen.ticks) / 60.0, 0.1, "counted in ticks: the seconds lived")
	assert_almost_eq(float(rec.lasted), 13.8, 0.05)
	# The AI reacts and fixes it.
	assert_eq(g.event_player.said, ["hm. the levels. let me think.", "that's... not a level.", "wrong file! hold on—",
			"no. no no no.", "fixed. gravity's off again. you saw nothing."] as Array[String])
	# It reverts exactly.
	await wait_physics_frames(2)
	assert_eq(_rules(), rules, "every rule is back")
	assert_eq(_ai_ids(), ai, "nothing of it stays in the AI layer")
	assert_eq(g.rule_book.live_ids(), [] as Array[StringName])
	assert_false(g.rule_book.busy())
	assert_false(g.event_player.clock_held())
	assert_false(g.run_loop.clock_held())
	assert_false(g.run_loop.goal_held())
	assert_false(g.reactions.held())
	assert_almost_eq(Engine.time_scale, 1.0, 0.0001)
	# Then the chapter goes on: its ask opens on the empty arena, once the fix was said.
	assert_true(g.event_player.settling(), "the fix line is given its time")
	_kill_all()
	for f in 60:
		await wait_physics_frames(1)
		assert_false(g.flow_asks.is_open(), "no ask over the fix line")
	assert_gte(await _until_open(g), 0, "the layout ask comes after the fix")
	assert_false(g.event_player.settling())
	assert_eq(g.flow_asks.fork.id, &"fork_layout")


func test_the_inversion_glitch_slows_time_and_reverts_exactly() -> void:
	var g := await _game(DASH)
	var rules := _rules()
	var ai := _ai_ids()
	assert_true(await _to_glitch(g, 24.0))
	var seen := await _watch(g)
	assert_true(seen.flipped, "the controls flip")
	assert_true(seen.slowed, "and time slows with them")
	assert_eq(seen.dirs, [], "no gravity in this one")
	assert_false(seen.asked, "no ask while it plays")
	var rec: Dictionary = g.event_player.played[0]
	assert_eq([rec.id, rec.completed, rec.capped, rec.steps_done], ["glitch_inverted", true, false, 4])
	assert_lte(float(rec.lasted), EventPlayer.GLITCH_SECONDS, "15 s at most")
	assert_almost_eq(float(rec.lasted), int(seen.ticks) / 60.0, 0.1, "ticks, whatever the time scale: the seconds lived")
	assert_almost_eq(float(rec.lasted), 9.2, 0.05)
	assert_lt(float(rec.end) - float(rec.start), 7.0, "game time ran slow under it")
	assert_eq(g.event_player.said.back(), "there. full speed, keys the right way. sorry.")
	await wait_physics_frames(2)
	assert_eq(_rules(), rules, "every rule is back")
	assert_eq(_ai_ids(), ai)
	assert_eq(g.rule_book.live_ids(), [] as Array[StringName])
	assert_almost_eq(Engine.time_scale, 1.0, 0.0001, "full speed again")
	assert_null(g.rule_book.hint_of(&"edit_inverted"), "the flip's arrows are gone")
	assert_false(g.event_player.clock_held())
	assert_false(g.run_loop.goal_held())
	assert_gte(await _until_open(g), 0, "the dash ask comes after the fix")
	assert_eq(g.flow_asks.fork.id, &"fork_dash")


func test_a_seen_glitch_never_plays_again() -> void:
	SaveGame.mark_event_seen(GRAVITY)
	var g := await _game(MAP)
	assert_false(await _to_glitch(g, 10.0), "Continue or a second visit: the cue does nothing")
	assert_false(RunState.rules.gravity_enabled)
	assert_true(bool(g.event_player.played[0].skipped))
	assert_gte(await _until_open(g), 0, "the chapter plays on")


# --- the rules ----------------------------------------------------------------------------------

func test_a_glitch_never_starts_during_an_ask_and_the_next_ask_waits_for_it() -> void:
	var g := await _game(DASH)
	g.session_runner.drop_cues(&"event")
	g.run_loop.goal_clock = 60.0
	assert_gte(await _until_open(g), 0)
	assert_eq(g.flow_asks.fork.id, &"fork_dash")
	# Played by hand, even forced: refused while the cards are up, and nothing is spent.
	assert_false(g.event_player.play(INVERTED, &"cue"), "refused during an ask")
	assert_false(g.event_player.play(INVERTED, &"console", true), "forced too")
	assert_false(SaveGame.event_seen(INVERTED), "not spent")
	assert_true(RunState.run_log.any(func(e: Dictionary) -> bool: return e.get("event") == &"event_refused"))
	# Its cue comes due while the ask is open: it waits.
	assert_eq(g.session_runner.inject("at 0: event glitch_inverted").problem, "")
	for f in 90:
		await wait_physics_frames(1)
		assert_false(g.event_player.is_playing(), "tick %d: nothing starts under the cards" % f)
		assert_almost_eq(RunState.rules.input_rotation_deg, 0.0, 0.001)
	assert_true(g.flow_asks.is_open(), "the ask is still up")
	# The answer closes the cards; the glitch starts, and the next ask waits until it is fixed.
	assert_true(g.flow_asks.answer_id(&"dash_classic"))
	var started := false
	for f in 10:
		await wait_physics_frames(1)
		started = started or g.event_player.glitching()
	assert_true(started, "it starts once the cards are down")
	var seen := await _watch(g)
	assert_false(seen.asked, "fork_dash_aim did not open during the glitch (NEXT_TICKS is far shorter)")
	assert_gt(int(seen.ticks), FlowAsks.NEXT_TICKS + FlowAsks.OPEN_TICKS)
	assert_gte(await _until_open(g), 0, "then it opens")
	assert_eq(g.flow_asks.fork.id, &"fork_dash_aim")


func test_the_cap_cuts_any_glitch_at_15_seconds_and_takes_it_all_back() -> void:
	_stuck_event()
	var g := await _game(MAP)
	g.session_runner.drop_cues(&"event")
	var rules := _rules()
	var ai := _ai_ids()
	assert_true(g.event_player.play(STUCK, &"cue"))
	await wait_physics_frames(3)
	assert_true(RunState.rules.gravity_enabled, "its gravity is live")
	assert_almost_eq(RunState.rules.time_scale, 0.6, 0.001, "its slow motion too")
	assert_almost_eq(RunState.rules.enemy_speed_mult, 1.15, 0.001, "and its own mutation")
	var seen := await _watch(g, 2400)
	assert_false(g.event_player.is_playing(), "cut, though its script waits a minute")
	var rec: Dictionary = g.event_player.played[0]
	assert_almost_eq(float(rec.lasted), EventPlayer.GLITCH_SECONDS, 0.001, "15 seconds, to the tick")
	assert_between(int(seen.ticks), 880, 905, "900 ticks, under its own slow motion too")
	assert_eq([rec.capped, rec.aborted, rec.completed, rec.steps_done], [true, true, false, 1])
	assert_true(RunState.run_log.any(func(e: Dictionary) -> bool: return e.get("event") == &"glitch_capped"))
	await wait_physics_frames(2)
	assert_eq(_rules(), rules, "every rule is back")
	assert_eq(_ai_ids(), ai, "its edits and its own mutation are gone")
	assert_eq(g.rule_book.live_ids(), [] as Array[StringName])
	assert_false(g.event_player.clock_held())
	assert_false(g.run_loop.goal_held())
	assert_almost_eq(Engine.time_scale, 1.0, 0.0001)


func test_a_save_sees_three_glitches_at_most() -> void:
	var g := await _game(MAP)
	assert_eq(EventPlayer.glitches_seen(), 0)
	SaveGame.mark_event_seen(INVERTED)
	SaveGame.mark_event_seen(&"wrong_variable")
	assert_eq(EventPlayer.glitches_seen(), 1, "S5's event is not counted as a glitch")
	g.event_player.max_glitches = 1   # the same rule as three, with the two glitches that exist
	assert_false(await _to_glitch(g, 10.0), "the save has had its share: the cue does nothing")
	assert_false(RunState.rules.gravity_enabled)
	assert_false(SaveGame.event_seen(GRAVITY))
	assert_true(bool(g.event_player.played[0].skipped))
	# A whole campaign, walked in play order on a new save: each accident once, three at most.
	SaveGame.go_inert()
	var count := 0
	var which: Array[String] = []
	for s in CampaignDB.campaign.sessions:
		if s.off_road:
			continue   # M64.2: the map's chapter (the gravity glitch) and S4 are not on the road
		var ctx := CampaignDB.line_context(s)
		for c in s.cue_list():
			if not Line.condition_holds(c.cond, ctx):
				continue
			var accident := (c.action == &"event" and EventDB.get_event(c.target) != null) \
					or (c.action == &"edit" and c.target == &"edit_inverted")
			if c.action == &"event" and EventDB.get_event(c.target) != null:
				if SaveGame.event_seen(c.target):
					continue
				SaveGame.mark_event_seen(c.target)
			if accident:
				count += 1
				which.append("%s:%s" % [s.id, c.target])
	assert_eq(which, ["s1_dash:glitch_inverted", "s1_05_wrong:wrong_variable"] as Array[String],
			"M64.2: no map chapter, so S5 keeps its own gravity; S6's flip does not come back after the dash's glitch")
	assert_lte(count, EventPlayer.MAX_GLITCHES)


func test_s5_and_s6_keep_theirs_only_on_a_save_that_saw_no_glitch() -> void:
	# A jump, or an older save: S5 plays wrong_variable and S6 its flip, as before.
	var g := await _game(S5)
	assert_true(g.session_runner.has_cue(&"event"))
	g.queue_free()
	await wait_physics_frames(2)
	g = await _game(S6)
	assert_eq(g.session_runner._cues.filter(func(c: Cue) -> bool: return c.action == &"edit").size(), 4)
	g.queue_free()
	await wait_physics_frames(2)
	# After the flow's glitches: neither comes back.
	SaveGame.go_inert()
	SaveGame.mark_event_seen(GRAVITY)
	SaveGame.mark_event_seen(INVERTED)
	g = await _game(S5)
	assert_false(g.session_runner.has_cue(&"event"), "S5 without its gravity")
	g.queue_free()
	await wait_physics_frames(2)
	g = await _game(S6)
	assert_eq(g.session_runner._cues.filter(func(c: Cue) -> bool: return c.action == &"edit").map(
			func(c: Cue) -> StringName: return c.target), [&"edit_gift_explode", &"edit_big_enemies"],
			"S6 without its flip and slow motion")
	g.queue_free()
	await wait_physics_frames(2)
	# And the other way: a save that saw S5's gravity gets no gravity glitch.
	SaveGame.go_inert()
	SaveGame.mark_event_seen(&"wrong_variable")
	g = await _game(MAP)
	assert_false(g.session_runner.has_cue(&"event"))


func test_reduce_flashing_plays_the_gentle_glitch() -> void:
	for gentle: bool in [false, true]:
		SaveGame.go_inert()
		SaveGame.set_setting("reduce_flashing", gentle)
		assert_eq(EventDB.get_event(GRAVITY).gentle(), gentle)
		var g := await _game(MAP)
		assert_true(await _to_glitch(g, 10.0))
		var peak := 0.0
		while int(g.event_player.played[0].steps_done) < 3:
			peak = maxf(peak, g.transition.glitch_strength())
			await wait_physics_frames(1)
		assert_eq(g.mascot.body.gentle, gentle)
		if gentle:
			assert_almost_eq(peak, 0.0, 0.001, "no screen glitch")
		else:
			assert_gt(peak, 0.0, "the screen glitches")
		g.queue_free()
		await wait_physics_frames(2)
		RunState.reset(0)
		Engine.time_scale = 1.0
	# The flip's arrows do not pulse either.
	SaveGame.go_inert()
	SaveGame.set_setting("reduce_flashing", true)
	var d := await _game(DASH)
	assert_true(await _to_glitch(d, 24.0))
	while int(d.event_player.played[0].steps_done) < 2:
		await wait_physics_frames(1)
	await wait_physics_frames(3)
	var hint := d.rule_book.hint_of(&"edit_inverted")
	assert_not_null(hint, "the flip's arrows show which key goes where")
	assert_true(bool(hint.get(&"gentle")), "steady, not pulsing")
	assert_almost_eq(d.transition.glitch_strength(), 0.0, 0.001)


# --- the save -----------------------------------------------------------------------------------

func test_an_old_save_still_loads_and_the_glitches_persist() -> void:
	DirAccess.make_dir_recursive_absolute(TEST_SAVE.get_base_dir())
	var f := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	f.store_string(FileAccess.get_file_as_string(OLD_SAVE))
	f.close()
	SaveGame.go_live(TEST_SAVE)
	assert_eq(SaveGame.last_load, SaveGame.LOADED, "a save from before M64 loads")
	assert_true(SaveGame.event_seen(&"wrong_variable"), "what it saw is kept")
	assert_eq(EventPlayer.glitches_seen(), 0)
	assert_false(SaveGame.event_seen(GRAVITY))
	# It saw S5's gravity, so the map's chapter has no gravity glitch for it; the flip is still due.
	var ctx := CampaignDB.line_context(CampaignDB.get_session(MAP))
	assert_false(Line.condition_holds(CampaignDB.get_session(MAP).cue_list().back().cond, ctx))
	assert_true(Line.condition_holds(CampaignDB.get_session(DASH).cue_list().back().cond, ctx))
	# A glitch seen is saved in the same list (no new key, SaveGame.SCHEMA unchanged) and loads back.
	SaveGame.mark_event_seen(INVERTED)
	assert_eq(SaveGame.write(), OK)
	SaveGame.go_inert()
	assert_false(SaveGame.event_seen(INVERTED))
	SaveGame.go_live(TEST_SAVE)
	assert_eq(SaveGame.last_load, SaveGame.LOADED)
	assert_true(SaveGame.event_seen(INVERTED))
	assert_true(SaveGame.event_seen(&"wrong_variable"))
	assert_eq(EventPlayer.glitches_seen(), 1)
	SaveGame.go_inert()
