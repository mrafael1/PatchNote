class_name StageRoom
extends RefCounted
## M71a (PLAN 0.16): one room of a stage. One room is one screen: cols x rows tiles of
## Tuning.TILE, row 0 the north wall cap, row 1 its brick face, the last row and the first and
## last columns the wall caps. Built by StageGen from the seed; `visited` and `cleared` are the
## run's own state.

const BASE_COLS := 27               ## the 534 x 300 frame's room (a 1602 x 900 window)
const BASE_ROWS := 18
const MIN_COLS := 21
const MIN_ROWS := 15
const START := "start"
const NORMAL := "normal"
const EXIT := "exit"                ## M71a's last room; since M71c the stage ends in the BOSS room
const ELITE := KitStage.ELITE           ## M71c: the virus elite and its key card
const FOUNTAIN := "fountain"        ## M71c: the restore station
const SHOP := "shop"                ## M75: the Shop module's room (no fight; its kiosks)
const CACHE := "cache"              ## M76: a fight room the Path module dealt as a CACHE (a data cache once it is clean)
const BOSS := "boss"                ## M71c: behind the boss door; its far door leads to the terminal
## The restore station's foot on the floor, art px around the room's middle (it blocks the way).
const STATION_FOOT := Rect2i(-11, -4, 22, 8)

## The room's size in tiles: every room of a run has it. The run sets it once at boot from the
## art frame the screen gives (CardGame.frame_for); a stage is built for one size.
static var cols := BASE_COLS
static var rows := BASE_ROWS

var index := 0
var cell := Vector2i.ZERO          ## its place on the stage grid (the minimap's)
var kind := NORMAL
var depth := 0                     ## rooms from the start
var doors := {}                    ## side ("n", "e", "s", "w") -> the room index behind it
var exit_side := ""                ## M71c: the boss room's way out to the terminal ("" none): a door to no room
var blocks: Array = []             ## interior walls, [[col, row, w, h]] in tiles
var props: Array = []              ## floor props against the walls, [[kind, x, y]] in art px
var spawns: Array = []             ## [[enemy id, col, row]], in spawn order
var salt := 0                      ## varies what is only looked at (the dressing)
## M148 (owner 2026-12-17): THE BOOT SECTOR's floor props are cover that breaks. The ones broken
## (indexes into `props`; they stay broken for the stage) and the shots each standing one took
## (index -> hits). Not in text(): the generated digest does not change by them.
var broken: Array[int] = []
var prop_hits := {}
## M115: its wing of the BOOT SECTOR (the KEY STAGE): "w" the hardware wing, "e" the weapons
## wing, "s" the pit stop ("" elsewhere, the start too). Not in text(): no digest changes by it.
var wing := ""
## M79a: the stage it belongs to (its spawn table), and stage 2's loose chip on the floor
## ({} none; else {mimic, pick, col, row}: a real prototype module, or a mimic that bites).
var stage_no := 1
var loose := {}
## M81a: a stage 3 GRAVITY BUG room (KernelPlan.gravity): gravity flips while its fight lasts.
var gravity := false
## M110a: the map event of a stage past THE KERNEL that runs while this room's fight lasts ("":
## none; "tear": stage 4's V-SYNC TEAR; M111a "lag": stage 5's LAG; M112a "revert": stage 6's REVERT; StageGen.event_rooms). The
## minimap and the door plate mark it.
var event := ""
var visited := false
var cleared := false
## M97 (playtest: walking out and back in respawned the whole room, a kill farm): the spawn keys
## (CardGame.SPAWN_KEY) of this room's enemies killed before it was cleared. They stay dead.
var killed := {}
## M106 (owner 2026-12-09, the carrier): an offer room (CardOffers.mark: the minimap shows a module
## pip), the offer its carrier holds ({} until made, when a neighbouring room is entered), and
## true once the carrier dropped it. Runtime only: not in text() (the generated digest).
var offer := false
var carry := {}
var carry_done := false


static func set_size(p_cols: int, p_rows: int) -> void:
	cols = maxi(MIN_COLS, p_cols)
	rows = maxi(MIN_ROWS, p_rows)


## The room in art px.
static func art_size() -> Vector2i:
	return Vector2i(cols, rows) * 16


## A tile's centre in world px.
static func tile_center(col: int, row: int) -> Vector2:
	return Vector2((col + 0.5) * Tuning.TILE, (row + 0.5) * Tuning.TILE)


## The floor: everything inside the walls, in world px.
static func floor_rect() -> Rect2:
	return Rect2(Tuning.TILE, 2 * Tuning.TILE, (cols - 2) * Tuning.TILE, (rows - 3) * Tuning.TILE)


static func door_col() -> int:
	return cols / 2 - 1


static func door_row() -> int:
	return (rows + 1) / 2 - 1


## A door's opening in the wall, in world px (two tiles wide, as deep as its wall).
static func door_gap(side: String) -> Rect2:
	var t := Tuning.TILE
	match side:
		"n":
			return Rect2(door_col() * t, 0, 2 * t, 2 * t)
		"s":
			return Rect2(door_col() * t, (rows - 1) * t, 2 * t, t)
		"w":
			return Rect2(0, door_row() * t, t, 2 * t)
	return Rect2((cols - 1) * t, door_row() * t, t, 2 * t)


