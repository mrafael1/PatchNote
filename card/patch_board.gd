class_name PatchBoard
extends Node2D
## M118 (mockup v38d, owner 2026-12-13): the Patch Notes board, opened from the hub's PATCH NOTES
## folder (the robot walks in, the folder opens on the board). Every secret combo (CardCombos.TABLE,
## FOCUS's two rows in one cell) in its IC sockets: found ones (CardProfile.found("combos"), formed on
## the card in any run or the tutorial) seated and named, the ones found since the last visit
## flagged NEW (CardProfile.fresh_combos; the flags go when the board closes); unfound ones empty,
## hinted by their members' tag colours. SYSOP's readout says what the socket under the cursor is.
## One board holds KitBoard.PER pairs and a row of KitBoard.BIG_PER 3+ combos; more make more boards,
## flipped by the physical Q / E keys (its label follows the keyboard: A on AZERTY), LEFT / RIGHT
## past the board's edge, or a click on a side arrow. Esc (or Enter, or a right click) closes it.
## Drawn by KitBoard at the 640 x 360 art frame; CardGame scales it as the LINKS chart. Under
## reduce_flashing the NEW flags and the traces stand still and boards change without the slide.

signal closed

const SLIDE_TIME := 0.28
const ARROW_EVERY := 1.6   ## seconds between two taps of the side arrows' chevrons
const ARROW_TAP := 0.25    ## how long a tap holds the chevron 1 px out
const HEADER_H := 36       ## the header band (title, lights, board plate, counter; its rule at y 35)
## What slides between boards: inside the copper border (6..634 x 6..354), under the header.
const INSIDE := Rect2(6, HEADER_H, KitBoard.W - 12, KitBoard.H - 6 - HEADER_H)

var entries: Array = []              ## KitBoard.layout's cells, table order
var pages := 1
var page := 0
var sel := 0                         ## the entry under the cursor
var found := {}                      ## name -> true
var fresh := {}                      ## name -> true (NEW)
var build := ""
var calm := false
var keyl := "Q"                      ## the physical Q key's label
var frame := Rect2()                 ## the art frame, this node's px (dimmed round the board)
var done := false
var sections := false                ## M118: in the Tab chart (LINKS | CODEX tabs, TAB: BACK)
var t := 0.0
var slide_from := -1                 ## the board sliding out (-1: none)
var slide_t := 0.0
var _data := {}


## The combos as board cells: one per name (FOCUS's second row its "alt"), pairs first then the
## 3+ ones, each with "run" when its bays must touch. `table`: CardCombos.TABLE's shape.
static func entries_of(table: Array) -> Array:
	var by := {}
	var order: Array = []
	for row: Array in table:
		var name := String(row[0])
		var mem: Array[String] = []
		for m: Variant in row[1]:
			mem.append(String(m))
		if by.has(name):
			var e: Dictionary = by[name]
			for m: String in mem:
				if not m in (e["mem"] as Array):
					e["alt"] = m
			continue
		var e2 := {"name": name, "mem": mem, "alt": "", "run": mem.size() > 2 and not name in CardCombos.ANYWHERE}
		by[name] = e2
		order.append(e2)
	var pairs := order.filter(func(e: Dictionary) -> bool: return (e["mem"] as Array).size() == 2)
	var big := order.filter(func(e: Dictionary) -> bool: return (e["mem"] as Array).size() > 2)
	return pairs + big


## The modules the board names: {id: {tag, ramp, title}}.
static func mods_of(list: Array) -> Dictionary:
	var out := {}
	for e: Dictionary in list:
		for id: String in KitBoard.sockets(e):
			var tag := CardModules.tag_of(id)
			out[id] = {"tag": tag, "ramp": String(KitCard.TAGS.get(tag, "gold")), "title": CardModules.title_of(id).to_upper()}
	return out


## The label of the physical Q key on this keyboard (A on AZERTY; Q when the OS cannot say).
static func q_label() -> String:
	if DisplayServer.get_name() == "headless":
		return "Q"   # no keyboard layout to ask (it logs an ERROR: line)
	var k := DisplayServer.keyboard_get_label_from_physical(KEY_Q)
	var s := OS.get_keycode_string(k) if k != KEY_NONE else ""
	return s.to_upper() if s.length() == 1 else "Q"


## Fills the board from the save (`table` for tests and captures: CardCombos.TABLE by default).
func setup(p_build: String, table: Array = CardCombos.TABLE, p_found: Variant = null, p_fresh: Variant = null) -> void:
	build = p_build
	entries = entries_of(table)
	pages = KitBoard.layout(entries)
	found = {}
	fresh = {}
	for n: String in (CardProfile.found("combos") if p_found == null else p_found):
		found[n] = true
	for n: String in (CardProfile.fresh_combos() if p_fresh == null else p_fresh):
		if found.has(n):
			fresh[n] = true
	page = 0
	sel = _first_on(0)
	for i in entries.size():   # the cursor starts on a NEW one, else a found one, on board 1
		var n := String(entries[i]["name"])
		if int(entries[i]["page"]) == 0 and fresh.has(n):
			sel = i
			break
	Sound.ui(&"codex_new" if not fresh.is_empty() else &"ui_open")   # M140: a NEW combo shown, else the panel opens
	_data = {"entries": entries, "found": found, "fresh": fresh, "pages": pages, "build": build, "keyl": keyl,
		"mods": mods_of(entries), "desc": CardCombos.DESC, "sections": sections, "back": "TAB: BACK" if sections else "ESC: BACK"}
	queue_redraw()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS


