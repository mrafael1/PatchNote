class_name KitStage
extends RefCounted
## M71c (PLAN 0.16): the art of a stage's ends, ported from the v13 kit and map mockups: the
## virus elite, the boss, the key card, the restore station, the diagnostic terminal's cabinet,
## the glint, the special rooms' floor (the elite's quarantine ring, the fountain's pool and
## coolant channels, the boss arena), the HUD's key-card slot and the boss's health bar.
## Drawn in code into KitBuf: no image file. Presentation only: no RNG, no Tuning, no rules.
##
## The boss is the kit's boss (the lock-crab: legs, arms and gold claws, the plated body with
## its counter, the eye, the jaw of teeth) turned into the owner's "big VIRUS": the body in the
## virus's magenta, the shackle gone, a crown of spike proteins with knobs behind it (the
## elite's, bigger), and a counter that reads garbage. `boss2` is the same body cracked.

## The elite's name here: its sprite, its room's kind, its minimap icon. The card run reads it
## from this file (test_mutations keeps the id of the old `elite` mutation out of game code;
## this is the kit's art id, like the Pixel look's).
const ELITE := "elite"
## M85: the KEY STAGE's key (an epic drops one; the armory door wants two): a gold key with a cyan
## stud, so it never reads as the boss's key card.
const STAGE_KEY := "stagekey"
const NAMES: Array[String] = ["elite", "boss", "boss2", "keycard", "station", "terminal", "fx_glint", STAGE_KEY]
const POOL := Color(0.059, 0.29, 0.314)          ## the fountain's deep water (#0f4a50)
const FLOOR_MOOD := Color(0.725, 0.706, 0.902)   ## the elite room's floor, multiplied (#b9b4e6)
const ARENA_MOOD := Color(0.643, 0.604, 0.847)   ## the boss arena's (#a49ad8)
const BOSS_PAD := Vector2i(10, 12)               ## where the kit's 68 x 64 body sits in the boss buffer
const BOSS_SIZE := Vector2i(88, 78)
const BOSS_NAME := "VIRUS.EXE"
const BOSS_NAME_0 := "INSTALLER.EXE"   ## M117: the tutorial's mini-boss (stage 0: the KEY STAGE has no boss)
const BOSS_NAME_2 := "DEFRAG.EXE"   ## M79b: stage 2's boss
const BOSS_NAME_3 := "ROOT"   ## M81b: stage 3's boss
const BOSS_NAME_4 := "VSYNC.SYS"   ## M110b: stage 4's boss
const BOSS_NAME_5 := "DDOS.EXE"   ## M111b: stage 5's boss
const BOSS_NAME_6 := "THE COMPILER"   ## M112b: stage 6's boss, the run's last
const BAR_W := 232


static func draw(name: String, f: int) -> KitBuf:
	match name:
		"elite":
			return elite(f)
		"boss":
			return boss(f, false)
		"boss2":
			return boss(f, true)
		"keycard":
			return KitArt._g([".5555555555.", "544444444443", "5k4wwww4sss3", "54444444srs3", "54wwww44sss3", "544444444443",
				".3333333333."], ["gold", "gold", "gold", "mint"])
		STAGE_KEY:
			return KitArt._g([".444.........", "4w554........", "45.5444444445", "45.53333333ab", "45554...3.3..", ".333....2.2.."],
				["gold", "cyan"])
		"station":
			return station(f)
		"terminal":
			return terminal(f)
		"fx_glint":
			return KitArt._g([["..w..", "..w..", "ww5ww", "..w..", "..w.."], ["", "..w..", ".w5w.", "..w.."], ["", "", "..5.."]][f], ["mint"], 5, 5)
	return null


# --- the elite: the virus, a spiked sphere with one furious face --------------------------------

static func elite(f: int) -> KitBuf:
	var b := KitBuf.new(34, 34)
	var m := KitArt.ramp("magenta")
	var c := KitArt.ramp("cyan")
	var k := KitArt.ink()
	var tell := f == 2
	for i in 8:
		var a := i * PI / 4.0 + PI / 8.0
		var length := 15.0 if tell else (14.5 if (i + (1 if f == 1 else 0)) % 2 else 12.5)
		var x1 := 17.0 + cos(a) * length
		var y1 := 17.0 + sin(a) * length
		b.line(17, 17, x1, y1, m[1]).line(17, 18, x1, y1 + 1, m[0])
		var kr: Array = c if i % 2 else m
		b.disc(x1 + 0.5, y1 + 0.5, 2.3, kr[2]).put(x1 - 1, y1 - 1, kr[4]).put(x1, y1 - 1, kr[3]).put(x1 - 1, y1, kr[3]).put(x1 + 1, y1 + 1, kr[1])
	b.ball(17, 17, 10, 10, [m[1], m[2], m[3], m[4], Color.WHITE] if tell else m)
	b.put(22, 23, m[0]).put(23, 22, m[0]).put(11, 22, m[1]).put(12, 23, m[1]).put(21, 10, m[3])
	# Eyes: angry slits.
	var y := Color.WHITE if tell else KitArt.c("gold", 3)
	b.rect(10, 13, 5, 4, k).rect(19, 13, 5, 4, k)
	b.rect(11, 14, 3, 2, y).rect(20, 14, 3, 2, y).put(13, 15, KitArt.c("red", 2) if tell else k).put(20, 15, KitArt.c("red", 2) if tell else k)
	b.put(11, 13, m[2]).put(10, 13, m[2]).put(23, 13, m[1]).put(22, 13, m[1])
	b.line(9, 11, 14, 13, k).line(24, 11, 19, 13, k)
	# The mouth.
	if tell:
		b.ell(17, 22, 4.5, 3, k)
		for q: Array in [[14, 20], [16, 20], [18, 20], [20, 20], [15, 24], [17, 24], [19, 24]]:
			b.put(q[0], q[1], Color.WHITE)
		b.rect(15, 22, 4, 1, KitArt.c("red", 2))
	else:
		b.rect(12, 21, 10, 2, k)
		for q: Array in [[13, 21], [15, 21], [17, 21], [19, 21], [14, 22], [16, 22], [18, 22], [20, 22]]:
			b.put(q[0], q[1], Color.WHITE)
	return b


