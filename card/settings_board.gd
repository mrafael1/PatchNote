class_name SettingsBoard
extends Node2D
## M114 (mockup v29, owner 2026-12-11): the SETTINGS screen, a circuit board of the machine (the
## module tower's teal PCB): mounting holes, two chips, a power LED, gold fingers on its bottom edge.
## Three silk-screened groups, SOUND (master, SFX, UI, mute when unfocused), DISPLAY (window, window
## scale, vsync, FPS cap) and COMFORT (screen shake, reduce flashing; M146.1 SYSOP TIPS). A volume is an LED meter with
## an LCD number, an on / off a slide switch with its LED, a choice an LCD readout between two push
## buttons (dark while the row is off: WINDOW SCALE outside WINDOWED).
##
## Up / down (W / S, Tab) moves, left / right (A / D) changes, Enter / Space / E flips a switch or
## steps a choice on, Esc (or Backspace) closes. The mouse hovers a row; a click on a meter sets it,
## on a choice's left button steps back, anywhere else on a row steps on; a click on the ESC cap closes.
## A change goes live at once (Settings.set_value) and `changed` carries its key (the host resizes
## the window); `closed` carries every key changed, which the host writes once (CardProfile).
## No blink, no tween: nothing for reduce_flashing to calm.

signal changed(key: String)
signal closed(keys: Array)

## [key, label, kind, options]. kind: "v" a volume (0..1 in tenths), "t" on / off, "c" a choice
## over options [[value, caption]...].
const SOUND := [
	["vol_master", "MASTER VOLUME", "v", []],
	["vol_sfx", "SFX", "v", []],
	["vol_ui", "UI", "v", []],
	["vol_music", "MUSIC", "v", []],         # M140 (mockup v48)
	["vol_ambience", "AMBIENCE", "v", []],   # M140
	["mute_unfocused", "MUTE WHEN UNFOCUSED", "t", []],
]
const DISPLAY := [
	["window_mode", "WINDOW", "c", [[0, "WINDOWED"], [1, "FULLSCREEN"], [2, "BORDERLESS"]]],
	["window_scale", "WINDOW SCALE", "c", [[0.0, "FIT"], [1.0, "X1"], [2.0, "X2"], [3.0, "X3"]]],
	["vsync", "VSYNC", "t", []],
	["fps_cap", "FPS CAP", "c", [[0, "NONE"], [30, "30"], [60, "60"], [120, "120"], [144, "144"]]],
]
const COMFORT := [
	["shake", "SCREEN SHAKE", "v", []],
	["reduce_flashing", "REDUCE FLASHING", "t", []],
	["sysop_tips", "SYSOP TIPS", "t", []],   # M146.1 (PLAN 0.21.4): the first-time coach lines
]
const HAPTICS_ROW := ["haptics", "HAPTICS", "t", []]   ## a phone only: the last of its COMFORT rows
const STICKS_ROW := ["mobile_fixed_sticks", "JOYSTICKS", "c", [[false, "FLOATING"], [true, "LOCKED"]]]   ## a phone only
const PHONE_HIDES: Array[String] = ["mute_unfocused"]   ## a phone's OS pauses the app out of focus: no row for it
const GAP_TOUCH := 9           ## between two groups on a phone (its taller rows need the room)
const GROUPS := [["SOUND", SOUND], ["DISPLAY", DISPLAY], ["COMFORT", COMFORT]]
const W := 300
## M140: +2 rows (MUSIC, AMBIENCE); M145.2 rows 14 -> 13 so the board fits the 288 px room again;
## M146.1: +1 (SYSOP TIPS): TOP 36 -> 35 and GAP 13 -> 11 keep H 276 (H + 12 fits the room, the 13th row clears the legend).
const H := 276                 ## the board; its edge connector hangs 9 px under it, its shadow 3 px
const GX := 16                 ## a group's box
const GW := W - 32
const TOP := 35                ## the first group's top
const ROW := 13
const ROW_TOUCH := 15          ## a phone's rows: its ten fill the board (a finger's target, not a pointer's)
const BACK_W := 96             ## a phone's BACK plate in the legend strip
const GAP := 11                ## between two groups' boxes
const TITLE := "SETTINGS"

var sel := 0
var done := false
var touched: Array[String] = []   ## every key changed while open (the host writes them once)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS


