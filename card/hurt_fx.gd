class_name HurtFx
extends Node2D
## M92 (readability pass; FEEDBACK 7 "getting hit lacks feedback"): what the screen does when
## the player takes a hit, over the room view only (art px; its origin is the art frame's):
## - a red vignette on the view's edges, four flat steps, heavier on the side the hit came from,
##   fading over VIGNETTE seconds;
## - a short chromatic pulse (the red and blue channels split along the hit's direction, 2 art px
##   then 1), a rect with a screen-reading shader behind its own back-buffer copy;
## - the shake the game adds to its camera: a damped kick away from the hit, on a fixed pattern.
## The hit-stop itself is the game's (RunState's time factor); this node only shows.
## Real time. Presentation only: no RNG stream, nothing reads it back.
## reduce_flashing: a thin steady rim on the hit's side for CALM seconds; no pulse, no steps, and
## the shake goes through Settings.shake_mult (which caps it).

const VIGNETTE := 0.38
const CALM := 0.3
const STEP := 9              ## art px a vignette step is wide (four of them: well past the 16 px wall)
const PULSE_MS := 150        ## the chromatic pulse
const SHAKE_MS := 260
const SHAKE_PX := 3.0        ## art px, the first kick
const SHADER := "shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform vec2 shift = vec2(0.0);
void fragment() {
	vec2 o = shift * SCREEN_PIXEL_SIZE;
	vec3 c = texture(screen, SCREEN_UV).rgb;
	float r = texture(screen, SCREEN_UV + o).r;
	float b = texture(screen, SCREEN_UV - o).b;
	COLOR = vec4(r, c.g, b, 1.0);
}"

var view := Rect2()          ## the room on the art frame
var k := 1                   ## screen px per art px (the game keeps it)
var dir := Vector2.ZERO      ## from the player toward what hit (zero: unknown, all sides alike)
var hits := 0
var pulse: ColorRect
var _copy: BackBufferCopy
var _at := -100000           ## msec of the last hit


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 2   # over the room and the slow wash, under the HUD (hearts keep their colour)
	visible = false


## The pulse's rect behind its own copy of the screen (the Slow motion wash reads the screen
## too; without the copy the pulse would show the room from before the wash). The game adds it
## to the art frame, before this node.
func make_pulse() -> BackBufferCopy:
	_copy = BackBufferCopy.new()
	_copy.name = "HurtPulse"
	_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_copy.z_index = 2
	_copy.visible = false
	pulse = ColorRect.new()
	pulse.position = view.position
	pulse.size = view.size
	pulse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	pulse.material = mat
	_copy.add_child(pulse)
	return _copy


## A hit landed; `toward` points from the player to its source (any length, zero if unknown).
func hit(toward: Vector2) -> void:
	dir = toward.normalized() if toward.length() > 0.001 else Vector2.ZERO
	hits += 1
	_at = Time.get_ticks_msec()
	visible = true
	queue_redraw()


func age_msec(now: int) -> int:
	return now - _at


## The vignette's strength at `now`, 1 (just hit) .. 0.
func level(now: int) -> float:
	var life := CALM if SaveGame.reduce_flashing() else VIGNETTE
	return clampf(1.0 - age_msec(now) / (life * 1000.0), 0.0, 1.0)


## How much of the vignette a side takes (`side`: its outward normal): all of it on the hit's
## side, a third on the others.
func side_weight(side: Vector2) -> float:
	if dir == Vector2.ZERO:
		return 0.7
	return 0.33 + 0.67 * maxf(0.0, dir.dot(side))


## The channel split at `now`, art px (0 outside the pulse and under reduce_flashing).
func split(now: int) -> int:
	var a := age_msec(now)
	if a < 0 or a >= PULSE_MS or SaveGame.reduce_flashing():
		return 0
	return 2 if a < PULSE_MS / 2 else 1


## The camera's shake at `now`, art px: away from the hit first, then back and forth, damped.
## Scaled by the shake setting (which reduce_flashing caps). No RNG.
func shake(now: int) -> Vector2:
	var a := age_msec(now)
	if a < 0 or a >= SHAKE_MS:
		return Vector2.ZERO
	var mult := Settings.shake_mult()
	var amp := SHAKE_PX * (1.0 - float(a) / SHAKE_MS) * mult
	var axis := -dir if dir != Vector2.ZERO else Vector2(0.7, -0.7)
	var swing := 1.0 if (a / 45) % 2 == 0 else -0.6
	return (axis * amp * swing).round()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	var s := split(now)
	if _copy != null:
		_copy.visible = s > 0
		if s > 0:
			var d := dir if dir != Vector2.ZERO else Vector2.RIGHT
			(pulse.material as ShaderMaterial).set_shader_parameter(&"shift", d * float(s * k))
	if not visible:
		return
	if level(now) <= 0.0:
		visible = false
		return
	queue_redraw()


func _draw() -> void:
	var now := Time.get_ticks_msec()
	var lv := level(now)
	if lv <= 0.0:
		return
	var red := KitArt.c("red", 2)
	var sides := [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
	if SaveGame.reduce_flashing():
		for s: Vector2 in sides:
			_band(s, 0, 3, KitArt.alpha(red, 0.4 * side_weight(s)))
		return
	var alphas := [0.75, 0.55, 0.36, 0.18]
	for i in alphas.size():
		for s: Vector2 in sides:
			_band(s, i * STEP, STEP, KitArt.alpha(red, float(alphas[i]) * lv * side_weight(s)))


## One flat band along a side of the view, `inset` px in and `w` px thick.
func _band(side: Vector2, inset: int, w: int, col: Color) -> void:
	var r := view
	if side == Vector2.UP:
		draw_rect(Rect2(r.position.x, r.position.y + inset, r.size.x, w), col)
	elif side == Vector2.DOWN:
		draw_rect(Rect2(r.position.x, r.end.y - inset - w, r.size.x, w), col)
	elif side == Vector2.LEFT:
		draw_rect(Rect2(r.position.x + inset, r.position.y, w, r.size.y), col)
	else:
		draw_rect(Rect2(r.end.x - inset - w, r.position.y, w, r.size.y), col)
