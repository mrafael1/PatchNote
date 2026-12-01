extends GutTest
## M64.7 (PLAN v10.3 0.15.1 items 6-8): the genre shows taught by play, the pack panel session and
## the packs that merge.
## Item 6: each show gives one small gift (Arcade: a free pack of level-1 cards; Auto: one level-up;
## Survival: the revolver), then 30-40 enemies of natural play. The AI's tips fire once on the event
## (new cue times: packs, rankups, reload, low, crates, dry, with M50's fuse_ready / evolve_ready /
## level), and its ignore-nudges point at what the player left (unopened, lying, crate_near + the
## `point` action). Nothing rigged: the old show's pack / stack / gems / ready cues are gone.
## Item 7: one open press opens the whole stack in one panel session ("PACK 2 of 3").
## Item 8: Tuning.pack_merge_at plain packs melt into one gold (+3, a rare at least), as many gold
## into one platinum (+5, an epic at least); the merge counts packs only (no draw), cards are drawn
## when a pack opens. A new card from a gold / platinum pack starts at rank 3 / 5.

const Fixtures := preload("res://tests/gut/fixtures.gd")
const HandWidget := preload("res://paths/arsenal/hand_widget.gd")
const RailState := preload("res://ui/rail/rail_state.gd")
const T := 48.0
const OPEN := Vector2(34, 20)
const TEST_LOG := "user://save_shows_taught_test/runs.jsonl"
const SHOW := &"s1_genre_show"

var game: Main
var player: CharacterBody2D


func before_each() -> void:
	Telemetry.log_path = TEST_LOG


func after_each() -> void:
	await wait_physics_frames(2)
	assert_false(FileAccess.file_exists(TEST_LOG), "no telemetry written")
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	Main.carried_lines.clear()
	Main.clear_start()
	RunState.invincible = false
	RunState.clear_pauses()
	RunState.session = null
	CampaignDB.active = false
	CampaignDB.jumped = false
	SaveGame.go_inert()
	Main.next_seed = -1
	RunState.reset(0)
	RunState.world = null


func _arsenal() -> PathDef:
	return PathDB.get_def(&"arsenal")


## The legacy arena on Arsenal through F2 (as test_pack_stack): no spawns, a scripted input.
func _arena(run_seed := -1) -> PathRunner:
	if run_seed >= 0:
		Main.next_seed = run_seed
	game = load("res://main.tscn").instantiate()
	add_child_autofree(game)
	game.spawner.enabled = false
	game.director.enabled = false
	await wait_physics_frames(2)
	for e in get_tree().get_nodes_in_group(&"enemy"):
		e.queue_free()
	await wait_physics_frames(1)
	player = game.player
	player.set_input(Fixtures.ScriptedInput.new())
	await wait_physics_frames(1)
	player.global_position = OPEN * T
	player.velocity = Vector2.ZERO
	RunState.invincible = true
	assert_true(game.debug.switch_path(&"arsenal"))
	game.pick_panel.input_delay = 0.0
	await wait_physics_frames(1)
	game.path_runner.announce(&"shotgun")
	game.path_runner.announce(&"laser")
	return game.path_runner


func _kill(runner: PathRunner, n: int) -> void:
	for i in n:
		runner._on_enemy_killed(null, DamageInfo.make(1.0, &"projectile", &"player"))


func _packs(runner: PathRunner, n: int) -> void:
	_kill(runner, _arsenal().pack_every * n)


## A deep-curve loadout with no scene (pure draws).
func _deep(ids: Array, ranks: Array = []) -> Loadout:
	var lo := Loadout.new()
	lo.apply_path(_arsenal())
	lo.slots.clear()
	for i in ids.size():
		lo.set_weapon(ids[i], ranks[i] if i < ranks.size() else 1)
	autofree(lo)
	return lo


