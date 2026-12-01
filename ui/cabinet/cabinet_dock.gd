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
## The package: the pack art (up to three stacked), a red xN badge when more than one waits,
## the kills gauge (k of N to the next pack), the "[F] OPEN ALL" call (live while one waits),
## "n kills to next" and "n waiting". A click on the pack or the call asks for the packs, as
## the key does.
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
const PACK_AT := Vector2(5, 10)   ## the pack art inside it
const SIDE_X := 44            ## the call and the two lines, right of the pack art
const SLOTS := 2              ## the bay's width: the hand never shows more
const DROP_MS := 420

var frame: Node               ## the CabinetFrame
var _open: Button             ## the click area over the package
var _stack_seen := -1
var _drop_at := -100000
## M64.7 (item 8): the merge slide: the merges seen, when the last one landed, and its tier.
const MERGE_MS := 800
const CHIP_W := 18            ## a tier chip (art px), in place of the queue line
const CHIP_H := 11
var _merges_seen := -1
var _merge_at := -100000
var _merge_tier := 1
var _plats_seen := 0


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


## The package: {on, waiting, stacked: packs drawn (1..3; one dim pack when none waits), badge:
## "x3" or "", kills, every, lit: gauge segments of 6, live: the call is live, call, next, queue}.
func package() -> Dictionary:
	var out := {"on": false, "waiting": 0, "stacked": 1, "badge": "", "kills": 0, "every": 1, "lit": 0, "live": false,
			"call": "", "next": "", "queue": ""}
	if not shown():
		return out
	var d := _pack()
	out.on = bool(d.on)
	if not out.on:
		return out
	var n := int(d.get("waiting", d.get("stack", 0)))
	out.waiting = n
	out.stacked = clampi(n, 1, 3)
	out.badge = "x%d" % n if n > 1 else ""
	out.kills = int(d.x)
	out.every = maxi(1, int(d.every))
	out.lit = clampi(floori(6.0 * out.kills / out.every), 0, 6)
	var st := _stage()
	out.live = n > 0 and not (st != null and bool(st.get(&"active")))
	var key := String(d.get("key", ""))
	out.call = "[%s] OPEN ALL" % key.to_upper() if key != "" else "OPEN ALL"
	var left := int(d.left)
	out.next = "%d kill%s to next" % [left, "" if left == 1 else "s"] if left >= 0 else "no more packs"
	out.queue = "%d waiting" % n if n > 0 else "none yet"
	# M64.7 (item 8): one chip per tier holding packs (BoosterPack.stack_chips), the merge slide's
	# phase (0..1, -1 none) and tier, and the AI's pointer at the packs.
	var tiers: PackedInt32Array = d.get("tiers", PackedInt32Array([n, 0, 0]))
	out.chips = BoosterPack.stack_chips(tiers)
	out.merges = int(d.get("golds", 0)) + int(d.get("plats", 0))
	out.slide = -1.0
	var since := Time.get_ticks_msec() - _merge_at
	if since >= 0 and since < MERGE_MS:
		out.slide = since / float(MERGE_MS)
	out.slide_tier = _merge_tier
	out.pointing = bool(d.get("pointing", false))
	return out


## M64.7: chip k's rect (window px), left to right under the package's lines.
func chip_rect(k: int) -> Rect2:
	var a := _a()
	var cr := call_rect()
	var chips: Array = package().get("chips", [])
	var x := cr.position.x
	for i in mini(k, chips.size()):
		x += (_chip_w(chips[i]) + 1) * a
	var w := _chip_w(chips[k]) if k < chips.size() else CHIP_W
	return Rect2(Vector2(x, cr.position.y + 22 * a), Vector2(w, CHIP_H) * a)


func _chip_label(ch: Dictionary) -> String:
	return "%s %d" % [ch.tag, int(ch.n)]


## A chip's width (art px): the baked chip in Pixel, the sans label plus its margin in Minimal / Splat.
func _chip_w(ch: Dictionary) -> int:
	if CabinetArt.minimal():
		return ceili(RailFrame.text_w(_chip_label(ch), _chip_size()) / _a()) + 5
	return ArcadePaint.text_w(_chip_label(ch)) + 6


