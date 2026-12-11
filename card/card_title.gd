class_name CardTitle
extends Node2D
## M86 (PLAN 0.18, the friends playtest; owner: "a very basic one for playtest"): the start screen
## over the run's first room, in the kit's plate style (DifficultyPick's and the end screen's).
## "PATCH NOTES", then PLAY, TUTORIAL, DIFFICULTY (EASY / NORMAL; Enter or a click opens M84's
## DifficultyPick, left / right flips it here), QUIT. M87 (the friends build): CONTROLS (the controls
## card) and OPEN LOG FOLDER (the folder of the run log a friend sends back) before QUIT. Up / down (W / S, Tab) moves, Enter / Space /
## E takes; the mouse hovers and a click takes. It decides nothing itself: `chosen` carries the
## button's id and the host acts. No blink, no tween: nothing for reduce_flashing to calm.
## M114 (mockup v29): SETTINGS (the SettingsBoard) takes DIFFICULTY's place, after TUTORIAL (the pick
## shows Easy only, so its button goes; DIFFICULTY and "flip" stay in the code, unlisted). The same
## plate is the pause menu (`pause_menu()`): PAUSED, RESUME / SETTINGS / CONTROLS / QUIT TO TITLE,
## where Esc resumes. M114.1 (owner: "paused & control menu should have an electronic style too"):
## the pause menu is drawn on SettingsBoard's circuit board (`board`); the start screen stays plum.
## M122 (mockup v31, PLAN 0.19 the title): the start screen is a full frame (`desk`): a computer on a
## desk at night (KitDesk), the menu on its screen over a stage-1 room: PLAY, SETTINGS, FEEDBACK,
## QUIT (TUTORIAL and CONTROLS leave the title: a new save still plays the tutorial on the first
## PLAY, CONTROLS stays in the pause menu; OPEN LOG FOLDER moves into the feedback panel). It moves:
## the power LED blinks, the mug steams, the room's bugs walk on the screen. QUIT powers the screen
## off (the picture squashes to a line, then a dot; OFF_TIME, any key or click skips) before
## `chosen` carries it. Under reduce_flashing the LED stays lit and QUIT is instant.
## M122 (owner 2026-12-11, "diegetic PLAY"): PLAY locks the menu, fades the logo and the rows, lifts
## the veil while the glass glows, and zooms into the screen's centre (ZOOM_TIME) until the screen's
## room fills the frame; then `chosen` carries PLAY and the host fades the title off the live room.
## The zoom is a draw transform (the title lives on the UI layer, not under a Camera2D). Under
## reduce_flashing: the same zoom, no glow.

signal chosen(id: String)

const PLAY := "play"
const TUTORIAL := "tutorial"
const DIFFICULTY := "difficulty"
const QUIT := "quit"
const CONTROLS := "controls"            ## M87
const LOG := "log"                      ## M87
const FEEDBACK := "feedback"            ## M88 (owner 2026-12-06): the feedback panel, here instead of after each death
const SETTINGS := "settings"            ## M114
const RESUME := "resume"                ## M114: the pause menu's
const TO_TITLE := "to_title"            ## M114: the pause menu's
const IDS: Array[String] = [PLAY, SETTINGS, FEEDBACK, QUIT]   ## M122 (v31): four rows
const PAUSE_IDS: Array[String] = [RESUME, SETTINGS, CONTROLS, TO_TITLE]
const W := 220
const H := 236                          ## the start screen's plate (seven buttons)
const BTN := Vector2i(150, 21)
const BTN_Y := 50
const BTN_STEP := 24
const TITLE := "PATCH NOTES"
const FOOT := "ARROWS + ENTER, OR CLICK."
const PAUSE_TITLE := "PAUSED"
const PAUSE_FOOT := "ESC TO GO ON."
## M114.1: the board's layout (the pause menu).
const BOARD_W := 220
const BOARD_BTN := Vector2i(150, 15)
const BOARD_Y := 52                     ## the first button's top
const BOARD_STEP := 19
const PAUSE_LEGEND := [["U", "D", "MOVE"], ["ENTER", "OK"], ["ESC", "RESUME"]]
const OFF_TIME := 0.5                   ## M122: QUIT's power-off, seconds
const FPS := 8                          ## M122: the desk's motion ticks a second
const ZOOM_TIME := 0.9                  ## M122: PLAY's push into the screen, seconds
const GLOW := 0.7                       ## M122: the glass' glow at its peak (two thirds into the push)

