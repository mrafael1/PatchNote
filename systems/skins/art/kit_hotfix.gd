class_name KitHotfix
extends RefCounted
## M137: the HOTFIX legendary's PATCH NOTES card and its room tag, in the patch-notes look of the
## CODEX's WHAT'S NEW card (KitBoard.news): a cream sheet, an ink rim, a folded corner, a red version
## tag, a dotted rule, each line a keyed row (its key cap, a kind tag, the words, a cost in red). The
## lucky line wears a gold frame and Lucky Charm's clover. Presentation only: the lines come in
## `rows` ([{kind, text, cost, lucky}], CardHotfix.rows_of); no RNG, nothing of the run's rules.

const W := 300
const ROW_Y := 42                 ## the first line's top
const ROW_H := 30                 ## a line's pitch (its row is ROW_H - 4 tall)
const FOOT := 24
const KIND := {"nerf": ["NERF", "red"], "removal": ["REMOVED", "violet"], "trade": ["TRADE", "cyan"]}


## The card's height for `rows` lines, with or without the room rule's line.
static func height(n: int, rule: bool) -> int:
	return ROW_Y + n * ROW_H + (14 if rule else 0) + FOOT


## Row `i`'s rect (clicks), in the card's px.
static func row_rect(i: int) -> Rect2i:
	return Rect2i(10, ROW_Y + i * ROW_H, W - 20, ROW_H - 4)


## The card: `ver` ("V1.2.3"), the lines, the room's Mutation rule ("" none) and its danger, the
## line under the cursor `sel`.
static func card(rows: Array, ver: String, rule: String, danger: int, sel: int) -> KitBuf:
	var n := rows.size()
	var h := height(n, rule != "")
	var b := KitBuf.new(W + 4, h + 5)
	var k := KitArt.ink()
	var bone := KitArt.ramp("bone")
	b.tint(4, 5, W, h, KitArt.alpha(k, 0.5))
	b.rect(1, 0, W - 2, h + 2, k).rect(0, 1, W, h, k)
	b.rect(1, 1, W - 2, h, bone[3]).rect(1, 1, W - 2, 1, bone[4]).rect(1, h, W - 2, 1, bone[2]).rect(W - 2, 1, 1, h, bone[2])
	b.rect(W - 8, 1, 7, 7, k).rect(W - 8, 7, 7, 1, bone[2]).rect(W - 9, 1, 1, 7, bone[2])   # the folded corner
	KitLinks.blit_s(b, KitArt.text_buf("HOTFIX", k), 13, 10, 2)
	KitArt.text(b, "PATCH NOTES FOR THIS ROOM", 92, 17, bone[1])
	var vw := KitArt.text_width(ver) + 8
	var vx := W - 16 - vw
	b.rect(vx - 1, 13, vw + 2, 13, k).rect(vx, 14, vw, 11, KitArt.c("red", 1)).rect(vx, 14, vw, 1, KitArt.c("red", 2))
	KitArt.text(b, ver, vx + 4, 15, bone[4])
	for x in range(13, W - 12, 3):
		b.rect(x, 34, 2, 1, bone[2])
	for i in n:
		_row(b, i, rows[i], i == sel)
	var y := ROW_Y + n * ROW_H
	if rule != "":
		var rx := 16 + KitArt.text(b, "ROOM RULE:", 16, y + 1, bone[1]) + 4
		rx += KitArt.text(b, rule, rx, y + 1, KitArt.c("red", 1)) + 5
		for d in danger:
			var sx := rx + d * 7
			b.rect(sx + 2, y + 2, 1, 5, KitArt.c("red", 2)).rect(sx, y + 4, 5, 1, KitArt.c("red", 2)).rect(sx + 1, y + 3, 3, 3, KitArt.c("red", 2))
		y += 14
	var foot := Mobile.copy("PRESS 1 / 2 / 3 OR CLICK A LINE", "TAP A LINE")
	KitArt.text(b, foot, W / 2 - KitArt.text_width(foot) / 2, y + 6, bone[1])
	return b


