class_name TurnBattle
extends RefCounted
## M65b (PLAN 0.13.1 decisions 4-5, 0.13.2): a small turn battle, built to grow into Stage 3's RPG.
## An intent loop (the enemy's moves are a fixed cycle the player can read), commands as data, and
## features switched on one at a time: nothing exists by default, so turn 1 is ATTACK only.
##
## Pure sim: no node, no drawing, no clock of its own (the owner calls `step(delta)` on a physics
## tick) and no RNG, so a run replays. A pick is an answer applied on a tick (`pick(i)`); a turn bot
## (`bot_pick()`) plays it for tools.
##
## Features, in order A: attack (there from the start), bars (the HP numbers and its next move),
## dodge, kit (the path's commands), items (hotfixes; the battle frame comes with them). One is
## switched on before each pick until all are in; until then the player is held at 1 HP and the
## enemy at HOLD_HP. With every piece in, at LAST_HP it splits into its last form (hits x1.3).

signal unlocked(feature: StringName)
signal acted(cmd: Dictionary, damage: int)
signal enemy_acted(intent: Dictionary, damage: int)
signal ended(won: bool)

const ORDER: Array[StringName] = [&"attack", &"bars", &"dodge", &"kit", &"items"]
const PICK := &"pick"
const UNLOCK := &"unlock"
const ACT := &"act"
const ENEMY := &"enemy"
const SPLIT := &"split"
const WIN := &"win"
const LOSE := &"lose"

const UNLOCK_S := 2.2      ## a piece lands: the line, the slip, the ring
const ACT_S := 0.6
const ENEMY_S := 0.9
const SPLIT_S := 2.4
const END_S := 1.2
const HOLD_HP := 40        ## the enemy's floor until every piece is in
const LAST_HP := 35        ## its last form starts here
const LAST_MULT := 1.3
const HOTFIX := 15
const HELP_HP := 15

## The enemy's moves, in a cycle: {id, name, dmg, hits, guard, weak, say}.
const INTENTS: Array[Dictionary] = [
	{"id": &"bite", "name": "Bite", "dmg": 6, "say": "Bite: a small hit"},
	{"id": &"volley", "name": "Bone volley", "dmg": 4, "hits": 2, "say": "Bone volley: two small hits"},
	{"id": &"windup", "name": "Wind-up", "dmg": 0, "guard": true, "say": "Wind-up: guards (half damage). CRUNCH next"},
	{"id": &"crunch", "name": "CRUNCH", "dmg": 16, "say": "CRUNCH: a big hit"},
	{"id": &"reel", "name": "Off balance", "dmg": 0, "weak": true, "say": "Off balance: takes double"},
]
## Arcade's cards as commands.
const CARDS := {
	&"pistol": {"name": "Pistol", "pow": 10, "info": "card: 10 dmg"},
	&"shotgun": {"name": "Shotgun", "pow": 4, "hits": 3, "info": "card: 3 x 4 dmg"},
	&"laser": {"name": "Laser", "pow": 14, "pierce": true, "info": "card: 14, ignores its guard"},
	&"launcher": {"name": "Launcher", "pow": 20, "info": "card: 20 dmg"},
}
const DECK: Array[StringName] = [&"laser", &"launcher", &"shotgun", &"pistol"]

var path: StringName = &""          ## the kit: arsenal, auto, survival
var has := {&"attack": true}
var p_max := 40
var p_hp := 40
var b_max := 99
var b_hp := 99
var li := 0                         ## the intent's index
var turn := 0                       ## picks made
var state: StringName = PICK
var t := 0.0
var cur := {}
var dodging := false
var hand: Array[StringName] = [&"pistol", &"shotgun"]
var drawn := 0
var xp := 0.0
var rounds := 6
var items := 2
var last := false
var newest: StringName = &"attack"  ## the piece that landed last (its NEW ring)
var new_for := 2.5                  ## seconds the ring still shows
var last_text := ""                 ## what just happened, for the drawing ("-10", "dodge")
var _pending := -1


func all_in() -> bool:
	return next_unlock() == &""


func next_unlock() -> StringName:
	for f in ORDER:
		if not has.has(f):
			return f
	return &""


func pieces() -> int:
	var n := 0
	for f in ORDER:
		if has.has(f):
			n += 1
	return n


## Every piece at once (a retry keeps them), and the last form if it was reached.
func restore(n_pieces: int, at_last: bool) -> void:
	for i in clampi(n_pieces, 1, ORDER.size()):
		has[ORDER[i]] = true
	newest = &""
	new_for = 0.0
	if at_last and all_in():
		last = true
		b_hp = LAST_HP
	elif all_in():
		b_hp = mini(b_hp, 70)


func intent() -> Dictionary:
	return INTENTS[li % INTENTS.size()]


## The commands on the menu now: [{id, name, info, key (its feature), pow, hits, pierce, slot}].
func commands() -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"id": &"attack", "name": "Attack", "pow": 7, "info": "7 dmg, plain", "key": &"attack"}]
	if has.has(&"dodge"):
		out.append({"id": &"dodge", "name": "Dodge", "info": "skip its next hit", "key": &"dodge"})
	if has.has(&"kit"):
		match path:
			&"auto":
				out.append({"id": &"nova", "name": "Nova", "pow": 8, "info": "8 dmg, +40% xp", "key": &"kit"})
				out.append({"id": &"evolve", "name": "Evolve", "pow": 28,
						"info": "xp full: 28 dmg" if xp >= 1.0 else "needs a full xp bar", "key": &"kit"})
			&"survival":
				out.append({"id": &"fire", "name": "Fire", "pow": 13, "info": "13 dmg, 1 round (%d/6)" % rounds, "key": &"kit"})
				out.append({"id": &"reload", "name": "Reload", "info": "refill, takes the turn", "key": &"kit"})
			_:
				for i in hand.size():
					var c: Dictionary = (CARDS[hand[i]] as Dictionary).duplicate()
					c["id"] = &"card"
					c["slot"] = i
					c["key"] = &"kit"
					out.append(c)
	if has.has(&"items"):
		out.append({"id": &"item", "name": "Hotfix", "info": "+%d hp (%d left)" % [HOTFIX, items], "key": &"items"})
	return out