func _chip_size() -> int:
	return maxi(9, _text_size() - 4)


## M64.7: a tier's chip fill in the Pixel kit (a hex for the baked chip).
func _chip_hex(tier: int) -> String:
	match tier:
		BoosterPack.GOLD:
			return ArcadePaint.GOLD
		BoosterPack.PLAT:
			return ArcadePaint.PLAT
	return ArcadePaint.SLIP


## M64.7: a tier's chip colours [fill, ink] in the live look (Pixel's kit hexes, Minimal/Splat's kit).
func _chip_cols(tier: int) -> Array[Color]:
	if CabinetArt.minimal():
		match tier:
			BoosterPack.GOLD:
				return [MinimalArt.GOLD, MinimalArt.PAPER_WHITE]
			BoosterPack.PLAT:
				return [MinimalArt.PLAT, MinimalArt.PAPER_WHITE]
		return [MinimalArt.SLEEVE, MinimalArt.INK]
	match tier:
		BoosterPack.GOLD:
			return [CabinetArt.hex(ArcadePaint.GOLD), CabinetArt.hex(ArcadePaint.INK)]
		BoosterPack.PLAT:
			return [CabinetArt.hex(ArcadePaint.PLAT), CabinetArt.hex(ArcadePaint.INK)]
	return [CabinetArt.hex(ArcadePaint.SLIP), CabinetArt.hex(ArcadePaint.INK)]


## M64.7: the chips ("GOLD x1 ●●○"), the merge slide (a plain chip melting into the new tier's, 0.8 s;
## still under reduce flashing: only the new chip's outline) and the pointer over the pack.
func _draw_chips(pk: Dictionary, still: bool) -> void:
	var a := _a()
	var chips: Array = pk.get("chips", [])
	var size := _chip_size()
	var slide := float(pk.get("slide", -1.0))
	for k in chips.size():
		var ch: Dictionary = chips[k]
		var r := chip_rect(k)
		var cols := _chip_cols(int(ch.tier))
		var landed := slide >= 0.0 and int(ch.tier) == int(pk.slide_tier)
		if landed and not still:
			r = r.grow(a * (1.0 - slide))
		var dots := int(ch.dots)
		if not CabinetArt.minimal():   # Pixel: the baked chip in the 3x5 capitals
			var tex := ArcadePaint.chip_tex(_chip_label(ch), maxi(0, dots), int(ch.of) if dots >= 0 else 0,
					_chip_hex(int(ch.tier)), ArcadePaint.INK)
			draw_texture_rect(tex, Rect2(r.position, Vector2(tex.get_size()) * (r.size.x / tex.get_width())), false)
		else:
			MinimalArt.panel(self, r, 1.5 * a, cols[0], false, false, MinimalArt.INK, a / 3.0)
			RailFrame.text(self, r.position + Vector2(0, -1.0) * a, _chip_label(ch), size, cols[1], false, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			for j in (int(ch.of) if dots >= 0 else 0):
				var dp := r.position + Vector2(r.size.x * 0.5 + (j - (int(ch.of) - 1) * 0.5) * 2.6 * a, r.size.y - 1.8 * a)
				draw_circle(dp, 0.7 * a, cols[1] if j < dots else Color(cols[1], 0.3))
		if landed and still:
			draw_rect(r.grow(a), cols[0], false, a)
	if slide >= 0.0 and not still and not chips.is_empty():
		# The melted packs: a plain chip slides from the right edge into the new tier's chip, fading.
		var to := chip_rect(0)
		for k in chips.size():
			if int(chips[k].tier) == int(pk.slide_tier):
				to = chip_rect(k)
		var from := to.position + Vector2((CHIP_W + 2) * a * 2.0, 0)
		var at := from.lerp(to.position, minf(1.0, slide * 1.4))
		var cols := _chip_cols(BoosterPack.PLAIN if int(pk.slide_tier) == BoosterPack.GOLD else BoosterPack.GOLD)
		draw_rect(Rect2(at, to.size), Color(cols[0], 1.0 - slide))
	if bool(pk.get("pointing", false)):
		# M64.7 (item 6): the AI points at the closed packs: an arrow over the pack art.
		var pr := pack_rect()
		var bob := 0.0 if still else roundf(sin(Time.get_ticks_msec() / 120.0) * 2.0) * a
		var tip := Vector2(pr.get_center().x, pr.position.y - 2 * a + bob)
		var col := Palette.color(&"pointer")
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-5, -7) * a, tip + Vector2(5, -7) * a]), col)
		draw_rect(Rect2(tip + Vector2(-1.5, -13) * a, Vector2(3, 6) * a), col)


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
	var wrap := int(frame.dock_wrap(true))
	return Vector2(0, SLOT_H + 2) if wrap > 0 and wrap < PKG_X + 60 else Vector2(PKG_X, 0)


