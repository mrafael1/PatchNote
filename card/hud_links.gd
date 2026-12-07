class_name HudLinks
extends Node2D
## M94 (owner 2026-12-07): the hardware that joins the top-left HUD's boards (the art frame's px;
## this node sits at its origin, the game writes the three places every frame):
## - a USB lead from a recessed port on the module rack's wall into the status bar's left edge: a
##   metal plug with gold contacts and a small LED. A heart lost: a spark at the plug and the LED
##   flickers red. A pickup: a bright pulse runs down the lead into the bar;
## - two jumper cables sagging between the status bar and the buff bar (a dark power cable, a
##   cyan data cable, gold terminals at both ends). They bob 1 px now and then. A buff docking:
##   a pulse in the buff's colour crosses both cables.
## Real time, no RNG. reduce_flashing: no spark, no flicker (a steady red LED), no pulse, no bob.

const GAP := 11              ## art px between the status bar and the buff bar (the cables' span)
const SPARK_MS := 180
const LED_MS := 320
const SURGE_MS := 150
const DATA_MS := 200
const PLUG := Vector2i(8, 10)
const PORT := Vector2i(5, 12)

var wall_x := 102            ## the rack's right edge (the port sits in its brass trim)
var status := Rect2()        ## the status bar on the frame
var bar := Rect2()           ## the buff bar on the frame
var sparks := 0
var surges := 0
var datas := 0
var _spark_at := -100000
var _surge_at := -100000
var _data_at := -100000
var _data_col := Color.WHITE


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS


## A heart was lost: the plug sparks, its LED goes red.
func spark() -> void:
	sparks += 1
	_spark_at = Time.get_ticks_msec()


## Something was picked up: a pulse runs down the lead into the bar.
func surge() -> void:
	surges += 1
	_surge_at = Time.get_ticks_msec()


## A buff docked: a pulse in `col` crosses the jumper cables.
func data(col: Color) -> void:
	datas += 1
	_data_at = Time.get_ticks_msec()
	_data_col = col


func _process(_delta: float) -> void:
	queue_redraw()


## The lead's row (the plug's middle), and where the plug starts.
func lead_y() -> int:
	return int(status.position.y) + 10


func plug_x() -> int:
	return int(status.position.x) - PLUG.x + 2


## A cable's sag now, art px: `base`, one more on its slow beat (`period` msec, `shift` apart).
static func sag(base: int, now: int, period: int, shift: int, calm: bool) -> int:
	return base if calm else base + ((now + shift) / period) % 2


## A jumper's pixels from x0 to x1 (inclusive) hanging from row y with `depth` px of sag.
static func cable(x0: int, x1: int, y: int, depth: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var span := maxi(1, x1 - x0)
	for x in range(x0, x1 + 1):
		var t := float(x - x0) / span
		out.append(Vector2i(x, y + roundi(depth * 4.0 * t * (1.0 - t))))
	return out


func _draw() -> void:
	if status.size == Vector2.ZERO:
		return
	var now := Time.get_ticks_msec()
	var calm := SaveGame.reduce_flashing()
	_draw_usb(now, calm)
	if bar.size != Vector2.ZERO:
		_draw_jumpers(now, calm)


func _draw_usb(now: int, calm: bool) -> void:
	var y := lead_y()
	var px := plug_x()
	var grey := KitArt.ramp("grey")
	var k := KitArt.ink()
	# The port, recessed in the rack's wall.
	draw_texture(KitArt.tex_of("usb_port", func() -> KitBuf: return KitRoute.usb_port()), Vector2(wall_x - PORT.x + 1, y - PORT.y / 2))
	# The lead: ink, a grey core, a lit top row.
	var x0 := wall_x + 1
	if px > x0:
		draw_rect(Rect2(x0, y - 2, px - x0, 4), k)
		draw_rect(Rect2(x0, y - 1, px - x0, 2), grey[1])
		draw_rect(Rect2(x0, y - 1, px - x0, 1), grey[2])
		var st := now - _surge_at
		if not calm and st >= 0 and st < SURGE_MS:
			var sx := x0 + int(float(st) / SURGE_MS * (px - x0))
			draw_rect(Rect2(sx, y - 1, mini(4, px - sx), 2), Color.WHITE)
	# The plug, its LED: mint; red after a hit (flickering), white as a surge arrives.
	var hot := now - _spark_at < LED_MS
	var led := 1 if hot and (calm or ((now - _spark_at) / 50) % 2 == 0) else 0
	var lit := not calm and now - _surge_at >= SURGE_MS - 40 and now - _surge_at < SURGE_MS + 80
	draw_texture(KitArt.tex_of("usb_plug|%d|%d" % [led if hot else 2, int(lit)], func() -> KitBuf:
		return KitRoute.usb_plug(led if hot else 2, lit)), Vector2(px, y - PLUG.y / 2))
	var sp := now - _spark_at
	if not calm and sp >= 0 and sp < SPARK_MS:
		draw_texture(KitArt.tex("fx_spark", mini(2, sp / 60)), Vector2(px - 2, y - 4))


func _draw_jumpers(now: int, calm: bool) -> void:
	var x0 := int(status.end.x) - 1
	var x1 := int(bar.position.x)
	var top := int(status.position.y)
	var gd := KitArt.ramp("gold")
	var dt := now - _data_at
	var pulse := -1.0 if calm or dt < 0 or dt >= DATA_MS else float(dt) / DATA_MS
	# [row, sag, colour, period, shift]: the power cable, then the data cable.
	var rows := [[top + 5, sag(3, now, 1100, 0, calm), KitArt.c("ink", 4)], [top + 11, sag(2, now, 1300, 500, calm), KitArt.c("cyan", 2)]]
	for r: Array in rows:
		var pts := cable(x0, x1, int(r[0]), int(r[1]))
		for p in pts:
			draw_rect(Rect2(p.x, p.y + 1, 1, 1), KitArt.ink())
		for i in pts.size():
			var p := pts[i]
			var hot := pulse >= 0.0 and absi(i - int(pulse * (pts.size() - 1))) <= 1
			draw_rect(Rect2(p.x, p.y, 1, 1), _data_col if hot else (r[2] as Color))
		# The terminals: gold, on each housing's edge.
		for tx: int in [x0 - 1, x1 - 1]:
			draw_rect(Rect2(tx, int(r[0]) - 1, 3, 3), KitArt.ink())
			draw_rect(Rect2(tx, int(r[0]) - 1, 2, 2), gd[3])
			draw_rect(Rect2(tx, int(r[0]) - 1, 1, 1), gd[4])
		if pulse > 0.75:
			draw_rect(Rect2(x1 - 1, int(r[0]) - 1, 2, 2), _data_col)
