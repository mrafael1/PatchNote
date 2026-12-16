class_name GameCard
extends RefCounted
## M71b (PLAN 0.16): the Game Card: four free slots, any module in any slot. It slots, ejects
## and swaps modules and hands every hook to the slotted ones. An empty card does nothing at
## all. Without a game (a test of the rules alone) no hook runs.
## M78a (PLAN 0.17, v16): position is the combo. move() trades two bays (a swap is not an eject:
## state is kept), combos() reads the touching bays (CardCombos), the dash belongs to the dash
## module highest on the tower, and hooks run in slot-in order (`seq`), so a swap never changes
## who takes which loot_rng / pick_rng draw. The tag pairs (and TIME x2) are gone.

signal slotted(index: int, id: String)
signal ejected(index: int, id: String)
signal moved(from: int, to: int)   ## M78a: bay `from`'s unit went to bay `to` (and `to`'s to `from`)

var game: CardGame
var slots: Array[CardModule] = []
var _seq := 0   ## M73: counts installs (M78a: the hooks run in this order)
var link_extra := {}   ## the armory's LINK BOOST: a CardCombos.LINKS tag -> the fraction bought on top of its boost
var carried := {}   ## M89.3: id -> what an armory-upgraded chip carries back into a bay (CardModule.carry)
var out_state := 0   ## M74: the state of the module the last eject gave up (its chip keeps it)
## M79a (v15 stages_design.md 4.3, owner 2026-12-04: "brief module loss" is fine): modules knocked
## OFFLINE for a while: module -> seconds left. An offline module stays slotted with everything it
## holds (state, meters, place), but no hook reaches it, module() does not find it and it owns no
## dash (the classic dash comes back). At most one at a time; it comes back by itself, or at once
## through restore() (a jammer killed, a corrupted pixel shot); an eject clears it.
var offline := {}
var restored := 0    ## modules that came back (tests)
## M81a: the bay a jammer's beam is reaching for now (-1 none): OfflineVeil flashes it red with an
## antenna mark, so the player sees which module is at stake. Presentation only.
var jam_target := -1


## M81a (the Jammer's target, v15 4.3.3): the lowest bay on the tower that holds a module still
## online (-1: the card is empty, or every module is offline already).
func lowest_online() -> int:
	for i in range(slots.size() - 1, -1, -1):
		if slots[i] != null and not offline.has(slots[i]):
			return i
	return -1


func _init(p_game: CardGame = null, count := 0) -> void:
	game = p_game
	slots.resize(count if count > 0 else Tuning.card_slots)


func size() -> int:
	return slots.size()


func at(i: int) -> CardModule:
	return slots[i] if i >= 0 and i < slots.size() else null


## The slotted ids, in slot order ("" for an empty bay).
func ids() -> Array[String]:
	var out: Array[String] = []
	for m in slots:
		out.append(m.id if m != null else "")
	return out


func count() -> int:
	var n := 0
	for m in slots:
		n += int(m != null)
	return n


func full() -> bool:
	return count() >= slots.size()


func has(id: String) -> bool:
	return find(id) >= 0


func find(id: String) -> int:
	for i in slots.size():
		if slots[i] != null and slots[i].id == id:
			return i
	return -1


func module(id: String) -> CardModule:
	var m := at(find(id))
	return null if m != null and offline.has(m) else m


func free_slot() -> int:
	for i in slots.size():
		if slots[i] == null:
			return i
	return -1


## Slots module `id` in bay `index` (-1: the first free one). False when it is unknown, already
## slotted, or the bay is taken. M74: `state` is the chip's (a prototype unless it was upgraded
## before it was ejected).
func slot_in(id: String, index := -1, state := 0) -> bool:
	if not CardModules.has(id) or has(id):
		return false
	if index < 0:
		index = free_slot()
	if index < 0 or index >= slots.size() or slots[index] != null:
		return false
	var m := CardModules.make(id, state)
	m.game = game
	m.slot = index
	_seq += 1
	m.seq = _seq
	slots[index] = m
	if game != null:
		m.on_slot()
		if carried.has(id):
			m.restore(carried[id])
			carried.erase(id)
	_dash_lock()
	slotted.emit(index, id)
	return true


## Ejects the module in bay `index`: it stops; what it gave stays. Returns its id ("" if empty).
func eject(index: int) -> String:
	var m := at(index)
	if m == null:
		return ""
	slots[index] = null
	offline.erase(m)
	m.set_lift(0)   # M99.1: Evolve's lift stays in its bay
	out_state = m.base_state
	if game != null:
		m.on_eject()
	m.slot = -1
	_dash_lock()
	ejected.emit(index, m.id)
	return m.id


## The full card's swap: bay `index` gives up its module for `id`.
func swap(index: int, id: String, state := 0) -> bool:
	if not CardModules.has(id) or has(id) or at(index) == null:
		return false
	# M97 (playtest: a dropped Bank / Level-up came back empty): the chip that lands on the floor
	# keeps what its module was building, like the armory's upgrade (M89.3); taking it back restores it.
	if game != null:
		carried[at(index).id] = at(index).carry()
	eject(index)
	var gone := out_state
	var ok := slot_in(id, index, state)
	out_state = gone
	return ok


## M74: bay `index`'s module goes one state up (false: empty or overclocked).
func upgrade(index: int) -> bool:
	var m := at(index)
	return m != null and m.upgrade()


