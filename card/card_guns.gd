class_name CardGuns
extends RefCounted
## M77 (PLAN 0.16.14): the card run's guns beyond the five base ones. Rarity (common, rare, epic,
## legendary) and the weighted draws that use it; the three epics (Packet SMG, Overflow railgun,
## Firewall) and what their shots do; the Fusion module's recipes and the fuse itself; the
## Evolve module's per-gun bonus. Ids are Strings and every list of them is sorted as Strings.
## Every gameplay draw is on a RunState stream: offers on pick_rng, drops on loot_rng; the Glitch
## gun's "random" is a fixed cycle of its two parents (no draw per shot).

## The tiers, lowest first, and the colour each shows (a weapon card's plate, a floor gun's frame).
## Legendary is never gold (gold is a maxed card or a HUD thing): magenta, with a prism shine.
const RARITIES: Array[String] = ["common", "rare", "epic", "legendary"]
const RAMPS: Array[String] = ["bone", "cyan", "violet", "magenta"]
const COMMON := 0
const RARE := 1
const EPIC := 2
const LEGENDARY := 3
## The card run's tier of each gun that can be found (the fused ones are legendary). The launcher's
## def says common (the old Arcade packs); the card run makes it rare.
const TIER := {"firewall": EPIC, "laser": RARE, "launcher": RARE, "overflow_rail": EPIC, "packet_smg": EPIC, "pistol": COMMON,
	"revolver": COMMON, "shotgun": COMMON}
## Every gun an offer or a drop can give, sorted.
const POOL: Array[String] = ["firewall", "laser", "launcher", "overflow_rail", "packet_smg", "pistol", "revolver", "shotgun"]
const EPICS: Array[String] = ["firewall", "overflow_rail", "packet_smg"]
## The legendary guns: they exist only through the Fusion module.
const FUSED: Array[String] = ["bit_gun", "glitch_gun", "ram_launcher", "tesla_gun"]
## Fusion's recipes, by the two parents sorted and joined with "+"; any other pair is the Glitch gun.
const RECIPES := {"laser+pistol": "bit_gun", "launcher+shotgun": "ram_launcher", "laser+revolver": "tesla_gun"}
const GLITCH := "glitch_gun"
## M108 (the Katana module): the blade that sits in a weapon slot while Katana is slotted. Not a gun:
## never in the pool, never fused (can_fuse, infusable), no magazine; it swings (mod_katana.gd).
const BLADE := "katana"
## A base gun's rank-6 trait (its deep curve's third mechanic): a fused gun keeps it as a trait.
const SIX_TRAIT := {"laser": &"overcharge", "launcher": &"mine_layer", "pistol": &"chain", "shotgun": &"shrapnel"}
## The rank-6 mechanics that live on the card side (CardRankSix): the revolver's and the epics'.
const SIX_CARD: Array[String] = ["firewall", "overflow_rail", "packet_smg", "revolver"]
## Evolve: each family's bonus (field -> amount added; damage is a factor, Tuning.card_evo_damage).
const EVO := {
	"firewall": {"pellets": 1, "lifetime": 0.08}, "laser": {"pierce": 2, "size": 0.8}, "launcher": {"blast_radius": 0.6},
	"overflow_rail": {"size": 0.8, "pierce": 99}, "packet_smg": {"pellets": 1, "spread_deg": 6.0}, "pistol": {"pellets": 1, "spread_deg": 8.0},
	"revolver": {"pierce": 2, "size": 0.4}, "shotgun": {"pellets": 2},
	"katana": {},   # M108: the blade evolves like a gun: the damage factor only
}
const EVO_ANY := {"pellets": 1, "spread_deg": 10.0}
## What an evolution gives, in the beat's words.
const EVO_WORDS := {"firewall": "WIDER FLAME", "laser": "BIG BEAM", "launcher": "BIGGER BLAST", "overflow_rail": "THICK RAIL",
	"packet_smg": "+1 PACKET", "pistol": "+1 SHOT", "revolver": "PIERCE 2", "shotgun": "+2 PELLETS", "katana": "SHARPER EDGE"}
