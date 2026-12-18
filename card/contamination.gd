class_name Contamination
extends Node2D
## M148 (owner 2026-12-17, mockup v52 "living rooms"): THE BOOT SECTOR's rooms still to fight are
## contaminated: the glitch that spawns the bugs has leaked out of them. Corruption blooms at the foot
## of the walls (the top ones climb the wall's face) and in a few floor patches, ink cores with
## magenta dither and crawling edge pixels; 1 px veins creep from each bloom with a bright pulse
## running on them; spores drift up; now and then a strip of the north wall slips sideways; the
## room's status plate on the north wall blinks ERR. The deeper the room in the stage (its depth over
## the stage's deepest), the more blooms, the bigger.
## When the last bug dies (cleanse), a dithered ring in the stage's colour runs out from the last kill
## and eats the corruption pixel by pixel (it sparks white as it goes); the plate reads OK. Under
## reduce_flashing: no tears, no ring, no sparks, the plate does not blink, the corruption dissolves.
## A child of RoomView (art px, three world px each, its origin the room's top-left), over the floor
## marks and under the doors and every body. Presentation only: no RNG (KitArt.hash3 of the room's
## salt), no Tuning, no rules; the same room looks the same on every visit.

const PX := 3.0
const T := 16
const SPEED := 430.0        ## art px a second the cleanse ring runs
const DELAY := 0.18         ## s between the last kill and the ring
const PLAIN_TIME := 0.7     ## s the corruption takes to dissolve under reduce_flashing
const TEAR_EVERY := 5       ## a tear shows one time slice in this many
const PLATE_Y := 16         ## art px: the plate's top, under the HUD's top bar and over the wall's pipe
## The cleanse's ring and the plate's OK, in the stage's own current (M150: THE BOARD's gold power).
const RAMPS := {"boot": "mint", "": "gold", "heap": "cyan", "kernel": "violet", "raster": "orange", "network": "lime", "source": "gold", "sandbox": "gold", "cloud": "cyan", "psu": "gold", "bin": "lime"}
const BAYER: Array[float] = [0.03125, 0.53125, 0.15625, 0.65625, 0.78125, 0.28125, 0.90625, 0.40625,
	0.21875, 0.71875, 0.09375, 0.59375, 0.96875, 0.46875, 0.84375, 0.34375]
const GLYPHS := {"E": ["111", "100", "110", "100", "111"], "R": ["110", "101", "110", "101", "101"],
	"O": ["111", "101", "101", "101", "111"], "K": ["101", "101", "110", "101", "101"]}

var room: StageRoom
var biome := "boot"
var level := 0.0             ## 0..1: how deep the room is in its stage
var active := false          ## the room is contaminated (or being cleansed)
var cleansing := false
var plate_x := -1            ## the status plate's north-wall slot (-1: none)
var room_tex: Texture2D      ## the baked room (the tears copy strips of its north wall)
var cleansed := 0            ## cleanses started (tests)
var blooms := 0              ## blooms and patches the room holds (tests)
var _pts: Array = []         ## [x, y, colour, edge] every corruption pixel
var _veins: Array = []       ## [path: Array of Vector2i, offset]
var _motes: Array = []       ## [x, y, phase]
var _tears: Array = []       ## [y, h, x0, x1, shift]
var _static: Texture2D       ## the cores and the dither, baked (the edges, veins and spores are live)
var _t0 := 0.0               ## real s the cleanse began
var _from := Vector2.ZERO    ## art px it runs out from
var _reach := 0.0            ## art px to the farthest corruption pixel
var _plain := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS   # it redraws under a panel; RunState.real_time holds while a menu is open


## The room on screen: contaminated when `on` (a fight still to win), `p_level` its depth (0..1).
func show_room(r: StageRoom, on: bool, p_level: float, p_plate: int, p_tex: Texture2D, p_biome := "boot") -> void:
	room = r
	level = clampf(p_level, 0.0, 1.0)
	plate_x = p_plate
	room_tex = p_tex
	biome = p_biome
	active = on
	cleansing = false
	_pts.clear()
	_veins.clear()
	_motes.clear()
	_tears.clear()
	_static = null
	blooms = 0
	if on:
		_build()
	queue_redraw()


## Nothing shown (another stage's look, the room view hidden).
func clear() -> void:
	room = null
	active = false
	cleansing = false
	plate_x = -1
	queue_redraw()


## The last bug died at `at` (world px): the cleanse runs out from there. False when the room was not
## contaminated.
func cleanse(at: Vector2) -> bool:
	if not active or cleansing:
		return false
	cleansing = true
	cleansed += 1
	_plain = SaveGame.reduce_flashing()
	_t0 = _now()
	_from = (at / PX).round()
	_reach = 0.0
	for p: Array in _pts:
		_reach = maxf(_reach, _from.distance_to(Vector2(p[0], p[1])))
	for v: Array in _veins:
		for q: Vector2i in v[0]:
			_reach = maxf(_reach, _from.distance_to(Vector2(q)))
	if plate_x >= 0:
		_reach = maxf(_reach, _from.distance_to(_plate_mid()))
	queue_redraw()
	return true


