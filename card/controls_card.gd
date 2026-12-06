class_name ControlsCard
extends Node2D
## M87 (PLAN 0.18, the friends playtest): the controls on one plate, in the kit's plate style (the
## start screen's and the end screen's plum plate). Opened from the start screen's CONTROLS button and
## shown once a process before the first tutorial room. Each row is an action and its keys as small
## dark keycaps; the keys come from the input map (InputSetup.key_label: the letter printed at that
## spot on the player's layout, so AZERTY reads Z Q S D), mouse buttons and holds as words.
## Enter / Space / E / Esc or a click closes it (`closed`). No blink, no tween: nothing for
## reduce_flashing to calm. Reusable: no CardGame in here.

signal closed

const W := 300
const H := 214
const ROW_Y := 30
const ROW_STEP := 15
const LABEL_X := 14
const KEYS_X := 112
const CAP_H := 12
const TITLE := "CONTROLS"
const FOOT := "ENTER OR CLICK TO CLOSE."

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
		["SKIP TUTORIAL", ["~HOLD", "ENTER"]],
		["PAUSE", [key(&"pause", "ESC")]],
		["FULLSCREEN", ["F11", "~VOLUME", "-", "+", "M"]],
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


## The plate: the title, then each row's label (gold) and its keycaps (dark caps, bone letters).
static func art() -> KitBuf:
	var b := KitBuf.new(W + 3, H + 3)
	b.tint(3, 3, W, H, KitArt.SHADE)
	KitArt.panel(b, 0, 0, W, H, "plum")
	KitArt.text(b, TITLE, (W - KitArt.text_width(TITLE, true)) / 2, 9, KitArt.c("gold", 4), true, null, KitArt.ink())
	var y := ROW_Y
	for r: Array in rows():
		KitArt.text(b, String(r[0]), LABEL_X, y + 2, KitArt.c("gold", 4))
		var x := KEYS_X
		for t: String in r[1]:
			if t.begins_with("~"):
				var word := t.trim_prefix("~")
				KitArt.text(b, word, x, y + 2, KitArt.c("ink", 4))
				x += KitArt.text_width(word) + 5
				continue
			var cw := maxi(CAP_H, KitArt.text_width(t) + 7)
			KitArt.panel(b, x, y, cw, CAP_H, "dark")
			KitArt.text(b, t, x + (cw - KitArt.text_width(t)) / 2, y + 2, KitArt.c("bone", 4))
			x += cw + 3
		y += ROW_STEP
	KitArt.text(b, FOOT, (W - KitArt.text_width(FOOT)) / 2, H - 16, KitArt.c("bone", 3))
	return b
