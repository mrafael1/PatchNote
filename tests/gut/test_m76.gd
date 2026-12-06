extends GutTest
## M76: the Path module (tag MAP): walking out into a fresh fight room opens the route screen
## (the game waits; up / down / the mouse choose, E goes), the card taken is what the room
## becomes (FIGHT, CACHE, ELITE, RESTORE), two cards as a prototype, three at 1.0, the exact
## rewards and one reroll overclocked, the luck draw with Lucky 7 or the Booster, the key card
## rule with two elites, the art (icon, chip, widget, plate hint), the sounds, and Anticipation's
## scene-7 door plates (the same icons and danger bars). Real input where it can be.
## The card run opens neither the save nor the telemetry log; the log is redirected anyway.

const TEST_LOG := "user://m76_check/runs.jsonl"
const KEYS: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right", &"interact"]
const ACTION := {"n": &"move_up", "s": &"move_down", "w": &"move_left", "e": &"move_right"}

var game: CardGame


func before_each() -> void:
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	for a in KEYS:
		if InputMap.has_action(a):
			Input.action_release(a)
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
	CardGame.next_stage_no = maxi(1, CardGame.next_stage_no)   # M85: stage 1, the old first stage, unless a later one is asked (the run starts at the KEY STAGE, 0)
	CardGame.next_seed = seed_n
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true


func _slot(id: String, state := 0) -> CardModule:
	assert_true(game.card.slot_in(id, -1, state), "slot %s" % id)
	return game.card.module(id)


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
				h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
		await wait_physics_frames(4)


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


## Bits lying in the room.
func _gems() -> int:
	var n := 0
	for p in get_tree().get_nodes_in_group(&"pickup"):
		if not p.is_queued_for_deletion() and StringName(p.get(&"weapon_id")) == CardGame.BIT:
			n += 1
	return n


## A door of the room shown whose room Path deals ("" none).
func _fresh_side() -> String:
	var path := game.card.module("path")
	for side: String in ["n", "e", "s", "w"]:
		if game.room().doors.has(side) and bool(path.call(&"deals", game.room().doors[side])):
			return side
	return ""


## The player walks out through `side` with the movement key held (from just inside it).
func _walk_out(side: String, frames := 120) -> bool:
	game.player.global_position = StageRoom.entry_point(side)
	await wait_physics_frames(1)
	Input.action_press(ACTION[side])
	for i in frames:
		await wait_physics_frames(1)
		if is_instance_valid(game.route) or game.current != game.stage.start:
			break
	Input.action_release(ACTION[side])
	return is_instance_valid(game.route)


## Boots, slots Path (and `more`), and walks out into a fresh room: the route screen is up.
func _open(state := 1, more: Array = [], seed_n := 7) -> int:
	await _boot(seed_n)
	for spec: String in more:
		var part := spec.split(":")
		_slot(part[0], int(part[1]) if part.size() > 1 else 0)
	_slot("path", state)
	var side := _fresh_side()
	assert_ne(side, "", "the start has a door into a fresh fight room")
	var to: int = game.room().doors[side]
	assert_true(await _walk_out(side), "walking out opens the route screen")
	return to


# --- 1. the registry and the art ----------------------------------------------------------------

