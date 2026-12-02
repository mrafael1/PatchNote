extends Control
## M62b (PLAN v10 0.10.3, the PANEL HUD style), M62c (PLAN v10 0.10.7): the vitals panel, in the
## deck between the camera and the path's dock (CabinetLayout.VITALS; M64.10: the caption is on the
## arena now) or in the side column under the camera. It holds every piece the player (or the
## preset) puts in the panel; a piece shows once it is built (A5 lands them one by one); the box
## shows as soon as something is given to the panel. Nothing of it is on the view. A child of the
## frame; presentation only (it reads the frame's snap).
##
## M64.14 (owner: "panels sides should differ from [on the player] ... health on left or right side
## should be vertical"): the panel draws in one of two looks (HudStyle.panel_look), shaped by its
## edge, flat in a band and upright in a column. No ring in the panel: the ring belongs around the
## player.
##   HEARTS: the hearts in rows of ten (a band) or stacks of ten (a column), filled first to last;
##     the dash a 5-segment bar of one size, whatever max health is; the skull and the count; the
##     rounds after the dash.
##   CAMCORDER: the AI's viewfinder (dark glass, gold corners, REC): health as battery packs of
##     five cells (one more pack every five max health, side by side in a band, two wide in a
##     column, the last pack drained first), the dash a tick meter that turns gold when ready, the
##     count a tape counter; the rounds beside the meter.
## The box follows max health (CabinetLayout.panel_slots); past 20 the rest is not drawn.

const PAD := CabinetLayout.PANEL_PAD
const MAX_SHOWN := CabinetLayout.PANEL_MAX_HP   ## the hearts or cells drawn at most
const PER := 10                                 ## hearts in a row or a stack
const SEGS := CabinetLayout.DASH_SEGS           ## the dash bar's segments
const SEG := CabinetLayout.DASH_SEG             ## one dash segment in a band (art px); a column turns it upright
const PACK := CabinetLayout.PACK_CELLS          ## cells in a battery pack
const CELL := CabinetLayout.PACK_CELL           ## a cell's length along the pack (art px)
const TICKS := CabinetLayout.METER_TICKS        ## the camcorder's dash meter

var frame: Node   ## the CabinetFrame


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func reading() -> Dictionary:
	return frame.snap if frame != null and is_instance_valid(frame) else {}


## The panel shows: the cabinet is on and the layout made its room (something is in the panel).
func shown() -> bool:
	return frame != null and is_instance_valid(frame) and bool(frame.on) and frame.layout.has("vitals")


func piece_shown(piece: StringName) -> bool:
	return shown() and HudStyle.place(piece) == HudStyle.IN_PANEL


## M64.5 (G3): a piece is in the panel now (else its room is only held open for a pass's drop).
func holds_a_piece() -> bool:
	for p: StringName in [HudStyle.HP, HudStyle.COUNT, HudStyle.DASH, HudStyle.AMMO]:
		if piece_shown(p):
			return true
	return false


## A pass is placing pieces and may drop one here: the room shows as a dashed "drop here".
func reserved() -> bool:
	var st: Variant = frame.get(&"setup")
	return st != null and is_instance_valid(st) and bool((st as Node).call(&"reserves_panel"))


## The panel stands upright (a column layout).
func upright() -> bool:
	return frame != null and is_instance_valid(frame) and HudStyle.column(frame.layout.get("layout", &"bottom"))


func _process(_delta: float) -> void:
	var on := shown()
	if visible != on:
		visible = on
	if on:
		queue_redraw()


# --- Where each piece sits (art px from the box's top-left) -----------------------------------------

## Each piece's box in art px from the panel box's top-left, for this look, edge and max health
## (CabinetLayout.panel_slots, the same geometry the layout sized the box with). HudSetup picks a
## placed piece up from it.
func slots() -> Dictionary:
	return CabinetLayout.panel_slots(HudStyle.panel_look(), upright(), int(frame.hp_room()), frame.panel_pieces())


## Piece `p`'s box in window px (zero size: no panel).
func piece_rect(p: StringName) -> Rect2:
	if not shown():
		return Rect2()
	var a: float = frame.art()
	var r: Rect2 = frame.layout.vitals
	var s: Dictionary = slots()
	if not s.has(p):
		return r
	var b: Rect2i = s[p]
	return Rect2(r.position + Vector2(b.position) * a, Vector2(b.size) * a)


# --- Drawing ----------------------------------------------------------------------------------------

