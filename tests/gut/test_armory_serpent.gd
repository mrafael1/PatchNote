extends GutTest
## The armory's PASSIVES display over the exit door and the cable serpent on the upgrade pedestal.
## These fail on the tree before them: no KitSerpent, no KitTerm.passive_slot, no
## CardGame.buff_dock, the buff bar shown in the armory.
## The card run opens neither the save nor the log; the log is redirected anyway.

const TEST_LOG := "user://serpent_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.difficulty = Difficulty.EASY
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardGame.next_difficulty = -1


func after_each() -> void:
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	RunState.invincible = false
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	CardGame.next_difficulty = -1
	CardGame.dev_keys_override = -1
	SaveGame.go_inert()
	Telemetry.log_path = Telemetry.DEFAULT_PATH


func _boot_armory() -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = 7
	CardGame.next_room = "terminal"
	CardGame.next_difficulty = Difficulty.EASY
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


# --- the art ---------------------------------------------------------------------------------------

func test_the_pedestal_is_low_and_stands_on_the_floor_under_a_walkway() -> void:
	var w := KitTerm.REF_W
	var r := KitTerm.machine_rect(w)
	assert_eq(r, Rect2i(KitTerm.machine_at(w), KitTerm.MACHINE))
	assert_lt(KitTerm.MACHINE.y, 40, "a low server, not the old machine")
	assert_lt(r.end.y + 3, 288, "on the floor, its shadow too")
	# The serpent's head clears the landing mark under the hatch: a bought chip has room.
	assert_gt(r.position.y + KitSerpent.ORIGIN.y + KitSerpent.HEAD_AT.y, KitTerm.land_at(w).y + 8)
	var g := KitTerm.pedestal({"mode": "idle", "k": 0})
	assert_eq(Vector2i(g.w, g.h), KitTerm.MACHINE + Vector2i(0, 3))


func test_the_serpent_is_one_harness_of_three_twisted_wires() -> void:
	assert_eq(KitSerpent.strands().size(), 3, "three wires")
	# Along a straight run: every wire's colour, a zip tie, an ink line round the tube.
	var g := KitBuf.new(80, 20)
	KitSerpent.tube(g, KitSerpent.bez(Vector2(4, 10), Vector2(28, 10), Vector2(52, 10), Vector2(76, 10), 160, 0.0, 0.0))
	var seen := {}
	var ties := 0
	for x in range(4, 60):
		for y in range(5, 15):
			var c := g.at(x, y)
			if y == 7 and c == KitArt.c("grey", 3):
				ties += 1
			for i in 3:
				if c == KitSerpent.strands()[i][2]:
					seen[i] = true
	assert_eq(seen.size(), 3, "every wire shows")
	assert_gt(ties, 1, "zip ties")
	assert_eq(g.at(30, 5), KitArt.ink(), "the outline over it")
	assert_eq(g.at(30, 14), KitArt.ink(), "and under it")
	assert_eq(g.at(72, 10), KitArt.c("grey", 0), "the dark sleeve before the connector")


func test_the_module_station_wears_the_chips_teeth_colours() -> void:
	var w := KitTerm.REF_W
	var sa := KitTerm.station_at(w)
	var bare := KitTerm.wall(w, {"module": {"id": "auto_fire", "tag": "", "title": "AUTO-FIRE", "price": 1, "can": true, "sold": false}})
	var lit := KitTerm.wall(w, {"module": {"id": "auto_fire", "tag": "", "title": "AUTO-FIRE", "price": 1, "can": true, "sold": false, "edges": CardCombos.edge_colours("auto_fire")}})
	var e := CardCombos.edge_colours("auto_fire")
	assert_eq(lit.at(sa.x + 29, sa.y + 23), KitArt.c(e[0], 3), "the well's top contacts: the top teeth's colour")
	assert_eq(lit.at(sa.x + 29, sa.y + 62), KitArt.c(e[1], 3), "its bottom contacts: the bottom teeth's")
	assert_ne(bare.at(sa.x + 29, sa.y + 23), KitArt.c(e[0], 3))
	assert_eq(lit.at(sa.x + 12, sa.y + 30), KitArt.c(e[0], 3), "the lamp's upper half")
	assert_eq(lit.at(sa.x + 12, sa.y + 50), KitArt.c(e[1], 3), "its lower half")
	assert_eq(KitTerm.hatch_rect(w).end.y, KitTerm.WALL_H - 4, "the hatch opens on the floor line")