## Mobile Port Phase 2: the groups shown: GROUPS; on a phone (or its preview) without the rows the OS
## owns there (Settings.PHONE_SKIPS: WINDOW, WINDOW SCALE, VSYNC). Phase 1 showed them dark.
static func groups() -> Array:
	var phone := Mobile.is_mobile()
	var out := []
	for g: Array in GROUPS:
		var list: Array = (g[1] as Array).filter(func(r: Array) -> bool: return not (phone and (String(r[0]) in Settings.PHONE_SKIPS or String(r[0]) in PHONE_HIDES)))
		if phone and String(g[0]) == "COMFORT":
			list.append(HAPTICS_ROW)
			list.append(STICKS_ROW)
		out.append([g[0], list])
	return out


## The gap between two groups' boxes.
static func gap() -> int:
	return GAP_TOUCH if Mobile.is_mobile() else GAP


## A row's height: ROW, or a phone's taller ROW_TOUCH (its board has three rows fewer).
static func row_h() -> int:
	return ROW_TOUCH if Mobile.is_mobile() else ROW


## Every row in order, [key, label, kind, options].
static func rows() -> Array:
	var out := []
	for g: Array in groups():
		out.append_array(g[1])
	return out


static func keys() -> Array[String]:
	var out: Array[String] = []
	for r: Array in rows():
		out.append(String(r[0]))
	return out


## A key's value now (`reduce_flashing` is SaveGame's own key, the rest Settings').
static func value_of(key: String) -> Variant:
	if key == "reduce_flashing":
		return SaveGame.reduce_flashing()
	return Settings.get_value(key)


## A row can change: WINDOW SCALE only in WINDOWED. Mobile Port Phase 1: WINDOW, WINDOW SCALE and
## VSYNC never on a phone (or its desktop preview): they show dark.
static func live(key: String) -> bool:
	if key in Settings.PHONE_SKIPS and Mobile.is_mobile():
		return false
	if key == "window_scale":
		return int(Settings.get_value("window_mode")) == 0
	return true


## A choice's option index for `v` (a saved value between options, the old game's 1.5: the one under it).
static func option_index(options: Array, v: Variant) -> int:
	var best := 0
	for i in options.size():
		if float(options[i][0]) <= float(v) + 0.001:
			best = i
	return best


## What a row's readout says ("80", "ON", "BORDERLESS").
static func readout(r: Array) -> String:
	var v: Variant = value_of(String(r[0]))
	match String(r[2]):
		"v":
			return "%d" % roundi(float(v) * 100.0)
		"t":
			return "ON" if bool(v) else "OFF"
	var opts: Array = r[3]
	return String(opts[option_index(opts, v)][1])


## Row `i`'s top in the board's px.
static func row_y(i: int) -> int:
	var y := TOP
	var n := 0
	for g: Array in groups():
		var count: int = (g[1] as Array).size()
		if i < n + count:
			return y + 13 + (i - n) * row_h()
		y += count * row_h() + 6 + gap()
		n += count
	return -100


## The row under `at` (board px), -1 none.
static func row_at(at: Vector2) -> int:
	if at.x < GX + 5 or at.x >= GX + GW - 5:
		return -1
	for i in rows().size():
		var y := row_y(i)
		if at.y >= y and at.y < y + row_h():
			return i
	return -1


## The ESC cap's box in the legend (a click there closes).
static func back_rect() -> Rect2:
	if Mobile.is_mobile():
		return Rect2((W - BACK_W) / 2, H - 24, BACK_W, 18)   # the BACK plate: the whole strip's height
	var w := legend_width(LEGEND)
	var x := (W - w) / 2
	for g: Array in LEGEND:
		for c in g.size() - 1:
			if String(g[c]) == "ESC":
				return Rect2(x, H - 21, keycap_w("ESC"), 12)
			x += keycap_w(String(g[c])) + 2
		x += 2 + KitArt.text_width(String(g[-1])) + 12
	return Rect2()


func move(step: int) -> void:
	var n := rows().size()
	for i in n:
		sel = posmod(sel + step, n)
		if live(String(rows()[sel][0])):
			break
	Sound.ui(&"ui_hover")   # M140
	queue_redraw()


