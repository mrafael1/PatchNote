class_name ControlsCard
extends Node2D
## M87 (PLAN 0.18, the friends playtest): the controls on one plate, in the kit's plate style (the
## start screen's and the end screen's plum plate). Opened from the start screen's CONTROLS button and
## shown once a process before the first tutorial room. Each row is an action and its keys as small
## dark keycaps; the keys come from the input map (InputSetup.key_label: the letter printed at that
## spot on the player's layout, so AZERTY reads Z Q S D), mouse buttons and holds as words.
## Enter / Space / E / Esc or a click closes it (`closed`). No blink, no tween: nothing for
## reduce_flashing to calm. Reusable: no CardGame in here.
## M114.1 (owner: "paused & control menu should have an electronic style too"): drawn on SettingsBoard's
## circuit board, the rows in an INPUT group wired to the side buses, the keys as the legend's keycaps.
## M141 (owner 2026-12-15: "connect your controller screen (in controls settings)", "control setting
## for controller"): two pages, KEYBOARD (the rows above) and CONTROLLER, under the title (TAB, the pad's
## bumpers or a click on a tab; it opens on CONTROLLER while the pad is played). CONTROLLER with no pad
## shows a pad and CONNECT A CONTROLLER, redrawn the moment one is plugged in; with one it names it
## (XBOX / SWITCH), then the pad's settings (BUTTON LAYOUT, STICK DEAD ZONE: up / down
## and left / right, the d-pad, or a click on a row; live at once, saved when the card closes:
## `touched`), then the pad's buttons in two columns, in the names of the pad last used.


signal closed

const W := 300
const H := 256                     ## the board (both pages); its edge connector hangs 9 px under it, its shadow 3 px
const TAB_Y := 36                  ## the page tabs' top
const ROW_Y := 64                  ## the first keyboard row's top
const ROW_STEP := 14
const LABEL_X := 26
const KEYS_X := 112
const CAP_H := 12
const GX := 16                     ## the groups' box
const GW := W - 2 * GX
const TITLE := "CONTROLS"
const FOOT := "ENTER OR CLICK TO CLOSE."   ## M141: the pad's A clicks, B is Esc: both close it
const LEGEND := [["ENTER", "ESC", "CLOSE"]]
const KEYBOARD := 0
const CONTROLLER := 1
const PAGES := ["KEYBOARD", "CONTROLLER"]
const STATUS_Y := 49               ## the CONTROLLER page: the connected pad's line
const SET_Y := 56                  ## its SETTINGS group's top
const PAD_Y := 114                 ## its BUTTONS group's top (M141.1: 112 -> 114, STATUS_Y 52 -> 49, SET_Y 60 -> 56: the AIM ASSIST row)
const COL2_X := 154                ## the BUTTONS group's second column
## [key, label, kind, options] as SettingsBoard's rows (its readouts and push buttons draw them).
const PAD_SETTINGS := [
	["pad_layout", "BUTTON LAYOUT", "c", [[0, "AUTO"], [1, "XBOX"], [2, "NINTENDO"]]],
	["pad_dead", "STICK DEAD ZONE", "c", [[0, "LOW"], [1, "NORMAL"], [2, "HIGH"]]],
	["pad_assist", "AIM ASSIST", "c", [[0, "OFF"], [1, "ON"]]],   # M141.1
]

## Tests and capture tools: [name, kind] in place of the pad connected ([]: the real one).
static var test_pad: Array = []

var done := false
var page := KEYBOARD
var sel := 0                       ## the CONTROLLER page's setting row
var touched: Array[String] = []    ## every setting changed while open (the host writes them once)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	page = CONTROLLER if InputSetup.pad_used else KEYBOARD
	Input.joy_connection_changed.connect(_on_joy)


func _on_joy(_device: int, _connected: bool) -> void:
	queue_redraw()   # CONNECT A CONTROLLER turns into its name the moment one is plugged in


