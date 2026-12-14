extends GutTest
## M137.2 (owner picks 2026-12-15): three secret pairs, card-wide (CLICK TO HOOK: Cursor + Grapple, the
## hook flies to the pointer and takes what lies there; COPY PASTE: Cursor + Crates, a dragged crate
## leaves a copy where it was picked up, once a room; IN TIME: Clock + Time-reload, a reload pressed on
## the beat is perfect); the legendary showcase's cables on the sockets' gold pins and its once-a-run
## memo across rooms; the Trainer's E reach 1.6 -> 2.1 tiles. Every test fails on the M137.1 tree (no
## such names, no GrappleHook.target, no Crates.paste, no Loadout.perfect_also, no LegendShow.pin_rect /
## cable_end / trace_rects; the reach was 1.6 tiles), except the showcase's once-a-run test, which
## guards the memo (it did not replay on the M137.1 tree either: PLAN 2.72).
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m137_2_check/runs.jsonl"

var game: CardGame


func before_each() -> void:
	SaveGame.go_inert()
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false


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


func _boot(clear := true) -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = 7
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true
	game.legend_show.manual = true
	if clear:
		await _kill_all()
		for p in get_tree().get_nodes_in_group(&"pickup"):
			p.get_parent().remove_child(p)
			p.queue_free()
		await wait_physics_frames(1)


func _foes() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


func _kill_all() -> void:
	for round_n in 3:
		for e in _foes():
			var h := Component.find(e, Health) as Health
			if h != null and not h.dead:
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position, &""))
		await wait_physics_frames(4)
	for p in get_tree().get_nodes_in_group(&"enemy_projectile"):
		p.queue_free()
	await wait_physics_frames(1)


func _slot(id: String, bay: int, state := 0) -> CardModule:
	assert_true(game.card.slot_in(id, bay, state), "slot %s in bay %d" % [id, bay])
	return game.card.module(id)


func _me() -> Vector2:
	return game.player.global_position


## A tough beetle at `off` from the player (500 HP), standing still (its process off: it waits there).
func _foe(off: Vector2) -> Node2D:
	game.room().cleared = false
	var foe := CardFoes.spawn("beetle", _me() + off) as Node2D
	await wait_physics_frames(2)
	var h := Component.find(foe, Health) as Health
	h.base_max_hp = 500.0
	h.hp_ratio = 1.0
	foe.global_position = _me() + off
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	return foe


func _hp(n: Node) -> float:
	return (Component.find(n, Health) as Health).hp()


# --- 1. the three pairs -------------------------------------------------------------------------

func test_the_three_pairs_form_card_wide_with_a_line_a_source_a_glyph_and_a_codex_cell() -> void:
	var pairs := {CardCombos.CLICK_TO_HOOK: ["cursor", "grapple"], CardCombos.COPY_PASTE: ["cursor", "crates"],
		CardCombos.IN_TIME: ["clock", "time_reload"]}
	assert_eq([CardCombos.CLICK_TO_HOOK, CardCombos.COPY_PASTE, CardCombos.IN_TIME], ["CLICK TO HOOK", "COPY PASTE", "IN TIME"])
	var cells := PatchBoard.entries_of(CardCombos.TABLE).map(func(e: Dictionary) -> String: return String(e["name"]))
	for name: String in pairs:
		var mem: Array = pairs[name]
		assert_eq(CardCombos.members(name), mem, name)
		assert_true(name in CardCombos.formed([mem[0], "gold", "", mem[1]]), "%s works card-wide (bays 0 and 3)" % name)
		assert_true(name in CardCombos.formed([mem[1], "", mem[0], ""]), "%s in any order" % name)
		assert_false(name in CardCombos.formed([mem[0], "", "", ""]), "%s needs both" % name)
		assert_false(CardCombos.legendary(name), "%s is a pair" % name)
		assert_false(CardCombos.snaps(name), "%s needs no touching bays" % name)
		assert_true(CardCombos.DESC.has(name) and String(CardCombos.DESC[name]).length() <= 22, "%s: its line" % name)
		assert_eq(CardCombos.source(name), "clock" if name == CardCombos.IN_TIME else "cursor")
		assert_true(KitRoute.GLYPHS.has(name), "%s has a glyph" % name)
		assert_true(name in cells, "%s has its CODEX cell" % name)
	assert_eq(CardCombos.TABLE.size(), 46)   # M138.2: MUTAGEN, GUN DOG, BLOWBACK, CTRL+Z; M138: QUANTIZE; M137.2: CLICK TO HOOK, COPY PASTE, IN TIME


# --- 2. CLICK TO HOOK -----------------------------------------------------------------------------

