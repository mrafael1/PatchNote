extends HeapFoe
## M79b WARDEN (stage 2's elite; v15 stages_design.md 3.3): the virus elite's magenta core (the
## kit's elite sprite: its lineage) inside a ring of Tuning.heap_warden_plates cyan memory plates
## with gaps between them (WardenPlates draws them). It walks slowly while the ring turns at
## Tuning.heap_warden_spin degrees a second; a player's shot that meets a plate stops on it with a
## cyan spark. Every Tuning.heap_warden_every it plants itself (a tell): the ring stops and a red
## LANE spoke points out of each gap, then streams of square packets fire out of the gaps only.
## The ring turns the other way after each plant. At half HP one plate cracks off: the gaps grow
## and the streams get faster. It keeps the boss key card (card_elite). Fixed cycles: no draws
## beyond the walker's own spawn draw.

enum Ward { WALK, TELL, STREAM, RECOVER }
const RECOVER_TIME := 0.5
const SPOKE := 12.0 * 48.0             ## how far a gap's spoke reaches (world px: to the walls)

var card_elite := true                 ## the run reads it: this one drops the key card
var kit_ground := 54.0
var kit_hit := Rect2(-39, -39, 78, 78)
var kit_bar := true
var ward: Ward = Ward.WALK
var angle := 0.0                       ## the ring's turn (radians)
var spin := 1.0                        ## +1 or -1: its way round
var plates := 3
var cracked := false
var blocked_shots := 0                 ## shots its plates stopped (tests)
var plants := 0                        ## plants made (tests)
var packets := 0                       ## packets its streams fired (tests)
var spark_at := -1.0                   ## the angle of the last stopped shot (presentation)
var spark_ms := 0                      ## ...and when (Time msec)
## For CardSound, as the virus elite's: 1 while it tells (its windup), its plants as rings.
var burst := 0
var rings := 0
var _left := 0.0
var _next := 0.0
var _volleys := 0
var _beat := 0.0


func _init() -> void:
	heap_kind = "warden"
	card_look = KitStage.ELITE
	card_plain = true


func _ready() -> void:
	super()
	health.guard = _warden_guard
	_next = Tuning.heap_warden_every * 0.5
	var ring := WardenPlates.new()
	ring.name = "Plates"
	ring.warden = self
	add_child(ring)


## The gaps' half width (radians).
func half_gap() -> float:
	return deg_to_rad(Tuning.heap_warden_gap_cracked if cracked else Tuning.heap_warden_gap) * 0.5


## The gaps' middle angles (radians), one between each two plates.
func gaps() -> Array[float]:
	var out: Array[float] = []
	for i in plates:
		out.append(angle + TAU * (i + 0.5) / plates)
	return out


## True when the direction `a` (radians, from its centre) meets a plate.
func in_plate(a: float) -> bool:
	for g in gaps():
		if absf(angle_difference(a, g)) <= half_gap():
			return false
	return true


## Health.guard: a player's shot that comes in through a plate stops on it. Blasts, beams and
## anything else that is not a plain projectile pass (the launcher's splash, Teleport's blast).
func _warden_guard(info: DamageInfo) -> bool:
	if info.faction != &"player" or info.kind != &"projectile":
		return false
	var from := info.pos - global_position
	if from == Vector2.ZERO or not in_plate(from.angle()):
		return false
	blocked_shots += 1
	spark_at = from.angle()
	spark_ms = Time.get_ticks_msec()
	return true


func _attack_step(delta: float, _to_player: Vector2, _distance: float) -> bool:
	if not cracked and health.hp_ratio <= Tuning.heap_warden_crack:
		_crack()
	match ward:
		Ward.WALK:
			angle = wrapf(angle + spin * deg_to_rad(Tuning.heap_warden_spin) * delta, -PI, PI)
			_next -= delta
			if _next > 0.0:
				return false   # the walker's own slow walk and contact
			ward = Ward.TELL
			burst = 1
			_left = tell_s(Tuning.heap_warden_tell)
		Ward.TELL:
			_left -= delta
			visual.telegraph = clampf(1.0 - _left / maxf(tell_s(Tuning.heap_warden_tell), 0.001), 0.05, 1.0)
			if _left <= 0.0:
				visual.telegraph = 0.0
				burst = 0
				rings += 1
				ward = Ward.STREAM
				_volleys = Tuning.heap_warden_stream
				_beat = 0.0
		Ward.STREAM:
			_beat -= delta
			if _beat <= 0.0:
				_beat = Tuning.heap_warden_stream_dt
				var speed := Tuning.heap_warden_shot * (Tuning.heap_warden_cracked_speed if cracked else 1.0)
				for g in gaps():
					var dir := Vector2.from_angle(g)
					var shot := CardFoes.shoot(global_position + dir * Tuning.heap_warden_radius, dir, speed, 0.0)
					if shot != null:
						shot.set_meta(&"card_packet", true)
						packets += 1
				_volleys -= 1
				if _volleys <= 0:
					ward = Ward.RECOVER
					_left = RECOVER_TIME
					plants += 1
					spin = -spin   # the ring reverses every cycle
		Ward.RECOVER:
			_left -= delta
			if _left <= 0.0:
				ward = Ward.WALK
				_next = Tuning.heap_warden_every
	mover.wish = Vector2.ZERO
	visual.rim = 0.0
	return true


## At half HP a plate cracks off: two plates, wider gaps, faster streams.
func _crack() -> void:
	cracked = true
	plates = maxi(1, Tuning.heap_warden_plates - 1)
	var at := global_position + Vector2.from_angle(angle) * Tuning.heap_warden_radius
	var pops: Array[Vector2] = [at, at + Vector2(12, -8), at + Vector2(-10, 10)]
	HeapMarks.freed(self, pops)


## The point `reach` along `dir` from `from`, cut at the floor's edge (a spoke never leaves the room).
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


## The gaps' spokes while it plants (HeapMarks draws them for everybody).
func heap_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if ward == Ward.TELL or ward == Ward.STREAM:
		var u := 1.0 if ward == Ward.STREAM else visual.telegraph
		for g in gaps():
			var dir := Vector2.from_angle(g)
			out.append({"kind": "lane", "from": global_position + dir * Tuning.heap_warden_radius,
				"to": edge(global_position, dir, SPOKE), "u": u})
	return out
