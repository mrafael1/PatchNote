extends CardModule
## TRANSFORM (CHAOS, M109; owner 2026-12-09, the v21 mockup): the player's kills fill a gauge
## (Tuning.card_beast_kills; kept from room to room). its module key (CardGame.module_key: SPACE alone on the card) on a full gauge: the
## beast form for Tuning.card_beast_s: big and tanky (a hit taken costs Tuning.card_beast_hit_cost
## seconds of form, not a heart), with claws on the fire button (a wide swipe toward the cursor,
## Tuning.card_beast_swipe_*). In form the guns, the Katana and Auto-fire wait (CardGame.beast();
## the weapon cards dim under a lock). Kills in form feed everything else as usual, not the gauge.
## States: PROTOTYPE as above; 1.0 the form lasts card_beast_s_1 and the dash key is a leap slam
## toward the cursor (a zone where it lands: damage and a short stun, Tuning.card_beast_leap_* /
## card_beast_slam_*); OVERCLOCKED a kill in form adds card_beast_kill_s (card_beast_cap_s a form
## at most) and the form ends on a roar that stuns the room card_beast_roar_stun (never a boss).
## EVOLVED (Evolve overclocked right above it): the form holds the last elite's attack: SPACE in form
## throws a ring of shots, once a form (only after an elite was killed with the module slotted).
## ALPHA (with Trainer, card-wide): the beast takes the shape of the team's highest-level monster
## and the team is in a frenzy while the form lasts (mod_trainer.gd).
## Ejected: the form ends (no roar), the gauge goes with the chip (carry / restore).
## Draws no RNG.

const SOURCE := &"card:transform"
const SWIPE_SHOWN := 0.16    ## seconds the swipe's frame stays on the beast

var gauge := 0               ## kills in the gauge (0..Tuning.card_beast_kills)
var form_left := 0.0         ## seconds of form left (0: none)
var form_given := 0.0        ## seconds this form was given in all (the cap)
var forms := 0
var swipes := 0
var swipe_hits := 0
var leaps := 0
var slams := 0               ## enemies a landing hit
var roars := 0
var hits_taken := 0          ## hits that cost form time
var extended := 0            ## kills that added time (overclocked)
var elite_attacks := 0
var last_elite := ""         ## the look of the last elite killed ("" none)
var alpha := ""              ## ALPHA: the monster's look this form wears ("" the beast)
var pressed := false         ## a test or a tool presses the key; play reads its module key
var leap_pressed := false    ## ...the dash key (CardGame eats it in form: take_keys)
var swipe_pressed := false   ## ...the fire button
var _elite_used := false
var _swipe_in := 0.0
var _swipe_shown := 0.0
var _leap_cool := 0.0
var _leap := {}              ## the leap running: {from, to, t}
var _landed := 0.0           ## seconds the slam's frame stays
var _stunned := {}           ## enemy -> game seconds its stun ends


func form_s() -> float:
	return Tuning.card_beast_s_1 if state >= ONE else Tuning.card_beast_s


func in_form() -> bool:
	return form_left > 0.0


func full() -> bool:
	return gauge >= Tuning.card_beast_kills


func leaping() -> bool:
	return not _leap.is_empty()


func carry() -> Dictionary:
	return {"gauge": gauge, "elite": last_elite}


func restore(d: Dictionary) -> void:
	gauge = clampi(int(d.get("gauge", 0)), 0, Tuning.card_beast_kills)
	last_elite = String(d.get("elite", ""))


func on_eject() -> void:
	if in_form():
		_end(false)
	_unstun_all()


func on_room_entered(_room: StageRoom) -> void:
	_stunned = {}


## M145.2: knocked offline (a Kernel Jammer, ROOT) in form, the form ends (no roar) and its stuns
## let go: no tick runs while offline, so the beast would stand frozen with the guns locked.
func on_offline(on: bool) -> void:
	if not on:
		return
	if in_form():
		_end(false)
	_unstun_all()


