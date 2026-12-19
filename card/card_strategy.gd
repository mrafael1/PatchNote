class_name CardStrategy
extends RefCounted
## M128 (owner 2026-12-14, mockup v43 `.check/mockups/v43/strategy.html`): STRATEGY MODE, the
## legendary of Slow motion + Anticipation + Path (anywhere on the card). With it on the card a fight
## (a room not cleared with enemies in it, a boss's too) is turn-based; out of fights play is real time.
## - YOUR TURN: the world is stopped (a RunState pause, PAUSE: every enemy, shot, ally and effect
##   holds; the run's own clock too). M128: one movement and two shots (M132.4: 3 actions, below):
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
## Nothing here draws from any RNG.
## M128.2 (owner 2026-12-14): the bar is a turn panel (key caps on every button); RELOAD (R) is an
## action (one of the shots; Time-reload makes one a turn free) and nothing reloads by itself in a
## turn fight; elites, champions and bosses take Tuning.card_strategy_big_dmg damage while a turn
## fight runs; T turns STRATEGY MODE off and on (`enabled`, per run, ON each time the combo forms).
## M132.3 (owner 2026-12-14): STRATEGY DECK (the hand of cards, M128.1) is gone. STRATEGY SQUAD
## (Trainer as the 4th chip; M137.1: no longer a combo, just STRATEGY MODE with a Trainer): your turn is your side's turn: the player and each awake monster (a
## HIVE MIND pack is one) are units; each monster has 1 MOVE (a Tuning.card_squad_move ring) and 1
## ACTION (its own attack on an enemy in its reach: mod_trainer.gd turn_attack). Tab or a click on
## a unit selects it (`unit`: -1 the player, else the team index); a spent monster passes the turn
## on by itself. With SQUAD on the card the monsters never act on their own in a turn fight
## (squad()); without it they act on the enemy's turn as before.
## M132.4 (owner 2026-12-15): actions are points: Tuning.card_strategy_actions (3) a turn, any mix;
## MOVE, DASH, SHOT and RELOAD each cost 1 (Time-reload's first RELOAD a turn stays free), END TURN
## nothing. STRATEGY SQUAD's monsters play AFTER your turn: END TURN starts the SQUAD phase (the
## world still held), one monster after the other in team order, each with Tuning.card_squad_actions
## (2) of MOVE / ATTACK; a spent monster or NEXT (Tab) passes to the next one; after the last (or
## END TURN in the phase) the enemies play. No unit is selected by hand any more.
## M134.1 (owner 2026-12-15: "modules that give mechanics should either be an action or a bonus"):
## every module with a verb of its own on the card is a MODULE ACTION on your turn (MOD_ACTIONS: a
## button in the panel's second row, keys 4-9 in bay order, its module key too when it is not Space;
## 1 of the turn's actions each, dark while it cannot act): BLINK (Teleport, a click in its ring),
## HOOK (Grapple, a click: the hook is run to its end at once), SLASH (Katana, a click), STANCE (Parry:
## armed now, it runs through the enemies' whole turn and ends at its first parry), DRINK (Flask),
## REWIND (Undo: back to where you stood at the start of your last turn), PACK (Booster), FORM / LEAP
## (Transform; SHOT is the claws in form), CAPTURE (Trainer, a click on an enemy in reach), FUSE
## (Fusion), M135 PORT (Port forwarding: a click on free floor places its next port; shots go through
## the ports on both turns: land() steps each shot through them). Their real-time keys do nothing in a turn fight (CardGame.module_key_pressed). Every
## other module is a BONUS: its passive keeps working (most on the enemies' turn, when time runs);
## Auto-fire fires the held gun once by itself at END TURN; Cursor acts on the enemies' turn.
## Polish (owner 2026-12-15: "you should be able to break crates, equip a weapon, etc."): on your turn
## the use key (E) does what it does in play, free (no action), at its real reach: a floor gun, a chip,
## a cache, the offer (CardGame._held_interact); a panel it opens pauses over the turn. A crate is solid
## (a MOVE or a DASH ends off it: _on_crate); SHOT, SLASH and blasts break it (their real hit paths).

const PAUSE := &"card_strategy"
const OFF := 0
const YOU := 1
const FOES := 2
const SQUAD := 3                  ## M132.4: the squad's turn, after yours (the world held)
const MOVE := "MOVE"
const DASH := "DASH"
const SHOT := "SHOT"
const END := "END"
const RELOAD := "RELOAD"          ## M128.2: an action (R)
const TOGGLE_KEY := KEY_T         ## M128.2: STRATEGY MODE off / on (a physical key, free in a run)
const ATTACK := "ATTACK"          ## M132.3: a monster's action (2)
const NEXT := "NEXT"              ## M132.3: the next monster (Tab; M132.4: in the SQUAD phase, in team order)
const UNIT_KEY := KEY_TAB
const AIM_R := 60.0               ## M132.3: an ATTACK click this near an enemy aims at it
const STEP := 1.0 / 60.0
const LAND_STEPS := 240       ## a shot is run at most this many ticks to its end (4 s of flight)
const FX_TRACER_MS := 140
const FX_TRAIL_MS := 300
## M134.1: the module actions: module id -> [its label, what it aims at ("point": a click in its
## ring, "foe": a click on an enemy, "": at once)]. The panel lists the ones on the card in bay order.
## Slow motion, Anticipation and Path are STRATEGY MODE itself; Cursor is a bonus (the enemies' turn).
const MOD_ACTIONS := {
	"teleport": ["BLINK", "point"], "grapple": ["HOOK", "point"], "katana": ["SLASH", "point"],
	"parry": ["STANCE", ""], "flask": ["DRINK", ""], "undo": ["REWIND", ""], "booster": ["PACK", ""],
	"transform": ["FORM", ""], "trainer": ["CAPTURE", "foe"], "fusion": ["FUSE", ""],
	"port_forwarding": ["PORT", "point"],   # M135: a click on free floor places the next port
}
const MOD_KEYS: Array[Key] = [KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9]
const ROW_GAP := 4.0          ## M134.1: between two rows of buttons (the module actions' row under yours)
const MARKS := 2              ## M134.1: turn-start spots kept for REWIND (this turn's and the last one's)

