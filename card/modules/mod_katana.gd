extends CardModule
## KATANA (FORGE, M108; owner 2026-12-09, the v21 mockup): a blade takes a weapon slot. Slotting it
## stores the gun in hand inside the module and puts the blade (the weapon `katana`, CardGuns.BLADE)
## in its place; an eject gives that gun back. The blade is a Weapon like a gun (its rank, its
## card, Level-up ranks it, Evolve evolves it) but it has no magazine and never fires: with the
## blade in hand, fire swings a 3-step string toward the cursor (two cuts, then a wide finisher:
## Tuning.card_katana_finisher), every enemy in the cone within Tuning.card_katana_reach is cut.
## The string's step shows on the blade's card and on the widget.
## States: PROTOTYPE the string; 1.0 the LETHAL DASH: every enemy on the dash's path (and on
## Teleport's blink; not the Grapple, not Slow motion) is slashed once a dash; OVERCLOCKED the
## SWORD WAVE: each swing throws a crescent toward the cursor (Tuning.card_katana_wave_mult of the
## swing, card_katana_wave_range, through enemies; the gun's bullet mods ride it).
## EVOLVED (Evolve overclocked right above it): swings and waves cut enemy shots.
## Meets: Auto-fire swings at its target when it is in reach; Quick-draw's boost multiplies a cut;
## Fusion refuses the blade (CardGuns.can_fuse / infusable); Infinite ammo and Time-reload do
## nothing for it; a gun taken from the floor never takes the blade's slot (CardGame.hand_gun).
## ONE CUT (with Parry, card-wide): Parry calls shadow_strike() on a parry.
## Draws no RNG. The swing runs from CardGame's tick (blade_tick), jammed or not: a jammed Katana
## is a plain blade (the string only).

var blade: Weapon            ## the blade in the weapon slot (null: not slotted)
var stored: Weapon           ## the gun it took the place of (back on eject; null: none)
var step := 0                ## the next cut of the string: 0, 1, 2 (2: the finisher)
var shown := 0               ## cuts made of the string running now (0: at rest): the card's and the widget's cells
var swings := 0
var cuts := 0                ## enemies a swing cut
var _shoved := {}             ## M108.2: enemy -> [direction, px left, seconds left]: a cut's slide back
var crates_cut := 0           ## M108.1: crates the blade broke
var dash_cuts := 0           ## enemies the lethal dash cut
var waves := 0
var shots_cut := 0           ## evolved: enemy shots cut
var strikes := 0             ## ONE CUT: shadow strikes landed
var kills := 0               ## enemies the blade killed (swing, dash, strike)
var held := false            ## a test or a tool holds fire; play reads the player's input
var last_dir := Vector2.RIGHT
var _string_left := 0.0
var _was_dashing := false
var _dash_prev := Vector2.ZERO
var _dash_hit := {}          ## enemy -> true: cut by this dash
var _tele_used := 0
var _waves: Array[Node] = []
var _swing_until := -1.0     ## real seconds the widget shows the swing until


func on_slot() -> void:
	if not is_instance_valid(game.player):
		return
	var lo := game.loadout()
	for w in lo.slots:
		if CardGuns.is_blade(w):
			blade = w   # already there (never two blades)
	if blade == null:
		var def := WeaponDB.get_weapon(StringName(CardGuns.BLADE))
		if def == null:
			return
		blade = Weapon.new(def, 1, lo.curve)
		_take_slot(lo)
	blade.card_hold = true   # Loadout.try_fire never fires it: it swings (blade_tick)
	step = 0
	_tele_used = _tele_count()
	EventBus.weapon_changed.emit(lo.current().def.id, lo.current().rank)


## The blade takes the place of the gun in hand, which is stored (an empty hand: it just goes in).
func _take_slot(lo: Loadout) -> void:
	if lo.slots.is_empty():
		lo.slots.append(blade)
		lo.active = 0
		return
	var at := clampi(lo.active, 0, lo.slots.size() - 1)
	stored = lo.slots[at]
	stored.card_charge = 0.0
	lo.slots[at] = blade


