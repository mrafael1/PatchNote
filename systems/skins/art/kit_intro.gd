class_name KitIntro
extends RefCounted
## M139 (mockup v47c, owner 2026-12-15: "ok perfect"): the intro's art, the mockup's drawing code
## (.check/mockups/v47/intro.html) ported as it is: the WEBSPIDER browser and its pages, the four new
## desktop files (WEBSPIDER, NOTES.TXT, TRASH, FREE_BITS.EXE clean and cracked), the freeze's
## hourglass and the robot powered off (its shell). CardIntro says what to show; this draws it.
## No RNG, no Tuning, no rules.

const BROWSER := Vector2i(318, 182)          ## the browser's window (its hard shadow adds 3 px)
const BTN := Rect2i(101, 112, 116, 22)        ## DOWNLOAD.EXE, in the browser
const FILE := 20                              ## a desktop file's icon box (the folders are 44)
const FILE_PAD := 3                           ## a file's buffer is this much bigger on every side
const SEARCH := "FREE BITS GENERATOR"
const SPIDER: Array[String] = ["x.x.x", ".xxx.", "xxxxx", ".xxx.", "x...x"]
const HOURGLASS: Array[String] = ["aaaaaaa", "abbbbba", ".abbba.", "..aba..", "..aga..", ".abgba.", "abgggba", "aaaaaaa"]
const SHELL_DIM := Color(0.478, 0.502, 0.580)   ## #7a8094: the powered-off robot's multiply
const RESULTS := [
	["FREE BITS GENERATOR - 100% REAL!", "HTTP://FREE-BITS.BIZ", "CLAIM 9999 BITS NOW. NO VIRUS. TRUST US.", true],
	["IS FREE-BITS.BIZ A SCAM? - BUGTALK", "HTTP://BUGTALK.NET/T/4521", "YES. DO NOT CLICK IT. SERIOUSLY. -ADMIN", false],
	["HOW TO SPOT A VIRUS - SYSOP WIKI", "SPIDER://WIKI/VIRUS", "STEP 1: NEVER DOWNLOAD FREE BITS.", false],
]


## Rows through a letter map with the kit's 1 px ink outline (4 sides) round the filled cells.
static func inked(b: KitBuf, rows: Array, map: Dictionary, x: int, y: int) -> void:
	var k := KitArt.ink()
	for j in rows.size():
		var row: String = rows[j]
		for i in row.length():
			if map.has(row[i]):
				b.put(x + i - 1, y + j, k).put(x + i + 1, y + j, k).put(x + i, y + j - 1, k).put(x + i, y + j + 1, k)
	b.grid(rows, map, x, y)


## Text with the hub's ink shadow (or `shadow` null: none); returns its width.
static func text(b: KitBuf, s: String, x: float, y: float, col: Color, shadow: Variant = KitArt.ink(), big := false) -> int:
	return KitArt.text(b, s, roundi(x), roundi(y), col, big, null, shadow)


## Centred on `cx`.
static func text_c(b: KitBuf, s: String, cx: float, y: float, col: Color, shadow: Variant = KitArt.ink(), big := false) -> int:
	return text(b, s, roundf(cx - KitArt.text_width(s, big) / 2.0), y, col, shadow, big)


## A bevelled plate (the mockup's plate()): ink rim with cut corners, ramp `r` fill, lit top-left.
static func plate(b: KitBuf, x: int, y: int, w: int, h: int, r: Array, lit: bool) -> void:
	var k := KitArt.ink()
	b.rect(x + 1, y, w - 2, h, k).rect(x, y + 1, w, h - 2, k)
	b.rect(x + 1, y + 1, w - 2, h - 2, r[3 if lit else 2]).rect(x + 1, y + 1, w - 2, 1, r[4]).rect(x + 1, y + 1, 1, h - 2, r[4 if lit else 3])
	b.rect(x + 1, y + h - 2, w - 2, 1, r[1]).rect(x + w - 2, y + 1, 1, h - 2, r[1])


## A 1 px frame round (x, y, w, h).
static func frame(b: KitBuf, x: int, y: int, w: int, h: int, c: Color) -> void:
	b.rect(x, y, w, 1, c).rect(x, y + h - 1, w, 1, c).rect(x, y, 1, h, c).rect(x + w - 1, y, 1, h, c)


# --- the desktop's new files ---------------------------------------------------------------------

