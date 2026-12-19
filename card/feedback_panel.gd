class_name FeedbackPanel
extends Node2D
## M87 (PLAN 0.18, the friends playtest): three quick ratings after a run ends (a death or the v1.0
## win), in the kit's plate style, before the end screen's summary: FUN 1-5, DIFFICULTY (TOO EASY /
## RIGHT / TOO HARD), PLAY AGAIN? (YES / NO), an optional one-line NOTE, then SEND or SKIP.
## M119 (PLAN 0.19.1, Playtest 2.0): three more rows before the NOTE: LINKS CLEAR? (YES / SORT OF /
## NO), USED REROLL? (YES / NO / WHAT REROLL?) and RUN LENGTH (TOO SHORT / RIGHT / TOO LONG).
## Keyboard: up / down (Tab) moves between rows, left / right picks on a row (1-5 on the FUN row),
## Enter goes on (on SEND / SKIP it takes them), Esc skips. On the NOTE row keys type (letters, digits,
## space and punctuation, upper-cased, NOTE_MAX long), Backspace deletes, only the arrows, Tab, Enter
## and Esc move. Mouse: a click picks an option, focuses the note, or takes SEND / SKIP.
## It decides nothing itself: `done` carries the answers (unanswered: null) and whether it was skipped.
## No blink, no tween: nothing for reduce_flashing to calm. Reusable: no CardGame in here.

signal done(answers: Dictionary, skipped: bool)
signal log_folder                         ## M122: LOG FOLDER (the title's OPEN LOG FOLDER); the panel stays

const W := 300
const H := 236
const ROWS: Array[String] = ["fun", "difficulty", "again", "links", "reroll", "length", "note", "send"]
const LABELS: Array[String] = ["FUN", "DIFFICULTY", "PLAY AGAIN?", "LINKS CLEAR?", "USED REROLL?", "RUN LENGTH", "NOTE", ""]
const OPTIONS := [["1", "2", "3", "4", "5"], ["TOO EASY", "RIGHT", "TOO HARD"], ["YES", "NO"],
		["YES", "SORT OF", "NO"], ["YES", "NO", "WHAT REROLL?"], ["TOO SHORT", "RIGHT", "TOO LONG"],
		[], ["SEND", "SKIP", "LOG FOLDER"]]
const VALUES := [[1, 2, 3, 4, 5], ["too_easy", "right", "too_hard"], ["yes", "no"],
		["yes", "sort_of", "no"], ["yes", "no", "unknown"], ["too_short", "right", "too_long"], [], []]
const ROW_Y := 40
const ROW_STEP := 22                      ## M119: 26 -> 22, eight rows on the plate
const LABEL_X := 12
const OPT_X := 92
const OPT_H := 16
const NOTE_W := 196
const NOTE_MAX := 40
const TITLE := "QUICK FEEDBACK"
const FOOT := "ARROWS, ENTER. ESC SKIPS. OPTIONAL."
const FOOT_TOUCH := "TAP AN ANSWER. OPTIONAL."   ## Mobile

var heading := ""                         ## the run's end ("CRASHED", "V1.0 SHIPPED"), over the title
var row := 0                              ## the row the keys work on
var picks := [-1, -1, -1, -1, -1, -1, -1, 0]   ## the option chosen on each row (-1: none; the last row's cursor)
var note := ""
var finished := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)


## Option `i` of row `r` in this node's art px (the NOTE row: its one field, i 0).
static func option_rect(r: int, i: int) -> Rect2:
	var y := ROW_Y + r * ROW_STEP
	if ROWS[r] == "note":
		return Rect2(OPT_X, y, NOTE_W, OPT_H)
	if ROWS[r] == "send":
		return Rect2(Vector2(W / 2 - 134 + i * 92, y + 4), Vector2(84, OPT_H + 2))   # M122: three
	var x := OPT_X
	for j in i:
		x += option_w(r, j) + 4
	return Rect2(x, y, option_w(r, i), OPT_H)


static func option_w(r: int, i: int) -> int:
	return maxi(OPT_H + 2, KitArt.text_width(String(OPTIONS[r][i])) + 10)


## The row and option under `at` ([-1, -1]: none; the NOTE field is option 0).
static func hit(at: Vector2) -> Vector2i:
	for r in ROWS.size():
		var n := 1 if ROWS[r] == "note" else (OPTIONS[r] as Array).size()
		for i in n:
			if option_rect(r, i).has_point(at):
				return Vector2i(r, i)
	return Vector2i(-1, -1)


