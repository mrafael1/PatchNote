class_name LookBeats
extends Node
## M62a (PLAN v10 0.10.2 "Assets branch" A1-A3): the look's beats over a look chapter's asks
## (FlowAsks). A1 is fork_look's card row (PIXEL, MINIMAL and SPLAT "not built yet"). A pick of
## Pixel lands the look (A2): the chapter's `land` cues are added to the SessionRunner with their
## times moved to the pick's moment (the specimen, then every enemy so far, the player and its
## shots, the map, the frame and the chat, with 1.7.1's bugs, and a few enemies to see it in a
## fight), and the next ask waits until they have all fired and the arena is empty (`busy`, the
## FlowAsks blocker). A3 is fork_like: "yes" keeps it; "no" asks fork_look again, now with FLAT
## (its again option) and Pixel marked current. Pixel again lands it again, faster (`reland`),
## and A3 follows; FLAT takes the look off and ends A3. The chapter ships the last look picked.
##
## Answers are inputs: every decision here follows the answers and their ticks only, never the
## look itself, so `--skins=off` plays the same run. Skins is told what to draw (presentation).

const LOOK_FORK := &"fork_look"
const LIKE_FORK := &"fork_like"

signal landing_started(again: bool)

var asks: FlowAsks
var session_runner: SessionRunner
var session: SessionDef
var lands := 0              ## landings started in this chapter (the first one plays `land`)
var _cues: Array[Cue] = []  ## the landing's cues, as added to the runner


func _ready() -> void:
	if asks != null:
		asks.answered.connect(_on_answered)
		asks.blocker = busy


## True while the landing's cues are still to fire (the next ask waits; FlowAsks also waits for
## the arena to empty).
func busy() -> bool:
	if session_runner == null:
		return false
	return _cues.any(func(c: Cue) -> bool: return not session_runner.cue_done(c))


func _on_answered(f: Fork, c: Change) -> void:
	if c == null or c.take == null:
		return
	if f.id == LOOK_FORK:
		match c.take.id:
			&"pixel":
				_land()
				if lands > 1:
					asks.again(LIKE_FORK)   # A3 again after a new landing
			&"flat":
				Skins.drop_look()   # the flat dev desktop; nothing more to ask
	elif f.id == LIKE_FORK and c.take.id == &"no":
		asks.again(LOOK_FORK)   # A1 again: the row comes back, with FLAT


## A2: the look lands, piece by piece, from now (the goal clock).
func _land() -> void:
	lands += 1
	var again := lands > 1
	Skins.land_pixel()
	if session_runner == null or session == null:
		return
	if again:
		session_runner.rearm_skin()
	var t0 := session_runner.genre.session_clock() if session_runner.genre != null else 0.0
	_cues.clear()
	for c in session.land_cues(again):
		c.value += t0
		if session_runner.add_cue(c):
			_cues.append(c)
	landing_started.emit(again)