var sel := 0
var level := Difficulty.EASY             ## shown on the DIFFICULTY button
var ids: Array[String] = IDS             ## M114: the buttons (the pause menu has its own)
var heading := TITLE
var foot := FOOT
var board := false                       ## M114.1: drawn on the circuit board (the pause menu)
var desk := false                        ## M122: the full-frame computer on a desk (the start screen)
var frame := Vector2i(KitDesk.FW, KitDesk.FH)   ## M122: the art frame the desk fills
var version := ""                        ## M122: the build line under the logo
var t := 0.0                             ## M122: seconds the desk has been up (its motion)
var off := -1.0                          ## M122: QUIT's power-off so far, seconds (-1: none)
var zoom := -1.0                         ## M122: PLAY's push so far, seconds (-1: none)
var zoomed := false                      ## M122: the push is done (the picture stays in, input stays locked)


## M122: the start screen, the computer on a desk filling `art_frame`.
static func desk_screen(art_frame: Vector2i, build := "") -> CardTitle:
	var d := CardTitle.new()
	d.desk = true
	d.frame = art_frame
	d.version = build
	return d


## M114: the pause menu (the start screen's plate, its own buttons).
static func pause_menu() -> CardTitle:
	var t := CardTitle.new()
	t.ids = PAUSE_IDS
	t.heading = PAUSE_TITLE
	t.foot = PAUSE_FOOT
	t.board = true
	return t


## M114: the plate's height for `n` buttons (seven: H).
static func height_for(n: int) -> int:
	return BTN_Y + n * BTN_STEP + 18


## The plate's full height in art px (the board's edge connector included).
func plate_h() -> int:
	return board_h(ids.size()) + 9 if board else height_for(ids.size())


func plate_w() -> int:
	return BOARD_W if board else W


## M114.1: the board's height for `n` buttons (its connector hangs 9 px under it).
static func board_h(n: int) -> int:
	return BOARD_Y + n * BOARD_STEP + 33


## M114.1: button `i`'s box on the board.
static func board_rect(i: int) -> Rect2:
	return Rect2(Vector2((BOARD_W - BOARD_BTN.x) / 2, BOARD_Y + i * BOARD_STEP), Vector2(BOARD_BTN))


## The button under `at` on this plate, -1 none.
func button_under(at: Vector2) -> int:
	if desk:
		var s := Vector2(KitDesk.screen_at(frame))
		for i in ids.size():
			if Rect2(KitDesk.plate_rect(i)).grow(1).has_point(at - s):
				return i
		return -1
	if not board:
		return button_at(at, ids.size())
	for i in ids.size():
		if board_rect(i).has_point(at):
			return i
	return -1


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(desk)


## M122: the desk's motion (a redraw a tick) and QUIT's power-off.
func _process(delta: float) -> void:
	var was := int(t * FPS)
	t += delta
	if off >= 0.0:
		off += delta
		if off >= OFF_TIME:
			_powered_off()
		queue_redraw()
	elif zoom >= 0.0:
		zoom += delta
		if zoom >= ZOOM_TIME:
			zoom = -1.0
			zoomed = true
			chosen.emit(PLAY)
		queue_redraw()
	elif int(t * FPS) != was:
		queue_redraw()


## M122: the screen is dark: QUIT goes to the host.
func _powered_off() -> void:
	if off < 0.0:
		return
	off = -1.0
	chosen.emit(QUIT)


## Button `i`'s box in this node's art px.
static func button_rect(i: int) -> Rect2:
	return Rect2(Vector2((W - BTN.x) / 2, BTN_Y + i * BTN_STEP), Vector2(BTN))


## The button under `at` (art px, this node's), -1 none (`n` buttons).
static func button_at(at: Vector2, n := -1) -> int:
	for i in (IDS.size() if n < 0 else n):
		if button_rect(i).has_point(at):
			return i
	return -1


