extends GutTest
## M66: the Minimal look (PLAN 1.7's second look, the owner-approved mockup looks_v10/minimal.html).
## Every id Pixel draws, Minimal draws (same sizes, so a body is as big in both); every one paints
## into a canvas with no error; the look is reached by name, by `--look=minimal` and from the F2
## console; the cabinet's kit dresses in Minimal's paper while its UI is on and Pixel's kit is
## untouched otherwise; reduce flashing softens its flashes. The lints of test_pixel_skin cover
## the new files (systems/skins/): no RNG, no Tuning, no rules, no image files.

const PIXEL_TEST := preload("res://tests/gut/test_pixel_skin.gd")

var _was: ArtSkin
var _flash := false


func before_each() -> void:
	_was = Skins.current
	_flash = SaveGame.reduce_flashing()


func after_each() -> void:
	SaveGame.state().settings["reduce_flashing"] = _flash
	Skins.use(_was)


func test_minimal_draws_every_id_pixel_draws_at_pixel_sizes() -> void:
	var px := Skins.pixel()
	var mn := Skins.minimal()
	assert_true(mn is MinimalSkin)
	assert_eq(mn.name, &"minimal")
	for id in px.ids():
		assert_true(mn.has(id), "%s is drawn in Minimal" % id)
		assert_eq(mn.size_of(id), px.size_of(id), "%s keeps Pixel's size" % id)
		assert_eq(mn.is_tile(id), px.is_tile(id), id)
		assert_gt(mn.frame_count(id), 0, id)
		assert_not_null(mn.texture(id, 0), "%s has a texture for the morph and any caller" % id)
	for id in PIXEL_TEST.REQUIRED + PIXEL_TEST.OPTIONAL + PIXEL_TEST.TILES:
		assert_true(mn.has(id), "%s (the Pixel id list)" % id)
	assert_eq(mn.ids().size(), px.ids().size(), "no id of its own")
	assert_gt(mn.frame_count(&"player"), 2, "it moves smoothly (frames on the 2 s loop)")
	assert_eq(mn.frame_count(&"blast"), MinimalSkin.LIFE_FRAMES)
	assert_eq(mn.tail_of(&"shot_dot_player"), 0.0, "every shot drawn centred")
	assert_eq(mn.wall_rim(), {}, "a slab draws its own edges")
	assert_eq(mn.digest(), MinimalSkin.make(px).digest(), "two makes are the same")


func test_every_id_paints_into_a_canvas() -> void:
	var mn := Skins.minimal()
	var c := Node2D.new()
	add_child_autofree(c)
	var seen := []
	c.draw.connect(func() -> void:
		for id in mn.ids():
			if mn.is_tile(id):
				mn.draw_tile(c, id, Rect2(0, 0, 96, 96))
			else:
				for f in [0, mn.frame_count(id) - 1]:
					mn.draw(c, id, Vector2(50, 50), 2.0, f)
					mn.draw_silhouette(c, id, Vector2(50, 50), 2.0, f, Color(1, 1, 1, 0.9))
				mn.draw_morph(c, &"mosaic", id, Vector2(50, 50), 2.0)
				mn.draw_morph(c, &"outline", id, Vector2(50, 50), 2.0)
				assert_true(mn.draw_sparkle(c, id, Vector2(50, 50), 2.0, 0.5), "its own sparkle")
			seen.append(id))
	c.queue_redraw()
	await wait_process_frames(2)
	assert_eq(seen.size(), mn.ids().size(), "every id drawn")


func test_roles_ui_panel_and_particle_are_minimals() -> void:
	var mn := Skins.minimal()
	assert_eq(mn.role(&"bg"), MinimalArt.BG, "paper")
	assert_eq(mn.role(&"player"), MinimalArt.PLAYER, "the teal player")
	for r: StringName in Skins.pixel().roles():
		assert_true(mn.role(r) is Color, "%s resolves in Minimal" % r)
	var p := mn.ui_panel(false)
	assert_true(p is StyleBoxFlat, "a hairline paper card, not a 9-slice")
	assert_eq((p as StyleBoxFlat).bg_color, MinimalArt.CARD)
	assert_ne(mn.ui_panel(true), p, "the lit card differs")
	assert_eq(mn.ui_panel(false), p, "cached")
	assert_not_null(mn.particle_texture())
	assert_eq(mn.main_color(&"player", Color.MAGENTA), MinimalArt.PLAYER)
	assert_eq(mn.main_color(&"no_such", Color.MAGENTA), Color.MAGENTA)