## The key printed for `action` (its first keyboard key on this layout), else `fallback`.
static func key(action: StringName, fallback: String) -> String:
	var k := InputSetup.key_label(action)
	return (k if k != "" else fallback).to_upper()


## The rows: [label, tokens]. A token is a keycap; one starting with "~" is a plain word between them.
## Read from the input map (InputSetup; `interact`, the card run's E, is made by CardGame).
static func rows() -> Array:
	if Mobile.is_mobile():
		return touch_rows()
	var move := [key(&"move_up", "W"), key(&"move_left", "A"), key(&"move_down", "S"), key(&"move_right", "D"), "~OR", "ARROWS"]
	return [
		["MOVE", move],
		["AIM", ["~THE", "MOUSE"]],
		["SHOOT", ["LEFT CLICK", "~HOLD IT"]],
		["DASH", [key(&"dash", "SHIFT"), "~OR", "RIGHT CLICK"]],
		["TAKE / USE", [key(&"interact", "E")]],
		["SWAP GUN", [key(&"weapon_prev", "Q"), "~OR", "WHEEL", "~OR", key(&"weapon_1", "1"), key(&"weapon_2", "2")]],
		["RELOAD", [key(&"reload", "R")]],
		["MODULES", ["~DRAG WITH THE", "LEFT CLICK"]],
		["LINKS CHART", [key(&"patch_history", "TAB"), "~OR THE LINKS BUTTON"]],   # M117.4; Polish 2026-12-16: the button, not the bar
		["SKIP TUTORIAL", ["~HOLD", "ENTER"]],
		["PAUSE", [key(&"pause", "ESC")]],
		# M117.4 (owner: "now that settings is here, remove fullscreen and sound"): the FULLSCREEN /
		# VOLUME row went; SETTINGS holds them (F11, - / + / M still work).
	]


## Mobile Port Phase 2: the first page on a phone: the thumbs' layout (TouchControls), in the same
## rows. A keycap is a button drawn on the screen under that name.
static func touch_rows() -> Array:
	return [
		["MOVE", ["LEFT STICK"]],
		["AIM", ["RIGHT STICK"]],
		["SHOOT", ["~PUSH THE RIGHT STICK OUT"]],
		["DASH", ["DASH"]],
		["TAKE / USE", ["~TAP THE RIGHT STICK"]],
		["SWAP GUN", ["~TAP THE GUN ICON, TOP LEFT"]],
		["RELOAD", ["~THE RELOAD BUTTON"]],
		["MODULE KEYS", ["~THE ROUND CHIPS BY", "DASH"]],
		["MODULES", ["~LEFT TAB, THEN TAP 2 CHIPS"]],
		["LINKS CHART", ["~PAUSE MENU, THEN", "LINKS"]],
		["PAUSE", ["II"]],
	]


## A page's name on its tab (page 0 on a phone: TOUCH).
static func page_name(pg: int) -> String:
	return "TOUCH" if pg == KEYBOARD and Mobile.is_mobile() else String(PAGES[pg])


## The pad's button for `action` from the input map, else the Xbox name `xbox` at its place.
static func pad_cap(action: StringName, xbox: String) -> String:
	var p := InputSetup.pad_label(action)
	return p if p != "" else InputSetup.pad_name(xbox)