var game: CardGame
var phase := OFF
var turn := 0
var actions := 0              ## M132.4: your actions left this turn (MOVE, DASH, SHOT, RELOAD: 1 each)
var mode := ""                ## MOVE / DASH / SHOT / "" (the SQUAD phase: MOVE / ATTACK / "")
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
## M128.2.
var enabled := true           ## T: off = real-time fights with the combo on the card (per run; ON when it forms)
var reloads := 0              ## RELOAD actions taken (tests)
var free_reload_used := false ## Time-reload's free RELOAD this turn is gone
var _big: Array = []          ## the Health components whose taken_mult this fight set
## M132.3 STRATEGY SQUAD.
var unit := -1                ## the SQUAD phase's monster (the Trainer's team index; -1 outside it)
var squad_left := {}          ## M132.4: team index -> its actions left in the SQUAD phase
var unit_moves := 0           ## monster MOVEs taken (tests)
var unit_attacks := 0         ## monster ACTIONs taken (tests)
## M134.1 module actions and bonuses.
var mod_uses := 0             ## module actions taken (tests)
var parry_armed := false      ## STANCE was taken: the stance runs through the next enemy turn
var auto_shots := 0           ## Auto-fire's END TURN shots (tests)
var _marks: Array = []        ## the player at each turn's start, oldest first (REWIND): {at, gun, mag, reload, total, ticks, hp}


func _init(p_game: CardGame = null) -> void:
	game = p_game


# --- when it runs ----------------------------------------------------------------------------

## STRATEGY MODE is on the card.
func on_card() -> bool:
	return game != null and game.card != null and game.card.has_combo(CardCombos.STRATEGY_MODE)


## M132.3: the squad: you control your monsters in turn fights. M137.1 (owner 2026-12-15: "it is not a
## legendary, just how the squad works in strategy"): no combo any more: STRATEGY MODE on the card and
## the Trainer anywhere on it (its awake monsters with a body play the SQUAD TURN: _start_squad).
func squad_on() -> bool:
	return on_card() and game.card.module("trainer") != null


## M137.1: the turn-start spots REWIND goes back to (oldest first; UndoFx's ghost reads them).
func rewind_marks() -> Array:
	return _marks


## M132.3: the monsters take orders now (a turn fight with SQUAD): mod_trainer.gd's tick asks it and
## then lets no monster act on its own (they still take hits on the enemy's turn).
func squad() -> bool:
	return phase != OFF and squad_on()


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
	if game.hotfix != null and game.hotfix.is_open():
		return false   # M137: HOTFIX's card first; the turns begin once its line is picked
	# Polish (owner 2026-12-15: "legendary combos only fire visually in the debug room"): the training
	# ground's one room has no spawn list, so CardGame.enter_room marks it cleared at once and no fight
	# ever ran there; its held targets are a fight while any stands. (A run never has `training`.)
	if game.training != null:
		return game.enemies_left() > 0
	return not game.room().cleared and game.enemies_left() > 0


## A turn fight runs (either side's turn).
func fighting() -> bool:
	return phase != OFF


## Your turn: the world is held.
func your_turn() -> bool:
	return phase == YOU


## M132.4: the squad's turn (after yours): the world is still held, the monsters take orders.
func squad_turn() -> bool:
	return phase == SQUAD


## M132.4: the world is held and the run's input is the strategy's (your turn or the squad's).
func holding() -> bool:
	return phase == YOU or phase == SQUAD


## Every physics tick of the run (CardGame, before anything else, paused or not).
func tick(delta: float) -> void:
	if _space_eaten and not Input.is_key_pressed(KEY_SPACE):
		_space_eaten = false
	if not enabled and not on_card():
		enabled = true   # M128.2: ON again each time the combo forms
	if holding():
		land_all()
	if phase == SQUAD and not unit_left(unit):
		next_unit()   # M132.4: the active monster is gone (its body left the room): the next one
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
	_marks = []
	parry_armed = false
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
	actions = Tuning.card_strategy_actions
	mode = MOVE
	free_reload_used = false
	unit = -1
	squad_left = {}
	parry_armed = false
	_mark()
	RunState.set_pause(PAUSE, true)
	hold_reloads()


## M134.1: where the player stands as this turn starts (REWIND's spots), with the gun in hand's
## magazine and the hearts; MARKS kept, oldest first.
func _mark() -> void:
	if game == null or not is_instance_valid(game.player):
		return
	var h := Component.find(game.player, Health) as Health
	var w: Weapon = game.loadout().current() if game.loadout() != null else null
	_marks.append({"at": game.player.global_position, "gun": w, "mag": w.mag_left if w != null else 0,
		"reload": w.reload_left if w != null else 0.0, "total": w.reload_total if w != null else 0.0,
		"ticks": w.reload_ticks if w != null else -1, "hp": h.hp() if h != null else 0.0})
	while _marks.size() > MARKS:
		_marks.pop_front()


## END TURN: your turn ends; with STRATEGY SQUAD and a monster to play the SQUAD phase starts (the
## world still held), else (and END TURN in the SQUAD phase) the world runs card_strategy_enemy_s.
## False when it is neither your turn nor the squad's.
func end_turn() -> bool:
	if phase == YOU:
		turns_ended += 1
		_space_eaten = Input.is_key_pressed(KEY_SPACE)
		_auto_shot()   # M134.1: Auto-fire's bonus
		if _start_squad():
			return true
		_to_foes()
		return true
	if phase == SQUAD:
		_space_eaten = Input.is_key_pressed(KEY_SPACE)
		_to_foes()
		return true
	return false


## The enemies' turn: the world runs.
func _to_foes() -> void:
	phase = FOES
	ran = 0.0
	mode = ""
	unit = -1
	squad_left = {}   # what a monster did not take is dropped (no carry over)
	RunState.set_pause(PAUSE, false)
	if parry_armed:
		# M134.1 STANCE: the stance runs through this enemy turn (mod_parry.gd turn_stance).
		parry_armed = false
		var parry := game.card.module("parry") if game.card != null else null
		if parry != null:
			parry.call(&"turn_stance")


## The fight is over (cleared, left, the combo broke, the run ended): real time again.
func leave() -> void:
	phase = OFF
	_ending = false
	mode = ""
	unit = -1
	squad_left = {}
	parry_armed = false
	_marks = []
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
## M132.3: `origin` another unit's spot (a monster's move).
func target_of(p: Vector2, reach_px: float, origin := Vector2.INF) -> Vector2:
	var from: Vector2 = game.player.global_position if origin == Vector2.INF else origin
	var to := p
	if to.distance_to(from) > reach_px:
		to = from + (to - from).normalized() * reach_px
	var fl := StageRoom.floor_rect().grow(-20.0)
	to = to.clamp(fl.position, fl.end)
	var n := 0
	while (game._on_block(to, 20.0) or _on_crate(to)) and n < 60:
		to = to.move_toward(from, 8.0)
		n += 1
	return to.round()


## Polish (owner 2026-12-15): a standing crate (the Crates module's) is solid as in play: a MOVE or a
## DASH ends off it (walked back toward the player), never inside it. A SHOT, a SLASH or a blast breaks it.
func _on_crate(p: Vector2) -> bool:
	var crates := game.card.module("crates") if game.card != null else null
	if crates == null:
		return false
	for c: CardCrate in crates.call(&"standing"):
		if c.rect().grow(20.0).has_point(p):
			return true
	return false


