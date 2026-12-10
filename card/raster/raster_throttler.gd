class_name ThrottlerElite
extends RasterFoe
## M110b THE THROTTLER (`throttler`; v21 stages_design.md 3): stage 4's elite, a cooler shroud
## round a hot core with the boss key card hung under it (it drops it). Every
## Tuning.raster_throttler_every s a HEAT PULSE: a WALL BAR fills along the north wall
## (raster_throttler_tell x kernel_tell), then the whole floor burns raster_throttler_burn_s,
## except a cool circle round each running floor fan (raster_throttler_cool_r, x0.8 tall). The
## room holds 4 floor fans at fixed spots (KitRaster.fan_tiles, baked into the elite room's
## floor); the fan the player stood by through a pulse is off for the next one, then runs again.
## The burn lands one hit a pulse at most (not while airborne). Between pulses it walks at the
## player (the walker's own walk and contact); it stands while it tells and burns.
## Fixed cycles: no draws.

enum Heat { WALK, TELL, BURN }

var card_elite := true                 ## the run reads it: this one drops the key card
var kit_ground := 63.0
var kit_hit := Rect2(-57, -60, 114, 114)
var kit_bar := true
var heat: Heat = Heat.WALK
var pulses := 0                        ## pulses run (tests)
var burns := 0                         ## hits the burn landed (tests)
var off_fan := -1                      ## the fan that is off for the coming (or running) pulse (-1: none)
var used: Array[int] = [0, 0, 0, 0]    ## this pulse: ticks the player stood by each fan
## For CardSound, as the virus elite's: 1 while it tells (its windup), its pulses as rings.
var burst := 0
var rings := 0
var _next := 0.0
var _left := 0.0
var _hit := false


func _init() -> void:
	super()
	heap_kind = "throttler"
	card_look = "throttler"
	card_plain = true


func _ready() -> void:
	super()
	_next = Tuning.raster_throttler_every * 0.5


## The 4 floor fans, in world px (the same in every room of a size).
static func fans() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for t in KitRaster.fan_tiles(StageRoom.cols, StageRoom.rows):
		out.append(StageRoom.tile_center(t.x, t.y))
	return out


## The fan whose cool circle holds `at` while fan `off` is off (-1: on the burning floor).
static func cool_fan(at: Vector2, off: int) -> int:
	var f := fans()
	var r := Tuning.raster_throttler_cool_r
	for i in f.size():
		if i == off:
			continue
		var d := at - f[i]
		if (d.x * d.x) / (r * r) + (d.y * d.y) / (r * r * 0.64) <= 1.0:
			return i
	return -1


## The WALL BAR's length.
func bar_s() -> float:
	return ktell(Tuning.raster_throttler_tell)


func _attack_step(delta: float, _to_player: Vector2, _distance: float) -> bool:
	_left -= delta
	burst = 1 if heat == Heat.TELL else 0
	rings = pulses
	match heat:
		Heat.WALK:
			_next -= delta
			if _next > 0.0:
				return false   # the walker walks and bites
			heat = Heat.TELL
			_left = bar_s()
			visual.telegraph = 0.05   # frame 2 from the bar's first tick
		Heat.TELL:
			visual.telegraph = clampf(1.0 - _left / bar_s(), 0.05, 1.0)
			if _left <= 0.0:
				heat = Heat.BURN
				_left = Tuning.raster_throttler_burn_s
				_hit = false
				used = [0, 0, 0, 0]
				pulses += 1
		Heat.BURN:
			visual.telegraph = 1.0
			_burn()
			if _left <= 0.0:
				visual.telegraph = 0.0
				heat = Heat.WALK
				_next = Tuning.raster_throttler_every - bar_s() - Tuning.raster_throttler_burn_s
				off_fan = _most_used()
	mover.wish = Vector2.ZERO
	visual.rim = 0.0
	return true


## One burning tick: the player by a running fan is safe (and uses it), else takes the pulse's hit.
func _burn() -> void:
	var p := body()
	if p == null:
		return
	var fan := cool_fan(p.global_position, off_fan)
	if fan >= 0:
		used[fan] += 1
		return
	if not _hit and hit_player(p.global_position, 1.0, &"contact"):
		_hit = true
		burns += 1


## The fan the player stood by longest this pulse (-1: none).
func _most_used() -> int:
	var best := -1
	var most := 0
	for i in used.size():
		if used[i] > most:
			most = used[i]
			best = i
	return best


## For HeapMarks (the floor, everybody): the fans (running or off), the WALL BAR, the burning floor.
func heap_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var u := 0.0
	if heat == Heat.TELL:
		u = clampf(1.0 - _left / bar_s(), 0.0, 1.0)
	out.append({"kind": "heat", "fans": fans(), "off": off_fan, "r": Tuning.raster_throttler_cool_r,
		"state": int(heat), "u": 1.0 if heat == Heat.BURN else u})
	return out


## Anticipation: the cool circles, from a second before the WALL BAR.
func card_tells() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if heat != Heat.WALK or _next <= 1.0:
		var f := fans()
		for i in f.size():
			if i != off_fan:
				out.append({"kind": "spot", "at": f[i]})
	return out
