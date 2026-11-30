extends GutTest
## M67: the Splat look (PLAN 1.7's third look, the owner-approved mockup looks_v10/splat_v2.html).
## Every id Pixel draws, Splat draws (same sizes); every one paints into a canvas with no error, the
## arena's floor and leaning walls too; the look is reached by name, by `--look=splat` and from the F2
## console; its UI is Minimal's vector kit on dark glass (and Minimal's own world stays paper); a new
## piece runs the scan line, once; a body gathers over SPAWN_S and a kill falls apart over DEATH_S;
## reduce flashing stills the film and drops the tear; tools never pick it on their own. The lints of
## test_pixel_skin cover the new files (systems/skins/): no RNG, no Tuning, no rules, no image files.

const PIXEL_TEST := preload("res://tests/gut/test_pixel_skin.gd")
const FAKE_ARENA := "extends Node2D\nvar blocks: Array[Rect2] = [Rect2(96, 96, 144, 48), Rect2(288, 192, 48, 96)]\n" + \
		"var bounds := Rect2(0, 0, 480, 336)\nfunc _shown(i: int) -> Rect2:\n\treturn blocks[i]\n"

var _was: ArtSkin
var _flash := false


func before_each() -> void:
	_was = Skins.current
	_flash = SaveGame.reduce_flashing()


func after_each() -> void:
	SaveGame.state().settings["reduce_flashing"] = _flash
	Skins.use(_was)


func test_splat_draws_every_id_pixel_draws_at_pixel_sizes() -> void:
	var px := Skins.pixel()
	var sp := Skins.splat()
	assert_true(sp is SplatSkin)
	assert_eq(sp.name, &"splat")
	for id in px.ids():
		assert_true(sp.has(id), "%s is drawn in Splat" % id)
		assert_eq(sp.size_of(id), px.size_of(id), "%s keeps Pixel's size" % id)
		assert_eq(sp.is_tile(id), px.is_tile(id), id)
		assert_gt(sp.frame_count(id), 0, id)
		assert_not_null(sp.texture(id, 0), "%s has a texture for any caller" % id)
	for id in PIXEL_TEST.REQUIRED + PIXEL_TEST.OPTIONAL + PIXEL_TEST.TILES:
		assert_true(sp.has(id), "%s (the Pixel id list)" % id)
	assert_eq(sp.ids().size(), px.ids().size(), "no id of its own")
	for id: StringName in [&"player", &"chaser", &"gem"]:
		assert_gt((sp as SplatSkin).point_count(id), 20, "%s is a cloud of its grid's cells" % id)
	assert_gt(sp.frame_count(&"player"), 2, "it moves smoothly (frames on the 2 s loop)")
	assert_eq(sp.frame_count(&"blast"), SplatSkin.LIFE_FRAMES)
	assert_eq(sp.tail_of(&"shot_dot_player"), 0.0, "every shot drawn centred")
	assert_eq(sp.wall_rim(), {}, "a wall draws its own edges")
	assert_eq(sp.digest(), SplatSkin.make(px).digest(), "two makes are the same (the scatter is a hash, no RNG)")
	assert_eq(SplatArt.h01(17, 3), SplatArt.h01(17, 3))
	assert_ne(SplatArt.h01(17, 3), SplatArt.h01(18, 3))


func test_every_id_paints_into_a_canvas_and_the_arena() -> void:
	var sp := Skins.splat() as SplatSkin
	var c := Node2D.new()
	add_child_autofree(c)
	var src := GDScript.new()
	src.source_code = FAKE_ARENA
	src.reload()
	var arena: Node2D = src.new()
	add_child_autofree(arena)
	var seen := []
	c.draw.connect(func() -> void:
		for id in sp.ids():
			if sp.is_tile(id):
				sp.draw_tile(c, id, Rect2(0, 0, 96, 96))
			else:
				for f in [0, sp.frame_count(id) - 1]:
					sp.draw(c, id, Vector2(50, 50), 2.0, f)
					sp.draw_silhouette(c, id, Vector2(50, 50), 2.0, f, Color(1, 1, 1, 0.9))
				sp.draw_morph(c, &"mosaic", id, Vector2(50, 50), 2.0)
				assert_true(sp.draw_sparkle(c, id, Vector2(50, 50), 2.0, 0.5), "its own sparkle")
				assert_true(sp.draw_whole_morph(c, id, Vector2(50, 50), 2.0, 0, 0.4, Color.WHITE, Vector2(20, 20), false),
						"its own landing morph")
				sp.age = 0.3   # gathering: drawn point by point
				sp.draw(c, id, Vector2(50, 50), 2.0, 0)
				sp.age = NAN
			seen.append(id)
		sp.on_reveal("test", 0.0)
		sp.draw_overlay(c, Rect2(0, 0, 400, 300), 0.5))
	var floors := []
	arena.draw.connect(func() -> void:
		sp.draw_tile(arena, &"floor_a", arena.bounds)
		for i in arena.blocks.size():
			sp.draw_tile(arena, &"wall", arena.blocks[i])
		sp.draw_tile(arena, &"floor_a", Rect2(0, 0, 480, 120))   # a landing's partial floor
		floors.append(true))
	c.queue_redraw()
	arena.queue_redraw()
	await wait_process_frames(2)
	assert_eq(seen.size(), sp.ids().size(), "every id drawn")
	assert_eq(floors.size(), 1, "the floor, the walls and the reveal line drawn")
	assert_true(sp.live_floor(), "the walls lean with the view: the arena redraws each frame")


