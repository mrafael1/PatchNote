extends GutTest
## M65b (PLAN 0.13.1 decisions 4-6): the turn battle. Turn 1 is ATTACK only; one piece is switched
## on before each pick after it (bars, dodge, kit, items); nobody dies before every piece is in; the
## last form at 35 HP hits 30% harder; each path's kit is its own commands; the turn bot wins.


func _battle(path: StringName) -> TurnBattle:
	var b := TurnBattle.new()
	b.path = path
	return b


## Steps until the battle waits for a pick (or is over).
func _settle(b: TurnBattle, limit := 2000) -> void:
	for i in limit:
		b.step(1.0 / 60.0)
		if b.over() or (b.state == TurnBattle.PICK and (b.all_in() or b.turn < b.pieces())):
			return


func _ids(b: TurnBattle) -> Array:
	var out: Array = []
	for c in b.commands():
		out.append(c.id)
	return out


func _play(b: TurnBattle, id: StringName) -> void:
	var ids := _ids(b)
	assert_true(b.pick(ids.find(id)), "%s can be picked" % id)
	_settle(b)


func test_turn_one_is_attack_only_and_a_piece_lands_each_turn() -> void:
	var b := _battle(&"arsenal")
	_settle(b)
	assert_eq(_ids(b), [&"attack"], "nothing exists by default")
	assert_false(b.has.has(&"bars"))
	var order: Array = []
	b.unlocked.connect(func(f: StringName) -> void: order.append(f))
	for n in 4:
		_play(b, &"attack")
		assert_eq(b.pieces(), n + 2, "one piece per turn")
	assert_eq(order, [&"bars", &"dodge", &"kit", &"items"], "order A")
	assert_true(b.all_in())
	assert_eq(_ids(b), [&"attack", &"dodge", &"card", &"card", &"item"])


func test_nobody_dies_before_every_piece_is_in() -> void:
	var b := _battle(&"auto")
	b.p_hp = 3
	_settle(b)
	_play(b, &"attack")
	_play(b, &"attack")
	assert_eq(b.p_hp, 1, "held at 1 HP")
	b.b_hp = 41
	_play(b, &"attack")
	assert_eq(b.b_hp, TurnBattle.HOLD_HP, "and it is held too")
	assert_false(b.over())


func test_guard_halves_weak_doubles_and_dodge_skips_the_crunch() -> void:
	var b := _battle(&"arsenal")
	b.restore(5, false)
	b.b_hp = 99
	var attack := b.commands()[0]
	b.li = 2
	assert_eq(b.damage_of(attack), 4, "wind-up guards: 7 halved")
	assert_eq(b.damage_of(TurnBattle.CARDS[&"laser"]), 14, "the laser ignores its guard")
	b.li = 4
	assert_eq(b.damage_of(attack), 14, "off balance: double")
	b.li = 3
	var hp := b.p_hp
	_play(b, &"dodge")
	assert_eq(b.p_hp, hp, "the CRUNCH misses")
	b.li = 3
	_play(b, &"attack")
	assert_eq(b.p_hp, hp - 16, "and lands without the dodge")


func test_each_path_has_its_kit() -> void:
	var a := _battle(&"arsenal")
	a.restore(5, false)
	_play(a, &"card")
	assert_eq(a.hand[0], &"laser", "a played card draws the next")
	assert_eq(a.b_hp, 70 - 10)
	var u := _battle(&"auto")
	u.restore(5, false)
	assert_false(u.usable(u.commands()[3]), "evolve needs a full bar")
	for i in 3:
		u.li = 0
		_play(u, &"nova")
	assert_eq(u.xp, 1.0)
	u.li = 0
	var before := u.b_hp
	_play(u, &"evolve")
	assert_eq(u.b_hp, maxi(TurnBattle.LAST_HP, before - 28))
	assert_eq(u.xp, 0.0, "evolve spends the bar")
	var s := _battle(&"survival")
	s.restore(5, false)
	s.rounds = 1
	s.li = 0
	_play(s, &"fire")
	assert_eq(s.rounds, 0)
	assert_false(s.usable(s.commands()[2]), "no round: no fire")
	_play(s, &"reload")
	assert_eq(s.rounds, 6)


func test_the_last_form_hits_harder_and_a_retry_keeps_it() -> void:
	var b := _battle(&"survival")
	b.restore(5, false)
	b.b_hp = 40
	b.li = 0
	_play(b, &"fire")
	assert_true(b.last, "at 35 it splits")
	assert_eq(b.b_hp, TurnBattle.LAST_HP)
	b.li = 3
	var hp := b.p_hp
	_play(b, &"attack")
	assert_eq(b.p_hp, hp - roundi(16 * TurnBattle.LAST_MULT))
	var again := _battle(&"survival")
	again.restore(5, true)
	assert_true(again.last and again.all_in())
	assert_eq(again.b_hp, TurnBattle.LAST_HP, "from its last form")


func test_the_turn_bot_wins_every_path_and_replays() -> void:
	for path: StringName in [&"arsenal", &"auto", &"survival"]:
		var logs: Array[String] = []
		for run in 2:
			var b := _battle(path)
			var line := ""
			for i in 60:
				_settle(b)
				if b.over():
					break
				assert_true(b.pick(b.bot_pick()))
				line += b.digest() + "|"
			assert_eq(b.state, TurnBattle.WIN, "%s: the bot wins" % path)
			assert_between(b.turn, 8, 18, "%s: about 8-12 turns" % path)
			logs.append(line)
		assert_eq(logs[0], logs[1], "%s: no RNG, the same picks replay" % path)


func test_a_death_is_possible_once_everything_is_in() -> void:
	var b := _battle(&"arsenal")
	b.restore(5, false)
	b.p_hp = 5
	b.li = 0
	var ended: Array = []
	b.ended.connect(func(won: bool) -> void: ended.append(won))
	_play(b, &"attack")
	assert_eq(b.state, TurnBattle.LOSE)
	assert_eq(ended, [false])
