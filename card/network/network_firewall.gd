extends NetworkFoe
## M111a FIREWALL (`firewall`; v21 stages_design.md 4): a brick wall plate on legs, flames on top,
## on a trojan's slow walk and contact. It has a front: `front` turns to the player at
## Tuning.network_firewall_turn degrees a second, and a player's shot that comes in within
## Tuning.network_firewall_arc of it stops on the plate with a spark (a plain projectile that does
## not pierce: blasts, blades and beams pass). It is open from behind: flank it, it turns slower
## than you run. Fixed: no draws beyond the walker's own spawn draw.

const SPARK_S := 0.18

var front := Vector2.LEFT            ## the way its plate faces
var stopped := 0                     ## shots its front stopped (tests)
var spark_at := Vector2.ZERO         ## where the last one stopped (presentation)
var _spark := 0.0
var _faced_once := false


func _init() -> void:
	super()
	heap_kind = "firewall"
	card_look = "firewall"


func _ready() -> void:
	super()
	health.guard = _wall_guard


## Health.guard: the front stops a player's plain shot; the rest is HeapFoe's.
func _wall_guard(info: DamageInfo) -> bool:
	if info.faction == &"player" and info.kind == &"projectile" and not info.pierces and covers(info.pos):
		stopped += 1
		spark_at = info.pos
		_spark = SPARK_S
		return true
	return _heap_guard(info)


## True when a shot coming from `from` (world px) meets the front.
func covers(from: Vector2) -> bool:
	var off := from - global_position
	return off != Vector2.ZERO and absf(front.angle_to(off)) <= deg_to_rad(Tuning.network_firewall_arc) * 0.5


func _before_tick(delta: float) -> bool:
	_spark = maxf(0.0, _spark - delta)
	return false


func _attack_step(delta: float, to_player: Vector2, _distance: float) -> bool:
	if to_player != Vector2.ZERO:
		var want := to_player.angle()
		# It faces the player at once the first time it sees it, then turns at its rate.
		var a := want if not _faced_once else rotate_toward(front.angle(), want, deg_to_rad(Tuning.network_firewall_turn) * delta)
		_faced_once = true
		front = Vector2.from_angle(a)
	return false   # the walker's slow walk at the player, and its contact


func network_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"kind": "front", "at": global_position, "dir": front, "r": half_width + 36.0,
		"arc": deg_to_rad(Tuning.network_firewall_arc)}]
	if _spark > 0.0:
		out.append({"kind": "spark", "at": spark_at})
	return out
