extends CardModule
## PATH (MAP, M76): the player picks the next room. Walking out through a door into an ordinary
## fight room never entered (not the start, the elite's, the restore station's, the shop's or the
## boss's; not one dealt already) opens the route screen (RouteView: the v13 map mockup's scene
## 8) instead of the usual transition: the rooms behind on the left, the next room as two or three
## cards in the middle, the rest of the stage and the locked boss room on the right. The game
## waits while it is up (a choice, like the swap panel). The card taken is what that room becomes:
##   FIGHT    the room as the stage made it (its enemies, its bits);
##   CACHE    the same fight, then a data cache on its floor once it is clean (E opens it:
##            Tuning.card_path_cache_bits bits);
##   ELITE    an elite and its adds instead (StageGen's elite room); the first elite of the stage
##            down drops the key card, a second one Tuning.card_path_elite_bits bits;
##   RESTORE  no enemies, a restore station (E: Tuning.card_path_restore_hearts hearts, once).
## The stage's own elite, restore and boss rooms are never dealt (the key card and the boss door
## work as always) and a room keeps what it was dealt. Which cards: draws on RunState.pick_rng
## (Tuning.card_path_weights; a card other than FIGHT shows once a hand).
## Luck: with Lucky 7 the hand is a CardGame.luck_roll (a hand's worth is its cards' richness:
## FIGHT 0, CACHE and RESTORE 2, ELITE 3 while the key card is unfound, else 2; the dud is a hand
## of fights, the jackpot the richest hand). M78a CARD COUNTING (the Booster in a touching bay)
## and no Lucky 7: the better of two hands (the spark runs from the Booster to this module).
## Richer cards, fewer plain fights.
## M78b ROULETTE ROUTE (Gold in a touching bay): the hand's last card is a SPIN card; taking it
## lets Gold's reel pick what the room becomes (FIGHT / CACHE / ELITE / RESTORE at
## Tuning.card_roulette_weights, a CardGame.luck_roll on RunState.loot_rng: Lucky 7 helps), Gold's
## widget spins to it (skull, coin, seven, heart) and the spark runs from Gold to this module.
## States: PROTOTYPE two cards; 1.0 three; OVERCLOCKED three, each with its exact reward, and
## one reroll a stage (R).
## Ejected: no route screen; the rooms dealt stay what they are (a cache waits for the module).
## M77d EVOLVED (Evolve overclocked): a room the route screen dealt (a card picked) gives
## Tuning.card_evo_path_mult (double) rewards: every kill there drops its bits again, a second
## elite's bounty is paid again (the first one's key card is one key), the CACHE's bits are
## doubled and the RESTORE station heals twice the hearts (CardGame.use_station asks
## reward_mult). A small lime sign as the doubled bits drop.

const CARDS: Array[String] = ["fight", "cache", StageRoom.ELITE, "restore"]
const KINDS := {"fight": "normal", "cache": "cache", StageRoom.ELITE: StageRoom.ELITE, "restore": "fountain", "spin": "spin"}
const NAMES := {"fight": "FIGHT", "cache": "CACHE", StageRoom.ELITE: "ELITE", "restore": "RESTORE", "spin": "SPIN"}
## M78b ROULETTE ROUTE: the symbol Gold's reel shows for the room it picked.
const SPIN_SYM := {"fight": 4, "cache": 0, StageRoom.ELITE: 1, "restore": 3}

var opened := 0              ## route screens opened
var dealt := 0               ## rooms dealt (the run)
var moves := 0               ## the choice moved (sounds)
var rerolls := 0
var lucky := 0               ## hands made richer by the Booster's draw
var caches_opened := 0
var doubled := 0             ## M77d: bits the evolution added in dealt rooms
var spun := 0                ## M78b ROULETTE ROUTE: SPIN cards taken
var last_spin := ""          ## ...and the room the reel picked last
var hand: Array[String] = [] ## the hand shown (or the last one)
var pick := -1               ## the card taken from it (-1: none yet)
var _dangers: Array = []     ## the hand's danger bars (the widget)
var _cache: CardCache