## A kill fills the gauge; in form it adds time instead (overclocked). An elite's attack is kept.
func on_kill(enemy: Node, _info: DamageInfo) -> void:
	if enemy != null and enemy.get(&"card_elite") == true:
		last_elite = CardFoes.look_of(enemy)
	if not in_form():
		gauge = mini(Tuning.card_beast_kills, gauge + 1)
		return
	if state >= OVERCLOCKED and form_given < Tuning.card_beast_cap_s:
		var add := minf(Tuning.card_beast_kill_s, Tuning.card_beast_cap_s - form_given)
		form_left += add
		form_given += add
		extended += 1
		_sign("+%s S" % String.num(Tuning.card_beast_kill_s, 1).trim_suffix(".0"), "cyan")


## CardGame calls this before the modules' tick: in form from 1.0 the dash key is the leap, so the
## dash (and a module on its key) never sees the press.
func take_keys() -> void:
	if not in_form() or state < ONE or not is_instance_valid(game.player):
		return
	var input := game.player.get(&"input") as PlayerInput
	if input != null and input.dash_pressed:
		input.dash_pressed = false
		leap_pressed = true


func _aim() -> Vector2:
	var input := game.player.get(&"input") as PlayerInput
	return input.aim_dir.normalized() if input != null and input.aim_dir != Vector2.ZERO else Vector2.RIGHT


func tick(delta: float) -> void:
	_tick_stuns()
	_swipe_in = maxf(0.0, _swipe_in - delta)
	_swipe_shown = maxf(0.0, _swipe_shown - delta)
	_leap_cool = maxf(0.0, _leap_cool - delta)
	_landed = maxf(0.0, _landed - delta)
	var want := (pressed or game.module_key_pressed(id)) and not game.turn_fight()   # M128: no form starts in a turn fight
	pressed = false
	if not is_instance_valid(game.player):
		return
	if want:
		if in_form():
			elite_attack()
		else:
			start()
	if not in_form():
		leap_pressed = false
		swipe_pressed = false
		return
	game.player.set(&"fire_locked", true)   # the guns wait
	if leaping():
		_tick_leap(delta)
	else:
		if leap_pressed and state >= ONE:
			leap(_aim())
		var input := game.player.get(&"input") as PlayerInput
		if (swipe_pressed or (input != null and input.fire)) and not leaping():
			swipe(_aim())
	leap_pressed = false
	swipe_pressed = false
	form_left -= delta
	if form_left <= 0.0 and not leaping():
		_end(true)
	else:
		form_left = maxf(form_left, 0.01)   # a leap in the air lands before the form ends
		_dress()


## The form starts. False with the gauge not full, or in form already.
func start() -> bool:
	if in_form() or not full() or not is_instance_valid(game.player) or game.heat_locked():   # M132.2: Overheat's cooling delay
		return false
	gauge = 0
	form_left = form_s()
	form_given = form_left
	forms += 1
	_elite_used = false
	_swipe_in = 0.0
	alpha = ""
	if game.card.has_combo(CardCombos.ALPHA):
		var tr := game.card.module("trainer")
		alpha = String(tr.call(&"alpha_look")) if tr != null else ""
		game.combo_fired(CardCombos.ALPHA, id)
	game.player.set(&"fire_locked", true)
	game.sound.play(&"beast_on", 0.0)
	game.reward_fx(id)
	if not SaveGame.reduce_flashing() and is_instance_valid(game.world):
		KitFx.ring(game.world, game.player.global_position, 14, "cyan")
		KitFx.play(game.world, "fx_poof", game.player.global_position, 10.0)
	_dress()
	return true


## The form ends: the guns are back; overclocked and on its own time, the roar.
func _end(natural: bool) -> void:
	form_left = 0.0
	alpha = ""
	if not _leap.is_empty():
		_leap = {}
		game.player.set(&"movement_locked", false)
	if is_instance_valid(game.player):
		game.player.set(&"fire_locked", game.card.find("auto_fire") >= 0)
		var kit := game.player.get_node_or_null(^"Kit") as KitActor
		if kit != null:
			kit.beast = ""
			kit.beast_bar = -1.0
			kit.px = KitActor.PX
			kit.lift = 0.0
		if is_instance_valid(game.world):
			KitFx.play(game.world, "fx_poof", game.player.global_position, 10.0)
		# Owner 2026-12-10 ("when you de transform to human again => small invincibility window"):
		# back in the small body among what the beast was fighting, nothing hurts for a moment.
		var health := Component.find(game.player, Health) as Health
		if health != null and Tuning.card_beast_end_iframes > 0.0:
			health.grant_invulnerability(Tuning.card_beast_end_iframes)
	if natural and state >= OVERCLOCKED:
		roar()


