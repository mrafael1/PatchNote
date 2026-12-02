extends CardModule
## TIME-RELOAD (CONTROL): the weapons get magazines. An empty one reloads by itself; R reloads
## early; R again inside the gold window is a perfect reload: full at once and the next shots
## are hot (Survival's HotReload, on a magazine the card lends: Weapon.card_mag).
## Ejected: the magazines, the reload and any hot rounds left go; weapons fire as before.

var perfect := 0
var _hit_until := -1.0


func on_slot() -> void:
	game.loadout().hot_reload = true
	_lend()


func on_eject() -> void:
	var lo := game.loadout()
	lo.hot_reload = false
	for w in lo.slots:
		w.card_mag = 0
		w.card_reload_s = 0.0
		w.reload_left = 0.0
		w.reload_ticks = -1
		w.reload_try = &""
		w.hot_left = 0
		w.mag_left = w.magazine()


## Every weapon in hand without a magazine of its own gets the card's.
func _lend() -> void:
	for w in game.loadout().slots:
		if w.def.magazine <= 0 and w.card_mag <= 0:
			w.card_mag = Tuning.card_mag_shotgun if w.def.id == &"shotgun" else Tuning.card_mag_default
			w.card_reload_s = Tuning.card_reload_s
			w.mag_left = w.magazine()


func tick(_delta: float) -> void:
	var lo := game.loadout()
	_lend()   # a weapon a pack dealt since
	if lo.perfect_reloads > perfect:
		perfect = lo.perfect_reloads
		_hit_until = RunState.real_time() + 0.5


func on_action(action: StringName) -> void:
	if action != &"reload":
		return
	var w := game.loadout().current()
	if w != null and not w.reloading():
		# After this tick: the player's own reload press (the timing one) must not see it.
		reload_now.call_deferred()


## R on a load that is not full: the reload starts.
func reload_now() -> bool:
	var w := game.loadout().current() if slot >= 0 else null
	return w != null and w.start_reload()


func widget_state() -> Dictionary:
	var w := game.loadout().current()
	if w == null:
		return {}
	var total := float(maxi(1, HotReload.ticks(maxf(w.reload_total, 0.01))))
	return {"ammo": w.mag_left, "max": w.magazine(), "on": w.reloading(), "pos": clampf(w.reload_ticks / total, 0.0, 1.0),
		"from": clampf(HotReload.gold_from() / total, 0.0, 1.0), "to": clampf(HotReload.gold_to() / total, 0.0, 1.0),
		"hit": RunState.real_time() < _hit_until, "hot": w.hot_left}