## A movement can be taken: your turn and an action left (M132.4: any number a turn, 1 action each).
func can_move(dash := false) -> bool:
	if phase != YOU or actions < 1:
		return false
	if dash and _heat():
		return false   # M132.2: Overheat's cooling delay
	return true


## M132.2: Overheat's cooling delay runs (DASH and the module actions that heat wait; M134.1: one
## place asks the game).
func _heat() -> bool:
	return game.heat_locked()


## M132.4: an action was spent: the mode to offer next (a movement hands over to SHOT, as before;
## SHOT stays SHOT; an empty gun or nothing to shoot goes back to MOVE; none left: "").
func _after_action() -> void:
	if actions < 1:
		mode = ""
	elif can_shoot():
		mode = SHOT
	else:
		mode = MOVE


## MOVE (or DASH) toward world point `p`. True when the player moved.
func move_to(p: Vector2, dash := false) -> bool:
	if not can_move(dash):
		return false
	var from: Vector2 = game.player.global_position
	var to := target_of(p, Tuning.card_strategy_dash if dash else Tuning.card_strategy_move)
	actions -= 1
	if dash:
		_clear_shots(from, to)
		fx.append({"k": "trail", "from": from, "to": to, "at": Time.get_ticks_msec()})
		EventBus.player_dashed.emit()
	game.player.global_position = to
	var trace := game.card.module("trace")
	if trace != null:
		trace.call(&"turn_lay", from, to)   # M131: the move lays trace on its line; a loop zaps now
	_after_action()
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


## A shot can be fired: your turn and an action left (M132.4).
## M128.2: never from an empty magazine (RELOAD first).
func can_shoot() -> bool:
	if phase != YOU or actions < 1:
		return false
	return beast_form() or not empty()   # M134.1: in the beast form SHOT is the claws (no magazine)


## M134.1: Transform's beast form runs (SHOT swipes; LEAP is its module action from 1.0).
func beast_form() -> bool:
	var t := game.card.module("transform") if game != null and game.card != null else null
	return t != null and bool(t.call(&"in_form"))


## SHOT at world point `p`: the held gun fires its real shots (they land at once: land_all), the
## Katana in hand slashes. False (and `said`) when the gun cannot: reloading, no gun.
func shoot_at(p: Vector2) -> bool:
	if phase == YOU and empty() and not beast_form():
		return _refuse("EMPTY: RELOAD")
	if not can_shoot() or not is_instance_valid(game.player):
		return false
	var dir: Vector2 = (p - game.player.global_position)
	if dir.length() < 1.0:
		return false
	dir = dir.normalized()
	var blade := game.card.module("katana")
	if beast_form():
		game.card.module("transform").call(&"turn_swipe", dir)   # M134.1: the claws, at once
	elif blade != null and bool(blade.call(&"in_hand")):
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
		var ok := lo.try_fire(dir)
		if w.card_hold:
			w.card_release = false
		if not ok:
			return _refuse("EMPTY: RELOAD" if w.reloading() else "JAMMED")
		hold_reloads()   # M128.2: the last round starts no reload in a turn fight
	actions -= 1
	land_all()
	_after_action()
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


## RELOAD can be taken now: your turn, something to reload, and its cost (an action).
func can_reload() -> bool:
	if phase != YOU or not reload_needed():
		return false
	if reload_free():
		return true
	return actions >= 1


## What RELOAD costs now ("FREE", "1 ACTION").
func reload_cost() -> String:
	if reload_free():
		return "FREE"
	return "1 ACTION"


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
	else:
		actions -= 1
	_after_action()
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


## One shot run to its end: hits, pierces, bounces and mods as in play, tick by tick. M135: each step
## goes through Port forwarding's ports (a shot entering one leaves the other); the tracer then runs
## from where it left the last port.
func land(q: Node2D) -> void:
	var from := q.global_position
	var to := from
	var port := game.card.module("port_forwarding") if game != null and game.card != null else null
	if port != null:
		port.call(&"step_shot", q)   # where it starts (a shot born in a port leaves the other)
		from = q.global_position
	for i in LAND_STEPS:
		if not is_instance_valid(q) or q.is_queued_for_deletion() or bool(q.get(&"_dead")):
			break
		if q.has_method(&"is_held") and bool(q.call(&"is_held")):
			break
		q.call(&"_physics_process", STEP)
		if port != null and is_instance_valid(q) and not q.is_queued_for_deletion() and bool(port.call(&"step_shot", q)):
			var fl: Array = (port.get(&"flashes") as Array).back()   # [the port it entered, the one it left, ...]
			fx.append({"k": "tracer", "from": from, "to": fl[0], "at": Time.get_ticks_msec()})
			from = q.global_position
		if is_instance_valid(q):
			to = q.global_position
	landed += 1
	fx.append({"k": "tracer", "from": from, "to": to, "at": Time.get_ticks_msec()})


## The action under key `i` (0, 1, 2: MOVE, DASH, SHOT; M132.4 the SQUAD phase: 0, 1: MOVE, ATTACK).
func pick(i: int) -> bool:
	if not holding():
		return false
	var ids: Array = [MOVE, ATTACK] if phase == SQUAD else [MOVE, DASH, SHOT]
	if phase == YOU:
		ids.append_array(mod_ids())   # M134.1: keys 4-9, the module actions in bay order
	var m: String = ids[i] if i >= 0 and i < ids.size() else ""
	if m == "":
		return false
	if is_mod(m):
		return mod_pick(m)
	if off(m):
		return false
	mode = m
	return true


## A click in the room at world point `p`: the selected action (yours, or the SQUAD phase's monster's).
## True when something happened.
func act(p: Vector2) -> bool:
	if not holding() or mode == "":
		return false
	if phase == SQUAD:
		return unit_move(unit, p) if mode == MOVE else unit_attack(unit, p)
	if mode == MOVE or mode == DASH:
		return move_to(p, mode == DASH)
	if is_mod(mode):
		return mod_act(mode, p)
	return shoot_at(p)


# --- M134.1: the module actions ------------------------------------------------------------------------

## Module `id` has an action in a turn fight (MOD_ACTIONS).
static func is_mod(id: String) -> bool:
	return MOD_ACTIONS.has(id)


## The module actions on the card now, in bay order (your turn's second row; none in the SQUAD phase).
func mod_ids() -> Array[String]:
	var out: Array[String] = []
	if phase == SQUAD or game == null or game.card == null:
		return out
	for id: String in game.card.ids():
		if is_mod(id) and not out.has(id) and game.card.module(id) != null:
			out.append(id)
	return out


