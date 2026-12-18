extends Node2D
## A projectile. Not a physics body: each tick it sweeps a ray along its path, which
## gives the exact contact point and wall normal and cannot tunnel through thin walls.
##
## Wall hits bounce while the rules allow (player projectiles only), otherwise the
## projectile is removed. Hit signals fire on every contact, before that decision.
## An enemy shot on B2's grid (TurnClock.on_grid) has no motion, contact or lifetime
## of its own until it leaves the grid.

const COLOR_PLAYER := Palette.PLAYER_SHOT
const COLOR_ENEMY := Palette.ENEMY_SHOT
const MAX_CONTACTS_PER_TICK := 4
const TRAIL_SECONDS := 0.035   ## a trail is as long as this much of the flight
const TRAIL_MAX := 34.0

const NOCLIP := &"noclip"         ## M162: a Rect2 meta: the shot ignores walls and ends outside the rect

var kind: StringName = &"player_projectile"
var faction: StringName = &"player"
var velocity := Vector2.ZERO
var damage := 1.0
var source_patch: StringName = &""
## Fired by auto_attack, not by the player's trigger. B1 gives these no time pulse.
var auto_fired := false
var bounces_used := 0
# M44 (PLAN v9 1.4): a weapon's shot. Every default is today's behaviour exactly.
var pierce_left := 0             ## entities it may pass through after hitting them
var bounces_left := 0            ## the weapon's own wall bounces, once the rules' are spent
var size := 1.0                  ## visual only: the hit test stays a ray
var lifetime := -1.0             ## seconds; -1 = Tuning.projectile_lifetime
var weapon_id: StringName = &""  ## the weapon that fired it (source_patch is "weapon:<id>")
var blast_radius := 0.0          ## px; > 0: a blast on contact instead of a hit
var knockback := -1.0            ## the hit's impulse; -1 = Tuning.projectile_knockback
var origin := Vector2.ZERO       ## the muzzle (point blank, burn line)
## M50.3a: a blast's knockback (spawn param &"blast_knockback"); 0.0 is every blast so far.
var blast_knockback := 0.0
## M50.3b: at the end of its lifetime the shot blows (explode) instead of going quietly
## (Cluster's bomblets; spawn param &"pop_at_end"). false is every shot so far.
var pop_at_end := false
## M69a: a hot round (Survival's perfect reload, HotReload): its blast is blast_radius; this only
## tints it (spawn param &"hot"). false is every shot so far.
var hot := false
## M69b: a draw shot (Arcade's, DrawShot): only tints it (spawn param &"draw_shot"). false is every shot so far.
var draw_shot := false

var _pierced: Array[RID] = []    ## entities already passed through (skipped by every ray)
var _mods: Array[ProjectileMod] = []
var _held := false               ## a mod holds it in place (sticky)
var _age := 0.0
var _dead := false
var _trail := false
var _trail_scale := 1.0


func _ready() -> void:
	($Visual as RectVisual).color = COLOR_PLAYER if faction == &"player" else COLOR_ENEMY
	if hot:
		($Visual as RectVisual).color = Palette.BLAST
	if draw_shot:
		($Visual as RectVisual).color = Palette.CARD_LIT
	rotation = velocity.angle()
	_trail = faction == &"player" and Look.preset.trail   # presentation only (PLAN v5 1.7)
	_trail_scale = Look.preset.trail_scale
	if size != 1.0:
		($Visual as RectVisual).size *= size
	RunState.register_entity(self, kind)


func _draw() -> void:
	if not _trail:
		return
	var length := minf(velocity.length() * TRAIL_SECONDS, TRAIL_MAX) * _trail_scale
	draw_polyline_colors(PackedVector2Array([Vector2(-length, 0), Vector2.ZERO]),
			PackedColorArray([Color(Palette.color(&"player_shot"), 0.0), Color(Palette.color(&"player_shot"), 0.6)]), 4.0 * _trail_scale, true)


