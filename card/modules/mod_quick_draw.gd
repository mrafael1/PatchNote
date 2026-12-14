extends CardModule
## QUICK-DRAW (CONTROL, M75; reworked M90, owner 2026-12-07: "too hard to understand", no charge
## and no condition any more): switching guns starts a damage boost. Every shot a gun fires while
## the boost runs hits mult() times harder and is drawn a little bigger; a new switch starts it
## again once it has run out (M104, owner 2026-12-09: a switch during the boost does not refresh it). A small "x2" over the player drains with it (CardGame.draw_mark) and the widget's dial
## drains too. One gun only (the raw start): nothing to switch to, no boost.
## Ejected: the boost stops; shots already flying keep what they got.
## States: PROTOTYPE Tuning.card_qd_mult (x2) for card_qd_boost_s (2 s); 1.0 the same damage for
## card_qd_boost_s_1 (4 s); OVERCLOCKED card_qd_mult_2 (x3) for the 1.0's 4 s.
## EVOLVED (Evolve overclocked right above it): a kill made while the boost runs fills it back up
## (a small lime sign).
## M78b DEAD-EYE (Slow motion on the card): the first shot after a switch, fired while slow motion
## runs, splits to the Tuning.card_deadeye_targets nearest enemies (the shot turns to the nearest,
## copies of it fly at the next ones). No RNG.
## M80 HIGH NOON (Timer on the card): a fight room opens with Tuning.card_noon_s seconds of boost
## with no switch needed (the spark runs from Timer as the window opens); and every kill made by
## a boosted shot adds Tuning.card_noon_par_s to Timer's par while its clock runs.
## M89 snaps: HAIR TRIGGER (Auto-fire) a longer boost; STEADY HAND (Slow motion) a harder one.
## M129 SPEED LOADER (Time-reload on the card): a perfect reload counts as a switch (speed_load).

var draws := 0               ## boosts started by a switch
var boosted := 0             ## shots the boost made harder
var refills := 0             ## evolved: kills that filled the boost back up
var boost_left := 0.0        ## seconds of boost left (the player's time)
var _active := -1
var _first := false          ## the next shot is the first since the switch (DEAD-EYE splits it)
var _first_frame := -1
var splits := 0              ## M78b DEAD-EYE: first shots split
var _split_frame := -1
var noon_until := -1.0       ## M80 HIGH NOON: game seconds the free boost's window ends (-1: none)
var noons := 0               ## ...windows opened
var noon_kills := 0          ## ...boosted kills that lengthened the par
var _noon_arm := false
var speed_loads := 0         ## M129 SPEED LOADER: boosts a perfect reload started


func on_slot() -> void:
	_active = game.loadout().active if is_instance_valid(game.player) else -1


func on_room_entered(room: StageRoom) -> void:
	noon_until = -1.0
	_noon_arm = not room.cleared and room.kind != StageRoom.BOSS


func on_eject() -> void:
	noon_until = -1.0
	boost_left = 0.0
	_first = false


## How long a switch's boost lasts at this state (M89 HAIR TRIGGER: longer).
func boost_s() -> float:
	return (Tuning.card_qd_boost_s if state == PROTOTYPE else Tuning.card_qd_boost_s_1) * (1.0 + game.card.boost("draw_time"))


## What a boosted shot's damage is multiplied by (M89 STEADY HAND: harder).
func mult() -> float:
	return (Tuning.card_qd_mult_2 if state >= OVERCLOCKED else Tuning.card_qd_mult) * (1.0 + game.card.boost("draw_damage"))


func boosting() -> bool:
	return boost_left > 0.0


## 1..0: how much of the boost is left.
func boost_frac() -> float:
	return clampf(boost_left / maxf(boost_s(), 0.05), 0.0, 1.0)


## The holstered gun (null: one gun only).
func holstered() -> Weapon:
	if not is_instance_valid(game.player):
		return null
	var lo := game.loadout()
	if lo.slots.size() < 2:
		return null
	return lo.slots[1 - lo.active] if lo.active < 2 else null


