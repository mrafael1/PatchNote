extends CardModule
## KATANA (FORGE, M108; owner 2026-12-09, the v21 mockup; M108.3, owner 2026-12-10: "gameplay
## should be around dash / slash, not just spamming slash ... a strong slash"): a blade takes a
## weapon slot. Slotting it stores the gun in hand inside the module and puts the blade (the weapon
## `katana`, CardGuns.BLADE) in its place; an eject gives that gun back. The blade is a Weapon like
## a gun (its rank, its card, Level-up ranks it, Evolve evolves it) but it has no magazine and never
## fires: with the blade in hand, fire is ONE strong slash toward the cursor: the player lunges
## (Tuning.card_katana_lunge, stopping short of the nearest enemy ahead; a wall stops it; no
## invulnerability, not the dash) and every enemy in the cone (card_katana_arc_deg) within
## card_katana_reach of the lunge is cut. Then the edge recovers (the blade's cooldown): the card's
## tray and the widget show it.
## States: PROTOTYPE the slash; 1.0 (M108.9, owner 2026-12-10: "increase dash range & cooldown
## reset on kill is a bit much for one module. V1 => dash reset on kill"): a kill by the blade
## (slash, wave, ONE CUT's strike) brings the dash back at once (the blink's and the hook's
## cooldowns too); the dash itself is the classic one and cuts nothing; OVERCLOCKED the SWORD WAVE:
## the slash throws a crescent toward the cursor (Tuning.card_katana_wave_mult of the slash,
## card_katana_wave_range, through enemies; the gun's bullet mods ride it).
## EVOLVED (Evolve overclocked right above it): slashes and waves cut enemy shots.
## Meets: Auto-fire slashes at its target when it is within the lunge and the reach; Quick-draw's
## boost multiplies a cut; Fusion refuses the blade (CardGuns.can_fuse / infusable); Infinite ammo
## and Time-reload do nothing for it; a gun taken from the floor never takes the blade's slot
## (CardGame.hand_gun).
## ONE CUT (with Parry, card-wide): Parry calls shadow_strike() on a parry: the player dashes
## through the attacker to its back, then the strike lands.
## M129 SPIN CYCLE (with Grapple, card-wide): the hook that bites an enemy while the blade is in
## hand swings the player round it (spin_cycle: Tuning.card_spin_s, closing in to card_spin_radius;
## a wall stops the swing where it is) instead of pulling it, then a 360 cut hits every enemy within
## card_spin_reach of the hooked one (the slash's damage x card_spin_mult).
## M129 BLADE DANCE (legendary, with Parry and Slow motion, card-wide; extends ONE CUT): while Slow
## motion's slow runs, a parry queues a strike on its attacker instead of ONE CUT's dash
## (dance_queue, card_dance_max at most; a violet ring flashes on each); when the slow ends they all land in a chain,
## Tuning.card_dance_gap apart, each the blade's damage x card_dance_mult. Not slowed: ONE CUT as before.
## M132.5 (owner 2026-12-15): the chain TELEPORTS the player to each queued attacker in turn (behind
## it, a floor spot), cuts it, and ends at the last one; nothing hurts the player meanwhile; a dead
## one is skipped. DanceFx draws the sword path, the afterimages and the last cut's X.
## Draws no RNG. The slash runs from CardGame's tick (blade_tick), jammed or not: a jammed Katana
## is a plain blade (the slash only).

