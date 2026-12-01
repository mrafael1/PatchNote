class_name HudKit
extends RefCounted
## M62b (PLAN v10 0.10.3, "HUD styles"): the vitals in Pixel's kit, drawn the same way wherever a
## HUD style puts them (on the player, in the deck's panel, on a corner plate of the view) and over
## a HUD card's tape (TapePlayer). The mockup's hearts, its dash ring (mint when ready, orange and
## filling clockwise from the top while it cools down), Survival's rounds (brass pips, spent dark,
## orange as the reload runs; a scavenged gun's ammo left in the kit's 3x5 digits), the kill
## plate's skull or clock and its number.
##
## Every draw takes the canvas item, a top-left in its px and `a`, its px per art px. Colours come
## from CabinetArt (the kit's palette). Presentation only: it reads the reading it is handed (the
## frame's RailState snap, or a tape's vitals), never the game, and draws no RNG.

const HEART_STEP := 8          ## a heart is 7 wide, 1 apart
const HEART_H := 7
const MAX_HEARTS := 10
const RING_R := 10             ## the ring around the player (M48.6b)
const PLATE_H := 20            ## the kill plate's height (M48.6b)
const PIP := Vector2i(3, 5)
const PIP_STEP := 4
const MAX_PIPS := 8
const LOW := 0.3
const C_LOADED := ["#fff0a0", "#ffd84a", "#c98a2e"]
const C_SPENT := "#4e3866"
const C_RELOAD := "#ff9a6b"
const C_LOW := "#ff6b5a"
const C_AMMO := "#ffd84a"
## M69a (Survival's hot reload): a hot round's pip, the sweep bar's gold zone, its cursor.
const C_HOT := "#ff5a2e"
const C_GOLD := "#ffd84a"
const C_CURSOR := "#fff0a0"
const SWEEP := Vector2i(27, 5)   ## the sweep bar's box (art px, its ink border included)
## M69b (Arcade's draw shot): the holstered card's charge ring (orange filling, as the dash ring's
## cooldown; not the mint of the active slot), full (gold, glowing).
const C_CHARGE := "#ff9a6b"
const C_TRACK := "#2a1d3a"


## A row of hearts n wide, in art px.
static func hearts_w(n: int) -> int:
	return maxi(0, mini(n, MAX_HEARTS) * HEART_STEP - 1)


## The hearts of `hp` out of `max_hp` (at most MAX_HEARTS), `per_row` to a row, rows 1 art px
## apart, full ones first; `beat` lifts the full ones by one art px (the low-HP beat).
static func draw_hearts(ci: CanvasItem, at: Vector2, hp: int, max_hp: int, a: float, per_row := MAX_HEARTS,
		beat := false) -> void:
	var n := mini(max_hp, MAX_HEARTS)
	var row_n := maxi(1, per_row)
	for i in n:
		var full := i < hp
		var cell := Vector2((i % row_n) * HEART_STEP, (i / row_n) * (HEART_H + 1) - (1 if beat and full else 0))
		CabinetArt.hud(ci, &"heart" if full else &"heart_empty", at + cell * a, a)


## The dash ring of radius r around the cell whose top-left is `centre`: three ink rings, the
## middle one mint when ready, else orange over `frac` of the turn.
static func draw_ring(ci: CanvasItem, centre: Vector2, r: int, frac: float, ready: bool, a: float) -> void:
	for rr: int in [r - 1, r, r + 1]:
		CabinetArt.draw_ring(ci, centre, rr, a, CabinetArt.c(&"ink"))
	var full := ready or frac >= 1.0
	CabinetArt.draw_ring(ci, centre, r, a, CabinetArt.c(&"mint") if full else CabinetArt.c(&"orange"),
			1.0 if full else frac)


