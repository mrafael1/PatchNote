class_name CardStrategy
extends RefCounted
## M128 (owner 2026-12-14, mockup v43 `.check/mockups/v43/strategy.html`): STRATEGY MODE, the
## legendary of Slow motion + Anticipation + Path (anywhere on the card). With it on the card a fight
## (a room not cleared with enemies in it, a boss's too) is turn-based; out of fights play is real time.
## - YOUR TURN: the world is stopped (a RunState pause, PAUSE: every enemy, shot, ally and effect
##   holds; the run's own clock too). One movement and Tuning.card_strategy_shots shots, any order:
##   MOVE (a click inside a ring of card_strategy_move around you, clamped to the floor and off the
##   blocks), DASH (a card_strategy_dash ring; it clears the enemy shots on its line and costs a
##   shot), SHOT (the held gun fires at the pointer: its real shots, mods and all, are run to their
##   end at once by land(); only enemy shots travel between turns; the Katana in hand slashes).
## - END TURN (Space or the bar): the world runs exactly card_strategy_enemy_s of normal game time
##   (counted in physics ticks of game time; the pause comes back at the end of the tick that reaches
##   it), then it is your turn again, the movement and the shots refilled.
## M131: with the Trace module on the card the turn's MOVE and DASH lay a straight trace (mod_trace.gd
## turn_lay); a loop it closes zaps on your turn.
## Anticipation's forecast on your turn: forecast(), straight lines over that second (see there).
## The player's input (HumanInput.turn_hold) gives the body no move, fire, dash or switch while a
## turn fight runs; your turn's actions come from handle() (clicks, keys 1 2 3, Space, the wheel).
## M128.1 STRATEGY DECK (Booster as the 4th chip): your turn's actions are a hand: deck(), draw().
## Nothing here draws from gameplay_rng; the hand's shuffle is on RunState.pick_rng.
## M128.2 (owner 2026-12-14): the bar is a turn panel (key caps on every button and card); RELOAD
## (R) is an action (one of the shots, or one of the hand's plays; Time-reload makes one a turn free)
## and nothing reloads by itself in a turn fight; elites, champions and bosses take
## Tuning.card_strategy_big_dmg damage while a turn fight runs; T turns STRATEGY MODE off and on
## (`enabled`, per run, ON each time the combo forms); the hand is dealt out of a booster pack.

const PAUSE := &"card_strategy"
const OFF := 0
const YOU := 1
const FOES := 2
const MOVE := "MOVE"
const DASH := "DASH"
const SHOT := "SHOT"
const END := "END"
const RELOAD := "RELOAD"          ## M128.2: an action (R)
const TOGGLE_KEY := KEY_T         ## M128.2: STRATEGY MODE off / on (a physical key, free in a run)
## M128.1: the hand's bullet-mod cards (the mockup's three), each a real CardBullets mod or x2 damage.
const PIERCE := "PIERCE"
const SPLIT := "SPLIT"
const HEAVY := "HEAVY"
const CARD_MOD := {PIERCE: "THROUGH", SPLIT: "3 LINES", HEAVY: "X2 DMG"}   ## readouts (a card is 52 art px wide)
const CARD_RAMP := {MOVE: "cyan", DASH: "violet", SHOT: "gold", PIERCE: "orange", SPLIT: "lime", HEAVY: "red"}
const STEP := 1.0 / 60.0
const LAND_STEPS := 240       ## a shot is run at most this many ticks to its end (4 s of flight)
const FX_TRACER_MS := 140
const FX_TRAIL_MS := 300

var game: CardGame
var phase := OFF
var turn := 0
var moved := false
var shots := 0
var mode := ""                ## MOVE / DASH / SHOT / "" (the hand: the selected card's label)
var ran := 0.0                ## game seconds the enemy turn has run so far
var last_ran := 0.0           ## ...and the last one in all (tests)
var fights := 0               ## turn fights entered (tests)
var turns_ended := 0
var landed := 0               ## your shots run to their end (tests)
var pointer := Vector2.INF    ## tests and tools: the pointer in world px (INF: the mouse's)
var fx: Array = []            ## [{k: "tracer" / "trail", from, to, at (msec)}]
var said := ""                ## the bar's last refusal ("RELOADING"), with said_at
var said_at := -100000
var _space_eaten := false     ## the Space that ended the turn is still down: Parry waits for a fresh press
var _ending := false
## M128.1 the hand.
var hand: Array = []          ## [{c: label, used: bool}]
var played := 0
var sel := -1
var draws := 0
var pending_mod := ""         ## the bullet-mod card being played on this shot (CardGame._on_shot reads it)
## M128.2.
var enabled := true           ## T: off = real-time fights with the combo on the card (per run; ON when it forms)
var reloads := 0              ## RELOAD actions taken (tests)
var free_reload_used := false ## Time-reload's free RELOAD this turn is gone
var dealt_at := -100000       ## msec the hand was dealt (the pack's opening runs Tuning.card_strategy_deal_s)
var deal_shift := 0           ## msec (tools: a frame of the deal)
var _big: Array = []          ## the Health components whose taken_mult this fight set


