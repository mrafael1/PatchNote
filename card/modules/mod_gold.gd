extends CardModule
## GOLD (RISK): every enemy turns gold and tougher; each gold kill spins the one reel for a
## small reward (a luck draw: CardGame.luck_roll on RunState.loot_rng): a coin or a gem (bits),
## a heart, a 7 (M74: Tuning.card_gold_seven_bits bits; it no longer ranks a weapon up), or a
## skull (nothing).
## M78b ROULETTE ROUTE (Path in a touching bay): the reel also turns when Path's SPIN card is
## taken (Path draws the room; `show_sym` only turns this widget to its symbol). HOUSE EDGE (the full
## card in STEP MODE): each action stops one of three windows (`house_stop`), the line pays.
## Ejected: enemies come in plain again and no reel turns; the bits and hearts stay.
## M74 states: PROTOTYPE the reel as it was; 1.0 fewer skulls; OVERCLOCKED keeps 1.0's skulls (M74f
## below; M82 fixed this line, it said "no skull").
## M74f (owner 2026-12-03): the seven is a 1.0 feature. PROTOTYPE 22 skulls and NO seven (its 5
## places on the strip are coins; with Lucky 7 overclocked its jackpot is the gem); 1.0 10 skulls
## and the seven pays Tuning.card_gold_seven_bits (77); OVERCLOCKED keeps the 10 skulls and the
## seven is amplified: Tuning.card_gold_seven_bits_2 (154) bits and a heart. A seven's "+77" /
## "+154" is the big gold label of the room's reel (ReelPop).
## M77d EVOLVED (Evolve overclocked): every spin pays at least Tuning.card_evo_gold_min bits: a
## result that pays fewer bits (a skull, a heart, a coin) tops it up to that, shown on the reel's
## pop ("+7") with a small lime sign. Lucky 7 evolved: the reel spins twice on a gold kill.

const COIN := 0
const SEVEN := 1
const GEM := 2
const HEART := 3
const SKULL := 4
const META := &"card_gold"
## The reel's strip, out of 100, at the prototype's skull count (odds() is the live strip).
const ODDS := [[COIN, 45], [GEM, 18], [HEART, 10], [SEVEN, 5], [SKULL, 22]]
## How good a symbol is (the luck draw keeps the better of two).
const SCORE := {SKULL: 0.0, COIN: 1.0, GEM: 2.0, HEART: 3.0, SEVEN: 4.0}

var spins := 0
var paid := 0
var last := COIN              ## M82 (v17): a fresh module's reel shows the coin (was the skull: a dud)
var results: Array[int] = []
var topped := 0              ## M77d: spins the evolution topped up to card_evo_gold_min
var _spin_until := -1.0
var house: Array[int] = []   ## M78b HOUSE EDGE: the line's windows stopped so far (0..3)
var lines := 0               ## ...lines paid
var line_paid := 0           ## ...bits the lines paid


func on_slot() -> void:
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		on_enemy_spawned(e)


func on_eject() -> void:
	house = []
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		_look(e, false)


func on_enemy_spawned(enemy: Node) -> void:
	if enemy.has_meta(META) or enemy.get(&"card_plain") == true:
		return   # M71c: the elite and the boss are never gilded
	enemy.set_meta(META, true)
	var h := Component.find(enemy, Health) as Health
	if h != null:
		h.base_max_hp *= Tuning.card_gold_hp
	_look(enemy, true)


func _look(enemy: Node, on: bool) -> void:
	var kit := enemy.get_node_or_null(^"Kit") as KitActor
	if kit != null:
		kit.gold = on


func on_kill(enemy: Node, _info: DamageInfo) -> void:
	if enemy.has_meta(META):
		var at := (enemy as Node2D).global_position if enemy is Node2D else Vector2.INF
		for n in 2:
			if n == 1 and not game.luck_again(at):
				break   # M77d: Lucky 7 evolved spins the reel a second time
			var got := spin(at, false)
			if enemy is Node2D:
				# M90 (Lucky Charm): with the charm the room's pop turns two reels and keeps the better
				# (its small pop is not needed on top); wider, so a second spin stands further right.
				var lost := int(game.last_luck["lost"]) if bool(game.last_luck.get("charm", false)) else -1
				game.reel_pop(at + Vector2(n * (40.0 if lost >= 0 else 26.0), 0), got, label_for(got), lost)


## The strip at this module's state: the skulls it loses become coins.
func odds() -> Array:
	var skulls: int = [Tuning.card_gold_skull, Tuning.card_gold_skull_1, Tuning.card_gold_skull_2][state]
	skulls = roundi(skulls * maxf(0.0, 1.0 - game.card.boost("skull_cut")))   # M89 JACKPOT (snapped to Lucky 7)
	var sevens := 5 if state >= ONE else 0
	return [[COIN, 45 + 22 - skulls + 5 - sevens], [GEM, 18], [HEART, 10], [SEVEN, sevens], [SKULL, skulls]]