func test_click_to_hook_flies_to_the_pointer_over_the_enemy_on_its_way() -> void:
	await _boot()
	var cur := _slot("cursor", 0, CardModule.ONE)
	var gr := _slot("grapple", 3)
	var near := await _foe(Vector2(130, 0))
	var far := await _foe(Vector2(300, 6))
	var near_hp := _hp(near)
	cur.set(&"pointer", far.global_position + Vector2(10, -8))   # the pointer on the far one, not on its middle
	assert_true(bool(gr.call(&"throw")), "the key throws")
	var hook := gr.get(&"hook") as GrappleHook
	assert_eq(hook.target, far.global_position + Vector2(10, -8), "it flies to the pointer's point")
	assert_eq(int(gr.get(&"clicks")), 1)
	var caught: Node2D = null
	for i in 30:
		await wait_physics_frames(1)
		if not is_instance_valid(hook):
			break
		if hook.caught != null:
			caught = hook.caught
			break
	assert_eq(caught, far, "the enemy at the pointer is caught")
	assert_eq(_hp(near), near_hp, "the one on the way is flown over")
	assert_lt(_hp(far), 500.0, "the far one is bitten")


func test_click_to_hook_reels_the_thing_at_the_pointer_and_winds_back_on_nothing() -> void:
	await _boot()
	var cur := _slot("cursor", 1, CardModule.ONE)
	var gr := _slot("grapple", 2)
	# Nothing at the pointer: it stops there and winds back (no zip, no catch).
	var spot := _me() + Vector2(-200, 40)
	cur.set(&"pointer", spot)
	assert_true(bool(gr.call(&"throw")))
	var hook := gr.get(&"hook") as GrappleHook
	var furthest := 0.0
	for i in 40:
		await wait_physics_frames(1)
		if not is_instance_valid(hook):
			break
		furthest = maxf(furthest, hook.travelled)
	assert_almost_eq(furthest, spot.distance_to(_me() + Vector2(0, -6)), 2.0, "it went exactly as far as the pointer")
	assert_eq(int(gr.get(&"pulls")) + int(gr.get(&"zips")) + int(gr.get(&"reels")), 0, "nothing caught")
	# A pickup at the pointer: reeled in.
	gr.set(&"cooldown", 0.0)
	game._drop(&"gem", _me() + Vector2(0, 160))
	await wait_physics_frames(1)
	var gem: Pickup = null
	for p in get_tree().get_nodes_in_group(&"pickup"):
		gem = p as Pickup
	cur.set(&"pointer", gem.global_position + Vector2(12, 0))
	assert_true(bool(gr.call(&"throw")))
	for i in 10:
		await wait_physics_frames(1)
	assert_eq(int(gr.get(&"reels")), 1, "the gem at the pointer is reeled")


func test_without_a_pointer_on_the_floor_the_hook_is_the_plain_one() -> void:
	await _boot()
	var cur := _slot("cursor", 0, CardModule.ONE)
	var gr := _slot("grapple", 3)
	cur.set(&"pointer", Vector2(-5000, -5000))   # off the floor
	assert_eq(gr.call(&"click_point", _me()), Vector2.INF)
	assert_true(bool(gr.call(&"throw")))
	assert_eq((gr.get(&"hook") as GrappleHook).target, Vector2.INF, "a plain throw along the aim")
	assert_eq(int(gr.get(&"clicks")), 0)


# --- 3. COPY PASTE --------------------------------------------------------------------------------

## A crate of the room's own list on the tile `off` tiles from the player's; returns its node.
func _room_crate(crates: CardModule, off: Vector2i) -> CardCrate:
	var list: Array = crates.call(&"crates_of", game.room())
	list.clear()
	var t := Vector2i((_me() / Tuning.TILE).floor()) + off
	list.append([t.x, t.y, "", false])
	crates.call(&"_show", game.room())
	var s: Array = crates.call(&"standing")
	assert_eq(s.size(), 1)
	return s[0] as CardCrate


func _drag(cur: CardModule, crate: CardCrate, to: Vector2) -> void:
	cur.set(&"pointer", crate.global_position)
	await wait_physics_frames(1)
	cur.set(&"held", true)
	await wait_physics_frames(2)
	assert_eq(String(cur.get(&"grab_kind")), "crate", "the drag holds the crate")
	cur.set(&"pointer", to)
	await wait_physics_frames(3)
	cur.set(&"held", false)
	await wait_physics_frames(2)