## A button's caption.
static func caption(id: String, lvl: int) -> String:
	match id:
		PLAY:
			return "PLAY"
		TUTORIAL:
			return "TUTORIAL"
		DIFFICULTY:
			return "DIFFICULTY: %s" % Difficulty.TITLES[clampi(lvl, 0, 1)]
		CONTROLS:
			return "CONTROLS"
		LOG:
			return "OPEN LOG FOLDER"
		FEEDBACK:
			return "FEEDBACK"
		SETTINGS:
			return "SETTINGS"
		RESUME:
			return "RESUME"
		TO_TITLE:
			return "QUIT TO TITLE"
	return "QUIT"


func move(step: int) -> void:
	if step == 0:
		return
	sel = posmod(sel + step, ids.size())
	queue_redraw()


func set_level(lvl: int) -> void:
	level = clampi(lvl, Difficulty.EASY, Difficulty.NORMAL)
	queue_redraw()


## Takes button `i` (-1: the one selected).
func take(i := -1) -> void:
	if off >= 0.0 or zoom >= 0.0 or zoomed:
		return
	if i >= 0:
		sel = clampi(i, 0, ids.size() - 1)
	queue_redraw()
	if desk and ids[sel] == QUIT and not SaveGame.reduce_flashing() and is_inside_tree():
		off = 0.0   # M122: the screen powers off first (_process)
		return
	if desk and ids[sel] == PLAY and is_inside_tree():
		zoom = 0.0   # M122: the push into the screen first (_process)
		return
	chosen.emit(ids[sel])


## One input event. `at`: the pointer in this node's art px (INF: none, a key). True when it was ours
## (every key and click is: the run waits under the screen).
func handle(event: InputEvent, at := Vector2.INF) -> bool:
	if zoom >= 0.0 or zoomed:
		return true   # M122: PLAY's push: the menu is locked
	if off >= 0.0:
		# M122: QUIT's power-off: any key or click skips it.
		if (event is InputEventKey and (event as InputEventKey).pressed) or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed):
			_powered_off()
		return true
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var key := (event as InputEventKey).physical_keycode
		if key == KEY_NONE:
			key = (event as InputEventKey).keycode
		match key:
			KEY_UP, KEY_W:
				move(-1)
			KEY_DOWN, KEY_S, KEY_TAB:
				move(1)
			KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D:
				if ids[sel] == DIFFICULTY:
					chosen.emit("flip")
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E:
				if not (event as InputEventKey).alt_pressed:
					take()
			KEY_ESCAPE:
				if RESUME in ids:
					take(ids.find(RESUME))   # M114: the pause menu's Esc goes on
		return true
	if event is InputEventMouseMotion and at != Vector2.INF:
		var o := button_under(at)
		if o >= 0 and o != sel:
			sel = o
			queue_redraw()
		return true
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and at != Vector2.INF:
		if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var o := button_under(at)
			if o >= 0:
				take(o)
		return true
	return false


func _draw() -> void:
	if desk:
		_draw_desk()
		return
	if board:
		draw_texture(KitArt.tex_of("card_menu_board|%s|%s|%d" % [heading, ",".join(ids), sel], func() -> KitBuf:
			return art_board(sel, ids, heading)), Vector2.ZERO)
		return
	var tex := KitArt.tex_of("card_title|%s|%d|%d" % [heading, sel, level], func() -> KitBuf: return art(sel, level, ids, foot))
	draw_texture(tex, Vector2.ZERO)
	# The title, twice the kit's big letters (nearest: crisp pixels).
	var t := KitArt.tex_of("card_title_logo|" + heading, func() -> KitBuf:
		return KitArt.text_buf(heading, KitArt.c("gold", 4), true, KitArt.c("gold", 3), KitArt.ink()))
	var size := t.get_size() * 2.0
	draw_texture_rect(t, Rect2(Vector2(roundf((W - size.x) / 2.0), 10), size), false)


