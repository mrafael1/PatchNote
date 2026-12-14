extends CardModule
## OVERHEAT (RISK, M132; owner approved as drafted 2026-12-14, FUTURE_MODULES "New modules"). The
## verb: push it. While it is slotted the dash and every module key have NO cooldown: the player's
## Dasher (the classic dash), Teleport's blink (its cooldown and charges: always full), Grapple's
## throw, Parry's miss cooldown and Transform's beast leap are made ready every tick. Meters and
## gauges that are not cooldowns stay (Slow motion's meter, Transform's kill gauge, Flask's charges,
## Trainer's team room). Instead each USE adds Tuning.card_heat_use of heat (a dash, STRATEGY MODE's
## DASH too: EventBus.player_dashed; a blink; a hook throw by the key, never FISHING BOT's; a parry
## stance; a Slow motion start; a beast leap; a form started; an E capture; M133: an Undo rewind,
## whose cooldown is cleared and held like the others; M135: a port placed (Port forwarding has no
## cooldown; its placement asks CardGame.heat_locked).
## Heat cools Tuning.card_heat_cool a second (game time: on enemy turns only in a turn fight). Nothing
## heats in the armory (a test range); it still cools there.
## M132.2 (owner 2026-12-14, after playing it): a full bar (1.0) starts a COOLING delay of
## Tuning.card_heat_lock seconds at every state: the dash and the module keys are refused (the
## cooldowns are held up for the delay instead of cleared, the player's dash_locked is set, and the
## uses that have no cooldown ask CardGame.heat_locked: Slow motion's start, Transform's form,
## Trainer's E, STRATEGY MODE's DASH), nothing heats, the bar drains to empty over it and the player
## glows red and smokes (OverheatFx reads cooling()). After it play goes on with no cooldowns.
## States: PROTOTYPE: the full bar also costs a heart (Health.take, the normal hurt: a DamageInfo of
## kind &"heat", the player's own faction, so no module guard takes it and the room's grace does not
## stop it). While the player is invulnerable (a dash's, a blink's, a hit's i-frames) the full bar
## WAITS at 100% and costs the heart (and starts the delay) when they end: i-frames are respected,
## never spent; while it waits the cooldowns run as usual (no endless i-frame chain).
## 1.0: no heart, only the delay (the old "x1.25 over half heat" boost is gone: too abstract).
## OVERCLOCKED: the full bar also VENTS: a blast round the player (card_heat_vent_radius,
## card_heat_vent_damage, Explosion.blast, the player is not pushed). No heart.
## EVOLVED (Evolve overclocked right above it): the first full bar of each room is free: no cooling
## delay (and no heart at PROTOTYPE); it still vents when overclocked (a lime sign).
## Pairs (card-wide, CardCombos):
##   COOLANT (Flask)  a drink empties the bar and ends a running cooling delay.
##   RED HOT (Parry)  each parry vents Tuning.card_redhot_vent of heat; a shot parried while the heat
##                    is over card_redhot_at goes back BURNING: x card_redhot_mult damage and a flame
##                    trail (OverheatFx).
##   BLOWBACK (Undo)  M138.2: a rewind vents the bar as a blast at the spot the player LEFT (blowback):
##                    its radius and damage grow with the heat vented (Tuning.card_blowback_*), the bar
##                    empties, the rewind itself heats nothing. Under card_blowback_min nothing blows
##                    (the bar still empties). A cooling delay cannot meet it: the delay holds Undo's key.
## Ejected: the heat is gone; the cooldowns run again as usual. Draws no RNG.

const SOURCE := &"card:overheat"

