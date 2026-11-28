class_name AutoPaint
extends RefCounted
## M48.6e: the painter for AutoArt's grids (PLAN 0.9.2, the Auto dock and the level-up cards),
## as ArcadePaint is for Arcade's: each piece is baked once into a small texture, one texel per
## art pixel, and the cabinet draws it scaled to its art px with no filtering. Pieces: a dock
## cartridge (the body by kind, the art window with the gun's or the passive's icon, the six
## level LEDs, the rare crown, the MAX tag; the evolved one's crown, rate and name plate; an
## empty slot's plus), the HOTFIX slip, a card's art window for the Auto kinds the arcade kit
## lacks (a passive with no splash, the evolution on its forge flames, the two fillers), the
## EVOLVED stamp and the gem.
##
## Pictures the guns kit has no grid for (Area, Supernova, Thunderclap, the fillers) come from
## CardArt's level-up grids (M50.4b), drawn 2x with an ink outline on the kit's backdrop.
## Colours are the kits' hexes (CabinetArt.hex). Presentation only: no RNG, no Tuning, no
## rules. No image file.

const INK := ArcadePaint.INK
const W := 30                  ## a cartridge (28 + its 1 px margins)
const W_EVO := 46              ## the evolved one
const H := 41
const BY := 6                  ## the body's top (head-room for the tags and the crown)
const NAME_Y := 26             ## the name row's top (7 art px tall)
const NAME_Y_EVO := 27
const LED_MINT := "#6cf0c2"
const LED_GOLD := "#ffd84a"
const LED_PINK := "#ff6b8a"
const LED_OFF := "#2a1d3a"
const NAME_PAPER := "#f3e2b8"  ## a common cartridge's name; ink on the gold and the peach ones
const EMPTY_MARK := "#4e3866"
const EMPTY_TEXT := "#8a76a8"
const RATE_LAUNCH := "#fff0a0"
const RATE_NERFED := "#ffc0d0"
const HOTFIX_INK := "#c0503c"
const EVO_TEXT := "#ff6b5a"    ## the evolve card's parents line
## The small flying cards of the two Auto tiers: [main, light, shade] (the page's miniCard).
const MINI := {&"passive": ["#ffd8c4", "#fff4ec", "#d08a6a"], &"evo": ["#ff8a1c", "#ffd27a", "#b8460e"]}
## The flat backdrop behind a picture the kit has no backdrop for.
const BACKDROP := {&"area": ["rings", "#7a4a22", "#a0642e"], &"hp": ["disc", "#7a2a3a", "#a03a4a"],
		&"boost": ["burst", "#6a5220", "#8a6e2a"]}


static func _texture(key: String, make: Callable) -> ImageTexture:
	return ArcadePaint.texture("auto:" + key, make)


## CardArt's grid for `key` as a ramp of hexes: [grid, ramp] ([] none). Weapons by icon.
static func _card_grid(key: StringName) -> Array:
	var g: Variant = CardArt.GLYPHS.get(key, CardArt.GUNS.get(key))
	if g == null:
		return []
	var ramp := {}
	var legend: Dictionary = g[1]
	for ch: String in legend:
		ramp[ch] = "#" + CardArt.c(legend[ch]).to_html(false)
	return [g[0], ramp]


## Paints CardArt's grid `key` `scale`x with a 1 px ink outline, centred on (cx, cy).
static func _card_pic(img: Image, key: StringName, cx: int, cy: int, scale: int) -> bool:
	var gr := _card_grid(key)
	if gr.is_empty():
		return false
	var grid: Array = gr[0]
	var big: Array = []
	for row: String in grid:
		var r := ""
		for ch in row:
			r += ch.repeat(scale)
		for k in scale:
			big.append(r)
	var w := String(big[0]).length()
	var h := big.size()
	var x := cx - (w >> 1)
	var y := cy - (h >> 1)
	var ink := {}
	for ch: String in gr[1]:
		ink[ch] = INK
	for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		ArcadePaint.blit(img, big, ink, x + d.x, y + d.y)
	ArcadePaint.blit(img, big, gr[1], x, y)
	return true