## The card run's magazines for its own guns (CardGame.mag_of asks here first).
const SOUND := {"bit_gun": [&"gun_pistol", 1.25], "firewall": [&"gun_shotgun", 1.7], "glitch_gun": [&"gun_revolver", 1.15],
	"overflow_rail": [&"gun_laser", 0.7], "packet_smg": [&"gun_pistol", 1.55], "ram_launcher": [&"gun_launcher", 0.85],
	"tesla_gun": [&"gun_laser", 1.35], "katana": [&"blade_wave", 1.0]}   # M108: the blade's only shot is its wave
## The Packet SMG's spray: each packet's turn off the aim, a share of Tuning.card_packet_jitter, by
## the gun's shot count (a fixed cycle: no stream).
const SPRAY: Array[float] = [0.0, 0.8, -0.55, 0.3, -1.0, 0.6, -0.2, 1.0, -0.75, 0.15, -0.4, 0.9]
const RetransmitMod := preload("res://card/mods/retransmit_mod.gd")
const RamMod := preload("res://card/mods/ram_mod.gd")
const FlameMod := preload("res://card/mods/flame_mod.gd")
const SparkMod := preload("res://card/mods/spark_mod.gd")


# --- rarity -------------------------------------------------------------------------------------

## The tier of gun `id` (0 common .. 3 legendary).
static func tier(id: String) -> int:
	if id in FUSED:
		return LEGENDARY
	return int(TIER.get(id, COMMON))


## M108: weapon `w` is the Katana module's blade.
static func is_blade(w: Weapon) -> bool:
	return w != null and w.def != null and String(w.def.id) == BLADE


static func rarity_of(id: String) -> String:
	return RARITIES[tier(id)]


## The ramp a gun's rarity shows in.
static func ramp_of(id: String) -> String:
	return RAMPS[tier(id)]


## The rounds the card run gives gun `id` (0: not one of these guns).
static func mag_of(id: String) -> int:
	match id:
		"packet_smg":
			return Tuning.card_mag_packet
		"overflow_rail":
			return Tuning.card_mag_rail
		"firewall":
			return Tuning.card_mag_firewall
		"ram_launcher":
			return Tuning.card_mag_ram
	return Tuning.card_mag_fused if id in FUSED else 0


## One gun of the pool the hand does not hold (nor `exclude`), weighted by rarity (`weights`: one
## per tier, common / rare / epic; a tier with no gun left weighs nothing), on `rng`. Two draws
## (the tier, then the gun in it). The tier goes through the luck helper (CardGame.luck_roll):
## Lucky 7 raises it (a commoner tier is its dud while a higher one is there; the jackpot is the
## highest tier left). "" when nothing is left. `at`: where a Lucky 7 pop shows (world px).
static func draw(game: CardGame, rng: RandomNumberGenerator, weights: Array, exclude: Array = [], at := Vector2.INF) -> String:
	var by_tier: Array = [[], [], []]
	for id in POOL:
		if id in exclude or (game != null and is_instance_valid(game.player) and game.loadout().held(StringName(id)) != null):
			continue
		var t := tier(id)
		if t < by_tier.size():
			(by_tier[t] as Array).append(id)
	var w: Array[int] = []
	var top := -1
	for t in by_tier.size():
		var n := int(weights[t]) if t < weights.size() and not (by_tier[t] as Array).is_empty() else 0
		w.append(maxi(0, n))
		if n > 0:
			top = t
	if top < 0:
		return ""
	var roll := func(r: RandomNumberGenerator) -> int: return pick_tier(w, r.randi_range(0, 9999))
	var t: int = roll.call(rng) if game == null else int(game.luck_roll(rng, roll, func(v: Variant) -> float: return float(v), top,
			COMMON if top > COMMON and w[COMMON] > 0 else null, at))
	var cands: Array = by_tier[t]
	return String(cands[rng.randi_range(0, cands.size() - 1)])