## Module action `id`'s label on its button (Transform in form: LEAP).
func mod_label(id: String) -> String:
	if id == "transform" and beast_form():
		return "LEAP"
	return String((MOD_ACTIONS.get(id, [id.to_upper(), ""]) as Array)[0])


## What module action `id` aims at: "point", "foe" or "" (at once).
func mod_target(id: String) -> String:
	if id == "transform":
		return "point" if beast_form() else ""
	return String((MOD_ACTIONS.get(id, ["", ""]) as Array)[1])


## Module action `id`'s key cap: 4, 5, ... by its place in the row (the layout's own label).
func mod_cap(id: String) -> String:
	var i := mod_ids().find(id)
	return InputSetup.physical_cap(MOD_KEYS[i]) if i >= 0 and i < MOD_KEYS.size() else ""


## The ring a module action aims in (world px; 0: none): the blink's distance, the hook's range, the
## slash's lunge and reach, the leap, the capture's reach.
func mod_reach(id: String) -> float:
	match id:
		"teleport":
			return Tuning.card_teleport_distance
		"grapple":
			return Tuning.card_hook_range
		"katana":
			return Tuning.card_katana_lunge + Tuning.card_katana_reach
		"transform":
			return Tuning.card_beast_leap if beast_form() else 0.0
		"trainer":
			return Tuning.card_trainer_reach
	return 0.0


## Why module action `id` cannot be taken now ("": it can): the dark button's readout and the refusal.
## Your actions left are not asked here (mod_ok does).
func mod_why(id: String) -> String:
	var m := game.card.module(id) if game != null and game.card != null else null
	if m == null or not is_instance_valid(game.player):
		return "OFFLINE"
	match id:
		"teleport":
			if _heat() or int(m.get(&"charges")) <= 0:
				return "COOLING"
		"grapple":
			if _heat() or float(m.get(&"cooldown")) > 0.0 or is_instance_valid(m.get(&"hook")):
				return "COOLING"
		"katana":
			if m.get(&"blade") == null:
				return "NO BLADE"
		"parry":
			if parry_armed:
				return "ARMED"
			if _heat() or float(m.get(&"cool_left")) > 0.0 or bool(m.call(&"in_stance")):
				return "COOLING"
		"flask":
			if int(m.get(&"charges")) <= 0:
				return "EMPTY"
			var h := Component.find(game.player, Health) as Health
			if h != null and h.hp() >= h.max_hp() - 0.001:
				return "FULL HP"
		"undo":
			if _heat() or float(m.get(&"cooldown")) > 0.0:
				return "COOLING"
			if _marks.is_empty():
				return "NOTHING"
		"booster":
			if int(m.get(&"packs")) <= 0:
				return "NO PACK"
		"transform":
			if beast_form():
				if m.state < CardModule.ONE:
					return "IN FORM"
				if _heat() or bool(m.call(&"leaping")) or float(m.get(&"_leap_cool")) > 0.0:
					return "COOLING"
			elif _heat() or not bool(m.call(&"full")):
				return "CHARGING"
		"trainer":
			if _heat():
				return "COOLING"
			if (m.get(&"team") as Array).size() >= int(m.call(&"cap")):
				return "TEAM FULL"
			if capture_targets().is_empty():
				return "NONE NEAR"
		"fusion":
			if not bool(m.call(&"ready")):
				return "NOT READY"
		"port_forwarding":
			if _heat():
				return "COOLING"
	return ""


## Module action `id` can be taken now: your turn, an action left, nothing in its way.
func mod_ok(id: String) -> bool:
	return phase == YOU and actions >= 1 and is_mod(id) and mod_why(id) == ""


## A module action's button or key: one that aims is picked (its ring shows, a click in the room takes
## it); one that does not is taken at once. False (and `said`) when it cannot act.
func mod_pick(id: String) -> bool:
	if phase != YOU:
		return false
	if actions < 1:
		return _refuse("NO ACTION LEFT")
	var why := mod_why(id)
	if why != "":
		return _refuse(why)
	if mod_target(id) != "":
		mode = id
		return true
	return mod_act(id)


## The enemies CAPTURE can take now: capturable (Trainer's rule) and within its reach of the player.
func capture_targets() -> Array[Node2D]:
	var out: Array[Node2D] = []
	var tr := trainer()
	if tr == null or not is_instance_valid(game.player):
		return out
	var me: Vector2 = game.player.global_position
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		var foe := e as Node2D
		if foe != null and bool(tr.call(&"capturable", foe)) and foe.global_position.distance_to(me) <= Tuning.card_trainer_reach:
			out.append(foe)
	return out


## The enemy a CAPTURE click at `p` takes: of capture_targets, the nearest `p` within AIM_R (null: none).
func capture_target(p: Vector2) -> Node2D:
	var best: Node2D = null
	var best_d := AIM_R
	for foe in capture_targets():
		var d := foe.global_position.distance_to(p)
		if d <= best_d:
			best_d = d
			best = foe
	return best


## Module action `id`, aimed at world point `p` when it aims (INF: one that does not). One of your
## actions; the module's own rules (its cooldown, charges, state) as in real time. True when it acted.
func mod_act(id: String, p := Vector2.INF) -> bool:
	if phase != YOU or not is_mod(id):
		return false
	if actions < 1:
		return _refuse("NO ACTION LEFT")
	var why := mod_why(id)
	if why != "":
		return _refuse(why)
	var m := game.card.module(id)
	var me: Vector2 = game.player.global_position
	var aim := mod_target(id)
	if aim != "" and p == Vector2.INF:
		return false
	var dir := (p - me).normalized() if aim == "point" and p.distance_to(me) >= 1.0 else Vector2.ZERO
	if aim == "point" and dir == Vector2.ZERO and id != "port_forwarding":   # (a port may go under your feet)
		return false
	var ok := false
	match id:
		"teleport":
			ok = bool(m.call(&"blink", dir, minf(p.distance_to(me), Tuning.card_teleport_distance)))
			if ok:
				fx.append({"k": "trail", "from": me, "to": game.player.global_position, "at": Time.get_ticks_msec()})
				var trace := game.card.module("trace")
				if trace != null:
					trace.call(&"_blink", RunState.game_time)   # the blink's line now, not on the enemies' turn
		"grapple":
			ok = bool(m.call(&"turn_throw", dir))
			if ok:
				fx.append({"k": "hook", "from": me, "to": m.get(&"last_head"), "at": Time.get_ticks_msec()})
				var trace := game.card.module("trace")
				if trace != null and game.player.global_position.distance_to(me) >= 1.0:
					trace.call(&"turn_lay", me, game.player.global_position)   # a zip to a wall lays its line
		"katana":
			var bw := m.get(&"blade") as Weapon
			bw.ready_in = 0.0
			m.call(&"swing", dir)
			ok = true
		"parry":
			parry_armed = true   # the stance starts with the enemies' turn (_to_foes)
			ok = true
		"flask":
			ok = bool(m.call(&"drink"))
		"undo":
			# The start of your last turn first, else of this one.
			ok = bool(m.call(&"turn_rewind", _marks.duplicate()))
		"booster":
			ok = bool(m.call(&"open"))
		"transform":
			ok = bool(m.call(&"turn_leap", dir, p.distance_to(me))) if beast_form() else bool(m.call(&"start"))
		"trainer":
			var foe := capture_target(p)
			if foe == null:
				return _refuse("OUT OF REACH")
			ok = bool(m.call(&"capture", foe))
		"fusion":
			ok = bool(m.call(&"try_fuse"))
		"port_forwarding":
			if not bool(m.call(&"free_at", p)):
				return _refuse("NO FLOOR")
			ok = bool(m.call(&"place", p))
	if not ok:
		return _refuse("BLOCKED")
	actions -= 1
	mod_uses += 1
	land_all()
	_after_action()
	return true