func test_the_rewire_panel_sits_low_under_the_passives() -> void:
	var w := KitTerm.REF_W
	var p := KitRewire.panel_rect(w)
	assert_gt(p.position.y, KitTerm.passives_at(w).y + KitTerm.PASSIVES.y, "the PASSIVES display stays in view over it")
	assert_lt(p.end.y, 288)
	assert_gt(p.position.x, KitTerm.WALLET.end.x, "the bits count stays in view left of it")
	for r: Rect2i in [KitRewire.SOCKET, KitRewire.CONFIRM, KitRewire.ROLL, KitRewire.SPEECH, KitRewire.LEAVE, Rect2i(KitRewire.CARDS_AT, KitRewire.CARD)]:
		assert_true(Rect2i(Vector2i.ZERO, KitRewire.PANEL).encloses(r), str(r))


func test_the_serpent_breathes_blinks_and_flicks_on_whole_pixels() -> void:
	var still := KitSerpent.body(0)
	var up := KitSerpent.body(1)
	assert_eq(Vector2i(still.w, still.h), KitSerpent.SIZE)
	assert_gt(still.count(), 2000, "the pile, the tail, the neck")
	assert_ne(still.img.get_data(), up.img.get_data(), "the breath moves it")
	# The lowest coil rests on the pedestal: its foot row is the same on both frames.
	var foot := KitSerpent.FOOT
	assert_eq(still.img.get_region(Rect2i(0, foot - 4, still.w, 6)).get_data(), up.img.get_region(Rect2i(0, foot - 4, up.w, 6)).get_data())
	# Every cable of the HUD's colours is in it.
	for name: String in ["lime", "orange", "cyan", "gold"]:
		var col := KitArt.c(name, 2)
		var found := false
		for y in still.h:
			for x in still.w:
				if still.at(x, y) == col:
					found = true
		assert_true(found, "a %s cable" % name)
	var dim := KitSerpent.head(0, 0)
	var bright := KitSerpent.head(2, 0)
	assert_eq(dim.count(), bright.count(), "the eyes' pulse changes colours only")
	assert_ne(dim.img.get_data(), bright.img.get_data())
	var out := KitSerpent.head(1, 2)
	assert_gt(out.count(), KitSerpent.head(1, 0).count(), "the tongue")
	var left := 0
	for y in out.h:
		for x in KitSerpent.SNOUT:
			left += int(out.filled(x, y))
	assert_gt(left, 3, "it flicks left of the snout, toward the player")
	assert_eq(KitSerpent.head(1, 0).img.get_region(Rect2i(0, 0, KitSerpent.SNOUT, out.h)).get_used_rect().size, Vector2i.ZERO, "tongue in: nothing there")


