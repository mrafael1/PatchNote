class_name BootFx
extends Node2D
## M92 (a mockup), M92.2 (owner 2026-12-07: "install effect was perfect"; the game plays it as a
## module seats, CardGame._on_seated): the
## whole screen answering a module going into the board, a "hardware boot" on top of the slot's
## own pop and wave. Over the whole art frame (art px; its origin is the frame's):
## - a crisp micro-flash (FLASH seconds, a low white lift, never a full white frame);
## - the red and blue channels pulled apart toward the screen's edges (EDGE art px at the rim,
##   nothing in the middle), easing out over SPLIT seconds;
## - one horizontal scan bar sweeping top to bottom in the module's colour (SWEEP seconds), the
##   rows inside it nudged sideways by a pixel, a faint trail of scanlines behind it.
## One rect with a screen-reading shader behind its own back-buffer copy. Real time, nothing
## stops, no RNG. reduce_flashing: only a thin steady line crossing the frame; no flash, no split.

const FLASH := 0.06
const SPLIT := 0.24
const SWEEP := 0.42
const SWEEP_FROM := 0.04
const EDGE := 3.0            ## art px the channels part at the frame's rim
const BAR := 3.0            ## art px the scan bar is tall
const SHADER := "shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float flash = 0.0;
uniform float edge = 0.0;
uniform float sweep = -1.0;
uniform float bar = 0.02;
uniform float px = 1.0;
uniform vec3 tint = vec3(1.0);
void fragment() {
	vec2 from_mid = UV - vec2(0.5);
	vec2 uv = SCREEN_UV;
	float in_bar = (sweep >= 0.0) ? step(abs(UV.y - sweep), bar) : 0.0;
	uv.x += in_bar * px * SCREEN_PIXEL_SIZE.x;
	vec2 o = from_mid * 2.0 * edge * px * SCREEN_PIXEL_SIZE;
	o = floor(o / (px * SCREEN_PIXEL_SIZE) + 0.5) * (px * SCREEN_PIXEL_SIZE);
	vec3 c = vec3(texture(screen, uv + o).r, texture(screen, uv).g, texture(screen, uv - o).b);
	float trail = (sweep >= 0.0 && UV.y < sweep) ? clamp(1.0 - (sweep - UV.y) * 5.0, 0.0, 1.0) : 0.0;
	float scan = step(0.5, fract(FRAGCOORD.y / (px * 2.0)));
	c = mix(c, c * 0.82, trail * scan);
	c = mix(c, tint, in_bar * 0.4);
	c += vec3(flash);
	COLOR = vec4(c, 1.0);
}"

var frame := Vector2(534, 300)   ## the art frame's size
var k := 1                       ## screen px per art px
var tint := Color.WHITE          ## the module's colour (the game's ramp, given by the caller)
var boots := 0
var rect: ColorRect
var _copy: BackBufferCopy
var _at := -100000


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 40
	_copy = BackBufferCopy.new()
	_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_copy.visible = false
	rect = ColorRect.new()
	rect.size = frame
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	rect.material = mat
	_copy.add_child(rect)
	add_child(_copy)


## A module went in: the boot plays, in `colour`.
func boot(colour: Color) -> void:
	tint = colour
	boots += 1
	_at = Time.get_ticks_msec()
	queue_redraw()


func age() -> float:
	return (Time.get_ticks_msec() - _at) / 1000.0


func running() -> bool:
	return age() < SWEEP_FROM + SWEEP


## The white lift at age `a`.
static func flash_at(a: float) -> float:
	return 0.2 * clampf(1.0 - a / FLASH, 0.0, 1.0) if a >= 0.0 else 0.0


## The channel split at the rim at age `a`, art px (whole steps: 3, 2, 1, 0).
static func edge_at(a: float) -> float:
	return ceilf(EDGE * clampf(1.0 - a / SPLIT, 0.0, 1.0)) if a >= 0.0 else 0.0


## The scan bar's place at age `a`, 0 (top) .. 1 (bottom); -1 when there is none.
static func sweep_at(a: float) -> float:
	var t := (a - SWEEP_FROM) / SWEEP
	return t if t >= 0.0 and t < 1.0 else -1.0


func _process(_delta: float) -> void:
	var a := age()
	var calm := SaveGame.reduce_flashing()
	_copy.visible = running() and not calm
	if _copy.visible:
		rect.size = frame
		var mat := rect.material as ShaderMaterial
		mat.set_shader_parameter(&"flash", flash_at(a))
		mat.set_shader_parameter(&"edge", edge_at(a))
		mat.set_shader_parameter(&"sweep", sweep_at(a))
		mat.set_shader_parameter(&"bar", BAR / 2.0 / frame.y)
		mat.set_shader_parameter(&"px", float(k))
		mat.set_shader_parameter(&"tint", Vector3(tint.r, tint.g, tint.b))
	if calm and a < SWEEP_FROM + SWEEP + 0.1:
		queue_redraw()


func _draw() -> void:
	if not SaveGame.reduce_flashing():
		return
	var s := sweep_at(age())
	if s >= 0.0:
		draw_rect(Rect2(0, roundf(s * frame.y), frame.x, 1), KitArt.alpha(tint, 0.5))