## M74: the bays whose module is below overclocked, in slot order. M113.6: `below` another state
## (CardModule.ONE: the prototypes, what a free core may raise).
func upgradable(below := CardModule.OVERCLOCKED) -> Array[int]:
	var out: Array[int] = []
	for i in slots.size():
		if slots[i] != null and not slots[i].maxed() and slots[i].base_state < below:
			out.append(i)
	return out


## M74: the slotted modules' states, in slot order (-1 for an empty bay).
func states() -> Array[int]:
	var out: Array[int] = []
	for m in slots:
		out.append(m.state if m != null else -1)
	return out


## The dash belongs to the player unless a slotted module took its place.
func dash_replaced() -> bool:
	for m in slots:
		if m != null and not offline.has(m) and m.replaces_dash():
			return true
	return false


## M73: two modules can both take the dash's place (Slow motion, Teleport, Grapple). M78a (v16):
## the one HIGHEST on the tower (the lowest bay) owns the dash key; the others sleep (their
## widgets dim, their links never fire), so a swap picks your dash. Null when no slotted module
## replaces the dash.
func dash_owner() -> CardModule:
	for m in slots:
		if m != null and not offline.has(m) and m.replaces_dash():
			return m
	return null


func _dash_lock() -> void:
	if game != null and is_instance_valid(game.player):
		game.player.set(&"dash_locked", dash_replaced() or game.heat_locked())   # M132.2: Overheat's cooling delay


## M78a: bay `from`'s unit (widget and chip) goes to bay `to`; a unit in `to` goes to `from`
## (an empty `to` just takes it). Nothing is ejected or slotted: every module keeps its state,
## meters and what it holds; only the links, Evolve's target and the dash owner change. False
## when `from` is empty, the same bay or out of range.
func move(from: int, to: int) -> bool:
	if from == to or at(from) == null or to < 0 or to >= slots.size():
		return false
	var a := slots[from]
	var b := slots[to]
	slots[to] = a
	slots[from] = b
	a.slot = to
	if b != null:
		b.slot = from
	_dash_lock()
	if game != null:
		each(&"on_moved")
	moved.emit(from, to)
	return true


## M78a: the filled bays touching bay `i` (i - 1 and i + 1).
func neighbours(i: int) -> Array[int]:
	var out: Array[int] = []
	for j: int in [i - 1, i + 1]:
		if at(j) != null:
			out.append(j)
	return out


## M78a: the combos the card makes now: [[name, first bay, last bay]] (CardCombos.find).
func combos() -> Array:
	return CardCombos.find(ids())


## M78a: true while combo `name` is formed. M89 (snap boosts): a pair works card-wide (both
## slotted, anywhere); a run still needs its bays to touch; a boost tag is on while it snaps.
func has_combo(name: String) -> bool:
	if name in CardCombos.formed(ids()):
		return true
	for f: Array in combos():
		if String(f[0]) == name:
			return true
	return false


## M89: the snapped boosts' total for `stat` (0.0 with none; CardCombos.BOOSTS amounts add up).
func boost(stat: String) -> float:
	var out := 0.0
	for f: Array in combos():
		var row := CardCombos.boost_row(String(f[0]))
		if row.size() > 0 and String(row[2]) == stat:
			out += float(row[3]) + float(link_extra.get(String(row[0]), 0.0))
	return out


## M78a: which gaps hold a link (gap g: between bays g and g + 1).
func links() -> Array[bool]:
	return CardCombos.links(ids())


## Calls a hook on every slotted module. M78a: in slot-in order (`seq`), never slot order, so
## moving chips never changes who draws first.
func each(method: StringName, args: Array = []) -> void:
	for m in in_seq():
		if m.slot >= 0 and not offline.has(m):
			m.callv(method, args)


## M78a: the slotted modules in slot-in order.
func in_seq() -> Array[CardModule]:
	var out: Array[CardModule] = []
	for m in slots:
		if m != null:
			out.append(m)
	out.sort_custom(func(x: CardModule, y: CardModule) -> bool: return x.seq < y.seq)
	return out


# --- M79a: brief module loss ----------------------------------------------------------------------

## Bay `index`'s module goes offline for `seconds` (-1: Tuning.card_offline_s; an overclocked chip
## resists: Tuning.card_offline_oc of it). False when the bay is empty or a module is offline already.
func knock_offline(index: int, seconds := -1.0) -> bool:
	var m := at(index)
	if m == null or not offline.is_empty():
		return false
	var secs := seconds if seconds > 0.0 else Tuning.card_offline_s
	if m.state >= CardModule.OVERCLOCKED:
		secs *= Tuning.card_offline_oc
	offline[m] = secs
	m.on_offline(true)   # M145.2: no tick runs while offline: what only its tick ends, ends here
	_dash_lock()
	return true


func is_offline(index: int) -> bool:
	var m := at(index)
	return m != null and offline.has(m)


## Seconds bay `index` stays offline (0: it is not).
func offline_left(index: int) -> float:
	var m := at(index)
	return float(offline.get(m, 0.0)) if m != null else 0.0


## The module of bay `index` comes back at once. False when it was not offline.
func restore(index: int) -> bool:
	var m := at(index)
	if m == null or not offline.has(m):
		return false
	offline.erase(m)
	m.on_offline(false)   # M145.2
	restored += 1
	_dash_lock()
	return true


## The offline clocks run (the game's physics tick).
func tick_offline(delta: float) -> void:
	for m: CardModule in offline.keys():
		offline[m] = float(offline[m]) - delta
		if float(offline[m]) <= 0.0:
			restore(m.slot)
