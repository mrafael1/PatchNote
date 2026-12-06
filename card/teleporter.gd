class_name Teleporter
extends Node2D
## M89.2 (owner 2026-12-06): after a stage's boss, the way on is a teleporter in the boss room (the
## old far door to the armory is gone). Art px on the frame's UI layer, its origin the pad's middle:
## a pixel pad (dark rim, cyan ring, a bright core that pulses) with a yellow arrow bobbing above it
## and a "NEXT STAGE" tag. It warps in (grows from a dot) when it appears. Under reduce_flashing: no
## warp-in, no pulse, no bob. Presentation only: CardGame owns the spot, the reach and the take.

const WARP := 0.35          ## seconds the pad takes to open
const PAD_W := 26
const PAD_H := 10

var _t0 := 0.0
var _calm := false


func _ready() -> void:
	_t0 = RunState.real_time()
	_calm = SaveGame.reduce_flashing()
	z_index = 5


func _process(_delta: float) -> void:
	queue_redraw()


## Rows of an ellipse w x h (art px) centred on `c`, in colour `col`.
func _oval(c: Vector2i, w: int, h: int, col: Color) -> void:
	var a := w / 2.0
	var b := h / 2.0
	for y in h:
		var dy := (y + 0.5 - b) / b
		var half := roundi(a * sqrt(maxf(0.0, 1.0 - dy * dy)))
		if half > 0:
			draw_rect(Rect2(c.x - half, c.y - h / 2 + y, half * 2, 1), col)


func _draw() -> void:
	var t := RunState.real_time() - _t0
	var open := 1.0 if _calm else clampf(t / WARP, 0.0, 1.0)
	var cy := KitArt.ramp("cyan")
	var gd := KitArt.ramp("gold")
	var k := KitArt.ink()
	var w := maxi(2, roundi(PAD_W * open))
	var h := maxi(2, roundi(PAD_H * open))
	_oval(Vector2i(0, 1), w + 2, h + 2, k)
	_oval(Vector2i.ZERO, w, h, KitArt.c("ink", 2))
	_oval(Vector2i.ZERO, w - 4, h - 3, cy[2])
	var pulse := 0 if _calm else int(t * 6.0) % 4
	_oval(Vector2i.ZERO, w - 10, h - 5, cy[3] if pulse != 2 else Color.WHITE)
	if open < 1.0:
		return
	# A light column over the pad (two thin lines), then the arrow and its tag above.
	var col: Color = cy[3]
	col.a = 0.35
	draw_rect(Rect2(-PAD_W / 2 + 4, -26, PAD_W - 8, 26), col)
	var bob := 0 if _calm else int(round(sin(t * 5.0) * 2.0))
	_arrow(Vector2i(0, -30 + bob), gd, k)
	var tag := KitArt.tex_of("tele_tag|%s" % gd[3].to_html(), func() -> KitBuf: return KitSlots.tag("NEXT STAGE", gd[3]))
	draw_texture(tag, Vector2(-roundf(tag.get_width() / 2.0), -52 + bob))


## A yellow arrow pointing down at the pad, its tip at `tip`.
func _arrow(tip: Vector2i, gd: Array, k: Color) -> void:
	for y in 7:
		var half := 6 - y
		draw_rect(Rect2(tip.x - half - 1, tip.y - y - 1, half * 2 + 3, 1), k)
		draw_rect(Rect2(tip.x - half, tip.y - y - 1, half * 2 + 1, 1), gd[3] if y > 1 else gd[2])
	draw_rect(Rect2(tip.x - 3, tip.y - 14, 7, 8), k)
	draw_rect(Rect2(tip.x - 2, tip.y - 13, 5, 7), gd[3])