var blade: Weapon            ## the blade in the weapon slot (null: not slotted)
var stored: Weapon           ## the gun it took the place of (back on eject; null: none)
var swings := 0              ## slashes made
var lunges := 0              ## ...that moved the player
var cuts := 0                ## enemies a slash cut
var _shoved := {}             ## M108.2: enemy -> [direction, px left, seconds left]: a cut's slide back
var crates_cut := 0           ## M108.1: crates the blade broke
var dash_refreshes := 0      ## 1.0: dashes a blade kill brought back
var waves := 0
var shots_cut := 0           ## evolved: enemy shots cut
var strikes := 0             ## ONE CUT: strikes landed
var strike_dashes := 0       ## ONE CUT: dashes to an attacker's back
var kills := 0               ## enemies the blade killed (slash, wave, strike)
var resets := 0              ## M108.4: recoveries a dash cleared
var kill_slows := 0          ## M108.4: kill slow-motions started
var _slow_until := -1.0      ## real seconds the kill's slow-motion ends (-1: none)
var _tele_used := -1         ## Teleport's blinks and Grapple's throws seen (a new one clears the recovery)
var _hook_used := -1
const KILL_SLOW := &"card_katana_slow"
var held := false            ## a test or a tool holds fire; play reads the player's input
var last_dir := Vector2.RIGHT
var _waves: Array[Node] = []
var _wave_marks: Array = []  ## M108.9: beside _waves: [where, which way] each wave was last seen (its fade is drawn there)
var wave_fades := 0          ## M108.9: waves that thinned out at their end
var _wave_hit := {}          ## M108.5: wave -> {enemy: true}: what its stroke cut already
var wave_cuts := 0           ## M108.5: enemies a wave's stroke cut off its centre line
var _swing_until := -1.0     ## real seconds the widget shows the slash until
var _fresh_until := -1.0     ## real seconds the widget shows the dash's refresh until
var _strike: Node2D          ## ONE CUT: the attacker the dash under way ends behind
var _strike_left := 0.0      ## ...seconds of that dash left
const _HALF_TICK := 0.5 / 60.0   ## a forced move of n ticks is asked for n ticks less this (float error never adds a tick)
var _lunging := false        ## a slash's lunge is under way
var _dasher: Dasher          ## the player's dash, listened to while slotted
var spins := 0               ## M129 SPIN CYCLE: swings round a hooked enemy
var spin_cuts := 0           ## ...enemies their 360 cut hit
var _spin_at := Vector2.INF  ## ...the swing's centre (INF: none under way)
var _spin_foe: Node2D        ## ...the hooked enemy
var _spin_a0 := 0.0          ## ...the swing's start angle and radius
var _spin_r0 := 0.0
var _spin_t := 0.0           ## ...seconds into it
var _dance: Array[Node2D] = []   ## M129 BLADE DANCE: the attackers whose strikes wait for the slow's end
var _dance_left := 0.0       ## ...seconds to the next strike of the chain (the chain runs while > 0 or a strike waits)
var _dancing := false        ## ...the chain is landing
var danced := 0              ## ...strikes queued
var dance_hits := 0          ## ...strikes landed
var dance_skips := 0         ## M132.5: ...queued attackers dead or gone before their turn
var dance_blinks := 0        ## M132.5: ...blinks to an attacker
var dance_path: Array[Vector2] = []   ## M132.5: ...where each strike was cut from (tests)
var _dance_fx: DanceFx       ## M132.5: ...the chain's look (the sword path, the afterimages)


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
	blade.card_hold = true   # Loadout.try_fire never fires it: it slashes (blade_tick)
	_dasher = Component.find(game.player, Dasher) as Dasher
	if _dasher != null and not _dasher.dashed.is_connected(_on_dashed):
		_dasher.dashed.connect(_on_dashed)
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
	_waves = []
	_wave_marks = []
	_wave_hit = {}
	_strike = null
	_strike_left = 0.0
	_dance = []
	_end_dance()
	_end_kill_slow()
	if is_instance_valid(_dasher) and _dasher.dashed.is_connected(_on_dashed):
		_dasher.dashed.disconnect(_on_dashed)
	_dasher = null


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


## Seconds the edge recovers after a slash: the blade's own cooldown (the card's fire-rate boosts
## are in it), shorter by Tuning.card_katana_rank_speed a rank.
func swing_s() -> float:
	if blade == null:
		return 1.0
	return float(blade.value(&"cooldown")) / (1.0 + Tuning.card_katana_rank_speed * maxi(0, blade.rank - 1))


## A slash's damage: the blade's, times Quick-draw's boost.
func cut_damage() -> float:
	if blade == null:
		return 0.0
	var d := float(blade.value(&"damage"))
	var qd := game.card.module("quick_draw")
	if qd != null and bool(qd.call(&"boosting")):
		d *= float(qd.call(&"mult"))
	return d


## 0..1: how far the edge has recovered (1: a slash is ready).
func edge() -> float:
	if blade == null:
		return 0.0
	return clampf(1.0 - blade.ready_in / maxf(0.01, swing_s()), 0.0, 1.0)


## This module acts (slotted and not jammed): a jammed Katana is the plain slash.
func _live() -> bool:
	return game.card != null and game.card.module(id) == self


## The slash: called by CardGame every physics tick of play and of the armory (jammed or not).
func blade_tick(_delta: float) -> void:
	if blade == null or not is_instance_valid(game.player):
		return
	if _lunging:
		# The lunge ended: the player stops there (the mover leaves a dash at walking speed).
		var mv := Component.find(game.player, Mover) as Mover
		if mv == null or not mv.is_dashing():
			_lunging = false
			if game.player is CharacterBody2D:
				(game.player as CharacterBody2D).velocity = Vector2.ZERO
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
		# Auto-fire slashes at its target when the lunge and the reach get there.
		want = false
		var t: Variant = auto.get(&"target")
		if t is Node2D and is_instance_valid(t) and (t as Node2D).global_position.distance_to(body.global_position) <= Tuning.card_katana_reach + Tuning.card_katana_lunge:
			want = true
			aim = ((t as Node2D).global_position - body.global_position).normalized()
	if want and aim != Vector2.ZERO:
		swing(aim.normalized())


