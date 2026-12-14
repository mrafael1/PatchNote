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
## M74f / M78a HOT LOOP: with Infinite ammo in a touching bay (CardGame.endless: nothing
## reloads) the ring over the player turns once in Tuning.card_combo_cycle_s, and each time it
## completes a turn the gun in hand gets a perfect reload's hot rounds by itself (as many as the
## state gives) with a small tick over the player (the spark runs from this module to Infinite
## ammo). No R press: R does nothing. Not touching: Infinite ammo alone (no ring, no reload).
## M77d EVOLVED (Evolve overclocked): every reload is perfect: a reload that starts (the last
## round spent, or R) ends at once as a perfect reload (full, its hot rounds), no timing needed;
## the holstered gun's too. A small lime sign over the player.
## M117.6 (owner: "make it easier to see (maybe a line instead of a circle)"): the ring over the
## player is a horizontal bar now (KitCard.reload_bar; HOT LOOP's too: ring_pos is where its marker
## runs); a perfect reload pops "PERFECT" over it (CardGame.perfect_reload_fx). Timing unchanged.
## M129 SPEED LOADER (with Quick-draw, card-wide): a perfect reload (pressed, or evolved's every
## reload; not HOT LOOP's ring) counts as a gun switch: Quick-draw's boost starts (mod_quick_draw.gd
## speed_load; as a switch, never while a boost runs).
## M137.2 IN TIME (with Clock, card-wide): an R press while it reloads that lands on the Clock's beat
## (its window, Tuning.card_clock_window either side of a tick) is a perfect reload wherever the
## sweep is; off the beat the gold window rules as before (Loadout.perfect_also asks in_time).

var perfect := 0
var ring_t := 0.0            ## the combo ring's turn, game seconds
var combo_hits := 0          ## turns the ring completed (each one a perfect reload)
var in_times := 0            ## M137.2 IN TIME: presses outside the gold the beat made perfect
var _hit_until := -1.0


func on_slot() -> void:
	game.loadout().hot_reload = true
	game.loadout().perfect_also = in_time
	perfect = game.loadout().perfect_reloads


func on_eject() -> void:
	var lo := game.loadout()
	lo.hot_reload = false
	lo.perfect_also = Callable()
	for w in lo.slots:
		w.reload_try = &""
		w.hot_left = 0


## M137.2 IN TIME: a press outside the gold window (HotReload.press asks): true when the pair is on
## the card and the Clock reads the beat now.
func in_time() -> bool:
	if game == null or not game.card.has_combo(CardCombos.IN_TIME):
		return false
	var clock := game.card.module("clock")
	if clock == null or not bool(clock.call(&"on_beat")):
		return false
	in_times += 1
	game.combo_fired(CardCombos.IN_TIME, "clock")
	return true


## M138.1 IN TIME (owner 2026-12-15: "show the bar on reload"): the Clock's beat windows over `w`'s
## reload, as 0..1 of its bar ([Vector2(u0, u1)], clipped to the bar; [] without the pair or a reload).
## The bar moves a tick a physics frame and the beat runs on game time: a tick is
## Engine.time_scale / physics_ticks_per_second game seconds (read only). Looks only.
func beat_marks(w: Weapon) -> Array:
	var out: Array = []
	if game == null or w == null or not w.reloading() or w.reload_ticks < 0 or not game.card.has_combo(CardCombos.IN_TIME):
		return out
	var clock := game.card.module("clock")
	if clock == null:
		return out
	var total := float(maxi(1, HotReload.ticks(maxf(w.reload_total, 0.01))))
	var per_s := float(Engine.physics_ticks_per_second) / maxf(Engine.time_scale, 0.05) / total   # bar per game second
	var t := float(clock.call(&"now"))
	var pos := clampf(w.reload_ticks / total, 0.0, 1.0)
	var p := maxf(Tuning.card_clock_period, 0.01)
	var start := t - pos / per_s                 # the game time the bar stood at 0
	var end := t + (1.0 - pos) / per_s
	var k := floori((start - Tuning.card_clock_window) / p)
	while float(k) * p - Tuning.card_clock_window <= end:
		var a := (float(k) * p - Tuning.card_clock_window - start) * per_s
		var b := (float(k) * p + Tuning.card_clock_window - start) * per_s
		if b >= 0.0 and a <= 1.0:
			out.append(Vector2(clampf(a, 0.0, 1.0), clampf(b, 0.0, 1.0)))
		k += 1
	return out


## True while the ring turns by itself (M78a: HOT LOOP, Infinite ammo in a touching bay).
func combo() -> bool:
	return game.endless and game.card.has_combo(CardCombos.HOT_LOOP)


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
	delta *= RunState.player_rate()   # M78c: the ring runs on the player's time, as his reload
	var lo := game.loadout()
	if combo():
		var cycle := maxf(Tuning.card_combo_cycle_s, 0.01)
		ring_t += delta
		while ring_t >= cycle:
			ring_t -= cycle
			turned()
	else:
		ring_t = 0.0
	if evolved():
		_all_perfect(lo)
	if lo.perfect_reloads > perfect:
		perfect = lo.perfect_reloads
		_landed(lo.current())
		var qd := game.card.module("quick_draw")
		if qd != null and game.card.has_combo(CardCombos.SPEED_LOADER) and bool(qd.call(&"speed_load")):
			game.combo_fired(CardCombos.SPEED_LOADER, id)


## M77d evolved: each gun that reloads ends it now as a perfect reload (the gun in hand counts as
## the Loadout's perfect reload, so _landed gives it its hot rounds; a holstered one gets them here).
func _all_perfect(lo: Loadout) -> void:
	for w in lo.slots:
		if not w.reloading():
			continue
		w.reload_try = &"perfect"
		w.reload_left = 0.0
		w.reload_ticks = -1
		w.mag_left = w.magazine()
		if w == lo.current():
			lo.perfect_reloads += 1
		else:
			w.hot_left = hot_rounds(w)
		evo_sign()


## The combo ring completed a turn: the gun in hand gets a perfect reload's hot rounds, and a
## small tick over the player (not under reduce_flashing).
func turned() -> void:
	combo_hits += 1
	_landed(game.loadout().current())
	game.combo_tick()
	game.combo_fired(CardCombos.HOT_LOOP, id)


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
