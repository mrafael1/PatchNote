class_name ItemBeats
extends Node
## M63b (PLAN v10 0.10.2 "Gameplay branch" G3-G5): a gameplay item's beats over its chapter's asks
## (FlowAsks), made by Main for an item chapter (SessionDef.item). The chapter's own cues play the
## build-up: G3 each new enemy alone, one after the other's death; G4 the walls growing in; G5 each
## dash in turn (`dash` cues). The first ask opens only once every `at` cue has fired and the arena is
## empty (`busy`, the asks' blocker), so the cards never cover a try still running.
##
## An answer lands what it picked at once, in the chapter: a dash pick is the player's dash from
## that tick (RunState.dash_try; the aim pick likewise), a layout pick builds in live (the genre's
## try_layout: its first part's walls grow in around the player). Then the answer's own cues
## (SessionDef.answer_cues: the walk through the new layout, the shifting room moving) are added to
## the SessionRunner with their times moved to the answer's moment, and the next ask (or the
## chapter's end) waits for them. The pick ships with the chapter (Main.flow_next), as every flow
## chapter's does.
##
## Answers are inputs: everything here follows the cues and the answers' ticks only.

const DASH_FORK := &"fork_dash"
const AIM_FORK := &"fork_dash_aim"
const LAYOUT_FORK := &"fork_layout"

signal answer_landed(fork: Fork, pick: Change)

var asks: FlowAsks
var session_runner: SessionRunner
var session: SessionDef
var _cues: Array[Cue] = []   ## the answer's cues, as added to the runner


func _ready() -> void:
	if asks != null:
		asks.answered.connect(_on_answered)
		asks.blocker = busy
		asks.end_ticks = LookBeats.CLOSE_TICKS   # the closing line is said in the chapter (as A6's)
		asks.close_fresh = true


## True while the chapter's script (its `at` cues: the tries) or the last answer's cues are still to
## fire. FlowAsks also waits for the arena to empty.
func busy() -> bool:
	if session_runner == null:
		return false
	if not session_runner.at_cues_done() or session_runner.speaking():
		return true   # M63c: an ask opens only once the lines before it are said
	return _cues.any(func(c: Cue) -> bool: return not session_runner.cue_done(c))


func _on_answered(f: Fork, c: Change) -> void:
	if c == null or c.take == null:
		return
	var genre := session_runner.genre if session_runner != null else null
	match f.id:
		DASH_FORK:
			if session_runner != null:
				session_runner.give_dash(c.take.id)
		AIM_FORK:
			if session_runner != null:
				session_runner.give_dash(&"", c.take.id)
		LAYOUT_FORK:
			var set := c.take.preset as StageSet
			if genre == null or set == null or not genre.has_method(&"try_layout") \
					or not bool(genre.call(&"try_layout", set)):
				push_warning("ItemBeats: %s does not build" % c.id)
	_add_cues(session.answer_cue_list(c.id) if session != null else [] as Array[Cue])
	answer_landed.emit(f, c)


## The cues, their times moved to now on the goal clock, added to the runner (the ones whose
## condition holds); `busy` waits for them.
func _add_cues(list: Array[Cue]) -> void:
	if session_runner == null:
		return
	var t0 := session_runner.script_clock()   # M63c: the clock the cues read
	_cues.clear()
	for c in list:
		c.value += t0
		if session_runner.add_cue(c):
			_cues.append(c)
