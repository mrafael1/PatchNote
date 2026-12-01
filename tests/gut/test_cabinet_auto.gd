extends GutTest
## M48.6e: the cabinet's Auto dock (PLAN 0.9.2 "On the view", "In the deck", "Packs and cards").
## The XP bar on the view's bottom edge (LV n, the segmented fill, the hint, the gems flying in);
## the Auto dock in the deck where the rail's ITEMS module was (cartridges with level LEDs, READY
## and MAX, round-top passive tokens, "+ GUN" / "+ PASSIVE" inside a free slot, the next-evolve
## hint); the level-up drawn as A's cards, one shape per kind (cartridge, token, forge), the text
## inside the box, never "lv 6 > 6", the same offers as the flat panel; the evolve moment (the
## parents rise over a forge and meet, the flash, the EVOLVED! stamp, the evolved cartridge
## drops into the dock); the HOTFIX slip inside its cartridge; no ray; reduce flashing leaves
## fades only. Hosts here are tool hosts on an inert save (never live, no window change).

const Fixtures := preload("res://tests/gut/fixtures.gd")
const S8 := &"s2_02_day_one"
const TEST_LOG := "user://m48_6e_test/t.jsonl"

var _was: ArtSkin
var host: GameHost
var game: Main
var runner: PathRunner
var panel: PickPanel
var cab: CabinetFrame


func before_each() -> void:
	_was = Skins.current
	Telemetry.log_path = TEST_LOG


func after_each() -> void:
	await _drop()
	Telemetry.log_path = Telemetry.DEFAULT_PATH
	if FileAccess.file_exists(TEST_LOG):
		DirAccess.remove_absolute(TEST_LOG)
	Skins.disabled = false
	Skins.use(_was)
	Skins.reset_reveal(false)
	SaveGame.set_setting("reduce_flashing", false)
	Main.next_seed = -1


func _drop() -> void:
	if host != null and is_instance_valid(host):
		host.queue_free()
	host = null
	cab = null
	await wait_physics_frames(3)
	RunState.invincible = false
	RunState.clear_pauses()
	CampaignDB.active = false
	CampaignDB.jumped = false
	SaveGame.go_inert()
	RunState.reset(0)
	RunState.world = null


func _engine_note() -> void:
	for e in get_errors():
		if e.contains_text("Camera2D overridden to physics process mode"):
			e.handled = true


## S8 on Auto in a tool host, seeded, `evolve` live, an input that does nothing. `pixel`: the
## cabinet on (the Pixel look), else the flat look.
func _auto(run_seed := 5, pixel := true) -> void:
	SaveGame.go_inert()
	Skins.use(null)
	Main.next_seed = run_seed
	assert_true(CampaignDB.answer_fork(&"fork_path", &"path_auto"))
	CampaignDB.active = true
	assert_true(CampaignDB.jump_to(S8))
	game = load("res://main.tscn").instantiate()
	host = GameHost.host_for_tools(game)
	add_child(host)
	if game.stage_card != null:
		game.stage_card.skip()
	await wait_physics_frames(2)
	RunState.invincible = true
	host.skip_handoff()
	for b: StringName in [&"cards", &"levelups", &"pickups", &"evolve"]:
		RunState.add_basic(b)
	await wait_physics_frames(2)
	game.player.set_input(Fixtures.ScriptedInput.new())
	runner = game.path_runner
	panel = game.pick_panel
	panel.input_delay = 0.0
	for w: StringName in [&"shotgun", &"nova", &"spiral"]:
		runner.announce(w)
	if pixel:
		Skins.use(Skins.pixel())
		_engine_note()
		assert_true(host.rail is CabinetFrame, "the cabinet is on")
		cab = host.rail as CabinetFrame
		host.relayout(Vector2(1600, 900))
		await wait_process_frames(2)
		cab.refresh()


## The guns [[id, rank], ...] and the passives [[id, level], ...].
func _kit(guns: Array, items: Array) -> void:
	var lo := runner.loadout()
	lo.slots.clear()
	lo.passives.clear()
	lo.items.clear()
	for g: Array in guns:
		lo.set_weapon(g[0], g[1])
	for it: Array in items:
		lo.add_item(it[0])
		for k in int(it[1]) - 1:
			lo.level_item(it[0])
	await wait_physics_frames(1)
	if cab != null:
		cab.refresh()


## A level-up now, open and live.
func _level_up() -> PickOffer:
	runner.want_pick()
	runner._open_offer()
	panel._unlock()
	if cab != null:
		cab.refresh()
	return panel.offer


