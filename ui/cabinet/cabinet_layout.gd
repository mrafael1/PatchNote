class_name CabinetLayout
extends RefCounted
## M48.6a: the cabinet's layout (PLAN 0.9.2, the Pixel look's UI; it takes RailLayout's
## place). Pure: a window size in, rects out. The design canvas is 1600x900, as the rail's;
## one art pixel is 3 design px. The game view is 1152x648 design px (16:9, 384x216 art px);
## spare margins are the backdrop's checker.
##
## M48.6b (owner): the cabinet fills the window as the rail did: s = min(W / 1600, H / 900).
## It snaps down to a whole number of screen px per art px only when that costs less than
## SNAP_LOSS of the size (1600x900 is exact, 4K snaps to 7; 1920x1080 fills at 1.2, where one
## art px is 3.6 screen px). The view is always exactly 16:9 in whole px, so the 1280x720 sim
## stretches evenly.
##
## The deck holds the host's camera box at its left (the AI's body inside), then the path's dock
## (M48.6d-f: CabinetDock, CabinetAutoDock, CabinetSurvivalDock place themselves from DECK).
## M64.10 (PLAN v10.5 0.15.4): the mood plate and the caption bubble are on the arena (bottom-left on
## BOTTOM, top-left on TOP; M64.14: on SIDE and LEFT the bubble takes the view's top corner by the
## column, the camera in the column; HudStyle keeps every HUD piece out of that corner). The chat is a slide-out tab: closed, a slim tab
## on the right edge and the cabinet reaches it; open (an ask, Enter, a tab click), the chat slides in
## over the cabinet's right part (M64.11; on SIDE over the column). KILLS / HP / DASH are on the player and on
## the view's corner plate. M48.6f: no rail module is built in the cabinet, so the layout gives
## no module strip and no cells.
##
## M48.6c: the chat column is one pixel dev-chat (chat_parts): the header, the 2-line build
## log, the messages, the reply pills (as many rows as they need, none with no pill) and the
## input line, stacked inside the chat's frame. The terminal's own rect is the messages area
## (its rows are the chat's model; CabinetChatView draws them).

const DESIGN := Vector2(1600, 900)
const BASE := Vector2i(1600, 900)    ## the windowed size while the cabinet shows
const ART := 3.0                     ## design px per art px
const SNAP_LOSS := 0.04              ## the most size a whole-px snap may cost

## The plan's table (design px).
const CABINET := Rect2(12, 12, 1196, 876)
const MARQUEE := Rect2(34, 24, 1152, 42)
const VIEW := Rect2(34, 78, 1152, 648)
const DECK := Rect2(34, 748, 1152, 128)
## M64.10 (PLAN v10.5 0.15.4 item 5): the chat is a slide-out tab. CHAT is its rect when open (30%
## of the screen, at the right edge); closed it slides off the right edge and only TAB shows, a
## slim tab on the edge. BOTTOM and TOP make room for the chat as it slides (the cabinet ends
## TAB_GAP before the tab or the chat, so the view never goes under it); SIDE's chat slides over its
## column (the view keeps its place).
const CHAT := Rect2(1108, 12, 480, 876)
const TAB := Rect2(1546, 12, 42, 876)
const TAB_GAP := 10.0