## The 20x14 icon for `id` at (x, y): the guns kit's, else CardArt's at 1x outlined.
static func _icon(img: Image, id: StringName, x: int, y: int) -> void:
	if ArcadeArt.ICON.has(id):
		ArcadePaint.blit(img, ArcadeArt.ICON[id], ArcadeArt.GUN_RAMP, x, y, "z")
		return
	var key := id
	var w := WeaponDB.get_weapon(id)
	if w != null and not CardArt.GUNS.has(key):
		key = w.icon
	if not _card_pic(img, key, x + 10, y + 7, 1) and w != null and w.base != &"":
		_icon(img, w.base, x, y)   # an evolution the kits have no picture for: its base gun


static func _tag(img: Image, t: String, x: int, y: int, bg: String, fg: String) -> int:
	var w := ArcadePaint.text_w(t) + 4
	ArcadePaint.box(img, x, y, w, 9, INK)
	ArcadePaint.box(img, x + 1, y + 1, w - 2, 7, bg)
	ArcadePaint.text(img, t, x + 2, y + 2, fg)
	return w


# --- The dock's cartridges ----------------------------------------------------------------------

## A cartridge's width in art px by kind.
static func tile_w(kind: StringName) -> int:
	return W_EVO if kind == &"evo" else W


## A cartridge (W or W_EVO x H) without its name (the dock writes it in the pixel font). `t`:
## {kind: &"weapon" / &"pas" / &"evo" / &"empty" / &"empty_pas", id, rank, rare, rate (the
## evolved one's "30/S"), nerfed, phase (the evolved stripes, 0..4)}.
static func tile_tex(t: Dictionary) -> ImageTexture:
	var kind: StringName = t.get("kind", &"weapon")
	var key := "tile:%s:%s:%d:%s:%s:%s:%d" % [kind, t.get("id", &""), int(t.get("rank", 0)), t.get("rare", false),
			t.get("rate", ""), t.get("nerfed", false), int(t.get("phase", 0))]
	return _texture(key, func() -> Image: return _tile(t))


static func _tile(t: Dictionary) -> Image:
	var kind: StringName = t.get("kind", &"weapon")
	var wide := kind == &"evo"
	var bw := 44 if wide else 28
	var img := ArcadePaint.canvas(bw + 2, H)
	var lv := int(t.get("rank", 0))
	match kind:
		&"evo":
			var e: Dictionary = AutoArt.TILE[&"evo"]
			var frames: Array = e.frames
			ArcadePaint.blit(img, frames[posmod(int(t.get("phase", 0)), frames.size())], e.ramp, 1, BY)
		&"weapon":
			var w: Dictionary = AutoArt.TILE[&"weapon_rare" if bool(t.get("rare", false)) else &"weapon"]
			ArcadePaint.blit(img, w.grid, w.ramp, 1, BY)
		_:
			var b: Dictionary = AutoArt.TILE[kind]
			ArcadePaint.blit(img, b.grid, b.ramp, 1, BY)
	if kind == &"empty" or kind == &"empty_pas":
		ArcadePaint.box(img, 1 + (bw >> 1) - 2, BY + 8, 5, 1, EMPTY_MARK)
		ArcadePaint.box(img, 1 + (bw >> 1), BY + 6, 1, 5, EMPTY_MARK)
		return img
	var pas := kind == &"pas"
	var wx := 4 if wide or pas else 3
	var ww := bw - (6 if wide or pas else 4)
	var wy := BY + (4 if pas else 2)
	var wh := 17 if pas else 18
	ArcadePaint.box(img, wx, wy, ww, wh, INK)
	ArcadePaint.box(img, wx + 1, wy + 1, ww - 2, wh - 2, "#2a1d3a")
	ArcadePaint.box(img, wx + 2, wy + 2, ww - 4, wh - 5, "#3a2a4f")
	ArcadePaint.box(img, wx + 1, wy + wh - 2, ww - 2, 1, "#5a4176")
	_icon(img, t.get("id", &""), wx + 2 if wide else wx + ((ww - 20) >> 1), wy + (1 if pas else 2))
	if wide:
		ArcadePaint.box(img, 3, BY + 21, bw - 4, 9, INK)
		var cr: Dictionary = CabinetArt.ORN[&"crown"]
		ArcadePaint.blit(img, cr.grid, cr.ramp, 1 + ((bw - 13) >> 1), 0)
		var rate := String(t.get("rate", ""))
		if rate != "":
			ArcadePaint.text(img, rate, wx + ww - 9, wy + 4, RATE_NERFED if bool(t.get("nerfed", false)) else RATE_LAUNCH, 1)
		ArcadePaint.text(img, "MAX", wx + ww - 9, wy + 10, LED_MINT, 1)
		return img
	var on := LED_PINK if pas else (LED_GOLD if lv >= 6 else LED_MINT)
	var lx := 1 + ((bw - 23) >> 1)
	ArcadePaint.box(img, lx - 1, BY + 28, 25, 4, INK)
	for k in 6:
		ArcadePaint.box(img, lx + k * 4, BY + 29, 3, 2, on if k < lv else LED_OFF)
	if bool(t.get("rare", false)):
		var cs: Dictionary = CabinetArt.ORN[&"crown_s"]
		ArcadePaint.blit(img, cs.grid, cs.ramp, 19, BY - 3)
	if lv >= 6 and not pas:
		_tag(img, "MAX", 0, 0, LED_GOLD, INK)
	return img


