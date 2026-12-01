extends GutTest
## M64.2 (PLAN v10.1 0.11, "the road, straightened"): no G2 (the gameplay order is fixed: the genre,
## the dash, the enemies), no map chapter and no S4 on the road, the look landing without the game
## HUD (the frame, the chat and the mascot wait for the layout answer), the look asked before the
## genre's show on both roads and exactly once per save, and the AI's stacked packs opening in the
## panel so the show plays the pack opening. Older saves (mid-road in the old order, past the road)
## still go on sensibly.

const S3 := &"s1_03_shooting"
const S4 := &"s1_04_level"
const S5 := &"s1_05_wrong"
const S6 := &"s1_06_playground"
const S9 := &"s2_03_paint"
const FINALE := &"s2_06_finale"   # M64.4: the road ends after the show on the finale's cooking card
const LOOK1 := &"s1_look"
const LOOK_LATE := &"s1_look_late"
const LOOK2 := &"s2_look"
const GENRE := &"s1_genre"
const DASH := &"s1_dash"
const ENEMIES := &"s1_enemies"
const MAP := &"s1_map"
const SHOW := &"s1_genre_show"
const BASICS: Array[StringName] = [&"s1_00_nothing", &"s1_01_move", &"s1_02_enemies", S3]
const TEST_LOG := "user://m64_2_test/t.jsonl"
## What each chapter ships when it is done (its asks' picks).
const PICKS := {
	&"s1_genre": [&"path_arsenal"], &"s1_dash": [&"dash_classic", &"dashdir_aim"],
	&"s1_enemies": [&"enemy_tank"], &"s1_look": [&"look_pixel"],   # M64.3: the HUD passes ship nothing
	&"s1_look_late": [&"look_pixel"], &"s2_look": [&"look_pixel"],
	&"s1_map": [&"layout_rooms"],
}

var _was: ArtSkin


func before_each() -> void:
	_was = Skins.current
	Telemetry.log_path = TEST_LOG
	SaveGame.go_inert()
	for key in ["hud_layout", "hud_at_hp", "hud_at_count", "hud_at_dash", "hud_at_ammo", "hud_genre_ui", "hud_panel_look"]:
		Settings.set_value(key, 0)


func after_each() -> void:
	await wait_physics_frames(2)
	Main.carried_lines.clear()
	Main.clear_start()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	if FileAccess.file_exists(TEST_LOG):
		DirAccess.remove_absolute(TEST_LOG)
	RunState.clear_pauses()
	CampaignDB.active = false
	CampaignDB.jumped = false
	SaveGame.go_inert()
	for key in ["hud_layout", "hud_at_hp", "hud_at_count", "hud_at_dash", "hud_at_ammo", "hud_genre_ui", "hud_panel_look"]:
		Settings.set_value(key, 0)
	RunState.invincible = false
	RunState.reset(0)
	RunState.world = null
	Skins.use(_was)
	HudStyle.apply_session(&"")


## Completes session `id` with the picks its chapter ships (`road`: S3's X1 answer).
func _done(id: StringName, road := &"") -> void:
	var list: Array[Change] = []
	var ids: Array = PICKS.get(id, [])
	if id == S3 and road != &"":
		ids = [road]
	for c: StringName in ids:
		list.append(ChangeDB.get_change(c))
	if DashLesson.teaches(CampaignDB.get_session(id)) and not ChangeDB.get_fork(&"fork_dash").is_answered():
		CampaignDB.answer_fork(&"fork_dash", DashLesson.BASIC)   # M64.6: its P3 ships the dash
	CampaignDB.complete(CampaignDB.get_session(id), list[0] if not list.is_empty() else null, list.slice(1))


## Plays the save forward from where it stands until `stop` is next; the ids played, in order.
func _walk(road: StringName, stop: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for i in 30:
		var s := CampaignDB.current()
		if s == null or s.id == stop:
			break
		out.append(s.id)
		_done(s.id, road)
	return out


func _game(id: StringName) -> Main:
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(id))
	Main.next_seed = 7
	var game: Main = load("res://main.tscn").instantiate()
	add_child_autofree(game)
	await wait_physics_frames(1)
	return game


func _until_open(g: Main, frames := 600) -> int:
	for f in frames:
		if g.flow_asks.is_open():
			return f
		await wait_physics_frames(1)
	return -1


func _answer(g: Main, id: StringName) -> void:
	assert_true(g.flow_asks.answer_id(id), "%s can be picked" % id)
	await wait_physics_frames(1)


