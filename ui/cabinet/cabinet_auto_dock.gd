class_name CabinetAutoDock
extends Control
## M48.6e: the Auto dock (PLAN 0.9.2 "In the deck"; the mockup's .items and .fhint), in the
## cabinet's deck right of the caption, where the Arcade dock stands on that path. It takes the
## place of the rail's ITEMS module there (the XP bar is on the view: CabinetXp).
##
## Left to right: one cartridge per weapon slot (a held gun: its icon in the window, its name,
## six level LEDs, mint, gold at the cap with a MAX tag; a rare gun is gold with a small crown;
## READY on its top edge when EVOLVE will be offered for it; an evolved gun is the wide striped
## cartridge with a crown, its shots a second and MAX, and the HOTFIX slip on its bottom-right
## corner once the AI's live nerf landed; a free slot is dashed with a plus and "GUN"), a
## divider, one round-top token per passive slot (peach, pink LEDs; a free one says "PASSIVE"),
## then the hint: "Next evolve" with "Pistol + Haste > Minigun" (pink chip READY when it is
## the next level's), "Evolved" or "Hotfixed" once made, or "Rank 6 gun + its passive evolves"
## while nothing pairs yet.
##
## It draws RailFrame.snap (RailState's ITEMS) and writes nothing. During the evolve moment the
## level stage hides the two parents' cartridges (they are up in the view). What moves by
## itself: the evolved stripes (still under reduce flashing). Presentation only: no RNG, no
## Tuning, no rules.

const AT := Vector2(513, 3)   ## the dock's top-left in the deck (design px), as the Arcade dock's
const GAP := 1                ## between two cartridges (art px)
const SEP := 3                ## the divider's room: 1 px line with a px each side
const HINT_GAP := 4
const RIGHT_PAD := 6          ## the hint stops this far inside the deck's right edge
const PASSIVE_BASE := 10      ## slot ids: weapons 0.., passives PASSIVE_BASE..
const TICK_MS := 140          ## the stripes' clock (the mockup's)

var frame: Node               ## the CabinetFrame


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


# --- What it shows (tests and captures read these) ------------------------------------------------

func items() -> Dictionary:
	if frame == null or not is_instance_valid(frame) or frame.snap.is_empty():
		return {}
	var p: Dictionary = frame.snap.path
	return p.get("items", {}) if p.get("kind", &"") == &"items" else {}


## The dock shows: the cabinet is on, on a live game whose path grows by level-ups (Auto).
func shown() -> bool:
	return frame != null and is_instance_valid(frame) and bool(frame.get(&"on")) and frame.layout.get("cabinet", false) \
			and not items().is_empty()


func _stage() -> Node:
	var st: Variant = frame.get(&"levels")
	return st if st != null and is_instance_valid(st) else null


## The cartridges, left to right: {slot (an id: weapons 0.., passives PASSIVE_BASE..), kind:
## &"weapon" / &"evo" / &"pas" / &"empty" / &"empty_pas", id, name, rank, cap, rare, max, ready,
## launch, nerfed, rate ("30/S", evolved only), label (a free slot's "GUN" / "PASSIVE"),
## hidden (up in the view during the evolve moment)}.
func tiles() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var d := items()
	if d.is_empty():
		return out
	var cap := int(d.get("cap", 6))
	var ev: Dictionary = d.get("evo", {})
	var nerfed: Array = d.get("nerfed", [])
	var st := _stage()
	var hidden: Array = st.call(&"hidden_ids") if st != null else []
	var ws: Array = d.weapons
	for i in maxi(int(d.slots), ws.size()):
		if i >= ws.size():
			out.append({"slot": i, "kind": &"empty", "id": &"", "name": "", "label": "GUN", "rank": 0, "cap": cap,
					"rare": false, "max": false, "ready": false, "launch": false, "nerfed": false, "rate": "", "hidden": false})
			continue
		var w: Dictionary = ws[i]
		var id: StringName = w.get("id", &"")
		var evo := bool(w.get("evo", false))
		var rank := int(w.rank)
		var rate := float(w.get("rate", 0.0))
		out.append({"slot": i, "kind": &"evo" if evo else &"weapon", "id": id,
				"name": String(w.title).to_upper() if evo else String(w.title), "label": "", "rank": rank, "cap": cap,
				"rare": w.get("tier", &"common") in [&"rare", &"epic"], "max": not evo and rank >= cap,
				"ready": bool(ev.get("ready", false)) and StringName(ev.get("from", &"")) == id,
				"launch": bool(w.get("launch", false)), "nerfed": id in nerfed,
				"rate": "%d/S" % roundi(rate) if evo and rate > 0.0 else "", "hidden": id in hidden})
	var ps: Array = d.passives
	for j in maxi(int(d.passive_slots), ps.size()):
		if j >= ps.size():
			out.append({"slot": PASSIVE_BASE + j, "kind": &"empty_pas", "id": &"", "name": "", "label": "PASSIVE", "rank": 0,
					"cap": cap, "rare": false, "max": false, "ready": false, "launch": false, "nerfed": false, "rate": "",
					"hidden": false})
			continue
		var p: Dictionary = ps[j]
		var pid: StringName = p.get("id", &"")
		out.append({"slot": PASSIVE_BASE + j, "kind": &"pas", "id": pid, "name": String(p.title), "label": "",
				"rank": int(p.rank), "cap": cap, "rare": false, "max": int(p.rank) >= cap, "ready": false, "launch": false,
				"nerfed": false, "rate": "", "hidden": pid in hidden})
	return out