## What Survival's rounds show for a reading's path.ammo (M48.6f's logic): {kind: &"pips" /
## &"count" / &"", n, lit, reload (0..1, -1 not reloading), text, low}.
static func rounds_of(snap: Dictionary) -> Dictionary:
	var out := {"kind": &"", "n": 0, "lit": 0, "reload": -1.0, "text": "", "low": false, "hot": 0}
	var p: Dictionary = snap.get("path", {})
	var d: Dictionary = p.get("ammo", {}) if p.get("kind", &"") == &"ammo" else {}
	if d.is_empty():
		return out
	var mag := int(d.get("magazine", 0))
	if mag > 0:
		out.kind = &"pips"
		out.n = mini(mag, MAX_PIPS)
		var reload := float(d.get("reload", -1.0))
		out.reload = reload
		out.lit = mini(int(out.n), floori(reload * int(out.n) + 0.0001)) if reload >= 0.0 else mini(int(d.get("mag", 0)), int(out.n))
		out.low = reload < 0.0 and int(d.get("mag", 0)) <= 1
		# M69a: the hot rounds are the next to fire: the last `hot` lit pips.
		out.hot = clampi(int((d.get("sweep", {}) as Dictionary).get("hot", 0)), 0, int(out.lit)) if reload < 0.0 else 0
		return out
	if int(d.get("total", -1)) > 0:
		out.kind = &"count"
		out.text = str(maxi(0, int(d.left)))
		out.low = float(d.left) <= float(d.total) * LOW
	return out


## The rounds' size in art px (zero with nothing to show).
static func rounds_size(r: Dictionary) -> Vector2i:
	match r.get("kind", &""):
		&"pips":
			return Vector2i(int(r.n) * PIP_STEP - (PIP_STEP - PIP.x), PIP.y)
		&"count":
			return Vector2i(String(r.text).length() * 4 - 1 + 2, 7)
	return Vector2i.ZERO


## The rounds (rounds_of) with their top-left at `at`.
static func draw_rounds(ci: CanvasItem, at: Vector2, r: Dictionary, a: float) -> void:
	var ink := CabinetArt.c(&"ink")
	if r.get("kind", &"") == &"pips" and CabinetArt.minimal():   # M66.1: brass capsules (the mockup's L.pips)
		var s := PIP.y * a / 14.0
		for i in int(r.n):
			var c := at + (Vector2(i * PIP_STEP, 0) + Vector2(PIP) * 0.5) * a
			var on := i < int(r.lit)
			if on and i >= int(r.lit) - int(r.get("hot", 0)):   # M69a: a hot round
				MinimalArt.disc(ci, c, 3.2 * s, MinimalArt.WARM, MinimalArt.INK, 1.1)
			elif on and float(r.reload) >= 0.0:
				MinimalArt.stroke(ci, MinimalArt.rrect_pts(Rect2(c - Vector2(3, 7) * s, Vector2(6, 14) * s), 3.0 * s), MinimalArt.PLAYER, 1.2)
			else:
				MinimalArt.round_pip(ci, c, s, on)
	elif r.get("kind", &"") == &"pips":
		for i in int(r.n):
			var p := at + Vector2(i * PIP_STEP, 0) * a
			ci.draw_rect(Rect2(p, Vector2(PIP) * a), ink)
			var inner := p + Vector2(a, a)
			if i < int(r.lit):
				if float(r.reload) >= 0.0:
					ci.draw_rect(Rect2(inner, Vector2(1, 3) * a), CabinetArt.hex(C_RELOAD))
				elif i >= int(r.lit) - int(r.get("hot", 0)):   # M69a: a hot round
					ci.draw_rect(Rect2(inner, Vector2(1, 3) * a), CabinetArt.hex(C_HOT))
				else:
					for k in 3:
						ci.draw_rect(Rect2(inner + Vector2(0, k) * a, Vector2(a, a)), CabinetArt.hex(C_LOADED[k]))
			else:
				ci.draw_rect(Rect2(inner, Vector2(1, 3) * a), CabinetArt.hex(C_SPENT))
	elif r.get("kind", &"") == &"count":
		var t := String(r.text)
		var p2 := at + Vector2(a, a)
		for d: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(-1, -1), Vector2(1, 1),
				Vector2(-1, 1), Vector2(1, -1)]:
			if CabinetArt.minimal():
				break   # M66.1: type on paper needs no outline
			CabinetArt.draw_digits(ci, t, p2 + d * a, a, ink)
		CabinetArt.draw_digits(ci, t, p2, a, CabinetArt.hex(C_LOW if bool(r.low) else C_AMMO))