## The armory's upgrade and a swap carry the blade itself (its rank, its evolution); the eject that
## follows gives the stored gun back as always, and the chip slotted again takes the gun in hand.
func carry() -> Dictionary:
	return {"blade": blade}


func restore(d: Dictionary) -> void:
	var b: Variant = d.get("blade")
	if not (b is Weapon) or not is_instance_valid(game.player):
		return
	var lo := game.loadout()
	var at := lo.slots.find(blade)
	if at < 0:
		return
	(b as Weapon).card_hold = true
	lo.slots[at] = b
	blade = b
	EventBus.weapon_changed.emit(lo.current().def.id, lo.current().rank)


func on_eject() -> void:
	# The blade keeps its rank for the run: the chip that comes back brings it (GameCard.carried).
	if blade != null and game.card != null and not game.card.carried.has(id):
		game.card.carried[id] = {"blade": blade}
	_put_back()
	blade = null
	stored = null
	step = 0
	shown = 0
	_dash_hit = {}
	_waves = []


## The stored gun returns to the blade's slot. A gun the other slot holds by now is not doubled
## (the higher rank is kept); with nothing stored the blade's slot closes, and a hand that would be
## empty gets the pistol.
func _put_back() -> void:
	if not is_instance_valid(game.player) or blade == null:
		return
	var lo := game.loadout()
	var at := lo.slots.find(blade)
	if at < 0:
		return
	var twin: Weapon = null
	if stored != null:
		for w in lo.slots:
			if w != blade and w.def.id == stored.def.id:
				twin = w
	if stored != null and twin == null:
		lo.slots[at] = stored
	else:
		if twin != null and stored.rank > twin.rank:
			twin.set_rank(stored.rank)
		lo.slots.remove_at(at)
		if lo.slots.is_empty():
			lo.slots.append(Weapon.new(WeaponDB.get_weapon(&"pistol"), 1, lo.curve))
		lo.active = clampi(lo.active - (1 if at < lo.active else 0), 0, lo.slots.size() - 1)
	EventBus.weapon_changed.emit(lo.current().def.id, lo.current().rank)


func in_hand() -> bool:
	return blade != null and is_instance_valid(game.player) and game.loadout().current() == blade


## Seconds between two cuts now: the blade's own cooldown (the card's fire-rate boosts are in it),
## faster by Tuning.card_katana_rank_speed a rank.
func swing_s() -> float:
	if blade == null:
		return 1.0
	return float(blade.value(&"cooldown")) / (1.0 + Tuning.card_katana_rank_speed * maxi(0, blade.rank - 1))


## One cut's damage (`n`: the string's step): the blade's, the finisher's factor, Quick-draw's boost.
func cut_damage(n: int) -> float:
	if blade == null:
		return 0.0
	var d := float(blade.value(&"damage")) * (Tuning.card_katana_finisher if n >= 2 else 1.0)
	var qd := game.card.module("quick_draw")
	if qd != null and bool(qd.call(&"boosting")):
		d *= float(qd.call(&"mult"))
	return d


## The swing: called by CardGame every physics tick of play and of the armory (jammed or not).
func blade_tick(delta: float) -> void:
	if blade == null or not is_instance_valid(game.player):
		return
	if _string_left > 0.0:
		_string_left = maxf(0.0, _string_left - delta)
		if _string_left <= 0.0:
			step = 0
			shown = 0
	if not in_hand() or blade.ready_in > 0.0:
		return
	var body := game.player
	if bool(body.get(&"shooting_locked")):
		return
	var input := body.get(&"input") as PlayerInput
	var aim := input.aim_dir if input != null else Vector2.ZERO
	var want := held or (input != null and input.fire and not bool(body.get(&"fire_locked")))
	var auto := game.card.module("auto_fire")
	if auto != null:
		# Auto-fire swings at its target when it is in reach.
		want = false
		var t: Variant = auto.get(&"target")
		if t is Node2D and is_instance_valid(t) and (t as Node2D).global_position.distance_to(body.global_position) <= Tuning.card_katana_reach + 14.0:
			want = true
			aim = ((t as Node2D).global_position - body.global_position).normalized()
	if want and aim != Vector2.ZERO:
		swing(aim.normalized())


