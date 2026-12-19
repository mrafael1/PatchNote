class_name TrainingPanel
extends Node2D
## M120.3 (owner 2026-12-13): the training ground's cable dialogue, the run's Shop panel look
## (KitShop.frame and cells) with three tabs: MODULES (its tab reads MODS) (every module discovered, CardProfile, each
## in the state chosen with W / S: PROTOTYPE, 1.0, OVERCLOCKED), GUNS (every gun discovered, the
## pistol always), LINKS (a LV UP of each link colour). Everything is free (owner's pick). E (or a
## click) takes the chosen cell: a module lands on the floor as a chip, a gun as a floor gun (taken
## the run's way), a link levels up at once. Q (or a click on a tab) flips the tab; left / right
## choose; Esc, the pause key or a right click leaves. The room waits while it is up (PAUSE).
## The training ground (CardTraining) owns the rules: this node shows its lists and calls `take`.
## Polish (owner 2026-12-15):
##   - the list keeps its scroll (`top`): only a choice off screen scrolls it, never a hover;
##   - a search field right of the tabs: F (or a click on it) types in it; the field takes every
##     printable key then (letters, digits, space, -), the panel keeps the arrows, Enter (take),
##     Backspace (a letter off), Tab (done typing, the filter stays) and Esc (clears the text, then
##     closes); the list shows only what matches (an id or a title, any tab);
##   - X (or a click on its row) purges the cable's chips and guns from the floor (CardTraining.purge);
##   - the caps are the player's layout (InputSetup.physical_cap: Z / A on AZERTY), and the state row
##     under the cells reads [W][UP] [S][DOWN] V0.1 > V1.0 > OC, the chosen one lit.

signal closed

const PAUSE := &"card_training_cable"
const TABS: Array[String] = ["modules", "guns", "links"]
## Polish (owner 2026-12-15: "clear version indicators (V0.1 -> V1 -> V2)"): PROTOTYPE, 1.0, OVERCLOCKED.
const STATE_LABELS: Array[String] = ["V0.1", "V1.0", "OC"]   # owner 2026-12-15: OC, as everywhere else
const FIND_KEY := KEY_F                    ## Polish (owner 2026-12-15): the search field takes the keys (physical)
const PURGE_KEY := KEY_X                   ## Polish (owner 2026-12-15): the cable's things leave the floor (physical)
const FIND := Rect2i(228, 31, 66, 12)      ## Polish (owner 2026-12-15): the search field (panel px), right of the tabs
const FIND_CHARS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 -"
const STRIP := Rect2i(82, 109, 212, 12)    ## Polish (owner 2026-12-15): the state row and ESC under the cells
const SAID_MS := 1500                      ## Polish (owner 2026-12-15): a purge's line stays this long

var training: CardTraining
var page := "modules"
var sel := 0
var top := 0                               ## Polish (owner 2026-12-15): the first cell shown (the scroll)
var state := 0                             ## the state a module is taken in (CardModule.PROTOTYPE ..)
var query := ""                            ## Polish (owner 2026-12-15): the search field's text (upper case)
var typing := false                        ## Polish (owner 2026-12-15): the search field has the keys
var done := false
var _key := ""
var _flash_at := -100000
var _said := ""                            ## Polish (owner 2026-12-15): a line said for SAID_MS (the purge's)
var _said_at := -100000


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS


## The cells of the tab shown (KitShop.cell's values; `id` is what `take` gets).
func cells() -> Array:
	var out: Array = []
	if training == null:
		return out
	match page:
		"modules":
			for id: String in training.modules():
				if matches([id, CardModules.title_of(id)]):   # Polish (owner 2026-12-15): the search
					out.append({"kind": "chip", "item": id, "id": id, "tag": CardModules.tag_of(id), "st": state, "label": STATE_LABELS[state]})
		"guns":
			for id: String in training.guns():
				if matches([id]):
					out.append({"kind": "weapon", "item": id, "id": id, "label": "FREE"})
		"links":
			for row: Array in CardCombos.LINKS:
				var name := String(row[0])
				if matches([name]):
					out.append({"kind": "link", "item": name, "id": name, "ramp": String(row[5]), "short": name.get_slice(" ", 0),
						"label": "LV %d" % training.link_lv(name)})
	var now := Time.get_ticks_msec()
	for i in out.size():
		out[i]["sel"] = i == sel
		out[i]["flash"] = i == sel and now - _flash_at < 250 and not SaveGame.reduce_flashing()
	return out


