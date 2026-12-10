class_name KitNetwork
extends RefCounted
## M111a (v21 stages_design.md 4, the stages mockup's scenes 1, 6-8): stage 5's art, THE NETWORK
## (shown as STAGE 6). Its room: the board's room with its floor in steel-blue plates (a bolt in
## each corner, a plus or a byte stamped here and there) crossed by cable trays (a tray every 5
## rows and every 9 columns, clamps along them); its walls black racks (unit rows with ports and
## lime / cyan / orange LEDs on the north face, vents on the cap, port ticks and LEDs on the
## lips); its blocks rack cabinets; its props floor racks and cable spools. Its enemies (frames 0
## and 1 move, 2 is the tell): the PING's cyan ball with its two sound bars, the BOTNET's violet
## master box and its orange bot, the FIREWALL's brick plate under flames, the PHISHER's angler
## and its hook, the LAG SPIKE's bone crystal with a clock face; the hollow ring (the stage's shot
## shape); a fake pickup (a hook stub on a heart or a bit); the player's ghost; LAG's mark
## (minimap cell, door plate).
## Drawn in code into KitBuf: no image file. Presentation only: no RNG, no Tuning, no rules.

const T := 16
const FRAMES := {"ping": 3, "botmaster": 3, "bot": 3, "firewall": 3, "phisher": 3, "lagspike": 3, "pingring": 2}
const NO_OUTLINE := ["pingring"]

static var _tiles := {}


static func draw(name: String, f: int) -> KitBuf:
	match name:
		"ping":
			return ping(f)
		"botmaster":
			return botmaster(f)
		"bot":
			return bot(f)
		"firewall":
			return firewall(f)
		"phisher":
			return phisher(f)
		"lagspike":
			return lagspike(f)
		"pingring":
			return ring(f)
	return KitBuf.new(8, 8).rect(0, 0, 8, 8, Color.MAGENTA)


# --- the enemies ----------------------------------------------------------------------------------

## PING (cyan: it shoots; it is the shot): a ball that bounces wall to wall, two sound bars behind it.
static func ping(f: int) -> KitBuf:
	var c := KitArt.ramp("cyan")
	var b := KitBuf.new(16, 13)
	var tell := f == 2
	var r := 6.0 if tell else 5.2
	b.ball(6, 6.5, r, r, [c[2], c[3], c[4], KitArt.WHITE, KitArt.WHITE] if tell else c)
	b.rect(4, 4, 3, 3, KitArt.WHITE).put(6, 5 + (1 if f == 1 else 0), KitArt.c("red", 2) if tell else KitArt.ink())
	for n in 2:
		var h := 2 + n
		if f != 1 or n == 0:
			b.rect(12 + n * 2, 6 - h, 1, h * 2 + 1, c[1] if n == 1 else c[3])
	return b


## BOTNET's master (violet: it shoots; the link beam is its attack): a box with an antenna and a
## row of status LEDs.
static func botmaster(f: int) -> KitBuf:
	var v := KitArt.ramp("violet")
	var b := KitBuf.new(20, 24)
	var tell := f == 2
	var k := 1 if f == 1 else 0
	b.rect(9, 1, 2, 6, KitArt.c("grey", 3)).disc(10, 2, 2.2, KitArt.WHITE if tell else v[4])
	b.rect(2, 7, 16, 13, v[2]).rect(2, 7, 16, 1, v[4]).rect(2, 8, 1, 12, v[3]).rect(17, 8, 1, 12, v[1]).rect(2, 19, 16, 1, v[1])
	b.rect(4, 15, 12, 3, KitArt.ink())
	var leds := [5, 8, 11, 14]
	for n in leds.size():
		b.put(leds[n], 16, KitArt.c("lime", 3) if (n + k) % 2 == 1 else (KitArt.WHITE if tell else KitArt.c("lime", 1)))
	KitRaster._eyes(b, 5, 10, tell, 6, 3)
	var legs := [3, 8, 11, 16]
	for n in legs.size():
		b.rect(legs[n], 20, 1, 2 + ((n + k) % 2), v[0])
	return b