func _first_on(p: int) -> int:
	for i in entries.size():
		if int(entries[i]["page"]) == p:
			return i
	return 0


func _key() -> String:
	var f: Array = found.keys()
	f.sort()
	var n: Array = fresh.keys()
	n.sort()
	return "%s|%s|%s|%s|%d|%s" % [build, keyl, ",".join(f), ",".join(n), entries.size(), sections]


func board_tex(p: int) -> Texture2D:
	var d := _data
	return KitArt.tex_of("pboard|%d|%s" % [p, _key()], func() -> KitBuf: return KitBoard.board(p, d))


func readout_tex(i: int) -> Texture2D:
	var d := _data
	var e: Dictionary = entries[i]
	return KitArt.tex_of("pboard_read|%d|%s" % [i, _key()], func() -> KitBuf: return KitBoard.readout(e, d))


# --- moving round -------------------------------------------------------------------------------

func flip(dir: int) -> bool:
	var to := page + dir
	if to < 0 or to >= pages:
		return false
	if not calm:
		slide_from = page
		slide_t = 0.0
	page = to
	sel = _first_on(to)
	Sound.ui(&"codex_flip")   # M140 (mockup v48)
	queue_redraw()
	return true


## Arrow `d`: the nearest cell that way on this board; none past the edge: LEFT / RIGHT flip.
func move_dir(d: Vector2i) -> void:
	var cur: Dictionary = entries[sel]
	var best := -1
	var bd := INF
	for i in entries.size():
		var e: Dictionary = entries[i]
		if i == sel or int(e["page"]) != page:
			continue
		var dx := float(int(e["cx"]) - int(cur["cx"]))
		var dy := float(int(e["y"]) - int(cur["y"]))
		if dx * d.x + dy * d.y <= 0.0:
			continue
		var dist := absf(dx) * (1.0 if d.x != 0 else 3.0) + absf(dy) * (1.0 if d.y != 0 else 3.0)
		if dist < bd:
			bd = dist
			best = i
	if best >= 0:
		sel = best
		Sound.ui(&"ui_hover")   # M140
		queue_redraw()
	elif d.x != 0:
		flip(d.x)


## The cell under `at` (board px) on this board, -1 none.
func cell_at(at: Vector2) -> int:
	for i in entries.size():
		if int(entries[i]["page"]) == page and Rect2(entries[i]["box"]).has_point(at):
			return i
	return -1


func close() -> void:
	if done:
		return
	done = true
	Sound.ui(&"ui_back")   # M140 (mockup v48): the relay drops out
	closed.emit()


## One input event (`at`: the pointer in board px). Every key and click is the board's.
func handle(event: InputEvent, at := Vector2.INF) -> bool:
	if done:
		return false
	var key := event as InputEventKey
	if key != null:
		if not key.pressed or key.echo:
			return true
		var k := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		match k:
			KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				close()
			KEY_Q:
				flip(-1)
			KEY_E:
				flip(1)
			KEY_LEFT, KEY_A:
				move_dir(Vector2i.LEFT)
			KEY_RIGHT, KEY_D:
				move_dir(Vector2i.RIGHT)
			KEY_UP, KEY_W:
				move_dir(Vector2i.UP)
			KEY_DOWN, KEY_S:
				move_dir(Vector2i.DOWN)
		return true
	if event is InputEventMouseMotion and at != Vector2.INF:
		var i := cell_at(at)
		if i >= 0 and i != sel:
			sel = i
			queue_redraw()
		return true
	var click := event as InputEventMouseButton
	if click != null and click.pressed and at != Vector2.INF:
		if click.button_index == MOUSE_BUTTON_RIGHT:
			close()
		elif click.button_index == MOUSE_BUTTON_LEFT:
			for dir: int in [-1, 1]:
				if Rect2(KitBoard.arrow_rect(dir)).grow(5).has_point(at) and flip(dir):
					return true
				# Polish (owner 2026-12-15): the board plate's arrows turn the board too.
				if pages > 1 and Rect2(KitBoard.pager_rect(dir, page, pages)).grow(4).has_point(at) and flip(dir):
					return true
			if Rect2(KitBoard.READ.position + Vector2i(KitBoard.READ.size.x - 70, 0), Vector2i(70, 16)).has_point(at):
				close()   # ESC: BACK
		return true
	if event is InputEventJoypadButton and (event.is_action_pressed(&"pause") or event.is_action_pressed(&"dash")):
		close()
		return true
	return event is InputEventMouse or event is InputEventJoypadButton