## The cable's line for this tab.
func line() -> String:
	if _said != "" and Time.get_ticks_msec() - _said_at < SAID_MS:
		return _said   # Polish (owner 2026-12-15): the purge's line
	if cells().is_empty() and query != "":
		return "NOTHING MATCHES \"%s\"." % query
	if cells().is_empty():
		return "NOTHING FOUND YET. PLAY A RUN."
	match page:
		"modules":
			return "ANY MODULE YOU FOUND. FREE."
		"guns":
			return "ANY GUN YOU FOUND. FREE."
	return Mobile.copy("LINK LEVELS. FREE. ESC LEAVES.", "LINK LEVELS. FREE.")


## Polish (owner 2026-12-15): the caps the player's layout prints at the keys handle() reads (physical
## keys: Q is A on AZERTY); the state's keys and ESC are on the row under the cells (strip).
func keys() -> Array:
	var n := training.cable_items().size() if training != null else 0
	if Mobile.is_mobile():   # a phone: the tap, then the two plates to tap (no key)
		return [[KitCard.use_key, "TAKE"], ["", "TAP A TAB"], ["", "PURGE %d" % n if n > 0 else "PURGE"]]
	return [[KitCard.use_key, "TAKE"], [InputSetup.physical_cap(KEY_Q), "TAB"], [InputSetup.physical_cap(PURGE_KEY), "PURGE %d" % n if n > 0 else "PURGE"]]


## Polish (owner 2026-12-15): the search: true when one of `words` (an id, a title) holds the text.
func matches(words: Array) -> bool:
	if query == "":
		return true
	for w: Variant in words:
		if String(w).to_upper().replace("_", " ").contains(query):
			return true
	return false


## Polish (owner 2026-12-15): the search field's text is `q`: the list starts again at its first match.
func set_query(q: String) -> void:
	if q == query:
		return
	query = q
	sel = 0
	top = 0
	queue_redraw()


## Polish (owner 2026-12-15): the purge: the cable's chips and guns leave the floor; the cable says so.
func purge() -> int:
	var n := training.purge() if training != null else 0
	_said = "FLOOR CLEARED: %d GONE." % n if n > 0 else "NOTHING OF MINE ON THE FLOOR."
	_said_at = Time.get_ticks_msec()
	queue_redraw()
	return n


## The first cell shown (the list scrolls past KitShop.CELLS_MAX). Polish (owner 2026-12-15): it was
## worked out from `sel` (the chosen cell at the right end), so a hover that chose a cell to its left
## threw the list back to the start; the scroll is `top` now, moved only to bring the chosen cell on
## screen (_keep_in_view).
func first() -> int:
	return clampi(top, 0, maxi(0, cells().size() - KitShop.CELLS_MAX))


## Polish (owner 2026-12-15): the list scrolls just enough to show the chosen cell.
func _keep_in_view() -> void:
	var n := cells().size()
	if sel < top:
		top = sel
	elif sel >= top + KitShop.CELLS_MAX:
		top = sel - KitShop.CELLS_MAX + 1
	top = clampi(top, 0, maxi(0, n - KitShop.CELLS_MAX))


func cell_rect(i: int) -> Rect2:
	var j := i - first()
	if j < 0 or j >= KitShop.CELLS_MAX:
		return Rect2()
	return Rect2(Vector2(KitShop.CELLS_AT + Vector2i(j * KitShop.CELL_STEP, 0)), Vector2(KitShop.CELL))