## Slot i (its whole grid: the screen, the plate, the tab's row).
func slot_rect(i: int) -> Rect2:
	var a := _a()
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


## The pack art (the top pack of the stack).
func pack_rect() -> Rect2:
	var a := _a()
	return Rect2(origin() + (pkg_at() + PACK_AT) * a, Vector2(ArcadeArt.PACK_META.dock_w, ArcadeArt.PACK_META.dock_h) * a)


## The call ("[F] OPEN ALL"): 12 art px tall, as wide as its text.
func call_rect() -> Rect2:
	var a := _a()
	var w := ceili(RailFrame.text_w(String(package().call), _text_size()) / a) + 8
	return Rect2(origin() + (pkg_at() + Vector2(SIDE_X, 3)) * a, Vector2(w, 12) * a)


## The whole dock (the hand's bay to the call's right edge).
func rect() -> Rect2:
	var r := Rect2(origin(), Vector2(112, SLOT_H) * _a())
	var pk := package()
	if bool(pk.on):
		r = r.merge(pack_rect()).merge(call_rect())
		for k in (pk.get("chips", []) as Array).size():   # M64.7: the tier chips
			r = r.merge(chip_rect(k))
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
	_open.visible = bool(pk.on)
	if _open.visible:
		var r := pack_rect().merge(call_rect())
		_open.position = r.position
		_open.size = r.size
		_open.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if bool(pk.live) else Control.CURSOR_ARROW
	var n := int(pk.waiting)
	if _stack_seen >= 0 and n > _stack_seen:   # a pack landed: it drops onto the stack
		_drop_at = Time.get_ticks_msec()
	_stack_seen = n
	var m := int(pk.get("merges", 0))   # M64.7: a merge landed: the chips slide
	if _merges_seen >= 0 and m > _merges_seen:
		_merge_at = Time.get_ticks_msec()
		var d := _pack()
		_merge_tier = BoosterPack.PLAT if int(d.get("plats", 0)) > _plats_seen else BoosterPack.GOLD
	_merges_seen = m
	_plats_seen = int(_pack().get("plats", 0))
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
	if n > 0:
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
	if lk > 0 or bad:   # under the slots, as the kit draws it
		_tex(ArcadePaint.link_tex(lk == 2 or bad, t), o + Vector2(SLOT_X + int(l.link[0]), int(l.link[1])) * a)
	for i in n:
		var d := sl[i]
		var at := o + Vector2(SLOT_X + i * int(l.next), 0) * a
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
		var at := o + Vector2(SLOT_X + i * int(l.next), 0) * a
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


