class_name CabinetDock
extends Control
## M48.6d: the Arcade dock (PLAN 0.9.2 "The Arcade dock"; the mockup's .dock), in the cabinet's
## deck right of the caption. It takes the place of the rail's HAND and PACK modules there.
##
## The hand: two card slots in a bay. A held slot shows the weapon's splash art on its screen,
## its name on the plate, its rank chip, its key cap and a tab that says ACTIVE or HELD (a
## word, not only a colour); a free slot says EMPTY. Between the two slots the fuse link: none
## before the fusion basic or off a recipe pair, idle on a pair below the fuse rank, charged
## (lit) only when the pair can fuse now.
## The package (M64.10, PLAN v10.5 0.15.4, the owner's booster dock mockup): a 16x19 booster per tier
## that waits, gold then plain side by side, each with its big count ("x1" too; red for plain, dark
## gold for gold), one dimmed booster when none waits (owner), the "[F] OPEN ALL" call (live while one
## waits) and under it a six-segment kill gauge that turns gold, with a mini gold booster at its end,
## while two plain boosters wait (the next pack makes a gold). No "kills to next", no "PACK 1 of 3".
## A merge plays as the mockup's: slide, squash, a gold pop with sparks (reduce flashing: the slide
## only). A click on the boosters or the call asks for the packs, as the key does.
##
## M69b (Arcade's draw shot): once it is live, the holstered slot has a charge ring around it (a dark
## track filling orange clockwise from the top while the card in hand fires; full, gold with a halo
## that breathes, steady under reduce flashing) and the card in hand reads DRAW! on its tab while
## its draw shot is armed.
##
## It draws RailFrame.snap (RailState.read()) and writes nothing but that one ask. What moves
## by itself: the charged link, the active slot's arrow, the waiting stack's hop, a landed
## pack's drop; all still under reduce flashing. Presentation only: no RNG, no Tuning, no rules.

const AT := Vector2(513, 3)   ## the dock's top-left in the deck (design px)
const SLOT_X := 5             ## the first slot's left in the dock (art px)
const SLOT_W := 47
const SLOT_H := 42
const PKG_X := 114            ## the package's left
const SLOTS := 2              ## the bay's width: the hand never shows more
const DROP_MS := 420

var frame: Node               ## the CabinetFrame
var _open: Button             ## the click area over the package
var _stack_seen := -1
var _drop_at := -100000
## M64.7 (item 8): the merges seen and when the last one landed. M64.10: the merge animation (the
## booster dock mockup): MERGE_MS long, the slide to MERGE_SLIDE_END, the squash to MERGE_SQUASH_END,
## then the gold's pop with MERGE_SPARKS pixel sparks.
const MERGE_MS := 800
const MERGE_SLIDE_END := 0.45
const MERGE_SQUASH_END := 0.7
const MERGE_SPARKS := 10
var _merges_seen := -1
var _merge_at := -100000
## M64.10 (PLAN v10.5 0.15.4, the booster dock mockup): the boosters (16x19 sprites, BOOSTER_SCALE art
## px a sprite pixel), their place in the package and their gap (art px), the call's gap after them
## (room for the badges), a gauge segment (art px).
const BOOSTER_SCALE := 5.0 / 3.0
const BOOSTER_AT := Vector2(3, 6)
const BOOSTER_GAP := 7.0
const CALL_GAP := 9.0
const GAUGE_SEG := Vector2(6, 4)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_open = Button.new()
	_open.name = "OpenAll"
	_open.focus_mode = Control.FOCUS_NONE
	var empty := StyleBoxEmpty.new()
	for st: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled", &"hover_pressed"]:
		_open.add_theme_stylebox_override(st, empty)
	_open.pressed.connect(open_all)
	_open.visible = false
	add_child(_open)


# --- What it shows (tests and captures read these) ------------------------------------------------

## The dock shows: the cabinet is on, on a live game whose path grows by cards (Arcade).
func shown() -> bool:
	if frame == null or not is_instance_valid(frame) or not bool(frame.get(&"on")):
		return false
	var sn: Dictionary = frame.snap
	return frame.layout.get("cabinet", false) and not sn.is_empty() and sn.path.kind == &"hand"


func _hand() -> Dictionary:
	return frame.snap.path.hand


func _pack() -> Dictionary:
	return frame.snap.path.pack


func _stage() -> Node:
	var st: Variant = frame.get(&"packs")
	return st if st != null and is_instance_valid(st) else null


