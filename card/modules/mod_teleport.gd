extends CardModule
## TELEPORT (MOVE): takes the dash's place. The dash key blinks the player
## Tuning.card_teleport_distance toward where they move (where they aim when standing still);
## the blink stops before a wall and never lands on an enemy. Where the player left, a blast
## hurts the enemies around. A cooldown, shown on the ring under the player and on the widget.
## Ejected: the dash is back.
## With another dash-replacing module slotted (Slow motion), M78a: the one highest on the tower owns the key.
## M74 states: PROTOTYPE the blink only, no blast; 1.0 the blast where the player left;
## OVERCLOCKED Tuning.card_teleport_charges charges (each cools on its own, one after the other).
## M77d EVOLVED (Evolve overclocked): a blink leaves a decoy where the player left (CardDecoy, a
## lime hologram): the enemies walk and aim at it instead of the player for Tuning.card_evo_decoy_s
## (EnemyCommon.find_target); their hits are still the player's (find_player). One decoy at a
## time: a blink while it stands moves it (its time runs on). M77d review: after one ends the next
## needs Tuning.card_evo_decoy_rest_s (two charges and Evolve's quick recovery kept one up all the
## time). Ejected: it goes.
## M78b PARRY BLINK (M117.6: with Parry on the card; it was Anticipation): a blink through an attack whose tell is on
## screen reflects it: every enemy shot within Tuning.card_parry_reach of the blink's line turns
## into the player's, flying back (card_parry_speed times its speed, card_parry_damage hard), and
## an enemy telling its attack that near takes the reflected hit. The spark runs from this module
## to the Parry module.
## M117.6 (owner: "it does not call for a parry"): each blink with it flashes the Parry module's
## stance arc where it left and where it lands, and every reflected shot or hit foe gets the
## parry hit (game.parry_tp_fx).
## M129 TIME BOMB (with Timer, card-wide): while a par clock runs every blink blasts where the player
## left (a prototype too), its radius and damage x (1 + Tuning.card_timebomb_grow x the share of
## the par left); a par beaten gives every charge back (mod_timer.gd).

var cooldown := 0.0          ## seconds until the next charge is back (0: all are)
var charges := 1
var used := 0
var blasts := 0              ## blasts it left behind (1.0 and up)
var pressed := false         ## a test or a tool presses it; play reads the dash action
var last_from := Vector2.ZERO
var last_to := Vector2.ZERO
var decoy: CardDecoy         ## M77d: the decoy standing now (null: none)
var decoys := 0
var _decoy_ready_at := -INF  ## game seconds when a new decoy may stand (the review's rest)
var parried := 0             ## M78b PARRY BLINK: attacks reflected
var bombs := 0               ## M129 TIME BOMB: blasts the par grew
var last_blast := 0.0        ## ...the radius of the last blast (world px; tests)


func replaces_dash() -> bool:
	return true


## Charges it holds at most.
func max_charges() -> int:
	return maxi(1, Tuning.card_teleport_charges) if state >= OVERCLOCKED else 1


func on_state_changed() -> void:
	charges = mini(charges, max_charges())
	if charges < max_charges() and cooldown <= 0.0:
		cooldown = Tuning.card_teleport_cooldown


## 0..1: how far it has cooled (1: a blink is ready).
func ready() -> float:
	if charges > 0:
		return 1.0
	return clampf(1.0 - cooldown / maxf(Tuning.card_teleport_cooldown, 0.001), 0.0, 1.0)


func owns_key() -> bool:
	return game.card.dash_owner() == self


func tick(delta: float) -> void:
	if charges < max_charges():
		cooldown = maxf(0.0, cooldown - delta / game.dash_recovery() / maxf(0.05, 1.0 - game.card.boost("dash_cooldown")))   # M77c: Evolve 1.0; M89 SIDESTEP
		if cooldown <= 0.0:
			charges += 1
			cooldown = Tuning.card_teleport_cooldown if charges < max_charges() else 0.0
	var want := (pressed or Input.is_action_just_pressed(&"dash")) and not game.turn_fight()   # M128: STRATEGY MODE's DASH is the bar's
	if dash_eaten():
		want = false   # M145.2: the beast's leap took the press
	pressed = false
	if want and owns_key():
		blink()


