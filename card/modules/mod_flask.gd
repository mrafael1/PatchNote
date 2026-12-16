extends CardModule
## FLASK (TIME, M75): a rechargeable heal. its module key (CardGame.module_key: SPACE alone on the card; the cap on the widget) drinks
## one charge: Tuning.card_flask_heal hearts. Drinking at full health is refused (a small cue:
## the widget shakes, a short "no" sound). A charge comes back every Tuning.card_flask_kills
## kills. Ejected: the charges stay in the chip (they come back with it in this run).
## States: PROTOTYPE Tuning.card_flask_charges charge; 1.0 card_flask_charges_1; OVERCLOCKED
## as 1.0, and a drink also blocks every hit for Tuning.card_flask_shield_s (a ring round the
## player; a blocked hit gives the usual i-frames).
## M77d EVOLVED (Evolve overclocked): Tuning.card_evo_flask_charges more charge (it comes full)
## and every drink heals Tuning.card_evo_flask_heal hearts; a small lime sign on the drink.
## No longer evolved: the extra charge goes if it is unused.
## M129 LAST CALL (with Champion, card-wide): a champion's kill refills a charge (mod_champion.gd);
## a drink while CROWN RUSH runs adds Tuning.card_lastcall_extend_s to it.

var charges := 1
var kills := 0               ## kills toward the next charge
var drinks := 0
var refused := 0
var blocked := 0             ## hits the shield stopped
var pressed := false         ## a test or a tool presses it; play reads the action
var shield_until := -1.0     ## game seconds
var refused_at := -100000    ## msec (the widget's shake)
var _filled := false
var rush_drinks := 0         ## M129 LAST CALL: drinks that lengthened CROWN RUSH


func max_charges() -> int:
	var n := Tuning.card_flask_charges if state == PROTOTYPE else Tuning.card_flask_charges_1
	return n + (Tuning.card_evo_flask_charges if evolved() else 0)


## M77d: the extra charge comes full (once a run: an eject and re-slot does not fill it again); it
## goes (if unused) when the evolution stops.
func on_evolved(on: bool) -> void:
	if on and not game.has_meta(&"card_evo_flask"):
		game.set_meta(&"card_evo_flask", true)
		charges += Tuning.card_evo_flask_charges
	charges = mini(charges, max_charges())


## Hearts a drink heals (M77d: more, evolved).
func heal_of() -> float:
	return Tuning.card_evo_flask_heal if evolved() else Tuning.card_flask_heal


func on_slot() -> void:
	if not _filled:
		_filled = true
		charges = max_charges()   # found full
	charges = mini(charges, max_charges())


## M145.2: the charges and the kills toward the next one stay in the chip (a swap's floor chip,
## the armory's upgrade); the upgrade to 1.0 still brings its new charge full.
func carry() -> Dictionary:
	return {"charges": charges, "kills": kills, "state": base_state}


func restore(d: Dictionary) -> void:
	_filled = true
	charges = int(d.get("charges", charges))
	kills = int(d.get("kills", kills))
	if int(d.get("state", base_state)) < ONE and base_state >= ONE:
		charges += maxi(0, Tuning.card_flask_charges_1 - Tuning.card_flask_charges)
	charges = clampi(charges, 0, max_charges())


func on_state_changed() -> void:
	# The upgrade to 1.0 brings its new charge full.
	var more := Tuning.card_flask_charges_1 - Tuning.card_flask_charges if state == ONE else 0
	charges = mini(charges + maxi(0, more), max_charges())


func on_eject() -> void:
	shield_until = -1.0
	_shield_look(false)


## M89 SAFE ROOM (Flask snapped to Locked room): a room clear counts as a share of a charge's kills.
func on_room_cleared(_room: StageRoom) -> void:
	var b := game.card.boost("flask_clear")
	if b <= 0.0 or charges >= max_charges():
		return
	kills += maxi(1, roundi(Tuning.card_flask_kills * b))
	if kills >= Tuning.card_flask_kills:
		kills = 0
		charges += 1


func on_kill(_enemy: Node, _info: DamageInfo) -> void:
	if charges >= max_charges():
		kills = 0
		return
	kills += 1
	if kills >= Tuning.card_flask_kills:
		kills = 0
		charges += 1


func tick(_delta: float) -> void:
	var want := pressed or game.module_key_pressed(id)
	pressed = false
	if want:
		drink()
	if shield_until >= 0.0 and RunState.game_time >= shield_until:
		shield_until = -1.0
		_shield_look(false)


func shielded() -> bool:
	return shield_until >= 0.0 and RunState.game_time < shield_until


## One drink. False (and a small cue) at full health or with no charge.
func drink() -> bool:
	if not is_instance_valid(game.player):
		return false
	var h := Component.find(game.player, Health) as Health
	if h == null or charges <= 0 or h.hp() >= h.max_hp() - 0.001:
		refused += 1
		refused_at = Time.get_ticks_msec()
		return false
	charges -= 1
	drinks += 1
	h.heal(heal_of())
	game.flask_fx()
	if evolved():
		evo_sign()
	if state >= OVERCLOCKED:
		shield_until = RunState.game_time + Tuning.card_flask_shield_s
		_shield_look(true)
	if game.card.has_combo(CardCombos.LAST_CALL) and game.crown_left() > 0.0:
		game.crown_until += Tuning.card_lastcall_extend_s
		rush_drinks += 1
		game.combo_fired(CardCombos.LAST_CALL, id)
	return true


func guard_hit(_info: DamageInfo) -> bool:
	if not shielded():
		return false
	blocked += 1
	var h := Component.find(game.player, Health) as Health
	if h != null:
		h.grant_invulnerability(maxf(h.invuln_time, 0.3))
	return true


func _shield_look(on: bool) -> void:
	var kit := game.player.get_node_or_null(^"Kit") as KitActor if is_instance_valid(game.player) else null
	if kit != null:
		kit.shield = on


func widget_state() -> Dictionary:
	var left := shield_until - RunState.game_time if shielded() else 0.0
	return {"charges": charges, "max": max_charges(), "kills": float(kills) / maxf(1.0, Tuning.card_flask_kills),
		"no": Time.get_ticks_msec() - refused_at < 400, "shield": left / maxf(Tuning.card_flask_shield_s, 0.01)}
