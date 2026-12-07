class_name ReelPop
extends Node2D
## M71c.1 (owner 2026-12-03): the Gold reel's result, shown in the room. Over a gold kill a
## small reel turns for SPIN seconds and stops on the result; the symbol then flies to where it
## applies (bits to the count, a heart to the hearts, a seven to the weapon card; a skull cracks
## and falls) with a small number ("+3"). A seven or a gem holds a moment longer, a size up.
## M74f: a seven's number ("+77", "+154" overclocked) is twice the size, gold, and stays
## SEVEN_LABEL times as long as the other numbers (it outlives the symbol's flight, then fades).
## Art px, in the art frame; real time; never blocks. Pure show: the reward was already given.

## M90 (Lucky Charm, owner 2026-12-07: "roll twice, keep best" must read at once): with `lost` set
## TWO reels turn side by side; both stop, then for LOCK seconds the roll thrown away (left) is
## struck out and dimmed while the kept one (right) wears a white rim; the kept symbol then holds
## and flies as before, from its own window.

const SPIN := 0.4
const LOCK := 0.3
const HOLD := 0.1
const HOLD_RARE := 0.22
const FLY := 0.3
const SEVEN_LABEL := 1.5
const TWIN_X := 8.0          ## the two windows' middles, left and right of `at`

var at := Vector2.ZERO       ## over the corpse
var to := Vector2.ZERO       ## where the symbol goes (unused for a skull)
var sym := 4                 ## KitCard.sym's index: 0 coin, 1 seven, 2 gem, 3 heart, 4 skull
var lost := -1               ## M90: the Lucky Charm's other roll, thrown away (-1: one reel)
var label := ""
var time_shift := 0          ## msec (tests)
var _t0 := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 9
	_t0 = Time.get_ticks_msec()


func rare() -> bool:
	return sym == 1 or sym == 2


func since() -> float:
	return (Time.get_ticks_msec() + time_shift - _t0) / 1000.0


func twin() -> bool:
	return lost >= 0


## When the result shows (the reels have stopped, and with two the lost one is struck out).
func reveal() -> float:
	return SPIN + (LOCK if twin() else 0.0)


func total() -> float:
	return reveal() + (HOLD_RARE if rare() else HOLD) + FLY


## When the node goes: the symbol's end, or later for a seven's number.
func end_time() -> float:
	return reveal() + (total() - reveal()) * (SEVEN_LABEL if sym == 1 and label != "" else 1.0)


## "spin", "lock" (two reels only), "hold", "fly", "" (over).
func phase() -> String:
	var t := since()
	if t < SPIN:
		return "spin"
	if t < reveal():
		return "lock"
	if t < total() - FLY:
		return "hold"
	return "fly" if t < total() else ""


## The kept reel's middle (the right window when two turn).
func kept_at() -> Vector2:
	return at + Vector2(TWIN_X if twin() else 0.0, -14)


## Where the symbol is drawn now (its middle).
func sym_at() -> Vector2:
	var u := clampf((since() - (total() - FLY)) / FLY, 0.0, 1.0)
	if u <= 0.0:
		return kept_at()
	if sym == 4:
		return kept_at() + Vector2(0, roundf(u * u * 16.0))
	return kept_at().lerp(to, u * u).round()


func _process(_delta: float) -> void:
	if since() >= end_time():
		queue_free()
	queue_redraw()


func _sym_tex(k: int, s: int, cracked := false) -> Texture2D:
	return KitArt.tex_of("reelsym|%d|%d|%d" % [k, s, int(cracked)], func() -> KitBuf:
		var g := KitBuf.new(9 * s, 9 * s)
		KitCard.sym(g, k, 0, 0, s)
		if cracked:
			for p: Vector2i in [Vector2i(4, 0), Vector2i(4, 1), Vector2i(3, 2), Vector2i(4, 3), Vector2i(5, 4), Vector2i(4, 5), Vector2i(4, 6), Vector2i(3, 7), Vector2i(4, 8)]:
				g.rect(p.x * s, p.y * s, s, s, KitBuf.CLEAR)
		return g.outlined(KitArt.ink()))


func _draw() -> void:
	var ph := phase()
	var t := since()
	if ph == "":
		if sym == 1 and t < end_time():
			_draw_label(t)
		return
	var plain := SaveGame.reduce_flashing()
	if ph == "spin" or ph == "lock":
		# The little reel: a window, its symbols changing. M90: two of them with the Lucky Charm.
		var turning := ph == "spin" and not plain
		_window(kept_at(), posmod(sym + 4 - int(t / SPIN * 8.0) % 5, 5) if turning else sym, ph == "lock", false)
		if twin():
			var struck := ph == "lock" and t >= SPIN + LOCK * 0.35
			_window(at + Vector2(-TWIN_X, -14), posmod(lost + 2 - int(t / SPIN * 8.0) % 5, 5) if turning else lost, false, struck)
		return
	var big := 2 if rare() and ph == "hold" and not plain else 1
	var u := clampf((t - (total() - FLY)) / FLY, 0.0, 1.0)
	var tex2 := _sym_tex(sym, big, sym == 4 and ph == "fly")
	draw_texture(tex2, sym_at() - (tex2.get_size() / 2.0).floor(), Color(1, 1, 1, 1.0 - u if sym == 4 else 1.0))
	_draw_label(t)


## One reel window (14 x 14) at `c` showing symbol `k`. `kept`: a white rim (the roll that stays);
## `struck`: dimmed under a red stroke (the roll thrown away).
func _window(c: Vector2, k: int, kept: bool, struck: bool) -> void:
	draw_rect(Rect2(c - Vector2(7, 7), Vector2(14, 14)), Color.WHITE if kept else KitArt.ink())
	draw_rect(Rect2(c - Vector2(6, 6), Vector2(12, 12)), KitArt.c("bone", 2 if struck else 4))
	var tex := _sym_tex(k, 1)
	draw_texture(tex, c - (tex.get_size() / 2.0).floor(), Color(1, 1, 1, 0.45 if struck else 1.0))
	if struck:
		for i in 12:
			draw_rect(Rect2(c + Vector2(-6 + i, 5 - i), Vector2(1, 1)), KitArt.c("red", 3))
		return
	draw_rect(Rect2(c - Vector2(7, 1), Vector2(2, 2)), KitArt.c("red", 3))
	draw_rect(Rect2(c + Vector2(5, -1), Vector2(2, 2)), KitArt.c("red", 3))


func _draw_label(t: float) -> void:
	if label == "" or t < reveal():
		return
	var up := roundf(clampf((t - reveal()) / 0.3, 0.0, 1.0) * 6.0)
	if sym == 1:
		# M74f: the seven's number: twice the size, gold on an orange shadow, and it lasts.
		var txt := label
		var big := KitArt.tex_of("reelseven|" + txt, func() -> KitBuf:
			return KitArt.text_buf(txt, KitArt.c("gold", 4), false, null, KitArt.c("orange", 1)).outlined(KitArt.ink()))
		var sz := big.get_size() * 2.0
		var a := clampf((end_time() - t) / 0.3, 0.0, 1.0)
		draw_texture_rect(big, Rect2(kept_at() + Vector2(-roundf(sz.x / 2.0), -24.0 - up - roundf(sz.y / 2.0)), sz), false, Color(1, 1, 1, a))
		return
	var lt := KitArt.tex_of("reellabel|" + label, func() -> KitBuf:
		return KitArt.text_buf(label, KitArt.c("gold", 4), false, null, KitArt.ink()))
	draw_texture(lt, kept_at() + Vector2(-roundf(lt.get_width() / 2.0), -16.0 - up))
