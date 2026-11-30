class_name AiPointer
extends Node2D
## M64.7 (PLAN v10.3 0.15.1 items 6 and 8): two small world marks on a live host. The AI's pointer at
## what the player left (the nearest gem, a crate in reach): an arrow over it for
## PathRunner.POINT_SECONDS of real time, drawn while the nudge's pause holds the game. And the merge's
## one floating word over the player ("GOLD", "PLATINUM"), 0.8 s, rising. Both run while the tree
## is paused; under reduce flashing nothing bobs, the word only fades.
## Presentation only: no RNG, no Tuning, no rules; colours through Palette.

const WORD_MS := 800
const RISE := 26.0

var _point_at := Vector2.INF
var _point_until := 0
var _word := ""
var _word_col := Color.WHITE
var _word_from := Vector2.ZERO
var _word_t0 := -100000
var _follow: Node2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 50


## The pointer at world position `at` for `seconds` of real time.
func point(at: Vector2, seconds: float) -> void:
	_point_at = at
	_point_until = Time.get_ticks_msec() + int(seconds * 1000.0)
	queue_redraw()


## The merge's word over `who` (it follows the body).
func word(text: String, col: Color, who: Node2D) -> void:
	_word = text
	_word_col = col
	_follow = who
	_word_from = who.global_position if is_instance_valid(who) else Vector2.ZERO
	_word_t0 = Time.get_ticks_msec()
	queue_redraw()


func pointing() -> bool:
	return _point_at != Vector2.INF and Time.get_ticks_msec() < _point_until


func word_live() -> bool:
	return _word != "" and Time.get_ticks_msec() - _word_t0 < WORD_MS


func _process(_delta: float) -> void:
	if pointing() or word_live():
		queue_redraw()
	elif _point_at != Vector2.INF or _word != "":
		_point_at = Vector2.INF
		_word = ""
		queue_redraw()


func _draw() -> void:
	var still := SaveGame.reduce_flashing()
	if pointing():
		var col := Palette.color(&"pointer")
		var bob := 0.0 if still else sin(Time.get_ticks_msec() / 110.0) * 5.0
		var tip := to_local(_point_at) + Vector2(0, -22 + bob)
		draw_arc(to_local(_point_at), 20.0, 0.0, TAU, 28, col, 2.5)
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-11, -15), tip + Vector2(11, -15)]), col)
		draw_rect(Rect2(tip + Vector2(-4, -31), Vector2(8, 17)), col)
	if word_live():
		var k := (Time.get_ticks_msec() - _word_t0) / float(WORD_MS)
		var base := _follow.global_position if is_instance_valid(_follow) else _word_from
		var at := to_local(base) + Vector2(0, -38 - (0.0 if still else RISE * k))
		var font := ThemeDB.fallback_font
		var size := 22
		var w := font.get_string_size(_word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var alpha := 1.0 - k * k
		draw_string_outline(font, at - Vector2(w * 0.5, 0), _word, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5,
				Color(Palette.color(&"outline"), alpha))
		draw_string(font, at - Vector2(w * 0.5, 0), _word, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(_word_col, alpha))
