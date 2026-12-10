class_name KitSysop
extends RefCounted
## M116.1 (mockup v23, owner 2026-12-10 "build with default"): SYSOP, the AI dev as an old beige
## terminal (26 x 32) sitting on the frame's bottom edge (owner: no dock, a bit bigger); the console line in the bezel
## under the room, where its lines type out (no bubble over the floor). The terminal's base is
## the recompile drive: a slot, and one gold pip per recompile left. Ported from the mockup's
## sysop() shape for shape. Drawn in code; no RNG, no Tuning, no rules.

const BEIGE: Array[String] = ["#5e4a32", "#8a6f4a", "#b89a6a", "#e6d2a4", "#fff4d6"]
const SCREEN := Color(12 / 255.0, 61 / 255.0, 68 / 255.0)        ## #0c3d44: the screen
const SCREEN_TOP := Color(16 / 255.0, 78 / 255.0, 82 / 255.0)    ## #104e52: its top scan line
const SCREEN_DIM := Color(10 / 255.0, 38 / 255.0, 48 / 255.0)    ## #0a2630: dimmed in a fight
const SCREEN_AMBER := Color(58 / 255.0, 42 / 255.0, 8 / 255.0)  ## #3a2a08: the recompile sign's screen
const LCD := Color(6 / 255.0, 34 / 255.0, 42 / 255.0)           ## #06222a: the console line
const LCD_TOP := Color(4 / 255.0, 26 / 255.0, 32 / 255.0)       ## #041a20
const WHITE_HOT := Color.WHITE                    ## the lamp's glint
const W := 26                                     ## the terminal's buffer (x 0 = its centre - 13)
const H := 32                                     ## (y 32 = the y under its base)
const RR_X := 18                                  ## the recompile lamp on the base (5 x 4 in an ink rim), or the count
const RR_Y := H - 6
## The drag arrow over the terminal (9 x 9): "drop it here".
const ARROW: Array[String] = ["..kkkkk..", "..kgggk..", "..kgggk..", "kkkgggkkk", "kgggggggk", ".kgggggk.", "..kgggk..", "...kgk...", "....k...."]
const LCD_X := 18                                 ## the console line's left, from the mascot's centre
const LCD_Y := 2                                  ## its top, from the band's top
const LCD_H := 11
const TEXT_X := 5                                 ## the text's left inside the line
const TEXT_Y := 2

## Faces on the 12 x 8 screen ('#' lit).
const FACES := {
	"happy": ["............", "..##....##..", "..##....##..", "..##....##..", "............", "...#....#...", "....####....", "............"],
	"talk": ["............", "..##....##..", "..##....##..", "..##....##..", "............", "....####....", "....####....", "............"],
	"thinking": ["............", "...##....##.", "...##....##.", "............", "............", "..#..#..#...", "............", "............"],
	"worried": ["...#....#...", "..#......#..", "..##....##..", "..##....##..", "............", "....####....", "...#....#...", "............"],
	"surprised": ["..##....##..", ".#..#..#..#.", ".#..#..#..#.", "..##....##..", "............", ".....##.....", ".....##.....", "............"],
	"combat": ["............", "............", ".####..####.", "..##....##..", "............", "............", "....####....", "............"],
}
## The recompile sign (a cycle arrow), and its other half-turn.
const CYCLE: Array[String] = ["....#####...", "...#....###.", "..#......#..", "..#.........", ".........#..", "..#......#..", ".###....#...", "...#####...."]


static func beige(i: int) -> Color:
	return Color.html(BEIGE[clampi(i, 0, 4)])


static func _box(g: KitBuf, x: int, y: int, w: int, h: int, c: Color) -> void:
	g.rect(x + 1, y, w - 2, h, c).rect(x, y + 1, w, h - 2, c)