## Changes row `i` by `step` (a volume by a tenth, a switch flips, a choice steps and wraps).
func change(i: int, step: int) -> void:
	var r: Array = rows()[i]
	var key := String(r[0])
	if not live(key) or step == 0:
		return
	var v: Variant = value_of(key)
	match String(r[2]):
		"v":
			set_key(key, clampf(snappedf(float(v) + 0.1 * step, 0.1), 0.0, 1.0))
		"t":
			set_key(key, not bool(v))
		"c":
			var opts: Array = r[3]
			set_key(key, opts[posmod(option_index(opts, v) + step, opts.size())][0])


func set_key(key: String, v: Variant) -> void:
	if value_of(key) == v:
		return
	Settings.set_value(key, v)
	# M140 (mockup v48, set B): a knob's detent pitched by the value, the power switch, a click.
	if v is bool:
		Sound.ui(&"ui_toggle_on" if v else &"ui_toggle_off")
	elif key.begins_with("vol_") or key == "shake":
		Sound.ui(&"ui_slider", 0.8 + 0.8 * float(v))
	else:
		Sound.ui(&"ui_click")
	if not key in touched:
		touched.append(key)
	queue_redraw()
	changed.emit(key)


func close() -> void:
	if done:
		return
	done = true
	Sound.ui(&"ui_close")   # M140
	closed.emit(touched.duplicate())


