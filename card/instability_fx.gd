class_name InstabilityFx
extends Node2D
## M145 (owner 2026-12-16, mockup v50 "recommended"): two looks over the room view, art px, its
## origin the art frame's (as HurtFx):
## - SYSTEM INSTABILITY: at 25% of the hearts or less (CardGame.in_danger), the room's outer 16 px
##   split their colour (red pulled outward, blue inward) in two flat steps: STEPS on the outer
##   6 px, then 1 px on the next 10. It spikes a step for SPIKE seconds on entry, and stays a step
##   stronger once BACKUP SAVE is spent (`no_net`). The middle of the room is never touched.
## - REBOOT, BACKUP SAVE's revive (`reboot`): for FREEZE seconds the room drops to a 4-tone ink
##   dither (a disc of KEEP_R art px round the unit keeps its colour), then the colour scans back
##   in from the top (a cyan line) over SCAN seconds; a floppy (BACKUP.SAV) pops above the unit,
##   its 4-step bar fills, then it breaks in four and falls away; a bone ring, three frames.
## One screen-reading shader (behind its own back-buffer copy, as HurtFx's pulse) does the split,
## the dither and the scan; this node draws the floppy, the bar, the shards and the ring.
## Real time. Presentation only: no RNG stream, nothing reads it back.
## reduce_flashing: a steady 1 px split on the outer 6 px; the reboot is the floppy, its bar and
## its pieces only (no dither, no scan, no ring).

const SPIKE := 0.5           ## seconds the split stays a step stronger after the hit into danger
const OUTER := 6.0           ## art px: the outer step's width...
const BAND := 16.0           ## ...and the whole band's
const FREEZE := 0.18         ## the reboot's still, ink-dithered moment (real seconds)
const SCAN := 0.3            ## ...then the colour scans back in over this
const LOAD := 0.3            ## the floppy's bar fills over this (from FREEZE)
const BREAK_AT := 0.5        ## the floppy breaks here...
const BREAK_S := 0.3         ## ...its pieces fall for this
const RING_AT := 0.2         ## the ring's three frames from here, RING_STEP apart
const RING_STEP := 0.05
const RING_R: Array[int] = [10, 18, 26]
const KEEP_R := 13.0         ## art px round the unit that keep their colour in the dither
const LIFT := 26.0           ## art px from the unit's middle up to the floppy's top
## The floppy, 11 x 11: k ink, g gold, s shutter, w label, (.) nothing.
const FLOPPY: Array[String] = ["kkkkkkkkkk.", "kgsskkssggk", "kgsskkssggk", "kgssssssggk", "kgggggggggk",
		"kgwwwwwwwgk", "kgwkkkkkwgk", "kgwwwwwwwgk", "kgwkkkwwwgk", "kgwwwwwwwgk", "kkkkkkkkkkk"]
const SHADER := "shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform vec2 size_art = vec2(1.0);
uniform float k = 1.0;
uniform vec2 steps = vec2(0.0);
uniform float mono = 0.0;
uniform float sweep = 0.0;
uniform vec2 keep_at = vec2(-999.0);
uniform float keep_r = 13.0;
uniform vec3 c0; uniform vec3 c1; uniform vec3 c2; uniform vec3 c3;
uniform vec3 line_hi; uniform vec3 line_lo;
const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
void fragment() {
	vec2 p = floor(UV * size_art);
	vec3 col = texture(screen, SCREEN_UV).rgb;
	float d = p.x; vec2 n = vec2(-1.0, 0.0);
	if (size_art.x - 1.0 - p.x < d) { d = size_art.x - 1.0 - p.x; n = vec2(1.0, 0.0); }
	if (p.y < d) { d = p.y; n = vec2(0.0, -1.0); }
	if (size_art.y - 1.0 - p.y < d) { d = size_art.y - 1.0 - p.y; n = vec2(0.0, 1.0); }
	float s = d < 6.0 ? steps.x : (d < 16.0 ? steps.y : 0.0);
	if (s > 0.0) {
		vec2 o = n * s * k * SCREEN_PIXEL_SIZE;
		col.r = texture(screen, SCREEN_UV + o).r;
		col.b = texture(screen, SCREEN_UV - o).b;
	}
	if (mono > 0.5 && p.y >= sweep) {
		float r = distance(p + 0.5, keep_at);
		bool kept = r < keep_r - 2.0 || (r < keep_r && mod(p.x + p.y, 2.0) < 1.0);
		if (!kept) {
			float l = dot(col, vec3(0.3, 0.55, 0.15)) * 3.4;
			float b = min(2.0, floor(l));
			float t = (BAYER[int(mod(p.y, 4.0)) * 4 + int(mod(p.x, 4.0))] + 0.5) / 16.0;
			float i = min(3.0, b + (l - b > t ? 1.0 : 0.0));
			col = i < 0.5 ? c0 : (i < 1.5 ? c1 : (i < 2.5 ? c2 : c3));
		}
		if (sweep > 0.0 && p.y < sweep + 1.0) { col = line_hi; }
		else if (sweep > 0.0 && p.y < sweep + 2.0) { col = line_lo; }
	}
	COLOR = vec4(col, 1.0);
}"