## The hint right of the cartridges: {chip ("READY" / "EVOLVED" / "HOTFIXED" / ""), rows:
## [{t, c}]} (c: &"plain" / &"pink"). Empty rows: nothing to say.
func hint() -> Dictionary:
	var d := items()
	var out := {"chip": "", "rows": [], "pair": ""}
	if d.is_empty():
		return out
	var ev: Dictionary = d.get("evo", {})
	var made := ""
	var nerfed := false
	for w: Dictionary in d.weapons:
		if bool(w.get("evo", false)):
			made = String(w.title)
			nerfed = nerfed or StringName(w.get("id", &"")) in (d.get("nerfed", []) as Array)
	if not ev.is_empty():
		out.pair = "%s + %s > %s" % [ev.from_title, ev.cat_title, ev.into_title]
		if bool(ev.ready):
			out.chip = "READY"
		# The pair on two rows (the hint is narrow): "Pistol + Haste", "> Minigun".
		out.rows = [{"t": "Next level:" if bool(ev.ready) else "Next evolve:", "c": &"plain"},
				{"t": "%s + %s" % [ev.from_title, ev.cat_title], "c": &"pink"}, {"t": "> %s" % ev.into_title, "c": &"pink"}]
		return out
	if made != "":
		out.chip = "HOTFIXED" if nerfed else "EVOLVED"
		out.rows = [{"t": made, "c": &"plain"}, {"t": "patched." if nerfed else "strong.", "c": &"pink"}]
		return out
	if _evolve_known():
		out.rows = [{"t": "Rank 6 gun + its", "c": &"plain"}, {"t": "passive evolves.", "c": &"pink"}]
	return out


## The `evolve` trick is live on this path (the hint teaches it only then).
func _evolve_known() -> bool:
	var runner: Variant = frame.game.get(&"path_runner") if frame.game != null and is_instance_valid(frame.game) else null
	return runner != null and is_instance_valid(runner) and (runner as Node).has_method(&"evolve_live") \
			and bool((runner as Node).call(&"evolve_live"))


# --- Layout (window px) ---------------------------------------------------------------------------

func _a() -> float:
	return float(frame.call(&"art"))


## The dock's top-left.
## M62c: the frame places it (the cartridges are always in the panel: the deck, or the side
## column's panel card, under the XP bar when that is in the panel too).
func origin() -> Vector2:
	return frame.dock_origin(AutoPaint.H, false) + Vector2(0, frame.xp_room()) * _a()


## Each cartridge's rect (its whole 41 art px box, the tags' head-room included), by slot id.
func tile_rects(wrap_in := -1) -> Dictionary:
	var out := {}
	var a := _a()
	var o := origin()
	var x := 0
	var y := 0
	var wrap := wrap_in if wrap_in >= 0 else int(frame.dock_wrap(false))   # M62c: the side column: the passives on a second row
	var ts := tiles()
	for i in ts.size():
		var t: Dictionary = ts[i]
		var w := AutoPaint.tile_w(t.kind)
		if wrap > 0 and x > 0 and (int(t.slot) == PASSIVE_BASE or x + w > wrap):
			x = 0
			y += AutoPaint.H + GAP
		elif int(t.slot) == PASSIVE_BASE:
			x += SEP
		out[int(t.slot)] = Rect2(o + Vector2(x, y) * a, Vector2(w, AutoPaint.H) * a)
		x += w + GAP
	return out


## M64.15: the cartridges' height in a column, art px (two to a row, the passives on rows of their own).
func col_h() -> int:
	var o := origin()
	var bottom := o.y
	for r: Rect2 in tile_rects(CabinetLayout.COL_DOCK_ART).values():
		bottom = maxf(bottom, r.end.y)
	return maxi(AutoPaint.H, ceili((bottom - o.y) / _a()))


## Slot `slot`'s rect (weapons 0.., passives PASSIVE_BASE..); the level stage flies to it.
func slot_rect(slot: int) -> Rect2:
	var r: Variant = tile_rects().get(slot)
	if r != null:
		return r
	return Rect2(origin(), Vector2(AutoPaint.W, AutoPaint.H) * _a())