## `seconds` as a whole number of physics ticks (a forced move lasts whole ticks: its length is exact).
func _whole_ticks(seconds: float) -> float:
	var tps := 60.0
	return maxf(1.0, ceilf(seconds * tps - 0.001)) / tps


## How far the slash's lunge goes from `from` along `dir`: Tuning.card_katana_lunge, less when an
## enemy stands ahead in the cone (the player stops card_katana_lunge_gap short of the nearest: the
## blade reaches it, its body does not touch). 0 while a dash or a pull moves the player.
func lunge_len(from: Vector2, dir: Vector2) -> float:
	var mover := Component.find(game.player, Mover) as Mover
	if mover == null or mover.is_dashing():
		return 0.0
	var far := Tuning.card_katana_lunge
	var half := deg_to_rad(Tuning.card_katana_arc_deg) / 2.0
	for foe in _foes():
		var to := foe.global_position - from
		if to.length() > Tuning.card_katana_reach + Tuning.card_katana_lunge or absf(dir.angle_to(to)) > half:
			continue
		far = minf(far, maxf(0.0, to.dot(dir) - Tuning.card_katana_lunge_gap))
	return far


## One slash toward `dir`: the lunge, then every enemy in the cone within the reach of it is cut.
## Returns the enemies it cut.
func swing(dir: Vector2, lunge := true) -> int:
	if blade == null or not is_instance_valid(game.player):
		return 0
	var body := game.player
	var dmg := cut_damage()
	var from: Vector2 = body.global_position
	var far := lunge_len(from, dir) if lunge else 0.0   # M154: QUANTIZE's beat cuts in place
	var reach := Tuning.card_katana_reach + far
	var arc := deg_to_rad(Tuning.card_katana_arc_deg)
	if far >= 4.0:
		# The lunge: a short forced move (the body's own slide stops it at a wall). Not the dash:
		# no invulnerability, no cooldown, no `dashed`.
		var mover := Component.find(body, Mover) as Mover
		var t := _whole_ticks(Tuning.card_katana_lunge_s)
		mover.dash(dir * far / t, t - _HALF_TICK)
		_lunging = true
		lunges += 1
	var hit := 0
	var killed := false
	for foe in _foes():
		# M113.2 (owner 2026-12-10: "looks like it should hit but doesn't, especially bosses"): the
		# blade cuts the body, not its centre: reach and cone are measured to the body's nearest
		# point (a boss is up to 240 px wide). Point blank still reads the centre.
		var near := body_point(foe, from)
		var to := near - from
		var d := to.length()
		if d > reach + 14.0:
			continue
		if foe.global_position.distance_to(from) > Tuning.TILE * 0.5 and not in_cone(foe, from, near, dir, arc / 2.0):
			continue
		if EnemyCommon.ray_hits_world(body, from, near):
			continue
		game.cut_fx(foe.global_position)   # M108.1: a cut shows on what it hit, as a shot's spark does
		game.cut_mark_fx(foe, dir, dir.x < 0.0)   # M108.2: the enemy jolts, a cut mark crosses it
		var foe_at := foe.global_position
		if _cut(foe, dmg, from, dir * Tuning.card_katana_knockback, false):
			killed = true
			game.cut_kill_fx(foe_at, dir)
		hit += 1
	if hit > 0:
		# M108.4 (owner: "small freeze on impact"): a slash that hits freezes a few frames, one that
		# kills a few more; the camera shakes along the cut.
		game.blade_stop(Tuning.card_katana_kill_stop if killed else Tuning.card_katana_hit_stop)
		game.blade_shake_start(dir, Tuning.card_katana_shake * (1.5 if killed else 1.0))
	if killed:
		_start_kill_slow()
	_break_crates(func(at: Vector2) -> bool:
		var to := at - from
		return to.length() <= reach + 14.0 and (to.length() <= Tuning.TILE * 0.5 or absf(dir.angle_to(to)) <= arc / 2.0))
	cuts += hit
	swings += 1
	last_dir = dir
	blade.ready_in = swing_s()
	_swing_until = RunState.real_time() + 0.25
	if evolved():
		var gone := cut_shots_in_cone(from, dir, arc, reach)
		if gone > 0:
			evo_sign()
	var hot := _live() and state >= OVERCLOCKED
	if hot:
		wave(dir, dmg * Tuning.card_katana_wave_mult)
	game.slash_fx(from + dir * far, dir, dir.x < 0.0, hot, far)
	return hit


## M113.2: the point of `foe`'s body (its CollisionShape2D: a rectangle or a circle) nearest to
## `from`, world px; its centre when it has no such shape.
static func body_point(foe: Node2D, from: Vector2) -> Vector2:
	var cs := foe.get_node_or_null(^"CollisionShape2D") as CollisionShape2D
	if cs == null or cs.shape == null:
		return foe.global_position
	var xf := cs.global_transform
	var local := xf.affine_inverse() * from
	if cs.shape is RectangleShape2D:
		var h := (cs.shape as RectangleShape2D).size / 2.0
		return xf * local.clamp(-h, h)
	if cs.shape is CircleShape2D:
		var r := (cs.shape as CircleShape2D).radius
		return xf * (local.limit_length(r))
	return foe.global_position


