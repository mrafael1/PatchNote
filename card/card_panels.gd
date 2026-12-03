class_name CardPanels
extends Node2D
## M71b (PLAN 0.16): the two panels that stop the game (art px; its origin is the art frame's):
## the pick (a pack's or a level's cards: 1-3 or a click) and the swap on a full card (pick the
## bay that gives up its module: 1-4 or up / down, then confirm; cancel keeps the card), with
## the lose / gain panel in icons. The game owns the pause and what a choice does.

signal picked(index: int)        ## a pack card or a level option (-1: the pack was skipped)
signal replaced(slot: int)       ## the weapon slot a new weapon takes (-1: skipped)
signal swap_chosen(index: int)
signal cancelled

## M71c.1 (owner 2026-12-03): two different moments. A PACK is a card-pack opening on a dark
## veil: the pack rises, shakes once, tears along its top with a few scraps, and its cards fan
## out and flip face-up one after another (OPEN seconds in all; any key or click skips it).
## A LEVEL has no cards and no veil: the choice is on the tower's weapon cards (Tower draws
## it); this node only shows the "LEVEL" pop over the player and reads the keys.
## No rays, no halo, no long reveal. reduce_flashing: the cards simply fade in.
const RISE := 0.25
const SHAKE_END := 0.38
const TEAR_END := 0.55
const FLIP_STEP := 0.08
const FLIP := 0.1
const OPEN := TEAR_END + FLIP_STEP * 2.0 + FLIP
const PLAIN_FADE := 0.15
const LEAVE := 0.24

var mode := &""              ## &"", &"pick" (a pack), &"replace", &"level", &"swap"
var title := ""
var cards: Array[Dictionary] = []   ## the pack's cards, as KitCard.pick_card reads them
var hot := -1                ## the card under the cursor
var sel := 0                 ## the swap's chosen bay
var lose := {}
var gain := {}
var pair := false
var view := Rect2()          ## the room on the art frame (the panels sit in it)
var level_keys := {}         ## a level's keys: 0 / 1 (the weapon cards), 2 (the tile) -> option index
var pop_at := Vector2.ZERO   ## the "LEVEL" pop's place (art px, over the player)
## M71c.2: a level's third answer (key 3) sits in the game view under the hearts: "hp" /
## "boost" ("" none), its top-left on the art frame, the cursor on it.
var tile := ""
var tile_at := Vector2.ZERO
var tile_hot := false
var held: Dictionary = {}    ## the card waiting for its slot (&"replace")
var time_shift := 0          ## msec added to the panel's clock (tests)
var _opened := 0
var _left: Array[Dictionary] = []
var _left_pick := -1
var _left_at := 0
var _left_to := Vector2.INF  ## where the taken card flies (INF: it pops in place)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 20


func _now() -> int:
	return Time.get_ticks_msec() + time_shift


func open_pick(p_title: String, p_cards: Array[Dictionary]) -> void:
	mode = &"pick"
	title = p_title
	cards = p_cards
	hot = -1
	_left = []
	_opened = _now()
	queue_redraw()


## The pack's card `c` needs a slot: both are full.
func open_replace(c: Dictionary) -> void:
	mode = &"replace"
	held = c
	queue_redraw()


func open_level(p_title: String, keys: Dictionary, at: Vector2) -> void:
	mode = &"level"
	title = p_title
	level_keys = keys
	pop_at = at
	_left = []
	_opened = _now()
	queue_redraw()


func open_swap(p_sel: int) -> void:
	mode = &"swap"
	sel = p_sel
	_opened = _now()
	queue_redraw()


func close() -> void:
	mode = &""
	cards = []
	held = {}
	level_keys = {}
	tile = ""
	tile_hot = false
	queue_redraw()


## A pack card was taken: the panel is over at once (the room runs again). The taken card flies
## to `to` (its tower slot; INF: it pops where it is) while the others drop away.
func confirm(index: int, to := Vector2.INF) -> void:
	_left = cards
	_left_pick = index
	_left_at = _now()
	_left_to = to
	close()