## The hand's slots, left to right: {state: &"empty" / &"idle" / &"active", id, name, rank, tier,
## key, tab: "ACTIVE" / "HELD" / "", parents}. One per hand slot (two at most).
func slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not shown():
		return out
	var d := _hand()
	var cards: Array = d.cards
	var st := _stage()
	var hidden := st != null and bool(st.call(&"hand_hidden"))   # the fuse moment: the cards are up in the view
	for i in mini(SLOTS, int(d.max)):
		var key := InputSetup.expand_keys("{key:weapon_%d}" % (i + 1)).left(1).to_upper()
		if hidden or i >= cards.size():
			out.append({"state": &"empty", "id": &"", "name": "EMPTY", "rank": 0, "tier": &"common", "key": key, "tab": "",
					"parents": [], "ring": -1.0, "full": false})
			continue
		var c: Dictionary = cards[i]
		var tier: StringName = c.get("tier", &"common")
		out.append({"state": &"active" if c.active else &"idle", "id": c.get("id", &""), "name": String(c.title).to_upper(),
				"rank": int(c.rank), "tier": tier if tier in [&"rare", &"epic"] else &"common", "key": key,
				"tab": ("DRAW!" if bool(c.get("armed", false)) else "ACTIVE") if c.active else "HELD", "parents": c.get("parent_ids", []),
				"ring": float(c.get("ring", -1.0)), "full": bool(c.get("full", false))})
	return out


## The fuse link between the two slots: 0 none, 1 idle (a recipe pair below the fuse rank), 2
## charged (the pair can fuse now).
func link() -> int:
	if not shown() or slots().size() < 2:
		return 0
	var st := _stage()
	if st != null and bool(st.call(&"hand_hidden")):
		return 0
	return clampi(int(_hand().link), 0, 2)


func link_lit() -> bool:
	return link() == 2


## The hand is in S9's misfuse (the two cards seem to fuse, then come back).
func misfusing() -> bool:
	return shown() and bool(_hand().misfuse) and (_hand().cards as Array).size() >= 2


## The package: {on, waiting, plain, gold, boosters: [{tier, n, dim, badge}] left to right (gold, then
## plain; one dim plain booster when none waits), kills, every, lit: gauge segments of 6, goldy: the
## next pack melts two plain into a gold (the gauge turns gold), live: the call is live, call, slide:
## the merge's phase (0..1, -1 none), pointing}.
## M64.10 (PLAN v10.5 0.15.4, the booster dock mockup): a big count on every booster ("x1" too), the
## gauge under the call with no text, gold and plain side by side; no "kills to next", no chips.
func package() -> Dictionary:
	var out := {"on": false, "waiting": 0, "plain": 0, "gold": 0, "boosters": [], "kills": 0, "every": 1, "lit": 0,
			"goldy": false, "live": false, "call": "", "slide": -1.0, "pointing": false}
	if not shown():
		return out
	var d := _pack()
	out.on = bool(d.on)
	if not out.on:
		return out
	var n := int(d.get("waiting", d.get("stack", 0)))
	out.waiting = n
	var tiers: PackedInt32Array = d.get("tiers", PackedInt32Array([n, 0, 0]))
	out.plain = tiers[0] if tiers.size() > 0 else n
	out.gold = (tiers[1] if tiers.size() > 1 else 0) + (tiers[2] if tiers.size() > 2 else 0)   # platinum (a future rule) shows as gold
	var boosters: Array[Dictionary] = []
	if int(out.gold) > 0:
		boosters.append({"tier": BoosterPack.GOLD, "n": int(out.gold), "dim": false, "badge": "x%d" % int(out.gold)})
	if int(out.plain) > 0:
		boosters.append({"tier": BoosterPack.PLAIN, "n": int(out.plain), "dim": false, "badge": "x%d" % int(out.plain)})
	if boosters.is_empty():   # owner (2026-12-01): no booster waits -> one dimmed booster, no count
		boosters.append({"tier": BoosterPack.PLAIN, "n": 0, "dim": true, "badge": ""})
	out.boosters = boosters
	out.kills = int(d.x)
	out.every = maxi(1, int(d.every))
	out.lit = clampi(floori(6.0 * out.kills / out.every), 0, 6)
	out.goldy = int(out.plain) == BoosterPack.merge_at() - 1
	var st := _stage()
	out.live = n > 0 and not (st != null and bool(st.get(&"active")))
	var key := String(d.get("key", ""))
	out.call = "[%s] OPEN ALL" % key.to_upper() if key != "" else "OPEN ALL"
	var since := Time.get_ticks_msec() - _merge_at
	if since >= 0 and since < MERGE_MS:
		out.slide = since / float(MERGE_MS)
	out.pointing = bool(d.get("pointing", false))
	return out


