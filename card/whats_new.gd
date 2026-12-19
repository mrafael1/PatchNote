class_name WhatsNew
extends Node2D
## M118 (mockup v38c, owner 2026-12-13: WHAT'S NEW is "out of place" on the board; a digest, "easy
## to read text, icons"): a cream card over the title, once, the first time a returning player boots
## a new build (CardProfile.returning: the save's `last_build` differs; a brand-new save never sees
## it). A click on the sticky note by the title's screen opens it again. Five rows at most, each an
## icon (the game's own art), a headline of three words at most and one short line. Enter, Esc,
## Space or a click closes it. Drawn by KitBoard.news.
## M118 (owner 2026-12-13: "when closed it goes to the sticky note on the side of the computer
## screen"; the note, not the build number, opens it): with `note` set (the title's sticky note, this
## node's px) the card grows out of the note when it opens and flies back into it, shrinking and
## tilting, when it closes; `closed` fires once it has landed (the host wiggles the note). Under
## reduce_flashing both are quicker and do not tilt. Without a note it opens and closes at once.

signal closed

## This build's rows: [icon, headline, line]. Icons: board, stages, sysop, shop, tab (KitBoard).
const ROWS: Array = [
	["workshop", "UPGRADES", "EARN BYTES, INSTALL PARTS IN THE HUB"],   # M126
	["board", "CODEX", "YOUR SECRET COMBOS, IN THE HUB"],
	["sysop", "NEW TUTORIAL", "6 ROOMS AND A BOSS"],
	["shop", "SHOP ROOM", "SHOP + GOLD = A SLOT MACHINE"],
	["tab", "LINKS CHART", "PRESS TAB IN A RUN"],
]

const OPEN_TIME := 0.3


## The rows as this device says them (a phone opens the LINKS chart from its pause menu).
static func rows() -> Array:
	var out: Array = []
	for r: Array in ROWS:
		out.append([r[0], r[1], Mobile.copy(String(r[2]), "IN THE PAUSE MENU") if String(r[0]) == "tab" else r[2]])
	return out
const CLOSE_TIME := 0.45

var build := ""
var frame := Rect2()                 ## the art frame, this node's px (dimmed)
var note := Rect2()                  ## the sticky note it lives in, this node's px (none: no flight)
var calm := false
var done := false                    ## closing (or closed): input is spent
var landed := false                  ## `closed` has fired
var open_t := 0.0                    ## seconds since it opened
var close_t := -1.0                  ## seconds since it started closing (-1: not)
var _from := 1.0                     ## how open it was when the close began


## The card's size in art px.
static func size() -> Vector2i:
	return Vector2i(KitBoard.NEWS_W + 4, 42 + mini(ROWS.size(), 5) * KitBoard.NEWS_ROW + 38 + 5)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS


func close() -> void:
	if done:
		return
	done = true
	if note.size == Vector2.ZERO:
		_land()
		return
	_from = openness()
	close_t = 0.0


func _land() -> void:
	if landed:
		return
	landed = true
	closed.emit()


## How open the card is: 1 at rest on the title, 0 folded into the note.
func openness() -> float:
	if note.size == Vector2.ZERO:
		return 0.0 if landed else 1.0
	if close_t >= 0.0:
		var u := clampf(close_t / (CLOSE_TIME * (0.45 if calm else 1.0)), 0.0, 1.0)
		return _from * (1.0 - u * u)   # it speeds up into the note
	var v := clampf(open_t / (OPEN_TIME * (0.5 if calm else 1.0)), 0.0, 1.0)
	return 1.0 - (1.0 - v) * (1.0 - v)


func _process(delta: float) -> void:
	if close_t >= 0.0:
		close_t += delta
		if openness() <= 0.0:
			_land()
	else:
		open_t += delta
	queue_redraw()


func handle(event: InputEvent, _at := Vector2.INF) -> bool:
	if landed:
		return false
	if done:
		return true   # flying back into the note: the title waits
	var key := event as InputEventKey
	if key != null:
		if key.pressed and not key.echo:
			var k := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
			if k in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE, KEY_SPACE, KEY_E]:
				close()
		return true
	var click := event as InputEventMouseButton
	if click != null and click.pressed:
		close()   # anywhere: the card is a note, not a menu
		return true
	if event is InputEventJoypadButton and event.is_pressed():
		close()
		return true
	return event is InputEventMouse


func _draw() -> void:
	if landed:
		return
	var q := openness()
	if frame.size != Vector2.ZERO:
		draw_rect(frame, KitArt.alpha(KitArt.ink(), 0.62 * q))
	var b := build
	var tex := KitArt.tex_of("whats_new|" + b, func() -> KitBuf:
		return KitBoard.news(rows(), b, PatchBoard.mods_of([{"mem": ["grapple", "crates", "shop", "gold"], "alt": ""}])))
	if q >= 1.0 or note.size == Vector2.ZERO:
		draw_texture(tex, Vector2.ZERO)
		return
	# Between the note and the title: the note's size at 0, the card's at 1, a tilt on the way.
	var full := Vector2(size())
	var s0 := note.size.x / full.x
	var s := lerpf(s0, 1.0, q)
	var c := note.get_center().lerp(full / 2.0, q)
	var rot := 0.0 if calm else sin(q * PI) * 0.12
	draw_set_transform(c, rot, Vector2(s, s))
	draw_texture(tex, -full / 2.0)
	draw_set_transform(Vector2.ZERO)
