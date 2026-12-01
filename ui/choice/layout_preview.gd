class_name LayoutPreview
extends Control
## M62c (PLAN v10 0.10.7, owner decision 6): a layout card's preview: the cabinet in layout
## `layout_id` drawn small in the kit (the backdrop, the body, the marquee, the screen, the band
## or the side column with the AI's camera and its bubble, the chat, the panel) around a
## TapePlayer playing the shared HUD tape in the small view, the current preset drawn over it.
## The rects are CabinetLayout's own for this control's size, so the card shows the real
## proportions. Presentation only: it reads no RNG and never touches the sim.

var layout_id: StringName = &"bottom"
var player: TapePlayer


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func setup(id: StringName, tape: Tape) -> void:
	layout_id = id if id in HudStyle.LAYOUTS else HudStyle.BOTTOM
	if tape == null:   # M64.3 (P2): the HUD only, an empty screen in the view
		if player != null:
			player.queue_free()
			player = null
		queue_redraw()
		return
	if player == null:
		player = TapePlayer.new()
		player.name = "Tape"
		add_child(player)
	player.look = TapePlayer.PIXEL
	player.hud = HudStyle.style
	player.zoom = 1.0
	player.tape = tape
	_place()
	queue_redraw()


func _notification(what: int) -> void:
	# M64.1: also on entering the tree (a size set before that sends no RESIZED).
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_ENTER_TREE:
		_place()
		queue_redraw()


## The small cabinet's rects (CabinetLayout's, for this control as the window; the panel shown).
func rects() -> Dictionary:
	var want := size if size.x > 1.0 and size.y > 1.0 else custom_minimum_size
	return CabinetLayout.layout_for(want, true, layout_id, Vector2.ZERO)


func _place() -> void:
	if player == null:
		return
	var v: Rect2 = rects().view
	player.position = v.position
	player.size = v.size


func _draw() -> void:
	var l := rects()
	var a: float = maxf(1.0, float(l.art))
	draw_texture_rect(CabinetArt.backdrop(a), Rect2(Vector2.ZERO, size), true)
	CabinetArt.draw9_rect(self, &"cab", l.frame, a)
	CabinetArt.draw9_rect(self, &"marq", l.marquee, a)
	CabinetArt.draw9_rect(self, &"scr", (l.view as Rect2).grow(5.0 * a), a)
	if player == null:
		_draw_screen(l.view as Rect2, a)
	CabinetArt.draw9_rect(self, &"chat", l.chat, a)
	_lines(l.chat as Rect2, a, 6, CabinetArt.c(&"c_text"))
	if l.has("column"):   # M64.14: the AI's column (SIDE, LEFT)
		CabinetArt.draw9_rect(self, &"deck", l.column, a)
	if (l.deck as Rect2).size.y >= 1.0:
		CabinetArt.draw9_rect(self, &"deck", l.deck, a)
	if l.has("pdeck") and l.pdeck != l.deck:
		CabinetArt.draw9_rect(self, &"deck", l.pdeck, a)
	var hb: Rect2 = l.host
	CabinetArt.draw9_rect(self, &"host", hb, a)
	# The AI in its camera: a mint body with two eyes.
	var body := Rect2(hb.get_center() - Vector2(7, 5) * a, Vector2(14, 12) * a)
	draw_rect(body.grow(a), CabinetArt.c(&"ink"))
	draw_rect(body, CabinetArt.c(&"mint"))
	draw_rect(Rect2(body.position + Vector2(3, 4) * a, Vector2(2, 3) * a), CabinetArt.c(&"ink"))
	draw_rect(Rect2(body.position + Vector2(9, 4) * a, Vector2(2, 3) * a), CabinetArt.c(&"ink"))
	CabinetArt.draw9_rect(self, &"bubble", l.cap, a)
	_lines(l.cap as Rect2, a, 2, CabinetArt.c(&"plum_d"))
	if l.has("vitals"):
		CabinetArt.draw9_rect(self, &"kill_plate", l.vitals, a)


## M64.3 (P2, no tape): the empty arena on the screen: its floor, the player, and the HUD's
## pieces where they sit now (the plates on their corners, the hearts and the ring on the player).
func _draw_screen(v: Rect2, a: float) -> void:
	draw_rect(v, CabinetArt.c(&"night"))
	var step := maxf(4.0 * a, v.size.x / 16.0)
	var x := v.position.x + step
	while x < v.end.x - 1.0:
		draw_rect(Rect2(x, v.position.y, maxf(1.0, a * 0.5), v.size.y), Color(CabinetArt.c(&"base"), 0.5))
		x += step
	var y := v.position.y + step
	while y < v.end.y - 1.0:
		draw_rect(Rect2(v.position.x, y, v.size.x, maxf(1.0, a * 0.5)), Color(CabinetArt.c(&"base"), 0.5))
		y += step
	var c := v.get_center().round()
	var body := Rect2(c - Vector2(4, 4) * a, Vector2(8, 8) * a)
	draw_rect(body.grow(a), CabinetArt.c(&"ink"))
	draw_rect(body, CabinetArt.c(&"mint"))
	for corner: StringName in HudStyle.CORNERS:
		var n := 0
		for p in HudStyle.PLACED:
			if p != HudStyle.AMMO and HudStyle.assigned(p) == corner:
				n += 1
		if n == 0:
			continue
		var w := (10.0 + 14.0 * n) * a
		var h := 9.0 * a
		var left := corner == HudStyle.PLATE_TL or corner == HudStyle.PLATE_BL
		var up := corner == HudStyle.PLATE_TL or corner == HudStyle.PLATE_TR
		var r := Rect2(v.position.x + 3.0 * a if left else v.end.x - 3.0 * a - w, v.position.y + 3.0 * a if up else v.end.y - 3.0 * a - h, w, h)
		CabinetArt.draw9_rect(self, &"kill_plate", r, maxf(1.0, a * 0.5))
	if HudStyle.assigned(HudStyle.HP) == HudStyle.ON_PLAYER:
		for i in 3:
			draw_rect(Rect2(c + Vector2(-7 + 5 * i, -9) * a, Vector2(3, 3) * a), CabinetArt.c(&"pink_hi"))


## A few rows of "text" inside r: thin bars of uneven length.
func _lines(r: Rect2, a: float, n: int, col: Color) -> void:
	var inner := r.grow(-5.0 * a)
	if inner.size.x <= 4.0 * a or inner.size.y <= 2.0 * a:
		return
	var step := maxf(4.0 * a, inner.size.y / float(n + 1))
	for i in n:
		var y := inner.position.y + step * (i + 0.6)
		if y + 2.0 * a > inner.end.y:
			break
		var w: float = inner.size.x * float([0.9, 0.6, 0.8, 0.45, 0.7, 0.55][i % 6])
		draw_rect(Rect2(inner.position.x, y, w, maxf(1.0, 1.5 * a)), Color(col, 0.7))