func _process(delta: float) -> void:
	t += delta
	if slide_from >= 0:
		slide_t += delta
		if slide_t >= SLIDE_TIME:
			slide_from = -1
	queue_redraw()


func _draw() -> void:
	if frame.size != Vector2.ZERO:
		draw_rect(frame, KitArt.alpha(KitArt.ink(), 0.85))
	if slide_from >= 0:
		var u := clampf(slide_t / SLIDE_TIME, 0.0, 1.0)
		u = 1.0 - (1.0 - u) * (1.0 - u)
		var d := signf(page - slide_from)
		var off := roundf(KitBoard.W * u)
		# Polish (owner 2026-12-15: "switching boards should switch the header" / "borders shouldn't
		# move"): the frame (copper border, corner holes) and the header band stay put and show the new
		# board at once; only the board's inside under the header slides, clipped to it.
		draw_texture(board_tex(page), Vector2.ZERO)
		_slide_inside(slide_from, -d * off)
		_slide_inside(page, d * (KitBoard.W - off))
		for hole: Vector2 in [Vector2(9, 342), Vector2(622, 342)]:   # the bottom corner holes sit inside: keep them
			draw_texture_rect_region(board_tex(page), Rect2(hole, Vector2(9, 9)), Rect2(hole, Vector2(9, 9)))
		return
	_draw_board(page, Vector2.ZERO, true)


## Board `p`'s inside (INSIDE) shifted `dx` px, clipped to INSIDE.
func _slide_inside(p: int, dx: float) -> void:
	var dest := INSIDE.intersection(Rect2(INSIDE.position + Vector2(dx, 0), INSIDE.size))
	if dest.size.x <= 0.0:
		return
	draw_texture_rect_region(board_tex(p), dest, Rect2(dest.position - Vector2(dx, 0), dest.size))


func _draw_board(p: int, o: Vector2, live: bool) -> void:
	draw_texture(board_tex(p), o)
	if not live or entries.is_empty():
		return
	# Polish (owner 2026-12-15): the side arrows' chevrons tap 1 px toward their board for 0.25 s every
	# 1.6 s (still under reduce_flashing: the board's baked arrows).
	if not calm and fmod(t, ARROW_EVERY) < ARROW_TAP:
		for dir: int in [-1, 1]:
			if (dir < 0 and p > 0) or (dir > 0 and p < pages - 1):
				var ar := KitBoard.arrow_rect(dir)
				draw_texture(KitArt.tex_of("pboard_arrow|%d|1" % dir, func() -> KitBuf: return KitBoard.side_arrow(dir, 1)),
						o + Vector2(ar.position - Vector2i.ONE))
	# The live traces carry a pulse; the NEW flags blink (both still under reduce_flashing).
	if not calm:
		var g := KitArt.c("gold", 4)
		for e: Dictionary in entries:
			if int(e["page"]) != p or not found.has(String(e["name"])):
				continue
			for i in KitBoard.live_traces(e).size():
				var tr: Vector3i = KitBoard.live_traces(e)[i]
				var ph := int(t * 14.0 + (i % 3) * 4) % (tr.z + 8)
				if ph < tr.z - 1:
					draw_rect(Rect2(o + Vector2(tr.x + ph, tr.y), Vector2(2, 1)), g)
			if fresh.has(String(e["name"])) and int(t * 3.0) % 2 == 1:
				var at := KitBoard.new_at(e)
				draw_texture(KitArt.tex_of("pboard_new|0", func() -> KitBuf: return KitBoard.new_flag(false)), o + Vector2(at - Vector2i.ONE))
	var r := Rect2(entries[sel]["box"])
	_brackets(Rect2(r.position + o, r.size))
	var rd := KitBoard.READ
	draw_texture(readout_tex(sel), o + Vector2(rd.position))
	var face := "talk" if int(t * 4.0) % 2 == 1 and not calm else "happy"
	draw_texture(KitArt.tex_of("pboard_sysop|" + face, func() -> KitBuf: return KitSysop.body(face, "", 3, 0, true, 0)),
			o + Vector2(rd.position) + Vector2(8, 7))


## White corner brackets round `r`, ink-backed.
func _brackets(r: Rect2) -> void:
	var l := 5.0
	for pass_ink: bool in [true, false]:
		var c := KitArt.ink() if pass_ink else Color.WHITE
		var g := 1.0 if pass_ink else 0.0
		for cx: float in [0.0, 1.0]:
			for cy: float in [0.0, 1.0]:
				var x := r.position.x + cx * (r.size.x - 1.0)
				var y := r.position.y + cy * (r.size.y - 1.0)
				var hx := x - cx * (l - 1.0)
				var vy := y - cy * (l - 1.0)
				draw_rect(Rect2(hx - g, y - g, l + g * 2.0, 1.0 + g * 2.0), c)
				draw_rect(Rect2(x - g, vy - g, 1.0 + g * 2.0, l + g * 2.0), c)