## The tier a roll 0..9999 lands on for `weights` (none weighs anything: -1).
static func pick_tier(weights: Array[int], roll: int) -> int:
	var total := 0
	for n in weights:
		total += n
	if total <= 0:
		return -1
	var at := roll % total
	for t in weights.size():
		if at < weights[t]:
			return t
		at -= weights[t]
	return weights.size() - 1


## One epic the hand does not hold, on `rng` ("" when it holds them all). One draw.
static func draw_epic(game: CardGame, rng: RandomNumberGenerator) -> String:
	var cands: Array[String] = []
	for id in EPICS:
		if game == null or game.loadout().held(StringName(id)) == null:
			cands.append(id)
	var roll := rng.randi_range(0, 9999)
	return cands[roll % cands.size()] if not cands.is_empty() else ""


# --- Fusion -------------------------------------------------------------------------------------

## The gun two parents fuse into (the order does not matter): a recipe's, else the Glitch gun.
static func recipe(a: String, b: String) -> String:
	var pair := [a, b]
	pair.sort()
	return String(RECIPES.get("%s+%s" % pair, GLITCH))


## True when a recipe (not the Glitch gun) fuses the two.
static func has_recipe(a: String, b: String) -> bool:
	return recipe(a, b) != GLITCH


## The two held guns may fuse: two guns, neither legendary. M77c (owner 2026-12-04): no rank
## condition at any state (a module never requires another module: Fusion no longer needs
## Level-up's ranks). `state` stays for the callers (M99: the state no longer changes the result).
static func can_fuse(lo: Loadout, _state: int) -> bool:
	if lo == null or lo.slots.size() < 2:
		return false
	for w in lo.slots:
		if tier(String(w.def.id)) == LEGENDARY or is_blade(w):   # M108: the blade never fuses
			return false
	return true


## The two held guns become one fused gun in slot 1; slot 2 is empty. M99 (owner 2026-12-08,
## FEEDBACK 12: "remove the level requirement"): at every state it keeps the higher rank and both
## parents' rank-6 mechanics (before M99: prototype rank 1, 1.0 the higher rank, overclocked also
## the mechanics). Fusion's state now only says how many guns may merge into it (merges()).
## M117.6: both parents' bullet mods stay on it (keep_mods). Both parents' evolutions go: the fused gun is a new gun
## (Evolve, if slotted, evolves it at once once it is in hand). Returns the fused gun (null:
## refused).
static func fuse(lo: Loadout, state: int) -> Weapon:
	if not can_fuse(lo, state):
		return null
	var a := lo.slots[0]
	var b := lo.slots[1]
	var id := recipe(String(a.def.id), String(b.def.id))
	var def := WeaponDB.get_weapon(StringName(id))
	if def == null:
		return null
	var rank := lo.cap(maxi(a.rank, b.rank))
	var w := Weapon.new(def, rank, lo.curve)
	w.card_parents = [a.def.id, b.def.id]
	if id == GLITCH:
		w.card_cycle = [a.def, b.def]
	for p in w.card_parents:
		_keep_six(w, String(p))
	w.set_rank(rank)
	# M117.6 (owner: "I wasn't sure all weapons were inside"): both parents' bullet mods stay.
	w.card_mods = a.card_mods.duplicate(true)
	keep_mods(w, b)
	w.shots = a.shots + b.shots
	w.card_plus = maxi(a.card_plus, b.card_plus)   # M155: the higher +N of the two
	if a.card_endless or b.card_endless:
		w.card_endless = true
	lo.slots = [w]
	lo.active = 0
	EventBus.weapon_changed.emit(def.id, w.rank)
	return w


