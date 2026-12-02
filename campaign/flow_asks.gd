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

##
## M62a (PLAN v10 0.10.2 A1-A3): an ask can come back. again() asks a fork once more in the same
## chapter (after A3's "no", the look row again; the fork's again_options, FLAT, show only then);
## `blocker` (LookBeats.busy: the look still landing) and any enemy left hold the next ask, so an
## ask still opens only on an empty arena with nothing about to spawn; an option `unbuilt` shows
## as a card that cannot be picked. `answered` fires on the answer's tick, before the next ask is
## decided (LookBeats queues the next one there). The chapter ships each fork's last pick, minus
## the `like` answers (shipped_picks).
##
## M63a (PLAN v10 0.10.2 G1-G2): an `order` fork (G2, "where do we start?") puts its options in
## an order: each answer places one and the fork is asked again with the rest (4 cards, then 3,
## then 2), the last one left placed by itself; every place ships, in order. titles() names the
## cards that read better than their change (G1's genres in capitals, G2's genre card after the
## genre picked).

##
## M64.3 (PLAN v10.1 0.11.2): a chapter's `pre_forks` are asked at its start (begin_pre), before it
## plays: the arena is empty, nothing spawns and the chapter's clock is held (its cues wait) until
## the last of them is answered; then the chapter plays and its end asks (if any) come at its goal.
## again() works the same in both phases (the last ask's rework). The HUD passes' answers
## (`hud_pass` changes) ship nothing, as `like` answers.

signal ask_opened(fork: Fork)
signal ask_closed(fork: Fork, pick: Change)
signal answered(fork: Fork, pick: Change)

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
## M62a: the open ask's cards, in order (its fork's options; the again options only when it is
## asked again). answer(i) and the ChoiceRow index these.
var options: Array[Change] = []
## M62a: () -> bool; true holds the next ask (LookBeats: the look is still landing). Unset: never.
var blocker := Callable()
## M64.6 (PLAN v10.3 0.15.1 item 4): () -> bool; true while the open ask cannot be answered yet (the
## dash lesson inside P3): answer() refuses and open_ticks does not count, so a tool answers TOOL_TICKS
## after it lets go. Unset: never.
var hold_answer := Callable()
## M64.6: () -> bool, asked once nothing is left to ask (not in the pre phase); true holds the
## chapter's end (FLAT's dash lesson, where P3 would have been). Unset: never.
var finish_hold := Callable()
## M62b: the last answer -> the chapter may end (END_TICKS; LookBeats gives A6's closing line time).
var end_ticks := END_TICKS
## M62b: the last answer drops the lines still queued (a look chapter's landing chatter), so its take
## line and its after_pick line (A6) are said before the chapter ends. Presentation only.
var close_fresh := false
var _again: Array[Fork] = []
var _skipped := {}  ## M62b: fork id -> true: not asked in this chapter (skip())
var _times := {}   ## fork id -> times opened in this chapter
var _reworks := {}  ## M64.4: fork id -> true: asked again by a rework (again(id, true))
var _wait := 0
var _pending := -1
var _pending_many: Array[int] = []   ## M64.9: a many fork's picks waiting for the next tick
## M64.9: the last answer's picks (a many fork's whole set; else the one pick). Main's chat row reads it.
var last_answer: Array[Change] = []
var _spawner_was := true
var _question: Line   ## the open ask's question as queued (dropped if still unsaid at the answer)
## M64.3: the pre phase runs (the chapter's pre_forks, before it plays).
var pre := false
const CLOCK_OWNER := &"flow_asks"
signal pre_done


