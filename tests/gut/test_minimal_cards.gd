extends GutTest
## M66.1: Minimal finished. The cabinet's big cards, packs, Auto cartridges and Survival pieces
## are drawn as paper in Minimal (MinimalCards, the mockup's L.card / L.pack / L.cell), so the
## Minimal kit bakes no pixel texture for a card any more; every piece paints with no error; a
## fuse and an evolve show their two parents; the flat HUD's labels over a paper arena are ink
## with no outline, and get their own look back after it.

var _was: ArtSkin
var _flash := false


func before_each() -> void:
	_was = Skins.current
	_flash = SaveGame.reduce_flashing()


func after_each() -> void:
	SaveGame.state().settings["reduce_flashing"] = _flash
	Skins.use(_was)


func _specs() -> Array:
	var out := [CabinetCard.spec_of({"id": &"pistol", "rarity": &"common", "rank": 3, "from": 2, "kind": &"upgrade"}, "1"),
			CabinetCard.spec_of({"id": &"launcher", "rarity": &"rare", "rank": 1, "kind": &"new"}, "2"),
			CabinetCard.fuse_spec({"id": &"prism", "a": &"shotgun", "b": &"laser", "rank": 4, "keeps": ["fan of lines"]}, "3"),
			CabinetCard.hand_spec({"id": &"shotgun", "title": "Shotgun", "rank": 4}),
			CabinetCard.fused_spec(&"prism", 4)]
	out.append({"tier": &"passive", "art": &"passive", "id": &"haste", "name": "HASTE", "rank": 2, "key": "1",
			"pips": [1, 2], "tags": [["NEW", "", ""]], "text": [{"opts": ["Fire rate up."], "c": &"ink"}]})
	out.append({"tier": &"evo", "art": &"evo", "id": &"minigun", "name": "MINIGUN", "rank": 0, "key": "2", "pips": [6, 6],
			"parent_ids": [&"pistol", &"haste"], "tags": [["FORGE", "", ""]],
			"text": [{"opts": ["Pistol 6 + Haste"], "c": &"evo"}, {"opts": ["A stream."], "c": &"ink"}]})
	return out


func _minimal_keys() -> int:
	var n := 0
	for k: String in ArcadePaint._tex.keys():
		if k.begins_with("mn|"):
			n += 1
	return n


func test_a_card_in_minimal_bakes_no_pixel_texture() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	Skins.use(Skins.minimal())
	assert_true(CabinetArt.minimal())
	var c := Node2D.new()
	add_child_autofree(c)
	var specs := _specs()
	var before := []   # (a lambda captures locals by value: an array carries the count out)
	var drawn := []
	c.draw.connect(func() -> void:
		before.append(_minimal_keys())
		for i in specs.size():
			CabinetCard.draw(c, specs[i], Vector2(10 + i * 4, 10), 3.0, 1.0, {"still": true})
			drawn.append(i)
		CabinetCard.draw(c, {}, Vector2(10, 10), 3.0, 1.0, {"back": true, "shade": 0.4})
		CabinetCard.draw(c, specs[0], Vector2(10, 10), 3.0, 1.0, {"sx": 0.5, "t": 3}))
	c.queue_redraw()
	await wait_process_frames(2)
	assert_eq(drawn.size(), specs.size(), "every card drawn")
	assert_eq(_minimal_keys(), before[0], "no baked pixel frame, art or overlay in Minimal")
	Skins.use(Skins.pixel())
	ArcadePaint._tex.erase("frame:common:0")
	c.queue_redraw()
	await wait_process_frames(2)
	assert_true(ArcadePaint._tex.has("frame:common:0"), "Pixel still draws its baked cards")


