extends CardModule
## LUCKY 7 (LOOT, M74): a pure luck giver. It does nothing of its own: it changes the luck draws
## of the OTHER modules, and only through CardGame.luck_roll (Gold's reel, the Booster's silver
## or gold card, a crate's content, the Locked room's cache). No counter, no icon on the other
## widgets: its own plate blinks once when it improved a draw.
## Ejected: draws are plain again.
## States (read by CardGame.luck_roll): PROTOTYPE each draw is rolled twice and the better result
## kept; 1.0 also no dud result (no skull); OVERCLOCKED every draw is its jackpot.

var improved := 0            ## draws it made better
var _blink_until := -1.0


## A draw came out better because of it.
func on_improved() -> void:
	improved += 1
	_blink_until = RunState.real_time() + 0.45


func blinking() -> bool:
	return RunState.real_time() < _blink_until


func widget_state() -> Dictionary:
	return {"blink": blinking(), "level": state}