## Asks for the packs (the call's click; the same ask as the key). False when none may open.
func open_all() -> bool:
	if not shown() or not bool(package().live):
		return false
	var runner: Node = frame.game.get(&"path_runner") if frame.game != null and is_instance_valid(frame.game) else null
	return runner != null and is_instance_valid(runner) and bool(runner.call(&"open_pack"))


# --- Layout (window px) ---------------------------------------------------------------------------

func _a() -> float:
	return float(frame.call(&"art"))


## The dock's top-left.
## M62c: the frame places it: in the deck (or the side column's panel card), or as a strip on the
## view's bottom edge.
func origin() -> Vector2:
	return frame.dock_origin(SLOT_H, true)


## M62c: the package's place from the dock's top-left, in art px: right of the hand, or under it
## where the dock must wrap (the side column).
func pkg_at() -> Vector2:
	return Vector2(0, SLOTS * SLOT_H + 2) if col() else Vector2(PKG_X, 0)


## M64.15 (owner: a genre piece in a column is stacked): the dock is in a column: the two slots one
## over the other, the boosters under them, then the call, then the gauge. COL_H art px tall.
const COL_H := 143
const COL_SLOT_X := 7         ## a slot centred in the column's dock (CabinetLayout.COL_DOCK_ART)
const COL_BOOSTER_AT := Vector2(3, 4)
const COL_BOOSTER_GAP := 3.0


func col() -> bool:
	return frame != null and int(frame.dock_wrap(true)) > 0


## Slot i (its whole grid: the screen, the plate, the tab's row).
func slot_rect(i: int) -> Rect2:
	var a := _a()
	if col():
		return Rect2(origin() + Vector2(COL_SLOT_X, clampi(i, 0, SLOTS - 1) * SLOT_H) * a, Vector2(SLOT_W, SLOT_H) * a)
	return Rect2(origin() + Vector2(SLOT_X + clampi(i, 0, SLOTS - 1) * int(ArcadeArt.SLOT_LAYOUT.next), 0) * a, Vector2(SLOT_W, SLOT_H) * a)


## M69b: slot i's charge ring's box (the slot's body, one art px out).
func ring_rect(i: int) -> Rect2:
	var a := _a()
	var b: Array = ArcadeArt.SLOT_LAYOUT.slot
	return Rect2(slot_rect(i).position + Vector2(int(b[0]) - 1, int(b[1]) - 1) * a, Vector2(int(b[2]) + 2, int(b[3]) + 2) * a)


## M69b: a full ring's halo now, 0.55..1 (1, steady, under reduce flashing).
static func ring_glow() -> float:
	if SaveGame.reduce_flashing():
		return 1.0
	return 0.775 + 0.225 * sin(Time.get_ticks_msec() / 1000.0 * TAU * 1.2)


## M69b: every slot's charge ring (none while the misfuse holds the hand).
func _draw_rings(sl: Array[Dictionary], bad: bool) -> void:
	if bad:
		return
	for i in sl.size():
		var d := sl[i]
		if float(d.get("ring", -1.0)) >= 0.0:
			HudKit.draw_charge_ring(self, ring_rect(i), float(d.ring), bool(d.full), ring_glow() if bool(d.full) else 0.0, _a())


## M64.10: one booster sprite pixel in screen px (5 at the design size: 80x95 px, as the mockup).
func booster_px() -> float:
	return maxf(1.0, roundf(_a() * BOOSTER_SCALE))


## M64.10: the mini gold booster at the gauge's end, one sprite pixel in screen px.
func mini_px() -> float:
	return maxf(1.0, roundf(_a() / 3.0))


## M64.10: booster k's rect (k: its index in package().boosters, left to right).
func booster_rect(k: int) -> Rect2:
	var a := _a()
	var bp := booster_px()
	var size := Vector2(ArcadePaint.BOOSTER_W, ArcadePaint.BOOSTER_H) * bp
	var at := origin() + (pkg_at() + BOOSTER_AT) * a + Vector2(k * (size.x + BOOSTER_GAP * a), 0)
	if col():
		at = origin() + (pkg_at() + COL_BOOSTER_AT) * a + Vector2(k * (size.x + COL_BOOSTER_GAP * a), 0)
	return Rect2(at.round(), size)


## The boosters (every one drawn, the dim one too).
func pack_rect() -> Rect2:
	var n := maxi(1, (package().get("boosters", []) as Array).size())
	var r := booster_rect(0)
	for k in range(1, n):
		r = r.merge(booster_rect(k))
	return r


## M64.10: booster k's count badge (its top-right corner, overlapping it).
func badge_rect(k: int, label: String) -> Rect2:
	var a := _a()
	var b := booster_rect(k)
	var w := RailFrame.text_w(label, _badge_size(), true) + 6.0 * a
	var h := roundf(_badge_size() * 0.7 + 3.0 * a)
	return Rect2(Vector2(b.end.x - w + 4.0 * a, b.position.y - 3.0 * a), Vector2(w, h)).abs()