## The symbol a roll of 0..99 lands on, on strip `strip`.
static func symbol(strip: Array, roll: int) -> int:
	for o: Array in strip:
		if roll < int(o[1]):
			return int(o[0])
		roll -= int(o[1])
	return COIN


## One turn of the reel: the reward is given now, the widget shows it when the reel stops.
## `at`: where the gold enemy fell (the Lucky Charm's pop shows there when `charm_pop`; a gold
## kill's reel shows both rolls itself, M90).
func spin(at := Vector2.INF, charm_pop := true) -> int:
	var strip := odds()
	var got := int(game.luck_roll(RunState.loot_rng, func(rng: RandomNumberGenerator) -> int: return symbol(strip, rng.randi_range(0, 99)),
			func(v: Variant) -> float: return float(SCORE[int(v)]), SEVEN if state >= ONE else GEM, SKULL, at if charm_pop else Vector2.INF))
	spins += 1
	last = got
	results.append(got)
	_spin_until = RunState.real_time() + Tuning.card_gold_spin_s
	var pay := bits_of(got)
	game.bits += pay
	match got:
		HEART:
			game.heal_heart()
		SEVEN:
			if state >= OVERCLOCKED:
				game.heal_heart()
	if got != SKULL or evolved():
		paid += 1
	if evolved() and pay > _plain_bits(got):
		topped += 1
		evo_sign(at)
	return got


## The bits result `got` pays at this state (M77d: evolved, at least Tuning.card_evo_gold_min).
func bits_of(got: int) -> int:
	var n := _plain_bits(got)
	if n > 0:
		n = roundi(n * (1.0 + game.card.boost("gold_bits")))   # M89 TOLL ROAD (snapped to Path)
	return maxi(n, Tuning.card_evo_gold_min) if evolved() else n


func _plain_bits(got: int) -> int:
	match got:
		COIN:
			return Tuning.card_gold_bits
		GEM:
			return Tuning.card_gold_gem_bits
		SEVEN:
			return seven_bits()
	return 0


## M74f: what a seven pays at this state (77; overclocked 154).
func seven_bits() -> int:
	return Tuning.card_gold_seven_bits_2 if state >= OVERCLOCKED else Tuning.card_gold_seven_bits


## The number a result shows in the room at this state (a seven's is the amplified one).
func label_for(got: int) -> String:
	if evolved() and bits_of(got) > _plain_bits(got) and got != HEART:
		return "+%d" % bits_of(got)   # M77d: topped up
	return "+%d" % seven_bits() if got == SEVEN else label_of(got)


## The small number a result shows in the room ("" none).
static func label_of(got: int) -> String:
	match got:
		COIN:
			return "+%d" % Tuning.card_gold_bits
		GEM:
			return "+%d" % Tuning.card_gold_gem_bits
		SEVEN:
			return "+%d" % Tuning.card_gold_seven_bits
		HEART:
			return "+1"
	return ""


## M78b HOUSE EDGE: an action in STEP MODE stops the next of three windows (a luck draw on
## RunState.loot_rng, this state's strip); the third pays the line: every window's bits, a heart
## for each heart, Tuning.card_house_match_mult times when all three match. Returns the symbol.
func house_stop() -> int:
	var at := game.player.global_position if is_instance_valid(game.player) else Vector2.INF
	var strip := odds()
	var got := int(game.luck_roll(RunState.loot_rng, func(rng: RandomNumberGenerator) -> int: return symbol(strip, rng.randi_range(0, 99)),
			func(v: Variant) -> float: return float(SCORE[int(v)]), SEVEN if state >= ONE else GEM, SKULL, at))
	house.append(got)
	show_sym(got)
	var x := (house.size() - 2) * 48.0   # the three windows side by side over the player
	if house.size() < 3:
		if at != Vector2.INF:
			game.reel_pop(at + Vector2(x, -40), got, "")
		return got
	var pay := 0
	for s in house:
		pay += bits_of(s)
		if s == HEART:
			game.heal_heart()
	if house[0] == house[1] and house[1] == house[2]:
		pay *= maxi(1, Tuning.card_house_match_mult)
	game.bits += pay
	line_paid += pay
	lines += 1
	house = []
	if at != Vector2.INF:
		game.reel_pop(at + Vector2(x, -40), got, "+%d" % pay if pay > 0 else "")
	game.combo_fired(CardCombos.HOUSE_EDGE, id)
	return got


## M78b: the widget's reel turns and stops on `sym` (ROULETTE ROUTE's pick); nothing is paid.
func show_sym(sym: int) -> void:
	last = sym
	_spin_until = RunState.real_time() + Tuning.card_gold_spin_s


## M71c.1: `hit`: the reel just stopped (the widget's window blinks as the room's symbol lands).
func widget_state() -> Dictionary:
	var now := RunState.real_time()
	return {"spin": now < _spin_until, "sym": last, "paid": paid, "hit": spins > 0 and now >= _spin_until and now < _spin_until + 0.35,
		"pays": Tuning.card_gold_seven_bits_2 if state >= OVERCLOCKED else Tuning.card_gold_seven_bits}