## One input event (`at`: the pointer in this node's art px, INF: none). True: ours (every key and
## click is: the game waits under the board).
func handle(event: InputEvent, at := Vector2.INF) -> bool:
	if done:
		return false
	if event is InputEventKey and (event as InputEventKey).pressed:
		var ke := event as InputEventKey
		var key := ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode
		if ke.alt_pressed:
			return false   # Alt+Enter (the host's fullscreen) and Alt+F4 go on
		match key:
			KEY_UP, KEY_W:
				move(-1)
			KEY_DOWN, KEY_S, KEY_TAB:
				move(1)
			KEY_LEFT, KEY_A:
				change(sel, -1)
			KEY_RIGHT, KEY_D:
				change(sel, 1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E:
				if not ke.echo:
					change(sel, 1)
			KEY_ESCAPE, KEY_BACKSPACE:
				if not ke.echo:
					close()
		return true
	if event is InputEventMouseMotion and at != Vector2.INF:
		var o := row_at(at)
		if o >= 0 and o != sel and live(String(rows()[o][0])):
			sel = o
			Sound.ui(&"ui_hover")   # M140
			queue_redraw()
		return true
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and at != Vector2.INF:
		if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			click(at)
		return true
	return event is InputEventMouse


## A left click at `at` (board px).
func click(at: Vector2) -> void:
	if back_rect().has_point(at):
		close()
		return
	var o := row_at(at)
	if o < 0 or not live(String(rows()[o][0])):
		return
	sel = o
	var r: Array = rows()[o]
	var xr := GX + GW - 9
	match String(r[2]):
		"v":
			# The meter: its ten LEDs (x0 + 2 + i * 5); a click left of the first turns it to 0.
			var x0 := xr - 24 - 4 - 53
			if at.x >= x0 - 4 and at.x < x0 + 53:
				set_key(String(r[0]), clampf((floorf((at.x - x0 - 2.0) / 5.0) + 1.0) / 10.0, 0.0, 1.0))
			else:
				change(o, 1)
		"c":
			change(o, -1 if at.x < xr - 11 - 66 else 1)   # left of the LCD: its left button
		_:
			change(o, 1)
	queue_redraw()


func _draw() -> void:
	var vals := []
	for r: Array in rows():
		vals.append(readout(r) + ("" if live(String(r[0])) else "~"))
	var tex := KitArt.tex_of("settings_board|%d|%d|%s" % [int(Mobile.is_mobile()), sel, ",".join(vals)], func() -> KitBuf: return art(sel))
	draw_texture(tex, Vector2.ZERO)


# --- the board ---------------------------------------------------------------------------------

const LEGEND := [["U", "D", "MOVE"], ["L", "R", "CHANGE"], ["ESC", "BACK"]]


static func _tri(b: KitBuf, x: int, y: int, left: bool, col: Color) -> void:
	for i in 3:
		b.rect(x + (2 - i if left else i), y + i, 1, 5 - i * 2, col)


## The gold frame round the chosen row, with its little arrow (CardTitle's).
static func frame_row(b: KitBuf, x: int, y: int, w: int, h: int) -> void:
	var gd := KitArt.ramp("gold")
	b.rect(x - 1, y - 1, w + 2, 1, gd[3]).rect(x - 1, y + h, w + 2, 1, gd[2])
	b.rect(x - 1, y - 1, 1, h + 2, gd[3]).rect(x + w, y - 1, 1, h + 2, gd[2])
	var ay := y + h / 2
	b.rect(x - 7, ay - 2, 1, 5, gd[4]).rect(x - 6, ay - 1, 1, 3, gd[4]).put(x - 5, ay, gd[4])


static func _dash_box(b: KitBuf, x: int, y: int, w: int, h: int, col: Color) -> void:
	for i in range(0, w, 4):
		b.rect(x + i, y, 2, 1, col).rect(x + i, y + h - 1, 2, 1, col)
	for i in range(0, h, 4):
		b.rect(x, y + i, 1, 2, col).rect(x + w - 1, y + i, 1, 2, col)


static func _pad(b: KitBuf, x: int, y: int) -> void:
	b.rect(x, y, 4, 4, KitArt.c("gold", 2)).rect(x, y, 3, 3, KitArt.c("gold", 3)).rect(x + 1, y + 1, 2, 2, KitArt.ink())


## An LCD readout right-aligned on `xr`; returns its left edge.
static func _lcd(b: KitBuf, s: String, xr: int, y: int, w: int, on: bool) -> int:
	var x := xr - w
	b.rect(x, y - 2, w, 11, KitArt.ink()).rect(x + 1, y - 1, w - 2, 9, KitArt.c("mint", 0))
	KitArt.text(b, s, x + (w - KitArt.text_width(s)) / 2 + 1, y, KitArt.c("mint", 3) if on else KitArt.c("mint", 1))
	return x


static func _btn(b: KitBuf, x: int, y: int, left: bool, on: bool, on_row: bool) -> void:
	var r := KitArt.ramp("gold") if on_row else KitArt.ramp("bone")
	b.rect(x, y - 2, 9, 11, KitArt.ink()).rect(x + 1, y - 1, 7, 8, r[2 if on else 0]).rect(x + 1, y - 1, 7, 1, r[4 if on else 1]).rect(x + 1, y + 7, 7, 1, r[0])
	_tri(b, x + 3, y + 1, left, KitArt.ink())


## One row's hardware right-aligned on `xr`: the meter, the switch or the readout.
static func _hw(b: KitBuf, r: Array, xr: int, y: int, on_row: bool) -> void:
	var key := String(r[0])
	var on := live(key)
	var v: Variant = value_of(key)
	match String(r[2]):
		"v":
			var tenths := roundi(float(v) * 10.0)
			var x := _lcd(b, readout(r), xr, y, 24, on)
			var x0 := x - 4 - 53
			b.rect(x0, y - 2, 53, 11, KitArt.ink())
			for i in 10:
				var lit := i < tenths
				var rp := KitArt.ramp("mint") if i < 7 else (KitArt.ramp("gold") if i < 9 else KitArt.ramp("red"))
				b.rect(x0 + 2 + i * 5, y, 4, 7, rp[2] if lit else KitArt.c("ink", 2))
				if lit:
					b.rect(x0 + 2 + i * 5, y, 4, 2, rp[3])
		"t":
			var t := bool(v)
			var x := _lcd(b, readout(r), xr, y, 24, on)
			var x0 := x - 4 - 21
			b.rect(x0, y - 2, 21, 11, KitArt.ink()).rect(x0 + 1, y - 1, 19, 9, KitArt.c("grey", 1)).rect(x0 + 1, y - 1, 19, 1, KitArt.c("grey", 2))
			b.rect(x0 + 3, y + 1, 15, 5, KitArt.ink())
			var kx := x0 + 11 if t else x0 + 3
			b.rect(kx, y + 1, 7, 5, KitArt.c("bone", 3)).rect(kx, y + 1, 7, 1, KitArt.c("bone", 4)).rect(kx + 3, y + 2, 1, 3, KitArt.c("bone", 1))
			b.rect(x0 - 7, y + 1, 5, 5, KitArt.ink()).rect(x0 - 6, y + 2, 3, 3, KitArt.c("lime", 3) if t else KitArt.c("ink", 3))
			if t:
				b.put(x0 - 6, y + 2, KitArt.c("lime", 4))
		"c":
			_btn(b, xr - 9, y, false, on, on_row)
			var x := _lcd(b, readout(r), xr - 11, y, 66, on)
			_btn(b, x - 11, y, true, on, on_row)


static func _chip(b: KitBuf, x: int, y: int, w: int, h: int, label: String) -> void:
	for i in range(2, w - 2, 4):
		b.rect(x + i, y - 2, 2, h + 4, KitArt.c("grey", 3))
	b.rect(x, y, w, h, KitArt.ink()).rect(x + 1, y + 1, w - 2, h - 2, KitArt.c("grey", 0)).rect(x + 1, y + 1, w - 2, 1, KitArt.c("grey", 1))
	b.put(x + 3, y + 3, KitArt.c("grey", 2))
	KitArt.text(b, label, x + (w - KitArt.text_width(label)) / 2, y + (h - 7) / 2, KitArt.c("grey", 2))


static func keycap_w(what: String, arrows := true) -> int:
	if what.begins_with("="):
		return keycap_w(what.substr(1), false)   # M141: "=L" is the letter L (a Switch pad's bumper)
	return 11 if arrows and what.length() == 1 and "UDLR".contains(what) else KitArt.text_width(what) + 7


## A legend keycap ("U" / "D" / "L" / "R": an arrow, unless `arrows` is off: the controls card's
## letters, or it starts with "=": "=L" is the letter L); returns its width.
static func keycap(b: KitBuf, x: int, y: int, what: String, arrows := true) -> int:
	if what.begins_with("="):
		return keycap(b, x, y, what.substr(1), false)
	var tri := arrows and what.length() == 1 and "UDLR".contains(what)
	var w := keycap_w(what, arrows)
	b.rect(x + 1, y, w - 2, 12, KitArt.ink()).rect(x, y + 1, w, 10, KitArt.ink())
	b.rect(x + 1, y + 1, w - 2, 10, KitArt.c("grey", 1)).rect(x + 1, y + 1, w - 2, 8, KitArt.c("grey", 3)).rect(x + 1, y + 1, w - 2, 1, KitArt.c("grey", 4))
	var k := KitArt.ink()
	var cx := x + w / 2
	match what if tri else "":
		"U":
			for i in 3:
				b.rect(cx - i, y + 3 + i, 1 + i * 2, 1, k)
		"D":
			for i in 3:
				b.rect(cx - 2 + i, y + 4 + i, 5 - i * 2, 1, k)
		"L":
			_tri(b, cx - 1, y + 3, true, k)
		"R":
			_tri(b, cx - 1, y + 3, false, k)
		_:
			KitArt.text(b, what, x + 4, y + 2, k)
	return w


static func legend_width(legend: Array) -> int:
	var x := 0
	for g: Array in legend:
		for i in g.size() - 1:
			x += keycap_w(String(g[i])) + 2
		x += 2 + KitArt.text_width(String(g[-1])) + 12
	return x - 12


static func _legend(b: KitBuf, w: int, y: int, legend: Array) -> void:
	var x := (w - legend_width(legend)) / 2
	for g: Array in legend:
		for i in g.size() - 1:
			x += keycap(b, x, y, String(g[i])) + 2
		x += 2
		KitArt.text(b, String(g[-1]), x, y + 2, KitArt.c("bone", 3))
		x += KitArt.text_width(String(g[-1])) + 12


## The board with row `s` chosen, its shadow and its edge connector: (W + 3) x (H + 12).
static func art(s: int) -> KitBuf:
	var w := W
	var h := H
	var phone := Mobile.is_mobile()
	var b := shell(w, h, TITLE, [] if phone else LEGEND)
	var m := KitArt.ramp("mint")
	if phone:
		# No keyboard on a phone: one BACK plate to tap, in the legend strip.
		var br := Rect2i(back_rect())
		var gd := KitArt.ramp("gold")
		b.rect(br.position.x, br.position.y + 2, br.size.x, br.size.y - 4, KitArt.ink())
		b.rect(br.position.x + 1, br.position.y + 3, br.size.x - 2, br.size.y - 6, m[1]).rect(br.position.x + 1, br.position.y + 3, br.size.x - 2, 1, gd[3])
		KitArt.text(b, "BACK", br.position.x + (br.size.x - KitArt.text_width("BACK")) / 2, br.position.y + 6, gd[4])
	var rh := row_h()
	var off := (rh - ROW) / 2
	var y := TOP
	var n := 0
	for g: Array in groups():
		var grows: Array = g[1]
		var gh := grows.size() * rh + 6
		group_box(b, GX, y, GW, gh, String(g[0]))
		for i in grows.size():
			var ry := y + 13 + i * rh
			var on := n + i == s
			var lv := live(String(grows[i][0]))
			wire(b, w, GX, GW, ry + off)
			if on:
				b.rect(GX + 5, ry, GW - 10, rh, m[1])
				frame_row(b, GX + 5, ry, GW - 10, rh)
			KitArt.text(b, String(grows[i][1]), GX + 10, ry + 3 + off, KitArt.c("gold", 4) if on else (KitArt.c("bone", 3) if lv else m[2]))
			_hw(b, grows[i], GX + GW - 9, ry + 3 + off, on)
		y += gh + gap()
		n += grows.size()
	return finish(b, w, h)


## A silk-screened group: a dashed box `gh` + 6 tall under a title that breaks its top line.
static func group_box(b: KitBuf, x: int, y: int, w: int, gh: int, title: String) -> void:
	var m := KitArt.ramp("mint")
	_dash_box(b, x, y + 5, w, gh + 6, m[2])
	b.rect(x + 6, y + 5, KitArt.text_width(title) + 6, 1, m[0])
	KitArt.text(b, title, x + 9, y + 1, m[3])


## A row's wiring: a stub from each side bus to the group box and the gold pad at its left (row top `ry`).
static func wire(b: KitBuf, w: int, gx: int, gw: int, ry: int) -> void:
	var m := KitArt.ramp("mint")
	b.rect(7, ry + 6, gx - 7, 1, m[1]).rect(gx + gw, ry + 6, w - 7 - gx - gw, 1, m[1])
	_pad(b, gx - 2, ry + 4)


## M114.1: the bare board, w x (h + 9), shared by SETTINGS, the pause menu and the controls card: the
## teal PCB, its side buses, the mounting holes, the CFG and IO chips, the PWR LED, `title` in big
## gold letters and the `legend` strip at its bottom. `finish` cuts its corners and adds the edge
## connector and the shadow.
static func shell(w: int, h: int, title: String, legend: Array) -> KitBuf:
	var b := KitBuf.new(w, h + 9)
	var m := KitArt.ramp("mint")
	# The board: a dark teal PCB with a cut corner and a gold edge connector under it.
	b.rect(1, 0, w - 2, h, KitArt.ink()).rect(0, 1, w, h - 2, KitArt.ink())
	b.rect(1, 1, w - 2, h - 2, m[0]).rect(1, 1, w - 2, 1, m[1]).rect(1, 1, 1, h - 2, m[1])
	# Traces: a bus down each side, a stub to every row, and a few runs behind the title.
	for q: Array in [[6, 34, 1, h - 58], [9, 34, 1, h - 62], [w - 7, 34, 1, h - 58], [w - 10, 34, 1, h - 62]]:
		b.rect(q[0], q[1], q[2], q[3], m[1])
	for q: Array in [[6, 34, 60, 1], [9, 30, 40, 1], [66, 22, 1, 13], [49, 26, 1, 5], [w - 66, 34, 60, 1], [w - 50, 30, 41, 1], [w - 66, 22, 1, 13], [w - 50, 26, 1, 5]]:
		b.rect(q[0], q[1], q[2], q[3], m[1])
	# Corners: a plated mounting hole in a ring of vias, with a silk-screen bracket around it.
	for q: Array in [[9, 9, 1, 1], [w - 10, 9, -1, 1], [9, h - 34, 1, -1], [w - 10, h - 34, -1, -1]]:
		var cx: int = q[0]
		var cy: int = q[1]
		b.disc_i(cx, cy, 6, m[0])
		b.disc_i(cx, cy, 5, KitArt.c("gold", 1)).disc_i(cx, cy, 4, KitArt.c("gold", 3)).disc_i(cx, cy, 2, KitArt.ink())
		b.put(cx - 2, cy - 3, KitArt.c("gold", 4)).put(cx - 3, cy - 2, KitArt.c("gold", 4))
		for v: Array in [[0, -7], [5, -5], [7, 0], [5, 5], [0, 7], [-5, 5], [-7, 0], [-5, -5]]:
			b.put(cx + v[0], cy + v[1], KitArt.c("gold", 2))
		var sx: int = q[2]
		var sy: int = q[3]
		if sy > 0:
			b.rect(cx + sx * 10 - (4 if sx < 0 else 0), cy + sy * 10, 5, 1, m[2]).rect(cx + sx * 10, cy + sy * 10 - (4 if sy < 0 else 0), 1, 5, m[2])
	# The header: a chip on each side of the title, a power LED, the silk-screen part number.
	_chip(b, 18, 9, 40, 14, "CFG")
	_chip(b, w - 62, 9, 26, 14, "IO")
	# M114.1: the LED over its label, each letter set by its own ink with a pixel between (the small
	# font's W draws wider than it measures, so W and R ran together).
	var glyphs: Array[KitBuf] = []
	var lw := -1
	for ch in "PWR":
		var g := KitArt.text_buf(ch, m[2])
		glyphs.append(g)
		lw += g.img.get_used_rect().end.x + 1
	var lx := w - 35
	var led := lx + (lw - 5) / 2
	b.rect(led, 11, 5, 5, KitArt.ink()).rect(led + 1, 12, 3, 3, KitArt.c("lime", 3)).put(led + 1, 12, KitArt.c("lime", 4))
	for g in glyphs:
		b.img.blend_rect(g.img, Rect2i(Vector2i.ZERO, g.img.get_size()), Vector2i(lx, 19))
		lx += g.img.get_used_rect().end.x + 1
	var t := KitArt.text_buf(title, KitArt.c("gold", 4), true, KitArt.c("gold", 3), KitArt.ink())
	var ox: int = (w - t.img.get_width() * 2) / 2
	for yy in t.img.get_height():
		for xx in t.img.get_width():
			var col := t.img.get_pixel(xx, yy)
			if col.a > 0.0:
				b.rect(ox + xx * 2, 6 + yy * 2, 2, 2, col)
	# The legend strip, then the board's bottom edge.
	b.rect(1, h - 24, w - 2, 1, KitArt.ink()).rect(1, h - 23, w - 2, 16, KitArt.c("ink", 1))
	_legend(b, w, h - 21, legend)
	b.rect(1, h - 7, w - 2, 1, KitArt.ink()).rect(1, h - 6, w - 2, 5, m[0]).rect(1, h - 2, w - 2, 1, m[1])
	return b


## The shell's corners cut, its edge connector and its shadow: (w + 3) x (h + 12).
static func finish(b: KitBuf, w: int, h: int) -> KitBuf:
	var m := KitArt.ramp("mint")
	# Chamfered corners (a motherboard's cut corners).
	var clear := Color(1, 1, 1, 0)
	for i in 6:
		for j in 6 - i:
			for q: Array in [[j, i], [w - 1 - j, i], [j, h - 1 - i], [w - 1 - j, h - 1 - i]]:
				b.img.set_pixel(q[0], q[1], clear)
		for q: Array in [[6 - i, i], [w - 7 + i, i], [6 - i, h - 1 - i], [w - 7 + i, h - 1 - i]]:
			b.put(q[0], q[1], KitArt.ink())
	# The edge connector: a tab under the board, gold fingers, a key notch a third of the way.
	var tx := 40
	var tw := w - 80
	var notch := tx + 66
	b.rect(tx, h - 1, tw, 9, KitArt.ink()).rect(tx + 1, h - 1, tw - 2, 8, m[0])
	b.rect(notch, h, 6, 8, KitArt.ink())
	for i in range(tx + 4, tx + tw - 6, 5):
		if i + 3 >= notch - 1 and i <= notch + 6:
			continue
		var top := h + 1 if (i / 5) % 4 != 0 else h + 3
		b.rect(i, top, 3, h + 7 - top, KitArt.c("gold", 3)).rect(i, top, 1, h + 7 - top, KitArt.c("gold", 4)).rect(i + 2, top, 1, h + 7 - top, KitArt.c("gold", 1))
	b.rect(tx + 2, h + 7, tw - 4, 1, m[1])
	for yy in range(h, h + 8):
		for xx in range(notch + 1, notch + 5):
			b.img.set_pixel(xx, yy, clear)
	# The shadow, cast by the board's real outline.
	var out := KitBuf.new(w + 3, h + 12)
	for yy in h + 9:
		for xx in w:
			if b.img.get_pixel(xx, yy).a > 0.0:
				out.img.set_pixel(xx + 3, yy + 3, KitArt.SHADE)
	out.img.blend_rect(b.img, Rect2i(0, 0, w, h + 9), Vector2i.ZERO)
	return out
