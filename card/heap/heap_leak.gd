extends HeapFoe
## M79a MEMORY LEAK (`leak`; v15 3.2.1): an orange droplet in a little RAM-stick cap, a chaser at
## 0.6x speed. Every Tuning.heap_leak_grow_s alive it grows one size (3 sizes: +HP, a bigger body,
## a short squash, its tell frame for a moment); every Tuning.heap_leak_drip_s it leaves a
## puddle where it stands (at most Tuning.heap_leak_puddles, the oldest dries first). Puddles
## slow the player (HeapMarks; a dash ignores them) and hurt nobody. When it dies every puddle
## it left vanishes at once ("freed"), with a ripple of pops.

const SIZES := [Vector2(36, 36), Vector2(45, 45), Vector2(54, 54)]

var size := 0
var puddles: Array[Vector2] = []     ## its puddles (world px), oldest first
var freed_at: Array[Vector2] = []    ## where its puddles were when it died (HeapMarks pops them)
var grown := 0                       ## sizes gained (tests)
var _age := 0.0
var _drip := 0.0
var _squash := 0.0


func _init() -> void:
	heap_kind = "leak"
	card_look = "leak0"


func _attack_step(delta: float, _to_player: Vector2, _distance: float) -> bool:
	_age += delta
	_drip += delta
	if size < SIZES.size() - 1 and _age >= Tuning.heap_leak_grow_s * (size + 1):
		grow()
	if _drip >= Tuning.heap_leak_drip_s:
		_drip -= Tuning.heap_leak_drip_s
		drip()
	_squash = maxf(0.0, _squash - delta)
	visual.telegraph = 0.6 if _squash > 0.0 else 0.0   # the squash shows its tell frame
	return false


## One size bigger: +Tuning.heap_leak_hp_step HP (the HP it has goes up by as much), a bigger body.
func grow() -> void:
	var had := health.hp()
	size += 1
	grown += 1
	card_look = "leak%d" % size
	health.base_max_hp = (Tuning.heap_leak_hp + Tuning.heap_leak_hp_step * size) * hp_mult   # M103: the stage ramp
	health.hp_ratio = clampf((had + Tuning.heap_leak_hp_step) / health.max_hp(), 0.0, 1.0)
	var cs := get_node_or_null(^"CollisionShape2D") as CollisionShape2D
	if cs != null:
		var shape := RectangleShape2D.new()
		shape.size = SIZES[size]
		cs.shape = shape
	half_width = SIZES[size].x / 2.0
	visual.size = SIZES[size]
	var kit := get_node_or_null(^"Kit")
	if kit != null:
		kit.set(&"ground", SIZES[size].y / 2.0)
	_squash = 0.25


## A puddle where it stands (the oldest dries first past the cap).
func drip() -> void:
	puddles.append(inside(global_position + Vector2(0, half_width * 0.6), 30.0))
	while puddles.size() > Tuning.heap_leak_puddles:
		puddles.pop_front()


## True if world point `p` is in one of its puddles.
func in_puddle(p: Vector2) -> bool:
	for q in puddles:
		var d := p - q
		var rx := Tuning.heap_leak_puddle_r
		var ry := rx * 0.67
		if (d.x * d.x) / (rx * rx) + (d.y * d.y) / (ry * ry) <= 1.0:
			return true
	return false


func _on_died(info: DamageInfo) -> void:
	freed_at = puddles.duplicate()
	puddles.clear()
	HeapMarks.freed(self, freed_at)
	super(info)
