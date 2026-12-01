class_name CabinetSurvivalDock
extends Control
## M48.6f: the Survival dock (PLAN 0.9.2 "In the deck"; the mockup's .svrow), in the cabinet's
## deck right of the caption, where the Arcade and Auto docks stand on their paths. It takes the
## place of the rail's AMMO module there.
##
## Left to right: the gun tile (the held gun's splash art, its name, its rank chip and rank pips;
## a SIDEARM or FOUND tab), the rounds (the revolver's cylinder: one chamber per round of its
## load, brass when loaded, dark when spent, the reload arc filling around it while it reloads,
## "4/6" or "RELOAD" under it; a scavenged gun shows its ammo left, "18/24", a six-segment bar
## and "AMMO" or "LOW"), then the pickups row (the crates taken with the kit's ammo crate, and
## once a passive runs on a battery its charge with the kit's battery: the seconds left and a
## bar), then a short hint ("battery:" / "2 of 3" for the session's scripted batteries;
## otherwise what the sidearm or the crates do).
##
## M69a (Survival's hot reload): once the hot reload is live, a GOLD tile joins the pickups row:
## the perfect reloads big in gold, "MISS n" (the jams) under them; while the sweep runs the hint
## says what R does there. M69b: the tile's title is GOLD (it was RELOAD, read twice beside the
## cylinder's own "RELOAD" while reloading): the word RELOAD shows once, under the cylinder.
##
## It draws RailFrame.snap (RailState's AMMO) and the pickups' count of batteries taken
## (CabinetPickups), and writes nothing. A tile flashes when a pickup lands in it (CabinetPickups
## draws that). What moves by itself: nothing. Presentation only: no RNG, no Tuning, no rules.

const AT := Vector2(513, 3)   ## the dock's top-left in the deck (design px), as the other docks'
const H := 40                 ## a tile's height (art px)
const GUN_W := 62
const ROUNDS_W := 40
const PICK_W := 30
const GAP := 2
const HINT_GAP := 4
const RIGHT_PAD := 4
const WIN := Vector2i(58, 26) ## the gun's art window (a 26-row crop of the 58x34 splash)
const CYL := Vector2i(20, 16) ## the cylinder's centre in the rounds tile
const CYL_R := 10             ## its body; the ink rim at CYL_R + 1, the reload arc at CYL_R + 2
const CHAMBER_R := 6          ## the chambers' centres from the middle
const LOW := 0.3
const C_TEXT := "#f3e2b8"
const C_DIM := "#a08cb8"
const C_LOW := "#ff6b5a"
const C_GOLD := "#ffd84a"
const C_MINT := "#6cf0c2"
const C_RELOAD := "#ff9a6b"
const C_PINK := "#ffc0d0"
const C_METAL := "#5a4878"
const C_METAL_HI := "#8a76ac"
const C_SEG_OFF := "#4e3866"  ## an empty cell (the spent chambers' plum)

var frame: Node               ## the CabinetFrame


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


# --- What it shows (tests and captures read these) ------------------------------------------------

func ammo() -> Dictionary:
	if frame == null or not is_instance_valid(frame) or frame.snap.is_empty():
		return {}
	var p: Dictionary = frame.snap.path
	return p.get("ammo", {}) if p.get("kind", &"") == &"ammo" else {}


## The dock shows: the cabinet is on, on a live game whose path grows by pickups (Survival).
func shown() -> bool:
	return frame != null and is_instance_valid(frame) and bool(frame.get(&"on")) and frame.layout.get("cabinet", false) \
			and not ammo().is_empty()


## The gun tile: {id, name, rank, cap, tab ("SIDEARM" / "FOUND"), sidearm}. Empty with no gun.
func gun() -> Dictionary:
	var d := ammo()
	if d.is_empty() or StringName(d.get("id", &"")) == &"":
		return {}
	var side := bool(d.get("on_sidearm", false)) or StringName(d.id) == StringName(d.get("sidearm_id", &""))
	return {"id": StringName(d.id), "name": String(d.get("name", d.title)), "rank": int(d.rank), "cap": int(d.cap),
			"tab": "SIDEARM" if side else "FOUND", "sidearm": side}


