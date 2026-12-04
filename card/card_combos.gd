class_name CardCombos
extends RefCounted
## M78a (PLAN 0.17, v16 "position is the combo", owner 2026-12-04): chips that fit together link
## when their bays touch. Bays 0-1, 1-2 and 2-3 touch (0 and 3 do not: the tower is a column).
## A combo of n members needs an unbroken run of n filled bays holding exactly its members, in
## any order. Everything here reads slot positions only: no RNG, no state, no tag.
## M78a builds 4 of the design's 9 combos (the other 5 are M78b). Ids are compared as Strings.

const BULLET_TIME := "BULLET TIME"
const HOT_LOOP := "HOT LOOP"
const FISHING_BOT := "FISHING BOT"
const CARD_COUNTING := "CARD COUNTING"

## [name, members], in table order (combos() lists what it finds in this order).
const TABLE: Array = [
	[BULLET_TIME, ["slow_motion", "anticipation"]],
	[HOT_LOOP, ["infinite_ammo", "time_reload"]],
	[FISHING_BOT, ["grapple", "auto_fire"]],
	[CARD_COUNTING, ["path", "booster"]],
]


## The members of combo `name` ([] for an unknown one).
static func members(name: String) -> Array:
	for row: Array in TABLE:
		if String(row[0]) == name:
			return row[1]
	return []


## The combos a layout makes: `ids` the bays' module ids in slot order ("" an empty bay).
## Returns [[name, first bay, last bay]] in table order.
static func find(ids: Array) -> Array:
	var out: Array = []
	for row: Array in TABLE:
		var want: Array[String] = []
		for m: String in row[1]:
			want.append(m)
		want.sort()
		var n := want.size()
		for a in range(0, ids.size() - n + 1):
			var win: Array[String] = []
			for j in n:
				win.append(String(ids[a + j]))
			if "" in win:
				continue
			win.sort()
			if win == want:
				out.append([String(row[0]), a, a + n - 1])
	return out


## The combo names spanning each gap (gap g: between bays g and g + 1), size ids.size() - 1.
static func gap_names(ids: Array) -> Array:
	var out: Array = []
	for g in maxi(0, ids.size() - 1):
		out.append([])
	for f: Array in find(ids):
		for g in range(int(f[1]), int(f[2])):
			(out[g] as Array).append(String(f[0]))
	return out


## Which gaps hold a link (a combo spans both its bays).
static func links(ids: Array) -> Array[bool]:
	var out: Array[bool] = []
	for names: Array in gap_names(ids):
		out.append(not names.is_empty())
	return out


## The layout after the unit in bay `from` is dropped on bay `to` (the two trade places; an
## empty bay just takes it).
static func moved(ids: Array, from: int, to: int) -> Array:
	var out := ids.duplicate()
	var a: Variant = out[from]
	out[from] = out[to]
	out[to] = a
	return out


## The swap preview (the whole tutorial): what dropping bay `from`'s unit on bay `to` would do.
## {"link": gaps that would gain a link, "break": gaps that would lose one (and gain none),
## "lose": the bays (today's positions) whose module would lose a combo it is in now}.
static func preview(ids: Array, from: int, to: int) -> Dictionary:
	var out := {"link": [], "break": [], "lose": []}
	if from == to or from < 0 or to < 0 or from >= ids.size() or to >= ids.size():
		return out
	var then := moved(ids, from, to)
	var now_g := gap_names(ids)
	var then_g := gap_names(then)
	var then_names := {}
	for f: Array in find(then):
		then_names[String(f[0])] = true
	for g in now_g.size():
		var gained := (then_g[g] as Array).any(func(n: String) -> bool: return not (n in (now_g[g] as Array)))
		# A combo that only moves to another gap is not broken: no red X for it (its old jumper
		# still retracts on the drop). The X warns only of a combo the swap really loses.
		var lost := (now_g[g] as Array).any(func(n: String) -> bool: return not (n in (then_g[g] as Array)) and not then_names.has(n))
		if gained:
			(out["link"] as Array).append(g)
		elif lost:
			(out["break"] as Array).append(g)
	for f: Array in find(ids):
		if then_names.has(String(f[0])):
			continue
		for b in range(int(f[1]), int(f[2]) + 1):
			if not (b in (out["lose"] as Array)):
				(out["lose"] as Array).append(b)
	(out["lose"] as Array).sort()
	return out