# --- the boss -----------------------------------------------------------------------------------

## The boss, frames 0 and 1 idle, 2 the attack tell. `cracked`: phase 2's body.
static func boss(f: int, cracked: bool) -> KitBuf:
	var b := KitBuf.new(BOSS_SIZE.x, BOSS_SIZE.y)
	var m := KitArt.ramp("magenta")
	var cy := KitArt.ramp("cyan")
	var tell := f == 2
	var k := 1 if f == 1 else 0
	var cx := BOSS_PAD.x + 34.0
	var mid := BOSS_PAD.y + 33.0
	# The virus's crown: spike proteins behind the body, a knob on each.
	for i in 11:
		var a := -PI + (i + 0.5) * PI / 11.0 * 1.24 - PI * 0.12
		var length := 39.0 if tell else (36.0 if (i + k) % 2 else 32.0)
		if cracked and i % 4 == 1:
			length -= 9.0   # snapped
		var x1 := cx + cos(a) * length * 1.08
		var y1 := mid + sin(a) * length * 0.9
		b.line(cx, mid, x1, y1, m[1]).line(cx + 1, mid, x1 + 1, y1, m[1]).line(cx, mid + 1, x1, y1 + 1, m[0])
		var kr: Array = cy if i % 2 else m
		if cracked and i % 4 == 1:
			b.rect(x1 - 1, y1 - 1, 3, 3, KitArt.c("gold", 3)).put(x1 - 1, y1 - 1, Color.WHITE)
			continue
		b.disc(x1 + 0.5, y1 + 0.5, 3.4, kr[2]).disc(x1, y1, 2.0, kr[3]).put(x1 - 1, y1 - 2, kr[4]).put(x1 - 2, y1 - 1, kr[4]).put(x1 + 2, y1 + 2, kr[1])
	b.blit(_crab(f, cracked), BOSS_PAD.x, BOSS_PAD.y)
	if cracked:
		b = _crack(b, f)
	return b