func test_path_is_a_map_module_with_its_icon_chip_widget_and_hint() -> void:
	assert_true(CardModules.has("path"))
	assert_eq(CardModules.tag_of("path"), "MAP")
	assert_true(KitStates.COLOUR.has("path") and KitStates.PLATES.has("path"))
	var ic := KitCard.icon("path", "MAP")
	var box := Rect2i()
	var first := true
	for y in 16:
		for x in 16:
			if ic.filled(x, y):
				box = Rect2i(x, y, 1, 1) if first else box.merge(Rect2i(x, y, 1, 1))
				first = false
	assert_eq(box, Rect2i(1, 2, 14, 12), "the icon sits in columns 1..14, rows 2..13 (centred like the others)")
	var chips: Array[PackedByteArray] = []
	var widgets: Array[PackedByteArray] = []
	for st in 3:
		chips.append(KitCard.chip("path", "MAP", st).img.get_data())
		widgets.append(KitCard.widget("path", KitCard.sweep_state("path", {}, 0.5), 0.25, st).img.get_data())
	assert_ne(chips[0], chips[1])
	assert_ne(chips[1], chips[2])
	assert_ne(widgets[0], widgets[1])
	assert_ne(widgets[1], widgets[2])
	var blank := KitBuf.new(KitCard.WW, KitCard.WH)
	KitCard._plate(blank, 0, 0, KitCard.WW, KitCard.WH, KitArt.ramp("grey"))
	assert_ne(KitCard.widget("path", {}, 0.0, 1).img.get_data(), blank.img.get_data(), "its own widget, not the blank plate")
	# The install plate's hint after the arrow: its own sign (a door and the chosen card).
	var a := KitBuf.new(60, 12)
	InstallFx._sign(a, "path", 0, 0, KitArt.ramp("bone"))
	var b := KitBuf.new(60, 12)
	InstallFx._sign(b, "no_such", 0, 0, KitArt.ramp("bone"))
	assert_ne(a.img.get_data(), b.img.get_data())


func test_the_widget_shows_the_hand_and_the_card_taken() -> void:
	var s := {"hand": ["elite", "cache", "fountain"], "danger": [3, 2, 0], "pick": -1, "dealt": 0}
	var none := KitCard.widget("path", s, 0.0, 1).img.get_data()
	s["pick"] = 1
	assert_ne(KitCard.widget("path", s, 0.0, 1).img.get_data(), none, "the card taken turns gold")
	s["dealt"] = 3
	s["reroll"] = 1
	assert_ne(KitCard.widget("path", s, 0.0, 1).img.get_data(), none)


# --- 2. the route screen -------------------------------------------------------------------------

func test_walking_into_a_fresh_room_opens_the_route_and_the_keys_choose_and_go() -> void:
	var to := await _open(1)
	var path := game.card.module("path")
	assert_true(get_tree().paused and RunState.is_paused_for(&"card_path"), "a choice: the game waits")
	assert_eq((path.get(&"hand") as Array).size(), 3, "1.0: three cards")
	assert_eq(game.current, game.stage.start, "the player has not left yet")
	var at := game.player.global_position
	await wait_physics_frames(10)
	assert_eq(game.player.global_position, at, "nothing moves under it")
	assert_eq(game.route.sel, 0)
	await _key(KEY_DOWN)
	assert_eq(game.route.sel, 1, "down: the next card")
	await _key(KEY_S)
	assert_eq(game.route.sel, 2, "S too")
	await _key(KEY_UP)
	assert_eq(game.route.sel, 1, "up: back")
	var want := String((path.get(&"hand") as Array)[1])
	await _key(KEY_E)
	assert_false(is_instance_valid(game.route) and game.route.is_inside_tree() and not game.route.is_queued_for_deletion(), "E: it closes")
	assert_false(get_tree().paused, "the game runs again")
	assert_eq(game.current, to, "the player walked into the room")
	assert_eq(String(path.call(&"dealt_as", to)), want, "dealt as the card taken")
	assert_eq(game.room().kind, String({"fight": "normal", "cache": "cache", "elite": "elite", "restore": "fountain"}[want]), "the room is what the card said")
	assert_false(bool(path.call(&"deals", to)), "a room is dealt once")
	assert_true(game.sound.played.has(&"swap_open") and game.sound.played.has(&"term_move") and game.sound.played.has(&"pick_take"), "its sounds")


func test_the_mouse_points_at_a_card_and_clicks_it() -> void:
	var to := await _open(1)
	var l: Dictionary = game.route._l
	var ys: Array = l["ys"]
	var art := Vector2(game.room_at) + Vector2(int(l["card_x"]) + int(l["card_w"]) / 2, int(ys[2]))
	var screen := game._ui.position + art * float(game.k)
	var mv := InputEventMouseMotion.new()
	mv.position = screen
	Input.parse_input_event(mv)
	await wait_physics_frames(2)
	assert_eq(game.route.sel, 2, "the card under the mouse is chosen")
	var want := String((game.card.module("path").get(&"hand") as Array)[2])
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = screen
	Input.parse_input_event(click)
	await wait_physics_frames(2)
	var rel := click.duplicate() as InputEventMouseButton
	rel.pressed = false
	Input.parse_input_event(rel)
	await wait_physics_frames(2)
	assert_eq(game.current, to)
	assert_eq(String(game.card.module("path").call(&"dealt_as", to)), want, "a click takes it")