## The rounds tile: {kind: &"cylinder" / &"ammo" / &"none", chambers, loaded, reload (0..1, -1
## not reloading), left, total, low, text (the row under it)}.
func rounds() -> Dictionary:
	var d := ammo()
	var out := {"kind": &"none", "chambers": 0, "loaded": 0, "reload": -1.0, "left": 0, "total": 0, "low": false,
			"text": ""}
	if d.is_empty():
		return out
	var mag := int(d.get("magazine", 0))
	if mag > 0:
		var reload := float(d.get("reload", -1.0))
		out.kind = &"cylinder"
		out.chambers = mini(mag, 8)
		out.reload = reload
		out.loaded = 0 if reload >= 0.0 else mini(int(d.get("mag", 0)), int(out.chambers))
		out.left = int(out.loaded)
		out.total = mag
		out.low = reload < 0.0 and int(out.loaded) <= 1
		out.text = "RELOAD" if reload >= 0.0 else "%d/%d" % [int(out.loaded), mag]
		return out
	if int(d.get("total", -1)) > 0:
		out.kind = &"ammo"
		out.left = maxi(0, int(d.left))
		out.total = int(d.total)
		out.low = float(out.left) <= float(out.total) * LOW
		out.text = "LOW" if bool(out.low) else "AMMO"
		return out
	out.text = "NO LIMIT"
	return out


## The six-segment bar of a scavenged gun's ammo: segments lit.
func ammo_segments() -> int:
	var r := rounds()
	if r.kind != &"ammo" or int(r.total) <= 0:
		return 0
	return clampi(ceili(6.0 * float(r.left) / float(r.total) - 0.0001), 0, 6)


## The chambers, clockwise from the top: [{at (cell offset from the cylinder's centre), loaded}].
func chambers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var r := rounds()
	var n := int(r.chambers)
	for k in n:
		var ang := TAU * k / maxf(1.0, float(n))
		out.append({"at": Vector2i(roundi(sin(ang) * CHAMBER_R), -roundi(cos(ang) * CHAMBER_R)), "loaded": k < int(r.loaded)})
	return out


## The pickups row: [{slot: &"crates" / &"battery", label, value (the text under the icon), n
## (crates) or frac (the battery's charge 0..1), low}]. The battery only once a passive runs on one.
func pickups() -> Array[Dictionary]:
	var d := ammo()
	var out: Array[Dictionary] = []
	if d.is_empty():
		return out
	out.append({"slot": &"crates", "label": "CRATES", "value": str(int(d.get("crates", 0))), "n": int(d.get("crates", 0)),
			"frac": 0.0, "low": false})
	var sw: Dictionary = d.get("sweep", {})
	if bool(sw.get("live", false)):   # M69a: the hot reload's count
		out.append({"slot": &"reload", "label": "GOLD", "value": "MISS %d" % int(sw.get("missed", 0)),
				"n": int(sw.get("perfect", 0)), "frac": 0.0, "low": int(sw.get("missed", 0)) > 0})
	if String(d.get("battery_title", "")) != "" and float(d.get("battery", -1.0)) >= 0.0:
		var left := float(d.battery)
		var f := clampf(left / maxf(0.001, float(d.get("battery_full", 0.0))), 0.0, 1.0)
		out.append({"slot": &"battery", "label": String(d.battery_title).to_upper(),
				"value": "%d S" % ceili(left - 0.0001) if left > 0.0 else "OUT", "n": 0, "frac": f, "low": f < LOW})
	return out


## The batteries taken this session (CabinetPickups counts them as they land).
func batteries_taken() -> int:
	var pk: Variant = frame.get(&"pickups") if frame != null and is_instance_valid(frame) else null
	return int((pk as Node).get(&"batteries")) if pk != null and is_instance_valid(pk) else 0


