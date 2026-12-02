class_name Stage
extends RefCounted
## M71a (PLAN 0.16): a stage: its rooms on a small grid and the doors between them.

const GRID := Vector2i(4, 3)
const DIRS := {"n": Vector2i(0, -1), "e": Vector2i(1, 0), "s": Vector2i(0, 1), "w": Vector2i(-1, 0)}
const OPPOSITE := {"n": "s", "e": "w", "s": "n", "w": "e"}

var rooms: Array[StageRoom] = []
var links: Array = []              ## [[a, b]] room indexes, a < b
var start := 0
var exit := 0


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


## The rooms the player has been in, as indexes.
func visited() -> Array[int]:
	var out: Array[int] = []
	for r in rooms:
		if r.visited:
			out.append(r.index)
	return out


## The whole layout as text: two stages built from one seed print the same.
func text() -> String:
	var lines: Array[String] = ["start=%d exit=%d links=%s" % [start, exit, str(links)]]
	for r in rooms:
		lines.append(r.text())
	return "\n".join(lines)
