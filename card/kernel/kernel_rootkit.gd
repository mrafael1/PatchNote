extends KernelFoe
## M81a ROOTKIT (`rootkit`; v15 4.3.1): it travels under the floor as a bump of lifted tiles and
## cannot be hit (no body to hit: its collision layer is off, Health.guard stops anything). It stops,
## the floor cracks in a cross (four red LANEs for Tuning.kernel_rootkit_tell x kernel_tell), then
## it surfaces and the cross erupts: lifted spikes run out along the four lines (a touch through the
## floor, no projectiles). It stays up Tuning.kernel_rootkit_up seconds, hittable, then dives. The
## cross alternates between a + and an x. Fixed cycles: no draws.

enum Dig { DIG, TELL, ERUPT, UP }
const ERUPT_S := 0.3
const PLUS: Array[Vector2] = [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]

var dig: Dig = Dig.DIG
var cross_x := false                 ## the next cross is an x (else a +)
var eruptions := 0                   ## crosses that erupted (tests)
var hits := 0                        ## eruptions that hit the player (tests)
var _left := 0.0
var _hit_done := false


func _init() -> void:
	heap_kind = "rootkit"
	card_look = "rootkit_bump"


func _ready() -> void:
	super()
	health.guard = _rootkit_guard
	_left = Tuning.kernel_rootkit_dig_s
	_hide(true)


## Under the floor: nothing to hit (and it hits nothing).
func hidden() -> bool:
	return dig == Dig.DIG or dig == Dig.TELL


func _hide(on: bool) -> void:
	collision_layer = 0 if on else 4
	card_look = "rootkit_bump" if on else "rootkit"


func _rootkit_guard(info: DamageInfo) -> bool:
	if hidden():
		return true
	return _heap_guard(info)


## The cross's four arms now: [[from, to]] in world px.
func arms() -> Array:
	var out: Array = []
	for d in PLUS:
		var dir := d.rotated(PI / 4.0) if cross_x else d
		out.append([global_position, edge(global_position, dir, Tuning.kernel_rootkit_reach)])
	return out


## The point `reach` along `dir` from `from`, cut at the floor's edge.
static func edge(from: Vector2, dir: Vector2, reach: float) -> Vector2:
	var r := StageRoom.floor_rect().grow(-6.0)
	var t := reach
	if dir.x > 0.001:
		t = minf(t, (r.end.x - from.x) / dir.x)
	elif dir.x < -0.001:
		t = minf(t, (r.position.x - from.x) / dir.x)
	if dir.y > 0.001:
		t = minf(t, (r.end.y - from.y) / dir.y)
	elif dir.y < -0.001:
		t = minf(t, (r.position.y - from.y) / dir.y)
	return from + dir * maxf(0.0, t)


func _attack_step(delta: float, to_player: Vector2, distance: float) -> bool:
	_left -= delta
	match dig:
		Dig.DIG:
			mover.speed = Tuning.kernel_rootkit_speed
			mover.wish = to_player / maxf(distance, 0.001) if distance > Tuning.kernel_rootkit_near * 0.5 else Vector2.ZERO
			if _left <= 0.0 or distance <= Tuning.kernel_rootkit_near:
				dig = Dig.TELL
				_left = ktell(Tuning.kernel_rootkit_tell)
				mover.wish = Vector2.ZERO
		Dig.TELL:
			mover.wish = Vector2.ZERO
			visual.telegraph = clampf(1.0 - _left / maxf(ktell(Tuning.kernel_rootkit_tell), 0.001), 0.05, 1.0)
			if _left <= 0.0:
				visual.telegraph = 0.0
				dig = Dig.ERUPT
				_left = ERUPT_S
				_hit_done = false
				eruptions += 1
				_hide(false)
		Dig.ERUPT:
			mover.wish = Vector2.ZERO
			if not _hit_done:
				for a: Array in arms():
					if hit_on_line(a[0], a[1], Tuning.kernel_rootkit_width):
						_hit_done = true
						hits += 1
						break
			if _left <= 0.0:
				dig = Dig.UP
				_left = Tuning.kernel_rootkit_up
		Dig.UP:
			mover.wish = Vector2.ZERO
			hit_player(global_position, contact_reach())
			if _left <= 0.0:
				dig = Dig.DIG
				cross_x = not cross_x
				_left = Tuning.kernel_rootkit_dig_s
				_hide(true)
	visual.rim = 0.0
	return true


## M145.1 (owner bug 2026-12-16: "with quantize, enemy that become invulnerable ... never leave its
## invulnerable phase"): QUANTIZE holds the world, so the dig's clock never runs; on the grid the
## ROOTKIT stands surfaced (hittable) and walks the beats as any CHASE. Back in real time it ends
## its UP and dives as ever.
func quantize_surface() -> void:
	dig = Dig.UP
	_left = Tuning.kernel_rootkit_up
	visual.telegraph = 0.0
	_hide(false)


## M79d (EnemyCommon.targetable): under the floor it is no target (auto-aim, homing and hooks
## pass it by); surfaced it is.
func targetable() -> bool:
	return collision_layer != 0


func heap_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if dig == Dig.TELL or dig == Dig.ERUPT:
		var u := 1.0 if dig == Dig.ERUPT else visual.telegraph
		for a: Array in arms():
			out.append({"kind": "lane", "from": a[0], "to": a[1], "u": u})
	return out


## The cross's spikes, for HeapMarks (world px, while it erupts).
func spikes() -> Array:
	return arms() if dig == Dig.ERUPT else []