func since_open() -> float:
	return (_now() - _opened) / 1000.0


func since_left() -> float:
	return (_now() - _left_at) / 1000.0


func leaving() -> bool:
	return not _left.is_empty() and since_left() < LEAVE


## The pack is still opening (its cards are not all face-up yet).
func opening() -> bool:
	return mode == &"pick" and since_open() < (PLAIN_FADE if SaveGame.reduce_flashing() else OPEN)


## The opening's phase now: "rise", "shake", "tear", "fan", "" (done; or "fade" with reduce_flashing).
func phase() -> String:
	if mode != &"pick":
		return ""
	var t := since_open()
	if SaveGame.reduce_flashing():
		return "fade" if t < PLAIN_FADE else ""
	if t < RISE:
		return "rise"
	if t < SHAKE_END:
		return "shake"
	if t < TEAR_END:
		return "tear"
	return "fan" if t < OPEN else ""


## Ends the opening now (a key or a click during it).
func skip_open() -> void:
	_opened = _now() - int(OPEN * 1000.0) - 1
	queue_redraw()


## A pack card's rect on the art frame.
func card_rect(i: int) -> Rect2:
	var n := maxi(cards.size(), 1)
	var w := float(KitCard.PICK_W)
	var gap := 10.0
	var hh := float(KitCard.PICK_H)
	var total := n * w + (n - 1) * gap
	return Rect2(roundf(view.position.x + (view.size.x - total) / 2.0 + i * (w + gap)), roundf(view.position.y + (view.size.y - hh - 14.0) / 2.0), w, hh)


func tile_rect() -> Rect2:
	return Rect2(tile_at, Vector2(KitCard.TILE))


## The cursor moved to `p` (art px): the card under it.
func hover(p: Vector2) -> void:
	if mode == &"level":
		var over := tile != "" and tile_rect().has_point(p)
		if over != tile_hot:
			tile_hot = over
			queue_redraw()
	if mode != &"pick":
		return
	var was := hot
	hot = -1
	for i in cards.size():
		if card_rect(i).has_point(p):
			hot = i
	if hot != was:
		queue_redraw()


## A press at `p` (art px). True if it was used.
func click(p: Vector2) -> bool:
	if mode == &"pick":
		if opening():
			skip_open()
			return true
		for i in cards.size():
			if card_rect(i).has_point(p):
				picked.emit(i)
				return true
	if mode == &"level" and tile != "" and level_keys.has(2) and tile_rect().has_point(p):
		picked.emit(int(level_keys[2]))
		return true
	return false


## A key in a panel. True if it was used.
func key(event: InputEventKey) -> bool:
	if mode == &"pick":
		if opening():
			skip_open()
			return true
		if event.keycode == KEY_ESCAPE:
			picked.emit(-1)
			return true
		var n := event.keycode - KEY_1
		if n >= 0 and n < cards.size():
			picked.emit(n)
			return true
		return false
	if mode == &"replace":
		match event.keycode:
			KEY_1, KEY_2:
				replaced.emit(event.keycode - KEY_1)
				return true
			KEY_ESCAPE, KEY_BACKSPACE:
				replaced.emit(-1)
				return true
		return false
	if mode == &"level":
		var n := event.keycode - KEY_1
		if level_keys.has(n):
			picked.emit(int(level_keys[n]))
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


func _process(_delta: float) -> void:
	if not _left.is_empty() and not leaving():
		_left = []
		queue_redraw()
	if mode == &"pick" or mode == &"level" or mode == &"replace" or not _left.is_empty():
		queue_redraw()


func _card_tex(c: Dictionary, i: int, is_hot: bool) -> Texture2D:
	return KitArt.tex_of("pick|%s|%d|%d" % [str(c), i, int(is_hot)], func() -> KitBuf: return KitCard.pick_card(c, i + 1, is_hot))


