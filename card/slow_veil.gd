class_name SlowVeil
extends Node2D
## M71c.2 (owner 2026-12-03): what the screen does while Slow motion runs, over the game view
## only (art px; its origin is the art frame's): the room loses its colour to a violet tint (a
## rect in the world with a screen-reading shader, under the player and the player's shots so
## they keep their colours), a pixel frame closes in from the view's edges in three flat steps,
## a few specks drift, and enemy shots leave short afterimages. In over IN seconds, out over
## OUT (real time). The frame pulses when the meter is nearly empty.
## reduce_flashing: a flat mild tint, nothing else. Presentation only: no RNG stream (the
## specks are a fixed pattern on the clock), nothing reads it back.

const IN := 0.1
const OUT := 0.15
const STEP := 7              ## art px a frame step is wide when fully in
const LOW := 0.25            ## the meter under this: the frame pulses
const SPECKS := 26
const SHADER := "shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float amount = 0.0;
uniform vec3 tint = vec3(1.0);
void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 grey = mix(vec3(g), tint * (g * 1.5 + 0.03), 0.55);
	COLOR = vec4(mix(c, grey, amount * 0.85), 1.0);
}"

var on := false              ## Slow motion runs now (the game sets it every frame)
var meter := 1.0
var level := 0.0             ## 0 (nothing) .. 1 (fully in)
var view := Rect2()          ## the room on the art frame
var world_px := 3.0          ## world px per art px
var tint: ColorRect          ## the rect in the world (the game adds it)
var _last := -1


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 2


## The world's rect: `size` world px from the room's origin.
func make_tint(size: Vector2) -> ColorRect:
	tint = ColorRect.new()
	tint.name = "SlowTint"
	tint.size = size
	tint.z_index = 1
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tint.visible = false
	return tint


func shown() -> bool:
	return level > 0.0


## The frame's step width now (art px).
func step_px(now_msec: int) -> int:
	var w := roundi(STEP * level)
	if on and meter < LOW and (now_msec / 150) % 2 == 0:
		w += 1
	return w


## Moves the level by `real` seconds toward what `on` asks.
func advance(real: float) -> void:
	level = clampf(level + real / (IN if on else -OUT), 0.0, 1.0)
	_apply()


func _apply() -> void:
	if tint == null:
		return
	tint.visible = level > 0.0
	var violet := KitArt.c("violet", 3)
	if SaveGame.reduce_flashing():
		tint.material = null
		tint.color = KitArt.alpha(violet, 0.16 * level)
		return
	if tint.material == null:
		var sh := Shader.new()
		sh.code = SHADER
		var mat := ShaderMaterial.new()
		mat.shader = sh
		tint.material = mat
	(tint.material as ShaderMaterial).set_shader_parameter(&"amount", level)
	(tint.material as ShaderMaterial).set_shader_parameter(&"tint", Vector3(violet.r, violet.g, violet.b))


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if _last >= 0:
		advance(mini(now - _last, 50) / 1000.0)
	_last = now
	if level > 0.0 or visible:
		visible = level > 0.0
		queue_redraw()


func _draw() -> void:
	if level <= 0.0 or SaveGame.reduce_flashing():
		return
	var now := Time.get_ticks_msec()
	var t := now / 1000.0
	# Enemy shots: three afterimages behind each.
	for s in get_tree().get_nodes_in_group(&"enemy_projectile"):
		var shot := s as Node2D
		var vel: Variant = shot.get(&"velocity") if shot != null else null
		if shot == null or not vel is Vector2 or (vel as Vector2) == Vector2.ZERO:
			continue
		var at := view.position + shot.global_position / world_px
		var back := -(vel as Vector2).normalized()
		for j in range(1, 4):
			draw_rect(Rect2((at + back * (j * 3.0)).round() - Vector2(1, 1), Vector2(2, 2)), KitArt.alpha(KitArt.c("red", 3), (0.6 - j * 0.15) * level))
	# Specks: a fixed pattern, drifting slowly down and across.
	for i in SPECKS:
		var x := fposmod(i * 0.618034 * view.size.x + t * (2.0 + i % 3), view.size.x)
		var y := fposmod(i * 0.381966 * view.size.y * 1.7 + t * (5.0 + (i % 4) * 2.0), view.size.y)
		draw_rect(Rect2(view.position + Vector2(floorf(x), floorf(y)), Vector2(1, 2 if i % 3 == 0 else 1)), KitArt.alpha(KitArt.c("violet", 4), 0.45 * level))
	# The frame: three flat steps, the outer one the darkest.
	var w := step_px(now)
	if w <= 0:
		return
	var alphas := [0.72, 0.46, 0.22]
	for i in 3:
		var r := view.grow(-float(i * w))
		var col := KitArt.alpha(KitArt.c("violet", 0), float(alphas[i]))
		draw_rect(Rect2(r.position, Vector2(r.size.x, w)), col)
		draw_rect(Rect2(r.position.x, r.end.y - w, r.size.x, w), col)
		draw_rect(Rect2(r.position.x, r.position.y + w, w, r.size.y - w * 2), col)
		draw_rect(Rect2(r.end.x - w, r.position.y + w, w, r.size.y - w * 2), col)