## The player's sprite is the beast's (ALPHA: the monster's shape, twice as big).
func _dress() -> void:
	var kit := game.player.get_node_or_null(^"Kit") as KitActor
	if kit == null:
		return
	kit.beast = alpha if alpha != "" else "beast"
	kit.px = KitActor.PX * 2.0 if alpha != "" else KitActor.PX
	kit.beast_pose = 2 if (leaping() or _landed > 0.0) else (1 if _swipe_shown > 0.0 else 0)
	kit.beast_bar = clampf(form_left / maxf(0.1, form_s()), 0.0, 1.0)
	kit.beast_gold = false   # the bar stays the suit's cyan (gold is for maxed things)


## A hit in form costs time, not a heart (nothing at all during a leap).
func guard_hit(_info: DamageInfo) -> bool:
	if not in_form():
		return false
	if leaping():
		return true
	hits_taken += 1
	form_left = maxf(0.01, form_left - Tuning.card_beast_hit_cost)
	var h := Component.find(game.player, Health) as Health
	if h != null:
		h.grant_invulnerability(Tuning.card_beast_iframes)
	_sign("-%s S" % String.num(Tuning.card_beast_hit_cost, 1).trim_suffix(".0"), "red")
	var kit := game.player.get_node_or_null(^"Kit") as KitActor
	if kit != null:
		kit.cut_hit(Vector2.ZERO)
	return true


func _sign(text: String, ramp: String) -> void:
	if not is_instance_valid(game.world) or not is_instance_valid(game.player):
		return
	KitFx.rise(game.world, KitArt.tex_of("m109sign|%s|%s" % [text, ramp], func() -> KitBuf: return KitMods4.sign(text, ramp)),
			game.player.global_position + Vector2(0, -112), 0.7)


# --- the claws ------------------------------------------------------------------------------

## One swipe toward `dir`: every enemy in the cone takes the claws. Returns how many it hit (-1:
## not yet, the last swipe still recovers).
func swipe(dir: Vector2) -> int:
	if not in_form() or _swipe_in > 0.0 or dir == Vector2.ZERO:
		return -1
	_swipe_in = Tuning.card_beast_swipe_s
	_swipe_shown = SWIPE_SHOWN
	swipes += 1
	var from: Vector2 = game.player.global_position
	var reach := Tuning.card_beast_swipe_reach
	var half := deg_to_rad(Tuning.card_beast_swipe_arc_deg) / 2.0
	var hit := 0
	var trainer := game.card.module("trainer")
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		var foe := e as Node2D
		if not EnemyCommon.targetable(foe) or foe.has_meta(&"card_ally"):
			continue
		var to := foe.global_position - from
		if to.length() > reach + 14.0 or (to.length() > Tuning.TILE * 0.6 and absf(dir.angle_to(to)) > half):
			continue
		if EnemyCommon.ray_hits_world(foe, from, foe.global_position):
			continue
		_claw(foe, Tuning.card_beast_swipe, from, dir * Tuning.card_beast_swipe_knockback)
		if trainer != null and is_instance_valid(foe):
			trainer.call(&"focus_on", foe)
		hit += 1
	swipe_hits += hit
	game.sound.play(&"beast_swipe", 0.06)
	_claw_fx(from, dir)
	if hit > 0:
		game.blade_stop()
	return hit


func _claw(foe: Node2D, dmg: float, from: Vector2, push: Vector2) -> void:
	var h := Component.find(foe, Health) as Health
	if h == null or h.dead:
		return
	h.take(DamageInfo.make(dmg, &"projectile", &"player", from, SOURCE))
	if h.dead or not is_instance_valid(foe):
		return
	var mover := Component.find(foe, Mover) as Mover
	if mover != null and push != Vector2.ZERO and foe.get(&"card_boss") != true:
		mover.knockback(push)
	var kit := foe.get_node_or_null(^"Kit") as KitActor
	if kit != null:
		kit.cut_hit(push)


func _claw_fx(at: Vector2, dir: Vector2) -> void:
	if not is_instance_valid(game.world):
		return
	var r := roundi(Tuning.card_beast_swipe_reach / KitFx.PX)
	var fx := KitFx.new()
	for f in range(1 if SaveGame.reduce_flashing() else 0, 4):
		fx.frames.append(KitArt.tex_of("clawarc|%d|%d" % [r, f], func() -> KitBuf: return KitMods4.claw_arc(r, f)))
	fx.fps = 20.0
	fx.position = at.round()
	fx.rotation = dir.angle()
	fx.z_index = 20
	game.world.add_child(fx)