## The kit's boss body, call for call (the shackle left out, the body in the virus's ramp).
static func _crab(f: int, cracked: bool) -> KitBuf:
	var b := KitBuf.new(68, 64)
	var r := KitArt.ramp("magenta")
	var gd := KitArt.ramp("gold")
	var ink := KitArt.ramp("ink")
	var k0 := KitArt.ink()
	var red := KitArt.ramp("red")
	var tell := f == 2
	var k := 1 if f == 1 else 0
	# Legs.
	for s: int in [-1, 1]:
		for i in 3:
			var lx := 34 + s * (17 + i * 2)
			var ly := 48 + i
			var fx := 34 + s * (24 + i * 4)
			var fy := 60 + (0 if (i + k) % 2 else 2)
			b.line(lx, ly, fx, ly + 4, r[1]).line(lx, ly + 1, fx, ly + 5, r[1]).line(fx, ly + 4, fx + s, fy, r[0]).line(fx + s, ly + 4, fx + s * 2, fy, r[1])
			b.rect(fx + (0 if s > 0 else -1), fy, 3, 2, gd[1 if s > 0 else 2])
	# Arms and claws.
	for s: int in [-1, 1]:
		var up := (k if s < 0 else 1 - k) * 2 + (4 if tell else 0)
		var ax := 34 + s * 22
		var ay := 36
		var ex := 34 + s * 28
		var ey := 28 - up
		var cx := 34 + s * 27
		var cy := 16 - up
		b.ball(ax, ay, 4.5, 4.5, r).ball(ex, ey, 4, 4, r).ball((ax + ex) / 2.0, (ay + ey) / 2.0, 3.4, 3.4, r)
		b.ball(cx, cy, 6.5, 7.5, gd)
		for i in 9:
			b.rect(cx - (0 if s > 0 else 1) - 1, cy - 8 + i, 2 + (1 if i < 3 else 0), 1, KitBuf.CLEAR)
		b.put(cx - 2, cy - 7, KitBuf.CLEAR).put(cx + 1, cy - 7, KitBuf.CLEAR)
		b.rect(cx - 4, cy + 4, 8, 2, gd[1]).rect(cx - 3, cy + 6, 6, 2, r[1])
	# The body.
	var bx := 14
	var by := 20
	var bw := 40
	var bh := 30
	b.rect(bx + 2, by, bw - 4, bh, r[2]).rect(bx, by + 2, bw, bh - 4, r[2]).rect(bx + 1, by + 1, bw - 2, bh - 2, r[2])
	b.rect(bx + 2, by, bw - 4, 1, r[4]).rect(bx + 1, by + 1, bw - 2, 1, r[3]).rect(bx, by + 2, 1, bh - 6, r[4]).rect(bx + 1, by + 2, 2, bh - 5, r[3])
	b.rect(bx + bw - 4, by + 2, 4, bh - 4, r[1]).rect(bx + bw - 1, by + 3, 1, bh - 6, r[0])
	b.rect(bx + 2, by + bh - 4, bw - 4, 4, r[1]).rect(bx + 3, by + bh - 1, bw - 6, 1, r[0])
	# Gold bands and rivets.
	b.rect(bx, by + 14, bw, 2, gd[2]).rect(bx, by + 14, bw - 6, 1, gd[4]).rect(bx + bw - 5, by + 14, 5, 2, gd[1])
	for q: Array in [[bx + 3, by + 3], [bx + bw - 6, by + 3], [bx + 3, by + bh - 8], [bx + bw - 6, by + bh - 8]]:
		b.rect(q[0], q[1], 3, 3, gd[2]).put(q[0], q[1], gd[4]).put(q[0] + 2, q[1] + 2, gd[0])
	# The counter: it reads garbage.
	var dx0 := 20
	var dy0 := 22
	b.rect(dx0 - 1, dy0 - 1, 30, 13, gd[1]).rect(dx0 - 1, dy0 - 1, 30, 1, gd[4]).rect(dx0 - 1, dy0 - 1, 1, 12, gd[3])
	b.rect(dx0, dy0, 28, 11, k0).rect(dx0 + 1, dy0 + 1, 26, 9, red[0] if tell else ink[1])
	var word: String = ["V1RU", "1RU5", "V1RU"][f] if not cracked else ["#!?%", "%#!?", "!!!!"][f]
	var glyphs := KitArt._small_glyphs()
	for i in 4:
		var ch := "-" if tell and i % 2 == 1 else word[i]
		var cols: Array = glyphs.get(ch, glyphs["0"])
		var gx := dx0 + 3 + i * 6
		for cl in mini(cols.size(), 5):
			for row in 7:
				if int(cols[cl]) & (1 << row):
					b.put(gx + cl, dy0 + 2 + row, r[4] if tell else (cy_or(cracked, row < 3)))
	# The keyhole eye.
	b.disc(34, 41, 4.6, k0).rect(32, 43, 4, 5, k0).rect(31, 46, 6, 2, k0)
	var iris: Color = Color.WHITE if tell else (red[3] if cracked else gd[3])
	b.disc(34 + k, 41, 2.6, iris).disc(34 + (1.5 if k else 0.5), 41.3, 1.1, red[2] if tell else k0).put(32 + k, 39, Color.WHITE)
	# Side eyes: small bolts with a mean slant.
	var bolt: Color = Color.WHITE if tell else KitArt.c("cyan", 3)
	b.rect(18, 39, 6, 3, k0).rect(44, 39, 6, 3, k0).rect(19, 40, 3, 1, bolt).rect(46, 40, 3, 1, bolt)
	b.line(17, 37, 23, 38, k0).line(50, 37, 44, 38, k0)
	# The jaw of teeth.
	for i in 9:
		var tx := bx + 2 + i * 4
		b.rect(tx, by + bh, 3, 2, Color.WHITE).put(tx + 1, by + bh + 2, Color.WHITE).put(tx + 2, by + bh + 1, KitArt.c("bone", 2))
		if tell:
			b.put(tx + 1, by + bh + 3, Color.WHITE)
	# Corruption: loose blocks breaking off.
	var cyan := KitArt.ramp("cyan")
	var fr: Array = [[57, 22, 3, cyan], [61, 30, 2, r], [8, 46, 2, cyan], [60, 44, 2, gd]] if k else [[58, 24, 3, cyan], [62, 33, 2, r], [7, 48, 2, cyan], [59, 46, 2, gd]]
	for q: Array in fr:
		b.rect(q[0], q[1], q[2], q[2], (q[3] as Array)[3]).put(q[0], q[1], (q[3] as Array)[4])
	b.rect(bx + bw - 3, by + 6, 5, 2, r[2]).rect(bx + bw - 3, by + 6, 1, 2, cyan[3]).rect(bx - 2, by + 22, 4, 2, r[2]).rect(bx + 1, by + 22, 1, 2, cyan[3])
	return b


## The counter's ink: gold as the kit's, or the cracked body's cyan garbage.
static func cy_or(cracked: bool, top: bool) -> Color:
	if cracked:
		return KitArt.c("cyan", 4 if top else 3)
	return KitArt.c("gold", 4 if top else 3)