## M99: fused gun `w` keeps gun `six`'s rank-6 mechanic (its trait, or its card-side mechanic),
## never twice.
static func _keep_six(w: Weapon, six: String) -> void:
	if not (SIX_TRAIT.has(six) or six in SIX_CARD) or StringName(six) in w.card_six:
		return
	if SIX_TRAIT.has(six):
		w.card_traits.append(SIX_TRAIT[six])
	w.card_six.append(StringName(six))


## M117.6 (owner 2026-12-13, KEEP BOTH): fused gun `w` takes gun `other`'s bullet mods. A mod `w`
## lacks is appended (oldest first stays: `w`'s, then `other`'s); a mod both have stays once, gold
## if either was gold (a mod is one roll per gun: CardBullets.level reads one entry, so the
## stronger roll wins, never a stack). The big magazine's share follows the kept big_mag. No room
## cap here: each gun inside brings its own mod room (CardBullets.give).
static func keep_mods(w: Weapon, other: Weapon) -> void:
	if w == null or other == null:
		return
	var before := w.magazine()
	for m in other.card_mods:
		var id := String(m["id"])
		var found := false
		for mine in w.card_mods:
			if String(mine["id"]) == id:
				mine["gold"] = bool(mine["gold"]) or bool(m["gold"])
				found = true
				break
		if not found:
			w.card_mods.append({"id": id, "gold": bool(m["gold"])})
	var lv := CardBullets.level(w, "big_mag")
	w.card_mag_scale = Tuning.card_mod_mag_gold if lv == 2 else (Tuning.card_mod_mag if lv == 1 else 0.0)
	var after := w.magazine()
	if not w.reloading():
		w.mag_left = clampi(w.mag_left + maxi(0, after - before), 0, after)


## M117.6: the guns inside weapon `w`, in the order they went in (a fused gun's two parents, then
## each gun merged into it); empty for a gun that was never fused.
static func inside(w: Weapon) -> Array[String]:
	var out: Array[String] = []
	if w != null:
		for p in w.card_parents:
			out.append(String(p))
	return out


## M117.6: the mascot's line naming every gun inside `w`: "BIT GUN: LASER + PISTOL." for a fusion,
## "3 GUNS IN ONE: A + B + C." once a gun merged in.
static func inside_line(w: Weapon) -> String:
	var names: Array[String] = []
	for id in inside(w):
		var d := WeaponDB.get_weapon(StringName(id))
		names.append(d.title.to_upper() if d != null else id.to_upper())
	if names.size() <= 2:
		return "%s: %s." % [w.def.title.to_upper(), " + ".join(names)]
	return "%d GUNS IN ONE: %s." % [names.size(), " + ".join(names)]


## M99: the merges legendary `w` holds: its first fusion is one (2 guns), each gun merged into it
## after is one more (card_parents grows). A legendary that was never fused counts as one.
static func merges(w: Weapon) -> int:
	return maxi(1, w.card_parents.size() - 1) if w != null else 0


## M99 (owner 2026-12-08, FEEDBACK 12): Fusion's merge charges, one per state: prototype 1 (two
## guns become one), 1.0 2 (a third gun merges into the fused gun), overclocked 3 (a fourth).
## Evolved (Evolve overclocked right above it) one more. Replaces M77d's evolved-only infusion.
static func merge_charges(state: int, evolved_on: bool) -> int:
	return state + 1 + (1 if evolved_on else 0)


## M99: a legendary in either slot and one other held gun that is not legendary, with a merge
## charge left (merges(legend) < `charges`): the other gun may merge into it. The legendary (null:
## none qualifies).
static func infusable(lo: Loadout, charges := 1) -> Weapon:
	if lo == null or lo.slots.size() < 2:
		return null
	var legend: Weapon = null
	var other: Weapon = null
	for w in lo.slots:
		if is_blade(w):
			return null   # M108: the blade never merges into a legendary
		if tier(String(w.def.id)) == LEGENDARY:
			if legend != null:
				return null
			legend = w
		else:
			other = w
	if legend == null or other == null or merges(legend) >= charges:
		return null
	return legend