## Corruption pixels the room holds (tests).
func pixel_count() -> int:
	return _pts.size()


## The plate reads OK (tests).
func plate_ok() -> bool:
	return not active or (cleansing and _gone(_plate_mid(), _now() - _t0))


func _process(_delta: float) -> void:
	if not active:
		return
	if cleansing:
		var t := _now() - _t0
		var end := DELAY + (PLAIN_TIME if _plain else _reach / SPEED + 0.25)
		if t > end:
			active = false
			cleansing = false
	queue_redraw()


## The run's real clock (frames, unscaled by slow motion; it holds while a menu is open).
func _now() -> float:
	return RunState.real_time()


func _plate_mid() -> Vector2:
	return Vector2(plate_x + 11, PLATE_Y + 4)


# --- building -------------------------------------------------------------------------------

func _h(x: int, y: int, s: int) -> float:
	return float(KitArt.hash3(x, y, s) % 10007) / 10007.0


## The art px a corruption pixel may take: the floor, the north wall's lower face, never a doorway.
func _allowed(x: int, y: int, gaps: Array) -> bool:
	var cols := StageRoom.cols
	var rows := StageRoom.rows
	if x < T or x >= (cols - 1) * T or y < 2 * T - 12 or y >= (rows - 1) * T:
		return false
	if y < 2 * T and (x < T + 4 or x >= (cols - 1) * T - 4):
		return false
	for g: Rect2i in gaps:
		if g.has_point(Vector2i(x, y)):
			return false
	return true


