class_name Weapon
extends RefCounted
## A held weapon (PLAN v9 1.4): its def at a rank, its own cooldown and ammo. Runtime
## only, never saved: power stays in the session.
##
## M50.1a: `curve` is the path's rank curve (PathDef.rank_curve, passed by Loadout, never read
## from RunState): &"classic" reads WeaponDef.ranks 2-3 as before; &"deep" routes value() and
## the traits through WeaponCurve (no top rank, trait levels).

var def: WeaponDef
var rank := 1
var curve: StringName = &"classic"
var ammo_left := -1
## M47.6d1 (the revolver, WeaponDef.magazine > 0): rounds in the load, and the game seconds
## left of an automatic reload (0: not reloading). Sim state, never saved.
var mag_left := 0
var reload_left := 0.0
## M69a (the hot reload, HotReload): the reload's full length in game seconds (a jam adds to it),
## the physics ticks since it began (-1: not reloading), what one press did this reload (&"": none
## yet, &"perfect", &"jam") and the hot rounds left (a perfect reload's next shots). Sim state, never
## saved; only HotReload writes the last three, and only while the `hot_reload` basic is live.
var reload_total := 0.0
var reload_ticks := -1
var reload_try: StringName = &""
var hot_left := 0
## M69b (Arcade's draw shot, DrawShot): game seconds of charge while this card sat holstered and the
## card in hand fired (Tuning.draw_charge_s is full). Sim state, never saved; only DrawShot writes it.
var charge := 0.0
var ready_in := 0.0        ## seconds until it may fire again (its own cooldown)
var shots := 0             ## shots fired (heavy round counts them)
var traits: Array[WeaponTrait] = []
## M50.4a (Auto depth design 4): role -> multiplier from the path's items and boost (Loadout
## writes it). Empty (every path but Auto with a boost or an item): value() is exactly the old
## code. M50.4b: each role scales the field its def names (WeaponDef.stat_fields, else
## DEFAULT_FIELDS); `area` also reaches node knobs through stat_mult.
var mods := {}
## M50.4c1 (Auto depth design 6): the evolution's launch numbers (field -> value; its def's
## launch_values) while a `nerf` cue holds them, read before mods; {} = the steady numbers.
var launch := {}

## M68 (PLAN 0.12 decision 5, Survival's gun parts): what the doors' rewards changed on this gun for
## the run: field -> multiplier (`reload_s`, `damage`), read by value() before the mods, and
## `mag_bonus`, rounds added to the def's magazine (magazine()). Empty and 0: exactly the old numbers.
## Runtime only, never saved: power stays in the session.
var parts := {}
var mag_bonus := 0
## M89 (card snap boosts): field -> multiplier the card's snapped boosts put on this gun (CardGame
## sets it every tick; `damage`, `cooldown`). Empty: the old numbers.
var card_boost := {}
## M71b (PLAN 0.16, the Time-reload module): a magazine and a reload time the Game Card lends a
## weapon whose def has none (0: none, exactly the old weapon). Runtime only, never saved.
var card_mag := 0
var card_reload_s := 0.0
## M74 (the Infinite ammo module): no round is spent and nothing reloads while it is true.
## Runtime only, never saved. false: exactly the old weapon.
var card_endless := false
## M84 (the card run's armory, a test range): no round and no hot round is spent while it is true
## (CardGame sets it on the held guns while the armory is open). Unlike card_endless the gun still
## reloads and shows its rounds. Runtime only, never saved. false: exactly the old weapon.
var card_free := false
## M74 (the Booster's bullet-mod cards, CardBullets): the mods on this gun, oldest first:
## [{id: String, gold: bool}]. They belong to this Weapon object (replacing the weapon loses
## them). `card_mag_scale`: the big magazine's share of extra rounds (0.0: none). Runtime only.
var card_mods: Array[Dictionary] = []
var card_mag_scale := 0.0
## M77 (the card run's Fusion and Evolve modules, CardGuns). Runtime only, never saved; their
## defaults are exactly the old weapon. `card_cycle`: a Glitch gun's two parents' defs, whose
## fields its shots take in turn (shot n reads card_cycle[n % 2]); `card_traits`: trait ids added
## after the curve's (a fused gun keeps its parents' rank-6 traits); `card_six`: the guns whose
## rank-6 mechanic this one has besides its own (CardRankSix); `card_parents`: a fused gun's two
## parents; `card_evo`: an evolved gun's bonus, field -> amount added to value() (damage: a factor);
## `card_charge`: the Overflow railgun's charge, 0..1 (CardGuns.rail_tick).
var card_cycle: Array[WeaponDef] = []
var card_traits: Array[StringName] = []
var card_six: Array[StringName] = []
var card_parents: Array[StringName] = []
var card_evo := {}
var card_charge := 0.0
## M155 (the armory's gun bench, owner 2026-12-18): the +N bought on this gun (0-3): its damage times
## 1 + Tuning.card_gun_plus_step x N. It belongs to this Weapon object, so it stays through a swap, a drop
## and an evolution; a fusion keeps the higher of its parents'. Runtime only, never saved. 0: the old gun.
var card_plus := 0
## M77: `card_hold` a gun that fires on the trigger's release (the railgun: the card run sets it);
## Loadout.try_fire refuses it unless `card_release` is set for that one call (CardGuns.rail_tick).
var card_hold := false
var card_release := false