func _step(n: int, dt := 0.1) -> void:
	for i in n:
		cab.levels._process(dt)
		panel._process(dt)


# --- 1. The XP bar --------------------------------------------------------------------------------

func test_the_xp_bar_fills_toward_the_next_level() -> void:
	await _auto()
	var xp := cab.xp
	assert_not_null(xp)
	assert_true(xp.shown(), "the bar shows on Auto in the cabinet")
	var meter: RefCounted = runner.meter()
	var need := int(meter.call(&"next_need"))
	assert_gt(need, 1)
	meter.set(&"gems", int(meter.get(&"gems")) + need / 2)
	cab.refresh()
	assert_eq(xp.level(), runner.level())
	assert_eq(xp.plate_text(), "LV %d" % runner.level())
	assert_almost_eq(xp.fill(), float(meter.call(&"progress")), 0.0001, "the fill is the meter's progress")
	assert_gt(xp.fill(), 0.0)
	assert_eq(xp.lit_segments(), ceili(xp.fill() * CabinetXp.SEGMENTS - 0.0001))
	assert_eq(xp.pct_text(), "%d%%" % roundi(xp.fill() * 100.0))
	assert_eq(xp.hint(), ["NEXT LEVEL: PICK 1 OF 3", false])
	# On the view's bottom edge, inside the view; the fill inside the well.
	var r := xp.rects()
	var view: Rect2 = cab.layout.view
	assert_true(view.encloses(r.bar), "the bar inside the view")
	assert_gt((r.bar as Rect2).position.y, view.position.y + view.size.y * 0.85, "along its bottom edge")
	assert_true((r.track as Rect2).encloses(r.fill))
	assert_true(view.encloses(Rect2(r.hint_at, Vector2(1, 1))), "the hint over the bar")
	# A level-up waiting: UP! in gold.
	runner.want_pick()
	cab.refresh()
	assert_eq(xp.pct_text(), "UP!")
	# The flat look: no bar.
	Skins.use(null)
	await wait_process_frames(2)
	assert_false(xp != null and is_instance_valid(xp) and xp.shown(), "no XP bar in the flat look")


func test_a_gem_flies_into_the_bar_unless_reduce_flashing() -> void:
	await _auto()
	var xp := cab.xp
	EventBus.pickup_taken.emit(&"gem", &"")
	assert_eq(xp.flights.size(), 1, "the gem flies")
	EventBus.pickup_taken.emit(&"heart", &"")
	assert_eq(xp.flights.size(), 1, "only gems")
	xp._process(1.0)
	assert_eq(xp.flights.size(), 0, "and lands")
	SaveGame.set_setting("reduce_flashing", true)
	EventBus.pickup_taken.emit(&"gem", &"")
	assert_eq(xp.flights.size(), 0, "reduce flashing: nothing flies")


# --- 2. The dock ----------------------------------------------------------------------------------

func test_the_dock_holds_cartridges_tokens_and_free_slots() -> void:
	await _auto()
	var dock := cab.auto_dock
	assert_true(dock.shown(), "the Auto dock shows")
	assert_false(cab.dock.shown(), "not the Arcade dock")
	assert_null(cab.modules, "the rail's ITEMS module is not docked (M48.6f: no rail module at all)")
	await _kit([[&"pistol", 3], [&"shotgun", 6]], [[&"might", 2]])
	var ts := dock.tiles()
	assert_eq(ts.size(), 5, "3 gun slots + 2 passive slots")
	assert_eq([ts[0].kind, ts[0].id, ts[0].rank, ts[0].max], [&"weapon", &"pistol", 3, false])
	assert_eq([ts[1].kind, ts[1].id, ts[1].rank, ts[1].max], [&"weapon", &"shotgun", 6, true], "MAX at the cap")
	assert_eq([ts[2].kind, ts[2].label], [&"empty", "GUN"])
	assert_eq([ts[3].kind, ts[3].id, ts[3].rank], [&"pas", &"might", 2], "the passive token")
	assert_eq([ts[4].kind, ts[4].label], [&"empty_pas", "PASSIVE"])
	# In the deck, right of the camera, no two cartridges overlapping; a free slot's word inside it.
	var deck: Rect2 = cab.layout.deck
	assert_true(deck.grow(1.0).encloses(dock.rect()), "the dock in the deck")
	assert_gt(dock.rect().position.x, (cab.layout.host as Rect2).end.x - 1.0, "right of the camera (M64.10: the caption is on the arena)")
	var rs := dock.tile_rects()
	var keys := rs.keys()
	for i in keys.size():
		for j in range(i + 1, keys.size()):
			assert_false((rs[keys[i]] as Rect2).intersects(rs[keys[j]]), "slot %s / slot %s" % [keys[i], keys[j]])
	var size := CabinetLayout.text_px(2, cab.s())
	for t: Dictionary in ts:
		var r: Rect2 = rs[int(t.slot)]
		if String(t.label) != "":
			var lr := dock.label_rect(r)
			assert_true(r.encloses(lr), "%s: the label inside its slot" % t.label)
			var fs := RailFrame.fit(t.label, size, lr.size.x, false, 11)
			assert_lte(RailFrame.text_w(t.label, fs), lr.size.x + 0.5, "%s fits its slot" % t.label)
		else:
			assert_true(r.encloses(dock.name_rect(t, r)), "%s: its name inside its cartridge" % t.name)
	assert_true(deck.grow(1.0).encloses(dock.hint_rect()), "the hint in the deck")
	dock.queue_redraw()
	await wait_process_frames(1)