func _build() -> void:
	var cols := StageRoom.cols
	var rows := StageRoom.rows
	var salt := room.salt
	var gaps: Array = []
	for side: String in room.sides():
		var g := StageRoom.door_gap(side)
		gaps.append(Rect2i((g.position / PX).round(), (g.size / PX).round()).grow(3))
	var solid: Array = []   # the patches stay off the blocks and the props
	for b: Array in room.blocks:
		solid.append(Rect2i(int(b[0]) * T, int(b[1]) * T, int(b[2]) * T, int(b[3]) * T).grow(10))
	for q: Array in room.props:
		solid.append(Rect2i(int(q[1]), int(q[2]), 16, 17).grow(8))
	# The anchors: blooms at the walls' foot (normal into the room), then floor patches.
	var x0 := T
	var x1 := (cols - 1) * T
	var y0 := 2 * T
	var y1 := (rows - 1) * T
	var edges := 3 + roundi(3.0 * level)
	var patches := roundi(3.0 * level)
	var anchors: Array = []
	var tries := 0
	while anchors.size() < edges and tries < 40:
		var k := KitArt.hash3(salt, tries, 71)
		tries += 1
		var side := k % 4
		var u := float((k >> 3) % 1000) / 1000.0
		var a: Array
		match side:
			0:
				a = [roundi(lerpf(x0 + 20, x1 - 20, u)), y0, 0, 1]
			1:
				a = [roundi(lerpf(x0 + 20, x1 - 20, u)), y1 - 1, 0, -1]
			2:
				a = [x0, roundi(lerpf(y0 + 16, y1 - 16, u)), 1, 0]
			_:
				a = [x1 - 1, roundi(lerpf(y0 + 16, y1 - 16, u)), -1, 0]
		var ok := true
		for g: Rect2i in gaps:
			if g.grow(14).has_point(Vector2i(a[0], a[1])):
				ok = false
		for b: Array in anchors:
			if Vector2(a[0], a[1]).distance_to(Vector2(b[0], b[1])) < 40.0:
				ok = false
		if ok:
			anchors.append(a)
	tries = 0
	var placed := 0
	while placed < patches and tries < 30:
		var k := KitArt.hash3(salt, tries, 72)
		tries += 1
		var p := Vector2i(x0 + 30 + k % maxi(1, x1 - x0 - 60), y0 + 24 + (k >> 9) % maxi(1, y1 - y0 - 48))
		var ok := true
		for g: Rect2i in gaps:
			if g.grow(24).has_point(p):
				ok = false
		for s: Rect2i in solid:
			if s.has_point(p):
				ok = false
		for b: Array in anchors:
			if Vector2(p).distance_to(Vector2(b[0], b[1])) < 40.0:
				ok = false
		if ok:
			anchors.append([p.x, p.y, 0, 0])
			placed += 1
	blooms = anchors.size()
	var m := KitArt.ramp("magenta")
	var ink1 := KitArt.c("ink", 1)
	var seen := {}
	var buf := KitBuf.new(cols * T, rows * T)
	for bi in anchors.size():
		var a: Array = anchors[bi]
		var cx: int = a[0]
		var cy: int = a[1]
		var nx: int = a[2]
		var ny: int = a[3]
		var wall := nx != 0 or ny != 0
		var r := (9 + roundi(5.0 * level) if wall else 5 + roundi(2.0 * level)) + KitArt.hash3(salt, bi, 73) % (6 if wall else 3)
		for y in range(cy - r - 2, cy + r + 3):
			for x in range(cx - r - 2, cx + r + 3):
				if not _allowed(x, y, gaps):
					continue
				var key := x * 4096 + y
				if seen.has(key):
					continue
				var dx := (x - cx) / (0.85 if nx != 0 else 1.2)
				var dy := (y - cy) / (0.85 if ny != 0 else 1.2)
				var n := _h(x, y, salt + bi)
				var v := sqrt(dx * dx + dy * dy) / r + (n - 0.5) * 0.35 + (_h(x >> 2, y >> 2, salt) - 0.5) * 0.3
				var ck := (x + y) & 1
				var c: Variant = null
				var edge := false
				if v < 0.38:
					c = ink1 if ck else m[0]
				elif v < 0.62:
					c = m[0] if ck else m[1]
				elif v < 0.86:
					if n > 0.45:
						c = m[1] if ck else m[0]
				elif v < 1.05 and n > 0.82:
					c = m[2]
					edge = true
				if c == null:
					continue
				seen[key] = true
				_pts.append([x, y, c, edge])
				if not edge:
					buf.put(x, y, c)
		# The veins: pixel walks inward, 90-degree turns only.
		for vi in 3:
			var vx := cx
			var vy := cy
			var ddx := nx
			var ddy := ny
			if not wall:
				var d: Array = [[1, 0], [0, 1], [-1, 0], [0, -1]][KitArt.hash3(bi, vi + 2, salt) % 4]
				ddx = d[0]
				ddy = d[1]
			var side_steps := 0
			var path: Array = []
			var length := 16 + roundi(10.0 * level) + KitArt.hash3(bi, vi + 7, salt) % 20
			for i in length:
				var t := _h(bi * 31 + vi, i, salt)
				if side_steps == 0 and t < 0.18:
					side_steps = 2 + KitArt.hash3(bi, i, salt) % 3
				if side_steps > 0:
					vx += (1 if vi % 2 else -1) * absi(ddy)
					vy += (1 if vi % 2 else -1) * absi(ddx)
					side_steps -= 1
				else:
					vx += ddx
					vy += ddy
				if not _allowed(vx, vy, gaps) or vy < 2 * T:
					break
				path.append(Vector2i(vx, vy))
			if not path.is_empty():
				_veins.append([path, _h(bi, vi, salt) * 40.0])
		for k in 6:
			_motes.append([cx + roundi((_h(bi, k, salt + 3) - 0.5) * r * 1.6) + nx * 4, cy + ny * 4, _h(bi, k, salt + 9)])
	_static = buf.texture()
	# The north wall's tears: three strips of its lower face.
	var span := x1 - x0 - 40
	for i in 3:
		var tx := x0 + 10 + KitArt.hash3(salt, i, 74) % maxi(1, span - 90)
		_tears.append([2 * T - 14 + i * 4, 2 + i % 2, tx, tx + 60 + KitArt.hash3(salt, i, 75) % 40, 2 if i % 2 == 0 else -2])


# --- drawing --------------------------------------------------------------------------------

func _px(x: float, y: float, c: Color) -> void:
	draw_rect(Rect2(Vector2(x, y) * PX, Vector2(PX, PX)), c)


func _gone(p: Vector2, t: float) -> bool:
	if not cleansing:
		return false
	if _plain:
		return BAYER[(int(p.y) & 3) * 4 + (int(p.x) & 3)] < (t - DELAY) / PLAIN_TIME
	return _from.distance_to(p) < (t - DELAY) * SPEED