func tab_rect(i: int) -> Rect2:
	return Rect2(Vector2(KitShop.TABS_AT + Vector2i(i * (KitShop.TAB.x + 4), 0)), Vector2(KitShop.TAB))


func set_page(p: String) -> void:
	if p == page or not p in TABS:
		return
	page = p
	sel = 0
	top = 0   # Polish (owner 2026-12-15)
	queue_redraw()


func choose(i: int) -> void:
	var n := cells().size()
	if n == 0:
		return
	sel = clampi(i, 0, n - 1)
	_keep_in_view()   # Polish (owner 2026-12-15): a cell on screen (a hover) leaves the scroll as it is
	queue_redraw()


## W / S on MODULES: the state the modules are taken in.
func step_state(d: int) -> void:
	if page != "modules":
		return
	state = wrapi(state + d, CardModule.PROTOTYPE, CardModule.OVERCLOCKED + 1)
	queue_redraw()


## E or a click: the chosen cell is taken. True when it went through.
func act() -> bool:
	var list := cells()
	if list.is_empty():
		return false
	var c: Dictionary = list[clampi(sel, 0, list.size() - 1)]
	var ok := training.take(page, String(c["id"]), state)
	if ok:
		_flash_at = Time.get_ticks_msec()
	queue_redraw()
	return ok


func close() -> void:
	if done:
		return
	done = true
	closed.emit()


## An input event while the panel is up (`at`: this node's px for the mouse). True: the panel's.
func handle(event: InputEvent, at := Vector2.INF) -> bool:
	if done:
		return false
	var key := event as InputEventKey
	if key != null:
		if not key.pressed:
			return true
		var k := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		if typing:
			_type(key, k)   # Polish (owner 2026-12-15): the search field has the keys
			return true
		if key.echo:
			return true
		if k == KEY_ESCAPE and query != "":
			set_query("")   # Polish (owner 2026-12-15): Esc clears the search first, then closes
		elif k == KEY_ESCAPE or event.is_action_pressed(&"pause"):
			close()
		elif k == FIND_KEY:
			typing = true   # Polish (owner 2026-12-15)
			queue_redraw()
		elif k == PURGE_KEY:
			purge()   # Polish (owner 2026-12-15)
		elif k == KEY_Q:
			set_page(TABS[(TABS.find(page) + 1) % TABS.size()])
		elif event.is_action_pressed(&"interact") or k == KEY_E or k == KEY_ENTER or k == KEY_SPACE:
			act()
		elif k == KEY_UP or k == KEY_W:
			step_state(1)
		elif k == KEY_DOWN or k == KEY_S:
			step_state(-1)
		elif k == KEY_LEFT or k == KEY_A:
			choose(sel - 1)
		elif k == KEY_RIGHT or k == KEY_D:
			choose(sel + 1)
		elif k >= KEY_1 and k <= KEY_9:
			choose(first() + k - KEY_1)
		return true
	var click := event as InputEventMouseButton
	if click != null and at != Vector2.INF:
		if not click.pressed:
			return true
		if click.button_index == MOUSE_BUTTON_RIGHT:
			close()
			return true
		if click.button_index == MOUSE_BUTTON_WHEEL_UP or click.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			step_state(1 if click.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
			return true
		if click.button_index != MOUSE_BUTTON_LEFT:
			return true
		# Polish (owner 2026-12-15): a click on the search field types in it, anywhere else stops typing;
		# a click on the PURGE row purges.
		typing = Rect2(FIND).has_point(at)
		if typing:
			queue_redraw()
			return true
		if purge_rect().has_point(at):
			purge()
			return true
		for i in TABS.size():
			if tab_rect(i).has_point(at):
				set_page(TABS[i])
				return true
		for i in cells().size():
			if cell_rect(i).has_point(at):
				if i != sel:
					choose(i)
				act()
				return true
		if not Rect2(Vector2.ZERO, Vector2(KitShop.PANEL)).has_point(at):
			close()
		return true
	var motion := event as InputEventMouseMotion
	if motion != null and at != Vector2.INF:
		for i in cells().size():
			if cell_rect(i).has_point(at) and i != sel:
				choose(i)
		return true
	if event is InputEventJoypadButton:
		if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
			close()
		elif event.is_action_pressed(&"interact"):
			act()
		elif event.is_action_pressed(&"ui_left"):
			choose(sel - 1)
		elif event.is_action_pressed(&"ui_right"):
			choose(sel + 1)
		elif event.is_action_pressed(&"ui_up"):
			step_state(1)
		elif event.is_action_pressed(&"ui_down"):
			step_state(-1)
		return true
	return event is InputEventMouse


## Polish (owner 2026-12-15): a key while the search field has the keys. A printable key types (the
## layout's character: key.unicode), Backspace takes a letter off, Enter takes the chosen cell, Tab
## stops typing (the filter stays), Esc clears the text then closes; the arrows keep their jobs.
## No other shortcut runs meanwhile (E, Q, W, S, X, the digits and the pause key are letters here).
func _type(key: InputEventKey, k: int) -> void:
	if key.echo and k in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_TAB]:
		return
	match k:
		KEY_ESCAPE:
			if query != "":
				set_query("")
			else:
				typing = false
				close()
		KEY_BACKSPACE:
			if query != "":
				set_query(query.left(query.length() - 1))
		KEY_ENTER, KEY_KP_ENTER:
			act()
		KEY_TAB:
			typing = false
		KEY_LEFT:
			choose(sel - 1)
		KEY_RIGHT:
			choose(sel + 1)
		KEY_UP:
			step_state(1)
		KEY_DOWN:
			step_state(-1)
		_:
			if key.unicode <= 0 or key.ctrl_pressed or key.alt_pressed or key.meta_pressed:
				return
			var ch := String.chr(key.unicode).to_upper()
			if ch.length() != 1 or not FIND_CHARS.contains(ch) or (query == "" and ch == " "):
				return
			if KitArt.text_width(query + ch) > FIND.size.x - 6:
				return   # the field is full
			set_query(query + ch)
	queue_redraw()


