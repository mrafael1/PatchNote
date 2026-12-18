extends CardModule
## PARRY (TIME, M108; owner 2026-12-09, the v21 mockup): its module key (CardGame.module_key: SPACE alone on the card) takes a short
## stance, an arc around the player (white while it is active). An enemy shot that reaches the arc
## during the stance (Tuning.card_parry_arc) goes back toward the cursor at
## Tuning.card_parry_back_mult its damage; a touch (contact, a charge) is parried too: the attacker
## slides back (Tuning.card_parry_push) and is stunned Tuning.card_parry_stun_s. A boss's shots are parried, its body is
## not (nor a slam, nor a blast). A stance that parried something has no cooldown; one that
## parried nothing cools Tuning.card_parry_miss_s. Not a MOVE module: the dash stays.
## States: PROTOTYPE the stance lasts Tuning.card_parry_window; 1.0 card_parry_window_1, and a
## parry gives the dash back at once; OVERCLOCKED a parry starts OVERDRIVE
## (Tuning.card_parry_overdrive_s of + card_parry_overdrive move speed, fire rate and swing speed,
## a trail behind the player); a parry during it refills it.
## EVOLVED (Evolve overclocked right above it): one parry sends back every enemy shot within
## Tuning.card_parry_evo_reach.
## ONE CUT (with Katana, card-wide): a parry puts the player behind the attacker and the blade
## strikes it (mod_katana.gd shadow_strike), once a stance.
## M129 RICOCHET (with Infinite ammo, card-wide): a shot sent back comes out as a burst of the gun in
## hand instead (Tuning.card_ricochet_shots, card_ricochet_spread degrees apart, the gun's damage and
## bullet mods); Infinite ammo's overclocked ramp counts it as fire held (it keeps climbing).
## M129 BLADE DANCE (legendary, with Katana and Slow motion): while the slow runs, a parry queues a
## strike on its attacker (mod_katana.gd dance_queue) instead of ONE CUT; not slowed, ONE CUT.
## M130 LIGHTNING ROD (with Magnet 1.0, card-wide): a parry also sends back every shot the magnet bent
## in that still flies (mod_magnet.gd rod_return).
## Draws no RNG.

var stance_left := 0.0       ## seconds of stance left (0: none)
var cool_left := 0.0         ## seconds until the next stance (a miss)
var overdrive_left := 0.0
var parries := 0             ## shots and touches parried
var returned := 0            ## shots sent back
var touches := 0             ## touches parried
var misses := 0              ## stances that parried nothing
var stances := 0
var overdrives := 0          ## overdrives started or refilled
var dash_resets := 0
var one_cuts := 0            ## ONE CUT: shadow strikes
var ricochets := 0           ## M129 RICOCHET: bursts fired back
var dances := 0              ## M129 BLADE DANCE: strikes queued by a parry in the slow
var pressed := false         ## a test or a tool presses it; play reads its module key
var _hit := false            ## this stance parried something
var _struck := false         ## this stance's ONE CUT is done
var _pushed := {}            ## enemy -> [direction, seconds of slide left]: the push of a parried touch
var _stunned := {}           ## enemy -> game seconds its stun ends
var _ok_until := -1.0        ## real seconds the widget shows the parry until
var turn_once := false       ## M134.1: a STRATEGY MODE stance: it ends at its first parry


func window() -> float:
	return Tuning.card_parry_window_1 if state >= ONE else Tuning.card_parry_window


func in_stance() -> bool:
	return stance_left > 0.0


func on_eject() -> void:
	if stance_left > 0.0:
		game.parry_fx_end()   # M156.1: the arc goes with the stance
	stance_left = 0.0
	cool_left = 0.0
	overdrive_left = 0.0
	_unstun_all()


func on_room_entered(_room: StageRoom) -> void:
	_pushed = {}
	_stunned = {}


func tick(delta: float) -> void:
	cool_left = maxf(0.0, cool_left - delta)
	overdrive_left = maxf(0.0, overdrive_left - delta)
	_tick_stuns(delta)
	var want := pressed or game.module_key_pressed(id)
	pressed = false
	if want:
		start()
	if stance_left > 0.0:
		_sweep()
		stance_left = maxf(0.0, stance_left - delta)
		if stance_left <= 0.0:
			_end()


