class_name Stage
extends RefCounted
## M71a (PLAN 0.16): a stage: its rooms on a small grid and the doors between them.

const GRID := Vector2i(4, 3)
const DIRS := {"n": Vector2i(0, -1), "e": Vector2i(1, 0), "s": Vector2i(0, 1), "w": Vector2i(-1, 0)}
const OPPOSITE := {"n": "s", "e": "w", "s": "n", "w": "e"}

## M79a: the stage's number, its grid (stage 2's 11 rooms need 5 x 3; the minimap follows it)
## and its look ("": THE BOARD; "heap": stage 2's THE HEAP; M81a "kernel": stage 3's THE KERNEL,
## 13 rooms on 5 x 4).
var stage_no := 1
var grid := GRID
var biome := ""
## M159 (mockup v60): the stage standing in this slot ("": the slot's own; StageVariants). Set by the
## game after the stage is drawn: not in text(), so the generator's digest does not see it.
var variant := ""
var rooms: Array[StageRoom] = []
var links: Array = []              ## [[a, b]] room indexes, a < b
var start := 0
var exit := 0                      ## the room the stage ends in: the boss room (its far door leads to the terminal)
## M71c: the special rooms (-1: the stage has none, a stage too small for them).
var elite := -1
var fountain := -1
var boss := -1
## The run's own state: the boss door took the key card; the restore station was used.
var boss_open := false
var fountain_used := false
## M85: the KEY STAGE (stage_no 0): the stage keys its exit door needs (0: not a key stage) and
## whether that door is open (it took them).
var keys_needed := 0
var keys_open := false
## M76: the Path module's RESTORE rooms whose station was used (room index -> true; the stage's
## own restore room keeps fountain_used).
var stations_used := {}


func room_at(cell: Vector2i) -> StageRoom:
	for r in rooms:
		if r.cell == cell:
			return r
	return null


## Every room is reached from the start through the doors.
func connected() -> bool:
	if rooms.is_empty():
		return false
	var seen := {start: true}
	var todo: Array[int] = [start]
	while not todo.is_empty():
		var at: int = todo.pop_back()
		for side: String in rooms[at].doors:
			var to: int = rooms[at].doors[side]
			if not seen.has(to):
				seen[to] = true
				todo.append(to)
	return seen.size() == rooms.size()


## M71c: the boss door: [the room it is in, its side there] ([] without a boss). The boss room
## has one way in.
func gate() -> Array:
	if boss < 0 or rooms[boss].doors.is_empty():
		return []
	var side: String = rooms[boss].doors.keys()[0]
	return [int(rooms[boss].doors[side]), OPPOSITE[side]]


## The rooms on the shortest way from `a` to `b`, both ends in ([] if there is none). `closed`
## is a room the way may not cross (-1: none).
func path(a: int, b: int, closed := -1) -> Array[int]:
	var from := {a: -1}
	var todo: Array[int] = [a]
	while not todo.is_empty():
		var at: int = todo.pop_front()
		if at == b:
			break
		for side: String in ["n", "e", "s", "w"]:
			if not rooms[at].doors.has(side):
				continue
			var to: int = rooms[at].doors[side]
			if to == closed or from.has(to):
				continue
			from[to] = at
			todo.append(to)
	var out: Array[int] = []
	if not from.has(b):
		return out
	var at2 := b
	while at2 >= 0:
		out.push_front(at2)
		at2 = from[at2]
	return out


## M71c: the stage can be finished: the key card's room is reached without the boss door, and
## the boss room is reached at all.
func solvable() -> bool:
	if boss < 0 or elite < 0:
		return false
	return not path(start, elite, boss).is_empty() and not path(start, boss).is_empty() and connected()


## True if rooms `a` and `b` share a door.
func linked(a: int, b: int) -> bool:
	return [mini(a, b), maxi(a, b)] in links


## M71c: a room is SEEN (the minimap shows what it is) once the player has been in it or in a
## room next to it.
func seen(i: int) -> bool:
	if rooms[i].visited:
		return true
	for side: String in rooms[i].doors:
		if rooms[int(rooms[i].doors[side])].visited:
			return true
	return false


## M81a: the GRAVITY BUG rooms, as indexes.
func gravity_rooms() -> Array[int]:
	var out: Array[int] = []
	for r in rooms:
		if r.gravity:
			out.append(r.index)
	return out


## M110a: the map-event rooms (StageRoom.event), as indexes.
func event_rooms() -> Array[int]:
	var out: Array[int] = []
	for r in rooms:
		if r.event != "":
			out.append(r.index)
	return out


## M159: the look the stage wears: its variant's, else its slot's (biome).
func look() -> String:
	return variant if variant != "" else biome


## The rooms the player has been in, as indexes.
func visited() -> Array[int]:
	var out: Array[int] = []
	for r in rooms:
		if r.visited:
			out.append(r.index)
	return out


## The whole layout as text: two stages built from one seed print the same.
func text() -> String:
	var lines: Array[String] = ["start=%d exit=%d elite=%d fountain=%d boss=%d links=%s" % [start, exit, elite, fountain, boss, str(links)]]
	for r in rooms:
		lines.append(r.text())
	return "\n".join(lines)
