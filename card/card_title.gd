class_name CardTitle
extends Node2D
## M86 (PLAN 0.18, the friends playtest; owner: "a very basic one for playtest"): the start screen
## over the run's first room, in the kit's plate style (DifficultyPick's and the end screen's).
## "PATCH NOTES", then PLAY, TUTORIAL, DIFFICULTY (EASY / NORMAL; Enter or a click opens M84's
## DifficultyPick, left / right flips it here), QUIT. M87 (the friends build): CONTROLS (the controls
## card) and OPEN LOG FOLDER (the folder of the run log a friend sends back) before QUIT. Up / down (W / S, Tab) moves, Enter / Space /
## E takes; the mouse hovers and a click takes. It decides nothing itself: `chosen` carries the
## button's id and the host acts. No blink, no tween: nothing for reduce_flashing to calm.

signal chosen(id: String)

const PLAY := "play"
const TUTORIAL := "tutorial"
const DIFFICULTY := "difficulty"
const QUIT := "quit"
const CONTROLS := "controls"            ## M87
const LOG := "log"                      ## M87
const FEEDBACK := "feedback"            ## M88 (owner 2026-12-06): the feedback panel, here instead of after each death
const IDS: Array[String] = [PLAY, TUTORIAL, CONTROLS, DIFFICULTY, FEEDBACK, LOG, QUIT]
const W := 220
const H := 236
const BTN := Vector2i(150, 21)
const BTN_Y := 50
const BTN_STEP := 24
const TITLE := "PATCH NOTES"
const FOOT := "ARROWS + ENTER, OR CLICK."

var sel := 0
var level := Difficulty.EASY             ## shown on the DIFFICULTY button


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS


## Button `i`'s box in this node's art px.
static func button_rect(i: int) -> Rect2:
	return Rect2(Vector2((W - BTN.x) / 2, BTN_Y + i * BTN_STEP), Vector2(BTN))


## The button under `at` (art px, this node's), -1 none.
static func button_at(at: Vector2) -> int:
	for i in IDS.size():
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
	return "QUIT"


func move(step: int) -> void:
	if step == 0:
		return
	sel = posmod(sel + step, IDS.size())
	queue_redraw()


func set_level(lvl: int) -> void:
	level = clampi(lvl, Difficulty.EASY, Difficulty.NORMAL)
	queue_redraw()


## Takes button `i` (-1: the one selected).
func take(i := -1) -> void:
	if i >= 0:
		sel = clampi(i, 0, IDS.size() - 1)
	queue_redraw()
	chosen.emit(IDS[sel])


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
				if IDS[sel] == DIFFICULTY:
					chosen.emit("flip")
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E:
				if not (event as InputEventKey).alt_pressed:
					take()
		return true
	if event is InputEventMouseMotion and at != Vector2.INF:
		var o := button_at(at)
		if o >= 0 and o != sel:
			sel = o
			queue_redraw()
		return true
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and at != Vector2.INF:
		if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var o := button_at(at)
			if o >= 0:
				take(o)
		return true
	return false


func _draw() -> void:
	var tex := KitArt.tex_of("card_title|%d|%d" % [sel, level], func() -> KitBuf: return art(sel, level))
	draw_texture(tex, Vector2.ZERO)
	# The title, twice the kit's big letters (nearest: crisp pixels).
	var t := KitArt.tex_of("card_title_logo", func() -> KitBuf:
		return KitArt.text_buf(TITLE, KitArt.c("gold", 4), true, KitArt.c("gold", 3), KitArt.ink()))
	var size := t.get_size() * 2.0
	draw_texture_rect(t, Rect2(Vector2(roundf((W - size.x) / 2.0), 10), size), false)


## The plate with button `s` lit (KitArt's plum plate; the selected box gold-framed, the others dim).
static func art(s: int, lvl: int) -> KitBuf:
	var b := KitBuf.new(W + 3, H + 3)
	b.tint(3, 3, W, H, KitArt.SHADE)
	KitArt.panel(b, 0, 0, W, H, "plum")
	for i in IDS.size():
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
		var cap := caption(IDS[i], lvl)
		var col: Color = KitArt.c("gold", 4) if on else KitArt.c("bone", 3)
		KitArt.text(b, cap, x + (BTN.x - KitArt.text_width(cap, true)) / 2, y + 5, col, true, null, KitArt.ink())
	KitArt.text(b, FOOT, (W - KitArt.text_width(FOOT)) / 2, H - 14, KitArt.c("bone", 3))
	return b
