extends GutTest
## M137 (owner go 2026-12-15, FUTURE_MODULES "Second brainstorm"): the HOTFIX legendary (Mutation +
## Path + Lucky Charm, card-wide). Walking into a fight room not cleared opens a PATCH NOTES card (the
## run waits): three lines drawn on pick_rng, one NERF, one REMOVED, one TRADE, one of them lucky; the
## pick patches that room only. Every test here fails on the M136 tree (no CardCombos.HOTFIX, no
## CardHotfix, no CardGame.hotfix). The card run opens neither the save nor the telemetry log; the log
## is redirected anyway.

const TEST_LOG := "user://m137_check/runs.jsonl"
const IDS: Array[String] = ["mutation", "path", "lucky_7"]

var game: CardGame


func before_each() -> void:
	SaveGame.go_inert()
	Telemetry.log_path = TEST_LOG
	RunState.reset(1)
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = CardGame.ART_MIN
	CardGame.next_room = ""
	CardGame.next_stage_no = 0


func after_each() -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = false
	if is_instance_valid(game):
		await wait_physics_frames(2)
		game.free()
	game = null
	RunState.clear_pauses()
	RunState.reset(0)
	RunState.world = null
	StageRoom.set_size(StageRoom.BASE_COLS, StageRoom.BASE_ROWS)
	CardGame.force_art = Vector2i.ZERO
	CardGame.next_room = ""
	CardGame.next_stage_no = 0
	Telemetry.log_path = Telemetry.DEFAULT_PATH


## A run (stage 1, seed 7), the start room's foes gone; `ids` slotted in bays 0.. (HOTFIX's showcase
## counts as shown: M127's showcase is tested once below).
func _boot(ids: Array[String] = IDS) -> void:
	CardGame.next_stage_no = 1
	CardGame.next_seed = 7
	game = (load("res://card/card_game.tscn") as PackedScene).instantiate()
	add_child(game)
	await wait_physics_frames(3)
	RunState.invincible = true
	game.legend_show.manual = true
	game.legends_shown[CardCombos.HOTFIX] = true
	for i in ids.size():
		assert_true(game.card.slot_in(ids[i], i), "slot %s" % ids[i])
	await wait_physics_frames(2)
	for e in _foes():
		_kill(e)
	await wait_physics_frames(4)


func _foes() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.is_queued_for_deletion():
			out.append(e)
	return out


func _kill(e: Node) -> void:
	var h := Component.find(e, Health) as Health
	if h != null and not h.dead:
		h.kill(DamageInfo.make(999.0, &"projectile", &"player", (e as Node2D).global_position, &"test"))


## The `nth` normal fight room (not the one the player is in) with at least `n` commons (-1 none).
func _fight_room(n := 2, nth := 0) -> int:
	var seen := 0
	for r: StageRoom in game.stage.rooms:
		if r.kind != StageRoom.NORMAL or r.index == game.current or r.cleared:
			continue
		if r.spawns.filter(func(s: Array) -> bool: return String(s[0]) in CardFoes.IDS).size() < n:
			continue
		if seen == nth:
			return r.index
		seen += 1
	return -1


## Walks into room `i` (its card opens), then forces its lines to `lines` (lucky: `luck`). Its
## Mutation rule is RUBBER WALLS (it changes no enemy: the numbers below are the line's alone), unless
## `rule` names another.
func _enter(i: int, lines: Array = [], luck := -1, rule := "bounce") -> Dictionary:
	if not game.memo.has("mutation"):
		game.memo["mutation"] = {}
	(game.memo["mutation"] as Dictionary)[i] = rule
	game.enter_room(i, "w")
	await wait_physics_frames(3)
	var e := game.hotfix.entry(i)
	if not lines.is_empty():
		e["lines"] = lines
		e["lucky"] = luck
		game.hotfix.view.rows = game.hotfix.rows_of(e)
	return e


func _base_hp(e: Node) -> float:
	return (Component.find(e, Health) as Health).base_max_hp


# --- 1. the combo -----------------------------------------------------------------------------

func test_hotfix_is_a_card_wide_legendary_of_mutation_path_and_lucky_charm() -> void:
	var n := CardCombos.HOTFIX
	assert_eq(CardCombos.members(n), ["mutation", "path", "lucky_7"])
	assert_true(CardCombos.legendary(n))
	assert_true(n in CardCombos.ANYWHERE)
	assert_false(CardCombos.snaps(n), "card-wide, no run")
	assert_true(n in CardCombos.formed(["lucky_7", "gold", "mutation", "path"]), "anywhere on the card")
	assert_true(n in CardCombos.formed(["path", "", "lucky_7", "mutation"]), "bays apart")
	assert_false(n in CardCombos.formed(["path", "", "lucky_7", ""]), "needs every chip")
	assert_true(String(CardCombos.DESC[n]).length() <= 22)
	assert_true(String(CardCombos.SOURCE[n]) in CardCombos.members(n))
	assert_true(KitRoute.GLYPHS.has(n), "its 7 x 7 glyph")
	assert_eq((KitRoute.GLYPHS[n] as Array).size(), 7)
	assert_true(CardCombos.LEGEND.has(n), "its showcase lines")
	assert_eq(CardCombos.legend_lines(n)[0], "PATCH EVERY FIGHT")