func _physics_process(delta: float) -> void:
	if _dead or TurnClock.on_grid(self):
		return   # B2 moves an enemy shot tile by tile and resolves its hit
	if faction == &"player":
		delta *= RunState.player_rate()   # M78c: the player's shots fly on his time (1.0 unless slow motion)
	_age += delta
	if _age >= (lifetime if lifetime > 0.0 else Tuning.projectile_lifetime) and not _held:
		if pop_at_end and blast_radius > 0.0:
			explode(global_position)
		else:
			_despawn()
		return
	var rules := RunState.rules
	var is_player := faction == &"player"
	for m in _mods:
		m.steer(self, delta)
	if _dead or _held:
		return
	if is_player and rules.gravity_enabled and rules.projectile_gravity_scale != 0.0:
		velocity += rules.gravity_dir.normalized() * rules.gravity_strength \
				* rules.projectile_gravity_scale * delta

	# Before the session has `hits` (M39.2) the player's shots pass through enemies.
	var mask := Tuning.LAYER_WORLD
	if has_meta(NOCLIP):
		# M162: NOCLIP's shots pass through cover; they end where they leave the floor (the meta's rect).
		mask = 0
		if not (get_meta(NOCLIP) as Rect2).has_point(global_position):
			_despawn()
			return
	if not is_player:
		mask |= Tuning.LAYER_PLAYER_BODY
	elif Unlocks.has_basic(&"hits"):
		mask |= Tuning.LAYER_ENEMY_BODY
	var space := get_world_2d().direct_space_state
	var remaining := velocity.length() * delta
	var contacts := 0
	var skipped: Array[RID] = []
	skipped.append_array(_pierced)
	while remaining > 0.01 and contacts < MAX_CONTACTS_PER_TICK:
		var dir := velocity.normalized()
		var query := PhysicsRayQueryParameters2D.create(global_position, global_position + dir * remaining, mask)
		query.hit_from_inside = true
		query.exclude = skipped
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			global_position += dir * remaining
			break
		contacts += 1
		var pos: Vector2 = hit.position
		var normal: Vector2 = hit.normal
		var collider := hit.collider as Node
		if collider and collider.is_in_group(&"entities"):
			var target_mover := Component.find(collider, Mover) as Mover
			if target_mover and target_mover.is_airborne():
				skipped.append(hit.rid)   # ground-level shot passes under it
				continue
		remaining -= global_position.distance_to(pos)
		global_position = pos
		if collider and collider.is_in_group(&"entities"):
			if _hit_entity(collider, pos, dir, hit.rid):
				skipped.append(hit.rid)   # pierced: the sweep goes on past it
				continue
			return
		if _mods_hit_wall(pos, normal):
			return
		if blast_radius > 0.0:
			if not (hot and _can_bounce(is_player, normal)):
				explode(pos, -1.0, null, normal, true)
				return
			_blast(pos, -1.0)   # M160.1: a hot round that bounces blasts and flies on (the wall event below)
		EventBus.projectile_hit_wall.emit(self, pos, normal)
		if _dead:
			return
		if is_player and bounces_used < rules.projectile_max_bounces and normal != Vector2.ZERO:
			velocity = velocity.bounce(normal) * Tuning.bounce_restitution
			bounces_used += 1
			global_position = pos + normal * 0.5
		elif is_player and bounces_left > 0 and normal != Vector2.ZERO:
			velocity = velocity.bounce(normal) * Tuning.bounce_restitution
			bounces_left -= 1
			global_position = pos + normal * 0.5
		else:
			_despawn()
			return
	rotation = velocity.angle()