func _draw_card(c: Dictionary, i: int, is_hot: bool, at: Vector2, a := 1.0) -> void:
	draw_texture(_card_tex(c, i, is_hot), at - Vector2(2, 3), Color(1, 1, 1, a))


func _pack_tex() -> Texture2D:
	return KitArt.tex_of("pickpack", func() -> KitBuf:
		var g := KitBuf.new(13, 19)
		KitCard.big_pack(g, 0, 0)
		return g)


func _draw_leaving() -> void:
	var u := clampf(since_left() / LEAVE, 0.0, 1.0)
	var plain := SaveGame.reduce_flashing()
	draw_rect(view, KitArt.alpha(KitArt.c("ink", 0), 0.6 * (1.0 - u)))
	var keep := cards
	cards = _left
	for i in _left.size():
		var r := card_rect(i)
		if plain:
			_draw_card(_left[i], i, i == _left_pick, r.position, 1.0 - u)
		elif i != _left_pick:
			_draw_card(_left[i], i, false, r.position + Vector2(0, roundf(u * u * 40.0)), 1.0 - u)
		elif _left_to == Vector2.INF:
			_draw_card(_left[i], i, true, r.position + Vector2(0, -2), 1.0 if u < 0.6 else 1.0 - (u - 0.6) / 0.4)
		else:
			# To its slot on the tower, shrinking to the slot's size on the way.
			var e := u * u * (3.0 - 2.0 * u)
			var tex := _card_tex(_left[i], i, true)
			var sc := lerpf(1.0, 0.8, e)
			draw_texture_rect(tex, Rect2((r.position - Vector2(2, 3)).lerp(_left_to, e).round(), (tex.get_size() * sc).round()), false)
	cards = keep


func _draw_opening() -> void:
	var t := since_open()
	var pack := _pack_tex()
	var size := Vector2(39, 57)   # the foil pack at 3 px a pixel
	var mid := (view.position + view.size / 2.0).round()
	var at := mid - size / 2.0
	if t < RISE:
		var u := t / RISE
		at.y = roundf(lerpf(view.end.y, at.y, 1.0 - (1.0 - u) * (1.0 - u)))
	elif t < SHAKE_END:
		at.x += [3, -3, 2, -1][mini(int((t - RISE) / (SHAKE_END - RISE) * 4.0), 3)]
	if t < TEAR_END:
		if t < SHAKE_END:
			draw_texture_rect(pack, Rect2(at, size), false)
		else:
			# The top strip comes off; a few scraps of foil fall from the tear.
			var u := (t - SHAKE_END) / (TEAR_END - SHAKE_END)
			draw_texture_rect_region(pack, Rect2(at + Vector2(0, 12), Vector2(39, 45)), Rect2(0, 4, 13, 15))
			draw_texture_rect_region(pack, Rect2(at + Vector2(roundf(u * 14.0), -roundf(u * 10.0)), Vector2(39, 12)), Rect2(0, 0, 13, 4))
			for j in 5:
				var d := Vector2([-16, -7, 3, 11, 19][j], [-9, -15, -12, -16, -8][j])
				draw_rect(Rect2((mid + Vector2(d.x * (0.3 + u), -size.y / 2.0 + 10.0 + d.y * u + 14.0 * u * u)).round(), Vector2(2, 2)),
						KitArt.c("magenta", 3 if j % 2 == 0 else 4))
		return
	# The pack, torn, sinks away while its cards fan out of it and flip.
	var down := (t - TEAR_END) / (OPEN - TEAR_END)
	draw_texture_rect_region(pack, Rect2(at + Vector2(0, 12 + roundf(down * 20.0)), Vector2(39, 45)), Rect2(0, 4, 13, 15), Color(1, 1, 1, 1.0 - down))
	for i in cards.size():
		var u := clampf((t - TEAR_END - i * FLIP_STEP) / FLIP, 0.0, 1.0)
		if t < TEAR_END + i * FLIP_STEP:
			continue
		var r := card_rect(i)
		var from := mid - Vector2(r.size.x / 2.0, r.size.y / 2.0)
		var p := from.lerp(r.position, u).round()
		# The flip: the back narrows to an edge, the face widens from it.
		var face := u >= 0.5
		var wide := maxf(absf(u - 0.5) * 2.0, 0.08)
		var tex := _card_tex(cards[i], i, false) if face else KitArt.tex_of("pickback", func() -> KitBuf: return KitCard.pick_back())
		var w := roundf(tex.get_width() * wide)
		draw_texture_rect(tex, Rect2(p - Vector2(2, 3) + Vector2(roundf((tex.get_width() - w) / 2.0), 0), Vector2(w, tex.get_height())), false)