func test_a_prototype_deals_two_cards_and_overclocked_shows_rewards_and_one_reroll() -> void:
	await _open(0)
	var path := game.card.module("path")
	assert_eq((path.get(&"hand") as Array).size(), 2, "a prototype: two cards")
	assert_false(bool(game.route.infos[0]["exact"]), "no numbers yet")
	await _key(KEY_R)
	assert_eq(int(path.get(&"rerolls")), 0, "no reroll below overclocked")
	game.free()
	game = null
	RunState.clear_pauses()
	await _open(2)
	path = game.card.module("path")
	assert_eq((path.get(&"hand") as Array).size(), 3)
	for v: Dictionary in game.route.infos:
		assert_true(bool(v["exact"]), "overclocked: the exact reward")
		assert_gt(int(v["amount"]), 0)
	await _key(KEY_R)
	assert_eq(int(path.get(&"rerolls")), 1, "R: a new hand")
	assert_true(game.sound.played.has(&"pack_shake"))
	await _key(KEY_R)
	assert_eq(int(path.get(&"rerolls")), 1, "one reroll a stage")
	assert_true(is_instance_valid(game.route), "the screen stays up")


func test_only_fresh_ordinary_rooms_are_dealt_and_an_ejected_path_deals_nothing() -> void:
	await _boot()
	var path := _slot("path", 1)
	var st := game.stage
	assert_false(bool(path.call(&"deals", st.start)), "the start")
	assert_false(bool(path.call(&"deals", st.elite)), "the stage's elite (its key card)")
	assert_false(bool(path.call(&"deals", st.fountain)), "the stage's restore room")
	assert_false(bool(path.call(&"deals", st.boss)), "the boss")
	var side := _fresh_side()
	var to: int = game.room().doors[side]
	game.card.eject(game.card.find("path"))
	game.player.global_position = StageRoom.entry_point(side)
	Input.action_press(ACTION[side])
	for i in 120:
		await wait_physics_frames(1)
		if game.current == to:
			break
	Input.action_release(ACTION[side])
	assert_null(game.route, "ejected: no route screen")
	assert_eq(game.current, to, "the usual transition")
	assert_eq(game.room().kind, StageRoom.NORMAL)


# --- 3. what the cards make ---------------------------------------------------------------------

func test_an_elite_card_brings_an_elite_and_the_second_elite_pays_bits_not_a_key() -> void:
	await _boot()
	var path := _slot("path", 1)
	var side := _fresh_side()
	var to: int = game.room().doors[side]
	path.call(&"draw_hand", to)
	path.call(&"deal", to, "elite")
	var r := game.stage.rooms[to]
	assert_eq(r.kind, StageRoom.ELITE)
	assert_eq(String(r.spawns[0][0]), StageRoom.ELITE, "the elite in the middle")
	assert_eq(r.spawns.size(), Tuning.card_elite_adds + 1, "and its adds")
	assert_eq(r.blocks, [])
	game.enter_room(to, Stage.OPPOSITE[side])
	await wait_physics_frames(30)
	var elite: Node = null
	for e in _foes():
		if e.get(&"card_elite") == true:
			elite = e
	assert_not_null(elite)
	(Component.find(elite, Health) as Health).kill(DamageInfo.make(999.0, &"projectile", &"player", (elite as Node2D).global_position))
	await wait_physics_frames(3)
	assert_eq(game.key, &"floor", "the first elite down drops the key card")
	assert_eq(game.key_room, to)
	# The stage's own elite now pays bits.
	await _kill_all()
	game.enter_room(game.stage.elite, "")
	await wait_physics_frames(30)
	var keys_before := 0
	for p in get_tree().get_nodes_in_group(&"pickup"):
		if StringName(p.get(&"weapon_id")) == CardGame.KEY:
			keys_before += 1
	assert_eq(keys_before, 0, "the key card lies in the Path elite's room, not here")
	for e in _foes():
		if e.get(&"card_elite") == true:
			(Component.find(e, Health) as Health).kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position))
	await wait_physics_frames(3)
	assert_eq(game.key, &"floor", "still the one key")
	assert_eq(game.key_room, to)