func _badge_size() -> int:
	return CabinetLayout.text_px(3, float(frame.s()))   # big: a third of the booster's height (the mockup's)


## The call ("[F] OPEN ALL"): 12 art px tall, as wide as its text, right of the boosters.
func call_rect() -> Rect2:
	var a := _a()
	var w := ceili(RailFrame.text_w(String(package().call), _text_size()) / a) + 8
	var x := pack_rect().end.x + CALL_GAP * a
	if col():   # under the boosters, centred
		return Rect2(Vector2(origin().x + roundf((CabinetLayout.COL_DOCK_ART - w) * 0.5) * a, pack_rect().end.y + 2.0 * a), Vector2(w, 12) * a)
	return Rect2(Vector2(x, origin().y + (pkg_at().y + 6) * a), Vector2(w, 12) * a)


## M64.10: the kill gauge under the call: six segments (and the mini gold booster when goldy).
func gauge_rect() -> Rect2:
	var a := _a()
	var cr := call_rect()
	var w := (GAUGE_SEG.x * 6 + 5) * a
	if bool(package().get("goldy", false)):
		w += 2.0 * a + ArcadePaint.BOOSTER_W * mini_px()
	if col():
		return Rect2(Vector2(origin().x + roundf((CabinetLayout.COL_DOCK_ART * a - w) * 0.5), cr.end.y + 3.0 * a), Vector2(w, GAUGE_SEG.y * a))
	return Rect2(Vector2(cr.position.x, cr.end.y + 5.0 * a), Vector2(w, GAUGE_SEG.y * a))


## Segment i of the gauge.
func seg_rect(i: int) -> Rect2:
	var a := _a()
	var g := gauge_rect()
	return Rect2(g.position + Vector2(i * (GAUGE_SEG.x + 1), 0) * a, GAUGE_SEG * a)


## The whole dock (the hand's bay to the call's right edge).
func rect() -> Rect2:
	var r := Rect2(origin(), (Vector2(CabinetLayout.COL_DOCK_ART, SLOTS * SLOT_H) if col() else Vector2(112, SLOT_H)) * _a())
	var pk := package()
	if bool(pk.on):
		r = r.merge(pack_rect()).merge(call_rect()).merge(gauge_rect())
		var bs: Array = pk.boosters
		for k in bs.size():
			if String(bs[k].badge) != "":
				r = r.merge(badge_rect(k, String(bs[k].badge)))
	return r


func _text_size() -> int:
	return CabinetLayout.text_px(2, float(frame.s()))


func _process(_delta: float) -> void:
	var on := shown()
	if visible != on:
		visible = on
	if not on:
		return
	var pk := package()
	_open.visible = bool(pk.on) and self_modulate.a > 0.5   # M64.10: not under the open chat (SIDE)
	if _open.visible:
		var r := pack_rect().merge(call_rect())
		_open.position = r.position
		_open.size = r.size
		_open.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if bool(pk.live) else Control.CURSOR_ARROW
	var n := int(pk.waiting)
	if _stack_seen >= 0 and n > _stack_seen:   # a pack landed: it drops onto the stack
		_drop_at = Time.get_ticks_msec()
	_stack_seen = n
	var d := _pack()
	var m := int(d.get("golds", 0)) + int(d.get("plats", 0))   # M64.7: a merge landed: M64.10's merge plays
	if _merges_seen >= 0 and m > _merges_seen:
		_merge_at = Time.get_ticks_msec()
	_merges_seen = m
	queue_redraw()


## Tests and captures: the merge animation at phase `k` (0..1) now.
func play_merge(k := 0.0) -> void:
	_merge_at = Time.get_ticks_msec() - int(clampf(k, 0.0, 0.999) * MERGE_MS)
	queue_redraw()
# --- Drawing --------------------------------------------------------------------------------------

## The pixel font's row of 7-px capitals centred in a box `h` art px tall.
func _text_y(top: float, h: float, size: int, bold := false) -> float:
	var font := UiTheme.pixel_font(bold)
	var cap := size * 7.0 / 11.0
	return roundf(top + (h * _a() - cap) * 0.5 - (font.get_ascent(size) - cap))


func _tex(t: Texture2D, at: Vector2, alpha := 1.0) -> void:
	draw_texture_rect(t, Rect2(at, Vector2(t.get_size()) * _a()), false, Color(1, 1, 1, alpha))


