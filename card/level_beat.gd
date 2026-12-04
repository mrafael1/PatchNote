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
var max_rank := false        ## M74f: the gun reached rank 6 (its new mechanic): "MAX" in gold, a longer gold ring
var gun := ""                ## M74f (owner): the ranked gun's id: its card icon floats over the text
var heart := false           ## M77f (owner): a bonus max heart: a heart with an up arrow floats over the text
var word := ""               ## M77: a word instead of "LVL UP" ("FUSED", "EVOLVED"), in `word_ramp`
var word_ramp := "magenta"
var time_shift := 0          ## msec (tests)
var plain := false
var delay := 0.0             ## M77b: seconds it waits, hidden, for the beat before it (CardGame.level_beat)
var _t0 := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 9
	_t0 = Time.get_ticks_msec()
	plain = SaveGame.reduce_flashing()
	_follow()


func since() -> float:
	return (Time.get_ticks_msec() + time_shift - _t0) / 1000.0 - delay


## M77b: seconds until this beat's text starts to fade (a beat after it starts then).
func left_to_fade() -> float:
	return maxf(0.0, life() - 0.3 - since())


## The text's offset over the player's middle now (art px; its bottom centre).
func text_at() -> Vector2:
	var u := clampf(since() / life(), 0.0, 1.0)
	var pop := 3.0 if since() < 0.06 else 0.0
	return Vector2(0, -HEAD - RISE * (1.0 - (1.0 - u) * (1.0 - u)) + pop).round()


## The text's alpha now: whole, then it fades over the last 0.3 s.
func alpha() -> float:
	return clampf((life() - since()) / 0.3, 0.0, 1.0)


func ring_shown() -> bool:
	return not plain and since() >= 0.0 and since() < RING


func sparks_shown() -> bool:
	return not plain and since() >= 0.0 and since() < SPARKS + 0.25


func _follow() -> void:
	if game != null:
		position = game.player_art()


## Its life (the MAX one holds a little longer).
func life() -> float:
	return LIFE * (1.4 if max_rank else 1.0)


func _process(_delta: float) -> void:
	if since() >= life():
		queue_free()
		return
	_follow()
	queue_redraw()


## M77: a word beat's text ("FUSED", "EVOLVED") in ramp `wr`.
## M77b: drawn as "LVL UP" is (the light tone on the ramp's dark shadow, outlined), so the
## siblings read as one family (it was a pale word on a flat ink shadow).
static func word_buf(wd: String, wr: String) -> KitBuf:
	return KitArt.text_buf(wd, KitArt.c(wr, 4), false, null, KitArt.c(wr, 1)).outlined(KitArt.ink())


func _draw() -> void:
	var t := since()
	if t < 0.0:
		return   # M77b: waiting for the beat before it
	# M77b: a word beat (FUSED, EVOLVED) rings and sparkles in its own colour; gold stays the level's.
	var gd := KitArt.ramp("gold") if word == "" else KitArt.ramp(word_ramp)
	var o := KitArt.ramp("orange") if word == "" else KitArt.ramp(word_ramp)
	if ring_shown():
		# A ring rising from the feet up the body, opening as it goes (wider than the dash ring).
		var u := t / RING
		var rx := 9.0 + u * 7.0
		var ry := rx * 0.35
		var cy := 7.0 - u * 24.0
		var n := 28
		for i in n:
			var a := i * TAU / n
			var col: Color = Color.WHITE if u < 0.25 else (gd[4] if i % 2 == 0 else (o[3] if u > 0.6 and not max_rank else gd[3]))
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
	var tex := KitArt.tex_of("lvlmax", func() -> KitBuf: return KitMods.lvl_max_text()) if max_rank 			else KitArt.tex_of("lvlup", func() -> KitBuf: return KitMods.lvl_up_text())
	if word != "":
		var wd := word
		var wr := word_ramp
		tex = KitArt.tex_of("beatword|%s|%s" % [wd, wr], func() -> KitBuf: return word_buf(wd, wr))
	var at := text_at()
	var top := (at - Vector2(tex.get_width() / 2.0, tex.get_height())).round()
	draw_texture(tex, top, Color(1, 1, 1, alpha()))
	if heart:
		var hi := KitArt.tex_of("lvlheart", func() -> KitBuf: return LevelBeat.heart_up())
		draw_texture(hi, (at - Vector2(hi.get_width() / 2.0, tex.get_height() + hi.get_height())).round(), Color(1, 1, 1, alpha()))
	if gun != "":
		var id := gun
		var icon := KitArt.tex_of("lvlgun|" + id, func() -> KitBuf: return KitGuns.big(id).outlined(KitArt.ink()))
		draw_texture(icon, (at - Vector2(icon.get_width() / 2.0, tex.get_height() + icon.get_height())).round(), Color(1, 1, 1, alpha()))


## M77f: a small heart with an up arrow beside it (a bonus max heart), outlined in ink.
static func heart_up() -> KitBuf:
	var r := KitArt.ramp("red")
	var g := KitBuf.new(13, 7)
	g.grid([".hh.hh.", "hHHhhhh", "hHhhhhh", "hhhhhhh", ".hhhhh.", "..hhh..", "...h..."], {"H": r[4], "h": r[3]}, 0, 0)
	var a := KitArt.c("lime", 4)
	g.put(10, 0, a).rect(9, 1, 3, 1, a).rect(8, 2, 5, 1, a).rect(10, 3, 1, 4, a)
	return g.outlined(KitArt.ink())
