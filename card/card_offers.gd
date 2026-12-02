class_name CardOffers
extends RefCounted
## M71b (PLAN 0.16): when the AI offers a module and which one. Only after a cleared room:
## after the first, then every second one. Never a slotted module. The pick is drawn from the
## stream it is given (RunState.pick_rng), two draws an offer whatever happens; a room that
## went badly can then turn it into a reactive one (hits taken: see attacks coming, or slow
## time; a slow clear: more firepower). The flavour (plain, "untested", reactive) is in the
## line only: no risk is attached yet.

const REACT_HITS := "You keep getting hit. Want to see\nattacks coming?"
const REACT_SLOW := "That took a while. Want\nmore firepower?"
const REACT_TIME := "Too fast for you? I can\nslow it all down."
const FULL := "Card's full. Which one goes?"
const LINES := {
	"anticipation": ["Clean room. Want to see\nwhat's coming?", "Untested build: it shows\nattacks early. Try it?"],
	"booster": ["Clean room. Want\nsome packs?", "Untested build: kills make\npacks. Try it?"],
	"gold": ["Feeling lucky? Gold bugs,\ngold reel.", "Untested build: everything\nturns gold. Risky."],
	"level_up": ["Clean room. Want\nto level up?", "Untested build: bugs drop\nXP. Try it?"],
	"slow_motion": ["Trade your dash for\nslow motion?", "Untested build: time on\na leash. No dash."],
	"time_reload": ["Want magazines? Time the\nreload, get hot rounds.", "Untested build: timed\nreloads. Try it?"],
}

var cleared := 0             ## rooms cleared this run
var made: Array[String] = [] ## every module offered, in order
var debug_at := 0            ## the F1 aid's place in the list


## True if the room just cleared (the `cleared`-th) brings an offer.
static func due(cleared_n: int) -> bool:
	var first := Tuning.card_offer_first
	return cleared_n == first or (cleared_n > first and (cleared_n - first) % maxi(1, Tuning.card_offer_every) == 0)


## A room was cleared: the offer it brings ({} none): {id, flavour, line}. `hits`: hits the
## player took in it; `seconds`: how long it took.
func room_cleared(card: GameCard, hits: int, seconds: float, rng: RandomNumberGenerator) -> Dictionary:
	cleared += 1
	if not due(cleared):
		return {}
	return make(card, hits, seconds, rng)


func make(card: GameCard, hits: int, seconds: float, rng: RandomNumberGenerator) -> Dictionary:
	var cands: Array[String] = []
	for id in CardModules.ids():
		if not card.has(id):
			cands.append(id)
	# Both draws happen whatever the room was like: the stream stays in step.
	var roll := rng.randi_range(0, 9999)
	var untested := rng.randf() < 0.4
	if cands.is_empty():
		return {}
	var id := cands[roll % cands.size()]
	var flavour := "untested" if untested else "plain"
	var line := String(LINES[id][1 if untested else 0])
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
	return {"id": id, "flavour": flavour, "line": line}


## The F1 aid: the next module not slotted, in the list's order, no draw.
func debug_next(card: GameCard) -> Dictionary:
	var ids := CardModules.ids()
	for i in ids.size():
		var id := ids[(debug_at + i) % ids.size()]
		if not card.has(id):
			debug_at = (debug_at + i + 1) % ids.size()
			return {"id": id, "flavour": "plain", "line": String(LINES[id][0])}
	return {}
