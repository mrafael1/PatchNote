extends RasterFoe
## M110a Z-FIGHTER (`zfighter`; v21 stages_design.md 3 and the owner's review 2026-12-10: the stage's
## hunter): two overlapping squares fighting for the same pixels. It has two spots: the solid body
## and a see-through one across the player from it (`other`: no body, nothing hits it). Every
## Tuning.raster_zfighter_swap seconds the two swap (the body jumps to the other spot unless a wall
## stands there). The solid one comes for the player fast (raster_zfighter_speed, the walker's own
## steering and contact) and, in sight within raster_zfighter_range, shows a LANE
## (raster_zfighter_tell x kernel_tell) and lunges along it; it rests raster_zfighter_rest and
## hunts again: it lunges often. Fixed cycles: no draws.

enum Hunt { HUNT, TELL, DASH, REST }

var hunt: Hunt = Hunt.HUNT
var other := Vector2.INF             ## the see-through spot (world px)
var swaps := 0                       ## swaps made (tests)
var lunges := 0                      ## lunges made (tests)
var _swap_left := 0.0
var _left := 0.0
var _dir := Vector2.RIGHT
var _hit := false


func _init() -> void:
	super()
	heap_kind = "zfighter"
	card_look = "zfighter"


func _ready() -> void:
	super()
	_swap_left = Tuning.raster_zfighter_swap
	other = inside(2.0 * StageRoom.middle() - global_position, 60.0)


## Where the see-through spot wants to stand: across the player from the body.
func _other_goal(p: Node2D) -> Vector2:
	var away := p.global_position - global_position
	var d := away.length()
	if d < 1.0:
		return other
	return inside(p.global_position + away / d * clampf(d, 1.5 * Tuning.TILE, Tuning.raster_zfighter_apart), 60.0)


## The two spots trade places (not onto a wall, a block or a prop). True when they did.
func swap() -> bool:
	if other == Vector2.INF or blocked_at(other):
		return false
	var was := global_position
	global_position = other
	other = was
	velocity = Vector2.ZERO
	swaps += 1
	return true


func lane() -> Array:
	return [global_position, inside(global_position + _dir * Tuning.raster_zfighter_reach, 20.0)]


func _attack_step(delta: float, to_player: Vector2, distance: float) -> bool:
	var p := EnemyCommon.find_target(self)
	_swap_left -= delta
	if p != null:
		other = other.move_toward(_other_goal(p), Tuning.raster_zfighter_speed * delta)
	match hunt:
		Hunt.HUNT:
			if _swap_left <= 0.0:
				_swap_left = Tuning.raster_zfighter_swap
				if swap():
					return true
			if distance <= Tuning.raster_zfighter_range and distance > contact_reach() and p != null \
					and in_sight(global_position, p.global_position):
				hunt = Hunt.TELL
				_left = ktell(Tuning.raster_zfighter_tell)
				_dir = to_player / maxf(distance, 0.001)
			else:
				return false   # the walker's walk at the player, and its contact
		Hunt.TELL:
			_left -= delta
			visual.telegraph = clampf(1.0 - _left / maxf(ktell(Tuning.raster_zfighter_tell), 0.001), 0.05, 1.0)
			if _left <= 0.0:
				visual.telegraph = 0.0
				hunt = Hunt.DASH
				lunges += 1
				_hit = false
				mover.dash(_dir * Tuning.raster_zfighter_lunge, Tuning.raster_zfighter_reach / Tuning.raster_zfighter_lunge)
		Hunt.DASH:
			if not _hit and hit_player(global_position, contact_reach() + 8.0, &"charge"):
				_hit = true
			if not mover.is_dashing() or is_on_wall():
				mover.stop()
				hunt = Hunt.REST
				_left = Tuning.raster_zfighter_rest * RunState.rules.enemy_cooldown_mult
		Hunt.REST:
			_left -= delta
			if _left <= 0.0:
				hunt = Hunt.HUNT
	if hunt != Hunt.DASH:
		mover.wish = Vector2.ZERO
	visual.rim = 0.0
	return true


func heap_marks() -> Array[Dictionary]:
	if hunt == Hunt.TELL or hunt == Hunt.DASH:
		var l := lane()
		return [{"kind": "lane", "from": l[0], "to": l[1], "u": 1.0 if hunt == Hunt.DASH else visual.telegraph}]
	return []


func raster_marks() -> Array[Dictionary]:
	if other == Vector2.INF:
		return []
	return [{"kind": "link", "from": global_position, "to": other},
		{"kind": "holo", "look": "zfighter", "at": other, "ground": half_width}]
