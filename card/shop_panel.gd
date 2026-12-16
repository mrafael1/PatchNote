class_name ShopPanel
extends Node2D
## M117.6 (mockup v36h, owner 2026-12-13): the Shop's dialogue, opened with E at the tail in its
## room. ONE panel over the lower half of the room (KitShop.frame): the tail's USB head on the line
## (M117.6.1: named CABLE), one sentence, and the offers as cells with their prices (the chosen one in white
## brackets). BUY: the stock of the Shop's state (a heart, a weapon; 1.0 the bullet-mod card and the
## reroll; overclocked, sometimes a LINK LV UP). Q flips to SELL: the slotted chips (never the Shop) and the guns (never the last one,
## never the Katana's blade), each with what it pays. E (or a click on a cell) buys or sells the
## chosen one; left / right (A / D, the arrows, 1-5) choose; Esc, the pause key or a right click
## leaves. The run waits while it is up (ShopModule.PAUSE); CardGame hands it every input event.
## The rules are the module's (buy, load_bay / load_gun, buy("sell")): this node only shows them.

signal closed

var shop: CardModule
var page := "buy"
var sel := 0
var done := false
var _key := ""
var _flash_at := -100000


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS


## The cells of the page shown: [{kind, ...}] (KitShop.cell's values).
func cells() -> Array:
	var out: Array = []
	if shop == null:
		return out
	var now := Time.get_ticks_msec()
	if page == "buy":
		for kind: String in shop.call(&"kinds"):
			if kind == "sell":
				continue
			var c := {"kind": kind, "item": String(shop.call(&"item", kind)), "price": int(shop.call(&"price", kind)),
				"can": bool(shop.call(&"can_buy", kind)), "sold": bool(shop.call(&"sold", kind))}
			if kind == "link":   # M117.6.1: the link's colour and its first word ("RAPID")
				var row := CardCombos.boost_row(String(c["item"]))
				c["ramp"] = String(row[5]) if not row.is_empty() else "cyan"
				c["short"] = String(c["item"]).get_slice(" ", 0)
			out.append(c)
	else:
		for e: Dictionary in shop.call(&"sell_entries"):
			out.append(e.duplicate())
	for i in out.size():
		out[i]["sel"] = i == sel
		out[i]["no"] = i == sel and now - int(shop.get(&"deny_at")) < 400
		out[i]["flash"] = i == sel and now - _flash_at < 250 and not SaveGame.reduce_flashing()
	return out


## The serpent's line for this page.
func line() -> String:
	if page == "sell":
		return "WHAT ARE YOU SELLING?" if not (shop.call(&"sell_entries") as Array).is_empty() else "NOTHING I WANT. KEEP IT."
	return "PLUGGED IN. HERE IS THE STOCK."


## The first cell shown (the SELL page scrolls past KitShop.CELLS_MAX).
func first() -> int:
	return clampi(sel - KitShop.CELLS_MAX + 1, 0, maxi(0, cells().size() - KitShop.CELLS_MAX))


## Cell `i`'s rect, this node's px (an empty rect when it is not shown).
func cell_rect(i: int) -> Rect2:
	var j := i - first()
	if j < 0 or j >= KitShop.CELLS_MAX:
		return Rect2()
	return Rect2(Vector2(KitShop.CELLS_AT + Vector2i(j * KitShop.CELL_STEP, 0)), Vector2(KitShop.CELL))


func tab_rect(i: int) -> Rect2:
	return Rect2(Vector2(KitShop.TABS_AT + Vector2i(i * (KitShop.TAB.x + 4), 0)), Vector2(KitShop.TAB))


func set_page(p: String) -> void:
	if p == page:
		return
	page = p
	sel = 0
	_pick()
	queue_redraw()


func choose(i: int) -> void:
	var n := cells().size()
	if n == 0:
		return
	sel = clampi(i, 0, n - 1)
	_pick()
	queue_redraw()


