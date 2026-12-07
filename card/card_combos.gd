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

## M89 (owner 2026-12-06, "snap boosts"): every module works on the whole card. The two-module
## rows of TABLE are card-wide interactions now (both slotted, anywhere: formed()); only the runs
## (STEP MODE, HOUSE EDGE) still need their bays to touch. What snaps is BOOSTS: two modules that
## work well together, in touching bays, give one small named stat boost (GameCard.boost).
## [tag, [source, other], stat, amount, readout]. The source is the snap's colour (as SOURCE).
## Amounts are fractions (0.15 = +15%; a cooldown or reload stat shortens by it), except
## bank_share (points of share) and flask_clear (a fraction of a flask charge's kills).
const BOOSTS: Array = [
	["AUTO FIRE ++", ["auto_fire", "infinite_ammo"], "fire_rate", 0.15, "+15% FIRE RATE"],
	["HAIR TRIGGER", ["auto_fire", "quick_draw"], "draw_time", 0.25, "+25% DRAW TIME"],
	["LOCK-ON", ["auto_fire", "anticipation"], "autofire_range", 0.2, "+20% AUTO RANGE"],
	["OVERVOLT", ["time_reload", "infinite_ammo"], "damage", 0.1, "+10% DAMAGE"],
	["QUICK MAG", ["time_reload", "crates"], "reload", 0.15, "-15% RELOAD TIME"],
	["STEADY HAND", ["quick_draw", "slow_motion"], "draw_damage", 0.2, "+20% DRAW BOOST"],
	["OVERTIME", ["timer", "quick_draw"], "par_time", 0.2, "+20% PAR TIME"],
	["DEEP FOCUS", ["slow_motion", "anticipation"], "slow_meter", 0.2, "+20% SLOW METER"],
	["SIDESTEP", ["teleport", "anticipation"], "dash_cooldown", 0.15, "-15% BLINK COOLDOWN"],
	["BLINK BOMB", ["teleport", "swarm"], "blink_radius", 0.25, "+25% BLINK BLAST"],
	["REEL-IN", ["grapple", "auto_fire"], "dash_cooldown", 0.15, "-15% HOOK COOLDOWN"],
	["SLINGSHOT", ["grapple", "crates"], "crate_throw", 0.5, "+50% THROWN CRATE"],
	["BOUNTY HOOK", ["grapple", "champion"], "champion_bits", 0.25, "+25% BOUNTY"],
	["SPEEDRUN", ["timer", "teleport"], "move_speed", 0.1, "+10% MOVE SPEED"],
	["GROWTH SPURT", ["level_up", "evolve"], "xp", 0.15, "+15% XP"],
	["HOT FORGE", ["fusion", "evolve"], "forged_damage", 0.15, "+15% FORGED GUN DAMAGE"],
	["JACKPOT", ["gold", "lucky_7"], "skull_cut", 0.5, "-50% SKULLS"],
	["GILDED", ["gold", "champion"], "champion_bits", 0.25, "+25% BOUNTY"],
	["INTEREST", ["bank", "shop"], "bank_share", 0.05, "+5% BANK SHARE"],
	["STACKED DECK", ["booster", "path"], "pack_gauge", 0.15, "+15% PACK GAUGE"],
	["TOLL ROAD", ["gold", "path"], "gold_bits", 0.2, "+20% REEL BITS"],
	["LOCKDOWN", ["locked_room", "booster"], "pack_gauge", 0.2, "+20% PACK GAUGE"],
	["SAFE ROOM", ["flask", "locked_room"], "flask_clear", 0.25, "+1/4 FLASK ON CLEAR"],
	["CHAOS ENGINE", ["mutation", "swarm"], "kill_bits", 0.15, "+15% KILL BITS"],
]


## M89: true for a row that needs touching bays (a run of 3+ or a boost).
static func snaps(name: String) -> bool:
	return boost_row(name).size() > 0 or members(name).size() > 2


## M89: the BOOSTS row of tag `name` ([] for none).
static func boost_row(name: String) -> Array:
	for row: Array in BOOSTS:
		if String(row[0]) == name:
			return row
	return []


## M93: the modules `id` snaps with (a BOOSTS row with it), in table order.
static func partners(id: String) -> Array[String]:
	var out: Array[String] = []
	for row: Array in BOOSTS:
		var pair: Array = row[1]
		if String(pair[0]) == id:
			out.append(String(pair[1]))
		elif String(pair[1]) == id:
			out.append(String(pair[0]))
	return out


## M94 (owner 2026-12-07): the partner whose colour `id`'s pins wear, [top, bottom] ("" no pins on
## that edge): one partner: the bottom edge only; two or more: the first on top, the second under.
## The colours are a cue only: any partner snaps on either edge.
static func edge_partners(id: String) -> Array[String]:
	var p := partners(id)
	if p.is_empty():
		return ["", ""]
	if p.size() == 1:
		return ["", p[0]]
	return [p[0], p[1]]


## M89: the boost tag two modules snap into ("" for none).
static func boost_of(a: String, b: String) -> String:
	for row: Array in BOOSTS:
		if (a in row[1]) and (b in row[1]) and a != b:
			return String(row[0])
	return ""


## M89: the module a snap or combo fires from, the colour of its lines ("" for none).
static func source(name: String) -> String:
	if SOURCE.has(name):
		return String(SOURCE[name])
	var row := boost_row(name)
	return String((row[1] as Array)[0]) if row.size() > 0 else ""


## M89: the interactions on now: a pair of TABLE with both members anywhere on the card, a run
## only when its bays touch (find). Table order.
static func formed(ids: Array) -> Array[String]:
	var touching := {}
	for f: Array in find(ids):
		touching[String(f[0])] = true
	var out: Array[String] = []
	for row: Array in TABLE:
		var mem: Array = row[1]
		if mem.size() > 2:
			if touching.has(String(row[0])):
				out.append(String(row[0]))
		elif mem.all(func(m: String) -> bool: return m in ids):
			out.append(String(row[0]))
	return out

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
	var b := boost_row(name)
	return b[1] if b.size() > 0 else []


## M89: what snaps (find's rows): the runs of TABLE, then BOOSTS.
static func snap_rows() -> Array:
	var out: Array = []
	for row: Array in TABLE:
		if (row[1] as Array).size() > 2:
			out.append(row)
	for row: Array in BOOSTS:
		out.append([row[0], row[1]])
	return out


## The combos a layout makes: `ids` the bays' module ids in slot order ("" an empty bay).
## Returns [[name, first bay, last bay]] in table order. M89: the snaps only (snap_rows).
static func find(ids: Array) -> Array:
	var out: Array = []
	for row: Array in snap_rows():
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