## M141: the pad's lines, [left, right], each [label, tokens] (right may be []), in the names of the pad
## last used (InputSetup.pad_label: an Xbox pad's, or a Switch pad's at the same places, after the
## BUTTON LAYOUT). The last line is the menus' pointer, across.
static func pad_lines() -> Array:
	var confirm := InputSetup.button_name(InputSetup.confirm_button())
	var back := InputSetup.button_name(InputSetup.back_button())
	var take := InputSetup.pad_label(&"interact")
	return [
		[["MOVE", ["LS"]], ["AIM", ["RS"]]],
		[["SHOOT", [pad_cap(&"shoot", "RT")]], ["DASH", [pad_cap(&"dash", "LT")]]],
		[["TAKE", [take if take != "" else confirm]], ["RELOAD", [pad_cap(&"reload", "B")]]],
		[["SWAP", [pad_cap(&"weapon_prev", "LB"), pad_cap(&"weapon_next", "RB")]], ["PACK", [pad_cap(&"open_pack", "X")]]],
		[["MODULES", ["D-PAD", "L3"]], ["RACK", ["R3"]]],
		[["CHART", [pad_cap(&"patch_history", "VIEW")]], ["PAUSE", [pad_cap(&"pause", "MENU")]]],
		[["MENUS", ["D-PAD", "~MOVES", confirm, "~PICKS", back, "~GOES BACK"]], []],
	]


## The first pad connected: [its name, its kind]; ["", ""] none.
static func pad_now() -> Array:
	if not test_pad.is_empty():
		return test_pad
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return ["", ""]
	var n := Input.get_joy_name(pads[0])
	return [n, String(InputSetup.kind_of(n))]


## What the CONTROLLER page says of the pad connected (or of none).
static func pad_status(now: Array) -> String:
	if String(now[0]) == "":
		return ""
	return "SWITCH CONTROLLER CONNECTED" if String(now[1]) == String(InputSetup.PAD_SWITCH) else "XBOX CONTROLLER CONNECTED"


## Every word of page `pg`, one string (tests read it; the art's cache key).
static func text(pg := -1) -> String:
	if pg < 0:
		pg = CONTROLLER if InputSetup.pad_used else KEYBOARD
	var out: Array[String] = [TITLE, page_name(pg)]
	if pg == KEYBOARD:
		for r: Array in rows():
			out.append(String(r[0]))
			for t: String in r[1]:
				out.append(t.trim_prefix("~"))
		return " ".join(out)
	var now := pad_now()
	if String(now[0]) == "":
		out.append_array(["CONNECT A CONTROLLER", "XBOX OR SWITCH PRO", "USB OR BLUETOOTH"])
		return " ".join(out)
	out.append(pad_status(now))
	for r: Array in PAD_SETTINGS:
		out.append(String(r[1]) + " " + SettingsBoard.readout(r))
	for line: Array in pad_lines():
		for half: Array in line:
			if half.is_empty():
				continue
			out.append(String(half[0]))
			for t: String in half[1]:
				out.append(t.trim_prefix("~"))
	return " ".join(out)


func close() -> void:
	if done:
		return
	done = true
	Sound.ui(&"ui_back")   # M140 (mockup v48): the relay drops out
	closed.emit()


func set_page(pg: int) -> void:
	if pg == page:
		return
	page = pg
	Sound.ui(&"ui_click")
	queue_redraw()


## The CONTROLLER page's settings answer (a pad is connected).
func settings_live() -> bool:
	return page == CONTROLLER and String(pad_now()[0]) != ""


func move(step: int) -> void:
	sel = posmod(sel + step, PAD_SETTINGS.size())
	Sound.ui(&"ui_hover")
	queue_redraw()


## Steps setting row `i` by `step` (wraps), live at once.
func change(i: int, step: int) -> void:
	var r: Array = PAD_SETTINGS[i]
	var k := String(r[0])
	var opts: Array = r[3]
	var v: Variant = opts[posmod(SettingsBoard.option_index(opts, Settings.get_value(k)) + step, opts.size())][0]
	Settings.set_value(k, v)
	InputSetup.apply_pad()
	if not k in touched:
		touched.append(k)
	Sound.ui(&"ui_click")
	queue_redraw()


## A tab's box, board px.
static func tab_rect(pg: int) -> Rect2:
	var w0 := KitArt.text_width(page_name(0)) + 12
	var w1 := KitArt.text_width(page_name(1)) + 12
	var x := (W - (w0 + 4 + w1)) / 2
	return Rect2(x, TAB_Y, w0, 12) if pg == 0 else Rect2(x + w0 + 4, TAB_Y, w1, 12)