## Where a blink along `dir` lands: as far as the body's own shape travels before a wall, then
## back by 8 px steps while it would stand on an enemy. M134.1: `far` (STRATEGY MODE's BLINK, a click
## inside the ring) a shorter blink; < 0 the full distance.
func landing(dir: Vector2, far := -1.0) -> Vector2:
	var dist := Tuning.card_teleport_distance if far < 0.0 else minf(far, Tuning.card_teleport_distance)
	var body := game.player
	var from := body.global_position
	var shape: Shape2D = null
	for c in body.get_children():
		if c is CollisionShape2D and (c as CollisionShape2D).shape != null:
			shape = (c as CollisionShape2D).shape
			break
	if shape == null or dir == Vector2.ZERO:
		return from
	var space := body.get_world_2d().direct_space_state
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = shape
	q.transform = Transform2D(0.0, from)
	q.motion = dir * dist
	q.collision_mask = Tuning.LAYER_WORLD
	q.exclude = [body.get_rid()]
	var r := space.cast_motion(q)
	var d := dist * (float(r[0]) if r.size() >= 2 else 1.0)
	q.motion = Vector2.ZERO
	q.collision_mask = Tuning.LAYER_ENEMY_BODY
	while d > 0.0:
		q.transform = Transform2D(0.0, from + dir * d)
		if space.intersect_shape(q, 1).is_empty():
			break
		d -= 8.0
	return from + dir * maxf(d, 0.0)


## One blink (`dir` ZERO: the move input, else the aim). False if it is cooling, has no
## direction, or a wall is right there (nothing is spent). M134.1: `far` as landing's (STRATEGY MODE).
func blink(dir := Vector2.ZERO, far := -1.0) -> bool:
	if charges <= 0 or not is_instance_valid(game.player):
		return false
	var body := game.player
	if dir == Vector2.ZERO:
		var input := body.get(&"input") as PlayerInput
		if input != null:
			dir = input.move if input.move.length() > 0.2 else input.aim_dir
	if dir == Vector2.ZERO:
		return false
	dir = dir.normalized()
	var from := body.global_position
	var to := landing(dir, far)
	if from.distance_to(to) < Tuning.card_teleport_min:
		return false
	var mover := Component.find(body, Mover) as Mover
	if mover != null and mover.is_dashing():
		mover.stop()
	body.global_position = to
	var health := Component.find(body, Health) as Health
	if health != null:
		health.grant_invulnerability(Tuning.card_teleport_iframes)
	charges -= 1
	if cooldown <= 0.0:
		cooldown = Tuning.card_teleport_cooldown
	used += 1
	last_from = from
	last_to = to
	var bomb := time_bomb()
	if state >= ONE or bomb > 0.0:
		blasts += 1
		var grow := 1.0 + Tuning.card_timebomb_grow * bomb
		last_blast = Tuning.card_teleport_blast_radius * (1.0 + game.card.boost("blink_radius")) * grow
		Explosion.blast(from, last_blast, Tuning.card_teleport_blast_damage * grow,
				Tuning.card_teleport_blast_knockback, &"blast", &"", false)
		if bomb > 0.0:
			bombs += 1
			game.combo_fired(CardCombos.TIME_BOMB, "timer")
	game.blink_fx(from, to)
	if game.card.has_combo(CardCombos.PARRY_BLINK):
		parry(from, to)
	if evolved():
		_leave_decoy(from)
	return true


