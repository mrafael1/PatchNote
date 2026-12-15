class_name KitHub
extends RefCounted
## M123 (mockup v34b, "SYSOP's desktop"): the hub's art. What the title's zoom lands on: SYSOP's
## desktop, full frame. Folders are places (TUTORIAL, UPGRADES, DEBUG ROOM down the left; RUN, the
## infected drive, in the middle); SETTINGS and SHUT DOWN are tray buttons in the taskbar. The
## mockup's drawing code (.check/mockups/v34/hub_art.gd and hub.html's fills), ported as it is.
## Laid out for 534 x 300; CardHub centres it in a bigger frame and runs the bars to the edges.
## No RNG (KitArt.hash3), no Tuning, no rules.

const FW := 534
const FH := 300
const FOLDER := Vector2i(44, 34)
const TOOL := Vector2i(18, 18)
const BAR_H := 13                        ## the menu bar
const TASK_Y := 277                      ## the taskbar's top edge (ink), the bar under it
## The RUN drives' windows (M120.1: RUN 1-4 left of RUN 1-7). M120.2: the debug room is a real room (CardTraining).
const QUICK_WIN := Rect2i(134, 50, 158, 122)
const RUN_WIN := Rect2i(310, 50, 158, 122)

## The desktop's own colours (the mockup's).
static func col(name: String) -> Color:
	match name:
		"wall":
			return Color.html("#07262e")
		"ring0":
			return Color.html("#092d35")
		"ring1":
			return Color.html("#0b353d")
		"ring2":
			return Color.html("#0e3f47")
		"dot":
			return Color.html("#0c4a49")
		"black":
			return Color.html("#07060f")
		"screen":
			return Color.html("#0d181e")
		"run_bar":
			return Color.html("#8a2438")
		"run_bar_hi":
			return Color.html("#b8324a")
		"rot0":
			return Color.html("#5a2a7a")
		"rot1":
			return Color.html("#a0306a")
		"rot2":
			return Color.html("#3a1c5a")
		"sector":
			return Color.html("#c8344e")
		"bar":
			return Color.html("#16213a")
		"bar_hi":
			return Color.html("#2a3a5e")
		"pick":
			return Color.html("#2a6fd0")
		"white":
			return Color.html("#e8eef8")
	return KitArt.c("gold", 3)


## A line of the small font with an ink shadow (the desktop's every label).
static func text(s: String, ramp: String, i: int) -> KitBuf:
	return KitArt.text_buf(s, KitArt.c(ramp, i), false, null, KitArt.ink())


## Polish (owner 2026-12-15): a tag as a badge (TUTORIAL's CLEAN): an ink-outlined plate in `ramp`
## (dark fill, a lit top row, a shaded foot) with the label in its light step; 12 px tall.
static func badge(s: String, ramp: String) -> KitBuf:
	var r := KitArt.ramp(ramp)
	var k := KitArt.ink()
	var w := KitArt.text_width(s) + 7
	var b := KitBuf.new(w, 12)
	b.rect(0, 0, w, 12, k).put(0, 0, KitBuf.CLEAR).put(w - 1, 0, KitBuf.CLEAR).put(0, 11, KitBuf.CLEAR).put(w - 1, 11, KitBuf.CLEAR)
	b.rect(1, 1, w - 2, 10, r[0]).rect(1, 1, w - 2, 1, r[2]).rect(1, 10, w - 2, 1, r[1])
	KitArt.text(b, s, 3, 2, r[4], false, null, k)
	return b