## Phase 2: the body cracked for good: three bands torn sideways, holes punched in the plate,
## corrupted blocks in the gaps. Fixed per frame (hash3), so the sprite does not shimmer by itself.
static func _crack(src: KitBuf, f: int) -> KitBuf:
	var b := KitBuf.new(src.w, src.h)
	var bands := [[30, 5, 3], [44, 4, -3], [56, 3, 2]]
	for y in src.h:
		var dx := 0
		for q: Array in bands:
			if y >= int(q[0]) and y < int(q[0]) + int(q[1]):
				dx = int(q[2]) * (-1 if f == 1 else 1)
		for x in src.w:
			var c := src.at(x, y)
			if c.a > 0.0:
				b.put(x + dx, y, c)
	var m := KitArt.ramp("magenta")
	var cy := KitArt.ramp("cyan")
	for i in 9:
		var hx := BOSS_PAD.x + 16 + KitArt.hash3(i, 3, 71) % 34
		var hy := BOSS_PAD.y + 34 + KitArt.hash3(i, 5, 72) % 14
		if i % 3 == 0:
			b.rect(hx, hy, 3, 2, KitArt.ink())
		elif i % 3 == 1:
			b.rect(hx, hy, 2, 2, cy[3]).put(hx, hy, cy[4])
		else:
			b.rect(hx, hy, 2, 2, m[0])
	return b


# --- the restore station (the fountain) ---------------------------------------------------------

## Frames 0 and 1: live (the hologram cross bobs, motes rise). Frame 2: used, dark.
static func station(f: int) -> KitBuf:
	var b := KitBuf.new(28, 32)
	var gd := KitArt.ramp("gold")
	var m := KitArt.ramp("mint")
	var ink := KitArt.ramp("ink")
	var k0 := KitArt.ink()
	var k := 1 if f == 1 else 0
	var dark := f == 2
	# Foot and column.
	b.rect(5, 27, 18, 4, ink[2]).rect(5, 27, 18, 1, ink[4]).rect(5, 30, 18, 1, ink[1]).rect(3, 29, 22, 2, ink[2]).rect(3, 29, 22, 1, ink[3])
	b.rect(10, 21, 8, 6, ink[3]).rect(10, 21, 2, 6, ink[4]).rect(16, 21, 2, 6, ink[2])
	b.rect(12, 23, 4, 1, ink[1] if dark else gd[3]).rect(12, 25, 4, 1, ink[1] if dark else gd[2])
	# The basin.
	if dark:
		var bone := KitArt.ramp("bone")
		b.ell(14, 18, 13, 5.2, bone[0]).ell(14, 17, 13, 4.6, bone[1]).rect(3, 14, 8, 1, bone[2]).rect(2, 15, 3, 1, bone[2])
		b.ell(14, 17, 10.6, 3.2, k0).ell(14, 17.4, 10, 2.6, ink[1]).rect(9, 18, 5, 1, ink[2])
		return b
	b.ell(14, 18, 13, 5.2, gd[1]).ell(14, 17, 13, 4.6, gd[3]).rect(3, 14, 8, 1, gd[4]).rect(2, 15, 3, 1, gd[4])
	b.ell(14, 17, 10.6, 3.2, k0).ell(14, 17.4, 10, 2.6, m[2]).ell(13, 17, 6, 1.4, m[3]).rect(8 + k * 2, 16, 4, 1, m[4]).rect(16 - k, 18, 3, 1, m[4])
	# The hologram cross.
	var cy := 3 - k
	b.rect(11, cy, 6, 10, m[2]).rect(9, cy + 2, 10, 6, m[2]).rect(12, cy + 1, 4, 8, m[3]).rect(10, cy + 3, 8, 4, m[3]).rect(13, cy + 2, 2, 6, m[4]).rect(11, cy + 4, 6, 2, m[4])
	b.rect(13, cy + 4, 2, 2, Color.WHITE)
	# Rising motes.
	var motes := [[6, 9], [22, 7], [20, 12], [7, 4]]
	for i in motes.size():
		b.put(motes[i][0], motes[i][1] - k * (1 + i % 2), m[4] if i % 2 else m[3])
	b.rect(14, 12 - k, 1, 2 + k, m[1])
	return b


# --- the diagnostic terminal's cabinet ------------------------------------------------------------