func _init(p_game: CardGame = null) -> void:
	game = p_game


# --- when it runs ----------------------------------------------------------------------------

## STRATEGY MODE is on the card.
func on_card() -> bool:
	return game != null and game.card != null and game.card.has_combo(CardCombos.STRATEGY_MODE)


## M128.1: the hand: STRATEGY DECK (Booster too) is on the card.
func deck_on() -> bool:
	return game != null and game.card != null and game.card.has_combo(CardCombos.STRATEGY_DECK)


## M128.1: the hand's selected card ("" for none).
func selected() -> String:
	return String(hand[sel]["c"]) if sel >= 0 and sel < hand.size() and not bool(hand[sel]["used"]) else ""


## M128.2: the combo is on the card and T has not turned it off.
func active() -> bool:
	return enabled and on_card()


## M128.2: T: STRATEGY MODE off (a running turn fight goes back to real time at once) or on (a fight
## going on starts your turn at once). Returns `enabled`.
func toggle() -> bool:
	if not on_card():
		return enabled
	enabled = not enabled
	if not enabled and phase != OFF:
		leave()
	elif enabled and phase == OFF and wanted():
		_enter()
	return enabled


## M128.2: the combo is on the card, off, and a fight would be turns (the OFF plate shows).
func idle_off() -> bool:
	return not enabled and on_card() and _fight_here()


## A turn fight should run now: the combo, a room not cleared with enemies in it (or coming), the
## run on, nothing else in charge (the armory, a warp, the route screen, a legendary's showcase).
func wanted() -> bool:
	return active() and _fight_here()


func _fight_here() -> bool:
	if game == null or game.card == null or game.ended != &"" or game.stage == null or not is_instance_valid(game.player):
		return false
	if game.terminal != null and game.terminal.is_open:
		return false
	if not game._warp.is_empty() or is_instance_valid(game.route):
		return false
	if game.legend_show != null and game.legend_show.busy():
		return false
	return not game.room().cleared and game.enemies_left() > 0


## A turn fight runs (either side's turn).
func fighting() -> bool:
	return phase != OFF


## Your turn: the world is held.
func your_turn() -> bool:
	return phase == YOU


## Every physics tick of the run (CardGame, before anything else, paused or not).
func tick(delta: float) -> void:
	if _space_eaten and not Input.is_key_pressed(KEY_SPACE):
		_space_eaten = false
	if not enabled and not on_card():
		enabled = true   # M128.2: ON again each time the combo forms
	if phase == YOU:
		land_all()
	if phase != OFF:
		hold_reloads()
		_scale_big()
	if not wanted():
		if phase != OFF:
			leave()
		return
	if phase == OFF:
		_enter()
		return
	if phase == FOES:
		if game.get_tree().paused or _ending:
			return   # the pause menu, a panel: the second waits
		ran += delta
		if ran >= Tuning.card_strategy_enemy_s - 0.0001:
			# This tick still runs (its nodes come after the run's); the world stops after it.
			_ending = true
			_begin_turn.call_deferred()


func _enter() -> void:
	fights += 1
	turn = 0
	HumanInput.turn_hold = true
	var mv := Component.find(game.player, Mover) as Mover
	if mv != null:
		mv.stop()
	if game.player is CharacterBody2D:
		(game.player as CharacterBody2D).velocity = Vector2.ZERO
	_begin_turn()
	_scale_big()


func _begin_turn() -> void:
	_ending = false
	if phase == OFF and turn > 0:
		return   # the fight ended while the deferred call waited
	if phase == FOES:
		last_ran = ran
	phase = YOU
	turn += 1
	ran = 0.0
	moved = false
	shots = Tuning.card_strategy_shots
	mode = MOVE
	free_reload_used = false
	RunState.set_pause(PAUSE, true)
	hold_reloads()
	if deck_on():
		draw()
		dealt_at = Time.get_ticks_msec()


## END TURN: the world runs card_strategy_enemy_s. False when it is not your turn.
func end_turn() -> bool:
	if phase != YOU:
		return false
	phase = FOES
	ran = 0.0
	mode = ""
	sel = -1
	turns_ended += 1
	_space_eaten = Input.is_key_pressed(KEY_SPACE)
	RunState.set_pause(PAUSE, false)
	return true


