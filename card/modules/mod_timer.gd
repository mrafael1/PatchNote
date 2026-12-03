extends CardModule
## TIMER (RISK): each fight room has a par time (Tuning.card_timer_base seconds plus
## card_timer_per_enemy per enemy standing when the fight starts), shown on the widget and
## small in the room. The room cleared under par pays Tuning.card_timer_bits bits; over par
## nothing happens. The clock counts game time (it runs slower in slow motion). Once a room.
## Ejected: no clock; the bits stay.

var par := 0.0
var left := 0.0
var running := false
var state := ""              ## "", "run", "won", "lost" for the room shown now
var beaten := 0
var passed := 0
var _arm := false
var _tag: Node2D


func _memo() -> Dictionary:
	if not game.memo.has(id):
		game.memo[id] = {}
	return game.memo[id]


func on_slot() -> void:
	_tag = ParTag.new()
	_tag.name = "ParTag"
	(_tag as ParTag).module = self
	game.ui_add(_tag, Vector2(165, 4))


func on_eject() -> void:
	if is_instance_valid(_tag):
		_tag.queue_free()
	_tag = null
	running = false


func on_room_entered(room: StageRoom) -> void:
	running = false
	state = ""
	_arm = not room.cleared and room.kind != StageRoom.BOSS and not _memo().has(room.index)


func tick(delta: float) -> void:
	if _arm and game.enemies_left() > 0:
		# The fight starts: the par is set on what stands in the room (Swarm's too).
		_arm = false
		par = Tuning.card_timer_base + Tuning.card_timer_per_enemy * game.enemies_left()
		left = par
		running = true
		state = "run"
	elif running:
		var before := left
		left = maxf(0.0, left - delta)
		if left <= 0.0 and before > 0.0:
			passed += 1
			state = "lost"
			running = false


func on_room_cleared(room: StageRoom) -> void:
	if not running:
		return
	running = false
	state = "won"
	beaten += 1
	_memo()[room.index] = true
	game.drop_bits(game.player.global_position, Tuning.card_timer_bits)


## "m:ss" left.
func text() -> String:
	var s := ceili(left - 0.001)
	return "%d:%02d" % [mini(9, s / 60), s % 60]


func low() -> bool:
	return running and left <= Tuning.card_timer_low


func widget_state() -> Dictionary:
	return {"txt": text() if state != "" else "0:00", "low": low(), "on": running, "won": state == "won",
		"ticks": ceili(11.0 * left / par) if par > 0.0 and state in ["run", "won"] else 0}
