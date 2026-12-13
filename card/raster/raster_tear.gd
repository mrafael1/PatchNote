extends RasterFoe
## M110a TEAR (`tear`; v21 stages_design.md 3): a violet slab cut in two, on a spy's walk (it keeps
## its distance) with no aimed shot. Every Tuning.raster_tear_every seconds it stops and locks its
## row: a LANE across the whole room at its height (raster_tear_tell x kernel_tell: the floor strip
## already slides, cyan and magenta fringes), then raster_tear_frags triangle fragments run the strip
## each way from it, one every raster_tear_gap seconds. Step off the row. Fixed cycles: no draws.

enum Cut { ROAM, TELL, FIRE }
const KEEP := 5.5 * Tuning.TILE

var cut: Cut = Cut.ROAM
var cuts := 0                        ## strips fired (tests)
var row_y := 0.0                     ## the locked row (world px)
var _left := 0.0
var _fired := 0
var _next := 0.0


func _init() -> void:
	super()
	heap_kind = "tear"
	card_look = "tear"


func _ready() -> void:
	super()
	_left = Tuning.raster_tear_every * 0.5


## The strip: the room's whole width at the locked row.
func strip() -> Array:
	var fr := StageRoom.floor_rect()
	return [Vector2(fr.position.x, row_y), Vector2(fr.end.x, row_y)]


func _attack_step(delta: float, to_player: Vector2, distance: float) -> bool:
	_left -= delta
	match cut:
		Cut.ROAM:
			keep_off(to_player, distance, KEEP, Tuning.raster_tear_speed)
			if _left <= 0.0:
				cut = Cut.TELL
				row_y = global_position.y
				_left = ktell(Tuning.raster_tear_tell)
		Cut.TELL:
			mover.wish = Vector2.ZERO
			visual.telegraph = clampf(1.0 - _left / maxf(ktell(Tuning.raster_tear_tell), 0.001), 0.05, 1.0)
			if _left <= 0.0:
				cut = Cut.FIRE
				cuts += 1
				_fired = 0
				_next = 0.0
		Cut.FIRE:
			mover.wish = Vector2.ZERO
			visual.telegraph = 1.0
			_next -= delta
			if _next <= 0.0:
				_next += Tuning.raster_tear_gap
				_fired += 1
				for side: float in [-1.0, 1.0]:
					frag_at(Vector2(global_position.x, row_y), Vector2(side, 0.0), -1.0, half_width + 6.0)
				if _fired >= Tuning.raster_tear_frags:
					visual.telegraph = 0.0
					cut = Cut.ROAM
					_left = Tuning.raster_tear_every * CardFoes.ranged_cd()   # M120: x card_ranged_cd_mult
	visual.rim = 0.0
	return true


func heap_marks() -> Array[Dictionary]:
	if cut == Cut.ROAM:
		return []
	var s := strip()
	return [{"kind": "strip", "from": s[0], "to": s[1], "u": 1.0 if cut == Cut.FIRE else visual.telegraph}]


func card_tells() -> Array[Dictionary]:
	if cut == Cut.ROAM:
		return []
	var s := strip()
	return [{"kind": "lane", "from": s[0], "to": s[1]}]