## The fight is over (cleared, left, the combo broke, the run ended): real time again.
func leave() -> void:
	phase = OFF
	_ending = false
	mode = ""
	hand = []
	sel = -1
	RunState.set_pause(PAUSE, false)
	HumanInput.turn_hold = false
	_unscale_big()
	# M128.2: real time again: an empty gun reloads as it would have after its last round.
	var lo := game.loadout() if game != null and is_instance_valid(game.player) else null
	if lo != null:
		for w in lo.slots:
			if w != null and w.has_magazine() and w.mag_left <= 0 and not w.reloading():
				w.start_reload()


## Space was pressed to end the turn and is still down: the module key on it (Parry) waits.
func space_eaten() -> bool:
	return _space_eaten


# --- your actions ------------------------------------------------------------------------------

## The pointer in world px (the mouse over the room, or `pointer` when a test sets it).
func pointer_world() -> Vector2:
	if pointer != Vector2.INF:
		return pointer
	if game._mouse_ui == Vector2.INF:
		return game.player.global_position if is_instance_valid(game.player) else Vector2.ZERO
	return (game._mouse_ui - Vector2(game.room_at)) * CardGame.WORLD_PX


## The ring of a movement now (0: none to take).
func reach() -> float:
	return Tuning.card_strategy_dash if mode == DASH else Tuning.card_strategy_move


## Where a movement toward `p` ends: inside the ring of `reach_px` around the player, on the
## floor (a body's half from the walls) and off the blocks (walked back toward the player).
func target_of(p: Vector2, reach_px: float) -> Vector2:
	var from: Vector2 = game.player.global_position
	var to := p
	if to.distance_to(from) > reach_px:
		to = from + (to - from).normalized() * reach_px
	var fl := StageRoom.floor_rect().grow(-20.0)
	to = to.clamp(fl.position, fl.end)
	var n := 0
	while game._on_block(to, 20.0) and n < 60:
		to = to.move_toward(from, 8.0)
		n += 1
	return to.round()


## The movement can be taken: your turn, none taken yet (a dash also needs a shot left).
func can_move(dash := false) -> bool:
	if phase != YOU or moved:
		return false
	if dash and game.heat_locked():
		return false   # M132.2: Overheat's cooling delay
	if deck_on():
		# the hand: the selected MOVE or DASH card is the cost
		return played < Tuning.card_strategy_play and selected() == (DASH if dash else MOVE)
	return not dash or shots >= 1


## MOVE (or DASH) toward world point `p`. True when the player moved.
func move_to(p: Vector2, dash := false) -> bool:
	if not can_move(dash):
		return false
	var from: Vector2 = game.player.global_position
	var to := target_of(p, Tuning.card_strategy_dash if dash else Tuning.card_strategy_move)
	if dash:
		if not deck_on():
			shots -= 1
		_clear_shots(from, to)
		fx.append({"k": "trail", "from": from, "to": to, "at": Time.get_ticks_msec()})
		EventBus.player_dashed.emit()
	game.player.global_position = to
	var trace := game.card.module("trace")
	if trace != null:
		trace.call(&"turn_lay", from, to)   # M131: the move lays trace on its line; a loop zaps now
	moved = true
	_spend()
	if not deck_on():
		mode = SHOT if shots > 0 else ""
	return true


## A dash passes through the enemy shots on its line: the ones within card_strategy_dash_clear go.
func _clear_shots(from: Vector2, to: Vector2) -> int:
	var n := 0
	for b in game.get_tree().get_nodes_in_group(&"enemy_projectile"):
		var q := b as Node2D
		if q == null or q.is_queued_for_deletion():
			continue
		if Geometry2D.get_closest_point_to_segment(q.global_position, from, to).distance_to(q.global_position) <= Tuning.card_strategy_dash_clear:
			if q.has_method(&"despawn"):
				q.call(&"despawn")
			else:
				q.queue_free()
			n += 1
	return n


## A shot can be fired: your turn and a shot left (the hand: a SHOT or mod card selected).
## M128.2: never from an empty magazine (RELOAD first).
func can_shoot() -> bool:
	if phase != YOU or empty():
		return false
	if deck_on():
		return played < Tuning.card_strategy_play and (selected() == SHOT or CARD_MOD.has(selected()))
	return shots >= 1