func test_roles_ui_panel_and_particle_are_splats() -> void:
	var sp := Skins.splat()
	assert_lt((sp.role(&"bg") as Color).get_luminance(), 0.05, "the dark ground")
	assert_eq(sp.role(&"player"), SplatArt.ACCENT, "the cyan player")
	for r: StringName in Skins.pixel().roles():
		assert_true(sp.role(r) is Color, "%s resolves in Splat" % r)
	var p := sp.ui_panel(false)
	assert_true(p is StyleBoxFlat, "dark glass, not a 9-slice")
	assert_lt((p as StyleBoxFlat).bg_color.get_luminance(), 0.1)
	assert_ne(sp.ui_panel(true), p, "the lit panel differs")
	assert_eq(sp.ui_panel(false), p, "cached")
	assert_not_null(sp.particle_texture())
	assert_eq(sp.particle_image().get_width(), SplatArt.GS, "one soft splat")
	assert_eq(sp.life_of(&"pop"), SplatSkin.DEATH_S, "a kill falls apart over 0.75 s")
	assert_eq(Skins.pixel().life_of(&"pop"), -1.0, "Pixel keeps its pop's own length")


func test_the_look_by_name_arg_and_console() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	assert_true(&"splat" in Skins.LOOKS, "the F2 console lists it")
	assert_true(&"splat" in Skins.PICKABLE)
	Skins.use_named(&"splat")
	assert_eq(Skins.current, Skins.splat())
	assert_eq(Skins.current_name(), &"splat")
	Skins.use_named(&"off")
	assert_null(Skins.current)
	var was_read: bool = Skins._args_read
	Skins._args_read = false
	Skins.read_args(PackedStringArray(["--look=splat"]))
	assert_true(Skins.current is SplatSkin, "--look=splat")
	Skins._args_read = was_read


func test_the_ui_is_minimals_kit_on_dark_glass_and_minimal_stays_paper() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	Skins.use(Skins.minimal())
	var paper_ink := CabinetArt.hex("#1e1424")
	var paper_card := MinimalArt.CARD
	Skins.use(Skins.splat())
	assert_eq(Skins.ui_kit(), &"splat")
	assert_true(CabinetArt.minimal(), "the vector kit dresses it")
	assert_true(CabinetArt.splat())
	assert_true(MinimalArt.dark())
	assert_gt(CabinetArt.hex("#1e1424").get_luminance(), 0.8, "the kit's ink is light type on glass")
	assert_ne(CabinetArt.hex("#1e1424"), paper_ink)
	assert_lt(MinimalArt.CARD.get_luminance(), 0.1, "a card is dark glass")
	assert_eq(UiTheme.pixel_font(), UiTheme.sans_font(), "the cabinet's type is the sans")
	assert_ne(ArcadePaint.texture("m67_test", func() -> Image: return Image.create(1, 1, false, Image.FORMAT_RGBA8)), null)
	assert_eq(MinimalCards.tier_rule()[&"rare"], SplatArt.GOLD, "the cards' rules take the kit's colours")
	# Minimal's own world (a Minimal tape under Splat) is drawn on paper, the kit put back after.
	var c := Node2D.new()
	add_child_autofree(c)
	var during := []
	c.draw.connect(func() -> void:
		Skins.minimal().draw(c, &"player", Vector2(40, 40), 2.0, 0)
		during.append(MinimalArt.dark()))
	c.queue_redraw()
	await wait_process_frames(2)
	assert_eq(during, [true], "the dark kit is back after Minimal's draw")
	assert_true(MinimalSkin._paper(), "it was dark")
	assert_eq(MinimalArt.CARD, paper_card, "and Minimal draws on paper")
	MinimalArt.use_kit(true)
	Skins.use(Skins.minimal())
	assert_false(MinimalArt.dark(), "back to Minimal: paper")
	assert_eq(CabinetArt.hex("#1e1424"), paper_ink)
	Skins.use(Skins.pixel())
	assert_eq(CabinetArt.hex("#1e1424"), Color.html("#1e1424"), "Pixel's kit untouched")


