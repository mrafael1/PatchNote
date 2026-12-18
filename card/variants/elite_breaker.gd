extends VariantElite
## M162 THE BREAKER (mockup v61): POWER SUPPLY's elite, a breaker box that holds the middle of its
## room. Its room has the stage's capacitors (PsuArcs.place). Every Tuning.psu_breaker_every it
## drops its lever (psu_breaker_tell: its tell frame is the lever down), then every calm pair in the
## room starts charging at once (PsuArcs.charge_all), over their usual cycle. Burst a capacitor
## and its pair is out of it. Its own arcs do not hurt it.

var psu_immune := true             ## PsuArcs: an arc passes it


func _init() -> void:
	card_look = "breaker"
	kit_ground = 63.0
	kit_hit = Rect2(-48, -45, 96, 108)


func _ready() -> void:
	special_every = Tuning.psu_breaker_every
	special_tell = Tuning.psu_breaker_tell
	super()


func _arcs() -> PsuArcs:
	return get_tree().get_first_node_in_group(&"psu_arcs") as PsuArcs


func _can_special() -> bool:
	var a := _arcs()
	return a != null and a.calm_pairs() > 0


func _special_fire() -> void:
	var a := _arcs()
	if a != null:
		a.charge_all()