## SELL: the chosen entry goes onto the counter (the module loads it); BUY: nothing loaded.
func _pick() -> void:
	if page == "buy":
		shop.call(&"_give_back")
		return
	var list: Array = shop.call(&"sell_entries")
	if list.is_empty():
		shop.call(&"_give_back")
		return
	sel = clampi(sel, 0, list.size() - 1)
	var e: Dictionary = list[sel]
	if String(e["kind"]) == "gun":
		shop.call(&"load_gun", int(e["gun"]))
	else:
		shop.call(&"load_bay", int(e["bay"]))


## E or a click: the chosen cell is bought (or sold). True when it went through.
func act() -> bool:
	if page == "buy":
		var list := cells()
		if list.is_empty():
			return false
		var ok := bool(shop.call(&"buy", String(list[clampi(sel, 0, list.size() - 1)]["kind"])))
		if ok:
			_flash_at = Time.get_ticks_msec()
		queue_redraw()
		return ok
	if (shop.call(&"sell_entries") as Array).is_empty():
		shop.call(&"load_next")   # nothing to sell: its cue (the last gun: "KEEP ONE GUN.")
		queue_redraw()
		return false
	if (shop.get(&"selling") as Dictionary).is_empty():
		_pick()
	var sold := bool(shop.call(&"buy", "sell"))
	if sold:
		_flash_at = Time.get_ticks_msec()
		choose(sel)
	queue_redraw()
	return sold


func close() -> void:
	if done:
		return
	done = true
	closed.emit()


## An input event while the panel is up (`at`: this node's px for the mouse). True: it was the
## panel's (everything is: the run waits under it).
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
		elif key.keycode == KEY_Q or k == KEY_Q:
			set_page("sell" if page == "buy" else "buy")
		elif event.is_action_pressed(&"interact") or key.keycode == KEY_E or k == KEY_ENTER or k == KEY_SPACE:
			act()
		elif k == KEY_LEFT or k == KEY_A or event.is_action_pressed(&"move_left"):
			choose(sel - 1)
		elif k == KEY_RIGHT or k == KEY_D or event.is_action_pressed(&"move_right"):
			choose(sel + 1)
		elif k >= KEY_1 and k <= KEY_9:
			choose(k - KEY_1)
		return true
	var click := event as InputEventMouseButton
	if click != null and at != Vector2.INF:
		if not click.pressed:
			return true
		if click.button_index == MOUSE_BUTTON_RIGHT:
			close()
			return true
		if click.button_index != MOUSE_BUTTON_LEFT:
			return true
		for i in 2:
			if tab_rect(i).has_point(at):
				set_page("buy" if i == 0 else "sell")
				return true
		for i in cells().size():
			if cell_rect(i).has_point(at):
				if i != sel:
					choose(i)
				act()
				return true
		if not Rect2(Vector2.ZERO, Vector2(KitShop.PANEL)).has_point(at):
			close()   # a click on the room: the run goes on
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
		elif event.is_action_pressed(&"weapon_prev") or event.is_action_pressed(&"weapon_next") or event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_down"):
			set_page("sell" if page == "buy" else "buy")   # M145.2: LB / RB / d-pad up-down flip BUY / SELL (Q's job)
		return true
	return event is InputEventMouse


func _process(_delta: float) -> void:
	if shop == null:
		return
	var key := page + str(sel) + str(cells()) + str(shop.get(&"bought")) + str(shop.get(&"sales"))
	if key != _key:
		_key = key
		queue_redraw()


func _draw() -> void:
	if shop == null:
		return
	var l := line()
	var p := page
	draw_texture(KitArt.tex_of("shop_frame|%s|%s|%s" % [l, p, KitCard.use_key], func() -> KitBuf: return KitShop.frame(l, p)), Vector2.ZERO)
	var list := cells()
	if list.is_empty():
		var note := KitArt.tex_of("shop_empty", func() -> KitBuf: return KitShop.empty_note())
		draw_texture(note, Vector2(KitShop.CELLS_AT) + Vector2(4, 20))
		return
	for i in list.size():
		var r := cell_rect(i)
		if r.size == Vector2.ZERO:
			continue
		var v: Dictionary = list[i]
		draw_texture(KitArt.tex_of("shop_cell|%s" % str(v), func() -> KitBuf: return KitShop.cell(v)), r.position)
