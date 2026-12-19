class_name DifficultyPick
extends Node2D
## M84 (PLAN 0.18, the friends playtest): the difficulty choice (M86: opened from the start screen's
## DIFFICULTY button; no longer before each run), two options in
## the kit's plate style: EASY (the game as it was) and NORMAL (Difficulty: more bugs, a little
## quicker). It opens on `level` (the last choice; a new or old save: EASY). Left / right (or A / D,
## up / down, W / S) moves, Enter / Space / E takes it; 1 / 2 pick and take; the mouse hovers and a
## click takes. It decides nothing itself: `chosen` carries the level and the host acts.
## Reusable: no CardGame in here. The host draws it on its art layer and routes input to handle()
## with the pointer in this node's art px (CardGame now, M86's start screen later). No blink, no
## tween: nothing for reduce_flashing to calm.

signal chosen(level: int)

const W := 232
const H := 104
const BOX := Vector2i(98, 50)
const GAP := 12
const LINES := [["THE GAME AS IT IS.", "A GENTLE FIRST RUN."], ["MORE BUGS A ROOM,", "QUICKER TO STRIKE."]]

var level := Difficulty.EASY
var done := false
## M86: the line at the foot (the start screen's pick keeps the choice; it starts nothing).
const FOOT_START := "ARROWS OR CLICK. ENTER TO START."
const FOOT_KEEP := "ARROWS OR CLICK. ENTER TO KEEP."
const FOOT_TOUCH := "TAP A LEVEL."   ## Mobile: a tap picks and takes it
var foot := FOOT_START


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS


## Option `i`'s box in this node's art px.
static func box_rect(i: int) -> Rect2:
	var x0 := (W - BOX.x * 2 - GAP) / 2
	return Rect2(Vector2(x0 + i * (BOX.x + GAP), 30), Vector2(BOX))


## The option under `at` (art px, this node's), -1 none.
static func option_at(at: Vector2) -> int:
	for i in 2:
		if box_rect(i).has_point(at):
			return i
	return -1


func move(step: int) -> void:
	if done or step == 0:
		return
	level = posmod(level + step, 2)
	queue_redraw()


## Takes `i` (-1: the one shown). Once.
func take(i := -1) -> void:
	if done:
		return
	if i >= 0:
		level = clampi(i, Difficulty.EASY, Difficulty.NORMAL)
	done = true
	queue_redraw()
	chosen.emit(level)


## One input event. `at`: the pointer in this node's art px (INF: none, a key). True when it was ours.
func handle(event: InputEvent, at := Vector2.INF) -> bool:
	if done:
		return false
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var key := (event as InputEventKey).physical_keycode
		if key == KEY_NONE:
			key = (event as InputEventKey).keycode
		match key:
			KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_A, KEY_D, KEY_W, KEY_S, KEY_TAB:
				move(-1 if key in [KEY_LEFT, KEY_UP, KEY_A, KEY_W] else 1)
				return true
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E:
				take()
				return true
			KEY_1, KEY_KP_1:
				take(Difficulty.EASY)
				return true
			KEY_2, KEY_KP_2:
				take(Difficulty.NORMAL)
				return true
		return true   # the run waits: no other key reaches it
	if event is InputEventMouseMotion and at != Vector2.INF:
		var o := option_at(at)
		if o >= 0 and o != level:
			level = o
			queue_redraw()
		return true
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and at != Vector2.INF:
		if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var o := option_at(at)
			if o >= 0:
				take(o)
		return true
	return false


func _draw() -> void:
	var ft := Mobile.copy(foot, FOOT_TOUCH)
	var tex := KitArt.tex_of("difficulty_pick|%d|%d|%s" % [level, int(done), ft], func() -> KitBuf: return art(level, ft))
	draw_texture(tex, Vector2.ZERO)


## The plate with `sel` lit (KitArt's plum plate, the end screen's language).
static func art(sel: int, foot_line := FOOT_START) -> KitBuf:
	var b := KitBuf.new(W + 3, H + 3)
	b.tint(3, 3, W, H, KitArt.SHADE)
	KitArt.panel(b, 0, 0, W, H, "plum")
	var title := "DIFFICULTY"
	KitArt.text(b, title, (W - KitArt.text_width(title, true)) / 2, 9, KitArt.c("gold", 4), true, null, KitArt.ink())
	for i in 2:
		var r := box_rect(i)
		var x := int(r.position.x)
		var y := int(r.position.y)
		var on := i == sel
		KitArt.panel(b, x, y, BOX.x, BOX.y, "dark")
		if on:
			var gd := KitArt.ramp("gold")
			b.rect(x - 1, y - 1, BOX.x + 2, 1, gd[3]).rect(x - 1, y + BOX.y, BOX.x + 2, 1, gd[2])
			b.rect(x - 1, y - 1, 1, BOX.y + 2, gd[3]).rect(x + BOX.x, y - 1, 1, BOX.y + 2, gd[2])
		var name: String = Difficulty.TITLES[i]
		var col: Color = KitArt.c("gold", 4) if on else KitArt.c("ink", 4)
		KitArt.text(b, name, x + (BOX.x - KitArt.text_width(name, true)) / 2, y + 7, col, true, null, KitArt.ink())
		for li in 2:
			var line: String = LINES[i][li]
			KitArt.text(b, line, x + (BOX.x - KitArt.text_width(line)) / 2, y + 23 + li * 10, KitArt.c("bone", 4) if on else KitArt.c("ink", 4))
		if on:
			# A small arrow over the chosen box (still: nothing blinks).
			var ax := x + BOX.x / 2
			b.rect(ax - 2, y - 5, 5, 1, KitArt.c("gold", 4)).rect(ax - 1, y - 4, 3, 1, KitArt.c("gold", 4)).put(ax, y - 3, KitArt.c("gold", 4))
	KitArt.text(b, foot_line, (W - KitArt.text_width(foot_line)) / 2, H - 18, KitArt.c("bone", 3))
	return b