## The slot a weapon or a passive id sits in (-1 none).
func slot_of(id: StringName) -> int:
	for t: Dictionary in tiles():
		if t.id == id and id != &"":
			return int(t.slot)
	return -1


## The first free slot of a kind (-1 none).
func free_slot(passive: bool) -> int:
	for t: Dictionary in tiles():
		if t.kind == (&"empty_pas" if passive else &"empty"):
			return int(t.slot)
	return -1


## The divider between the guns and the passives.
func divider_rect() -> Rect2:
	var rs := tile_rects()
	var a := _a()
	if not rs.has(PASSIVE_BASE):
		return Rect2()
	var p: Rect2 = rs[PASSIVE_BASE]
	if int(frame.dock_wrap(false)) > 0:
		return Rect2()   # M62c: wrapped: the passives are a row of their own
	return Rect2(Vector2(p.position.x - 2 * a, p.position.y + 12 * a), Vector2(a, 23 * a))


## The hint's box: right of the last cartridge to inside the deck's right edge.
func hint_rect() -> Rect2:
	var a := _a()
	var right := 0.0
	for r: Rect2 in tile_rects().values():
		right = maxf(right, r.end.x)
	if int(frame.dock_wrap(false)) > 0:
		return Rect2(origin(), Vector2.ZERO)   # M62c: no room for the hint in the side column
	var x := right + HINT_GAP * a
	var box := Rect2(Vector2(x, origin().y + 2 * a), Vector2(maxf(0.0, float(frame.dock_end(false)) - RIGHT_PAD * a - x), 39 * a))
	if bool(frame.xp_in_panel()):
		return Rect2(box.position, Vector2.ZERO)   # M62c: the XP bar is there (CabinetXp), with its own hint
	return box


## M62c: the room right of the cartridges in the deck, whatever shows there (the hint, or the XP
## bar when it is in the panel).
func side_room() -> Rect2:
	var a := _a()
	var right := 0.0
	for r: Rect2 in tile_rects().values():
		right = maxf(right, r.end.x)
	var x := right + HINT_GAP * a
	return Rect2(Vector2(x, origin().y + 2 * a), Vector2(maxf(0.0, float(frame.dock_end(false)) - RIGHT_PAD * a - x), 39 * a))


## The whole dock.
func rect() -> Rect2:
	var r := Rect2(origin(), Vector2.ZERO)
	for t: Rect2 in tile_rects().values():
		r = r.merge(t)
	return r.merge(hint_rect())


func _text_size() -> int:
	return CabinetLayout.text_px(2, float(frame.s()))


## The rect a cartridge's name sits in (inside its body, under the window).
func name_rect(t: Dictionary, r: Rect2) -> Rect2:
	var a := _a()
	var evo: bool = t.kind == &"evo"
	var y := AutoPaint.NAME_Y_EVO if evo else AutoPaint.NAME_Y
	return Rect2(r.position + Vector2(3, y) * a, Vector2(r.size.x - 6 * a, 7 * a))


## The HOTFIX slip's rect on a cartridge at `r`: on the window's bottom-right corner (over the MAX
## tag), right above the name, inside the body: the name stays readable.
func slip_rect(r: Rect2) -> Rect2:
	var a := _a()
	var sz := Vector2(AutoPaint.hotfix_tex().get_size()) * a
	return Rect2(Vector2(r.end.x - sz.x - a, r.position.y + (AutoPaint.NAME_Y_EVO - 1) * a - sz.y), sz)


## A free slot's label rect (under its plus).
func label_rect(r: Rect2) -> Rect2:
	var a := _a()
	return Rect2(r.position + Vector2(3, AutoPaint.BY + 14) * a, Vector2(r.size.x - 6 * a, 9 * a))


func _process(_delta: float) -> void:
	var on := shown()
	if visible != on:
		visible = on
	if on:
		queue_redraw()


# --- Drawing --------------------------------------------------------------------------------------

func _text_y(top: float, h: float, size: int) -> float:
	var font := UiTheme.pixel_font()
	var cap := size * 7.0 / 11.0
	return roundf(top + (h - cap) * 0.5 - (font.get_ascent(size) - cap))


func _tex(t: Texture2D, at: Vector2) -> void:
	draw_texture_rect(t, Rect2(at, Vector2(t.get_size()) * _a()), false)


## M66.1: a cartridge in the look's kit (AutoPaint's baked one, or Minimal's paper one).
func _tile(t: Dictionary, r: Rect2) -> void:
	if CabinetArt.minimal():
		MinimalCards.tile(self, t, Rect2(r.position, Vector2(AutoPaint.tile_w(t.kind), AutoPaint.H) * _a()), _a())
	else:
		_tex(AutoPaint.tile_tex(t), r.position)