## SHOT at world point `p`: the held gun fires its real shots (they land at once: land_all), the
## Katana in hand slashes. False (and `said`) when the gun cannot: reloading, no gun.
func shoot_at(p: Vector2) -> bool:
	if phase == YOU and empty():
		return _refuse("EMPTY: RELOAD")
	if not can_shoot() or not is_instance_valid(game.player):
		return false
	var dir: Vector2 = (p - game.player.global_position)
	if dir.length() < 1.0:
		return false
	dir = dir.normalized()
	var blade := game.card.module("katana")
	if blade != null and bool(blade.call(&"in_hand")):
		var bw := blade.get(&"blade") as Weapon
		if bw != null:
			bw.ready_in = 0.0
		blade.call(&"swing", dir)
	else:
		var lo := game.loadout()
		var w := lo.current() if lo != null else null
		if w == null:
			return _refuse("NO GUN")
		if w.reloading():
			return _refuse("EMPTY: RELOAD")
		w.ready_in = 0.0
		if w.card_hold:
			w.card_charge = 1.0   # the railgun: a full charge, fired now
			w.card_release = true
		pending_mod = mode if CARD_MOD.has(mode) else ""
		var ok := lo.try_fire(dir)
		pending_mod = ""
		if w.card_hold:
			w.card_release = false
		if not ok:
			return _refuse("EMPTY: RELOAD" if w.reloading() else "JAMMED")
		hold_reloads()   # M128.2: the last round starts no reload in a turn fight
	if not deck_on():
		shots -= 1
		mode = SHOT if shots > 0 else (MOVE if not moved else "")
	_spend()
	land_all()
	return true


# --- M128.2: RELOAD is an action ------------------------------------------------------------------

## The held gun (null: none, or the Katana's blade in hand).
func gun() -> Weapon:
	if game == null or not is_instance_valid(game.player):
		return null
	var blade := game.card.module("katana") if game.card != null else null
	if blade != null and bool(blade.call(&"in_hand")):
		return null
	var lo := game.loadout()
	return lo.current() if lo != null else null


## The held gun's magazine is empty (Infinite ammo never is; the Katana has none).
func empty() -> bool:
	var w := gun()
	return w != null and w.has_magazine() and not w.card_endless and w.mag_left <= 0


## RELOAD would do something: a magazine not full, not endless.
func reload_needed() -> bool:
	var w := gun()
	return w != null and w.has_magazine() and not w.card_endless and (w.mag_left < w.magazine() or w.reloading())


## Time-reload on the card: its perfect reload makes one RELOAD a turn free.
func reload_free() -> bool:
	return not free_reload_used and game.card != null and game.card.module("time_reload") != null


## RELOAD can be taken now: your turn, something to reload, and its cost (a shot; the hand: a play).
func can_reload() -> bool:
	if phase != YOU or not reload_needed():
		return false
	if reload_free():
		return true
	return played < Tuning.card_strategy_play if deck_on() else shots >= 1


## What RELOAD costs now ("FREE", "1 SHOT", "1 PLAY").
func reload_cost() -> String:
	if reload_free():
		return "FREE"
	return "1 PLAY" if deck_on() else "1 SHOT"


## RELOAD (R): the held gun's magazine is full at once, for one action. False (and `said`) if not.
func reload() -> bool:
	if phase != YOU:
		return false
	if not reload_needed():
		var g := gun()
		return _refuse("FULL" if g != null and g.has_magazine() and not g.card_endless else "NO NEED")
	if not can_reload():
		return _refuse("NO ACTION LEFT")
	var w := gun()
	w.reload_left = 0.0
	w.reload_ticks = -1
	w.mag_left = w.magazine()
	reloads += 1
	if reload_free():
		free_reload_used = true
	elif deck_on():
		played += 1
		if played >= Tuning.card_strategy_play:
			sel = -1
			mode = ""
	else:
		shots -= 1
	if not deck_on():
		mode = SHOT if shots > 0 else (MOVE if not moved else "")
	return true


## No reload runs by itself in a turn fight: a reload under way stops (the magazine stays as it is;
## RELOAD fills it). Every gun held.
func hold_reloads() -> void:
	var lo := game.loadout() if game != null and is_instance_valid(game.player) else null
	if lo == null:
		return
	for w in lo.slots:
		if w != null and w.reload_left > 0.0:
			w.reload_left = 0.0
			w.reload_ticks = -1


## An elite, a champion or a boss (their HP is the fight's length).
static func big(foe: Node) -> bool:
	return foe != null and (foe.get(&"card_boss") == true or foe.get(&"card_elite") == true or foe.has_meta(&"card_champion"))


