class_name LevelBeat
extends Node2D
## M74e (owner playtest 2026-12-03: "the level-up freezes the screen and I don't see any LVL UP"):
## a short beat on the player when Level-up gives a level, and nothing stops. A small pixel
## "LVL UP" pops over the head and floats up, fading (LIFE seconds); a ring rises from the feet
## and a column of sparkles climbs the body (RING / SPARKS seconds). It follows the player.
## Under reduce_flashing: the text only (no ring, no sparkles). Art px of the frame, real time.
## Presentation only: the game makes one per level (CardGame.level_beat).

const LIFE := 0.8
const RING := 0.35
const SPARKS := 0.5
const HEAD := 19.0           ## art px from the player's middle up to the text's foot (over the rounds row)
const RISE := 10.0           ## art px it floats up over its life
const XS: Array[int] = [-6, 5, -3, 7, -7, 3]

var game: CardGame
var time_shift := 0          ## msec (tests)
var plain := false
var _t0 := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 9
	_t0 = Time.get_ticks_msec()
	plain = SaveGame.reduce_flashing()
	_follow()


func since() -> float:
	return (Time.get_ticks_msec() + time_shift - _t0) / 1000.0


## The text's offset over the player's middle now (art px; its bottom centre).
func text_at() -> Vector2:
	var u := clampf(since() / LIFE, 0.0, 1.0)
	var pop := 3.0 if since() < 0.06 else 0.0
	return Vector2(0, -HEAD - RISE * (1.0 - (1.0 - u) * (1.0 - u)) + pop).round()


## The text's alpha now: whole, then it fades over the last 0.3 s.
func alpha() -> float:
	return clampf((LIFE - since()) / 0.3, 0.0, 1.0)


func ring_shown() -> bool:
	return not plain and since() < RING


func sparks_shown() -> bool:
	return not plain and since() < SPARKS + 0.25


func _follow() -> void:
	if game != null:
		position = game.player_art()


func _process(_delta: float) -> void:
	if since() >= LIFE:
		queue_free()
		return
	_follow()
	queue_redraw()


func _draw() -> void:
	var t := since()
	var gd := KitArt.ramp("gold")
	var o := KitArt.ramp("orange")
	if ring_shown():
		# A ring rising from the feet up the body, opening as it goes (wider than the dash ring).
		var u := t / RING
		var rx := 9.0 + u * 7.0
		var ry := rx * 0.35
		var cy := 7.0 - u * 24.0
		var n := 28
		for i in n:
			var a := i * TAU / n
			var col: Color = Color.WHITE if u < 0.25 else (gd[4] if i % 2 == 0 else (o[3] if u > 0.6 else gd[3]))
			draw_rect(Rect2(Vector2(cos(a) * rx, cy + sin(a) * ry).round(), Vector2(1, 1)), col)
	if sparks_shown():
		# Sparkles climbing the body, one after the other.
		for i in XS.size():
			var v := (t - i * 0.05) / SPARKS
			if v <= 0.0 or v >= 1.0:
				continue
			var p := Vector2(XS[i], lerpf(6.0, -24.0, v)).round()
			if v < 0.5:
				draw_rect(Rect2(p + Vector2(-1, 0), Vector2(3, 1)), Color.WHITE)
				draw_rect(Rect2(p + Vector2(0, -1), Vector2(1, 3)), Color.WHITE)
			else:
				draw_rect(Rect2(p, Vector2(1, 1)), gd[4] if i % 2 == 0 else o[3])
	var tex := KitArt.tex_of("lvlup", func() -> KitBuf: return KitMods.lvl_up_text())
	var at := text_at()
	draw_texture(tex, (at - Vector2(tex.get_width() / 2.0, tex.get_height())).round(), Color(1, 1, 1, alpha()))