## Returns true when the shot pierces the target and keeps going (pierce_left > 0).
func _hit_entity(target: Node, pos: Vector2, dir: Vector2, rid := RID()) -> bool:
	for m in _mods:
		if m.hit_entity(self, target, pos):
			return false   # a mod took the hit (sticky)
	if blast_radius > 0.0:
		if hot and pierce_left > 0 and not _dead:
			# M160.1 (owner 2026-12-18: hot rounds cut the damage): a hot round (a perfect reload's)
			# keeps its gun's pierce: it blasts on each body it passes and flies on; the last one ends it.
			_blast(pos, -1.0, target)
			pierce_left -= 1
			_pierced.append(rid)
			return true
		explode(pos, -1.0, target)
		return false
	var health := Component.find(target, Health) as Health
	var applied := false
	if health:
		var info := DamageInfo.make(damage, &"projectile", faction, pos, source_patch)
		info.pierces = pierce_left > 0
		applied = health.take(info)
	if applied:
		var mover := Component.find(target, Mover) as Mover
		if mover:
			mover.knockback(dir * (Tuning.projectile_knockback if knockback < 0.0 else knockback))
	EventBus.projectile_hit.emit(self, target, pos)
	# M50.1a: after the damage a mod may keep the shot flying (chain re-aims on a kill).
	# Only this shot's landed damage counts: a corpse still in the space is not its kill.
	if applied and not _mods.is_empty() and not _dead:
		var killed := health != null and health.dead
		var keep := false
		for m in _mods:
			if m.after_hit(self, target, killed):
				keep = true
		if keep:
			_pierced.append(rid)
			return true
	if pierce_left > 0 and not _dead:
		pierce_left -= 1
		_pierced.append(rid)
		return true
	_despawn()
	return false


func _mods_hit_wall(pos: Vector2, normal: Vector2) -> bool:
	for m in _mods:
		if m.hit_wall(self, pos, normal):
			return true
	return false


func _despawn() -> void:
	var was_dead := _dead
	_dead = true
	if not was_dead:
		for m in _mods:
			m.despawned(self)
	queue_free()


# --- Weapon hooks (M44) ---------------------------------------------------------------

func add_mod(m: ProjectileMod) -> void:
	_mods.append(m)
	add_child(m)


func mods() -> Array[ProjectileMod]:
	return _mods.duplicate()


## A mod stops the shot where it is (sticky); it lives on until a mod despawns it.
func hold() -> void:
	_held = true
	velocity = Vector2.ZERO


func is_held() -> bool:
	return _held


func despawn() -> void:
	_despawn()


## M50.3a: the shot blows at `pos` (radius -1: its blast_radius), in today's order plus one
## call: the blast, then the contact event (`target`: projectile_hit; `wall`: projectile_hit_wall;
## neither: none, as sticky's timed blast), then each mod's blasted(), then the despawn.
## M50.3b: each mod's blasting() runs first (Cluster's point blank sets the damage there).
func explode(pos: Vector2, radius := -1.0, target: Node = null, normal := Vector2.ZERO, wall := false) -> void:
	_blast(pos, radius, target, normal, wall)
	_despawn()


## The blast of explode() without the despawn (M160.1: a hot round blasts and flies on).
func _blast(pos: Vector2, radius := -1.0, target: Node = null, normal := Vector2.ZERO, wall := false) -> void:
	for m in _mods:
		m.blasting(self, pos)
	Explosion.blast(pos, blast_radius if radius < 0.0 else radius, damage, blast_knockback, &"blast",
			source_patch, false)
	if target != null:
		EventBus.projectile_hit.emit(self, target, pos)
	elif wall:
		EventBus.projectile_hit_wall.emit(self, pos, normal)
	for m in _mods:
		m.blasted(self, pos)


## The shot bounces off this wall (the rules' bounces, then the weapon's own).
func _can_bounce(is_player: bool, normal: Vector2) -> bool:
	return is_player and normal != Vector2.ZERO \
			and (bounces_used < RunState.rules.projectile_max_bounces or bounces_left > 0)


func clear_pierced() -> void:
	_pierced.clear()


## The next wall contact at `normal` uses the weapon's own bounce (the rules' are spent).
func will_weapon_bounce(normal: Vector2) -> bool:
	return faction == &"player" and bounces_used >= RunState.rules.projectile_max_bounces \
			and bounces_left > 0 and normal != Vector2.ZERO