## The stance starts. False while one runs, while it cools, or with no player.
func start() -> bool:
	if stance_left > 0.0 or cool_left > 0.0 or not is_instance_valid(game.player):
		return false
	stance_left = window()
	_hit = false
	_struck = false
	stances += 1
	game.parry_fx(stance_left)
	return true


## M134.1 STRATEGY MODE's STANCE (an action on your turn; it starts with the enemies' turn): the
## stance lasts that whole turn (Tuning.card_strategy_enemy_s) and ends at its first parry (every
## shot reaching the arc on that tick goes back; a touch is parried as ever). One that parried nothing
## cools as a miss does. False while one runs or it cools.
func turn_stance() -> bool:
	if stance_left > 0.0 or cool_left > 0.0 or not is_instance_valid(game.player):
		return false
	stance_left = Tuning.card_strategy_enemy_s + 1.0 / 60.0
	_hit = false
	_struck = false
	turn_once = true
	stances += 1
	game.parry_fx(stance_left)
	return true


func _end() -> void:
	turn_once = false
	stance_left = 0.0
	game.parry_fx_end()   # M156.1: the arc goes the moment the stance does (no full-ring fade after it)
	if not _hit:
		misses += 1
		cool_left = Tuning.card_parry_miss_s


func _aim() -> Vector2:
	var input := game.player.get(&"input") as PlayerInput
	return input.aim_dir.normalized() if input != null and input.aim_dir != Vector2.ZERO else Vector2.ZERO


## The enemy shots at the arc now (coming at the player) go back.
func _sweep() -> void:
	var me: Vector2 = game.player.global_position
	for p in game.get_tree().get_nodes_in_group(&"enemy_projectile"):
		var shot := p as Node2D
		if shot == null or shot.is_queued_for_deletion() or not shot.has_method(&"despawn") or not shot.is_inside_tree():
			continue
		var to := me - shot.global_position
		if to.length() > Tuning.card_parry_arc:
			continue
		var vel: Variant = shot.get(&"velocity")
		if vel is Vector2 and (vel as Vector2).dot(to) < 0.0:
			continue   # flying away
		var foe := send_back(shot)
		_success(foe, shot.global_position)


## Enemy shot `shot` is sent back toward the cursor (no cursor: where it came from). Returns the
## enemy that fired it (the one nearest its muzzle; null: none left).
func send_back(shot: Node2D) -> Node2D:
	var vel: Variant = shot.get(&"velocity")
	var v: Vector2 = vel if vel is Vector2 else Vector2.ZERO
	var aim := _aim()
	if aim == Vector2.ZERO:
		aim = -v.normalized() if v != Vector2.ZERO else Vector2.RIGHT
	var dmg: Variant = shot.get(&"damage")
	var origin: Variant = shot.get(&"origin")
	var from: Vector2 = origin if origin is Vector2 and (origin as Vector2) != Vector2.ZERO else shot.global_position - v.normalized() * Tuning.TILE * 3.0
	_fire_back(shot.global_position, aim, maxf(240.0, v.length()), float(dmg) if dmg != null else 1.0)
	shot.call(&"despawn")
	return _nearest_foe(from)


func _fire_back(at: Vector2, aim: Vector2, speed: float, dmg: float) -> void:
	returned += 1
	if _ricochet(at, aim):
		return
	# M132: RED HOT over half heat sends it back burning.
	var heat := game.card.module("overheat")
	var burn := heat != null and bool(heat.call(&"red_hot"))
	var mult := Tuning.card_redhot_mult if burn else 1.0
	var shot := RunState.spawn(Shooter.PROJECTILE, at, {&"kind": &"player_projectile", &"faction": &"player",
		&"velocity": aim * speed * Tuning.card_parry_back_speed, &"damage": maxf(1.0, dmg) * Tuning.card_parry_back_mult * mult,
		&"source_patch": &"card:parry"})
	if burn:
		heat.call(&"burning_shot", shot)


