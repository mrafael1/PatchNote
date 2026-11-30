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
## The deck holds the host's camera box at its left (the AI's body inside), then the mood plate
## and the caption bubble (M48.6b), then the path's dock (M48.6d-f: CabinetDock, CabinetAutoDock,
## CabinetSurvivalDock place themselves from DECK). KILLS / HP / DASH are on the player and on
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
const CHAT := Rect2(1218, 12, 370, 876)

## The deck: the camera box at its left, the body inside it, the caption to its right (the mood
## plate on the bubble's top edge), the path's dock after.
## M64.1 (owner: "mascot can be a bit bigger on after HUD"): the camera box is 48x38 art px (the
## mockup's was 44x36) and the body's box 106 design px (it was 84: 26% bigger). The box grew
## inside the deck (2 art px to its edge), the caption gave up its 12 design px; the dock and
## the vitals panel keep their place.
const HOST := Rect2(46, 755, 144, 114)
const BLOB := Rect2(65, 757, 106, 106)
const CAPTION := Rect2(214, 767, 318, 102)   ## the caption bubble
const MOOD := Vector2(223, 752)              ## the mood plate's top-left (9 art px tall)
## The view's corner plate: its top-left inside the view.
const PLATE := Vector2(30, 30)   # M64.5 (owner): a margin from the view's edge (was 18)
## M62b (PLAN v10 0.10.3, the PANEL HUD style): the vitals panel in the deck, right of the caption
## and left of the path's dock (the docks keep their place: Arcade's fills the deck to its end), so
## the caption gives up the panel's width.
const VITALS := Rect2(398, 758, 138, 108)
const CAPTION_PANEL := Rect2(214, 767, 174, 102)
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
## cabinet, and a column holding the host card (a deck 128 tall: the camera and the bubble), the
## chat (no header of its own) and, when something is in the panel, the panel card at its bottom.
const TOP_MARQUEE := Rect2(34, 834, 1152, 42)
const TOP_VIEW := Rect2(34, 174, 1152, 648)
const TOP_DECK := Rect2(34, 24, 1152, 128)
const SIDE_CABINET := Rect2(12, 106, 1124, 696)
const SIDE_MARQUEE := Rect2(34, 118, 1080, 42)
const SIDE_VIEW := Rect2(38, 172, 1072, 603)
const SIDE_COLUMN := Rect2(1148, 12, 440, 876)
const SIDE_DECK := Rect2(1148, 12, 440, 128)
const SIDE_CAPTION_W := 248.0      ## the bubble beside the camera, to the column's edge
const SIDE_GAP := 10.0             ## between the column's cards
const SIDE_PAD := Vector2(12, 10)  ## inside the panel card
## The path's dock in a deck: its top-left from the deck's (the docks' AT).
const DOCK_AT := Vector2(513, 3)
## The side column's panel card gives a dock this much width, in art px (the docks wrap to it).
const SIDE_DOCK_ART := 138


## The layout for a window of `window` px: GameHost's keys (k, game, terminal, font), the keys
## the rail's pieces read (rail, s, px, origin, log, blob) and the cabinet's own (cabinet, art,
## frame, marquee, view, deck, chat, host, cap, mood, plate).
## M62b: `panel` (something is in the panel): the caption is narrower and `vitals` is its rect.
## M62c: `id` is the layout (HudStyle.LAYOUTS: bottom, top, side) and `dock` the size in design
## px the path's dock needs in the side column's panel card (zero: none there). More keys:
## `layout`; `dock_at` (the dock's top-left when it is in the panel), `dock_end` (the x its hint
## may reach), `dock_wrap` (its width in art px when it must wrap, else 0); on SIDE `column`,
## `pdeck` (the panel card, when it shows) and `chat_head` false (the chat has no header).
static func layout_for(window: Vector2, panel := false, id: StringName = &"bottom", dock := Vector2.ZERO) -> Dictionary:
	var s := scale_for(window)
	var origin := ((window - DESIGN * s) * 0.5).round()
	# `px` is the rail pieces' own art pixel (2 design px, RailLayout); `art` the cabinet's.
	var out := {"rail": true, "cabinet": true, "s": s, "origin": origin, "px": RailLayout.art_px(s),
			"art": art_px(s), "layout": id}
	var cab := CABINET
	var marquee := MARQUEE
	var view := VIEW
	var deck := DECK
	var chat := CHAT
	var cap_w := (CAPTION_PANEL if panel else CAPTION).size.x
	if id == &"top":
		marquee = TOP_MARQUEE
		view = TOP_VIEW
		deck = TOP_DECK
	elif id == &"side":
		cab = SIDE_CABINET
		marquee = SIDE_MARQUEE
		view = SIDE_VIEW
		deck = SIDE_DECK
		cap_w = SIDE_CAPTION_W
	var off := deck.position - DECK.position   # everything in the deck moves with it
	out.frame = RailLayout.map(cab, s, origin)
	out.marquee = RailLayout.map(marquee, s, origin)
	out.view = fit_16_9(RailLayout.map(view, s, origin))
	out.deck = RailLayout.map(deck, s, origin)
	out.game = out.view
	out.k = out.game.size.y / 720.0
	out.host = RailLayout.map(Rect2(HOST.position + off, HOST.size), s, origin)
	out.blob = RailLayout.map(Rect2(BLOB.position + off, BLOB.size), s, origin)
	out.cap = RailLayout.map(Rect2(CAPTION.position + off, Vector2(cap_w, CAPTION.size.y)), s, origin)
	out.mood = (origin + (MOOD + off) * s).round()
	out.plate = (out.view.position + PLATE * s).round()
	out.dock_wrap = 0
	if id == &"side":
		var col := SIDE_COLUMN
		var bottom := col.end.y
		if panel or dock != Vector2.ZERO:
			var h := SIDE_PAD.y * 2.0 + (VITALS.size.y if panel else 0.0) + dock.y 					+ (SIDE_GAP if panel and dock != Vector2.ZERO else 0.0)
			var card := Rect2(col.position.x, col.end.y - h, col.size.x, h)
			out.pdeck = RailLayout.map(card, s, origin)
			if panel:
				out.vitals = RailLayout.map(Rect2(card.position + SIDE_PAD, VITALS.size), s, origin)
			out.dock_at = (origin + (card.position + SIDE_PAD + Vector2(0, VITALS.size.y + SIDE_GAP if panel else 0.0)) * s).round()
			bottom = card.position.y - SIDE_GAP
		else:
			out.dock_at = (origin + (col.end - Vector2(col.size.x - SIDE_PAD.x, SIDE_PAD.y)) * s).round()
		chat = Rect2(col.position.x, deck.end.y + SIDE_GAP, col.size.x, bottom - deck.end.y - SIDE_GAP)
		out.column = RailLayout.map(col, s, origin)
		out.dock_end = out.column.end.x - roundf(SIDE_PAD.x * s)
		out.dock_wrap = SIDE_DOCK_ART
		out.chat_head = false
	else:
		if panel:
			out.vitals = RailLayout.map(Rect2(VITALS.position + off, VITALS.size), s, origin)
		out.dock_at = (origin + (deck.position + DOCK_AT) * s).round()
		out.dock_end = out.deck.end.x
	out.chat = RailLayout.map(chat, s, origin)
	# M48.6c: the terminal's rect is the chat's messages area (no pill showing); its font is
	# the chat's text size (the docked input draws at it).
	out.terminal = chat_parts(out.chat, out.art, 0, id != &"side").messages
	out.log = out.terminal
	out.font = text_px(2, s)
	return out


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