func _land_out(g: Main) -> void:
	RunState.invincible = true
	await wait_physics_frames(2)
	g.run_loop.goal_clock += 60.0
	for i in 40:
		await wait_physics_frames(2)
		for e in get_tree().get_nodes_in_group(&"enemy"):
			if is_instance_valid(e) and not e.is_queued_for_deletion():
				var h := Component.find(e, Health) as Health
				if h != null:
					h.kill(DamageInfo.make(999.0, &"projectile", &"player"))
		if not g.look_beats.busy() and RunLoop.enemies_left() == 0:
			break
	await wait_physics_frames(2)


func _quiet_camera_error() -> void:
	for e in get_errors():
		if e.contains_text("Camera2D overridden to physics process mode"):
			e.handled = true


# --- The data ---------------------------------------------------------------------------------

func test_the_road_is_whole_with_no_g2_no_map_and_one_look_per_road() -> void:
	assert_eq(CampaignDB.problems(), [] as Array[String])
	assert_eq(CampaignDB.get_session(GENRE).asked_forks(), [&"fork_path"] as Array[StringName], "G1 alone: no G2")
	assert_not_null(ChangeDB.get_fork(&"fork_start"), "the fork stays as data (older saves answered it)")
	for s in CampaignDB.campaign.sessions:
		assert_false(&"fork_start" in s.asked_forks(), "%s never asks where to start" % s.id)
	assert_true(CampaignDB.get_session(MAP).off_road and CampaignDB.get_session(S4).off_road, "the map and S4 are out of the flow")
	assert_true(CampaignDB.get_session(DASH).off_road, "M64.6: the dash's chapter too (taught in P3)")
	assert_eq(CampaignDB.get_session(MAP).problems(), [] as Array[String], "the map's chapter is still whole (jumps, older saves)")
	var ids: Array[StringName] = []
	for s in CampaignDB.campaign.sessions:
		ids.append(s.id)
	assert_lt(ids.find(DASH), ids.find(ENEMIES), "the dash, then the enemies")
	assert_lt(ids.find(ENEMIES), ids.find(LOOK_LATE))
	assert_lt(ids.find(LOOK_LATE), ids.find(SHOW), "the gameplay road's look sits before the show")
	var late := CampaignDB.get_session(LOOK_LATE)
	assert_eq([late.road, late.stage, late.flow], [&"gameplay", 1, true])
	assert_eq(late.asked_forks(), CampaignDB.get_session(LOOK1).asked_forks(), "the same asks as the assets road's look")
	assert_true(late.intro[0].contains("hud"), "the AI says the HUD comes first: %s" % late.intro[0])
	assert_eq(CampaignDB.get_session(LOOK2).replaced_by, LOOK_LATE, "Stage 2's look is passed by once this one is done")
	# P1: no look chapter lands the frame, the chat or the mascot.
	for id in [LOOK1, LOOK_LATE, LOOK2]:
		var s := CampaignDB.get_session(id)
		for again in [false, true]:
			for c in s.land_cues(again):
				assert_false(c.action == &"skin" and c.target in [&"ui", &"mascot"], "%s: %s" % [id, c.source])
		assert_eq(s.problems(), [] as Array[String])


# --- The two roads ----------------------------------------------------------------------------

func test_the_gameplay_road_plays_the_dash_the_enemies_the_look_then_the_show() -> void:
	CampaignDB.active = true
	var played := _walk(&"road_gameplay", FINALE)
	assert_eq(played, BASICS + ([GENRE, ENEMIES, LOOK_LATE, SHOW] as Array[StringName]), "M64.6: no dash chapter")
	assert_eq(CampaignDB.current().id, FINALE, "M64.4: then the road ends (S5, S6, S9-S11 off the road); the look is not asked again")
	assert_true(CampaignDB.is_done(), "the finale cooks")
	assert_true(CampaignDB.replaced(CampaignDB.get_session(LOOK2)))
	assert_eq(CampaignDB.look_pick(), &"pixel")
	assert_false(ChangeDB.get_fork(&"fork_start").is_answered(), "G2 was never asked")
	assert_false(ChangeDB.get_fork(&"fork_layout").is_answered(), "nor the layout: S9 asks it, as on a save that never played G4")
	assert_eq(CampaignDB.carried_basics(CampaignDB.get_session(SHOW)), [&"dash"] as Array[StringName], "no walls: the plain box")


func test_the_assets_road_plays_the_look_first_and_never_again() -> void:
	CampaignDB.active = true
	var played := _walk(&"road_assets", FINALE)
	assert_eq(played, BASICS + ([LOOK1, GENRE, ENEMIES, SHOW] as Array[StringName]), "M64.6: no dash chapter")
	assert_eq(CampaignDB.current().id, FINALE)
	assert_false(CampaignDB.on_road(CampaignDB.get_session(LOOK_LATE)), "the late look is the gameplay road's")


