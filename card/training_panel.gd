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

signal closed

const PAUSE := &"card_training_cable"
const TABS: Array[String] = ["modules", "guns", "links"]
const STATE_LABELS: Array[String] = ["PROTO", "1.0", "OC"]

var training: CardTraining
var page := "modules"
var sel := 0
var state := 0                             ## the state a module is taken in (CardModule.PROTOTYPE ..)
var done := false
var _key := ""
var _flash_at := -100000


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
				out.append({"kind": "chip", "item": id, "id": id, "tag": CardModules.tag_of(id), "st": state, "label": STATE_LABELS[state]})
		"guns":
			for id: String in training.guns():
				out.append({"kind": "weapon", "item": id, "id": id, "label": "FREE"})
		"links":
			for row: Array in CardCombos.LINKS:
				var name := String(row[0])
				out.append({"kind": "link", "item": name, "id": name, "ramp": String(row[5]), "short": name.get_slice(" ", 0),
					"label": "LV %d" % training.link_lv(name)})
	var now := Time.get_ticks_msec()
	for i in out.size():
		out[i]["sel"] = i == sel
		out[i]["flash"] = i == sel and now - _flash_at < 250 and not SaveGame.reduce_flashing()
	return out


## The cable's line for this tab.
func line() -> String:
	if cells().is_empty():
		return "NOTHING FOUND YET. PLAY A RUN."
	match page:
		"modules":
			return "ANY MODULE YOU FOUND. FREE."
		"guns":
			return "ANY GUN YOU FOUND. FREE."
	return "LINK LEVELS. FREE. ESC LEAVES."


func keys() -> Array:
	if page == "modules":
		return [[KitCard.use_key, "TAKE"], ["Q", "TAB"], ["W", "STATE"]]
	return [[KitCard.use_key, "TAKE"], ["Q", "TAB"], ["", "ESC LEAVE"]]


## The first cell shown (the list scrolls past KitShop.CELLS_MAX).
func first() -> int:
	return clampi(sel - KitShop.CELLS_MAX + 1, 0, maxi(0, cells().size() - KitShop.CELLS_MAX))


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
	queue_redraw()


func choose(i: int) -> void:
	var n := cells().size()
	if n == 0:
		return
	sel = clampi(i, 0, n - 1)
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
		if not key.pressed or key.echo:
			return true
		var k := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		if k == KEY_ESCAPE or event.is_action_pressed(&"pause"):
			close()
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


func _process(_delta: float) -> void:
	var key := page + str(sel) + str(state) + str(cells())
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
	var list := cells()
	if list.is_empty():
		var note := KitArt.tex_of("train_empty", func() -> KitBuf: return KitShop.empty_note("NOTHING YET"))
		draw_texture(note, Vector2(KitShop.CELLS_AT) + Vector2(4, 20))
		return
	for i in list.size():
		var r := cell_rect(i)
		if r.size == Vector2.ZERO:
			continue
		var v: Dictionary = list[i]
		draw_texture(KitArt.tex_of("shop_cell|%s" % str(v), func() -> KitBuf: return KitShop.cell(v)), r.position)
