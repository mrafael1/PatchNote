extends KernelFoe
## M163 SURGE (mockup v61): POWER SUPPLY's support, a wall plug. No attack of its own (no contact
## either): it walks to the nearest live capacitor and, within Tuning.psu_surge_reach of it, plugs
## in (its cord shows). While plugged that pair's calm time runs psu_surge_mult times as fast
## (PsuArcs.plugged). Kill it or burst its capacitor. With no capacitor left it keeps away.

var cap := -1                ## the capacitor it is plugged into (-1: none)
var _cord: Line2D


func _init() -> void:
	tune_root = "psu"
	heap_kind = "surge"
	card_look = "surge"


func _ready() -> void:
	super()
	_cord = Line2D.new()
	_cord.width = 3.0
	_cord.default_color = KitArt.c("ink", 3)
	_cord.z_index = -1
	_cord.visible = false
	add_child(_cord)


func _shows_rim() -> bool:
	return false


func contact_reach() -> float:
	return -1000.0


func _arcs() -> PsuArcs:
	return get_tree().get_first_node_in_group(&"psu_arcs") as PsuArcs


func _attack_step(_delta: float, to_player: Vector2, distance: float) -> bool:
	var a := _arcs()
	var i := a.nearest_cap(global_position) if a != null and a.active else -1
	cap = -1
	visual.rim = 0.0
	if i < 0:
		_cord.visible = false
		visual.telegraph = 0.0
		keep_off(to_player, distance, Tuning.shooter_near + 2.0 * Tuning.TILE, _tuned("speed"))
		return true
	var to_cap := a.caps[i] - global_position
	if to_cap.length() <= Tuning.psu_surge_reach:
		cap = i
		a.plugged[i / 2] = RunState.game_time + 0.2
		mover.wish = Vector2.ZERO
		visual.telegraph = 0.6
		_cord.visible = true
		_cord.points = PackedVector2Array([Vector2(0, 12), to_cap * 0.5 + Vector2(0, 14), a.top(i) - global_position + Vector2(0, 12)])
	else:
		_cord.visible = false
		visual.telegraph = 0.0
		mover.speed = _tuned("speed") * RunState.rules.enemy_speed_mult
		mover.wish = (to_cap.normalized() + EnemyCommon.separation(self)).limit_length(1.0)
	return true