## M134.1 Auto-fire (a BONUS in turn fights: its own fire waits there): END TURN fires the held gun
## once by itself at the nearest enemy in sight (its pick: range and a clear line), free. The shot
## flies on the enemies' turn (it lands at once when the squad plays first). Not the blade, not in
## the beast form, not from an empty magazine.
func _auto_shot() -> void:
	var auto := game.card.module("auto_fire") if game.card != null else null
	if auto == null or not is_instance_valid(game.player) or beast_form() or empty() or gun() == null:
		return
	var t := auto.call(&"pick") as Node2D
	if t == null:
		return
	var lo := game.loadout()
	var w := lo.current()
	w.ready_in = 0.0
	if lo.try_fire((t.global_position - game.player.global_position).normalized(), true):
		auto_shots += 1
		hold_reloads()


# --- M132.3 / M132.4: STRATEGY SQUAD, the squad's turn after yours ----------------------------------

## The Trainer module on the card (null: none).
func trainer() -> CardModule:
	return game.card.module("trainer") if game != null and game.card != null else null


## M132.4: END TURN with SQUAD: each awake monster with a body in the room gets
## Tuning.card_squad_actions, the first in team order is up. False: no monster to play (no phase).
func _start_squad() -> bool:
	unit = -1
	squad_left = {}
	if not squad_on():
		return false
	var tr := trainer()
	var team: Array = tr.get(&"team")
	for i in team.size():
		if not bool(team[i]["asleep"]) and tr.call(&"body", i) != null:
			squad_left[i] = Tuning.card_squad_actions
	if squad_left.is_empty():
		return false
	phase = SQUAD
	unit = squad_units()[0]
	mode = MOVE
	return true


## Monster `i`'s body in the room (null: none, or no such monster).
func unit_body(i: int) -> Node2D:
	var tr := trainer()
	if tr == null or i < 0 or i >= (tr.get(&"team") as Array).size():
		return null
	return tr.call(&"body", i) as Node2D


## The monsters of this squad phase, in team order.
func squad_units() -> Array[int]:
	var out: Array[int] = []
	for i: int in squad_left:
		out.append(i)
	out.sort()
	return out


## Monster `i`'s actions left this squad phase (0: none, or not its phase).
func unit_actions(i: int) -> int:
	return int(squad_left.get(i, 0)) if phase == SQUAD else 0


## M132.4: monster `i` can act: the SQUAD phase, its go, an action left and its body in the room.
func can_unit_move(i: int) -> bool:
	return phase == SQUAD and i == unit and unit_actions(i) >= 1 and unit_body(i) != null


func can_unit_act(i: int) -> bool:
	return can_unit_move(i)


## Monster `i` still has something to do this squad phase (its go now or to come).
func unit_left(i: int) -> bool:
	return phase == SQUAD and unit_actions(i) >= 1 and unit_body(i) != null


## The player still has an action this turn.
func player_left() -> bool:
	return actions > 0


## M132.4: the monster after the active one (team order) that still has something to do (-1: none).
func _next_after() -> int:
	for i in squad_units():
		if i > unit and unit_left(i):
			return i
	return -1


## Tab / NEXT in the SQUAD phase: the active monster passes (what it has left is dropped); the next
## monster in team order is up, or, after the last, the enemies play.
func next_unit() -> bool:
	if phase != SQUAD:
		return false
	if squad_left.has(unit):
		squad_left[unit] = 0
	var nx := _next_after()
	if nx < 0:
		_to_foes()
		return true
	unit = nx
	mode = MOVE
	return true


## MOVE of monster `i` toward world point `p`: inside its ring (Tuning.card_squad_move), on the
## floor, off the blocks (as the player's). True when it moved.
func unit_move(i: int, p: Vector2) -> bool:
	if not can_unit_move(i):
		return false
	var n := unit_body(i)
	var from := n.global_position
	var to := target_of(p, Tuning.card_squad_move, from)
	trainer().call(&"turn_move", i, to)
	squad_left[i] = unit_actions(i) - 1
	unit_moves += 1
	fx.append({"k": "step", "from": from, "to": to, "at": Time.get_ticks_msec()})
	_after_unit(i)
	return true


## ACTION of monster `i`: its own attack on the enemy nearest `p` (within AIM_R of it) that is in its
## reach. False (and `said`) when none is.
func unit_attack(i: int, p: Vector2) -> bool:
	if not can_unit_act(i):
		return false
	var foe := unit_target(i, p)
	if foe == null:
		return _refuse("OUT OF REACH")
	if not bool(trainer().call(&"turn_attack", i, foe)):
		return _refuse("BLOCKED")
	squad_left[i] = unit_actions(i) - 1
	unit_attacks += 1
	land_all()   # a shooter's shot lands at once as yours do (it enters the tree next tick: tick() lands it)
	_after_unit(i)
	return true


## After monster `i` took an action: ATTACK picked while an enemy is in its reach (else MOVE), or,
## spent, the next monster (after the last: the enemies).
func _after_unit(i: int) -> void:
	if unit != i:
		return
	if unit_left(i):
		mode = ATTACK if not unit_targets(i).is_empty() else MOVE
	else:
		next_unit()


## Monster `i`'s attack reach (world px; 0: none).
func unit_reach(i: int) -> float:
	var tr := trainer()
	return float(tr.call(&"turn_reach", i)) if tr != null and unit_body(i) != null else 0.0


## The enemies monster `i` can attack now (in its reach and its line).
func unit_targets(i: int) -> Array[Node2D]:
	var out: Array[Node2D] = []
	var tr := trainer()
	if tr == null or unit_body(i) == null:
		return out
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		var foe := e as Node2D
		if foe == null or not EnemyCommon.targetable(foe) or foe.has_meta(&"card_ally") or foe.has_meta(&"card_transforming"):
			continue
		if bool(tr.call(&"can_attack", i, foe)):
			out.append(foe)
	return out