func test_the_codex_holds_its_cell_on_the_second_board() -> void:
	var list := PatchBoard.entries_of(CardCombos.TABLE)
	var cell: Array = list.filter(func(e: Dictionary) -> bool: return e["name"] == CardCombos.HOTFIX)
	assert_eq(cell.size(), 1, "one cell")
	assert_eq(KitBoard.layout(list), 2, "still two boards")
	assert_eq(int(cell[0]["page"]), 1)
	assert_false(cell[0]["run"], "works anywhere")


func test_its_showcase_plays_the_first_time() -> void:
	await _boot()
	game.legends_shown.clear()
	game.call_out_legend(CardCombos.HOTFIX)
	assert_true(game.legend_show.busy(), "the showcase")
	game.legend_show.advance(0.0)
	game.legend_show.advance(LegendShow.T_END + 0.01)
	assert_true(game.buff_bar.has(CardCombos.HOTFIX), "its gold chip in the bar")


# --- 2. the card --------------------------------------------------------------------------------

func test_a_new_fight_room_opens_the_card_with_one_line_of_each_kind() -> void:
	await _boot()
	var fight := _fight_room()
	assert_gt(fight, -1)
	var before := RunState.pick_rng.state
	game.enter_room(fight, "w")
	await wait_physics_frames(3)
	assert_ne(RunState.pick_rng.state, before, "drawn on pick_rng")
	assert_true(game.hotfix.is_open(), "the card is up")
	assert_true(RunState.is_paused_for(CardHotfix.PAUSE), "the run waits")
	assert_true(get_tree().paused)
	var e := game.hotfix.entry(fight)
	var lines: Array = e["lines"]
	assert_eq(lines.size(), 3)
	for i in 3:
		assert_eq(CardHotfix.kind_of(String(lines[i])), CardHotfix.KINDS[i], "line %d's kind" % i)
	assert_between(int(e["lucky"]), 0, 2, "one line is lucky")
	assert_eq(String(e["ver"]), "V1.%d.1" % CardGame.shown_stage(game.stage_no))
	var rows := game.hotfix.view.rows
	assert_eq(rows.size(), 3)
	assert_eq(rows.filter(func(r: Dictionary) -> bool: return r["lucky"]).size(), 1, "one gold line")
	assert_ne(game.hotfix.view.rule, "", "the room's Mutation rule shows on the card")
	# The enemies sleep under it: game time stands.
	var t := RunState.game_time
	await wait_physics_frames(10)
	assert_eq(RunState.game_time, t)
	# Key 2 takes the second line.
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.keycode = KEY_2
	ev.physical_keycode = KEY_2
	assert_true(game.hotfix.view.handle(ev))
	assert_false(game.hotfix.is_open())
	assert_false(RunState.is_paused_for(CardHotfix.PAUSE))
	assert_eq(game.hotfix.line, String(lines[1]))
	assert_eq(int(game.hotfix.entry(fight)["pick"]), 1)
	assert_true(game.hotfix.view.tag, "its tag stays in the room")


func test_the_same_seed_deals_the_same_lines() -> void:
	await _boot()
	var fight := _fight_room()
	game.enter_room(fight, "w")
	await wait_physics_frames(2)
	var first := (game.hotfix.entry(fight) as Dictionary).duplicate(true)
	RunState.clear_pauses()
	game.free()
	await wait_physics_frames(2)
	RunState.reset(1)
	await _boot()
	game.enter_room(fight, "w")
	await wait_physics_frames(2)
	assert_eq(game.hotfix.entry(fight)["lines"], first["lines"])
	assert_eq(game.hotfix.entry(fight)["lucky"], first["lucky"])


func test_no_card_and_no_draw_without_hotfix() -> void:
	await _boot(["mutation", "path"] as Array[String])
	var fight := _fight_room()
	game.enter_room(fight, "w")
	await wait_physics_frames(3)
	assert_false(game.hotfix.on())
	assert_null(game.hotfix.view, "no card")
	assert_false(RunState.is_paused_for(CardHotfix.PAUSE))
	assert_eq(game.hotfix.offered, 0)
	assert_eq(game.hotfix.entry(fight), {})
	# HOTFIX's own step on a room entry asks pick_rng nothing when the combo is not on the card.
	var before := RunState.pick_rng.state
	game.hotfix.on_room_entered(game.room())
	assert_eq(RunState.pick_rng.state, before, "no draw")
	assert_null(game.hotfix.view)


