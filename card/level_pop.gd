class_name LevelPop
extends Node2D
## M74 (the Level-up module): a level ranks a gun up at once, no panel: a small pop flies from
## the Level-up widget to that weapon's card on the tower (FLY seconds), then it is gone and the
## new rank cell flashes (Tower.rank_flash). Art px, real time. Not made under reduce_flashing.

const FLY := 0.3

var from := Vector2.ZERO
var to := Vector2.ZERO
var time_shift := 0   ## msec (tests)
var _t0 := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 9
	_t0 = Time.get_ticks_msec()


func since() -> float:
	return (Time.get_ticks_msec() + time_shift - _t0) / 1000.0


## Where the pop is now (its middle): an arc from the widget to the card.
func at() -> Vector2:
	var u := clampf(since() / FLY, 0.0, 1.0)
	return (from.lerp(to, u * u) + Vector2(sin(u * PI) * 10.0, 0)).round()


func _process(_delta: float) -> void:
	if since() >= FLY:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var tex := KitArt.tex_of("levelpop", func() -> KitBuf:
		var g := KitBuf.new(7, 7)
		var o := KitArt.ramp("orange")
		g.grid(["...W...", "..WXW..", ".WXXXW.", "WXXXXXW", "..WXW..", "..WXW..", "..WWW.."], {"X": o[3], "W": Color.WHITE})
		return g.outlined(KitArt.ink()))
	var p := at()
	draw_texture(tex, p - Vector2(4, 4))
	var u := clampf(since() / FLY, 0.0, 1.0)
	for s in range(1, 4):
		var back := (from.lerp(to, pow(maxf(0.0, u - s * 0.06), 2.0)) + Vector2(sin(maxf(0.0, u - s * 0.06) * PI) * 10.0, 0)).round()
		draw_rect(Rect2(back, Vector2(2, 2) if s < 3 else Vector2(1, 1)), KitArt.c("orange", 4 if s == 1 else 3))