## M113.2: `foe`'s body lies in the cone (apex `from`, axis `dir`, `half` radians each side): its
## centre, its nearest point `near`, or the circle inside its box.
static func in_cone(foe: Node2D, from: Vector2, near: Vector2, dir: Vector2, half: float) -> bool:
	var c := foe.global_position - from
	if absf(dir.angle_to(c)) <= half or (near != from and absf(dir.angle_to(near - from)) <= half):
		return true
	var r := body_inner(foe)
	return r > 0.0 and c.length() > 0.0 and absf(dir.angle_to(c)) - asin(minf(1.0, r / c.length())) <= half


## M113.2: the radius of the circle inside `foe`'s body (world px; 0 without a shape).
static func body_inner(foe: Node2D) -> float:
	var cs := foe.get_node_or_null(^"CollisionShape2D") as CollisionShape2D
	if cs == null or cs.shape == null:
		return 0.0
	var sc := cs.global_transform.get_scale().abs()
	if cs.shape is RectangleShape2D:
		var h := (cs.shape as RectangleShape2D).size / 2.0 * sc
		return minf(h.x, h.y)
	if cs.shape is CircleShape2D:
		return (cs.shape as CircleShape2D).radius * minf(sc.x, sc.y)
	return 0.0


## M113.2: how far `foe`'s body reaches from its centre at most (world px; 0 without a shape).
static func body_extent(foe: Node2D) -> float:
	var cs := foe.get_node_or_null(^"CollisionShape2D") as CollisionShape2D
	if cs == null or cs.shape == null:
		return 0.0
	var sc := cs.global_transform.get_scale().abs()
	if cs.shape is RectangleShape2D:
		return ((cs.shape as RectangleShape2D).size / 2.0 * sc).length()
	if cs.shape is CircleShape2D:
		return (cs.shape as CircleShape2D).radius * maxf(sc.x, sc.y)
	return 0.0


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
	_wave_marks.append([game.player.global_position, dir])
	return fired[0]


## M108.5 (owner: "OC slash should be the full size of slash"): the wave is the slash's whole
## stroke flying off, centred on its shot as the slash is on the player. The shot itself is a ray
## along the centre line; here the stroke cuts what the drawing covers: every enemy in the band
## (the reach, Tuning.card_katana_wave_band of it deep) across the slash's cone ahead of the shot,
## once per wave, at the shot's damage. An enemy the stroke cut is skipped by the shot's own ray.
## Evolved: the enemy shots inside the stroke's cone are cut.
func _wave_sweep(w: Node2D) -> void:
	var vel: Variant = w.get(&"velocity")
	if not (vel is Vector2) or (vel as Vector2) == Vector2.ZERO:
		return
	var dir := (vel as Vector2).normalized()
	var at := w.global_position
	var r := Tuning.card_katana_reach
	var half := deg_to_rad(Tuning.card_katana_arc_deg) / 2.0
	var seen: Dictionary = _wave_hit.get_or_add(w, {})
	for foe in _foes():
		if seen.has(foe):
			continue
		var near := body_point(foe, at)   # M113.2: the body's nearest point, as the slash
		var to := near - at
		var d := to.length()
		var back := foe.global_position.distance_to(at) + body_extent(foe)
		if d > r + 10.0 or back < r * (1.0 - Tuning.card_katana_wave_band) - 10.0 or not in_cone(foe, at, near, dir, half):
			continue
		if EnemyCommon.ray_hits_world(game.player, at, near):
			continue
		seen[foe] = true
		if foe is CollisionObject2D and w.get(&"_pierced") is Array:
			(w.get(&"_pierced") as Array).append((foe as CollisionObject2D).get_rid())
		wave_cuts += 1
		EventBus.projectile_hit.emit(w, foe, foe.global_position)
		_cut(foe, float(w.get(&"damage")), at, Vector2.ZERO, true)
	if evolved():
		cut_shots_in_cone(at, dir, half * 2.0, r)


## Evolved: the enemy shots in the swing's cone are cut. Returns how many.
func cut_shots_in_cone(from: Vector2, dir: Vector2, arc: float, reach := Tuning.card_katana_reach) -> int:
	var n := 0
	for p in game.get_tree().get_nodes_in_group(&"enemy_projectile"):
		var shot := p as Node2D
		if shot == null or shot.is_queued_for_deletion() or not shot.has_method(&"despawn"):
			continue
		var to := shot.global_position - from
		if to.length() > reach + 8.0 or absf(dir.angle_to(to)) > arc / 2.0:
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