func _draw() -> void:
	if not _left.is_empty() and mode == &"":
		_draw_leaving()
		return
	if mode == &"":
		return
	if mode == &"level":
		# No veil, no cards: only the word over the player (it rises a little as it appears).
		var lv := KitArt.tex_of("leveltitle|" + title, func() -> KitBuf:
			return KitArt.text_buf(title, KitArt.c("gold", 4), true, null, KitArt.ink()))
		var u := 1.0 if SaveGame.reduce_flashing() else clampf(since_open() / 0.18, 0.0, 1.0)
		draw_texture(lv, (pop_at - Vector2(lv.get_width() / 2.0, 30.0 + 6.0 * u)).round(), Color(1, 1, 1, u))
		if tile != "":
			var kind := tile
			var is_hot := tile_hot
			draw_texture(KitArt.tex_of("leveltile|%s|%d" % [kind, int(is_hot)], func() -> KitBuf: return KitCard.level_tile(kind, is_hot)), tile_at)
		return
	draw_rect(view, KitArt.alpha(KitArt.c("ink", 0), 0.6))
	if mode == &"pick":
		var head := KitArt.tex_of("picktitle|" + title, func() -> KitBuf:
			return KitArt.text_buf(title, KitArt.c("gold", 4), true, null, KitArt.ink()))
		draw_texture(head, Vector2(roundf(view.position.x + (view.size.x - head.get_width()) / 2.0), card_rect(0).position.y - 20))
		if SaveGame.reduce_flashing():
			var a := clampf(since_open() / PLAIN_FADE, 0.0, 1.0)
			for i in cards.size():
				_draw_card(cards[i], i, i == hot, card_rect(i).position, a)
			return
		if opening():
			_draw_opening()
			return
		for i in cards.size():
			var is_hot := i == hot
			# The snap as a card lands: a pixel low for a moment. Under the cursor: a pixel up.
			var land := since_open() - (TEAR_END + i * FLIP_STEP + FLIP)
			_draw_card(cards[i], i, is_hot, card_rect(i).position + Vector2(0, (1.0 if land < 0.05 else 0.0) - (1.0 if is_hot else 0.0)))
	elif mode == &"replace":
		# The card in the middle; the tower's two weapon cards blink (Tower draws that).
		var c := held
		var r := Rect2((view.position + (view.size - Vector2(KitCard.PICK_W, KitCard.PICK_H + 14)) / 2.0).round(), Vector2(KitCard.PICK_W, KitCard.PICK_H))
		var ask := KitArt.tex_of("picktitle|REPLACE", func() -> KitBuf:
			return KitArt.text_buf("REPLACE", KitArt.c("gold", 4), true, null, KitArt.ink()))
		draw_texture(ask, Vector2(roundf(view.position.x + (view.size.x - ask.get_width()) / 2.0), r.position.y - 20))
		draw_texture(KitArt.tex_of("pickheld|%s" % str(c), func() -> KitBuf: return KitCard.pick_card(c, 0, true)), r.position - Vector2(2, 3))
		# An arrow toward the tower.
		for i in 5:
			draw_rect(Rect2(view.position.x + 6 + i, r.get_center().y - i, 1, 1 + i * 2), Color.WHITE)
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