func _draw() -> void:
	if not shown():
		return
	var a := _a()
	var o := origin()
	frame.draw_strip_back(self, rect(), true)   # M62c: readable over the arena as a strip
	var still := SaveGame.reduce_flashing()
	var t := 0 if still else CabinetCard.tick()
	var sl := slots()
	var n := sl.size()
	var l: Dictionary = ArcadeArt.SLOT_LAYOUT
	var size := _text_size()
	# The hand's bay and its screws.
	var bay_w := SLOT_X * 2 + (n - 1) * int(l.next) + SLOT_W + 1 if n > 0 else 0
	var up := col()
	if n > 0 and up:   # M64.15: the bay stands (the slots stacked)
		bay_w = SLOT_X * 2 + SLOT_W + 1
		CabinetArt.draw9(self, &"hand_bay", o + Vector2(COL_SLOT_X - SLOT_X, 1) * a, bay_w, n * SLOT_H - 3, a)
	elif n > 0:
		CabinetArt.draw9(self, &"hand_bay", o + Vector2(0, 1) * a, bay_w, 39, a)
		for p: Vector2 in [Vector2(2, 3), Vector2(bay_w - 5, 3), Vector2(2, 35), Vector2(bay_w - 5, 35)]:
			CabinetArt.orn(self, &"screw_s", o + p * a, a)
	var lk := link()
	var bad := misfusing()
	if CabinetArt.minimal():   # M66: Minimal's paper cards (the kit's baked pixel art would clash)
		_draw_minimal_slots(o, sl, lk, bad, t, still)
		_draw_rings(sl, bad)
		_draw_package(o, t, still)
		return
	if (lk > 0 or bad) and up:   # M64.15: stacked: a short bar between the two slots (gold when charged)
		var lit := lk == 2 or bad
		var lr := Rect2(o + Vector2(COL_SLOT_X + 21, SLOT_H - 4) * a, Vector2(5, 7) * a)
		draw_rect(lr.grow(a), CabinetArt.c(&"ink"))
		draw_rect(lr, CabinetArt.c(&"gold") if lit else CabinetArt.c(&"metal_lo"))
	elif lk > 0 or bad:   # under the slots, as the kit draws it
		_tex(ArcadePaint.link_tex(lk == 2 or bad, t), o + Vector2(SLOT_X + int(l.link[0]), int(l.link[1])) * a)
	for i in n:
		var d := sl[i]
		var at := slot_rect(i).position
		if bad and not still:   # the misfuse: the two cards pull at each other
			at.x += (1.0 if i == 0 else -1.0) * float(t % 2) * a
		var held: bool = d.state != &"empty"
		_tex(ArcadePaint.slot_tex(d.tier, d.state, t >> 1), at)
		if float(d.get("ring", -1.0)) >= 0.0 and not bad:   # M69b: under the name and the tab
			HudKit.draw_charge_ring(self, ring_rect(i), float(d.ring), bool(d.full), ring_glow() if bool(d.full) else 0.0, a)
		_tex(ArcadePaint.keycap_tex(String(d.key), d.state == &"active", not held), at)
		if not held:
			RailFrame.text(self, Vector2(at.x + int(l.screen[0]) * a, _text_y(at.y + int(l.screen[1]) * a, float(l.screen[3]), size)),
					"EMPTY", size, CabinetArt.c(&"metal_lo"), false, HORIZONTAL_ALIGNMENT_CENTER, int(l.screen[2]) * a)
			continue
		if d.tier == &"rare":
			_tex(ArcadePaint.crown_tex(), at + Vector2(19, -2) * a)
		_tex(ArcadePaint.slot_art_tex(d.id, d.parents), at + Vector2(int(l.icon[0]), int(l.icon[1])) * a)
		_tex(ArcadePaint.rank_tex(int(d.rank)), at + Vector2(int(l.rank[0]) - (4 if int(d.rank) > 9 else 0), int(l.rank[1])) * a)
		var label := String(d.name)
		var ns := RailFrame.fit(label, size, int(l.name[2]) * a, false, 11)
		RailFrame.text(self, Vector2(at.x + int(l.name[0]) * a, _text_y(at.y + int(l.name[1]) * a, float(l.name[3]), ns)), label, ns,
				CabinetArt.c(&"ink"), false, HORIZONTAL_ALIGNMENT_CENTER, int(l.name[2]) * a)
		if not bad:
			var tab := ArcadePaint.tab_tex(String(d.tab), d.state == &"active")
			_tex(tab, at + Vector2(23 - (tab.get_width() >> 1), 31) * a)
	if bad:   # one tab across the two slots says what it is
		var warn := ArcadePaint.tab_tex("MISFUSE", false, true)
		_tex(warn, o + Vector2((bay_w - warn.get_width()) >> 1, 31) * a)
	_draw_package(o, t, still)