# --- M108.4: the dash resets the slash, the kill's slow-motion -------------------------------------

## A dash began (the classic one, a blink, a hook): the edge is ready again at once, so slash,
## dash, slash chains (owner 2026-12-10: "dashing reset auto, so you can attack dash attack").
func reset_edge() -> void:
	if blade == null or blade.ready_in <= 0.0:
		return
	blade.ready_in = 0.0
	resets += 1


## A blink or a hook's throw since the last tick clears the recovery as the classic dash does.
func _watch_moves() -> void:
	var tele := game.card.module("teleport")
	var t := int(tele.get(&"used")) if tele != null else -1
	var hook := game.card.module("grapple")
	var h := int(hook.get(&"throws")) if hook != null else -1
	if (_tele_used >= 0 and t > _tele_used) or (_hook_used >= 0 and h > _hook_used):
		reset_edge()
	_tele_used = t
	_hook_used = h


## FOCUS (M108.7, owner 2026-12-10: a named secret combo, Katana + Anticipation or Katana + Slow
## motion): with Slow motion or Anticipation on the card (any state, anywhere), a slash that kills slows
## the world (the player too: a beat, not an advantage) for Tuning.card_katana_kill_slow real
## seconds after its hit-stop; a new kill starts it again. 0: off. It is no flash: reduce_flashing
## keeps it.
func kill_slow_on() -> bool:
	return Tuning.card_katana_kill_slow > 0.0 and game.card != null and game.card.has_combo(CardCombos.FOCUS)


func _start_kill_slow() -> void:
	if not kill_slow_on():
		return
	kill_slows += 1
	game.combo_fired(CardCombos.FOCUS, id)
	var stop := 0.0 if SaveGame.reduce_flashing() else Tuning.card_katana_kill_stop / 60.0
	_slow_until = RunState.real_time() + stop + Tuning.card_katana_kill_slow
	RunState.set_time_factor(KILL_SLOW, Tuning.card_katana_kill_slow_factor)


func _end_kill_slow() -> void:
	if _slow_until >= 0.0:
		_slow_until = -1.0
		RunState.clear_time_factor(KILL_SLOW)


# --- the dash --------------------------------------------------------------------------------------

## The classic dash just began (Dasher.dashed): the slash is ready again. (M108.3's long dash at
## 1.0 is gone, M108.9: 1.0 is the kill's dash reset only.)
func _on_dashed() -> void:
	reset_edge()


## A kill (GameCard.each): at 1.0 one by the blade (its cut, its wave) brings the dash back.
func on_kill(_enemy: Node, info: DamageInfo) -> void:
	if info == null or blade == null:
		return
	var src := String(info.source_patch)
	if src == "weapon:%s" % blade.id():
		kills += 1   # the wave's (a cut counts its own in _cut)
	elif src != "card:katana":
		return
	if state >= ONE:
		refresh_dash()


## The dash (or what owns its key: the blink, the hook) is ready again.
func refresh_dash() -> void:
	if not is_instance_valid(game.player):
		return
	dash_refreshes += 1
	_fresh_until = RunState.real_time() + 0.4
	var dasher := Component.find(game.player, Dasher) as Dasher
	var was_cooling := dasher != null and not dasher.is_ready()
	if dasher != null:
		dasher.set(&"_cooldown_left", 0.0)
	var tele := game.card.module("teleport")
	if tele != null:
		tele.set(&"cooldown", 0.0)
		tele.set(&"charges", int(tele.call(&"max_charges")))
	var hook := game.card.module("grapple")
	if hook != null:
		hook.set(&"cooldown", 0.0)
	var kit := game.player.get_node_or_null(^"Kit") as KitActor
	if kit != null and was_cooling:
		kit.flash_ring(tag)   # the ring under the feet opens once: the dash is back


func tick(delta: float) -> void:
	_tick_shoves(delta)
	_tick_spin(delta)
	_tick_dance(delta)
	if _slow_until >= 0.0 and RunState.real_time() >= _slow_until:
		_end_kill_slow()
	if blade == null or not is_instance_valid(game.player):
		return
	_watch_moves()
	# ONE CUT: the dash to the attacker's back ends, the strike lands.
	if _strike_left > 0.0:
		_strike_left -= delta
		if _strike_left <= 0.0:
			_land_strike()
	# Evolved: a wave cuts the enemy shots it meets.
	if not _waves.is_empty():
		var live: Array[Node] = []
		var marks: Array = []
		for i in _waves.size():
			var w := _waves[i]
			if is_instance_valid(w) and not w.is_queued_for_deletion():
				live.append(w)
				var mark: Array = _wave_marks[i]
				if w is Node2D and w.is_inside_tree():
					var vel: Variant = w.get(&"velocity")
					mark = [(w as Node2D).global_position, (vel as Vector2).normalized() if vel is Vector2 and vel != Vector2.ZERO else mark[1]]
					_wave_sweep(w as Node2D)
				marks.append(mark)
			else:
				_wave_hit.erase(w)
				# M108.9 (owner: the wave "disappears"): it ended (its range, a wall): it thins out there.
				wave_fades += 1
				game.wave_fade_fx(_wave_marks[i][0], _wave_marks[i][1])
		_waves = live
		_wave_marks = marks