## Setting row `i`'s top, board px.
static func set_row_y(i: int) -> int:
	return SET_Y + 13 + i * ROW_STEP


## The setting row under `at` (board px), -1 none.
static func set_row_at(at: Vector2) -> int:
	if at.x < GX + 5 or at.x >= GX + GW - 5:
		return -1
	for i in PAD_SETTINGS.size():
		var y := set_row_y(i)
		if at.y >= y and at.y < y + 13:
			return i
	return -1


## One input event (`at`: the pointer in this node's art px). True: ours (every key and click is: the
## game waits under the card). Enter / Space / E / Esc close; TAB (the pad's bumpers) turns the page;
## on CONTROLLER the arrows (W / S, A / D, the d-pad) pick and change a setting. A click on a tab turns
## to it, on a setting steps it (its left button back), anywhere else closes.
func handle(event: InputEvent, at := Vector2.INF) -> bool:
	if done:
		return false
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var k := (event as InputEventKey).physical_keycode
		if k == KEY_NONE:
			k = (event as InputEventKey).keycode
		if (event as InputEventKey).alt_pressed:
			return true
		if k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E, KEY_ESCAPE]:
			close()
		elif k == KEY_TAB:
			set_page(1 - page)
		elif settings_live():
			match k:
				KEY_UP, KEY_W:
					move(-1)
				KEY_DOWN, KEY_S:
					move(1)
				KEY_LEFT, KEY_A:
					change(sel, -1)
				KEY_RIGHT, KEY_D:
					change(sel, 1)
		return true
	var pad := event as InputEventJoypadButton
	if pad != null:
		if not pad.pressed:
			return true
		match pad.button_index:
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
				set_page(1 - page)
			JOY_BUTTON_START:
				close()
			JOY_BUTTON_DPAD_UP:
				if settings_live():
					move(-1)
			JOY_BUTTON_DPAD_DOWN:
				if settings_live():
					move(1)
			JOY_BUTTON_DPAD_LEFT:
				if settings_live():
					change(sel, -1)
			JOY_BUTTON_DPAD_RIGHT:
				if settings_live():
					change(sel, 1)
		return true
	var motion := event as InputEventMouseMotion
	if motion != null and at != Vector2.INF and settings_live():
		var r := set_row_at(at)
		if r >= 0 and r != sel:
			sel = r
			queue_redraw()
		return true
	var click := event as InputEventMouseButton
	if click != null and click.pressed:
		if click.button_index != MOUSE_BUTTON_LEFT:
			return true
		if at != Vector2.INF:
			for pg in 2:
				if tab_rect(pg).has_point(at):
					set_page(pg)
					return true
			if settings_live():
				var r := set_row_at(at)
				if r >= 0:
					sel = r
					var lcd_left := GX + GW - 9 - 11 - 66
					change(r, -1 if at.x < lcd_left else 1)
					return true
		close()
		return true
	return event is InputEventMouse


func _draw() -> void:
	var now := pad_now()
	var key_s := "controls_card|%d|%d|%s|%s|%s" % [page, sel, now[0], InputSetup.pad_kind, text(page)]
	draw_texture(KitArt.tex_of(key_s, func() -> KitBuf: return art(page, sel)), Vector2.ZERO)


## The legend for page `pg`: the page keys, then close (the pad's names while the pad is played).
static func legend_of(_pg: int) -> Array:
	if InputSetup.pad_used:
		# "=": letters, never the legend's arrows (a Switch pad's L / R, its B / A).
		return [["=" + InputSetup.pad_name("LB"), "=" + InputSetup.pad_name("RB"), "PAGE"],
				["=" + InputSetup.button_name(InputSetup.back_button()), "CLOSE"]]
	if Mobile.is_mobile():
		return [["TAP", "CLOSE"]]
	return [["TAB", "PAGE"], ["ENTER", "ESC", "CLOSE"]]


