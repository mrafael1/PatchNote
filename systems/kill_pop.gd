class_name KillPop
extends Node2D
## The kill confirmation (PLAN v5 2.2): a ring that pops out and fades at the kill
## position, in every look. Presentation only.

const LIFETIME := 0.22
const RADIUS_FROM := 8.0
const RADIUS_TO := 30.0
const WIDTH := 4.0

var color := Color.WHITE
var scale_mult := 1.0
var body_id: StringName = &""   ## M67: the body that died (Splat draws its points falling apart)

var _age := 0.0


func _process(delta: float) -> void:
	_age += delta
	if _age >= _lifetime():
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := clampf(_age / _lifetime(), 0.0, 1.0)
	if Skins.is_on(&"pop") and Skins.current.has(&"pop"):
		# The Pixel preview (PLAN 1.7): the pop frames over its life.
		var skin := Skins.current
		var s := maxf(1.0, roundf(ArtSkin.BODY_SCALE * scale_mult))
		skin.draw(self, &"pop", Vector2.ZERO, s, skin.life_frame(&"pop", t), Color(1, 1, 1, 1.0 - 0.6 * t))
		return
	var eased := 1.0 - (1.0 - t) * (1.0 - t)
	var radius := lerpf(RADIUS_FROM, RADIUS_TO, eased) * scale_mult
	var c := color.lerp(Color.WHITE, 0.5)
	c.a = 1.0 - t
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, c, WIDTH * (1.0 - 0.6 * t) * maxf(scale_mult, 0.5), true)


## M67: the look's own length for the pop (Splat's 0.75 s fall apart), else LIFETIME.
func _lifetime() -> float:
	if Skins.is_on(&"pop") and Skins.current.has(&"pop"):
		var l := Skins.current.life_of(&"pop")
		if l > 0.0:
			return l
	return LIFETIME
