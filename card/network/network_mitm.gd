class_name MitmElite
extends NetworkFoe
## M111b MAN-IN-THE-MIDDLE (`mitm`; v21 stages_design.md 4): stage 5's elite, a relay box with a
## wide capture funnel on its front, a resend barrel on top and the boss key card hung under it
## (it drops it). Its capture cone (Tuning.network_mitm_arc degrees round `front`) turns to the
## player at Tuning.network_mitm_turn degrees a second. A player's shot (any projectile, a
## piercing one too) that reaches it from inside the cone is caught: no damage, and it is counted
## on its plate. network_mitm_hold after the last catch (or at once at network_mitm_max) it sends
## them back: a LANE from it through where the player stands for network_mitm_tell (x kernel_tell),
## then one hollow ring a caught shot down that lane, one every network_mitm_gap. Shots from
## outside the cone hit; blades, blasts and beams hit from any side. With nothing caught it has
## nothing to send: it only walks at the player (the walker's own walk and contact). Flank it (it
## turns slower than you run) or stop firing. Fixed: no draws beyond the walker's own spawn draw.

enum Relay { HOLD, TELL, SEND }

var card_elite := true                 ## the run reads it: this one drops the key card
var kit_ground := 60.0
var kit_hit := Rect2(-60, -45, 120, 96)
var kit_bar := true
## KitActor: the art's funnel is on its left; mirrored when the cone looks right.
var kit_flip: bool:
	get:
		return front.x > 0.0
var relay: Relay = Relay.HOLD
var front := Vector2.LEFT              ## the way its cone looks
var caught := 0                        ## shots it holds now (the plate)
var catches := 0                       ## shots caught in all (tests)
var sending := 0                       ## rings of the running volley still to send
var volleys := 0                       ## volleys sent (tests)
var sent := 0                          ## rings sent in all (tests)
var lane_from := Vector2.ZERO          ## the volley's LANE (fixed when its tell starts)
var lane_to := Vector2.ZERO
## For CardSound, as the virus elite's: 1 while it tells (its windup), its volleys as rings.
var burst := 0
var rings := 0
var _since := 0.0
var _left := 0.0
var _gap := 0.0
var _faced_once := false
var _spark := 0.0
var _spark_at := Vector2.ZERO


func _init() -> void:
	super()
	heap_kind = "mitm"
	card_look = "mitm"
	card_plain = true


func _ready() -> void:
	super()
	health.guard = _relay_guard


## Health.guard: a player's shot that comes in through the cone is caught; the rest is HeapFoe's.
func _relay_guard(info: DamageInfo) -> bool:
	if info.faction == &"player" and info.kind == &"projectile" and covers(info.pos):
		catches += 1
		caught = mini(caught + 1, maxi(1, Tuning.network_mitm_max))
		_since = 0.0
		_spark = 0.18
		_spark_at = info.pos
		return true
	return _heap_guard(info)


## True when a shot coming from `from` (world px) is inside the capture cone.
func covers(from: Vector2) -> bool:
	var off := from - global_position
	return off != Vector2.ZERO and absf(front.angle_to(off)) <= deg_to_rad(Tuning.network_mitm_arc) * 0.5


## The LANE tell's length.
func tell_len() -> float:
	return ktell(Tuning.network_mitm_tell)


## The resend barrel's mouth.
func mouth() -> Vector2:
	return global_position + Vector2(0, -48)


func _before_tick(delta: float) -> bool:
	_spark = maxf(0.0, _spark - delta)
	burst = 1 if relay == Relay.TELL else 0
	rings = volleys
	return false


func _attack_step(delta: float, to_player: Vector2, _distance: float) -> bool:
	if to_player != Vector2.ZERO:
		var want := to_player.angle()
		# It faces the player at once the first time it sees it, then turns at its rate.
		var a := want if not _faced_once else rotate_toward(front.angle(), want, deg_to_rad(Tuning.network_mitm_turn) * delta)
		_faced_once = true
		front = Vector2.from_angle(a)
	match relay:
		Relay.HOLD:
			visual.telegraph = 0.0
			if caught <= 0:
				return false   # nothing to send: the walker walks and bites
			_since += delta
			if _since < Tuning.network_mitm_hold and caught < Tuning.network_mitm_max:
				return false
			relay = Relay.TELL
			_left = tell_len()
			sending = caught
			caught = 0
			lane_from = mouth()
			var dir := (global_position + to_player - lane_from).normalized()
			if dir == Vector2.ZERO:
				dir = front
			lane_to = NetworkPing.floor_exit(lane_from, dir)
			visual.telegraph = 0.05   # frame 2 from the tell's first tick
		Relay.TELL:
			_left -= delta
			visual.telegraph = clampf(1.0 - _left / maxf(tell_len(), 0.001), 0.05, 1.0)
			if _left <= 0.0:
				relay = Relay.SEND
				_gap = 0.0
				volleys += 1
		Relay.SEND:
			visual.telegraph = 1.0
			_gap -= delta
			while _gap <= 0.0 and sending > 0:
				_gap += maxf(Tuning.network_mitm_gap, 0.01)
				sending -= 1
				sent += 1
				ring_at(lane_from, lane_to - lane_from, -1.0, 12.0)
			if sending <= 0:
				relay = Relay.HOLD
				visual.telegraph = 0.0
				_since = 0.0
	mover.wish = Vector2.ZERO
	visual.rim = 0.0
	return true


## For HeapMarks (the floor, everybody): the volley's LANE while it is told and sent.
func heap_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if relay != Relay.HOLD:
		out.append({"kind": "lane", "from": lane_from, "to": lane_to,
			"u": 1.0 if relay == Relay.SEND else clampf(1.0 - _left / maxf(tell_len(), 0.001), 0.0, 1.0)})
	return out


## For NetworkMarks (the floor, everybody): the capture cone, the shots it holds, a catch's spark.
func network_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"kind": "capture", "at": global_position, "dir": front, "reach": Tuning.network_mitm_reach,
		"arc": deg_to_rad(Tuning.network_mitm_arc), "held": caught}]
	if _spark > 0.0:
		out.append({"kind": "spark", "at": _spark_at})
	return out


## For RasterMarks (over the bodies, everybody): the count on its plate.
func raster_marks() -> Array[Dictionary]:
	var n := caught if relay == Relay.HOLD else sending
	if n <= 0:
		return []
	return [{"kind": "plate", "text": ("CAUGHT %d" if relay == Relay.HOLD else "RESEND %d") % n,
		"at": global_position + Vector2(0, -kit_ground - 42.0), "dim": false, "red": relay != Relay.HOLD}]
