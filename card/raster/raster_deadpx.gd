extends RasterFoe
## M110a DEAD PIXEL (`deadpx`; v21 stages_design.md 3): a stuck subpixel block that never moves and
## never aims, in clusters of Tuning.raster_deadpx_min to _max (RasterFoes.spawn). The cluster keeps
## a raster_deadpx_beat: each beat one of its pixels (by `slot`, in turn) fires four slow triangle
## fragments, a + on one beat and an x on the next; it lights (its tell frame) raster_deadpx_tell x
## kernel_tell before its beat. A dead pixel leaves a silent beat. Fixed cycles: no draws.

const PLUS: Array[Vector2] = [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]

var slot := 0                        ## its turn in the cluster (a spawn param)
var cluster := 1                     ## the cluster's size at spawn (a spawn param)
var volleys := 0                     ## volleys fired (tests)
var last_shape := ""                 ## "+" or "x" (tests)
var _t := 0.0
var _beat := 0


func _init() -> void:
	super()
	heap_kind = "deadpx"
	card_look = "deadpx"


## The shape of beat `b` (the first that fires is 1): + then x, the cluster's whole cycle shifted
## by one each round so every pixel fires both.
func shape_of(b: int) -> String:
	var n := maxi(0, b - 1)
	return "+" if (n + n / maxi(1, cluster)) % 2 == 0 else "x"


## True when beat `b` is this pixel's.
func mine(b: int) -> bool:
	return posmod(b, maxi(1, cluster)) == slot


func _before_tick(delta: float) -> bool:
	_t += delta
	var beat := maxf(Tuning.raster_deadpx_beat * CardFoes.ranged_cd(), 0.05)   # M120: x card_ranged_cd_mult
	var b := int(_t / beat)
	var to_next := (b + 1) * beat - _t
	visual.telegraph = 0.0
	if mine(b + 1) and to_next <= ktell(Tuning.raster_deadpx_tell):
		visual.telegraph = clampf(1.0 - to_next / maxf(ktell(Tuning.raster_deadpx_tell), 0.001), 0.05, 1.0)
	if b != _beat:
		_beat = b
		if mine(b) and body() != null and not EnemyCommon.asleep(self):
			fire(shape_of(b))
	return false


## Four fragments: a + or an x.
func fire(shape: String) -> void:
	volleys += 1
	last_shape = shape
	for d in PLUS:
		var dir := d.rotated(PI / 4.0) if shape == "x" else d
		frag(dir, Tuning.raster_deadpx_frag, half_width + 4.0)


func _attack_step(_delta: float, _to_player: Vector2, _distance: float) -> bool:
	mover.wish = Vector2.ZERO
	visual.rim = 0.0
	return true
