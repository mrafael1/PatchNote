class_name FlowAsks
extends Node
## M61 (PLAN v10 0.10.1 rule 5, 0.10.3 "Asks are safe", "Answers are inputs"): a flow chapter's
## asks, live in the sim. A flow chapter's forks (late_forks first, then `fork` and `more_forks`)
## are not a debrief any more: when the chapter's goal is reached (its clear set dead: an empty
## arena) the RunLoop asks holds_end() and the ending waits while the asks run, one at a time:
## OPEN_TICKS after the arena empties the first opens (the AI says the question; ChoiceRow shows
## the cards; the player roams), an answer lands on a sim tick (answer(): applied at this node's
## next physics tick, a human's confirm and a tool's alike), the take's line is said, NEXT_TICKS
## later the next ask opens, END_TICKS after the last the chapter may end. Nothing spawns while an
## ask runs (the spawner is held off). Every wait is in unpaused sim ticks, so a tool that answers
## a fixed TOOL_TICKS after each ask opens replays exactly. The picks are shipped when the chapter
## is done (Main.flow_next -> CampaignDB.complete), as a debrief's were.

signal ask_opened(fork: Fork)
signal ask_closed(fork: Fork, pick: Change)

const OPEN_TICKS := 60    ## the arena empty -> the first ask opens (1 s of sim)
const NEXT_TICKS := 45    ## an answer -> the next ask
const END_TICKS := 30     ## the last answer -> the chapter's ending may end it
## Tools and bots answer this many unpaused ticks after an ask opens (run_hash, bot_runs, tests).
const TOOL_TICKS := 120

const IDLE := &"idle"     ## the chapter plays
const WAIT := &"between"  ## between asks (or before the first)
const OPEN := &"open"     ## an ask is up
const DONE := &"done"     ## nothing (more) to ask: the ending may end the chapter

var session: SessionDef
var session_runner: SessionRunner
var spawner: Spawner
var state: StringName = IDLE
var fork: Fork             ## the open ask, or null
var open_ticks := 0        ## unpaused ticks the open ask has been up
var picks: Array[Change] = []
## One entry per answered ask (telemetry): {fork, pick, open_s, previews}.
var asked: Array[Dictionary] = []
var previews := 0          ## cards expanded on the open ask (ChoiceRow, via note_preview)
var _wait := 0
var _pending := -1
var _spawner_was := true
var _question: Line   ## the open ask's question as queued (dropped if still unsaid at the answer)


## The forks still to ask here, in order: not answered in the save, not picked here, each one's
## requires_forks answered or picked first.
func due_forks() -> Array[Fork]:
	var out: Array[Fork] = []
	if session == null:
		return out
	var ids: Array[StringName] = CampaignDB.late_forks(session)
	ids.append_array(session.asked_forks())
	for id in ids:
		var f := ChangeDB.get_fork(id)
		if f == null or f.is_answered() or _picked(id) or out.has(f) or f.changes().is_empty():
			continue
		var ready := true
		for r in f.requires_forks:
			var rf := ChangeDB.get_fork(r)
			if rf != null and not rf.is_answered() and not _picked(r):
				ready = false
		if ready:
			out.append(f)
	return out


func _picked(fork_id: StringName) -> bool:
	return picks.any(func(c: Change) -> bool: return c.fork == fork_id)


func next_fork() -> Fork:
	var due := due_forks()
	return due[0] if not due.is_empty() else null


## The RunLoop's question when the chapter's goal is reached: true while the ending must wait
## (the asks begin now, or run). False when there is nothing (more) to ask.
func holds_end() -> bool:
	match state:
		IDLE:
			if next_fork() == null:
				state = DONE
				return false
			_begin()
			return true
		WAIT, OPEN:
			return true
	return false


## The asks run (between the first and the end): no ending, no cap.
func holding() -> bool:
	return state == WAIT or state == OPEN


func is_open() -> bool:
	return state == OPEN


## Answers the open ask with option `index`, on the next tick. False when none is open, the index
## is not an option, or an answer is already waiting.
func answer(index: int) -> bool:
	if state != OPEN or fork == null or _pending >= 0 or index < 0 or index >= fork.changes().size():
		return false
	_pending = index
	return true


## Answers the open ask with the option whose id is `change_id` (tools' --answer=).
func answer_id(change_id: StringName) -> bool:
	if fork == null:
		return false
	var options := fork.changes()
	for i in options.size():
		if options[i].id == change_id:
			return answer(i)
	return false


func note_preview() -> void:
	previews += 1


func _begin() -> void:
	state = WAIT
	_wait = OPEN_TICKS
	if spawner != null:
		_spawner_was = spawner.enabled
		spawner.enabled = false   # nothing spawns while an ask runs
	# The chapter's debrief lines (its won lines) are said as the arena empties: no debrief now.
	if session_runner != null:
		session_runner.drop_queued()   # the kill lines are stale now: the set is dead
		for l in Line.passing(session.debrief_lines(), CampaignDB.line_context(session, &"won",
				session_runner.hits)):
			session_runner.say(l)


func _physics_process(_delta: float) -> void:
	match state:
		OPEN:
			if _pending >= 0:
				var i := _pending
				_pending = -1
				_apply(i)
				return
			open_ticks += 1
		WAIT:
			_wait -= 1
			if _wait > 0:
				return
			var f := next_fork()
			if f == null:
				_finish()
				return
			_open(f)


func _open(f: Fork) -> void:
	state = OPEN
	fork = f
	open_ticks = 0
	previews = 0
	if session_runner != null:
		_question = Line.make(f.question, &"thinking")
		session_runner.say_next(_question)   # next, before older lines
	ask_opened.emit(f)


func _apply(index: int) -> void:
	var f := fork
	var c: Change = f.changes()[index]
	picks.append(c)
	asked.append({"fork": String(f.id), "pick": String(c.id),
			"open_s": snappedf(open_ticks / float(Engine.physics_ticks_per_second), 0.01), "previews": previews})
	RunState.log_event(&"ask_answered", {"fork": String(f.id), "pick": String(c.id)})
	fork = null
	state = WAIT
	if session_runner != null:
		session_runner.unqueue(_question)   # answered before it was said: the cards asked it
		if c.take != null and c.take.line != "":
			session_runner.say_next(Line.make(c.take.line, &"happy"))
	var more := next_fork() != null
	if not more and session_runner != null:   # the chapter's after_pick lines follow its last pick
		for l in Line.passing(session.after_pick_lines(), CampaignDB.line_context(session, &"won", session_runner.hits)):
			session_runner.say(l)
	_wait = NEXT_TICKS if more else END_TICKS
	ask_closed.emit(f, c)


func _finish() -> void:
	state = DONE
	if spawner != null:
		spawner.enabled = _spawner_was


## The first pick, or null (CampaignDB.complete's `pick`).
func first_pick() -> Change:
	return picks[0] if not picks.is_empty() else null


## The picks after the first (CampaignDB.complete's `more_picks`).
func more_picks() -> Array[Change]:
	return picks.slice(1)