func test_ready_marks_the_gun_that_evolves_and_the_hint_names_the_pair() -> void:
	await _auto()
	var dock := cab.auto_dock
	await _kit([[&"pistol", 4]], [[&"haste", 1]])
	var h := dock.hint()
	assert_eq(h.chip, "", "not yet: the pistol is below the cap")
	assert_eq(h.rows[0].t, "Next evolve:")
	assert_eq(h.pair, "Pistol + Haste > Minigun")
	assert_eq([h.rows[1].t, h.rows[2].t], ["Pistol + Haste", "> Minigun"], "the pair on two rows")
	assert_false(dock.tiles()[0].ready)
	await _kit([[&"pistol", 6]], [[&"haste", 1]])
	assert_false(runner.evolve_option().is_empty())
	var t0: Dictionary = dock.tiles()[0]
	assert_true(t0.ready, "READY on the gun the next level evolves")
	assert_true(t0.max)
	h = dock.hint()
	assert_eq(h.chip, "READY")
	assert_eq(h.pair, "Pistol + Haste > Minigun")
	var box := dock.hint_rect()
	var ts := CabinetLayout.text_px(2, cab.s())
	for row: Dictionary in h.rows:
		assert_gte(RailFrame.fit(row.t, ts, box.size.x, false, 11), ts - 4, "%s: legible in the hint box" % row.t)
	assert_eq(cab.xp.hint(), ["EVOLVE NEXT: PISTOL + HASTE > MINIGUN", true], "the bar's hint turns pink")


# --- 3. The level-up ------------------------------------------------------------------------------

func test_a_level_up_draws_the_three_card_kinds_inside_their_boxes() -> void:
	await _auto()
	var levels := cab.levels
	await _kit([[&"pistol", 6], [&"shotgun", 2]], [[&"haste", 1]])
	var told := int(cab.snap.path.items.next_choices)
	var o := _level_up()
	assert_true(panel.is_open())
	assert_true(panel.level_staged(), "the cabinet's level stage draws it")
	assert_eq(o.cards.size() + (1 if panel.has_evolve() else 0), told, "the bar's hint counted the choices right")
	assert_true(o.cards.size() >= 1)
	assert_true(panel.has_evolve(), "EVOLVE is offered")
	assert_eq(levels.specs.size(), o.cards.size() + 1, "every card and the forge card")
	assert_eq(panel._buttons.size(), levels.specs.size(), "each one takes a pick")
	assert_true(panel._cards_dressed.is_empty(), "no flat level card under the stage")
	for b: Button in panel._buttons:
		assert_ne(b.focus_mode, Control.FOCUS_NONE, "the hit areas are focusable")
	assert_true(panel.focused_choice() >= 0, "one card has the focus")
	var tiers := []
	for i in o.cards.size():
		var c: Dictionary = o.cards[i]
		var sp: Dictionary = levels.specs[i]
		var want: StringName = &"passive" if bool(c.get("item", false)) else &"common"
		if c.kind == PickOffer.HP or c.kind == PickOffer.BOOST:
			want = &"common"
		elif not bool(c.get("item", false)):
			want = WeaponDB.get_weapon(c.id).rarity
		assert_eq(sp.tier, want, "%s wears its kind's frame" % c.id)
		tiers.append(sp.tier)
		assert_eq(sp.key, CabinetPacks.key_label(i))
	var ev: Dictionary = levels.specs[-1]
	assert_eq(ev.tier, &"evo", "the forge card")
	assert_eq(ev.tags[0][0], "FORGE")
	assert_eq(ev.name, "MINIGUN")
	assert_eq(ev.text[0].opts[0], "Pistol 6 + Haste")
	# The text inside each card's paper box; every card inside the view; no "6 > 6".
	var a := cab.art()
	var view: Rect2 = cab.layout.view
	for i in levels.specs.size():
		var sp2: Dictionary = levels.specs[i]
		var at := levels.card_rect(i, levels.specs.size())
		assert_true(view.encloses(at), "card %d in the view" % i)
		var paper := CabinetCard.paper_rect(sp2, at.position, a)
		var tr := CabinetCard.text_rect(sp2, at.position, a, cab.s())
		assert_true(paper.grow(0.5).encloses(tr), "card %d: its text inside the box" % i)
		for row: Dictionary in sp2.text:
			for t: String in row.opts:
				assert_false(t.contains("6 > 6"), "card %d never says 6 > 6" % i)
	assert_eq(levels.header()[0], "LEVEL %d" % o.level)
	# The hit areas sit under the cards (the game view's coordinates).
	var hits := levels.hit_rects(levels.specs.size())
	for i in hits.size():
		var b := panel._buttons[i]
		assert_lt(b.position.distance_to(hits[i].position) + b.size.distance_to(hits[i].size), 0.01, "hit %d under its card" % i)
	# A key picks (headless: no flight, the pick lands at once).
	var before := runner.picks
	panel.choose(0)
	assert_false(panel.is_open())
	assert_eq(runner.picks, before + 1)


