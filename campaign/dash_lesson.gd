class_name DashLesson
extends Node
## M64.6 (PLAN v10.3 0.15.1 items 4-5): the dash is taught in P3, the player HUD pass, on both
## roads, in free roam. The flow has no dash choice any more: fork_dash and fork_dash_aim leave it
## (kept as data; the s1_dash chapter is off the road) and the AI ships the basic dash itself.
##
## In a chapter that asks P3 (fork_hud_player) on a save with no dash yet, when P3 opens: the tray
## offers the life and the kills (HudSetup, presentation), then the AI says "oh. i forgot to tell
## you about the dash.", ships the dash (fork_dash answered with dash_classic: one patch, its own
## patch row in the chat), says "shift or right click. go on, try it." and waits for a dash (or a
## few seconds), then asks "where do you want it?" and the dash piece joins the tray (`offered`).
## P3's CONFIRM cannot be given while the lesson runs (FlowAsks.hold_answer) and its open ticks do
## not count, so a tool confirms TOOL_TICKS after the offer, as it would after any ask opened.
##
## FLAT (no look, so no cabinet and no P3): the same lesson plays where P3 would have been, once
## the chapter's asks are over and before it ends (FlowAsks.finish_hold), with a closing line in
## place of the question; the flat HUD shows the dash by itself.
##
## A save that already has a dash (an older one that picked it in the dash's chapter, grapple or
## teleport) never gets the lesson: the chapter carries its dash (CampaignDB.carried_basics). The
## lesson gives the save's own dash (Unlocks.dash_answer(): classic unless one was picked) and
## never answers fork_dash over an answer. Everything here follows the ticks, the asks and the
## player's dashes (EventBus.player_dashed, a sim signal): it replays exactly.
##
## M64.8 (PLAN v10.4 0.15.3 item 7): in a live host the lesson waits for the player to place the
## life and the kills first (`pieces_ready`, set by the cabinet's HudSetup), then PIECES_GAP more,
## or PIECES_MAX after P3 opened at the latest. Unset (tools, bots, tests, FLAT) it starts at
## LINE_AT as before, so the hashed runs do not move.

signal shipped    ## the dash just shipped (Main writes its patch row in the chat)
signal offered    ## the dash piece goes in P3's tray now (HudSetup); FLAT: the lesson is over

const PLAYER_FORK := &"fork_hud_player"
const DASH_FORK := &"fork_dash"
const BASIC := &"dash_classic"   ## the plainest dash: classic, where you move (fork_dash_aim unasked)

## Sim ticks (60 a second).
const LINE_AT := 180        ## P3 opens -> "oh. i forgot..." (the tray's life and kills first)
const LINE_AT_FLAT := 30    ## FLAT: the chapter's asks over -> "oh. i forgot..."
const SHIP_AFTER := 120     ## that line -> the dash ships
const TRY_MIN := 90         ## the ship -> the earliest the AI goes on after a dash
const AFTER_DASH := 60      ## a dash -> the AI goes on (it lets it land)
const TRY_MAX := 420        ## the ship -> the AI goes on anyway (no dash tried)
const FLAT_TAIL := 150      ## FLAT: the closing line -> the chapter may end
const PIECES_GAP := 45      ## M64.8: the life and the kills placed -> "oh. i forgot..."
const PIECES_MAX := 1500    ## M64.8: P3 opens -> the lesson starts anyway, placed or not (25 s)

const L_FORGOT := "oh. i forgot to tell you about the dash."
const L_TRY := "shift or right click. go on, try it."
const L_WHERE := "where do you want it?"
const L_FLAT := "there. it sits with the rest of your stats."

const IDLE := &"idle"
const INTRO := &"intro"
const TRY := &"try"
const TAIL := &"tail"
const DONE := &"done"

var asks: FlowAsks
var session_runner: SessionRunner
var session: SessionDef
var state: StringName = IDLE
var flat := false            ## played at the chapter's end (FLAT), not inside P3
var dashes := 0              ## the player's dashes since the ship
var _t := 0
var _dashed_at := -1
## M64.8: () -> bool, true once P3's first pieces (the life, the kills) are placed (a live host's
## HudSetup). Unset: they count as placed at once.
var pieces_ready := Callable()
var _ready_at := -1     ## M64.8: the tick the pieces were placed (or the wait gave up)
var _said_at := -1      ## M64.8: the tick "oh. i forgot..." was said