func test_the_road_as_each_chapter_ships_its_road() -> void:
	# The next chapter is read with the picks about to ship (X1 is not in the save yet).
	CampaignDB.active = true
	for id in BASICS.slice(0, 3):
		_done(id)
	var s3 := CampaignDB.get_session(S3)
	assert_eq(CampaignDB.next_after(s3, [&"road_gameplay"] as Array[StringName]).id, GENRE)
	assert_eq(CampaignDB.next_after(s3, [&"road_assets"] as Array[StringName]).id, LOOK1)
	_done(S3, &"road_gameplay")
	assert_eq(CampaignDB.next_after(CampaignDB.get_session(GENRE), [&"path_auto"] as Array[StringName]).id, ENEMIES)
	assert_eq(CampaignDB.next_item_index(), CampaignDB.index_of(ENEMIES), "list order: the enemies first (M64.6: no dash chapter)")


# --- Older saves ------------------------------------------------------------------------------

func test_an_older_save_mid_road_in_its_own_order_goes_on() -> void:
	# An M64 save: G2 answered enemies, map, dash, genre; the enemies done, standing at the map.
	CampaignDB.active = true
	for id in BASICS:
		_done(id, &"road_gameplay")
	_done(GENRE)
	for id in [&"order_enemies", &"order_map", &"order_dash", &"order_genre"]:
		SaveGame.ship(id, &"patch")
	_done(ENEMIES)
	SaveGame.set_campaign_position(CampaignDB.index_of(MAP), MAP)
	assert_eq(CampaignDB.start_order(), [&"enemies", &"map", &"dash", &"genre"] as Array[StringName], "its order still loads")
	assert_eq(CampaignDB.current().id, MAP, "a save standing at the map still plays it")
	assert_eq(_walk(&"", FINALE), [MAP, LOOK_LATE, SHOW] as Array[StringName],
			"then the look (M64.6: its P3 teaches the dash it left behind), the show; never S4")
	assert_eq(Unlocks.take(&"fork_dash"), &"classic")
	assert_eq(CampaignDB.current().id, FINALE)


func test_an_older_save_that_skipped_the_map_never_gets_it() -> void:
	# An M64 save standing at the dash with the map still ahead in its order: the map is passed by.
	CampaignDB.active = true
	for id in BASICS:
		_done(id, &"road_gameplay")
	_done(GENRE)
	for id in [&"order_dash", &"order_map", &"order_enemies", &"order_genre"]:
		SaveGame.ship(id, &"patch")
	assert_eq(CampaignDB.current().id, ENEMIES, "M64.6: the dash's chapter is off the road")
	assert_eq(_walk(&"", FINALE), [ENEMIES, LOOK_LATE, SHOW] as Array[StringName])


func test_an_older_save_past_the_road_gets_its_look_once_before_s9() -> void:
	# An M64 gameplay-road save past G6 (no look yet): Stage 2's look chapter still plays, once.
	CampaignDB.active = true
	for id in BASICS:
		_done(id, &"road_gameplay")
	for id in [GENRE, ENEMIES, MAP, DASH, SHOW]:
		_done(id)
	SaveGame.set_campaign_position(CampaignDB.index_of(S5), S5)
	# M64.4: a save standing at S5 past the show: S5 and S6 are off the road now, so the look
	# it missed, then the road's end.
	assert_eq(_walk(&"", FINALE), [LOOK2] as Array[StringName], "the late Stage 1 look is not gone back to")
	assert_eq(CampaignDB.current().id, FINALE)
	assert_eq(CampaignDB.look_pick(), &"pixel")


func test_a_save_from_before_x1_and_the_m43_file_still_load() -> void:
	# Before X1: standing at S3 with nothing shipped. The road is read from its answer when it comes.
	CampaignDB.active = true
	for id in BASICS.slice(0, 3):
		_done(id)
	assert_eq(CampaignDB.current().id, S3)
	assert_eq(CampaignDB.road_first(), SessionDef.NEWCOMER, "M64.9: a save at S3 is the newcomer's")
	# The owner-shaped M43 file (session structure): it loads; nothing of the road is in it.
	var text := FileAccess.get_file_as_string("res://tests/gut/save_m43_owner_shape.json")
	var data: Variant = JSON.parse_string(text)
	assert_true(data is Dictionary)
	SaveGame.go_inert()
	assert_not_null(CampaignDB.current())


