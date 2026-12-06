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
## M78b DEAD-EYE (Slow motion in a touching bay): a draw shot fired while slow motion runs splits
## to the Tuning.card_deadeye_targets nearest enemies (the shot turns to the nearest, copies of it
## fly at the next ones). The spark runs from this module to Slow motion. No RNG.
## M80 HIGH NOON (Timer in a touching bay): a fight room's first Tuning.card_noon_s seconds (from
## the moment its fight starts, as Timer's clock) keep the holstered gun's ring FULL, whichever gun
## is holstered (the spark runs from Timer as the window opens); and every kill made by a draw
## shot adds Tuning.card_noon_par_s to Timer's par while its clock runs (the spark from this module).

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
var splits := 0              ## M78b DEAD-EYE: draw shots split
var _split_frame := -1
var noon_until := -1.0       ## M80 HIGH NOON: game seconds the full-ring window ends (-1: none)
var noons := 0               ## ...windows opened
var noon_kills := 0          ## ...draw-shot kills that lengthened the par
var _noon_arm := false


func on_slot() -> void:
	_active = game.loadout().active if is_instance_valid(game.player) else -1


func on_room_entered(room: StageRoom) -> void:
	noon_until = -1.0
	_noon_arm = not room.cleared and room.kind != StageRoom.BOSS


func on_eject() -> void:
	noon_until = -1.0
	_charge = {}
	armed = false
	rush_left = 0.0


func fill_s() -> float:
	return Tuning.card_qd_fill_s if state == PROTOTYPE else Tuning.card_qd_fill_s_1


func mult() -> float:
	# M89 STEADY HAND (Quick-draw snapped to Slow motion): the draw shot hits harder.
	return (Tuning.card_qd_mult if state == PROTOTYPE else Tuning.card_qd_mult_1) * (1.0 + game.card.boost("draw_damage"))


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
	if game.terminal.is_open:
		# M84: the armory is a test range: its shots charge no ring and a switch there arms no draw
		# shot (the module only follows the hand, so leaving does not fire one either).
		var held := game.loadout()
		_active = held.active
		for g in held.slots:
			_seen[g] = g.shots
		return
	delta *= RunState.player_rate()   # M78c: the rings and the rush run on the player's time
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
	_tick_noon()
	# The holstered gun charges while the gun in hand fires.
	var h := holstered()
	if h != null and RunState.game_time - _fired_at <= Tuning.card_qd_firing_s:
		_charge[h] = minf(1.0, float(_charge.get(h, 0.0)) + delta * (1.0 + game.card.boost("draw_charge")) / maxf(fill_s(), 0.05))   # M89 HAIR TRIGGER
	if lo.active != _active:
		_active = lo.active
		_on_switch(lo.current())
	if armed and w != null and w == _drawn and not w.reloading() and w.ready_in <= 0.0:
		_fire(w)


## M80 HIGH NOON: the fight starts (enemies in the room): the window opens if the combo is formed;
## while it runs, the holstered gun's ring is full.
func _tick_noon() -> void:
	if _noon_arm and game.enemies_left() > 0:
		_noon_arm = false
		if game.card.has_combo(CardCombos.HIGH_NOON):
			noon_until = RunState.game_time + Tuning.card_noon_s
			noons += 1
			game.combo_fired(CardCombos.HIGH_NOON, "timer")
	if not high_noon():
		return
	var h := holstered()
	if h != null:
		_charge[h] = 1.0


## M80: the HIGH NOON window runs now (the combo still formed).
func high_noon() -> bool:
	return RunState.game_time < noon_until and game.card.has_combo(CardCombos.HIGH_NOON)


## M80 HIGH NOON: a draw shot killed `target`: Timer's par grows.
func on_shot_hit(shot: Node, target: Node, _pos: Vector2) -> void:
	if shot == null or not shot.has_meta(&"card_draw") or not is_instance_valid(target) or target.has_meta(&"card_noon"):
		return
	var h := Component.find(target, Health) as Health
	if h == null or not h.dead or not game.card.has_combo(CardCombos.HIGH_NOON):
		return
	var timer := game.card.module("timer")
	if timer == null or not bool(timer.call(&"add_par", Tuning.card_noon_par_s)):
		return
	target.set_meta(&"card_noon", true)
	noon_kills += 1
	game.combo_fired(CardCombos.HIGH_NOON, id)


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
	if _split_frame != _armed_frame and dead_eye():
		_split_frame = _armed_frame
		split(shot)
	# Every pellet of this shot is a draw shot; the module disarms after the frame.
	_finish.call_deferred()


## M78b: DEAD-EYE is formed and Slow motion runs now.
func dead_eye() -> bool:
	var slow := game.card.module("slow_motion")
	return game.card.has_combo(CardCombos.DEAD_EYE) and slow != null and bool(slow.get(&"active"))


## M78b DEAD-EYE: draw shot `shot` (not in the tree yet: its position is the world layer's) turns
## to the nearest enemy and copies of it fly at the next nearest, up to card_deadeye_targets.
## Returns the copies made.
func split(shot: Node2D) -> int:
	var origin := game.world.to_global(shot.position) if is_instance_valid(game.world) else shot.position
	var foes: Array = []
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node2D
		if EnemyCommon.targetable(n):
			foes.append([origin.distance_to(n.global_position), n])
	foes.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	if foes.is_empty():
		return 0
	var v: Variant = shot.get(&"velocity")
	var speed := (v as Vector2).length() if v is Vector2 else 900.0
	var made := 0
	for i in mini(foes.size(), maxi(1, Tuning.card_deadeye_targets)):
		var dir := ((foes[i][1] as Node2D).global_position - origin).normalized()
		if dir == Vector2.ZERO:
			continue
		if i == 0:
			shot.set(&"velocity", dir * speed)
			shot.rotation = dir.angle()
			continue
		var copy := RunState.spawn(Shooter.PROJECTILE, shot.position, {&"kind": &"player_projectile", &"faction": &"player",
			&"velocity": dir * speed, &"damage": shot.get(&"damage"), &"size": shot.get(&"size"), &"pierce_left": shot.get(&"pierce_left"),
			&"weapon_id": shot.get(&"weapon_id"), &"source_patch": shot.get(&"source_patch"), &"draw_shot": true})
		if copy != null:
			for key: StringName in [&"card_big", &"card_grace", &"card_draw"]:
				if shot.has_meta(key):
					copy.set_meta(key, shot.get_meta(key))
			made += 1
	splits += 1
	game.combo_fired(CardCombos.DEAD_EYE, id)
	return made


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
