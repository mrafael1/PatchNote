extends EnemyWalker
## The bomber (PLAN v5 3): a walker with no contact damage and no rim. Within
## Tuning.bomber_trigger_range it stops and telegraphs for Tuning.bomber_windup (it grows
## and flashes), then blows up: everyone in Tuning.bomber_blast_radius takes the blast,
## the player and other enemies alike, and the bomber is gone. A lit fuse always ends in
## its blast. Blowing itself up is not a kill and shooting it first is a kill with no blast.
## A fuse blast's victims are not the player's (enemy faction: no kill count). A blast that kills
## a hurt bomber sets it off in turn (each bomber blows once). M100: the old campaign's death fuse
## and bigger blast are gone with it.

var _fuse_left := -1.0   ## bomber: < 0 while the fuse is not lit
var _blown := false
var fuses := 0           ## bomber: telegraphs started (tests)


func is_fuse_lit() -> bool:
	return _fuse_left >= 0.0


func _shows_rim() -> bool:
	return false


## Bomber: lights the fuse in range (and with a clear line), then stands still until it
## blows. Returns true while it handles the tick (the walk logic is skipped).
func _attack_step(delta: float, _to_player: Vector2, distance: float) -> bool:
	if _fuse_left < 0.0:
		if distance > Tuning.bomber_trigger_range:
			return false
		var player := EnemyCommon.find_target(self)
		if player and EnemyCommon.ray_hits_world(self, global_position, player.global_position):
			return false
		_fuse_left = Tuning.bomber_windup * RunState.rules.enemy_pause_mult   # M102.1: Normal reaches the bomb too (1.0 on Easy)
		fuses += 1
	mover.wish = Vector2.ZERO
	visual.rim = 0.0
	_fuse_left -= delta
	visual.telegraph = clampf(1.0 - _fuse_left / maxf(Tuning.bomber_windup * RunState.rules.enemy_pause_mult, 0.001), 0.0, 1.0)
	if _fuse_left <= 0.0:
		blow_up()
	return true


## The bomber's blast radius (M100: the old campaign's bigger one is gone with it).
static func blast_radius() -> float:
	return Tuning.bomber_blast_radius


## The bomber's blast: the player and every other enemy in range. It leaves the enemy
## group first, so the blast never counts it and it dies without a kill. faction is who
## its victims belong to.
func blow_up(faction: StringName = &"enemy") -> void:
	if _blown or is_queued_for_deletion():
		return
	_blown = true
	_fuse_left = -1.0
	remove_from_group(&"enemy")
	var pos := global_position
	var radius := blast_radius()
	Explosion.blast(pos, radius, Tuning.bomber_blast_damage, Tuning.bomber_blast_knockback,
			&"explosion", &"", true, faction)
	for p in get_tree().get_nodes_in_group(&"player"):
		var target := p as Node2D
		if target.global_position.distance_to(pos) <= radius + Explosion.BODY_MARGIN:
			var hp := Component.find(target, Health) as Health
			if hp:
				hp.take(DamageInfo.make(Tuning.bomber_blast_damage, &"explosion", &"enemy", pos))
	queue_free()

