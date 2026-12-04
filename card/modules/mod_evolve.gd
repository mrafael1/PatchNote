extends CardModule
## M77 EVOLVE (FORGE): what it touches transforms.
## PROTOTYPE (M77c, owner 2026-12-04: no rank condition; a module never requires another module,
##   so Evolve no longer needs Level-up): the gun IN HAND evolves at once while Evolve is slotted,
##   and so does any gun that comes into the hand after (picked up, switched to, a fused gun): one
##   evolved form per gun, kept. Its drawing turns (KitGuns "@evo": the body in its accent, the
##   accent magenta, a spark on the barrel), its card shows that drawing and it gets its family's
##   bonus (CardGuns.EVO: the shotgun +2 pellets, the pistol +1 shot, the laser a big pierce
##   beam...) and Tuning.card_evo_damage. A "EVOLVED" beat on the player, nothing stops. The
##   holstered gun waits until it is drawn.
## 1.0: also the dash recovers faster (M77c, replacing M77's burning trail): it comes back in
##   Tuning.card_evo_dash_recovery of its time (CardGame.dash_recovery): the classic dash's cooldown,
##   or the recharge of the module that owns the dash key (Slow motion's meter refill, Teleport's
##   charge cooldown, Grapple's hook cooldown).
## OVERCLOCKED (M77d, owner 2026-12-04): Evolve evolves itself (its own evolution: the holstered
##   gun evolves too, at once) and one other slotted overclocked module (one pick_rng draw among
##   them, when Evolve reaches overclocked or, if none is overclocked then, the next time one
##   does). An evolved module wears the EVOLVED tab on its widget and gains its OWN extra
##   (CardModule.set_evolved / on_evolved; each module's header says what): no generic per-tag
##   bonus any more. The module evolved is kept by id: ejected and slotted again, it is evolved
##   again.
## Ejected: nothing more evolves; an evolved gun stays evolved (what a module gave stays), the
## faster dash and every module's evolution stop (what an evolution gave stays: hearts, cards).

var evolved_guns := 0        ## guns evolved (tests)
var evolved_module := ""     ## the other module that evolved ("" none yet)
var _dasher: Dasher


func on_slot() -> void:
	_bind_dash()
	_check_module()
	_check_guns()


func on_eject() -> void:
	_dasher = null
	# M77b: its extra stops with it, so the evolved module's EVOLVED tab goes too (it stayed on the
	# widget; a re-slotted Evolve then evolved a second module and two tabs showed).
	var m := game.card.module(evolved_module) if evolved_module != "" else null
	if m != null:
		m.set_evolved(false)
	set_evolved(false)


func on_state_changed() -> void:
	_check_module()
	_check_guns()


func _bind_dash() -> void:
	if not is_instance_valid(game.player):
		return
	_dasher = Component.find(game.player, Dasher) as Dasher


## True when the dash evolution is live: 1.0 and up (whichever module owns the dash key).
func dash_evolved() -> bool:
	return state >= ONE


func tick(delta: float) -> void:
	_check_module()
	_check_guns()
	# 1.0: the classic dash's cooldown runs down faster (the modules that own the dash read
	# CardGame.dash_recovery themselves). The Dasher counts down by delta itself; this adds the rest.
	if dash_evolved() and game.card.dash_owner() == null:
		if _dasher == null or not is_instance_valid(_dasher):
			_bind_dash()
		if _dasher != null and _dasher._cooldown_left > 0.0:
			var k := maxf(0.05, Tuning.card_evo_dash_recovery)
			_dasher._cooldown_left = maxf(0.0, _dasher._cooldown_left - delta * (1.0 / k - 1.0))


## Prototype and up: the gun in hand evolves now (one evolved form per gun). M77d: evolved
## (overclocked), the holstered gun too.
func _check_guns() -> void:
	if not is_instance_valid(game.player):
		return
	var lo := game.loadout()
	for i in lo.slots.size():
		var w := lo.slots[i]
		if (i == lo.active or evolved()) and not CardGuns.evolved(w) and CardGuns.evolve(w):
			_evolved_gun(lo, i, w)


func _evolved_gun(lo: Loadout, i: int, w: Weapon) -> void:
	evolved_guns += 1
	game.tower.stamp(i)
	game.sound.play(&"rank_gild", 0.0, 1.2)
	if i != lo.active:
		evo_sign()   # M77d: the holstered gun's evolution (its card stamps; no second beat)
		return
	var beat := game.level_beat()
	if beat != null:
		beat.word = "EVOLVED"
		beat.word_ramp = "lime"
		beat.gun = CardGuns.look_of(w)
	game.perch.say("%s EVOLVED: %s" % [w.def.title.to_upper(), CardGuns.evo_words(String(w.def.id))], KitArt.BLOB_HAPPY)


## Overclocked: Evolve evolves itself, and one other slotted overclocked module (one draw), once.
## The module drawn is kept by id: slotted again after an eject, it is evolved again.
func _check_module() -> void:
	if state < OVERCLOCKED:
		return
	if not evolved():
		set_evolved(true)
	if evolved_module != "":
		var again := game.card.module(evolved_module)
		if again != null and not again.evolved():
			again.set_evolved(true)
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
	m.set_evolved(true)
	game.tower.state_flash(m.slot)
	game.sound.play(&"level_sting")
	game.perch.say("%s EVOLVED!" % m.title.to_upper(), KitArt.BLOB_SURPRISED)


## The evolved module's tag ("" none, or it left the card).
func evolved_tag() -> String:
	if evolved_module == "" or game.card.module(evolved_module) == null:
		return ""
	return CardModules.tag_of(evolved_module)


func widget_state() -> Dictionary:
	if not is_instance_valid(game.player):
		return {}
	var lo := game.loadout()
	var w := lo.current()
	# M77c: no rank to wait for: the bar is full (the EVO plate) once the gun in hand evolved.
	var frac := 1.0 if CardGuns.evolved(w) else 0.0
	return {"gun": String(w.def.id) if w != null else "", "evolved": CardGuns.evolved(w), "frac": frac,
		"lamps": [CardGuns.evolved(w), dash_evolved(), evolved_module != ""], "open": state + 1}
