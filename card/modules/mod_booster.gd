extends CardModule
## BOOSTER (LOOT): kills fill a gauge; a full gauge drops a pack on the stack; F opens one.
## The pack is the Arcade path's (PackMeter counts, BoosterPack.draw deals: a held weapon's
## rank-up first, then a new weapon or another rank-up), drawn from RunState.pack_rng.
## Ejected: the gauge and the waiting packs go; the ranks and weapons it gave stay.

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


## The pack's cards for the hand as it is now (BoosterPack's dictionaries).
func deal() -> Array[Dictionary]:
	var offer := BoosterPack.draw(game.loadout(), PathDB.get_def(&"arsenal"), POOL, {}, RunState.pack_rng, Taste.new())
	return offer.cards


## Opens the top pack: a pick of its cards. False with no pack or while another panel is up.
func open() -> bool:
	if packs <= 0 or not game.can_pick():
		return false
	var cards := deal()
	if cards.is_empty():
		cards = [{"id": PickOffer.HP, "rank": 0, "kind": PickOffer.HP}]
	packs -= 1
	opened += 1
	game.open_pick("PACK", cards, take)
	return true


## A pack's card taken: a held weapon ranks up; a new one joins the hand, or takes the place of
## the weapon that is not in hand.
func take(c: Dictionary) -> void:
	var lo := game.loadout()
	var wid := StringName(c.get("id", &""))
	match StringName(c.get("kind", &"")):
		&"upgrade":
			lo.set_weapon(wid, int(c["rank"]))
		&"new":
			if lo.hand_full():
				lo.replace_slot(1 - lo.active if lo.slots.size() > 1 else 0, wid, int(c["rank"]))
			else:
				lo.give(wid, int(c["rank"]))
		_:
			game.gain_heart()


func widget_state() -> Dictionary:
	return {"packs": packs, "fill": meter.progress() if meter != null else 0.0}