## The deck: the camera box at its left, the body inside it, the path's dock after.
## M64.1 (owner: "mascot can be a bit bigger on after HUD"): the camera box is 48x38 art px (the
## mockup's was 44x36) and the body's box 106 design px (it was 84: 26% bigger).
## M64.10 (PLAN 0.15.4 item 6): the caption left the deck: the AI's bubble is on the arena (BUBBLE),
## beside the camera; the vitals panel and the path's dock moved left into its room.
const HOST := Rect2(46, 755, 144, 114)
const BLOB := Rect2(65, 757, 106, 106)
## M64.10: the bubble on the arena, design px: its size, its gap to the view's edges, the mood
## plate's offset from its top-left (on its top edge).
const BUBBLE := Vector2(420, 102)
const BUBBLE_SIDE_W := 400.0
const BUBBLE_PAD := 18.0
const MOOD_OFF := Vector2(9, -15)
## The view's corner plate: its top-left inside the view.
const PLATE := Vector2(30, 30)   # M64.5 (owner): a margin from the view's edge (was 18)
## M62b (PLAN v10 0.10.3, the PANEL HUD style): the vitals panel in the deck, right of the camera
## (M64.10: where the caption was) and left of the path's dock.
const VITALS := Rect2(214, 758, 138, 108)
const DOCK_GAP := 16.0   ## the path's dock after the vitals panel in a band (design px)
## M64.14 (owner): the panel's pieces per look (HudStyle.panel_look) and per edge, in art px. Flat in
## a band: the hearts in rows of ten, the dash bar under them, the count beside; the camcorder's two
## OSD rows (REC, the battery packs, the counter; D, the tick meter, READY, the rounds). Upright in a
## column: stacks of ten hearts with the dash tube beside, the count under; the packs two wide with
## the meter beside, the counter under. The box follows max health (`hp_max`, at most 20): the
## hearts' rows or stacks, the packs. The dash bar and the meter keep one size.
const PANEL_PAD := 4
const PANEL_MAX_HP := 20
const HEART_STEP := 8     ## HudKit.HEART_STEP: a heart is 7 wide, 1 apart
const HEART_ROW := 8      ## HudKit.HEART_H + 1
const DASH_SEGS := 5
const DASH_SEG := Vector2i(8, 4)
const PACK_CELLS := 5
const PACK_CELL := 4
const PACK_STEP := 27     ## a flat pack and its gap (PACK_CELLS * PACK_CELL + 7)
const METER_TICKS := 22


