class_name KitBuf
extends RefCounted
## M71a: the art kit's pixel buffer (PLAN 0.16; the mockup kit's `Buf`, ported call for call).
## One cell is one art pixel. A thin wrapper over an RGBA8 Image, so tiles blit natively and a
## finished buffer becomes a texture without a copy. Presentation only: no RNG, no Tuning.

const CLEAR := Color(0, 0, 0, 0)

var w := 0
var h := 0
var img: Image


func _init(p_w: int, p_h: int) -> void:
	w = maxi(1, p_w)
	h = maxi(1, p_h)
	img = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)


func put(x: float, y: float, c: Color) -> KitBuf:
	var ix := floori(x)
	var iy := floori(y)
	if ix >= 0 and iy >= 0 and ix < w and iy < h:
		img.set_pixel(ix, iy, c)
	return self


## The pixel at a cell; CLEAR outside the buffer.
func at(x: int, y: int) -> Color:
	if x >= 0 and y >= 0 and x < w and y < h:
		return img.get_pixel(x, y)
	return CLEAR


func filled(x: int, y: int) -> bool:
	return at(x, y).a > 0.0


## An opaque (or clearing) rectangle, clipped.
func rect(x: float, y: float, rw: float, rh: float, c: Color) -> KitBuf:
	var r := Rect2i(floori(x), floori(y), int(rw), int(rh)).intersection(Rect2i(0, 0, w, h))
	if r.size.x > 0 and r.size.y > 0:
		img.fill_rect(r, c)
	return self


## A see-through rectangle laid over what is there (the kit's flat shadows).
func tint(x: float, y: float, rw: float, rh: float, c: Color) -> KitBuf:
	var r := Rect2i(floori(x), floori(y), int(rw), int(rh)).intersection(Rect2i(0, 0, w, h))
	for j in range(r.position.y, r.end.y):
		for i in range(r.position.x, r.end.x):
			img.set_pixel(i, j, img.get_pixel(i, j).blend(c))
	return self


func ell(cx: float, cy: float, rx: float, ry: float, c: Color) -> KitBuf:
	for y in range(floori(cy - ry) - 1, floori(cy + ry + 1) + 1):
		for x in range(floori(cx - rx) - 1, floori(cx + rx + 1) + 1):
			var nx := (x + 0.5 - cx) / rx
			var ny := (y + 0.5 - cy) / ry
			if nx * nx + ny * ny <= 1.0:
				put(x, y, c)
	return self


func disc(cx: float, cy: float, r: float, c: Color) -> KitBuf:
	return ell(cx, cy, r, r, c)


## The cabinet kit's disc (whole-pixel centre, odd width): its lamps and winches.
func disc_i(cx: int, cy: int, r: int, c: Color) -> KitBuf:
	for j in range(-r, r + 1):
		var hw := floori(sqrt((r + 0.5) * (r + 0.5) - j * j))
		rect(cx - hw, cy + j, hw * 2 + 1, 1, c)
	return self


## A shaded ball, light from the top-left; `ramp` is five colours, deepest first.
func ball(cx: float, cy: float, rx: float, ry: float, ramp: Array) -> KitBuf:
	for y in range(floori(cy - ry) - 1, floori(cy + ry + 1) + 1):
		for x in range(floori(cx - rx) - 1, floori(cx + rx + 1) + 1):
			var nx := (x + 0.5 - cx) / rx
			var ny := (y + 0.5 - cy) / ry
			var rr := nx * nx + ny * ny
			if rr > 1.0:
				continue
			var d := -(nx * 0.62 + ny * 0.72)
			var i := 4 if d > 0.6 else (3 if d > 0.22 else (2 if d > -0.4 else 1))
			if rr > 0.66 and d < -0.52:
				i = 0
			put(x, y, ramp[i])
	return self


## Every cell of a Bresenham line, in order.
static func points(x0: float, y0: float, x1: float, y1: float) -> Array[Vector2i]:
	var ax := roundi(x0)
	var ay := roundi(y0)
	var bx := roundi(x1)
	var by := roundi(y1)
	var out: Array[Vector2i] = []
	var dx := absi(bx - ax)
	var dy := -absi(by - ay)
	var sx := 1 if ax < bx else -1
	var sy := 1 if ay < by else -1
	var e := dx + dy
	for n in 2000:
		out.append(Vector2i(ax, ay))
		if ax == bx and ay == by:
			break
		var e2 := 2 * e
		if e2 >= dy:
			e += dy
			ax += sx
		if e2 <= dx:
			e += dx
			ay += sy
	return out


func line(x0: float, y0: float, x1: float, y1: float, c: Color) -> KitBuf:
	for p in points(x0, y0, x1, y1):
		put(p.x, p.y, c)
	return self


## Rows of letters through a letter -> Color map ('.' and ' ' are empty).
func grid(rows: Array, map: Dictionary, ox := 0, oy := 0) -> KitBuf:
	for j in rows.size():
		var row: String = rows[j]
		for i in row.length():
			var ch := row[i]
			if ch == "." or ch == " ":
				continue
			if map.has(ch):
				put(ox + i, oy + j, map[ch])
	return self


## Another buffer laid on top; its empty cells leave this one alone.
func blit(b: KitBuf, ox: int, oy: int) -> KitBuf:
	img.blend_rect(b.img, Rect2i(0, 0, b.w, b.h), Vector2i(ox, oy))
	return self


func copy() -> KitBuf:
	var o := KitBuf.new(w, h)
	o.img.copy_from(img)
	return o


func flip_x() -> KitBuf:
	var o := copy()
	o.img.flip_x()
	return o


## A quarter turn clockwise.
func rot90() -> KitBuf:
	var o := KitBuf.new(h, w)
	for j in h:
		for i in w:
			o.img.set_pixel(h - 1 - j, i, img.get_pixel(i, j))
	return o


## Every filled cell through `fn(color, x, y) -> Color`.
func mapped(fn: Callable) -> KitBuf:
	var o := KitBuf.new(w, h)
	for j in h:
		for i in w:
			var c := img.get_pixel(i, j)
			if c.a > 0.0:
				o.img.set_pixel(i, j, fn.call(c, i, j))
	return o


## The same shape with a 1 px outline on the four sides (the buffer grows by 2).
func outlined(col: Color) -> KitBuf:
	var o := KitBuf.new(w + 2, h + 2)
	for y in o.h:
		for x in o.w:
			var c := at(x - 1, y - 1)
			if c.a > 0.0:
				o.img.set_pixel(x, y, c)
			elif filled(x - 2, y - 1) or filled(x, y - 1) or filled(x - 1, y - 2) or filled(x - 1, y):
				o.img.set_pixel(x, y, col)
	return o


## The hit flash: every filled cell white.
func flashed() -> KitBuf:
	return mapped(func(_c: Color, _x: int, _y: int) -> Color: return Color.WHITE)


func texture() -> ImageTexture:
	return ImageTexture.create_from_image(img)


## Filled cells (tests: a sprite that drew nothing is a broken port).
func count() -> int:
	var n := 0
	for j in h:
		for i in w:
			if img.get_pixel(i, j).a > 0.0:
				n += 1
	return n