## M50.4b: the field each item role scales when the def names none.
const DEFAULT_FIELDS := {&"haste": &"cooldown", &"might": &"damage", &"area": &"blast_radius"}


func _init(p_def: WeaponDef = null, p_rank := 1, p_curve: StringName = &"classic") -> void:
	def = p_def
	curve = p_curve
	if def != null:
		ammo_left = def.ammo
		mag_left = def.magazine
		set_rank(p_rank)


## M68: the rounds in a full load (the def's magazine plus the run's bonus).
func magazine() -> int:
	var n := 0
	if def != null and def.magazine <= 0 and card_mag > 0:
		n = card_mag
	elif def != null and def.magazine > 0:
		n = def.magazine + mag_bonus
	return n + roundi(n * card_mag_scale) if card_mag_scale > 0.0 else n


func deep() -> bool:
	return curve == WeaponCurve.DEEP


func set_rank(r: int) -> void:
	rank = r
	traits.clear()
	if deep():
		for pair: Array in WeaponCurve.traits(def, mini(rank, Tuning.card_rank_mech_max)):   # M104: rank 6 adds no mechanic
			traits.append(WeaponTrait.make(pair[0], pair[1], true))
	else:
		for t in def.traits_at(rank):
			traits.append(WeaponTrait.make(t))
	for t in card_traits:   # M77: a fused gun's kept rank-6 traits ([] everywhere else)
		if not has_trait(t):
			traits.append(WeaponTrait.make(t, 1, true))


func id() -> StringName:
	return def.id


## M77: the def whose shot leaves next: a Glitch gun's parent in turn, else its own.
func src_id() -> StringName:
	return def.id if card_cycle.is_empty() else card_cycle[shots % card_cycle.size()].id


## M47.6d1: a magazine weapon (the revolver).
func has_magazine() -> bool:
	return def.magazine > 0 or card_mag > 0


## M47.6d1: empty and reloading (a magazine weapon only).
func reloading() -> bool:
	return has_magazine() and reload_left > 0.0


## M47.6d1: one round spent; the last one starts the reload (reload_s at this rank).
func spend_round() -> void:
	if not has_magazine() or card_endless or card_free:
		return
	mag_left = maxi(0, mag_left - 1)
	if mag_left == 0:
		start_reload()


## The seconds a reload of this weapon takes (M71b: the card's when it lent the magazine).
func reload_seconds() -> float:
	return card_reload_s if def.magazine <= 0 and card_mag > 0 else float(value(&"reload_s"))


## M71b: the reload begins (the last round spent, or the Time-reload module's R on a load that
## is not full). False when there is no magazine, it is full, or it already reloads.
func start_reload() -> bool:
	if not has_magazine() or reloading() or mag_left >= magazine() or card_endless:
		return false
	mag_left = 0
	reload_left = reload_seconds()
	reload_total = reload_left
	reload_ticks = 0
	reload_try = &""
	return true