# --- ONE CUT --------------------------------------------------------------------------------------

## ONE CUT (Parry calls it on a parry; M108.3, owner 2026-12-10: "instead of teleporting behind,
## you activate your dash automatically to enemy's back"): the player dashes through `foe` to its
## back (Tuning.card_onecut_dash_s, nothing hurts meanwhile, the dash's cooldown untouched), then
## the blade strikes it (Tuning.card_onecut_mult, a critical). Never a dash through a boss: the
## strike lands at once, and only when the boss is within Tuning.card_onecut_boss_reach.
## Overclocked: the wave too. False: no strike (a wall between, no room behind).
func shadow_strike(foe: Node2D) -> bool:
	if blade == null or not is_instance_valid(game.player) or not EnemyCommon.targetable(foe) or _strike_left > 0.0:
		return false
	var body := game.player
	var from: Vector2 = body.global_position
	var to := foe.global_position - from
	var dir := to.normalized() if to != Vector2.ZERO else last_dir
	if foe.get(&"card_boss") == true:
		if to.length() > Tuning.card_onecut_boss_reach:
			return false
		_strike = foe
		_land_strike()
		return true
	if EnemyCommon.ray_hits_world(body, from, foe.global_position):
		return false
	var land := _behind(foe, dir)
	if land.distance_to(from) < 4.0:
		return false
	var mover := Component.find(body, Mover) as Mover
	if mover == null:
		return false
	var t := _whole_ticks(Tuning.card_onecut_dash_s)
	_lunging = false
	mover.stop()
	mover.dash((land - from) / t, t - _HALF_TICK)
	var health := Component.find(body, Health) as Health
	if health != null:
		health.grant_invulnerability(t + Tuning.card_onecut_iframes)
	game.strike_fx(from, land)
	_strike = foe
	_strike_left = t
	strike_dashes += 1
	return true


## The strike itself, where the player stands now (behind the attacker after the dash).
func _land_strike() -> void:
	_strike_left = 0.0
	var foe := _strike
	_strike = null
	if blade == null or not is_instance_valid(game.player) or not is_instance_valid(foe) or not EnemyCommon.targetable(foe):
		return
	var at: Vector2 = game.player.global_position
	var dir := (foe.global_position - at).normalized() if foe.global_position != at else -last_dir
	strikes += 1
	var dmg := float(blade.value(&"damage")) * Tuning.card_onecut_mult
	_cut(foe, dmg, at, dir * Tuning.card_katana_knockback, true)
	game.cut_fx(foe.global_position, true)
	var hot := _live() and state >= OVERCLOCKED
	if hot:
		wave(dir, dmg * Tuning.card_katana_wave_mult)
	last_dir = dir
	_swing_until = RunState.real_time() + 0.25
	game.slash_fx(at, dir, dir.x < 0.0, hot)
	game.blade_stop()


## Where the player stands behind `foe` (seen along `dir`): Tuning.card_onecut_behind past it, nearer
## while the body would stand in a wall (8 px steps); the foe's own place at worst.
## M132.5: `far` how far behind (BLADE DANCE: more past a boss's body).
func _behind(foe: Node2D, dir: Vector2, far := Tuning.card_onecut_behind) -> Vector2:
	var body := game.player
	var shape: Shape2D = null
	for c in body.get_children():
		if c is CollisionShape2D and (c as CollisionShape2D).shape != null:
			shape = (c as CollisionShape2D).shape
			break
	var d := far
	if shape == null:
		return foe.global_position + dir * d
	var space := body.get_world_2d().direct_space_state
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = shape
	q.collision_mask = Tuning.LAYER_WORLD
	q.exclude = [body.get_rid()]
	while d > -far:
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
	# The edge: 0..1 recovered (1: a slash is ready); the dash's lamp; `fresh`: a kill just brought it back.
	return {"edge": edge(), "swing": RunState.real_time() < _swing_until, "dash": _dash_ready(),
		"fresh": RunState.real_time() < _fresh_until, "held": in_hand(), "rank": blade.rank if blade != null else 1}


# --- M129 SPIN CYCLE ----------------------------------------------------------------------------------