## While a turn fight runs, the big ones take Tuning.card_strategy_big_dmg damage.
func _scale_big() -> void:
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		if not big(e):
			continue
		var h := Component.find(e, Health) as Health
		if h != null and h.taken_mult != Tuning.card_strategy_big_dmg:
			h.taken_mult = Tuning.card_strategy_big_dmg
			_big.append(h)


func _unscale_big() -> void:
	for h: Variant in _big:
		if is_instance_valid(h):
			(h as Health).taken_mult = 1.0
	_big.clear()


func _refuse(what: String) -> bool:
	said = what
	said_at = Time.get_ticks_msec()
	return false


## Your side's shots in the room run to their end now (their own ticks, LAND_STEPS at most): a
## shot lands on your turn. The ones still entering the tree (RunState.spawn is deferred) go on
## the next tick. Returns how many were run.
func land_all() -> int:
	var n := 0
	for p in game.get_tree().get_nodes_in_group(&"player_projectile"):
		var q := p as Node2D
		if q == null or q.is_queued_for_deletion() or bool(q.get(&"_dead")) or q.process_mode == Node.PROCESS_MODE_DISABLED:
			continue
		if q.has_method(&"is_held") and bool(q.call(&"is_held")):
			continue
		land(q)
		n += 1
	return n


## One shot run to its end: hits, pierces, bounces and mods as in play, tick by tick.
func land(q: Node2D) -> void:
	var from := q.global_position
	var to := from
	for i in LAND_STEPS:
		if not is_instance_valid(q) or q.is_queued_for_deletion() or bool(q.get(&"_dead")):
			break
		if q.has_method(&"is_held") and bool(q.call(&"is_held")):
			break
		q.call(&"_physics_process", STEP)
		if is_instance_valid(q):
			to = q.global_position
	landed += 1
	fx.append({"k": "tracer", "from": from, "to": to, "at": Time.get_ticks_msec()})


## The action under key `i` (0, 1, 2: MOVE, DASH, SHOT; the hand: card i).
func pick(i: int) -> bool:
	if phase != YOU:
		return false
	if deck_on():
		return select_card(i)
	var m: String = [MOVE, DASH, SHOT][i] if i >= 0 and i < 3 else ""
	if m == "" or off(m):
		return false
	mode = m
	return true


## A click in the room at world point `p`: the selected action. True when something happened.
func act(p: Vector2) -> bool:
	if phase != YOU or mode == "":
		return false
	if mode == MOVE or mode == DASH:
		return move_to(p, mode == DASH)
	return shoot_at(p)


# --- M128.1: the hand -----------------------------------------------------------------------------

## The deck the hand is drawn from: MOVE x2, DASH, SHOT x4, and one card of each bullet mod the
## guns in hand carry (the Booster's packs): PIERCE, SPLIT; HEAVY (x2 damage) for every other mod.
func deck() -> Array[String]:
	var out: Array[String] = [MOVE, MOVE, DASH, SHOT, SHOT, SHOT, SHOT]
	var have := {}
	var lo := game.loadout()
	if lo != null:
		for w in lo.weapons():
			for m: Dictionary in w.card_mods:
				var id := String(m["id"])
				have[PIERCE if id == "pierce" else (SPLIT if id == "split" else HEAVY)] = true
	for c: String in [HEAVY, PIERCE, SPLIT]:   # sorted as Strings
		if have.has(c):
			out.append(c)
	return out


## Draws card_strategy_draw cards from the deck (a shuffle on RunState.pick_rng, no repeats until
## the deck runs out); a hand with no MOVE or DASH gets a MOVE in place of its first card.
func draw() -> void:
	var d := deck()
	var order: Array[int] = []
	for i in d.size():
		order.append(i)
	for i in range(order.size() - 1, 0, -1):
		var j := RunState.pick_rng.randi_range(0, i)
		var t := order[i]
		order[i] = order[j]
		order[j] = t
	hand = []
	for i in mini(Tuning.card_strategy_draw, order.size()):
		hand.append({"c": d[order[i]], "used": false})
	while hand.size() < Tuning.card_strategy_draw:
		hand.append({"c": SHOT, "used": false})
	if not hand.any(func(h: Dictionary) -> bool: return h["c"] == MOVE or h["c"] == DASH):
		hand[0]["c"] = MOVE
	draws += 1
	played = 0
	sel = -1
	mode = ""


## A card of the hand can be selected: not played, the hand not spent, a movement not taken twice.
func card_open(i: int) -> bool:
	if i < 0 or i >= hand.size() or bool(hand[i]["used"]) or played >= Tuning.card_strategy_play:
		return false
	var c := String(hand[i]["c"])
	if c == MOVE or c == DASH:
		return not moved
	return not empty()   # M128.2: a shot card waits for a RELOAD


