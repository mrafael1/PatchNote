class_name KitSerpent
extends RefCounted
## The armory's cable serpent: the upgrade merchant nested on its low server pedestal
## (KitTerm.pedestal draws the pedestal; this file draws the creature on and around it).
## The serpent is ONE cable harness: three wires in the link colours (orange, cyan, lime) twisted
## together, a zip tie every so often, a dark sleeve at the neck, and its head is the harness's
## connector: a bone nylon power plug facing left (a lock tab as its crest, a cyan LED eye, gold
## pins in its cavities, a forked wire tongue). The pose: the tail hangs off the pedestal's left
## with a small plug at its end, three and a quarter turns pile up on the pedestal, and the neck
## rises behind the pile and comes over it to the head.
## It is drawn as a round tube with a depth per pixel: the ink is the silhouette, plus every place
## where a nearer stretch passes over a farther one.
## Two buffers, so a frame of its idle costs nothing new: `body` (`breath` 0 / 1: the neck sits
## 1 px higher) and `head` (the eye's pulse, the tongue's flick), which the node draws at HEAD_AT,
## 1 px higher on the breath.
## Art px, the room's texel scale. Presentation only: no RNG, no Tuning, no rules.

const SIZE := Vector2i(112, 92)
const PED := Vector2i(18, 54)        ## the pedestal's top-left in the body buffer
const ORIGIN := Vector2i(-18, -54)   ## the body buffer's top-left from the pedestal's (KitTerm.machine_at)
const SNOUT := 7                     ## the head buffer's margin left of the snout (the tongue's room)
const HEAD := Vector2i(29, 12)
const HEAD_AT := Vector2i(21, 5)     ## the head buffer's top-left in the body buffer (breath 0)
const CX := 56.0                     ## the pile's axis
const BASE_Y := 56.0                 ## the bottom turn's centre
const TURNS := 3.25
const RAD := 4.2                     ## the harness's half width
const FOOT := 61                     ## the bottom turn's lowest row: it never moves
const NECK_END := Vector2(49, 11)    ## where the neck enters the connector (breath 0)
const TIE := 29.0                    ## px of cable between two zip ties
const TWIST := 22.0                  ## px of cable for the wires to shift one place
const SLEEVE := 7.0                  ## px of dark sleeve before the connector
const STEP := 2.6                    ## a depth gap that draws an ink line

## The head, facing left (22 x 12): K ink, W/B/b/x the nylon, E/e the LED, Y/y the pins.
const HEAD_ROWS := [
	"........KKKKKKKKK.....",
	".......KWBBBBBBBbK....",
	"..KKKKKKKKKKKKKKKKKK..",
	".KWWWWWWWWWWBBBBBBBbK.",
	"KWBBBBBBBBBBBBBBBBBbbK",
	"KWBKKKKKBBBBBBBBBBBbbK",
	"KWBKEEeKBBBBBBBBBBbbbK",
	"KBBKKKKKBBBBBBBBbbbbxK",
	"KKKKKKKKKKKKBbbbbbbbxK",
	"KYYKKYYKKYYKbbbbbbbxK.",
	"KyyKKyyKKyyKbbbbxxxK..",
	".KKKKKKKKKKKKKKKKKK...",
]
const MOUTH := 8                     ## the tongue's row in the head
## The tongue's wire from the mouth, pointing left: 1 half out, 2 out and forked (r the wire, c its tips).
const TONGUE := {1: ["rr"], 2: ["cc....", "..rrrr", "cc...."]}
## The plug at the tail's end, hanging (8 x 6).
const TAIL_ROWS := [".KKKKKK.", "KWBBBBbK", "KBBBBbbK", "KKYKKYKK", ".KyKKyK.", ".KKKKKK."]


## The harness's wires: the link colours.
static func strands() -> Array:
	return [KitArt.ramp("orange"), KitArt.ramp("cyan"), KitArt.ramp("lime")]


