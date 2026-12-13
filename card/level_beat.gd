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
const FLY := 0.3             ## M117.6: seconds the parents take to fly into the result
const FLY_FROM := 30.0       ## M117.6: art px out from the result's icon they start

var game: CardGame
var max_rank := false        ## M74f: the gun reached rank 6 (its new mechanic): "MAX" in gold, a longer gold ring
var gun := ""                ## M74f (owner): the ranked gun's id: its card icon floats over the text
var heart := false           ## M77f (owner): a bonus max heart: a heart with an up arrow floats over the text
var word := ""               ## M77: a word instead of "LVL UP" ("FUSED", "EVOLVED"), in `word_ramp`
var word_ramp := "magenta"
## M117.6 (owner: "I wasn't sure all weapons were inside"): a fusion's or merge's guns. `fly`: the
## guns whose small drawings fly into the result's icon (FLY seconds); `inside`: every gun inside
## it, a row of small drawings under the word once they landed (what the result holds).
var fly: Array[String] = []
var inside: Array[String] = []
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
	return LIFE * (1.7 if not inside.is_empty() else (1.4 if max_rank else 1.0))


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
		var lift := _inside_h() + 1 if not inside.is_empty() else 0
		var gat := (at - Vector2(icon.get_width() / 2.0, tex.get_height() + icon.get_height() + lift)).round()
		# M117.6: while the parents fly in the result fades in; it is whole as they land.
		var grow := clampf(t / FLY, 0.4, 1.0) if not fly.is_empty() else 1.0
		draw_texture(icon, gat, Color(1, 1, 1, alpha() * grow))
		_draw_fly(t, gat + Vector2(icon.get_width(), icon.get_height()) / 2.0)
	_draw_inside(t, at - Vector2(0, tex.get_height() + 1))


## M117.6: each gun in `fly` slides from its side into the result's icon (middle `to`), fading as
## it lands. Motion, not a flash: it plays under reduce_flashing too.
func _draw_fly(t: float, to: Vector2) -> void:
	if t >= FLY or fly.is_empty():
		return
	var u := t / FLY
	var e := 1.0 - (1.0 - u) * (1.0 - u)
	for i in fly.size():
		var id := fly[i]
		var tex := KitArt.tex_of("beatmini|" + id, func() -> KitBuf: return KitGuns.floor_gun(id, KitArt.ink()))
		var side := -1.0 if fly.size() == 1 else lerpf(-1.0, 1.0, float(i) / (fly.size() - 1))
		var from := to + Vector2(side * FLY_FROM, 6.0 - absf(side) * 4.0)
		var p := from.lerp(to, e) - Vector2(tex.get_width(), tex.get_height()) / 2.0
		draw_texture(tex, p.round(), Color(1, 1, 1, clampf((1.0 - u) / 0.3, 0.0, 1.0)))


## M117.6: the row's height (art px): its tallest small drawing.
func _inside_h() -> int:
	var h := 0
	for id in inside:
		h = maxi(h, KitArt.tex_of("beatmini|" + id, func() -> KitBuf: return KitGuns.floor_gun(id, KitArt.ink())).get_height())
	return h


## M117.6: once they landed, every gun inside sits in a row between the result's icon and the word
## (the row's bottom centre at `at`), small drawings 3 px apart: what the result holds. Only the
## gun icon above it waits for the row's room (its place does not jump when the row shows).
func _draw_inside(t: float, at: Vector2) -> void:
	if inside.is_empty() or t < FLY * 0.8:
		return
	var texs: Array[Texture2D] = []
	var w := -3
	for id in inside:
		var tx := KitArt.tex_of("beatmini|" + id, func() -> KitBuf: return KitGuns.floor_gun(id, KitArt.ink()))
		texs.append(tx)
		w += tx.get_width() + 3
	var x := roundf(at.x - w / 2.0)
	for tx in texs:
		draw_texture(tx, Vector2(x, at.y - tx.get_height()), Color(1, 1, 1, alpha()))
		x += tx.get_width() + 3


## M77f: a small heart with an up arrow beside it (a bonus max heart), outlined in ink.
static func heart_up() -> KitBuf:
	var r := KitArt.ramp("red")
	var g := KitBuf.new(13, 7)
	g.grid([".hh.hh.", "hHHhhhh", "hHhhhhh", "hhhhhhh", ".hhhhh.", "..hhh..", "...h..."], {"H": r[4], "h": r[3]}, 0, 0)
	var a := KitArt.c("lime", 4)
	g.put(10, 0, a).rect(9, 1, 3, 1, a).rect(8, 2, 5, 1, a).rect(10, 3, 1, 4, a)
	return g.outlined(KitArt.ink())
