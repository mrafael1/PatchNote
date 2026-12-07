extends CardModule
## BOOSTER (LOOT): kills fill a gauge; a full gauge drops a pack on the stack; F opens one.
## The gauge is the Arcade path's (PackMeter counts).
## M74 (owner 2026-12-03, the new idea): a pack holds BULLET-MOD CARDS, and opening it stops
## nothing: F tears the top pack open over the player's head (PackTear, a few frames) and its
## cards land on free floor near the player. Walking onto a card puts its mod on the gun in
## hand (CardBullets); the other card of that pack fizzles. Cards left on the floor fizzle after
## Tuning.card_mod_card_life seconds or when the room is left.
## Which mods a pack deals: CardBullets.IDS (sorted as Strings) shuffled on RunState.pick_rng.
## Silver or gold: a luck draw (CardGame.luck_roll on RunState.loot_rng, Tuning.card_mod_gold_chance).
## Ejected: the gauge, the waiting packs and the cards on the floor go; the mods on the guns stay.
## States: PROTOTYPE 1 card a pack; 1.0 2 cards (take one, the other fizzles); OVERCLOCKED 2
## cards and each gun holds Tuning.card_mod_slots_2 mods (a new one fills the free place, then
## pushes the oldest out).
## M77d EVOLVED (Evolve overclocked): every card can be taken: taking one no longer fizzles its
## sibling and a card waits on the floor with no clock (no blink). Leaving the room still clears
## the floor (the cards stay in the room they were dealt in: gone). A small lime sign at a card
## taken whose sibling stays.

const PackMeter := preload("res://paths/arsenal/pack_meter.gd")

var meter: RefCounted
var packs := 0
var opened := 0
var taken := 0               ## cards taken
var fizzled := 0             ## cards that fizzled
var cards: Array[ModCard] = []   ## the cards on the floor now
var last_deal: Array[Dictionary] = []   ## the last pack's cards: [{id, gold}]
var _def: PathDef


func on_slot() -> void:
	_def = PathDef.new()
	_def.pack_every = Tuning.card_pack_every
	meter = PackMeter.new()
	meter.def = _def
	meter.on_card = add_pack


func on_eject() -> void:
	meter = null
	packs = 0
	_fizzle_all()


## M89.3: an armory upgrade keeps the gauge and the stacked packs.
func carry() -> Dictionary:
	var d := {"packs": packs, "opened": opened, "taken": taken, "fizzled": fizzled, "frac": _gauge_frac}
	if meter != null:
		d["kills"] = meter.kills
		d["cards"] = meter.cards
	return d


func restore(d: Dictionary) -> void:
	packs = int(d.get("packs", 0))
	opened = int(d.get("opened", 0))
	taken = int(d.get("taken", 0))
	fizzled = int(d.get("fizzled", 0))
	_gauge_frac = float(d.get("frac", 0.0))
	if meter != null and d.has("kills"):
		meter.kills = int(d["kills"])
		meter.cards = int(d["cards"])


## One more pack on the stack (the gauge filled; M80 PANIC ROOM: the Locked room's cache).
func add_pack() -> void:
	packs = mini(packs + 1, Tuning.card_pack_stack)


## M89 STACKED DECK / LOCKDOWN: a snapped boost's share of a kill, carried until it makes one more.
var _gauge_frac := 0.0


func on_kill(_enemy: Node, _info: DamageInfo) -> void:
	if meter != null:
		meter.add(1)
		_gauge_frac += game.card.boost("pack_gauge")
		if _gauge_frac >= 1.0:
			_gauge_frac -= 1.0
			meter.add(1)


func on_action(action: StringName) -> void:
	if action == &"open_pack":
		open()


func on_room_entered(_room: StageRoom) -> void:
	_fizzle_all()


## Cards a pack deals at this state.
func cards_per_pack() -> int:
	return Tuning.card_mod_cards if state == PROTOTYPE else Tuning.card_mod_cards_1


## Mods a gun holds at this state.
func mod_room() -> int:
	return Tuning.card_mod_slots_2 if state >= OVERCLOCKED else 1


## A pack's cards: different mods (ids sorted as Strings, shuffled on RunState.pick_rng), each
## silver or gold (a luck draw on RunState.loot_rng).
func deal() -> Array[Dictionary]:
	var ids: Array[String] = CardBullets.IDS.duplicate()
	ids.sort()
	for i in range(ids.size() - 1, 0, -1):
		var j := RunState.pick_rng.randi_range(0, i)
		var tmp := ids[i]
		ids[i] = ids[j]
		ids[j] = tmp
	var out: Array[Dictionary] = []
	# M74f: Lucky 7's "7" pops over the player's head (where the pack tears).
	var over := game.player.global_position + Vector2(0, -40) if is_instance_valid(game.player) else Vector2.INF
	var n := cards_per_pack()
	if game.luck_again(over):
		n += 1   # M77d: Lucky 7 evolved: the pack's draw happens twice, one more card
	for i in mini(ids.size(), n):
		var gold := bool(game.luck_roll(RunState.loot_rng, func(rng: RandomNumberGenerator) -> bool: return rng.randf() < Tuning.card_mod_gold_chance,
				func(v: Variant) -> float: return 1.0 if bool(v) else 0.0, true, null, over))
		out.append({"id": ids[i], "gold": gold})
	return out


## Opens the top pack: no pause, no panel. False with no pack or when the run is over.
func open() -> bool:
	if packs <= 0 or game.ended != &"" or not is_instance_valid(game.player):
		return false
	packs -= 1
	opened += 1
	last_deal = deal()
	var spots := game.floor_spots(last_deal.size())
	game.pack_fx()
	for i in last_deal.size():
		cards.append(game.add_mod_card(String(last_deal[i]["id"]), bool(last_deal[i]["gold"]), spots[i], opened))
	return true


func tick(delta: float) -> void:
	if cards.is_empty() or not is_instance_valid(game.player):
		return
	var me: Vector2 = game.player.global_position
	for c in cards.duplicate():
		if not is_instance_valid(c) or c.out != "":
			cards.erase(c)
			continue
		if not evolved():
			c.age += delta   # M77d: evolved, no card fizzles: its clock stands still
		if c.age >= Tuning.card_mod_card_life:
			_fizzle(c)
		elif c.landed() and me.distance_to(c.spot) <= Tuning.card_mod_reach:
			take(c)


## The player walked onto card `c`: its mod goes on the gun in hand; its sibling fizzles.
func take(c: ModCard) -> bool:
	var lo := game.loadout()
	var w := lo.current()
	if w == null or not is_instance_valid(c) or c.out != "":
		return false
	CardBullets.give(w, c.mod_id, c.gold, mod_room())
	taken += 1
	cards.erase(c)
	c.leave("taken")
	game.mod_fx(c.spot, lo.active)
	for other in cards.duplicate():
		if is_instance_valid(other) and other.deal == c.deal:
			if evolved():
				evo_sign(other.spot + Vector2(0, -30))   # M77d: its sibling stays
			else:
				_fizzle(other)
	return true


func _fizzle(c: ModCard) -> void:
	cards.erase(c)
	if is_instance_valid(c) and c.out == "":
		fizzled += 1
		c.leave("fizzled")


func _fizzle_all() -> void:
	for c in cards.duplicate():
		_fizzle(c)
	cards = []


func widget_state() -> Dictionary:
	return {"packs": packs, "fill": meter.progress() if meter != null else 0.0}
