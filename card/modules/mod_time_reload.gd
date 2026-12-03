extends CardModule
## TIME-RELOAD (CONTROL): the reload gets its timing window. Every weapon of the card run has a
## magazine and reloads already (CardGame, M71b.1); with this module, R again while it reloads
## counts: inside the gold window is a perfect reload (full at once, the next shots are hot),
## outside it jams (Survival's HotReload).
## Ejected: the window and any hot rounds left go; plain reloads stay.
## M74 states: PROTOTYPE a perfect reload makes the first Tuning.card_hot_rounds rounds hot; 1.0
## the whole magazine; OVERCLOCKED also a small shock wave round the player (enemies only).
## With Infinite ammo slotted (CardGame.endless: nothing reloads) R becomes a timing ring that
## turns once in Tuning.card_combo_cycle_s: a press inside its gold window makes the next
## rounds hot (as many as the state gives: 2, a magazine's worth, the same plus the wave); a
## press outside it just starts the turn again.

var perfect := 0
var waves := 0               ## shock waves (overclocked)
var ring_t := 0.0            ## the combo ring's turn, game seconds
var combo_hits := 0
var combo_misses := 0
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


## True while R is the combo ring (Infinite ammo is slotted too).
func combo() -> bool:
	return game.endless


## Hot rounds a perfect reload (or a combo hit) gives weapon `w` at this state.
func hot_rounds(w: Weapon) -> int:
	if state == PROTOTYPE or w == null:
		return Tuning.card_hot_rounds
	return maxi(Tuning.card_hot_rounds, w.magazine())


## Where the combo ring is in its turn (0..1).
func ring_pos() -> float:
	return clampf(ring_t / maxf(Tuning.card_combo_cycle_s, 0.01), 0.0, 1.0)


func in_gold() -> bool:
	return ring_pos() >= Tuning.card_combo_gold_from and ring_pos() < Tuning.card_combo_gold_to


func tick(delta: float) -> void:
	var lo := game.loadout()
	if combo():
		ring_t = fmod(ring_t + delta, maxf(Tuning.card_combo_cycle_s, 0.01))
	else:
		ring_t = 0.0
	if lo.perfect_reloads > perfect:
		perfect = lo.perfect_reloads
		_landed(lo.current())


func on_action(action: StringName) -> void:
	if action == &"reload" and combo():
		press_combo()


## R on the combo ring: &"perfect" inside the gold window, &"miss" outside; the turn restarts.
func press_combo() -> StringName:
	var hit := in_gold()
	ring_t = 0.0
	if not hit:
		combo_misses += 1
		return &"miss"
	combo_hits += 1
	_landed(game.loadout().current())
	return &"perfect"


## A perfect reload landed on `w`: its hot rounds, and the wave when overclocked.
func _landed(w: Weapon) -> void:
	_hit_until = RunState.real_time() + 0.5
	if w != null:
		w.hot_left = hot_rounds(w)
	if state >= OVERCLOCKED and is_instance_valid(game.player):
		waves += 1
		Explosion.blast(game.player.global_position, Tuning.card_reload_wave_radius, Tuning.card_reload_wave_damage,
				Tuning.card_reload_wave_knockback, &"blast", &"", false)


func widget_state() -> Dictionary:
	var w := game.loadout().current()
	if w == null:
		return {}
	if combo():
		return {"ammo": w.magazine(), "max": w.magazine(), "on": true, "pos": ring_pos(), "from": Tuning.card_combo_gold_from,
			"to": Tuning.card_combo_gold_to, "hit": RunState.real_time() < _hit_until, "hot": w.hot_left}
	var total := float(maxi(1, HotReload.ticks(maxf(w.reload_total, 0.01))))
	return {"ammo": w.mag_left, "max": w.magazine(), "on": w.reloading(), "pos": clampf(w.reload_ticks / total, 0.0, 1.0),
		"from": clampf(HotReload.gold_from() / total, 0.0, 1.0), "to": clampf(HotReload.gold_to() / total, 0.0, 1.0),
		"hit": RunState.real_time() < _hit_until, "hot": w.hot_left}