## M64.14: each piece's box (Rect2i, art px from the panel box's top-left) and the box's own size
## (`size`, Vector2i) for panel look `look`, a column or a band, and `hp_max` health.
## M64.16 (owner: "the panel fits its contents"): `pieces` are the pieces in the panel ([]: all four,
## the room a drop needs); the box is exactly as big as they are: only the dash is the dash's size,
## only the count the count's, and so on for every set, in both looks, flat and upright. A piece that
## is not in `pieces` still has a (zero-size) entry at the box's corner.
static func panel_slots(look: StringName, upright: bool, hp_max: int, pieces: Array = []) -> Dictionary:
	var p := PANEL_PAD
	var mx := clampi(hp_max, 1, PANEL_MAX_HP)
	var dash_len := DASH_SEGS * (DASH_SEG.x + 1) - 1
	var has := {}
	for id: StringName in [HudStyle.HP, HudStyle.DASH, HudStyle.COUNT, HudStyle.AMMO]:
		has[id] = pieces.is_empty() or id in pieces
	var out := {HudStyle.HP: Rect2i(p, p, 0, 0), HudStyle.DASH: Rect2i(p, p, 0, 0), HudStyle.COUNT: Rect2i(p, p, 0, 0),
			HudStyle.AMMO: Rect2i(p, p, 0, 0)}
	if look == HudStyle.CAMCORDER:
		var packs := ceili(mx / float(PACK_CELLS))
		if not upright:
			# Row one: REC, the packs, the counter. Row two: D, the meter, READY, the rounds.
			var cx := p + 18
			if has[HudStyle.HP]:
				out[HudStyle.HP] = Rect2i(cx, p + 5, packs * PACK_STEP - 1, 7)
				cx += packs * PACK_STEP - 1 + 8
			if has[HudStyle.COUNT]:
				out[HudStyle.COUNT] = Rect2i(cx, p + 4, 30, 9)
				cx += 30
			var row2: bool = has[HudStyle.DASH] or has[HudStyle.AMMO]
			var x2 := p
			if has[HudStyle.DASH]:
				out[HudStyle.DASH] = Rect2i(p + 8, p + 18, METER_TICKS * 2, 5)
				x2 = p + 8 + METER_TICKS * 2 + 26
			if has[HudStyle.AMMO]:
				out[HudStyle.AMMO] = Rect2i(x2, p + 16, 44, 9)
				x2 += 44
			out["size"] = Vector2i(maxi(cx, x2) + p, 36 if row2 else p + 5 + 9 + p)
			return out
		# Upright: REC on top, the packs two wide with the meter beside, the counter and the rounds under.
		var ph := ceili(packs / 2.0) * (PACK_CELLS * PACK_CELL + 8) - 2
		var ux := p + 2
		var ubody := 0
		if has[HudStyle.HP]:
			out[HudStyle.HP] = Rect2i(ux, p + 12, 17, ph)
			ux += 17 + 5
			ubody = ph
		if has[HudStyle.DASH]:
			out[HudStyle.DASH] = Rect2i(ux, p + 12, 5, METER_TICKS * 2)
			ux += 5 + 2
			ubody = maxi(ubody, METER_TICKS * 2)
		var uy := p + 12 + (ubody + 5 if ubody > 0 else 0)
		var uw := maxi(ux, p + 22)
		if has[HudStyle.COUNT]:
			out[HudStyle.COUNT] = Rect2i(p + 2, uy, 36, 9)
			uy += 12
			uw = maxi(uw, p + 2 + 36)
		if has[HudStyle.AMMO]:
			out[HudStyle.AMMO] = Rect2i(p + 2, uy, 36, 8)
			uy += 11
			uw = maxi(uw, p + 2 + 36)
		out["size"] = Vector2i(uw + p, maxi(uy - 3, p + 9) + p)
		return out
	var per := mini(mx, 10)
	if not upright:
		# Two columns side by side: the hearts over the dash bar; the count over the rounds.
		var rows := ceili(mx / 10.0)
		var hw := per * HEART_STEP - 1
		var hh := rows * HEART_ROW - 1
		var wa := 0
		var ha := 0
		if has[HudStyle.HP]:
			wa = hw
			ha = hh
		if has[HudStyle.DASH]:
			wa = maxi(wa, dash_len)
			ha += (3 if ha > 0 else 0) + DASH_SEG.y
		var wb := 0
		var hb := 0
		if has[HudStyle.COUNT]:
			wb = 32
			hb = 9
		if has[HudStyle.AMMO]:
			wb = maxi(wb, 40)
			hb += (3 if hb > 0 else 0) + 8
		var h := maxi(maxi(ha, hb), 4) + 2 * p
		var ya := (h - ha) / 2
		if has[HudStyle.HP]:
			out[HudStyle.HP] = Rect2i(p, ya, hw, hh)
			ya += hh + 3
		if has[HudStyle.DASH]:
			out[HudStyle.DASH] = Rect2i(p, ya, dash_len, DASH_SEG.y)
		var xb := p + wa + (8 if wa > 0 and wb > 0 else 0)
		var yb := (h - hb) / 2
		if has[HudStyle.COUNT]:
			out[HudStyle.COUNT] = Rect2i(xb, yb, 32, 9)
			yb += 12
		if has[HudStyle.AMMO]:
			out[HudStyle.AMMO] = Rect2i(xb, yb, 40, 8)
		out["size"] = Vector2i(xb + wb + p, h)
		return out
	# Upright: the heart stacks with the dash tube beside, the count and the rounds under.
	var stacks := ceili(mx / 10.0)
	var x := p
	var body := 0
	if has[HudStyle.HP]:
		out[HudStyle.HP] = Rect2i(x, p, stacks * HEART_STEP - 1, per * HEART_ROW - 1)
		x += stacks * HEART_STEP - 1 + 5
		body = per * HEART_ROW - 1
	if has[HudStyle.DASH]:
		out[HudStyle.DASH] = Rect2i(x, p, DASH_SEG.y, dash_len)
		x += DASH_SEG.y + 5
		body = maxi(body, dash_len)
	var w := maxi(x - 5, p)
	var y := p + (body + 5 if body > 0 else 0)
	if has[HudStyle.COUNT]:
		out[HudStyle.COUNT] = Rect2i(p, y, 36, 9)
		y += 12
		w = maxi(w, p + 36)
	if has[HudStyle.AMMO]:
		out[HudStyle.AMMO] = Rect2i(p, y, 36, 8)
		y += 11
		w = maxi(w, p + 36)
	out["size"] = Vector2i(w + p, maxi(y - 3, p + 4) + p)
	return out


