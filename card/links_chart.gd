class_name LinksChart
extends Node2D
## M117.4 (mockup v37f, owner 2026-12-13): the LINKS chart, a reference card over the paused run.
## CardGame opens it from a click on the LINKS button right of the passives bar (Polish 2026-12-16; the bar before) or Tab (the `patch_history` action), in a run
## and in the tutorial; Tab or Esc closes it (`closed`), 1-4 or a click on a tab picks a page, Q / E
## or the arrows flip. It opens on the page last seen this session (page 1 the first time). Drawn
## by KitLinks at the 640 x 360 frame's art size; CardGame sets `scale` so it stays whole-pixel on
## smaller frames, and `bar` (the passives bar, this node's px) for the lit hole in the dim.
## Its numbers are the game's: CardCombos.LINKS, the modules' edges, Tuning's boost per LV. No
## tween, no blink: nothing for reduce_flashing to calm.
## M118 (owner 2026-12-13: the patch notes in a run, "let's put it on TAB"): two sections, LINKS (the
## four pages) and CODEX (the Patch Notes board, a PatchBoard child in its `sections` look: the same
## LINKS | CODEX tabs in its header, TAB: BACK). A click on a section tab or 5 opens CODEX, 1-4 a
## LINKS page; Q / E run one loop: LINKS 1-4, then CODEX's boards, then LINKS 1 again. In CODEX the
## arrows, WASD and the mouse are the board's. It reopens on the section last seen; seeing CODEX
## spends its NEW flags when the chart closes (`codex_seen`, the host).

signal closed

static var last_page := 0           ## the page last seen this session
static var last_section := 0        ## M118: 0 LINKS, 1 CODEX (the section last seen this session)

var page := 0
var section := 0                     ## M118
var codex: PatchBoard                ## M118: the board while CODEX is up
var codex_seen := false              ## M118: CODEX was opened this time
var build := ""                      ## M118: for the board's rev line
var calm := false                    ## M118: the board's reduce_flashing
var done := false
var bar := Rect2()                   ## the passives bar, this node's px (M118: under the chart now; kept for the host)
var frame := Rect2()                 ## the art frame, this node's px (dimmed)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	page = last_page
	if last_section == 1:
		set_section(1)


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
	set_section(0)
	queue_redraw()


## M118: LINKS (0) or CODEX (1). `board`: CODEX's board to show (-1: the first).
func set_section(s: int, board := -1) -> void:
	section = s
	last_section = s
	if s == 1:
		if codex == null:
			codex = PatchBoard.new()
			codex.name = "Codex"
			codex.sections = true
			codex.calm = calm
			codex.keyl = PatchBoard.q_label()
			codex.setup(build)
			codex.closed.connect(close)
			add_child(codex)
		if board >= 0:
			codex.calm = true   # a jump, not a slide
			codex.page = 0
			while codex.page < board and codex.flip(1):
				pass
			codex.calm = calm
		codex_seen = true
	elif codex != null:
		codex.queue_free()
		codex = null
	queue_redraw()


## M118: Q / E's loop: LINKS 1-4, CODEX's boards, LINKS 1 again.
func step_loop(dir: int) -> void:
	var n := KitLinks.PAGES.size()
	if section == 0 or (dir > 0 and codex.page >= codex.pages - 1) or (dir < 0 and codex.page == 0):
		Sound.ui(&"ui_tab")   # M140 (mockup v48): the drive head seeks (CODEX's own flips play codex_flip)
	if section == 0:
		if dir > 0 and page == n - 1:
			set_section(1, 0)
		elif dir < 0 and page == 0:
			set_section(1, 99)
		else:
			set_page(page + dir)
		return
	if dir > 0 and codex.page >= codex.pages - 1:
		set_page(0)
	elif dir < 0 and codex.page == 0:
		set_page(n - 1)
	else:
		codex.flip(dir)


func close() -> void:
	if done:
		return
	done = true
	Sound.ui(&"ui_back")   # M140 (mockup v48): the relay drops out
	closed.emit()


## Mobile Port Phase 2: the BACK plate on a phone, over the frame's "TAB: BACK" (chart px).
static func back_rect() -> Rect2:
	var w := KitArt.text_width(KitLinks.FOOT) + 4
	return Rect2(614 - w, 10, w, 18)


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
		elif k == KEY_5 or k == KEY_KP_5:
			set_section(1)
		elif section == 1:
			if k == KEY_Q:
				step_loop(-1)
			elif k == KEY_E:
				step_loop(1)
			else:
				codex.handle(event)   # the arrows, WASD: the board's cursor
		elif key.keycode == KEY_Q or k == KEY_LEFT or k == KEY_A:
			step_loop(-1)
		elif key.keycode == KEY_E or k == KEY_RIGHT or k == KEY_D:
			step_loop(1)
		return true
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and at != Vector2.INF:
		for s in KitLinks.SECTIONS.size():   # M118: LINKS | CODEX (the board draws them higher)
			if Rect2(KitLinks.section_rect(s)).has_point(at):
				if s != section:
					set_section(s)
				return true
		if section == 1:
			if not Rect2(KitBoard.READ.position + Vector2i(KitBoard.READ.size.x - 70, 0), Vector2i(70, 16)).has_point(at):
				codex.handle(event, at)   # its side arrows (its BACK corner would close the whole chart: TAB is the way)
			else:
				close()
			return true
		for i in KitLinks.PAGES.size():
			if Rect2(KitLinks.tab_rect(i)).grow(2.0 if Mobile.is_mobile() else 0.0).has_point(at):
				set_page(i)
				return true
		if Mobile.is_mobile() and back_rect().grow(4.0).has_point(at):
			close()   # Mobile Port Phase 2: no Tab or Esc on a phone: the BACK plate
		return true   # M118: the chart covers the bar now (Tab or Esc close it)
	if section == 1 and event is InputEventMouseMotion and at != Vector2.INF:
		codex.handle(event, at)
		return true
	if event is InputEventJoypadButton and (event.is_action_pressed(&"patch_history") or event.is_action_pressed(&"pause")):
		close()
		return true
	return event is InputEventMouse or event is InputEventJoypadButton


## Mobile: the open section's underline breathes (KitLinks.breathe): a redraw a frame, on a phone only.
func _process(_delta: float) -> void:
	if Mobile.is_mobile() and section == 0 and not calm:
		queue_redraw()


func _draw() -> void:
	# M118 (owner: "links should be fullscreen"): both sections fill the 640 x 360 frame; the run
	# round it (a frame wider than the chart) is dimmed. The passives bar's lit hole is gone (covered).
	var f := frame if frame.size != Vector2.ZERO else Rect2(Vector2.ZERO, Vector2(KitLinks.W, KitLinks.H))
	draw_rect(f, KitArt.alpha(KitArt.ink(), 0.8))
	if section == 0:
		draw_texture(page_tex(page), Vector2.ZERO)   # M118: CODEX's board is a child, drawn over
		if Mobile.is_mobile():
			KitLinks.breathe(self, 0, Vector2.ZERO, Time.get_ticks_msec() / 1000.0, calm)
			var r := back_rect()
			draw_rect(r, KitArt.ink().lerp(KitArt.c("ink", 1), 0.6))   # over "TAB: BACK"
			var plate := TouchControls._word_tex("BACK", "bone")
			draw_texture(plate, Vector2(r.end.x - plate.get_width(), r.position.y))
