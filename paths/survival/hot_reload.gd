class_name HotReload
extends RefCounted
# path:survival
## M69a (PLAN 0.14.1 item 3, owner: "the best idea"): Survival's hot reload. While the revolver
## reloads, a sweep runs over the reload (the weapon's own reload_s) with a gold zone: a fixed tick
## window from the reload's start (Tuning.hot_reload_gold_at_s, hot_reload_gold_s; no RNG, so a
## seed replays). The reload action inside it is a perfect reload: the load is full at once and the
## next Tuning.hot_rounds shots are hot (each a small blast). Outside it: a jam, the reload takes
## Tuning.hot_reload_jam_s longer. One press a reload; no press is today's plain reload; firing
## while empty does nothing, as before.
##
## Live only once the `hot_reload` basic is (PathRunner sets Loadout.hot_reload; apply_path resets
## it): the genre show adds it at the first empty cylinder, so earlier content and the other paths
## never have it. The sim state lives on the Weapon (reload_ticks, reload_try, hot_left) and the
## Loadout (perfect_reloads, missed_reloads); every look draws sweep() (presentation only).


static func ticks(seconds: float) -> int:
	return roundi(seconds * Engine.physics_ticks_per_second)


## The gold zone's first tick and the tick after its last, counted from the reload's start.
static func gold_from() -> int:
	return ticks(Tuning.hot_reload_gold_at_s)


static func gold_to() -> int:
	return gold_from() + maxi(1, ticks(Tuning.hot_reload_gold_s))


## `w` is reloading at a tick of the gold zone.
static func in_gold(w: Weapon) -> bool:
	return w != null and w.reloading() and w.reload_ticks >= gold_from() and w.reload_ticks < gold_to()


## A press would count now: the hot reload is live, the gun in hand reloads, not tried yet.
static func open(lo: Loadout) -> bool:
	var w := lo.current() if lo != null else null
	return lo != null and lo.hot_reload and w != null and w.reloading() and w.reload_try == &""


## The reload action (PlayerInput.reload_pressed): &"perfect", &"jam", or &"" (nothing happened).
static func press(lo: Loadout) -> StringName:
	if not open(lo):
		return &""
	var w := lo.current()
	var at := w.reload_ticks
	if in_gold(w) or (lo.perfect_also.is_valid() and bool(lo.perfect_also.call())):   # M137.2 IN TIME: a press on the beat
		w.reload_try = &"perfect"
		w.reload_left = 0.0
		w.reload_ticks = -1
		w.mag_left = w.magazine()
		w.hot_left = Tuning.hot_rounds
		lo.perfect_reloads += 1
	else:
		w.reload_try = &"jam"
		w.reload_left += Tuning.hot_reload_jam_s
		w.reload_total += Tuning.hot_reload_jam_s
		lo.missed_reloads += 1
	RunState.log_event(&"hot_reload", {"weapon": String(w.def.id), "perfect": w.reload_try == &"perfect", "tick": at})
	return w.reload_try


## The pellet params a shot of `w` adds (Shooter.fire's `extra`): a hot round's blast, {} otherwise.
static func shot_params(w: Weapon) -> Dictionary:
	if w == null or w.hot_left <= 0:
		return {}
	return {&"blast_radius": Tuning.hot_round_blast_tiles * Tuning.TILE,
			&"damage": float(w.value(&"damage")) * Tuning.hot_round_damage_mult,
			&"size": float(w.value(&"size")) * Tuning.hot_round_size_mult, &"hot": true}


## A hot shot of `w` left the gun: one hot round fewer.
static func spent(w: Weapon) -> void:
	if w != null and w.hot_left > 0 and not w.card_free:   # M84: the armory spends none
		w.hot_left -= 1


## What the looks draw: {on, at (0..1 along the sweep), gold (from, to: 0..1), try (&"", &"jam"),
## hot (hot rounds left in hand), perfect, missed}. `on` only while a live sweep runs.
static func sweep(lo: Loadout) -> Dictionary:
	var out := {"on": false, "at": 0.0, "from": 0.0, "to": 0.0, "try": &"", "hot": 0, "perfect": 0, "missed": 0,
			"live": false}
	if lo == null:
		return out
	out.live = lo.hot_reload
	out.perfect = lo.perfect_reloads
	out.missed = lo.missed_reloads
	var w := lo.current()
	if w == null:
		return out
	out.hot = w.hot_left
	if not lo.hot_reload or not w.reloading() or w.reload_ticks < 0:
		return out
	var n := float(maxi(1, ticks(float(w.value(&"reload_s")))))
	out.on = true
	out.at = clampf(w.reload_ticks / n, 0.0, 1.0)
	out.from = clampf(gold_from() / n, 0.0, 1.0)
	out.to = clampf(gold_to() / n, 0.0, 1.0)
	out.try = w.reload_try
	return out
