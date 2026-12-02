class_name CardPanels
extends Node2D
## M71b (PLAN 0.16): the two panels that stop the game (art px; its origin is the art frame's):
## the pick (a pack's or a level's cards: 1-3 or a click) and the swap on a full card (pick the
## bay that gives up its module: 1-4 or up / down, then confirm; cancel keeps the card), with
## the lose / gain panel in icons. The game owns the pause and what a choice does.

signal picked(index: int)
signal swap_chosen(index: int)
signal cancelled

var mode := &""              ## &"", &"pick", &"swap"
var title := ""
var cards: Array[Dictionary] = []   ## the pick's cards, as KitCard.pick_card reads them
var hot := -1                ## the card under the cursor
var sel := 0                 ## the swap's chosen bay
var lose := {}
var gain := {}
var pair := false
var view := Rect2()          ## the room on the art frame (the panels sit in it)
var _opened := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 20


func open_pick(p_title: String, p_cards: Array[Dictionary]) -> void:
	mode = &"pick"
	title = p_title
	cards = p_cards
	hot = -1
	_opened = Time.get_ticks_msec()
	queue_redraw()


func open_swap(p_sel: int) -> void:
	mode = &"swap"
	sel = p_sel
	_opened = Time.get_ticks_msec()
	queue_redraw()


func close() -> void:
	mode = &""
	cards = []
	queue_redraw()


## A pick card's rect on the art frame.
func card_rect(i: int) -> Rect2:
	var n := cards.size()
	var w := 50.0
	var gap := 8.0
	var total := n * w + (n - 1) * gap
	return Rect2(view.position.x + (view.size.x - total) / 2.0 + i * (w + gap), view.position.y + (view.size.y - 66.0) / 2.0, w, 66.0)


## The cursor moved to `p` (art px): the card under it.
func hover(p: Vector2) -> void:
	if mode != &"pick":
		return
	var was := hot
	hot = -1
	for i in cards.size():
		if card_rect(i).has_point(p):
			hot = i
	if hot != was:
		queue_redraw()


## A press at `p` (art px). True if it chose something.
func click(p: Vector2) -> bool:
	if mode == &"pick":
		for i in cards.size():
			if card_rect(i).has_point(p):
				picked.emit(i)
				return true
	return false


## A key in a panel. True if it was used.
func key(event: InputEventKey) -> bool:
	if mode == &"pick":
		var n := event.keycode - KEY_1
		if n >= 0 and n < cards.size():
			picked.emit(n)
			return true
		return false
	if mode != &"swap":
		return false
	match event.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4:
			sel = event.keycode - KEY_1
			swap_chosen.emit(-1)   # moved: the game refreshes the panel
			return true
		KEY_UP, KEY_W:
			sel = posmod(sel - 1, Tuning.card_slots)
			swap_chosen.emit(-1)
			return true
		KEY_DOWN, KEY_S:
			sel = posmod(sel + 1, Tuning.card_slots)
			swap_chosen.emit(-1)
			return true
		KEY_ENTER, KEY_SPACE, KEY_E:
			swap_chosen.emit(sel)
			return true
		KEY_ESCAPE, KEY_BACKSPACE:
			cancelled.emit()
			return true
	return false


func _draw() -> void:
	if mode == &"":
		return
	draw_rect(view, KitArt.alpha(KitArt.c("ink", 0), 0.5))
	if mode == &"pick":
		var head := KitArt.tex_of("picktitle|" + title, func() -> KitBuf:
			return KitArt.text_buf(title, KitArt.c("gold", 4), true, null, KitArt.ink()))
		draw_texture(head, Vector2(view.position.x + (view.size.x - head.get_width()) / 2.0, card_rect(0).position.y - 18))
		for i in cards.size():
			var c := cards[i]
			var is_hot := i == hot
			draw_texture(KitArt.tex_of("pick|%s|%d|%d" % [str(c), i, int(is_hot)], func() -> KitBuf: return KitCard.pick_card(c, i + 1, is_hot)),
					card_rect(i).position - Vector2(2, 4))
	else:
		var l := lose
		var g := gain
		var p := pair
		var panel := KitArt.tex_of("swap|%s|%s|%d" % [str(l), str(g), int(p)], func() -> KitBuf: return KitCard.swap_panel(l, g, p))
		var y := clampf(KitTower.unit_y(sel) - 6.0, view.position.y + 4.0, view.end.y - 72.0)
		draw_texture(panel, Vector2(view.position.x + 8, y))
		# The pointer from the panel to the chosen bay.
		for i in 5:
			draw_rect(Rect2(view.position.x + 3 + i, KitTower.unit_y(sel) + 30 - i, 1, 1 + i * 2), KitArt.c("ink", 3))
