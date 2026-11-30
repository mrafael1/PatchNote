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
	CabinetArt.draw9_rect(self, &"chat", l.chat, a)
	_lines(l.chat as Rect2, a, 6, CabinetArt.c(&"c_text"))
	CabinetArt.draw9_rect(self, &"deck", l.deck, a)
	if l.has("pdeck"):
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