## A BOTNET's bot (orange: it touches): a small ball with one eye and an antenna LED.
static func bot(f: int) -> KitBuf:
	var o := KitArt.ramp("orange")
	var b := KitBuf.new(11, 12)
	var tell := f == 2
	var k := 1 if f == 1 else 0
	var r := 5.0 if tell else 4.4
	b.put(5, 0, KitArt.c("lime", 3)).put(5, 1, KitArt.c("grey", 3))
	b.ball(5.5, 6.5, r, r, o)
	b.rect(4, 5, 3, 3, KitArt.WHITE).put(5, 6, KitArt.c("red", 2) if tell else KitArt.ink())
	b.put(3 + k, 11, o[1]).put(7 - k, 11, o[1])
	return b


## FIREWALL (brick: it touches): a wall plate that walks, flames on top; shots stop on its front.
static func firewall(f: int) -> KitBuf:
	var br := KitArt.ramp("brick")
	var o := KitArt.ramp("orange")
	var b := KitBuf.new(30, 26)
	var tell := f == 2
	var k := 1 if f == 1 else 0
	for i in 7:
		var h := 3 + KitArt.hash3(i, f, 4) % 3 + (2 if tell else 0)
		b.rect(2 + i * 4, 7 - h, 3, h, o[3]).rect(3 + i * 4, 7 - h, 1, h, KitArt.WHITE if tell else o[4])
	b.rect(1, 7, 28, 15, br[2]).rect(1, 7, 28, 1, br[4]).rect(1, 21, 28, 1, br[0])
	for j in 3:
		b.rect(1, 11 + j * 5, 28, 1, br[0])
		for i in range((j % 2) * 4 + 3, 28, 8):
			b.rect(1 + i, 7 + j * 5, 1, 5, br[0])
		b.rect(1, 8 + j * 5, 28, 1, br[3])
	b.rect(8, 12, 14, 5, KitArt.ink()).rect(10, 13, 3, 3, KitArt.WHITE).rect(17, 13, 3, 3, KitArt.WHITE)
	b.put(12, 15, KitArt.c("red", 2) if tell else KitArt.ink()).put(17, 15, KitArt.c("red", 2) if tell else KitArt.ink())
	var legs := [4, 10, 19, 25]
	for n in legs.size():
		b.rect(legs[n], 22, 2, 2 + ((n + k) % 2), br[0])
	return b


## PHISHER (magenta: it corrupts): a little angler; the hook holds its bait (the bait is the one
## red thing on it: a lure, not its body).
static func phisher(f: int) -> KitBuf:
	var m := KitArt.ramp("magenta")
	var bn := KitArt.ramp("bone")
	var rd := KitArt.ramp("red")
	var b := KitBuf.new(22, 22)
	var tell := f == 2
	var k := 1 if f == 1 else 0
	b.ball(8, 14, 7.0 if tell else 6.2, 6.6 if tell else 5.8, m)
	KitRaster._eyes(b, 4, 12, tell, 5, 3 if tell else 2)
	if tell:
		KitRaster._mouth(b, 6, 17, 4)
	else:
		b.rect(6, 17, 4, 1, KitArt.ink())
	b.line(12, 9, 16, 1 if tell else 2, bn[2]).line(16, 2, 19, 3, bn[2])
	var hy := 4 if tell else 6 + k
	b.rect(19, 3, 1, hy - 2, bn[4])
	b.rect(17, hy + 1, 2, 2, rd[3]).rect(20, hy + 1, 2, 2, rd[3]).rect(17, hy + 2, 5, 2, rd[2]).rect(18, hy + 4, 3, 1, rd[2]).put(19, hy + 5, rd[1])
	b.put(4 + k, 20, m[1]).put(11 - k, 20, m[1]).rect(1, 13, 2, 3, m[1])
	return b


