class_name HudStyle
extends RefCounted
## M62b (PLAN v10 0.10.2 A4-A6, 0.10.3 "HUD styles"): where the cabinet shows the vitals: the
## health, the dash or the ammo, and the count.
##
## M62c (PLAN v10 0.10.7, the owner's HUD layout rework): each piece has a place of its own:
## on the player, in the panel, or on a corner plate of the view (any of the 4 corners; pieces
## sent to one corner share one plate, in PLACED order). M62b's three styles are presets, a start
## for every piece:
##   ON THE PLAYER (`player`, M48.6b): the hearts, the dash ring and the rounds ride the player;
##     the count is the plate at the view's top left.
##   PANEL (`panel`): all of them in one panel in the deck (or the side column).
##   CORNER PLATE (`plate`): the count top left, the hearts top right, the dash and the rounds
##     bottom right.
## On the TOP layout a preset's corners mirror top to bottom. A piece moved by hand
## (`hud_at_<piece>`) keeps its place in every layout and under every preset until a new preset
## is picked (land() clears the moves).
## The layout is where the AI sits: BOTTOM (the band under the view, today's), TOP (the band over
## it) or SIDE (the mockup's A: a side column with the camera, the bubble, the chat and the
## panel). The genre's own UI (Arcade's hand, Auto's XP bar, Survival's gun) is a strip on the
## view's bottom edge or sits in the panel.
##
## The preset is the save's fork_hud answer (Main hands it in at every boot). The layout, the
## moves and the genre's place are the player's settings (Settings, the save's `settings` block,
## sparse: an older save reads every default, which is M62b's screen). A5 lands a preset piece
## by piece: land() hides every piece, the landing's `hud` cues reveal them one at a time
## (SessionRunner), health first. A look chapter that is still to ask fork_hud starts with the
## pieces hidden (the HUD is not built yet).
##
## Presentation only, as the rest of systems/skins/: nothing here reads or writes the simulation,
## an RNG, Tuning or the rules, and no gameplay script reads it. Without the cabinet (no look,
## FLAT, `--skins=off`) nothing draws it: the flat HUD corner shows as before.

const PLAYER := &"player"
const PANEL := &"panel"
const PLATE := &"plate"
const STYLES: Array[StringName] = [PLAYER, PANEL, PLATE]
## The pieces, in the order A5 lands them (the ammo lands with the dash: one cue).
const HP := &"hp"
const DASH := &"dash"
const COUNT := &"count"
const PIECES: Array[StringName] = [HP, DASH, COUNT]
## M62c: Survival's rounds are a piece of their own to place.
const AMMO := &"ammo"
## Every piece that has a place, in the order a shared plate shows them.
const PLACED: Array[StringName] = [HP, COUNT, DASH, AMMO]
## Where a piece shows (place()).
const ON_PLAYER := &"on_player"
const IN_PANEL := &"in_panel"
const PLATE_TL := &"plate_tl"
const PLATE_TR := &"plate_tr"
const PLATE_BL := &"plate_bl"
const PLATE_BR := &"plate_br"
const CORNERS: Array[StringName] = [PLATE_TL, PLATE_TR, PLATE_BL, PLATE_BR]
## The places in their key order (1-6): a `hud_at_<piece>` setting is the index + 1, 0 = the preset's.
const PLACES: Array[StringName] = [ON_PLAYER, IN_PANEL, PLATE_TL, PLATE_TR, PLATE_BL, PLATE_BR]
## M62c: the layouts (the `hud_layout` setting is the index).
const BOTTOM := &"bottom"
const TOP := &"top"
const SIDE := &"side"
const LEFT := &"left"   ## M64.13: SIDE's mirror, a column on the left (the setting's 3)
const LAYOUTS: Array[StringName] = [BOTTOM, TOP, SIDE, LEFT]
## M62c: the genre's UI (the `hud_genre_ui` setting: 0 not asked, 1 strip, 2 panel).
const STRIP := &"strip"
const GENRE_PLACES: Array[StringName] = [STRIP, IN_PANEL]
## M64.14 (owner: "panels sides should differ from [on the player] and have elements integrated
## corresponding to their panel"): how the panel draws the pieces it holds (the `hud_panel_look`
## setting: 0 not asked, 1 HEARTS, 2 CAMCORDER). HEARTS: the hearts in rows (a band) or stacks (a
## column) of ten, a segmented dash bar of one size, the count. CAMCORDER: the AI's viewfinder,
## health as battery packs of five cells, the dash a tick meter, the count a tape counter. Not
## asked draws HEARTS. Shapes follow the panel: flat in a band, upright in a column.
const HEARTS := &"hearts"
const CAMCORDER := &"camcorder"
const PANEL_LOOKS: Array[StringName] = [HEARTS, CAMCORDER]

