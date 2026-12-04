extends CardModule
## QUICK-DRAW (CONTROL, M75): while the gun in hand fires, the holstered gun charges a ring (on
## its weapon card on the tower; the widget shows it big). Switching onto a gun whose ring is
## full fires a draw shot at once (or with the next shot, while it reloads): bigger and harder.
## The ring of each gun is its own; a switch onto a gun whose ring is not full keeps it.
## Ejected: the rings go; nothing it fired changes.
## States: PROTOTYPE the ring fills in Tuning.card_qd_fill_s, the draw shot hits
## card_qd_mult times; 1.0 fills in card_qd_fill_s_1, hits card_qd_mult_1 times and pierces;
## OVERCLOCKED as 1.0, then the drawn gun fires card_qd_rush_rate times faster card_qd_rush_s.
## A gun with one slot (the raw start) charges nothing: there is no holstered gun.
## M77d EVOLVED (Evolve overclocked): every switch is a draw shot: no ring is needed (a switch
## onto a gun whose ring is not full fires one too); the draw's glint and a small lime sign.
## M77e (owner playtest 2026-12-04): the prototype fills in 3 s (was 4); every draw shot shows a
## small "x2" over the player that drains like a fluid (CardGame.draw_mark; overclocked: as long
## as the rush).

var draws := 0               ## draw shots fired
var rushes := 0              ## overclocked: rushes started
var armed := false           ## a draw shot waits for the drawn gun's next shot
var rush_left := 0.0         ## overclocked: seconds of fast fire left
var _charge := {}            ## Weapon -> 0..1
var _active := -1
var _seen := {}              ## Weapon -> its shot count at the last tick
var _fired_at := -100.0      ## game seconds: the gun in hand last fired
var _armed_frame := -1       ## the physics frame the draw shot fires in (its pellets all count)
var _drawn: Weapon


func on_slot() -> void:
	_active = game.loadout().active if is_instance_valid(game.player) else -1


func on_eject() -> void:
	_charge = {}
	armed = false
	rush_left = 0.0


func fill_s() -> float:
	return Tuning.card_qd_fill_s if state == PROTOTYPE else Tuning.card_qd_fill_s_1


func mult() -> float:
	return Tuning.card_qd_mult if state == PROTOTYPE else Tuning.card_qd_mult_1


## The holstered gun (null: one gun only).
func holstered() -> Weapon:
	if not is_instance_valid(game.player):
		return null
	var lo := game.loadout()
	if lo.slots.size() < 2:
		return null
	return lo.slots[1 - lo.active] if lo.active < 2 else null


## 0..1: the ring of gun slot `i` (tower) / of the holstered gun.
func ring_of(i: int) -> float:
	var lo := game.loadout() if is_instance_valid(game.player) else null
	if lo == null or i < 0 or i >= lo.slots.size():
		return 0.0
	return float(_charge.get(lo.slots[i], 0.0))


func ring() -> float:
	var h := holstered()
	return float(_charge.get(h, 0.0)) if h != null else 0.0


func tick(delta: float) -> void:
	if not is_instance_valid(game.player):
		return
	var lo := game.loadout()
	var w := lo.current()
	if w != null:
		var was := int(_seen.get(w, w.shots))
		if w.shots > was:
			_fired_at = RunState.game_time
			if rush_left > 0.0 and w == _drawn:
				w.ready_in /= maxf(1.0, Tuning.card_qd_rush_rate)
		_seen[w] = w.shots
	rush_left = maxf(0.0, rush_left - delta)
	# The holstered gun charges while the gun in hand fires.
	var h := holstered()
	if h != null and RunState.game_time - _fired_at <= Tuning.card_qd_firing_s:
		_charge[h] = minf(1.0, float(_charge.get(h, 0.0)) + delta / maxf(fill_s(), 0.05))
	if lo.active != _active:
		_active = lo.active
		_on_switch(lo.current())
	if armed and w != null and w == _drawn and not w.reloading() and w.ready_in <= 0.0:
		_fire(w)


## A switch onto `w`: a full ring arms its draw shot and fires it now if it can.
func _on_switch(w: Weapon) -> void:
	if w != _drawn:
		armed = false   # switched away before it fired: the charge is spent
	if w == null or (float(_charge.get(w, 0.0)) < 1.0 and not evolved()):
		return
	if evolved() and float(_charge.get(w, 0.0)) < 1.0:
		evo_sign()   # M77d: a draw shot with no ring
	_charge[w] = 0.0
	armed = true
	_drawn = w
	if not w.reloading():
		_fire(w)


func _fire(w: Weapon) -> void:
	var input := game.player.get(&"input") as PlayerInput
	var dir := input.aim_dir if input != null and input.aim_dir != Vector2.ZERO else Vector2.RIGHT
	var auto := game.card.module("auto_fire")
	if auto != null and auto.get(&"aim") != Vector2.ZERO:
		dir = auto.get(&"aim")
	w.ready_in = 0.0
	_armed_frame = Engine.get_physics_frames()
	if not game.loadout().try_fire(dir):
		_armed_frame = -1


func on_shot(shot: Node2D) -> void:
	if not armed or Engine.get_physics_frames() != _armed_frame:
		return
	if shot.get(&"weapon_id") != null and _drawn != null and StringName(shot.get(&"weapon_id")) != _drawn.def.id:
		return
	game.big_shot(shot, Tuning.card_qd_scale, mult())
	shot.set_meta(&"card_draw", true)
	if state >= ONE:
		shot.set(&"pierce_left", 99)
	# Every pellet of this shot is a draw shot; the module disarms after the frame.
	_finish.call_deferred()


func _finish() -> void:
	if not armed:
		return
	armed = false
	draws += 1
	game.draw_fx()
	if state >= OVERCLOCKED:
		rush_left = Tuning.card_qd_rush_s
		rushes += 1
	# M77e (owner playtest): the "x2" over the player, draining (the rush's length when overclocked).
	game.draw_mark(mult(), Tuning.card_qd_rush_s if state >= OVERCLOCKED else Tuning.card_qd_mark_s)


func widget_state() -> Dictionary:
	var h := holstered()
	return {"ring": ring(), "full": ring() >= 1.0, "armed": armed, "rush": rush_left / maxf(Tuning.card_qd_rush_s, 0.01),
		"gun": String(h.def.id) if h != null else "", "draws": draws}