func select_card(i: int) -> bool:
	if phase != YOU or not card_open(i):
		return false
	sel = i
	mode = String(hand[i]["c"])
	return true


## The hand: the selected card was played.
func _spend() -> void:
	if not deck_on():
		return
	if sel >= 0 and sel < hand.size():
		hand[sel]["used"] = true
	played += 1
	sel = -1
	mode = ""


## M128.1: a mod card's shot (CardGame._on_shot, the shot not in the tree yet), on top of the gun's
## own mods: PIERCE goes through every enemy in line, SPLIT is a gold split (3 parts), HEAVY x2 damage.
func shape_shot(p: Node) -> void:
	if pending_mod == "" or p == null:
		return
	match pending_mod:
		PIERCE:
			p.set(&"pierce_left", int(p.get(&"pierce_left")) + 99)
		SPLIT:
			CardBullets.apply_one("split", true, p)
		HEAVY:
			p.set(&"damage", float(p.get(&"damage")) * 2.0)


# --- Anticipation's forecast ---------------------------------------------------------------------

## What the enemies' turn will do to a player standing at `at` (world px), straight lines over
## card_strategy_enemy_s: each enemy shot flies on at its speed (walls, bounces and steering left
## out); each enemy with a gun aims at `at` (a new shot is drawn as an aim line only); each other
## enemy walks straight at `at` at its mover's speed, stopping at a bite's reach (no lunges,
## wind-ups or boss patterns). {hit, shots: [[from, to, near]], walkers: [[from, to, bite]], aims: [from]}.
func forecast(at: Vector2) -> Dictionary:
	var out := {"hit": false, "shots": [], "walkers": [], "aims": []}
	var t := Tuning.card_strategy_enemy_s
	for b in game.get_tree().get_nodes_in_group(&"enemy_projectile"):
		var q := b as Node2D
		if q == null or q.is_queued_for_deletion():
			continue
		var v: Variant = q.get(&"velocity")
		var vel: Vector2 = v if v is Vector2 else Vector2.ZERO
		var from := q.global_position
		var to := from + vel * t
		var near := Geometry2D.get_closest_point_to_segment(at, from, to).distance_to(at) <= Tuning.card_strategy_hit_r
		if near:
			out["hit"] = true
		(out["shots"] as Array).append([from, to, near])
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		var f := e as Node2D
		if f == null or not EnemyCommon.targetable(f) or f.has_meta(&"card_ally"):
			continue
		if Component.find(f, Shooter) != null:
			(out["aims"] as Array).append(f.global_position)
			continue
		var mv := Component.find(f, Mover) as Mover
		var speed := mv.speed if mv != null else 0.0
		var d := f.global_position.distance_to(at)
		var step := minf(speed * t, maxf(0.0, d - Tuning.card_strategy_bite_r * 0.85))
		var to := f.global_position.move_toward(at, step)
		var bite := d - step <= Tuning.card_strategy_bite_r
		if bite:
			out["hit"] = true
		(out["walkers"] as Array).append([f.global_position, to, bite])
	return out


## Where the forecast is read from now: the ghost's spot while a movement is aimed, else the player.
func ghost_at() -> Vector2:
	if phase == YOU and (mode == MOVE or mode == DASH) and can_move(mode == DASH):
		return target_of(pointer_world(), reach())
	return game.player.global_position if is_instance_valid(game.player) else Vector2.ZERO


# --- the turn panel (M128.2) -----------------------------------------------------------------------

const BTN_H := 28.0           ## a button of the panel (art px)
const CARD_W := 52.0          ## a card of the hand (M128.3: 58 -> 52, its cap, label and readout still fit)
const CARD_H := 36.0
const CARD_STEP := 55.0       ## the fan: one card to the next. M128.3: CARD_W + 3, no overlap (the owner's rule: the key shows
                              ## on each card; at 48 a lifted card covered the next one's cap and label); the selected one's
                              ## brackets (2 px) stay in the gap
const HAND_TOP := 6.0         ## the hand sits this far into the panel (its top row is over RELOAD / END TURN)
const PANEL_HEAD := 16.0      ## the panel's top row (the actions left, T)
const PANEL_PAD := 5.0

## The key cap of a button (the layout's own label).
static func key_cap(id: Variant) -> String:
	if id is int:
		return InputSetup.physical_cap([KEY_1, KEY_2, KEY_3, KEY_4][clampi(int(id), 0, 3)])
	match String(id):
		MOVE:
			return InputSetup.physical_cap(KEY_1)
		DASH:
			return InputSetup.physical_cap(KEY_2)
		SHOT:
			return InputSetup.physical_cap(KEY_3)
		RELOAD:
			return InputSetup.physical_cap(KEY_R)
		END:
			return "SPACE"
	return ""