## The forks still to ask here, in order: not answered in the save, not picked here, each one's
## requires_forks answered or picked first.
func due_forks() -> Array[Fork]:
	var out: Array[Fork] = []
	if session == null:
		return out
	var ids: Array[StringName] = []
	if pre:
		ids.append_array(session.pre_forks)   # M64.3: the start's asks
	else:
		ids = CampaignDB.late_forks(session)
		ids.append_array(session.end_forks())
	for id in ids:
		var f := ChangeDB.get_fork(id)
		if f == null or f.is_answered() or _picked(id) or out.has(f) or f.changes().is_empty() or _skipped.has(id):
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
	if not _again.is_empty():
		return _again[0]
	var due := due_forks()
	return due[0] if not due.is_empty() else null


## M62a: asks fork `fork_id` once more in this chapter, before the forks still due (A3's "no":
## the look row again). False for an unknown fork or one already queued.
func again(fork_id: StringName, rework := false) -> bool:
	var f := ChangeDB.get_fork(fork_id)
	if f == null or _again.has(f):
		return false
	_again.append(f)
	if rework:
		_reworks[fork_id] = true
	return true


## M64.4: fork `fork_id` is asked again here as a rework (the last ask's answer, HudBeats): its pass
## was answered before, in this chapter or an earlier one (P3 is answered in the look's chapter and
## reworked in the show's), so it asks its again_question and opens with every piece where it is.
func is_rework(fork_id: StringName) -> bool:
	return _reworks.has(fork_id) or times_asked(fork_id) > 1


## M62b: fork `fork_id` is not asked in this chapter (A1's FLAT: no look, so no HUD to place).
## Queued again() asks of it are dropped too.
func skip(fork_id: StringName) -> void:
	_skipped[fork_id] = true
	for i in range(_again.size() - 1, -1, -1):
		if _again[i].id == fork_id:
			_again.remove_at(i)


## M62b: the forks skip() took out of this chapter, sorted (Main.flow_debrief_due owes none of them).
func skipped() -> Array[StringName]:
	var ids: Array = _skipped.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	var out: Array[StringName] = []
	out.assign(ids)
	return out


## M62a: how many times fork `fork_id` was opened in this chapter (the open one counted).
func times_asked(fork_id: StringName) -> int:
	return int(_times.get(fork_id, 0))


## M62a: the cards fork f shows now: its options, the again options only once it was asked here.
func choices(f: Fork) -> Array[Change]:
	var out: Array[Change] = []
	if f == null:
		return out
	var asked_before := times_asked(f.id) > (1 if fork == f else 0)
	for c in f.changes():
		if c.id in f.again_options and not asked_before:
			continue
		if f.order and picks.has(c):
			continue   # M63a (G2): an order fork's cards already placed are gone from its row
		if f.series and (SaveGame.has_shipped(c.id) or picks.has(c)):
			continue   # M64.9: a series fork's cards already placed (an earlier chapter's) are gone too
		out.append(c)
	return out


## M63a (PLAN v10 0.10.2 G2): an order fork's options not placed yet in this chapter, in order.
func order_left(f: Fork) -> Array[Change]:
	var out: Array[Change] = []
	for c in f.changes():
		if not picks.has(c):
			out.append(c)
	return out


## M63a: the names the open ask's cards show where a card's own would not do: change id -> title.
## G1's genre cards in capitals (ARCADE / AUTO / SURVIVAL); G2's genre card named after the genre
## picked (in this chapter, or the save's fork_path answer): YOUR GENRE before one is.
func titles() -> Dictionary:
	var out := {}
	for c in options:
		if title_of(c) != ChoiceCard.title_of(c):
			out[c.id] = title_of(c)
	return out


## M63a: the name change c's card shows (titles()); the chat's `you>` row says it too.
func title_of(c: Change) -> String:
	if c == null:
		return ""
	if c.kind == &"path" or c.kind == &"tryout":   # M64.9: the tryouts' cards too
		return ChoiceCard.title_of(c).to_upper()
	if c.kind == &"order" and c.take != null and c.take.id == &"genre":
		var g := genre_pick()
		if g != null:
			return ChoiceCard.title_of(g).to_upper()
	return ChoiceCard.title_of(c)