var view := Rect2()          ## the room on the art frame
var k := 1                   ## screen px per art px (the game keeps it)
var unit_at := Vector2.ZERO  ## the player's middle, art px on the frame (the game writes it)
var danger := false
var no_net := false          ## BACKUP SAVE was spent this run: the split is a step stronger
var reboots := 0
var rect: ColorRect
var _copy: BackBufferCopy
var _enter_at := -100000     ## msec danger began
var _reboot_at := -100000    ## msec of the last reboot
var _floppy_at := Vector2.ZERO


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 3   # the floppy over the shader's rect (z 2), under the HUD


## The shader's rect behind its own copy of the screen; the game adds it to the art frame before
## this node (as HurtFx.make_pulse).
func make_rect() -> BackBufferCopy:
	_copy = BackBufferCopy.new()
	_copy.name = "InstabilityRect"
	_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_copy.z_index = 2
	_copy.visible = false
	rect = ColorRect.new()
	rect.position = view.position
	rect.size = view.size
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter(&"size_art", view.size)
	var tones := [KitArt.c("ink", 0), KitArt.c("ink", 2), KitArt.c("ink", 4), KitArt.c("bone", 2)]
	for i in 4:
		var c: Color = tones[i]
		mat.set_shader_parameter(StringName("c%d" % i), Vector3(c.r, c.g, c.b))
	var hi := KitArt.c("cyan", 3)
	var lo := KitArt.c("cyan", 1)
	mat.set_shader_parameter(&"line_hi", Vector3(hi.r, hi.g, hi.b))
	mat.set_shader_parameter(&"line_lo", Vector3(lo.r, lo.g, lo.b))
	rect.material = mat
	_copy.add_child(rect)
	return _copy


## Danger on or off. True when it just came on (the game beeps then).
func set_danger(on: bool, now: int) -> bool:
	var began := on and not danger
	if began:
		_enter_at = now
	danger = on
	return began


## BACKUP SAVE fired: the reboot plays from `now`, the floppy over the unit where it stands.
func reboot(now: int) -> void:
	reboots += 1
	_reboot_at = now
	_floppy_at = (unit_at - Vector2(5, LIFT)).round()


## Seconds since the reboot began (negative or huge when none plays).
func reboot_age(now: int) -> float:
	return (now - _reboot_at) / 1000.0


func rebooting(now: int) -> bool:
	var a := reboot_age(now)
	return a >= 0.0 and a < BREAK_AT + BREAK_S


## The split's steps at `now`, art px: [outer 6 px, next 10 px]; [0, 0] when none.
func steps(now: int) -> Vector2:
	var calm := SaveGame.reduce_flashing()
	var a := reboot_age(now)
	if not calm and a >= 0.0 and a < FREEZE:
		return Vector2(3, 2)   # the reboot's still moment
	if not danger:
		return Vector2.ZERO
	if calm:
		return Vector2(1, 0)
	if now - _enter_at < SPIKE * 1000.0:
		return Vector2(3, 2)
	return Vector2(3, 1) if no_net else Vector2(2, 1)


## The dither's top edge at `now`, art px from the view's top (everything below it is ink), or -1
## when no dither shows.
func mono_from(now: int) -> float:
	var a := reboot_age(now)
	if SaveGame.reduce_flashing() or a < 0.0 or a >= FREEZE + SCAN:
		return -1.0
	if a < FREEZE:
		return 0.0
	return floorf((a - FREEZE) / SCAN * view.size.y)