func test_an_upgrade_at_the_cap_reads_max_never_6_to_6() -> void:
	# PickOffer.candidate never offers a capped weapon today; the card still reads well if it did.
	var sp := CabinetLevels.spec_of({"id": &"pistol", "rank": 7, "kind": &"upgrade", "text": "x"}, 6, "1")
	assert_true(sp.max)
	assert_eq(sp.pips, [6, 6])
	assert_true(sp.tags.any(func(t: Array) -> bool: return t[0] == "MAX"))
	assert_eq(sp.text[-1].opts[0], "weapon · MAX")
	var up := CabinetLevels.spec_of({"id": &"pistol", "rank": 6, "kind": &"upgrade", "text": "x"}, 6, "1")
	assert_eq(up.text[-1].opts[0], "weapon · lv 5 > 6")
	assert_true(up.tags.any(func(t: Array) -> bool: return t[0] == "MAX"), "the pick that reaches the cap: MAX")
	var it := CabinetLevels.spec_of({"id": &"haste", "rank": 1, "kind": &"new", "item": true, "text": "x"}, 6, "2")
	assert_eq(it.tier, &"passive")
	assert_true(it.tags.any(func(t: Array) -> bool: return t[0] == "NEW"))


func test_the_cabinet_offers_what_the_flat_panel_offers() -> void:
	var seen := []
	for pixel: bool in [true, false]:
		await _auto(7, pixel)
		await _kit([[&"pistol", 3]], [[&"might", 1]])
		var ids := []
		for k in 3:
			var o := _level_up()
			for c: Dictionary in o.cards:
				ids.append("%s:%d" % [c.id, int(c.rank)])
			ids.append("evolve" if not o.evolve.is_empty() else "-")
			panel.choose(0)
			await wait_physics_frames(1)
		ids.append(runner.loadout().summary())
		seen.append(ids)
		await _drop()
	assert_eq(seen[0], seen[1], "the same offers, the same picks")


# --- 4. The evolve moment -------------------------------------------------------------------------