## M66: the hand in Minimal (the mockup's cards): a paper card per slot with a hairline, its key in
## a small box, the weapon's glyph, its name and rank in the sans, a rarity rule (gold rare, violet
## epic, a dashed teal one while it can fuse); an empty slot is a dashed outline.
func _draw_minimal_slots(o: Vector2, sl: Array[Dictionary], lk: int, bad: bool, t: int, still: bool) -> void:
	var a := _a()
	var l: Dictionary = ArcadeArt.SLOT_LAYOUT
	var size := _text_size()
	for i in sl.size():
		var d := sl[i]
		var at := slot_rect(i).position
		if bad and not still:
			at.x += (1.0 if i == 0 else -1.0) * float(t % 2) * a
		var r := Rect2(at + Vector2(3, 3) * a, Vector2(41, 33) * a)
		if d.state == &"empty":
			MinimalArt.dashed_line(self, r.position, Vector2(r.end.x, r.position.y), MinimalArt.a(MinimalArt.INK, 0.35), 1.0, 4.0, 3.0)
			MinimalArt.dashed_line(self, Vector2(r.end.x, r.position.y), r.end, MinimalArt.a(MinimalArt.INK, 0.35), 1.0, 4.0, 3.0)
			MinimalArt.dashed_line(self, r.end, Vector2(r.position.x, r.end.y), MinimalArt.a(MinimalArt.INK, 0.35), 1.0, 4.0, 3.0)
			MinimalArt.dashed_line(self, Vector2(r.position.x, r.end.y), r.position, MinimalArt.a(MinimalArt.INK, 0.35), 1.0, 4.0, 3.0)
			RailFrame.text(self, Vector2(r.position.x, _text_y(r.position.y, r.size.y / a, size)), "EMPTY", size,
					MinimalArt.MUTED_LIGHT, false, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		else:
			var active: bool = d.state == &"active"
			var rule := {&"rare": MinimalArt.GOLD, &"epic": MinimalArt.EPIC}.get(d.tier, MinimalArt.INK) as Color
			MinimalArt.panel(self, r, 4.0 * a, MinimalArt.CARD, active, false, rule if d.tier in [&"rare", &"epic"] else MinimalArt.INK, a / 3.0)
			if d.tier in [&"rare", &"epic"]:
				draw_rect(Rect2(r.position + Vector2(3, 2) * a, Vector2(r.size.x - 6 * a, a * 0.6)), rule)
			if lk > 0 and not bad:   # can fuse: the dashed teal rule
				MinimalArt.dashed_line(self, r.position + Vector2(2 * a, r.size.y - 2 * a), r.end - Vector2(2 * a, 2 * a), MinimalArt.PLAYER, 1.5, 4.0, 3.0)
			var g := r.position + Vector2(r.size.x * 0.5, 12.0 * a)
			if not MinimalArt.glyph(self, StringName(d.id), g, 0.7 * a):
				MinimalArt.glyph(self, &"dot", g, 0.7 * a)
			var label := String(d.name)
			var ns := RailFrame.fit(label, size, r.size.x - 4 * a, false, 11)
			RailFrame.text(self, Vector2(r.position.x, r.position.y + 21 * a), label, ns, MinimalArt.INK, false, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			RailFrame.text(self, Vector2(r.end.x - 9 * a, r.position.y + 1.5 * a), "R%d" % int(d.rank), maxi(10, size - 4),
					MinimalArt.MUTED, true, HORIZONTAL_ALIGNMENT_RIGHT, 7 * a)
			if active and not bad:
				MinimalArt.fill(self, PackedVector2Array([r.position + Vector2(r.size.x * 0.5 - 3 * a, r.size.y + 2 * a),
						r.position + Vector2(r.size.x * 0.5 + 3 * a, r.size.y + 2 * a), r.position + Vector2(r.size.x * 0.5, r.size.y + 0.5 * a)]), MinimalArt.PLAYER)
		var kb := Rect2(at + Vector2(0, 0), Vector2(7, 8) * a)
		MinimalArt.key_box(self, kb, d.state == &"active")
		RailFrame.text(self, Vector2(kb.position.x, _text_y(kb.position.y, 8, maxi(10, size - 4))), String(d.key), maxi(10, size - 4),
				MinimalArt.INK, true, HORIZONTAL_ALIGNMENT_CENTER, kb.size.x)
	if bad:
		RailFrame.text(self, o + Vector2(SLOT_X, 37) * a, "MISFUSE", maxi(10, size - 4), MinimalArt.DANGER, true,
				HORIZONTAL_ALIGNMENT_CENTER, (int(l.next) + SLOT_W) * a)


## M64.10: one booster, `kind` &"plain" / &"gold" / &"dim", in rect `r` (a squash scales `r`); `white`
## (0..1) blinks it toward white (the merge's pop; never under reduce flashing).
func _draw_booster(r: Rect2, kind: StringName, white := 0.0) -> void:
	if CabinetArt.minimal():   # M66 / M67: the vector kit's sleeve in the tier's colour
		var a := _a()
		var fill: Color = MinimalArt.SLEEVE_BACK
		var rule: Color = MinimalArt.INK
		match kind:
			&"plain":
				fill = MinimalArt.DANGER
			&"gold":
				fill = MinimalArt.GOLD
		MinimalArt.panel(self, r, 2.0 * a, fill, false, false, rule, a / 3.0)
		MinimalArt.dashed_line(self, r.position + Vector2(2 * a, r.size.y * 0.18), Vector2(r.end.x - 2 * a, r.position.y + r.size.y * 0.18),
				MinimalArt.a(MinimalArt.PAPER_WHITE, 0.6 if kind != &"dim" else 0.25), 1.0, 3.0, 3.0)
		var c := r.position + r.size * Vector2(0.5, 0.55)
		var dm := r.size.x * 0.18
		MinimalArt.fill(self, PackedVector2Array([c + Vector2(0, -dm), c + Vector2(dm, 0), c + Vector2(0, dm), c + Vector2(-dm, 0)]),
				MinimalArt.a(MinimalArt.PAPER_WHITE, 0.85 if kind != &"dim" else 0.3))
	else:
		draw_texture_rect(ArcadePaint.booster_tex(kind), r, false)
	if white > 0.0:
		draw_rect(r, Color(1, 1, 1, clampf(white, 0.0, 1.0) * 0.6))


## M64.10: a booster's count, big, on a red (plain) or dark gold (gold) plate with an ink edge and drop.
func _draw_badge(r: Rect2, label: String, gold: bool) -> void:
	var a := _a()
	var size := _badge_size()
	var plate := CabinetArt.hex(ArcadePaint.BADGE_GOLD if gold else ArcadePaint.BADGE_PLAIN)
	if CabinetArt.minimal():
		MinimalArt.panel(self, r, 2.0 * a, MinimalArt.GOLD if gold else MinimalArt.DANGER, false, false, MinimalArt.INK, a / 3.0)
	else:
		draw_rect(Rect2(r.position + Vector2(a, a), r.size), CabinetArt.c(&"ink"))   # the drop
		draw_rect(r.grow(a * 0.67), CabinetArt.c(&"ink"))
		draw_rect(r, plate)
	var font := UiTheme.pixel_font(true)
	var ty := roundf(r.position.y + (r.size.y - font.get_height(size)) * 0.5)
	RailFrame.text(self, Vector2(r.position.x, ty), label, size, CabinetArt.hex(ArcadePaint.SLIP) if not CabinetArt.minimal() else MinimalArt.PAPER_WHITE,
			true, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


## M64.10: the merge (the booster dock mockup's section 3): three plain boosters slide together (0 to
## SLIDE_END), squash (to SQUASH_END), then pop out as one gold with sparks (to 1). Under reduce flashing
## only the slide plays: no squash, no white blink, no sparks; the gold is there after it.
func _draw_merge(r: Rect2, k: float, still: bool) -> void:
	var w := r.size.x
	if k < MERGE_SLIDE_END:
		var e := 1.0 - pow(1.0 - k / MERGE_SLIDE_END, 3.0)
		for dx: float in [-1.1, 1.1, 0.0]:
			_draw_booster(Rect2(r.position + Vector2(dx * w * (1.0 - e), 0), r.size), &"plain")
		return
	if still:
		_draw_booster(r, &"gold")
		return
	if k < MERGE_SQUASH_END:
		var q := (k - MERGE_SLIDE_END) / (MERGE_SQUASH_END - MERGE_SLIDE_END)
		var sz := r.size * Vector2(1.0 + 0.25 * q, 1.0 - 0.2 * q)
		_draw_booster(Rect2(r.get_center() - sz * Vector2(0.5, 0.5) + Vector2(0, (r.size.y - sz.y) * 0.5), sz).abs(), &"plain")
		return
	var p := (k - MERGE_SQUASH_END) / (1.0 - MERGE_SQUASH_END)
	var gs := r.size * Vector2(1.3 - 0.3 * p, 0.8 + 0.2 * p)
	_draw_booster(Rect2(r.get_center() - gs * 0.5 + Vector2(0, (r.size.y - gs.y) * 0.5), gs).abs(), &"gold", 1.0 - p)
	var a := _a()
	var gold := CabinetArt.hex(ArcadePaint.GOLD)
	for i in MERGE_SPARKS:
		var ang := TAU * i / MERGE_SPARKS
		var reach := (6.0 + (i % 3) * 2.5) * a * p
		var at := (r.get_center() + Vector2(cos(ang), sin(ang)) * (w * 0.45 + reach)).round()
		draw_rect(Rect2(at, Vector2(a, a) * 0.67).abs(), Color(gold, 1.0 - p * 0.6))


## M64.10: the six-segment kill gauge (teal; gold with a mini gold booster when the next pack melts two
## plain into a gold).
func _draw_gauge(pk: Dictionary) -> void:
	var a := _a()
	var goldy := bool(pk.goldy)
	var lit := int(pk.lit)
	for i in 6:
		var sr := seg_rect(i)
		var on := i < lit
		if CabinetArt.minimal():
			var col: Color = (MinimalArt.GOLD if goldy else MinimalArt.PLAYER) if on else MinimalArt.a(MinimalArt.INK, 0.15)
			MinimalArt.fill(self, MinimalArt.rrect_pts(sr, a * 0.5), col)
			continue
		draw_rect(sr.grow(a * 0.67), CabinetArt.hex(ArcadePaint.SEG_EDGE_GOLD if goldy else ArcadePaint.SEG_EDGE))
		draw_rect(sr, CabinetArt.hex((ArcadePaint.SEG_GOLD if goldy else ArcadePaint.SEG_TEAL) if on else ArcadePaint.SEG_OFF))
		if on and goldy:
			draw_rect(Rect2(sr.position + Vector2(0, sr.size.y - a), Vector2(sr.size.x, a)), CabinetArt.hex(ArcadePaint.BADGE_GOLD))
	if goldy:
		var mp := mini_px()
		var g := gauge_rect()
		var ms := Vector2(ArcadePaint.BOOSTER_W, ArcadePaint.BOOSTER_H) * mp
		_draw_booster(Rect2(Vector2(g.end.x - ms.x, roundf(g.get_center().y - ms.y * 0.5)), ms), &"gold")


func _draw_package(_o: Vector2, _t: int, still: bool) -> void:
	var pk := package()
	if not bool(pk.on):
		return
	var a := _a()
	var size := _text_size()
	# A landed pack drops onto its booster (still under reduce flashing).
	var lift := 0.0
	if not still:
		var since := Time.get_ticks_msec() - _drop_at
		if since < DROP_MS:
			lift = [-8.0, -4.0, 1.0, 0.0][mini(3, int(since * 4.0 / DROP_MS))] * a
	var slide := float(pk.slide)
	var bs: Array = pk.boosters
	for k in bs.size():
		var b: Dictionary = bs[k]
		var r := booster_rect(k)
		var gold := int(b.tier) != BoosterPack.PLAIN
		if gold and slide >= 0.0:   # M64.10: the merge plays where the gold booster lands
			_draw_merge(r, slide, still)
			continue
		var kind: StringName = &"dim" if bool(b.dim) else (&"gold" if gold else &"plain")
		_draw_booster(Rect2(r.position + Vector2(0, lift if k == bs.size() - 1 else 0.0), r.size), kind)
	for k in bs.size():   # the counts over every booster (none on the dim one, none on a gold mid-merge)
		var b: Dictionary = bs[k]
		var gold := int(b.tier) != BoosterPack.PLAIN
		if String(b.badge) == "" or (gold and slide >= 0.0 and slide < 1.0):
			continue
		_draw_badge(badge_rect(k, String(b.badge)), String(b.badge), gold)
	# The call, then the gauge under it.
	var cr := call_rect()
	var live := bool(pk.live)
	if live:
		CabinetArt.draw9_rect(self, &"cta_live", cr.grow(a), a)
	else:
		CabinetArt.draw9_rect(self, &"cta_off", Rect2(cr.position, cr.size - Vector2(0, a)), a)
	RailFrame.text(self, Vector2(cr.position.x, _text_y(cr.position.y, 11.0, size)), String(pk.call), size,
			CabinetArt.c(&"ink") if live else CabinetArt.hex(ArcadePaint.DOCK_OFF), false, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x)
	_draw_gauge(pk)
	if bool(pk.get("pointing", false)):
		# M64.7 (item 6): the AI points at the closed packs: an arrow over the boosters.
		var pr := pack_rect()
		var bob := 0.0 if still else roundf(sin(Time.get_ticks_msec() / 120.0) * 2.0) * a
		var tip := Vector2(pr.get_center().x, pr.position.y - 4 * a + bob)
		var col := Palette.color(&"pointer")
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-5, -7) * a, tip + Vector2(5, -7) * a]), col)
		draw_rect(Rect2(tip + Vector2(-1.5, -13) * a, Vector2(3, 6) * a), col)