## The hook bit `foe` with the blade in hand (Grapple.spin asks): the player swings round it, then
## the 360 cut. False (the hook pulls as usual): no blade in hand, no player, a swing under way.
func spin_cycle(foe: Node2D) -> bool:
	if not in_hand() or not is_instance_valid(game.player) or not is_instance_valid(foe) or _spin_at != Vector2.INF:
		return false
	var body := game.player
	var at := foe.global_position
	var off: Vector2 = body.global_position - at
	_spin_at = at
	_spin_foe = foe
	_spin_a0 = off.angle() if off != Vector2.ZERO else PI
	_spin_r0 = maxf(off.length(), Tuning.card_spin_radius)
	_spin_t = 0.0
	spins += 1
	var mover := Component.find(body, Mover) as Mover
	if mover != null:
		mover.stop()
	_lunging = false
	var health := Component.find(body, Health) as Health
	if health != null:
		health.grant_invulnerability(Tuning.card_spin_s + 0.2)
	return true


## A swing is under way.
func spinning() -> bool:
	return _spin_at != Vector2.INF


## Where the swing has the player `u` (0..1) of the way: a full turn round the centre, the radius
## closing from where the hook bit to Tuning.card_spin_radius.
func spin_point(u: float) -> Vector2:
	var e := 1.0 - (1.0 - u) * (1.0 - u)
	var r := lerpf(_spin_r0, Tuning.card_spin_radius, e)
	var a := _spin_a0 + TAU * e
	return _spin_at + Vector2(cos(a), sin(a)) * r


func _tick_spin(delta: float) -> void:
	if _spin_at == Vector2.INF:
		return
	if not is_instance_valid(game.player):
		_spin_at = Vector2.INF
		return
	_spin_t += delta
	var u := clampf(_spin_t / maxf(Tuning.card_spin_s, 0.02), 0.0, 1.0)
	var body := game.player
	var to := spin_point(u)
	if EnemyCommon.ray_hits_world(body, body.global_position, to):
		u = 1.0   # a wall: the swing ends where it is
	else:
		body.global_position = to
		if body is CharacterBody2D:
			(body as CharacterBody2D).velocity = Vector2.ZERO
	if u >= 1.0:
		_spin_cut()


## The swing's end: every enemy within Tuning.card_spin_reach of the hooked one is cut (it too).
func _spin_cut() -> void:
	var centre := _spin_at
	if is_instance_valid(_spin_foe):
		centre = _spin_foe.global_position
	_spin_at = Vector2.INF
	_spin_foe = null
	if blade == null or not is_instance_valid(game.player):
		return
	var me: Vector2 = game.player.global_position
	var dmg := cut_damage() * Tuning.card_spin_mult
	for foe in _foes():
		if foe.global_position.distance_to(centre) > Tuning.card_spin_reach:
			continue
		var away := (foe.global_position - centre).normalized()
		spin_cuts += 1
		game.cut_fx(foe.global_position, true)
		_cut(foe, dmg, me, (away if away != Vector2.ZERO else Vector2.RIGHT) * Tuning.card_katana_knockback, true)
	_break_crates(func(p: Vector2) -> bool: return p.distance_to(centre) <= Tuning.card_spin_reach)
	for d: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
		game.slash_fx(me, d, d.x < 0.0, false)
	_swing_until = RunState.real_time() + 0.25
	game.blade_stop()
	game.combo_fired(CardCombos.SPIN_CYCLE, "grapple")


# --- M129 BLADE DANCE ---------------------------------------------------------------------------------

## BLADE DANCE is on and Slow motion's slow runs now (a parry queues instead of ONE CUT).
func dance_slowing() -> bool:
	if blade == null or game.card == null or not game.card.has_combo(CardCombos.BLADE_DANCE):
		return false
	var slow := game.card.module("slow_motion")
	return slow != null and bool(slow.get(&"active"))


## A parry of `foe` in the slow (Parry asks): its strike waits for the slow's end. False: not
## dancing, the queue is full, `foe` waits already or cannot be cut.
func dance_queue(foe: Node2D) -> bool:
	if not dance_slowing() or not EnemyCommon.targetable(foe) or dance_queued().has(foe) or dance_queued().size() >= Tuning.card_dance_max:
		return false
	_dance.append(foe)
	danced += 1
	if is_instance_valid(game.world) and not SaveGame.reduce_flashing():
		KitFx.ring(game.world, foe.global_position, 8, "violet")
	return true


## The strikes waiting now (tests, the marks).
func dance_queued() -> Array[Node2D]:
	var out: Array[Node2D] = []
	for f: Variant in _dance:
		if is_instance_valid(f):
			out.append(f as Node2D)
	return out


## The chain is under way (tests, the look).
func dancing() -> bool:
	return _dancing