func usable(c: Dictionary) -> bool:
	if state != PICK:
		return false
	match c.get("id"):
		&"evolve":
			return xp >= 1.0
		&"fire":
			return rounds > 0
		&"reload":
			return rounds < 6
		&"item":
			return items > 0
	return true


## The player's answer: command `i` of commands(). Applied on the next step. False: not now.
func pick(i: int) -> bool:
	var cs := commands()
	if i < 0 or i >= cs.size() or not usable(cs[i]) or _pending >= 0:
		return false
	_pending = i
	return true


## What a command would do to the enemy now.
func damage_of(c: Dictionary) -> int:
	var it := intent()
	var m := 2.0 if bool(it.get("weak", false)) else 1.0
	var g := 0.5 if bool(it.get("guard", false)) and not bool(c.get("pierce", false)) else 1.0
	var total := 0
	for h in int(c.get("hits", 1)):
		total += roundi(float(c.get("pow", 0)) * m * g)
	return total


## The turn bot: dodge the CRUNCH, a hotfix under 16 HP, reload when empty, else the hardest hit.
func bot_pick() -> int:
	var cs := commands()
	var it := intent()
	var best := 0
	var bv := -1.0
	for i in cs.size():
		var c := cs[i]
		if not usable(c):
			continue
		var v := float(damage_of(c))
		match c.id:
			&"dodge":
				v = 999.0 if it.id == &"crunch" else -1.0
			&"item":
				v = 500.0 if p_hp < 16 else -1.0
			&"reload":
				v = 40.0 if rounds == 0 else -1.0
		if v > bv:
			bv = v
			best = i
	return best


func over() -> bool:
	return state == WIN or state == LOSE


func step(delta: float) -> void:
	t += delta
	new_for = maxf(0.0, new_for - delta)
	match state:
		PICK:
			if not all_in() and turn >= pieces():   # one piece per turn, before the pick
				var f := next_unlock()
				has[f] = true
				newest = f
				new_for = UNLOCK_S + 1.5
				state = UNLOCK
				t = 0.0
				_pending = -1
				unlocked.emit(f)
			elif _pending >= 0:
				cur = commands()[_pending]
				_pending = -1
				turn += 1
				state = ACT
				t = 0.0
		UNLOCK:
			if t >= UNLOCK_S:
				state = PICK
				t = 0.0
		ACT:
			if t >= ACT_S:
				_act()
		SPLIT:
			if t >= SPLIT_S:
				last = true
				state = ENEMY
				t = 0.0
		ENEMY:
			if t >= ENEMY_S:
				_enemy()
		WIN, LOSE:
			pass


func _act() -> void:
	var c := cur
	var total := 0
	match c.id:
		&"dodge":
			dodging = true
			last_text = "dodge"
		&"reload":
			rounds = 6
			last_text = "reload"
		&"item":
			items -= 1
			p_hp = mini(p_max, p_hp + HOTFIX)
			last_text = "+%d" % HOTFIX
		_:
			total = damage_of(c)
			match c.id:
				&"card":
					hand[int(c.slot)] = DECK[drawn % DECK.size()]
					drawn += 1
				&"nova":
					xp = minf(1.0, xp + 0.4)
				&"evolve":
					xp = 0.0
				&"fire":
					rounds -= 1
			var nb := b_hp - total
			if not all_in():
				nb = maxi(HOLD_HP, nb)
			if not last:
				nb = maxi(LAST_HP, nb)
			b_hp = maxi(0, nb)
			last_text = "-%d" % total if has.has(&"bars") else "thud"
	acted.emit(c, total)
	t = 0.0
	if b_hp <= 0:
		state = WIN
		ended.emit(true)
	elif not last and all_in() and b_hp <= LAST_HP:
		state = SPLIT
	else:
		state = ENEMY


func _enemy() -> void:
	var it := intent()
	var dmg := 0
	if dodging:
		dodging = false
		last_text = "miss" if int(it.get("dmg", 0)) > 0 else ""
	else:
		for h in int(it.get("hits", 1)):
			dmg += roundi(float(it.get("dmg", 0)) * (LAST_MULT if last else 1.0))
		var np := p_hp - dmg
		if not all_in():
			np = maxi(1, np)   # nobody dies before every piece is in
		p_hp = maxi(0, np)
		last_text = ("-%d" % dmg if has.has(&"bars") else "ow") if dmg > 0 else ""
	enemy_acted.emit(it, dmg)
	li += 1
	t = 0.0
	if p_hp <= 0:
		state = LOSE
		ended.emit(false)
	else:
		state = PICK


## One line of everything that decides a replay (the hash reads it).
func digest() -> String:
	return "%d:%d:%d:%s:%d:%d:%d:%d:%d" % [turn, b_hp, p_hp, state, pieces(), li, rounds, items, roundi(xp * 10.0)]