## M69a: the hot reload's sweep in a reading's path.ammo (HotReload.sweep: on, at, from, to, try,
## hot, perfect, missed, live); {} off the Survival path.
static func sweep_of(snap: Dictionary) -> Dictionary:
	var p: Dictionary = snap.get("path", {})
	var d: Dictionary = p.get("ammo", {}) if p.get("kind", &"") == &"ammo" else {}
	return d.get("sweep", {})


## M69a: the sweep bar (SWEEP art px) with its top-left at `at`: a dark well, the gold zone, the
## cursor at `at` along it; a jam turns the well and the cursor coral. Pixel: the kit's ink box and
## px cells; Minimal (and Splat's dark glass): a hairline pill, the gold zone, an ink rule.
static func draw_sweep(ci: CanvasItem, at: Vector2, s: Dictionary, a: float) -> void:
	if not bool(s.get("on", false)):
		return
	var jam := StringName(s.get("try", &"")) == &"jam"
	var inner := Vector2(SWEEP.x - 2, SWEEP.y - 2)
	var g0 := roundi(float(s.from) * inner.x)
	var g1 := maxi(g0 + 1, roundi(float(s.to) * inner.x))
	var cur := clampi(roundi(float(s.at) * (inner.x - 1)), 0, int(inner.x) - 1)
	if CabinetArt.minimal():
		var box := Rect2(at, Vector2(SWEEP) * a)
		MinimalArt.fill(ci, MinimalArt.rrect_pts(box, box.size.y * 0.5), MinimalArt.CARD)
		var gold := Rect2(at + Vector2(1 + g0, 1) * a, Vector2(g1 - g0, inner.y) * a)
		ci.draw_rect(gold, MinimalArt.a(MinimalArt.DANGER, 0.35) if jam else MinimalArt.GOLD)
		MinimalArt.stroke(ci, MinimalArt.rrect_pts(box, box.size.y * 0.5), MinimalArt.DANGER if jam else MinimalArt.INK, 1.2)
		var x := at.x + (1.5 + cur) * a
		ci.draw_line(Vector2(x, at.y - a), Vector2(x, at.y + (SWEEP.y + 1) * a), MinimalArt.DANGER if jam else MinimalArt.PLAYER, 2.0, true)
		return
	ci.draw_rect(Rect2(at, Vector2(SWEEP) * a), CabinetArt.c(&"ink"))
	ci.draw_rect(Rect2(at + Vector2(a, a), inner * a), CabinetArt.hex(C_LOW if jam else C_SPENT))
	if not jam:
		ci.draw_rect(Rect2(at + Vector2(1 + g0, 1) * a, Vector2(g1 - g0, inner.y) * a), CabinetArt.hex(C_GOLD))
	ci.draw_rect(Rect2(at + Vector2(1 + cur, -1) * a, Vector2(1, SWEEP.y + 2) * a), CabinetArt.c(&"ink"))
	ci.draw_rect(Rect2(at + Vector2(1 + cur, 0) * a, Vector2(1, SWEEP.y) * a), CabinetArt.hex(C_LOW if jam else C_CURSOR))


