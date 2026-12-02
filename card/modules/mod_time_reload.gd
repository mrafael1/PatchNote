extends CardModule
## TIME-RELOAD (CONTROL): the reload gets its timing window. Every weapon of the card run has a
## magazine and reloads already (CardGame, M71b.1); with this module, R again while it reloads
## counts: inside the gold window is a perfect reload (full at once, the next shots are hot),
## outside it jams (Survival's HotReload).
## Ejected: the window and any hot rounds left go; plain reloads stay.

var perfect := 0
var _hit_until := -1.0


func on_slot() -> void:
	game.loadout().hot_reload = true


func on_eject() -> void:
	var lo := game.loadout()
	lo.hot_reload = false
	for w in lo.slots:
		w.reload_try = &""
		w.hot_left = 0


func tick(_delta: float) -> void:
	var lo := game.loadout()
	if lo.perfect_reloads > perfect:
		perfect = lo.perfect_reloads
		_hit_until = RunState.real_time() + 0.5


func widget_state() -> Dictionary:
	var w := game.loadout().current()
	if w == null:
		return {}
	var total := float(maxi(1, HotReload.ticks(maxf(w.reload_total, 0.01))))
	return {"ammo": w.mag_left, "max": w.magazine(), "on": w.reloading(), "pos": clampf(w.reload_ticks / total, 0.0, 1.0),
		"from": clampf(HotReload.gold_from() / total, 0.0, 1.0), "to": clampf(HotReload.gold_to() / total, 0.0, 1.0),
		"hit": RunState.real_time() < _hit_until, "hot": w.hot_left}