## M63a: the genre this chapter picked, else the save's (fork_path), else null.
func genre_pick() -> Change:
	var c := last_pick(&"fork_path")
	if c != null:
		return c
	var f := ChangeDB.get_fork(&"fork_path")
	return f.answer() if f != null else null


## M62a: the open ask's cards that can be picked (not `unbuilt`), in order.
func pickable() -> Array[Change]:
	var out: Array[Change] = []
	for c in options:
		if not c.unbuilt:
			out.append(c)
	return out


## M62a: the open ask's question (the fork's again_question once it was asked before here).
func question_of(f: Fork) -> String:
	if f.again_question != "" and is_rework(f.id):
		return f.again_question   # M64.4: a rework asks its again question in any chapter
	if session != null and session.questions.has(String(f.id)):
		return String(session.questions[String(f.id)])   # M63a: the chapter's own voice (G1)
	return f.question


## M62a: the last pick of fork `fork_id` in this chapter, or null (the row marks it CURRENT).
func last_pick(fork_id: StringName) -> Change:
	for i in range(picks.size() - 1, -1, -1):
		if picks[i].fork == fork_id:
			return picks[i]
	return null


## M62a: the marks the open ask's cards wear (ChoiceRow): change id -> "current" (the last pick
## of this fork here) or "unbuilt" (not built yet: it cannot be picked).
func marks() -> Dictionary:
	var out := {}
	var cur := last_pick(fork.id) if fork != null else null
	for c in options:
		if c.unbuilt:
			out[c.id] = &"unbuilt"
		elif cur != null and c == cur:
			out[c.id] = &"current"
	return out


## M62a: what the chapter ships: each fork's last pick, in the order the forks were first
## answered, `like` answers left out (A3 judges the look; only the look is saved). Equal to
## `picks` when nothing was asked twice and nothing is a like (B6).
func shipped_picks() -> Array[Change]:
	var out: Array[Change] = []
	for c in picks:
		if c.kind == &"like" or c.kind == &"hud_pass":   # M64.3: the HUD passes ship nothing
			continue
		if c.kind == &"order" or _keeps_all(c):
			out.append(c)   # M63a (G2): every place of an order fork ships, in the player's order
			continue   # M64.9: and every pick of a many or series fork (the enemies, the tryouts)
		var at := -1
		for i in out.size():
			if out[i].fork == c.fork:
				at = i
		if at >= 0:
			out[at] = c
		else:
			out.append(c)
	return out


## M64.9: change c's fork ships every pick (Fork.many, Fork.series), not only its last one.
static func _keeps_all(c: Change) -> bool:
	var f := ChangeDB.fork_of(c)
	return f != null and (f.many or f.series)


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


## M64.3 (0.11.3, "a save resumes at the pass it was in"): answers this chapter already gave before
## the player left it (Main reads them from the save): they count as picked, nothing is replayed.
func restore(list: Array[Change]) -> void:
	for c in list:
		if c != null and not picks.has(c):
			picks.append(c)


## M64.3 (0.11.2): the chapter's pre_forks start now (Main, once the chapter is built): the first
## opens OPEN_TICKS later, the spawner and the chapter's clock are held until the last is
## answered. False (nothing done) when none is due (FLAT skipped them, or there are none).
func begin_pre() -> bool:
	if session == null or session.pre_forks.is_empty() or state != IDLE:
		return false
	pre = true
	if next_fork() == null:
		pre = false
		return false
	state = WAIT
	_wait = OPEN_TICKS
	if spawner != null:
		_spawner_was = spawner.enabled
		spawner.enabled = false
	_hold_clock(true)
	return true


func _hold_clock(on: bool) -> void:
	var g: Variant = session_runner.genre if session_runner != null else null
	if g != null and is_instance_valid(g) and (g as Object).has_method(&"hold_session_clock"):
		(g as Object).call(&"hold_session_clock", CLOCK_OWNER, on)


