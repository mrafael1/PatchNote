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
## M122.1 (mockup v33, "night desk"): the desk is TitleDesk (a child this node feeds each frame): a
## night room lit by the screen, parallax under the mouse, things to click, the desk keyboard's keys
## going down as keys are pressed, the camera going into the screen on PLAY (ZOOM_TIME 1.5 s).

signal chosen(id: String)
signal pushing   ## M123: PLAY's push into the screen starts (the hub goes on the glass)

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
const WHATS_NEW := "whats_new"          ## M118: a click on the sticky note by the screen (the host opens WHAT'S NEW)
const IDS: Array[String] = [PLAY, SETTINGS, FEEDBACK, QUIT]   ## M122 (v31): four rows
const PAUSE_IDS: Array[String] = [RESUME, SETTINGS, CONTROLS, TO_TITLE]
const LINKS := "links"                  ## a phone's pause menu: the LINKS chart and CODEX (no TAB key, no button)
## M141 (owner 2026-12-15: "settings on title menu should open a hub menu section with video settings
## & controls"): the title's SETTINGS opens this board: the SETTINGS board (video, sound, comfort), the
## CONTROLS card (keyboard and controller), BACK.
const VIDEO := "video"
const BACK := "back"
const SETTINGS_IDS: Array[String] = [VIDEO, CONTROLS, BACK]
const SETTINGS_LEGEND := [["U", "D", "MOVE"], ["ENTER", "OK"], ["ESC", "BACK"]]
const W := 220
const H := 236                          ## the start screen's plate (seven buttons)
const BTN := Vector2i(150, 21)
const BTN_Y := 50
const BTN_STEP := 24
const TITLE := "PATCH NOTES"
const FOOT := "ARROWS + ENTER, OR CLICK."
const PAUSE_TITLE := "PAUSED"
const PAUSE_FOOT := "ESC TO GO ON."
## Mobile: the same, for a finger.
const FOOT_TOUCH := "TAP A BUTTON."
const PAUSE_FOOT_TOUCH := "TAP RESUME TO GO ON."
const TOUCH_LEGEND := [["TAP", "OK"]]
## M114.1: the board's layout (the pause menu).
const BOARD_W := 220
const BOARD_BTN := Vector2i(150, 15)
const BOARD_Y := 52                     ## the first button's top
const BOARD_STEP := 19
const PAUSE_LEGEND := [["U", "D", "MOVE"], ["ENTER", "OK"], ["ESC", "RESUME"]]
const OFF_TIME := 0.5                   ## M122: QUIT's power-off, seconds
const ZOOM_TIME := 1.5                  ## M122.1 (v33): PLAY's push into the screen, seconds

var sel := 0
var level := Difficulty.EASY             ## shown on the DIFFICULTY button
var ids: Array[String] = IDS             ## M114: the buttons (the pause menu has its own)
var heading := TITLE
var foot := Mobile.copy(FOOT, FOOT_TOUCH)
var board := false                       ## M114.1: drawn on the circuit board (the pause menu)
var desk := false                        ## M122: the full-frame computer on a desk (the start screen)
var frame := Vector2i(KitDesk.FW, KitDesk.FH)   ## M122: the art frame the desk fills
var version := ""                        ## M122: the build line under the logo
var scene: TitleDesk                     ## M122.1: the desk scene (desk mode only)
var off := -1.0                          ## M122: QUIT's power-off so far, seconds (-1: none)
var zoom := -1.0                         ## M122: PLAY's push so far, seconds (-1: none)
var zoomed := false                      ## M122: the push is done (the picture stays in, input stays locked)
var back := -1.0                         ## M123: SHUT DOWN's pull back out of the screen so far, seconds (-1: none)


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
	if Mobile.is_mobile():
		var ids: Array[String] = [RESUME, LINKS]
		ids.append_array(PAUSE_IDS.slice(1))
		t.ids = ids
	t.heading = PAUSE_TITLE
	t.foot = Mobile.copy(PAUSE_FOOT, PAUSE_FOOT_TOUCH)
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


## M141: the title's SETTINGS menu (the pause menu's board, its own buttons; Esc is BACK).
static func settings_menu() -> CardTitle:
	var t := CardTitle.new()
	t.ids = SETTINGS_IDS
	t.heading = "SETTINGS"
	t.foot = ""
	t.board = true
	return t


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


## M118: true when `at` is on the sticky note by the screen (desk mode).
func note_under(at: Vector2) -> bool:
	return scene != null and scene.note_rect().grow(2.0).has_point(at)


## M118: the sticky note's box in this node's px (Rect2() without the desk).
func note_rect() -> Rect2:
	return scene.note_rect() if scene != null else Rect2()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(desk)
	if desk:
		scene = TitleDesk.new()
		scene.name = "Desk"
		scene.frame = frame
		scene.play_time = ZOOM_TIME
		scene.off_time = OFF_TIME
		add_child(scene)
		_feed(0.0)


## M122: QUIT's power-off and PLAY's push; M122.1: the scene's tick.
func _process(delta: float) -> void:
	if off >= 0.0:
		off += delta
		if off >= OFF_TIME:
			_powered_off()
	elif zoom >= 0.0:
		zoom += delta
		if zoom >= ZOOM_TIME:
			zoom = -1.0
			zoomed = true
			chosen.emit(PLAY)
	elif back >= 0.0:
		back += delta
		if back >= ZOOM_TIME:
			back = -1.0   # out: the menu is live again
	_feed(delta)