## One cut of the string toward `dir`. Returns the enemies it cut.
func swing(dir: Vector2) -> int:
	if blade == null or not is_instance_valid(game.player):
		return 0
	var n := step
	var wide := n >= 2
	var dmg := cut_damage(n)
	var from: Vector2 = game.player.global_position
	var arc := deg_to_rad(Tuning.card_katana_arc_deg_3 if wide else Tuning.card_katana_arc_deg)
	var hit := 0
	for foe in _foes():
		var to := foe.global_position - from
		var d := to.length()
		if d > Tuning.card_katana_reach + 14.0:
			continue
		if d > Tuning.TILE * 0.5 and absf(dir.angle_to(to)) > arc / 2.0:
			continue
		if EnemyCommon.ray_hits_world(game.player, from, foe.global_position):
			continue
		game.cut_fx(foe.global_position)   # M108.1: a cut shows on what it hit, as a shot's spark does
		game.cut_mark_fx(foe, dir, n == 1)   # M108.2: the enemy jolts, a cut mark crosses it
		_cut(foe, dmg, from, dir * Tuning.card_katana_knockback * (1.6 if wide else 1.0), false)
		hit += 1
	if hit > 0 and wide:
		game.blade_stop()   # M108.1: the finisher lands with the blade's tiny hit-stop
	_break_crates(func(at: Vector2) -> bool:
		var to := at - from
		return to.length() <= Tuning.card_katana_reach + 14.0 and (to.length() <= Tuning.TILE * 0.5 or absf(dir.angle_to(to)) <= arc / 2.0))
	cuts += hit
	swings += 1
	last_dir = dir
	blade.ready_in = swing_s() + (Tuning.card_katana_recover if wide else 0.0)
	step = (n + 1) % 3
	shown = n + 1
	_string_left = blade.ready_in + Tuning.card_katana_string_s
	_swing_until = RunState.real_time() + 0.25
	if evolved():
		var gone := cut_shots_in_cone(from, dir, arc)
		if gone > 0:
			evo_sign()
	if game.card.module(id) == self and state >= OVERCLOCKED:
		wave(dir, dmg * Tuning.card_katana_wave_mult)
	game.slash_fx(from, dir, wide, n == 1, game.card.module(id) == self and state >= OVERCLOCKED)
	return hit


func _foes() -> Array[Node2D]:
	var out: Array[Node2D] = []
	for e in game.get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node2D
		if EnemyCommon.targetable(n) and not n.has_meta(&"card_ally"):
			out.append(n)
	return out


## The blade hurts `foe`. True if it died of it.
func _cut(foe: Node2D, dmg: float, from: Vector2, push: Vector2, through: bool) -> bool:
	var h := Component.find(foe, Health) as Health
	if h == null or h.dead:
		return false
	var info := DamageInfo.make(dmg, &"projectile", &"player", from, &"card:katana")
	info.pierces = through
	h.take(info)
	if h.dead:
		kills += 1
		return true
	var mover := Component.find(foe, Mover) as Mover
	if mover != null and push != Vector2.ZERO and foe.get(&"card_boss") != true:
		mover.knockback(push)
		# M108.2 (owner: "backing on hit a bit"): the impulse alone is eaten by the enemy's own walk.
		var far := Tuning.card_katana_shove * push.length() / maxf(1.0, Tuning.card_katana_knockback)
		_shoved[foe] = [push.normalized(), far, Tuning.card_katana_shove_s]
	return false


## The cut enemies slide back (a wall ahead stops one). Runs with the module's tick.
func _tick_shoves(delta: float) -> void:
	for foe: Variant in _shoved.keys():   # untyped: an enemy can be freed (killed) meanwhile
		if not is_instance_valid(foe) or not (foe is Node2D):
			_shoved.erase(foe)
			continue
		var row: Array = _shoved[foe]
		var dt := minf(delta, float(row[2]))
		var step: Vector2 = (row[0] as Vector2) * float(row[1]) / maxf(0.02, Tuning.card_katana_shove_s) * dt
		var at: Vector2 = (foe as Node2D).global_position
		if not EnemyCommon.ray_hits_world(foe, at, at + step + (row[0] as Vector2) * Tuning.TILE * 0.4):
			(foe as Node2D).global_position = at + step
		row[2] = float(row[2]) - delta
		if float(row[2]) <= 0.0:
			_shoved.erase(foe)


