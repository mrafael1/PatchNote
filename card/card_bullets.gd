class_name CardBullets
extends RefCounted
## M74 (owner 2026-12-03, the Booster's new idea): the bullet-mod cards. Six mods, each silver
## or gold (gold: a stronger roll of the same mod). A mod lives on the Weapon it was put on
## (Weapon.card_mods, oldest first) and shapes every shot that weapon fires: CardGame calls
## apply() on each player shot as it leaves. Pierce, ricochet and the explosive tip are the
## projectile's own fields (pierce_left, bounces_left, blast_radius); split and chain spark are
## ProjectileMods (card/mods/); the big magazine is Weapon.card_mag_scale.
## Ids are Strings and every list of them is sorted as Strings.

const IDS: Array[String] = ["big_mag", "chain", "explosive", "pierce", "ricochet", "split"]
const TITLES := {"big_mag": "BIG MAG", "chain": "CHAIN SPARK", "explosive": "EXPLOSIVE", "pierce": "PIERCE", "ricochet": "RICOCHET",
	"split": "SPLIT SHOT"}
const SplitMod := preload("res://card/mods/split_mod.gd")
const SparkMod := preload("res://card/mods/spark_mod.gd")


## 0: the weapon has no mod `id`; 1: silver; 2: gold.
static func level(w: Weapon, id: String) -> int:
	if w == null:
		return 0
	for m in w.card_mods:
		if String(m["id"]) == id:
			return 2 if bool(m["gold"]) else 1
	return 0


## Mod `id` goes on `w`, which holds `room` mods at most: the same mod is rolled again in place
## of the old one; else it fills a free place, or pushes the oldest out. M117.6: a fused gun has
## the room of every gun inside it (the mods it kept from them never get pushed out at once).
static func give(w: Weapon, id: String, gold: bool, room := 1) -> void:
	if w == null or not (id in IDS):
		return
	room = maxi(1, room) * maxi(1, w.card_parents.size())
	var before := w.magazine()
	for i in w.card_mods.size():
		if String(w.card_mods[i]["id"]) == id:
			w.card_mods.remove_at(i)
			break
	while w.card_mods.size() >= maxi(1, room):
		w.card_mods.pop_front()
	w.card_mods.append({"id": id, "gold": gold})
	var lv := level(w, "big_mag")
	w.card_mag_scale = Tuning.card_mod_mag_gold if lv == 2 else (Tuning.card_mod_mag if lv == 1 else 0.0)
	var after := w.magazine()
	if not w.reloading():
		w.mag_left = clampi(w.mag_left + maxi(0, after - before), 0, after)


## A shot of `w` just left: its mods shape it (`p` is the Projectile, not in the tree yet).
static func apply(w: Weapon, p: Node) -> void:
	if w == null or p == null or w.card_mods.is_empty():
		return
	for m in w.card_mods:
		apply_one(String(m["id"]), bool(m["gold"]), p)


## M128.1: one mod `id` (silver or gold) shapes shot `p` (apply's body; STRATEGY DECK's mod cards).
static func apply_one(id: String, gold: bool, p: Node) -> void:
	if p == null:
		return
	match id:
		"pierce":
			p.set(&"pierce_left", int(p.get(&"pierce_left")) + (2 if gold else 1))
		"ricochet":
			p.set(&"bounces_left", int(p.get(&"bounces_left")) + (2 if gold else 1))
		"explosive":
			var r := (Tuning.card_mod_blast_tiles_gold if gold else Tuning.card_mod_blast_tiles) * Tuning.TILE
			p.set(&"blast_radius", maxf(float(p.get(&"blast_radius")), r))
		"chain":
			var spark: ProjectileMod = SparkMod.new()
			spark.jumps = 2 if gold else 1
			p.call(&"add_mod", spark)
		"split":
			var split: ProjectileMod = SplitMod.new()
			split.parts = 3 if gold else 2
			p.call(&"add_mod", split)
