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
	var out := {"kind": &"", "n": 0, "lit": 0, "reload": -1.0, "text": "", "low": false}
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
			if on and float(r.reload) >= 0.0:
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
