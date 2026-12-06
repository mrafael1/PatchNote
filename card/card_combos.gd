class_name CardCombos
extends RefCounted
## M78a (PLAN 0.17, v16 "position is the combo", owner 2026-12-04): chips that fit together link
## when their bays touch. Bays 0-1, 1-2 and 2-3 touch (0 and 3 do not: the tower is a column).
## A combo of n members needs an unbroken run of n filled bays holding exactly its members, in
## any order. Everything here reads slot positions only: no RNG, no state, no tag.
## M78a built 4 of the design's 9 combos, M78b the other 5 (two of them runs: STEP MODE's three in
## any order, HOUSE EDGE the full card). Ids are compared as Strings.
## M80 (owner picks 2026-12-04): five more pairs of the v15 design (IDENTITY THEFT, YEET, PAY TO
## WIN, HIGH NOON, PANIC ROOM). RIGGED was rejected (Lucky 7 already only boosts the others);
## CROSSBREED was not picked.

const BULLET_TIME := "BULLET TIME"
const HOT_LOOP := "HOT LOOP"
const FISHING_BOT := "FISHING BOT"
const CARD_COUNTING := "CARD COUNTING"
const PARRY_BLINK := "PARRY BLINK"
const DEAD_EYE := "DEAD-EYE"
const ROULETTE_ROUTE := "ROULETTE ROUTE"
const STEP_MODE := "STEP MODE"
const HOUSE_EDGE := "HOUSE EDGE"
const IDENTITY_THEFT := "IDENTITY THEFT"
const YEET := "YEET"
const PAY_TO_WIN := "PAY TO WIN"
const HIGH_NOON := "HIGH NOON"
const PANIC_ROOM := "PANIC ROOM"

## [name, members], in table order (combos() lists what it finds in this order).
const TABLE: Array = [
	[BULLET_TIME, ["slow_motion", "anticipation"]],
	[HOT_LOOP, ["infinite_ammo", "time_reload"]],
	[FISHING_BOT, ["grapple", "auto_fire"]],
	[CARD_COUNTING, ["path", "booster"]],
	[PARRY_BLINK, ["teleport", "anticipation"]],
	[DEAD_EYE, ["quick_draw", "slow_motion"]],
	[ROULETTE_ROUTE, ["path", "gold"]],
	[STEP_MODE, ["level_up", "slow_motion", "anticipation"]],
	[HOUSE_EDGE, ["level_up", "slow_motion", "anticipation", "gold"]],
	[IDENTITY_THEFT, ["grapple", "champion"]],
	[YEET, ["grapple", "crates"]],
	[PAY_TO_WIN, ["bank", "shop"]],
	[HIGH_NOON, ["quick_draw", "timer"]],
	[PANIC_ROOM, ["locked_room", "booster"]],
]
## M83 (looks only): the module a combo fires from (combo_fired's source; the first one where two
## can fire it). Its colour is the snap's frame lines and the hover tag's text.
const SOURCE := {
	BULLET_TIME: "slow_motion", HOT_LOOP: "time_reload", FISHING_BOT: "auto_fire", CARD_COUNTING: "booster",
	PARRY_BLINK: "teleport", DEAD_EYE: "quick_draw", ROULETTE_ROUTE: "gold", STEP_MODE: "slow_motion",
	HOUSE_EDGE: "gold", IDENTITY_THEFT: "grapple", YEET: "grapple", PAY_TO_WIN: "bank", HIGH_NOON: "quick_draw",
	PANIC_ROOM: "locked_room",
}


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
	if from == to or from < 0 or to < 0 or from >= ids.size() or to >= ids.size():
		return {"link": [], "break": [], "lose": []}
	return compare(ids, moved(ids, from, to))


## The layout after the offered module `id` replaces bay `bay`'s.
static func replaced(ids: Array, bay: int, id: String) -> Array:
	var out := ids.duplicate()
	out[bay] = id
	return out


## M78b: the full-card offer's preview: what dropping the offered chip `id` on bay `bay` would do
## (as preview; the replaced bay itself is never in "lose": its widget shows the red dashed edge).
static func preview_replace(ids: Array, bay: int, id: String) -> Dictionary:
	if bay < 0 or bay >= ids.size():
		return {"link": [], "break": [], "lose": []}
	var out := compare(ids, replaced(ids, bay, id))
	(out["lose"] as Array).erase(bay)
	return out


## What going from layout `ids` to layout `then` does to the links (the previews' sets).
static func compare(ids: Array, then: Array) -> Dictionary:
	var out := {"link": [], "break": [], "lose": []}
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


## M83: the names the swap preview shows (compare's gaps): {"gain": {gap: names that would form
## there}, "lose": {gap: names the drop would lose for good}}.
static func preview_names(ids: Array, then: Array) -> Dictionary:
	var cmp := compare(ids, then)
	var now_g := gap_names(ids)
	var then_g := gap_names(then)
	var then_names := {}
	for f: Array in find(then):
		then_names[String(f[0])] = true
	var gain := {}
	var lose := {}
	for g: int in cmp["link"]:
		gain[g] = (then_g[g] as Array).filter(func(n: String) -> bool: return not (n in (now_g[g] as Array)))
	for g: int in cmp["break"]:
		lose[g] = (now_g[g] as Array).filter(func(n: String) -> bool: return not then_names.has(n))
	return {"gain": gain, "lose": lose}
