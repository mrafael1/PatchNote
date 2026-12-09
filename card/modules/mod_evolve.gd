extends CardModule
## M77 EVOLVE (FORGE): what it touches transforms.
## M82 (v17 HUD polish, default taken with the owner away; revert this commit to undo): the two
##   lower states SWAPPED so the widget's D G M row opens left to right: PROTOTYPE now gives the
##   faster dash and 1.0 evolves the gun. OVERCLOCKED unchanged.
## 1.0 (was PROTOTYPE; M77c, owner 2026-12-04: no rank condition; a module never requires another module,
##   so Evolve no longer needs Level-up): the gun IN HAND evolves at once while Evolve is slotted,
##   and so does any gun that comes into the hand after (picked up, switched to, a fused gun): one
##   evolved form per gun, kept. Its drawing turns (KitGuns "@evo": the body in its accent, the
##   accent magenta, a spark on the barrel), its card shows that drawing and it gets its family's
##   bonus (CardGuns.EVO: the shotgun +2 pellets, the pistol +1 shot, the laser a big pierce
##   beam...) and Tuning.card_evo_damage. A "EVOLVED" beat on the player, nothing stops. The
##   holstered gun waits until it is drawn.
## PROTOTYPE and up (was 1.0; M82): the dash recovers faster (M77c, replacing M77's burning trail): it comes back in
##   Tuning.card_evo_dash_recovery of its time (CardGame.dash_recovery): the classic dash's cooldown,
##   or the recharge of the module that owns the dash key (Slow motion's meter refill, Teleport's
##   charge cooldown, Grapple's hook cooldown).
## OVERCLOCKED (M77d, owner 2026-12-04): Evolve evolves itself (its own evolution: the holstered
##   gun evolves too, at once). M78a (v16, owner 2026-12-04): and the chip RIGHT BELOW it (bay
##   slot + 1) when that chip is overclocked too: no draw (the M77d pick_rng draw is gone), Evolve in
##   bay 4 has no target. The target follows a swap silently: the old one loses its evolution, the
##   new one gains it. The beat (the bay's state flash, level_sting, "X EVOLVED!") plays only the
##   first time each id evolves in a run (CardGame.evo_beats); the one-shot gifts are kept per id
##   per run by the modules themselves (Flask's charge), so swapping back and forth farms nothing.
##   The target wears the lime corner fold, and Tower draws Evolve's conduit across the gap (the
##   EVOLVED word tab is gone). An evolved module gains its OWN extra (CardModule.set_evolved /
##   on_evolved; each module's header says what).
##   M99 (owner 2026-12-08, FEEDBACK 11) and M99.1 (owner 2026-12-09, "not permanently, just while
##   it's connected"): a chip right below it that is NOT overclocked is LIFTED one state instead
##   (prototype -> 1.0, 1.0 -> overclocked; CardModule.set_lift) for as long as it sits there; the
##   lift drops when it leaves (a move, an eject of either). Its own state (base_state, what the
##   armory upgrades) is untouched. The conduit and the widget's module icon show it as for an
##   evolution. A lifted chip is not evolved: one gift at a time (an overclocked chip of its own
##   gets the evolution).
## Ejected: nothing more evolves; an evolved gun stays evolved (what a module gave stays), the
## faster dash and every module's evolution stop (what an evolution gave stays: hearts, cards).

var evolved_guns := 0        ## guns evolved (tests)
var evolved_module := ""     ## the chip below it that it evolves now ("" none)
var tiered := 0              ## M99: lifts given (tests)
var _dasher: Dasher


func on_slot() -> void:
	_bind_dash()
	_check_module()
	_check_guns()


func on_eject() -> void:
	_dasher = null
	# M77b: its extra stops with it, so the evolved module's mark goes too (M78a: the lime fold).
	var m := game.card.module(evolved_module) if evolved_module != "" else null
	if m != null:
		m.set_evolved(false)
		m.set_lift(0)
	evolved_module = ""
	set_evolved(false)


func on_state_changed() -> void:
	_check_module()
	_check_guns()