## The answers so far: unanswered rows are null; the note "" when none.
func answers() -> Dictionary:
	var out := {}
	for r in ROWS.size():
		if (VALUES[r] as Array).is_empty():
			continue
		out[ROWS[r]] = VALUES[r][picks[r]] if picks[r] >= 0 else null
	out["note"] = note.strip_edges()
	return out


func pick(r: int, i: int) -> void:
	if finished or r < 0 or r >= ROWS.size() or ROWS[r] == "note":
		return
	picks[r] = clampi(i, 0, (OPTIONS[r] as Array).size() - 1)
	row = r
	queue_redraw()


func move(step: int) -> void:
	row = clampi(row + step, 0, ROWS.size() - 1)
	keyboard(ROWS[row] == "note" and kb_on)
	queue_redraw()


# --- Mobile Port Phase 2: the on-screen keyboard -------------------------------------------------

var kb_on := false                        ## the phone's keyboard is asked for (the note row was tapped)
var kb_asked := 0                         ## times it was asked for (tests)
var _home_y := INF                        ## the panel's own y, while the keyboard pushes it up


## A phone only: a tap on the NOTE row brings the OS keyboard up (its keys reach handle() as key
## events, a letter's `unicode` and all); any other row, SEND or SKIP puts it away. While it is up the
## panel rides above it (_process).
func keyboard(on: bool) -> void:
	if not Mobile.is_mobile() or on == kb_on:
		return
	kb_on = on
	if on:
		kb_asked += 1
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		if on:
			DisplayServer.virtual_keyboard_show(note, Rect2(), DisplayServer.KEYBOARD_TYPE_DEFAULT, NOTE_MAX)
		else:
			DisplayServer.virtual_keyboard_hide()
	set_process(true)


func _exit_tree() -> void:
	keyboard(false)


func _process(_delta: float) -> void:
	if _home_y == INF:
		_home_y = position.y
	var lift := 0.0
	if kb_on and DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		var kb := float(DisplayServer.virtual_keyboard_get_height())
		var s := get_global_transform().get_scale().y
		var row_end := get_global_transform().origin.y - (position.y - _home_y) * s + (ROW_Y + ROWS.find("note") * ROW_STEP + OPT_H + 4) * s
		lift = maxf(0.0, row_end - (get_viewport_rect().size.y - kb)) / maxf(s, 1.0)
	position.y = roundf(_home_y - lift)
	if not kb_on and lift == 0.0:
		set_process(false)


func send() -> void:
	if finished:
		return
	keyboard(false)
	finished = true
	queue_redraw()
	done.emit(answers(), false)


func skip() -> void:
	if finished:
		return
	keyboard(false)
	finished = true
	queue_redraw()
	done.emit(answers(), true)


## The last row's button `i`: SEND, SKIP, or LOG FOLDER (M122: the panel stays up).
func _take_send(i: int) -> void:
	if i == 0:
		send()
	elif i == 2:
		log_folder.emit()
	else:
		skip()


## A typed character for the note (the kit's small font covers printable ASCII).
static func typable(unicode: int) -> String:
	if unicode < 32 or unicode > 126:
		return ""
	return String.chr(unicode).to_upper()


## One input event. `at`: the pointer in this node's art px (INF: none). True: ours (every key and
## click is: the end waits under the panel).
func handle(event: InputEvent, at := Vector2.INF) -> bool:
	if finished:
		return false
	if event is InputEventKey and (event as InputEventKey).pressed:
		var e := event as InputEventKey
		var k := e.physical_keycode if e.physical_keycode != KEY_NONE else e.keycode
		if k == KEY_ESCAPE:
			skip()
			return true
		if k in [KEY_UP, KEY_DOWN, KEY_TAB]:
			move(-1 if k == KEY_UP or (k == KEY_TAB and e.shift_pressed) else 1)
			return true
		if k in [KEY_ENTER, KEY_KP_ENTER]:
			if e.echo or e.alt_pressed:
				return true
			if ROWS[row] == "send":
				_take_send(picks[row])
			else:
				move(1)
			return true
		var r := ROWS[row]
		if r == "note":
			if k == KEY_BACKSPACE:
				note = note.left(maxi(0, note.length() - 1))
				queue_redraw()
			elif k in [KEY_LEFT, KEY_RIGHT]:
				pass
			elif note.length() < NOTE_MAX and typable(e.unicode) != "":
				note += typable(e.unicode)
				queue_redraw()
			return true
		if e.echo:
			return true
		var n := (OPTIONS[row] as Array).size()
		if k in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D]:
			var step := -1 if k in [KEY_LEFT, KEY_A] else 1
			if picks[row] < 0:
				picks[row] = 0 if step > 0 else n - 1   # the first press lands on the row's end it points to
			else:
				picks[row] = clampi(picks[row] + step, 0, n - 1)
			queue_redraw()
		elif k in [KEY_W, KEY_S]:
			move(-1 if k == KEY_W else 1)
		elif r == "fun" and k >= KEY_1 and k <= KEY_5:
			pick(row, k - KEY_1)
		elif k in [KEY_SPACE, KEY_E] and r == "send":
			_take_send(picks[row])
		return true
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and at != Vector2.INF:
		if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var h := hit(at)
			if h.x >= 0:
				row = h.x
				keyboard(ROWS[h.x] == "note")   # Mobile Port Phase 2: the phone's keyboard for the note
				if ROWS[h.x] == "send":
					picks[h.x] = h.y
					_take_send(h.y)
				elif ROWS[h.x] != "note":
					pick(h.x, h.y)
				queue_redraw()
		return true
	return event is InputEventMouse


