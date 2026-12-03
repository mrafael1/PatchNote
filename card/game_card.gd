class_name GameCard
extends RefCounted
## M71b (PLAN 0.16): the Game Card: four free slots, any module in any slot. It slots, ejects
## and swaps modules and hands every hook to the slotted ones, in slot order. An empty card
## does nothing at all. Without a game (a test of the rules alone) no hook runs.

signal slotted(index: int, id: String)
signal ejected(index: int, id: String)

var game: CardGame
var slots: Array[CardModule] = []
var _seq := 0   ## M73: counts installs (the newest dash-replacing module owns the dash key)
var out_state := 0   ## M74: the state of the module the last eject gave up (its chip keeps it)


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
	return at(find(id))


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
	_dash_lock()
	slotted.emit(index, id)
	return true


## Ejects the module in bay `index`: it stops; what it gave stays. Returns its id ("" if empty).
func eject(index: int) -> String:
	var m := at(index)
	if m == null:
		return ""
	slots[index] = null
	out_state = m.state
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
	eject(index)
	var gone := out_state
	var ok := slot_in(id, index, state)
	out_state = gone
	return ok


## M74: bay `index`'s module goes one state up (false: empty or overclocked).
func upgrade(index: int) -> bool:
	var m := at(index)
	return m != null and m.upgrade()


## M74: the bays whose module is below overclocked, in slot order.
func upgradable() -> Array[int]:
	var out: Array[int] = []
	for i in slots.size():
		if slots[i] != null and slots[i].state < CardModule.OVERCLOCKED:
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
		if m != null and m.replaces_dash():
			return true
	return false


## M73: two modules can both take the dash's place (Slow motion, Teleport). The rule: the one
## slotted LAST owns the dash key; the older one sleeps (its widget dims) until the newer one
## is ejected. Null when no slotted module replaces the dash.
func dash_owner() -> CardModule:
	var best: CardModule = null
	for m in slots:
		if m != null and m.replaces_dash() and (best == null or m.seq > best.seq):
			best = m
	return best


func _dash_lock() -> void:
	if game != null and is_instance_valid(game.player):
		game.player.set(&"dash_locked", dash_replaced())


## Pairs of slotted modules that share a tag: [[index a, index b, tag]], a < b, each module in
## at most one pair, in slot order.
func pairs() -> Array:
	var out: Array = []
	var used := {}
	for i in slots.size():
		if slots[i] == null or used.has(i):
			continue
		for j in range(i + 1, slots.size()):
			if slots[j] != null and not used.has(j) and slots[j].tag == slots[i].tag:
				out.append([i, j, slots[i].tag])
				used[i] = true
				used[j] = true
				break
	return out


## True if slotting `id` now would make a pair with a module already in.
func would_pair(id: String, without := -1) -> bool:
	var tag := CardModules.tag_of(id)
	for i in slots.size():
		if i != without and slots[i] != null and slots[i].tag == tag:
			return true
	return false


## The one pair bonus of M71b: TIME x2, Slow motion with Anticipation.
func time_pair() -> bool:
	return has("slow_motion") and has("anticipation")


## Calls a hook on every slotted module, in slot order.
func each(method: StringName, args: Array = []) -> void:
	for m in slots.duplicate():
		if m != null and m.slot >= 0:
			m.callv(method, args)