## M122: the computer on a desk: the back, the LED and the steam, the screen's room, its bugs, the
## veil, the menu, the glass; QUIT's power-off over the picture.
func _draw_desk() -> void:
	var calm := SaveGame.reduce_flashing()
	var tick := int(t * FPS)
	var o := Vector2(KitDesk.offset(frame))
	var s := Vector2(KitDesk.screen_at(frame))
	var fr := frame
	# M122: PLAY's push: eased, the screen's centre slides to the frame's while the scale grows until
	# the picture fills the frame.
	var e := 1.0 if zoomed else (ease(clampf(zoom / ZOOM_TIME, 0.0, 1.0), -2.2) if zoom >= 0.0 else 0.0)
	if e > 0.0:
		var c := s + Vector2(KitDesk.SW, KitDesk.SH) / 2.0
		var full := maxf(float(fr.x) / KitDesk.SW, float(fr.y) / KitDesk.SH)
		var sc := lerpf(1.0, full, e)
		draw_set_transform(c.lerp(Vector2(fr) / 2.0, e) - c * sc, 0.0, Vector2(sc, sc))
	draw_texture(KitArt.tex_of("title_desk|%d|%d" % [fr.x, fr.y], func() -> KitBuf: return KitDesk.back(fr)), Vector2.ZERO)
	# The power LED: lit 1.5 s, dark 0.5 s (steady under reduce_flashing); dark once QUIT powers off.
	if off >= 0.0 or (not calm and tick % 16 >= 12):
		var lp := o + Vector2(KitDesk.LED)
		draw_rect(Rect2(lp, Vector2(5, 5)), KitArt.c("lime", 0))
		draw_rect(Rect2(lp + Vector2.ONE, Vector2.ONE), KitArt.c("lime", 1))
	# The mug's steam rises a px every two ticks.
	var cols := KitDesk.steam_cols()
	var rise := (tick / 2) % KitDesk.STEAM_SPAN
	for p: Vector2i in KitDesk.STEAM:
		var y := KitDesk.STEAM_TOP + posmod(p.y - KitDesk.STEAM_TOP - rise, KitDesk.STEAM_SPAN)
		draw_rect(Rect2(o + Vector2(p.x, y), Vector2.ONE), cols[0])
		draw_rect(Rect2(o + Vector2(p.x + 1, y), Vector2.ONE), cols[1])
	var screen := Rect2(s, Vector2(KitDesk.SW, KitDesk.SH))
	if off < 0.0:
		draw_texture(KitArt.tex_of("title_room", func() -> KitBuf: return KitDesk.room()), s)
		_draw_sprite("player", 0, false, s + Vector2(KitDesk.PLAYER))
		for i in KitDesk.WALKERS.size():
			var wa := KitDesk.walker_at(i, t)
			_draw_sprite(String(KitDesk.WALKERS[i][0]), (tick / 2 + i) % 2, bool(wa[1]), s + (wa[0] as Vector2))
		draw_rect(screen, KitArt.alpha(KitArt.ink(), KitDesk.VEIL * (1.0 - e)))
		if e > 0.0 and not calm:
			draw_rect(screen, KitArt.alpha(KitArt.c("cyan", 4), GLOW * sin(e * PI * 0.75)))
		var caps: Array = []
		for id in ids:
			caps.append(caption(id, level))
		var v := version
		var f := foot
		var cur := sel
		var fade := clampf(1.0 - e * 2.5, 0.0, 1.0)
		if fade > 0.0:
			draw_texture(KitArt.tex_of("title_menu|%d|%s|%s|%s" % [cur, ",".join(caps), v, f], func() -> KitBuf:
				return KitDesk.menu(cur, caps, v, f)), s, Color(1, 1, 1, fade))
	else:
		_draw_power_off(screen, clampf(off / OFF_TIME, 0.0, 1.0))
	draw_texture(KitArt.tex_of("title_glass", func() -> KitBuf: return KitDesk.glass()), s, Color(1, 1, 1, 1.0 - e))
	draw_set_transform(Vector2.ZERO)


## M122: a kit sprite centred on `at`.
func _draw_sprite(spr: String, f: int, flip: bool, at: Vector2) -> void:
	var tex := KitArt.tex_of("title_spr|%s|%d|%s" % [spr, f, flip], func() -> KitBuf: return KitArt.sprite(spr, f, false, flip))
	draw_texture(tex, (at - tex.get_size() / 2.0).floor())