func test_a_restore_card_heals_two_hearts_once() -> void:
	await _boot()
	var path := _slot("path", 1)
	var side := _fresh_side()
	var to: int = game.room().doors[side]
	path.call(&"draw_hand", to)
	path.call(&"deal", to, "restore")
	game.enter_room(to, Stage.OPPOSITE[side])
	await wait_physics_frames(3)
	assert_eq(game.room().kind, StageRoom.FOUNTAIN)
	assert_eq(_foes().size(), 0, "no enemies")
	assert_true(is_instance_valid(game.station), "a restore station")
	var h := Component.find(game.player, Health) as Health
	h.hp_ratio = 1.0 / h.max_hp()   # one heart left
	var hp := h.hp()
	game.player.global_position = game.station.position + Vector2(0, 40)
	await wait_physics_frames(2)
	Input.action_press(&"interact")
	await wait_physics_frames(2)
	Input.action_release(&"interact")
	await wait_physics_frames(2)
	assert_almost_eq(h.hp(), hp + Tuning.card_path_restore_hearts, 0.01, "E: two hearts")
	assert_true(game.stage.stations_used.has(to))
	assert_false(game.stage.fountain_used, "the stage's own station keeps its charge")


func test_a_cache_card_leaves_a_cache_that_e_opens() -> void:
	await _boot()
	var path := _slot("path", 1)
	var side := _fresh_side()
	var to: int = game.room().doors[side]
	path.call(&"draw_hand", to)
	path.call(&"deal", to, "cache")
	game.enter_room(to, Stage.OPPOSITE[side])
	await wait_physics_frames(30)
	assert_eq(game.room().kind, StageRoom.CACHE)
	assert_gt(_foes().size(), 0, "still a fight")
	await _kill_all()
	await wait_physics_frames(30)
	var cache := game.world.get_node_or_null(^"PathCache") as CardCache
	assert_not_null(cache, "clean: a data cache")
	cache.time_shift = 1000
	game.player.global_position = cache.position + Vector2(0, 60)
	await wait_physics_frames(3)
	var before := _gems() + game.bits
	Input.action_press(&"interact")
	await wait_physics_frames(2)
	Input.action_release(&"interact")
	await wait_physics_frames(4)
	assert_eq(int(path.get(&"caches_opened")), 1, "E opens it")
	assert_gte(_gems() + game.bits, before + Tuning.card_path_cache_bits, "its bits (on the floor or picked up)")


# --- 4. luck -------------------------------------------------------------------------------------

func test_lucky_7_overclocked_deals_the_richest_hand() -> void:
	await _boot()
	_slot("lucky_7", 2)
	var path := _slot("path", 1)
	var side := _fresh_side()
	var hand: Array = path.call(&"draw_hand", game.room().doors[side])
	assert_eq(hand, ["elite", "cache", "restore"], "the jackpot")


func test_the_booster_makes_hands_richer_than_plain_draws() -> void:
	await _boot()
	var path := _slot("path", 1)
	var to: int = game.room().doors[_fresh_side()]
	RunState.pick_rng.seed = 99
	var plain := 0.0
	for i in 200:
		plain += float(path.call(&"worth", path.call(&"draw_hand", to)))
	_slot("booster", 0)
	RunState.pick_rng.seed = 99
	var boosted := 0.0
	for i in 200:
		boosted += float(path.call(&"worth", path.call(&"draw_hand", to)))
	assert_gt(boosted, plain * 1.15, "richer cards, fewer plain fights (%.0f vs %.0f)" % [boosted, plain])
	assert_gt(int(path.get(&"lucky")), 20)


# --- 5. calm and quick -----------------------------------------------------------------------------