static func terminal(f: int) -> KitBuf:
	var b := KitBuf.new(30, 34)
	var ink := KitArt.ramp("ink")
	var gd := KitArt.ramp("gold")
	var m := KitArt.ramp("mint")
	var grey := KitArt.ramp("grey")
	var bone := KitArt.ramp("bone")
	var red := KitArt.ramp("red")
	var k := f == 1
	b.rect(22, 2, 1, 5, grey[2]).rect(21, 0, 3, 3, gd[4] if k else gd[2]).put(21, 0, Color.WHITE if k else gd[4])
	b.rect(2, 6, 26, 20, ink[3]).rect(3, 5, 24, 1, ink[4]).rect(2, 6, 26, 1, ink[4]).rect(2, 7, 1, 19, ink[4]).rect(26, 7, 2, 19, ink[2]).rect(3, 24, 24, 2, ink[2])
	b.rect(4, 8, 19, 14, gd[2]).rect(4, 8, 19, 1, gd[4]).rect(4, 21, 19, 1, gd[1]).rect(22, 9, 1, 12, gd[1])
	b.rect(5, 9, 17, 12, KitArt.ink()).rect(6, 10, 15, 10, m[0])
	var wave: Array = [15, 14, 12, 15, 17, 13, 11, 14, 16, 15, 13, 12, 15] if k else [14, 15, 13, 11, 14, 16, 15, 12, 13, 15, 17, 14, 14]
	for i in 13:
		b.put(7 + i, wave[i], m[3])
		if i > 0 and absi(int(wave[i]) - int(wave[i - 1])) > 1:
			b.put(7 + i, (int(wave[i]) + int(wave[i - 1])) >> 1, m[2])
	b.rect(7, 11, 5, 1, m[2]).rect(7, 18, 3, 1, m[2]).rect(11, 18, 6, 1, m[1]).rect(17, 11, 3, 1, red[3] if k else gd[3])
	b.put(6, 10, m[2]).put(7, 10, m[1])
	b.rect(24, 9, 2, 2, m[3]).rect(24, 12, 2, 2, red[3] if k else red[1]).rect(24, 15, 2, 2, gd[3]).rect(24, 19, 2, 1, ink[1]).rect(24, 21, 2, 1, ink[1])
	b.rect(0, 26, 30, 5, ink[4]).rect(0, 26, 30, 1, grey[3]).rect(0, 30, 30, 1, ink[2]).rect(1, 31, 28, 1, ink[1])
	for i in 9:
		b.rect(2 + i * 3, 28, 2, 1, gd[3] if i == 7 else (m[3] if i == 2 else bone[3]))
	b.rect(4, 29, 10, 1, bone[2]).rect(16, 29, 4, 1, bone[2])
	b.rect(4, 32, 4, 2, ink[2]).rect(22, 32, 4, 2, ink[2])
	return b


# --- the special rooms' floor ---------------------------------------------------------------------

## A filled ellipse the map mockup's way (whole rows).
static func _ell(g: KitBuf, col: Color, cx: int, cy: int, rx: int, ry: int) -> void:
	for j in range(-ry, ry + 1):
		var hw := roundi(sqrt(maxf(0.0, 1.0 - float(j * j) / float(ry * ry))) * rx)
		if hw > 0:
			g.rect(cx - hw, cy + j, hw * 2, 1, col)


## The points of an ellipse's rim, in order: [[x, y]].
static func _ring(cx: int, cy: int, rx: int, ry: int) -> Array:
	var n := roundi((rx + ry) * 3.3)
	var out: Array = []
	for i in n:
		var a := float(i) / n * TAU
		out.append([roundi(cx + cos(a) * rx), roundi(cy + sin(a) * ry)])
	return out


## Darkens the floor inside the walls by a colour (the mockup's multiply tint).
static func _mood(g: KitBuf, cols: int, rows: int, col: Color) -> void:
	mood_rows(g, cols, rows, col, 32, (rows - 1) * 16)


## M75b: the special floor's tint for `kind` (Color(0, 0, 0, 0): none), and the tint on rows
## y0..y1 only, so a room's bake can spread it over several frames (RoomView).
static func mood_of(kind: String) -> Color:
	return FLOOR_MOOD if kind == "elite" else (ARENA_MOOD if kind == "boss" else Color(0, 0, 0, 0))


static func mood_span(rows: int) -> Vector2i:
	return Vector2i(32, (rows - 1) * 16)


static func mood_rows(g: KitBuf, cols: int, _rows: int, col: Color, y0: int, y1: int) -> void:
	for y in range(y0, y1):
		for x in range(16, (cols - 1) * 16):
			var c := g.at(x, y)
			g.img.set_pixel(x, y, Color(c.r * col.r, c.g * col.g, c.b * col.b, c.a))


## The room's middle on the floor, in art px.
static func middle(cols: int, rows: int) -> Vector2i:
	return Vector2i(cols * 8, (rows + 1) * 8)