func test_the_evolve_moment_ends_with_the_evolved_cartridge_in_the_dock() -> void:
	await _auto()
	var levels := cab.levels
	var dock := cab.auto_dock
	await _kit([[&"shotgun", 2], [&"pistol", 6]], [[&"haste", 1]])
	var slot := dock.slot_of(&"pistol")
	assert_eq(slot, 1)
	_level_up()
	assert_true(panel.has_evolve())
	panel.beats = true
	panel.choose(panel.offer.cards.size())
	assert_true(levels.in_evolve(), "the moment plays")
	assert_true(panel.is_open(), "inside the pause")
	assert_almost_eq(panel._outro_total, CabinetLevels.EVO_TIME, 0.0001)
	assert_eq(levels.hidden_ids(), [&"pistol", &"haste"], "the two parents left the dock")
	cab.refresh()
	for t: Dictionary in dock.tiles():
		assert_eq(t.hidden, t.id in [&"pistol", &"haste"])
	var phases := {}
	var view: Rect2 = cab.layout.view
	var flashed := false
	for i in 45:
		_step(1)
		phases[levels.evolve_phase()] = true
		flashed = flashed or not levels._flash.is_empty()
		var st := levels.stamp_now()
		if not st.is_empty():
			assert_true(view.encloses(st[0]), "the stamp in the view")
			assert_true(view.encloses(st[1]), "the recipe line in the view")
		if not panel.is_open():
			break
	for p: StringName in [&"drop", &"up", &"spiral", &"hit", &"slam", &"home"]:
		assert_true(phases.has(p), "the %s beat played" % p)
	assert_true(flashed, "the hammer blow flashes")
	assert_false(panel.is_open(), "the pick lands at the end")
	assert_false(levels.in_evolve())
	assert_eq(levels.recipe_line(), "")
	panel.beats = false
	cab.refresh()
	assert_eq(runner.evolutions.size(), 1)
	var t1: Dictionary = dock.tiles()[slot]
	assert_eq([t1.kind, t1.id, t1.hidden], [&"evo", &"minigun", false], "the evolved cartridge in the pistol's slot")
	assert_eq(t1.name, "MINIGUN")
	assert_string_ends_with(String(t1.rate), "/S", "its shots a second")


func test_no_ray_and_reduce_flashing_leaves_fades_only() -> void:
	await _auto()
	var levels := cab.levels
	assert_eq(levels.get_child_count(), 0, "the stage draws itself")
	for path: String in ["res://ui/cabinet/cabinet_levels.gd", "res://ui/cabinet/cabinet_auto_dock.gd", "res://ui/cabinet/cabinet_xp.gd",
			"res://systems/skins/art/auto_paint.gd"]:
		var body := ""
		for line: String in FileAccess.get_file_as_string(path).split("\n"):
			body += line.split("#")[0] + "\n"
		var word := RegEx.create_from_string("(?i)(^|[^a-z])(rays?|halos?|beams?)([^a-z]|$)")
		assert_null(word.search(body), "no ray, halo or beam in %s" % path)
	SaveGame.set_setting("reduce_flashing", true)
	await _kit([[&"pistol", 6]], [[&"haste", 1]])
	_level_up()
	panel.beats = true
	assert_almost_eq(levels.outro_for(0), CabinetPacks.OUTRO_REDUCE, 0.0001)
	panel.choose(panel.offer.cards.size())
	assert_almost_eq(panel._outro_total, CabinetLevels.EVO_REDUCE, 0.0001, "a short fade")
	for i in 30:
		_step(1)
		assert_true(levels._parts.is_empty() and levels._rings.is_empty() and levels._flash.is_empty(), "fades only")
		assert_lt(levels._shake_t, 0.0, "no shake")
		var ps := levels.parents_now()
		for p: Array in ps:
			assert_eq(float(p[1]), 2.0, "the parents fade in place, they do not fly")
		if not panel.is_open():
			break
	assert_false(panel.is_open())
	panel.beats = false
	cab.refresh()
	assert_eq(cab.auto_dock.tiles()[0].kind, &"evo")


# --- 5. The live nerf -----------------------------------------------------------------------------

func test_the_hotfix_slip_sits_inside_its_cartridge() -> void:
	await _auto()
	var dock := cab.auto_dock
	await _kit([[&"pistol", 6]], [[&"haste", 1]])
	runner._take_evolve(runner.loadout(), runner.evolve_option())
	assert_true(runner.arm_nerf(1.0))
	runner._land_nerf()
	cab.refresh()
	var t: Dictionary = dock.tiles()[0]
	assert_eq([t.kind, t.nerfed], [&"evo", true])
	var r: Rect2 = dock.tile_rects()[0]
	var slip := dock.slip_rect(r)
	assert_true(r.encloses(slip), "the slip inside its cartridge")
	assert_gte(slip.end.x, r.end.x - 2.0 * cab.art(), "against its right edge")
	assert_false(slip.intersects(dock.name_rect(t, r)), "never over its name")
	assert_gt(slip.position.y, r.position.y + AutoPaint.BY * cab.art(), "under its top edge (the tags)")
	assert_eq(dock.hint().chip, "HOTFIXED")
	dock.queue_redraw()
	await wait_process_frames(1)