func _finish_pre() -> void:
	pre = false
	state = IDLE
	if spawner != null:
		spawner.enabled = _spawner_was
	_hold_clock(false)
	pre_done.emit()


func is_open() -> bool:
	return state == OPEN


## Answers the open ask with option `index`, on the next tick. False when none is open, the index
## is not an option, or an answer is already waiting. M64.9: on a `many` fork it picks that one card.
func answer(index: int) -> bool:
	if state != OPEN or fork == null or _pending >= 0 or index < 0 or index >= options.size():
		return false
	if options[index].unbuilt:
		return false   # M62a: a "not built yet" card cannot be picked
	if answer_held():
		return false   # M64.6: the dash lesson runs inside P3
	_pending = index
	_pending_many = [] as Array[int]
	return true


## M64.9 (PLAN v10.5 0.15.4 item 2): answers the open `many` ask with every option in `indices` (1 to
## all of them, each once; ChoiceRow's CONFIRM, a tool's list), on the next tick, in option order.
## False as answer() is, or when the fork is not `many` or the list is empty or holds a bad index.
func answer_many(indices: Array[int]) -> bool:
	if state != OPEN or fork == null or not fork.many or _pending >= 0 or indices.is_empty() or answer_held():
		return false
	var list: Array[int] = []
	for i in indices:
		if i < 0 or i >= options.size() or options[i].unbuilt or list.has(i):
			return false
		list.append(i)
	list.sort()
	_pending = list[0]
	_pending_many = list
	return true


## M64.9: answer_many by change ids (tools' --answer=fork_enemy=a,b). False if any id is not a card.
func answer_ids(change_ids: Array) -> bool:
	var list: Array[int] = []
	for id: Variant in change_ids:
		var at := -1
		for i in options.size():
			if options[i].id == StringName(String(id)):
				at = i
		if at < 0:
			return false
		list.append(at)
	return answer_many(list)


## Answers the open ask with the option whose id is `change_id` (tools' --answer=).
func answer_id(change_id: StringName) -> bool:
	if fork == null:
		return false
	for i in options.size():
		if options[i].id == change_id:
			return answer(i)
	return false


## M64.6: the open ask cannot be answered yet (hold_answer).
func answer_held() -> bool:
	return hold_answer.is_valid() and bool(hold_answer.call())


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
				var many := _pending_many.duplicate()
				_pending = -1
				_pending_many = [] as Array[int]
				_apply(i, many)
				return
			if answer_held():
				return   # M64.6: the open ask's clock waits for the dash lesson
			open_ticks += 1
		WAIT:
			if _blocked():
				_wait = maxi(_wait, OPEN_TICKS)   # M62a: the arena empty and the act over a second first
				return
			_wait -= 1
			if _wait > 0:
				return
			var f := next_fork()
			if f == null:
				if pre:
					_finish_pre()
				elif not (finish_hold.is_valid() and bool(finish_hold.call())):   # M64.6: FLAT's dash lesson
					_finish()
				return
			_open(f)


## M62a (0.10.3 "Asks are safe"): the next ask waits while the blocker holds (the look landing) or
## anything hostile is left (a landing's few enemies). B6 empties its arena first: never blocked.
func _blocked() -> bool:
	# M64.3: the start's asks (pre) wait for the lines being said only: the chapter's own cues are
	# held with its clock, so a blocker that waits for them (ItemBeats.busy) would never let go.
	if pre:
		if session_runner != null and session_runner.speaking():
			return true
	elif blocker.is_valid() and bool(blocker.call()):
		return true
	if session_runner != null and session_runner.glitching():
		return true   # M64: a glitch is never on screen with an ask
	return RunLoop.enemies_left() > 0