const _PRESET := {
	PLAYER: {HP: ON_PLAYER, COUNT: PLATE_TL, DASH: ON_PLAYER, AMMO: ON_PLAYER},
	PANEL: {HP: IN_PANEL, COUNT: IN_PANEL, DASH: IN_PANEL, AMMO: IN_PANEL},
	PLATE: {HP: PLATE_TR, COUNT: PLATE_TL, DASH: PLATE_BR, AMMO: PLATE_BR},
}
const _VMIRROR := {PLATE_TL: PLATE_BL, PLATE_BL: PLATE_TL, PLATE_TR: PLATE_BR, PLATE_BR: PLATE_TR}
## M64.10 (PLAN v10.5 0.15.4 item 6): the view's corner the AI's bubble takes on each layout (beside
## the deck's camera: bottom left on BOTTOM, top left on TOP; the camera itself on SIDE, top right).
## No piece shows there: a piece whose place it is goes to the corner across (_AWAY), and the
## placing screen offers it nowhere (open_places).
const MASCOT_CORNER := {BOTTOM: PLATE_BL, TOP: PLATE_TL, SIDE: PLATE_TR, LEFT: PLATE_TL}
const _HMIRROR := {PLATE_TL: PLATE_TR, PLATE_TR: PLATE_TL, PLATE_BL: PLATE_BR, PLATE_BR: PLATE_BL}
const _AWAY := {PLATE_BL: PLATE_BR, PLATE_BR: PLATE_BL, PLATE_TL: PLATE_TR, PLATE_TR: PLATE_TL}

static var style: StringName = PLAYER
static var _hidden := {}   ## piece -> true while it is not built (A5 lands it)
## Bumped on every change made through this class (the cabinet also compares what it reads).
static var version := 0


## The boot's call (Main): the save's preset (`picked`, a Change.HUDS take id; anything else is
## ON THE PLAYER, today's), every piece shown, or every piece hidden when `hold` (a look chapter
## that still asks fork_hud: A5 builds the HUD).
static func apply_session(picked: StringName, hold := false) -> void:
	style = picked if picked in STYLES else PLAYER
	_hidden.clear()
	if hold:
		for p in PIECES:
			_hidden[p] = true
	version += 1


## A5: preset `s` starts landing: every piece hidden until its `hud` cue. M62c: a new preset is a
## new start, so the pieces moved by hand go back to it.
static func land(s: StringName) -> void:
	style = s if s in STYLES else PLAYER
	clear_places()
	for p in PIECES:
		_hidden[p] = true
	version += 1


## A `hud <piece>` cue: that piece is built.
static func reveal(piece: StringName) -> void:
	if _hidden.has(piece):
		_hidden.erase(piece)
		version += 1


## M64.3 (P3's CONFIRM, or a tool's answer): every piece is built, wherever it was placed.
static func build_all() -> void:
	if not _hidden.is_empty():
		_hidden.clear()
		version += 1


## M64.3 (P3): the pieces not built yet (they wait in the placing tray), in PLACED order.
static func unbuilt() -> Array[StringName]:
	var out: Array[StringName] = []
	for p in PLACED:
		if _hidden.has(p):
			out.append(p)
	return out


## M62c: piece `piece` is put away for a moment (HudSetup: it waits for its place); reveal()
## brings it back.
static func hide(piece: StringName) -> void:
	if piece in PLACED and not _hidden.has(piece):
		_hidden[piece] = true
		version += 1


## Piece `piece` is built (the ammo is built with the dash).
static func shown(piece: StringName) -> bool:
	if piece == AMMO and _hidden.has(DASH):
		return false
	return not _hidden.has(piece)


## Every piece is built (no landing runs, nothing waits for its place).
static func built() -> bool:
	return _hidden.is_empty()


# --- M62c: the layout, the places, the genre's UI (the player's settings) -------------------------

static func layout() -> StringName:
	return LAYOUTS[clampi(int(Settings.get_value("hud_layout")), 0, LAYOUTS.size() - 1)]


## M64.13: layout `l` (this one by default) is a full-height column (SIDE, LEFT).
static func column(l: StringName = &"") -> bool:
	return (l if l != &"" else layout()) in [SIDE, LEFT]


static func set_layout(id: StringName) -> void:
	var i := LAYOUTS.find(id)
	if i < 0 or id == layout():
		return
	Settings.set_value("hud_layout", i)
	version += 1


