extends NetworkFoe
## M111a a BOTNET's BOT (`bot`; the owner's review 2026-12-10: the stage's hunter): a small orange
## ball with an antenna, Tuning.network_bot_hp HP. It rushes the player (the walker's own walk and
## contact, at network_bot_speed) but never further than Tuning.network_botnet_leash from its
## master: at the end of its beam it turns back. It drops nothing and counts in no tally; it dies
## with its master (NetworkBotnet). No draws beyond the walker's own spawn draw.

var master: Node2D = null            ## the BOTNET that holds it (a spawn param)
var leash := -1.0                    ## M111b: how far from its master it hunts (a spawn param; under 0: Tuning.network_botnet_leash)
var age := 0.0                       ## seconds alive (its beam hurts once it is armed)


func _init() -> void:
	super()
	heap_kind = "bot"
	card_look = "bot"
	card_no_bits = true
	card_plain = true


func _before_tick(delta: float) -> bool:
	age += delta
	return false


func _attack_step(_delta: float, _to_player: Vector2, _distance: float) -> bool:
	if not is_instance_valid(master) or master.is_queued_for_deletion():
		return false
	var off := global_position - master.global_position
	if off.length() <= (leash if leash > 0.0 else Tuning.network_botnet_leash):
		return false   # the walker's rush at the player, and its contact
	mover.speed = Tuning.network_bot_speed
	mover.wish = -off.normalized()
	visual.rim = 0.0
	return true