## A folder, 44 x 34: a tabbed back, two sheets peeking out, a bevelled front flap with a recessed
## emblem plate and a label strip; a hard shadow under it. Open: the flap is down and the inside
## glows. The RUN folder is infected: violet goo runs down its flap.
static func folder(ramp: String, open: bool, kind: String) -> KitBuf:
	var r := KitArt.ramp(ramp)
	var k := KitArt.ink()
	var bone := KitArt.ramp("bone")
	var b := KitBuf.new(FOLDER.x, FOLDER.y)
	b.tint(3, 30, 40, 4, KitArt.alpha(k, 0.5))
	b.rect(1, 0, 18, 7, k).rect(2, 1, 16, 6, r[2]).rect(2, 1, 16, 1, r[4]).rect(2, 2, 16, 1, r[3]).put(1, 0, KitBuf.CLEAR).put(18, 0, KitBuf.CLEAR)
	b.rect(0, 5, 44, 26, k).rect(1, 6, 42, 24, r[1]).rect(1, 6, 42, 1, r[3]).rect(19, 5, 24, 1, k).put(43, 5, KitBuf.CLEAR).put(0, 5, KitBuf.CLEAR)
	var top := 20 if open else 12
	if open:
		b.rect(2, 8, 40, 13, k).rect(3, 9, 38, 11, KitArt.c("mint", 0))
		b.rect(5, 11, 16, 1, KitArt.c("mint", 3)).rect(5, 14, 26, 1, KitArt.c("mint", 2)).rect(5, 17, 12, 1, KitArt.c("mint", 2)).rect(34, 11, 4, 4, KitArt.c("mint", 4))
	else:
		b.rect(6, 7, 31, 7, k).rect(7, 8, 29, 6, bone[2]).rect(7, 8, 29, 1, bone[3])
		b.rect(9, 4, 30, 9, k).rect(10, 5, 28, 8, bone[4]).rect(12, 7, 16, 1, bone[1]).rect(12, 9, 22, 1, bone[1]).rect(37, 6, 1, 7, bone[2])
	var fh := 31 - top
	b.rect(0, top, 44, fh, k).put(0, top, KitBuf.CLEAR).put(43, top, KitBuf.CLEAR).put(0, 30, KitBuf.CLEAR).put(43, 30, KitBuf.CLEAR)
	b.rect(1, top + 1, 42, fh - 2, r[2]).rect(2, top + 1, 40, 1, r[4]).rect(1, top + 2, 42, 1, r[3]).rect(1, top + 2, 1, fh - 4, r[3]).rect(42, top + 2, 1, fh - 4, r[1])
	b.rect(1, 27, 42, 2, r[1]).rect(2, 29, 40, 1, r[0])
	if not open:
		b.rect(26, 15, 14, 11, r[0]).rect(27, 16, 12, 9, r[1]).rect(27, 24, 12, 1, r[3]).rect(38, 16, 1, 9, r[3])
		b.rect(4, 17, 18, 7, k).rect(5, 18, 16, 5, bone[4]).rect(7, 19, 10, 1, bone[1]).rect(7, 21, 7, 1, bone[1])
		var hi: Color = r[4]
		if kind.begins_with("run"):   # a warning sign
			for i in 4:
				b.rect(32 - i, 17 + i * 2, 2 + i * 2, 2, KitArt.c("gold", 3))
			b.rect(32, 19, 2, 3, k).rect(32, 23, 2, 1, k)
		elif kind == "tutorial":
			# Polish (owner 2026-12-15: "tutorial folder icon is a bit weird"): the mortarboard read as a
			# beige smudge; now a bold "?" (START HERE) in bone, 1 px ink outline, centred on the plate.
			var q: Array[String] = [".###.", "#...#", "....#", "..##.", "..#..", ".....", "..#.."]
			for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
				b.grid(q, {"#": k}, 31 + d.x, 17 + d.y)
			b.grid(q, {"#": KitArt.c("bone", 4)}, 31, 17)
		elif kind == "patch_notes":   # M118: an IC chip on its legs
			b.rect(29, 17, 9, 8, k).rect(30, 18, 7, 6, hi).rect(30, 18, 7, 1, KitArt.c("bone", 4)).put(31, 19, k)
			for i in 3:
				b.put(28, 18 + i * 2, hi).put(38, 18 + i * 2, hi)
		elif kind == "upgrades":   # an arrow up
			b.rect(32, 17, 2, 7, hi).rect(31, 18, 4, 1, hi).rect(30, 19, 6, 1, hi).rect(29, 20, 8, 1, hi)
		else:                      # a target
			b.rect(29, 17, 8, 7, hi).rect(30, 18, 6, 5, r[1]).rect(32, 19, 2, 3, hi)
	if kind.begins_with("run"):
		var goo := KitArt.ramp("violet")
		for d: Array in [[3, 5], [8, 2], [13, 7], [20, 3], [25, 4], [36, 6], [40, 2]]:
			b.rect(d[0], top + 1, 3, d[1], goo[2]).rect(d[0], top + 1, 1, d[1], goo[3]).put(d[0] + 1, top + d[1] + 1, goo[2])
		b.rect(1, top, 42, 2, goo[2]).rect(1, top, 42, 1, goo[3]).rect(15, top + 9, 2, 2, KitArt.c("magenta", 3)).rect(6, 26, 2, 2, KitArt.c("magenta", 2))
	return b


