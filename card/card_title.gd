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
const IDS: Array[String] = [PLAY, TUTORIAL, SETTINGS, CONTROLS, FEEDBACK, LOG, QUIT]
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

var sel := 0
var level := Difficulty.EASY             ## shown on the DIFFICULTY button
var ids: Array[String] = IDS             ## M114: the buttons (the pause menu has its own)
var heading := TITLE
var foot := FOOT
var board := false                       ## M114.1: drawn on the circuit board (the pause menu)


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
	if not board:
		return button_at(at, ids.size())
	for i in ids.size():
		if board_rect(i).has_point(at):
			return i
	return -1


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS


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
	if i >= 0:
		sel = clampi(i, 0, ids.size() - 1)
	queue_redraw()
	chosen.emit(ids[sel])


## One input event. `at`: the pointer in this node's art px (INF: none, a key). True when it was ours
## (every key and click is: the run waits under the screen).
func handle(event: InputEvent, at := Vector2.INF) -> bool:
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
