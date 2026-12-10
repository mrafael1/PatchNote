class_name TeleportFx
extends Node2D
## M116 (owner 2026-12-10): the player's teleport. A scan line runs down the sprite (out: what is
## above it is gone; in: what is above it is there), the row under the line lit in cyan, a column
## of light over the pad's spot and pixel motes rising in it. A child of the world at the player's
## feet; it puts a small shader on the player's KitActor for its own time and takes it off after
## (out: the sprite stays hidden until an `in` shows it again). Real time. Presentation only: the
## game decides when the player leaves; no RNG (the motes are a fixed pattern).
## reduce_flashing: the sprite fades out / in, no line, no column, no motes.

const TIME := 0.35           ## seconds one way
const TOP := -51.0           ## the sprite's top over the feet, world px (the scan starts above it)
const FOOT := 21.0           ## ...and under them: the shadow goes last
const MOTES := 9
const SHADER := "shader_type canvas_item;
uniform float cut = -1000.0;
uniform float sign_of = 1.0;
uniform float band = 6.0;
uniform float fade = 1.0;
uniform vec4 lit : source_color = vec4(1.0);
varying float ly;
void vertex() {
	ly = VERTEX.y;
}
void fragment() {
	float d = (floor(ly / 3.0) * 3.0 - cut) * sign_of;
	if (d < 0.0) {
		discard;
	}
	if (d < band) {
		COLOR.rgb = mix(lit.rgb, vec3(1.0), step(d, band * 0.5));
	}
	COLOR.a *= fade;
}"

var kit: CanvasItem          ## the player's sprite (null: only the column and the motes)
var out := true
var delay := 0.0             ## seconds before it starts (the wipe over an arrival)
var _t0 := 0.0
var _calm := false
var _mat: ShaderMaterial


static func play(parent: Node, at: Vector2, p_kit: CanvasItem, p_out: bool, p_delay := 0.0) -> TeleportFx:
	var fx := TeleportFx.new()
	fx.name = "TeleportFx"
	fx.position = at
	fx.kit = p_kit
	fx.out = p_out
	fx.delay = p_delay
	parent.add_child(fx)
	return fx


func _ready() -> void:
	_t0 = _now() + delay
	_calm = SaveGame.reduce_flashing()
	z_index = 20
	if is_instance_valid(kit):
		var sh := Shader.new()
		sh.code = SHADER
		_mat = ShaderMaterial.new()
		_mat.shader = sh
		_mat.set_shader_parameter(&"lit", KitArt.c("cyan", 3))
		kit.material = _mat
		_apply(0.0)


## 0..1 through the scan.
func part() -> float:
	return clampf((_now() - _t0) / TIME, 0.0, 1.0)


func _apply(u: float) -> void:
	if _mat == null:
		return
	if _calm:
		_mat.set_shader_parameter(&"cut", -100000.0)
		_mat.set_shader_parameter(&"band", 0.0)
		_mat.set_shader_parameter(&"fade", 1.0 - u if out else u)
		return
	# The line goes down the sprite, in the sprite's own px (the KitActor is the player's child).
	var y := lerpf(TOP, FOOT, u)
	_mat.set_shader_parameter(&"cut", y)
	_mat.set_shader_parameter(&"sign_of", 1.0 if out else -1.0)
	_mat.set_shader_parameter(&"band", 0.0 if (u <= 0.0 and not out) else 6.0)
	if not out and u <= 0.0:
		_mat.set_shader_parameter(&"cut", -100000.0)   # not there yet


func _process(_delta: float) -> void:
	var u := part()
	_apply(u)
	queue_redraw()
	if u >= 1.0 and _now() - _t0 >= TIME + 0.12:
		_done()


func _done() -> void:
	if is_instance_valid(kit) and kit.material == _mat and not out:
		kit.material = null
	queue_free()


func _exit_tree() -> void:
	# An arrival never leaves the sprite cut; a departure keeps it hidden for whoever swaps the room.
	if not out and is_instance_valid(kit) and kit.material == _mat:
		kit.material = null


func _draw() -> void:
	if _calm:
		return
	var t := _now() - _t0
	if t < 0.0:
		return
	var u := clampf(t / TIME, 0.0, 1.0)
	var cy := KitArt.ramp("cyan")
	var px := 3.0
	# The column: wide and faint, then two bright rails that close in as the scan ends.
	var a := sin(u * PI)
	var half := 9.0 * px
	draw_rect(Rect2(-half, TOP, half * 2.0, FOOT - TOP - 6.0), KitArt.alpha(cy[3], 0.22 * a))
	for sx: float in [-half, half - px]:
		draw_rect(Rect2(sx, TOP, px, FOOT - TOP - 6.0), KitArt.alpha(cy[4], 0.7 * a))
	# The scan line itself.
	var y := floorf(lerpf(TOP, FOOT, u) / px) * px
	draw_rect(Rect2(-half - px, y, half * 2.0 + px * 2.0, px), KitArt.alpha(Color.WHITE, minf(1.0, a * 1.6)))
	draw_rect(Rect2(-half - px, y + px, half * 2.0 + px * 2.0, px), KitArt.alpha(cy[2], 0.6 * a))
	# The motes: square pixels rising in the column, each on its own lane and phase.
	for i in MOTES:
		var lane := (float((i * 5) % MOTES) / float(MOTES - 1) - 0.5) * (half * 2.0 - px * 2.0)
		var ph := fposmod(t * 1.9 + float(i) * 0.37, 1.0)
		var my := floorf(lerpf(FOOT - 8.0, TOP, ph) / px) * px
		var s := px * (2.0 if i % 3 == 0 else 1.0)
		draw_rect(Rect2(floorf(lane / px) * px, my, s, s), KitArt.alpha(cy[4] if i % 2 == 0 else cy[3], (1.0 - ph) * a))


## Wall-clock seconds: the game's own clock stands still while the player is scanned away.
func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