## M47.6d1: `delta` game seconds of reload; full again when it runs out. M69a: one tick more of it.
func tick_reload(delta: float) -> void:
	if reload_left <= 0.0:
		return
	reload_ticks += 1
	reload_left -= delta
	if reload_left <= 0.0:
		reload_left = 0.0
		reload_ticks = -1
		mag_left = magazine()


## M69a: the reload done, 0..1 (-1: not reloading), over its full length (a jam included).
func reload_frac() -> float:
	if not reloading():
		return -1.0
	return clampf(1.0 - reload_left / maxf(0.001, maxf(reload_total, float(value(&"reload_s")))), 0.0, 1.0)

## M50.3b (Cluster): after the Loadout fired `shots` for `faction`, a weapon with a burst gives
## each player shell its ClusterMod (after the traits' mods, so it reads point blank's damage).
## Only the Loadout calls this, and not for the misfuse: Shooter.fire (shared with enemies and
## the misfuse) never attaches a burst.
func attach(shots: Array[Node], faction: StringName) -> void:
	if def.burst <= 0 or faction != &"player":
		return
	for p in shots:
		var mod: ProjectileMod = (load("res://weapons/cluster_mod.gd") as GDScript).new()
		mod.count = def.burst
		mod.angle = (p.get(&"velocity") as Vector2).angle()
		p.add_mod(mod)


## A field at this weapon's rank. The pistol with no path (Stage 1, the legacy loop)
## reads Tuning's cooldown and speed at every rank, so --set= tuning reaches it (M44 D3).
func value(field: StringName) -> Variant:
	if def.id == &"pistol" and _no_path():
		if field == &"cooldown":
			return Tuning.shoot_cooldown * float(card_boost.get(field, 1.0))   # M89: the card's snap boost
		if field == &"speed":
			return Tuning.projectile_speed
	var src := def if card_cycle.is_empty() else card_cycle[shots % card_cycle.size()]   # M77: the Glitch gun's turn
	var v: Variant = WeaponCurve.value(src, field, rank) if deep() else src.value(field, rank)
	if not card_cycle.is_empty() and field == &"damage":
		v = float(v) * def.damage   # the fused gun's own damage is its legendary factor over a parent's
	if not card_evo.is_empty() and card_evo.has(field):   # M77: an evolved gun (Evolve)
		v = float(v) * float(card_evo[field]) if field == &"damage" else float(v) + float(card_evo[field])
		if field == &"pellets" or field == &"pierce" or field == &"bounces":
			v = roundi(float(v))
	if card_plus > 0 and field == &"damage":   # M155: the armory's +N
		v = float(v) * (1.0 + Tuning.card_gun_plus_step * card_plus)
	if not launch.is_empty() and launch.has(field):
		v = launch[field]
	if not parts.is_empty() and parts.has(field):   # M68: the run's gun parts
		v = float(v) * float(parts[field])
	if not card_boost.is_empty() and card_boost.has(field):   # M89: the card's snapped boosts
		v = float(v) * float(card_boost[field])
	if mods.is_empty():
		return v
	var map: Dictionary = def.stat_fields if not def.stat_fields.is_empty() else DEFAULT_FIELDS
	for role: StringName in mods:
		if StringName(map.get(role, &"")) == field:
			v = float(v) * float(mods[role])
	return v


## M50.4a: the multiplier of role `role` (1.0 without it), for knobs that are not a field.
func stat_mult(role: StringName) -> float:
	return float(mods.get(role, 1.0))


func has_trait(trait_id: StringName) -> bool:
	return traits.any(func(t: WeaponTrait) -> bool: return t.id == trait_id)


## The level of mechanic `trait_id` (0: not held).
func trait_level(trait_id: StringName) -> int:
	for t in traits:
		if t.id == trait_id:
			return t.level
	return 0


## "Shotgun II"; on the deep curve the digit ("Shotgun 7"); M50.4c1: an evolution its name
## ("MINIGUN": it has no ranks).
func label() -> String:
	if def.is_evolution():
		return def.title.to_upper()
	if deep():
		return "%s %d" % [def.title, rank]
	return "%s %s" % [def.title, ["I", "II", "III", "IV"][clampi(rank, 1, 4) - 1]]


## No live path: always since M100 (the old game's path sessions are gone).
static func _no_path() -> bool:
	return true