func test_with_hotfix_the_card_is_exactly_four_draws() -> void:
	await _boot()
	var fight := _fight_room()
	game.enter_room(fight, "w")
	await wait_physics_frames(2)
	var before := RunState.pick_rng.state
	var e := game.hotfix.draw(game.room())
	var rng := RandomNumberGenerator.new()
	rng.state = before
	for i in 4:
		rng.randi_range(0, 9999)
	assert_eq(RunState.pick_rng.state, rng.state, "one per kind, then the lucky one")
	assert_eq((e["lines"] as Array).size(), 3)


func test_an_empty_card_opens_nothing() -> void:
	await _boot([] as Array[String])
	var fight := _fight_room()
	game.enter_room(fight, "w")
	await wait_physics_frames(3)
	assert_null(game.hotfix.view)
	assert_false(get_tree().paused)


func test_walking_back_in_unfinished_keeps_the_line_with_no_card_and_no_draw() -> void:
	await _boot()
	var fight := _fight_room()
	var home := game.current
	await _enter(fight, ["hp", "one", "bits"], 2)
	game.hotfix.pick(0)
	await wait_physics_frames(3)
	game.enter_room(home, "w")
	await wait_physics_frames(3)
	assert_eq(game.hotfix.line, "", "the line ends with its room")
	var before := RunState.pick_rng.state
	var offered := game.hotfix.offered
	game.enter_room(fight, "w")
	await wait_physics_frames(3)
	assert_false(game.hotfix.is_open(), "no card")
	assert_eq(game.hotfix.offered, offered)
	assert_eq(game.hotfix.line, "hp", "the same line")
	assert_true(game.hotfix.view.tag)
	# Mutation's rule was drawn on the first visit (kept for the stage): no draw at all.
	assert_eq(RunState.pick_rng.state, before)
	for e in _foes():
		assert_true(e.has_meta(CardHotfix.MARK), "patched again")


# --- 3. each kind's line, this room only --------------------------------------------------------

func test_nerf_hp_patches_the_room_and_is_gone_in_the_next() -> void:
	await _boot()
	var fight := _fight_room(2, 0)
	var next := _fight_room(2, 1)
	assert_gt(next, -1)
	await _enter(fight, ["hp", "one", "bits"], -1)
	var base := {}
	for e in _foes():
		base[e] = _base_hp(e)
	game.hotfix.pick(0)
	await wait_physics_frames(3)
	assert_gt(base.size(), 0)
	for e: Node in base:
		if e.has_meta(CardGame.CARRY_META):
			continue   # the offer's carrier gets its own boost as the fight starts
		assert_almost_eq(_base_hp(e), float(base[e]) * Tuning.card_hotfix_hp[0], 0.001, "-25% HP")
	game.enter_room(next, "w")
	await wait_physics_frames(3)
	assert_true(game.hotfix.is_open(), "the next room deals its own card")
	assert_eq(game.hotfix.line, "")
	for e in _foes():
		assert_false(e.has_meta(CardHotfix.MARK), "the next room's enemies are untouched")


func test_lucky_nerf_is_the_stronger_one() -> void:
	await _boot()
	await _enter(_fight_room(), ["hp", "one", "bits"], 0)
	var base := {}
	for e in _foes():
		base[e] = _base_hp(e)
	assert_eq(game.hotfix.view.rows[0]["text"], "ENEMIES -40% HP", "lucky words")
	game.hotfix.pick(0)
	await wait_physics_frames(3)
	for e: Node in base:
		if e.has_meta(CardGame.CARRY_META):
			continue   # the offer's carrier gets its own boost as the fight starts
		assert_almost_eq(_base_hp(e), float(base[e]) * Tuning.card_hotfix_hp[1], 0.001)


func test_removed_one_enemy_leaves_one_fewer_and_none_when_left() -> void:
	await _boot()
	var fight := _fight_room(3)
	var home := game.current
	await _enter(fight, ["hp", "one", "bits"], -1)
	var n := _foes().size()
	game.hotfix.pick(1)
	await wait_physics_frames(3)
	assert_eq(_foes().size(), n - 1, "one common gone")
	assert_eq(game.hotfix.removed, 1)
	assert_eq(game.kills, 0, "no kill")
	game.enter_room(home, "w")
	await wait_physics_frames(3)
	assert_eq(game.hotfix.line, "")