# --- the leap slam (1.0) ----------------------------------------------------------------------

## Where a leap toward `dir` lands: Tuning.card_beast_leap away (M134.1: `far` a shorter one, < 0
## the full leap), before a wall, on the floor.
func leap_to(dir: Vector2, far := -1.0) -> Vector2:
	var from := (game.player as Node2D).global_position
	var to := from + dir.normalized() * (Tuning.card_beast_leap if far < 0.0 else minf(far, Tuning.card_beast_leap))
	var query := PhysicsRayQueryParameters2D.create(from, to, Tuning.LAYER_WORLD)
	var found := (game.player as Node2D).get_world_2d().direct_space_state.intersect_ray(query)
	if not found.is_empty():
		to = (found["position"] as Vector2) - dir.normalized() * 26.0
	var area := StageRoom.floor_rect().grow(-18.0)
	return Vector2(clampf(to.x, area.position.x, area.end.x), clampf(to.y, area.position.y, area.end.y))


## The leap toward `dir`: the beast lands Tuning.card_beast_leap away (a wall: before it) and slams.
## False while one runs or cools, or under 1.0. M134.1: `far` as leap_to's.
func leap(dir: Vector2, far := -1.0) -> bool:
	if not in_form() or state < ONE or leaping() or _leap_cool > 0.0 or dir == Vector2.ZERO:
		return false
	var body := game.player as Node2D
	var from := body.global_position
	var to := leap_to(dir, far)
	_leap = {"from": from, "to": to, "t": 0.0}
	_leap_cool = Tuning.card_beast_leap_cool
	leaps += 1
	body.set(&"movement_locked", true)
	if body is CharacterBody2D:
		(body as CharacterBody2D).velocity = Vector2.ZERO
	var h := Component.find(body, Health) as Health
	if h != null:
		h.grant_invulnerability(Tuning.card_beast_leap_s + 0.1)
	game.sound.play(&"beast_swipe", 0.0, 0.7)
	return true


## M134.1 STRATEGY MODE's LEAP (the module action in form, 1.0 up): the leap toward `dir` (`far` at
## most), run to its landing and slam at once (the world is held on your turn).
func turn_leap(dir: Vector2, far := -1.0) -> bool:
	if not leap(dir, far):
		return false
	var n := 0
	while leaping() and n < 120:
		_tick_leap(1.0 / 60.0)
		n += 1
	return true


## M134.1 STRATEGY MODE: SHOT in form is one swipe at once (the claws' recovery does not wait).
func turn_swipe(dir: Vector2) -> int:
	_swipe_in = 0.0
	return swipe(dir)


func _tick_leap(delta: float) -> void:
	var body := game.player as Node2D
	_leap["t"] = float(_leap["t"]) + delta
	var u := clampf(float(_leap["t"]) / maxf(0.02, Tuning.card_beast_leap_s), 0.0, 1.0)
	body.global_position = (_leap["from"] as Vector2).lerp(_leap["to"] as Vector2, u)
	if body is CharacterBody2D:
		(body as CharacterBody2D).velocity = Vector2.ZERO
	var kit := body.get_node_or_null(^"Kit") as KitActor
	if kit != null:
		kit.lift = sin(u * PI) * 9.0
	if u >= 1.0:
		_leap = {}
		body.set(&"movement_locked", false)
		if kit != null:
			kit.lift = 0.0
		_slam(body.global_position)


## The landing: damage and a short stun around it.
func _slam(at: Vector2) -> void:
	_landed = 0.2
	var n := 0
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		var foe := e as Node2D
		if not EnemyCommon.targetable(foe) or foe.has_meta(&"card_ally"):
			continue
		var to := foe.global_position - at
		if to.length() > Tuning.card_beast_slam_reach + 14.0:
			continue
		_claw(foe, Tuning.card_beast_slam, at, to.normalized() * Tuning.card_beast_swipe_knockback)
		if is_instance_valid(foe) and not foe.is_queued_for_deletion():
			stun(foe, Tuning.card_beast_slam_stun)
		n += 1
	slams += n
	game.sound.play(&"beast_slam", 0.0)
	game.blade_stop()
	if not SaveGame.reduce_flashing() and is_instance_valid(game.world):
		KitFx.ring(game.world, at + Vector2(0, 12), roundi(Tuning.card_beast_slam_reach / KitFx.PX), "cyan")
		KitFx.ring(game.world, at + Vector2(0, 12), roundi(Tuning.card_beast_slam_reach / KitFx.PX * 0.5), "bone")


