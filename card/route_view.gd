class_name RouteView
extends Node2D
## M76 (the Path module; the v13 map mockup's scene 8): the route screen over the room. Top: the
## stage's title and its rooms as a strip of cells (been there, here, not yet), the module's chip.
## Left: the rooms behind (the last ones entered, dimmed, ticked) and the room the player stands
## in. Middle: the next room's cards, the chosen one in a gold frame with its wire running.
## Right: the rest of the stage as question marks wired to the boss room and its lock; the key
## card's line runs from an ELITE card to the lock. Footer: the mascot's "YOUR CALL." and the
## keys. Up / down (W / S) choose, E (Enter, Space) goes, R rerolls (overclocked); the mouse
## points and clicks. The game waits while it is up (CardGame.open_route).
## Drawn in art px at the room's top-left. Everything still is a cached texture (the backdrop is
## made when the module is slotted); what moves (the chosen wire's dashes, the key line, the
## room's blinking frame, the chevron) steps 8 times a second and not at all under
## reduce_flashing. It never stalls a frame: it bakes the room a card would change a few ms a
## frame (RoomView.bake_tick) while it waits.

signal chosen(index: int)

var game: CardGame
var path: CardModule
var sel := 0
var size := Vector2i(528, 336)
var infos: Array[Dictionary] = []
var _tick := -1
var _cards: Array[Texture2D] = []
var _l := {}
var _closing := -1
const CLOSE_S := 0.18
## A card taken whose room is still baking (-1 none): the screen waits for it a few frames.
var pending := -1
const WAIT_FRAMES := 40
var _waited := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 30
	refresh()


## The hand changed (opened, rerolled): its cards and the layout again.
func refresh() -> void:
	infos = []
	_cards = []
	var to := int((game.memo.get(path.id, {}) as Dictionary).get("to", game.current))
	var hand: Array = path.get(&"hand")
	_l = layout(size, hand.size())
	var cw := int(_l["card_w"])
	for c: String in hand:
		var v: Dictionary = path.call(&"card_info", c, to)
		infos.append(v)
		var key := "route_card|%s|%d|%d|%s|%d|%d|%d" % [v["kind"], int(v["danger"]), int(v["safe"]), v["reward"], int(v["amount"]), int(v["exact"]), cw]
		if String(v["kind"]) == "spin":   # M78b ROULETTE ROUTE
			_cards.append(KitArt.tex_of("route_spin|%d" % cw, func() -> KitBuf: return KitPath.spin_card(cw)))
			continue
		_cards.append(KitArt.tex_of(key, func() -> KitBuf: return KitPath.card(v, cw)))
	sel = clampi(sel, 0, maxi(0, hand.size() - 1))
	queue_redraw()


## Where everything goes on a w x h screen with `n` cards (art px).
static func layout(sz: Vector2i, n: int) -> Dictionary:
	var w := sz.x
	var h := sz.y
	var mid := (28 + h - 22) / 2 + 7
	var card_w := KitPath.CARD.x if w >= 500 else KitPath.CARD_NARROW
	var right := w - 136
	var card_x := right - 52 - card_w
	var node_x := card_x - 78
	var ys: Array[int] = []
	for i in n:
		ys.append(mid + roundi((i - (n - 1) / 2.0) * 78.0))
	return {"mid": mid, "card_w": card_w, "right": right, "col2": w - 90, "boss": w - 46, "card_x": card_x, "node_x": node_x, "ys": ys}


## The card under a point (art px of the screen; -1 none).
func card_at(p: Vector2) -> int:
	var ys: Array = _l.get("ys", [])
	for i in ys.size():
		if Rect2(int(_l["card_x"]) - 4, int(ys[i]) - 36, int(_l["card_w"]) + 8, 72).has_point(p):
			return i
	return -1


## Moves the choice (wraps).
func move(step: int) -> void:
	var n := infos.size()
	if n <= 0:
		return
	sel = posmod(sel + step, n)
	path.call(&"moved")
	queue_redraw()