func _pool(ids: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(ids)
	return out


func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


# --- Item 8: the merge ------------------------------------------------------------------------

## M64.8 (PLAN v10.4 0.15.3 item 2): platinum only under the roguelike rule (WorldRules.pack_platinum):
## this test turns it on; test_start_fixes proves gold is the top without it.
func test_three_packs_melt_into_gold_and_three_gold_into_platinum() -> void:
	var r := await _arena()
	RunState.rules.pack_platinum = true
	assert_eq(Tuning.pack_merge_at, 3)
	_packs(r, 2)
	assert_eq(Array(r.tiers), [2, 0, 0], "two plain packs wait")
	_packs(r, 1)
	assert_eq(Array(r.tiers), [0, 1, 0], "the third melts the three into gold")
	assert_eq(r.golds_made, 1)
	_packs(r, 5)
	assert_eq(Array(r.tiers), [2, 2, 0])
	_packs(r, 1)
	assert_eq(Array(r.tiers), [0, 0, 1], "nine plain packs: three gold: one platinum")
	assert_eq([r.golds_made, r.plats_made], [3, 1])
	assert_eq(r.pack_stack(), 1, "a platinum pack is one pack to open")
	_packs(r, 18)
	assert_eq(Array(r.tiers), [0, 0, 3], "platinum never merges further")
	assert_eq(r.stack_worth(), 27, "the bank keeps it as plain packs")


func test_the_merge_draws_nothing_and_a_seed_replays_the_stack() -> void:
	var r := await _arena(31)
	var before := RunState.pack_rng.state
	_packs(r, 4)
	assert_eq(RunState.pack_rng.state, before, "a merge counts packs only: no draw")
	var a := [Array(r.tiers), r.golds_made, RunState.pack_rng.state]
	game.free()
	await wait_physics_frames(1)
	RunState.reset(0)
	var r2 := await _arena(31)
	_packs(r2, 4)
	assert_eq([Array(r2.tiers), r2.golds_made, RunState.pack_rng.state], a, "same seed, same stack")


func test_the_first_merge_line_is_said_once() -> void:
	var r := await _arena()
	RunState.rules.pack_platinum = true   # M64.8: the platinum line only under the roguelike rule
	_packs(r, 3)
	var line := "you're saving them? at three they melt into gold."
	assert_eq(r.said.count(line), 1)
	_packs(r, 3)
	assert_eq(r.said.count(line), 1, "only the first gold says it")
	_packs(r, 3)
	assert_true(r.said.any(func(s: String) -> bool: return s.begins_with("three gold, one platinum")),
			"the first platinum has its own line")


func test_gold_and_platinum_offers_keep_their_promise() -> void:
	var lo := _deep([&"shotgun", &"laser"], [4, 4])
	var pool := _pool([&"pistol", &"shotgun", &"laser", &"orbit", &"well"])
	assert_false(BoosterPack.epic_ids(lo, pool).is_empty(), "a fusion is eligible")
	for s in 40:
		var gold := BoosterPack.draw(lo, _arsenal(), pool, {}, _rng(s), null, true, BoosterPack.GOLD)
		assert_eq(gold.tier, BoosterPack.GOLD)
		assert_true(gold.cards.any(func(c: Dictionary) -> bool: return c.get("rarity") in [BoosterPack.RARE, BoosterPack.EPIC]),
				"seed %d: a gold pack shows a rare at least" % s)
		for c: Dictionary in gold.cards:
			assert_eq(int(c.pack_tier), BoosterPack.GOLD)
			if c.kind == &"upgrade":
				assert_eq(int(c.rank), lo.cap(int(c.from) + 3), "seed %d: a held card +3" % s)
			elif c.kind == &"new":
				assert_eq(int(c.rank), lo.cap(3), "seed %d: a new card starts at 3" % s)
		var plat := BoosterPack.draw(lo, _arsenal(), pool, {}, _rng(s), null, true, BoosterPack.PLAT)
		assert_true(plat.cards.any(BoosterPack.is_epic), "seed %d: a platinum pack shows an epic" % s)
		for c: Dictionary in plat.cards:
			if c.kind == &"upgrade":
				assert_eq(int(c.rank), lo.cap(int(c.from) + 5), "seed %d: a held card +5" % s)
			elif c.kind == &"new":
				assert_eq(int(c.rank), lo.cap(5), "seed %d: a new card starts at 5" % s)
	assert_eq(BoosterPack.tier_tag(BoosterPack.GOLD), "GOLD · +3")
	assert_eq(BoosterPack.tier_tag(BoosterPack.PLAT), "PLAT · +5")


func test_a_plain_pack_draws_as_before() -> void:
	# The same rolls, the same cards: a plain pack's draw did not move (its refs hold outside merges).
	var lo := _deep([&"pistol"], [2])
	var pool := _pool([&"pistol", &"shotgun", &"laser"])
	for s in 20:
		var o := BoosterPack.draw(lo, _arsenal(), pool, {}, _rng(s), null, false)
		for c: Dictionary in o.cards:
			assert_false(c.has("pack_tier"), "no tier on a plain pack's card")
			assert_eq(int(c.rank), int(c.from) + 1 if c.kind == &"upgrade" else 1)


func test_a_gold_card_ranks_the_hand_by_three_and_a_new_one_joins_at_three() -> void:
	var r := await _arena(5)
	var lo := Component.find(player, Loadout) as Loadout
	_packs(r, 3)
	assert_eq(r.stack_of(BoosterPack.GOLD), 1)
	assert_true(r.open_pack())
	await wait_physics_frames(2)
	var panel := game.pick_panel
	assert_true(panel.is_open())
	assert_eq(panel.offer.tier, BoosterPack.GOLD, "the gold pack opens")
	assert_string_contains(PickPanel.session_text(panel.offer), "GOLD · +3")
	var i := 0
	var c: Dictionary = panel.offer.cards[i]
	var held := lo.held(c.id)
	var had := held.rank if held != null else 0
	panel.choose(i)
	await wait_physics_frames(2)
	if panel.is_open() and panel.offer.pack and panel.replace_count() > 0:
		panel.choose(0)
		await wait_physics_frames(2)
	assert_eq(lo.held(c.id).rank, lo.cap(had + 3) if had > 0 else lo.cap(3), "+3 at once / a new card at 3")
	assert_eq(r.pack_stack(), 0)


# --- Item 7: the panel session ----------------------------------------------------------------

func test_one_press_opens_the_whole_stack_best_tier_first() -> void:
	var r := await _arena(9)
	_packs(r, 5)
	assert_eq(Array(r.tiers), [2, 1, 0])
	assert_true(r.open_pack())
	await wait_physics_frames(2)
	var panel := game.pick_panel
	var seen: Array = []
	for k in 3:
		assert_true(panel.is_open(), "pack %d is up" % (k + 1))
		if not panel.is_open():
			break
		seen.append([panel.offer.tier, panel.offer.session_index, panel.offer.session_total])
		assert_true(RunState.is_paused_for(PickPanel.PAUSE), "the game stays paused between packs")
		panel.choose(0)
		await wait_physics_frames(1)
		if panel.is_open() and panel.replace_count() > 0 and panel.offer.session_index == k + 1:
			panel.choose(0)
		await wait_physics_frames(1)
	assert_eq(seen, [[BoosterPack.GOLD, 1, 3], [BoosterPack.PLAIN, 2, 3], [BoosterPack.PLAIN, 3, 3]],
			"gold first, then the packs, one session: pack 1 of 3, 2 of 3, 3 of 3")
	await wait_physics_frames(3)
	assert_false(panel.is_open())
	assert_eq(r.pack_stack(), 0)
	assert_false(RunState.is_paused_for(PickPanel.PAUSE))


func test_the_chips_and_the_flat_stack_line() -> void:
	var tiers := PackedInt32Array([2, 1, 1])
	RunState.rules.pack_platinum = true   # M64.8: gold's dots toward platinum only under the rule
	var chips := BoosterPack.stack_chips(tiers)
	assert_eq(chips.map(func(c: Dictionary) -> String: return "%s%d/%d" % [c.tag, c.n, c.dots]),
			["PLAT1/-1", "GOLD1/1", "PACK2/2"], "best first; dots toward the next merge")
	assert_eq(BoosterPack.stack_chips(PackedInt32Array([0, 0, 0])), [] as Array[Dictionary], "no chip without packs")
	assert_eq(BoosterPack.stack_label(tiers), "1 plat · 1 gold · 2 packs")
	assert_eq(BoosterPack.stack_label(PackedInt32Array([2, 0, 0])), "2 packs", "plain alone reads as before")


# --- Item 6: the gift and the tips ------------------------------------------------------------

func test_the_gift_is_level_one_cards_and_nothing_rigged() -> void:
	var r := await _arena(3)
	var before := RunState.pack_rng.state
	assert_true(r.gift_pack())
	assert_eq(r.pack_stack(), 1)
	assert_eq(r.packs(), 0, "the gift is not a meter pack (the `packs n` tip counts those)")
	assert_true(r.open_pack())
	await wait_physics_frames(2)
	var o := game.pick_panel.offer
	assert_true(game.pick_panel.is_open())
	assert_true(o.gift)
	assert_false(o.rigged, "nothing rigged")
	assert_ne(RunState.pack_rng.state, before, "a real pack: drawn from pack_rng")
	for c: Dictionary in o.cards:
		assert_eq([c.kind, int(c.rank)], [&"new", 1], "a level-1 card")
		assert_false(BoosterPack.is_epic(c), "no epic")


func test_the_gift_draw_offers_only_new_cards() -> void:
	var lo := _deep([&"pistol"], [3])
	var pool := _pool([&"pistol", &"shotgun", &"laser"])
	for s in 20:
		var o := BoosterPack.draw(lo, _arsenal(), pool, {}, _rng(s), null, true, BoosterPack.PLAIN, true)
		assert_true(o.gift)
		assert_false(o.cards.is_empty())
		for c: Dictionary in o.cards:
			assert_eq([c.kind, int(c.rank)], [&"new", 1], "seed %d" % s)


func test_auto_gift_is_one_level_up() -> void:
	var r := await _arena()
	assert_true(game.debug.switch_path(&"auto"))
	await wait_physics_frames(2)
	var runner := game.path_runner
	var lv := runner.level()
	assert_true(runner.gift_level())
	await wait_physics_frames(2)
	assert_eq(runner.level(), lv + 1, "one level, the gems poured once")
	assert_false(r == null)


func test_the_new_cue_times_parse_and_fire_on_their_event() -> void:
	var due := func(src: String, ctx: Dictionary) -> bool:
		var c := Cue.parse(src)
		assert_eq(c.problem, "", src)
		return c.due(ctx)
	assert_false(due.call("packs 1: say a.", {"packs": 0}))
	assert_true(due.call("packs 1: say a.", {"packs": 1}))
	assert_true(due.call("rankups 1: say a.", {"rankups": 1}))
	assert_false(due.call("unopened 6: say a.", {"stack": 0, "left": 3}), "no pack waiting")
	assert_false(due.call("unopened 6: say a.", {"stack": 2, "left": 9}), "not near the end yet")
	assert_false(due.call("unopened 6: say a.", {"stack": 2, "left": -1}), "no set")
	assert_false(due.call("unopened 6: say a.", {"stack": 2, "left": 6}), "M64.8: a pack just earned")
	assert_true(due.call("unopened 6: say a.", {"stack": 2, "left": 6, "stack_held": 10.0}))
	assert_false(due.call("lying 8: say a.", {"lying": 7.9}))
	assert_true(due.call("lying 8: say a.", {"lying": 8.0}))
	assert_true(due.call("reload 1: say a.", {"reloads": 1}))
	assert_true(due.call("low 1: say a.", {"lows": 1}))
	assert_true(due.call("crates 1: say a.", {"crates": 1}))
	assert_true(due.call("dry 1: say a.", {"dries": 1}))
	assert_true(due.call("crate_near 5: say a.", {"crate_near": 5.0}))
	assert_eq(Cue.parse("at 1: gift pack").target, &"pack")
	assert_eq(Cue.parse("at 1: gift level").target, &"level")
	assert_ne(Cue.parse("at 1: gift gun").problem, "", "an unknown gift is refused")
	assert_eq(Cue.parse("at 1: point crate").target, &"crate")
	assert_ne(Cue.parse("at 1: point sky").problem, "")


func test_a_tip_or_nudge_needs_its_path() -> void:
	var s := CampaignDB.get_session(SHOW).duplicate() as SessionDef
	s.cues = PackedStringArray(["at 1: free", "packs 1: say happy: a.", "lying 8: point gems", "reload 1: say happy: b.",
			"at 1: gift level"])
	var p := "\n".join(s.problems())
	assert_string_contains(p, "'packs 1: say happy: a.': needs answer:path_arsenal")
	assert_string_contains(p, "'lying 8: point gems': needs answer:path_auto")
	assert_string_contains(p, "'reload 1: say happy: b.': needs answer:path_survival")
	assert_string_contains(p, "'at 1: gift level': needs answer:path_auto")


func test_the_show_is_natural_play_with_its_tips_and_nudges() -> void:
	var s := CampaignDB.get_session(SHOW)
	assert_eq(s.problems(), [] as Array[String])
	var actions := {}
	var whens := {}
	for c in s.cue_list():
		actions[c.action] = true
		whens[String(c.when)] = true
	for rigged: StringName in [&"pack", &"stack", &"gems", &"ready"]:
		assert_false(actions.has(rigged), "no rigged `%s` cue left" % rigged)
	for w in ["packs", "rankups", "fuse_ready", "unopened", "level", "evolve_ready", "lying", "reload", "low",
			"crates", "dry", "crate_near"]:
		assert_true(whens.has(w), "the `%s` tip or nudge" % w)
	assert_true(actions.has(&"gift") and actions.has(&"point") and actions.has(&"free"))
	for p: StringName in [&"arsenal", &"auto", &"survival"]:
		var n := s.enemy_total_for(p)
		assert_true(n >= 30 and n <= 40, "%s: 30-40 enemies (%d)" % [p, n])


## The real show on Arcade: the gift lands after the intro, its pick starts the free play, the first
## meter pack's tip is said once.
func test_the_arcade_show_gives_its_pack_then_tips_once() -> void:
	SaveGame.go_inert()
	assert_true(CampaignDB.answer_fork(&"fork_path", &"path_arsenal"))
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(SHOW))
	Main.next_seed = 11
	game = load("res://main.tscn").instantiate()
	add_child_autofree(game)
	if game.stage_card != null:
		game.stage_card.skip()
	await wait_physics_frames(3)
	RunState.invincible = true
	game.pick_panel.input_delay = 0.0
	var r := game.path_runner
	var sr := game.session_runner
	for f in 3600:
		if r != null and r.pack_stack() > 0:
			break
		if game.flow_asks.is_open():   # the show's HUD asks (P4, the check): the first answer
			game.flow_asks.answer(0)
		await wait_physics_frames(1)
		r = game.path_runner
	assert_eq(r.pack_stack(), 1, "the gift landed")
	assert_eq(r.packs(), 0)
	assert_false(sr.free_play, "the free play waits for the gift's pick")
	for f in 1200:   # the key, asked until the pack may open (a line being said holds it)
		r.open_pack()
		await wait_physics_frames(1)
		if game.pick_panel.is_open():
			break
	assert_true(game.pick_panel.is_open(), "the gift opens on the key")
	assert_true(game.pick_panel.offer.gift, "the gift opens as a gift")
	game.pick_panel.choose(0)
	await wait_physics_frames(3)
	for f in 600:
		if sr.free_play:
			break
		await wait_physics_frames(1)
	assert_true(sr.free_play, "its pick starts the free play")
	var tip := "a pack. you earned that one. open it, or keep it."
	_kill(r, _arsenal().pack_every)
	for f in 900:
		if sr.said.has(tip):
			break
		await wait_physics_frames(1)
	assert_eq(sr.said.count(tip), 1, "the first earned pack: its tip")
	_kill(r, _arsenal().pack_every)
	await wait_physics_frames(120)
	assert_eq(sr.said.count(tip), 1, "once")