## The board of page `pg` (-1: the one it opens on), setting row `s` lit. (W + 3) x (H + 12).
static func art(pg := -1, s := 0) -> KitBuf:
	if pg < 0:
		pg = CONTROLLER if InputSetup.pad_used else KEYBOARD
	var b := SettingsBoard.shell(W, H, TITLE, legend_of(pg))
	_tabs(b, pg)
	if pg == KEYBOARD:
		_keyboard(b)
	else:
		var now := pad_now()
		if String(now[0]) == "":
			_connect(b)
		else:
			_controller(b, now, s)
	return SettingsBoard.finish(b, W, H)


static func _tabs(b: KitBuf, pg: int) -> void:
	var m := KitArt.ramp("mint")
	for i in 2:
		var r := tab_rect(i)
		var on := i == pg
		b.rect(r.position.x, r.position.y, r.size.x, r.size.y, KitArt.ink())
		b.rect(r.position.x + 1, r.position.y + 1, r.size.x - 2, r.size.y - 2, m[1] if on else KitArt.c("ink", 1))
		if on:
			SettingsBoard.frame_row(b, int(r.position.x), int(r.position.y), int(r.size.x), int(r.size.y))
		KitArt.text(b, page_name(i), int(r.position.x) + 6, int(r.position.y) + 2, KitArt.c("gold", 4) if on else KitArt.c("bone", 2))


static func _tokens(b: KitBuf, tokens: Array, x: int, y: int) -> int:
	var m := KitArt.ramp("mint")
	for t: String in tokens:
		if t.begins_with("~"):
			var word := t.trim_prefix("~")
			KitArt.text(b, word, x, y + 3, m[3])
			x += KitArt.text_width(word) + 5
			continue
		x += SettingsBoard.keycap(b, x, y + 1, t, false) + 3
	return x


static func _keyboard(b: KitBuf) -> void:
	var all := rows()
	SettingsBoard.group_box(b, GX, ROW_Y - 13, GW, all.size() * ROW_STEP + 6, "INPUT")
	var y := ROW_Y
	for r: Array in all:
		SettingsBoard.wire(b, W, GX, GW, y)
		KitArt.text(b, String(r[0]), LABEL_X, y + 3, KitArt.c("bone", 3))
		_tokens(b, r[1], KEYS_X, y)
		y += ROW_STEP


## No pad: a pad drawn in the kit's greys, CONNECT A CONTROLLER, what works.
static func _connect(b: KitBuf) -> void:
	var g := pad_art()
	var y := 62
	b.blit(g, (W - g.w) / 2, y)
	y += g.h + 10
	var big := "CONNECT A CONTROLLER"
	KitArt.text(b, big, (W - KitArt.text_width(big, true)) / 2, y, KitArt.c("gold", 3), true, KitArt.c("gold", 4), KitArt.ink())
	y += 20
	for line: String in ["XBOX OR SWITCH PRO", "USB OR BLUETOOTH"]:
		KitArt.text(b, line, (W - KitArt.text_width(line)) / 2, y, KitArt.c("bone", 3))
		y += 11
	var hint := "IT IS FOUND AS SOON AS IT IS PLUGGED IN."
	KitArt.text(b, hint, (W - KitArt.text_width(hint)) / 2, y + 6, KitArt.ramp("mint")[3])