## M123: the hub's SHUT DOWN: the camera pulls back out of the screen to the desk and the menu.
func unzoom() -> void:
	if not zoomed:
		return
	zoomed = false
	back = 0.0
	sel = 0


## M122.1: the scene's state from the menu's, then its tick.
func _feed(delta: float) -> void:
	if scene == null:
		return
	scene.calm = SaveGame.reduce_flashing()
	var mode := "off" if off >= 0.0 else ("play" if zoom >= 0.0 or zoomed or back >= 0.0 else "menu")
	scene.mode = mode
	scene.mode_t = off if mode == "off" else (ZOOM_TIME if zoomed else (ZOOM_TIME - back if back >= 0.0 else maxf(zoom, 0.0)))
	scene.sel = sel
	var caps: Array = []
	for id in ids:
		caps.append(caption(id, level))
	scene.caps = caps
	scene.version = version
	scene.foot = foot
	scene.step(delta)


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
		LINKS:
			return "LINKS / CODEX"
		TO_TITLE:
			return "QUIT TO HUB"
		VIDEO:
			return "VIDEO & SOUND"
		BACK:
			return "BACK"
	return "QUIT"


func move(step: int) -> void:
	if step == 0:
		return
	sel = posmod(sel + step, ids.size())
	_hover_sound()
	queue_redraw()


func set_level(lvl: int) -> void:
	level = clampi(lvl, Difficulty.EASY, Difficulty.NORMAL)
	queue_redraw()


## Takes button `i` (-1: the one selected).
func take(i := -1) -> void:
	if off >= 0.0 or zoom >= 0.0 or zoomed or back >= 0.0:
		return
	if i >= 0:
		sel = clampi(i, 0, ids.size() - 1)
	queue_redraw()
	_take_sound(ids[sel])
	if desk and ids[sel] == QUIT and not SaveGame.reduce_flashing() and is_inside_tree():
		off = 0.0   # M122: the screen powers off first (_process)
		return
	if desk and ids[sel] == PLAY and is_inside_tree():
		zoom = 0.0   # M122: the push into the screen first (_process)
		pushing.emit()
		return
	chosen.emit(ids[sel])


## M140 (mockup v48, set B): the start screen's TV channel knob; the pause menu's hover is the same.
func _hover_sound() -> void:
	Sound.ui(&"title_hover" if desk else &"ui_hover")


## M140: PLAY's dive, QUIT's power-off, the power button for the rest; the pause menu clicks (RESUME:
## the drive spinning up).
func _take_sound(id: String) -> void:
	if not desk:
		Sound.ui(&"pause_out" if id == RESUME else &"ui_click")
	elif id == PLAY:
		Sound.ui(&"title_play")
	elif id == QUIT:
		Sound.ui(&"title_quit")
	else:
		Sound.ui(&"title_select")


## One input event. `at`: the pointer in this node's art px (INF: none, a key). True when it was ours
## (every key and click is: the run waits under the screen).
func handle(event: InputEvent, at := Vector2.INF) -> bool:
	if scene != null:
		# M122.1: every key pushes a desk key; the mouse slides the room (parallax).
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			var k := (event as InputEventKey).physical_keycode
			scene.press(k if k != KEY_NONE else (event as InputEventKey).keycode)
		if event is InputEventMouseMotion and at != Vector2.INF:
			scene.set_mouse(at)
	if zoom >= 0.0 or zoomed or back >= 0.0:
		return true   # M122: PLAY's push (M123: and the pull back out): the menu is locked
	if scene != null and scene.dark():
		# Polish (owner 2026-12-15): the screen is off by its power button: only a click reaches the desk.
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and at != Vector2.INF \
				and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			scene.click(at)
		return true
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
				elif BACK in ids:
					take(ids.find(BACK))   # M141: the settings menu's Esc goes back
		return true
	if event is InputEventMouseMotion and at != Vector2.INF:
		var o := button_under(at)
		if o >= 0 and o != sel:
			sel = o
			_hover_sound()
			queue_redraw()
		return true
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and at != Vector2.INF:
		if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var o := button_under(at)
			if o >= 0:
				take(o)
			elif note_under(at):
				chosen.emit(WHATS_NEW)   # M118: the sticky note holds WHAT'S NEW
			elif scene != null:
				scene.click(at)   # M122.1: the mug, the poster, the desk bugs
		return true
	return false


func _draw() -> void:
	if desk:
		return   # M122.1: TitleDesk draws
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


## M114.1: the menu on the circuit board (SettingsBoard's shell): the buttons in a SYSTEM group, each
## wired to the side buses, a dark key face; the chosen one teal, gold-framed, its little arrow.
static func art_board(s: int, list: Array[String], title: String) -> KitBuf:
	var w := BOARD_W
	var h := board_h(list.size())
	var b := SettingsBoard.shell(w, h, title, TOUCH_LEGEND if Mobile.is_mobile() else (SETTINGS_LEGEND if BACK in list else PAUSE_LEGEND))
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