## M64.14: the vitals box's size (design px) for layout `id`, panel look `look` (&"": the player's)
## and `hp_max` health. M64.16: `pieces`: what is in the panel ([]: all).
static func vitals_size(id: StringName, look: StringName = &"", hp_max := 5, pieces: Array = []) -> Vector2:
	var l := look if look != &"" else HudStyle.panel_look()
	return Vector2(panel_slots(l, HudStyle.column(id), hp_max, pieces).size) * ART
## The chat column's parts, in art px (the mockup's .chat): the frame's ring, the header, the
## build log, a pill, the input line and the gaps around them.
const CHAT_RING := 2
const CHAT_HEAD := 30
const CHAT_LOG := 17
const CHAT_PILL := 11
const CHAT_PILL_GAP := 2
## M64.3 (PLAN v10.1 0.11.3, "Chat propositions"): the HUD passes' propositions are buttons, one to a
## row across the chat (CHAT_BUTTON art px tall), and the CONFIRM is drawn large (CHAT_CONFIRM).
const CHAT_BUTTON := 15
const CHAT_CONFIRM := 26
const CHAT_INPUT := 14
const CHAT_PAD := 3


## The scale for a window: the fit; snapped down to a whole number of screen px per art px
## only when that loses less than SNAP_LOSS of the size.
static func scale_for(window: Vector2) -> float:
	var fit := maxf(0.05, minf(window.x / DESIGN.x, window.y / DESIGN.y))
	var px := floorf(ART * fit + 0.0001)
	if px < 1.0:
		return fit
	var snapped := px / ART
	return snapped if (fit - snapped) / fit < SNAP_LOSS else fit


## One art pixel in screen px at scale s: 3 at s = 1, whole when the scale snapped, never
## under 1.
static func art_px(s: float) -> float:
	var a := ART * s
	return maxf(1.0, roundf(a) if absf(a - roundf(a)) < 0.001 else a)


## The largest exactly 16:9 rect in whole px inside `r`, centred.
static func fit_16_9(r: Rect2) -> Rect2:
	var n := floorf(minf(r.size.x / 16.0, r.size.y / 9.0))
	var size := Vector2(16.0 * n, 9.0 * n)
	return Rect2((r.position + (r.size - size) * 0.5).round(), size)


## M62c (PLAN v10 0.10.7): the two other layouts, in design px. TOP is BOTTOM with the deck over
## the view and the marquee under it. SIDE (the mockup's A) has no deck under the view: a smaller
## cabinet and a column beside it holding the panel card when something is in the panel.
## M64.10 (PLAN 0.15.4 items 5-6, the chat tab mockup's B): the column no longer holds the camera,
## the bubble or the chat: the AI sits in the view's top-right corner with its bubble beside it, the
## chat is the tab's. The cabinet is a little smaller so the column fits left of the tab.
const TOP_MARQUEE := Rect2(34, 834, 1152, 42)
const TOP_VIEW := Rect2(34, 174, 1152, 648)
const TOP_DECK := Rect2(34, 24, 1152, 128)
const SIDE_CABINET := Rect2(12, 120, 1072, 660)
const SIDE_MARQUEE := Rect2(34, 132, 1028, 42)
const SIDE_VIEW := Rect2(44, 186, 1008, 567)
const SIDE_COLUMN := Rect2(1096, 120, 440, 660)
## M64.14 (owner: "left side and right side are way too big ... mascot should sit inside it like top
## & bottom ones"): a column is as narrow as the AI's camera box with the band's margins (HOST's
## 144 + 12 each side), the camera at its top as in a band; the vitals panel under the camera. It
## widens only when a path's dock is in it (the dock's panel card needs its width).
const COLUMN_W := 168.0
const COL_HOST := Vector2(12, 7)   ## the camera's top-left in the column (the band's HOST - DECK)
const SIDE_GAP := 10.0             ## between the column's cards
## M64.13: the gap between a full-height column (SIDE, LEFT) and the cabinet; NONE is the layout before
## P2 seats the AI (no band, no column: the view under the marquee, the AI in its top-right corner).
const COLUMN_GAP := 12.0
const NONE := &"none"
const SIDE_PAD := Vector2(12, 10)  ## inside the panel card
## The path's dock in a deck: its top-left from the deck's (the docks' AT). M64.10: the caption's
## room is the dock's now (DOCK_AT_PANEL: right of the vitals panel when it shows).
const DOCK_AT := Vector2(180, 3)
const DOCK_AT_PANEL := Vector2(334, 3)
## The side column's panel card gives a dock this much width, in art px (the docks wrap to it).
const SIDE_DOCK_ART := 62
## M64.15 (owner: a genre piece in a column is stacked, not the band's row): a column's dock is
## COL_DOCK_ART art px wide (a card slot, the gun tile, two cartridges) and as tall as it needs.
const COL_DOCK_ART := SIDE_DOCK_ART
## M64.15 (owner: "the mascot sits too high compared to its bubble"): a column starts COLUMN_TOP down
## the screen, so the camera at its top is level with the bubble on the view's top corner. It grows
## back up (to the cabinet's top at most) only when what it holds needs the height.
const COLUMN_TOP := 83.0