## M129 RICOCHET: the shot comes back as a burst of the gun in hand (its damage, its bullet mods)
## instead. False: not formed, no gun in hand (the blade has no shots: the plain return).
func _ricochet(at: Vector2, aim: Vector2) -> bool:
	if not game.card.has_combo(CardCombos.RICOCHET) or not is_instance_valid(game.player):
		return false
	var lo := game.loadout()
	var gun := lo.current() if lo != null else null
	if gun == null or CardGuns.is_blade(gun):
		return false
	var n := maxi(1, Tuning.card_ricochet_shots)
	var dmg := float(gun.value(&"damage"))
	for i in n:
		var a := deg_to_rad(Tuning.card_ricochet_spread) * (i - (n - 1) / 2.0)
		var d := aim.rotated(a)
		var shot := RunState.spawn(Shooter.PROJECTILE, at + d * 6.0, {&"kind": &"player_projectile", &"faction": &"player",
			&"velocity": d * Tuning.card_ricochet_speed, &"damage": maxf(1.0, dmg), &"source_patch": &"card:ricochet"})
		if shot != null:
			CardBullets.apply(gun, shot as Node2D)
	ricochets += 1
	var ia := game.card.module("infinite_ammo")
	if ia != null:
		ia.set(&"ricochet_until", RunState.game_time + Tuning.card_ricochet_ramp_s)
	game.combo_fired(CardCombos.RICOCHET, id)
	return true


func _nearest_foe(at: Vector2, within := INF) -> Node2D:
	var best: Node2D = null
	var best_d := within
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node2D
		if not EnemyCommon.targetable(n) or n.has_meta(&"card_ally"):
			continue
		var d := n.global_position.distance_to(at)
		if d < best_d:
			best_d = d
			best = n
	return best


## A hit on the player during the stance: a shot that got through the arc is sent back, a touch is
## parried (its attacker pushed back, then stunned). Not a boss's body, a slam or a blast.
func guard_hit(info: DamageInfo) -> bool:
	if stance_left <= 0.0 or info == null or not is_instance_valid(game.player):
		return false
	var me: Vector2 = game.player.global_position
	match info.kind:
		&"projectile":
			var aim := _aim()
			var src := info.pos if info.pos != Vector2.ZERO else me
			if aim == Vector2.ZERO:
				aim = Vector2.RIGHT
			_fire_back(me + aim * 20.0, aim, 300.0, info.amount)
			_success(_nearest_foe(src), me)
			return true
		&"contact", &"charge":
			var foe := _nearest_foe(info.pos if info.pos != Vector2.ZERO else me, Tuning.TILE * 2.5)
			if foe == null or foe.get(&"card_boss") == true:
				return false
			touches += 1
			var away := (foe.global_position - me).normalized()
			_stun(foe)
			_pushed[foe] = [away if away != Vector2.ZERO else Vector2.RIGHT, Tuning.card_parry_push_s]
			_success(foe, foe.global_position)
			return true
	return false


## Something was parried: no cooldown, a moment nothing hurts; 1.0 the dash is back; overclocked
## the Overdrive; evolved every shot near goes back; ONE CUT.
func _success(foe: Node2D, at: Vector2) -> void:
	parries += 1
	_hit = true
	cool_left = 0.0
	if turn_once:
		stance_left = minf(stance_left, 0.0001)   # M134.1: the turn's stance ends with this tick
	_ok_until = RunState.real_time() + 0.4
	var body := game.player
	var health := Component.find(body, Health) as Health
	if health != null:
		health.grant_invulnerability(Tuning.card_parry_iframes)
	if state >= ONE:
		_reset_dash()
	if state >= OVERCLOCKED:
		overdrive_left = Tuning.card_parry_overdrive_s
		overdrives += 1
	if evolved():
		var n := 0
		for p in game.get_tree().get_nodes_in_group(&"enemy_projectile"):
			var shot := p as Node2D
			if shot == null or shot.is_queued_for_deletion() or not shot.has_method(&"despawn") or not shot.is_inside_tree():
				continue
			if shot.global_position.distance_to(body.global_position) <= Tuning.card_parry_evo_reach:
				send_back(shot)
				n += 1
		if n > 0:
			evo_sign()
	var magnet := game.card.module("magnet")
	if magnet != null:
		magnet.call(&"rod_return", self)   # M130 LIGHTNING ROD: the shots it bent in go back too
	game.parry_hit_fx(at)
	game.blade_stop()
	var katana_m := game.card.module("katana")
	if katana_m != null and bool(katana_m.call(&"dance_slowing")):
		# M129 BLADE DANCE wins while the slow runs: the strike waits for its end.
		if foe != null and is_instance_valid(foe) and bool(katana_m.call(&"dance_queue", foe)):
			dances += 1
	elif not _struck and game.card.has_combo(CardCombos.ONE_CUT) and foe != null and is_instance_valid(foe):
		var katana := game.card.module("katana")
		if katana != null and bool(katana.call(&"shadow_strike", foe)):
			_struck = true
			one_cuts += 1
			game.combo_fired(CardCombos.ONE_CUT, id)


