class_name LinksChart
extends Node2D
## M117.4 (mockup v37f, owner 2026-12-13): the LINKS chart, a reference card over the paused run.
## CardGame opens it from a click on the passives bar or Tab (the `patch_history` action), in a run
## and in the tutorial; Tab or Esc closes it (`closed`), 1-4 or a click on a tab picks a page, Q / E
## or the arrows flip. It opens on the page last seen this session (page 1 the first time). Drawn
## by KitLinks at the 640 x 360 frame's art size; CardGame sets `scale` so it stays whole-pixel on
## smaller frames, and `bar` (the passives bar, this node's px) for the lit hole in the dim.
## Its numbers are the game's: CardCombos.LINKS, the modules' edges, Tuning's boost per LV. No
## tween, no blink: nothing for reduce_flashing to calm.

signal closed

static var last_page := 0           ## the page last seen this session

var page := 0
var done := false
var bar := Rect2()                   ## the passives bar, this node's px (lit, bracketed)
var frame := Rect2()                 ## the art frame, this node's px (dimmed)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	page = last_page


## What KitLinks draws from: the links (CardCombos.LINKS with each one's chip glyph and ramp), the
## modules' edges and tags, the boost one LV gives per seam, and page 4's example hover tags.
static func data() -> Dictionary:
	var links: Array = []
	for row: Array in CardCombos.LINKS:
		var name := String(row[0])
		var src := String((row[1] as Array)[0])
		links.append({"name": name, "colour": String(row[5]), "amount": float(row[3]), "readout": String(row[4]),
			"glyph": BuffBar.glyph_of("snap", name), "ramp": BuffBar.rim_of("snap", src), "src": src})
	var tags := {}
	for id: String in CardCombos.EDGES:
		tags[id] = CardModules.tag_of(id)
	var step := Tuning.card_term_link_step
	var ex: Dictionary = links[0]
	var lv_extra := step * KitLinks.EX_LV
	var c := {"kind": "snap", "name": ex["name"], "n": KitLinks.EX_N, "src": ex["src"], "life": 0.0,
		"readout": CardCombos.stacked_readout(String(ex["name"]), KitLinks.EX_N, lv_extra)}
	return {"links": links, "edges": CardCombos.EDGES, "tags": tags, "step": step, "heat": Tower.heat_of(0, 2),
		"tips": BuffBar.tip_lines(c, {String(ex["name"]): lv_extra})}


static func page_tex(p: int) -> Texture2D:
	return KitArt.tex_of("links_page|%d|%s" % [p, str(Tuning.card_term_link_step)], func() -> KitBuf: return KitLinks.page(p, data()))


func set_page(p: int) -> void:
	page = clampi(p, 0, KitLinks.PAGES.size() - 1)
	last_page = page
	queue_redraw()


func close() -> void:
	if done:
		return
	done = true
	closed.emit()


## One input event (`at`: the pointer in this node's px). True: ours (every key and click is: the
## run waits under the chart).
func handle(event: InputEvent, at := Vector2.INF) -> bool:
	if done:
		return false
	var key := event as InputEventKey
	if key != null:
		if not key.pressed or key.echo:
			return true
		var k := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		if event.is_action_pressed(&"patch_history") or event.is_action_pressed(&"pause") or k == KEY_ESCAPE or k == KEY_TAB:
			close()
		elif k >= KEY_1 and k <= KEY_4:
			set_page(k - KEY_1)
		elif k >= KEY_KP_1 and k <= KEY_KP_4:
			set_page(k - KEY_KP_1)
		elif key.keycode == KEY_Q or k == KEY_LEFT or k == KEY_A:
			set_page((page + KitLinks.PAGES.size() - 1) % KitLinks.PAGES.size())
		elif key.keycode == KEY_E or k == KEY_RIGHT or k == KEY_D:
			set_page((page + 1) % KitLinks.PAGES.size())
		return true
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and at != Vector2.INF:
		for i in KitLinks.PAGES.size():
			if Rect2(KitLinks.tab_rect(i)).has_point(at):
				set_page(i)
				return true
		if bar.has_point(at):
			close()   # the bar again: the chart goes
		return true
	if event is InputEventJoypadButton and (event.is_action_pressed(&"patch_history") or event.is_action_pressed(&"pause")):
		close()
		return true
	return event is InputEventMouse or event is InputEventJoypadButton


func _draw() -> void:
	# The run dimmed, the passives bar left lit and bracketed (what opens and closes the chart).
	var dim := KitArt.alpha(KitArt.ink(), 0.8)
	var f := frame if frame.size != Vector2.ZERO else Rect2(Vector2.ZERO, Vector2(KitLinks.W, KitLinks.H))
	if bar.size == Vector2.ZERO:
		draw_rect(f, dim)
	else:
		var hole := bar.intersection(f)
		draw_rect(Rect2(f.position, Vector2(f.size.x, hole.position.y - f.position.y)), dim)
		draw_rect(Rect2(f.position.x, hole.end.y, f.size.x, f.end.y - hole.end.y), dim)
		draw_rect(Rect2(f.position.x, hole.position.y, hole.position.x - f.position.x, hole.size.y), dim)
		draw_rect(Rect2(hole.end.x, hole.position.y, f.end.x - hole.end.x, hole.size.y), dim)
		var r := bar.grow(1.0)
		var w := KitArt.WHITE
		for c: Vector2 in [r.position, Vector2(r.end.x - 4, r.position.y), Vector2(r.position.x, r.end.y - 1), Vector2(r.end.x - 4, r.end.y - 1)]:
			draw_rect(Rect2(c, Vector2(4, 1)), w)
		for c: Vector2 in [r.position, Vector2(r.end.x - 1, r.position.y), Vector2(r.position.x, r.end.y - 4), Vector2(r.end.x - 1, r.end.y - 4)]:
			draw_rect(Rect2(c, Vector2(1, 4)), w)
		var tab := KitArt.tex_of("links_tab_word", func() -> KitBuf: return KitArt.text_buf("TAB", KitArt.c("bone", 3), false, null, KitArt.ink()))
		draw_texture(tab, Vector2(r.end.x + 4, r.position.y + floorf((r.size.y - 9) / 2.0)))
	draw_texture(page_tex(page), Vector2.ZERO)
