class_name HudBeats
extends Node
## M64.3 (PLAN v10.1 0.11.1 decisions 4-5, 0.11.3): the HUD passes over a flow chapter's asks
## (FlowAsks), on the sim's side. Each pass is one ask with one answer:
##   P2  fork_hud_base    the game HUD (BOTTOM / TOP / SIDE): its CONFIRM lands the frame, the chat
##                        and the mascot (a live host lands them itself, after the transform).
##   P3  fork_hud_player  the player HUD (life, kills, dash): its CONFIRM builds every piece.
##   P4  fork_hud_genre   the genre HUD (the genre's own pieces): its CONFIRM.
##   the last ask  fork_hud_check: IT'S PERFECT ends the passes; I WANT TO REWORK A PART asks
##                 fork_hud_rework (BASE HUD / PLAYER HUD / GENRE HUD), which asks that pass again,
##                 then the last ask again.
## Where each piece sits is the player's settings (HudSetup, presentation): nothing here reads
## them. Every decision follows the answers only, so a tool that answers at its fixed ticks
## replays exactly, with or without the look drawn (`--skins=off`). With no look (FLAT, or no
## look picked yet) the passes are skipped: there is no cabinet to place a HUD in.

const BASE := &"fork_hud_base"
const PLAYER := &"fork_hud_player"
const GENRE := &"fork_hud_genre"
const CHECK := &"fork_hud_check"
const REWORK := &"fork_hud_rework"
const FORKS: Array[StringName] = [BASE, PLAYER, GENRE, CHECK, REWORK]
## M64.8: the AI's answer to IT'S PERFECT, typed in the chat by a live host (Main._on_ask_closed).
const PERFECT_LINE := "perfect. let's play."
## The rework answer's take id -> the pass it asks again.
const PASS_OF := {&"base": BASE, &"player": PLAYER, &"genre": GENRE}

var asks: FlowAsks
var session: SessionDef


func _ready() -> void:
	if asks == null:
		return
	asks.answered.connect(_on_answered)
	# A chapter that asks the passes at its start with no look in the save (FLAT): nothing to place.
	if session != null and not session.pre_forks.is_empty() and not look_on():
		skip_all(asks)


## The save has a look (the cabinet exists): its fork_look answer is a drawn look (Pixel,
## Minimal or Splat), not FLAT and not unasked.
static func look_on() -> bool:
	return drawn(CampaignDB.look_pick())


## A fork_look take id that builds the cabinet: anything but FLAT (or no answer).
static func drawn(look: StringName) -> bool:
	return look != &"" and look != &"flat"


## Session s asks any of the passes.
static func asks_passes(s: SessionDef) -> bool:
	if s == null or not s.flow:
		return false
	for f in s.asked_forks():
		if f in FORKS:
			return true
	return false


## FLAT: no pass is asked in this chapter.
static func skip_all(a: FlowAsks) -> void:
	for f in FORKS:
		a.skip(f)


func _on_answered(f: Fork, c: Change) -> void:
	if f == null or c == null or c.take == null:
		return
	match f.id:
		BASE:
			Skins.land_ui()   # a tool or a test: no transform; a live host already landed it
		PLAYER:
			HudStyle.build_all()
		CHECK:
			if c.take.id == &"rework":
				asks.again(REWORK)
		REWORK:
			var pass_id: StringName = PASS_OF.get(c.take.id, &"")
			if pass_id != &"":
				asks.again(pass_id, true)   # M64.4: a rework, even when the pass was answered in an earlier chapter
				asks.again(CHECK)
