class_name CardOffers
extends RefCounted
## M71b (PLAN 0.16): when the AI offers a module and which one. Only after a cleared room:
## after the first, then every second one. Never a slotted module. The pick is drawn from the
## stream it is given (RunState.pick_rng), two draws an offer whatever happens; a room that
## went badly can then turn it into a reactive one (hits taken: see attacks coming, or slow
## time; a slow clear: more firepower). The flavour (plain, "untested", reactive) is in the
## line only: no risk is attached yet.

## One short line the mascot says from its ledge as it throws the chip (M74f / M75; M71b.1: the
## chip and the key say the rest).
## M77b: in capitals, as every other line the mascot says in the run.
const REACT_HITS := "THIS HELPS."
const REACT_SLOW := "MORE FIREPOWER?"
const REACT_TIME := "TOO FAST?"
const FULL := "CARD'S FULL. WHICH ONE GOES?"
const PLAIN := "TRY THIS?"
const UNTESTED := "TRY THIS?"   # M77c (owner): no risk is attached yet, so no "UNTESTED BUILD."
## M85 (PLAN 0.18, owner 2026-12-06): from stage 1 (shown as STAGE 2) on, an offer can be an UPGRADE
## chip instead of a module: the player drags it onto the module of their choice, which goes one
## state up. The rule: the first offer of each such stage is one, then each later offer of the stage
## is one with Tuning.card_upgrade_offer_chance (one more pick_rng draw per offer, from stage 1 on
## only: the KEY STAGE draws as before). With nothing slotted that can go up (an empty card, or
## every module overclocked) the offer stays a module and the stage still owes its upgrade.
const UPGRADE := "upgrade"           ## the offer's id and flavour (never a module id)
const UPGRADE_LINE := "AN UPGRADE! GRAB IT."   # M89.1: the boss's core, random (was a chip to drag)
const UPGRADE_FROM := 1              ## the first stage whose offers can be upgrades (internal number)

var cleared := 0             ## rooms cleared this run
var made: Array[String] = [] ## every module offered, in order
var debug_at := 0            ## the F1 aid's place in the list
var upgraded := {}           ## M85: stage number -> true once that stage offered an upgrade
var upgrades_offered := 0    ## M85: upgrade chips offered this run (tests)
var mods_on := {}            ## M106.1: stage number -> modules offered on it
var ups_on := {}             ## M106.1: stage number -> upgrades offered on it


## M106 (owner 2026-12-09: no chip that just pops after a clear): offers ride on a CARRIER. The
## stage's fight rooms (StageRoom.NORMAL with enemies), sorted by depth then index, take an offer
## at Tuning.card_offer_first then every card_offer_every (the old clear count's rhythm, now known
## ahead: the minimap shows them). No stream.
static func mark(stage: Stage) -> void:
	var rooms: Array[StageRoom] = []
	for r in stage.rooms:
		if r.kind == StageRoom.NORMAL and not r.spawns.is_empty():
			rooms.append(r)
	rooms.sort_custom(func(a: StageRoom, b: StageRoom) -> bool: return a.depth < b.depth or (a.depth == b.depth and a.index < b.index))
	for i in rooms.size():
		rooms[i].offer = due(i + 1)


## M85: true if an offer is an UPGRADE chip (no module).
static func is_upgrade(o: Dictionary) -> bool:
	return String(o.get("flavour", "")) == UPGRADE


## True if the room just cleared (the `cleared`-th) brings an offer.
static func due(cleared_n: int) -> bool:
	var first := Tuning.card_offer_first
	return cleared_n == first or (cleared_n > first and (cleared_n - first) % maxi(1, Tuning.card_offer_every) == 0)


## A room was cleared: the offer it brings ({} none): {id, flavour, line}. `hits`: hits the
## player took in it; `seconds`: how long it took.
## M85: `stage_no` the stage it was cleared in (UPGRADE_FROM on: it may be an upgrade).
func room_cleared(card: GameCard, hits: int, seconds: float, rng: RandomNumberGenerator, stage_no := 0) -> Dictionary:
	cleared += 1
	if not due(cleared):
		return {}
	return make(card, hits, seconds, rng, stage_no)


func make(card: GameCard, hits: int, seconds: float, rng: RandomNumberGenerator, stage_no := 0) -> Dictionary:
	var cands: Array[String] = []
	for id in CardModules.ids():
		if not card.has(id):
			cands.append(id)
	# Both draws happen whatever the room was like: the stream stays in step.
	var roll := rng.randi_range(0, 9999)
	var untested := rng.randf() < 0.4
	if stage_no >= UPGRADE_FROM:
		var up_roll := rng.randf()   # M85: drawn whatever the card holds (in step)
		# M106.1 (owner playtest 2026-12-09: "stage 2 had 1 module & 2 upgrades"): before
		# Tuning.card_mods_lead_until, an upgrade comes only if the stage's modules still outnumber its
		# upgrades after it (so the first two offers of a stage are modules).
		var lead := stage_no < Tuning.card_mods_lead_until and int(ups_on.get(stage_no, 0)) + 1 >= int(mods_on.get(stage_no, 0))
		# M113.6: the mascot's upgrade is a free core, which stops at 1.0: none while no prototype is slotted.
		if not lead and not card.upgradable(CardModule.ONE).is_empty() and (not upgraded.has(stage_no) or up_roll < Tuning.card_upgrade_offer_chance):
			upgraded[stage_no] = true
			upgrades_offered += 1
			ups_on[stage_no] = int(ups_on.get(stage_no, 0)) + 1
			return {"id": UPGRADE, "flavour": UPGRADE, "line": UPGRADE_LINE}
	if cands.is_empty():
		return {}
	var id := cands[roll % cands.size()]
	var flavour := "untested" if untested else "plain"
	var line := UNTESTED if untested else PLAIN
	if hits >= Tuning.card_hits_reactive and "anticipation" in cands:
		id = "anticipation"
		flavour = "reactive"
		line = REACT_HITS
	elif hits >= Tuning.card_hits_reactive and "slow_motion" in cands:
		id = "slow_motion"
		flavour = "reactive"
		line = REACT_TIME
	elif seconds >= Tuning.card_slow_clear_s and "booster" in cands:
		id = "booster"
		flavour = "reactive"
		line = REACT_SLOW
	made.append(id)
	mods_on[stage_no] = int(mods_on.get(stage_no, 0)) + 1
	return {"id": id, "flavour": flavour, "line": line}


## The F1 aid: the next module not slotted, in the list's order, no draw.
func debug_next(card: GameCard) -> Dictionary:
	var ids := CardModules.ids()
	for i in ids.size():
		var id := ids[(debug_at + i) % ids.size()]
		if not card.has(id):
			debug_at = (debug_at + i + 1) % ids.size()
			return {"id": id, "flavour": "plain", "line": PLAIN}
	return {}