## An input event while the screen is up. True when it was the screen's.
func handle(event: InputEvent) -> bool:
	if pending >= 0 or closing():
		return true   # taken: it only waits for the room
	if event is InputEventKey and event.pressed:
		var key := (event as InputEventKey).keycode
		if key == KEY_UP or key == KEY_W:
			move(-1)
			return true
		if key == KEY_DOWN or key == KEY_S:
			move(1)
			return true
		if event.is_echo():
			return true
		if key == KEY_E or key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE or event.is_action_pressed(&"interact"):
			chosen.emit(sel)
			return true
		if key == KEY_R:
			if bool(path.call(&"reroll")):
				refresh()
			return true
		return true
	if event is InputEventMouseMotion or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed):
		var local := make_input_local(event) as InputEventMouse
		var i := card_at(local.position)
		if i >= 0 and i != sel:
			sel = i
			path.call(&"moved")
			queue_redraw()
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and i >= 0:
			chosen.emit(i)
		return true
	return false


## The card was taken: the screen fades over the door's veil (CLOSE_S, real time) and goes.
## Under reduce_flashing it goes at once.
func close() -> void:
	if SaveGame.reduce_flashing():
		queue_free()
		return
	_closing = Time.get_ticks_msec()


func closing() -> bool:
	return _closing >= 0


func _process(_delta: float) -> void:
	if _closing >= 0:
		var u := (Time.get_ticks_msec() - _closing) / (CLOSE_S * 1000.0)
		if u >= 1.0:
			queue_free()
		else:
			modulate.a = 1.0 - u
		return
	game.room_view.bake_tick()   # the rooms a card would change, a few ms a frame
	if pending >= 0:
		_waited += 1
		if bool(path.call(&"room_ready", game._route_to, (path.get(&"hand") as Array)[pending])) or _waited >= WAIT_FRAMES:
			var p := pending
			pending = -1
			game.route_go(p, true)
			return
	if SaveGame.reduce_flashing():
		return
	var t := int(RunState.real_time() * 8.0)
	if t != _tick:
		_tick = t
		queue_redraw()


# --- drawing --------------------------------------------------------------------------------------

func _px(p: Vector2i, col: Color) -> void:
	draw_rect(Rect2(p, Vector2.ONE), col)


## An orthogonal wire through `pts`: an ink sleeve, then its colour (dashed when `dash` > 0,
## marching with `off`).
func _wire(pts: Array, col: Color, dash := 0, off := 0) -> void:
	var k := KitArt.ink()
	for i in pts.size() - 1:
		var a: Vector2i = pts[i]
		var b: Vector2i = pts[i + 1]
		var r := Rect2i(Vector2i(mini(a.x, b.x), mini(a.y, b.y)), Vector2i(absi(b.x - a.x) + 1, absi(b.y - a.y) + 1))
		draw_rect(Rect2(r.grow(1)), k)
	var n := 0
	for i in pts.size() - 1:
		var a: Vector2i = pts[i]
		var b: Vector2i = pts[i + 1]
		if dash <= 0:
			var r := Rect2i(Vector2i(mini(a.x, b.x), mini(a.y, b.y)), Vector2i(absi(b.x - a.x) + 1, absi(b.y - a.y) + 1))
			draw_rect(Rect2(r), col)
			continue
		var steps := maxi(absi(b.x - a.x), absi(b.y - a.y))
		var d := (b - a).sign()
		for s in steps + (1 if i == pts.size() - 2 else 0):
			if posmod(n + off, dash * 2) < dash:
				_px(a + d * s, col)
			n += 1