## The hint right of the tiles: [{t, c}] rows (c: &"plain" / &"pink"). M64.5 (the flow review's
## G4): each says what the player does and gets, in words a newcomer reads ("batteries:" /
## "0 of 1 found", "open a crate:" / "a new gun.").
func hint() -> Array[Dictionary]:
	var d := ammo()
	var out: Array[Dictionary] = []
	if d.is_empty():
		return out
	var drops := int(d.get("battery_drops", 0))
	if bool((d.get("sweep", {}) as Dictionary).get("on", false)):   # M69a: the sweep runs
		out.append({"t": "%s in the gold:" % InputSetup.key_label(&"reload"), "c": &"plain"})
		out.append({"t": "instant, 2 hot.", "c": &"pink"})
		return out
	if String(d.get("battery_title", "")) != "":
		if drops > 0:
			out.append({"t": "batteries:", "c": &"plain"})
			out.append({"t": "%d of %d found" % [mini(batteries_taken(), drops), drops], "c": &"pink"})
		else:
			out.append({"t": "batteries:", "c": &"plain"})
			out.append({"t": "they refill it.", "c": &"pink"})
		return out
	var g := gun()
	if not g.is_empty() and not bool(g.sidearm):
		out.append({"t": "gun runs dry:", "c": &"plain"})
		out.append({"t": "%s back." % String(d.get("sidearm", "Revolver")), "c": &"pink"})
		return out
	out.append({"t": "open a crate:", "c": &"plain"})
	out.append({"t": "a new gun.", "c": &"pink"})
	return out


# --- Layout (window px) ---------------------------------------------------------------------------

func _a() -> float:
	return float(frame.call(&"art"))


## M62c: the frame places it: in the deck (or the side column's panel card), or as a strip on the
## view's bottom edge.
func origin() -> Vector2:
	return frame.dock_origin(H, true)


## Each tile's rect by slot (&"gun", &"rounds", &"crates", &"battery").
func tile_rects() -> Dictionary:
	var a := _a()
	var o := origin()
	var out := {}
	var x := 0
	if col():   # M64.15: stacked: the gun, the rounds under it, the pickups two to a row
		out[&"gun"] = Rect2(o, Vector2(GUN_W, H) * a)
		out[&"rounds"] = Rect2(o + Vector2((GUN_W - ROUNDS_W) / 2, H + GAP) * a, Vector2(ROUNDS_W, H) * a)
		var ps := pickups()
		for i in ps.size():
			var alone := i == ps.size() - 1 and i % 2 == 0
			var px := (GUN_W - PICK_W) / 2 if alone else (i % 2) * (PICK_W + GAP)
			out[ps[i].slot] = Rect2(o + Vector2(px, (2 + i / 2) * (H + GAP)) * a, Vector2(PICK_W, H) * a)
		return out
	out[&"gun"] = Rect2(o, Vector2(GUN_W, H) * a)
	x += GUN_W + GAP
	out[&"rounds"] = Rect2(o + Vector2(x, 0) * a, Vector2(ROUNDS_W, H) * a)
	x += ROUNDS_W + GAP
	var y := 0
	var wrap := int(frame.dock_wrap(true))   # M62c: the side column: the pickups on a second row
	for p: Dictionary in pickups():
		if wrap > 0 and x + PICK_W > wrap:
			x = 0
			y += H + GAP
		out[p.slot] = Rect2(o + Vector2(x, y) * a, Vector2(PICK_W, H) * a)
		x += PICK_W + GAP
	return out


## M64.15 (owner: a genre piece in a column is stacked): the dock is in a column.
func col() -> bool:
	return frame != null and int(frame.dock_wrap(true)) > 0


## M64.15: the stacked dock's height in art px (the gun, the rounds, the pickups' rows).
func col_h() -> int:
	return (2 + ceili(maxi(1, pickups().size()) / 2.0)) * (H + GAP) - GAP


## A tile's rect (the gun's when the slot is not shown): the pickups fly there.
func slot_rect(slot: StringName) -> Rect2:
	var rs := tile_rects()
	return rs.get(slot, rs.get(&"gun", Rect2(origin(), Vector2(GUN_W, H) * _a())))


## The hint's box: right of the last tile to inside the deck's right edge.
func hint_rect() -> Rect2:
	var a := _a()
	var right := 0.0
	for r: Rect2 in tile_rects().values():
		right = maxf(right, r.end.x)
	if int(frame.dock_wrap(true)) > 0:
		return Rect2(origin(), Vector2.ZERO)   # M62c: no room for the hint in the side column
	var x := right + HINT_GAP * a
	return Rect2(Vector2(x, origin().y + 4 * a), Vector2(maxf(0.0, float(frame.dock_end(true)) - RIGHT_PAD * a - x), 30 * a))


func rect() -> Rect2:
	var r := Rect2(origin(), Vector2.ZERO)
	for t: Rect2 in tile_rects().values():
		r = r.merge(t)
	return r.merge(hint_rect())