func _draw() -> void:
	if not shown():
		return
	var a: float = frame.art()
	var r: Rect2 = frame.layout.vitals
	if not holds_a_piece():   # M64.5 (the flow review's G3): no empty box in the band
		if not reserved():
			return
		var col := Color(CabinetArt.c(&"mint_hi"), 0.6)
		var c := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for i in 4:
			draw_dashed_line(c[i], c[(i + 1) % 4], col, maxf(1.0, a * 0.5), 3.0 * a)
		var fs := CabinetLayout.text_px(2, frame.s())
		RailFrame.text(self, Vector2(r.position.x, r.get_center().y - fs * 0.5), "drop here", fs, col, false,
				HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		return
	var on := {}
	for p: StringName in [HudStyle.HP, HudStyle.COUNT, HudStyle.DASH, HudStyle.AMMO]:
		on[p] = piece_shown(p)
	draw_look(self, r, a, HudStyle.panel_look(), upright(), {"snap": reading(), "on": on, "s": frame.s(),
			"room": int(frame.hp_room()), "pieces": frame.panel_pieces(), "slow": frame.blink(0.8), "fast": frame.blink(1.5)})


## M64.14: draws panel look `look` in box `r` (window px) at `a` screen px per art px, upright in a
## column. `v`: {snap (a RailState reading), on (piece -> shown), s (the cabinet's scale), room (the
## max health the box was sized for), slow / fast (the two blinks, steady under reduce flashing)}.
## Static, so HudSetup's look cards draw the same thing from a made-up reading.
static func draw_look(ci: CanvasItem, r: Rect2, a: float, look: StringName, up: bool, v: Dictionary) -> void:
	var o := r.position.round()
	if look == HudStyle.CAMCORDER:
		_draw_camcorder(ci, o, r, a, up, v)
	else:
		CabinetArt.draw9_rect(ci, &"kill_plate", r, a)
		_draw_hearts_look(ci, o, a, up, v)


## The kit's colour `role`.
static func _c(role: StringName) -> Color:
	return CabinetArt.c(role)


static func _px(ci: CanvasItem, o: Vector2, x: float, y: float, w: float, h: float, col: Color, a: float) -> void:
	ci.draw_rect(Rect2(o + Vector2(x, y) * a, Vector2(w, h) * a), col)


static func _hp(v: Dictionary) -> Dictionary:
	var hp: Dictionary = (v.snap as Dictionary).get("hp", {})
	return {"on": bool(hp.get("on", false)), "hp": int(hp.get("hp", 0)), "max": mini(int(hp.get("max", 0)), MAX_SHOWN)}


static func _dash(v: Dictionary) -> Dictionary:
	var d: Dictionary = (v.snap as Dictionary).get("dash", {})
	return {"on": bool(d.get("on", false)), "frac": clampf(float(d.get("frac", 1.0)), 0.0, 1.0),
			"ready": bool(d.get("ready", true))}


static func _on(v: Dictionary, p: StringName) -> bool:
	return bool((v.on as Dictionary).get(p, false))


static func _slots(look: StringName, up: bool, v: Dictionary) -> Dictionary:
	return CabinetLayout.panel_slots(look, up, int(v.get("room", 5)), v.get("pieces", []))


## The low-health beat (two hearts or fewer of more than two), steady under reduce flashing.
static func _beat(hp: int, mx: int) -> bool:
	return hp > 0 and hp <= 2 and mx > 2 and not SaveGame.reduce_flashing() and sin(Time.get_ticks_msec() / 110.0) > 0.0


static func _count(ci: CanvasItem, at: Vector2, a: float, v: Dictionary, color_on_dark := false) -> void:
	var c: Dictionary = (v.snap as Dictionary).get("count", {})
	if not bool(c.get("on", false)):
		return
	var clock: bool = c.get("kind", &"bugs") == &"clock"
	HudKit.draw_count_icon(ci, at, clock, a)
	var size := CabinetLayout.text_px(3, float(v.s))
	var font := UiTheme.pixel_font(true)
	var cap_h := size * 7.0 / 11.0
	var ty := roundf(at.y + (8.0 * a - cap_h) * 0.5 - (font.get_ascent(size) - cap_h))
	var col := _c(&"mint") if color_on_dark else HudKit.count_color(int(c.get("n", 0)) <= 0, clock)
	HudKit.draw_number(ci, Vector2(at.x + 11 * a, ty), RailState.count_text(c), size, col, a)


static func _rounds(ci: CanvasItem, at: Vector2, box_h: int, a: float, v: Dictionary) -> void:
	var rr := HudKit.rounds_of(v.snap)
	if rr.kind == &"":
		return
	var h := HudKit.rounds_size(rr).y
	HudKit.draw_rounds(ci, at + Vector2(0, floorf((box_h - h) * 0.5)) * a, rr, a)


# --- HEARTS -------------------------------------------------------------------------------------------

static func _draw_hearts_look(ci: CanvasItem, o: Vector2, a: float, up: bool, v: Dictionary) -> void:
	var s := _slots(HudStyle.HEARTS, up, v)
	if _on(v, HudStyle.HP):
		var hp := _hp(v)
		if hp.on:
			var b: Rect2i = s[HudStyle.HP]
			var beat := _beat(hp.hp, hp.max)
			for i in int(hp.max):
				var full := i < int(hp.hp)
				var line := i / PER   # the row (band) or the stack (column)
				var k := i % PER
				var cell: Vector2
				if up:   # stacks fill from the bottom, every stack standing on the same floor
					cell = Vector2(line * HudKit.HEART_STEP, (mini(PER, int(hp.max)) - 1 - k) * (HudKit.HEART_H + 1))
				else:
					cell = Vector2(k * HudKit.HEART_STEP, line * (HudKit.HEART_H + 1))
				if beat and full:
					cell.y -= 1
				CabinetArt.hud(ci, &"heart" if full else &"heart_empty", o + (Vector2(b.position) + cell) * a, a)
	if _on(v, HudStyle.DASH):
		var d := _dash(v)
		if d.on:
			var b: Rect2i = s[HudStyle.DASH]
			_dash_bar(ci, o + Vector2(b.position) * a, up, d, a, bool(v.fast))
	if _on(v, HudStyle.COUNT):
		var b: Rect2i = s[HudStyle.COUNT]
		_count(ci, o + Vector2(b.position) * a, a, v)
	if _on(v, HudStyle.AMMO):
		var b: Rect2i = s[HudStyle.AMMO]
		_rounds(ci, o + Vector2(b.position) * a, b.size.y, a, v)


## The dash bar: SEGS segments in an ink track, filled from the start (a band: left to right; a
## column: bottom to top). Ready: every segment gold, blinking (steady under reduce flashing).
static func _dash_bar(ci: CanvasItem, at: Vector2, up: bool, d: Dictionary, a: float, blink_on: bool) -> void:
	var len := SEGS * (SEG.x + 1) + 1
	var track := Rect2(at - Vector2(1, 1) * a, (Vector2(SEG.y + 2, len) if up else Vector2(len, SEG.y + 2)) * a)
	ci.draw_rect(track, _c(&"ink"))
	var lit: float = float(d.frac) * SEGS
	for i in SEGS:
		var col := _c(&"mint") if i < floori(lit) else (_c(&"mint_lo") if float(i) < lit else _c(&"plum_d"))
		if bool(d.ready):
			col = _c(&"gold") if blink_on else _c(&"gold_lo")
		var r := Rect2(Vector2(0, (SEGS - 1 - i) * (SEG.x + 1)), Vector2(SEG.y, SEG.x)) if up \
				else Rect2(Vector2(i * (SEG.x + 1), 0), Vector2(SEG.x, SEG.y))
		ci.draw_rect(Rect2(at + r.position * a, r.size * a), col)


# --- CAMCORDER ----------------------------------------------------------------------------------------

static func _draw_camcorder(ci: CanvasItem, o: Vector2, r: Rect2, a: float, up: bool, v: Dictionary) -> void:
	# The viewfinder: ink rim, dark glass, faint scanlines, the gold corners.
	ci.draw_rect(r, _c(&"ink"))
	ci.draw_rect(r.grow(-a), _c(&"night"))
	var y := r.position.y + 2.0 * a
	while y < r.end.y - a:
		ci.draw_rect(Rect2(r.position.x + a, y, r.size.x - 2.0 * a, maxf(1.0, a * 0.34)), Color(_c(&"mint"), 0.05))
		y += 2.0 * a
	var g := _c(&"gold")
	var w := r.size.x / a
	var h := r.size.y / a
	for cx: float in [2.0, w - 5.0]:
		for cy: float in [2.0, h - 3.0]:
			_px(ci, o, cx, cy, 3, 1, g, a)
	for cx: float in [2.0, w - 3.0]:
		for cy: float in [2.0, h - 5.0]:
			_px(ci, o, cx, cy, 1, 3, g, a)
	var s := _slots(HudStyle.CAMCORDER, up, v)
	var hp := _hp(v)
	var osd := _c(&"mint") if not hp.on or int(hp.max) <= 0 or float(hp.hp) / float(hp.max) > 0.2 else _c(&"coral")
	# REC: the dot blinks (steady under reduce flashing), the letters stay.
	if bool(v.slow):
		_px(ci, o, PAD + 1, PAD + 1, 2, 2, _c(&"red"), a)
	var fs := CabinetLayout.text_px(1, float(v.s))
	RailFrame.text(ci, o + Vector2(PAD + 5, PAD) * a, "REC", fs, _c(&"red"))
	if _on(v, HudStyle.HP) and hp.on:
		var b: Rect2i = s[HudStyle.HP]
		_packs(ci, o + Vector2(b.position) * a, up, int(hp.hp), int(hp.max), osd, a)
	if _on(v, HudStyle.DASH):
		var d := _dash(v)
		if d.on:
			var b: Rect2i = s[HudStyle.DASH]
			var at := o + Vector2(b.position) * a
			if not up:
				RailFrame.text(ci, at - Vector2(6, 1) * a, "D", fs, _c(&"gold") if d.ready else _c(&"mint"))
			_meter(ci, at, up, d, a, bool(v.fast))
			if d.ready and bool(v.fast) and not up:
				RailFrame.text(ci, at + Vector2(TICKS * 2 + 3, -1) * a, "READY", fs, _c(&"gold"))
	if _on(v, HudStyle.COUNT):
		var b: Rect2i = s[HudStyle.COUNT]
		_count(ci, o + Vector2(b.position) * a, a, v, true)
	if _on(v, HudStyle.AMMO):
		var b: Rect2i = s[HudStyle.AMMO]
		_rounds(ci, o + Vector2(b.position) * a, b.size.y, a, v)


## Battery packs of PACK cells: one per five max health; the first packs fill first (the last one
## drains first). A band: side by side, each lying flat; a column: two wide, each standing.
static func _packs(ci: CanvasItem, at: Vector2, up: bool, hp: int, mx: int, col: Color, a: float) -> void:
	var n := ceili(mx / float(PACK))
	var left := hp
	for k in n:
		var cells := mini(PACK, mx - k * PACK)
		var on := clampi(left, 0, cells)
		left -= on
		var p := Vector2(k * (PACK * CELL + 7), 0) if not up else Vector2((k % 2) * 10, (k / 2) * (PACK * CELL + 8))
		var len := cells * CELL
		if not up:   # the shell, the dark inside, the nub on the right
			_px(ci, at, p.x, p.y, len + 4, 7, col, a)
			_px(ci, at, p.x + 1, p.y + 1, len + 2, 5, _c(&"night"), a)
			_px(ci, at, p.x + len + 4, p.y + 2, 2, 3, col, a)
			for i in cells:
				if i < on:
					_px(ci, at, p.x + 2 + i * CELL, p.y + 2, CELL - 1, 3, col, a)
				else:
					_px(ci, at, p.x + 2 + i * CELL, p.y + 4, CELL - 1, 1, _c(&"plum_d"), a)
		else:   # standing: the nub on top, cells filled from the bottom
			_px(ci, at, p.x, p.y + 2, 7, len + 4, col, a)
			_px(ci, at, p.x + 1, p.y + 3, 5, len + 2, _c(&"night"), a)
			_px(ci, at, p.x + 2, p.y, 3, 2, col, a)
			for i in cells:
				var cy := p.y + 4 + (cells - 1 - i) * CELL
				if i < on:
					_px(ci, at, p.x + 2, cy, 3, CELL - 1, col, a)
				else:
					_px(ci, at, p.x + 4, cy, 1, CELL - 1, _c(&"plum_d"), a)


## The tick meter: TICKS ticks, every fourth one long, lit up to the dash's charge; gold when ready.
static func _meter(ci: CanvasItem, at: Vector2, up: bool, d: Dictionary, a: float, blink_on: bool) -> void:
	var lit := floori(float(d.frac) * TICKS)
	for i in TICKS:
		var tall := i % 4 == 3
		var col := _c(&"mint") if i < lit else _c(&"plum_d")
		if bool(d.ready):
			col = _c(&"gold") if blink_on else _c(&"gold_lo")
		if up:
			_px(ci, at, 0 if tall else 1, (TICKS - 1 - i) * 2, 5 if tall else 3, 1, col, a)
		else:
			_px(ci, at, i * 2, 0 if tall else 1, 1, 5 if tall else 3, col, a)