## M108.1 (owner playtest: "katana does not destroy crate"): the blade breaks the Crates module's
## standing crates where `inside` says it passed (a shot breaks them on its way; a cut had no shot).
func _break_crates(inside: Callable) -> int:
	var crates := game.card.module("crates") if game.card != null else null
	if crates == null or game.terminal.is_open:
		return 0
	var n := 0
	for c: CardCrate in crates.call(&"standing"):
		if inside.call(c.global_position):
			crates.call(&"break_crate", c)
			n += 1
	crates_cut += n
	return n


## Overclocked: the sword wave, a shot of the blade (so the slot's bullet mods ride it).
func wave(dir: Vector2, dmg: float) -> Node:
	var s := game.loadout().shooter()
	if s == null or blade == null:
		return null
	var speed := float(blade.value(&"speed"))
	var fired := s.fire(blade, dir, false, 1.0, 0.0, &"", {&"damage": dmg, &"pierce_left": 99,
			&"lifetime": Tuning.card_katana_wave_range / maxf(1.0, speed), &"knockback": 0.0})
	if fired.is_empty():
		return null
	waves += 1
	_waves.append(fired[0])
	return fired[0]


## Evolved: the enemy shots in the swing's cone are cut. Returns how many.
func cut_shots_in_cone(from: Vector2, dir: Vector2, arc: float) -> int:
	var n := 0
	for p in game.get_tree().get_nodes_in_group(&"enemy_projectile"):
		var shot := p as Node2D
		if shot == null or shot.is_queued_for_deletion() or not shot.has_method(&"despawn"):
			continue
		var to := shot.global_position - from
		if to.length() > Tuning.card_katana_reach + 8.0 or absf(dir.angle_to(to)) > arc / 2.0:
			continue
		game.cut_fx(shot.global_position)
		shot.call(&"despawn")
		n += 1
	shots_cut += n
	return n


func _cut_shots_near(at: Vector2, reach: float) -> int:
	var n := 0
	for p in game.get_tree().get_nodes_in_group(&"enemy_projectile"):
		var shot := p as Node2D
		if shot == null or shot.is_queued_for_deletion() or not shot.has_method(&"despawn"):
			continue
		if shot.global_position.distance_to(at) <= reach:
			game.cut_fx(shot.global_position)
			shot.call(&"despawn")
			n += 1
	shots_cut += n
	return n


func _tele_count() -> int:
	var t := game.card.module("teleport")
	return int(t.get(&"used")) if t != null else 0


func tick(delta: float) -> void:
	_tick_shoves(delta)
	if blade == null or not is_instance_valid(game.player):
		return
	var body := game.player
	# 1.0: the lethal dash, and Teleport's blink.
	var mover := Component.find(body, Mover) as Mover
	var dashing := mover != null and mover.is_dashing()
	var at: Vector2 = body.global_position
	if state >= ONE:
		if dashing:
			if not _was_dashing:
				_dash_hit = {}
				_dash_prev = at
			dash_cut(_dash_prev, at)
			_dash_prev = at
		var used := _tele_count()
		if used > _tele_used:
			var t := game.card.module("teleport")
			_dash_hit = {}
			dash_cut(t.get(&"last_from"), t.get(&"last_to"))
		_tele_used = used
	_was_dashing = dashing
	# Evolved: a wave cuts the enemy shots it meets.
	if not _waves.is_empty():
		var live: Array[Node] = []
		for w in _waves:
			if is_instance_valid(w) and not w.is_queued_for_deletion():
				live.append(w)
				if evolved() and w is Node2D and w.is_inside_tree():
					_cut_shots_near((w as Node2D).global_position, Tuning.card_katana_cut_reach)
		_waves = live