## The art window's rect inside the gun tile.
func window_rect() -> Rect2:
	var r := slot_rect(&"gun")
	return Rect2(r.position + Vector2(2, 2) * _a(), Vector2(WIN) * _a())


## The gun's name row (under the window).
func name_rect() -> Rect2:
	var r := slot_rect(&"gun")
	var a := _a()
	return Rect2(r.position + Vector2(3, WIN.y + 3) * a, Vector2(GUN_W - 6, 8) * a)


## The row of text at a tile's bottom (the rounds' and the pickups').
func row_rect(slot: StringName) -> Rect2:
	var r := slot_rect(slot)
	var a := _a()
	return Rect2(Vector2(r.position.x + 2 * a, r.position.y + 30 * a), Vector2(r.size.x - 4 * a, 8 * a))


func _text_size() -> int:
	return CabinetLayout.text_px(2, float(frame.s()))


func _process(_delta: float) -> void:
	var on := shown()
	if visible != on:
		visible = on
	if on:
		queue_redraw()


# --- The art --------------------------------------------------------------------------------------

## A kit icon (20x14: the guns kit's small art, its backdrop key skipped), baked once.
static func icon_tex(id: StringName) -> ImageTexture:
	return ArcadePaint.texture("sv_icon:%s" % id, func() -> Image:
		var img := ArcadePaint.canvas(20, 14)
		if ArcadeArt.ICON.has(id):
			ArcadePaint.blit(img, ArcadeArt.ICON[id], ArcadeArt.GUN_RAMP, 0, 0, "z")
		return img)


## The rows of the gun's splash the window shows: the 26 around its ink box's centre.
static func crop_y(id: StringName) -> int:
	var m: Dictionary = ArcadeArt.SPLASH_META.get(id, {})
	return clampi(int(m.get("cy", 17)) - WIN.y / 2, 0, ArcadePaint.ART_H - WIN.y)


# --- Drawing --------------------------------------------------------------------------------------

func _text_y(top: float, h: float, size: int) -> float:
	var font := UiTheme.pixel_font()
	var cap := size * 7.0 / 11.0
	return roundf(top + (h - cap) * 0.5 - (font.get_ascent(size) - cap))


func _tex(t: Texture2D, at: Vector2) -> void:
	draw_texture_rect(t, Rect2(at, Vector2(t.get_size()) * _a()), false)