## The enemy an ATTACK click at `p` aims at: of those in reach, the nearest `p` within AIM_R (null: none).
func unit_target(i: int, p: Vector2) -> Node2D:
	var best: Node2D = null
	var best_d := AIM_R
	for foe in unit_targets(i):
		var d := foe.global_position.distance_to(p)
		if d <= best_d:
			best_d = d
			best = foe
	return best


## Monster `i`'s name on the panel ("BEETLE", "PACK X3").
func unit_name(i: int) -> String:
	var tr := trainer()
	if tr == null or i < 0 or i >= (tr.get(&"team") as Array).size():
		return ""
	var m: Dictionary = (tr.get(&"team") as Array)[i]
	if int(m.get("pack", 1)) > 1:
		return "PACK X%d" % int(m["pack"])
	return String(m["look"]).get_slice("_", 0).to_upper()


func unit_lv(i: int) -> int:
	var tr := trainer()
	if tr == null or i < 0 or i >= (tr.get(&"team") as Array).size():
		return 0
	return int(((tr.get(&"team") as Array)[i] as Dictionary)["lv"])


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
## (M132.4: on your turn only; the SQUAD phase reads it from the player.)
func ghost_at() -> Vector2:
	if phase == YOU and (mode == MOVE or mode == DASH) and can_move(mode == DASH):
		return target_of(pointer_world(), reach())
	var at := mod_spot()
	if at != Vector2.INF:
		return at
	return game.player.global_position if is_instance_valid(game.player) else Vector2.ZERO


## M134.1: where a picked BLINK or LEAP would land (INF: neither picked, or it cannot act).
func mod_spot() -> Vector2:
	if phase != YOU or not (mode == "teleport" or (mode == "transform" and beast_form())) or not mod_ok(mode):
		return Vector2.INF
	var me: Vector2 = game.player.global_position
	var p := pointer_world()
	var d := p - me
	if d.length() < 1.0:
		return Vector2.INF
	if mode == "teleport":
		return game.card.module("teleport").call(&"landing", d.normalized(), minf(d.length(), Tuning.card_teleport_distance))
	return game.card.module("transform").call(&"leap_to", d.normalized(), d.length())


# --- the turn panel (M128.2) -----------------------------------------------------------------------

const BTN_H := 28.0           ## a button of the panel (art px)
const PANEL_HEAD := 21.0      ## the panel's top row (the actions left, T; M132.4: 16 -> 21, T's big cap fits)
const HEAD_TEXT_Y := 6.0      ## M132.4: the top row's small text (rows 6-12: level with T's cap, centre 9)
const PANEL_PAD := 5.0
## M132.3 (owner, read at 1280 x 720): the turn plate and the panel on top sit lower, T's tag gives
## its key cap a margin and centres its text.
const PLATE_Y := 14.0         ## the turn plate's top, below the room's top (M128.2: 6, on the wall's top edge)
const PLATE_Y_BOSS := 40.0    ## ...in the boss's room (under its health bar)
const PLATE_H := 19.0         ## M128.2: 15; M132.3: 16; M132.4: 19 (level with T's tag)
const PLATE_TEXT_Y := 5.0     ## M132.4: the plate's big text (rows 5-13 of 19: centred)
const TOP_Y := 14.0           ## the panel on top: its top below the room's (M128.2: 4, against the HUD's top row)
const TOP_Y_BOSS := 62.0      ## ...in the boss's room: under the plate (PLATE_Y_BOSS + PLATE_H + 3)
## M132.4 (owner 2026-12-15, "the T is still hard to read"): T's cap is a big key cap: the display
## font's 7 x 9 capital (the plate's own font), ink on cream, TAG_KEY_PAD clear on each side and 1
## row above and below it, the cap's 2-row lip and its ink rim; 15 rows high in a 19-row tag, 2 rows
## of the tag above and below it. (M132.3: the small 5 x 7 capital sat on the cap's top rim, so
## T's bar merged with the rim and read as a bare stem.)
const TAG_H := 19.0           ## T's tag (M128.2: 14; M132.3: 16)
const TAG_CAP := Vector2(3, 2)   ## the cap inside the tag: 2 rows under the top (the rim, 1 light row)
const TAG_CAP_H := 15.0       ## the big cap: rim 1, clear 1, the glyph 9, clear 1, lip 2, rim 1
const TAG_GLYPH_Y := 2.0      ## ...its glyph's top row inside it
const TAG_KEY_PAD := 3.0      ## ...the clear columns each side of the glyph (inside the rim)
const TAG_GAP := 5.0          ## the cap to the text, and the text to the tag's inner right edge
const TEXT_ROWS := 7          ## the small font's capitals (KitArt: rows 0-6)

## The key cap of a button (the layout's own label).
static func key_cap(id: Variant) -> String:
	if Mobile.is_mobile():
		return ""   # a phone: the button itself is tapped
	if id is int:
		return InputSetup.physical_cap([KEY_1, KEY_2, KEY_3, KEY_4][clampi(int(id), 0, 3)])
	match String(id):
		MOVE:
			return InputSetup.physical_cap(KEY_1)
		DASH, ATTACK:
			return InputSetup.physical_cap(KEY_2)
		SHOT:
			return InputSetup.physical_cap(KEY_3)
		RELOAD:
			return InputSetup.physical_cap(KEY_R)
		NEXT:
			return "TAB"
		END:
			return "SPACE"
	return ""


## The toggle's key cap ("T" on QWERTY).
static func toggle_cap() -> String:
	if Mobile.is_mobile():
		return ""
	return InputSetup.physical_cap(TOGGLE_KEY)


## A key cap's width (art px): the small font's text and 7.
static func cap_w(cap: String) -> float:
	if cap == "":
		return -3.0   # no cap: the label starts where the cap would
	return KitArt.text_width(cap) + 7.0


## M132.4: the big key cap's width (T's): the display font's glyph, TAG_KEY_PAD each side, the rim.
static func tag_cap_w(cap: String) -> float:
	if cap == "":
		return 0.0
	return KitArt.text_width(cap, true) + TAG_KEY_PAD * 2.0 + 2.0


## M132.3: T's tag beside the plate ("REAL TIME", "TURNS"): its width; the cap at TAG_CAP, the text
## TAG_GAP after it and TAG_GAP + 1 (the rim) before the right edge. M132.4: the big cap.
static func tag_w(what: String) -> float:
	return TAG_CAP.x + tag_cap_w(toggle_cap()) + TAG_GAP + KitArt.text_width(what) + TAG_GAP + 1.0