## LAG SPIKE (bone: it marks the floor): a tall crystal with a clock face.
static func lagspike(f: int) -> KitBuf:
	var bo := KitArt.ramp("bone")
	var b := KitBuf.new(16, 24)
	var tell := f == 2
	for y in 22:
		var hw := 1.0 + y * 0.5 if y < 12 else 7.0 - (y - 12) * 0.62
		for x in range(ceili(8.0 - hw), ceili(8.0 + hw)):
			var col: Color
			if tell:
				col = KitArt.WHITE if x < 8 else bo[4]
			else:
				col = bo[4] if x < 6 else (bo[3] if x < 9 else bo[2])
			b.put(x, y + 1, col)
	b.disc(8, 12.5, 3.6, KitArt.ink()).disc(8, 12.5, 2.7, KitArt.WHITE)
	b.put(8, 11, KitArt.ink()).put(8, 12, KitArt.ink()).put(7 if f == 1 else 9, 12, KitArt.c("red", 2) if tell else KitArt.ink())
	if tell:
		b.put(8, 12, KitArt.c("red", 2))
	b.put(8, 0, KitArt.WHITE)
	return b


## The S5 kinds' hollow ring (7 x 7, its own ink rim): red, lighter on its second frame.
static func ring(f: int) -> KitBuf:
	return KitBuf.new(7, 7).grid(["..kkk..", ".kqqqk.", "kqkkkqk", "kqk.kqk", "kqkkkqk", ".kqqqk.", "..kkk.."],
		{"k": KitArt.ink(), "q": KitArt.c("red", 4 if f == 1 else 2)})


## A PHISHER's fake: the pickup's own first frame (it never bobs, never glints) with a hook stub
## on top. `look`: "heart" or "bit".
static func bait(look: String) -> KitBuf:
	var s := KitArt.sprite(look, 0)
	var b := KitBuf.new(s.w, s.h + 4)
	b.blit(s, 0, 4)
	var cx := s.w / 2
	b.rect(cx - 1, 0, 3, 5, KitArt.ink()).rect(cx, 1, 1, 4, KitArt.c("bone", 4))
	b.rect(cx + 1, 0, 2, 1, KitArt.ink()).put(cx + 1, 1, KitArt.c("bone", 3))
	return b


## The player's ghost (LAG rooms, the LAG SPIKE's mark): the sprite `b` in one colour, its darks
## kept dark. Bone; `red` while a hit is on its way to the player (`hot`: its lighter blink).
static func ghost(b: KitBuf, red := false, hot := false) -> KitBuf:
	var col: Color = KitArt.c("red", 4 if hot else 3) if red else KitArt.c("bone", 4)
	var dark := KitArt.ink()
	return b.mapped(func(c: Color, _x: int, _y: int) -> Color:
		var l := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
		if l < 0.16:
			return dark
		var m := 1.0 if l > 0.59 else 0.72
		return Color(col.r * m, col.g * m, col.b * m, c.a))


# --- LAG's mark -------------------------------------------------------------------------------------

## You and your ghost behind you, in the tell's red (`w` x `h`): a solid figure and a dotted one a
## step back. For the minimap cell and Anticipation's door plate.
static func lag_mark(w: int, h: int) -> KitBuf:
	var b := KitBuf.new(w, h)
	var r := KitArt.ramp("red")
	var s := maxi(4, mini(w, h) * 5 / 9)
	# The ghost: a dotted outline, top left.
	for i in s:
		if i % 2 == 0:
			b.put(i, 0, r[3]).put(0, i, r[3]).put(i, s - 1, r[3]).put(s - 1, i, r[3])
	# You: solid, bottom right.
	b.rect(w - s, h - s, s, s, KitArt.ink()).rect(w - s + 1, h - s + 1, s - 2, s - 2, r[3])
	b.put(w - s + 1, h - s + 1, r[4])
	return b


# --- the room ---------------------------------------------------------------------------------------

## A colour of the board's kit as the network wears it: the floor ramp in steel blue, the brick
## ramp in rack black (`face`: the darker steps of a north face), the gold ramp in cyan.
static func _worn(c: Color, face: bool) -> Color:
	var r: Variant = KitArt._rev.get(c.to_rgba32())
	if r == null:
		return c
	var i := int(r[1])
	match String(r[0]):
		"floor":
			return KitArt.c("network", i)
		"brick":
			return KitArt.c("rack", i) if face else (KitArt.c("grey", 3) if i == 4 else KitArt.c("rack", i + 1))
		"gold":
			return KitArt.c("cyan", i)
	return c


