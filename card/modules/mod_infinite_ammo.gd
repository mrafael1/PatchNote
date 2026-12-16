extends CardModule
## INFINITE AMMO (CONTROL, M74): no magazine and no reload while it is slotted: no round is spent
## (Weapon.card_endless), nothing reloads, R does nothing, and the game draws no bullet row and
## no reload ring over the player (CardGame.endless).
## Ejected: magazines come back, full.
## States: PROTOTYPE the fire rate is times Tuning.card_endless_proto_rate; 1.0 no penalty;
## OVERCLOCKED the fire rate ramps up to Tuning.card_endless_ramp_cap while fire is held (over
## Tuning.card_endless_ramp_s) and resets on release.
## The rate is applied to each shot's own cooldown as it is fired (Weapon.ready_in): no weapon
## number changes.
## M78a HOT LOOP: with Time-reload in a touching bay, its ring turns by itself (mod_time_reload.gd).
## M77d EVOLVED (Evolve overclocked): the overclocked ramp starts already full: the fire rate is
## Tuning.card_endless_ramp_cap from the first shot (the widget's ramp bar stays full); a small
## lime sign over the player when fire starts.
## M129 RICOCHET (with Parry): a parry's burst counts as fire held for Tuning.card_ricochet_ramp_s
## (ricochet_until): the overclocked ramp keeps climbing through the stance, never resets on it.

var ramp := 0.0              ## 0..1 (overclocked: how far the fire rate has ramped)
var held := false            ## a test or a tool holds fire; play reads the player's input
var shots := 0               ## shots it saw leave
var _seen := {}              ## Weapon -> its shot count at the last tick
var _fired_until := -1.0
var _was_firing := false
var ricochet_until := -1.0   ## M129 RICOCHET: game seconds a parry's burst counts as fire held until


func on_slot() -> void:
	game.endless = true
	_mark(true)


func on_eject() -> void:
	game.endless = false
	_mark(false)
	# M145.2: a gun it marked that left the hand since (dropped on the floor, stored by Katana) is
	# not endless any more either.
	for w in _seen:
		if w is Weapon and (w as Weapon).card_endless:
			_endless(w, false)


func _mark(on: bool) -> void:
	if not is_instance_valid(game.player):
		return
	for w in game.loadout().slots:
		_endless(w, on)
		if on and not _seen.has(w):
			_seen[w] = w.shots


static func _endless(w: Weapon, on: bool) -> void:
	w.card_endless = on
	w.reload_left = 0.0
	w.reload_ticks = -1
	w.reload_try = &""
	w.mag_left = w.magazine()


## The fire rate's multiplier now.
func rate() -> float:
	match state:
		PROTOTYPE:
			return Tuning.card_endless_proto_rate
		OVERCLOCKED:
			return lerpf(1.0, Tuning.card_endless_ramp_cap, ramp)
	return Tuning.card_endless_ramp_cap if evolved() else 1.0


func _firing() -> bool:
	if held or RunState.game_time < ricochet_until:
		return true
	var input := game.player.get(&"input") as PlayerInput
	var auto := game.card.module("auto_fire")
	return (input != null and input.fire and not bool(game.player.get(&"fire_locked"))) or (auto != null and auto.get(&"aim") != Vector2.ZERO)


func tick(delta: float) -> void:
	if not is_instance_valid(game.player):
		return
	var firing := _firing()
	if evolved():
		if firing and not _was_firing:
			evo_sign()
		ramp = 1.0   # M77d: the ramp starts full and stays full
	elif state >= OVERCLOCKED and firing:
		ramp = minf(1.0, ramp + delta / maxf(Tuning.card_endless_ramp_s, 0.01))
	else:
		ramp = 0.0
	_was_firing = firing
	var r := maxf(0.05, rate())
	for w in game.loadout().slots:
		if not w.card_endless:
			_endless(w, true)   # a weapon that came in since: it is endless too
		var was := int(_seen.get(w, w.shots))
		if w.shots > was:
			shots += w.shots - was
			_fired_until = RunState.real_time() + 0.3
			if r != 1.0:
				w.ready_in /= r
		_seen[w] = w.shots


func widget_state() -> Dictionary:
	var w := game.loadout().current() if is_instance_valid(game.player) else null
	return {"fire": RunState.real_time() < _fired_until, "ramp": ramp, "hot": w.hot_left if w != null else 0, "slow": state == PROTOTYPE,
		"rate": rate()}   # M82 (v17): the fire-rate bar shows the multiplier
