extends NetworkFoe
## M111a LAG SPIKE (`lagspike`; v21 stages_design.md 4): a bone crystal with a clock face, on a
## dangling pointer's hover (it keeps a shooter's distance). It remembers the player's path: every
## Tuning.network_lagspike_every seconds it marks the player's ghost (where the player stood
## network_lagspike_lag ago: a crosshair and a see-through copy of the player), and
## network_lagspike_rings hollow rings land there network_lagspike_land seconds after the mark
## (fired one every network_lagspike_gap so the first arrives on time). It shoots where you WERE:
## keep moving, never walk back onto the mark. Fixed cycles on the player's own path: no draws.

var marks: Array[Dictionary] = []    ## [{at, t (s since marked), fire (s when the first ring leaves), fired, flip}]
var bursts := 0                      ## marks placed (tests)
var rings := 0                       ## rings fired (tests)
var _trail: Array[Vector2] = []      ## the player's spots, one a physics frame, newest last
var _next := 0.0


func _init() -> void:
	super()
	heap_kind = "lagspike"
	card_look = "lagspike"


func _ready() -> void:
	super()
	_next = Tuning.network_lagspike_every * 0.5


## Where the player stood Tuning.network_lagspike_lag ago (the oldest spot kept).
func ghost_spot() -> Vector2:
	return _trail[0] if not _trail.is_empty() else global_position


## Marks the player's ghost now.
func mark() -> void:
	var at := ghost_spot()
	var travel := at.distance_to(global_position) / maxf(Tuning.network_lagspike_shot * CardFoes.shot_speed(_stage_no()), 1.0)
	var p := body()
	marks.append({"at": at, "t": 0.0, "fire": maxf(0.0, Tuning.network_lagspike_land - travel), "fired": 0,
		"flip": p != null and p.global_position.x < at.x})
	bursts += 1


func _stage_no() -> int:
	var g := game_of()
	return g.stage.stage_no if g != null and g.stage != null else 0


func _attack_step(delta: float, to_player: Vector2, distance: float) -> bool:
	var p := body()
	if p != null:
		_trail.append(p.global_position)
		var keep := maxi(1, ceili(Tuning.network_lagspike_lag * Engine.physics_ticks_per_second))
		while _trail.size() > keep:
			_trail.pop_front()
	keep_off(to_player, distance, Tuning.shooter_near + Tuning.TILE, Tuning.network_lagspike_speed)
	_next -= delta
	if _next <= 0.0:
		_next = Tuning.network_lagspike_every * RunState.rules.enemy_cooldown_mult * CardFoes.ranged_cd()   # M120
		mark()
	var telling := false
	for m in marks.duplicate():
		m["t"] = float(m["t"]) + delta
		telling = true
		while int(m["fired"]) < Tuning.network_lagspike_rings \
				and float(m["t"]) >= float(m["fire"]) + int(m["fired"]) * Tuning.network_lagspike_gap:
			m["fired"] = int(m["fired"]) + 1
			rings += 1
			ring((m["at"] as Vector2) - global_position, Tuning.network_lagspike_shot, half_width * 0.5)
		if float(m["t"]) >= Tuning.network_lagspike_land + Tuning.network_lagspike_rings * Tuning.network_lagspike_gap:
			marks.erase(m)
	visual.telegraph = 0.6 if telling else 0.0
	visual.rim = 0.0
	return true


func heap_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in marks:
		out.append({"kind": "cross", "at": m["at"], "u": clampf(float(m["t"]) / maxf(Tuning.network_lagspike_land, 0.001), 0.0, 1.0)})
	return out


func network_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in marks:
		out.append({"kind": "ghost", "at": m["at"], "flip": bool(m["flip"])})
	return out