var heat := 0.0              ## 0..1
var uses := 0                ## uses that heated it
var fulls := 0               ## full bars
var hearts := 0              ## hearts it cost
var vents := 0               ## OVERCLOCKED: vent blasts
var free_vents := 0          ## evolved: full bars that cost nothing (once a room)
var locks := 0               ## cooling delays started
var lock_left := 0.0         ## seconds of the cooling delay left (0: none)
var cools := 0               ## COOLANT: drinks that emptied the bar
var red_vents := 0           ## RED HOT: parries that vented heat
var burning := 0             ## RED HOT: shots sent back burning
var waits := 0               ## full bars that waited out i-frames
var blowbacks := 0           ## M138.2 BLOWBACK: rewinds that blew
var last_blowback := []      ## ...[where, radius, heat vented] of the last one
var shots: Array = []        ## burning shots in flight (OverheatFx draws their flames)
var fx: Node2D
var _seen := {}              ## a counter's name -> its last value
var _dashes := 0             ## EventBus.player_dashed while slotted
var _free_spent := false     ## evolved: this room's free vent is used
var _vent_until := -1.0      ## real seconds the widget shows a vent / a heart until
var _cool_until := -1.0      ## real seconds the widget shows COOLANT's drink until
var _waiting := false


func on_slot() -> void:
	_seen = {}
	_count_uses(false)
	if not EventBus.player_dashed.is_connected(_on_dashed):
		EventBus.player_dashed.connect(_on_dashed)
	_show_fx()


func on_eject() -> void:
	heat = 0.0
	lock_left = 0.0
	_waiting = false
	shots = []
	if EventBus.player_dashed.is_connected(_on_dashed):
		EventBus.player_dashed.disconnect(_on_dashed)
	if is_instance_valid(fx):
		fx.queue_free()
	fx = null


func on_room_entered(_room: StageRoom) -> void:
	_free_spent = false
	shots = []
	_show_fx()


func _show_fx() -> void:
	if is_instance_valid(fx) or game == null or not is_instance_valid(game.world):
		return
	fx = OverheatFx.new()
	fx.name = "OverheatFx"
	fx.set(&"overheat", self)
	game.world.add_child(fx)


func _on_dashed() -> void:
	_dashes += 1


## M138.2 BLOWBACK (Undo + Overheat, card-wide): Undo's rewind just left `at`: the heat vents there as
## a blast (radius and damage by the heat), the bar empties, and the rewind's own use heats nothing.
## False without the pair, or under Tuning.card_blowback_min of heat (the bar empties all the same).
func blowback(at: Vector2) -> bool:
	if game == null or not game.card.has_combo(CardCombos.BLOWBACK):
		return false
	var h := heat
	_count_uses(false)   # the rewind's use is seen now: it heats nothing
	heat = 0.0
	_waiting = false
	if h < Tuning.card_blowback_min:
		return false
	var r := lerpf(Tuning.card_blowback_radius[0], Tuning.card_blowback_radius[1], h)
	Explosion.blast(at, r, Tuning.card_blowback_damage * h, Tuning.card_blowback_knockback, &"blast", SOURCE, false)
	blowbacks += 1
	last_blowback = [at, r, h]
	_vent_until = RunState.real_time() + 0.8
	game.combo_fired(CardCombos.BLOWBACK, id)
	if is_instance_valid(fx):
		fx.call(&"blowback", at, r)
	return true


## The COOLING delay runs: no dash, no module key (CardGame.heat_locked; OverheatFx's red and smoke).
func cooling() -> bool:
	return lock_left > 0.0


## RED HOT: a parry now sends the shot back burning.
func red_hot() -> bool:
	return game != null and game.card.has_combo(CardCombos.RED_HOT) and heat > Tuning.card_redhot_at


## Parry's _fire_back: `shot` went back burning (RED HOT).
func burning_shot(shot: Node) -> void:
	burning += 1
	if shot != null:
		shots.append(shot)
	game.combo_fired(CardCombos.RED_HOT, id)


