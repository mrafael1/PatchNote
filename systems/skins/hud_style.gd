class_name HudStyle
extends RefCounted
## M62b (PLAN v10 0.10.2 A4-A6, 0.10.3 "HUD styles"): where the cabinet shows the vitals: the
## health, the dash or the ammo (one piece: the middle one), and the count. A style is a place
## for each piece:
##   ON THE PLAYER (`player`, M48.6b): the hearts and the dash ring (or the rounds) ride the
##     player; the count is the corner plate at the view's top left.
##   PANEL (`panel`): all three in one panel in the deck, beside the dock (the caption gives it
##     room); nothing on the view.
##   CORNER PLATE (`plate`): a plate on a corner of the view each: the count top left, the hearts
##     top right, the dash or the rounds bottom right.
## The genre's own UI (the docks, the pack rows, the level-ups) is the same in every style.
##
## The style is the save's fork_hud answer (Main hands it in at every boot: this class reads no
## save). A5 lands a style piece by piece: land() hides every piece, the landing's `hud` cues
## reveal them one at a time (SessionRunner), health first. A look chapter that is still to ask
## fork_hud starts with the pieces hidden (the HUD is not built yet).
##
## Presentation only, as the rest of systems/skins/: nothing here reads or writes the simulation,
## an RNG, Tuning or the rules, and no gameplay script reads it. Without the cabinet (no look,
## FLAT, `--skins=off`) nothing draws it: the flat HUD corner shows as before.

const PLAYER := &"player"
const PANEL := &"panel"
const PLATE := &"plate"
const STYLES: Array[StringName] = [PLAYER, PANEL, PLATE]
## The pieces, in the order A5 lands them.
const HP := &"hp"
const DASH := &"dash"     ## the dash, or the ammo on Survival
const COUNT := &"count"
const PIECES: Array[StringName] = [HP, DASH, COUNT]
## Where a piece shows (place()).
const ON_PLAYER := &"on_player"
const IN_PANEL := &"in_panel"
const PLATE_TL := &"plate_tl"
const PLATE_TR := &"plate_tr"
const PLATE_BR := &"plate_br"

static var style: StringName = PLAYER
static var _hidden := {}   ## piece -> true while it is not built (A5 lands it)
## Bumped on every change (the cabinet relayouts when the style changes, redraws on a piece).
static var version := 0


## The boot's call (Main): the save's style (`picked`, a Change.HUDS take id; anything else is
## ON THE PLAYER, today's), every piece shown, or every piece hidden when `hold` (a look chapter
## that still asks fork_hud: A5 builds the HUD).
static func apply_session(picked: StringName, hold := false) -> void:
	style = picked if picked in STYLES else PLAYER
	_hidden.clear()
	if hold:
		for p in PIECES:
			_hidden[p] = true
	version += 1


## A5: style `s` starts landing: every piece hidden until its `hud` cue.
static func land(s: StringName) -> void:
	style = s if s in STYLES else PLAYER
	for p in PIECES:
		_hidden[p] = true
	version += 1


## A `hud <piece>` cue: that piece is built.
static func reveal(piece: StringName) -> void:
	if _hidden.has(piece):
		_hidden.erase(piece)
		version += 1


static func shown(piece: StringName) -> bool:
	return not _hidden.has(piece)


## Where piece `piece` shows in the current style (&"" while it is hidden).
static func place(piece: StringName) -> StringName:
	if not shown(piece):
		return &""
	match style:
		PANEL:
			return IN_PANEL
		PLATE:
			match piece:
				HP:
					return PLATE_TR
				DASH:
					return PLATE_BR
			return PLATE_TL
	return PLATE_TL if piece == COUNT else ON_PLAYER


## The panel style is on (the deck makes room for it).
static func panel() -> bool:
	return style == PANEL
