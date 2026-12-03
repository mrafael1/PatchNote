extends CardModule
## BOOSTER (LOOT): kills fill a gauge; a full gauge drops a pack on the stack; F opens one.
## The gauge is the Arcade path's (PackMeter counts). M71c.1: a pack deals new weapons only.
## Ejected: the gauge and the waiting packs go; the weapons it gave stay.

const PackMeter := preload("res://paths/arsenal/pack_meter.gd")
## The aimed weapons a pack may deal.
const POOL: Array[StringName] = [&"pistol", &"shotgun", &"revolver", &"launcher", &"laser"]

var meter: RefCounted
var packs := 0
var opened := 0
var _def: PathDef


func on_slot() -> void:
	_def = PathDef.new()
	_def.pack_every = Tuning.card_pack_every
	meter = PackMeter.new()
	meter.def = _def
	meter.on_card = _dealt


func on_eject() -> void:
	meter = null
	packs = 0


func _dealt() -> void:
	packs = mini(packs + 1, Tuning.card_pack_stack)


func on_kill(_enemy: Node, _info: DamageInfo) -> void:
	if meter != null:
		meter.add(1)


func on_action(action: StringName) -> void:
	if action == &"open_pack":
		open()


## M71c.1 (owner 2026-12-03): a pack holds NEW WEAPONS ONLY: up to 3 different weapons of the
## pool that the hand does not hold, never a rank-up (ranks come from Level-up, the terminal
## and Gold's seven). Ids sorted as Strings, then shuffled on RunState.pick_rng.
func deal() -> Array[Dictionary]:
	var lo := game.loadout()
	var ids: Array[String] = []
	for id in POOL:
		if lo.held(id) == null:
			ids.append(String(id))
	ids.sort()
	for i in range(ids.size() - 1, 0, -1):
		var j := RunState.pick_rng.randi_range(0, i)
		var tmp := ids[i]
		ids[i] = ids[j]
		ids[j] = tmp
	var cards: Array[Dictionary] = []
	# M71c.2 (owner): a pack's weapons are of the stage's level (stage 1: rank 1, stage 2: rank 2...).
	var rank := lo.cap(game.stage_no)
	for i in mini(ids.size(), 3):
		cards.append({"id": StringName(ids[i]), "rank": rank, "from": 0, "kind": &"new"})
	return cards


## Opens the top pack: its opening, then a pick of its cards. False with no pack or while
## another panel is up.
func open() -> bool:
	if packs <= 0 or not game.can_pick():
		return false
	var cards := deal()
	if cards.is_empty():
		return false
	packs -= 1
	opened += 1
	game.open_pick("PACK", cards, take)
	return true


## A pack's card taken, at the card's rank (the stage's number; M71c.2: no longer the rank of
## the weapon it replaces). With both slots full the player chose the slot ("slot").
func take(c: Dictionary) -> void:
	var lo := game.loadout()
	var wid := StringName(c.get("id", &""))
	var slot := int(c.get("slot", -1))
	var rank := int(c.get("rank", 1))
	if slot >= 0 and slot < lo.slots.size():
		lo.replace_slot(slot, wid, rank)
	elif not lo.hand_full():
		lo.give(wid, rank)


func widget_state() -> Dictionary:
	return {"packs": packs, "fill": meter.progress() if meter != null else 0.0}