func test_the_passives_display_sits_over_the_door_between_the_machines() -> void:
	var w := KitTerm.REF_W
	var r := Rect2i(KitTerm.passives_at(w), KitTerm.PASSIVES)
	assert_gt(r.position.x, KitTerm.crt_rect().end.x + 9, "right of the computer's bezel")
	assert_lt(r.end.x, KitTerm.station_at(w).x, "left of the module socket")
	assert_lt(r.end.y, KitTerm.deploy_rect(w).position.y, "over the door's sign")
	assert_eq(r.position.x, KitTerm.crt_rect().end.x + 9 + KitTerm.PASSIVE_GAP, "close against the computer: the connectors bridge the gap")
	assert_lt(KitTerm.PASSIVE_GAP, 8)
	assert_eq(KitTerm.PASSIVE_SLOT, KitRoute.GLYPH * 2 + 6, "a glyph at 2x, a 1 px gutter, the rim, the ink line")
	assert_gt(KitTerm.PASSIVE_SLOT, KitRoute.CHIP, "larger than the bar's chip")
	for i in KitTerm.PASSIVE_SLOTS:
		assert_true(r.grow(-3).encloses(Rect2i(KitTerm.passive_slot_at(w, i), Vector2i(KitTerm.PASSIVE_SLOT, KitTerm.PASSIVE_SLOT_H))), "slot %d" % i)
	var empty := KitTerm.passive_slot([], [], [])
	var dark := empty.at(10, 10)
	assert_eq(dark.to_html(false), "0d181e", "a dark screen")
	assert_eq(empty.at(0, 10), KitArt.ink(), "a 1 px ink line")
	var rows: Array = BuffBar.glyph_of("timed", "QUICK-DRAW")
	var cy := KitArt.ramp("cyan")
	var bone := KitArt.ramp("bone")
	var lit := KitTerm.passive_slot(rows, bone, cy)
	# M98: the bar's chip, larger. Every glyph cell is a 2 x 2 block in the middle of the 16 x 16
	# seat, a 1 px gutter from the rim.
	var at := KitRoute.glyph_origin(rows)
	for j in KitRoute.GLYPH:
		for i in KitRoute.GLYPH:
			var gi := i - at.x
			var gj := j - at.y
			var ch := String(rows[gj])[gi] if gj >= 0 and gj < rows.size() and gi >= 0 and gi < String(rows[gj]).length() else "."
			var want: Color = {"#": bone[3], "+": bone[4], "-": bone[2]}.get(ch, dark)
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				assert_eq(lit.at(3 + i * 2 + q.x, 3 + j * 2 + q.y), want)
	assert_eq(lit.at(1, 10), cy[2], "the rim")
	assert_eq(lit.at(2, 10), dark, "the gutter")
	assert_eq(lit.at(17, 10), dark)
	# The same foot as the bar's chip: a link's three pips, a timed buff's time left.
	var link := KitTerm.passive_slot(rows, cy, cy, -1.0, false, "snap", 2, true)
	assert_eq(link.at(2, 18), cy[4])
	assert_eq(link.at(9, 18), cy[4])
	assert_eq(link.at(16, 18), cy[0], "two of three")
	assert_eq(link.at(18, 1), KitArt.c("gold", 4), "boosted: the gold corner")
	var timed := KitTerm.passive_slot(rows, cy, cy, 0.5)
	assert_eq(timed.at(1, 18), cy[4])
	assert_eq(timed.at(18, 18), KitArt.ink(), "half gone")
	assert_eq(KitTerm.passive_slot(rows, cy, cy, -1.0, false, "secret").at(1, 0), KitBuf.CLEAR, "a secret combo: cut corners")
	# M98.1: a level plate under each slot, inside the frame; gold when the link is boosted.
	for i in KitTerm.PASSIVE_SLOTS:
		var plate := Rect2i(KitTerm.passive_slot_at(w, i) + Vector2i(0, KitTerm.PASSIVE_SLOT_H + 1), Vector2i(KitTerm.PASSIVE_SLOT, KitTerm.PASSIVE_LEVEL_H))
		assert_true(r.grow(-3).encloses(plate), "plate %d" % i)
	assert_eq(KitTerm.passive_level(0).count(), KitTerm.passive_level(0).w * KitTerm.PASSIVE_LEVEL_H)
	var gold := KitArt.c("gold", 3)
	var has_gold := func(b: KitBuf) -> bool:
		for y in b.h:
			for x in b.w:
				if b.at(x, y) == gold:
					return true
		return false
	assert_false(has_gold.call(KitTerm.passive_level(0)))
	assert_true(has_gold.call(KitTerm.passive_level(4)))
	assert_ne(KitTerm.passive_level(4).img.get_data(), KitTerm.passive_level(12).img.get_data())
	var wall := KitTerm.wall(w, {})
	assert_eq(wall.at(r.position.x, r.position.y + 5), KitArt.ink(), "the frame is part of the wall")


# --- in the run ------------------------------------------------------------------------------------

func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	await wait_physics_frames(2)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await wait_physics_frames(2)


func test_f3_opens_the_key_stages_armory_too() -> void:
	CardGame.next_seed = 7
	CardGame.next_difficulty = Difficulty.EASY
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true
	assert_eq(game.stage_no, 0, "the KEY STAGE (shown as STAGE 1)")
	assert_lt(game.stage.boss, 0, "no boss here")
	CardGame.dev_keys_override = 1
	await _key(KEY_F3)
	assert_true(game.terminal.is_open, "F3: in its armory")