## A special room's floor, laid over the plain room before the dressing: "elite", "fountain",
## "boss" (anything else: nothing).
static func floor_of(g: KitBuf, kind: String, cols: int, rows: int, moody := true) -> void:
	var w := cols * 16
	var h := rows * 16
	var mid := middle(cols, rows)
	var f := KitArt.ramp("floor")
	var k := KitArt.ink()
	var red := KitArt.ramp("red")
	match kind:
		"elite":
			if moody:
				_mood(g, cols, rows, FLOOR_MOOD)
			_ell(g, f[1], mid.x, mid.y, 118, 84)
			_ell(g, f[0], mid.x, mid.y, 60, 42)
			_ell(g, f[1], mid.x, mid.y, 56, 38)
			var rim := _ring(mid.x, mid.y, 118, 84)
			for i in rim.size():
				g.rect(rim[i][0] - 1, rim[i][1] - 1, 2, 2, KitArt.c("gold", 2) if (i >> 3) & 1 else k)
			var inner := _ring(mid.x, mid.y, 60, 42)
			for i in inner.size():
				if (i >> 2) & 1:
					g.put(inner[i][0], inner[i][1], KitArt.c("magenta", 1))
			_stamp(g, "elite", mid.x - 21, mid.y - 21, 6, f[0], f[1])
			for q: Array in [[-84, -58], [84, -58], [-84, 58], [84, 58]]:
				KitProps.cable(g, [[mid.x + q[0], mid.y + q[1]], [mid.x + int(q[0] * 1.6), mid.y + int(q[1] * 1.25)],
					[clampi(mid.x + int(q[0] * 2.6), 20, w - 21), clampi(mid.y + int(q[1] * 1.9), 40, h - 22)]], KitArt.c("magenta", 1))
			for q: Array in [[63, 40, 5, 16], [-57, -38, 6, 14], [33, -36, 7, 10], [-39, 44, 8, 10], [153, 4, 9, 8]]:
				KitProps.corrupt(g, mid.x + q[0], mid.y + q[1], q[2], q[3])
			KitProps.tape(g, 17, mid.y - 55, 3, 110, red[2], k)
			KitProps.tape(g, w - 20, mid.y - 55, 3, 110, red[2], k)
		"fountain":
			var m := KitArt.ramp("mint")
			for q: Array in [[mid.x - 3, 34, 6, mid.y - 34 - 40], [mid.x - 3, mid.y + 40, 6, h - 18 - mid.y - 40], [17, mid.y - 3, mid.x - 17 - 60, 6], [mid.x + 60, mid.y - 3, w - 17 - mid.x - 60, 6]]:
				g.rect(q[0], q[1], q[2], q[3], k)
				if int(q[2]) > int(q[3]):
					g.rect(q[0], q[1] + 1, q[2], q[3] - 2, m[1]).rect(q[0], q[1] + q[3] - 2, q[2], 1, m[0])
				else:
					g.rect(q[0] + 1, q[1], q[2] - 2, q[3], m[1]).rect(q[0] + q[2] - 2, q[1], 1, q[3], m[0])
			_ell(g, f[0], mid.x, mid.y, 86, 60)
			_ell(g, f[1], mid.x, mid.y, 84, 58)
			var rim2 := _ring(mid.x, mid.y, 84, 58)
			for i in rim2.size():
				if (i >> 2) & 1:
					g.put(rim2[i][0], rim2[i][1], m[1])
			_ell(g, m[0], mid.x, mid.y, 58, 40)
			_ell(g, POOL, mid.x, mid.y, 54, 36)
			for p: Array in _ring(mid.x, mid.y, 58, 40):
				g.put(p[0], p[1], m[2])
			var dots := _ring(mid.x, mid.y, 40, 27)
			for i in dots.size():
				if i % 3 == 0:
					g.put(dots[i][0], dots[i][1], m[1])
			# The dais.
			var grey := KitArt.ramp("grey")
			_ell(g, k, mid.x, mid.y + 3, 27, 17)
			_ell(g, grey[1], mid.x, mid.y + 2, 26, 16)
			_ell(g, grey[3], mid.x, mid.y, 26, 15)
			_ell(g, grey[2], mid.x, mid.y, 22, 12)
			var studs := _ring(mid.x, mid.y, 22, 12)
			for i in studs.size():
				if i % 6 == 0:
					g.put(studs[i][0], studs[i][1], m[3])
			for q: Array in [[-117, -66], [117, -66], [-117, 68], [117, 68]]:
				g.rect(mid.x + q[0] - 1, mid.y + q[1] - 5, 3, 11, f[3]).rect(mid.x + q[0] - 5, mid.y + q[1] - 1, 11, 3, f[3])
		"boss":
			if moody:
				_mood(g, cols, rows, ARENA_MOOD)
			var cy := mid.y - 20
			_ell(g, f[0], mid.x, cy, 112, 62)
			_ell(g, f[1], mid.x, cy, 110, 60)
			var rim3 := _ring(mid.x, cy, 110, 60)
			for i in rim3.size():
				g.rect(rim3[i][0] - 1, rim3[i][1], 2, 2, red[2] if (i >> 3) & 1 else k)
			_stamp(g, "elite", mid.x - 28, cy - 28, 8, f[0], f[1])
			KitProps.tape(g, 17, h - 20, w - 34, 3, red[2], k)
			KitProps.tape(g, 17, 36, 3, h - 56, red[2], k)
			KitProps.tape(g, w - 20, 36, 3, h - 56, red[2], k)
			KitProps.cable(g, [[40, 38], [40, 64], [mid.x - 76, cy - 40]], red[1])
			KitProps.cable(g, [[w - 40, 38], [w - 40, 64], [mid.x + 76, cy - 40]], red[1])
			for q: Array in [[-116, 84, 21, 12], [114, 76, 22, 10], [54, -84, 23, 8]]:
				KitProps.corrupt(g, mid.x + q[0], mid.y + q[1], q[2], q[3])


## An icon stamped big on the floor in two floor tones (the mark under the elite and the boss).
static func _stamp(g: KitBuf, name: String, x: int, y: int, s: int, body: Color, eye: Color) -> void:
	var rows: Array = KitProps.ICON[name]
	for j in rows.size():
		for i in String(rows[j]).length():
			var ch := String(rows[j])[i]
			if ch == ".":
				continue
			var col := eye if ch == "w" or ch == "k" else body
			for yy in s:
				for xx in s:
					var px := x + i * s + xx
					var py := y + j * s + yy
					if px >= 0 and py >= 0 and px < g.w and py < g.h:
						g.img.set_pixel(px, py, g.at(px, py).lerp(col, 0.5))