func test_the_route_opens_and_closes_without_a_long_frame() -> void:
	await _boot()
	var path := _slot("path", 1)
	await wait_physics_frames(60)
	var side := _fresh_side()
	var to: int = game.room().doors[side]
	var t0 := Time.get_ticks_usec()
	game.open_route(to, side)
	var open_ms := (Time.get_ticks_usec() - t0) / 1000.0
	await wait_frames(2)
	assert_true(is_instance_valid(game.route))
	await wait_frames(30)   # the player reads it: the rooms a card would change bake meanwhile
	t0 = Time.get_ticks_usec()
	game.route_go(0)
	var go_ms := (Time.get_ticks_usec() - t0) / 1000.0
	assert_lt(open_ms, 33.0, "it opens within a frame (%.1f ms)" % open_ms)
	assert_lt(go_ms, 33.0, "and closes within one (%.1f ms)" % go_ms)
	assert_eq(game.current, to)
	assert_ne(path, null)


## An ELITE taken the instant the screen opens: its room's new art is not baked yet, so the
## screen waits on it a few frames (no ~40 ms bake inside one frame), then the player walks in.
func test_an_elite_taken_at_once_waits_for_its_room_then_goes() -> void:
	await _boot()
	_slot("lucky_7", 2)   # the jackpot hand: ELITE first
	_slot("path", 1)
	var side := _fresh_side()
	var to: int = game.room().doors[side]
	assert_true(await _walk_out(side))
	assert_eq(String((game.card.module("path").get(&"hand") as Array)[0]), "elite")
	assert_false(bool(game.room_view.variant_ready(to, StageRoom.ELITE)), "not baked yet")
	var adopted: int = game.room_view.adopted
	await _key(KEY_E)
	if game.current != to:
		assert_true(is_instance_valid(game.route) and game.route.pending == 0, "taken: it waits for the room")
		for i in RouteView.WAIT_FRAMES + 5:
			await wait_frames(1)
			if game.current == to:
				break
	assert_eq(game.current, to, "then the player walks in")
	assert_eq(game.room().kind, StageRoom.ELITE)
	assert_eq(game.room_view.adopted, adopted + 1, "its art came from the background bake, not a bake at once")


func test_under_reduce_flashing_the_route_screen_stays_still() -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	await _open(1)
	await wait_frames(20)
	assert_eq(game.route.get(&"_tick"), -1, "no step of the clock redraws it")


# --- 6. Anticipation's plates --------------------------------------------------------------------

func test_anticipation_plates_show_icon_and_danger_and_a_question_mark_with_path() -> void:
	await _boot()
	_slot("anticipation", 1)
	var side := ""
	for s: String in game.room().doors:
		side = s
		break
	var behind := game.stage.rooms[game.room().doors[side]]
	var sg := game.room_view.sign_of(side)
	assert_eq(int(sg["count"]), behind.spawns.size())
	assert_eq(int(sg["danger"]), behind.danger(), "the danger bars of the Path cards")
	assert_false(bool(sg["unknown"]))
	_slot("path", 1)
	var fresh := _fresh_side()
	if fresh != "":
		var f2 := game.room_view.sign_of(fresh)
		assert_true(bool(f2["unknown"]), "a room Path has not dealt shows a question mark")
		assert_eq(int(f2["danger"]), 0)
	# The plate: the bars light by danger, a safe room a tick; its frames step (scan lines, beams).
	var red := KitArt.c("red", 2)
	var lit := []
	for d in 4:
		var g := KitPath.plate("normal", d, false, 0)
		var n := 0
		for y in g.h:
			for x in g.w:
				if g.at(x, y) == red:
					n += 1
		lit.append(n)
	assert_true(lit[0] == 0 and lit[1] > 0 and lit[2] > lit[1] and lit[3] > lit[2], "bars by danger %s" % str(lit))
	assert_ne(KitPath.plate("fountain", 0, true, 0).img.get_data(), KitPath.plate("normal", 0, false, 0).img.get_data(), "a tick")
	assert_ne(KitPath.door_plate(Vector2i(0, 1), "elite", 3, false, 0).img.get_data(),
		KitPath.door_plate(Vector2i(0, 1), "elite", 3, false, 1).img.get_data(), "its frames step")
	# A prototype still shows no plates.
	game.card.module("anticipation").state = CardModule.PROTOTYPE
	game.card.module("anticipation").on_state_changed()
	assert_eq(game.room_view.sign_of(side), {})