## M69b: the draw shot's charge ring around box `r` (screen px), `a` px per art px: a dark track
## round the whole box, filled clockwise from the top's middle over `frac` of it; full, it is gold
## and glows (`glow` 0..1: its outer halo's strength; the caller holds it steady under reduce
## flashing). Pixel: the kit's ink track and px cells; Minimal (and Splat's dark glass): a hairline
## track and a thicker warm rule. frac < 0: nothing.
static func draw_charge_ring(ci: CanvasItem, r: Rect2, frac: float, full: bool, glow: float, a: float) -> void:
	if frac < 0.0:
		return
	var vec := CabinetArt.minimal()
	var th := a if not vec else maxf(1.5, a * 0.75)
	var track := CabinetArt.c(&"ink") if not vec else MinimalArt.a(MinimalArt.INK, 0.25)
	var on := (CabinetArt.hex(C_GOLD) if full else CabinetArt.hex(C_CHARGE)) if not vec else (MinimalArt.GOLD if full else MinimalArt.WARM)
	if full and glow > 0.0:
		var halo := Color(on, 0.35 * glow)
		for k in 2:
			var g := r.grow(th * (k + 1))
			_ring_part(ci, g, 1.0, th, Color(halo, halo.a * (1.0 - 0.45 * k)))
	_ring_part(ci, r, 1.0, th, track if not full else on)
	if not full:
		_ring_part(ci, r, frac, th, on)


## The first `frac` of box `r`'s outline, `th` thick, clockwise from the top's middle.
static func _ring_part(ci: CanvasItem, r: Rect2, frac: float, th: float, col: Color) -> void:
	var tl := r.position
	var br := r.end - Vector2(th, th)
	var tr := Vector2(br.x, tl.y)
	var bl := Vector2(tl.x, br.y)
	var mid := Vector2(roundf((tl.x + br.x) * 0.5), tl.y)
	var path: Array[Vector2] = [mid, tr, br, bl, tl, mid]
	var total := 0.0
	for k in path.size() - 1:
		total += path[k].distance_to(path[k + 1])
	var left := total * clampf(frac, 0.0, 1.0)
	for k in path.size() - 1:
		if left <= 0.0:
			return
		var p := path[k]
		var q := path[k + 1]
		var seg := p.distance_to(q)
		var e := q if left >= seg else p + (q - p).normalized() * left
		left -= seg
		var lo := Vector2(minf(p.x, e.x), minf(p.y, e.y))
		var hi := Vector2(maxf(p.x, e.x), maxf(p.y, e.y))
		ci.draw_rect(Rect2(lo, hi - lo + Vector2(th, th)), col)


## The kill plate's 9-slice, `w` art px wide, PLATE_H tall, its top-left at `at`.
static func draw_plate(ci: CanvasItem, at: Vector2, w: int, a: float) -> void:
	CabinetArt.draw9(ci, &"kill_plate", at, w, PLATE_H, a)


## The count's icon (the skull, or the clock for a time) with its top-left at `at`.
static func draw_count_icon(ci: CanvasItem, at: Vector2, clock: bool, a: float) -> void:
	if clock:
		CabinetArt.hud(ci, &"clock", at + Vector2(0, 1) * a, a)
	else:
		CabinetArt.orn(ci, &"skull", at, a)


## A number in the pixel font, bold, with a one-art-px ink drop; `color` the kit's gold (mint at 0,
## orange on a clock) as the plate draws it.
static func draw_number(ci: CanvasItem, at: Vector2, text: String, size: int, color: Color, a: float) -> void:
	RailFrame.drop_text(ci, at, text, size, color, CabinetArt.c(&"ink"), a, true, HORIZONTAL_ALIGNMENT_LEFT, -1.0,
			color == CabinetArt.c(&"gold"))


## The count's number colour: mint at zero, orange on a clock, else gold.
static func count_color(zero: bool, clock: bool) -> Color:
	if zero:
		return CabinetArt.c(&"mint")
	return CabinetArt.c(&"orange") if clock else CabinetArt.c(&"gold")
