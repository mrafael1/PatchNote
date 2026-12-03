extends CardModule
## LEVEL-UP (FORGE): enemies drop gems, gems fill the XP bar (the Auto path's Gems and
## LevelMeter), each level is a choice on the tower's weapon cards: a rank for a held weapon,
## or the tile (+1 heart, then +damage). No draw.
## Ejected: no more gems or levels; the ranks, hearts and damage it gave stay.

const Gems := preload("res://paths/auto/gems.gd")
const LevelMeter := preload("res://paths/auto/level_meter.gd")

var meter: RefCounted
var waiting := 0            ## level-ups not picked yet
var picks := 0
var flash_at := -100000     ## msec: a level was answered (the bar's flourish)
var _gems: Node


func on_slot() -> void:
	meter = LevelMeter.new()
	meter.def = PathDB.get_def(&"auto")
	meter.on_level = func() -> void: waiting += 1
	_gems = Gems.new()
	_gems.name = "CardGems"
	_gems.gem_taken.connect(_on_gem)
	game.add_child(_gems)


func on_eject() -> void:
	if is_instance_valid(_gems):
		_gems.queue_free()
	_gems = null
	meter = null
	waiting = 0


func _on_gem(value: int) -> void:
	if meter != null:
		meter.add(value)


func tick(_delta: float) -> void:
	if waiting > 0 and game.can_pick():
		open()


## M71c.1 (owner 2026-12-03): the level's options for the hand as it is now, no draw: a rank-up
## for each held weapon under the cap (a maxed one is not offered: its card is gold), and
## always the tile: +1 heart, or +damage once the hearts reach Tuning.card_hearts_cap.
func deal() -> Array[Dictionary]:
	var lo := game.loadout()
	var opts: Array[Dictionary] = []
	for i in lo.slots.size():
		var w := lo.slots[i]
		if lo.rank_cap <= 0 or w.rank < lo.rank_cap:
			opts.append({"kind": "upgrade", "slot": i, "id": w.def.id, "rank": w.rank + 1, "from": w.rank})
	var h := Component.find(game.player, Health) as Health
	var capped := h != null and h.base_max_hp >= float(Tuning.card_hearts_cap)
	opts.append({"kind": String(PickOffer.BOOST) if capped else String(PickOffer.HP)})
	return opts


func open() -> bool:
	if waiting <= 0 or not game.can_pick():
		return false
	waiting -= 1
	picks += 1
	game.open_level("LEVEL %d" % meter.level, deal(), take)
	return true


func take(c: Dictionary) -> void:
	var lo := game.loadout()
	flash_at = Time.get_ticks_msec()
	match String(c.get("kind", "")):
		"upgrade":
			lo.upgrade(StringName(c["id"]))
		String(PickOffer.BOOST):
			lo.add_boost()
		_:
			game.gain_heart()


func widget_state() -> Dictionary:
	return {"xp": meter.progress() if meter != null else 0.0, "lv": meter.level if meter != null else 1, "pips": waiting,
		"flash": Time.get_ticks_msec() - flash_at < 300}
