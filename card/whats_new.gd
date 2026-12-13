class_name WhatsNew
extends Node2D
## M118 (mockup v38c, owner 2026-12-13: WHAT'S NEW is "out of place" on the board; a digest, "easy
## to read text, icons"): a cream card over the title, once, the first time a returning player boots
## a new build (CardProfile.returning: the save's `last_build` differs; a brand-new save never sees
## it). A click on the build number on the title's screen opens it again. Five rows at most, each an
## icon (the game's own art), a headline of three words at most and one short line. Enter, Esc,
## Space or a click closes it. Drawn by KitBoard.news; no tween, no blink.

signal closed

## This build's rows: [icon, headline, line]. Icons: board, stages, sysop, shop, tab (KitBoard).
const ROWS: Array = [
	["board", "COMBO BOARD", "YOUR SECRET COMBOS, IN THE HUB"],
	["stages", "7 STAGES REBALANCED", "WAVES, SHOTS, BOSSES"],
	["sysop", "NEW TUTORIAL", "6 ROOMS AND A BOSS"],
	["shop", "SHOP ROOM", "SHOP + GOLD = A SLOT MACHINE"],
	["tab", "LINKS CHART", "PRESS TAB IN A RUN"],
]

var build := ""
var frame := Rect2()                 ## the art frame, this node's px (dimmed)
var done := false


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
	closed.emit()


func handle(event: InputEvent, _at := Vector2.INF) -> bool:
	if done:
		return false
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
	if frame.size != Vector2.ZERO:
		draw_rect(frame, KitArt.alpha(KitArt.ink(), 0.62))
	var b := build
	draw_texture(KitArt.tex_of("whats_new|" + b, func() -> KitBuf:
		return KitBoard.news(ROWS, b, PatchBoard.mods_of([{"mem": ["grapple", "crates", "shop", "gold"], "alt": ""}]))), Vector2.ZERO)