## File `id`'s icon in a (FILE + 2 FILE_PAD) square buffer (the icon box starts at FILE_PAD).
## exe: `cracked` after the burst (grey, goo, a skull); `bob` lifts its FREE! sticker 1 px.
static func file_icon(id: String, cracked := true, bob := false) -> KitBuf:
	var b := KitBuf.new(FILE + FILE_PAD * 2, FILE + FILE_PAD * 2)
	var x := FILE_PAD
	var y := FILE_PAD
	var screen := KitHub.col("screen")
	match id:
		"web":   # a globe with a spider on its thread
			var cy := KitArt.ramp("cyan")
			inked(b, [".....bbbbbb.....", "...bbccbbbbbb...", "..bccdcbbbebbb..", ".bccccbbbeebbbb.", ".bccbbbbbbbbbba.", "bccbbbeebbbbbbba",
					"bcbbbeeeebbbbbba", "bbbbbbeebbbbbbba", "bbbbbbbbbbbbbbaa", "bbbbbbbbbbbebbaa", ".bbbbbbbbbeeeba.", ".abbbbbbbbbebaa.",
					"..aabbbbbbbbaa..", "...aaabbbbaaa...", ".....aaaaaa....."],
					{"a": cy[1], "b": cy[2], "c": cy[3], "d": cy[4], "e": KitArt.c("mint", 3)}, x + 2, y + 2)
			for j in 7:
				b.put(x + 16, y - 2 + j, KitArt.c("bone", 4))   # the thread
			inked(b, SPIDER, {"x": KitArt.c("grey", 0)}, x + 14, y + 5)
			b.put(x + 15, y + 6, KitArt.c("red", 3)).put(x + 17, y + 6, KitArt.c("red", 3))
		"notes":   # a sheet with a folded corner, a red margin, ruled lines
			var bo := KitArt.ramp("bone")
			inked(b, ["aaaaaaaaaaa...", "abbbbbbbbbac..", "arbbbbbbbbacc.", "arbbbbbbbbaaaa", "arbbbbbbbbbbba", "arllllllllllba",
					"arbbbbbbbbbbba", "arlllllllbbbba", "arbbbbbbbbbbba", "arllllllllllba", "arbbbbbbbbbbba", "arlllllbbbbbba",
					"arbbbbbbbbbbba", "arllllllllbbba", "arbbbbbbbbbbba", "arbbbbbbbbbbba", "aaaaaaaaaaaaaa"],
					{"a": bo[2], "b": bo[4], "c": bo[3], "l": KitArt.c("grey", 2), "r": KitArt.c("red", 3)}, x + 3, y + 1)
		"trash":   # a full bin: lid ajar, ribs, a crumpled sheet out of the top
			var gr := KitArt.ramp("grey")
			inked(b, ["......cc......", ".....cddc.....", "..aaacdcbcbb..", ".abbbbbbbbbbb.", ".aaaaaaaaaaaa.", "..bcbcbcbcbb..",
					"..bcbcbcbcbb..", "..bcbcbcbcbb..", "..bcbcbcbcbb..", "..bcbcbcbcbb..", "..bcbcbcbcbb..", "..bcbcbcbcba..",
					"..abababababa.", "...aaaaaaaa..."], {"a": gr[0], "b": gr[2], "c": gr[3], "d": KitArt.c("bone", 4)}, x + 3, y + 3)
		"exe":
			if not cracked:   # a little window with a gold bit stack and a red FREE! sticker
				inked(b, ["pppppppppppppp", "pPPPPPPPPPPPPp", "ssssssssssssss", "ssggsssssssggs", "sgGGgsssssgGGs", "sgGGgsgggsgGGs",
						"ssggsgGGGgsggs", "ssssssgGGgssss", "ssggsssgggsggs", "sgGGgsssssgGGs", "sgGGgsssssgGGs", "ssggsssssssggs",
						"ssssssssssssss"], {"p": KitArt.c("cyan", 1), "P": KitArt.c("cyan", 3), "s": screen, "g": KitArt.c("gold", 2),
						"G": KitArt.c("gold", 4)}, x + 3, y + 4)
				inked(b, [".r.r.", "rrrrr", ".rwr.", "rrrrr", ".r.r."], {"r": KitArt.c("red", 3), "w": KitArt.c("bone", 4)}, x + 14, y + 1 - (1 if bob else 0))
			else:             # cracked: grey, violet goo, a skull on its screen
				var v := KitArt.ramp("violet")
				inked(b, ["eeeeeeeeeeeeee", "eEEEEEEEEEEEEe", "ssssssssssssss", "ssvsssssssssss", "svvssbbbbbsvss", "ssssbbbbbbbsss",
						"ssssbkbbbkbsss", "ssssbbbkbbbsss", "sssssbbbbbssvs", "ssssssbsbssvvs", "ssvssssssssvss", "svvvssssssssss",
						"ssvsssssssssss"], {"e": KitArt.c("grey", 1), "E": KitArt.c("grey", 2), "s": screen, "v": v[2],
						"b": KitArt.c("bone", 4), "k": screen}, x + 3, y + 4)
				for d: Array in [[4, 3], [10, 2], [14, 4]]:
					b.rect(x + int(d[0]), y + 17, 1, int(d[1]), v[2]).put(x + int(d[0]), y + 17 + int(d[1]), v[3])
	return b