## The lethal dash from `a` to `b` (world px): every enemy near the path it has not cut yet takes
## the blade's damage times Tuning.card_katana_dash_mult. Returns the enemies cut.
func dash_cut(a: Vector2, b: Vector2) -> int:
	if blade == null:
		return 0
	var n := 0
	var killed := false
	var dmg := float(blade.value(&"damage")) * Tuning.card_katana_dash_mult
	for foe in _foes():
		if _dash_hit.has(foe):
			continue
		var p := foe.global_position
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) > Tuning.card_katana_dash_half:
			continue
		_dash_hit[foe] = true
		n += 1
		game.cut_fx(p)
		if _cut(foe, dmg, a, Vector2.ZERO, true):
			killed = true
	_break_crates(func(at: Vector2) -> bool:
		return at.distance_to(Geometry2D.get_closest_point_to_segment(at, a, b)) <= Tuning.card_katana_dash_half)
	dash_cuts += n
	if killed:
		game.blade_stop()
	return n


## ONE CUT (Parry calls it on a parry): the player lands behind `foe` and the blade strikes it
## (Tuning.card_onecut_mult, a critical). Never a teleport onto a boss: the strike lands only when
## the boss is within Tuning.card_onecut_boss_reach. Overclocked: the wave too. False: no strike.
func shadow_strike(foe: Node2D) -> bool:
	if blade == null or not is_instance_valid(game.player) or not EnemyCommon.targetable(foe):
		return false
	var body := game.player
	var from: Vector2 = body.global_position
	var to := foe.global_position - from
	var dir := to.normalized() if to != Vector2.ZERO else last_dir
	if foe.get(&"card_boss") == true:
		if to.length() > Tuning.card_onecut_boss_reach:
			return false
	else:
		var land := _behind(foe, dir)
		var mover := Component.find(body, Mover) as Mover
		if mover != null and mover.is_dashing():
			mover.stop()
		body.global_position = land
		var health := Component.find(body, Health) as Health
		if health != null:
			health.grant_invulnerability(Tuning.card_onecut_iframes)
		game.strike_fx(from, land)
		dir = (foe.global_position - land).normalized() if foe.global_position != land else -dir
	strikes += 1
	var dmg := float(blade.value(&"damage")) * Tuning.card_onecut_mult
	_cut(foe, dmg, body.global_position, dir * Tuning.card_katana_knockback, true)
	game.cut_fx(foe.global_position, true)
	if state >= OVERCLOCKED:
		wave(dir, dmg * Tuning.card_katana_wave_mult)
	last_dir = dir
	_swing_until = RunState.real_time() + 0.25
	game.blade_stop()
	return true


## Where the player stands behind `foe` (seen along `dir`): Tuning.card_onecut_behind past it, nearer
## while the body would stand in a wall (8 px steps); the foe's own place at worst.
func _behind(foe: Node2D, dir: Vector2) -> Vector2:
	var body := game.player
	var shape: Shape2D = null
	for c in body.get_children():
		if c is CollisionShape2D and (c as CollisionShape2D).shape != null:
			shape = (c as CollisionShape2D).shape
			break
	var d := Tuning.card_onecut_behind
	if shape == null:
		return foe.global_position + dir * d
	var space := body.get_world_2d().direct_space_state
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = shape
	q.collision_mask = Tuning.LAYER_WORLD
	q.exclude = [body.get_rid()]
	while d > -Tuning.card_onecut_behind:
		q.transform = Transform2D(0.0, foe.global_position + dir * d)
		if space.intersect_shape(q, 1).is_empty() and not EnemyCommon.ray_hits_world(body, foe.global_position, foe.global_position + dir * d):
			return foe.global_position + dir * d
		d -= 8.0
	return body.global_position


## The dash's share ready (0..1), for the widget's DASH lamp.
func _dash_ready() -> float:
	if not is_instance_valid(game.player):
		return 0.0
	var owner := game.card.dash_owner()
	if owner != null and owner.has_method(&"ready"):
		return clampf(float(owner.call(&"ready")), 0.0, 1.0)
	var dasher := Component.find(game.player, Dasher) as Dasher
	return 1.0 if dasher == null or dasher.is_ready() else 0.0


func widget_state() -> Dictionary:
	# The string's cells: the cuts made of the string running now (0: at rest).
	return {"step": shown, "swing": RunState.real_time() < _swing_until,
		"dash": _dash_ready(), "held": in_hand(), "rank": blade.rank if blade != null else 1}