## A board tile in the network's colours (kept).
static func tile(name: String) -> KitBuf:
	if _tiles.has(name):
		return _tiles[name]
	KitArt.ramp("ink")
	var face := name.begins_with("wall_face")
	var b := KitArt.tile(name).mapped(func(c: Color, _x: int, _y: int) -> Color: return _worn(c, face))
	_tiles[name] = b
	return b


## A rack unit strip, 1 px wide at `x`, 16 tall from `y`: a light top, two unit rows, a dark foot.
static func _unit(b: KitBuf, x: int, y: int) -> void:
	var k := KitArt.ramp("rack")
	b.put(x, y, k[4]).rect(x, y + 1, 1, 13, k[2]).put(x, y + 7, k[0]).rect(x, y + 14, 1, 2, k[1])


## A pair of ports and their LEDs at `x` on a rack face whose top is `y`; now and then a patch
## cable hangs from one.
static func _ports(b: KitBuf, x: int, y: int, seed_n: int) -> void:
	var h := KitArt.hash3(x, 3, 9 + seed_n) % 9
	var top: Array[Color] = [KitArt.c("lime", 3), KitArt.c("lime", 3), KitArt.c("cyan", 3), KitArt.c("lime", 1), KitArt.c("orange", 3)]
	var low: Array[Color] = [KitArt.c("cyan", 3), KitArt.c("lime", 3), KitArt.c("lime", 1), KitArt.c("lime", 3)]
	b.rect(x, y + 3, 4, 3, KitArt.ink()).rect(x, y + 10, 4, 3, KitArt.ink())
	b.put(x + 5, y + 3, top[h % 5]).put(x + 5, y + 10, low[h % 4])
	if h == 0:
		b.rect(x + 1, y + 6, 2, 9, KitArt.c("cyan", 2))
	elif h == 1:
		b.rect(x + 1, y + 13, 2, 3, KitArt.c("lime", 2))


## An interior block: a rack cabinet, vents on top, a unit face with ports and LEDs.
static func block(tw: int, thh: int) -> KitBuf:
	var w := tw * T
	var h := thh * T
	var th := h - T
	var k := KitArt.ramp("rack")
	var b := KitBuf.new(w, h)
	b.rect(0, 0, w, th, KitArt.ink()).rect(1, 1, w - 2, th - 1, k[2])
	b.rect(1, 1, w - 2, 1, k[4]).rect(1, 1, 1, th - 1, k[3]).rect(w - 2, 2, 1, th - 2, k[1]).rect(2, th - 1, w - 3, 1, k[1])
	for y in range(4, th - 3, 4):
		b.rect(4, y, w - 8, 2, k[0]).rect(4, y + 2, w - 8, 1, k[3])
	b.rect(0, th, w, T, KitArt.ink())
	for x in range(1, w - 1):
		_unit(b, x, th)
	for x in range(4, w - 8, 7):
		_ports(b, x, th, tw)
	return b