## Polish (owner 2026-12-15): the PURGE key row (panel px; KitShop.frame draws the rows 15 px apart).
func purge_rect() -> Rect2:
	return Rect2(Vector2(KitShop.KEYS_AT + Vector2i(0, 2 * 15)), Vector2(KitShop.PORTRAIT.size.x - 2, KitCard.KEY.y))


## Polish (owner 2026-12-15): the caret blinks (steady with reduce_flashing).
func _caret_on() -> bool:
	return typing and (SaveGame.reduce_flashing() or (Time.get_ticks_msec() / 500) % 2 == 0)


func _process(_delta: float) -> void:
	var key := page + str(sel) + str(top) + str(state) + query + str(typing) + str(_caret_on()) + line() + str(cells())
	if key != _key:
		_key = key
		queue_redraw()


func _draw() -> void:
	if training == null:
		return
	var l := line()
	var p := "mods" if page == "modules" else page
	var tabs := ["MODS", "GUNS", "LINKS"]   # MODULES is wider than a tab
	var ks := keys()
	draw_texture(KitArt.tex_of("train_frame|%s|%s|%s" % [l, p, str(ks)], func() -> KitBuf: return KitShop.frame(l, p, tabs, ks)), Vector2.ZERO)
	# Polish (owner 2026-12-15): the search field and the state row.
	var q := query
	var ty := typing
	var caret := _caret_on()
	draw_texture(KitArt.tex_of("train_find|%s|%s|%s" % [q, str(ty), str(caret)], func() -> KitBuf: return find_field(q, ty, caret)), Vector2(FIND.position))
	var mods := page == "modules"
	var st := state
	var up := InputSetup.physical_cap(KEY_W)
	var down := InputSetup.physical_cap(KEY_S)
	draw_texture(KitArt.tex_of("train_strip|%s|%d|%s|%s" % [str(mods), st, up, down], func() -> KitBuf: return strip(mods, st, up, down)), Vector2(STRIP.position))
	var list := cells()
	if list.is_empty():
		var empty := "NO MATCH" if query != "" else "NOTHING YET"
		var note := KitArt.tex_of("train_empty|%s" % empty, func() -> KitBuf: return KitShop.empty_note(empty))
		draw_texture(note, Vector2(KitShop.CELLS_AT) + Vector2(4, 20))
		return
	for i in list.size():
		var r := cell_rect(i)
		if r.size == Vector2.ZERO:
			continue
		var v: Dictionary = list[i]
		draw_texture(KitArt.tex_of("shop_cell|%s" % str(v), func() -> KitBuf: return KitShop.cell(v)), r.position)