## Polish (owner 2026-12-15: "notes & trash should open instead of mascot talking"): a file's own
## window. NOTES.TXT a notepad (bone page, red margin, SYSOP's to-do, one item struck out); TRASH a
## file list (BALANCE_PATCH_FINAL_2.ZIP). The hub's window style: a bar with the title and a close
## box, an ink frame, a hard shadow (the buffer is the window + 3 px).
const NOTES_WIN := Vector2i(156, 104)
const TRASH_WIN := Vector2i(220, 74)
const TODO: Array[String] = ["TO DO:", "1. BACK UP.", "2. NEVER CLICK ADS.", "3. NEVER CLICK ADS!!", "4. FEED THE UNIT.", "5. FREE BITS?"]


static func file_window(id: String) -> KitBuf:
	var size := NOTES_WIN if id == "notes" else TRASH_WIN
	var w := size.x
	var h := size.y
	var b := KitBuf.new(w + 3, h + 3)
	var k := KitArt.ink()
	var bone := KitArt.ramp("bone")
	var grey := KitArt.ramp("grey")
	b.rect(3, 3, w, h, KitHub.col("black"))
	b.rect(0, 0, w, 14, KitHub.col("bar")).rect(0, 0, w, 1, KitHub.col("bar_hi"))
	text(b, "NOTES.TXT - NOTEPAD" if id == "notes" else "TRASH", 5, 2, bone[4])
	b.rect(w - 13, 3, 9, 9, KitHub.col("black")).rect(w - 11, 7, 5, 1, KitHub.col("white"))
	if id == "notes":
		b.rect(0, 14, w, h - 14, bone[4])
		b.rect(12, 14, 1, h - 14, KitArt.c("red", 3))
		for i in TODO.size():
			var y := 17 + i * 14
			b.rect(1, y + 11, w - 2, 1, KitArt.c("grey", 3))
			var col: Color = KitArt.c("red", 2) if i == 3 else k
			var tw := text(b, TODO[i], 17, y + 1, col, null)
			if i == TODO.size() - 1:   # struck out
				b.rect(16, y + 5, tw + 2, 1, KitArt.c("red", 3))
	else:
		b.rect(0, 14, w, h - 14, KitHub.col("screen"))
		b.rect(0, 14, w, 12, grey[1]).rect(0, 25, w, 1, k)
		text(b, "NAME", 6, 15, grey[4])
		text(b, "SIZE", w - 34, 15, grey[4])
		# the zip: a little grey sheet with a zipper
		inked(b, ["aaaaaa.", "abzbbab", "abbzbbb", "abzbbbb", "abbzbbb", "abzbbbb", "abbbbbb", "aaaaaaa"],
				{"a": grey[1], "b": grey[3], "z": KitArt.c("gold", 3)}, 6, 30)
		text(b, "BALANCE_PATCH_FINAL_2.ZIP", 18, 30, bone[4])
		text(b, "13 KB", w - 34, 30, grey[3])
		b.rect(0, h - 14, w, 1, grey[1])
		text(b, "1 ITEM. ESTIMATED BALANCE: NONE.", 6, h - 12, grey[3])
	frame(b, 0, 0, w, h, KitHub.col("black"))
	return b


## The freeze's hourglass (9 x 10 with its outline; draw at the pointer - (4, 5)).
static func hourglass() -> KitBuf:
	var b := KitBuf.new(9, 10)
	inked(b, HOURGLASS, {"a": KitArt.c("bone", 4), "b": KitArt.c("bone", 2), "g": KitArt.c("gold", 3)}, 1, 1)
	return b