## A whole room in THE NETWORK, the same layout as KitArt.room.
static func room(cols: int, rows: int, doors: Array, blocks: Array, salt := 0) -> KitBuf:
	KitArt.ramp("ink")
	var b := KitBuf.new(cols * T, rows * T)
	var k := KitArt.ramp("rack")
	var f := KitArt.ramp("network")
	var i0 := KitArt.ink()
	var x1 := (cols - 1) * T
	var y1 := (rows - 1) * T
	var w := cols * T
	for r in range(2, rows - 1):
		for cl in range(1, cols - 1):
			b.blit(tile(KitArt._floor_name(cl, r, salt)), cl * T, r * T)
	for cl in cols:
		b.blit(tile("wall_top"), cl * T, 0)
	for cl in range(1, cols - 1):
		b.blit(tile(KitArt._face_name(cl, 1, salt)), cl * T, T)
		b.blit(tile("wall_top_s"), cl * T, y1)
	for r in range(2, rows - 1):
		b.blit(tile("wall_top_w"), 0, r * T)
		b.blit(tile("wall_top_e"), x1, r * T)
	b.blit(tile("wall_corner_nw"), 0, T).blit(tile("wall_corner_ne"), x1, T)
	b.blit(tile("wall_corner_sw"), 0, y1).blit(tile("wall_corner_se"), x1, y1)
	var mc := KitArt.door_col(cols)
	var mr := KitArt.door_row(rows)
	var n_span := Vector2i(mc * T - 6, mc * T + 38) if "n" in doors else Vector2i(-1, -1)
	var s_span := Vector2i(mc * T - 6, mc * T + 38) if "s" in doors else Vector2i(-1, -1)
	var w_span := Vector2i(mr * T - 6, mr * T + 38) if "w" in doors else Vector2i(-1, -1)
	var e_span := Vector2i(mr * T - 6, mr * T + 38) if "e" in doors else Vector2i(-1, -1)
	# The plates: a bolt in each corner, a plus or a byte stamped here and there.
	var bytes: Array[String] = ["10", "01", "70", "64"]
	for r in range(2, rows - 1):
		for cl in range(1, cols - 1):
			var px := cl * T
			var py := r * T
			for q: Array in [[2, 2], [12, 2], [2, 12], [12, 12]]:
				b.rect(px + q[0], py + q[1], 2, 2, f[0]).put(px + q[0], py + q[1], f[4])
			match KitArt.hash3(cl + salt * 131, r, 71) % 13:
				0:
					b.rect(px + 5, py + 7, 6, 2, f[4]).rect(px + 9, py + 5, 2, 6, f[4])
				1:
					KitArt.digits(b, bytes[KitArt.hash3(cl, r, 5 + salt) % 4], px + 4, py + 5, KitArt.c("cyan", 1))
	# The cable trays: one every 5 rows, one every 9 columns, clamps along them.
	var fw := (cols - 2) * T
	var fh := (rows - 3) * T
	for r in range(4, rows - 2, 5):
		var ty := r * T + 5
		b.rect(T, ty, fw, 6, i0).rect(T, ty + 1, fw, 1, KitArt.c("cyan", 1)).rect(T, ty + 3, fw, 1, KitArt.c("lime", 1)).rect(T, ty + 4, fw, 1, f[3])
		for x in range(T + 6, x1 - 3, 18):
			b.rect(x, ty - 1, 3, 8, f[4]).rect(x, ty - 1, 3, 1, KitArt.c("grey", 3))
	for cl in range(6, cols - 3, 9):
		var tx := cl * T + 5
		b.rect(tx, 2 * T, 6, fh, i0).rect(tx + 1, 2 * T, 1, fh, KitArt.c("cyan", 1)).rect(tx + 3, 2 * T, 1, fh, KitArt.c("violet", 1))
		for y in range(2 * T + 8, y1 - 3, 18):
			b.rect(tx - 1, y, 8, 3, f[4]).rect(tx - 1, y, 8, 1, KitArt.c("grey", 3))
	# The north face: rack units with ports and LEDs.
	for x in range(T, x1):
		if x > n_span.x and x < n_span.y:
			continue
		_unit(b, x, T)
	for x in range(T + 4, x1 - 6, 7):
		if x + 6 > n_span.x and x < n_span.y:
			continue
		_ports(b, x, T, salt)
	# Vents on the cap (clear of the HUD's corners in a wide room).
	for x in range(8, x1 + 8, 24):
		if x + 10 > n_span.x and x < n_span.y:
			continue
		if cols > 20 and (x < 230 or x > w - 110):
			continue
		b.rect(x, 5, 10, 5, i0).rect(x + 1, 6, 8, 1, k[4]).rect(x + 1, 8, 8, 1, k[3])
	# The lips: port ticks and LEDs.
	for y in range(2 * T + 3, y1 - 3, 6):
		var hh := KitArt.hash3(y, 1, 2 + salt) % 4
		if not (y > w_span.x and y < w_span.y):
			b.rect(4, y, 4, 3, i0).put(13, y + 1, KitArt.c("lime", 3 if hh != 0 else 1))
		if not (y > e_span.x and y < e_span.y):
			b.rect(x1 + 8, y, 4, 3, i0).put(x1 + 2, y + 1, KitArt.c("cyan", 3) if hh == 1 else KitArt.c("lime", 3))
	for x in range(T + 3, x1 - 3, 6):
		if not (x > s_span.x and x < s_span.y):
			b.rect(x, y1 + 7, 3, 4, i0).put(x + 1, y1 + 2, KitArt.c("lime", 3) if KitArt.hash3(x, 4, 4 + salt) % 3 != 0 else KitArt.c("cyan", 3))
	# Contact shadows, as the board's.
	var sh := KitArt.SHADE
	b.tint(T, 2 * T, (cols - 2) * T, 4, sh).tint(T, 2 * T + 4, 4, (rows - 3) * T - 4, sh)
	b.tint(x1 - 1, 2 * T + 4, 1, (rows - 3) * T - 5, sh).tint(T + 4, y1 - 1, (cols - 2) * T - 4, 1, sh)
	for q: Array in blocks:
		var bx: int = q[0] * T
		var by: int = q[1] * T
		var bw: int = q[2] * T
		var bh: int = q[3] * T
		for i in 4:
			b.tint(bx + bw + i, by + i + 1, 1, bh - i - 1, sh).tint(bx + i + 1, by + bh + i, bw + 3 - i, 1, sh)
		b.blit(block(q[2], q[3]), bx, by)
	if "n" in doors:
		b.rect(mc * T - 1, T, 1, T, i0).rect(mc * T + 32, T, 1, T, i0)
	if "s" in doors:
		for cx: int in [mc * T - 4, mc * T + 32]:
			b.rect(cx, y1, 4, 6, i0).rect(cx + 1, y1 + 1, 1, 4, k[4]).rect(cx + 2, y1 + 1, 1, 4, k[2])
	for side: String in ["w", "e"]:
		if side in doors:
			var lx := 10 if side == "w" else x1
			for cy: int in [mr * T - 4, mr * T + 32]:
				b.rect(lx, cy, 6, 4, i0).rect(lx + 1, cy + 1, 4, 1, k[4]).rect(lx + 1, cy + 2, 4, 1, k[2])
	return b