## M64.10: the chat's rect (design px) at slide `k` (0 closed: just off the right edge; 1 open).
static func chat_at(k: float) -> Rect2:
	var x := lerpf(DESIGN.x + 4.0, CHAT.position.x, clampf(k, 0.0, 1.0))
	return Rect2(Vector2(roundf(x), CHAT.position.y), CHAT.size)


## The layout for a window of `window` px: GameHost's keys (k, game, terminal, font), the keys
## the rail's pieces read (rail, s, px, origin, log, blob) and the cabinet's own (cabinet, art,
## frame, marquee, view, deck, chat, host, cap, mood, plate).
## M62b: `panel` (something is in the panel): `vitals` is its rect.
## M62c: `id` is the layout (HudStyle.LAYOUTS: bottom, top, side) and `dock` the size in design
## px the path's dock needs in the side column's panel card (zero: none there). More keys:
## `layout`; `dock_at` (the dock's top-left when it is in the panel), `dock_end` (the x its hint
## may reach), `dock_wrap` (its width in art px when it must wrap, else 0); on SIDE `column` and
## `pdeck` (the panel card, when it shows).
## M64.10: `chat_k` is the chat's slide (0 closed, 1 open): `chat` is where it is now, `tab` the
## tab on the right edge, `chat_k` read back; `cap` (the bubble) and `mood` are on the view, and
## M64.14: `hp_max` (the player's max health) sizes the vitals box (panel_slots).
## `cam_on_view` is true on NONE only (the camera box and the body in the view's top-right corner;
## M64.14: SIDE and LEFT seat the camera at the top of their column).
static func layout_for(window: Vector2, panel := false, id: StringName = &"bottom", dock := Vector2.ZERO, chat_k := 0.0, hp_max := 5,
		pieces: Array = []) -> Dictionary:
	var s := scale_for(window)
	var origin := ((window - DESIGN * s) * 0.5).round()
	# `px` is the rail pieces' own art pixel (2 design px, RailLayout); `art` the cabinet's.
	var out := {"rail": true, "cabinet": true, "s": s, "origin": origin, "px": RailLayout.art_px(s),
			"art": art_px(s), "layout": id, "chat_k": clampf(chat_k, 0.0, 1.0)}
	var chat := chat_at(chat_k)
	# M64.13 (owner): the view fills what the border leaves (no 16:9 box, no side margins), the
	# cabinet reaching the tab. NONE (before P2 seats the AI): the whole screen under the marquee.
	# SIDE and LEFT: a full-height column on the right or the left, the cabinet beside it.
	var right := TAB.position.x - TAB_GAP
	var ring := MARQUEE.position.x - CABINET.position.x                          # 22
	var cab := Rect2(CABINET.position, Vector2(right - CABINET.position.x, CABINET.size.y))
	var col := Rect2()
	if id == HudStyle.SIDE or id == HudStyle.LEFT:
		var col_w := maxf(COLUMN_W, dock.x + 2.0 * SIDE_PAD.x) if dock != Vector2.ZERO else COLUMN_W
		col = Rect2(Vector2(right - col_w, CABINET.position.y), Vector2(col_w, CABINET.size.y))
		# M64.15: the column is shorter (the camera level with its bubble) while its stack fits.
		var vsz := vitals_size(id, &"", hp_max, pieces)
		var stack := (vsz.y if panel else 0.0)
		if dock != Vector2.ZERO:
			stack = SIDE_PAD.y * 2.0 + dock.y + ((vsz.y + SIDE_GAP) if panel else 0.0)
		var need := COL_HOST.y + HOST.size.y + SIDE_GAP + stack + SIDE_PAD.y
		var col_top := clampf(CABINET.end.y - need, CABINET.position.y, COLUMN_TOP)
		col.position.y = col_top
		col.size.y = CABINET.end.y - col_top
		if id == HudStyle.SIDE:
			cab = Rect2(cab.position, Vector2(col.position.x - COLUMN_GAP - cab.position.x, cab.size.y))
		else:
			col.position.x = CABINET.position.x
			cab = Rect2(Vector2(col.end.x + COLUMN_GAP, cab.position.y), Vector2(right - col.end.x - COLUMN_GAP, cab.size.y))
	var w := cab.size.x - 2.0 * ring
	var x := cab.position.x + ring
	var marquee := Rect2(x, MARQUEE.position.y, w, MARQUEE.size.y)
	var view := Rect2(x, VIEW.position.y, w, DECK.end.y - VIEW.position.y)   # 78..876: down to where the deck ended
	var deck := Rect2(Vector2(col.position.x, col.position.y), Vector2(col.size.x, 0.0))
	match id:
		&"bottom":
			view = Rect2(x, VIEW.position.y, w, VIEW.size.y)
			deck = Rect2(x, DECK.position.y, w, DECK.size.y)
		&"top":
			marquee = Rect2(x, TOP_MARQUEE.position.y, w, TOP_MARQUEE.size.y)
			view = Rect2(x, TOP_VIEW.position.y, w, TOP_VIEW.size.y)
			deck = Rect2(x, TOP_DECK.position.y, w, TOP_DECK.size.y)
		NONE:
			deck = Rect2(x, view.end.y, w, 0.0)
	var off := deck.position - DECK.position   # everything in the deck moves with it
	out.frame = RailLayout.map(cab, s, origin)
	out.marquee = RailLayout.map(marquee, s, origin)
	out.view = RailLayout.map(view, s, origin)
	out.deck = RailLayout.map(deck, s, origin)
	out.game = out.view
	out.game_px = game_px(out.view.size)
	out.k = out.game.size.y / float(out.game_px.y)
	out.plate = (out.view.position + PLATE * s).round()
	out.tab = RailLayout.map(TAB, s, origin)
	out.dock_wrap = 0
	var v: Rect2 = out.view
	var pad := roundf(BUBBLE_PAD * s)
	if id == NONE:
		# Before P2 seats the AI: the AI in the view's top-right corner, its bubble beside it, the
		# tail on the camera.
		out.cam_on_view = true
		var hs := (HOST.size * s).round()
		var bw := roundf(BUBBLE_SIDE_W * s)
		var gap := roundf(14.0 * s)
		var cy := v.position.y + pad - roundf(MOOD_OFF.y * s)
		out.host = Rect2(Vector2(v.end.x - pad - hs.x, v.position.y + pad), hs)
		out.cap = Rect2(Vector2((out.host as Rect2).position.x - gap - bw, cy), Vector2(bw, roundf(BUBBLE.y * s)))
		out.blob = Rect2((out.host as Rect2).position + ((BLOB.position - HOST.position) * s).round(), (BLOB.size * s).round())
		out.dock_at = (out.deck as Rect2).position
		out.dock_end = (out.deck as Rect2).end.x
	elif id == HudStyle.SIDE or id == HudStyle.LEFT:
		# M64.14: the AI sits in its column as in a band: the camera at the column's top, its bubble
		# on the view's top corner beside the column (SIDE: top-right; LEFT: top-left), the tail
		# toward the camera.
		out.cam_on_view = false
		var host := Rect2(col.position + COL_HOST, HOST.size)
		out.host = RailLayout.map(host, s, origin)
		out.blob = RailLayout.map(Rect2(host.position + (BLOB.position - HOST.position), BLOB.size), s, origin)
		var size := (BUBBLE * s).round()
		var cy := v.position.y + roundf(3.0 * s) - roundf(MOOD_OFF.y * s)   # M64.15: up by the camera
		var bx := v.end.x - pad - size.x if id == HudStyle.SIDE else v.position.x + pad
		out.cap = Rect2(Vector2(bx, cy), size)
		var below := Vector2(col.position.x, host.end.y + SIDE_GAP)   # under the camera
		var vs := vitals_size(id, &"", hp_max, pieces)
		if dock != Vector2.ZERO:
			# The path's dock (and the vitals over it) on a panel card under the camera.
			var h := SIDE_PAD.y * 2.0 + (vs.y if panel else 0.0) + dock.y \
					+ (SIDE_GAP if panel else 0.0)
			var card := Rect2(below, Vector2(col.size.x, h))
			out.pdeck = RailLayout.map(card, s, origin)
			out.deck = out.pdeck
			if panel:
				out.vitals = RailLayout.map(Rect2(Vector2(card.get_center().x - vs.x * 0.5, card.position.y + SIDE_PAD.y), vs), s, origin)
			out.dock_at = (origin + (card.position + SIDE_PAD + Vector2(0, vs.y + SIDE_GAP if panel else 0.0)) * s).round()
		else:
			if panel:   # the vitals panel under the camera, centred in the column
				out.vitals = RailLayout.map(Rect2(Vector2(col.get_center().x - vs.x * 0.5, below.y), vs), s, origin)
			out.dock_at = (origin + (below + SIDE_PAD) * s).round()
		out.column = RailLayout.map(col, s, origin)
		out.dock_end = out.column.end.x - roundf(SIDE_PAD.x * s)
		out.dock_wrap = SIDE_DOCK_ART
	else:
		out.cam_on_view = false
		out.host = RailLayout.map(Rect2(HOST.position + off, HOST.size), s, origin)
		out.blob = RailLayout.map(Rect2(BLOB.position + off, BLOB.size), s, origin)
		# The bubble on the arena beside the camera: its bottom-left corner (BOTTOM), its top-left
		# (TOP: the mood plate inside the view).
		var size := (BUBBLE * s).round()
		var y := v.end.y - pad - size.y if id != &"top" else v.position.y + pad - roundf(MOOD_OFF.y * s)
		out.cap = Rect2(Vector2(v.position.x + pad, y), size)
		var vs := vitals_size(id, &"", hp_max, pieces)
		if panel:
			# M64.16: the box fits its pieces: centred on the band's row.
			out.vitals = RailLayout.map(Rect2(VITALS.position + off + Vector2(0, roundf((VITALS.size.y - vs.y) * 0.5)), vs), s, origin)
		# M64.14: the dock after the vitals box, whatever its look's width (DOCK_AT_PANEL was the old box's).
		var dock_x := VITALS.position.x - DECK.position.x + vs.x + DOCK_GAP if panel else DOCK_AT.x
		out.dock_at = (origin + (deck.position + Vector2(dock_x, DOCK_AT.y)) * s).round()
		out.dock_end = out.deck.end.x
	out.mood = ((out.cap as Rect2).position + MOOD_OFF * s).round()
	out.chat = RailLayout.map(chat, s, origin)
	out.open_view = open_view(out.view, out.chat, s)
	out.chat_head = true
	# M48.6c: the terminal's rect is the chat's messages area (no pill showing); its font is
	# the chat's text size (the docked input draws at it).
	out.terminal = chat_parts(out.chat, out.art, 0).messages
	out.log = out.terminal
	out.font = text_px(2, s)
	return out


