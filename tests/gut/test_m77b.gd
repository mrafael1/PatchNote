extends GutTest
## M77b, the polish review: the small fixes it made. Every module icon centred in its window;
## the EVOLVED tab and the Evolve widget's EVO word whole (no border or bar through the letters);
## the room's word beats (FUSED, EVOLVED) drawn as LVL UP is; beats that land in the same moment
## (a level to the cap with Evolve slotted) play one after the other, not on top of each other;
## an ejected Evolve takes its EVOLVED tab with it, and its FORGE heart is once a run.
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m77b_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _boot(seed_n := 7) -> void:
	CardGame.next_seed = seed_n
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _slot(id: String, state := 0) -> CardModule:
	assert_true(game.card.slot_in(id, -1, state), "slot %s" % id)
	return game.card.module(id)


func _box(b: KitBuf) -> Rect2i:
	var box := Rect2i()
	var first := true
	for y in b.h:
		for x in b.w:
			if b.filled(x, y):
				box = Rect2i(x, y, 1, 1) if first else box.merge(Rect2i(x, y, 1, 1))
				first = false
	return box


# --- the art ------------------------------------------------------------------------------------

func test_every_module_icon_is_centred_in_its_window() -> void:
	# Fails before M77b: Fusion (cols 1..12), Lucky 7 (2..15), Auto-fire and Level-up (rows 2..15),
	# Anticipation (rows 3..14).
	for id in CardModules.ids():
		var box := _box(KitCard.icon(id, CardModules.tag_of(id)))
		var cx := box.position.x + (box.size.x - 1) / 2.0
		var cy := box.position.y + (box.size.y - 1) / 2.0
		assert_almost_eq(cx, 7.5, 0.5, "%s: centred across (cols %d..%d)" % [id, box.position.x, box.end.x - 1])
		assert_almost_eq(cy, 7.5, 0.5, "%s: centred down (rows %d..%d)" % [id, box.position.y, box.end.y - 1])
		assert_between(box.position.x, 1, 14, "%s: off the window's left edge" % id)
		assert_lte(box.end.x, 15, "%s: off the window's right edge" % id)
		assert_lte(box.end.y, 15, "%s: off the window's shaded bottom row" % id)


func test_the_evolved_tab_shows_the_whole_word() -> void:
	# Fails before M77b: the 9 px tab drew the 7 px letters at -1, cutting their top row.
	var tab := KitForge.evolved_tab()
	var word := KitArt.text_buf("EVOLVED", KitArt.ink())
	var ink := KitArt.ink()
	var lime := KitArt.c("lime", 4)
	for y in word.h:
		for x in word.w:
			if word.filled(x, y):
				assert_true(x + 2 < tab.w - 1 and y + 2 >= 1 and y + 2 < tab.h - 1, "letter px %d,%d inside the border" % [x, y])
	# One px of lime between the border and the letters, top and bottom.
	for x in range(1, tab.w - 1):
		assert_eq(tab.img.get_pixel(x, 1), lime, "row 1 is the tab's lime (x %d)" % x)
		assert_eq(tab.img.get_pixel(x, tab.h - 2), lime, "the row over the bottom border too (x %d)" % x)
	assert_eq(tab.img.get_pixel(0, 0), ink)


func test_the_evolve_widget_word_sits_in_its_plate_not_across_the_bar() -> void:
	# Fails before M77b: the white "EVO" was drawn across the 3 px rank bar.
	var g := KitBuf.new(KitCard.WW, KitCard.WH)
	KitForge.widget(g, "evolve", {"gun": "pistol", "frac": 1.0, "evolved": true, "lamps": [true, false, false], "open": 1}, 0.0)
	var plate := Rect2i(7, 21, 50, 7)
	var whites := 0
	for y in range(18, 31):
		for x in KitCard.WW:
			if g.img.get_pixel(x, y) == Color.WHITE:
				whites += 1
				assert_true(plate.has_point(Vector2i(x, y)), "a letter px at %d,%d sits in the plate" % [x, y])
	assert_gt(whites, 10, "the word is drawn")


