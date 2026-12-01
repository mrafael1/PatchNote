class_name DrawShot
extends RefCounted
# path:arsenal
## M69b (PLAN 0.14.1 item 1, owner: "the current switch wasn't doing much"): Arcade's draw shot,
## quick-draw you can see. The hand of two is a rhythm: while the card in hand fires, the holstered
## card charges (Weapon.charge, game seconds; full at Tuning.draw_charge_s), drawn as a ring filling
## around its slot. A switch (Q, 1, 2) onto a full card arms its draw shot: that card's next shot is
## its signature version (SHAPES) at Tuning.draw_shot_damage_mult, in place of quick-draw's bonus,
## and its ring empties. A switch onto a card that is not full is today's quick-draw only.
##
## "Firing" is the card in hand on its own cooldown (ready_in > 0 after a shot): stop shooting and
## nothing charges. No RNG, so a seed replays. Live only once the `draw_shot` basic is (PathRunner
## sets Loadout.draw_shot; apply_path resets it): the genre show adds it once the hand holds two
## cards, so earlier content (S8-S11 never add it) and the other paths never have it. Every look
## draws ring() (presentation only).

## Each Arcade card's draw shot, by weapon id (other cards: DEFAULT). Keys: "name" (what the looks
## and the log call it), "pellets" / "spread_deg" (the shot's fan, replacing the card's), "pellets_x"
## / "spread_x" (times the card's), "speed_x", "size_x", "lifetime_x", "blast_x" (times the card's),
## "pierce" (pierce left; 99 is the whole room).
const SHAPES := {
	&"pistol": {"name": "fan", "pellets": 5, "spread_deg": 40.0, "pierce": 1},
	&"shotgun": {"name": "wall", "pellets_x": 2.0, "spread_x": 1.6, "lifetime_x": 1.6},
	&"laser": {"name": "beam", "pierce": 99, "speed_x": 1.6, "size_x": 2.4},
	&"launcher": {"name": "big shell", "blast_x": 2.0, "size_x": 1.8},
	&"prism": {"name": "spectrum", "pellets": 9, "spread_deg": 64.0, "pierce": 99, "lifetime_x": 2.0},
	&"cluster": {"name": "carpet", "blast_x": 1.75, "size_x": 1.6},
}
const DEFAULT := {"name": "heavy", "size_x": 1.6}


## The shape of weapon `id`'s draw shot.
static func shape(id: StringName) -> Dictionary:
	return SHAPES.get(id, DEFAULT)


## What the draw shot is called ("beam").
static func shape_name(id: StringName) -> String:
	return String(shape(id).name)


## `w`'s ring is full.
static func full(w: Weapon) -> bool:
	return w != null and w.charge >= Tuning.draw_charge_s


## One tick (Loadout._physics_process, before the cooldowns run down): while the draw shot is live,
## the hand holds two or more cards and the card in hand is firing (on its cooldown), every holstered
## card charges by `delta`. A ring that fills this tick counts in Loadout.rings_filled.
static func tick(lo: Loadout, delta: float) -> void:
	if lo == null or not lo.draw_shot or lo.slots.size() < 2:
		return
	var cur := lo.current()
	if cur == null or cur.ready_in <= 0.0:
		return
	for w in lo.slots:
		if w == cur or full(w):
			continue
		w.charge = minf(Tuning.draw_charge_s, w.charge + delta)
		if full(w):
			lo.rings_filled += 1


## A real switch landed on the card now in hand: arm its draw shot when its ring is full.
static func on_switch(lo: Loadout) -> void:
	lo.draw_armed = lo.draw_shot and full(lo.current())


## The next shot is a draw shot (armed by a switch onto a full ring, not the misfuse).
static func armed(lo: Loadout) -> bool:
	return lo != null and lo.draw_shot and lo.draw_armed and lo.misfuse_skin == &"" and full(lo.current())


## The pellet params (Shooter.fire's `extra`) of `w`'s draw shot: its shape over its own numbers.
static func params(w: Weapon) -> Dictionary:
	var s := shape(w.def.id)
	var out := {&"draw_shot": true}
	if s.has("pellets"):
		out[&"pellets"] = int(s.pellets)
	elif s.has("pellets_x"):
		out[&"pellets"] = maxi(1, roundi(int(w.value(&"pellets")) * float(s.pellets_x)))
	if s.has("spread_deg"):
		out[&"spread_deg"] = float(s.spread_deg)
	elif s.has("spread_x"):
		out[&"spread_deg"] = float(w.value(&"spread_deg")) * float(s.spread_x)
	if s.has("speed_x"):
		out[&"speed"] = float(w.value(&"speed")) * float(s.speed_x)
	if s.has("size_x"):
		out[&"size"] = float(w.value(&"size")) * float(s.size_x)
	if s.has("lifetime_x") and float(w.value(&"lifetime")) > 0.0:
		out[&"lifetime"] = float(w.value(&"lifetime")) * float(s.lifetime_x)
	if s.has("blast_x") and float(w.value(&"blast_radius")) > 0.0:
		out[&"blast_radius"] = float(w.value(&"blast_radius")) * Tuning.TILE * float(s.blast_x)
	if s.has("pierce"):
		out[&"pierce_left"] = maxi(int(s.pierce), int(w.value(&"pierce")))
	return out


## A draw shot of `w` left the gun: its ring empties, the count and the log.
static func spent(lo: Loadout, w: Weapon) -> void:
	w.charge = 0.0
	lo.draw_armed = false
	lo.draw_shots += 1
	RunState.log_event(&"draw_shot", {"weapon": String(w.def.id), "shape": shape_name(w.def.id)})


## What the looks draw for aimed slot `i`: {live, ring (0..1; -1: no ring on this slot, the card
## in hand or not live), full, armed (the card in hand will fire its draw shot), shape}.
static func ring(lo: Loadout, i: int) -> Dictionary:
	var out := {"live": false, "ring": -1.0, "full": false, "armed": false, "shape": ""}
	if lo == null or i < 0 or i >= lo.slots.size():
		return out
	var w := lo.slots[i]
	out.live = lo.draw_shot
	out.shape = shape_name(w.def.id)
	if not lo.draw_shot or lo.slots.size() < 2:
		return out
	if i == lo.active:
		out.armed = armed(lo)
		return out
	out.ring = clampf(w.charge / maxf(0.001, Tuning.draw_charge_s), 0.0, 1.0)
	out.full = full(w)
	return out