func _draw() -> void:
	if not shown():
		return
	var a := _a()
	var still := SaveGame.reduce_flashing()
	var tick := 0 if still else int(Time.get_ticks_msec() / float(TICK_MS))
	var size := _text_size()
	var rs := tile_rects()
	var div := divider_rect()
	if div.size.x > 0.0:
		draw_rect(div, MinimalArt.HAIR if CabinetArt.minimal() else CabinetArt.c(&"plum_d"))
	for t: Dictionary in tiles():
		var r: Rect2 = rs[int(t.slot)]
		if bool(t.hidden):
			# Up in the view: the slot waits, dashed.
			_tile({"kind": &"empty_pas" if t.kind == &"pas" else &"empty"}, r)
			continue
		_tile({"kind": t.kind, "id": t.id, "rank": t.rank, "rare": t.rare, "rate": t.rate,
				"nerfed": t.nerfed, "phase": tick % 5 if t.kind == &"evo" else 0}, r)
		if t.kind == &"empty" or t.kind == &"empty_pas":
			var lr := label_rect(r)
			var label := String(t.label)
			var ls := RailFrame.fit(label, size, lr.size.x, false, 11)
			RailFrame.text(self, Vector2(lr.position.x, _text_y(lr.position.y, lr.size.y, ls)), label, ls,
					CabinetArt.hex(AutoPaint.EMPTY_TEXT), false, HORIZONTAL_ALIGNMENT_CENTER, lr.size.x)
			continue
		var nr := name_rect(t, r)
		var name := String(t.name)
		var ns := RailFrame.fit(name, size, nr.size.x, false, 11)
		var col := CabinetArt.hex(AutoPaint.NAME_PAPER)
		if t.kind == &"evo":
			col = CabinetArt.c(&"gold")
		elif t.kind == &"pas" or bool(t.rare):
			col = CabinetArt.c(&"ink")
		RailFrame.text(self, Vector2(nr.position.x, _text_y(nr.position.y, nr.size.y, ns)), name, ns, col, false,
				HORIZONTAL_ALIGNMENT_CENTER, nr.size.x)
		if bool(t.ready) and CabinetArt.minimal():   # M66.1: a pink chip on the top edge
			var cw := MinimalCards.text_w("READY", roundi(a * 2.6), true) + roundi(a * 2.6)
			MinimalCards.chip(self, Vector2(r.get_center().x - cw * 0.5, r.position.y), "ready", roundi(a * 2.6), MinimalArt.DANGER)
		elif bool(t.ready):   # READY over the top edge, centred (it covers the MAX tag: a ready gun is maxed)
			var rd := AutoPaint.tag_tex("READY", ArcadePaint.PINK)
			_tex(rd, Vector2(roundf(r.get_center().x / a - rd.get_width() * 0.5) * a, r.position.y))
		if bool(t.nerfed) and CabinetArt.minimal():
			MinimalCards.chip(self, slip_rect(r).position, "hotfix", roundi(a * 2.6), MinimalArt.DANGER)
		elif bool(t.nerfed):   # the slip on the cartridge's bottom-right, inside its box
			_tex(AutoPaint.hotfix_tex(), slip_rect(r).position)
	_draw_hint(size)


func _draw_hint(size: int) -> void:
	var h := hint()
	var box := hint_rect()
	var rows: Array = h.rows
	if box.size.x <= 0.0 or (rows.is_empty() and String(h.chip) == ""):
		return
	var a := _a()
	var y := box.position.y
	var chip := String(h.chip)
	if chip != "" and CabinetArt.minimal():   # M66.1: the chip in paper
		MinimalCards.chip(self, Vector2(box.position.x, y), chip, roundi(a * 2.6),
				MinimalArt.DANGER if chip in ["READY", "HOTFIXED"] else MinimalArt.GOLD)
		y += 10 * a
	elif chip != "":
		var ct := AutoPaint.tag_tex(chip, ArcadePaint.PINK if chip == "READY" else (ArcadePaint.GOLD if chip == "EVOLVED" else ArcadePaint.SLIP),
				ArcadePaint.INK if chip != "HOTFIXED" else AutoPaint.HOTFIX_INK)
		_tex(ct, Vector2(box.position.x, y))
		y += 10 * a
	for row: Dictionary in rows:
		var t := String(row.t)
		var fs := RailFrame.fit(t, size, box.size.x, false, 11)
		var col := CabinetArt.c(&"pink_hi") if row.c == &"pink" else CabinetArt.hex(AutoPaint.NAME_PAPER)
		RailFrame.text(self, Vector2(box.position.x, _text_y(y, 8 * a, fs)), t, fs, col)
		y += 9 * a
