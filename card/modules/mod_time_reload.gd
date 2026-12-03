extends CardModule
## TIME-RELOAD (CONTROL): the reload gets its timing window. Every weapon of the card run has a
## magazine and reloads already (CardGame, M71b.1); with this module, R again while it reloads
## counts: inside the gold window is a perfect reload (full at once, the next shots are hot),
## outside it jams (Survival's HotReload).
## Ejected: the window and any hot rounds left go; plain reloads stay.
## M74 states: PROTOTYPE a perfect reload makes the first Tuning.card_hot_rounds rounds hot; 1.0
## the whole magazine; OVERCLOCKED (M74f) the whole magazine as BIG rounds: each hot round is
## Tuning.card_big_round_scale bigger (its sprite and its hit box) and hits
## Tuning.card_big_round_damage harder (CardGame._on_shot reads big_rounds()). The M74 shock
## wave is gone.
## M74f: with Infinite ammo slotted too (CardGame.endless: nothing reloads) the ring over the
## player turns once in Tuning.card_combo_cycle_s, and each time it completes a turn the gun in
## hand gets a perfect reload's hot rounds by itself (as many as the state gives) with a small
## tick over the player. No R press: R does nothing.

var perfect := 0
var ring_t := 0.0            ## the combo ring's turn, game seconds
var combo_hits := 0          ## turns the ring completed (each one a perfect reload)
var _hit_until := -1.0


func on_slot() -> void:
	game.loadout().hot_reload = true
	perfect = game.loadout().perfect_reloads


func on_eject() -> void:
	var lo := game.loadout()
	lo.hot_reload = false
	for w in lo.slots:
		w.reload_try = &""
		w.hot_left = 0


## True while the ring turns by itself (Infinite ammo is slotted too).
func combo() -> bool:
	return game.endless


## Hot rounds a perfect reload (or a combo turn) gives weapon `w` at this state.
func hot_rounds(w: Weapon) -> int:
	if state == PROTOTYPE or w == null:
		return Tuning.card_hot_rounds
	return maxi(Tuning.card_hot_rounds, w.magazine())


## M74f: overclocked hot rounds are big ones.
func big_rounds() -> bool:
	return state >= OVERCLOCKED


## Where the combo ring is in its turn (0..1).
func ring_pos() -> float:
	return clampf(ring_t / maxf(Tuning.card_combo_cycle_s, 0.01), 0.0, 1.0)


func tick(delta: float) -> void:
	var lo := game.loadout()
	if combo():
		var cycle := maxf(Tuning.card_combo_cycle_s, 0.01)
		ring_t += delta
		while ring_t >= cycle:
			ring_t -= cycle
			turned()
	else:
		ring_t = 0.0
	if lo.perfect_reloads > perfect:
		perfect = lo.perfect_reloads
		_landed(lo.current())


## The combo ring completed a turn: the gun in hand gets a perfect reload's hot rounds, and a
## small tick over the player (not under reduce_flashing).
func turned() -> void:
	combo_hits += 1
	_landed(game.loadout().current())
	game.combo_tick()


## A perfect reload landed on `w`: its hot rounds.
func _landed(w: Weapon) -> void:
	_hit_until = RunState.real_time() + 0.5
	if w != null:
		w.hot_left = hot_rounds(w)


func widget_state() -> Dictionary:
	var w := game.loadout().current()
	if w == null:
		return {}
	if combo():
		return {"ammo": w.magazine(), "max": w.magazine(), "on": true, "pos": ring_pos(), "from": Tuning.card_combo_cue_from,
			"to": 1.0, "hit": RunState.real_time() < _hit_until, "hot": w.hot_left}
	var total := float(maxi(1, HotReload.ticks(maxf(w.reload_total, 0.01))))
	return {"ammo": w.mag_left, "max": w.magazine(), "on": w.reloading(), "pos": clampf(w.reload_ticks / total, 0.0, 1.0),
		"from": clampf(HotReload.gold_from() / total, 0.0, 1.0), "to": clampf(HotReload.gold_to() / total, 0.0, 1.0),
		"hit": RunState.real_time() < _hit_until, "hot": w.hot_left}