func _chev(c: Vector2i, col: Color) -> void:
	# The mockup's chevron pointing right, 2 px a cell.
	var rows := ["...#...", "..###..", ".##.##.", "##...##"]
	for j in 4:
		for i in 7:
			if rows[j][i] == "#":
				draw_rect(Rect2(c + Vector2i(-(j - 1), i - 3) * 2, Vector2(2, 2)), col)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var t := maxi(_tick, 0)
	var still := SaveGame.reduce_flashing()
	var k := KitArt.ink()
	var mid := int(_l["mid"])
	var right := int(_l["right"])
	var col2 := int(_l["col2"])
	var bx := int(_l["boss"])
	var cx := int(_l["card_x"])
	var cw := int(_l["card_w"])
	var nx := int(_l["node_x"])
	var ys: Array = _l["ys"]
	draw_texture(KitArt.tex_of("route_bg|%d|%d" % [w, h], func() -> KitBuf: return KitPath.backdrop(w, h)), Vector2.ZERO)
	# Top bar: the title, the stage's rooms as cells, the chip.
	var shown := CardGame.shown_stage(game.stage_no)   # M85: the stage as the player sees it
	var title := KitArt.tex_of("route_title|%d" % shown, func() -> KitBuf: return KitPath.title(shown))
	draw_texture(title, Vector2(10, 9))
	var rooms := game.stage.rooms.size()
	var tx := 14 + int(title.get_size().x)
	for i in rooms:
		var r := game.stage.rooms[i]
		draw_rect(Rect2(tx + i * 9, 10, 7, 9), KitArt.c("ink", 3))
		var col := KitArt.c("gold", 3) if i == game.current else (KitArt.c("bone", 3) if r.visited else KitArt.c("ink", 1))
		draw_rect(Rect2(tx + 1 + i * 9, 11, 5, 7), col)
	var chip := KitArt.tex_of("chip_tex|path|%d" % path.state, func() -> KitBuf: return KitCard.chip("path", "MAP", path.state))
	draw_texture(chip, Vector2(w - 20, 14) - chip.get_size() / 2.0)
	# The rooms behind, then the room the player stands in.
	var fl := KitArt.c("floor", 4)
	var behind: Array[int] = []
	for i in range(game.trail.size() - 2, -1, -1):
		if game.trail[i] != game.current and not game.trail[i] in behind:
			behind.append(game.trail[i])
	var x := nx - 40
	var prev := nx
	for i in behind:
		if x < 4:
			break
		_wire([Vector2i(x + 22, mid), Vector2i(prev, mid)], fl)
		var kind := game.stage.rooms[i].kind
		draw_texture(KitArt.tex_of("route_trail|%s" % kind, func() -> KitBuf: return KitPath.trail_cell(kind)), Vector2(x, mid - 12))
		prev = x
		x -= 38
	draw_texture(KitArt.tex_of("route_glow", func() -> KitBuf: return KitPath.glow(22, KitArt.c("gold", 3))), Vector2(nx + 16 - 22, mid - 22))
	var here := game.room().kind
	draw_texture(KitArt.tex_of("route_node|%s" % here, func() -> KitBuf: return KitPath.node_cell(here)), Vector2(nx, mid - 16))
	var blink := KitArt.c("gold", 3) if still or t % 4 < 2 else Color.WHITE
	for r: Rect2 in [Rect2(nx - 1, mid - 17, 34, 1), Rect2(nx - 1, mid + 16, 34, 1), Rect2(nx - 1, mid - 17, 1, 34), Rect2(nx + 32, mid - 17, 1, 34)]:
		draw_rect(r, blink)
	var pl := KitArt.tex("player", KitArt.ANIM_PLAYER["idle"][0 if still else (t >> 2) % 2])
	draw_texture(pl, Vector2(nx + 16 - pl.get_size().x / 2.0, mid + 10 - pl.get_size().y))
	# What is ahead: the rest of the stage, wired to the boss room.
	var c3 := KitArt.c("floor", 3)
	var cells := [Vector2i(right, mid - 88), Vector2i(right, mid - 10), Vector2i(right, mid + 68), Vector2i(col2, mid - 49), Vector2i(col2, mid + 29)]
	_wire([Vector2i(right + 22, mid - 78), Vector2i(right + 38, mid - 78), Vector2i(right + 38, mid - 39), Vector2i(col2, mid - 39)], c3)
	_wire([Vector2i(right + 22, mid), Vector2i(right + 38, mid), Vector2i(right + 38, mid - 39)], c3)
	_wire([Vector2i(right + 22, mid + 78), Vector2i(right + 38, mid + 78), Vector2i(right + 38, mid + 39), Vector2i(col2, mid + 39)], c3)
	_wire([Vector2i(col2 + 22, mid - 39), Vector2i(col2 + 34, mid - 39), Vector2i(col2 + 34, mid), Vector2i(bx, mid)], c3)
	_wire([Vector2i(col2 + 22, mid + 39), Vector2i(col2 + 34, mid + 39), Vector2i(col2 + 34, mid)], c3)
	for i in ys.size():
		var cy := int(ys[i])
		var row := mid - 78 if cy < mid - 20 else (mid + 78 if cy > mid + 20 else mid)
		_wire([Vector2i(cx + cw, cy), Vector2i(cx + cw + 26, cy), Vector2i(cx + cw + 26, row), Vector2i(right, row)], c3)
	var unk := KitArt.tex_of("route_unknown", func() -> KitBuf: return KitPath.unknown_cell())
	for p: Vector2i in cells:
		draw_texture(unk, Vector2(p))
	var locked := not game.stage.boss_open
	draw_texture(KitArt.tex_of("route_boss|%d" % int(locked), func() -> KitBuf: return KitPath.boss_cell(locked)), Vector2(bx - 12, mid - 18))
	# From the room to each card; the chosen one's wire runs gold.
	for i in ys.size():
		if i != sel:
			_wire([Vector2i(nx + 32, mid), Vector2i(nx + 54, mid), Vector2i(nx + 54, int(ys[i])), Vector2i(cx, int(ys[i]))], KitArt.c("cyan", 1))
	if sel < ys.size():
		_wire([Vector2i(nx + 32, mid), Vector2i(nx + 54, mid), Vector2i(nx + 54, int(ys[sel])), Vector2i(cx, int(ys[sel]))], KitArt.c("gold", 3), 3, 0 if still else -t)
	# The cards.
	for i in _cards.size():
		var cy := int(ys[i])
		var y := cy - 33
		var on := i == sel
		if on:
			draw_rect(Rect2(cx - 3, y - 3, cw + 6, 72), KitArt.c("gold", 3))
			draw_rect(Rect2(cx - 3, y - 3, cw + 6, 1), KitArt.c("gold", 4))
			draw_rect(Rect2(cx - 1, y - 1, cw + 2, 68), k)
		draw_texture(_cards[i], Vector2(cx, y))
		if not on:
			draw_rect(Rect2(cx, y, cw, 66), KitArt.alpha(k, 0.22))
		else:
			var ax := cx - 14 + (1 if not still and t % 4 < 2 else 0)
			_chev(Vector2i(ax + 1, cy + 1), k)
			_chev(Vector2i(ax, cy), KitArt.c("gold", 4))
	# The key card's line: from an ELITE card that drops it to the boss's lock.
	for i in infos.size():
		if String(infos[i]["reward"]) == "key" and locked:
			var ky := int(ys[i]) - 22
			_wire([Vector2i(cx + cw, ky), Vector2i(bx - 18, ky), Vector2i(bx - 6, ky + 12), Vector2i(bx - 6, mid - 10)], KitArt.c("gold", 3), 2, 0 if still else -t)
			draw_rect(Rect2(right + 6, ky - 8, 20, 15), k)
			var kc := KitArt.tex("keycard")
			draw_texture(kc, Vector2(right + 16, ky) - (kc.get_size() / 2.0).floor())
			break
	# Footer.
	var rr := bool(path.call(&"can_reroll"))
	draw_texture(KitArt.tex_of("route_foot|%d|%d" % [w, int(rr)], func() -> KitBuf: return KitPath.footer(w, rr)), Vector2(0, h - 22))