func test_the_word_beats_are_drawn_as_lvl_up_is() -> void:
	# LVL UP: the light tone on the ramp's darkest shadow, outlined in ink. The word beats used a
	# flat ink shadow (and a white highlight), so they read as another family.
	for spec: Array in [["FUSED", "magenta"], ["EVOLVED", "lime"]]:
		var b := LevelBeat.word_buf(spec[0], spec[1])
		var shadow := 0
		for y in b.h:
			for x in b.w:
				if b.img.get_pixel(x, y) == KitArt.c(spec[1], 1):
					shadow += 1
		assert_gt(shadow, 10, "%s has its ramp's shadow" % spec[0])


# --- the beats ----------------------------------------------------------------------------------

func test_a_fusion_with_evolve_plays_its_beats_one_after_the_other() -> void:
	# Fails before M77b: two beats made in the same moment were drawn at the same spot. M77c: a
	# level no longer evolves (Evolve has no rank condition), so the pair is FUSED then EVOLVED
	# (the fused gun evolves at once).
	await _boot()
	var lo := game.loadout()
	lo.clear()
	lo.replace_slot(0, &"pistol", 1)
	lo.set_weapon(&"laser", 1)
	lo.active = 0
	game.lend_magazines()
	_slot("evolve", CardModule.PROTOTYPE)
	await wait_physics_frames(int(LevelBeat.LIFE * 60) + 20)   # the pistol's own EVOLVED is gone
	var before: Array[Node] = []
	for n in game._ui.get_children():
		if n is LevelBeat:
			before.append(n)
	var f := _slot("fusion", CardModule.PROTOTYPE)
	assert_true(bool(f.call(&"try_fuse")))
	await wait_physics_frames(3)
	var beats: Array[LevelBeat] = []
	for n in game._ui.get_children():
		if n is LevelBeat and not n in before:
			beats.append(n as LevelBeat)
	assert_eq(beats.size(), 2, "a FUSED and an EVOLVED")
	if beats.size() == 2:
		assert_eq(beats[0].word, "FUSED")
		assert_eq(beats[1].word, "EVOLVED")
		assert_gt(beats[1].delay, LevelBeat.LIFE - 0.4, "the second waits for the first to fade (FUSED lives longer: a MAX-style beat)")
		assert_lt(beats[1].since(), 0.0, "and is not drawn yet")
		assert_false(beats[1].ring_shown())


func test_a_lone_beat_starts_at_once() -> void:
	await _boot()
	var b := game.level_beat()
	assert_eq(b.delay, 0.0)
	await wait_physics_frames(2)
	assert_true(b.ring_shown())


# --- the eject ----------------------------------------------------------------------------------

func test_an_ejected_evolve_takes_its_tab_and_its_forge_heart_is_once_a_run() -> void:
	# Fails before M77b: the tab stayed on the widget after the eject, and an eject and re-slot of
	# Evolve overclocked gave the FORGE heart again.
	await _boot()
	_slot("level_up", CardModule.OVERCLOCKED)
	var h := Component.find(game.player, Health) as Health
	var hp0 := h.base_max_hp
	_slot("evolve", CardModule.OVERCLOCKED)
	await wait_physics_frames(2)
	assert_true(game.card.module("level_up").has_meta(&"card_evolved"))
	assert_eq(h.base_max_hp, hp0 + 1.0, "FORGE: +1 max heart")
	game.card.eject(game.card.find("evolve"))
	await wait_physics_frames(2)
	assert_false(game.card.module("level_up").has_meta(&"card_evolved"), "the tab goes with Evolve")
	_slot("evolve", CardModule.OVERCLOCKED)
	await wait_physics_frames(2)
	assert_true(game.card.module("level_up").has_meta(&"card_evolved"), "re-slotted, it evolves again")
	assert_eq(h.base_max_hp, hp0 + 1.0, "but the heart was once")
