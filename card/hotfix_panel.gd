class_name HotfixPanel
extends Node2D
## M137: the HOTFIX legendary's PATCH NOTES card over the room (CardHotfix opens it; the run waits
## under it), then, once a line is picked, that line's small tag in the room's top-left corner until
## the room is over. Drawn in art px at the room's top-left (KitHotfix). Keys 1 / 2 / 3 take a line,
## up / down (W / S) move the cursor and Enter / E / Space take it; the mouse points and clicks. Esc
## is not its own: the pause menu opens over it. It opens with a short slide (real time); under
## reduce_flashing it is simply there. Nothing on it blinks.

signal picked(index: int)

const OPEN_S := 0.16
const TAG_AT := Vector2(6, 20)

var rows: Array = []              ## [{kind, text, cost, lucky}] (CardHotfix.rows_of)
var ver := ""
var rule := ""                    ## the room's Mutation rule's title ("" none)
var rule_danger := 0
var room_size := Vector2(432, 288)
var sel := 0
var tag := false                  ## picked: only the line's tag shows
var line := -1                    ## ...which line
var left := -1                    ## ...REMOVED "hit": hits it still stops (-1: not shown)
var _born := -1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 30
	_born = RunState.real_time()


## The card's top-left in this node's px (the room's middle).
func card_at() -> Vector2:
	var sz := Vector2(KitHotfix.W, KitHotfix.height(rows.size(), rule != ""))
	return ((room_size - sz) / 2.0).floor()


## The line under a point of this node (-1 none).
func row_at(p: Vector2) -> int:
	var local := p - card_at()
	for i in rows.size():
		if Rect2(KitHotfix.row_rect(i)).grow(2.0).has_point(local):
			return i
	return -1


## The card becomes line `i`'s tag.
func to_tag(i: int) -> void:
	tag = true
	line = i
	queue_redraw()


## An input event while the card is up. True when it was the card's (everything but Esc).
func handle(event: InputEvent, at := Vector2.INF) -> bool:
	if tag:
		return false
	if event.is_action_pressed(&"pause"):
		return false   # the pause menu opens over it
	var key := event as InputEventKey
	if key != null:
		if not key.pressed:
			return true
		var kc := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		for i in rows.size():
			if kc == KEY_1 + i or kc == KEY_KP_1 + i:
				if not key.echo:
					picked.emit(i)
				return true
		if kc == KEY_UP or kc == KEY_W:
			sel = posmod(sel - 1, maxi(1, rows.size()))
			queue_redraw()
		elif kc == KEY_DOWN or kc == KEY_S:
			sel = posmod(sel + 1, maxi(1, rows.size()))
			queue_redraw()
		elif not key.echo and (kc == KEY_ENTER or kc == KEY_KP_ENTER or kc == KEY_SPACE or kc == KEY_E):
			picked.emit(sel)
		return true
	if event is InputEventMouse:
		var i := row_at(at) if at != Vector2.INF else -1
		if i >= 0 and i != sel:
			sel = i
			queue_redraw()
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and i >= 0:
			picked.emit(i)
		return true
	# A pad: up / down move the cursor, accept takes the line.
	if event.is_action_pressed(&"ui_up"):
		sel = posmod(sel - 1, maxi(1, rows.size()))
		queue_redraw()
	elif event.is_action_pressed(&"ui_down"):
		sel = posmod(sel + 1, maxi(1, rows.size()))
		queue_redraw()
	elif event.is_action_pressed(&"ui_accept"):
		picked.emit(sel)
	return true


func _process(_delta: float) -> void:
	if not tag and not SaveGame.reduce_flashing() and RunState.real_time() - _born < OPEN_S + 0.05:
		queue_redraw()


func _draw() -> void:
	if tag:
		if line < 0 or line >= rows.size():
			return
		var row: Dictionary = rows[line]
		var lt := KitArt.tex_of("hotfix_tag|%s|%s|%s|%s|%d|%d" % [ver, row["kind"], row["text"], row["cost"], int(row["lucky"]), left],
			func() -> KitBuf: return KitHotfix.tag(ver, row, left))
		draw_texture(lt, TAG_AT)
		return
	var u := 1.0
	if not SaveGame.reduce_flashing():
		u = clampf((RunState.real_time() - _born) / OPEN_S, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, room_size), KitArt.alpha(KitArt.ink(), 0.55 * u))
	var key := "hotfix|%s|%s|%d|%d|%s" % [ver, rule, rule_danger, sel, str(rows)]
	var tex := KitArt.tex_of(key, func() -> KitBuf: return KitHotfix.card(rows, ver, rule, rule_danger, sel))
	var at := card_at() + Vector2(0, roundf((1.0 - u) * -8.0))
	modulate.a = 1.0
	draw_texture(tex, at, Color(1, 1, 1, u))