## The toggle's key cap ("T" on QWERTY).
static func toggle_cap() -> String:
	return InputSetup.physical_cap(TOGGLE_KEY)


## A key cap's width (art px): the small font's text and 7.
static func cap_w(cap: String) -> float:
	return KitArt.text_width(cap) + 7.0


## A plain button's width: its cap, its label in the big font.
static func button_w(id: String) -> float:
	var label := "END TURN" if id == END else id
	return maxf(56.0, 4.0 + cap_w(key_cap(id)) + 3.0 + KitArt.text_width(label, true) + 5.0)


## The panel's rect on the art frame (the bottom of the room; the top, under the turn plate, when
## the player stands where it would cover them).
func panel_rect() -> Rect2:
	var room := Rect2(Vector2(game.room_at), Vector2(StageRoom.art_size()))
	var w := PANEL_PAD * 2.0
	var h := PANEL_HEAD + PANEL_PAD
	if deck_on():
		var n := maxi(1, _open_cards().size())
		w += (n - 1) * CARD_STEP + CARD_W + 8.0 + button_w(RELOAD) + 4.0 + button_w(END)
		h = HAND_TOP + CARD_H + 4.0 + PANEL_PAD
	else:
		for id: String in [MOVE, DASH, SHOT, RELOAD, END]:
			w += button_w(id) + 4.0
		w -= 4.0
		h += BTN_H
	w = minf(w, room.size.x - 8.0)
	var x := roundf(room.get_center().x - w / 2.0)
	var y := room.end.y - 16.0 - h   # on the floor's bottom edge (the room's last row is under the console line)
	if on_top():
		# Over the room's top wall, the turn plate in its top row (the boss's room: under its bar and plate).
		y = room.position.y + (59.0 if boss_room() else 4.0)
		if game.hud != null and not game.hud.map_ripped:
			# Left of the minimap (it sits in the room's top right).
			var m: Rect2 = game.hud.map_rect()
			m.position += game.hud.position
			if Rect2(x, y, w, h).intersects(m):
				x = maxf(room.position.x + 4.0, m.position.x - 4.0 - w)
	return Rect2(x, y, w, h)


## The boss's room (its health bar on the room's top edge).
func boss_room() -> bool:
	return game.stage != null and game.room().kind == StageRoom.BOSS


## The turn plate is the panel's top row (the panel at the top of a room that is not the boss's).
func plate_in_panel() -> bool:
	return phase == YOU and on_top() and not boss_room()


## The panel goes to the room's top: the player stands in its band at the bottom.
func on_top() -> bool:
	if not is_instance_valid(game.player):
		return false
	var room := Rect2(Vector2(game.room_at), Vector2(StageRoom.art_size()))
	var py: float = room.position.y + game.player.global_position.y / CardGame.WORLD_PX
	var h := HAND_TOP + CARD_H + 4.0 + PANEL_PAD if deck_on() else PANEL_HEAD + PANEL_PAD + BTN_H
	return py > room.end.y - 16.0 - h - 20.0


## The hand's cards still in it (played cards leave): their indices.
func _open_cards() -> Array[int]:
	var out: Array[int] = []
	for i in hand.size():
		if not bool(hand[i]["used"]):
			out.append(i)
	return out


## The panel's buttons (art px on the frame): [{id, label, key, rect}] (the hand: {id: card index,
## card, fan: its y offset in the fan}). The cards come first, left to right (M128.3: side by side).
func buttons() -> Array:
	var pr := panel_rect()
	var x := pr.position.x + PANEL_PAD
	var y := pr.position.y + PANEL_HEAD
	var out: Array = []
	if deck_on():
		var open := _open_cards()
		var n := open.size()
		for j in n:
			var i := open[j]
			var mid := (n - 1) / 2.0
			var fan := roundf(absf(j - mid) * absf(j - mid) * 1.5)
			out.append({"id": i, "label": String(hand[i]["c"]), "key": key_cap(i), "card": hand[i], "fan": fan,
				"rect": Rect2(x + j * CARD_STEP, pr.position.y + HAND_TOP, CARD_W, CARD_H)})
		x += maxi(1, n) * CARD_STEP - CARD_STEP + CARD_W + 8.0
		for id: String in [RELOAD, END]:
			out.append({"id": id, "label": "END TURN" if id == END else id, "key": key_cap(id),
				"rect": Rect2(x, y, button_w(id), BTN_H)})
			x += button_w(id) + 4.0
		return out
	for id: String in [MOVE, DASH, SHOT, RELOAD, END]:
		out.append({"id": id, "label": "END TURN" if id == END else id, "key": key_cap(id), "rect": Rect2(x, y, button_w(id), BTN_H)})
		x += button_w(id) + 4.0
	return out