func _open(f: Fork) -> void:
	state = OPEN
	fork = f
	_again.erase(f)
	_times[f.id] = times_asked(f.id) + 1
	options = choices(f)
	open_ticks = 0
	previews = 0
	# M64.16 (owner: no "which one do we explore first"): a fork with an auto_order is never shown:
	# it is answered here, on this tick, with the first of its order still on offer. No question, no
	# ask_opened / ask_closed (nothing presents it, no tool sees it); `answered` fires as for any answer.
	var auto := auto_index(f)
	if auto >= 0:
		_apply(auto, [] as Array[int], true)
		return
	if session_runner != null:
		_question = Line.make(question_of(f), &"thinking")
		session_runner.say_next(_question)   # next, before older lines (M64.4: the cards wait for it)
	ask_opened.emit(f)


## M64.16: the option an auto_order fork takes now (its order's first one still on offer), -1: asked.
func auto_index(f: Fork) -> int:
	if f == null or f.auto_order.is_empty():
		return -1
	for c in f.placing_order():
		var i := options.find(c)
		if i >= 0 and not options[i].unbuilt:
			return i
	return -1


func _apply(index: int, many: Array[int] = [], auto := false) -> void:
	var f := fork
	var c: Change = options[index]
	last_answer = [] as Array[Change]
	if many.size() > 1:   # M64.9: a many fork's whole set, in option order (c is the first)
		for i in many:
			picks.append(options[i])
			last_answer.append(options[i])
	else:
		picks.append(c)
		last_answer.append(c)
	var pick_ids: Array[String] = []
	for p in last_answer:
		pick_ids.append(String(p.id))
	asked.append({"fork": String(f.id), "pick": ",".join(pick_ids),
			"open_s": snappedf(open_ticks / float(Engine.physics_ticks_per_second), 0.01), "previews": previews})
	RunState.log_event(&"ask_answered", {"fork": String(f.id), "pick": ",".join(pick_ids)})
	fork = null
	options = []
	state = WAIT
	if f.order:   # M63a (G2): the next place is asked with the rest; the last one left is implied
		var left := order_left(f)
		if left.size() > 1:
			again(f.id)
		elif left.size() == 1:
			picks.append(left[0])
	if f.series:   # M64.9: the last genre left to try is placed by itself with the second pick
		var rest := choices(f)
		if rest.size() == 1 and f.changes().size() > 1:
			picks.append(rest[0])
	answered.emit(f, c)   # M62a: LookBeats lands the look or queues the next ask here
	var more := next_fork() != null
	if session_runner != null:
		if not auto:
			session_runner.unqueue(_question)   # answered before it was said: the cards asked it
		if not more and close_fresh and not pre:
			session_runner.drop_queued()   # M62b: the chapter's last word is said now, not after the backlog
		if c.take != null and c.take.line != "":
			session_runner.say_next(Line.make(c.take.line, &"happy"))
	if not more and session_runner != null and not pre:   # the chapter's after_pick lines follow its last pick
		# M62b: their `answer:` conditions see this chapter's picks too (each fork's last one), not
		# yet in the save (A6's line differs after Pixel and after FLAT).
		var ctx := CampaignDB.line_context(session, &"won", session_runner.hits)
		var shipped: Array = (ctx.get("shipped", []) as Array).duplicate()
		for p in shipped_picks():
			shipped.append(String(p.id))
		ctx.shipped = shipped
		for l in Line.passing(session.after_pick_lines(), ctx):
			session_runner.say(l)
	_wait = NEXT_TICKS if more else (END_TICKS if pre else end_ticks)
	if not auto:
		ask_closed.emit(f, c)


func _finish() -> void:
	state = DONE
	if spawner != null:
		spawner.enabled = _spawner_was


## The first shipped pick, or null (CampaignDB.complete's `pick`; M62a: of shipped_picks()).
func first_pick() -> Change:
	var s := shipped_picks()
	return s[0] if not s.is_empty() else null


## The shipped picks after the first (CampaignDB.complete's `more_picks`).
func more_picks() -> Array[Change]:
	return shipped_picks().slice(1)