## M66: the pack in Minimal: a paper sleeve with a perforated tear strip, its count, the gauge's
## six segments.
func _draw_minimal_pack(po: Vector2, n: int, show: int, lift: float, pk: Dictionary) -> void:
	var a := _a()
	for j in range(show - 1, -1, -1):
		var r := Rect2(po + (PACK_AT + Vector2(j * 2, -j + lift)) * a, Vector2(22, 28) * a)
		MinimalArt.panel(self, r, 2.0 * a, MinimalArt.SLEEVE if n > 0 else MinimalArt.SLEEVE_BACK, false, false, MinimalArt.INK, a / 3.0)
		MinimalArt.dashed_line(self, r.position + Vector2(2, 6) * a, Vector2(r.end.x - 2 * a, r.position.y + 6 * a), MinimalArt.a(MinimalArt.INK, 0.45), 1.0, 3.0, 3.0)
		if j == 0:
			MinimalArt.disc(self, r.position + Vector2(11, 17) * a, 4.0 * a, MinimalArt.a(MinimalArt.GOLD, 0.25 if n > 0 else 0.1), MinimalArt.GOLD, 1.2)
	if String(pk.badge) != "":
		var bp := po + (PACK_AT + Vector2(19 + (show - 1) * 2, -3 - (show - 1) + lift)) * a
		MinimalArt.disc(self, bp, 4.5 * a, MinimalArt.INK, MinimalArt.INK, 1.0)
		RailFrame.text(self, bp - Vector2(4.5, 3.5) * a, String(pk.badge), maxi(10, _text_size() - 4), MinimalArt.PAPER_WHITE, true,
				HORIZONTAL_ALIGNMENT_CENTER, 9 * a)
	for k in 6:
		var sr := Rect2(po + (PACK_AT + Vector2(-1 + k * 3.8, 30)) * a, Vector2(3, 2) * a)
		MinimalArt.fill(self, MinimalArt.rrect_pts(sr, a * 0.5), MinimalArt.GOLD if k < int(pk.lit) else MinimalArt.a(MinimalArt.INK, 0.15))


func _draw_package(o: Vector2, t: int, still: bool) -> void:
	var pk := package()
	if not bool(pk.on):
		return
	var a := _a()
	var size := _text_size()
	var po := o + pkg_at() * a
	var n := int(pk.waiting)
	var show := int(pk.stacked)
	# The stack: it hops while more than one waits; a landed pack drops in.
	var lift := 0.0
	if not still:
		var since := Time.get_ticks_msec() - _drop_at
		if since < DROP_MS:
			lift = [-8.0, -4.0, 1.0, 0.0][mini(3, int(since * 4.0 / DROP_MS))]
		elif n > 1 and t % 10 == 0:
			lift = -1.0
	if CabinetArt.minimal():
		_draw_minimal_pack(po, n, show, lift, pk)
	for j in range(show - 1, -1, -1):
		if CabinetArt.minimal():
			break
		_tex(ArcadePaint.dock_pack_tex(n == 0), po + (PACK_AT + Vector2(j * 2, -j + lift)) * a)
	if String(pk.badge) != "" and not CabinetArt.minimal():
		var at: Array = ArcadeArt.PACK_META.badge_at
		_tex(ArcadePaint.badge_tex(String(pk.badge)), po + (PACK_AT + Vector2(int(at[0]) - 1 + (show - 1) * 2, int(at[1]) - 1 - (show - 1) + lift)) * a)
	var gp: Array = ArcadeArt.PACK_META.gauge_at
	if not CabinetArt.minimal():
		_tex(ArcadePaint.gauge_tex(int(pk.lit)), po + (PACK_AT + Vector2(int(gp[0]), int(gp[1]))) * a)
	# The call, then the two lines.
	var cr := call_rect()
	var live := bool(pk.live)
	if live:
		CabinetArt.draw9_rect(self, &"cta_live", cr.grow(a), a)
	else:
		CabinetArt.draw9_rect(self, &"cta_off", Rect2(cr.position, cr.size - Vector2(0, a)), a)
	RailFrame.text(self, Vector2(cr.position.x, _text_y(cr.position.y, 11.0, size)), String(pk.call), size,
			CabinetArt.c(&"ink") if live else CabinetArt.hex(ArcadePaint.DOCK_OFF), false, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x)
	var x := cr.position.x
	RailFrame.text(self, Vector2(x, _text_y(cr.position.y + 15 * a, 7.0, size)), String(pk.next), size, CabinetArt.hex(ArcadePaint.DOCK_LINE))
	if (pk.get("chips", []) as Array).is_empty():   # M64.7: the chips take the queue line's place
		RailFrame.text(self, Vector2(x, _text_y(cr.position.y + 24 * a, 7.0, size)), String(pk.queue), size, CabinetArt.hex(ArcadePaint.DOCK_QUEUE))
	_draw_chips(pk, still)