func tick(delta: float) -> void:
	shots = shots.filter(func(s: Variant) -> bool: return is_instance_valid(s) and not (s as Node).is_queued_for_deletion())
	if lock_left > 0.0:
		# The cooling delay: nothing heats, the keys stay held, the bar drains with it.
		lock_left = maxf(0.0, lock_left - delta)
		_count_uses(false)
		_pairs()   # COOLANT's drink ends it
		if lock_left <= 0.0:
			_unlock()
		else:
			heat = lock_left / maxf(0.01, Tuning.card_heat_lock)
			_hold()
		return
	if not _waiting:
		_cooldowns()   # a full bar waiting out i-frames lets the keys cool as usual: no endless i-frame chain
	var n := _count_uses(true)
	if n > 0 and not game.terminal.is_open:
		heat = minf(1.0, heat + Tuning.card_heat_use * n)
		uses += n
	_pairs()
	if heat >= 1.0 - 0.0001:
		_full()
	elif not _waiting:
		heat = maxf(0.0, heat - Tuning.card_heat_cool * delta)


## The cooling delay starts: the keys are held, the player's dash is locked.
func _lock() -> void:
	lock_left = Tuning.card_heat_lock
	locks += 1
	heat = 1.0
	_hold()
	game.card.call(&"_dash_lock")


## The cooling delay is over (or COOLANT ended it): the bar is empty, the keys are ready.
func _unlock() -> void:
	lock_left = 0.0
	heat = 0.0
	_cooldowns()
	game.card.call(&"_dash_lock")


## The cooling delay: every cooldown _cooldowns() clears is held up for what is left of it.
func _hold() -> void:
	if is_instance_valid(game.player):
		var dasher := Component.find(game.player, Dasher) as Dasher
		if dasher != null:
			dasher.set(&"_cooldown_left", maxf(float(dasher.get(&"_cooldown_left")), lock_left))
	var tele := game.card.module("teleport")
	if tele != null:
		tele.set(&"charges", 0)
		tele.set(&"cooldown", maxf(float(tele.get(&"cooldown")), lock_left))
	var hook := game.card.module("grapple")
	if hook != null:
		hook.set(&"cooldown", maxf(float(hook.get(&"cooldown")), lock_left))
	var parry := game.card.module("parry")
	if parry != null:
		parry.set(&"cool_left", maxf(float(parry.get(&"cool_left")), lock_left))
	var beast := game.card.module("transform")
	if beast != null:
		beast.set(&"_leap_cool", maxf(float(beast.get(&"_leap_cool")), lock_left))
	var undo := game.card.module("undo")   # M133
	if undo != null:
		undo.set(&"cooldown", maxf(float(undo.get(&"cooldown")), lock_left))


## The dash and the module keys are ready again (cooldowns only: never a meter or a gauge).
func _cooldowns() -> void:
	if is_instance_valid(game.player):
		var dasher := Component.find(game.player, Dasher) as Dasher
		if dasher != null:
			dasher.set(&"_cooldown_left", 0.0)
	var tele := game.card.module("teleport")
	if tele != null:
		tele.set(&"cooldown", 0.0)
		tele.set(&"charges", int(tele.call(&"max_charges")))
	var hook := game.card.module("grapple")
	if hook != null:
		hook.set(&"cooldown", 0.0)
	var parry := game.card.module("parry")
	if parry != null:
		parry.set(&"cool_left", 0.0)
	var beast := game.card.module("transform")
	if beast != null:
		beast.set(&"_leap_cool", 0.0)
	var undo := game.card.module("undo")   # M133
	if undo != null:
		undo.set(&"cooldown", 0.0)