## A harness pixel: `s` px along the cable, `t` across it (-1 .. 1), `v` down the screen across it
## (-1 its top), `head` px left before the connector.
static func wire(s: float, t: float, v: float, head: float) -> Color:
	var gy := KitArt.ramp("grey")
	if head < SLEEVE:
		return gy[1] if v < -0.3 else gy[0]
	if fmod(s, TIE) < 2.0:
		return gy[3] if v < -0.4 else gy[1]
	var all := strands()
	var u := fmod((t + 1.0) * 1.5 + s / TWIST, 3.0)
	var lane := mini(int(u), 2)
	var r: Array = all[lane]
	if u - lane < 0.22:
		return r[0]
	if v < -0.5:
		return r[3]
	return r[1] if v > 0.45 else r[2]


## Points of a cubic curve a -> d (handles b, c), as Vector4(x, y, depth, radius); the depth and
## the radius go from z0 / r0 to z1 / r1.
static func bez(a: Vector2, b: Vector2, c: Vector2, d: Vector2, n: int, z0: float, z1: float, r0 := RAD, r1 := RAD) -> Array[Vector4]:
	var out: Array[Vector4] = []
	for i in n + 1:
		var t := float(i) / n
		var p := a.bezier_interpolate(b, c, d, t)
		out.append(Vector4(p.x, p.y, lerpf(z0, z1, t), lerpf(r0, r1, t)))
	return out


## The harness along `pts` (Vector4: x, y, depth, radius), tail first: a round tube, the nearer
## stretch over the farther one, a 1 px ink line round it and wherever it passes over itself.
static func tube(g: KitBuf, pts: Array[Vector4]) -> void:
	var n := pts.size()
	if n < 2:
		return
	var along := PackedFloat32Array()
	along.resize(n)
	for i in range(1, n):
		along[i] = along[i - 1] + Vector2(pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y).length()
	var total := along[n - 1]
	var depth := PackedFloat32Array()
	depth.resize(g.w * g.h)
	depth.fill(-1e9)
	var cols: Array[Color] = []
	cols.resize(g.w * g.h)
	var on := PackedByteArray()
	on.resize(g.w * g.h)
	for i in n:
		var p := pts[i]
		var a := pts[maxi(i - 1, 0)]
		var b := pts[mini(i + 1, n - 1)]
		var dir := Vector2(b.x - a.x, b.y - a.y).normalized()
		var nor := Vector2(-dir.y, dir.x)
		var r := p.w
		for y in range(maxi(0, floori(p.y - r)), mini(g.h - 1, ceili(p.y + r)) + 1):
			for x in range(maxi(0, floori(p.x - r)), mini(g.w - 1, ceili(p.x + r)) + 1):
				var d := Vector2(x + 0.5 - p.x, y + 0.5 - p.y)
				var d2 := d.length_squared()
				if d2 > r * r:
					continue
				var z := p.z + sqrt(r * r - d2) * 0.5
				var k := y * g.w + x
				if z <= depth[k]:
					continue
				depth[k] = z
				on[k] = 1
				cols[k] = wire(along[i], clampf(d.dot(nor) / r, -1.0, 1.0), d.y / r, total - along[i])
	var ink := KitArt.ink()
	for y in g.h:
		for x in g.w:
			var k := y * g.w + x
			if on[k] == 0:
				if (x > 0 and on[k - 1] == 1) or (x < g.w - 1 and on[k + 1] == 1) or (y > 0 and on[k - g.w] == 1) or (y < g.h - 1 and on[k + g.w] == 1):
					g.put(x, y, ink)
				continue
			var c := cols[k]
			if (x > 0 and on[k - 1] == 1 and depth[k - 1] - depth[k] > STEP) or (x < g.w - 1 and on[k + 1] == 1 and depth[k + 1] - depth[k] > STEP) \
					or (y > 0 and on[k - g.w] == 1 and depth[k - g.w] - depth[k] > STEP) or (y < g.h - 1 and on[k + g.w] == 1 and depth[k + g.w] - depth[k] > STEP):
				c = ink
			g.put(x, y, c)