func _draw() -> void:
	var key := "feedback|%s|%d|%s|%s" % [heading, row, str(picks), note]
	draw_texture(KitArt.tex_of(key, func() -> KitBuf: return art(heading, row, picks, note)), Vector2.ZERO)


## The plate: the run's end and the title, the rows (the row the keys work on has a gold label and a
## small arrow; a chosen option is gold-framed with gold letters), the note field, SEND / SKIP.
static func art(head: String, cur: int, chosen: Array, text: String) -> KitBuf:
	var b := KitBuf.new(W + 3, H + 3)
	b.tint(3, 3, W, H, KitArt.SHADE)
	KitArt.panel(b, 0, 0, W, H, "plum")
	var gd := KitArt.ramp("gold")
	if head != "":
		KitArt.text(b, head, (W - KitArt.text_width(head)) / 2, 6, KitArt.c("bone", 3))
	KitArt.text(b, TITLE, (W - KitArt.text_width(TITLE, true)) / 2, 17, KitArt.c("gold", 4), true, null, KitArt.ink())
	for r in ROWS.size():
		var y := ROW_Y + r * ROW_STEP
		var on := r == cur
		if LABELS[r] != "":
			KitArt.text(b, LABELS[r], LABEL_X, y + 4, KitArt.c("gold", 4) if on else KitArt.c("bone", 3))
			if on:
				b.rect(LABEL_X - 6, y + 6, 1, 5, gd[4]).rect(LABEL_X - 5, y + 7, 1, 3, gd[4]).put(LABEL_X - 4, y + 8, gd[4])
		var n := 1 if ROWS[r] == "note" else (OPTIONS[r] as Array).size()
		for i in n:
			var rr := option_rect(r, i)
			var x := int(rr.position.x)
			var oy := int(rr.position.y)
			var w := int(rr.size.x)
			var h := int(rr.size.y)
			KitArt.panel(b, x, oy, w, h, "dark")
			var lit: bool = (int(chosen[r]) == i and ROWS[r] != "note") or (ROWS[r] == "note" and on)
			if ROWS[r] == "send":
				lit = on and int(chosen[r]) == i
			if lit:
				b.rect(x - 1, oy - 1, w + 2, 1, gd[3]).rect(x - 1, oy + h, w + 2, 1, gd[2])
				b.rect(x - 1, oy - 1, 1, h + 2, gd[3]).rect(x + w, oy - 1, 1, h + 2, gd[2])
			if ROWS[r] == "note":
				var shown := text if text != "" else ("TYPE A LINE (OPTIONAL)" if not on else "")
				var col: Color = KitArt.c("bone", 4) if text != "" else KitArt.c("ink", 4)
				KitArt.text(b, shown, x + 5, oy + 4, col)
				if on:
					var cx := x + 5 + (KitArt.text_width(text) + 2 if text != "" else 0)
					b.rect(cx, oy + 3, 1, 9, gd[4])   # a still caret (no blink)
				continue
			var cap := String(OPTIONS[r][i])
			var big := ROWS[r] == "send"
			var tc: Color = KitArt.c("gold", 4) if lit else (KitArt.c("bone", 3) if ROWS[r] == "send" or int(chosen[r]) < 0 else KitArt.c("ink", 4))
			KitArt.text(b, cap, x + (w - KitArt.text_width(cap, big)) / 2, oy + (4 if big else 4), tc, big, null, KitArt.ink() if big else null)
	var foot := Mobile.copy(FOOT, FOOT_TOUCH)
	KitArt.text(b, foot, (W - KitArt.text_width(foot)) / 2, H - 15, KitArt.c("bone", 3))
	return b