## Where preset `s` puts `piece` on layout `l` (TOP mirrors the corners top to bottom).
static func preset_place(s: StringName, piece: StringName, l: StringName = BOTTOM) -> StringName:
	var p: StringName = (_PRESET.get(s, _PRESET[PLAYER]) as Dictionary).get(piece, ON_PLAYER)
	if l == TOP and _VMIRROR.has(p):
		return _VMIRROR[p]
	if l == LEFT and _HMIRROR.has(p):   # M64.13: LEFT mirrors SIDE's corners left to right
		return _HMIRROR[p]
	return p


## The place the player moved `piece` to by hand (&"" none: the preset's).
static func moved(piece: StringName) -> StringName:
	if not piece in PLACED:
		return &""
	var i := int(Settings.get_value("hud_at_" + String(piece)))
	return PLACES[i - 1] if i >= 1 and i <= PLACES.size() else &""


## Moves `piece` to `where` (a PLACES id); &"" gives it back to the preset.
static func set_place(piece: StringName, where: StringName) -> void:
	if not piece in PLACED:
		return
	var i := PLACES.find(where) + 1
	if i == int(Settings.get_value("hud_at_" + String(piece))):
		return
	Settings.set_value("hud_at_" + String(piece), i)
	version += 1


## Every piece back to the preset's place.
static func clear_places() -> void:
	for p in PLACED:
		set_place(p, &"")


## Where `piece` goes once built: the player's move, else the preset's place on this layout.
## M64.10: never the AI's corner (that piece goes to the corner across).
static func assigned(piece: StringName) -> StringName:
	var m := moved(piece)
	var at := m if m != &"" else preset_place(style, piece, layout())
	return _AWAY[at] if at == blocked() else at


## M64.10: the corner the AI's bubble takes on layout `l` (this one by default).
static func blocked(l: StringName = &"") -> StringName:
	return MASCOT_CORNER.get(l if l != &"" else layout(), PLATE_BL)


## M64.10: the places a piece can be put on this layout (PLACES without the AI's corner).
static func open_places() -> Array[StringName]:
	var out: Array[StringName] = []
	for p in PLACES:
		if p != blocked():
			out.append(p)
	return out


## Where piece `piece` shows now (&"" while it is hidden).
static func place(piece: StringName) -> StringName:
	if not shown(piece):
		return &""
	return assigned(piece)


## The corner plates now: corner -> its built pieces, in PLACED order (a corner with none is absent).
static func plates() -> Dictionary:
	var out := {}
	for p in PLACED:
		var at := place(p)
		if at in CORNERS:
			if not out.has(at):
				out[at] = [] as Array[StringName]
			(out[at] as Array[StringName]).append(p)
	return out


## A piece other than the ammo is given to the panel (built or not: the deck makes room for it
## as soon as the preset says so). The ammo counts only where there are rounds (the frame adds it).
static func panel() -> bool:
	for p: StringName in [HP, COUNT, DASH]:
		if assigned(p) == IN_PANEL:
			return true
	return false


## The genre's UI as the player set it: STRIP, IN_PANEL, or &"" (not asked: today's places).
static func genre_ui() -> StringName:
	var i := int(Settings.get_value("hud_genre_ui"))
	return GENRE_PLACES[i - 1] if i >= 1 and i <= GENRE_PLACES.size() else &""


static func set_genre_ui(where: StringName) -> void:
	var i := GENRE_PLACES.find(where) + 1
	if i == int(Settings.get_value("hud_genre_ui")):
		return
	Settings.set_value("hud_genre_ui", i)
	version += 1


## The genre's main UI is a strip on the view for path UI `kind` (RailState's path.kind: &"hand"
## Arcade, &"items" Auto, &"ammo" Survival). Not asked yet: today's places (Auto's XP bar on the
## view, the two others' docks in the deck).
static func genre_strip(kind: StringName) -> bool:
	match genre_ui():
		STRIP:
			return true
		IN_PANEL:
			return false
	return kind == &"items"


## M64.14: the panel's look as the player picked it (&"": not asked yet).
static func panel_look_picked() -> StringName:
	var i := int(Settings.get_value("hud_panel_look"))
	return PANEL_LOOKS[i - 1] if i >= 1 and i <= PANEL_LOOKS.size() else &""


## M64.14: the panel's look as drawn (not asked: HEARTS).
static func panel_look() -> StringName:
	var l := panel_look_picked()
	return l if l != &"" else HEARTS


static func set_panel_look(look: StringName) -> void:
	var i := PANEL_LOOKS.find(look) + 1
	if i == 0 or i == int(Settings.get_value("hud_panel_look")):
		return
	Settings.set_value("hud_panel_look", i)
	version += 1


## The player's own settings as one text (the cabinet relayouts when it changes).
static func key() -> String:
	return "%s|%s|%s|%s|%s|%s|%s|%d|%s" % [layout(), style, moved(HP), moved(COUNT), moved(DASH), moved(AMMO),
			genre_ui(), _hidden.size(), panel_look()]