func test_the_look_by_name_arg_and_console() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	assert_true(&"minimal" in Skins.LOOKS, "the F2 console lists it")
	assert_true(&"minimal" in Skins.PICKABLE)
	Skins.use_named(&"minimal")
	assert_eq(Skins.current, Skins.minimal())
	assert_eq(Skins.current_name(), &"minimal")
	Skins.use_named(&"pixel")
	assert_eq(Skins.current, Skins.pixel())
	Skins.use_named(&"off")
	assert_null(Skins.current)
	assert_null(Skins.look(&"flat"))
	var was_read: bool = Skins._args_read
	Skins._args_read = false
	Skins.read_args(PackedStringArray(["--look=minimal"]))
	assert_true(Skins.current is MinimalSkin, "--look=minimal")
	Skins._args_read = was_read


func test_ui_kit_follows_the_look_and_its_ui_reveal() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	Skins.use(null)
	assert_eq(Skins.ui_kit(), &"")
	Skins.use(Skins.pixel())
	assert_eq(Skins.ui_kit(), &"pixel")
	assert_false(CabinetArt.minimal())
	Skins.use(Skins.minimal())
	assert_eq(Skins.ui_kit(), &"minimal")
	assert_true(CabinetArt.minimal())
	Skins.land_look(&"minimal")
	assert_eq(Skins.ui_kit(), &"", "held while it lands: the flat desktop")
	Skins.reveal_all()   # the landing's last cue (`skin all`)
	Skins.land_ui()      # the layout answer
	assert_eq(Skins.ui_kit(), &"minimal")


func test_the_kit_remaps_to_paper_only_in_minimal() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	Skins.use(Skins.pixel())
	var ink := CabinetArt.hex("#1e1424")
	assert_eq(ink, Color.html("#1e1424"), "Pixel's kit untouched")
	var font := UiTheme.pixel_font()
	Skins.use(Skins.minimal())
	var paper := CabinetArt.hex("#1e1424")
	assert_ne(paper, ink, "Minimal remaps the kit's ink")
	assert_gt(CabinetArt.hex("#fff8ec").get_luminance(), 0.8, "paper stays light")
	assert_ne(UiTheme.pixel_font(), font, "the cabinet's type is the sans")
	assert_eq(UiTheme.pixel_font(), UiTheme.sans_font())
	assert_ne(ArcadePaint.texture("m66_test", func() -> Image: return Image.create(1, 1, false, Image.FORMAT_RGBA8)), null)
	Skins.use(Skins.pixel())
	assert_eq(CabinetArt.hex("#1e1424"), ink, "back to Pixel: the kit is Pixel's again")


func test_reduce_flashing_softens_minimals_flashes() -> void:
	SaveGame.state().settings["reduce_flashing"] = false
	assert_eq(MinimalSkin.silhouette_alpha(0.9), 0.45)
	assert_eq(MinimalSkin.shard_count(), 7)
	assert_eq(MinimalSkin.blast_flash(), 0.9)
	SaveGame.state().settings["reduce_flashing"] = true
	assert_lte(MinimalSkin.silhouette_alpha(0.9), 0.25, "a soft lift only")
	assert_eq(MinimalSkin.shard_count(), 4, "fewer shards")
	assert_eq(MinimalSkin.blast_flash(), 0.5, "a half disc")


func test_the_mascot_is_flat_and_thin_in_minimal() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	Skins.use(Skins.minimal())
	assert_false(Skins.pixel_mascot(), "no chunky pixel view in Minimal")
	assert_true(Skins.minimal_mascot())
	var body := MascotBody.make(&"blob")
	add_child_autofree(body)
	if body is CreatureBody:
		assert_eq((body as CreatureBody)._line_w(), CreatureBody.MINIMAL_LINE_W)
	Skins.use(Skins.pixel())
	assert_true(Skins.pixel_mascot())
	assert_false(Skins.minimal_mascot())


func test_tools_never_pick_minimal_on_their_own() -> void:
	var mn := ChangeDB.get_change(&"look_minimal")
	var px := ChangeDB.get_change(&"look_pixel")
	var RunHash: Script = load("res://tools/run_hash.gd")
	assert_eq(RunHash.call(&"_tool_pickable", [px, mn]), [px], "the refs' answer stays Pixel")
	assert_eq(RunHash.call(&"_tool_pickable", [mn]), [mn], "named alone, it is the one")


func test_a_tape_draws_in_minimal() -> void:
	var tp := TapePlayer.new()
	add_child_autofree(tp)
	tp.look = &"minimal"
	if not Skins.disabled:
		assert_eq(tp.drawn_look(), &"minimal")
		assert_true(tp._skin() is MinimalSkin)
	Skins.use(Skins.minimal())
	tp.look = &""
	if not Skins.disabled:
		assert_eq(tp.drawn_look(), &"minimal", "a tape follows the game's look")
