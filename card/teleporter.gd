class_name Teleporter
extends Node2D
## M89.2 (owner 2026-12-06): after a stage's boss, the way on is a teleporter in the boss room (the
## old far door to the armory is gone). M116 (owner 2026-12-10): a piece of hardware, not a flat
## oval: a copper pad seen from above-front (a dark base with four feet, a copper rim, concentric
## circuit rings in cyan with four copper spokes, a core that glows), pixel motes rising off it
## and a faint column of light. Two states: unpowered (`powered` false: the rings dark, a slow red
## standby light, no motes) and powered (the rings chase outward, the core pulses). In the boss
## room it warps in (grows from a dot) then powers up, a yellow arrow and its tag (`tag`; "" none)
## bobbing above. Art px, its origin the pad's middle. Under reduce_flashing: no warp-in, no chase,
## no pulse, no bob, no motes. Presentation only: CardGame owns the spot, the reach and the take.

const WARP := 0.35          ## seconds the pad takes to open
const POWER := 0.3          ## ...then to light up
const PAD_W := 34
const PAD_H := 14
const MOTES := 7

var powered := true
var tag := "NEXT STAGE"
var warp_in := true         ## false: it is just there (the armory's)
var _t0 := 0.0
var _calm := false


func _ready() -> void:
	_t0 = RunState.real_time()
	_calm = SaveGame.reduce_flashing()
	z_index = 5


func _process(_delta: float) -> void:
	queue_redraw()


## True once it stands and its rings are lit.
func lit() -> bool:
	return powered and (_calm or not warp_in or RunState.real_time() - _t0 >= WARP + POWER)


## Rows of an ellipse w x h (art px) centred on `c`, in colour `col`.
func _oval(c: Vector2i, w: int, h: int, col: Color) -> void:
	if w <= 0 or h <= 0:
		return
	var a := w / 2.0
	var b := h / 2.0
	for y in h:
		var dy := (y + 0.5 - b) / b
		var half := roundi(a * sqrt(maxf(0.0, 1.0 - dy * dy)))
		if half > 0:
			draw_rect(Rect2(c.x - half, c.y - h / 2 + y, half * 2, 1), col)


func _draw() -> void:
	var t := RunState.real_time() - _t0
	var open := 1.0 if _calm or not warp_in else clampf(t / WARP, 0.0, 1.0)
	var cy := KitArt.ramp("cyan")
	var cu := KitArt.ramp("orange")
	var gd := KitArt.ramp("gold")
	var k := KitArt.ink()
	var on := lit()
	var w := maxi(2, roundi(PAD_W * open))
	var h := maxi(2, roundi(PAD_H * open))
	# The base: a dark slab 3 px thick under the plate, four copper feet.
	_oval(Vector2i(0, 4), w + 4, h + 4, k)
	_oval(Vector2i(0, 3), w + 2, h + 2, KitArt.c("ink", 2))
	if open >= 1.0:
		for fx: int in [-PAD_W / 2 - 1, PAD_W / 2 - 2]:
			draw_rect(Rect2(fx, 2, 3, 5), k)
			draw_rect(Rect2(fx + 1, 3, 1, 3), cu[2])
	# The plate: a copper rim, a dark deck, the rings.
	_oval(Vector2i.ZERO, w + 2, h + 2, k)
	_oval(Vector2i.ZERO, w, h, cu[1])
	_oval(Vector2i(0, -1), w, h - 1, cu[2])
	_oval(Vector2i(0, -1), w - 2, h - 3, cu[3])
	_oval(Vector2i.ZERO, w - 4, h - 3, k)
	_oval(Vector2i.ZERO, w - 6, h - 4, KitArt.c("ink", 1))
	if open < 1.0:
		_oval(Vector2i.ZERO, w - 10, h - 6, cy[3])
		return
	# Three circuit rings; powered, a bright step runs from the core outward (6 fps).
	var step := -1 if _calm or not on else int(t * 6.0) % 4
	var rings := [[PAD_W - 8, PAD_H - 5], [PAD_W - 16, PAD_H - 8], [PAD_W - 24, PAD_H - 11]]
	for i in 3:
		var rw: int = rings[i][0]
		var rh: int = rings[i][1]
		var col: Color = cy[0]
		if on:
			col = Color.WHITE if step == 2 - i else cy[2 if i == 0 else 3]
		_oval(Vector2i.ZERO, rw, rh, col)
		_oval(Vector2i.ZERO, rw - 4, rh - 2, KitArt.c("ink", 1) if i < 2 else (cy[4] if on else cy[1]))
	# Four copper spokes with a pad at the rim (the traces that feed the rings).
	for sx: int in [-1, 1]:
		draw_rect(Rect2(sx * 7 - (0 if sx < 0 else 1), 0, 2, 1), cu[3])
		draw_rect(Rect2(sx * (PAD_W / 2 - 4) - (0 if sx < 0 else 1), 0, 2, 1), cu[4] if on else cu[2])
	draw_rect(Rect2(0, -PAD_H / 2 + 2, 1, 2), cu[3])
	draw_rect(Rect2(0, PAD_H / 2 - 3, 1, 2), cu[3])
	# The status light on the rim's front: red standby, mint when it runs.
	var blink := _calm or int(t * 2.0) % 2 == 0
	draw_rect(Rect2(-2, PAD_H / 2, 4, 3), k)
	draw_rect(Rect2(-1, PAD_H / 2 + 1, 2, 1), KitArt.c("mint", 3) if on else (KitArt.c("red", 3) if blink else KitArt.c("red", 1)))
	if not on:
		return
	# The column of light and the motes rising in it (a fixed pattern; none under reduce_flashing).
	draw_rect(Rect2(-PAD_W / 2 + 6, -30, PAD_W - 12, 30), KitArt.alpha(cy[3], 0.16))
	draw_rect(Rect2(-PAD_W / 2 + 10, -30, PAD_W - 20, 30), KitArt.alpha(cy[4], 0.14))
	if not _calm:
		for i in MOTES:
			var lane := -PAD_W / 2 + 7 + ((i * 3) % MOTES) * (PAD_W - 15) / (MOTES - 1)
			var ph := fposmod(t * 0.9 + float(i) * 0.29, 1.0)
			var my := -roundi(ph * 30.0)
			draw_rect(Rect2(lane, my, 2 if i % 3 == 0 else 1, 2 if i % 3 == 0 else 1), KitArt.alpha(cy[4] if i % 2 == 0 else cy[3], 1.0 - ph))
	if tag == "":
		return
	var bob := 0 if _calm else int(round(sin(t * 5.0) * 2.0))
	_arrow(Vector2i(0, -34 + bob), gd, k)
	var label := tag
	var tex := KitArt.tex_of("tele_tag|%s|%s" % [label, gd[3].to_html()], func() -> KitBuf: return KitSlots.tag(label, gd[3]))
	draw_texture(tex, Vector2(-roundf(tex.get_width() / 2.0), -56 + bob))


## A yellow arrow pointing down at the pad, its tip at `tip`.
func _arrow(tip: Vector2i, gd: Array, k: Color) -> void:
	for y in 7:
		var half := 6 - y
		draw_rect(Rect2(tip.x - half - 1, tip.y - y - 1, half * 2 + 3, 1), k)
		draw_rect(Rect2(tip.x - half, tip.y - y - 1, half * 2 + 1, 1), gd[3] if y > 1 else gd[2])
	draw_rect(Rect2(tip.x - 3, tip.y - 14, 7, 8), k)
	draw_rect(Rect2(tip.x - 2, tip.y - 13, 5, 7), gd[3])