# --- P1: the look lands without the game HUD ----------------------------------------------------

func test_the_ui_hold_keeps_the_frame_the_chat_and_the_mascot_flat() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	Skins.land_pixel()
	_quiet_camera_error()
	assert_true(Skins.ui_waiting())
	Skins.reveal_all()   # the landing's last cue, `skin all`
	assert_true(Skins.is_on(&"player") and Skins.is_on(&"floor_a") and Skins.is_on(&"chaser") and Skins.is_on(&"shot_dot_player"),
			"the bodies, the shots and the room are Pixel")
	for id in Skins.UI_IDS:
		assert_false(Skins.is_on(id), "%s waits for the game HUD pass" % id)
	assert_false(Skins.all_on())
	assert_true(Skins.role_on(&"player") and Skins.role_on(&"bg"))
	assert_false(Skins.role_on(&"ui_text") or Skins.role_on(&"ui_panel"), "the flat HUD keeps its flat colours")
	assert_false(ChoiceCard.pixel_look(), "the cards stay the desktop's while the desktop is flat")
	Skins.land_ui()
	assert_false(Skins.ui_waiting())
	for id in Skins.UI_IDS:
		assert_true(Skins.is_on(id), "%s landed" % id)
	assert_true(Skins.all_on() and Skins.role_on(&"ui_text"))
	# A boot never holds: a save past its look chapter has its frame from the first frame.
	Skins.land_pixel()
	Skins.apply_session(CampaignDB.get_session(S5), &"pixel")
	assert_true(Skins.is_on(&"ui_panel") and not Skins.ui_waiting())
	Skins.land_pixel()
	Skins.drop_look()
	assert_false(Skins.ui_held, "FLAT clears the hold")


func test_the_look_lands_inside_the_flat_desktop_and_the_hud_answer_brings_the_frame() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	SaveGame.ship(&"road_gameplay", &"patch")
	var g := await _game(LOOK_LATE)
	assert_gte(await _until_open(g), 0)
	assert_eq(g.flow_asks.fork.id, &"fork_look")
	await _answer(g, &"look_pixel")
	_quiet_camera_error()
	await _land_out(g)
	_quiet_camera_error()
	assert_true(Skins.is_on(&"player") and Skins.is_on(&"floor_a"), "the look landed")
	assert_true(Skins.ui_waiting() and not Skins.is_on(&"ui_panel") and not Skins.is_on(&"mascot"),
			"with no frame, no chat, no mascot: the flat dev desktop")
	assert_gte(await _until_open(g), 0)
	assert_eq(g.flow_asks.fork.id, &"fork_like", "A3 still asks, on the flat desktop")
	assert_false(ChoiceCard.pixel_look())
	await _answer(g, &"like_yes")
	assert_gte(await _until_open(g), 0)
	assert_eq(g.flow_asks.fork.id, &"fork_hud_base")
	assert_true(Skins.ui_waiting(), "still flat while the HUD question is up")
	await _answer(g, &"hud_base_done")
	assert_true(Skins.is_on(&"ui_panel") and Skins.is_on(&"mascot") and not Skins.ui_waiting(),
			"a tool's HUD answer lands the frame (no layout cards there)")


func test_a_no_then_flat_still_works_on_the_flat_desktop() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	SaveGame.ship(&"road_assets", &"patch")
	var g := await _game(LOOK1)
	assert_gte(await _until_open(g), 0)
	await _answer(g, &"look_pixel")
	_quiet_camera_error()
	await _land_out(g)
	_quiet_camera_error()
	assert_gte(await _until_open(g), 0)
	await _answer(g, &"like_no")
	assert_gte(await _until_open(g), 0)
	assert_eq(g.flow_asks.fork.id, &"fork_look")
	assert_true(g.flow_asks.options.any(func(c: Change) -> bool: return c.id == &"look_flat"), "FLAT is a card now")
	await _answer(g, &"look_flat")
	assert_null(Skins.current, "the look is off")
	assert_false(Skins.ui_held)
	assert_eq(g.flow_asks.next_fork(), null, "no HUD to place: the chapter ends")


