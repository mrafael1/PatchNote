extends CardModule
## M77 EVOLVE (FORGE): what reaches its top transforms.
## PROTOTYPE: a held gun at the rank cap (Level-up's state; without Level-up no gun ranks past
##   1, so in practice it needs Level-up) evolves at once, by itself: its drawing turns (KitGuns "@evo": the body in its
##   accent, the accent magenta, a spark on the barrel), its card shows that drawing and it gets its
##   family's bonus (CardGuns.EVO: the shotgun +2 pellets, the pistol +1 shot, the laser a big
##   pierce beam...) and Tuning.card_evo_damage. A "EVOLVED" beat on the player, nothing stops.
## 1.0: also the dash evolves: the classic dash leaves a burning trail (each enemy within
##   Tuning.card_evo_trail_r of the player during the dash takes Tuning.card_evo_trail_damage,
##   once a dash) and the player stays untouchable Tuning.card_evo_iframes after it. A module
##   that owns the dash key (Slow motion, Teleport, Grapple) keeps its move as it is: the dash
##   evolution waits for the classic dash to be back (default, PLAN "Still open").
## OVERCLOCKED: also one slotted overclocked module evolves (one pick_rng draw among them, when
##   Evolve reaches overclocked or, if none is overclocked then, the next time one does). Its
##   widget wears an EVOLVED tab and it gives one more thing, by its tag (the generic rule):
##   LOOT each kill drops Tuning.card_evo_loot_bits more bits; RISK, MAP and CHAOS each room
##   cleared drops Tuning.card_evo_chaos_bits bits; FORGE +1 max heart (once); CONTROL the lent
##   reload takes Tuning.card_evo_control_reload of its time; TIME and MOVE a hit leaves
##   Tuning.card_evo_time_iframes more seconds of invulnerability.
## Ejected: nothing more evolves; an evolved gun stays evolved (what a module gave stays), the
## dash trail and the evolved module's extra stop (a max heart given stays).

var evolved_guns := 0        ## guns evolved (tests)
var evolved_module := ""     ## the module that evolved ("" none yet)
var trail_hits := 0          ## enemies the dash's trail struck (tests)
var _trail_left := 0.0
var _struck: Array[Node] = []
var _dasher: Dasher
var _heart_given := false


func on_slot() -> void:
	_bind_dash()
	_check_guns()
	_check_module()


func on_eject() -> void:
	if is_instance_valid(_dasher) and _dasher.dashed.is_connected(_on_dashed):
		_dasher.dashed.disconnect(_on_dashed)
	_dasher = null
	_trail_left = 0.0
	_apply_reload(false)
	# M77b: its extra stops with it, so the evolved module's EVOLVED tab goes too (it stayed on the
	# widget; a re-slotted Evolve then evolved a second module and two tabs showed).
	var m := game.card.module(evolved_module) if evolved_module != "" else null
	if m != null and m.has_meta(&"card_evolved"):
		m.remove_meta(&"card_evolved")


func on_state_changed() -> void:
	_check_guns()
	_check_module()


func _bind_dash() -> void:
	if not is_instance_valid(game.player):
		return
	_dasher = Component.find(game.player, Dasher) as Dasher
	if _dasher != null and not _dasher.dashed.is_connected(_on_dashed):
		_dasher.dashed.connect(_on_dashed)


## True when the dash evolution is live: 1.0 and up, and the classic dash is the player's move.
func dash_evolved() -> bool:
	return state >= ONE and game.card.dash_owner() == null


func _on_dashed() -> void:
	if not dash_evolved():
		return
	_trail_left = Tuning.dash_time
	_struck.clear()
	var h := Component.find(game.player, Health) as Health
	if h != null:
		h.grant_invulnerability(Tuning.dash_time + Tuning.card_evo_iframes)


func tick(delta: float) -> void:
	_check_guns()
	_check_module()
	_apply_reload(true)
	if _trail_left > 0.0 and is_instance_valid(game.player):
		_trail_left -= delta
		var at := game.player.global_position
		for e in game.get_tree().get_nodes_in_group(&"enemy"):
			var n := e as Node2D
			if n == null or n in _struck or n.is_queued_for_deletion() or n.global_position.distance_to(at) > Tuning.card_evo_trail_r + 15.0:
				continue
			var h := Component.find(n, Health) as Health
			if h == null or h.dead:
				continue
			_struck.append(n)
			trail_hits += 1
			h.take(DamageInfo.make(Tuning.card_evo_trail_damage, &"projectile", &"player", n.global_position, &"module:evolve"))
		if not SaveGame.reduce_flashing() and Engine.get_physics_frames() % 3 == 0:
			KitFx.play(game.world, "fx_spark", at + Vector2(0, 10), 20.0)