## 1.0: the dash (or what owns its key: the blink, the hook) is ready again.
func _reset_dash() -> void:
	dash_resets += 1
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


func overdrive() -> bool:
	return overdrive_left > 0.0


# --- the touch's stun (the Grapple's way: the enemy stops, stars over it) ----------------------

func stunned(foe: Node) -> bool:
	return _stunned.has(foe)


func _tick_stuns(delta: float) -> void:
	for foe: Variant in _pushed.keys():   # untyped: an enemy can be freed (killed) meanwhile
		if not is_instance_valid(foe):
			_pushed.erase(foe)
			continue
		# The stunned enemy slides back (its own script and body are stopped: the module moves it, a
		# wall ahead of it stops the slide).
		var row: Array = _pushed[foe]
		var step: Vector2 = (row[0] as Vector2) * Tuning.card_parry_push / maxf(0.02, Tuning.card_parry_push_s) * minf(delta, float(row[1]))
		if foe is Node2D:
			var at: Vector2 = (foe as Node2D).global_position
			if not EnemyCommon.ray_hits_world(foe, at, at + step + (row[0] as Vector2) * Tuning.TILE * 0.4):
				(foe as Node2D).global_position = at + step
		row[1] = float(row[1]) - delta
		if float(row[1]) <= 0.0:
			_pushed.erase(foe)
	for foe: Variant in _stunned.keys():
		if not is_instance_valid(foe):
			_stunned.erase(foe)
		elif RunState.game_time >= float(_stunned[foe]):
			_unstun(foe)


func _stun(foe: Node) -> void:
	if foe.process_mode == Node.PROCESS_MODE_DISABLED and not _stunned.has(foe):
		return   # stopped by something else already (a hook, a transform)
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	_stunned[foe] = RunState.game_time + Tuning.card_parry_push_s + Tuning.card_parry_stun_s
	var kit := foe.get_node_or_null(^"Kit") as KitActor
	if kit != null:
		kit.set(&"stunned", true)
		kit.queue_redraw()


func _unstun(foe: Variant) -> void:
	_stunned.erase(foe)
	if is_instance_valid(foe):
		if foe.process_mode == Node.PROCESS_MODE_DISABLED and not foe.has_meta(&"card_transforming"):
			foe.process_mode = Node.PROCESS_MODE_INHERIT
		var kit := foe.get_node_or_null(^"Kit") as KitActor
		if kit != null:
			kit.set(&"stunned", false)


func _unstun_all() -> void:
	for foe: Variant in _stunned.keys():
		_unstun(foe)
	_stunned = {}
	_pushed = {}


func widget_state() -> Dictionary:
	var w := window()
	return {"stance": 1.0 - stance_left / w if stance_left > 0.0 else -1.0, "win": w,
		"cool": clampf(cool_left / maxf(0.05, Tuning.card_parry_miss_s), 0.0, 1.0),
		"od": clampf(overdrive_left / maxf(0.05, Tuning.card_parry_overdrive_s), 0.0, 1.0), "od_s": ceili(overdrive_left),
		"ok": RunState.real_time() < _ok_until}