## M129 TIME BOMB: the share of the par left (0..1) while a par clock runs with the pair on the
## card; 0 otherwise (a clock that is not running never grows a blast).
func time_bomb() -> float:
	if not game.card.has_combo(CardCombos.TIME_BOMB):
		return 0.0
	var timer := game.card.module("timer")
	if timer == null or not bool(timer.get(&"running")) or float(timer.get(&"par")) <= 0.0:
		return 0.0
	return clampf(float(timer.get(&"left")) / float(timer.get(&"par")), 0.0, 1.0)


## M129 TIME BOMB: a par beaten: every charge back. True when one was missing.
func recharge() -> bool:
	var was := charges < max_charges() or cooldown > 0.0
	charges = max_charges()
	cooldown = 0.0
	return was


## M78b PARRY BLINK: the attacks along the blink from `from` to `to` (world px) are reflected.
## Returns how many. Draws no RNG.
func parry(from: Vector2, to: Vector2) -> int:
	var n := 0
	var sparks: Array = []
	for p in game.get_tree().get_nodes_in_group(&"enemy_projectile"):
		var shot := p as Node2D
		if shot == null or shot.is_queued_for_deletion() or not shot.has_method(&"despawn"):
			continue
		var at := shot.global_position
		if at.distance_to(Geometry2D.get_closest_point_to_segment(at, from, to)) > Tuning.card_parry_reach:
			continue
		var vel: Variant = shot.get(&"velocity")
		var v: Vector2 = vel if vel is Vector2 else Vector2.ZERO
		var back := -v * Tuning.card_parry_speed if v != Vector2.ZERO else (at - to).normalized() * 300.0
		RunState.spawn(Shooter.PROJECTILE, shot.position, {&"kind": &"player_projectile", &"faction": &"player",
			&"velocity": back, &"damage": Tuning.card_parry_damage, &"source_patch": &"card:parry"})
		shot.call(&"despawn")
		sparks.append(at)
		n += 1
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		var foe := e as Node2D
		if foe == null or foe.is_queued_for_deletion() or not TellMarks.telling(foe):
			continue
		var at2 := foe.global_position
		if at2.distance_to(Geometry2D.get_closest_point_to_segment(at2, from, to)) > Tuning.card_parry_reach:
			continue
		var h := Component.find(foe, Health) as Health
		if h != null and not h.dead:
			h.take(DamageInfo.make(Tuning.card_parry_damage, &"projectile", &"player", at2))
			sparks.append(at2)
			n += 1
	game.parry_tp_fx(from, to, sparks)   # M117.6
	if n > 0:
		parried += n
		game.combo_fired(CardCombos.PARRY_BLINK, id)
	return n


## M77d evolved: the decoy stands where the player left. One standing moves there (its time runs
## on); none standing: a new one, once the rest after the last one is over.
func _leave_decoy(at: Vector2) -> void:
	if is_instance_valid(decoy) and not decoy.is_queued_for_deletion():
		decoy.position = at
		return
	if RunState.game_time < _decoy_ready_at:
		return
	_decoy_ready_at = RunState.game_time + Tuning.card_evo_decoy_s + Tuning.card_evo_decoy_rest_s
	decoy = CardDecoy.new()
	decoy.name = "Decoy"
	decoy.life = Tuning.card_evo_decoy_s
	decoy.position = at
	game.world.add_child(decoy)
	decoys += 1
	evo_sign(at + Vector2(0, -40))


func on_eject() -> void:
	if is_instance_valid(decoy):
		decoy.queue_free()
	decoy = null


func on_evolved(on: bool) -> void:
	if not on:
		on_eject()


func on_room_entered(_room: StageRoom) -> void:
	on_eject()   # the decoy stays in the room it was left in: gone


func widget_state() -> Dictionary:
	var cooled := clampf(1.0 - cooldown / maxf(Tuning.card_teleport_cooldown, 0.001), 0.0, 1.0) if charges < max_charges() else 1.0
	return {"charges": 3 if charges > 0 else int(cooled * 3.0 + 0.001), "side": used % 2, "asleep": not owns_key(), "held": charges,
		"max": max_charges()}