## A button is off (greyed): its action cannot be taken now.
func off(id: Variant) -> bool:
	match id:
		MOVE:
			return moved
		DASH:
			return moved or shots < 1
		SHOT:
			return shots < 1 or empty()
		RELOAD:
			return not can_reload()
	return false


## The panel's readout under a button's label.
func readout(id: String) -> String:
	var w := gun()
	match id:
		MOVE:
			return "USED" if moved else "5 TILES"
		DASH:
			return "USED" if moved else "-1 SHOT"
		SHOT:
			if empty():
				return "EMPTY"
			if w != null and w.has_magazine() and not w.card_endless:
				return "MAG %d/%d" % [w.mag_left, w.magazine()]
			return "HITS NOW"
		RELOAD:
			if not reload_needed():
				return "FULL" if w != null and w.has_magazine() and not w.card_endless else "NO NEED"
			return reload_cost()
		END:
			return "FOES PLAY %d S" % roundi(Tuning.card_strategy_enemy_s)
	return ""


# --- the hand's deal (M128.2) ----------------------------------------------------------------------

## The pack's opening runs (0..1 done; 1: the hand is out). Under reduce_flashing the cards are just there.
func deal_frac() -> float:
	if not deck_on() or phase != YOU or SaveGame.reduce_flashing():
		return 1.0
	return clampf((Time.get_ticks_msec() + deal_shift - dealt_at) / (Tuning.card_strategy_deal_s * 1000.0), 0.0, 1.0)


func dealing() -> bool:
	return deal_frac() < 1.0


## Any input finishes the deal at once.
func finish_deal() -> void:
	dealt_at = Time.get_ticks_msec() + deal_shift - roundi(Tuning.card_strategy_deal_s * 1000.0) - 1


## The card under the pointer (a hand index, -1: none); the right-most card is on top.
func hovered_card() -> int:
	if not deck_on() or game._mouse_ui == Vector2.INF:
		return -1
	var bs := buttons()
	for j in range(bs.size() - 1, -1, -1):
		var b: Dictionary = bs[j]
		if b.has("card") and (b["rect"] as Rect2).has_point(game._mouse_ui):
			return int(b["id"])
	return -1


## The run's input while a turn fight runs (CardGame._unhandled_input; `ui` the pointer on the art
## frame, `world` in the room). Your turn: a click on the panel picks, in the room acts; 1 2 3 (and
## 4 for the hand) pick; R reloads; T turns STRATEGY MODE off; Space ends the turn; the wheel
## switches guns. A press while the hand is dealt finishes the deal (and still acts). True: taken.
func handle(event: InputEvent, ui: Vector2, world: Vector2) -> bool:
	if phase != YOU:
		return false
	if (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed() and dealing():
		finish_deal()
	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return false
		var code := ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode
		if ke.keycode == KEY_SPACE or code == KEY_SPACE:
			end_turn()
			return true
		if code == TOGGLE_KEY:
			toggle()
			return true
		if code == KEY_R:
			reload()
			return true
		var keys := [KEY_1, KEY_2, KEY_3, KEY_4]
		var i := keys.find(code)
		if i < 0:
			i = keys.find(ke.keycode)
		if i >= 0 and (i < 3 or deck_on()):
			pick(i)
			return true
		return false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return false
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var lo := game.loadout()
			if lo != null:
				lo.switch(1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
			return true
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return mb.button_index == MOUSE_BUTTON_RIGHT and _in_room(ui)
		var bs := buttons()
		for j in range(bs.size() - 1, -1, -1):
			var b: Dictionary = bs[j]
			if (b["rect"] as Rect2).grow(1.0).has_point(ui):
				if b["id"] is int:
					select_card(int(b["id"]))
				elif String(b["id"]) == END:
					end_turn()
				elif String(b["id"]) == RELOAD:
					reload()
				elif not off(b["id"]):
					mode = String(b["id"])
				return true
		if panel_rect().grow(1.0).has_point(ui):
			return true   # the panel's own face: nothing under it acts
		if _in_room(ui):
			act(world)
			return true
	return false


func _in_room(ui: Vector2) -> bool:
	var room := Rect2(Vector2(game.room_at), Vector2(StageRoom.art_size()))
	return room.grow_individual(0, -28, 0, -8).has_point(ui)