## Prototype and up: a held gun at the rank cap evolves now.
func _check_guns() -> void:
	if not is_instance_valid(game.player):
		return
	var lo := game.loadout()
	if lo.rank_cap <= 0:
		return
	for i in lo.slots.size():
		var w := lo.slots[i]
		if w.rank >= lo.rank_cap and not CardGuns.evolved(w) and CardGuns.evolve(w):
			evolved_guns += 1
			game.tower.stamp(i)
			game.sound.play(&"rank_gild", 0.0, 1.2)
			var beat := game.level_beat()
			if beat != null:
				beat.word = "EVOLVED"
				beat.word_ramp = "lime"
				beat.gun = CardGuns.look_of(w)
			game.perch.say("%s EVOLVED: %s" % [w.def.title.to_upper(), CardGuns.evo_words(String(w.def.id))], KitArt.BLOB_HAPPY)


## Overclocked: one slotted overclocked module evolves (one draw), once.
func _check_module() -> void:
	if state < OVERCLOCKED or evolved_module != "":
		return
	var cands: Array[String] = []
	for i in game.card.size():
		var m := game.card.at(i)
		if m != null and m != self and m.state >= OVERCLOCKED:
			cands.append(m.id)
	if cands.is_empty():
		return
	cands.sort()
	var pick := cands[RunState.pick_rng.randi_range(0, cands.size() - 1)]
	var m := game.card.module(pick)
	evolved_module = pick
	m.set_meta(&"card_evolved", true)
	# M77b: the FORGE heart is once a run (kept on the game: an eject and re-slot gave another).
	if m.tag == "FORGE" and not _heart_given and not game.has_meta(&"card_evo_heart"):
		_heart_given = true
		game.set_meta(&"card_evo_heart", true)
		game.gain_heart()
	game.tower.state_flash(m.slot)
	game.sound.play(&"level_sting")
	game.perch.say("%s EVOLVED!" % m.title.to_upper(), KitArt.BLOB_SURPRISED)


## The evolved module's tag ("" none, or it left the card).
func evolved_tag() -> String:
	if evolved_module == "" or game.card.module(evolved_module) == null:
		return ""
	return CardModules.tag_of(evolved_module)


func _apply_reload(on: bool) -> void:
	game.evo_reload = Tuning.card_evo_control_reload if on and evolved_tag() == "CONTROL" else 1.0


func on_kill(enemy: Node, _info: DamageInfo) -> void:
	if evolved_tag() == "LOOT" and enemy is Node2D:
		game.drop_bits((enemy as Node2D).global_position, Tuning.card_evo_loot_bits)


func on_room_cleared(_room: StageRoom) -> void:
	if evolved_tag() in ["RISK", "MAP", "CHAOS"] and is_instance_valid(game.player):
		game.drop_bits(game.player.global_position, Tuning.card_evo_chaos_bits, 40.0)


## TIME and MOVE: a hit leaves more invulnerability (after the hit's own; never blocks it).
func guard_hit(_info: DamageInfo) -> bool:
	if evolved_tag() in ["TIME", "MOVE"] and is_instance_valid(game.player):
		var h := Component.find(game.player, Health) as Health
		if h != null:
			h.grant_invulnerability.call_deferred(maxf(h.invuln_time, 0.0) + Tuning.card_evo_time_iframes)
	return false


func widget_state() -> Dictionary:
	if not is_instance_valid(game.player):
		return {}
	var lo := game.loadout()
	var w := lo.current()
	var frac := 0.0
	if w != null and lo.rank_cap > 0:
		frac = float(w.rank) / float(lo.rank_cap) if game.card.module("level_up") != null else 0.0
	return {"gun": String(w.def.id) if w != null else "", "evolved": CardGuns.evolved(w), "frac": frac,
		"lamps": [CardGuns.evolved(w), dash_evolved(), evolved_module != ""], "open": state + 1}
