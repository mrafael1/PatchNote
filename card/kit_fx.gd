class_name KitFx
extends Node2D
## M71a (PLAN 0.16): a one-shot kit effect in the world (a muzzle flash, a hit spark, a death
## poof, a blast): it plays its frames once on real time and frees itself. Presentation only.

const PX := 3.0

var frames: Array[Texture2D] = []
var fps := 16.0
var centered := true
var drift := Vector2.ZERO    ## M73: world px a second it moves (a rising icon)
var _age := 0.0


## An effect from a kit sprite's frames, at a world point. `flip` mirrors it; a muzzle flash
## (centered = false) grows from its left-centre.
static func play(parent: Node, sprite: String, at: Vector2, p_fps := 16.0, flip := false, p_centered := true) -> KitFx:
	var fx := KitFx.new()
	for f in KitArt.frames(sprite):
		fx.frames.append(KitArt.tex(sprite, f, false, flip))
	fx.fps = p_fps
	fx.centered = p_centered
	fx.position = at.round()
	fx.scale.x = 1.0
	fx.z_index = 20
	fx.set_meta(&"flip", flip)
	parent.add_child(fx)
	return fx


## A blast ring of `radius` world px (the bomb's), four frames.
static func blast(parent: Node, at: Vector2, radius: float) -> KitFx:
	var fx := KitFx.new()
	var r := maxi(6, roundi(radius / PX))
	for f in 4:
		fx.frames.append(KitArt.tex_of("blast|%d|%d" % [r, f], func() -> KitBuf: return _blast_buf(r, f)))
	fx.fps = 14.0
	fx.position = at.round()
	fx.z_index = 20
	parent.add_child(fx)
	return fx


## M73: a small ring of `r` art px in a ramp's colours (a teleport's landing), four frames.
static func ring(parent: Node, at: Vector2, r: int, ramp_name: String) -> KitFx:
	var fx := KitFx.new()
	for f in 4:
		fx.frames.append(KitArt.tex_of("ringfx|%s|%d|%d" % [ramp_name, r, f], func() -> KitBuf: return KitMods.ring_burst(r, f, ramp_name)))
	fx.fps = 16.0
	fx.position = at.round()
	fx.z_index = 20
	parent.add_child(fx)
	return fx


## M73: one picture rising from a point for `seconds` (a crate's buff icon).
static func rise(parent: Node, tex: Texture2D, at: Vector2, seconds := 0.7) -> KitFx:
	var fx := KitFx.new()
	fx.fps = 10.0
	for i in maxi(1, roundi(seconds * fx.fps)):
		fx.frames.append(tex)
	fx.drift = Vector2(0, -42)
	fx.position = at.round()
	fx.z_index = 20
	parent.add_child(fx)
	return fx


static func _blast_buf(r: int, f: int) -> KitBuf:
	var b := KitBuf.new(r * 2 + 2, r * 2 + 2)
	var c := r + 1.0
	var rr: float = r * [0.45, 0.7, 0.9, 1.0][f]
	var gold := KitArt.ramp("gold")
	var orange := KitArt.ramp("orange")
	match f:
		0:
			b.disc(c, c, rr, gold[4]).disc(c, c, rr * 0.7, Color.WHITE)
		1:
			b.disc(c, c, rr, orange[3]).disc(c, c, rr - 2, gold[3]).disc(c, c, rr * 0.55, gold[4])
		2:
			b.disc(c, c, rr, orange[2]).disc(c, c, rr - 2, orange[3]).disc(c, c, rr - 5, KitBuf.CLEAR)
		_:
			b.disc(c, c, rr, orange[1]).disc(c, c, rr - 2, KitBuf.CLEAR)
			for j in b.h:
				for i in b.w:
					if (i + j) % 2 == 0:
						b.put(i, j, KitBuf.CLEAR)
	return b


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _process(delta: float) -> void:
	_age += delta
	position += drift * delta
	if int(_age * fps) >= frames.size():
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var i := mini(int(_age * fps), frames.size() - 1)
	if i < 0 or frames[i] == null:
		return
	var size := frames[i].get_size() * PX
	if centered:
		draw_texture_rect(frames[i], Rect2((-size / 2.0).round(), size), false)
	else:
		var flip: bool = get_meta(&"flip", false)
		draw_texture_rect(frames[i], Rect2(Vector2(-size.x if flip else 0.0, -roundf(size.y / 2.0)), size), false)