## The whole spine, tail to connector. `up` 1: the neck is 1 px higher.
static func _spine(up: int) -> Array[Vector4]:
	var pts := bez(Vector2(12, 80), Vector2(12, 65), Vector2(CX - 31.0, 68), Vector2(CX - 31.0, BASE_Y), 60, 6.0, 0.0, 3.3, RAD)
	var steps := 900
	for i in range(1, steps + 1):
		var u := TURNS * i / steps
		var th := PI + TAU * u
		var rx := 31.0 - 6.5 * u
		var ry := rx * 0.26 + 1.0
		pts.append(Vector4(CX + rx * cos(th), BASE_Y - 7.5 * u + ry * sin(th), rx * sin(th) + u, RAD))
	var e := pts[pts.size() - 1]
	var top := NECK_END - Vector2(0, up)
	pts.append_array(bez(Vector2(e.x, e.y), Vector2(e.x + 13.0, e.y), top + Vector2(29, 2), top + Vector2(9, 0), 80, e.z, 14.0))
	pts.append_array(bez(top + Vector2(9, 0), top + Vector2(6, 0), top + Vector2(3, 0), top, 12, 14.0, 14.0))
	return pts


static func _nylon() -> Dictionary:
	var bn := KitArt.ramp("bone")
	var gd := KitArt.ramp("gold")
	return {"K": KitArt.ink(), "W": bn[4], "B": bn[3], "b": bn[2], "x": bn[1], "Y": gd[3], "y": gd[2]}


# --- the two buffers -------------------------------------------------------------------------------

## The pile, the tail and its plug, the neck. `breath` 1: the neck is 1 px higher; what rests on
## the pedestal does not move.
static func body(breath := 0) -> KitBuf:
	var g := KitBuf.new(SIZE.x, SIZE.y)
	# The pile's flat shadow on the pedestal's top.
	for j in range(-5, 6):
		var hw := floori(36.0 * sqrt(maxf(0.0, 1.0 - pow(float(j) / 6.0, 2.0))))
		g.tint(maxi(PED.x + 1, int(CX) - hw), PED.y + 6 + j, mini(hw * 2, 74), 1, KitArt.SHADE)
	tube(g, _spine(clampi(breath, 0, 1)))
	g.grid(TAIL_ROWS, _nylon(), 8, 81)
	return g


## The head. `eye` 0 dim, 1 lit, 2 bright; `tongue` 0 in, 1 half, 2 out.
static func head(eye := 1, tongue := 0) -> KitBuf:
	var g := KitBuf.new(HEAD.x, HEAD.y)
	var cy := KitArt.ramp("cyan")
	var lv := clampi(eye, 0, 2)
	var map := _nylon()
	map["E"] = KitArt.WHITE if lv == 2 else cy[1 + lv * 2]
	map["e"] = cy[1 + lv]
	g.grid(HEAD_ROWS, map, SNOUT, 0)
	var t := clampi(tongue, 0, 2)
	if t > 0:
		g.grid(TONGUE[t], {"r": KitArt.c("gold", 2), "c": KitArt.c("gold", 4)}, SNOUT - (2 if t == 1 else 6), MOUTH if t == 1 else MOUTH - 1)
	return g


## The serpent's face for a portrait (56 x 40, 1x: the caller scales it): a coil behind, the neck
## coming up from the bottom right, the head.
static func bust(eye := 1, tongue := 0) -> KitBuf:
	var g := KitBuf.new(56, 40)
	tube(g, bez(Vector2(-6, 40), Vector2(8, 25), Vector2(30, 25), Vector2(54, 42), 90, 0.0, 0.0))
	var pts := bez(Vector2(36, 46), Vector2(50, 38), Vector2(50, 14), Vector2(38, 13), 70, 0.0, 0.0)
	pts.append_array(bez(Vector2(38, 13), Vector2(36, 13), Vector2(33, 13), Vector2(30, 13), 10, 0.0, 0.0))
	tube(g, pts)
	g.blit(head(eye, tongue), 2, 6)
	return g
