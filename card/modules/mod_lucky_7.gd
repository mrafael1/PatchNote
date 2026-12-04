extends CardModule
## LUCKY 7 (LOOT, M74): a pure luck giver. It does nothing of its own: it changes the luck draws
## of the OTHER modules, and only through CardGame.luck_roll (Gold's reel, the Booster's silver
## or gold card, a crate's content, the Locked room's cache). No counter, no icon on the other
## widgets: its own plate blinks once when it improved a draw.
## Ejected: draws are plain again.
## States (read by CardGame.luck_roll): PROTOTYPE each draw is rolled twice and the better result
## kept; 1.0 also no dud result (no skull); OVERCLOCKED every draw is its jackpot.
## M77d EVOLVED (Evolve overclocked): every lucky draw happens TWICE where a second result means
## something (CardGame.luck_again, asked by the module that draws; a second red "7" pops there):
##   Gold          the reel spins twice: two results, both paid (two pops)
##   Crates        a crate's content is drawn twice, both given
##   Booster       a pack deals one more card (its silver / gold drawn too)
##   Locked room   the cache's bits (and a rich cache's extra) are paid twice
##   Bank          crypto mines two bits instead of one
##   Mutation      the cleared room's bounty is drawn and paid twice
##   (no module)   every kill's heart chance is drawn twice (M77d review: so it does something
##                 alone; a module never needs another), a second hit drops a second heart
## Single-result draws stay single (one thing comes out): the gun's rarity tier, the elite's and the
## cache's epic chance, Path's hand.

var improved := 0            ## draws it made better
var twice := 0               ## M77d: draws that happened twice (evolved)
var _blink_until := -1.0


## M77d evolved: a draw happened a second time.
func on_twice() -> void:
	twice += 1
	_blink_until = RunState.real_time() + 0.45


## A draw came out better because of it.
func on_improved() -> void:
	improved += 1
	_blink_until = RunState.real_time() + 0.45


func blinking() -> bool:
	return RunState.real_time() < _blink_until


func widget_state() -> Dictionary:
	return {"blink": blinking(), "level": state}