## The HOTFIX slip (29x9): paper with the red word, on the bottom-right of a nerfed cartridge.
static func hotfix_tex() -> ImageTexture:
	return _texture("hotfix", func() -> Image:
		var img := ArcadePaint.canvas(29, 9)
		ArcadePaint.box(img, 0, 0, 29, 9, INK)
		ArcadePaint.box(img, 1, 1, 27, 7, ArcadePaint.SLIP)
		ArcadePaint.text(img, "HOTFIX", 3, 2, HOTFIX_INK)
		return img)


## A 3x5 tag plate alone (READY on a cartridge's top edge, the dock's hint chip).
static func tag_tex(t: String, bg: String, fg := INK) -> ImageTexture:
	return _texture("tag:%s:%s:%s" % [t, bg, fg], func() -> Image:
		var img := ArcadePaint.canvas(ArcadePaint.text_w(t) + 4, 9)
		_tag(img, t, 0, 0, bg, fg)
		return img)


## The gem (5x5) that flies into the XP bar.
static func gem_tex() -> ImageTexture:
	return ArcadePaint.grid_tex("auto:gem", AutoArt.GEM, AutoArt.GEM_RAMP)


## The EVOLVED! stamp (72x16).
static func evolved_tex() -> ImageTexture:
	var b: Dictionary = AutoArt.BANNER_EVOLVED
	return ArcadePaint.grid_tex("auto:evolved", (b.frames as Array)[0], ArcadePaint.fx_ramp(b.ramp))


## The small flying card for a passive or an evolution (ArcadePaint.mini_tex for the others).
static func mini_tex(id: StringName, tier: StringName) -> ImageTexture:
	if not MINI.has(tier):
		return ArcadePaint.mini_tex(id, tier)
	return _texture("mini:%s:%s" % [id, tier], func() -> Image:
		var img := ArcadePaint.canvas(ArcadePaint.MINI_W, ArcadePaint.MINI_H)
		var c: Array = MINI[tier]
		ArcadePaint.box(img, 1, 0, 22, 30, INK)
		ArcadePaint.box(img, 0, 1, 24, 28, INK)
		ArcadePaint.box(img, 1, 1, 22, 28, c[0])
		ArcadePaint.box(img, 1, 1, 22, 1, c[1])
		ArcadePaint.box(img, 1, 1, 1, 28, c[1])
		ArcadePaint.box(img, 1, 28, 22, 1, c[2])
		ArcadePaint.box(img, 22, 1, 1, 28, c[2])
		ArcadePaint.box(img, 2, 3, 20, 16, INK)
		ArcadePaint.box(img, 3, 4, 18, 14, "#2a1d3a")
		var icon := ArcadePaint.canvas(20, 14)
		_icon(icon, id, 0, 0)
		img.blend_rect(icon, Rect2i(1, 0, 18, 14), Vector2i(3, 4))
		ArcadePaint.box(img, 2, 21, 20, 6, INK)
		ArcadePaint.box(img, 4, 23, 10, 1, ArcadePaint.SLIP)
		ArcadePaint.box(img, 4, 25, 6, 1, c[1])
		return img)


# --- Card art windows (58x34) -------------------------------------------------------------------