## Dresses a baked network room in place: the stage's floor props (StageRoom.props: they block the
## way) as floor racks and cable spools. No red in props. Returns no racks.
static func dress(g: KitBuf, _cols: int, _rows: int, props: Array, _salt: int, _kind: String) -> Array[int]:
	for q: Array in props:
		floor_prop(g, String(q[0]), int(q[1]), int(q[2]))
	return []


## A network floor prop by the stage's kind, in the same footprint as stage 1's: a crate is a
## floor rack (four unit rows, a LED each), a canister a cable spool.
static func floor_prop(g: KitBuf, kind: String, x: int, y: int) -> void:
	var k := KitArt.ramp("rack")
	if kind.begins_with("crate"):
		g.tint(x + 2, y + 15, 17, 3, KitArt.SHADE)
		g.rect(x, y - 3, 17, 20, KitArt.ink()).rect(x + 1, y - 2, 15, 18, k[2]).rect(x + 1, y - 2, 15, 1, k[4])
		for j in 4:
			g.rect(x + 2, y + j * 4, 10, 3, KitArt.ink())
			g.put(x + 13, y + 1 + j * 4, KitArt.c("lime", 3) if (j % 2 == 1) != (kind == "crate_cyan") else KitArt.c("cyan", 3))
		return
	# A cable spool: grey flanges, cyan windings.
	var c := KitArt.ramp("cyan")
	g.tint(x + 1, y + 13, 11, 3, KitArt.SHADE)
	g.rect(x, y + 1, 10, 14, KitArt.ink()).rect(x + 1, y + 2, 8, 2, KitArt.c("grey", 3)).rect(x + 2, y + 4, 6, 7, c[1])
	for j in 3:
		g.rect(x + 2, y + 5 + j * 2, 6, 1, c[2] if kind != "can_orange" else c[3])
	g.rect(x + 1, y + 11, 8, 3, KitArt.c("grey", 2))