## The coolant's flow marks in the fountain's channels at tick `t`: [[x, y, w, h]] in room art px.
static func flow_marks(cols: int, rows: int, t: int) -> Array:
	var w := cols * 16
	var h := rows * 16
	var mid := middle(cols, rows)
	var out: Array = []
	var span := mid.x - 17 - 60
	for i in 9:
		var o := (i * 20 + t * 2) % maxi(1, span)
		out.append([17 + o, mid.y - 1, 4, 1])
		out.append([w - 21 - o, mid.y, 4, 1])
		if o < mid.y - 34 - 40 - 4:
			out.append([mid.x - 1, 36 + o, 1, 4])
		if o < h - 18 - mid.y - 40 - 4:
			out.append([mid.x, h - 22 - o, 1, 4])
	return out


static func flow_color() -> Color:
	return KitArt.c("mint", 3)


# --- the HUD ----------------------------------------------------------------------------------------

## The key-card slot beside the bits (17 x 11): the card when held; else its outline, gold when
## `want` (a locked door was just tried).
static func key_slot(held: bool, want: bool) -> KitBuf:
	var g := KitBuf.new(17, 11)
	g.rect(0, 0, 17, 11, KitArt.ink())
	if held:
		g.blit(KitArt.sprite("keycard"), 1, 1)
		return g
	var c := KitArt.c("gold", 3) if want else KitArt.c("ink", 4)
	g.rect(2, 2, 13, 1, c).rect(2, 8, 13, 1, c).rect(2, 2, 1, 7, c).rect(14, 2, 1, 7, c).rect(5, 5, 3, 1, c)
	return g


## The boss's health bar (BAR_W + 22 wide): the icon box, the gold frame, the red fill to
## `filled` px of 224 (white at its end), a tick per quarter, the phase mark at `mark` px.
static func boss_bar(filled: int, mark: int, flash: bool) -> KitBuf:
	var g := KitBuf.new(BAR_W + 22, 21)
	var gd := KitArt.ramp("gold")
	var red := KitArt.ramp("red")
	var k := KitArt.ink()
	var x := 18
	g.rect(x, 3, BAR_W, 13, k).rect(x + 1, 4, BAR_W - 2, 11, gd[2]).rect(x + 1, 4, BAR_W - 2, 1, gd[4]).rect(x + 1, 14, BAR_W - 2, 1, gd[0]).rect(x + 3, 6, BAR_W - 6, 7, k)
	g.rect(x + 4, 7, 224, 5, red[0])
	if filled > 0:
		g.rect(x + 4, 7, filled, 5, Color.WHITE if flash else red[2]).rect(x + 4, 7, filled, 1, Color.WHITE if flash else red[4]).rect(x + 4, 11, filled, 1, Color.WHITE if flash else red[1])
		g.rect(x + 4 + maxi(0, filled - 2), 7, mini(2, filled), 5, Color.WHITE)
	for i in range(1, 4):
		g.rect(x + 4 + i * 56, 7, 1, 5, k)
	if mark > 0:
		g.rect(x + 4 + mark - 1, 5, 3, 2, gd[4]).rect(x + 4 + mark, 7, 1, 5, gd[4])
	g.rect(0, 0, 19, 19, k).rect(1, 1, 17, 17, gd[2]).rect(2, 2, 15, 15, k)
	var rows: Array = KitProps.ICON["elite"]
	var map := KitProps._map()
	for j in rows.size():
		for i in String(rows[j]).length():
			var ch := String(rows[j])[i]
			if map.has(ch):
				g.rect(3 + i * 2, 3 + j * 2, 2, 2, map[ch])
	return g


## The boss's name under its bar (M79b: by stage; stage 2's is DEFRAG).
## M111a: on a dark plate (NAME_PAD px each side of the outlined text, one row under it), so it
## reads on any biome's north wall (THE RASTER's light fins hid it). The text stands where it did.
const NAME_PAD := 3

static func boss_name(stage_no := 1, title := "") -> KitBuf:   # M164: `title`, a variant's own boss
	var t := KitArt.text_buf(title if title != "" else boss_title(stage_no), KitArt.c("bone", 4)).outlined(KitArt.ink())
	var b := KitBuf.new(t.w + 2 * NAME_PAD, t.h + 1)
	b.rect(1, 0, b.w - 2, b.h, KitArt.ink()).rect(0, 0, b.w, b.h - 1, KitArt.ink())
	return b.blit(t, NAME_PAD, 0)


static func boss_title(stage_no := 1) -> String:
	if stage_no == 0:
		return BOSS_NAME_0
	if stage_no >= 6:
		return BOSS_NAME_6
	if stage_no == 5:
		return BOSS_NAME_5
	if stage_no == 4:
		return BOSS_NAME_4
	return BOSS_NAME_2 if stage_no == 2 else (BOSS_NAME_3 if stage_no == 3 else BOSS_NAME)


## The small bar under an elite (46 x 5): `filled` px of 44.
static func small_bar(filled: int) -> KitBuf:
	var g := KitBuf.new(46, 5)
	var m := KitArt.ramp("magenta")
	g.rect(0, 0, 46, 5, KitArt.ink()).rect(1, 1, 44, 3, KitArt.c("ink", 2))
	if filled > 0:
		g.rect(1, 1, filled, 3, m[2]).rect(1, 1, filled, 1, m[3]).rect(maxi(1, filled - 1), 1, 2, 3, Color.WHITE)
	return g