## The floppy's bar at `now`: 0..4 segments lit, -1 when the floppy is not up.
func bar(now: int) -> int:
	var a := reboot_age(now)
	var from := 0.05 if SaveGame.reduce_flashing() else FREEZE
	if a < from or a >= BREAK_AT:
		return -1
	return mini(4, int((a - from) / LOAD * 4.0))


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	var st := steps(now)
	var mono := mono_from(now)
	var show := st != Vector2.ZERO or mono >= 0.0
	if _copy != null:
		_copy.visible = show
		if show:
			var mat := rect.material as ShaderMaterial
			mat.set_shader_parameter(&"k", float(k))
			mat.set_shader_parameter(&"steps", st)
			mat.set_shader_parameter(&"mono", 1.0 if mono >= 0.0 else 0.0)
			mat.set_shader_parameter(&"sweep", maxf(0.0, mono))
			mat.set_shader_parameter(&"keep_at", unit_at - view.position)
			mat.set_shader_parameter(&"keep_r", KEEP_R)
	visible = rebooting(now)
	if visible:
		queue_redraw()


func _draw() -> void:
	var now := Time.get_ticks_msec()
	var a := reboot_age(now)
	var calm := SaveGame.reduce_flashing()
	if not calm and a >= RING_AT and a < RING_AT + RING_STEP * 3:
		var f := mini(2, int((a - RING_AT) / RING_STEP))
		_ring(unit_at, RING_R[f], KitArt.c("bone", 3), f == 2)
	var b := bar(now)
	if b >= 0:
		var pop := a - (0.05 if calm else FREEZE) < 0.05
		_floppy(_floppy_at - Vector2(0, 1 if pop else 0), func(_c: int, _r: int) -> bool: return true)
		for i in 4:
			var at := _floppy_at + Vector2(-1 + i * 3, 13)
			draw_rect(Rect2(at, Vector2(3, 4)), KitArt.ink())
			draw_rect(Rect2(at + Vector2(1, 1), Vector2(2, 2)), KitArt.c("gold", 3) if i < b else KitArt.c("ink", 2))
	if a >= BREAK_AT and a < BREAK_AT + BREAK_S:
		var g := a - BREAK_AT
		var qs := [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
		for q in 4:
			var side: Vector2 = qs[q]
			if not shard_shown(g, q, calm):
				continue   # the last frames blink out
			var off := Vector2(roundf(side.x * (4.0 + g * 40.0)), roundf(-20.0 * g + 120.0 * g * g) + (2.0 if side.y > 0 else 0.0))
			_floppy(_floppy_at + off, func(c: int, r: int) -> bool:
				return (c < 5 if side.x < 0 else c >= 5) and (r < 5 if side.y < 0 else r >= 5))


## M145.2: floppy piece `q` at `g` seconds into its fall: it blinks out over the last frames
## (~15 Hz); under reduce_flashing (`calm`) it just goes at once, no blink.
static func shard_shown(g: float, q: int, calm: bool) -> bool:
	if g <= 0.2:
		return true
	return not calm and (int(g * 30.0) + q) % 2 == 0


func _floppy(at: Vector2, keep: Callable) -> void:
	var cols := {"k": KitArt.ink(), "g": KitArt.c("gold", 2), "s": KitArt.c("ink", 4), "w": KitArt.c("bone", 3)}
	for r in FLOPPY.size():
		var row := FLOPPY[r]
		for c in row.length():
			var ch := row[c]
			if ch == "." or not keep.call(c, r):
				continue
			draw_rect(Rect2(at + Vector2(c, r), Vector2.ONE), cols[ch])


## A one-pixel circle of radius `r` round `at` (every other pixel when `thin`).
func _ring(at: Vector2, r: int, col: Color, thin: bool) -> void:
	var n := ceili(TAU * r)
	var seen := {}
	for i in n:
		var p := (at + Vector2(cos(TAU * i / n), sin(TAU * i / n)) * r).round()
		if seen.has(p) or (thin and int(p.x + p.y) % 2 != 0):
			continue
		seen[p] = true
		draw_rect(Rect2(p, Vector2.ONE), col)