## M132.3: where the tag's text goes inside it: centred between the cap and the right rim, and
## between the top rim and the bottom rim (the plate's light top row and dark bottom row included).
static func tag_text_at(what: String) -> Vector2:
	var x0 := TAG_CAP.x + tag_cap_w(toggle_cap())
	var x1 := tag_w(what) - 1.0
	return Vector2(roundf(x0 + (x1 - x0 - KitArt.text_width(what)) / 2.0), floorf((TAG_H - TEXT_ROWS) / 2.0))


## A plain button's width: its cap, its label in the big font.
static func button_w(id: String) -> float:
	var label := "END TURN" if id == END else id
	return maxf(56.0, 4.0 + cap_w(key_cap(id)) + 3.0 + KitArt.text_width(label, true) + 5.0)


## The panel's buttons, left to right: yours, or (M132.4: the SQUAD phase) the active monster's.
func button_ids() -> Array[String]:
	if phase == SQUAD:
		return [MOVE, ATTACK, NEXT, END]
	return [MOVE, DASH, SHOT, RELOAD, END]


## M132.4: the turn plate's text and colour: YOUR TURN n (cyan), SQUAD TURN (mint), ENEMY TURN (red).
func plate_label() -> String:
	match phase:
		YOU:
			return "YOUR TURN %d" % turn
		SQUAD:
			return "SQUAD TURN"
	return "ENEMY TURN"


func plate_ramp() -> String:
	match phase:
		YOU:
			return "cyan"
		SQUAD:
			return "mint"
	return "red"


## The panel's rect on the art frame (the bottom of the room; the top, under the turn plate, when
## the player stands where it would cover them).
func panel_rect() -> Rect2:
	return panel_rect_at(on_top())


## The panel's rect on a side (top: over the room's top wall).
func panel_rect_at(top: bool) -> Rect2:
	var room := Rect2(Vector2(game.room_at), Vector2(StageRoom.art_size()))
	var w := PANEL_PAD * 2.0
	var h := panel_h()
	var widest := 0.0
	for row: Array in rows():
		widest = maxf(widest, row_w(row))
	w += widest
	w = minf(w, room.size.x - 8.0)
	var x := roundf(room.get_center().x - w / 2.0)
	var y := room.end.y - 16.0 - h   # on the floor's bottom edge (the room's last row is under the console line)
	if top:
		# Over the room's top wall, the turn plate in its top row (the boss's room: under its bar and plate).
		y = room.position.y + (TOP_Y_BOSS if boss_room() else TOP_Y)
		if game.hud != null and not game.hud.map_ripped:
			# Left of the minimap (it sits in the room's top right).
			var m: Rect2 = game.hud.map_rect()
			m.position += game.hud.position
			if Rect2(x, y, w, h).intersects(m):
				x = maxf(room.position.x + 4.0, m.position.x - 4.0 - w)
	return Rect2(x, y, w, h)


## The turn plate's top on the art frame.
func plate_y() -> float:
	return float(game.room_at.y) + (PLATE_Y_BOSS if boss_room() else PLATE_Y)


## The boss's room (its health bar on the room's top edge).
func boss_room() -> bool:
	return game.stage != null and game.room().kind == StageRoom.BOSS


## The turn plate is the panel's top row (the panel at the top of a room that is not the boss's).
func plate_in_panel() -> bool:
	return holding() and on_top() and not boss_room()


## The panel goes to the room's top: the player stands in its band at the bottom.
## Polish (owner 2026-12-15: the old jump "was too direct"): it moves only while the world is held (an
## action has landed, never while the robot walks), with a dead band (TOP_IN to go up, TOP_OUT to come
## back) so it does not flip at the band's edge; StrategyView slides it there over PANEL_SLIDE_MS.
const TOP_IN := 20.0
const TOP_OUT := 44.0
var _top := false
## Polish (owner 2026-12-15: "if the MOVE / DASH preview is under the panel and the fade is not enough
## (behind the buttons), smoothly move the UI"): aiming MOVE or DASH with the pointer in the panel's
## button rows sends it to the other side (the same slide) until the pointer leaves where it was (AIM_PAD).
const AIM_PAD := 12.0
var _aim_flip := false
var _aim_zone := Rect2()


func on_top() -> bool:
	var base := _side()
	var ui: Vector2 = game._mouse_ui
	var aiming := (mode == MOVE or mode == DASH) and holding() and ui != Vector2.INF
	if _aim_flip:
		if not aiming or not _aim_zone.grow(AIM_PAD).has_point(ui):
			_aim_flip = false
	elif aiming:
		var r := panel_rect_at(base)
		var rows_r := Rect2(r.position.x, r.position.y + PANEL_HEAD, r.size.x, r.size.y - PANEL_HEAD)
		if rows_r.has_point(ui):
			_aim_flip = true
			_aim_zone = r
	return base != _aim_flip


## The side from the player alone (the dead band above).
func _side() -> bool:
	if not is_instance_valid(game.player) or not holding():
		return _top
	var room := Rect2(Vector2(game.room_at), Vector2(StageRoom.art_size()))
	var py: float = room.position.y + game.player.global_position.y / CardGame.WORLD_PX
	var edge := room.end.y - 16.0 - panel_h()
	if not _top and py > edge - TOP_IN:
		_top = true
	elif _top and py < edge - TOP_OUT:
		_top = false
	return _top


## M134.1: the panel's rows of buttons: yours (button_ids), then the module actions in rows of their
## own under it, wrapped at your row's width (at 1280 x 720 the room holds five buttons a row).
func rows() -> Array:
	var main := button_ids()
	var out: Array = [main]
	var mods := mod_ids()
	if mods.is_empty():
		return out
	var cap := row_w(main)
	var row: Array[String] = []
	for id in mods:
		var test := row.duplicate()
		test.append(id)
		if not row.is_empty() and row_w(test) > cap:
			out.append(row)
			row = []
		row.append(id)
	out.append(row)
	return out


## A row's width (art px): its buttons and the 4 px between them.
func row_w(row: Array) -> float:
	var w := 0.0
	for id: String in row:
		w += bw(id) + 4.0
	return maxf(0.0, w - 4.0)


## A button's width: a plain one's (button_w), a module action's from its own cap and label.
func bw(id: String) -> float:
	if not is_mod(id):
		return button_w(id)
	return maxf(56.0, 4.0 + cap_w(mod_cap(id)) + 3.0 + KitArt.text_width(mod_label(id), true) + 5.0)


## The panel's height: the top row, the rows of buttons.
func panel_h() -> float:
	var n := rows().size()
	return PANEL_HEAD + PANEL_PAD + BTN_H * n + ROW_GAP * (n - 1)