# --- the roar (overclocked), the elite's attack (evolved) ---------------------------------------

## Every enemy of the room is stunned (never a boss).
func roar() -> int:
	roars += 1
	var n := 0
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		if EnemyCommon.targetable(e) and not e.has_meta(&"card_ally") and stun(e, Tuning.card_beast_roar_stun):
			n += 1
	game.sound.play(&"beast_roar", 0.0)
	if not SaveGame.reduce_flashing() and is_instance_valid(game.world) and is_instance_valid(game.player):
		for r: int in [18, 34, 52]:
			KitFx.ring(game.world, game.player.global_position, r, "cyan")
	return n


## Evolved: the last elite's attack, a ring of shots around the beast, once a form.
func elite_attack() -> bool:
	if not in_form() or not evolved() or _elite_used or last_elite == "":
		return false
	_elite_used = true
	elite_attacks += 1
	var at: Vector2 = game.player.global_position
	var n := maxi(1, Tuning.card_beast_evo_shots)
	for i in n:
		var dir := Vector2.RIGHT.rotated(TAU * i / n)
		RunState.spawn(Shooter.PROJECTILE, at + dir * 26.0, {&"kind": &"player_projectile", &"faction": &"player",
			&"velocity": dir * Tuning.projectile_speed, &"damage": Tuning.card_beast_evo_damage, &"source_patch": SOURCE})
	game.sound.play(&"beast_roar", 0.0, 1.4)
	evo_sign()
	return true


# --- stuns (the Parry's way: the enemy stops, stars over it) ------------------------------------

func stunned(foe: Node) -> bool:
	return _stunned.has(foe)


## `foe` stops for `seconds`. False for a boss, or one something else stopped already.
func stun(foe: Node, seconds: float) -> bool:
	if foe.get(&"card_boss") == true:
		return false
	if foe.process_mode == Node.PROCESS_MODE_DISABLED and not _stunned.has(foe):
		return false   # stopped by something else already (a hook, a parry, a transform)
	foe.process_mode = Node.PROCESS_MODE_DISABLED
	_stunned[foe] = maxf(float(_stunned.get(foe, 0.0)), RunState.game_time + seconds)
	var kit := foe.get_node_or_null(^"Kit") as KitActor
	if kit != null:
		kit.set(&"stunned", true)
		kit.process_mode = Node.PROCESS_MODE_PAUSABLE   # its white hit frame clears while the body is stopped
		kit.queue_redraw()
	return true


func _tick_stuns() -> void:
	for foe: Variant in _stunned.keys():   # untyped: an enemy can be freed (killed) meanwhile
		if not is_instance_valid(foe):
			_stunned.erase(foe)
		elif RunState.game_time >= float(_stunned[foe]):
			_unstun(foe)


func _unstun(foe: Variant) -> void:
	_stunned.erase(foe)
	if is_instance_valid(foe):
		if foe.process_mode == Node.PROCESS_MODE_DISABLED and not foe.has_meta(&"card_transforming"):
			foe.process_mode = Node.PROCESS_MODE_INHERIT
		var kit := foe.get_node_or_null(^"Kit") as KitActor
		if kit != null:
			kit.set(&"stunned", false)
			kit.process_mode = Node.PROCESS_MODE_INHERIT


func _unstun_all() -> void:
	for foe: Variant in _stunned.keys():
		_unstun(foe)
	_stunned = {}


func widget_state() -> Dictionary:
	var hot := in_form()
	return {"gauge": clampf(float(gauge) / maxf(1.0, Tuning.card_beast_kills), 0.0, 1.0), "full": full(),
		"form": clampf(form_left / maxf(0.1, form_s()), 0.0, 1.0) if hot else -1.0, "secs": ceili(form_left),
		"leap": _leap_cool <= 0.0, "elite": evolved() and last_elite != "" and not _elite_used}
