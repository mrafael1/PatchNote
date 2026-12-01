class_name LookBeats
extends Node
## M62a (PLAN v10 0.10.2 "Assets branch" A1-A3): the look's beats over a look chapter's asks
## (FlowAsks). A1 is fork_look's card row (PIXEL, MINIMAL and SPLAT "not built yet"). A pick of
## Pixel lands the look (A2): the chapter's `land` cues are added to the SessionRunner with their
## times moved to the pick's moment (the specimen, then every enemy so far, the player and its
## shots, the map, with 1.7.1's bugs, and a few enemies to see it in a fight; M64.2: not the
## frame, the chat or the mascot, which Skins holds until the game HUD pass, so the look lands
## inside the flat dev desktop), and the next ask waits until they have all fired and the arena is empty (`busy`, the
## FlowAsks blocker). A3 is fork_like: "yes" keeps it; "no" asks fork_look again, now with FLAT
## (its again option) and Pixel marked current. Pixel again lands it again, faster (`reland`),
## and A3 follows; FLAT takes the look off and ends A3. The chapter ships the last look picked.
##
## M62b (A4-A6): then the HUD. A4 is fork_hud's row (ON THE PLAYER / PANEL / CORNER PLATE, each
## card playing the shared `hud` tape with its style drawn over it). A pick lands that style (A5):
## HudStyle.land hides every piece and the chapter's `hud_land` cues build them one at a time
## (health, then the dash or the ammo, then the count) around a few enemies; then fork_hud_keep:
## "keep it, or try another?". Keep ends it (A6: the chapter's after_pick line closes the branch);
## another asks fork_hud again (the current style marked) and the new pick lands faster
## (`hud_reland`), then the keep ask again. FLAT at A1 skips the HUD asks: there is no cabinet to
## place a HUD in, and today's flat HUD stays.
##
## M64.3 (PLAN v10.1 0.11.1 decision 4): the look chapters no longer ask fork_hud or fork_hud_keep:
## after A3 come P2 (fork_hud_base) and P3 (fork_hud_player), the HUD passes (HudBeats; the
## cabinet's HudSetup shows them). The M62b code below stays for an older chapter that asks them.
##
## Answers are inputs: every decision here follows the answers and their ticks only, never the
## look itself, so `--skins=off` plays the same run. Skins and HudStyle are told what to draw
## (presentation).

const LOOK_FORK := &"fork_look"
const LIKE_FORK := &"fork_like"
const HUD_FORK := &"fork_hud"
const KEEP_FORK := &"fork_hud_keep"

## M62b (A6): the chapter's last answer -> its end, 4 s of roaming: the closing line (after_pick,
## toward the other branch) is said in the chapter, before the next one swaps in (a non-flow next
## chapter gets no carried line).
const CLOSE_TICKS := 240

signal landing_started(again: bool)
signal hud_landing_started(style: StringName, again: bool)

var asks: FlowAsks
var session_runner: SessionRunner
var session: SessionDef
var lands := 0              ## landings started in this chapter (the first one plays `land`)
var hud_lands := 0          ## M62b: HUD landings started (the first one plays `hud_land`)
var _cues: Array[Cue] = []  ## the landing's cues, as added to the runner


func _ready() -> void:
	if asks != null:
		asks.answered.connect(_on_answered)
		asks.blocker = busy
		asks.end_ticks = CLOSE_TICKS
		asks.close_fresh = true


## True while the landing's cues are still to fire (the next ask waits; FlowAsks also waits for
## the arena to empty).
func busy() -> bool:
	if session_runner == null:
		return false
	if lands == 0 and not session_runner.at_cues_done():
		return true   # M64.9 (PLAN v10.5 0.15.4 item 1): the chapter's own lines (S3's breathing) come first
	return _cues.any(func(c: Cue) -> bool: return not session_runner.cue_done(c))


func _on_answered(f: Fork, c: Change) -> void:
	if c == null or c.take == null:
		return
	if f.id == LOOK_FORK:
		match c.take.id:
			&"pixel", &"minimal", &"splat":   # M66: Minimal lands the same way, piece by piece (M67: Splat too)
				_land(c.take.id)
				if lands > 1:
					asks.again(LIKE_FORK)   # A3 again after a new landing
			&"flat":
				Skins.drop_look()   # the flat dev desktop; nothing more to ask
				asks.skip(HUD_FORK)     # M62b: no look, no cabinet: no HUD to place
				asks.skip(KEEP_FORK)
				HudBeats.skip_all(asks)   # M64.3: nor the HUD passes
	elif f.id == LIKE_FORK and c.take.id == &"no":
		asks.again(LOOK_FORK)   # A1 again: the row comes back, with FLAT
	elif f.id == HUD_FORK:
		# M64.2 (PLAN v10.1 0.11.1 decision 4): the frame, the chat and the mascot land with the game
		# HUD pass. A live game landed them at the layout answer (HudSetup, just before this ask's
		# cards); a tool, a bot or a test, which sees no layout cards, lands them here. Presentation.
		Skins.land_ui()
		_land_hud(c.take.id)
		if hud_lands > 1:
			asks.again(KEEP_FORK)   # "keep it, or try another?" again after a new landing
	elif f.id == KEEP_FORK and c.take.id == &"no":
		asks.again(HUD_FORK)   # A4 again, the current style marked


## A2: the look lands, piece by piece, from now (the goal clock). M66: `look` is the picked take
## (pixel or minimal); the cues are the chapter's, whichever look lands.
func _land(look: StringName = &"pixel") -> void:
	lands += 1
	var again := lands > 1
	Skins.land_look(look)
	if session_runner == null or session == null:
		return
	if again:
		session_runner.rearm_skin()
	# M66: the landing's `answer:` cues see the look being landed (not shipped yet), so Pixel and
	# Minimal each say their own line.
	_add_cues(session.land_cues(again), ["look_" + String(look)])
	landing_started.emit(again)


## M62b (A5): the HUD style `style` lands, piece by piece, from now: every piece hidden, then the
## chapter's `hud_land` cues (or `hud_reland`, faster, after "try another") build them.
func _land_hud(style: StringName) -> void:
	hud_lands += 1
	var again := hud_lands > 1
	HudStyle.land(style)
	if session_runner == null or session == null:
		return
	_add_cues(session.hud_land_cues(again))
	hud_landing_started.emit(style, again)


## The cues, their times moved to now on the goal clock, added to the runner (the ones whose
## condition holds); `busy` waits for them.
func _add_cues(list: Array[Cue], picked: Array = []) -> void:
	var t0 := session_runner.genre.session_clock() if session_runner.genre != null else 0.0
	_cues.clear()
	for c in list:
		c.value += t0
		if session_runner.add_cue(c, picked):
			_cues.append(c)
