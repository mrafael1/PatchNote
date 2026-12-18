class_name PropDebris
extends Node2D
## M148 (owner 2026-12-17, mockup v52): a broken floor prop bursts: its own pixels, in 2x2 chunks,
## fly out and up from its foot, bounce once on the floor and settle; most blink out, a few stay until
## the burst ends (the scraps that last are FloorMarks' SCRAP, drawn by the game at the break). A dust
## ring puffs out at its foot. Presentation only: no RNG (KitArt.hash3 of the chunk), game time (slow
## motion slows it). Art px, three world px each; added to the world under the bodies.

const PX := 3.0
const GRAVITY := 300.0       ## art px/s^2 on a chunk's height
const LIFE := 1.4            ## s the burst lasts
const BLINK_AT := 0.9        ## s a chunk that does not stay starts to blink
const DUST_TIME := 0.35

var _chunks: Array = []      ## {px: [[dx, dy, colour]], x, y, z, vx, vy, vz, keep}
var _age := 0.0
var _foot := Vector2.ZERO    ## art px, the prop's foot middle (the dust's centre)


## `biome`, `kind` and `wing` the prop's (KitLive.prop_buf: M150, every stage's look), `at` its
## sprite's top-left in world px.
func setup(biome: String, kind: String, wing: String, at: Vector2) -> void:
	position = at
	z_index = -5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var img := KitLive.prop_buf(biome, kind, wing).img
	var w := img.get_width()
	var h := img.get_height()
	var bottom := 0
	var cells := {}
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if c.a < 0.9:
				continue   # the shadow stays behind
			bottom = maxi(bottom, y)
			var key := Vector2i(x >> 1, y >> 1)
			if not cells.has(key):
				cells[key] = []
			(cells[key] as Array).append([x & 1, y & 1, c])
	_foot = Vector2(w / 2.0, bottom)
	var i := 0
	for key: Vector2i in cells:
		var x := float(key.x * 2)
		var y := float(key.y * 2)
		var hh := KitArt.hash3(key.x, key.y, 151)
		var ang := atan2(y - (_foot.y - 3.0), x - _foot.x) + (float(hh % 100) / 100.0 - 0.5)
		var sp := 18.0 + float((hh >> 7) % 30)
		_chunks.append({"px": cells[key], "x": x, "y": _foot.y, "z": _foot.y - y,
			"vx": cos(ang) * sp, "vy": absf(sin(ang)) * sp * 0.35 + 2.0, "vz": 40.0 + float((hh >> 13) % 50),
			"keep": (hh >> 20) % 100 < 22})
		i += 1


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFE:
		queue_free()
		return
	for c: Dictionary in _chunks:
		if float(c["vz"]) == 0.0 and float(c["z"]) == 0.0:
			continue
		c["vz"] = float(c["vz"]) - GRAVITY * delta
		c["z"] = float(c["z"]) + float(c["vz"]) * delta
		c["x"] = float(c["x"]) + float(c["vx"]) * delta
		c["y"] = float(c["y"]) + float(c["vy"]) * delta
		if float(c["z"]) <= 0.0:
			c["z"] = 0.0
			c["vz"] = -float(c["vz"]) * 0.35
			c["vx"] = float(c["vx"]) * 0.6
			c["vy"] = float(c["vy"]) * 0.6
			if absf(float(c["vz"])) < 12.0:
				c["vz"] = 0.0
				c["vx"] = 0.0
				c["vy"] = 0.0
	queue_redraw()


func _draw() -> void:
	var blink := int(_age * 14.0) % 2 == 1
	for c: Dictionary in _chunks:
		if _age > BLINK_AT and not bool(c["keep"]) and blink:
			continue
		var bx := roundf(float(c["x"]))
		var by := roundf(float(c["y"]) - float(c["z"]))
		for p: Array in c["px"]:
			draw_rect(Rect2(Vector2(bx + int(p[0]), by + int(p[1])) * PX, Vector2(PX, PX)), p[2])
	if _age < DUST_TIME:
		var r := _age * 18.0
		var dust := KitArt.c("grey", 3)
		for k in 10:
			if float(k % 4) / 4.0 > 1.0 - _age / DUST_TIME:
				continue
			var a := TAU * k / 10.0
			draw_rect(Rect2(Vector2(roundf(_foot.x + cos(a) * r), roundf(_foot.y + sin(a) * r * 0.6)) * PX, Vector2(PX, PX)), dust)