## The gold brackets around the key card on the floor (20 x 15).
## M85: a small stage key for the HUD and the door's plate (7 x 3): gold when `lit`, a dim
## outline when not held yet.
static func mini_key(g: KitBuf, x: int, y: int, lit: bool) -> void:
	var rows := [".44....", "4.44444", ".44.4.4"]
	var hi := KitArt.c("gold", 4) if lit else KitArt.c("ink", 4)
	var lo := KitArt.c("gold", 2) if lit else KitArt.c("ink", 3)
	for j in rows.size():
		for i in String(rows[j]).length():
			if String(rows[j])[i] == "4":
				g.put(x + i, y + j, hi if j < 2 else lo)


## M85: the KEY STAGE's key count where the key-card slot stands (the HUD): an ink box with one
## small key per key the door wants (gold once held), then "have/need". `want`: the door was just
## tried without them (the box's rim goes gold, as the key-card slot's does).
static func key_count(have: int, need: int, want: bool) -> KitBuf:
	var label := "%d/%d" % [mini(have, need), need]
	var w := 3 + need * 9 + KitArt.text_width(label) + 2
	var g := KitBuf.new(w, 11)
	g.rect(0, 0, w, 11, KitArt.ink())
	if want:
		g.rect(1, 0, w - 2, 1, KitArt.c("gold", 3)).rect(1, 10, w - 2, 1, KitArt.c("gold", 3))
	for i in need:
		mini_key(g, 2 + i * 9, 4, i < have)
	KitArt.text(g, label, 3 + need * 9, 2, KitArt.c("gold", 4) if have >= need else KitArt.c("bone", 4))
	return g


## M85: the plate on the floor in front of the KEY STAGE's armory door: a plum panel with a gold
## rim, "KEYS" and one small key per key wanted (gold once held), then "have/need"; `open`: the door
## took them (the count turns mint).
static func key_plate(have: int, need: int, open: bool) -> KitBuf:
	var label := "%d/%d" % [mini(have, need), need]
	var w := 6 + KitArt.text_width("KEYS") + 2 + need * 9 + KitArt.text_width(label) + 4
	var g := KitBuf.new(w + 1, 14)
	g.tint(1, 1, w, 13, KitArt.SHADE)
	g.rect(1, 0, w - 2, 13, KitArt.ink()).rect(0, 1, w, 11, KitArt.ink())
	g.rect(1, 1, w - 2, 11, KitArt.c("gold", 2)).rect(2, 2, w - 4, 9, KitArt.c("ink", 1))
	var x := 5
	KitArt.text(g, "KEYS", x, 3, KitArt.c("bone", 3))
	x += KitArt.text_width("KEYS") + 2
	for i in need:
		mini_key(g, x + i * 9, 5, i < have)
	x += need * 9
	var col := KitArt.c("mint", 4) if open else (KitArt.c("gold", 4) if have >= need else KitArt.c("bone", 4))
	KitArt.text(g, label, x, 3, col)
	return g


static func key_brackets() -> KitBuf:
	var g := KitBuf.new(22, 17)
	var c := KitArt.c("gold", 3)
	var k := KitArt.ink()
	for q: Array in [[0, 0, 1, 1], [21, 0, -1, 1], [0, 16, 1, -1], [21, 16, -1, -1]]:
		for i in 5:
			g.put(q[0] + i * q[2], q[1], k)
			g.put(q[0], q[1] + i * q[3], k)
		for i in 4:
			g.put(q[0] + q[2] + i * q[2], q[1] + q[3], c)
			g.put(q[0] + q[2], q[1] + q[3] + i * q[3], c)
	return g


## "+N" and a heart, the restore station's gift floating up.
static func heal_tag(n: int) -> KitBuf:
	var s := "+%d" % n
	var w := KitArt.text_width(s, true)
	var g := KitBuf.new(w + 14, 12)
	g.blit(KitArt.sprite("heart"), 0, 1)
	KitArt.text(g, s, 12, 1, Color.WHITE, true, null, KitArt.ink())
	return g


## A colour of the glitch (the boss's torn pixels on the room): cyan, magenta, white.
static func glitch_color(i: int) -> Color:
	return [KitArt.c("cyan", 3), KitArt.c("magenta", 3), Color.WHITE, KitArt.c("magenta", 2)][posmod(i, 4)]


## The ghost tints of the boss's colour split.
static func split_colors() -> Array:
	return [KitArt.alpha(KitArt.c("cyan", 3), 0.55), KitArt.alpha(KitArt.c("magenta", 3), 0.55)]


## A corrupt zone's colours: its rim while it is telegraphed, its fill while it burns.
static func zone_colors() -> Array:
	return [KitArt.c("magenta", 3), KitArt.alpha(KitArt.c("magenta", 1), 0.55), KitArt.c("cyan", 3), KitArt.alpha(KitArt.c("magenta", 2), 0.8)]


## The charge's telegraphed lane.
static func lane_color(strength: float) -> Color:
	return KitArt.alpha(KitArt.c("red", 3), 0.2 + 0.5 * clampf(strength, 0.0, 1.0))