func _memo() -> Dictionary:
	if not game.memo.has(id):
		game.memo[id] = {"dealt": {}, "caches": {}}
	return game.memo[id]


func on_slot() -> void:
	game.room_view.path_deals = deals
	game.room_view.queue_redraw()
	_show_cache(game.room())
	KitArt.tex_of("route_bg|%d|%d" % [StageRoom.art_size().x, StageRoom.art_size().y], func() -> KitBuf:
		return KitPath.backdrop(StageRoom.art_size().x, StageRoom.art_size().y))


func on_eject() -> void:
	game.room_view.path_deals = Callable()
	game.room_view.queue_redraw()
	_drop_cache()


## Cards a hand holds in this state.
func hand_size() -> int:
	return 2 if state == PROTOTYPE else 3


## True when walking into room `index` deals it (the route screen opens).
func deals(index: int) -> bool:
	if game.stage == null or index < 0 or index >= game.stage.rooms.size():
		return false
	var r := game.stage.rooms[index]
	return r.kind == StageRoom.NORMAL and not r.visited and not r.cleared and not (_memo()["dealt"] as Dictionary).has(index)


## The kind room `index` was dealt ("" none).
func dealt_as(index: int) -> String:
	return String((_memo()["dealt"] as Dictionary).get(index, ""))


## A new hand for room `to`, on RunState.pick_rng (through the luck draw). Returns it.
func draw_hand(to: int) -> Array[String]:
	var n := hand_size()
	var roll := func(rng: RandomNumberGenerator) -> Array: return _roll(rng, n)
	var score := func(h: Variant) -> float: return worth(h as Array)
	var jackpot: Array = [StageRoom.ELITE, "cache", "restore"].slice(0, n)
	var dud: Array = []
	for i in n:
		dud.append("fight")
	var got: Array
	if game.card.module("lucky_7") == null and game.card.has_combo(CardCombos.CARD_COUNTING):
		var a := _roll(RunState.pick_rng, n)
		var b := _roll(RunState.pick_rng, n)
		got = b if worth(b) > worth(a) else a
		lucky += int(worth(b) > worth(a))
		game.combo_fired(CardCombos.CARD_COUNTING, "booster")
	else:
		got = game.luck_roll(RunState.pick_rng, roll, score, jackpot, dud)
	if game.card.has_combo(CardCombos.ROULETTE_ROUTE) and not got.is_empty():
		got = got.duplicate()
		got[got.size() - 1] = "spin"   # M78b: the last card is the reel's
	hand.assign(got)
	pick = -1
	_memo()["to"] = to
	_dangers = []
	for c in hand:
		_dangers.append(int(card_info(c, to)["danger"]))
	return hand


## `n` cards: each one a weighted draw; a card other than FIGHT drawn twice is a FIGHT.
func _roll(rng: RandomNumberGenerator, n: int) -> Array:
	var w := Tuning.card_path_weights
	var total := 0
	for x in w:
		total += x
	var out: Array = []
	for i in n:
		var r := rng.randi_range(0, maxi(1, total) - 1)
		var c := CARDS[0]
		for j in CARDS.size():
			if r < w[j]:
				c = CARDS[j]
				break
			r -= w[j]
		out.append("fight" if c != "fight" and c in out else c)
	return out


## What a hand is worth to the luck draw.
func worth(h: Array) -> float:
	var s := 0.0
	for c: String in h:
		match c:
			"cache", "restore":
				s += 2.0
			StageRoom.ELITE:
				s += 3.0 if game.key == &"none" else 2.0
	return s


