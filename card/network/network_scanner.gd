extends NetworkFoe
## M158b PORT SCANNER (`scanner`; mockup v58, owner 2026-12-18): a dish on a rack that never
## moves, set on the north row. Its cone (Tuning.network_scanner_cone wide, _reach long) sweeps the
## room, _swing each side of the way to the room's middle at _sweep rad/s. The cone finds the
## player (in reach, in sight): PORT OPEN, a red reticle closes on that spot for _lock (x
## kernel_tell), then _rings rings burst at it (Sniper.SNIPE: they break the prop they stop on).
## Be elsewhere. Then the cone goes dark for _cool. Fixed cycles: no draws.

enum Scan { SWEEP, OPEN, BURST, COOL }
const EYE := Vector2(0, -24)          ## the dish's feed, from the body (world px)

var scan: Scan = Scan.SWEEP
var angle := PI / 2.0                 ## where the cone points (rad)
var target := Vector2.ZERO            ## the spot PORT OPEN closes on
var bursts := 0                       ## PORT OPENs (tests)
var rings := 0                        ## rings fired (tests)
var _mid := PI / 2.0
var _turn := 1.0
var _left := 0.0
var _fired := 0


func _init() -> void:
	super()
	heap_kind = "scanner"
	card_look = "scanner"


func _ready() -> void:
	super()
	var to := StageRoom.floor_rect().get_center() - global_position
	_mid = to.angle() if to.length() > 1.0 else PI / 2.0
	angle = _mid


func eye() -> Vector2:
	return global_position + EYE


## True when `at` stands in the cone now.
func in_cone(at: Vector2) -> bool:
	var d := at - eye()
	if d.length() > Tuning.network_scanner_reach:
		return false
	return absf(angle_difference(angle, d.angle())) <= Tuning.network_scanner_cone * 0.5


func _attack_step(delta: float, _to_player: Vector2, _distance: float) -> bool:
	mover.wish = Vector2.ZERO
	var p := body()
	match scan:
		Scan.SWEEP:
			angle += _turn * Tuning.network_scanner_sweep * delta
			var off := angle_difference(_mid, angle)
			if absf(off) >= Tuning.network_scanner_swing:
				angle = _mid + signf(off) * Tuning.network_scanner_swing
				_turn = -signf(off)
			if p != null and in_cone(p.global_position) and in_sight(eye(), p.global_position):
				scan = Scan.OPEN
				target = p.global_position
				angle = (target - eye()).angle()
				bursts += 1
				_left = ktell(Tuning.network_scanner_lock)
		Scan.OPEN:
			_left -= delta
			if _left <= 0.0:
				scan = Scan.BURST
				_fired = 0
				_left = 0.0
		Scan.BURST:
			_left -= delta
			if _left <= 0.0:
				_left = Tuning.network_scanner_gap
				_fired += 1
				rings += 1
				var shot := ring_at(eye(), target - eye(), Tuning.network_scanner_shot, 14.0)
				if shot != null:
					shot.set_meta(Sniper.SNIPE, true)
				if _fired >= Tuning.network_scanner_rings:
					scan = Scan.COOL
					_left = Tuning.network_scanner_cool * RunState.rules.enemy_cooldown_mult * CardFoes.ranged_cd()
		Scan.COOL:
			_left -= delta
			if _left <= 0.0:
				scan = Scan.SWEEP
	visual.telegraph = 1.0 if scan == Scan.OPEN or scan == Scan.BURST else 0.0
	visual.rim = 0.0
	return true


## What SniperMarks draws: the cone while it sweeps (red once open), the reticle closing on the
## spot; nothing while it cools.
func sniper_marks() -> Array[Dictionary]:
	match scan:
		Scan.SWEEP:
			return [{"kind": "cone", "at": eye(), "dir": Vector2.from_angle(angle), "reach": _reach(), "arc": Tuning.network_scanner_cone}]
		Scan.OPEN, Scan.BURST:
			var u := 1.0 if scan == Scan.BURST else 1.0 - _left / maxf(ktell(Tuning.network_scanner_lock), 0.001)
			return [{"kind": "cone", "at": eye(), "dir": Vector2.from_angle(angle), "reach": _reach(), "arc": Tuning.network_scanner_cone, "open": true},
				{"kind": "reticle", "at": target, "u": u}]
	return []


func _reach() -> float:
	return eye().distance_to(Sniper.ray_end(self, eye(), Vector2.from_angle(angle), Tuning.network_scanner_reach))


func card_tells() -> Array[Dictionary]:
	if scan == Scan.OPEN or scan == Scan.BURST:
		return [{"kind": "spot", "at": target}]
	return []