## A pad, about 64 x 36 art px: the body and its grips, two sticks, the d-pad, four face buttons.
static func pad_art() -> KitBuf:
	var g := KitBuf.new(66, 38)
	var grey := KitArt.ramp("grey")
	g.ell(16, 22, 13, 14, grey[2]).ell(49, 22, 13, 14, grey[2])
	g.rect(14, 8, 38, 20, grey[2]).rect(14, 8, 38, 1, grey[3])
	g.ell(16, 18, 10, 8, grey[3]).ell(49, 18, 10, 8, grey[3])
	g.disc_i(17, 16, 4, KitArt.c("ink", 2)).disc_i(17, 16, 2, grey[1])
	g.disc_i(41, 24, 4, KitArt.c("ink", 2)).disc_i(41, 24, 2, grey[1])
	g.rect(22, 22, 9, 3, KitArt.c("ink", 2)).rect(25, 19, 3, 9, KitArt.c("ink", 2))
	g.disc_i(50, 13, 2, KitArt.c("gold", 3)).disc_i(46, 17, 2, KitArt.c("cyan", 3))
	g.disc_i(54, 17, 2, KitArt.c("red", 3)).disc_i(50, 21, 2, KitArt.c("mint", 3))
	g.rect(30, 13, 2, 2, KitArt.ink()).rect(34, 13, 2, 2, KitArt.ink())
	return g.outlined(KitArt.ink())


## A pad: its name, its settings, its buttons.
static func _controller(b: KitBuf, now: Array, s: int) -> void:
	var m := KitArt.ramp("mint")
	var status := pad_status(now)
	var sx := (W - KitArt.text_width(status) - 8) / 2
	b.rect(sx, STATUS_Y + 2, 5, 5, KitArt.ink()).rect(sx + 1, STATUS_Y + 3, 3, 3, KitArt.c("lime", 3))
	KitArt.text(b, status, sx + 8, STATUS_Y, m[3])
	SettingsBoard.group_box(b, GX, SET_Y, GW, PAD_SETTINGS.size() * ROW_STEP + 6, "SETTINGS")
	for i in PAD_SETTINGS.size():
		var ry := set_row_y(i)
		var on := i == s
		SettingsBoard.wire(b, W, GX, GW, ry)
		if on:
			b.rect(GX + 5, ry, GW - 10, 13, m[1])
			SettingsBoard.frame_row(b, GX + 5, ry, GW - 10, 13)
		KitArt.text(b, String(PAD_SETTINGS[i][1]), GX + 10, ry + 3, KitArt.c("gold", 4) if on else KitArt.c("bone", 3))
		SettingsBoard._hw(b, PAD_SETTINGS[i], GX + GW - 9, ry + 3, on)
	var lines := pad_lines()
	SettingsBoard.group_box(b, GX, PAD_Y, GW, lines.size() * ROW_STEP + 6, "BUTTONS")
	var y := PAD_Y + 13
	for line: Array in lines:
		SettingsBoard.wire(b, W, GX, GW, y)
		var left: Array = line[0]
		KitArt.text(b, String(left[0]), LABEL_X, y + 3, KitArt.c("bone", 3))
		_tokens(b, left[1], LABEL_X + 50, y)
		var right: Array = line[1]
		if not right.is_empty():
			KitArt.text(b, String(right[0]), COL2_X, y + 3, KitArt.c("bone", 3))
			_tokens(b, right[1], COL2_X + 50, y)
		y += ROW_STEP


## The keys' right edge on the board (tests: every row fits in its group).
static func keys_right() -> int:
	var right := 0
	for r: Array in rows():
		var x := KEYS_X
		for t: String in r[1]:
			x += (KitArt.text_width(t.trim_prefix("~")) + 5) if t.begins_with("~") else SettingsBoard.keycap_w(t, false) + 3
		right = maxi(right, x)
	return right


## M141: the pad lines' right edge (tests: both columns fit in the BUTTONS box).
static func pad_right() -> int:
	var right := 0
	for line: Array in pad_lines():
		for c in 2:
			var half: Array = line[c]
			if half.is_empty():
				continue
			var x := (LABEL_X if c == 0 else COL2_X) + 50
			for t: String in half[1]:
				x += (KitArt.text_width(t.trim_prefix("~")) + 5) if t.begins_with("~") else SettingsBoard.keycap_w(t, false) + 3
			right = maxi(right, x)
	return right