func test_every_paper_piece_paints() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	Skins.use(Skins.minimal())
	var c := Node2D.new()
	add_child_autofree(c)
	var done := []
	c.draw.connect(func() -> void:
		for s: Dictionary in _specs():
			MinimalCards.card(c, s, Rect2(0, 0, 216, 327), 3.0, 1.0, {})
			MinimalCards.card(c, s, Rect2(0, 0, 144, 218), 2.0, 1.0, {"small": true, "shade": 0.5})
		MinimalCards.back(c, Rect2(0, 0, 66, 78), 6.0, MinimalArt.CARD, 1.0)
		for t: StringName in [&"common", &"rare", &"epic", &"fuse", &"passive", &"evo"]:
			MinimalCards.mini(c, &"pistol", t, Rect2(0, 0, 72, 90))
		for o: Dictionary in [{}, {"tear": 0.5}, {"open": true}, {"open": true, "peek": 1.0}, {"alpha": 0.3}]:
			MinimalCards.pack(c, Rect2(0, 0, 90, 126), o)
		MinimalCards.strip(c, Rect2(0, 0, 90, 24))
		for t: Dictionary in [{"kind": &"weapon", "id": &"pistol", "rank": 3}, {"kind": &"weapon", "id": &"orbit", "rank": 6, "rare": true},
				{"kind": &"pas", "id": &"haste", "rank": 2}, {"kind": &"evo", "id": &"minigun", "rate": "30/S", "nerfed": true},
				{"kind": &"empty"}, {"kind": &"empty_pas"}]:
			MinimalCards.tile(c, t, Rect2(0, 0, AutoPaint.tile_w(t.kind) * 3, AutoPaint.H * 3), 3.0)
		for id: StringName in [&"ammo", &"battery", &"revolver", &"shotgun", &"no_such_gun"]:
			MinimalCards.icon(c, id, Vector2(40, 40), 1.5)
		MinimalCards.cell(c, Vector2(40, 40), 1.0, 0.1)
		MinimalCards.chip(c, Vector2.ZERO, "ready", 8, MinimalArt.DANGER)
		MinimalCards.word(c, Rect2(0, 0, 200, 48), "FUSED!", MinimalArt.PLAYER)
		done.append(true))
	c.queue_redraw()
	await wait_process_frames(2)
	assert_eq(done.size(), 1, "every piece drawn with no error")


func test_a_fuse_and_an_evolve_name_their_two_parents() -> void:
	var f := CabinetCard.fuse_spec({"id": &"prism", "a": &"shotgun", "b": &"laser", "rank": 4}, "1")
	assert_eq(f.parent_ids, [&"shotgun", &"laser"])
	var w := WeaponDB.get_weapon(&"prism")
	assert_eq(CabinetCard.fused_spec(&"prism", 4).parent_ids, Array(w.parents))
	var e := CabinetLevels.evolve_spec({"from": &"pistol", "catalyst": &"haste", "into": &"minigun", "rank": 6}, "1")
	assert_eq(e.parent_ids, [&"pistol", &"haste"])
	assert_eq(e.parents, [], "Pixel's art window still reads `parents` as before")


func test_flat_labels_over_paper_are_ink_without_outline() -> void:
	if Skins.disabled:
		pass_test("--skins=off")
		return
	var l := Label.new()
	add_child_autofree(l)
	l.add_theme_color_override(&"font_outline_color", Palette.OUTLINE)
	l.add_theme_constant_override(&"outline_size", 5)
	Skins.use(Skins.pixel())
	assert_false(Skins.paper_floor(), "Pixel's floor is not paper")
	Skins.use(Skins.minimal())
	Skins.land_look(&"minimal")   # the landing: the UI held, the floor not yet revealed
	assert_false(Skins.paper_floor(), "not before the arena lands")
	Skins.reveal_all()
	assert_true(Skins.paper_floor(), "the arena is paper")
	UiTheme.paper_labels([l, null], Skins.paper_floor())
	assert_eq(l.get_theme_color(&"font_color"), MinimalArt.INK, "white type turns ink")
	assert_eq(l.get_theme_constant(&"outline_size"), 0, "no outline on paper")
	UiTheme.paper_labels([l], Skins.paper_floor())
	assert_eq(l.get_theme_color(&"font_color"), MinimalArt.INK, "idempotent")
	UiTheme.paper_labels([l], false)
	assert_false(l.has_theme_color_override(&"font_color"), "its own colour back")
	assert_eq(l.get_theme_constant(&"outline_size"), 5, "its outline back")
