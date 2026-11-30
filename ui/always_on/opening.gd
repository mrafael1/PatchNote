class_name Opening
extends Node
## M60a (PLAN v10 0.10.2, "Opening"): the first thing a new player sees, before any game window:
## the chat and the blob only. Four beats:
## - O1 ALONE: the blob talks to itself, one line of OpeningDef.alone every ALONE_GAP_S once
##   the last is typed (a slow loop). Ends on the player's first Enter, whatever was typed.
## - O2 VOICE: "you> <text>", then the reply matcher's line (ReplyBuckets: a greeting, a
##   question, an insult, gibberish, silence... each its own). ASK_GAP_S after it is typed:
## - O3 ASK: "do you want to play my game?". A yes (ReplyBuckets YES, checked after NO) passes;
##   a no gets the next of no_lines and the ask again with the next ask line; anything else the
##   next of `unclear` and the ask again. Typing more in O2 gets another reply first.
## - O4 JOY: the yes lands (yes_lines); when the installer's first-run question is due (a fresh
##   install, StartScreen.first_run_due) the joy's first line follows the yes (M64.5), then the
##   AI hands over to it (`installer` lines, then
##   `installer_wanted`; GameHost asks it and calls installer_done()), so the burst that follows
##   already reads the answer; then the burst (OpeningStage.burst, reduce flashing respected)
##   and the joy lines; JOY_HOLD_S after they are typed, `reveal_wanted`: the host saves the
##   beat (DONE_BEAT), brings the game window in and S0 starts as it does today.
##
## Every line is typed into the chat (TerminalPanel.type_line); the bubble repeats it (the
## host routes TerminalPanel.voiced to the OpeningStage). Real time only (presentation: there
## is no sim yet), no RNG: every list is walked by a counter. The typed text is answered, never
## stored (`buckets` keeps the bucket names only, for tests). Tools, bots, --autostart and
## --session= never get here (StartScreen.opening_due, GameHost.opening_pending).

signal installer_wanted
signal reveal_wanted

enum Beat { ALONE, VOICE, ASK, INSTALL, JOY, DONE }

## The beat id saved when the opening is over (SaveGame.campaign_beat): a Continue never
## replays it.
const DONE_BEAT := "o4_joy"
const ALONE_GAP_S := 5.0
const ASK_GAP_S := 0.9
const HANDOVER_S := 0.5
const JOY_HOLD_S := 1.0

var def: OpeningDef
var replies: ReplyBuckets
var terminal: TerminalPanel
var stage: OpeningStage
var installer_due := false
var beat: Beat = Beat.ALONE
var counts := {}                 ## ReplyBuckets' counters (bucket -> lines given)
var alone_n := 0
var ask_n := 0
var no_n := 0
var unclear_n := 0
var buckets: Array[StringName] = []   ## the bucket of each thing typed, in order (tests)
var asks := 0                    ## asks said (tests)

var _left := -1.0                ## seconds of quiet still to wait for _then (-1: nothing waits)
var _gap := 0.0
var _then := Callable()
var _last_usec := 0


func _ready() -> void:
	name = "Opening" if name == "" else name
	process_mode = Node.PROCESS_MODE_ALWAYS
	if def == null:
		def = OpeningDef.load_default()
	if replies == null:
		replies = ReplyBuckets.load_default()
	_last_usec = Time.get_ticks_usec()


## O1 starts: the first line alone.
func begin() -> void:
	beat = Beat.ALONE
	_alone()


## The chat takes typing in O1, O2 and O3 (nothing between the yes and the window).
func wants_input() -> bool:
	return beat in [Beat.ALONE, Beat.VOICE, Beat.ASK]


## The player pressed Enter on `text` ("" for nothing typed).
func submit(text: String) -> void:
	if not wants_input():
		return
	_you(text)
	if beat == Beat.ASK:
		_answer(text)
		return
	beat = Beat.VOICE
	var b := replies.bucket_of(text)
	buckets.append(b)
	_say_src(replies.reply(text, counts))
	_after_quiet(ASK_GAP_S, _ask)


## GameHost: the installer's question was answered.
func installer_done() -> void:
	if beat == Beat.INSTALL:
		_joy(1)


## GameHost: the game window is in; the opening is over.
func finish() -> void:
	beat = Beat.DONE
	_then = Callable()
	_left = -1.0


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := (now - _last_usec) / 1000000.0
	_last_usec = now
	step(dt)


## One tick of the waits (tests call it with a chosen delta): a wait counts only while the chat
## is quiet; typing starts it over.
func step(dt: float) -> void:
	if not _then.is_valid():
		return
	if terminal != null and terminal.is_busy():
		_left = _gap
		return
	_left -= dt
	if _left <= 0.0:
		var f := _then
		_then = Callable()
		_left = -1.0
		f.call()


func _after_quiet(seconds: float, then: Callable) -> void:
	_gap = seconds
	_left = seconds
	_then = then


func _alone() -> void:
	if beat != Beat.ALONE:
		return
	_say(OpeningDef.line_of(def.alone, alone_n))
	alone_n += 1
	_after_quiet(ALONE_GAP_S, _alone)


func _ask() -> void:
	beat = Beat.ASK
	_say(OpeningDef.line_of(def.ask, ask_n))
	ask_n += 1
	asks += 1


func _answer(text: String) -> void:
	var b := replies.bucket_of(text, [ReplyBuckets.NO, ReplyBuckets.YES])
	buckets.append(b)
	if b == ReplyBuckets.YES:
		_yes()
		return
	if b == ReplyBuckets.NO:
		_say(OpeningDef.line_of(def.no_lines, no_n))
		no_n += 1
	else:
		_say(OpeningDef.line_of(def.unclear, unclear_n))
		unclear_n += 1
	_after_quiet(ASK_GAP_S, _ask)


## M64.5 (the flow review's O3/O4: "ok yes" was cut by the installer): the joy's first line
## follows the yes at once; when the installer's question is due it comes after that line, and
## the burst (which reads its answer: reduce flashing) waits for the answer, with the joy's
## other lines.
func _yes() -> void:
	for src in def.yes_lines:
		_say_src(src)
	if installer_due:
		beat = Beat.INSTALL
		if not def.joy.is_empty():
			_say_src(def.joy[0])
		for src in def.installer:
			_say_src(src)
		_after_quiet(HANDOVER_S, func() -> void: installer_wanted.emit())
		return
	_joy()


## The burst and the joy's lines from `from` on (1 after the installer: its first was said
## right after the yes).
func _joy(from := 0) -> void:
	beat = Beat.JOY
	if stage != null and is_instance_valid(stage):
		stage.burst(SaveGame.reduce_flashing())
	for i in range(from, def.joy.size()):
		_say_src(def.joy[i])
	_after_quiet(JOY_HOLD_S, func() -> void: reveal_wanted.emit())


func _you(text: String) -> void:
	if terminal != null:
		terminal.you_said(text)


func _say_src(src: String) -> void:
	if src != "":
		_say(Line.parse(src))


func _say(line: Line) -> void:
	if line != null and terminal != null:
		terminal.type_line(line)