## M99: the other held gun merges into the legendary (see infusable): the legendary keeps its own
## self, takes that gun's rank-6 mechanic (unless it keeps it already), the higher rank and its
## shots; that gun is spent (slot 2 empties). Returns the legendary (null: refused).
static func infuse(lo: Loadout, charges := 1) -> Weapon:
	var legend := infusable(lo, charges)
	if legend == null:
		return null
	var other: Weapon = lo.slots[0] if lo.slots[1] == legend else lo.slots[1]
	var six := String(other.def.id)
	if legend.card_parents.is_empty():
		legend.card_parents = [legend.def.id]
	legend.card_parents.append(other.def.id)
	_keep_six(legend, six)
	keep_mods(legend, other)   # M117.6: the absorbed gun's bullet mods stay too
	legend.shots += other.shots
	legend.card_plus = maxi(legend.card_plus, other.card_plus)   # M155: the higher +N of the two
	if other.card_endless:
		legend.card_endless = true
	legend.set_meta(&"card_infused", six)
	legend.set_rank(lo.cap(maxi(legend.rank, other.rank)))
	lo.slots = [legend]
	lo.active = 0
	EventBus.weapon_changed.emit(legend.def.id, legend.rank)
	return legend


# --- Evolve -------------------------------------------------------------------------------------

static func evolved(w: Weapon) -> bool:
	return w != null and not w.card_evo.is_empty()


## Gun `w` evolves: its family's bonus and Tuning.card_evo_damage. False when it already has.
static func evolve(w: Weapon) -> bool:
	if w == null or evolved(w):
		return false
	var family := String(w.def.id)
	var bonus: Dictionary = (EVO.get(family, EVO_ANY) as Dictionary).duplicate()
	bonus["damage"] = Tuning.card_evo_damage
	w.card_evo = bonus
	return true


static func evo_words(id: String) -> String:
	return String(EVO_WORDS.get(id, "+1 SHOT"))


## The drawing a held gun shows: its id, "@evo" when it evolved (KitGuns).
static func look_of(w: Weapon) -> String:
	if w == null:
		return ""
	return String(w.def.id) + ("@evo" if evolved(w) else "")


# --- the shots ----------------------------------------------------------------------------------

## A shot of `w` just left (CardGame._on_shot, `p` not in the tree yet): the new guns' behaviour.
## The Glitch gun's shot behaves as the parent whose turn it is.
static func on_shot(game: CardGame, w: Weapon, p: Node2D) -> void:
	if w == null or p == null:
		return
	var src := String(w.src_id())
	if not w.card_cycle.is_empty():
		p.set_meta(&"card_glitch", true)
	p.set_meta(&"card_src", src)
	match src:
		"packet_smg":
			var turn := deg_to_rad(Tuning.card_packet_jitter * SPRAY[w.shots % SPRAY.size()])
			p.set(&"velocity", (p.get(&"velocity") as Vector2).rotated(turn))
			if CardRankSix.mech(w, "packet_smg"):
				p.call(&"add_mod", RetransmitMod.new())
		"overflow_rail":
			var share := w.card_charge if w.card_charge > 0.0 else 1.0
			p.set(&"damage", float(p.get(&"damage")) * lerpf(Tuning.card_rail_min, 1.0, clampf(share, 0.0, 1.0)))
			p.set(&"pierce_left", maxi(int(p.get(&"pierce_left")), 99))
			if game != null and game.gun_fx != null:
				game.gun_fx.beam(p.global_position, (p.get(&"velocity") as Vector2).normalized(), share >= 1.0)
		"firewall":
			p.call(&"add_mod", FlameMod.new())
		"bit_gun":
			var one := w.shots % 2 == 0
			p.set_meta(&"card_bit", 1 if one else 0)
			if one:
				p.set(&"pierce_left", int(p.get(&"pierce_left")) + Tuning.card_bit_pierce)
			else:
				p.set(&"bounces_left", int(p.get(&"bounces_left")) + Tuning.card_bit_bounces)
		"ram_launcher":
			p.call(&"add_mod", RamMod.new())
		"tesla_gun":
			var spark: ProjectileMod = SparkMod.new()
			spark.jumps = Tuning.card_tesla_jumps
			p.call(&"add_mod", spark)


