class_name ParPop
extends Node2D
## M74f (owner 2026-12-03): the Timer's par beaten, a clear and satisfying beat that never stops
## anything. Over the player a "PAR!" stamp pops big and settles (1.0 and overclocked: "PAR x3"
## with the streak's multiplier), holds and fades (LIFE seconds); the bits it paid fly as small
## coins from it to the bits counter one after the other (FLY seconds each). The Timer's widget
## stamps at the same moment (its `stamp` flag). Under reduce_flashing: the stamp shows still
## and fades, no coins fly. Art px of the frame, real time. Presentation only: the bits were
## already added (CardGame.par_fx).

const LIFE := 1.1
const POP := 0.12            ## the stamp lands from twice its size in this long
const FLY := 0.45
const GAP := 0.04            ## between two coins
const COINS := 8             ## at most this many coins fly (a big pay sends 8)

var text := "PAR!"
var to := Vector2.ZERO       ## the bits counter, relative to this node
var coins := 0
var time_shift := 0          ## msec (tests)
var _t0 := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 9
	_t0 = Time.get_ticks_msec()


func since() -> float:
	return (Time.get_ticks_msec() + time_shift - _t0) / 1000.0


func end_time() -> float:
	if SaveGame.reduce_flashing():
		return LIFE
	return maxf(LIFE, 0.2 + mini(coins, COINS) * GAP + FLY)


## The stamp's scale now: twice its size, landing on 1 in POP seconds (1 under reduce_flashing).
func stamp_scale() -> float:
	if SaveGame.reduce_flashing():
		return 1.0
	return lerpf(2.0, 1.0, clampf(since() / POP, 0.0, 1.0))


## Coin `i`'s place now (relative), or INF while it waits or once it landed.
func coin_at(i: int) -> Vector2:
	var u := (since() - 0.2 - i * GAP) / FLY
	if u <= 0.0 or u >= 1.0 or SaveGame.reduce_flashing():
		return Vector2.INF
	var start := Vector2(0, -34)
	return start.lerp(to, u * u) + Vector2(0, -sin(u * PI) * 16.0)


func _process(_delta: float) -> void:
	if since() >= end_time():
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := since()
	var label := text
	var tex := KitArt.tex_of("parpop|" + label, func() -> KitBuf:
		var w := KitArt.text_width(label) + 8
		var g := KitBuf.new(w, 15)
		g.rect(0, 0, w, 15, KitArt.c("mint", 2)).rect(1, 1, w - 2, 1, KitArt.c("mint", 4)).rect(1, 13, w - 2, 1, KitArt.c("mint", 1))
		KitArt.text(g, label, 4, 3, Color.WHITE, false, null, KitArt.c("mint", 0))
		return g.outlined(KitArt.ink()))
	if t < LIFE:
		var sc := stamp_scale()
		var sz := (tex.get_size() * sc).round()
		var a := clampf((LIFE - t) / 0.3, 0.0, 1.0)
		var up := roundf(clampf((t - 0.5) / 0.6, 0.0, 1.0) * 6.0)
		draw_texture_rect(tex, Rect2(Vector2(-roundf(sz.x / 2.0), -34.0 - up - roundf(sz.y / 2.0)), sz), false, Color(1, 1, 1, a))
	var coin := KitArt.tex("bit", 0)
	for i in mini(coins, COINS):
		var p := coin_at(i)
		if p != Vector2.INF:
			draw_texture(coin, (p - coin.get_size() / 2.0).round())