func test_copy_paste_leaves_one_copy_where_the_crate_was_picked_up_once_a_room() -> void:
	await _boot()
	var cur := _slot("cursor", 0, CardModule.ONE)
	var crates := _slot("crates", 3, CardModule.ONE)
	var crate := await _room_crate(crates, Vector2i(3, -2))
	var from := crate.position
	var loot := RunState.loot_rng.state
	await _drag(cur, crate, from + Vector2(0, 2 * Tuning.TILE))
	var standing: Array = crates.call(&"standing")
	assert_eq(standing.size(), 2, "the crate and its copy")
	var copy: CardCrate = standing[1]
	assert_eq(copy.position, from, "the copy stands where the crate was picked up")
	assert_gt(crate.position.distance_to(from), Tuning.TILE * 1.5, "the crate itself was moved")
	assert_eq(int(cur.get(&"pastes")), 1)
	assert_eq(RunState.loot_rng.state, loot, "a paste draws nothing")
	var list: Array = crates.call(&"crates_of", game.room())
	assert_true(bool(crates.call(&"copy", list[1])), "the copy is marked in the room's list")
	# Once a room: a second drag pastes nothing.
	await _drag(cur, crate, crate.position + Vector2(2 * Tuning.TILE, 0))
	assert_eq((crates.call(&"standing") as Array).size(), 2, "once a room")
	assert_eq(int(cur.get(&"pastes")), 1)
	# The copy is a normal crate: shot open, its content is drawn on loot_rng as any crate's.
	crates.call(&"break_crate", copy)
	assert_ne(RunState.loot_rng.state, loot, "its loot drawn when it breaks")
	assert_eq(int(crates.get(&"broken")), 1)
	assert_eq((crates.call(&"standing") as Array).size(), 1)


func test_copy_paste_needs_the_crate_moved_and_keeps_both_on_their_own_tiles_across_rooms() -> void:
	await _boot()
	var cur := _slot("cursor", 1, CardModule.ONE)
	var crates := _slot("crates", 2, CardModule.ONE)
	var crate := await _room_crate(crates, Vector2i(-3, 2))
	var from := crate.position
	await _drag(cur, crate, from + Vector2(10, 0))   # let go on its own tile: no copy
	assert_eq((crates.call(&"standing") as Array).size(), 1, "not moved far enough: no copy")
	await _drag(cur, crate, from + Vector2(0, -2 * Tuning.TILE))
	assert_eq((crates.call(&"standing") as Array).size(), 2, "moved two tiles: its copy")
	var here := game.current
	var side: String = game.room().doors.keys()[0]
	game.enter_room(int(game.room().doors[side]), Stage.OPPOSITE[side])
	await wait_physics_frames(2)
	game.enter_room(here, side)
	await wait_physics_frames(2)
	var s: Array = crates.call(&"standing")
	assert_eq(s.size(), 2, "both stand again")
	assert_ne((s[0] as CardCrate).position, (s[1] as CardCrate).position, "on tiles of their own")
	assert_true((s[0] as CardCrate).position == from or (s[1] as CardCrate).position == from, "the copy on the pick-up tile")


# --- 4. IN TIME -----------------------------------------------------------------------------------

func test_in_time_a_reload_on_the_beat_is_perfect_and_one_off_it_is_not() -> void:
	await _boot()
	var clock := _slot("clock", 0)
	var tr := _slot("time_reload", 3)
	var w := game.loadout().current()
	var tick := 20.0 * Tuning.card_clock_period
	# On the beat, far before the gold window: perfect.
	w.spend_round()
	assert_true(game.reload_now())
	w.reload_ticks = 2
	assert_false(HotReload.in_gold(w))
	clock.set(&"test_t", tick + Tuning.card_clock_window * 0.5)
	assert_eq(game.loadout().press_reload(), &"perfect", "on the beat: perfect")
	assert_eq(int(tr.get(&"in_times")), 1)
	await wait_physics_frames(2)
	# Off the beat, outside the gold: the jam as before.
	w.spend_round()
	assert_true(game.reload_now())
	w.reload_ticks = 2
	clock.set(&"test_t", tick + 0.3)
	assert_eq(game.loadout().press_reload(), &"jam", "off the beat: no help")
	# Off the beat, in the gold: perfect as always.
	await wait_physics_frames(int(ceil((Tuning.hot_reload_jam_s + Tuning.card_reload_s) * 60.0)) + 30)
	w.spend_round()
	assert_true(game.reload_now())
	w.reload_ticks = HotReload.gold_from()
	assert_eq(game.loadout().press_reload(), &"perfect", "the gold window still rules")
	clock.set(&"test_t", -1.0)
	assert_eq(int(tr.get(&"in_times")), 1, "only the on-beat press outside the gold counts")


func test_in_time_needs_the_clock_on_the_card() -> void:
	await _boot()
	var tr := _slot("time_reload", 0)
	var w := game.loadout().current()
	w.spend_round()
	assert_true(game.reload_now())
	w.reload_ticks = 2
	assert_false(bool(tr.call(&"in_time")), "no pair: the beat does nothing")
	assert_eq(game.loadout().press_reload(), &"jam")
	tr.call(&"on_eject")
	assert_false(game.loadout().perfect_also.is_valid(), "ejected: the hook goes")


