class_name MinimalCards
extends RefCounted
## M66.1: the cabinet's cards, packs and dock pieces in Minimal (the mockup's L.card, L.pack,
## L.cell, L.bar: paper, ink, one colour, a thin line), drawn live as vectors where the Pixel kit
## draws its baked textures. The callers keep their layout: each piece fills the rect the Pixel
## piece would take, so a card is as big, a cartridge as wide, a pack as tall in both looks.
##
## Rarity is a rule inside the frame and a word at the foot, never a banner (the owner's pixel
## rule kept): rare gold, epic violet, fuse a dashed teal, evolve gold, a passive the round-top
## token. The one thing that moves by itself is a rare card's shimmer, off under reduce flashing.
## Presentation only: no RNG, no Tuning, no rules.

## A tier's rule colour (M67: a function, the kit's colours change with the look).
static func tier_rule() -> Dictionary:
	return {&"rare": MinimalArt.GOLD, &"epic": MinimalArt.EPIC, &"fuse": MinimalArt.PLAYER, &"evo": MinimalArt.GOLD}


## A body row's ink by its role (M67: a function, as tier_rule).
static func role_ink() -> Dictionary:
	return {&"pitch": MinimalArt.MUTED, &"warn": MinimalArt.DANGER, &"keep": MinimalArt.PLAYER, &"evo": MinimalArt.WARM}


const SHIMMER_S := 2.4     ## a rare card's shimmer crosses it every this many seconds


# --- Small helpers --------------------------------------------------------------------------------

## Text with its baseline at `base` in the look's sans (`size` screen px).
static func text(ci: CanvasItem, x: float, base: float, t: String, size: int, col: Color, bold := false,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	ci.draw_string(UiTheme.sans_font(bold), Vector2(x, base), t, align, width, maxi(6, size), col)


static func text_w(t: String, size: int, bold := false) -> float:
	return UiTheme.sans_font(bold).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(6, size)).x


## The largest size <= `size` at which `t` fits `width`.
static func fit(t: String, size: int, width: float, bold := false, least := 7) -> int:
	var fs := size
	while fs > least and text_w(t, fs, bold) > width:
		fs -= 1
	return fs


