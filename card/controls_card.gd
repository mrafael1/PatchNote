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

signal closed

const W := 300
const H := 244                     ## the board; its edge connector hangs 9 px under it, its shadow 3 px
const ROW_Y := 51                  ## the first row's top
const ROW_STEP := 14
const LABEL_X := 26
const KEYS_X := 112
const CAP_H := 12
const GX := 16                     ## the INPUT group's box
const TITLE := "CONTROLS"
const FOOT := "ENTER OR CLICK TO CLOSE."
const LEGEND := [["ENTER", "ESC", "CLOSE"]]

var done := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS


## The key printed for `action` (its first keyboard key on this layout), else `fallback`.
static func key(action: StringName, fallback: String) -> String:
	var k := InputSetup.key_label(action)
	return (k if k != "" else fallback).to_upper()


## The rows: [label, tokens]. A token is a keycap; one starting with "~" is a plain word between them.
## Read from the input map (InputSetup; `interact`, the card run's E, is made by CardGame).
static func rows() -> Array:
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
		["LINKS CHART", [key(&"patch_history", "TAB"), "~OR CLICK THE PASSIVES"]],   # M117.4
		["SKIP TUTORIAL", ["~HOLD", "ENTER"]],
		["PAUSE", [key(&"pause", "ESC")]],
		# M117.4 (owner: "now that settings is here, remove fullscreen and sound"): the FULLSCREEN /
		# VOLUME row went; SETTINGS holds them (F11, - / + / M still work).
	]


## Every word on the card, one string (tests read it).
static func text() -> String:
	var out: Array[String] = [TITLE]
	for r: Array in rows():
		out.append(String(r[0]))
		for t: String in r[1]:
			out.append(t.trim_prefix("~"))
	return " ".join(out)


func close() -> void:
	if done:
		return
	done = true
	Sound.ui(&"ui_back")   # M140 (mockup v48): the relay drops out
	closed.emit()


## One input event (`at`: the pointer in this node's art px, unused: any click closes). True: ours
## (every key and click is: the game waits under the card).
func handle(event: InputEvent, _at := Vector2.INF) -> bool:
	if done:
		return false
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var k := (event as InputEventKey).physical_keycode
		if k == KEY_NONE:
			k = (event as InputEventKey).keycode
		if k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E, KEY_ESCAPE] and not (event as InputEventKey).alt_pressed:
			close()
		return true
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			close()
		return true
	return event is InputEventMouse


func _draw() -> void:
	var words := text()
	draw_texture(KitArt.tex_of("controls_card|" + words, func() -> KitBuf: return art()), Vector2.ZERO)


## The board: the title, then each row's label (bone) and its keys as keycaps, the words between
## them in the silk-screen's mint. (W + 3) x (H + 12).
static func art() -> KitBuf:
	var b := SettingsBoard.shell(W, H, TITLE, LEGEND)
	var m := KitArt.ramp("mint")
	var all := rows()
	SettingsBoard.group_box(b, GX, ROW_Y - 13, W - 2 * GX, all.size() * ROW_STEP + 6, "INPUT")
	var y := ROW_Y
	for r: Array in all:
		SettingsBoard.wire(b, W, GX, W - 2 * GX, y)
		KitArt.text(b, String(r[0]), LABEL_X, y + 3, KitArt.c("bone", 3))
		var x := KEYS_X
		for t: String in r[1]:
			if t.begins_with("~"):
				var word := t.trim_prefix("~")
				KitArt.text(b, word, x, y + 3, m[3])
				x += KitArt.text_width(word) + 5
				continue
			x += SettingsBoard.keycap(b, x, y + 1, t, false) + 3
		y += ROW_STEP
	return SettingsBoard.finish(b, W, H)


## The keys' right edge on the board (tests: every row fits in its group).
static func keys_right() -> int:
	var right := 0
	for r: Array in rows():
		var x := KEYS_X
		for t: String in r[1]:
			x += (KitArt.text_width(t.trim_prefix("~")) + 5) if t.begins_with("~") else SettingsBoard.keycap_w(t, false) + 3
		right = maxi(right, x)
	return right