func test_the_layout_cards_open_on_the_flat_desktop_and_the_pick_lands_the_frame() -> void:   # M64.13: lands at P2's open
	if Skins.disabled:
		pass_test("--skins=off")
		return
	SaveGame.ship(&"road_gameplay", &"patch")
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(LOOK_LATE))
	Main.next_seed = 7
	var g: Main = load("res://main.tscn").instantiate()
	var h := GameHost.host_for_tools(g)
	add_child_autofree(h)
	await wait_physics_frames(2)
	RunState.invincible = true
	h.skip_handoff()
	h.relayout(Vector2(1600, 900))
	assert_null(h.rail, "no look: no cabinet")
	assert_gte(await _until_open(g), 0)
	await _answer(g, &"look_pixel")
	_quiet_camera_error()
	var cab := h.rail as CabinetFrame
	assert_not_null(cab, "the cabinet is built early, for its HUD setup")
	assert_false(cab.on, "but it stays off: the desktop is still the dev desktop")
	assert_false(RailFrame.wanted(h))
	var setup: HudSetup = cab.setup
	assert_not_null(setup)
	setup.force = true
	await _land_out(g)
	_quiet_camera_error()
	assert_false(cab.on, "the whole landing leaves the desktop flat")
	assert_gte(await _until_open(g), 0)
	await _answer(g, &"like_yes")
	assert_gte(await _until_open(g), 0)
	assert_eq(g.flow_asks.fork.id, &"fork_hud_base")
	await wait_process_frames(2)
	assert_eq(setup.step, HudSetup.LAYOUT, "the layout question comes")
	assert_true(setup.cam_rect().size.x > 0.0 and not g.choice_row.is_open(), "M64.12: the camera waits for its seat")
	# M64.13 (owner): P2 lands the frame as it opens, unseated: the game under the marquee, no border yet.
	assert_true(cab.on, "P2 lands the frame")
	assert_true(cab.unseated)
	assert_eq(cab.layout.layout, CabinetLayout.NONE, "no band, no column before the seat")
	SaveGame.set_setting("reduce_flashing", true)   # M64.3: no transform here (test_hud_passes plays it)
	setup.pick_layout(1)
	await wait_process_frames(3)
	SaveGame.set_setting("reduce_flashing", false)
	assert_true(cab.on and not cab.unseated, "the seat pops the border")
	assert_true(Skins.is_on(&"ui_panel") and Skins.is_on(&"mascot"))
	assert_eq(HudStyle.layout(), HudStyle.TOP)
	assert_eq(cab.layout.layout, HudStyle.TOP, "in the layout just picked")
	# M64.3: P2's one answer follows the pick (no preset row): then P3.
	await wait_physics_frames(2)
	assert_true(g.flow_asks.picks.any(func(c: Change) -> bool: return c.id == &"hud_base_done"), "the pick answers P2")
	assert_gte(await _until_open(g), 0)
	assert_eq(g.flow_asks.fork.id, &"fork_hud_player")


# --- G6: the stacked packs open ---------------------------------------------------------------

func test_a_stacked_pack_opens_in_the_panel_and_names_its_slot() -> void:
	var lo := Loadout.new()
	lo.max_slots = 2
	lo.rank_cap = 0
	lo.slots = [Weapon.new(WeaponDB.get_weapon(&"pistol"), 1, lo.curve), Weapon.new(WeaponDB.get_weapon(&"shotgun"), 4, lo.curve)]
	var pr := PathRunner.new()
	pr.def = PathDB.get_def(&"arsenal")
	var offer: PickOffer = pr.call(&"_rigged_offer", lo, PackedStringArray(["laser:4"]))
	assert_true(offer.rigged)
	assert_false(PathRunner.toast_pack(offer, lo), "never a toast: the pack opens")
	assert_eq(int(offer.cards[0].get("replace", -1)), 0, "the lowest card goes")
	var panel := PickPanel.new()
	add_child_autofree(panel)
	await wait_physics_frames(1)
	panel.input_delay = 0.0
	panel.beats = false
	var got: Array = []
	panel.picked.connect(func(_o: PickOffer, i: int) -> void: got.append(i))
	assert_true(panel.open(offer))
	assert_true(panel.can_choose())
	panel.choose(0)
	assert_eq(panel.replacing(), -1, "no replace step: the stacked card has its slot")
	assert_eq(got, [0])
	assert_false(RunState.is_paused_for(PickPanel.PAUSE))
	# The bot's pack rule takes the one card of a stacked pack.
	assert_true(panel.open(offer))
	assert_eq(load("res://tools/bot_runs.gd").call(&"pack_choice", panel, lo, ""), 0)
	panel.dismiss()
	# A drawn 1-card pack is still a toast (S8-S11 unchanged).
	var plain := PickOffer.new()
	plain.pack = true
	plain.cards.append(BoosterPack.card(lo, &"shotgun"))
	assert_true(PathRunner.toast_pack(plain, lo))
	pr.free()
	lo.free()