## A small-caps label (the mockup's o.label: upper case, muted unless coloured).
static func label(ci: CanvasItem, x: float, base: float, t: String, size: int, col := MinimalArt.MUTED,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	text(ci, x, base, t.to_upper(), size, col, true, align, width)


static func _fade(c: Color, alpha: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * alpha)


## A dashed closed polyline.
static func dashed_poly(ci: CanvasItem, pts: PackedVector2Array, col: Color, w: float, on: float, off: float) -> void:
	for i in pts.size():
		MinimalArt.dashed_line(ci, pts[i], pts[(i + 1) % pts.size()], col, w, on, off)


## The picture of weapon or item `id`: its own glyph, else its icon's (a weapon's shape key, an
## item's glyph key), else its first letter in a hairline ring. `s` 1 = a 40 px glyph.
static func glyph(ci: CanvasItem, id: StringName, c: Vector2, s: float, alpha := 1.0) -> void:
	var tint := Color(1, 1, 1, alpha)
	if MinimalArt.glyph(ci, id, c, s, tint):
		return
	var w := WeaponDB.get_weapon(id)
	if w != null and w.icon != &"" and MinimalArt.glyph(ci, w.icon, c, s, tint):
		return
	var it := WeaponDB.item(id)
	if it != null and it.icon != &"" and MinimalArt.glyph(ci, it.icon, c, s, tint):
		return
	var t := String(id).left(1).to_upper()
	var fs := maxi(8, roundi(18.0 * s))
	text(ci, c.x - 20.0 * s, c.y + fs * 0.36, t, fs, _fade(MinimalArt.INK, alpha), true, HORIZONTAL_ALIGNMENT_CENTER, 40.0 * s)


## The card outline by kind: a rounded rect, a cartridge (the top-right corner cut), or the
## round-top token (a passive).
static func shape_pts(r: Rect2, kind: StringName, rad: float) -> PackedVector2Array:
	match kind:
		&"cart":
			var n := minf(16.0, r.size.x * 0.16)
			var out := PackedVector2Array([r.position + Vector2(rad, 0), Vector2(r.end.x - n, r.position.y),
					Vector2(r.end.x, r.position.y + n)])
			out.append_array(MinimalArt.arc_pts(r.end - Vector2(rad, rad), rad, 0.0, PI * 0.5, 4))
			out.append_array(MinimalArt.arc_pts(Vector2(r.position.x + rad, r.end.y - rad), rad, PI * 0.5, PI, 4))
			out.append_array(MinimalArt.arc_pts(r.position + Vector2(rad, rad), rad, PI, PI * 1.5, 4))
			return out
		&"token":
			var hw := r.size.x * 0.5
			var out2 := MinimalArt.arc_pts(r.position + Vector2(hw, hw), hw, PI, TAU, 14)
			out2.append_array(MinimalArt.arc_pts(r.end - Vector2(rad, rad), rad, 0.0, PI * 0.5, 4))
			out2.append_array(MinimalArt.arc_pts(Vector2(r.position.x + rad, r.end.y - rad), rad, PI * 0.5, PI, 4))
			return out2
	return MinimalArt.rrect_pts(r, rad)


## A paper card body: the soft shadow, the fill, the hairline (ink when `sel`), the tier rule
## inside it (dashed for a fuse).
static func body(ci: CanvasItem, r: Rect2, kind: StringName, rad: float, tier: StringName, sel: bool, alpha: float,
		fill := MinimalArt.CARD, u := 1.0) -> void:
	var pts := shape_pts(r, kind, rad)
	if alpha >= 0.99:
		var n := 4
		for i in n:
			var g := (16.0 if sel else 8.0) * u * float(i + 1) / n
			MinimalArt.fill(ci, shape_pts(Rect2(r.position + Vector2(0, (6.0 if sel else 3.0) * u), r.size).grow(g * 0.5), kind, rad + g * 0.5),
					MinimalArt.a(MinimalArt.SHADOW, (0.2 if sel else 0.1) / n))
	MinimalArt.fill(ci, pts, _fade(fill, alpha))
	MinimalArt.stroke(ci, shape_pts(r.grow(-0.5), kind, rad), _fade(MinimalArt.INK if sel else MinimalArt.HAIR, alpha), 1.5 if sel else 1.0)
	if tier_rule().has(tier):
		var ins := maxf(3.0, 5.0 * u) if r.size.y >= 160.0 else 3.0
		var inner := shape_pts(r.grow(-ins), kind, maxf(2.0, rad - ins))
		var col := _fade(tier_rule()[tier], alpha)
		if tier == &"fuse":
			dashed_poly(ci, inner, col, 1.0, 5.0, 3.0)
		else:
			MinimalArt.stroke(ci, inner, col, 1.0)


## A rare card's shimmer: a soft band of its rule colour crossing it on the real-time clock.
static func shimmer(ci: CanvasItem, r: Rect2, kind: StringName, rad: float, col: Color, alpha: float) -> void:
	var ph := fmod(Time.get_ticks_msec() / 1000.0 / SHIMMER_S + r.position.x * 0.001, 1.0)
	var sx := r.position.x - r.size.x + ph * r.size.x * 3.0
	var band := PackedVector2Array([Vector2(sx, r.position.y), Vector2(sx + r.size.x * 0.25, r.position.y),
			Vector2(sx + r.size.x * 0.75, r.end.y), Vector2(sx + r.size.x * 0.5, r.end.y)])
	for p: PackedVector2Array in Geometry2D.intersect_polygons(band, shape_pts(r, kind, rad)):
		MinimalArt.fill(ci, p, _fade(MinimalArt.a(col, 0.12), alpha))


## Rank pips from `x0` along `y`: `lit` filled ink, then up to `to` the ones this card adds
## (teal), then hollow to `most`.
static func pips(ci: CanvasItem, x0: float, y: float, step: float, r: float, lit: int, to: int, most: int, alpha: float) -> void:
	for k in most:
		var c := Vector2(x0 + k * step, y)
		if k < lit:
			ci.draw_circle(c, r, _fade(MinimalArt.INK, alpha), true, -1.0, true)
		elif k < to:
			ci.draw_circle(c, r, _fade(MinimalArt.PLAYER, alpha), true, -1.0, true)
		else:
			MinimalArt.ring(ci, c, r, _fade(MinimalArt.a(MinimalArt.INK, 0.35), alpha), 1.0)


## A small chip (READY, EVOLVED, HOTFIX): a rounded outline in `col`, its word in `col`, on paper.
## Returns its size.
static func chip(ci: CanvasItem, at: Vector2, t: String, size: int, col: Color, alpha := 1.0) -> Vector2:
	var w := text_w(t.to_upper(), size, true) + size
	var r := Rect2(at, Vector2(w, size * 1.6))
	MinimalArt.fill(ci, MinimalArt.rrect_pts(r, r.size.y * 0.5), _fade(MinimalArt.CARD, alpha))
	MinimalArt.stroke(ci, MinimalArt.rrect_pts(r.grow(-0.5), r.size.y * 0.5), _fade(col, alpha), 1.0)
	label(ci, r.position.x, r.position.y + r.size.y * 0.5 + size * 0.36, t, size, _fade(col, alpha), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	return r.size


# --- The big card (a pack's, a level-up's, the forge) ---------------------------------------------

static func _tier_word(spec: Dictionary) -> String:
	var tier: StringName = spec.get("tier", &"common")
	match tier:
		&"evo":
			return "evolve"
		&"passive":
			return "passive"
	if bool(spec.get("fuse", false)):
		return "fuse"
	return String(tier)


## A card (CabinetCard's spec) filling `r`; `a` the screen px per art px, `s` the text scale.
## `o`: back, shade, alpha, still, small (no text), sel.
static func card(ci: CanvasItem, spec: Dictionary, r: Rect2, a: float, s: float, o := {}) -> void:
	var alpha := clampf(float(o.get("alpha", 1.0)), 0.0, 1.0)
	var shade := clampf(float(o.get("shade", 0.0)), 0.0, 1.0)
	var u := a / 3.0
	var rad := 14.0 * u if r.size.y >= 160.0 else 8.0 * u
	var fill := MinimalArt.CARD.lerp(MinimalArt.DESK, shade)
	if bool(o.get("back", false)):
		back(ci, r, rad, fill, alpha, u)
		return
	var tier: StringName = spec.get("tier", &"common")
	if bool(spec.get("fuse", false)):
		tier = &"fuse"
	var kind := &"token" if tier == &"passive" else (&"cart" if tier == &"evo" else &"card")
	body(ci, r, kind, rad, tier, bool(o.get("sel", false)), alpha, fill, u)
	if tier_rule().has(tier) and not bool(o.get("still", false)) and tier != &"fuse":
		shimmer(ci, r, kind, rad, tier_rule()[tier], alpha)
	var rule: Color = tier_rule().get(tier, MinimalArt.MUTED)
	var w := r.size.x
	var h := r.size.y
	var cx := r.position.x + w * 0.5
	var gy := r.position.y + h * 0.3
	var gr := minf(w, h) * 0.17
	var pair: Array = spec.get("parent_ids", [])
	if pair.size() == 2:   # an evolve or a fuse: its two parents over it, joined to it
		var py := r.position.y + h * 0.15
		var s2 := 0.62 * minf(w, h) / 216.0 * 1.0
		glyph(ci, StringName(pair[0]), Vector2(r.position.x + w * 0.27, py), s2, alpha)
		glyph(ci, StringName(pair[1]), Vector2(r.position.x + w * 0.73, py), s2, alpha)
		text(ci, cx - 10, py + 5 * u, "+", roundi(15 * u), _fade(MinimalArt.MUTED, alpha), false, HORIZONTAL_ALIGNMENT_CENTER, 20)
		gy = r.position.y + h * 0.4
		gr = minf(w, h) * 0.14
		var line := _fade(MinimalArt.a(MinimalArt.INK, 0.35), alpha)
		ci.draw_polyline(PackedVector2Array([Vector2(r.position.x + w * 0.27, py + 12 * u), Vector2(cx, gy - gr - 3 * u),
				Vector2(r.position.x + w * 0.73, py + 12 * u)]), line, 1.0, true)
	MinimalArt.ring(ci, Vector2(cx, gy), gr, _fade(MinimalArt.HAIR, alpha), 1.0)
	glyph(ci, spec.get("id", &""), Vector2(cx, gy), gr / 22.0, alpha * (1.0 - shade * 0.5))
	if bool(o.get("small", false)) or h < 120.0:
		return
	var size := CabinetLayout.text_px(2, s)
	var x := r.position.x + 16 * u
	var tw := w - 32 * u
	# The tags as one small-caps note top-left (NEW, NEW TRICK, PERMANENT, FORGE...).
	var tags: Array = spec.get("tags", [])
	if not tags.is_empty():
		var words := PackedStringArray()
		for tg: Array in tags:
			words.append(String(tg[0]))
		var ls := fit(" · ".join(words), roundi(size * 0.5), tw, true)
		label(ci, x, r.position.y + 24 * u, " · ".join(words), ls, _fade(rule if tier != &"common" else MinimalArt.MUTED, alpha))
	# The name, then the rows (the short forms CabinetCard picked for the paper box).
	var title := String(spec.get("name", ""))
	var name_size := fit(title, roundi(size * 0.95), tw, true)
	var ty := r.position.y + h * 0.62
	text(ci, x, ty, title, name_size, _fade(MinimalArt.INK, alpha), true)
	var bs := roundi(size * 0.62)
	var by := ty + bs * 1.5
	for row: Dictionary in rows_of(spec, bs, tw, int((r.end.y - 30 * u - by) / (bs * 1.35)) + 1):
		text(ci, x, by, String(row.t), bs, _fade(role_ink().get(row.c, MinimalArt.INK_SOFT), alpha))
		by += bs * 1.35
	# The foot: rank pips (or the recipe), the tier word, the key.
	var fy := r.end.y - 22 * u
	var pp: Array = spec.get("pips", [])
	var recipe := String(spec.get("recipe", ""))
	if recipe != "":
		label(ci, x, fy + 4 * u, recipe, roundi(size * 0.45), _fade(MinimalArt.INK, alpha))
	elif pp.size() == 2 and int(pp[1]) > 0:
		pips(ci, x + 3 * u, fy, 10 * u, 3 * u, int(pp[0]), int(pp[1]), 6, alpha)
	label(ci, r.end.x - 44 * u - 200, fy + 4 * u, _tier_word(spec), roundi(size * 0.42),
			_fade(rule if tier != &"common" else MinimalArt.MUTED, alpha), HORIZONTAL_ALIGNMENT_RIGHT, 200)
	var key := String(spec.get("key", ""))
	if key != "":
		var kb := Rect2(Vector2(r.end.x - 36.5 * u, fy - 9.5 * u), Vector2(20, 19) * u)
		MinimalArt.stroke(ci, MinimalArt.rrect_pts(kb, 4.0 * u), _fade(MinimalArt.INK if bool(o.get("sel", false)) else MinimalArt.a(MinimalArt.INK, 0.35), alpha), 1.0)
		text(ci, kb.position.x, fy + 4 * u, key, roundi(size * 0.5), _fade(MinimalArt.INK, alpha), true, HORIZONTAL_ALIGNMENT_CENTER, kb.size.x)


## The rows of a card's text at `size` in `width`, at most `most`: each paragraph says the longest
## of its `opts` that leaves the paragraphs after it a row each (CabinetCard.text_rows' rule, on
## the sans's own widths); a last option still too long is cut with "..".
static func rows_of(spec: Dictionary, size: int, width: float, most: int) -> Array:
	var paras: Array = spec.get("text", [])
	var out := []
	for i in paras.size():
		var para: Dictionary = paras[i]
		var room := most - out.size() - (paras.size() - 1 - i)
		if room <= 0:
			break
		if para.c != &"ink":
			room = mini(room, int(para.get("rows", 1)))
		var got := PackedStringArray()
		for o: Variant in para.opts:
			got = wrap_rows(String(o), size, width)
			if got.size() <= room:
				break
		if got.size() > room:
			got.resize(room)
			var cut := got[room - 1]
			while cut.length() > 1 and text_w(cut + "..", size) > width:
				cut = cut.left(cut.length() - 1)
			got[room - 1] = cut + ".."
		for row in got:
			out.append({"t": row, "c": para.c})
	return out


## `t` wrapped to `width` px at `size` in the sans (words; a word too wide breaks inside).
static func wrap_rows(t: String, size: int, width: float) -> PackedStringArray:
	var out := PackedStringArray()
	var row := ""
	for w in t.split(" ", false):
		var probe := w if row == "" else row + " " + w
		if text_w(probe, size) <= width:
			row = probe
			continue
		if row != "":
			out.append(row)
		row = w
		while text_w(row, size) > width and row.length() > 1:
			var n := row.length() - 1
			while n > 1 and text_w(row.left(n), size) > width:
				n -= 1
			out.append(row.left(n))
			row = row.substr(n)
	if row != "":
		out.append(row)
	return out


## A card face down: paper with a faint diagonal hatch and the v mark in a ring.
static func back(ci: CanvasItem, r: Rect2, rad: float, fill: Color, alpha: float, u := 1.0) -> void:
	var pts := MinimalArt.rrect_pts(r, rad)
	if alpha >= 0.99:
		MinimalArt.soft_shadow(ci, r, rad, 0.1, 8.0 * u, 3.0 * u)
	MinimalArt.fill(ci, pts, _fade(fill, alpha))
	var hatch := _fade(MinimalArt.a(MinimalArt.INK, 0.08), alpha)
	var d := -r.size.y
	while d < r.size.x:
		var seg := PackedVector2Array([Vector2(r.position.x + d, r.end.y), Vector2(r.position.x + d + r.size.y, r.position.y)])
		for p: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(seg, pts):
			ci.draw_polyline(p, hatch, 1.0, true)
		d += 9.0 * u
	var mr := minf(r.size.x, r.size.y) * 0.16
	var c := r.get_center()
	MinimalArt.disc(ci, c, mr, _fade(MinimalArt.CARD, alpha), _fade(MinimalArt.INK, alpha), 1.5)
	text(ci, c.x - mr, c.y + mr * 0.42, "v", roundi(mr * 1.2), _fade(MinimalArt.INK, alpha), true, HORIZONTAL_ALIGNMENT_CENTER, mr * 2.0)
	MinimalArt.stroke(ci, MinimalArt.rrect_pts(r.grow(-0.5), rad), _fade(MinimalArt.HAIR, alpha), 1.0)


## The small flying card (a pick on its way to the hand or the dock): a paper card with the
## glyph and its tier rule.
static func mini(ci: CanvasItem, id: StringName, tier: StringName, r: Rect2, alpha := 1.0) -> void:
	var kind := &"token" if tier == &"passive" else (&"cart" if tier == &"evo" else &"card")
	body(ci, r, kind, 4.0, tier, false, alpha)
	glyph(ci, id, r.get_center() + Vector2(0, -r.size.y * 0.08), r.size.x / 48.0, alpha)


## A pack (L.pack): a paper sleeve, a perforated cut a fifth down, the v seal. `tear` 0..1 lifts
## the flap off; `open` leaves the flap off; `peek` 0..1 raises the cards' edges out of it.
static func pack(ci: CanvasItem, r: Rect2, o := {}) -> void:
	var alpha := clampf(float(o.get("alpha", 1.0)), 0.0, 1.0)
	var tear := clampf(float(o.get("tear", 0.0)), 0.0, 1.0)
	var u := r.size.x / 30.0
	var cut := r.position.y + r.size.y * 0.2
	var peek := clampf(float(o.get("peek", 0.0)), 0.0, 1.0)
	if peek > 0.0:   # the cards' tops rise out of the open sleeve
		for i in 3:
			var cr := Rect2(Vector2(r.position.x + (3 + i * 2) * u, cut - peek * (12 + i * 2) * u), Vector2(r.size.x - (6 + i * 4) * u, 14 * u))
			MinimalArt.fill(ci, MinimalArt.rrect_pts(cr, 2.0 * u), _fade(MinimalArt.CARD, alpha))
			MinimalArt.stroke(ci, MinimalArt.rrect_pts(cr.grow(-0.5), 2.0 * u), _fade(MinimalArt.HAIR, alpha), 1.0)
	var low := Rect2(Vector2(r.position.x, cut), Vector2(r.size.x, r.end.y - cut))
	if alpha >= 0.99:
		MinimalArt.soft_shadow(ci, low, 2.5 * u, 0.12, 8.0, 3.0)
	MinimalArt.fill(ci, MinimalArt.rrect_pts(low, 2.5 * u), _fade(MinimalArt.SLEEVE, alpha))
	MinimalArt.stroke(ci, MinimalArt.rrect_pts(low.grow(-0.5), 2.5 * u), _fade(MinimalArt.INK, alpha), 1.2)
	if not bool(o.get("open", false)) and tear < 1.0:
		var flap := MinimalArt.rrect_pts(Rect2(r.position, Vector2(r.size.x, cut - r.position.y + 2)), 2.5 * u)
		if tear > 0.0:
			var xf := Transform2D(-0.5 * tear, Vector2(r.end.x, cut)) * Transform2D(0.0, -Vector2(r.end.x, cut + tear * 30.0))
			flap = xf * flap
		MinimalArt.fill(ci, flap, _fade(MinimalArt.SLEEVE, alpha * (1.0 - tear)))
		MinimalArt.stroke(ci, flap, _fade(MinimalArt.INK, alpha * (1.0 - tear)), 1.2)
	MinimalArt.dashed_line(ci, Vector2(r.position.x + 4 * u / 3.0, cut + 0.5), Vector2(r.end.x - 4 * u / 3.0, cut + 0.5),
			_fade(MinimalArt.a(MinimalArt.INK, 0.5), alpha), 1.0, 3.0, 3.0)
	var c := Vector2(r.get_center().x, cut + (r.end.y - cut) * 0.45)
	var rs := minf(r.size.x, r.size.y) * 0.2
	MinimalArt.disc(ci, c, rs, _fade(MinimalArt.PLAYER, alpha), _fade(MinimalArt.INK, alpha), 1.2)
	text(ci, c.x - rs, c.y + rs * 0.42, "v", roundi(rs * 1.2), _fade(MinimalArt.PAPER_WHITE, alpha), true, HORIZONTAL_ALIGNMENT_CENTER, rs * 2.0)
	for i in 2:
		ci.draw_rect(Rect2(Vector2(r.position.x + r.size.x * 0.2, c.y + rs + 6 * u / 3.0 + i * 5 * u / 3.0), Vector2(r.size.x * (0.4 if i else 0.6), 1)),
				_fade(MinimalArt.a(MinimalArt.INK, 0.25), alpha))


## The pack's torn-off strip (the flap alone), flying away.
static func strip(ci: CanvasItem, r: Rect2, alpha := 1.0) -> void:
	MinimalArt.fill(ci, MinimalArt.rrect_pts(r, 2.0), _fade(MinimalArt.SLEEVE, alpha))
	MinimalArt.stroke(ci, MinimalArt.rrect_pts(r.grow(-0.5), 2.0), _fade(MinimalArt.INK, alpha), 1.2)


## A big word in the look's sans (RIP!, FUSED!, EVOLVED!), centred in `r`, in `col` on a paper
## pill with an ink hairline.
static func word(ci: CanvasItem, r: Rect2, t: String, col: Color, alpha := 1.0) -> void:
	var fs := fit(t, roundi(r.size.y * 0.72), r.size.x * 0.9, true)
	var w := text_w(t, fs, true) + fs
	var pill := Rect2(Vector2(r.get_center().x - w * 0.5, r.get_center().y - fs * 0.75), Vector2(w, fs * 1.5))
	MinimalArt.fill(ci, MinimalArt.rrect_pts(pill, pill.size.y * 0.5), _fade(MinimalArt.CARD, alpha))
	MinimalArt.stroke(ci, MinimalArt.rrect_pts(pill.grow(-0.5), pill.size.y * 0.5), _fade(MinimalArt.INK, alpha), 1.5)
	text(ci, pill.position.x, pill.get_center().y + fs * 0.36, t, fs, _fade(col, alpha), true, HORIZONTAL_ALIGNMENT_CENTER, pill.size.x)


# --- The Auto dock's cartridges -------------------------------------------------------------------

## A cartridge (AutoPaint.tile_tex's dict) filling `r` (W or W_EVO x H art px at `a`): weapons are
## cut-corner cards, passives round-top tokens, an empty slot a dashed outline with a plus. The
## name is the dock's (drawn over it).
static func tile(ci: CanvasItem, t: Dictionary, r: Rect2, a: float, alpha := 1.0) -> void:
	var kind: StringName = t.get("kind", &"weapon")
	var body_r := Rect2(r.position + Vector2(1, AutoPaint.BY) * a, Vector2(r.size.x - 2 * a, r.size.y - (AutoPaint.BY + 1) * a))
	var shape := &"token" if kind in [&"pas", &"empty_pas"] else &"cart"
	var rad := 2.5 * a
	if kind == &"empty" or kind == &"empty_pas":
		dashed_poly(ci, shape_pts(body_r, shape, rad), _fade(MinimalArt.a(MinimalArt.INK, 0.3), alpha), 1.0, 4.0, 4.0)
		var c := body_r.position + Vector2(body_r.size.x * 0.5, 8 * a)
		var pc := _fade(MinimalArt.a(MinimalArt.INK, 0.3), alpha)
		ci.draw_line(c - Vector2(2.5 * a, 0), c + Vector2(2.5 * a, 0), pc, 1.5, true)
		ci.draw_line(c - Vector2(0, 2.5 * a), c + Vector2(0, 2.5 * a), pc, 1.5, true)
		return
	var lv := int(t.get("rank", 0))
	var tier: StringName = &"evo" if kind == &"evo" else (&"rare" if bool(t.get("rare", false)) or lv >= 6 else &"common")
	body(ci, body_r, shape, rad, tier if kind != &"pas" else &"common", false, alpha, MinimalArt.CARD, a / 3.0)
	var gc := body_r.position + Vector2(body_r.size.x * 0.5, 9.5 * a)
	if kind == &"evo":
		gc.x = body_r.position.x + 12 * a
	glyph(ci, t.get("id", &""), gc, a * 0.36, alpha)
	if kind == &"evo":
		var rate := String(t.get("rate", ""))
		var fs := roundi(a * 3.4)
		if rate != "":
			label(ci, body_r.end.x - 3 * a - 60, body_r.position.y + 8 * a, rate, fs,
					_fade(MinimalArt.DANGER if bool(t.get("nerfed", false)) else MinimalArt.INK, alpha), HORIZONTAL_ALIGNMENT_RIGHT, 60)
		label(ci, body_r.end.x - 3 * a - 60, body_r.position.y + 14 * a, "max", fs, _fade(MinimalArt.GOLD, alpha), HORIZONTAL_ALIGNMENT_RIGHT, 60)
		MinimalArt.star(ci, Vector2(r.get_center().x, r.position.y + 3 * a), 2.4 * a, _fade(MinimalArt.GOLD, alpha))
		return
	var step := minf(4.0 * a, (body_r.size.x - 6 * a) / 6.0)
	pips(ci, body_r.get_center().x - step * 2.5, body_r.position.y + 29.5 * a, step, 1.0 * a, mini(lv, 6), 0, 6, alpha)
	if bool(t.get("rare", false)):
		MinimalArt.star(ci, Vector2(body_r.end.x - 4 * a, body_r.position.y), 2.0 * a, _fade(MinimalArt.GOLD, alpha))
	if lv >= 6 and kind != &"pas":
		chip(ci, r.position + Vector2(0, 0), "max", roundi(a * 2.6), MinimalArt.GOLD, alpha)


# --- Survival's dock pieces -----------------------------------------------------------------------

## An ammo crate (the world pickup's look): a gold box with an ink rim, a lid line and a band.
static func crate(ci: CanvasItem, c: Vector2, s: float, alpha := 1.0) -> void:
	var r := Rect2(c - Vector2(9, 7) * s, Vector2(18, 14) * s)
	MinimalArt.shape(ci, MinimalArt.rrect_pts(r, 2.0 * s), _fade(MinimalArt.GOLD, alpha), _fade(MinimalArt.INK, alpha), 1.3)
	ci.draw_line(Vector2(r.position.x, r.position.y + 4 * s), Vector2(r.end.x, r.position.y + 4 * s), _fade(MinimalArt.INK, alpha), 1.0, true)
	ci.draw_line(Vector2(c.x, r.position.y + 4 * s), Vector2(c.x, r.end.y), _fade(MinimalArt.a(MinimalArt.INK, 0.5), alpha), 1.0, true)


## A battery cell (L.cell): a paper cell with an ink rim and a cap, filled teal to `k` (coral low).
static func cell(ci: CanvasItem, c: Vector2, s: float, k: float, alpha := 1.0) -> void:
	k = clampf(k, 0.0, 1.0)
	var r := Rect2(c - Vector2(6, 11) * s, Vector2(12, 22) * s)
	MinimalArt.fill(ci, MinimalArt.rrect_pts(r, 3.0 * s), _fade(MinimalArt.CARD, alpha))
	var hh := 18.0 * s * k
	if hh > 0.0:
		ci.draw_rect(Rect2(Vector2(c.x - 4 * s, c.y + 9 * s - hh), Vector2(8 * s, hh)), _fade(MinimalArt.WARM if k < 0.2 else MinimalArt.PLAYER, alpha))
	MinimalArt.stroke(ci, MinimalArt.rrect_pts(r.grow(-0.5), 3.0 * s), _fade(MinimalArt.INK, alpha), 1.3)
	ci.draw_rect(Rect2(Vector2(c.x - 2.5 * s, c.y - 14 * s), Vector2(5, 3) * s), _fade(MinimalArt.INK, alpha))


## A Survival kit icon (CabinetSurvivalDock.icon_tex's id) centred at `c`: the crate, the battery,
## else the gun's glyph.
static func icon(ci: CanvasItem, id: StringName, c: Vector2, s: float, alpha := 1.0) -> void:
	match id:
		&"ammo", &"crate":
			crate(ci, c, s, alpha)
		&"battery":
			cell(ci, c, s * 0.8, 0.7, alpha)
		_:
			glyph(ci, id, c, s * 0.7, alpha)
