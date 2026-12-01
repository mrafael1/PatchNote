class_name BoosterPack
extends RefCounted
# path:arsenal
## Arsenal's booster pack (M50.1a, Arsenal depth design 2; M50.6: weapon rarity): up to 3
## weapon cards drawn from RunState.pack_rng. Every pack draws EXACTLY DRAWS numbers in a fixed
## order (card 1, 2, 3: an epic roll then an id roll), whatever the hand or the pool, so two runs
## whose hands differ keep the same stream position and the bot probes stay paired by seed.
## A roll that is not needed is drawn and ignored (card 1's two always). Never draws anything
## else (PLAN 1.4).
##
## M50.6: every card gives +1 rank (a new one joins at rank 1). A card's rarity is its weapon's
## (WeaponDef.rarity: common, rare; a fused weapon is epic) and sets only how often it shows
## and its frame.
##
## Candidates: the live pool (PathRunner.offer_pool) plus the held aimed cards, one per id:
## held -> `upgrade` (+1), not held -> `new` (rank 1). Passives are not in a pack yet (none is
## reachable on Arsenal before S11). Weights: the taste's, x Tuning.pack_rare_weight for a rare
## weapon, x Tuning.pack_held_weight for a held one.
## Guarantees: G1 card 1 is a held card (the most-fired; ties slot order); G2' (M50.2a) a pack
## never shows an id twice: a card slot with no unshown id left adds no card (a one-weapon pool
## shows 1 card, a two-weapon pool on a full hand 2); G3 with room in the hand card 2 is a new
## weapon when one exists; G4 a weapon a full-hand `give` queued is card 2, a new card at the
## give's rank (test-only since M50.2b, below).
##
## M50.6 (epic): card 2 and card 3 each roll PathDef.epic_chance for an EPIC card, a ready-made
## fusion (epic_ids: built, not held, both parents in the pool or the hand, neither parent
## inside another held fusion), at most one a pack and never card 1; the caller passes `epics`
## only once the `fusion` basic is live. It arrives at FUSE_RANK or more (epic_card): holding
## both parents it is the hand-made fuse of the two, holding one it takes that card's slot and
## keeps its rank when higher (kind `absorb`), holding neither it is a `new` card (a full hand
## goes through the replace step).
##
## M50.1b (fusion): a held fusion's parent ids fold into the fused id (one candidate: a parent's
## card feeds the fusion). G1 prefers the lower-ranked half of a held recipe pair (one half
## below FUSE_RANK) over the most-fired card. G5: fuse_option() is the pack's 4th choice when
## the hand is a built recipe pair with both at FUSE_RANK or more (the caller checks the
## `fusion` basic). After FUSE the same pack stays open: recompute() rebuilds its cards for
## the new hand (a pure function, nothing drawn).

const DRAWS := 6
## M50.1b: both halves of a recipe pair need this rank to fuse (owner, 2026-11-25).
const FUSE_RANK := 4
const RARE := &"rare"
const COMMON := &"common"
const EPIC := &"epic"   ## M50.6: a fused weapon's tier
## M64.7 (PLAN v10.3 0.15.1 item 8): a pack's tier on the stack. Tuning.pack_merge_at plain packs
## melt into a GOLD one, as many gold into a PLATINUM one (the top: it only stacks).
const PLAIN := 0
const GOLD := 1
const PLAT := 2
const TIER_NAMES: Array[String] = ["pack", "gold", "platinum"]
const TIER_TAGS: Array[String] = ["", "GOLD", "PLAT"]


## M64.8 (PLAN v10.4 0.15.3 item 2): gold melts on into platinum only under the rule a future
## roguelike augment turns on (WorldRules.pack_platinum); in the campaign gold is the top tier.
static func platinum_on() -> bool:
	return RunState.rules != null and RunState.rules.pack_platinum


## M64.10: how many packs of one tier melt into one of the next (Tuning.pack_merge_at, at least 2).
## Pure (the dock's gold gauge reads it: the next pack melts merge_at() - 1 waiting plain ones).
static func merge_at() -> int:
	return maxi(2, Tuning.pack_merge_at)


## M64.7: the ranks one pick of a `tier` pack gives (+1, Tuning's +3 / +5); a new card joins at it.
static func tier_gain(tier: int) -> int:
	match tier:
		GOLD:
			return maxi(1, Tuning.pack_gold_gain)
		PLAT:
			return maxi(1, Tuning.pack_plat_gain)
	return 1


