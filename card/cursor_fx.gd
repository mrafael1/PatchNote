class_name CursorFx
extends Node2D
## M134: what the CURSOR module (mod_cursor.gd) shows in the room. While the pointer is a body on the
## floor: a dotted ring round it (cyan; gold while the drag holds something), so the player sees the
## pointer is in the room now (M135.1: the ring round the game's own pointer, GamePointer). A poke: a short spark of four rays at the pointer (none under
## reduce_flashing). Evolved: the box being drawn (a dashed lime rectangle from where the press began
## to the pointer) and, once let go, the box held a moment and fading (white edge first; under
## reduce_flashing lime only). A lifted enemy draws itself (its stars); a dragged pickup or crate too.
## Looks only: it reads the module and draws pixels; it changes nothing, draws no RNG.

const SPARK_S := 0.15     ## real seconds a poke's spark shows
const BOX_S := 0.4        ## ...the let-go box
const RING_PAD := 5.0     ## the ring sits this many art px outside the hit circle (clear of the body it touches)

var cursor: CardModule


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = 20
	add_to_group(&"card_cursor_fx")


func _process(_delta: float) -> void:
	queue_redraw()


## One art px (WORLD_PX world px) at art cell `p`.
func _pix(p: Vector2i, c: Color) -> void:
	var px := CardGame.WORLD_PX
	draw_rect(Rect2(Vector2(p) * px, Vector2(px, px)), c)


func _cell(w: Vector2) -> Vector2i:
	return Vector2i((w / CardGame.WORLD_PX).round())


func _draw() -> void:
	if cursor == null or cursor.game == null:
		return
	var calm := SaveGame.reduce_flashing()
	var now := RunState.real_time()
	var at: Vector2 = cursor.get(&"at")
	var cy := KitArt.ramp("cyan")
	var gd := KitArt.ramp("gold")
	var lm := KitArt.ramp("lime")
	# The body: a ring round the pointer in four arcs (a reticle), inked, one art px wide.
	if at != Vector2.INF:
		var grab := String(cursor.get(&"grab_kind")) != ""
		var c: Color = gd[4] if grab else cy[4]
		var shade: Color = KitArt.c("ink", 0)
		shade.a = 0.7
		var mid := _cell(at)
		var r := Tuning.card_cursor_radius / CardGame.WORLD_PX + RING_PAD
		var cells := {}
		for i in 96:
			var deg := fposmod(360.0 * float(i) / 96.0, 90.0)
			if deg < 20.0 or deg > 70.0:
				continue   # the gaps on the axes
			var a := TAU * float(i) / 96.0
			cells[mid + Vector2i(roundi(cos(a) * r), roundi(sin(a) * r))] = true
		for q: Vector2i in cells:
			_pix(q + Vector2i(1, 1), shade)
		for q: Vector2i in cells:
			_pix(q, c)
		# M135.1: no centre px any more: the game pointer (GamePointer, set A) marks the centre with its
		# own white dot, and the ring's gaps on the axes take the aim's four ticks.
	# The pokes' sparks.
	if not calm:
		for s: Array in cursor.get(&"sparks"):
			var age := now - float(s[1])
			if age < 0.0 or age > SPARK_S:
				continue
			var p := _cell(s[0] as Vector2)
			var hot: Color = Color.WHITE if age < SPARK_S * 0.5 else gd[4]
			var reach := 4 + int(age / SPARK_S * 4.0)
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
				var n := reach - (1 if d.x != 0 and d.y != 0 else 0)
				_pix(p + d * n, hot)
				_pix(p + d * (n + 1), hot)
				_pix(p + d * (n + 2), gd[3])
	# Evolved: the box being drawn.
	var from: Vector2 = cursor.get(&"box_from")
	if from != Vector2.INF:
		var to: Vector2 = at if at != Vector2.INF else cursor.get(&"_last_at")
		if to != Vector2.INF:
			_box(Rect2(from.min(to), (to - from).abs()), lm[4], 1.0, now)
	# ...and the box let go, a moment, fading.
	var t0 := float(cursor.get(&"last_box_t"))
	var age2 := now - t0
	if age2 >= 0.0 and age2 < BOX_S:
		var f := 1.0 - age2 / BOX_S
		var edge: Color = Color.WHITE if age2 < 0.08 and not calm else lm[4]
		_box(cursor.get(&"last_box") as Rect2, edge, f, now)


## A dashed rectangle (art px) round world rect `r`, `c` at `alpha`.
func _box(r: Rect2, c: Color, alpha: float, now: float) -> void:
	var a := _cell(r.position)
	var b := _cell(r.end)
	var col := c
	col.a = alpha
	var ph := 0 if SaveGame.reduce_flashing() else int(now * 10.0) % 3   # marching, steady under reduce_flashing
	for x in range(a.x, b.x + 1):
		if (x + ph) % 3 != 0:
			_pix(Vector2i(x, a.y), col)
			_pix(Vector2i(x, b.y), col)
	for y in range(a.y, b.y + 1):
		if (y + ph) % 3 != 0:
			_pix(Vector2i(a.x, y), col)
			_pix(Vector2i(b.x, y), col)