# --- Polish (owner 2026-12-15): the search field and the state row, drawn -----------------------------

## The search field (FIND.size): an ink box, its text and caret while typing; empty and idle: the
## F cap and FIND in grey (the key that types in it).
static func find_field(q: String, on: bool, caret: bool) -> KitBuf:
	var g := KitBuf.new(FIND.size.x, FIND.size.y)
	g.rect(0, 0, g.w, g.h, KitArt.ink())
	g.rect(1, 1, g.w - 2, g.h - 2, KitArt.c("ink", 2) if on else KitArt.c("ink", 1))
	if on:
		g.rect(1, 1, g.w - 2, 1, KitArt.c("bone", 3))   # lit while it has the keys
	if q == "" and not on:
		var cap := InputSetup.physical_cap(FIND_KEY)
		KitCard.key(g, 0, 0, cap, false)
		KitArt.text(g, "FIND", KitCard.KEY.x + 3, 2, KitArt.c("ink", 4))
		return g
	var w := KitArt.text(g, q, 3, 2, KitArt.c("bone", 4))
	if caret:
		g.rect(mini(3 + w, g.w - 3), 2, 1, 8, KitArt.c("bone", 4))
	return g


## The row under the cells (STRIP.size): on MODULES the state's caps, [up][UP ARROW] [down][DOWN ARROW],
## then V0.1 > V1.0 > OC with the chosen state lit; ESC LEAVE at the right on every tab.
static func strip(mods: bool, st: int, up: String, down: String) -> KitBuf:
	var g := KitBuf.new(STRIP.size.x, STRIP.size.y)
	var x := 0
	if mods:
		for row: Array in [[up, true], [down, false]]:
			KitCard.key(g, x, 0, String(row[0]), false)
			x += KitCard.KEY.x + 1
			_arrow_cap(g, x, 0, bool(row[1]))
			x += KitCard.KEY.x + 4
		for i in STATE_LABELS.size():
			var s := STATE_LABELS[i]
			if i == st:
				g.rect(x - 1, 0, KitArt.text_width(s) + 2, g.h, KitArt.c("gold", 3))
			KitArt.text(g, s, x, 2, KitArt.ink() if i == st else KitArt.c("ink", 4))
			x += KitArt.text_width(s) + 2
			if i < STATE_LABELS.size() - 1:
				KitArt.text(g, ">", x, 2, KitArt.c("ink", 3))
				x += KitArt.text_width(">") + 3
	var esc := Mobile.copy("ESC LEAVE", "TAP OUTSIDE: LEAVE")
	KitArt.text(g, esc, g.w - KitArt.text_width(esc), 2, KitArt.c("ink", 4))
	return g


## A key cap with an arrow on its face (`up`: pointing up), the arrow keys' cap.
static func _arrow_cap(g: KitBuf, x: int, y: int, up: bool) -> void:
	KitCard.key(g, x, y, "", false)
	var k := KitArt.ink()
	var tip := y + 2 if up else y + 8
	var d := 1 if up else -1
	for i in 3:
		g.rect(x + 4 - i, tip + i * d, 1 + i * 2, 1, k)
	for i in 2:
		g.put(x + 4, tip + (3 + i) * d, k)