func _bind_dash() -> void:
	if not is_instance_valid(game.player):
		return
	_dasher = Component.find(game.player, Dasher) as Dasher


## True when the dash evolution is live: every state (M82: was 1.0 and up), whichever module owns
## the dash key.
func dash_evolved() -> bool:
	return state >= PROTOTYPE


func tick(delta: float) -> void:
	_check_module()
	_check_guns()
	# Every state (M82): the classic dash's cooldown runs down faster (the modules that own the dash read
	# CardGame.dash_recovery themselves). The Dasher counts down by delta itself; this adds the rest.
	if dash_evolved() and game.card.dash_owner() == null:
		if _dasher == null or not is_instance_valid(_dasher):
			_bind_dash()
		if _dasher != null and _dasher._cooldown_left > 0.0:
			var k := maxf(0.05, Tuning.card_evo_dash_recovery)
			_dasher._cooldown_left = maxf(0.0, _dasher._cooldown_left - delta * (1.0 / k - 1.0))


## 1.0 and up (M82: was prototype and up): the gun in hand evolves now (one evolved form per gun).
## M77d: evolved (overclocked), the holstered gun too.
func _check_guns() -> void:
	if state < ONE or not is_instance_valid(game.player):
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


## M78a: the chip it evolves now: the one right below it (null: none). M99.1: any state (one not
## overclocked of its own is lifted instead).
func target() -> CardModule:
	if state < OVERCLOCKED or slot < 0 or game == null:
		return null
	return game.card.at(slot + 1)


## Overclocked: Evolve evolves itself and the chip right below it (M78a: by position, no draw):
## evolves it when it is overclocked of its own, else lifts it one state (M99.1). The target
## follows the layout: a chip that left the bay below loses both.
func _check_module() -> void:
	if state < OVERCLOCKED:
		return
	if not evolved():
		set_evolved(true)
	var m := target()
	var now := m.id if m != null else ""
	if evolved_module != "" and evolved_module != now:
		var old := game.card.module(evolved_module)
		if old != null:
			old.set_evolved(false)
			old.set_lift(0)
	evolved_module = now
	if m == null:
		return
	if not m.maxed():
		if m.evolved():
			m.set_evolved(false)
		if m.set_lift(1):
			_lifted(m)
		return
	m.set_lift(0)
	if m.evolved():
		return
	m.set_evolved(true)
	if game.evo_beats.has(m.id):
		return   # it evolved before this run: the target follows silently
	game.evo_beats[m.id] = true
	game.tower.state_flash(m.slot)
	game.tower.evo_flash()
	game.sound.play(&"level_sting")
	game.perch.say("%s EVOLVED!" % m.title.to_upper(), KitArt.BLOB_SURPRISED)


## M99.1: chip `m` was just lifted: its bay flashes and the conduit with it; the mascot says it
## the first time a run for each id (CardGame.evo_tiers).
func _lifted(m: CardModule) -> void:
	tiered += 1
	game.tower.state_flash(m.slot)
	game.tower.evo_flash()
	game.sound.play(&"level_sting")
	if game.evo_tiers.has(m.id):
		return
	game.evo_tiers[m.id] = true
	game.perch.say("EVOLVE LIFTS %s TO %s." % [m.title.to_upper(), STATE_NAMES[m.state]], KitArt.BLOB_HAPPY)


func on_moved() -> void:
	_check_module()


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
	# M82 (v17): the widget's row reads D G M (the dash, the gun, a module); `reach` the cells this
	# state reaches.
	return {"gun": String(w.def.id) if w != null else "", "evolved": CardGuns.evolved(w), "frac": frac,
		"lamps": [dash_evolved(), CardGuns.evolved(w), evolved_module != ""],
		"reach": [true, state >= ONE, state >= OVERCLOCKED], "hot": state >= OVERCLOCKED,
		# M90: the screen shows what this state evolves (dash / gun / the module below).
		"level": state, "mod": evolved_module, "mod_tag": evolved_tag()}