func test_a_new_piece_runs_the_scan_line_once() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	Skins.land_look(&"splat")
	var sp := Skins.current as SplatSkin
	sp._sweeps.clear()
	Skins.reveal(&"player", 0.0, 10.0)
	assert_eq(sp.sweeps().size(), 1, "the player landed: one pass")
	assert_eq(String(sp.sweeps()[0][1]), "player", "tagged with what landed")
	assert_true(sp.overlay_live(10.5), "on screen while it passes")
	assert_false(sp.overlay_live(10.0 + SplatSkin.SWEEP_S + 0.1), "gone after its pass")
	Skins.reveal(&"player", 0.0, 11.0)
	assert_eq(sp.sweeps().size(), 1, "a piece already landed runs no new pass")
	Skins.land_ui()
	assert_eq(sp.sweeps().size(), 2, "the frame landing runs one")
	assert_eq(Skins.pixel().overlay_live(), false, "Pixel has no scan line")


func test_a_body_gathers_over_spawn_s() -> void:
	var sp := Skins.splat() as SplatSkin
	assert_eq(SplatSkin.SPAWN_S, 0.9, "the owner's 0.9 s")
	assert_eq(SplatSkin.KZ, 0.045, "the mockup's wall lean")
	var c := Node2D.new()
	add_child_autofree(c)
	assert_almost_eq(sp._age_of(c), 0.0, 0.05, "a body is new at its first draw in Splat")
	c.set_meta(&"sp_t0", RunState.real_time() - 2.0)
	assert_gt(sp._age_of(c), SplatSkin.SPAWN_S, "and whole after SPAWN_S")
	sp.age = 0.2
	assert_eq(sp._age_of(c), 0.2, "a tape hands the age in")
	sp.age = NAN


func test_reduce_flashing_stills_the_film_and_softens_the_flash() -> void:
	SaveGame.state().settings["reduce_flashing"] = false
	var still := SplatSkin.phase(0.0)
	assert_ne(SplatSkin.phase(10.0), still, "the film drifts")
	var loud := SplatSkin.silhouette_alpha(0.9)
	assert_gt(SplatArt.ui_phase(10.0), 0.0)
	SaveGame.state().settings["reduce_flashing"] = true
	assert_eq(SplatSkin.phase(10.0), SplatSkin.phase(0.0), "the film is still")
	assert_eq(SplatArt.ui_phase(10.0), 0.0, "the chrome's foil is still")
	assert_lt(SplatSkin.silhouette_alpha(0.9), loud, "a soft lift only")
	var c := Node2D.new()
	add_child_autofree(c)
	assert_eq((Skins.splat() as SplatSkin)._hit(c), 0.0, "no hit tear")


func test_the_mascot_is_a_cloud_in_splat() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	Skins.use(Skins.splat())
	assert_false(Skins.pixel_mascot(), "no chunky pixel view in Splat")
	assert_false(Skins.minimal_mascot())
	assert_true(Skins.splat_mascot())
	var body := MascotBody.make(&"blob")
	add_child_autofree(body)
	var before := SplatSkin.count
	body.queue_redraw()
	await wait_process_frames(2)
	if body is CreatureBody:
		assert_gt(SplatSkin.count, before, "drawn as splats")
	Skins.use(Skins.pixel())
	assert_false(Skins.splat_mascot())


func test_tools_never_pick_splat_on_their_own() -> void:
	var sp := ChangeDB.get_change(&"look_splat")
	var mn := ChangeDB.get_change(&"look_minimal")
	var px := ChangeDB.get_change(&"look_pixel")
	assert_false(sp.unbuilt, "built")
	assert_true(sp.tools_skip)
	var RunHash: Script = load("res://tools/run_hash.gd")
	assert_eq(RunHash.call(&"_tool_pickable", [px, mn, sp]), [px], "the refs' answer stays Pixel")
	assert_eq(RunHash.call(&"_tool_pickable", [sp]), [sp], "named alone, it is the one")


func test_a_tape_draws_in_splat() -> void:
	var tp := TapePlayer.new()
	add_child_autofree(tp)
	tp.look = &"splat"
	if not Skins.disabled:
		assert_eq(tp.drawn_look(), &"splat")
		assert_true(tp._skin() is SplatSkin)
	Skins.use(Skins.splat())
	tp.look = &""
	if not Skins.disabled:
		assert_eq(tp.drawn_look(), &"splat", "a tape follows the game's look")


func test_a_kill_pop_lives_as_long_as_its_fall_apart() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var pop := KillPop.new()
	pop.body_id = &"chaser"
	add_child_autofree(pop)
	Skins.use(Skins.pixel())
	assert_eq(pop._lifetime(), KillPop.LIFETIME)
	Skins.use(Skins.splat())
	assert_eq(pop._lifetime(), SplatSkin.DEATH_S)
	pop.queue_redraw()
	await wait_process_frames(2)
	assert_true(is_instance_valid(pop), "still falling apart after two frames")
