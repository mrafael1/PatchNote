class_name TraceFx
extends Node2D
## M131: what the Trace module (mod_trace.gd) shows in the room, on the floor under everything that
## stands on it: the copper trace (a dim copper glow 3 art px wide, a bright core, a solder pad at
## each end; it fades through its life), a closed loop's current running round it (a white head, a
## cyan tail; under reduce_flashing the loop just shows steady cyan; M135.1: then the closed circuit
## stays lit, steady cyan, for card_trace_circuit_s, its old copper already gone) and an evolved fence (lime,
## steady). (M132.5: SHORT CIRCUIT's copper hook line went with the legendary.) The room's light (RoomLight) also
## lights the floor along the trace: light_chains(). M132.2: a blink's line is lit at once (a white
## core for BLINK_S, then bright gold; under reduce_flashing bright gold, no white). Looks only: it reads the module's lists and
## draws pixels; it changes nothing.

var trace: CardModule
const LOOP_S := 0.8   ## real seconds a loop's current runs
const BLINK_S := 0.35 ## real seconds a blink's line shows its white core
const FADE_S := 0.3   ## M135.1: real seconds a lit circuit eases out at the end of its time


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_PAUSABLE
	z_index = -8   # on the floor: over the room (-10) and its rule floor (-9), under the shadows
	add_to_group(&"card_trace")


## The art pixels of the segment a -> b (world px in, art px out), Bresenham's.
static func line_px(a: Vector2, b: Vector2) -> Array[Vector2i]:
	var px := CardGame.WORLD_PX
	var p := Vector2i((a / px).round())
	var q := Vector2i((b / px).round())
	var out: Array[Vector2i] = []
	var dx := absi(q.x - p.x)
	var dy := -absi(q.y - p.y)
	var sx := 1 if p.x < q.x else -1
	var sy := 1 if p.y < q.y else -1
	var err := dx + dy
	var n := 0
	while n < 4000:
		out.append(p)
		if p == q:
			break
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			p.x += sx
		if e2 <= dx:
			err += dx
			p.y += sy
		n += 1
	return out


static func _poly_px(pts: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in range(1, pts.size()):
		var seg := line_px(pts[i - 1], pts[i])
		if not out.is_empty() and not seg.is_empty():
			seg.remove_at(0)
		out.append_array(seg)
	return out


func _pix(p: Vector2i, size: int, c: Color) -> void:
	var px := CardGame.WORLD_PX
	var o := float(size / 2)
	draw_rect(Rect2((Vector2(p) - Vector2(o, o)) * px, Vector2(size, size) * px), c)


func _draw() -> void:
	if trace == null or trace.game == null:
		return
	var now := RunState.game_time
	var life := float(trace.call(&"life"))
	var calm := SaveGame.reduce_flashing()
	var pad := KitArt.c("gold", 4)
	var ink := KitArt.ink()
	for c: Dictionary in trace.get(&"chains"):
		var pts: Array = c["pts"]
		if pts.size() < 2:
			continue
		var age := 0.0 if bool(c["live"]) else clampf((now - float(c["last"])) / maxf(0.1, life), 0.0, 1.0)
		var cols := KitMods5.trace_cols(age)
		var dots := _poly_px(pts)
		for p in dots:
			_pix(p, 3, cols[0])
		var lit := RunState.real_time() - float(c.get("blink", -100.0)) < BLINK_S
		for p in dots:
			_pix(p, 1, (pad if calm else Color.WHITE) if lit else cols[1])
		for e: Vector2 in [pts[0], pts[-1]]:
			var q := Vector2i((e / CardGame.WORLD_PX).round())
			_pix(q, 3, ink)
			_pix(q, 1, pad)
	var lime := KitArt.ramp("lime")
	for f: Dictionary in trace.get(&"fences"):
		var ring: Array = Array(f["poly"] as PackedVector2Array)
		ring.append(ring[0])
		var dots := _poly_px(ring)
		var k := int(now * 20.0)
		for i in dots.size():
			_pix(dots[i], 3, lime[1])
			_pix(dots[i], 1, lime[4] if calm or (i + k) % 6 < 3 else lime[2])
	var t := RunState.real_time()
	var cy := KitArt.ramp("cyan")
	for l: Dictionary in trace.get(&"loops"):
		var ring: Array = Array(l["poly"] as PackedVector2Array)
		ring.append(ring[0])
		var dots := _poly_px(ring)
		if dots.is_empty():
			continue
		var age := t - float(l["at"])
		var u := clampf(age / LOOP_S, 0.0, 1.0)
		# M135.1: after the current's run the closed circuit stays lit, steady cyan, until its time is
		# up (card_trace_circuit_s), easing out over its last FADE_S (a fade, no flash).
		var a := clampf((float(l["until"]) - t) / FADE_S, 0.0, 1.0)
		var edge: Color = cy[1]
		var core: Color = cy[4] if calm or u >= 1.0 else cy[3]
		edge.a = a
		core.a = a
		for p in dots:
			_pix(p, 3, edge)
		for p in dots:
			_pix(p, 1, core)
		if calm or u >= 1.0:
			continue
		# The current: twice round the loop, a white head, a cyan tail.
		var head := roundi(u * 2.0 * dots.size())
		for j in 14:
			var i := posmod(head - j, dots.size())
			_pix(dots[i], 3 if j < 3 else 1, Color.WHITE if j < 3 else cy[4])


## RoomLight: the trace's light on the floor, [[art px points], strength] per chain (thinned to
## every 4th point: the shader holds few segments).
func light_chains() -> Array:
	var out: Array = []
	if trace == null:
		return out
	var px := CardGame.WORLD_PX
	for c: Dictionary in trace.get(&"chains"):
		var pts: Array = c["pts"]
		if pts.size() < 2:
			continue
		var thin: Array = []
		for i in pts.size():
			if i % 4 == 0 or i == pts.size() - 1:
				thin.append((pts[i] as Vector2) / px)
		out.append([thin, 0.14 if bool(c["live"]) else 0.09])
	for l: Dictionary in trace.get(&"loops"):
		var ring: Array = []
		for p: Vector2 in (l["poly"] as PackedVector2Array):
			ring.append(p / px)
		ring.append(ring[0])
		out.append([ring, 0.3])
	return out
