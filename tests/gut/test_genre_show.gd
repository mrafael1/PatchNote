extends GutTest
## M63c (PLAN v10 0.10.2 G6, "the genre shows"): YOUR GENRE's item chapter (s1_genre_show) plays in
## the player's G2 slot and shows the genre picked at G1 with the AI's own cheats (rigged packs, gems
## poured, an evolve readied: data, no RNG drawn), then a free play. It replaces S8 (replaced_by).
## Also M63c's "lines at play pace": an item chapter's lines are released on physics ticks, and its
## script waits while a line is spoken (no wall clock in anything that gates the sim).

const GENRE := &"s1_genre"
const SHOW := &"s1_genre_show"
const S8 := &"s2_02_day_one"
const TEST_LOG := "user://m63c_test/t.jsonl"



func after_each() -> void:
	Main.carried_lines.clear()
	Main.clear_start()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	if FileAccess.file_exists(TEST_LOG):
		DirAccess.remove_absolute(TEST_LOG)
	RunState.clear_pauses()
	CampaignDB.active = false
	CampaignDB.jumped = false
	SaveGame.go_inert()
	RunState.invincible = false
	RunState.reset(0)
	RunState.world = null
	Skins.use(null)


# --- Data -------------------------------------------------------------------------------------

func test_the_show_is_whole_and_sits_with_the_items() -> void:
	var s := CampaignDB.get_session(SHOW)
	assert_not_null(s, "the show is in the campaign")
	assert_eq(s.problems(), [] as Array[String], "the show is whole")
	assert_eq(s.item, &"genre")
	assert_true(s.flow)
	assert_eq(s.road, &"both")
	assert_eq(CampaignDB.item_chapter(&"genre"), s, "YOUR GENRE has its chapter now")
	assert_eq(CampaignDB.problems(),
			[] as Array[String], "the campaign is whole with it")
	assert_eq(CampaignDB.get_session(S8).replaced_by, SHOW, "S8 is passed by once the show is done")
	assert_true("g6_genre" in CampaignDB.BEATS)


func test_new_cues_parse_and_check() -> void:
	var c := Cue.parse("answer:path_arsenal at 1: pack shotgun:3 laser")
	assert_eq(c.problem, "")
	assert_eq(c.action, &"pack")
	assert_eq(c.cards, PackedStringArray(["shotgun:3", "laser"]))
	assert_ne(Cue.parse("at 1: pack nothing_here").problem, "", "an unknown weapon is refused")
	assert_eq(Cue.parse("answer:path_auto picked 1: gems 20").count, 20)
	var r := Cue.parse("answer:path_auto picked 4: ready pistol haste")
	assert_eq([r.target, r.held], [&"pistol", &"haste"])
	assert_ne(Cue.parse("at 1: ready pistol nope").problem, "", "ready needs an item")
	assert_eq(Cue.parse("picked 4: free").action, &"free")


func test_a_show_needs_its_free_play_and_its_cheats_their_path() -> void:
	var s := CampaignDB.get_session(SHOW).duplicate() as SessionDef
	s.cues = PackedStringArray(["at 1: pack shotgun", "at 2: gems 3"])
	var p := "\n".join(s.problems())
	assert_string_contains(p, "needs a `free` cue")
	assert_string_contains(p, "rigged pack needs answer:path_arsenal")
	assert_string_contains(p, "gems needs answer:path_auto")


# --- Routing ----------------------------------------------------------------------------------

func _after_g2(order: Array[StringName]) -> void:
	SaveGame.go_inert()
	for id in [&"s1_00_nothing", &"s1_01_move", &"s1_02_enemies"]:
		CampaignDB.complete(CampaignDB.get_session(id))
	CampaignDB.complete(CampaignDB.get_session(&"s1_03_shooting"), ChangeDB.get_change(&"road_gameplay"))
	var more: Array[Change] = []
	for item in order:
		more.append(ChangeDB.get_change(StringName("order_%s" % item)))
	CampaignDB.complete(CampaignDB.get_session(GENRE), ChangeDB.get_change(&"path_auto"), more)


func test_the_show_plays_last_after_the_look_whatever_g2_said() -> void:
	# M64.2: an older save that put the genre first in G2 still gets the dash, the enemies and
	# the look before the show (the HUD comes before the genre is explained).
	_after_g2([&"genre", &"enemies", &"map", &"dash"] as Array[StringName])
	assert_eq(CampaignDB.current().id, &"s1_dash", "the fixed order, not G2's")
	CampaignDB.complete(CampaignDB.get_session(&"s1_dash"), ChangeDB.get_change(&"dash_classic"),
			[ChangeDB.get_change(&"dashdir_aim")] as Array[Change])
	CampaignDB.complete(CampaignDB.get_session(&"s1_enemies"), ChangeDB.get_change(&"enemy_tank"))
	assert_eq(CampaignDB.current().id, &"s1_look_late", "the look before the show")
	CampaignDB.complete(CampaignDB.get_session(&"s1_look_late"), ChangeDB.get_change(&"look_pixel"))
	assert_eq(CampaignDB.current().id, SHOW)