func test_removed_the_room_rule_lifts_mutation() -> void:
	await _boot()
	var fight := _fight_room()
	await _enter(fight, ["hp", "rule", "bits"], -1, "rush")
	var mut := game.card.module("mutation")
	var rule := String(mut.get(&"rule"))
	assert_ne(rule, "")
	assert_true(String(game.hotfix.view.rows[1]["text"]).begins_with(CardHotfix.MUT.title_of(rule)), "the card names the rule")
	game.hotfix.pick(1)
	await wait_physics_frames(3)
	assert_eq(String(mut.get(&"rule")), "", "the rule is off")
	assert_eq(game.hotfix.removed_rule, rule)


func test_removed_first_hit_stops_one_hit_whole() -> void:
	await _boot()
	await _enter(_fight_room(), ["hp", "hit", "bits"], -1)
	game.hotfix.pick(1)
	await wait_physics_frames(3)
	var info := DamageInfo.make(1.0, &"contact", &"enemy", game.player.global_position)
	assert_true(game.hotfix.guard_hit(info), "the first hit stopped")
	assert_false(game.hotfix.guard_hit(info), "only one")
	assert_eq(game.hotfix.guarded, 1)


func test_nerf_nap_and_shots() -> void:
	await _boot()
	await _enter(_fight_room(), ["nap", "hit", "bits"], -1)
	game.hotfix.pick(0)
	await wait_physics_frames(2)
	for e in _foes():
		assert_gt(float(e.get_meta(EnemyCommon.SLEEP_META, 0.0)), RunState.game_time + Tuning.card_hotfix_nap[0] - 0.5, "asleep longer")
	var fight2 := _fight_room(2, 1)
	await _enter(fight2, ["shots", "hit", "bits"], -1)
	game.hotfix.pick(0)
	await wait_physics_frames(2)
	var shot := RunState.spawn(Shooter.PROJECTILE, game.player.global_position + Vector2(200, 0), {&"kind": &"enemy_projectile",
		&"faction": &"enemy", &"velocity": Vector2(-100, 0), &"damage": 1.0}) as Node2D
	await wait_physics_frames(2)
	assert_almost_eq((shot.get(&"velocity") as Vector2).x, -100.0 * Tuning.card_hotfix_shots[0], 0.01, "the shot slowed")


func test_trade_bits_pays_each_kill_and_speeds_them_up() -> void:
	await _boot()
	await _enter(_fight_room(), ["hp", "one", "bits"], -1)
	game.hotfix.pick(2)
	await wait_physics_frames(3)
	var foes := _foes()
	var walker: Node = null
	for e in foes:
		if e.get(&"_speed_mult") != null:
			walker = e
	if walker != null:
		assert_gt(float(walker.get(&"_speed_mult")), 1.0, "faster")
	_kill(foes[0])
	await wait_physics_frames(3)
	assert_eq(game.hotfix.paid, Tuning.card_hotfix_kill_bits[0], "bits for the kill")


func test_trade_heart_adds_an_enemy_and_pays_on_the_clear() -> void:
	await _boot()
	await _enter(_fight_room(), ["hp", "one", "heart"], -1)
	var n := _foes().size()
	game.hotfix.pick(2)
	await wait_physics_frames(4)
	assert_eq(game.hotfix.extras, 1)
	assert_eq(_foes().size(), n + 1, "one more enemy")
	for e in _foes():
		_kill(e)
	await wait_physics_frames(6)
	assert_true(game.room().cleared)
	assert_eq(game.hotfix.paid, Tuning.card_hotfix_hearts[0], "the heart on the clear")
	assert_eq(game.hotfix.line, "", "the line ends with the fight")
	assert_null(game.hotfix.view, "its tag goes")


func test_the_mouse_and_the_cursor_pick_too() -> void:
	await _boot()
	await _enter(_fight_room(), ["hp", "one", "bits"], -1)
	var v := game.hotfix.view
	var at := v.card_at() + Vector2(KitHotfix.row_rect(2).get_center())
	assert_eq(v.row_at(at), 2)
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	assert_true(v.handle(click, at))
	assert_eq(game.hotfix.line, "bits")


func test_reduce_flashing_opens_it_at_once_and_esc_is_the_menus() -> void:
	(SaveGame.state().settings as Dictionary)["reduce_flashing"] = true
	await _boot()
	await _enter(_fight_room())
	assert_true(game.hotfix.is_open())
	var esc := InputEventAction.new()
	esc.action = &"pause"
	esc.pressed = true
	assert_false(game.hotfix.view.handle(esc), "Esc falls through to the pause menu")
	assert_not_null(KitHotfix.card(game.hotfix.view.rows, "V1.1.1", "RUSH HOUR", 2, 0), "the card draws")