## The uses since the last look (`add` false: only remembers where each counter stands).
func _count_uses(add: bool) -> int:
	var now := {"dash": _dashes}
	var tele := game.card.module("teleport")
	if tele != null:
		now["blink"] = int(tele.get(&"used"))
	var hook := game.card.module("grapple")
	if hook != null:
		now["hook"] = int(hook.get(&"throws")) - int(hook.get(&"auto_throws"))
	var parry := game.card.module("parry")
	if parry != null:
		now["parry"] = int(parry.get(&"stances"))
	var slow := game.card.module("slow_motion")
	if slow != null:
		now["slow"] = int(slow.get(&"used"))
	var beast := game.card.module("transform")
	if beast != null:
		now["leap"] = int(beast.get(&"leaps"))
		now["form"] = int(beast.get(&"forms"))
	var team := game.card.module("trainer")
	if team != null:
		now["capture"] = int(team.get(&"captures"))
	var undo := game.card.module("undo")   # M133
	if undo != null:
		now["undo"] = int(undo.get(&"used"))
	var port := game.card.module("port_forwarding")   # M135: a port placed (no cooldown to clear; the delay refuses it)
	if port != null:
		now["port"] = int(port.get(&"placed"))
	var n := 0
	for k: String in now:
		var v := int(now[k])
		if add and _seen.has(k):
			n += maxi(0, v - int(_seen[k]))
		_seen[k] = v
	return n


## COOLANT and RED HOT read their partners' counters.
func _pairs() -> void:
	var flask := game.card.module("flask")
	if flask != null:
		var d := int(flask.get(&"drinks"))
		if _seen.has("drinks") and d > int(_seen["drinks"]) and game.card.has_combo(CardCombos.COOLANT):
			heat = 0.0
			_waiting = false
			lock_left = 0.0   # M132.2: the drink ends a running cooling delay (tick unlocks)
			cools += 1
			_cool_until = RunState.real_time() + 0.8
			game.combo_fired(CardCombos.COOLANT, id)
			if is_instance_valid(fx):
				fx.call(&"steam")
		_seen["drinks"] = d
	var parry := game.card.module("parry")
	if parry != null:
		var p := int(parry.get(&"parries"))
		if _seen.has("parries") and p > int(_seen["parries"]) and game.card.has_combo(CardCombos.RED_HOT):
			var k := p - int(_seen["parries"])
			heat = maxf(0.0, heat - Tuning.card_redhot_vent * k)
			red_vents += k
			if heat < 1.0:
				_waiting = false
		_seen["parries"] = p


## The bar is full: the cooling delay starts (PROTOTYPE: and a heart, waiting while the player
## cannot be hurt; OVERCLOCKED: and a vent blast). Evolved: the room's first is free (no delay, no
## heart), the bar just empties.
func _full() -> void:
	heat = 1.0
	if not is_instance_valid(game.player):
		return
	var h := Component.find(game.player, Health) as Health
	if h == null or h.dead:
		return
	var free := evolved() and not _free_spent
	var pay := state < ONE and not free
	if pay and h.is_invulnerable():
		if not _waiting:
			waits += 1
		_waiting = true
		return
	_waiting = false
	fulls += 1
	var me: Vector2 = game.player.global_position
	var vented := state >= OVERCLOCKED
	if vented:
		vents += 1
		Explosion.blast(me, Tuning.card_heat_vent_radius, Tuning.card_heat_vent_damage,
				Tuning.card_heat_vent_knockback, &"blast", SOURCE, false)
	_vent_until = RunState.real_time() + 0.8
	if is_instance_valid(fx) and (pay or vented or not free):
		fx.call(&"burnt" if pay else (&"vent" if vented else &"cooling"), me)
	if free:
		_free_spent = true
		free_vents += 1
		heat = 0.0
		evo_sign()
		return
	if pay and h.take(DamageInfo.make(Tuning.card_heat_heart, &"heat", &"player", me, SOURCE)):
		hearts += 1
	_lock()


func widget_state() -> Dictionary:
	var now := RunState.real_time()
	return {"level": state, "heat": heat, "vent": now < _vent_until, "cool": now < _cool_until, "wait": _waiting,
		"lock": clampf(lock_left / maxf(0.01, Tuning.card_heat_lock), 0.0, 1.0), "secs": roundi(Tuning.card_heat_lock)}