## What card `c` shows for room `to`: {kind (the room kind it makes), name, danger, safe, reward,
## amount, exact}.
func card_info(c: String, to: int) -> Dictionary:
	var r := game.stage.rooms[to]
	var n := r.spawns.size()
	var v := {"card": c, "kind": KINDS[c], "name": NAMES[c], "exact": state >= OVERCLOCKED}
	match c:
		"spin":
			v.merge({"danger": 0, "safe": false, "reward": "spin", "amount": 0, "exact": false})
		"fight":
			v.merge({"danger": StageRoom.danger_for(n, StageRoom.NORMAL), "safe": n == 0, "reward": "bits", "amount": n * Tuning.card_bits_per_kill})
		"cache":
			v.merge({"danger": StageRoom.danger_for(n, StageRoom.NORMAL), "safe": n == 0, "reward": "cache",
				"amount": Tuning.card_path_cache_bits + n * Tuning.card_bits_per_kill})
		StageRoom.ELITE:
			var key := game.key == &"none"
			v.merge({"danger": 3, "safe": false, "reward": "key" if key else "bits",
				"amount": (Tuning.card_elite_bits if key else Tuning.card_path_elite_bits) + (Tuning.card_elite_adds + 1) * Tuning.card_bits_per_kill})
		"restore":
			v.merge({"danger": 0, "safe": true, "reward": "hearts", "amount": Tuning.card_path_restore_hearts})
	return v


## The route screen's choice moved (its sound).
func moved() -> void:
	moves += 1


## Overclocked: one reroll a stage. True when it rerolled (a new hand on pick_rng).
func can_reroll() -> bool:
	return state >= OVERCLOCKED and not bool(_memo().get("rerolled", false))


func reroll() -> bool:
	if not can_reroll() or not _memo().has("to"):
		return false
	_memo()["rerolled"] = true
	rerolls += 1
	draw_hand(int(_memo()["to"]))
	return true


## The route screen opened for room `to`: the rooms a card would change are baked in the
## background while the player reads it (RoomView.queue_variant).
func route_opened(to: int) -> void:
	opened += 1
	var r := game.stage.rooms[to]
	for c in hand:
		if c == StageRoom.ELITE or c == "restore":
			game.room_view.queue_variant(r, KINDS[c])
		elif c == "spin":
			for k: String in [StageRoom.ELITE, "restore"]:
				game.room_view.queue_variant(r, KINDS[k])


## True when room `to` can become card `c` at once (its new art, if it needs one, is baked).
func room_ready(to: int, c: String) -> bool:
	if c == "spin":   # M78b: the reel may pick either room that needs its art
		return room_ready(to, StageRoom.ELITE) and room_ready(to, "restore")
	if c != StageRoom.ELITE and c != "restore":
		return true
	return game.room_view.variant_ready(to, KINDS[c]) or game.room_view.baked(to) and game.stage.rooms[to].kind == KINDS[c]


## M78b ROULETTE ROUTE: the reel picks a room card (a luck draw on RunState.loot_rng).
func spin_room() -> String:
	var w := Tuning.card_roulette_weights
	var roll := func(rng: RandomNumberGenerator) -> String:
		var total := 0
		for x in w:
			total += x
		var r := rng.randi_range(0, maxi(1, total) - 1)
		for j in CARDS.size():
			if r < w[j]:
				return CARDS[j]
			r -= w[j]
		return CARDS[0]
	var score := func(v: Variant) -> float: return worth([v])
	var jackpot := StageRoom.ELITE if game.key == &"none" else "cache"
	return String(game.luck_roll(RunState.loot_rng, roll, score, jackpot, "fight"))