func _row(r: Rect2, t: String, col: Color, bold := false) -> void:
	var size := RailFrame.fit(t, _text_size(), r.size.x, bold, 11)
	RailFrame.text(self, Vector2(r.position.x, _text_y(r.position.y, r.size.y, size)), t, size, col, bold,
			HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _draw() -> void:
	if not shown():
		return
	var rs := tile_rects()
	frame.draw_strip_back(self, rect(), true)   # M62c: readable over the arena as a strip
	for slot: StringName in rs:
		CabinetArt.draw9_rect(self, &"host", rs[slot], _a())
	_draw_gun()
	_draw_rounds()
	for p: Dictionary in pickups():
		_draw_pickup(p)
	_draw_hint()


func _draw_gun() -> void:
	if CabinetArt.minimal():
		_draw_gun_minimal()
		return
	var g := gun()
	var a := _a()
	var win := window_rect()
	draw_rect(win, CabinetArt.c(&"plum_d"))
	if g.is_empty():
		_row(name_rect(), "EMPTY", CabinetArt.hex(C_DIM))
		return
	var id: StringName = g.id
	var art := ArcadePaint.art_tex(id, false, 0, [] if ArcadePaint.has_splash(id) else [id])
	draw_texture_rect_region(art, win, Rect2(0, crop_y(id), WIN.x, WIN.y))
	draw_rect(Rect2(Vector2(win.position.x, win.end.y), Vector2(win.size.x, a)), CabinetArt.c(&"ink"))
	# The rank chip at the window's top-left, the rank pips at its bottom-right (the barrel
	# runs along the top), on the tab's row.
	_tex(ArcadePaint.rank_tex(int(g.rank)), win.position + Vector2(1, 1) * a)
	var cap := int(g.cap)
	for i in cap:
		var o: StringName = &"pip_on" if i < int(g.rank) else &"pip_off"
		CabinetArt.orn(self, o, Vector2(win.end.x - (cap - i) * 6 * a, win.end.y - 7 * a), a)
	# The SIDEARM / FOUND tab on the window's bottom-left.
	var tab := ArcadePaint.tab_tex(String(g.tab), bool(g.sidearm))
	_tex(tab, Vector2(win.position.x + a, win.end.y - (tab.get_height() + 1) * a))
	_row(name_rect(), String(g.name), CabinetArt.hex(C_TEXT))


func _draw_rounds() -> void:
	if CabinetArt.minimal():
		_draw_rounds_minimal()
		return
	var r := rounds()
	var t := slot_rect(&"rounds")
	var a := _a()
	var row := row_rect(&"rounds")
	match r.kind:
		&"cylinder":
			var c := t.position + Vector2(CYL) * a
			for dy in range(-CYL_R, CYL_R + 1):
				for dx in range(-CYL_R, CYL_R + 1):
					if dx * dx + dy * dy <= CYL_R * CYL_R + CYL_R:
						draw_rect(Rect2(c + Vector2(dx, dy) * a, Vector2(a, a)), CabinetArt.hex(C_METAL))
			CabinetArt.draw_ring(self, c, CYL_R + 1, a, CabinetArt.c(&"ink"))
			CabinetArt.draw_ring(self, c + Vector2(-1, -1) * a, CYL_R - 1, a, CabinetArt.hex(C_METAL_HI), 0.25)
			for ch: Dictionary in chambers():
				var at: Vector2i = ch.at
				CabinetArt.orn(self, &"pip_on" if bool(ch.loaded) else &"pip_off", c + Vector2(at - Vector2i(2, 2)) * a, a)
			draw_rect(Rect2(c - Vector2(1, 1) * a, Vector2(3, 3) * a), CabinetArt.c(&"ink"))
			draw_rect(Rect2(c, Vector2(a, a)), CabinetArt.hex(C_METAL_HI))
			var reload := float(r.reload)
			if reload >= 0.0:
				CabinetArt.draw_ring(self, c, CYL_R + 2, a, CabinetArt.c(&"ink"))
				CabinetArt.draw_ring(self, c, CYL_R + 2, a, CabinetArt.hex(C_RELOAD), reload)
			var col := C_RELOAD if reload >= 0.0 else (C_LOW if bool(r.low) else C_TEXT)
			_row(row, String(r.text), CabinetArt.hex(col), true)
		&"ammo":
			var big := CabinetLayout.text_px(3, float(frame.s()))
			var small := _text_size()
			var n := str(int(r.left))
			var rest := "/%d" % int(r.total)
			var w := RailFrame.text_w(n, big, true) + RailFrame.text_w(rest, small)
			var x := roundf(t.get_center().x - w * 0.5)
			var top := t.position.y + 5 * a
			var font := UiTheme.pixel_font(true)
			var base := top + font.get_ascent(big)
			RailFrame.text(self, Vector2(x, top), n, big, CabinetArt.hex(C_LOW if bool(r.low) else C_GOLD), true)
			var fs := UiTheme.pixel_font()
			RailFrame.text(self, Vector2(x + RailFrame.text_w(n, big, true), base - fs.get_ascent(small)), rest, small,
					CabinetArt.hex(C_DIM))
			# The six-cell bar, centred: an ink well 31x5, a 4x3 cell every 5 art px.
			var lit := ammo_segments()
			var well := Rect2(t.position + Vector2(floorf((ROUNDS_W - 31) * 0.5), 21) * a, Vector2(31, 5) * a)
			draw_rect(well, CabinetArt.c(&"ink"))
			var on := CabinetArt.hex(C_LOW if bool(r.low) else C_GOLD)
			for i in 6:
				var cell := Rect2(well.position + Vector2(1 + i * 5, 1) * a, Vector2(4, 3) * a)
				draw_rect(cell, on if i < lit else CabinetArt.hex(C_SEG_OFF))
			_row(row, String(r.text), CabinetArt.hex(C_LOW if bool(r.low) else C_DIM), true)
		_:
			_tex(icon_tex(StringName(gun().get("id", &""))), t.position + Vector2(10, 9) * a)
			_row(row, String(r.text), CabinetArt.hex(C_DIM), true)


func _draw_pickup(p: Dictionary) -> void:
	if CabinetArt.minimal():
		_draw_pickup_minimal(p)
		return
	var t := slot_rect(p.slot)
	var a := _a()
	var tab := ArcadePaint.tab_tex(String(p.label), false)
	_tex(tab, Vector2(roundf(t.get_center().x / a - tab.get_width() * 0.5) * a, t.position.y + 2 * a))
	var row := row_rect(p.slot)
	if p.slot == &"reload":   # M69a: the perfect reloads, big in gold; the misses under them
		var big := CabinetLayout.text_px(3, float(frame.s()))
		var n := str(int(p.n))
		RailFrame.text(self, Vector2(roundf(t.get_center().x - RailFrame.text_w(n, big, true) * 0.5), t.position.y + 12 * a),
				n, big, CabinetArt.hex(C_GOLD), true)
		_row(row, String(p.value), CabinetArt.hex(C_LOW if bool(p.low) else C_DIM), true)
		return
	_tex(icon_tex(&"ammo" if p.slot == &"crates" else &"battery"), t.position + Vector2(5, 10) * a)
	if p.slot == &"battery":
		# The charge: a bar under the icon (mint, coral when low).
		var bar := Rect2(t.position + Vector2(4, 25) * a, Vector2(PICK_W - 8, 3) * a)
		draw_rect(bar, CabinetArt.c(&"ink"))
		var inner := bar.grow(-a)
		draw_rect(inner, CabinetArt.hex(C_SEG_OFF))
		var fw := roundf(inner.size.x / a * float(p.frac)) * a
		if fw > 0.0:
			draw_rect(Rect2(inner.position, Vector2(fw, inner.size.y)), CabinetArt.hex(C_LOW if bool(p.low) else C_MINT))
		_row(row, String(p.value), CabinetArt.hex(C_LOW if bool(p.low) else C_MINT), true)
	else:
		_row(row, String(p.value), CabinetArt.hex(C_TEXT), true)


func _draw_hint() -> void:
	var box := hint_rect()
	var rows := hint()
	if box.size.x <= 0.0 or rows.is_empty():
		return
	var a := _a()
	var size := _text_size()
	var y := box.position.y
	for row: Dictionary in rows:
		var t := String(row.t)
		var fs := RailFrame.fit(t, size, box.size.x, false, 11)
		var col := CabinetArt.hex(C_PINK) if row.c == &"pink" else CabinetArt.hex(C_TEXT)
		RailFrame.text(self, Vector2(box.position.x, _text_y(y, 8 * a, fs)), t, fs, col)
		y += 9 * a


# --- M66.1: the dock in Minimal (the mockup's dockSurv: paper, ink, one colour) -------------------

## A small-caps label centred over a tile's top (the SIDEARM / FOUND tab, CRATES, BATTERY).
func _label_minimal(t: Rect2, s: String, col := MinimalArt.MUTED) -> void:
	var a := _a()
	var fs := MinimalCards.fit(s.to_upper(), roundi(a * 2.8), t.size.x - 4 * a, true)
	MinimalCards.label(self, t.position.x, t.position.y + 6 * a, s, fs, col, HORIZONTAL_ALIGNMENT_CENTER, t.size.x)


## The gun tile: its glyph in a hairline window, the tab over it, rank pips, the name under it.
func _draw_gun_minimal() -> void:
	var g := gun()
	var a := _a()
	var win := window_rect()
	MinimalArt.stroke(self, MinimalArt.rrect_pts(win.grow(-0.5), 2.0 * a), MinimalArt.HAIR, 1.0)
	if g.is_empty():
		_row(name_rect(), "EMPTY", MinimalArt.MUTED_LIGHT)
		return
	MinimalCards.glyph(self, g.id, win.get_center() + Vector2(0, a), a * 0.75)
	var tab := String(g.tab)
	MinimalCards.label(self, win.position.x + 2 * a, win.position.y + 4.5 * a, tab, roundi(a * 2.6),
			MinimalArt.MUTED if bool(g.sidearm) else MinimalArt.GOLD)
	var cap := int(g.cap)
	MinimalCards.pips(self, win.end.x - (cap - 0.5) * 4 * a, win.end.y - 3 * a, 4 * a, 1.1 * a, int(g.rank), 0, cap, 1.0)
	_row(name_rect(), String(g.name), MinimalArt.INK)


## The rounds: the cylinder (a paper drum, a gold round per loaded chamber, the teal reload arc),
## a scavenged gun's ammo (its count and a thin bar), or the gun's glyph.
func _draw_rounds_minimal() -> void:
	var r := rounds()
	var t := slot_rect(&"rounds")
	var a := _a()
	var row := row_rect(&"rounds")
	match r.kind:
		&"cylinder":
			var c := t.position + Vector2(CYL) * a
			MinimalArt.disc(self, c, (CYL_R + 0.5) * a, MinimalArt.CARD, MinimalArt.INK, 1.3)
			for ch: Dictionary in chambers():
				var at: Vector2i = ch.at
				var p := c + Vector2(at) * a
				if bool(ch.loaded):
					MinimalArt.disc(self, p, 2.2 * a, MinimalArt.GOLD, MinimalArt.INK, 1.1)
				else:
					MinimalArt.ring(self, p, 2.2 * a, MinimalArt.a(MinimalArt.INK, 0.35), 1.0)
			draw_circle(c, 1.2 * a, MinimalArt.INK, true, -1.0, true)
			var reload := float(r.reload)
			if reload >= 0.0:
				MinimalArt.ring(self, c, (CYL_R + 2) * a, MinimalArt.a(MinimalArt.INK, 0.15), 1.0)
				draw_arc(c, (CYL_R + 2) * a, -PI / 2.0, -PI / 2.0 + TAU * clampf(reload, 0.0, 1.0), 32, MinimalArt.PLAYER, 2.0, true)
			_row(row, String(r.text), MinimalArt.PLAYER if reload >= 0.0 else (MinimalArt.DANGER if bool(r.low) else MinimalArt.INK), true)
		&"ammo":
			var low := bool(r.low)
			var big := CabinetLayout.text_px(3, float(frame.s()))
			var small := _text_size()
			var n := str(int(r.left))
			var rest := "/%d" % int(r.total)
			var w := MinimalCards.text_w(n, big, true) + MinimalCards.text_w(rest, small)
			var x := roundf(t.get_center().x - w * 0.5)
			var base := t.position.y + 5 * a + big * 0.8
			MinimalCards.text(self, x, base, n, big, MinimalArt.DANGER if low else MinimalArt.INK, true)
			MinimalCards.text(self, x + MinimalCards.text_w(n, big, true), base, rest, small, MinimalArt.MUTED)
			var well := Rect2(t.position + Vector2(floorf((ROUNDS_W - 31) * 0.5), 23) * a, Vector2(31, 1) * a)
			draw_rect(well, MinimalArt.a(MinimalArt.INK, 0.12))
			draw_rect(Rect2(well.position, Vector2(well.size.x * ammo_segments() / 6.0, well.size.y)), MinimalArt.DANGER if low else MinimalArt.INK)
			_row(row, String(r.text), MinimalArt.DANGER if low else MinimalArt.MUTED, true)
		_:
			MinimalCards.glyph(self, StringName(gun().get("id", &"")), t.position + Vector2(ROUNDS_W * 0.5, 16) * a, a * 0.6)
			_row(row, String(r.text), MinimalArt.MUTED, true)


## A pickup tile: its label, the crate or the battery cell, its count (or the charge's seconds).
func _draw_pickup_minimal(p: Dictionary) -> void:
	var t := slot_rect(p.slot)
	var a := _a()
	_label_minimal(t, String(p.label))
	var row := row_rect(p.slot)
	var c := t.position + Vector2(PICK_W * 0.5, 17) * a
	if p.slot == &"reload":   # M69a: the perfect reloads in gold, the misses under them
		var big := CabinetLayout.text_px(3, float(frame.s()))
		var n := str(int(p.n))
		MinimalCards.text(self, roundf(c.x - MinimalCards.text_w(n, big, true) * 0.5), c.y + big * 0.35, n, big, MinimalArt.GOLD, true)
		_row(row, String(p.value), MinimalArt.DANGER if bool(p.low) else MinimalArt.MUTED, true)
	elif p.slot == &"battery":
		MinimalCards.cell(self, c, a * 0.5, float(p.frac))
		_row(row, String(p.value), MinimalArt.WARM if bool(p.low) else MinimalArt.PLAYER, true)
	else:
		MinimalCards.crate(self, c, a * 0.55)
		_row(row, String(p.value), MinimalArt.INK, true)