# --- 5. the showcase -------------------------------------------------------------------------------

func test_the_showcase_cables_and_traces_sit_on_the_sockets_gold_pins() -> void:
	var ls := LegendShow.new()
	ls.room = Rect2(160, 40, 432, 300)
	ls.tower_at = Vector2(10, 40)
	add_child_autofree(ls)
	for n in [3, 4]:
		for k in n:
			var sk := ls.socket_at(k, n)
			var end := ls.cable_end(k, n)
			var on_pin := false
			for i in LegendShow.PINS:
				var pin := LegendShow.pin_rect(sk, i, false)
				if end.x == pin.position.x - 1.0 and end.y >= pin.position.y and end.y < pin.end.y:
					on_pin = true
			assert_true(on_pin, "cable %d of %d ends on a left gold pin of its socket" % [k, n])
			if k > 0:
				assert_ne(end.y, ls.cable_end(k - 1, n).y, "each cable on a pin row of its own")
		for k in n - 1:
			var rects := ls.trace_rects(k, n)
			assert_eq(rects.size(), LegendShow.TRACE_PINS.size())
			for j in rects.size():
				var a := LegendShow.pin_rect(ls.socket_at(k, n), LegendShow.TRACE_PINS[j], true)
				var b := LegendShow.pin_rect(ls.socket_at(k + 1, n), LegendShow.TRACE_PINS[j], false)
				assert_eq(rects[j].position, Vector2(a.end.x, a.position.y), "a trace leaves a right pin")
				assert_eq(rects[j].end, Vector2(b.position.x, b.end.y), "...and lands on the next socket's left pin, its height")
	# The pins are where the socket draws them: 4 x 3, 2 px outside its inside, every 8 px from 4 down.
	assert_eq(LegendShow.pin_rect(Vector2(100, 50), 0, false), Rect2(94, 54, 4, 3))
	assert_eq(LegendShow.pin_rect(Vector2(100, 50), 5, true), Rect2(100 + LegendShow.SOCK.x + 2, 94, 4, 3))


func test_a_legendary_shown_once_does_not_play_again_after_a_room_change() -> void:
	await _boot()
	for pair: Array in [["shop", 0], ["gold", 1], ["lucky_7", 3]]:
		assert_true(game.card.slot_in(String(pair[0]), int(pair[1])))
	assert_true(CardCombos.CHEATER in game.call_out_secrets())
	var ls := game.legend_show
	ls.advance(0.0)
	assert_true(ls.on)
	ls.advance(LegendShow.T_END + 0.01)
	assert_false(ls.busy(), "played")
	var here := game.current
	var side: String = game.room().doors.keys()[0]
	game.enter_room(int(game.room().doors[side]), Stage.OPPOSITE[side])
	await wait_physics_frames(3)
	game.call_out_secrets()
	ls.advance(0.1)
	assert_false(ls.busy(), "not in the next room")
	game.enter_room(here, side)
	await wait_physics_frames(3)
	game.call_out_secrets()
	ls.advance(0.1)
	assert_false(ls.busy(), "not back in the first room")
	assert_true(game.buff_bar.has(CardCombos.CHEATER), "its gold chip stays on the bar")
	# Lost and found again in another room: still no showcase (once a run), the chip comes back.
	game.card.eject(3)
	game.call_out_secrets()
	game.enter_room(int(game.room().doors[side]), Stage.OPPOSITE[side])
	await wait_physics_frames(3)
	assert_true(game.card.slot_in("lucky_7", 3))
	game.call_out_secrets()
	ls.advance(0.1)
	assert_false(ls.busy(), "regained in another room: no replay")
	assert_true(game.buff_bar.has(CardCombos.CHEATER))


# --- 6. the Trainer's reach --------------------------------------------------------------------------

func test_the_trainers_capture_reach_is_about_thirty_percent_longer_and_strategy_reads_it() -> void:
	assert_almost_eq(Tuning.card_trainer_reach, 2.1 * Tuning.TILE, 0.01, "1.6 -> 2.1 tiles")
	await _boot()
	var tr := _slot("trainer", 0)
	var foe := await _foe(Vector2(1.9 * Tuning.TILE, 0))
	var h := Component.find(foe, Health) as Health
	h.hp_ratio = 0.1   # weak enough to capture
	assert_true(bool(tr.call(&"capturable", foe)))
	assert_eq(tr.call(&"capture_target"), foe, "1.9 tiles away: within E's reach now")
	foe.global_position = _me() + Vector2(2.3 * Tuning.TILE, 0)
	assert_null(tr.call(&"capture_target"), "2.3 tiles: out of reach")
	assert_eq(game.strategy.mod_reach("trainer"), Tuning.card_trainer_reach, "STRATEGY MODE's CAPTURE ring is the same reach")
