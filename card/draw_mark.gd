class_name DrawMark
extends Node2D
## M77e (owner playtest 2026-12-04): Quick-draw fired a draw shot: a small "x2" (the draw shot's
## damage) floats over the player, filled with the CONTROL colour like a fluid that drains from
## the top down over `life` seconds (overclocked: the rush's length), then it goes. Art px of the
## frame, real time, never blocks; it follows the player. The drain is not a flash, so it plays
## under reduce_flashing too (only the pop-in is skipped). Presentation only: the game makes one
## (CardGame.draw_mark).

const POP := 0.08            ## seconds of the pop-in (1 px higher)
const ABOVE := 30.0          ## art px over the player's middle

var game: CardGame
var text := "X2"
var life := 1.0
var time_shift := 0          ## msec (tests)
## M90: when set, the level comes from it (1..0: Quick-draw's boost, which runs on the player's
## time and can be filled back up) and the mark goes when it reaches 0; `life` is then unused.
var meter := Callable()
var _t0 := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 9
	_t0 = Time.get_ticks_msec()
	_follow()


func since() -> float:
	return (Time.get_ticks_msec() + time_shift - _t0) / 1000.0


## 1..0: how full the mark is now.
func level() -> float:
	if meter.is_valid():
		return clampf(float(meter.call()), 0.0, 1.0)
	return clampf(1.0 - since() / maxf(life, 0.05), 0.0, 1.0)


## "X2" for a x2.0 draw shot, "X3.5" for x3.5.
static func label(mult: float) -> String:
	return "X%s" % (str(int(mult)) if is_equal_approx(mult, roundf(mult)) else str(snappedf(mult, 0.1)))


func _follow() -> void:
	if game != null and is_instance_valid(game.player):
		position = Vector2(game.room_at) + (game.player.global_position / CardGame.WORLD_PX).round()


func _process(_delta: float) -> void:
	if (level() <= 0.0) if meter.is_valid() else (since() >= life):
		queue_free()
		return
	_follow()
	queue_redraw()


func _tex(full: bool) -> Texture2D:
	return KitArt.tex_of("drawmark|%s|%d" % [text, int(full)], func() -> KitBuf:
		var ramp := KitCard.tag_ramp("CONTROL")
		var g := KitBuf.new(KitArt.text_width(text, true) + 2, 12)
		KitArt.text(g, text, 1, 1, ramp[3] if full else ramp[0], true, ramp[4] if full else ramp[1])
		return g.outlined(KitArt.ink()))


func _draw() -> void:
	var empty := _tex(false)
	var full := _tex(true)
	var sz := empty.get_size()
	var lift := 1.0 if since() < POP and not SaveGame.reduce_flashing() else 0.0
	var at := Vector2(-roundf(sz.x / 2.0), -ABOVE - sz.y - lift)
	draw_texture(empty, at)
	# The fluid: the full drawing from the surface down; the surface sinks as the level drops.
	var h := roundf(sz.y * level())
	if h <= 0.0:
		return
	var top := sz.y - h
	draw_texture_rect_region(full, Rect2(at + Vector2(0, top), Vector2(sz.x, h)), Rect2(0, top, sz.x, h))