# --- Item 6: the nudges -----------------------------------------------------------------------

func test_the_ai_points_only_at_what_is_there() -> void:
	var r := await _arena()
	var got: Array = []
	r.pointed.connect(func(what: StringName, at: Vector2) -> void: got.append([what, at]))
	assert_false(r.point(&"packs"), "no pack waiting: nothing to point at")
	_packs(r, 1)
	assert_true(r.point(&"packs"))
	assert_true(r.pointing_at(&"packs"))
	assert_eq(got.size(), 1)
	assert_eq(got[0][1], Vector2.INF, "the packs are a HUD piece")
	assert_false(r.point(&"crate"), "no crate in reach")
	assert_false(RunState.is_paused_for(Main.NUDGE_PAUSE), "no live host: no pause (tools and tests)")
	var d := RailState._pack(r, _arsenal())
	assert_true(bool(d.pointing), "the dock reads the pointer")


func test_a_live_host_pauses_for_the_pointer_then_lets_go() -> void:
	var r := await _arena()
	_packs(r, 1)
	game.host = GameHost.new()   # a stand-in: a live host (not tools)
	autofree(game.host)
	game.host.tools = true
	assert_true(r.point(&"packs"))
	assert_false(RunState.is_paused_for(Main.NUDGE_PAUSE), "a tool host (run_hash --shell) never pauses")
	game.host.tools = false
	r.point_until_msec = 0
	assert_true(r.point(&"packs"))
	assert_true(RunState.is_paused_for(Main.NUDGE_PAUSE), "the AI pauses while it points")
	await get_tree().create_timer(PathRunner.POINT_SECONDS + 0.3, true, false, true).timeout
	assert_false(RunState.is_paused_for(Main.NUDGE_PAUSE), "then the game goes on")
	game.host = null