func _draw() -> void:
	if room == null:
		return
	var now := _now()
	var t := now - _t0
	var plain := SaveGame.reduce_flashing()
	var m := KitArt.ramp("magenta")
	if active:
		# The tears (in a fight only, never under reduce_flashing).
		if not cleansing and not plain and room_tex != null:
			for i in _tears.size():
				var q: Array = _tears[i]
				if int(now * 1.7 + i * 1.3) % TEAR_EVERY != 0:
					continue
				var y: int = q[0]
				var hh: int = q[1]
				var a: int = q[2]
				var b: int = q[3]
				var sh: int = q[4]
				draw_texture_rect_region(room_tex, Rect2(Vector2(a + sh, y) * PX, Vector2(b - a, hh) * PX), Rect2(a, y, b - a, hh))
				draw_rect(Rect2(Vector2(a + sh, y) * PX, Vector2(1, hh) * PX), m[2])
				draw_rect(Rect2(Vector2(b + sh - 1, y) * PX, Vector2(1, hh) * PX), KitArt.c("cyan", 3))
		if not cleansing:
			if _static != null:
				draw_texture_rect(_static, Rect2(Vector2.ZERO, _static.get_size() * PX), false)
			var slice := int(now * 4.0)
			for p: Array in _pts:
				if bool(p[3]) and _h(p[0], p[1], slice) >= 0.35:
					_px(p[0], p[1], p[2])
		else:
			for p: Array in _pts:
				if _gone(Vector2(p[0], p[1]), t):
					continue
				if bool(p[3]) and _h(p[0], p[1], int(now * 4.0)) < 0.35:
					continue
				_px(p[0], p[1], p[2])
		for v: Array in _veins:
			var path: Array = v[0]
			var head := fmod(now * 22.0 + float(v[1]), float(path.size() + 24))
			for i in path.size():
				var q: Vector2i = path[i]
				if _gone(Vector2(q), t):
					continue
				var d := head - i
				_px(q.x, q.y, m[4] if d >= 0.0 and d < 1.0 else (m[3] if d >= 0.0 and d < 3.0 else (m[0] if i % 4 == 3 else m[1])))
		for mo: Array in _motes:
			var ph := fmod(now * 0.45 + float(mo[2]), 1.0)
			var y := roundi(float(mo[1]) - ph * 16.0)
			var x: int = mo[0] + (1 if int(ph * 8.0 + float(mo[2]) * 5.0) % 3 == 0 else 0)
			if ph > 0.85 or (ph > 0.6 and int(now * 12.0) % 2 == 1) or _gone(Vector2(x, y), t):
				continue
			if x >= T and x < (StageRoom.cols - 1) * T and y >= 2 * T - 12 and y < (StageRoom.rows - 1) * T:
				_px(x, y, m[4] if ph < 0.3 else m[3])
		if cleansing and not plain:
			_draw_ring(t)
	_draw_plate(now, t, plain)


## The cleanse's front: a dithered ring in the stage's colour (bright edge, then a checker, then sparse
## dots), clipped to the room; the corruption it is passing sparks white.
func _draw_ring(t: float) -> void:
	var front := (t - DELAY) * SPEED
	if front <= 0.0:
		return
	var w := KitArt.ramp(String(RAMPS.get(biome, "mint")))
	var x0 := float(T)
	var x1 := float((StageRoom.cols - 1) * T)
	var y0 := float(2 * T - 12)
	var y1 := float((StageRoom.rows - 1) * T)
	for band: Array in [[0.0, w[4], 1], [2.0, w[3], 2], [5.0, w[2], 4]]:
		var rr: float = front - float(band[0])
		if rr <= 1.0:
			continue
		var n := int(TAU * rr)
		for i in range(0, n, int(band[2])):
			var a := float(i) / rr
			var x := roundf(_from.x + cos(a) * rr)
			var y := roundf(_from.y + sin(a) * rr)
			if x < x0 or x >= x1 or y < y0 or y >= y1:
				continue
			_px(x, y, band[1])
	for p: Array in _pts:
		var e := front - _from.distance_to(Vector2(p[0], p[1]))
		if e >= 0.0 and e < 4.0 and _h(p[0], p[1], 5) < 0.5:
			_px(p[0], p[1], KitArt.WHITE if e < 2.0 else w[3])


## The room's status plate on the north wall: ERR (blinking, magenta) while contaminated, OK (mint)
## once clean.
func _draw_plate(now: float, t: float, plain: bool) -> void:
	if plate_x < 0:
		return
	var x := plate_x + 3
	var y := PLATE_Y
	draw_rect(Rect2(Vector2(x, y) * PX, Vector2(17, 9) * PX), KitArt.ink())
	draw_rect(Rect2(Vector2(x + 1, y + 1) * PX, Vector2(15, 7) * PX), KitArt.c("ink", 1))
	var ok := not active or (cleansing and _gone(_plate_mid(), t))
	if ok:
		_text("OK", x + 5, y + 2, KitArt.c(String(RAMPS.get(biome, "mint")), 3))
	elif plain or int(now * 2.5) % 2 == 0:
		_text("ERR", x + 3, y + 2, KitArt.c("magenta", 3))


func _text(s: String, x: int, y: int, c: Color) -> void:
	for i in s.length():
		var rows: Array = GLYPHS[s[i]]
		for j in rows.size():
			var row: String = rows[j]
			for k in row.length():
				if row[k] == "1":
					_px(x + i * 4 + k, y + j, c)