## Where the player stands after coming in through `side`: just inside that door.
static func entry_point(side: String) -> Vector2:
	var gap := door_gap(side)
	var c := gap.get_center()
	var inset := Tuning.TILE * 0.9
	match side:
		"n":
			return Vector2(c.x, gap.end.y + inset)
		"s":
			return Vector2(c.x, gap.position.y - inset)
		"w":
			return Vector2(gap.end.x + inset, c.y)
	return Vector2(gap.position.x - inset, c.y)


## M76: how dangerous a room looks on Anticipation's door plates and the Path module's cards
## (0..3): nothing to fight 0; an elite's or the boss's room 3; else by its enemies (up to 3: 1,
## up to 5: 2, more: 3).
static func danger_for(count: int, kind: String) -> int:
	if count <= 0:
		return 0
	if kind == ELITE or kind == BOSS:
		return 3
	return 1 if count <= 3 else (2 if count <= 5 else 3)


func danger() -> int:
	return 0 if cleared else danger_for(spawns.size(), kind)


## Every side with an opening: the doors, and the boss room's way out.
func sides() -> Array:
	var out: Array = doors.keys()
	if exit_side != "" and not out.has(exit_side):
		out.append(exit_side)
	return out


## The room's middle on the floor, in world px (the elite's ring, the station, the boss).
static func middle() -> Vector2:
	return floor_rect().get_center()


## The restore station's foot, in world px.
static func station_rect() -> Rect2:
	var px := Tuning.TILE / 16.0
	return Rect2(middle() + Vector2(STATION_FOOT.position) * px, Vector2(STATION_FOOT.size) * px)


## The side a body at `pos` is leaving through (it is past the door's threshold), or "".
func leaving_side(pos: Vector2) -> String:
	for side: String in sides():
		var gap := door_gap(side)
		if pos.x < gap.position.x or pos.x > gap.end.x or pos.y < gap.position.y or pos.y > gap.end.y:
			continue
		var half := Tuning.TILE * 0.5
		match side:
			"n":
				if pos.y < gap.end.y - half:
					return side
			"s":
				if pos.y > gap.position.y + half:
					return side
			"w":
				if pos.x < gap.end.x - half:
					return side
			"e":
				if pos.x > gap.position.x + half:
					return side
	return ""


## Every wall piece as a world rect: the outer walls with a gap per door, the interior
## blocks and the floor props.
func wall_rects() -> Array[Rect2]:
	var t := Tuning.TILE
	var w := cols * t
	var h := rows * t
	var out: Array[Rect2] = []
	_wall(out, "n", Rect2(0, 0, w, 2 * t))
	_wall(out, "s", Rect2(0, h - t, w, t))
	_wall(out, "w", Rect2(0, 0, t, h))
	_wall(out, "e", Rect2(w - t, 0, t, h))
	for q: Array in blocks:
		out.append(Rect2(q[0] * t, q[1] * t, q[2] * t, q[3] * t))
	if kind == FOUNTAIN:
		out.append(station_rect())
	for i in props.size():
		if not i in broken:
			out.append(prop_rect(i))
	return out


## Floor prop `i`'s body, world px (what blocks the way: its footprint less its top 4 art px).
func prop_rect(i: int) -> Rect2:
	var q: Array = props[i]
	var px := Tuning.TILE / 16.0
	var size := Vector2(16, 17) if String(q[0]).begins_with("crate") else Vector2(10, 15)
	return Rect2(Vector2(q[1], q[2] + 4) * px, (size - Vector2(0, 4)) * px)


func _wall(out: Array[Rect2], side: String, r: Rect2) -> void:
	if not sides().has(side):
		out.append(r)
		return
	var gap := door_gap(side)
	if side == "n" or side == "s":
		out.append(Rect2(r.position.x, r.position.y, gap.position.x - r.position.x, r.size.y))
		out.append(Rect2(gap.end.x, r.position.y, r.end.x - gap.end.x, r.size.y))
	else:
		out.append(Rect2(r.position.x, r.position.y, r.size.x, gap.position.y - r.position.y))
		out.append(Rect2(r.position.x, gap.end.y, r.size.x, r.end.y - gap.end.y))


## One line per fact, for the determinism check.
func text() -> String:
	var d: Array[String] = []
	for side: String in ["n", "e", "s", "w"]:
		if doors.has(side):
			d.append("%s%d" % [side, doors[side]])
	var line := "%d %s cell=%d,%d depth=%d doors=%s exit=%s blocks=%s props=%s spawns=%s salt=%d" % [index, kind, cell.x, cell.y,
		depth, ",".join(d), exit_side, str(blocks), str(props), str(spawns), salt]
	if not loose.is_empty():
		line += " loose=%s" % str(loose)   # M79a: stage 2 only (stage 1's text is unchanged)
	if gravity:
		line += " gravity=1"   # M81a: stage 3 only
	if event != "":
		line += " event=%s" % event   # M110a: stages past THE KERNEL only
	return line