func tick(delta: float) -> void:
	if not is_instance_valid(game.player):
		return
	var lo := game.loadout()
	if game.terminal.is_open:
		# M84: the armory is a test range: a switch there starts no boost (the module only follows
		# the hand, so leaving does not start one either).
		_active = lo.active
		return
	delta *= RunState.player_rate()   # M78c: the boost runs on the player's time
	boost_left = maxf(0.0, boost_left - delta)
	_tick_noon()
	if lo.active != _active:
		_active = lo.active
		_on_switch()


## M80 HIGH NOON: the fight starts (enemies in the room): the free boost if the combo is formed.
func _tick_noon() -> void:
	if not (_noon_arm and game.enemies_left() > 0):
		return
	_noon_arm = false
	if not game.card.has_combo(CardCombos.HIGH_NOON):
		return
	noon_until = RunState.game_time + Tuning.card_noon_s
	noons += 1
	game.combo_fired(CardCombos.HIGH_NOON, "timer")
	if boost_left < Tuning.card_noon_s:
		_start(Tuning.card_noon_s)


## M80: the HIGH NOON window runs now (the combo still formed).
func high_noon() -> bool:
	return RunState.game_time < noon_until and game.card.has_combo(CardCombos.HIGH_NOON)


## A switch: the boost starts (again). M104 (owner 2026-12-09): not while one runs: a switch
## during the boost changes nothing (no refresh, no draw).
func _on_switch() -> void:
	if game.loadout().current() == null or boosting():
		return
	draws += 1
	_first = true
	_start(boost_s())
	game.draw_fx()


## M129 SPEED LOADER: a perfect reload counts as a switch (the same rule: no boost while one runs).
## True: a boost started.
func speed_load() -> bool:
	if not is_instance_valid(game.player) or game.terminal.is_open or game.loadout().current() == null or boosting():
		return false
	speed_loads += 1
	draws += 1
	_first = true
	_start(boost_s())
	game.draw_fx()
	return true


func _start(seconds: float) -> void:
	boost_left = seconds
	var mark := game.draw_mark(mult(), seconds)
	if mark != null:
		mark.meter = func() -> float: return boost_left / maxf(seconds, 0.05)


func on_shot(shot: Node2D) -> void:
	if not boosting() or shot.get(&"weapon_id") == null:
		return
	game.big_shot(shot, Tuning.card_qd_scale, mult())
	shot.set_meta(&"card_draw", true)
	boosted += 1
	var frame := Engine.get_physics_frames()
	if _first:
		_first = false
		_first_frame = frame   # every pellet of the first shot counts as it
	if frame == _first_frame and _split_frame != frame and dead_eye():
		_split_frame = frame
		split(shot)


## M80 HIGH NOON: a boosted shot killed `target`: Timer's par grows.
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


## Evolved: a kill while the boost runs fills it back up.
func on_kill(_enemy: Node, _info: DamageInfo) -> void:
	if not evolved() or not boosting() or game.terminal.is_open:
		return
	refills += 1
	_start(maxf(boost_left, boost_s()))
	evo_sign()


## M78b: DEAD-EYE is formed and Slow motion runs now.
func dead_eye() -> bool:
	var slow := game.card.module("slow_motion")
	return game.card.has_combo(CardCombos.DEAD_EYE) and slow != null and bool(slow.get(&"active"))


## M78b DEAD-EYE: shot `shot` (not in the tree yet: its position is the world layer's) turns to the
## nearest enemy and copies of it fly at the next nearest, up to card_deadeye_targets. Returns the
## copies made.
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


func widget_state() -> Dictionary:
	var base_s := Tuning.card_qd_boost_s if state == PROTOTYPE else Tuning.card_qd_boost_s_1
	return {"boost": boost_frac(), "on": boosting(), "mult": roundi(Tuning.card_qd_mult_2 if state >= OVERCLOCKED else Tuning.card_qd_mult),
		"secs": roundi(base_s), "draws": draws, "level": state}