## One line: its row, key cap, kind tag, words and cost; the lucky one framed in gold with a clover.
static func _row(b: KitBuf, i: int, row: Dictionary, on: bool) -> void:
	var k := KitArt.ink()
	var bone := KitArt.ramp("bone")
	var g := KitArt.ramp("gold")
	var r := row_rect(i)
	var x := r.position.x
	var y := r.position.y
	var luck := bool(row.get("lucky", false))
	if luck:
		b.rect(x - 2, y - 2, r.size.x + 4, r.size.y + 4, k).rect(x - 1, y - 1, r.size.x + 2, r.size.y + 2, g[2]).rect(x - 1, y - 1, r.size.x + 2, 1, g[4])
	b.rect(x, y, r.size.x, r.size.y, k if on else bone[2])
	b.rect(x + 1, y + 1, r.size.x - 2, r.size.y - 2, bone[4] if on else bone[3])
	if on:
		b.rect(x + 1, y + 1, r.size.x - 2, 1, KitArt.c("bone", 4)).rect(x + 1, y + r.size.y - 2, r.size.x - 2, 1, bone[2])
	# The key cap.
	var gr := KitArt.ramp("grey")
	var kx := x + 6
	var ky := y + 6
	b.rect(kx, ky, 13, 14, k).rect(kx + 1, ky + 1, 11, 10, gr[3] if not on else g[3]).rect(kx + 1, ky + 1, 11, 1, gr[4] if not on else g[4]).rect(kx + 1, ky + 11, 11, 2, gr[1] if not on else g[1])
	KitArt.text(b, str(i + 1), kx + 7 - KitArt.text_width(str(i + 1)) / 2 - 1, ky + 2, k)
	# The kind tag.
	var kind: Array = KIND.get(String(row.get("kind", "")), ["NOTE", "grey"])
	var kr := KitArt.ramp(String(kind[1]))
	var tw := 50
	var tx := x + 25
	b.rect(tx, y + 7, tw, 12, k).rect(tx + 1, y + 8, tw - 2, 10, kr[1]).rect(tx + 1, y + 8, tw - 2, 1, kr[3])
	KitArt.text(b, String(kind[0]), tx + tw / 2 - KitArt.text_width(String(kind[0])) / 2, y + 9, kr[4])
	# The words, and a trade's cost under them.
	var cost := String(row.get("cost", ""))
	var wx := tx + tw + 7
	if cost == "":
		KitArt.text(b, String(row.get("text", "")), wx, y + 9, k)
	else:
		KitArt.text(b, String(row.get("text", "")), wx, y + 3, KitArt.c("mint", 0))
		var cx := wx + KitArt.text(b, "COST:", wx, y + 14, KitArt.c("red", 1)) + 4
		KitArt.text(b, cost, cx, y + 14, KitArt.c("red", 1))
	if luck:
		KitCard.clover(b, x + r.size.x - 18, y + 6)
		var lt := "LUCKY"
		KitArt.text(b, lt, x + r.size.x - 22 - KitArt.text_width(lt), y + 9, g[1])
	if on:
		# The pointer: an ink chevron in the margin.
		for j in 5:
			b.rect(x - 7 + j, y + r.size.y / 2 - 4 + j, 1, 9 - 2 * j, k)


## The line's tag in the room while the line holds: HOTFIX, the kind, the words, and a trade's cost
## on a second line; a gold rim when lucky. `left`: what a REMOVED "hit" line still stops (-1:
## nothing to show). `ver` names the card it came from (not drawn: the tag stays short).
static func tag(_ver: String, row: Dictionary, left := -1) -> KitBuf:
	var k := KitArt.ink()
	var bone := KitArt.ramp("bone")
	var kind: Array = KIND.get(String(row.get("kind", "")), ["NOTE", "grey"])
	var kr := KitArt.ramp(String(kind[1]))
	var text := String(row.get("text", ""))
	var cost := String(row.get("cost", ""))
	if left >= 0:
		text += " (%d LEFT)" % left
	var hw := KitArt.text_width("HOTFIX")
	var kw := KitArt.text_width(String(kind[0])) + 6
	var lead := 5 + hw + 4 + kw + 5
	var w := maxi(lead + KitArt.text_width(text), lead + KitArt.text_width("COST: " + cost) if cost != "" else 0) + 6
	var h := 15 if cost == "" else 25
	var b := KitBuf.new(w + 2, h + 2)
	var luck := bool(row.get("lucky", false))
	b.tint(2, 2, w, h, KitArt.alpha(k, 0.45))
	b.rect(0, 0, w, h, k)
	if luck:
		b.rect(1, 1, w - 2, h - 2, KitArt.c("gold", 2)).rect(1, 1, w - 2, 1, KitArt.c("gold", 4))
	b.rect(2, 2, w - 4, h - 4, bone[3]).rect(2, 2, w - 4, 1, bone[4])
	var x := 5
	x += KitArt.text(b, "HOTFIX", x, 3, KitArt.c("red", 1)) + 4
	b.rect(x, 3, kw, 9, kr[1])
	KitArt.text(b, String(kind[0]), x + 3, 3, kr[4])
	KitArt.text(b, text, lead, 3, k if cost == "" else KitArt.c("mint", 0))
	if cost != "":
		var cx := lead + KitArt.text(b, "COST:", lead, 13, KitArt.c("red", 1)) + 4
		KitArt.text(b, cost, cx, 13, KitArt.c("red", 1))
	return b