## The robot powered off: its own pixels, colour drained and dimmed (the ink stays ink).
static func shell(f: int, flip: bool) -> KitBuf:
	return KitArt.sprite("player", f, false, flip).mapped(func(c: Color, _x: int, _y: int) -> Color:
		var l := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
		return Color(l * SHELL_DIM.r, l * SHELL_DIM.g, l * SHELL_DIM.b, c.a))


# --- the browser -------------------------------------------------------------------------------

## The browser in state `st` (CardIntro.browser_state), BROWSER + its 3 px shadow. Keys: page
## (home | load | results | scam), typed, caret, search_down, load_n, shown, hot, visited, bands,
## flash, bit_f, pulse, down, dl (-1: not downloading, else 0..1), status.
static func browser(st: Dictionary) -> KitBuf:
	var w := BROWSER.x
	var h := BROWSER.y
	var b := KitBuf.new(w + 3, h + 3)
	var k := KitArt.ink()
	var bone := KitArt.ramp("bone")
	var grey := KitArt.ramp("grey")
	var page := String(st.page)
	b.rect(3, 3, w, h, KitHub.col("black"))
	b.rect(0, 0, w, h, bone[3])
	# The title bar.
	b.rect(0, 0, w, 14, KitHub.col("bar")).rect(0, 0, w, 1, KitHub.col("bar_hi"))
	inked(b, [".ccc.", "cddcc", "ccccc", "ccccc", ".ccc."], {"c": KitArt.c("cyan", 2), "d": KitArt.c("cyan", 4)}, 5, 4)
	var title := "WEBSPIDER" if page == "home" else ("FREE BITS!!! - WEBSPIDER" if page == "scam" or bool(st.get("scam_load", false)) else "FREE BITS GENERATOR - SEARCH")
	text(b, title, 14, 2, bone[4])
	b.rect(w - 13, 3, 9, 9, KitHub.col("black")).rect(w - 11, 7, 5, 1, KitHub.col("white"))
	b.rect(w - 24, 3, 9, 9, KitHub.col("black")).rect(w - 22, 9, 5, 1, KitHub.col("white"))
	# The toolbar: back, forward, the address field.
	b.rect(0, 14, w, 16, grey[2]).rect(0, 14, w, 1, grey[3]).rect(0, 29, w, 1, grey[1])
	inked(b, ["..a", ".aa", "aaa", ".aa", "..a"], {"a": bone[4]}, 6, 19)
	inked(b, ["a..", "aa.", "aaa", "aa.", "a.."], {"a": grey[1]}, 14, 19)
	b.rect(24, 17, w - 30, 11, KitHub.col("black")).rect(25, 18, w - 32, 9, KitHub.col("screen"))
	var addr := "SPIDER://HOME" if page == "home" else ("HTTP://FREE-BITS.BIZ/CLAIM" if page == "scam" or bool(st.get("scam_load", false)) else "SPIDER://SEARCH?Q=FREE+BITS+GENERATOR")
	text(b, addr, 28, 18, KitArt.c("mint", 3), null)
	# The page.
	var px := 1
	var py := 30
	var pw := w - 2
	var ph := h - 42
	b.rect(px, py, pw, ph, bone[4])
	match page:
		"home":
			text_c(b, "WEBSPIDER", w / 2.0 + 8, py + 26, KitArt.c("cyan", 2), KitArt.c("cyan", 0), true)
			inked(b, SPIDER, {"x": grey[0]}, w / 2 - 50, py + 28)
			b.rect(59, py + 48, 200, 14, k).rect(60, py + 49, 198, 12, Color.WHITE)
			var s := SEARCH.substr(0, int(st.typed))
			text(b, s, 63, py + 51, k, null)
			if bool(st.caret):
				b.rect(64 + KitArt.text_width(s), py + 50, 1, 9, k)
			plate(b, 104, py + 70, 50, 14, grey, bool(st.search_down))
			text_c(b, "SEARCH", 129, py + 72, k, null)
			plate(b, 160, py + 70, 54, 14, grey, false)
			text_c(b, "I'M LUCKY", 187, py + 72, k, null)
			text_c(b, "0 BUGS FOUND TODAY. PROBABLY.", w / 2.0, py + 100, grey[2], null)
		"load":
			for i in 8:
				if i <= int(st.load_n):
					b.rect(w / 2 - 32 + i * 8, py + 60, 6, 6, KitArt.c("cyan", 2))
		"results":
			b.rect(8, py + 5, 170, 13, k).rect(9, py + 6, 168, 11, Color.WHITE)
			text(b, SEARCH, 12, py + 7, k, null)
			inked(b, SPIDER, {"x": grey[0]}, 186, py + 8)
			text(b, "3 RESULTS (0.01 S)", 200, py + 7, grey[2], null)
			for i in mini(3, int(st.shown)):
				var r: Array = RESULTS[i]
				var ry := py + 26 + i * 34
				var tx := 10
				if bool(r[3]):
					plate(b, tx, ry, 17, 11, KitArt.ramp("gold"), false)
					text_c(b, "AD", tx + 9, ry + 1, k, null)
					tx += 21
				var tcol := KitArt.c("violet", 2) if i == 0 and bool(st.visited) else KitArt.c("cyan", 1)
				var tw := text(b, String(r[0]), tx, ry + 1, tcol, null)
				if i == 0 and bool(st.hot):
					b.rect(tx, ry + 10, tw, 1, tcol)
				text(b, String(r[1]), 10, ry + 11, KitArt.c("mint", 1), null)
				text(b, String(r[2]), 10, ry + 21, grey[1], null)
		"scam":
			var fl := bool(st.flash)
			var red := KitArt.ramp("red")
			var gold := KitArt.ramp("gold")
			b.rect(px, py, pw, 22, gold[3] if fl else red[2]).rect(px, py + 21, pw, 1, gold[1] if fl else red[0])
			text_c(b, "CONGRATULATIONS!", w / 2.0, py + 6, red[2] if fl else gold[4], gold[1] if fl else red[0], true)
			if int(st.bands) >= 2:
				text_c(b, "YOU ARE OUR 1,000,000TH VISITOR!", w / 2.0, py + 27, k, null)
				text_c(b, "CLAIM 9999 FREE BITS NOW!", w / 2.0, py + 41, red[2], red[0], true)
				var bf := int(st.bit_f)
				for i in 3:
					b.blit(KitArt.sprite("bit", (bf + i) % 4), 14 + i * 12, py + 58 + (i % 2) * 6)
					b.blit(KitArt.sprite("bit", (bf + i + 2) % 4), w - 26 - i * 12, py + 58 + (i % 2) * 6)
			if int(st.bands) >= 3:
				var down := 1 if bool(st.down) else 0
				if bool(st.pulse):
					b.rect(BTN.position.x - 2, BTN.position.y - 2, BTN.size.x + 4, BTN.size.y + 4, gold[4])
				plate(b, BTN.position.x, BTN.position.y + down, BTN.size.x, BTN.size.y - down, KitArt.ramp("mint"), false)
				text_c(b, "DOWNLOAD.EXE", BTN.position.x + BTN.size.x / 2.0, BTN.position.y + 6 + down, bone[4], KitArt.c("mint", 0), true)
				text_c(b, "100% SAFE. NOT A VIRUS.", w / 2.0, BTN.position.y + 27, grey[2], null)
				b.rect(6, py + 100, 64, 26, k).rect(7, py + 101, 62, 24, KitArt.c("violet", 1))   # a side ad
				text_c(b, "HOT BUGS", 38, py + 103, gold[4])
				text_c(b, "NEAR YOU", 38, py + 113, bone[4])
				b.rect(w - 72, py + 104, 66, 18, k).rect(w - 71, py + 105, 64, 16, gold[2])
				text_c(b, "ONLY 3 LEFT", w - 39, py + 108, k, null)
	# The status bar.
	b.rect(0, h - 12, w, 12, grey[2]).rect(0, h - 12, w, 1, grey[1])
	var dl := float(st.dl)
	if dl >= 0.0:
		text(b, "DOWNLOADING FREE_BITS.EXE", 4, h - 11, k, null)
		b.rect(150, h - 9, 100, 6, k).rect(151, h - 8, floori(dl * 49.0) * 2, 4, KitArt.c("mint", 3))
		text(b, "%d%%" % floori(dl * 100.0), 256, h - 11, k, null)
	else:
		text(b, String(st.status), 4, h - 11, k, null)
	frame(b, 0, 0, w, h, KitHub.col("black"))
	return b