## A tray button, 18 x 18: a bevelled key with a gear (settings) or a power sign (shut down).
static func tool(power: bool, on: bool) -> KitBuf:
	var r := KitArt.ramp("grey")
	var k := KitArt.ink()
	var b := KitBuf.new(TOOL.x, TOOL.y)
	b.rect(0, 0, 18, 18, k).rect(1, 1, 16, 16, r[2] if on else r[1]).rect(1, 1, 16, 1, r[4] if on else r[3]).rect(1, 2, 1, 14, r[3] if on else r[2]).rect(1, 15, 16, 2, r[0]).rect(16, 2, 1, 14, r[0])
	var gear: Array[String] = [".....##.....", ".#..####..#.", ".##########.", "..###..###..", ".###....###.", "####....####", "####....####", ".###....###.", "..###..###..", ".##########.", ".#..####..#.", ".....##....."]
	var pw: Array[String] = [".....##.....", ".....##.....", "..##.##.##..", ".###.##.###.", "###..##..###", "##...##...##", "##........##", "##........##", "###......###", ".###....###.", "..########..", "....####...."]
	b.grid(pw if power else gear, {"#": k}, 3, 4)
	b.grid(pw if power else gear, {"#": KitArt.c("red", 3) if power else KitArt.c("mint", 3)}, 3, 3)
	return b


## The wallpaper for a whole frame: hard rings rising from the bottom-right, a dot grid. (`o`: the
## 534 x 300 layout's offset in the frame.)
static func wallpaper(frame: Vector2i, o: Vector2i) -> KitBuf:
	var b := KitBuf.new(frame.x, frame.y)
	b.rect(0, 0, frame.x, frame.y, col("wall"))
	var c := Vector2i(440, 250) + o
	for ring: Array in [[150, "ring0"], [104, "ring1"], [62, "ring2"]]:
		var r: int = ring[0]
		for y in range(-r, r + 1, 2):
			var w := roundi(sqrt(float(r * r - y * y)) / 2.0) * 2
			b.rect(c.x - w, c.y + y, w * 2, 2, col(ring[1]))
	for y in range(24 + posmod(o.y, 12) - 12, frame.y, 12):
		for x in range(12 + posmod(o.x, 12) - 12, frame.x, 12):
			if y >= 14:
				b.put(x, y, col("dot"))
	return b


## The mouse pointer (an arrow), 8 x 11.
static func pointer() -> KitBuf:
	var rows: Array[String] = ["#", "##", "#.#", "#..#", "#...#", "#....#", "#.....#", "#....###", "#.#..#", "## #..#", "#   ##"]
	var b := KitBuf.new(8, 11)
	for j in rows.size():
		for i in rows[j].length():
			var ch := rows[j][i]
			if ch != " ":
				b.put(i, j, col("black") if ch == "#" else col("white"))
	return b