## M64.7: a gold or platinum card's top tag, "GOLD · +3" / "PLAT · +5" ("" for a plain pack's).
static func tier_tag(tier: int) -> String:
	if tier <= PLAIN or tier >= TIER_TAGS.size():
		return ""
	return "%s · +%d" % [TIER_TAGS[tier], tier_gain(tier)]


## M64.7 (the mockup's chips): one chip per tier that holds packs, best first: {tier, n, dots: the
## packs toward the next merge (plain and gold; -1 for platinum, the top), of: Tuning.pack_merge_at,
## tag: "PACK" / "GOLD" / "PLAT"}. Pure data (the dock and the flat hand draw it).
static func stack_chips(tiers: PackedInt32Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var at := maxi(2, Tuning.pack_merge_at)
	for t in range(mini(tiers.size(), 3) - 1, -1, -1):
		if tiers[t] > 0:
			var top := PLAT if platinum_on() else GOLD   # M64.8: no dots past the top tier
			out.append({"tier": t, "n": tiers[t], "dots": tiers[t] if t < top else -1, "of": at,
					"tag": "PACK" if t == PLAIN else TIER_TAGS[t]})
	return out


## M64.7: the stack in words, best first ("1 plat · 2 gold · 2 packs"; plain alone: "2 packs" as
## before M64.7; "" when empty).
static func stack_label(tiers: PackedInt32Array) -> String:
	var parts := PackedStringArray()
	for ch in stack_chips(tiers):
		var n := int(ch.n)
		match int(ch.tier):
			PLAT:
				parts.append("%d plat" % n)
			GOLD:
				parts.append("%d gold" % n)
			_:
				parts.append("%d pack%s" % [n, "" if n == 1 else "s"])
	return " · ".join(parts)


## The pack for `loadout` on path `def`. `give` (G4): {} or {id, rank}. `epics` (M50.6): the
## epic rolls count (the caller's `fusion` basic). Card dictionaries: {id, rank (the rank it
## gives), from (the held rank, 0 for new), kind (upgrade | new | absorb), rarity, title, gain,
## text}; an `absorb` card adds `absorbs` (the held parent ids it melts, 1 or 2).
## test-only (M50.2b: G4 retired, the runner passes {}): a full-hand give opens the give step.
## M64.7: `tier` (PLAIN, GOLD, PLAT): every card gives tier_gain ranks (a new one joins at it) and
## carries `pack_tier`; a gold or platinum pack weighs a rare weapon Tuning.pack_tier_rare_weight and
## shows at least one rare (the last card that is not card 1 becomes the rare the last id roll
## picks, when a rare candidate is left); a platinum pack with its epic rolls live shows at least one
## epic (the same slot, the fusion picked by rolls[3]). `gift`: the show's free pack, NEW cards at
## rank 1 only (no held card, no epic; an empty one falls back to a plain draw). Still exactly DRAWS
## numbers, in the same order: a plain pack draws as before.
static func draw(loadout: Loadout, def: PathDef, pool: Array[StringName], give: Dictionary,
		rng: RandomNumberGenerator, taste: Taste, epics := false, tier := PLAIN, gift := false) -> PickOffer:
	var rolls: Array[float] = []
	for i in DRAWS:
		rolls.append(rng.randf())
	var gain := tier_gain(tier)
	var rare_w := Tuning.pack_rare_weight if tier == PLAIN else Tuning.pack_tier_rare_weight
	var chance := def.epic_chance if def != null and epics and not gift else 0.0
	var fusions: Array[StringName] = []
	if chance > 0.0 or (tier == PLAT and epics):
		fusions = epic_ids(loadout, pool)
	var offer := PickOffer.new()
	offer.pack = true
	offer.tier = tier
	offer.line = def.pick_line if def != null else "Pack. Pick one."
	offer.max_slots = loadout.max_slots
	for w in loadout.slots:
		offer.hand.append({"id": w.def.id, "title": w.def.title, "rank": w.rank})
	var cands := candidates(loadout, pool)
	if gift:
		var news := cands.filter(func(c: Dictionary) -> bool: return c.kind == &"new")
		if not news.is_empty():
			offer.gift = true
			cands = news
	# G1: card 1 is a held card (M50.1b: the lower half of a recipe pair first). Never an epic.
	# M64.7: the gift has none (its cards are all new).
	var first: StringName = &""
	if not offer.gift:
		first = recipe_low_half(loadout)
		if first == &"":
			first = most_fired(loadout)
		if first == &"":
			for c: Dictionary in cands:
				if c.kind == &"upgrade":
					first = c.id
					break
	if first != &"":
		offer.cards.append(card(loadout, first, gain))
	var rest := cands.filter(func(c: Dictionary) -> bool: return c.id != first)
	# Card 2: G4, else G3, else any.
	var given: StringName = give.get("id", &"")
	if given != &"" and loadout.holder(given) == null and WeaponDB.has(given):
		offer.cards.append(give_card(loadout, given, int(give.get("rank", 1))))
		rest = rest.filter(func(c: Dictionary) -> bool: return c.id != given)
	else:
		var from := rest
		if not loadout.hand_full():
			var news2 := rest.filter(func(c: Dictionary) -> bool: return c.kind == &"new")
			if not news2.is_empty():
				from = news2
		_take(offer, loadout, from, rest, rolls[2], rolls[3], chance, fusions, taste, gain, rare_w)
	# Card 3.
	_take(offer, loadout, rest, rest, rolls[4], rolls[5], chance, fusions, taste, gain, rare_w)
	if tier > PLAIN:
		_guarantee(offer, loadout, rest, rolls, fusions, tier, gain, epics)
		for c: Dictionary in offer.cards:
			c["pack_tier"] = tier
	return offer


## M64.7: a gold or platinum pack's promise, with no extra draw: platinum (its epic rolls live) shows
## an epic, else (or gold) a rare. The card to change is the last one that is not card 1 (a 1-card
## pack gets a second card instead); the rare is the one rolls[5] picks among the rare candidates
## left in `rest`, the epic the one rolls[3] picks among `fusions`. Nothing to promise: no change.
static func _guarantee(offer: PickOffer, loadout: Loadout, rest: Array, rolls: Array[float],
		fusions: Array[StringName], tier: int, gain: int, epics: bool) -> void:
	var at := offer.cards.size() - 1 if offer.cards.size() >= 2 else offer.cards.size()
	if tier == PLAT and epics:
		if offer.cards.any(is_epic):
			return
		if not fusions.is_empty():
			var e := epic_card(loadout, fusions[mini(int(rolls[3] * fusions.size()), fusions.size() - 1)], gain)
			if at < offer.cards.size():
				offer.cards[at] = e
			else:
				offer.cards.append(e)
			return
	if offer.cards.any(func(c: Dictionary) -> bool: return c.get("rarity") in [RARE, EPIC]):
		return
	var rares := rest.filter(func(c: Dictionary) -> bool: return c.get("rarity") == RARE)
	if rares.is_empty():
		return
	var r: Dictionary = rares[mini(int(rolls[5] * rares.size()), rares.size() - 1)]
	var rc := card(loadout, r.id, gain)
	if at < offer.cards.size():
		offer.cards[at] = rc
	else:
		offer.cards.append(rc)


## One card slot. M50.6: an epic card when its roll is under `chance`, a fusion is eligible and
## the pack shows none yet (the id roll picks it; `rest` is untouched). Else one card from
## `from` by weight (removed from `rest`), or no card when `from` is empty (G2').
## M64.7: `gain` ranks a card (its pack's tier), `rare_w` a rare weapon's weight.
static func _take(offer: PickOffer, loadout: Loadout, from: Array, rest: Array, epic_roll: float,
		id_roll: float, chance: float, fusions: Array[StringName], taste: Taste, gain := 1,
		rare_w := -1.0) -> void:
	if epic_roll < chance and not fusions.is_empty() and not offer.cards.any(is_epic):
		offer.cards.append(epic_card(loadout, fusions[mini(int(id_roll * fusions.size()), fusions.size() - 1)], gain))
		return
	if from.is_empty():
		return
	var pick := weighted(from, id_roll, taste, rare_w)
	var id: StringName = from[pick].id
	offer.cards.append(card(loadout, id, gain))
	for i in rest.size():
		if rest[i].id == id:
			rest.remove_at(i)
			break


## M50.6: card `c` is an epic card (a ready-made fusion, not a held fusion's +1).
static func is_epic(c: Dictionary) -> bool:
	return c.get("rarity") == EPIC and c.get("kind") != &"upgrade"


## M50.6: the fusions a pack may show as an epic card, sorted by id (as Strings: WeaponDB's
## order): built, not held, each parent in `pool` or held, and no parent inside another held
## fusion (its cards already feed that one).
static func epic_ids(loadout: Loadout, pool: Array[StringName]) -> Array[StringName]:
	var out: Array[StringName] = []
	for f in WeaponDB.fusions():
		if f.built_in != "" or f.parents.size() != 2 or loadout.held(f.id) != null:
			continue
		var ok := true
		for p in f.parents:
			var pd := WeaponDB.get_weapon(p)
			var at := loadout.holder(p)
			if pd == null or pd.is_passive() or (at != null and at.def.id != p) or (at == null and not p in pool):
				ok = false
		if ok:
			out.append(f.id)
	return out


## M50.6: the epic card for fusion `id`. Both parents held: the hand-made fuse of the two (the
## average, rounded up), never below FUSE_RANK. One held: it takes that card's slot and keeps
## its rank when higher. Neither: a new card at FUSE_RANK (a full hand: the replace step).
## M64.7: from a gold or platinum pack it arrives at its tier's gain at least (platinum: rank 5).
static func epic_card(loadout: Loadout, id: StringName, at_least := 1) -> Dictionary:
	var f := WeaponDB.get_weapon(id)
	var held_parents: Array[StringName] = []
	var parts: Array[String] = []
	var names: Array[String] = []
	var sum := 0
	var top := 0
	for p in f.parents:
		var pd := WeaponDB.get_weapon(p)
		names.append(pd.title if pd != null else String(p))
		var w := loadout.held(p)
		if w != null and w in loadout.slots:
			held_parents.append(p)
			parts.append("%s %d" % [w.def.title, w.rank])
			sum += w.rank
			top = maxi(top, w.rank)
	var rank := FUSE_RANK
	var kind: StringName = &"new"
	# M50.7: the epic card names its recipe as a fusion ("fusion of Shotgun + Laser; replaces a card").
	var recipe := "fusion of %s" % " + ".join(names)
	var gain := recipe + ("; joins your hand" if not loadout.hand_full() else "; replaces a card")
	if held_parents.size() == 2:
		rank = maxi(FUSE_RANK, ceili(sum / 2.0))
		kind = &"absorb"
		gain = "fuses your %s" % " + ".join(parts)
	elif held_parents.size() == 1:
		rank = maxi(FUSE_RANK, top)
		kind = &"absorb"
		gain = recipe + "; takes your %s's slot" % parts[0]
	rank = loadout.cap(maxi(rank, at_least))
	var title := "%s %d" % [f.title, rank]
	var c := {"id": id, "rank": rank, "from": 0, "kind": kind, "rarity": EPIC, "title": title, "gain": gain,
			"text": "%s: %s" % [title, gain]}
	if kind == &"absorb":
		c["absorbs"] = held_parents
	return c


## The index `roll` (0..1) picks out of `cands` by cumulative weight (PickOffer's loop). M50.6:
## a held weapon weighs Tuning.pack_held_weight, a rare one Tuning.pack_rare_weight.
## M64.7: a rare one weighs `rare_w` instead when >= 0 (a gold or platinum pack's).
static func weighted(cands: Array, roll: float, taste: Taste, rare_w := -1.0) -> int:
	var weights: Array[float] = []
	var total := 0.0
	var rw := rare_w if rare_w >= 0.0 else Tuning.pack_rare_weight
	for c: Dictionary in cands:
		var w := (taste.weight_mult_raw(c.id, []) if taste != null else 1.0) \
				* (Tuning.pack_held_weight if c.kind == &"upgrade" else 1.0) \
				* (rw if c.get("rarity") == RARE else 1.0)
		weights.append(w)
		total += w
	var left := roll * total
	for i in cands.size():
		left -= weights[i]
		if left < 0.0:
			return i
	return cands.size() - 1


## One candidate per id: the held aimed cards (slot order), then the pool's.
static func candidates(loadout: Loadout, pool: Array[StringName]) -> Array:
	var out: Array = []
	var ids: Array[StringName] = []
	for w in loadout.slots:
		ids.append(w.def.id)
	ids.append_array(pool)
	var seen := {}
	for raw in ids:
		var id := fold(loadout, raw)
		if seen.has(id):
			continue
		seen[id] = true
		var w := WeaponDB.get_weapon(id)
		if w == null or w.is_passive():
			continue
		var held := loadout.held(id)
		if held != null and loadout.rank_cap > 0 and held.rank >= loadout.rank_cap:
			continue
		out.append({"id": id, "kind": &"upgrade" if held != null else &"new", "rarity": w.rarity})
	return out


## M50.1b: `id`, or the held fusion it is a parent of (its cards feed the fusion).
static func fold(loadout: Loadout, id: StringName) -> StringName:
	var w := loadout.holder(id)
	return w.def.id if w != null else id


## M50.1b: the hand's recipe pair ([a, b, fused id], slot order) when its two aimed cards are
## different base weapons whose fusion is built; [] otherwise.
static func recipe_pair(loadout: Loadout) -> Array:
	if loadout.slots.size() != 2:
		return []
	var a := loadout.slots[0].def
	var b := loadout.slots[1].def
	if a.is_fusion() or b.is_fusion():
		return []
	var f := WeaponDB.recipe(a.id, b.id)
	if f == &"" or not WeaponDB.fusion_built(f):
		return []
	return [a.id, b.id, f]


## M50.1b (G1): the lower-ranked half of the hand's recipe pair while one half is below
## FUSE_RANK (ties: slot order), else &"".
static func recipe_low_half(loadout: Loadout) -> StringName:
	var pair := recipe_pair(loadout)
	if pair.is_empty():
		return &""
	var ra := loadout.rank_of(pair[0])
	var rb := loadout.rank_of(pair[1])
	if ra >= FUSE_RANK and rb >= FUSE_RANK:
		return &""
	return pair[1] if rb < ra else pair[0]


## M50.1b: the hand is a recipe pair with both halves at FUSE_RANK or more (cheap: no texts).
static func can_fuse(loadout: Loadout) -> bool:
	var pair := recipe_pair(loadout)
	return not pair.is_empty() and loadout.rank_of(pair[0]) >= FUSE_RANK and loadout.rank_of(pair[1]) >= FUSE_RANK


## M50.1b (G5): the FUSE choice for this hand, or {} when the pair is not ready: {a, b, id,
## rank (ceili of the average), title, keeps (the 4 inherited mechanics' lines at the fused
## rank), loses (the parents' rank-6 mechanics they hold), text}.
static func fuse_option(loadout: Loadout) -> Dictionary:
	var pair := recipe_pair(loadout)
	if pair.is_empty():
		return {}
	var wa := loadout.held(pair[0])
	var wb := loadout.held(pair[1])
	if wa.rank < FUSE_RANK or wb.rank < FUSE_RANK:
		return {}
	var f := WeaponDB.get_weapon(pair[2])
	var rank := loadout.cap(ceili((wa.rank + wb.rank) / 2.0))
	var keeps: Array[String] = []
	for t: Array in WeaponCurve.traits(f, rank):
		keeps.append(WeaponTrait.make(t[0], t[1], true).describe(t[1]))
	var loses: Array[String] = []
	for w in [wa, wb]:
		var mech := WeaponCurve.mechanics(w.def)
		var lv := WeaponCurve.levels_of(w.def, w.rank)
		for i in range(2, mech.size()):
			if lv[i] > 0:
				loses.append(String(mech[i]).replace("_", " "))
	var title := "FUSE: %s %d + %s %d -> %s %d" % [wa.def.title, wa.rank, wb.def.title, wb.rank, f.title, rank]
	var text := title + "\n" + "\n".join(keeps)
	if not loses.is_empty():
		text += "\nloses: " + ", ".join(loses)
	return {"a": pair[0], "b": pair[1], "id": pair[2], "rank": rank, "title": title, "keeps": keeps,
			"loses": loses, "text": text}


## M50.1b review: on a full hand that is not a recipe pair, a NEW card that makes a built
## recipe with exactly one held card marks that card kept (`keep`: its hand index): the
## replace step names the link and lets only the other card go, so a first play cannot
## drop the partner and dead-end S9's fusion. Done for a path whose basics hold `fusion`.
static func mark_keeps(offer: PickOffer, loadout: Loadout) -> void:
	if loadout.slots.size() != 2 or not loadout.hand_full() or not recipe_pair(loadout).is_empty():
		return
	for c: Dictionary in offer.cards:
		if c.get("kind") != &"new":
			continue
		var links: Array[int] = []
		for j in 2:
			var h := loadout.slots[j].def
			if h.is_fusion():
				continue
			var f := WeaponDB.recipe(c.id, h.id)
			if f != &"" and WeaponDB.fusion_built(f):
				links.append(j)
		if links.size() == 1:
			c["keep"] = links[0]


## M50.1b: the same pack after FUSE, for the new hand: each card's id folded (a parent's card
## now feeds the fusion), its kind and text recomputed (M50.6: an epic card of the fusion just
## made is now its +1). M50.2a review (G2'): a card whose folded id is already shown is never
## added (one card per id). Nothing is drawn.
static func recompute(offer: PickOffer, loadout: Loadout) -> PickOffer:
	var out := PickOffer.new()
	out.pack = true
	out.line = offer.line
	out.max_slots = loadout.max_slots
	for w in loadout.slots:
		out.hand.append({"id": w.def.id, "title": w.def.title, "rank": w.rank})
	for c: Dictionary in offer.cards:
		var id := fold(loadout, c.id)
		if out.cards.any(func(x: Dictionary) -> bool: return x.id == id):
			continue
		var w := WeaponDB.get_weapon(id)
		if w != null and w.is_fusion() and loadout.held(id) == null:
			out.cards.append(epic_card(loadout, id))
		else:
			out.cards.append(card(loadout, id))
	return out


## The held aimed card with the most shots that can still rank up (ties: slot order).
static func most_fired(loadout: Loadout) -> StringName:
	var best: Weapon = null
	for w in loadout.slots:
		if loadout.rank_cap > 0 and w.rank >= loadout.rank_cap:
			continue
		if best == null or w.shots > best.shots:
			best = w
	return best.def.id if best != null else &""


## The card for weapon `id` (held: +1 rank; else new at rank 1). Its rarity is the weapon's.
## M64.7: `by` (a gold or platinum pack's gain): held +by, new at rank by.
static func card(loadout: Loadout, id: StringName, by := 1) -> Dictionary:
	var w := WeaponDB.get_weapon(id)
	var held := loadout.held(id)
	var rarity: StringName = w.rarity
	if held != null:
		var to := loadout.cap(held.rank + by)
		var title := "%s %d -> %d" % [w.title, held.rank, to]
		var gain := WeaponCurve.gain_text(w, held.rank, to) if held.deep() else PickOffer.card_line(w, mini(to, w.max_rank()), true)
		return {"id": id, "rank": to, "from": held.rank, "kind": &"upgrade", "rarity": rarity,
				"title": title, "gain": gain, "text": "%s: %s" % [title, gain]}
	var rank := loadout.cap(by)
	var title2 := "%s %d" % [w.title, rank]
	var gain2 := ("joins your hand" if not loadout.hand_full() else "replaces a card")
	var have := WeaponCurve.have_text(w, rank) if loadout.curve == WeaponCurve.DEEP else w.pitch
	if have != "":
		gain2 += ": " + have
	return {"id": id, "rank": rank, "from": 0, "kind": &"new", "rarity": rarity, "title": title2,
			"gain": gain2, "text": "%s: %s" % [title2, gain2]}


## M50.2b: the give step's card: weapon `id` NEW at the cue's `rank` (M50.6: its frame is the
## weapon's rarity, whatever the rank). Never drawn: nothing touches pack_rng.
static func give_card(loadout: Loadout, id: StringName, rank: int) -> Dictionary:
	var c := card(loadout, id)
	var to := loadout.cap(rank)
	if int(c.rank) != to and c.kind == &"new":
		var w := WeaponDB.get_weapon(id)
		var have := WeaponCurve.have_text(w, to) if loadout.curve == WeaponCurve.DEEP else w.pitch
		c.rank = to
		c.title = "%s %d" % [w.title, to]
		c.gain = ("replaces a card" if loadout.hand_full() else "joins your hand") + (": " + have if have != "" else "")
		c.text = "%s: %s" % [c.title, c.gain]
	return c


## A card's tags: its tier, after "NEW" for a new card: "COMMON", "NEW  RARE", "NEW  EPIC".
static func tags(c: Dictionary) -> String:
	var out: Array[String] = []
	if c.get("kind") in [&"new", &"absorb"]:
		out.append("NEW")
	out.append(String(c.get("rarity", COMMON)).to_upper())
	return "  ".join(out)