## The panel's buttons (art px on the frame): [{id, label, key, rect, mod}].
func buttons() -> Array:
	var pr := panel_rect()
	var y := pr.position.y + PANEL_HEAD
	var out: Array = []
	for row: Array in rows():
		var x := pr.position.x + PANEL_PAD
		for id: String in row:
			var m := is_mod(id)
			var label := mod_label(id) if m else ("END TURN" if id == END else id)
			out.append({"id": id, "label": label, "key": mod_cap(id) if m else key_cap(id), "rect": Rect2(x, y, bw(id), BTN_H), "mod": m})
			x += bw(id) + 4.0
		y += BTN_H + ROW_GAP
	return out


## A button is off (greyed): its action cannot be taken now.
func off(id: Variant) -> bool:
	if phase == SQUAD:
		match id:
			MOVE:
				return not can_unit_move(unit)
			ATTACK:
				return not can_unit_act(unit)
		return false
	if id is String and is_mod(String(id)):
		return not mod_ok(String(id))   # M134.1
	match id:
		MOVE:
			return not can_move()
		DASH:
			return not can_move(true)
		SHOT:
			return not can_shoot()
		RELOAD:
			return not can_reload()
	return false


## The panel's readout under a button's label.
func readout(id: String) -> String:
	if phase == SQUAD:
		match id:
			MOVE:
				return "%d TILES" % roundi(Tuning.card_squad_move / Tuning.TILE)
			ATTACK:
				var tr := trainer()
				return String(tr.call(&"turn_kind", unit)) if tr != null else ""
			NEXT:
				return _next_name()
			END:
				return "FOES PLAY %d S" % roundi(Tuning.card_strategy_enemy_s)
		return ""
	if is_mod(id):
		return mod_readout(id)
	var w := gun()
	match id:
		MOVE:
			return "%d TILES" % roundi(Tuning.card_strategy_move / Tuning.TILE)
		DASH:
			return "%d TILES" % roundi(Tuning.card_strategy_dash / Tuning.TILE)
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
			return "SQUAD PLAYS" if squad_count() > 0 else "FOES PLAY %d S" % roundi(Tuning.card_strategy_enemy_s)
	return ""


## M134.1: a module action's readout: why it cannot act, else what it does.
func mod_readout(id: String) -> String:
	var why := mod_why(id)
	if why != "":
		return why
	var m := game.card.module(id)
	match id:
		"teleport", "grapple":
			return "%d TILES" % roundi(mod_reach(id) / Tuning.TILE)
		"katana":
			return "CUT"
		"parry":
			return "NEXT SHOT"
		"flask":
			return "%d/%d LEFT" % [int(m.get(&"charges")), int(m.call(&"max_charges"))]
		"undo":
			return "1 TURN" if _marks.size() >= MARKS else "THIS TURN"
		"booster":
			var n := int(m.get(&"packs"))
			return "%d PACK%s" % [n, "" if n == 1 else "S"]
		"transform":
			return "%d TILES" % roundi(mod_reach(id) / Tuning.TILE) if beast_form() else "READY"
		"trainer":
			return "%d NEAR" % capture_targets().size()
		"fusion":
			return "READY"
		"port_forwarding":
			return "PORT %s" % ["A", "B"][int(m.get(&"_next"))]
	return ""


## M132.4: how many monsters would play a SQUAD phase now (awake, a body in the room; 0 without SQUAD).
func squad_count() -> int:
	if not squad_on():
		return 0
	var tr := trainer()
	var team: Array = tr.get(&"team")
	var n := 0
	for i in team.size():
		if not bool(team[i]["asleep"]) and tr.call(&"body", i) != null:
			n += 1
	return n


## Who NEXT hands over to (a monster's name; "FOES" after the last).
func _next_name() -> String:
	var nx := _next_after()
	return unit_name(nx) if nx >= 0 else "FOES"


## The run's input while a turn fight holds the world (CardGame._unhandled_input; `ui` the pointer on
## the art frame, `world` in the room). Your turn: a click on the panel picks, in the room acts; 1 2 3
## pick; R reloads; T turns STRATEGY MODE off; Space ends the turn; the wheel switches guns. M132.4 the
## SQUAD phase: 1 2 pick the monster's MOVE / ATTACK, a click in the room acts, Tab (NEXT) passes to
## the next monster, Space ends the squad's turn. True: taken.
func handle(event: InputEvent, ui: Vector2, world: Vector2) -> bool:
	if not holding():
		return false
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
		if code == UNIT_KEY or ke.keycode == UNIT_KEY:
			next_unit()   # M132.4: the SQUAD phase only (nothing on your turn)
			return true
		if code == KEY_R:
			reload()   # your turn only (refused in the SQUAD phase)
			return true
		var keys := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9]   # M134.1: 4-9 the module actions
		var i := keys.find(code)
		if i < 0:
			i = keys.find(ke.keycode)
		if i >= 0:
			pick(i)
			return true
		if phase == YOU:
			# M134.1: a module action's own module key (not Space: END TURN) takes it too.
			for id in mod_ids():
				var k := game.module_key(id)
				if k >= 0 and CardGame.MODULE_KEYS[k] != KEY_SPACE and code == CardGame.MODULE_KEYS[k]:
					mod_pick(id)
					return true
		return false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			return false
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var lo := game.loadout()
			if lo != null and phase == YOU:
				lo.switch(1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
			return true
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return mb.button_index == MOUSE_BUTTON_RIGHT and _in_room(ui)
		for b: Dictionary in buttons():
			if (b["rect"] as Rect2).grow(1.0).has_point(ui):
				var id := String(b["id"])
				if id == END:
					end_turn()
				elif id == RELOAD:
					reload()
				elif id == NEXT:
					next_unit()
				elif is_mod(id):
					mod_pick(id)   # M134.1
				elif not off(id):
					mode = id
				return true
		if panel_rect().grow(1.0).has_point(ui) and not see_through(ui):
			return true   # the panel's own face: nothing under it acts
		if _in_room(ui):
			act(world)
			return true
	return false


## Polish (owner 2026-12-15: "when an action goes behind it (move / dash), lower its opacity to show where
## the robot goes, and allow a click behind it"): aiming MOVE or DASH with the pointer on the panel but
## off its buttons, the panel is see-through (StrategyView fades it) and a click acts on the floor under it.
## Over a button the panel is whole and the click presses the button.
func see_through(ui: Vector2) -> bool:
	if not (mode == MOVE or mode == DASH) or not panel_rect().grow(1.0).has_point(ui):
		return false
	for b: Dictionary in buttons():
		if (b["rect"] as Rect2).grow(1.0).has_point(ui):
			return false
	return true


func _in_room(ui: Vector2) -> bool:
	var room := Rect2(Vector2(game.room_at), Vector2(StageRoom.art_size()))
	return room.grow_individual(0, -28, 0, -8).has_point(ui)