## Session s may teach the dash: a flow chapter that asks P3 and does not list the dash in its own
## basics (s2_look, an older save's look chapter, still has it). Whether it does depends on the
## save (needed()).
static func teaches(s: SessionDef) -> bool:
	return s != null and s.flow and PLAYER_FORK in s.asked_forks() and not &"dash" in s.basics


## The dash is not in this chapter yet (no carried dash, not shipped here).
static func needed() -> bool:
	return not Unlocks.has_basic(&"dash")


func _ready() -> void:
	if asks == null:
		return
	asks.ask_opened.connect(_on_ask_opened)
	asks.hold_answer = holding
	asks.finish_hold = _finish_hold
	EventBus.player_dashed.connect(_on_dashed)


func _exit_tree() -> void:
	if EventBus.player_dashed.is_connected(_on_dashed):
		EventBus.player_dashed.disconnect(_on_dashed)


## The lesson runs (P3's CONFIRM waits; FLAT: the chapter's end waits).
func holding() -> bool:
	return state != IDLE and state != DONE


## The dash piece is not offered yet: P3's CONFIRM must not show (HudSetup). True from P3's open
## on a save that needs the dash, before the lesson has even started its clock.
func holds_confirm() -> bool:
	if state == DONE:
		return false
	return holding() or (asks != null and asks.is_open() and asks.fork != null and asks.fork.id == PLAYER_FORK
			and needed() and not asks.is_rework(PLAYER_FORK))


func _on_ask_opened(f: Fork) -> void:
	if f == null or f.id != PLAYER_FORK or state != IDLE or not needed() or asks.is_rework(PLAYER_FORK):
		return
	_start(false)


## FlowAsks.finish_hold: nothing more to ask. FLAT skipped P3 (or a resumed chapter restored P3's
## answer from before the dash existed), so the lesson plays now, without the HUD step.
func _finish_hold() -> bool:
	if state == IDLE and needed() and (PLAYER_FORK in asks.skipped() or asks.last_pick(PLAYER_FORK) != null):
		_start(true)
	return holding()


func _start(at_end: bool) -> void:
	flat = at_end
	state = INTRO
	_t = 0
	_dashed_at = -1
	_ready_at = -1
	_said_at = -1
	dashes = 0
	RunState.log_event(&"dash_lesson", {"flat": flat})


func _physics_process(_delta: float) -> void:
	if state == IDLE or state == DONE:
		return
	_t += 1
	var line_at := LINE_AT_FLAT if flat else LINE_AT
	match state:
		INTRO:
			if _said_at < 0:
				# M64.8: the life and the kills placed first (a live host), PIECES_MAX at most.
				if _ready_at < 0 and (flat or not _pieces_wait() or _t >= PIECES_MAX):
					_ready_at = _t
				var gap := PIECES_GAP if not flat and pieces_ready.is_valid() else 0
				if _ready_at >= 0 and _t >= maxi(line_at, _ready_at + gap):
					_said_at = _t
					_say(L_FORGOT, &"surprised")
			elif _t >= _said_at + SHIP_AFTER:
				_ship()
		TRY:
			var tried := _dashed_at >= 0 and _t >= maxi(TRY_MIN, _dashed_at + AFTER_DASH)
			if tried or _t >= TRY_MAX:
				_offer()
		TAIL:
			if _t >= FLAT_TAIL:
				state = DONE


## The dash ships: fork_dash answered with the basic dash (one patch; never over an answer), the
## player's dash on from this tick (the save's own style), the try line.
func _ship() -> void:
	var f := ChangeDB.get_fork(DASH_FORK)
	if f != null and not f.is_answered():
		CampaignDB.answer_fork(DASH_FORK, BASIC)
	if session_runner != null:
		session_runner.give_dash(Unlocks.dash_answer())
	else:
		RunState.add_basic(&"dash")
	RunState.log_event(&"dash_shipped", {"style": String(Unlocks.dash_answer())})
	state = TRY
	_t = 0
	_dashed_at = -1
	shipped.emit()
	_say(L_TRY, &"happy")


func _offer() -> void:
	_t = 0
	if flat:
		state = TAIL
		_say(L_FLAT, &"proud")
	else:
		state = DONE
		_say(L_WHERE, &"thinking")
	offered.emit()


## M64.8: the lesson still waits for P3's first pieces to be placed.
func _pieces_wait() -> bool:
	return pieces_ready.is_valid() and not bool(pieces_ready.call())


func _on_dashed() -> void:
	if state != TRY:
		return
	dashes += 1
	if _dashed_at < 0:
		_dashed_at = _t


func _say(text: String, mood: StringName) -> void:
	if session_runner != null:
		session_runner.say(Line.make(text, mood))