func test_a_bought_link_pulses_in_its_colour() -> void:
	await _boot_armory()
	var t := game.terminal
	assert_true(t.open_rewire())
	await wait_physics_frames(2)
	assert_true(t.rewire)
	assert_eq(t.link_fx_u(), 1.0, "nothing bought: no effect")
	game.bits = 999
	var ramp := String(t.link_card(1)["ramp"])
	assert_true(t.buy_link(1))
	assert_eq(t.link_fx["i"], 1)
	assert_eq(t.link_fx["ramp"], ramp, "the bought link's colour, not the next card's")
	assert_lt(t.link_fx_u(), 0.5, "running")
	assert_eq(t.link_fx_slots(), [] as Array[int], "no passive of that link held")
	game.buff_bar.add("snap", "OTHER", "", "auto_fire")
	game.buff_bar.add("snap", String(t.link_fx["tag"]), "+15%", "auto_fire")
	assert_eq(t.link_fx_slots(), [1] as Array[int], "the held passive it feeds blinks too")
	await wait_physics_frames(2)   # it draws without an error
	t.time_shift += int(CardTerminal.LINK_FX * 1000.0) + 1
	assert_eq(t.link_fx_u(), 1.0, "over")


func test_f3_goes_to_the_armory_and_f4_gives_bits_in_debug_builds_only() -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = 7
	CardGame.next_difficulty = Difficulty.EASY
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true
	assert_false(game.terminal.is_open)
	CardGame.dev_keys_override = 0   # an exported release build
	var had: int = game.bits
	await _key(KEY_F3)
	await _key(KEY_F4)
	assert_false(game.terminal.is_open, "a release build ignores F3")
	assert_eq(game.bits, had, "and F4")
	CardGame.dev_keys_override = 1
	await _key(KEY_F4)
	assert_eq(game.bits, had + CardGame.DEBUG_BITS)
	await _key(KEY_F3)
	assert_true(game.terminal.is_open, "F3: in the armory")
	assert_false(game.debug_armory(), "already there")
	CardGame.dev_keys_override = -1

func test_in_the_armory_the_buff_bar_is_the_walls_display() -> void:
	await _boot_armory()
	assert_true(game.terminal.is_open)
	game.buff_bar.add("snap", "RAPID LINK", "+15% FIRE RATE", "auto_fire")
	game._place_buff_bar()
	assert_false(game.buff_bar.visible, "the floating bar is gone")
	assert_eq(game.hud_links.bar, Rect2(), "and its jumpers")
	# The banner's next chip flies to the display's second slot, centred in it.
	var slot := Rect2(Vector2(game.room_at) + Vector2(KitTerm.passive_slot_at(game.terminal.size.x, 1)), Vector2(KitTerm.PASSIVE_SLOT, KitTerm.PASSIVE_SLOT_H))
	assert_eq(game.buff_dock(0), slot.position + Vector2(3, 4))
	assert_eq(game.terminal.passive_page(0), 0)
	for i in 4:
		game.buff_bar.add("snap", "LINK %d" % i, "", "auto_fire")
	assert_eq(game.terminal.passive_page(CardTerminal.PASSIVE_PAGE_MS), 1, "five buffs: a second page")
	await wait_physics_frames(2)   # it draws them without an error
	game.terminal.close()
	game._place_buff_bar()
	assert_true(game.buff_bar.visible, "out of the armory the bar is back")
	assert_eq(game.buff_dock(0), game.buff_bar.next_at(0))


func test_the_serpent_reacts_to_the_upgrade_and_holds_still_under_reduce_flashing() -> void:
	await _boot_armory()
	var t := game.terminal
	assert_eq(t.serpent_frame(5, true), {"breath": 0, "eye": 1, "tongue": 0}, "reduce_flashing: still")
	assert_eq(int(t.serpent_frame(0, false)["breath"]), 0)
	assert_eq(int(t.serpent_frame(8, false)["breath"]), 1, "a breath a second")
	assert_eq(int(t.serpent_frame(1, false)["tongue"]), 2, "the flick")
	assert_eq(int(t.serpent_frame(10, false)["tongue"]), 0)
	assert_true(game.card.slot_in("bank", 0, CardModule.PROTOTYPE))
	assert_true(t.load_bay(0))
	assert_eq(int(t.serpent_frame(0, false)["eye"]), 2, "a chip waits: bright eyes")
	game.bits = 999
	assert_true(t.buy(t.pick_index()), "CONFIRM still upgrades")
	assert_eq(int(t.serpent_frame(3, false)["tongue"]), 2, "the flash: the tongue stays out")
	assert_eq(int(t.serpent_frame(3, false)["eye"]), 0)
	assert_eq(int(t.serpent_frame(4, false)["eye"]), 2)
	var s := t.get_node(^"Serpent") as Node2D
	assert_eq(s.z_index, 1, "over the player (who walks behind the pedestal)")
	assert_false(s.z_as_relative)