## M156 (owner 2026-12-18, mockup v57): the round a plain player shot is drawn as: the gun that
## fired it ("card_src"; a Glitch gun's turn is its parent's), "bolt" for the pistol and the rest.
const ROUNDS := {"shotgun": "pellet", "revolver": "slug", "laser": "needle", "launcher": "rocket"}


static func round_of(p: Node) -> String:
	if p == null or not p.has_meta(&"card_src"):
		return "bolt"
	return String(ROUNDS.get(String(p.get_meta(&"card_src")), "bolt"))


## The look a player's shot is drawn with ("" the plain bullet): read when the shot is dressed.
static func shot_look(p: Node) -> String:
	if p == null or not p.has_meta(&"card_src"):
		return ""
	var src := String(p.get_meta(&"card_src"))
	match src:
		"packet_smg":
			return "packet"
		"overflow_rail":
			return "rail"
		"firewall":
			return "flame"
		"bit_gun":
			return "bit%d" % int(p.get_meta(&"card_bit", 1))
		"ram_launcher":
			return "ram"
		"tesla_gun":
			return "tesla"
		"katana":
			return "wave"   # M108: the sword wave
	return "bullet" if p.has_meta(&"card_glitch") else ""


## The sound key and pitch gun `id` fires with ([] none of these guns).
static func sound_of(id: String) -> Array:
	return SOUND.get(id, [])


# --- the Overflow railgun -----------------------------------------------------------------------

## One physics tick of the railgun in hand: while the trigger is held (or Auto-fire has a target)
## it charges; let go, the shot leaves at the charge's share (Tuning.card_rail_min at least); a
## full charge with the rank-6 mechanic also fires a second rail a little off the aim. Returns
## true when it fired this tick.
static func rail_tick(game: CardGame, delta: float) -> bool:
	var lo := game.loadout()
	var w := lo.current()
	for other in lo.slots:
		if other != w and other.card_charge > 0.0:
			other.card_charge = 0.0   # a switch drops the charge
	if w == null or String(w.def.id) != "overflow_rail" or not is_instance_valid(game.player):
		return false
	var body := game.player
	var input: Variant = body.get(&"input")
	var aim := (input as PlayerInput).aim_dir if input is PlayerInput else Vector2.ZERO
	var held := input is PlayerInput and (input as PlayerInput).fire and not bool(body.get(&"fire_locked"))
	var auto := game.card.module("auto_fire")
	var auto_aim: Vector2 = auto.get(&"aim") if auto != null else Vector2.ZERO
	if auto_aim != Vector2.ZERO:
		held = w.card_charge < 1.0
		aim = auto_aim
	if bool(body.get(&"shooting_locked")) or w.reloading() or w.ready_in > 0.0:
		return false
	if held:
		w.card_charge = minf(1.0, w.card_charge + delta / maxf(0.05, Tuning.card_rail_charge_s))
		return false
	if w.card_charge <= 0.0 or aim == Vector2.ZERO:
		w.card_charge = 0.0
		return false
	var full := w.card_charge >= 1.0
	w.card_release = true
	var fired := lo.try_fire(aim, auto_aim != Vector2.ZERO)
	w.card_release = false
	if fired and full and CardRankSix.mech(w, "overflow_rail"):
		var s := lo.shooter()
		if s != null:
			s.fire(w, aim, false, 1.0, deg_to_rad(Tuning.card_rail_overflow_deg))
	w.card_charge = 0.0
	return fired