## M122: QUIT's power-off at `p` (0..1): the picture squashes to a bright line (first half), the line
## shrinks to a dot, the dot dies.
func _draw_power_off(screen: Rect2, p: float) -> void:
	draw_rect(screen, KitArt.ink())
	var c := screen.get_center().floor()
	var hot := KitArt.c("grey", 4)
	if p < 0.5:
		var h := maxf(1.0, roundf(lerpf(screen.size.y * 0.5, 1.0, p / 0.5)))
		draw_rect(Rect2(screen.position.x, c.y - floorf(h / 2.0), screen.size.x, h), KitArt.c("grey", 3))
		draw_rect(Rect2(screen.position.x, c.y, screen.size.x, 1), hot)
	elif p < 0.8:
		var w := maxf(2.0, roundf(lerpf(screen.size.x, 2.0, (p - 0.5) / 0.3)))
		draw_rect(Rect2(c.x - floorf(w / 2.0), c.y, w, 1), hot)
	else:
		draw_rect(Rect2(c.x - 1, c.y - 1, 2, 2), KitArt.alpha(hot, 1.0 - (p - 0.8) / 0.2))


## M114.1: the menu on the circuit board (SettingsBoard's shell): the buttons in a SYSTEM group, each
## wired to the side buses, a dark key face; the chosen one teal, gold-framed, its little arrow.
static func art_board(s: int, list: Array[String], title: String) -> KitBuf:
	var w := BOARD_W
	var h := board_h(list.size())
	var b := SettingsBoard.shell(w, h, title, PAUSE_LEGEND)
	var m := KitArt.ramp("mint")
	SettingsBoard.group_box(b, 16, BOARD_Y - 14, w - 32, list.size() * BOARD_STEP + 2, "SYSTEM")
	for i in list.size():
		var r := board_rect(i)
		var x := int(r.position.x)
		var y := int(r.position.y)
		var on := i == s
		SettingsBoard.wire(b, w, 16, w - 32, y + 1)
		b.rect(x, y, BOARD_BTN.x, BOARD_BTN.y, KitArt.ink())
		b.rect(x + 1, y + 1, BOARD_BTN.x - 2, BOARD_BTN.y - 2, m[1] if on else KitArt.c("ink", 1))
		b.rect(x + 1, y + 1, BOARD_BTN.x - 2, 1, m[2] if on else KitArt.c("ink", 2))
		if on:
			SettingsBoard.frame_row(b, x, y, BOARD_BTN.x, BOARD_BTN.y)
		var cap := caption(list[i], 0)
		KitArt.text(b, cap, x + (BOARD_BTN.x - KitArt.text_width(cap)) / 2, y + 4, KitArt.c("gold", 4) if on else KitArt.c("bone", 3))
	return SettingsBoard.finish(b, w, h)


## The plate with button `s` lit (KitArt's plum plate; the selected box gold-framed, the others dim).
## M114: `list` and `foot_line` (the pause menu's); the plate's height follows the buttons.
static func art(s: int, lvl: int, list: Array[String] = IDS, foot_line := FOOT) -> KitBuf:
	var h := height_for(list.size())
	var b := KitBuf.new(W + 3, h + 3)
	b.tint(3, 3, W, h, KitArt.SHADE)
	KitArt.panel(b, 0, 0, W, h, "plum")
	for i in list.size():
		var r := button_rect(i)
		var x := int(r.position.x)
		var y := int(r.position.y)
		var on := i == s
		KitArt.panel(b, x, y, BTN.x, BTN.y, "dark")
		if on:
			var gd := KitArt.ramp("gold")
			b.rect(x - 1, y - 1, BTN.x + 2, 1, gd[3]).rect(x - 1, y + BTN.y, BTN.x + 2, 1, gd[2])
			b.rect(x - 1, y - 1, 1, BTN.y + 2, gd[3]).rect(x + BTN.x, y - 1, 1, BTN.y + 2, gd[2])
			# A small arrow left of the chosen button (still: nothing blinks).
			var ay := y + BTN.y / 2
			b.rect(x - 7, ay - 2, 1, 5, KitArt.c("gold", 4)).rect(x - 6, ay - 1, 1, 3, KitArt.c("gold", 4)).put(x - 5, ay, KitArt.c("gold", 4))
		var cap := caption(list[i], lvl)
		var col: Color = KitArt.c("gold", 4) if on else KitArt.c("bone", 3)
		KitArt.text(b, cap, x + (BTN.x - KitArt.text_width(cap, true)) / 2, y + 5, col, true, null, KitArt.ink())
	KitArt.text(b, foot_line, (W - KitArt.text_width(foot_line)) / 2, h - 14, KitArt.c("bone", 3))
	return b