## M64.13 (owner: the view fills the screen): the game's own size (its SubViewport's 2D size) for a
## view of `view` window px: 720 tall and as wide as the view's shape, never under 1280x720 (a
## narrow view shows more height instead). Presentation only: the sim never reads it.
static func game_px(view: Vector2) -> Vector2i:
	if view.x <= 0.0 or view.y <= 0.0:
		return Vector2i(1280, 720)
	var aspect := view.x / view.y
	if aspect >= 16.0 / 9.0:
		return Vector2i(roundi(720.0 * aspect), 720)
	return Vector2i(1280, roundi(1280.0 / aspect))


## M64.11 (owner: the open chat overlays): the part of the view the chat leaves uncovered (window
## px), where an ask's cards, its CONFIRM and hint, and the pack stage lay out. The whole view while
## the chat is off it.
static func open_view(view: Rect2, chat: Rect2, s: float) -> Rect2:
	var right := minf(view.end.x, chat.position.x - roundf(TAB_GAP * s))
	return Rect2(view.position, Vector2(maxf(0.0, right - view.position.x), view.size.y))


## M64.10: the arena's corner the AI's bubble (and on SIDE its camera) takes, in window px, with a
## small margin, clipped to the view. No HUD piece is placed there (HudStyle.blocked).
static func mascot_zone(l: Dictionary) -> Rect2:
	var r: Rect2 = l.get("cap", Rect2())
	if bool(l.get("cam_on_view", false)):
		r = r.merge(l.host)
	r = r.merge(Rect2(Vector2(l.mood), Vector2(1, 1)))
	return r.grow(roundf(6.0 * float(l.get("s", 1.0)))).intersection(l.view)


