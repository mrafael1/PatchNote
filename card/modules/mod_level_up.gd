extends CardModule
## LEVEL-UP (FORGE): enemies drop gems, gems fill the XP bar, each level is a pick of up to
## three (the Auto path's: Gems drops, LevelMeter counts on its thresholds, PickOffer.draw
## deals from the weapons in hand: a rank-up each, then +1 heart or +damage when they are
## topped out), drawn from RunState.pick_rng.
## Ejected: no more gems or levels; the ranks, hearts and damage it gave stay.

const Gems := preload("res://paths/auto/gems.gd")
const LevelMeter := preload("res://paths/auto/level_meter.gd")

var meter: RefCounted
var waiting := 0            ## level-ups not picked yet
var picks := 0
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


## The level's cards for the hand as it is now (PickOffer's dictionaries).
func deal() -> Array[Dictionary]:
	var lo := game.loadout()
	var pool: Array[StringName] = []
	for w in lo.slots:
		pool.append(w.def.id)
	return PickOffer.draw(lo, PathDB.get_def(&"auto"), pool, &"", RunState.pick_rng, Taste.new()).cards


func open() -> bool:
	if waiting <= 0 or not game.can_pick():
		return false
	var cards := deal()
	if cards.is_empty() or (cards.size() == 1 and StringName(cards[0].get("kind", &"")) == PickOffer.HP):
		cards = [{"id": PickOffer.HP, "rank": 0, "kind": PickOffer.HP}, {"id": PickOffer.BOOST, "rank": 0, "kind": PickOffer.BOOST}]
	waiting -= 1
	picks += 1
	game.open_pick("LEVEL %d" % meter.level, cards, take)
	return true


func take(c: Dictionary) -> void:
	var lo := game.loadout()
	match StringName(c.get("kind", &"")):
		&"upgrade":
			lo.upgrade(StringName(c["id"]))
		PickOffer.BOOST:
			lo.add_boost()
		_:
			game.gain_heart()


func widget_state() -> Dictionary:
	return {"xp": meter.progress() if meter != null else 0.0, "lv": meter.level if meter != null else 1, "pips": waiting}