## The terminal (W x H). face: a FACES key. st: "" / "held" (a chip is held: the slot lights) /
## "over" (the chip is over it: amber screen, the cycle sign) / "busy" (recompiling: the chip is in
## the drive, the sign turns). n / mx: recompiles left / per stage (the pips; mx 0: none). f: the
## quarter-second tick (0-3): the antenna light, the pips' twinkle, the sign's turn. calm: no blink
## (reduce_flashing). bob: 1 = the head sits one px lower. fight: the antenna light turns red. now:
## a recompile could be used now (false in a fight: the mark dims).
static func body(face: String, st: String, n: int, mx: int, f: int, calm: bool, bob: int, fight: bool, now := true) -> KitBuf:
	var g := KitBuf.new(W, H)
	var k := KitArt.ink()
	var gold := KitArt.ramp("gold")
	var grey := KitArt.ramp("grey")
	var mint := KitArt.ramp("mint")
	var by := H
	# The base: the neck, then the drive.
	g.rect(9, by - 9, 8, 1, k).rect(10, by - 9, 6, 1, beige(2))
	if bob != 0:
		g.rect(9, by - 10, 8, 1, k)
	_box(g, 1, by - 8, 24, 8, k)
	g.rect(2, by - 7, 22, 6, beige(3)).rect(2, by - 7, 22, 1, beige(4)).rect(2, by - 2, 22, 1, beige(2))
	var lit := st == "held" or st == "over"
	g.rect(3, by - 5, 13, 2, k if n > 0 else beige(1))   # spent: the slot is shuttered
	if n > 0 and lit:
		g.rect(4, by - 5, 11, 1, gold[4] if st == "over" and not calm and f % 2 == 1 else gold[3])
	elif n > 0 and now:
		g.rect(4, by - 5, 11, 1, gold[1])   # ready: the open slot glows
	if st == "busy":
		g.rect(5, by - 6, 9, 4, k).rect(6, by - 5, 7, 2, KitArt.c("violet", 2)).rect(7, by - 5, 5, 1, KitArt.c("violet", 3))
		g.put(6, by - 2, gold[3]).put(12, by - 2, gold[3])
	# The recompile lamp: lit gold when one is ready, dim gold while it cannot be used now (a fight),
	# dark once spent. More than one a stage: the count left instead.
	if mx > 0:
		var on := n > 0 and now
		var tones: Array = gold if n > 0 else grey
		if mx > 1:
			KitArt.digits(g, str(n), RR_X + 1, RR_Y - 1, tones[3] if on else tones[1])
		else:
			g.rect(RR_X - 1, RR_Y - 1, 7, 6, k)
			g.rect(RR_X, RR_Y, 5, 4, tones[3] if on else tones[1] if n > 0 else grey[0])
			if on:
				g.rect(RR_X, RR_Y, 2, 1, gold[4] if calm or f != 3 else WHITE_HOT).rect(RR_X, RR_Y + 3, 5, 1, gold[2])
	# The head.
	var y := 1 + bob
	var dim := face == "combat"
	g.rect(16, y, 3, 3, k).put(17, y + 1, KitArt.c("red", 2) if fight else (mint[3] if calm or f < 2 else mint[1])).rect(17, y + 3, 1, 1, k)
	_box(g, 1, y + 4, 24, 18, k)
	g.rect(2, y + 5, 22, 16, beige(3)).rect(2, y + 5, 22, 1, beige(4)).rect(2, y + 5, 1, 15, beige(4))
	g.rect(2, y + 20, 22, 1, beige(2)).rect(23, y + 6, 1, 15, beige(2))
	g.rect(3, y + 6, 20, 12, k)
	var sign := st == "busy" or st == "over"
	g.rect(4, y + 7, 18, 10, SCREEN_DIM if dim else (SCREEN_AMBER if sign else SCREEN))
	if not dim and st == "":
		g.rect(4, y + 7, 18, 1, SCREEN_TOP)
	if sign:
		var rows: Array = CYCLE
		if st == "busy" and f % 2 == 1:
			rows = []
			for j in range(CYCLE.size() - 1, -1, -1):
				rows.append(CYCLE[j].reverse())
		g.grid(rows, {"#": gold[3]}, 7, y + 8)
	else:
		g.grid(FACES.get(face, FACES["happy"]), {"#": mint[1] if dim else mint[3]}, 7, y + 8)
	for x: int in [4, 6, 8]:
		g.put(x, y + 19, beige(2))
	g.rect(20, y + 19, 2, 1, grey[1] if dim else mint[2])
	return g


## The drag arrow (9 x 9): bright when the chip is over the terminal.
static func arrow(over: bool) -> KitBuf:
	var g := KitBuf.new(9, 9)
	g.grid(ARROW, {"k": KitArt.ink(), "g": KitArt.c("gold", 4 if over else 3)})
	return g


## The bezel band under the room (band_w x band_h) with the console line (lcd_w wide) in it. x 0 is
## the room's left edge; the line starts 16 + LCD_X px in.
static func band(band_w: int, band_h: int, lcd_w: int) -> KitBuf:
	var g := KitBuf.new(band_w, band_h)
	g.rect(0, 0, band_w, band_h, KitArt.ink()).rect(0, 0, band_w, 1, KitArt.c("grey", 1))
	g.rect(0, band_h - 1, band_w, 1, KitArt.c("ink", 1))
	var x := 16 + LCD_X
	var y := LCD_Y
	_box(g, x, y, lcd_w, LCD_H, KitArt.c("grey", 1))
	g.rect(x + 1, y + 1, lcd_w - 2, LCD_H - 2, LCD).rect(x + 1, y + 1, lcd_w - 2, 1, LCD_TOP)
	return g


## The console's light (6 x 6): lit while a line shows.
static func led(on: bool) -> KitBuf:
	var g := KitBuf.new(6, 6)
	_box(g, 0, 0, 6, 6, KitArt.c("grey", 1))
	g.rect(1, 1, 4, 4, KitArt.c("mint", 3) if on else KitArt.c("ink", 2))
	if on:
		g.put(1, 1, KitArt.c("mint", 4))
	return g


## The idle console: three dim dots.
static func idle() -> KitBuf:
	var g := KitBuf.new(11, 1)
	for i in 3:
		g.put(1 + i * 4, 0, KitArt.c("mint", 1))
	return g


## A one-glyph badge (7 x 10) over the terminal's shoulder: "!" when the player is hit.
static func badge(glyph: String) -> KitBuf:
	var g := KitBuf.new(7, 10)
	_box(g, 0, 0, 7, 10, KitArt.ink())
	g.rect(1, 1, 5, 8, KitArt.c("gold", 3))
	KitArt.text(g, glyph, 3 if glyph == "!" else 1, 1, KitArt.ink())
	return g