## M48.6c: the chat column's parts for the chat rect `chat` (window px) at `art` screen px per
## art px, with `pill_rows` rows of reply pills: {inner, header, log, messages, pills, input},
## stacked top to bottom inside the frame's ring, never overlapping, on whole px. With no pill
## the pills rect is empty and the messages take its room. M64.3 fix: `log_on` false (no `$` row
## to show): the build log is zero tall and the messages start under the header.
static func chat_parts(chat: Rect2, art: float, pill_rows: int, head := true, pill_h := CHAT_PILL, log_on := true) -> Dictionary:
	var a := art
	var inner := chat.grow(-roundf(CHAT_RING * a))
	var out := {"inner": inner}
	# M62c: `head` false (the side column): no header, the host card above the chat is its head.
	out.header = Rect2(inner.position, Vector2(inner.size.x, roundf(CHAT_HEAD * a) if head else 0.0))
	out.log = Rect2(Vector2(inner.position.x, out.header.end.y), Vector2(inner.size.x, roundf(CHAT_LOG * a) if log_on else 0.0))
	var input_h := roundf(CHAT_INPUT * a)
	var pad := roundf(CHAT_PAD * a)
	out.input = Rect2(Vector2(inner.position.x + pad, inner.end.y - pad - input_h), Vector2(inner.size.x - 2.0 * pad, input_h))
	var rows := maxi(0, pill_rows)
	var pills_h := 0.0
	if rows > 0:
		pills_h = roundf((rows * pill_h + (rows - 1) * CHAT_PILL_GAP + 1) * a)
	var pills_y: float = out.input.position.y - roundf(1.0 * a) - pills_h
	out.pills = Rect2(Vector2(inner.position.x + pad, pills_y), Vector2(inner.size.x - 2.0 * pad, pills_h))
	out.messages = Rect2(Vector2(inner.position.x, out.log.end.y), Vector2(inner.size.x, maxf(0.0, pills_y - out.log.end.y)))
	return out


## A text size on the pixel font's grid (its design pixel is 1/11 em): `n` screen px per font
## pixel at s = 1, a whole number of screen px at every scale, never under 1.
static func text_px(n: int, s: float) -> int:
	return 11 * maxi(1, roundi(n * s))