func test_a_save_past_s8_passes_the_show_by() -> void:
	_after_g2([&"enemies", &"map", &"dash", &"genre"] as Array[StringName])
	var show := CampaignDB.get_session(SHOW)
	assert_true(CampaignDB.item_ready(show), "the genre picked: the show is still to play")
	CampaignDB.complete(CampaignDB.get_session(S8))   # an older save played S8 before the show existed
	assert_false(CampaignDB.item_ready(show), "a save that played S8 never plays the show")


# --- The AI's cheats --------------------------------------------------------------------------

func test_a_rigged_pack_draws_nothing() -> void:
	var lo := Loadout.new()
	lo.max_slots = 2
	lo.rank_cap = 0
	lo.slots = [Weapon.new(WeaponDB.get_weapon(&"pistol"), 1, lo.curve)]
	var pr := PathRunner.new()
	pr.def = PathDB.get_def(&"arsenal")
	var before := RunState.pack_rng.state
	var offer: PickOffer = pr.call(&"_rigged_offer", lo, PackedStringArray(["shotgun:3"]))
	assert_eq(RunState.pack_rng.state, before, "no pack_rng draw")
	assert_eq(offer.cards.size(), 1)
	assert_eq([offer.cards[0].id, offer.cards[0].kind, int(offer.cards[0].rank)], [&"shotgun", &"new", 3])
	assert_false(PathRunner.toast_pack(offer, lo), "M64.2: a stacked pack opens in the panel, never a toast")
	lo.slots.append(Weapon.new(WeaponDB.get_weapon(&"shotgun"), 3, lo.curve))
	var full: PickOffer = pr.call(&"_rigged_offer", lo, PackedStringArray(["laser:4"]))
	assert_eq(int(full.cards[0].get("replace", -1)), 0, "a full hand: the lowest card goes")
	assert_false(PathRunner.toast_pack(full, lo), "and it opens too")
	var up: PickOffer = pr.call(&"_rigged_offer", lo, PackedStringArray(["shotgun:5"]))
	assert_eq([up.cards[0].kind, int(up.cards[0].rank), up.cards[0].get("rig", false)], [&"upgrade", 5, true])
	pr.free()
	lo.free()


# --- Lines at play pace -----------------------------------------------------------------------

func test_speech_ticks_hold_a_line_while_it_is_typed_and_read() -> void:
	var text := "happy: six kills fill the gauge."
	var want := int(ceilf(60.0 * (SessionRunner.read_seconds(text) + text.length() / SessionRunner.TYPE_CPS)))
	assert_eq(SessionRunner.speak_ticks(text), want)
	assert_gt(SessionRunner.speak_ticks(text), 60 * SessionRunner.read_seconds(text), "longer than the read alone")


func test_an_item_chapter_is_paced_and_others_are_not() -> void:
	var r := SessionRunner.new()
	r.session = CampaignDB.get_session(&"s1_dash")
	assert_true(r.paced())
	r.session = CampaignDB.get_session(&"s1_05_wrong")
	assert_false(r.paced(), "a session outside the items keeps its real-time queue (its hashes)")
	r.session = CampaignDB.get_session(SHOW)
	r.muted = true
	assert_false(r.paced(), "muted: never waits")
	r.free()


func test_a_paced_script_waits_for_its_line() -> void:
	var r := SessionRunner.new()
	r.session = CampaignDB.get_session(&"s1_dash")
	r.say(Line.parse("happy: one line."))
	assert_true(r.speaking(), "a line waiting: speaking")
	var ticks := 0
	while r.speaking() and ticks < 2000:
		r.call(&"_speak_tick")
		ticks += 1
	assert_eq(r.said.size(), 1, "said on the first tick")
	assert_eq(ticks, SessionRunner.speak_ticks("one line.") + 1, "then held for its ticks")
	r.free()


## The real chapter: G5's first try (at 1.5 s) waits while the intro is still said, then comes once
## it is said, with its line on stage (the cue clock moved on by the ticks held).
func test_g5_waits_for_its_intro_then_its_try_comes_with_its_line() -> void:
	SaveGame.go_inert()
	Telemetry.log_path = TEST_LOG
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(&"s1_dash"))
	Main.next_seed = 7
	var g: Main = load("res://main.tscn").instantiate()
	add_child_autofree(g)
	await wait_physics_frames(1)
	RunState.invincible = true
	var r := g.session_runner
	assert_true(r.paced())
	g.run_loop.goal_clock = 1.6
	await wait_physics_frames(2)
	assert_true(r.speaking(), "the intro is still said")
	assert_true(bool(g.player.get(&"dash_locked")), "so the try waits")
	assert_lt(r.script_clock(), g.run_loop.goal_clock, "and the script's clock waits with it")
	for f in 900:
		if not bool(g.player.get(&"dash_locked")):
			break
		await wait_physics_frames(1)
	assert_false(bool(g.player.get(&"dash_locked")), "the try comes once the intro is said")
	var said := func() -> bool: return r.said.any(func(s: String) -> bool: return s.begins_with("classic first"))
	for f in 300:
		if said.call():
			break
		await wait_physics_frames(1)
	assert_true(said.call(), "its line is said while the try is on screen")
	assert_true(r.speaking(), "and it holds the stage now")