## The art window of an Auto card: `kind` &"weapon" / &"passive" (the kit's splash, else the
## picture on a backdrop), &"evo" (the evolved gun on the forge's flames; `anim` steps the
## flames, -1 still), &"filler" (`id` hp or boost).
static func art_tex(id: StringName, kind: StringName, anim := 0) -> ImageTexture:
	if kind != &"evo" and ArcadePaint.has_splash(id):
		return ArcadePaint.art_tex(id, false, maxi(0, anim))
	return _texture("art:%s:%s:%d" % [id, kind, anim], func() -> Image:
		var img := ArcadePaint.canvas(ArcadePaint.ART_W, ArcadePaint.ART_H)
		if kind == &"evo":
			_flames(img, maxi(0, anim))
		elif BACKDROP.has(id):
			ArcadePaint._backdrop(img, BACKDROP[id])
		if ArcadePaint.has_splash(id):
			var m: Dictionary = ArcadeArt.SPLASH_META[id]
			ArcadePaint.blit(img, ArcadeArt.SPLASH[id], ArcadeArt.GUN_RAMP, int(m.ox), int(m.oy))
			return img
		var key := id
		var w := WeaponDB.get_weapon(id)
		if w != null and not CardArt.GUNS.has(key):
			key = w.icon
		if not _card_pic(img, key, 29, 16, 2) and w != null and w.base != &"" and ArcadePaint.has_splash(w.base):
			var mb: Dictionary = ArcadeArt.SPLASH_META[w.base]
			ArcadePaint.blit(img, ArcadeArt.SPLASH[w.base], ArcadeArt.GUN_RAMP, int(mb.ox), int(mb.oy))
		return img)


## The forge card's flames along the window's floor (the page's flameArt), at step `tt`.
static func _flames(img: Image, tt: int) -> void:
	var b := ArcadePaint.ART_H
	for x in ArcadePaint.ART_W:
		var h := 6 + ((x * 13 + tt * 7) % 11) % 8 + ((x + tt) % 3)
		ArcadePaint.box(img, x, b - h, 1, h, "#e0461e")
		ArcadePaint.box(img, x, b - h + 2, 1, h - 2, "#ff8a1c")
		if h > 5:
			ArcadePaint.box(img, x, b - h + 5, 1, h - 5, "#ffe066")


# --- The forge under the evolve (the page's forgeEl, 120x60, drawn live) ------------------------

static func _sr(a: float, b: float) -> float:
	var v := sin(a * 12.9898 + b * 78.233) * 43758.5453
	return v - floorf(v)


## The forge's fire and its iron bed as rects in art px (x, y, w, h, hex) at flame height `hh`
## (0..1.3) and step `t`, relative to its 120x60 box.
static func forge_rects(hh: float, t: int) -> Array:
	var out := []
	for i in 60:
		var d := (i - 29.5) / 15.0
		var prof := exp(-d * d)
		var nz := (_sr(i - 1, t) + _sr(i, t) * 2.0 + _sr(i + 1, t)) / 4.0 * 0.6 + _sr(i >> 2, t + 17) * 0.4
		var h := roundi(minf(52.0, hh * 58.0 * prof * (0.35 + 0.65 * nz) + (2.0 if prof > 0.12 and hh > 0.0 else 0.0)))
		if h < 1:
			continue
		var x := i * 2
		var b := 54
		out.append([x, b - h, 2, h, "#b8460e"])
		if h > 3:
			out.append([x, b - roundi(h * 0.74), 2, roundi(h * 0.74), "#ff8a1c"])
		if h > 7:
			out.append([x, b - roundi(h * 0.46), 2, roundi(h * 0.46), "#ffd84a"])
		if h > 13:
			out.append([x, b - roundi(h * 0.2), 2, roundi(h * 0.2), "#fff8ec"])
		if h > 10 and _sr(i + 40, t) > 0.8:
			out.append([x, b - h - 3 - roundi(_sr(i, t + 3) * 5.0), 1, 1, "#ffd84a"])
	out.append([16, 53, 88, 7, INK])
	out.append([17, 54, 86, 5, "#5b4470"])
	out.append([17, 54, 86, 1, "#8a76a8"])
	out.append([17, 58, 86, 1, "#3a2a4f"])
	for k in 5:
		out.append([24 + k * 18, 56, 2, 1, INK])
	return out