## Room `to` becomes card `c` (the route screen's GO). M78b: a SPIN card becomes what the reel picks.
func deal(to: int, c: String) -> void:
	var r := game.stage.rooms[to]
	pick = hand.find(c)
	if c == "spin":
		c = spin_room()
		spun += 1
		last_spin = c
		var gold := game.card.module("gold")
		if gold != null:
			gold.call(&"show_sym", int(SPIN_SYM[c]))
		game.combo_fired(CardCombos.ROULETTE_ROUTE, "gold")
	(_memo()["dealt"] as Dictionary)[to] = c
	dealt += 1
	match c:
		"cache":
			r.kind = StageRoom.CACHE
		StageRoom.ELITE:
			r.kind = StageRoom.ELITE
			r.blocks = []
			r.spawns = []
			StageGen._spawns(r, RunState.pick_rng)
		"restore":
			r.kind = StageRoom.FOUNTAIN
			r.blocks = []
			r.spawns = []
	if c == StageRoom.ELITE or c == "restore":
		if not game.room_view.adopt_variant(to, r.kind):
			game.room_view.unbake(to)
	game.room_view.drop_variants()
	game.hud.forget_map()


# --- the CACHE room's data cache ------------------------------------------------------------------

func _drop_cache() -> void:
	if is_instance_valid(_cache):
		_cache.queue_free()
	_cache = null


## The cache of room `room` when it waits there (its spot is kept in the memo).
func _show_cache(room: StageRoom) -> void:
	_drop_cache()
	var spot: Variant = (_memo()["caches"] as Dictionary).get(room.index)
	if spot is Vector2:
		_place(spot, false)


func on_room_entered(room: StageRoom) -> void:
	_show_cache(room)


func on_room_cleared(room: StageRoom) -> void:
	if room.kind != StageRoom.CACHE or (_memo()["caches"] as Dictionary).has(room.index):
		return
	var at := game.free_spot(StageRoom.middle() + Vector2(0, -40))
	(_memo()["caches"] as Dictionary)[room.index] = at
	_place(at, true)


func _place(at: Vector2, fresh: bool) -> void:
	_cache = CardCache.new()
	_cache.name = "PathCache"
	_cache.position = at.round()
	_cache.fresh = fresh
	game.world.add_child(_cache)


func cache_near() -> bool:
	return is_instance_valid(_cache) and not _cache.open and _cache.ready() and is_instance_valid(game.player) \
			and game.player.global_position.distance_to(_cache.position) <= Tuning.card_cache_reach


func tick(_delta: float) -> void:
	if is_instance_valid(_cache):
		_cache.near = cache_near()


func on_action(action: StringName) -> void:
	if action == &"interact" and not game.offer_near() and game.drop_near() < 0 and cache_near():
		open_cache()


## E beside the cache: its bits burst out. False without one.
func open_cache() -> bool:
	if not cache_near():
		return false
	_cache.open_now()
	caches_opened += 1
	(_memo()["caches"] as Dictionary)[game.current] = true
	var mult := reward_mult(game.current)
	game.drop_bits(_cache.position, Tuning.card_path_cache_bits * mult, 58.0)
	if mult > 1:
		evo_sign(_cache.position + Vector2(0, -40))
	return true


## M77d: the rewards of room `index` times this (evolved: a room the route screen dealt).
func reward_mult(index: int) -> int:
	return maxi(1, Tuning.card_evo_path_mult) if evolved() and dealt_as(index) != "" else 1


## M77d evolved: a kill in a dealt room drops its bits again (a second elite's bounty too).
func on_kill(enemy: Node, _info: DamageInfo) -> void:
	var extra := reward_mult(game.current) - 1
	if extra <= 0 or not (enemy is Node2D) or enemy.get(&"card_boss") == true:
		return
	var at := (enemy as Node2D).global_position
	var n := Tuning.card_bits_per_kill * extra
	if enemy.get(&"card_elite") == true and game.key != &"none":
		n += Tuning.card_path_elite_bits * extra
	doubled += n
	game.drop_bits(at, n, 30.0)
	evo_sign(at + Vector2(0, -30))


func widget_state() -> Dictionary:
	var kinds: Array = []
	for c in hand:
		kinds.append(KINDS[c])
	return {"hand": kinds, "danger": _dangers, "pick": pick, "open": is_instance_valid(game.route), "dealt": (_memo()["dealt"] as Dictionary).size(),
		"reroll": 0 if state < OVERCLOCKED else (1 if can_reroll() else 2)}