## M132.5 (owner 2026-12-15: "teleport to each parried attacker, a more stylised chain"): when the
## slow ends the chain plays: every Tuning.card_dance_gap seconds the player BLINKS to the next queued
## attacker (the spot behind it seen from where the player stands: ONE CUT's _behind, a floor spot
## clear of walls; none: the strike lands from where the player is) and cuts it (the blade's damage x
## card_dance_mult, once). An attacker dead or gone before its turn is skipped (dance_skips). The
## player stays at the last one (my default: the chain ends where its last cut lands). Nothing hurts
## the player from the chain's start to card_onecut_iframes after its last cut. The look: DanceFx
## (the sword path stop to stop, a violet afterimage where the player stood, the last cut's X), the
## slash's crescent and the blade's hit-stop (RunState's factor; none under reduce_flashing).
func _tick_dance(delta: float) -> void:
	if _dance.is_empty():
		if _dancing:
			_end_dance()
		return
	if not _dancing:
		if dance_slowing():
			return
		_dancing = true   # the slow ended (or the combo broke): the chain plays
		_dance_left = 0.0
		if is_instance_valid(game.player):
			_guard(_dance.size())
			_dance_fx = DanceFx.new()
			_dance_fx.name = "DanceFx"
			if is_instance_valid(game.world):
				game.world.add_child(_dance_fx)
			_dance_fx.begin(game.player.global_position)
	_dance_left -= delta
	if _dance_left > 0.0:
		return
	_dance_left = Tuning.card_dance_gap
	var foe: Node2D = null
	while not _dance.is_empty() and foe == null:
		var v: Variant = _dance.pop_front()   # untyped: a queued attacker can be freed (killed) meanwhile
		if is_instance_valid(v) and not (v as Node).is_queued_for_deletion() and EnemyCommon.targetable(v as Node2D):
			foe = v as Node2D
		else:
			dance_skips += 1
	if foe == null or blade == null or not is_instance_valid(game.player):
		_dance = []
		_end_dance()
		return
	var last := dance_queued().filter(func(n: Node2D) -> bool: return not n.is_queued_for_deletion() and EnemyCommon.targetable(n)).is_empty()
	_dance_strike(foe, last)


## The player is untouchable for the `left` strikes still to come, and a moment after.
func _guard(left: int) -> void:
	var health := Component.find(game.player, Health) as Health
	if health != null:
		health.grant_invulnerability(Tuning.card_dance_gap * (left + 1) + Tuning.card_onecut_iframes)


## One strike of the chain: the blink to `foe`, the cut; `last`: the flourish.
func _dance_strike(foe: Node2D, last: bool) -> void:
	var body := game.player
	var from: Vector2 = body.global_position
	var to := foe.global_position - from
	var dir := to.normalized() if to.length() > 1.0 else last_dir
	var far := Tuning.card_onecut_behind
	if foe.get(&"card_boss") == true:
		far += body_extent(foe)   # never inside a boss's body
	var land := _behind(foe, dir, far)
	var mover := Component.find(body, Mover) as Mover
	if mover != null:
		mover.stop()
	_lunging = false
	var kit := body.get_node_or_null(^"Kit") as KitActor
	if land.distance_to(from) >= 4.0:
		body.global_position = land
		if body is CharacterBody2D:
			(body as CharacterBody2D).velocity = Vector2.ZERO
		dance_blinks += 1
	if is_instance_valid(_dance_fx):
		_dance_fx.blink(kit, from, body.global_position)
	_guard(_dance.size())
	var at: Vector2 = body.global_position
	var cut := (foe.global_position - at).normalized() if foe.global_position.distance_to(at) > 1.0 else dir
	dance_hits += 1
	strikes += 1
	dance_path.append(at)
	var foe_at := foe.global_position
	game.cut_mark_fx(foe, cut, cut.x < 0.0)
	if _cut(foe, float(blade.value(&"damage")) * Tuning.card_dance_mult, at, cut * Tuning.card_katana_knockback, true):
		game.cut_kill_fx(foe_at, cut)
	game.cut_fx(foe_at, true)
	game.slash_fx(at, cut, cut.x < 0.0, false)
	game.sound.play(&"blade_strike", 0.0)
	last_dir = cut
	_swing_until = RunState.real_time() + 0.25
	if last:
		# The flourish: the X over the last one, a longer stop, the camera along the cut.
		if is_instance_valid(_dance_fx):
			_dance_fx.flourish(foe_at, cut)
		if is_instance_valid(game.world) and not SaveGame.reduce_flashing():
			KitFx.ring(game.world, foe_at, 16, "violet")
		game.blade_stop(Tuning.card_katana_kill_stop)
		game.blade_shake_start(cut, Tuning.card_katana_shake * 1.5)
	else:
		game.blade_stop()
	if dance_hits == 1 or last:
		game.combo_fired(CardCombos.BLADE_DANCE, "parry")


## The chain is over: the path fades, the queue is empty.
func _end_dance() -> void:
	_dancing = false
	_dance_left = 0.0
	if is_instance_valid(_dance_fx):
		_dance_fx.finish()
	_dance_fx = null
