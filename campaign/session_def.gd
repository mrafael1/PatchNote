class_name SessionDef
extends Resource
## One scripted development session of the campaign (PLAN v8 1.1), in
## campaign/sessions/<id>.tres. It says what the build has, what the player must do,
## what the AI says and does, and what ships when it is done. The shell runs whatever
## the campaign says; it never names a session.
##
## Lines and cues are plain text (Line.parse, Cue.parse), so they can be edited for
## tone in the inspector or the .tres without sub-resources.

const SURVIVE := &"survive"   ## won once the goal clock reaches goal_value seconds
const KILLS := &"kills"       ## won at goal_value kills; time_limit > 0 ends it "stopped"
const STOP := &"stop"         ## the AI ends it at goal_value seconds ("stopped")
## More and more enemies (the cues) until you go down: going down is the expected end
## (the debrief offers Next, not Retry). Still standing at goal_value seconds: "stopped".
const OVERRUN := &"overrun"
## PLAN v9 1.2 (stubs in M43: never end on the clock; "not built yet" in campaign data).
const STAGES := &"stages"     ## won when the stage set's last part clears (M50)
const BOSS := &"boss"         ## won when the boss's HP reaches 0 (M49)
## M47.6c1 (PLAN v9.4 0.8, design 2.6): endings instead of goals.
## The session's fixed set is dead: the spawner spent `enemy_total`, no `at` / `kills` spawn
## cue is still to fire and no enemy is alive (won). `time_limit` > 0 is a hidden cap (stopped).
const CLEAR := &"clear"
## The script is done (every `at` cue fired, no event running, no edit pending or timed-live),
## then `end_after` game seconds pass (stopped). The spawner goes quiet for that tail when the
## session has a budget.
const SCRIPT := &"script"
const GOALS: Array[StringName] = [SURVIVE, KILLS, STOP, OVERRUN, STAGES, BOSS, CLEAR, SCRIPT]
## The kinds `ends` may list (M47.6c1).
const ENDINGS: Array[StringName] = [CLEAR, SCRIPT]
const FORK_ENEMY := &"fork:fork_enemy"
## M47.6b: `chat`'s one value (the session whose beat ships the dev-chat).
const CHAT_UPGRADE := &"upgrade"
## The path ids a `path` field may name (PLAN v9 1.5; PathDB has Auto from M45a).
const PATHS: Array[StringName] = [&"arsenal", &"auto", &"survival"]
const STAGE_SETS_DIR := "res://levels/stages/"

@export var id: StringName
@export var stage := 1
@export var title := ""

@export_group("Build")
## The game's basics this build has (Unlocks.CAMPAIGN_BASICS): movement, shooting,
## dash, enemies, level, health, hits, version.
@export var basics: Array[StringName] = []
## Enemy archetypes that may spawn; "fork:fork_enemy" is the save's answer to that fork.
@export var enemies: Array[StringName] = []
@export var arena: ArenaDef   ## null: arena_0
## The spawn preset (as a StageDef's): multipliers on the spawner's rate and its cap
## (Tuning.max_enemies). S2 dodges a few chasers with no gun: a low cap.
@export var spawn_rate := 1.0
@export var spawn_cap := 1.0
## M64.15 (owner: the Auto tryout spawns quicker): path id -> the spawn_rate on that path ({} =
## spawn_rate on every path), as enemy_total_by_path. Each value > 0.
@export var spawn_rate_by_path: Dictionary[StringName, float] = {}
## M64.15 (owner: no hot-reload step between S2 and S3): the swap into this session prints no
## "$ hot-reload game" row in the chat (the glitch still covers the fresh arena). A restart prints its
## own row as before. Presentation only.
@export var quiet_start := false
## The look take ("punchy", "clean", "arcade") at tier 1; "" is tier 0 (squares).
## PLAN v9 1.2: also "fork:<id>" (the answer's take) and an "@<tier>" suffix (look_spec()).
@export var look := ""
## PLAN v9 1.2 (M43: validated; their runtimes come later, "not built yet" in the data).
## The path: "" = Stage 1's plain gun, "fork:fork_path" or a path id (M45a).
@export var path: StringName = &""
## The weapons this session may hand out (M44).
@export var weapons: Array[StringName] = []
## M50.3c: the weapons (and Auto's extras) the AI announced in earlier sessions: in the
## path's live pool from the start, so offers may hold them with no new line. Each is one of
## `weapons` or a path's offer_pool_extra. Empty (every session before S10): nothing.
@export var known: Array[StringName] = []
## "" = the single arena; a stage set id or "fork:<id>" (goal stages, M50).
@export var stages: StringName = &""
## "" = today's corner text, or "fork:<id>" (M51).
@export var hud: StringName = &""
## A boss id or "fork:<id>"; needed by goal boss (M49).
@export var boss: StringName = &""
## No Move on, hints and help (goal boss needs it; M49).
@export var checkpoint := false
## Allows `path` cues (S7 only).
@export var tryout := false
## Archetype -> weight; empty = today's Tuning chances (first used M50). M51: a variant id
## (shielder, sniper, swarm) spawns its base with its data and pack.
@export var spawn_weights: Dictionary = {}
## M51 (PLAN v9 3.1, S11's breather): a level in parts' spawn-rate factor per part, on top of
## spawn_rate; empty = 1.0 for every part. Set: one value > 0 per part of the stage set.
@export var part_rate := PackedFloat32Array()
## The player's HP never goes below this in this session (WorldRules.hp_floor; 0 = none).
@export var hp_floor := 0
## M48b (PLAN 1.7.1, D1): the code-drawn art this session wears: "" keeps whatever the
## command line or F10 chose (no look by default), "pixel" puts on Pixel (Skins.apply_session).
## Not the legacy `look` (the juice take, whose presets M48a never made for Pixel).
@export var skin: StringName = &""
## M48b: "all" (every id drawn from the start) or "manual" (nothing until `skin` cues
## reveal it: S9's transformation). Manual needs a skin.
@export var look_reveal: StringName = &"all"
## M48b (D10): the spawner stays silent for this long (s of spawner time) before its first
## wave (S9's specimen moment). 0 = today.
@export var spawn_after := 0.0
## M48b (D8): after a `skin enemies` cue, each new enemy id met says the next of these
## lines (in order, wrapping) as it is drawn in. Lines (Line syntax).
@export var reveal_lines: PackedStringArray = []

@export_group("Goal")
@export var goal: StringName = SURVIVE
@export var goal_value := 60.0
@export var time_limit := 0.0
## M47.2 (owner G14a): path id -> the goal_value on that path ({} = goal_value on every
## path; S8 Survival survives 90 s). Not on a tryout (a swap never rescales) or a
## pathless session; a kills goal is still multiplied by the path's kill_goal_mult.
@export var goal_by_path: Dictionary[StringName, float] = {}
## M47.6c1 (design 2.6): more than one ending ([clear, script]: whichever comes first); empty =
## the goal alone. `goal` stays the primary kind for older readers and must be listed.
@export var ends: Array[StringName] = []
## M47.6c1: a `script` ending's quiet tail, game seconds after the script is done.
@export var end_after := 5.0
## M47.6c1: a `clear` ending's spawner budget (the spawner's own draws; spawn cues add theirs on
## top). -1 = unlimited (every session that does not clear).
@export var enemy_total := -1
## M47.6d2 (design 3, S8 / S9): path id -> the enemy_total on that path ({} = enemy_total on every
## path), as goal_by_path: a clear session's fixed set per path. Not on a tryout or a pathless
## session; each value >= 0.
@export var enemy_total_by_path: Dictionary[StringName, int] = {}
## M47.6d2 (design 2.7): this session always starts at the arena's player_start (S9: its
## specimen is placed from it), never at a spot carried from the session before.
@export var fresh_start := false

@export_group("The AI")
## The mascot has a body (false before fork_mascot is answered).
@export var face := false
@export var intro: PackedStringArray = []
@export var cues: PackedStringArray = []
@export var debrief: PackedStringArray = []
## M47.6a (PLAN v9.4, 0.8): what the AI types in the chat at the play gate, before the
## session's sim starts (Line syntax). Empty: the campaign's before_play_default.
@export var before_play: PackedStringArray = []
## M47.7a (PLAN v9.5, 0.9.1): the session starts on its own. The host still holds it at tick 0
## and types before_play, but opens no play gate: it releases GameHost.AUTO_START_DELAY after
## the chat stops typing. A boot or Continue into it (the first session excepted) and a move
## on after a death still gate.
@export var auto_start := false
## M47.6a: said in the bubble the moment a `script` end window opens (used from M47.6c1).
## "" = nothing said.
@export var end_line := ""
## M47.6b (PLAN v9.4 0.8, design 2.8): &"upgrade" on the session whose beat ships the dev-chat
## (S2): after its patch rows the terminal becomes the chat. &"" elsewhere. One session at most
## (CampaignDB.problems); a save past it opens on the chat (CampaignDB.chat_style()).
@export var chat: StringName = &""
## M60b (PLAN v10 0.10.3, "Beats and chapters", "Never frozen"): a chapter of the one flow (the
## basics, B1-B6). It starts with no hold and no gate (its lines are intro and cue lines, said
## while the sim runs); its end has no debrief: the next chapter swaps in at once (Main.flow_next),
## unless a fork is still to ask (S3's dash pick until M63b: today's debrief). A death in it is
## the scripted kind: an overrun's death is its way on, any other restarts the chapter at once,
## with no "again / move on" ask. A boot or Continue into it says `resume` instead of gating.
@export var flow := false
## M60b (PLAN v10 0.10.3, "Save and versions"): the beats this chapter plays, in order
## (CampaignDB.BEATS lists them all). Its last one is saved as campaign.beat when it is done.
@export var beats: PackedStringArray = []
## M60b: what the AI says when a boot or Continue lands on this chapter (Line syntax), with no
## gate: the sim runs while it is said. Empty: nothing.
@export var resume: PackedStringArray = []
## M62a (PLAN v10 0.10.2, "The road"): a road chapter plays only on its road (fork_road's answer,
## CampaignDB.on_road): &"assets" right after X1 when the player picked how it looks first,
## &"gameplay" where the look lands on the other road (before S9; also a save with no road).
## &"" (every other session): always. A road chapter is a flow chapter.
## M63a: &"both": a chapter of a branch that plays on either road, after X1 (gameplay first) or
## after the look's chapter (assets first): the gameplay branch's (G1-G2). Like the look's, it is a
## beat of the one flow, not a numbered session, and a jump answers none of its forks.
@export var road: StringName = &""
## M63a (owner 2026-11-29: until the finale, after both branches the game plays today's late
## sessions, skipping the ones the branches replaced): this session is passed by on the way once
## the chapter `replaced_by` is done (S7's three tastes: G1 asked the genre with its tapes). A save
## that never played that chapter (an older one, a jump) plays it as before. &"": never passed by.
@export var replaced_by: StringName = &""
## M64.2 (PLAN v10.1 0.11.1 decisions 1-2, 0.11.3): this session is not played on the road any more
## (the map's chapter and S4: the map is out of the flow). CampaignDB never routes to it; only a
## save already standing at it (its `campaign.next`) or a `--session=` jump plays it. Its data and
## refs stay.
@export var off_road := false
## M64.9 (PLAN v10.5 0.15.4, "the newcomer's road"): this chapter plays on the newcomer's road (every
## save that did not start an older order, CampaignDB.road_first). A chapter on road NEWCOMER plays
## only there; one of the older roads with this flag (the look's `s1_look`, the enemies' `s1_enemies`)
## plays there too. Every other road chapter (`s1_genre`, `s1_look_late`, the show) does not.
@export var newcomer := false
## M64.9 (0.15.4 item 3): the n-th genre tryout (1 to 3; 0: not one). Its `path` is
## "fork:fork_tryout@n" (the n-th genre placed); it plays as the genre's show does (paced lines, the
## free play's set), on its own set, and its `answer:path_<id>` lines read the genre it tries.
@export var tryout_slot := 0
## M62a (PLAN v10 0.10.2 A2, "The look lands"): the cues a look pick plays (LookBeats injects them
## into the SessionRunner): Cue syntax, every one an `at` cue whose time counts from the pick.
## `skin`, `spawn` (specimens too), `release` and `say` only. `reland`: the same, faster, when the
## look is picked again after a "no" (A3).
@export var land: PackedStringArray = []
@export var reland: PackedStringArray = []
## M62b (PLAN v10 0.10.2 A5, "The HUD lands"): the cues a fork_hud pick plays (LookBeats injects
## them as it does `land`'s): `at` cues counted from the pick, of `say`, `spawn` (no specimen) and
## `hud <piece>` only, every piece once, health first, then the dash (or the ammo), then the count.
## `hud_reland`: the same, faster, for a style picked again after "try another".
@export var hud_land: PackedStringArray = []
@export var hud_reland: PackedStringArray = []
## M63b (PLAN v10 0.10.2 G3-G6, "Where do we start?"): the gameplay item this chapter builds, one
## of Change.ORDERS (enemies, map, dash, genre); &"" for every other session. The item chapters sit
## together in the campaign (the gameplay road's look chapter may sit among them) and play in list
## order (M64.2: G2 is gone; before it, in the save's G2 order). An item chapter is a flow chapter on
## road `both`.
@export var item: StringName = &""
## M63b (G4, "the pick builds in live"): change id -> the cues that answer plays (ItemBeats adds them
## to the SessionRunner at the answer's moment, as LookBeats adds a landing): `at` cues counted from
## the answer, of `say`, `spawn` (no specimen) and `layout <part>` only. A change not listed adds
## nothing.
@export var answer_cues: Dictionary = {}
## M68 (PLAN 0.12, Doors with rewards): the session is a road of rooms and doors (DoorRoad). One
## entry per pick: the kinds on offer, comma-separated (heal, genre, guarded, hard); a kind marked
## `!` is always offered (the door the AI just added). Empty: no doors. `door_count`: doors per pick
## (2 in the campaign's map beat, 3 after). `door_lines`: the line said as pick i's doors open.
@export var doors := PackedStringArray()
@export var door_count := 2
@export var door_lines := PackedStringArray()

@export_group("After")
@export var fork: StringName = &""
## More forks asked after `fork`, in order (M42.1: S3 asks the face, then the dash).
@export var more_forks: Array[StringName] = []
## M63a: fork id -> the question this flow chapter asks it with, in its own voice, the first time
## (G1 asks fork_path, S7's "Which shooter do we make?", as "what kind of game is it?..."). A fork
## not listed asks its own question.
@export var questions: Dictionary = {}
## M64.3 (PLAN v10.1 0.11.2): forks a flow chapter asks at its start, before it plays (the genre's
## show asks P4 and the last ask before the show): the arena is empty, nothing spawns and the
## chapter's clock is held until they are answered (FlowAsks.begin_pre). They count in
## asked_forks(), after the ones asked at its end.
@export var pre_forks: Array[StringName] = []
@export var bump: StringName = &"minor"
## The patch notes: what changed with this session.
@export var notes: PackedStringArray = []
## M47 (D16): Lines the debrief says after the take line of the session's last asked fork
## (S7: "The other two go in a drawer.").
@export var after_pick: PackedStringArray = []
## Changes shipped into the save when the session is done (none needed for the basics:
## the next session's data says what its build has).
@export var ships: Array[StringName] = []

@export_group("Cooking")
## M43.2 (G13b): not playable yet. The campaign flow never plays this session: it shows
## the cooking screen (the stage card, the AI building it: these progress lines, then
## "To be continued"). A dev jump (--session=, the bot's --only=) still plays its data.
## Empty = a playable session. The real session's milestone clears it (M47 for S7).
@export var cooking: PackedStringArray = []
## M64.5: a runtime copy that roams the road's end (CampaignDB.roam_session; never saved as data).
var roam := false
## M47 (D2): progress lines the stage card shows before its title when it plays before this
## session (the AI cooking it, a short beat; S7). Empty = the plain card.
@export var cook_beat: PackedStringArray = []
## M47.4 (PLAN 3.2, v9.1): the front door's beat on the stage card, before the cook_beat
## (S7): Line syntax (`expression: text`, `{key:..}` allowed, no condition), at most
## DoorBeat.LINE_AT.size() lines. Empty = no door beat.
@export var door_beat: PackedStringArray = []

var _intro: Array[Line] = []
var _cues: Array[Cue] = []
var _debrief: Array[Line] = []
var _after_pick: Array[Line] = []
var _reveal_lines: Array[Line] = []
var _door_beat: Array[Line] = []
var _before_play: Array[Line] = []
var _resume: Array[Line] = []
var _end_line: Line
var _parsed := false


## The campaign shows this session cooking instead of playing it (M43.2).
func is_cooking() -> bool:
	return not cooking.is_empty()


## M47.6c1: the endings this session plays (ends, else [goal]).
func end_kinds() -> Array[StringName]:
	if not ends.is_empty():
		return ends.duplicate()
	var out: Array[StringName] = [goal]
	return out


func has_end(kind: StringName) -> bool:
	return kind in end_kinds()


## M47.6c1: the enemies the `at` / `kills` spawn cues add (no specimens): with enemy_total, the
## fixed set a `clear` session's progress reads.
func cue_spawn_total() -> int:
	var n := 0
	for c in cue_list():
		if c.problem == "" and c.action == &"spawn" and not c.specimen and c.when in [&"at", &"kills"]:
			n += c.count
	return n


## M47.2: the goal value this session plays on path `path_id` (goal_by_path, else
## goal_value; &"" = no path).
func goal_for(path_id: StringName) -> float:
	return float(goal_by_path.get(path_id, goal_value))


## M47.6d2: the spawner budget this session plays on path `path_id` (enemy_total_by_path, else
## enemy_total; &"" = no path).
func enemy_total_for(path_id: StringName) -> int:
	return int(enemy_total_by_path.get(path_id, enemy_total))


## M64.15: the spawner's rate multiplier this session plays on path `path_id` (spawn_rate_by_path,
## else spawn_rate; &"" = no path).
func spawn_rate_for(path_id: StringName) -> float:
	return float(spawn_rate_by_path.get(path_id, spawn_rate))


func intro_lines() -> Array[Line]:
	_parse()
	return _intro


func cue_list() -> Array[Cue]:
	_parse()
	return _cues


func debrief_lines() -> Array[Line]:
	_parse()
	return _debrief


func after_pick_lines() -> Array[Line]:
	_parse()
	return _after_pick


func reveal_line_list() -> Array[Line]:
	_parse()
	return _reveal_lines


## M47.6a: the play gate's chat lines (unfiltered; the host passes them with the line context).
func before_play_lines() -> Array[Line]:
	_parse()
	return _before_play


## M60b: the lines a boot or Continue into this chapter says (unfiltered).
func resume_lines() -> Array[Line]:
	_parse()
	return _resume


## M60b: a cue of this session adds basic `b` live ("at 0: add movement": B2 ships it).
func adds_basic(b: StringName) -> bool:
	for c in cue_list():
		if c.problem == "" and c.action == &"add" and c.target == b:
			return true
	return false


## M62a: the landing's cues, freshly parsed (LookBeats moves each one's time to the pick's moment,
## so they are never the cached parse): `land`, or `reland` when `again` (falls back to `land`).
func land_cues(again := false) -> Array[Cue]:
	return Cue.parse_all(reland if again and not reland.is_empty() else land)


## M62b: the HUD landing's cues, freshly parsed (as land_cues): `hud_land`, or `hud_reland` when
## `again` (falls back to `hud_land`).
func hud_land_cues(again := false) -> Array[Cue]:
	return Cue.parse_all(hud_reland if again and not hud_reland.is_empty() else hud_land)


## M63b: the cues answer `change_id` plays (answer_cues), freshly parsed (ItemBeats moves each
## one's time to the answer's moment).
func answer_cue_list(change_id: StringName) -> Array[Cue]:
	return Cue.parse_all(PackedStringArray(answer_cues.get(String(change_id), PackedStringArray())))


## M63b: the actions an answer's cues may use (its lines, a few enemies, the picked layout's parts).
const ANSWER_ACTIONS: Array[StringName] = [&"say", &"spawn", &"layout"]


## M62a: the actions a landing may cue (presentation, plus the specimen and the few enemies).
const LAND_ACTIONS: Array[StringName] = [&"say", &"skin", &"spawn", &"release"]
## M62b: the actions a HUD landing may cue (its lines, a few enemies, the pieces).
const HUD_LAND_ACTIONS: Array[StringName] = [&"say", &"spawn", &"hud"]
const ROADS: Array[StringName] = [&"", &"assets", &"gameplay", &"both", &"newcomer"]
## M64.9: the newcomer's road (0.15.4): S3, the look, the enemies, the three tryouts, the genre, P4.
const NEWCOMER := &"newcomer"


## M64.9: the chapter plays as the genre's show does (the show itself, or a tryout of one genre):
## paced lines, a set held until its free play, no carry of what it adds.
func is_show() -> bool:
	return item == &"genre" or tryout_slot > 0


## M64.9: the chapter is on the newcomer's road (its own road, or flagged).
func on_newcomer_road() -> bool:
	return road == NEWCOMER or newcomer


## M60b: the beat saved when this chapter is done ("" when it lists none).
func done_beat() -> String:
	return beats[beats.size() - 1] if not beats.is_empty() else ""


## M47.6a: the script end's bubble line, or null.
func end_line_parsed() -> Line:
	_parse()
	return _end_line


## M47.4: the door beat's lines, parsed (DoorBeat says them at LINE_AT).
func door_beat_lines() -> Array[Line]:
	_parse()
	return _door_beat


func _parse() -> void:
	if _parsed:
		return
	_parsed = true
	_intro = Line.parse_all(intro)
	_cues = Cue.parse_all(cues)
	_debrief = Line.parse_all(debrief)
	_after_pick = Line.parse_all(after_pick)
	_reveal_lines = Line.parse_all(reveal_lines)
	_door_beat = Line.parse_all(door_beat)
	_before_play = Line.parse_all(before_play)
	_resume = Line.parse_all(resume)
	_end_line = Line.parse(end_line) if end_line.strip_edges() != "" else null


## The arena this session plays (M50.3c: with a stage set, its first part's).
func arena_def() -> ArenaDef:
	var set := stage_set()
	if set != null and set.size() > 0 and set.stage(0).arena != null:
		return set.stage(0).arena
	return arena if arena != null else load(StageSet.ARENA_0) as ArenaDef


## M50.3c (PLAN v9 1.8): the stage set a session with `stages` plays: the named set, or a
## "fork:<id>" answer's take's preset. While that fork is unanswered (an old save that passed
## its debrief, a jump) the fork's first option stands. null for every other session.
func stage_set() -> StageSet:
	if stages == &"":
		return null
	var fork_id := fork_of(stages)
	if fork_id == &"":
		return StageSet.named(stages)
	var answer := Unlocks.answer(fork_id)
	if answer == null:
		var f := ChangeDB.get_fork(fork_id)
		var options: Array[Change] = f.changes() if f != null else ([] as Array[Change])
		answer = options[0] if not options.is_empty() else null
	return answer.take.preset as StageSet if answer != null and answer.take != null else null


## The archetypes that may spawn, with "fork:fork_enemy" resolved from the save (the
## answer's unlocks; nothing while the fork is unanswered).
func enemy_types() -> Array[StringName]:
	var out: Array[StringName] = []
	for e in enemies:
		var fork_id := fork_of(e)
		if fork_id != &"":
			var f := ChangeDB.get_fork(fork_id)
			# M64.9: a many fork's every pick (fork_enemy: 1 to 3 enemies), in option order.
			var all: Array[Change] = f.answers() if f != null else [] as Array[Change]
			for answer in all:
				for u in answer.unlocks:
					if u in Unlocks.ARCHETYPES and not out.has(u):
						out.append(u)
		elif not out.has(e):
			out.append(e)
	return out


## The <id> of a "fork:<id>[@n]" value, or &"" for anything else (PLAN v9 1.1).
static func fork_of(value: Variant) -> StringName:
	var s := String(value)
	if not s.begins_with("fork:"):
		return &""
	return StringName(s.trim_prefix("fork:").get_slice("@", 0))


## A content field's value (path, stages, hud, boss), with "fork:<id>" resolved to the
## save's answer's take (&"" while unanswered).
func resolve(field: StringName) -> StringName:
	var value := StringName(String(get(field)))
	var fork_id := fork_of(value)
	if fork_id == &"":
		return value
	var n := place_of(value)
	if n > 0:   # M64.9: "fork:<series fork>@n", the n-th place (a tryout's genre)
		var f := ChangeDB.get_fork(fork_id)
		var placed: Array[Change] = f.answers_in_order() if f != null else [] as Array[Change]
		var c := placed[n - 1] if n <= placed.size() else null
		return c.take.id if c != null and c.take != null else &""
	return Unlocks.take(fork_id)


## M64.9: the n of a "fork:<id>@n" value on a series fork (0: none, or not a series fork: the look's
## "@n" is a tier, look_spec()).
static func place_of(value: Variant) -> int:
	var s := String(value)
	if not s.begins_with("fork:") or not "@" in s:
		return 0
	var f := ChangeDB.get_fork(fork_of(s))
	return maxi(0, s.get_slice("@", 1).to_int()) if f != null and f.series else 0


## Every fork this session names in a field or a cue ("fork:<id>"), once each, in field
## order: enemies, spawn cues, path, look, stages, hud, boss.
func fork_refs() -> Array[StringName]:
	var values: Array = []
	values.append_array(enemies)
	for c in cue_list():
		if c.action == &"spawn":
			values.append(c.archetype)
		elif c.action in [&"look", &"boss"]:
			values.append(c.target)
	values.append_array([path, look, stages, hud, boss])
	var out: Array[StringName] = []
	for v: Variant in values:
		var f := fork_of(v)
		if f != &"" and not out.has(f):
			out.append(f)
	return out


## {tier, take} of the look field (PLAN v9 1.2): a plain take is tier 1, "@n" sets the
## tier, "fork:<id>" is the answer's take; "" or an unanswered fork is {0, ""}. The take
## is a String, as Unlocks.look() has always returned.
func look_spec() -> Dictionary:
	if look == "":
		return {"tier": 0, "take": ""}
	var base := look.get_slice("@", 0)
	var tier := look.get_slice("@", 1).to_int() if "@" in look else 1
	var take_id := String(Unlocks.take(fork_of(base))) if fork_of(base) != &"" else base
	if take_id == "":
		return {"tier": 0, "take": ""}
	return {"tier": tier, "take": take_id}


## Every fork the debrief asks, in order: `fork` (if set), then `more_forks`.
func asked_forks() -> Array[StringName]:
	var out: Array[StringName] = []
	if fork != &"":
		out.append(fork)
	out.append_array(more_forks)
	out.append_array(pre_forks)   # M64.3
	return out


## M64.3: the forks asked at the end (the goal reached): asked_forks() without pre_forks.
func end_forks() -> Array[StringName]:
	var out: Array[StringName] = []
	for f in asked_forks():
		if not f in pre_forks:
			out.append(f)
	return out


## M44 (PLAN v9 1.2, 1.3): `weapons` names known weapons once each and, when set, lists the
## pistol (the start weapon with no path); every `give` cue hands out one of them.
func _weapon_problems(where: String) -> Array[String]:
	var out: Array[String] = []
	var seen := {}
	for w in weapons:
		if not WeaponDB.has(w):
			out.append("%s: unknown weapon %s" % [where, w])
		if seen.has(w):
			out.append("%s: weapon %s is listed twice" % [where, w])
		seen[w] = true
	if not weapons.is_empty() and not Loadout.PISTOL in weapons:
		out.append("%s: weapons must list %s (the start weapon)" % [where, Loadout.PISTOL])
	for k in known:
		if not k in weapons and not PathDB.all().any(func(p: PathDef) -> bool: return k in p.offer_pool_extra):
			out.append("%s: known: %s is not in the session's weapons or a path's offer_pool_extra" % [where, k])
	for c in cue_list():
		if c.problem != "" or c.action != &"give":
			continue
		if WeaponDB.has_item(c.target):
			# M50.4b: a passive item: built, and only on Auto (a level-ups path).
			if not WeaponDB.item_built(c.target):
				out.append("%s: cue '%s': item %s is %s" % [where, c.source, c.target, WeaponDB.item(c.target).built_in])
			elif not "answer:path_auto" in c.cond:
				out.append("%s: cue '%s': an item give must carry answer:path_auto" % [where, c.source])
			continue
		if not WeaponDB.has(c.target):
			out.append("%s: cue '%s': unknown weapon %s" % [where, c.source, c.target])
		elif not c.target in weapons:
			out.append("%s: cue '%s': give %s: not in the session's weapons" % [where, c.source, c.target])
	# M45a (the pool rule): a [tag] names a weapon the session lists or a path's extra.
	for c in cue_list():
		if c.problem != "" or c.tag == &"":
			continue
		for t in c.tags():   # M64.8: "[a,b]" names several
			if t in weapons:
				continue
			if WeaponDB.has_item(t) and not WeaponDB.item_built(t):
				out.append("%s: cue '%s': [%s] is %s" % [where, c.source, t, WeaponDB.item(t).built_in])
				continue
			if not PathDB.all().any(func(p: PathDef) -> bool: return t in p.offer_pool_extra):
				out.append("%s: cue '%s': [%s] is not in the session's weapons or a path's offer_pool_extra"
						% [where, c.source, t])
	return out


## M45a (PLAN v9 1.2, deferred from M43): a path's own basic (PathDef.basics: Auto's
## levelups and crowd) belongs to that path. Outside a tryout, in a session whose path is
## not its owner (a "fork:fork_path" session too), an `add` of it needs a positive
## answer:path_<owner> in its condition, and another path's answer is the same problem; the
## session's own `basics` may list it only when its path is the owner.
func _path_basic_problems(where: String) -> Array[String]:
	var out: Array[String] = []
	var own := path if fork_of(path) == &"" else &""
	for b in basics:
		var owner := PathDB.owner_of_basic(b)
		if owner != &"" and not tryout and own != owner:
			out.append("%s: basics list %s, %s's basic; it needs path %s" % [where, b, owner, owner])
	for c in cue_list():
		if c.problem != "" or c.action != &"add":
			continue
		var owner := PathDB.owner_of_basic(c.target)
		if owner == &"" or tryout or own == owner:
			continue
		var want := "answer:path_%s" % owner
		var has_want := false
		var other := false
		for part in c.cond.split("&", false):   # "!answer:..." parts are negative: neither
			if part == want:
				has_want = true
			elif part.begins_with("answer:path_"):
				other = true
		if not has_want or other:
			out.append("%s: cue '%s': %s is %s's basic; it needs %s" % [where, c.source, c.target, owner, want])
	return out


## M47.2: goal_by_path names known paths with values > 0, only on a session with a path
## that is not a tryout. And (survive and stop goals) no `at s` cue that can run on path
## p comes after that path's end: s >= goal_for(p) on survive (it would never fire),
## s > goal_for(p) + Tuning.smoke_stop_read on stop (a stop session runs on that long).
func _goal_by_path_problems(where: String) -> Array[String]:
	var out: Array[String] = []
	for k: Variant in goal_by_path:
		if typeof(k) != TYPE_STRING_NAME or not StringName(k) in PATHS:
			out.append("%s: goal_by_path: unknown path %s (%s)" % [where, k, PATHS])
		elif float(goal_by_path[k]) <= 0.0:
			out.append("%s: goal_by_path: %s must be > 0" % [where, k])
	if not goal_by_path.is_empty() and path == &"":
		out.append("%s: goal_by_path needs a path" % where)
	if not goal_by_path.is_empty() and tryout:
		out.append("%s: goal_by_path is not for a tryout (a swap never rescales)" % where)
	if goal != SURVIVE and goal != STOP:
		return out
	var paths: Array[StringName] = PATHS
	if path == &"":
		paths = [&""]
	for p in paths:
		var end := goal_for(p) + (Tuning.smoke_stop_read if goal == STOP else 0.0)
		for c in cue_list():
			if c.problem != "" or c.when != &"at" or not _cue_can_run_on(c, p):
				continue
			if c.value > end or (goal == SURVIVE and c.value >= end):
				out.append("%s: cue '%s' is after the goal's end (%s s%s)" % [where, c.source, end,
						" on %s" % p if p != &"" else ""])
	return out


## Whether a cue's condition can hold on path p: no positive answer:path_<other> part and
## no "!answer:path_<p>" part (other parts can hold on any path).
static func _cue_can_run_on(c: Cue, p: StringName) -> bool:
	for part in c.cond.split("&", false):
		if p != &"" and part == "!answer:path_%s" % p:
			return false
		if part.begins_with("answer:path_") and (p == &"" or part != "answer:path_%s" % p):
			return false
	return true


## Everything wrong with this session on its own (CampaignDB adds what needs the order).
func problems() -> Array[String]:
	var out: Array[String] = []
	var where := "session %s" % id
	if id == &"":
		out.append("a session has no id")
	if stage < 1 or stage > 5:
		out.append("%s: stage %d is not 1-5" % [where, stage])
	if not goal in GOALS:
		out.append("%s: unknown goal %s" % [where, goal])
	elif goal_value <= 0.0 and not goal in ENDINGS:
		out.append("%s: goal_value must be > 0" % where)
	if time_limit < 0.0 or (time_limit > 0.0 and goal != KILLS and not has_end(CLEAR)):
		out.append("%s: time_limit is for kills and clear goals only" % where)
	out.append_array(_ending_problems(where))
	if not doors.is_empty():
		for p: String in DoorRoad.parse(doors).problems:
			out.append("%s: %s" % [where, p])
		if door_count < 2 or door_count > 3:
			out.append("%s: door_count is 2 or 3" % where)
		if not has_end(CLEAR) or enemy_total != 0:
			out.append("%s: a doors session clears a set of 0 (the road holds its end)" % where)
		if door_lines.size() > doors.size() + 1:
			out.append("%s: more door_lines than picks (plus the one said when the road is done)" % where)
	for b in basics:
		if not b in Unlocks.CAMPAIGN_BASICS:
			out.append("%s: unknown basic %s" % [where, b])
	for e in enemies:
		if String(e).begins_with("fork:"):
			if ChangeDB.get_fork(StringName(String(e).trim_prefix("fork:"))) == null:
				out.append("%s: no fork %s" % [where, e])
		elif not EnemyDB.has(e):
			out.append("%s: unknown enemy %s" % [where, e])
	if not enemies.is_empty() and not &"enemies" in basics:
		out.append("%s: enemies listed without the enemies basic" % where)
	out.append_array(_look_problems(where))
	out.append_array(_field_problems(where))
	if spawn_rate <= 0.0 or spawn_cap <= 0.0:
		out.append("%s: spawn_rate and spawn_cap must be > 0" % where)
	for k: Variant in spawn_rate_by_path:   # M64.15
		if typeof(k) != TYPE_STRING_NAME or not StringName(k) in PATHS:
			out.append("%s: spawn_rate_by_path: unknown path %s (%s)" % [where, k, PATHS])
		elif float(spawn_rate_by_path[k]) <= 0.0:
			out.append("%s: spawn_rate_by_path: %s must be > 0" % [where, k])
	if not bump in [GameVersion.PATCH, GameVersion.MINOR] and not (bump == GameVersion.MAJOR and boss != &""):
		out.append("%s: bump must be patch or minor (major: a boss chapter only)" % where)
	var asked := {}
	for f in asked_forks():
		if f == &"" or ChangeDB.get_fork(f) == null:
			out.append("%s: no fork %s" % [where, f])
		if asked.has(f):
			out.append("%s: fork %s is asked twice" % [where, f])
		asked[f] = true
	for c in ships:
		if ChangeDB.get_change(c) == null:
			out.append("%s: ships unknown change %s" % [where, c])
	out.append_array(_weapon_problems(where))
	out.append_array(_path_basic_problems(where))
	out.append_array(_goal_by_path_problems(where))
	out.append_array(_skin_problems(where))
	for k in cooking:
		if k.strip_edges() == "":
			out.append("%s: an empty cooking line" % where)
	for k in cook_beat:
		if k.strip_edges() == "":
			out.append("%s: an empty cook_beat line" % where)
	out.append_array(_door_beat_problems(where))
	if not after_pick.is_empty() and asked_forks().is_empty():
		out.append("%s: after_pick lines need a fork" % where)
	for l in after_pick_lines():
		if l.problem != "":
			out.append("%s: after_pick: %s" % [where, l.problem])
	for l in intro_lines() + debrief_lines():
		if l.problem != "":
			out.append("%s: %s" % [where, l.problem])
	out.append_array(_voice_problems(where))
	out.append_array(_flow_problems(where))
	out.append_array(_land_problems(where))
	out.append_array(_hud_land_problems(where))
	out.append_array(_item_problems(where))
	for c in cue_list():
		for part in Line.condition_parts(c.cond):   # M64: seen:<event id> names a real event
			if part.begins_with("seen:") and EventDB.get_event(StringName(part.trim_prefix("seen:"))) == null:
				out.append("%s: cue '%s': unknown event %s" % [where, c.source, part.trim_prefix("seen:")])
		if c.problem != "":
			out.append("%s: %s" % [where, c.problem])
		elif c.action == &"event" and is_glitch(c.target) and (not flow or c.when != &"at"):
			# M64 (PLAN v10 0.10.2): a glitch is an accident between a flow chapter's beats, on its script.
			out.append("%s: cue '%s': a glitch plays in a flow chapter, on an `at` cue" % [where, c.source])
		elif c.action == &"hud":
			out.append("%s: cue '%s': a hud cue lands a picked style (hud_land only)" % [where, c.source])
		elif c.action == &"layout":
			out.append("%s: cue '%s': a layout cue builds a picked layout (answer_cues only)" % [where, c.source])
		elif c.action == &"dash" and (not flow or not &"fork_dash" in asked_forks()):
			out.append("%s: cue '%s': dash tries a dash before its pick (a flow chapter that asks fork_dash)" % [where, c.source])
		elif c.action == &"say" and reads_outcome(c.line.when):
			out.append("%s: cue '%s' cannot depend on the outcome" % [where, c.source])
		elif c.action == &"add" and not c.target in Unlocks.CAMPAIGN_BASICS:
			out.append("%s: cue '%s': unknown basic %s" % [where, c.source, c.target])
		elif c.action == &"add" and c.target in basics:
			out.append("%s: cue '%s': the session already has %s" % [where, c.source, c.target])
		elif c.action == &"edit" and RuleDB.get_edit(c.target) == null:
			out.append("%s: cue '%s': unknown edit %s" % [where, c.source, c.target])
		elif c.action == &"spawn" and String(c.archetype).begins_with("fork:") and ChangeDB.get_fork(
				StringName(String(c.archetype).trim_prefix("fork:"))) == null:
			out.append("%s: cue '%s': no fork %s" % [where, c.source, String(c.archetype).trim_prefix("fork:")])
		elif c.action == &"event" and EventDB.get_event(c.target) == null and not c.target in Cue.PLACEHOLDER_EVENTS:
			out.append("%s: cue '%s': unknown event %s" % [where, c.source, c.target])
		elif c.action == &"say" and reads_event(c.line.when):
			out.append("%s: cue '%s': a cue line cannot depend on an event" % [where, c.source])
		elif c.action == &"path" and not tryout:
			out.append("%s: cue '%s': path cues need a tryout session" % [where, c.source])
		elif c.when == &"room" and stages == &"":
			out.append("%s: cue '%s': room needs a stage set" % [where, c.source])
		elif c.when == &"boss_hp" and goal != BOSS and not cue_list().any(
				func(x: Cue) -> bool: return x.action == &"boss"):
			out.append("%s: cue '%s': boss_hp needs a boss" % [where, c.source])
		elif c.when == &"tried" and &"movement" in basics:
			out.append("%s: cue '%s': tried needs a session without movement" % [where, c.source])
		elif c.when == &"pct" and goal != SURVIVE:
			out.append("%s: cue '%s': pct needs a survive goal" % [where, c.source])
		elif c.when == &"hp" and not &"health" in basics and not cue_list().any(
				func(x: Cue) -> bool: return x.action == &"add" and x.target == &"health"):
			out.append("%s: cue '%s': hp needs the health basic" % [where, c.source])
		elif c.when in [&"fused", &"fuse_ready"] and not _has_basic(&"fusion"):
			out.append("%s: cue '%s': %s needs the fusion basic" % [where, c.source, c.when])
		elif c.when == &"holds" and not WeaponDB.item_built(c.held) and not WeaponDB.has(c.held):
			out.append("%s: cue '%s': holds %s: no built item" % [where, c.source, c.held])
		elif c.action in [&"pack", &"stack"] and not _arsenal_only(c):
			out.append("%s: cue '%s': a rigged pack needs answer:path_arsenal" % [where, c.source])
		elif c.action in [&"gems", &"ready"] and not "answer:path_auto" in c.cond:
			out.append("%s: cue '%s': %s needs answer:path_auto" % [where, c.source, c.action])
		elif c.action == &"ready" and WeaponDB.evolution_for(c.target) == &"":
			out.append("%s: cue '%s': %s has no evolution" % [where, c.source, c.target])
		elif c.action == &"free" and not is_show():   # M64.9: a tryout plays its genre's show
			out.append("%s: cue '%s': free is the genre show's free play" % [where, c.source])
		elif c.action == &"fuse" and not _has_basic(&"cards"):
			out.append("%s: cue '%s': fuse needs the cards basic (a pack path)" % [where, c.source])
		elif c.when == &"give_choice" and not _has_basic(&"cards"):
			out.append("%s: cue '%s': give_choice needs the cards basic (a pack path)" % [where, c.source])
		elif (c.action == &"fuse" or c.when in [&"fused", &"fuse_ready", &"give_choice"]) and not _arsenal_only(c):
			out.append("%s: cue '%s': a fusion cue needs answer:path_arsenal (it can run on another path)" % [where, c.source])
		elif (c.action == &"nerf" or c.when in EVOLVE_WHENS) and not _has_basic(&"evolve"):
			out.append("%s: cue '%s': %s needs the evolve basic" % [where, c.source,
					c.when if c.when in EVOLVE_WHENS else c.action])
		elif (c.action == &"nerf" or c.when in EVOLVE_WHENS) and not "answer:path_auto" in c.cond:
			out.append("%s: cue '%s': an evolution cue needs answer:path_auto (it can run on another path)" % [where, c.source])
		elif c.action == &"nerf" and c.when != &"evolved":
			out.append("%s: cue '%s': nerf sits on an `evolved n` cue" % [where, c.source])
		elif _tip_path(c) != &"" and not _path_only(c, _tip_path(c)):
			# M64.7 (PLAN v10.3 0.15.1 item 6): a show tip, gift or nudge reads one path's pieces.
			out.append("%s: cue '%s': needs answer:path_%s (it can run on another path)" % [where, c.source, _tip_path(c)])
		elif c.action == &"say" and reads_hand(c.line.when) and not _arsenal_only(c):
			out.append("%s: cue '%s': a give / paired / made: line needs answer:path_arsenal" % [where, c.source])
	# M43.2: a quiet edit says nothing itself, so an earlier warned edit cue with the same
	# time must announce it (PLAN v8 0.4: the AI says so before it edits).
	var all_cues := cue_list()
	for i in all_cues.size():
		var q := all_cues[i]
		if q.problem != "" or q.action != &"edit" or not q.quiet:
			continue
		var announced := false
		for j in i:
			var w := all_cues[j]
			if w.problem == "" and w.action == &"edit" and not w.quiet and w.when == q.when and w.value == q.value:
				announced = true
		if not announced:
			out.append("%s: cue '%s': a quiet edit needs an earlier warned edit cue at the same time" % [where, q.source])
	for l in intro_lines():
		if reads_outcome(l.when):
			out.append("%s: an intro line cannot depend on the outcome" % where)
		elif reads_event(l.when):
			out.append("%s: an intro line cannot depend on an event" % where)
		elif reads_fusion(l.when):
			out.append("%s: an intro line cannot depend on a fusion (fused / misfused / give / paired / made:)" % where)
	for l in debrief_lines():
		if Line.condition_parts(String(l.when)).has("paired"):
			out.append("%s: a debrief line cannot read paired (a live hand fact)" % where)
	for l in intro_lines() + debrief_lines():
		for w in Line.condition_parts(String(l.when)):
			if w.begins_with("event:") and EventDB.get_event(StringName(w.trim_prefix("event:"))) == null:
				out.append("%s: unknown event %s" % [where, w.trim_prefix("event:")])
	return out


## M47.6c1 (design 2.6): ends lists clear / script once each and holds the goal; a clear
## ending has a budget >= 0, a script one an end_after > 0; end_line needs a script ending;
## a `kills N` spawn cue can fire (N enemies can exist before it: the budget and the other
## spawn cues that do not wait on as many kills).
func _ending_problems(where: String) -> Array[String]:
	var out: Array[String] = []
	var seen := {}
	for e in ends:
		if not e in ENDINGS:
			out.append("%s: ends: %s is not clear or script" % [where, e])
		if seen.has(e):
			out.append("%s: ends lists %s twice" % [where, e])
		seen[e] = true
	if not ends.is_empty() and not goal in ends:
		out.append("%s: ends must list the goal %s" % [where, goal])
	if has_end(CLEAR) and enemy_total < 0:
		out.append("%s: a clear ending needs enemy_total >= 0" % where)
	if not has_end(CLEAR) and enemy_total >= 0:
		out.append("%s: enemy_total is for clear endings only" % where)
	if has_end(SCRIPT) and end_after <= 0.0:
		out.append("%s: end_after must be > 0" % where)
	if end_line.strip_edges() != "" and not has_end(SCRIPT):
		out.append("%s: end_line needs a script ending" % where)
	for k: Variant in enemy_total_by_path:
		if typeof(k) != TYPE_STRING_NAME or not StringName(k) in PATHS:
			out.append("%s: enemy_total_by_path: unknown path %s (%s)" % [where, k, PATHS])
		elif int(enemy_total_by_path[k]) < 0:
			out.append("%s: enemy_total_by_path: %s must be >= 0" % [where, k])
	if not enemy_total_by_path.is_empty():
		if not has_end(CLEAR):
			out.append("%s: enemy_total_by_path is for clear endings only" % where)
		if path == &"":
			out.append("%s: enemy_total_by_path needs a path" % where)
		if tryout:
			out.append("%s: enemy_total_by_path is not for a tryout (a swap never rescales)" % where)
	if has_end(CLEAR):
		var least := enemy_total
		for k: Variant in enemy_total_by_path:
			least = mini(least, int(enemy_total_by_path[k]))
		for c in cue_list():
			if c.problem != "" or c.action != &"spawn" or c.when != &"kills":
				continue
			var can := maxi(least, 0)
			for o in cue_list():
				if o != c and o.problem == "" and o.action == &"spawn" and not o.specimen \
						and (o.when == &"at" or (o.when == &"kills" and o.value < c.value)):
					can += o.count
			if int(c.value) > can:
				out.append("%s: cue '%s' can never fire (at most %d enemies before it)" % [where, c.source, can])
	return out


## M47.6a (PLAN v9.4 2.3): before_play / end_line parse and read no outcome; every line
## said in the bubble during play (intro, end_line, a cue's line) fits BUBBLE_ROWS rows of
## the mascot's bubble (measured with its own font; the runtime clamp is only a net).
const BUBBLE_ROWS := 2


func _voice_problems(where: String) -> Array[String]:
	var out: Array[String] = []
	for l in before_play_lines():
		if l.problem != "":
			out.append("%s: before_play: %s" % [where, l.problem])
		elif reads_outcome(l.when) or reads_event(l.when) or reads_fusion(l.when):
			out.append("%s: a before_play line cannot depend on the outcome, an event or a fusion" % where)
	var spoken: Array[Line] = intro_lines().duplicate()
	var el := end_line_parsed()
	if el != null:
		if el.problem != "":
			out.append("%s: end_line: %s" % [where, el.problem])
		elif reads_outcome(el.when):
			out.append("%s: end_line cannot depend on the outcome" % where)
		spoken.append(el)
	for c in cue_list():
		if c.problem == "" and c.line != null:
			spoken.append(c.line)
	for l in spoken:
		if l.problem != "" or l.text == "":
			continue
		var rows := Mascot.bubble_rows(SessionRunner.with_keys(l).text)
		if rows > BUBBLE_ROWS:
			out.append("%s: '%s' takes %d bubble rows (max %d)" % [where, l.text, rows, BUBBLE_ROWS])
	return out


## M60b (PLAN v10 0.10.3): a flow chapter holds nothing, so it has no play-gate lines and no
## auto_start; its beats are known (CampaignDB.BEATS); a `die` cue needs an overrun chapter
## (that death is its way on) and a flow chapter (a debrief would ask again / move on).
func _flow_problems(where: String) -> Array[String]:
	var out: Array[String] = []
	for b in beats:
		if not b in CampaignDB.BEATS:
			out.append("%s: unknown beat %s" % [where, b])
	for l in resume_lines():
		if l.problem != "":
			out.append("%s: resume: %s" % [where, l.problem])
	if not resume.is_empty() and not flow:
		out.append("%s: resume lines are for flow chapters" % where)
	if flow and (not before_play.is_empty() or auto_start):
		out.append("%s: a flow chapter has no before_play or auto_start (it never holds)" % where)
	# M61 (PLAN v10 0.10.3): a flow chapter's forks are asked on its empty arena (FlowAsks), so
	# it clears a set.
	if flow and not asked_forks().is_empty() and goal != CLEAR:
		out.append("%s: a flow chapter that asks needs a clear goal (its asks open on the empty arena)" % where)
	if not pre_forks.is_empty() and not flow:   # M64.3
		out.append("%s: pre_forks are for flow chapters" % where)
	for k: Variant in questions:   # M63a: a chapter's own question names a fork it asks, live
		if not flow or not StringName(String(k)) in asked_forks() or String(questions[k]).strip_edges() == "":
			out.append("%s: questions[%s] needs a flow chapter that asks it, and a question" % [where, k])
	for c in cue_list():
		if c.problem == "" and c.action == &"die" and (not flow or goal != OVERRUN):
			out.append("%s: cue '%s': die needs a flow chapter with an overrun goal" % [where, c.source])
	return out


## M62a (PLAN v10 0.10.2 A1-A3): a road chapter is a flow chapter on a known road; a landing is
## `at` cues of LAND_ACTIONS on a flow chapter that asks fork_look, its skin targets known, each
## specimen released later in the same list, every line fitting the bubble.
func _land_problems(where: String) -> Array[String]:
	var out: Array[String] = []
	if not road in ROADS:
		out.append("%s: unknown road %s (%s)" % [where, road, ROADS])
	elif road != &"" and not flow:
		out.append("%s: a road chapter is a flow chapter" % where)
	if land.is_empty():
		if not reland.is_empty():
			out.append("%s: reland needs land" % where)
		return out
	if not flow or not &"fork_look" in asked_forks():
		out.append("%s: a landing needs a flow chapter that asks fork_look" % where)
	if skin != &"":
		out.append("%s: a landing chapter has no skin of its own (the pick puts the look on)" % where)
	for pair: Array in [["land", land_cues(false)], ["reland", Cue.parse_all(reland)]]:
		var list: Array[Cue] = pair[1]
		for c in list:
			var at := "%s: %s '%s'" % [where, pair[0], c.source]
			if c.problem != "":
				out.append("%s: %s" % [at, c.problem])
				continue
			if c.when != &"at":
				out.append("%s: a landing cue is an 'at' cue" % at)
			if not c.action in LAND_ACTIONS:
				out.append("%s: a landing cues %s only" % [at, LAND_ACTIONS])
			elif c.action == &"spawn" and c.specimen:
				var base := EnemyDB.base_of(c.archetype) if EnemyDB.has(c.archetype) else &""
				if not base in SPECIMEN_BASES:
					out.append("%s: only a walker can be a specimen (%s)" % [at, SPECIMEN_BASES])
				if not _released(list, c):
					out.append("%s: a specimen is never released" % at)
			elif c.action == &"release" and not _specimen_before(list, c):
				out.append("%s: release needs an earlier specimen spawn" % at)
			elif c.action == &"say":
				if reads_outcome(c.line.when) or reads_event(c.line.when):
					out.append("%s: a landing line cannot depend on the outcome or an event" % at)
				elif Mascot.bubble_rows(SessionRunner.with_keys(c.line).text) > BUBBLE_ROWS:
					out.append("%s: takes more than %d bubble rows" % [at, BUBBLE_ROWS])
	return out


## M62b (PLAN v10 0.10.2 A5): a HUD landing is `at` cues of HUD_LAND_ACTIONS on a flow chapter
## that asks fork_hud; no specimen; every piece of HudStyle.PIECES landed once, in that order
## (health, then the dash or the ammo, then the count); every line fitting the bubble.
func _hud_land_problems(where: String) -> Array[String]:
	var out: Array[String] = []
	if hud_land.is_empty():
		if not hud_reland.is_empty():
			out.append("%s: hud_reland needs hud_land" % where)
		return out
	if not flow or not &"fork_hud" in asked_forks():
		out.append("%s: a HUD landing needs a flow chapter that asks fork_hud" % where)
	for pair: Array in [["hud_land", hud_land_cues(false)], ["hud_reland", Cue.parse_all(hud_reland)]]:
		var list: Array[Cue] = pair[1]
		if list.is_empty():
			continue
		var pieces: Array[StringName] = []
		var last_t := -1.0
		for c in list:
			var at := "%s: %s '%s'" % [where, pair[0], c.source]
			if c.problem != "":
				out.append("%s: %s" % [at, c.problem])
				continue
			if c.when != &"at":
				out.append("%s: a landing cue is an 'at' cue" % at)
			if not c.action in HUD_LAND_ACTIONS:
				out.append("%s: a HUD landing cues %s only" % [at, HUD_LAND_ACTIONS])
			elif c.action == &"spawn" and c.specimen:
				out.append("%s: a HUD landing spawns no specimen" % at)
			elif c.action == &"hud":
				if c.target in pieces or c.value < last_t:
					out.append("%s: each piece lands once, in order (%s)" % [at, HudStyle.PIECES])
				pieces.append(c.target)
				last_t = c.value
			elif c.action == &"say":
				if reads_outcome(c.line.when) or reads_event(c.line.when):
					out.append("%s: a landing line cannot depend on the outcome or an event" % at)
				elif Mascot.bubble_rows(SessionRunner.with_keys(c.line).text) > BUBBLE_ROWS:
					out.append("%s: takes more than %d bubble rows" % [at, BUBBLE_ROWS])
		if pieces != HudStyle.PIECES:
			out.append("%s: %s lands %s, not %s in that order" % [where, pair[0], pieces, HudStyle.PIECES])
	return out


## M63b (PLAN v10 0.10.2 G3-G5): an item chapter names a known item, is a flow chapter on road
## `both` that asks something (its pick is what it ships); answer_cues are keyed by an option of a
## fork it asks and hold `at` cues of ANSWER_ACTIONS, no specimen, every line fitting the bubble.
func _item_problems(where: String) -> Array[String]:
	var out: Array[String] = []
	if item != &"":
		if not item in Change.ORDERS:
			out.append("%s: unknown item %s (%s)" % [where, item, Change.ORDERS])
		if not flow or road != &"both":
			out.append("%s: an item chapter is a flow chapter on road both" % where)
	if tryout_slot > 0:   # M64.9: a tryout is a flow chapter on the newcomer's road, on its place's genre
		if not flow or road != NEWCOMER:
			out.append("%s: a tryout is a flow chapter on road %s" % [where, NEWCOMER])
		if place_of(path) != tryout_slot:
			out.append("%s: a tryout's path is fork:<series fork>@%d" % [where, tryout_slot])
		if not cue_list().any(func(c: Cue) -> bool: return c.problem == "" and c.action == &"free"):
			out.append("%s: a tryout needs a `free` cue (its free play)" % where)
	if item != &"":
		# M63c (G6): the genre's show asks nothing (the genre was picked at G1): it shows it, then
		# lets the player play it free; it needs the free play's `free` cue instead.
		if item == &"genre":
			if not cue_list().any(func(c: Cue) -> bool: return c.problem == "" and c.action == &"free"):
				out.append("%s: the genre's show needs a `free` cue (its free play)" % where)
		elif asked_forks().is_empty():
			out.append("%s: an item chapter asks its pick" % where)
	var options: Array[StringName] = []
	for f in asked_forks():
		var fork := ChangeDB.get_fork(f)
		if fork != null:
			options.append_array(fork.options)
	for k: Variant in answer_cues:
		var at := "%s: answer_cues[%s]" % [where, k]
		if not StringName(String(k)) in options:
			out.append("%s: not an option of a fork this session asks" % at)
		if item == &"":
			out.append("%s: answer cues are for item chapters" % at)
		for c in answer_cue_list(StringName(String(k))):
			if c.problem != "":
				out.append("%s: %s" % [at, c.problem])
				continue
			if c.when != &"at":
				out.append("%s '%s': an answer cue is an 'at' cue" % [at, c.source])
			if not c.action in ANSWER_ACTIONS:
				out.append("%s '%s': an answer cues %s only" % [at, c.source, ANSWER_ACTIONS])
			elif c.action == &"spawn" and c.specimen:
				out.append("%s '%s': an answer spawns no specimen" % [at, c.source])
			elif c.action == &"say":
				if reads_outcome(c.line.when) or reads_event(c.line.when):
					out.append("%s '%s': an answer line cannot depend on the outcome or an event" % [at, c.source])
				elif Mascot.bubble_rows(SessionRunner.with_keys(c.line).text) > BUBBLE_ROWS:
					out.append("%s '%s': takes more than %d bubble rows" % [at, c.source, BUBBLE_ROWS])
	return out


## M62a: specimen spawn `sp` has a release at its time or later (no condition, or its own).
static func _released(list: Array[Cue], sp: Cue) -> bool:
	for r in list:
		if r.action == &"release" and r.value >= sp.value and (r.cond == "" or r.cond == sp.cond):
			return true
	return false


## M62a: release `r` has a specimen spawn at its time or earlier.
static func _specimen_before(list: Array[Cue], r: Cue) -> bool:
	for sp in list:
		if sp.action == &"spawn" and sp.specimen and sp.value <= r.value:
			return true
	return false


## M50.4c1: the evolution cue times (Auto's; they need the evolve basic).
const EVOLVE_WHENS: Array[StringName] = [&"evolve_ready", &"evolved", &"nerfed"]
## The enemy bases a `spawn ... specimen` may name (a walker: the chaser and the scripts
## that extend it); a variant counts by its base.
const SPECIMEN_BASES: Array[StringName] = EnemyDB.WALKERS
const SKINS: Array[StringName] = [&"", &"pixel"]
const REVEALS: Array[StringName] = [&"all", &"manual"]
## M47.4: the door beat's line slots (DoorBeat.LINE_AT.size(); test_front_door pins it).
const DOOR_BEAT_MAX := 3


## M47.4 (PLAN 3.2): the door beat plays on the stage card (stage 2 on), one Line per slot,
## never conditional (it is not a debrief).
func _door_beat_problems(where: String) -> Array[String]:
	var out: Array[String] = []
	if door_beat.is_empty():
		return out
	if stage <= 1:
		out.append("%s: door_beat needs a stage card (stage 2 or later)" % where)
	if door_beat.size() > DOOR_BEAT_MAX:
		out.append("%s: door_beat has %d lines (at most %d)" % [where, door_beat.size(), DOOR_BEAT_MAX])
	for k in door_beat:
		if k.strip_edges() == "":
			out.append("%s: an empty door_beat line" % where)
	for l in door_beat_lines():
		if l.problem != "":
			out.append("%s: door_beat: %s" % [where, l.problem])
		elif l.when != &"":
			out.append("%s: door_beat: '%s' cannot have a condition" % [where, l.text])
	return out


## M48b (PLAN 1.7.1): the skin fields and the skin / specimen / release cues.
func _skin_problems(where: String) -> Array[String]:
	var out: Array[String] = []
	if not skin in SKINS:
		out.append("%s: unknown skin %s (%s)" % [where, skin, SKINS])
	if not look_reveal in REVEALS:
		out.append("%s: look_reveal must be all or manual, not %s" % [where, look_reveal])
	elif look_reveal == &"manual" and skin == &"":
		out.append("%s: look_reveal manual needs a skin" % where)
	if spawn_after < 0.0:
		out.append("%s: spawn_after must be >= 0" % where)
	# M48b review: the specimen / release order is checked on cue times and conditions,
	# not list positions. Both are `at` cues; a specimen needs a release that fires on
	# every run it spawns on (no condition, or its own) at a later time (the same time
	# counts when the release is listed after it: same-frame cues fire in list order).
	var specimens: Array = []   # [index, cue]
	var releases: Array = []
	var enemies_cue := false
	var list := cue_list()
	for i in list.size():
		var c: Cue = list[i]
		if c.problem != "":
			continue
		if c.action == &"skin":
			if skin == &"" or look_reveal != &"manual":
				out.append("%s: cue '%s': skin cues need a skin and look_reveal manual" % [where, c.source])
			enemies_cue = enemies_cue or c.target == &"enemies"
		elif c.action == &"spawn" and c.specimen:
			specimens.append([i, c])
			if c.when != &"at":
				out.append("%s: cue '%s': a specimen spawn must be an 'at' cue" % [where, c.source])
			var base := EnemyDB.base_of(c.archetype) if EnemyDB.has(c.archetype) else &""
			if not base in SPECIMEN_BASES:
				out.append("%s: cue '%s': only a walker can be a specimen (%s)" % [where, c.source, SPECIMEN_BASES])
		elif c.action == &"release":
			releases.append([i, c])
			if c.when != &"at":
				out.append("%s: cue '%s': release must be an 'at' cue" % [where, c.source])
	var after := func(a: Array, b: Array) -> bool:   # b fires after a
		var ca: Cue = a[1]
		var cb: Cue = b[1]
		return cb.value > ca.value or (cb.value == ca.value and int(b[0]) > int(a[0]))
	for r: Array in releases:
		var rc: Cue = r[1]
		if rc.when == &"at" and not specimens.any(func(sp: Array) -> bool:
				return (sp[1] as Cue).when == &"at" and after.call(sp, r)):
			out.append("%s: cue '%s': release needs an earlier specimen spawn" % [where, rc.source])
		elif rc.cond != "" and specimens.any(func(sp: Array) -> bool: return (sp[1] as Cue).cond != rc.cond):
			out.append("%s: cue '%s': a release narrower than its specimen's condition" % [where, rc.source])
	for sp: Array in specimens:
		var sc: Cue = sp[1]
		if sc.when != &"at":
			continue
		if not releases.any(func(r: Array) -> bool:
				var rc: Cue = r[1]
				return rc.when == &"at" and (rc.cond == "" or rc.cond == sc.cond) and after.call(sp, r)):
			out.append("%s: cue '%s': a specimen is never released (add a later 'at' release cue with no condition or its own)" % [where, sc.source])
	for l in reveal_line_list():
		if l.problem != "":
			out.append("%s: reveal_lines: %s" % [where, l.problem])
	for c in land_cues(false) + Cue.parse_all(reland):   # M62a: a landing's `skin enemies` counts
		enemies_cue = enemies_cue or (c.problem == "" and c.action == &"skin" and c.target == &"enemies")
	if not reveal_lines.is_empty() and not enemies_cue:
		out.append("%s: reveal_lines need a 'skin enemies' cue" % where)
	return out


## Whether any part of a line condition ("&"-joined, "!" or not) reads the outcome
## (won, died, stopped, ended): an intro or cue line never has one, so it would never
## be said (M43 review: checked per part, not on the whole condition).
static func reads_outcome(when: StringName) -> bool:
	return Line.condition_parts(String(when)).any(func(p: String) -> bool:
		return StringName(p) in Line.OUTCOMES or p == "ended")


## M50.1b review: whether a line condition reads fused / misfused (this attempt's run log),
## which an intro line has no record of yet. M50.2b: also give_kept / give_taken / paired /
## made:<id> (reads_hand).
static func reads_fusion(when: StringName) -> bool:
	return reads_hand(when) or Line.condition_parts(String(when)).any(func(p: String) -> bool:
		return p.trim_prefix("!") in ["fused", "misfused", "evolved"])


## M50.2b: whether a line condition reads the give step or the hand (give_kept, give_taken,
## paired, made:<id>): Arsenal-only, never in an intro.
static func reads_hand(when: StringName) -> bool:
	return Line.condition_parts(String(when)).any(func(p: String) -> bool:
		return p in ["give_kept", "give_taken", "paired"] or p.begins_with("made:"))


## M50.1b review: basic b is in basics or an `add b` cue brings it.
func _has_basic(b: StringName) -> bool:
	return b in basics or cue_list().any(func(x: Cue) -> bool:
		return x.problem == "" and x.action == &"add" and x.target == b)


## M50.1b review: a fusion cue runs on Arsenal only: the session's own path is Arsenal, or
## (a fork path) the cue cannot run on any other path.
func _arsenal_only(c: Cue) -> bool:
	if path == &"":
		return true   # the cards / fusion basic rules already tie it to Arsenal
	if fork_of(path) == &"":
		return path == &"arsenal"
	for p in PATHS:
		if p != &"arsenal" and _cue_can_run_on(c, p):
			return false
	return true


## M64.7: the path a show tip's time, gift or pointer belongs to (&"" any).
static func _tip_path(c: Cue) -> StringName:
	if c.when in [&"packs", &"rankups", &"unopened", &"hand", &"charged", &"drawn"] or (c.action == &"gift" and c.target == &"pack") \
			or (c.action == &"point" and c.target == &"packs"):
		return &"arsenal"
	if c.when == &"lying" or (c.action == &"gift" and c.target == &"level") or (c.action == &"point" and c.target == &"gems"):
		return &"auto"
	if c.when in [&"reload", &"low", &"crates", &"dry", &"crate_near", &"perfect"] or (c.action == &"point" and c.target == &"crate"):
		return &"survival"
	return &""


## M64.7: cue c runs on path `p` only (as _arsenal_only, for any path).
func _path_only(c: Cue, p: StringName) -> bool:
	if path == &"":
		return true
	if fork_of(path) == &"":
		return path == p
	for q in PATHS:
		if q != p and _cue_can_run_on(c, q):
			return false
	return true


## M64: event `id` is a glitch (ScriptedEvent.glitch).
static func is_glitch(id: StringName) -> bool:
	var ev := EventDB.get_event(id)
	return ev != null and ev.glitch


## M64: the glitches this session's script cues, in order.
func glitch_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for c in cue_list():
		if c.problem == "" and c.action == &"event" and is_glitch(c.target):
			out.append(c.target)
	return out


## Whether any part of a line condition reads an event (event:<id>), which an intro or
## cue line has no record of yet.
static func reads_event(when: StringName) -> bool:
	return Line.condition_parts(String(when)).any(func(p: String) -> bool: return p.begins_with("event:"))


## The look field: "<take>[@tier]" or "fork:<id>[@tier]". The preset file is checked by
## path (only presentation may read the Look class, M28 lint): look_<tier>_<take>.tres,
## for each option's take of a fork.
func _look_problems(where: String) -> Array[String]:
	var out: Array[String] = []
	if look == "":
		return out
	var base := look.get_slice("@", 0)
	var tier := 1
	if "@" in look:
		var t := look.get_slice("@", 1)
		if not t.is_valid_int() or t.to_int() < 1:
			out.append("%s: bad look tier in %s" % [where, look])
			return out
		tier = t.to_int()
	var takes: Array[String] = []
	var fork_id := fork_of(base)
	if fork_id != &"":
		var f := ChangeDB.get_fork(fork_id)
		if f == null:
			out.append("%s: no fork %s" % [where, fork_id])
			return out
		for c in f.changes():
			takes.append(String(c.take.id) if c.take != null else "")
	else:
		takes.append(base)
	for t in takes:
		if t == "" or not ResourceLoader.exists("res://systems/looks/look_%d_%s.tres" % [tier, t]):
			out.append("%s: no look %s" % [where, t if tier == 1 and fork_id == &"" else "%s@%d" % [t, tier]])
	return out


## The PLAN v9 1.2 fields, by shape (CampaignDB.problems() adds "not built yet").
func _field_problems(where: String) -> Array[String]:
	var out: Array[String] = []
	if not chat in [&"", CHAT_UPGRADE]:
		out.append("%s: chat must be \"\" or upgrade" % where)
	for pair: Array in [[&"path", path], [&"stages", stages], [&"hud", hud], [&"boss", boss]]:
		var f := fork_of(pair[1])
		if f != &"" and ChangeDB.get_fork(f) == null:
			out.append("%s: %s names no fork %s" % [where, pair[0], f])
	if path != &"" and fork_of(path) == &"" and not path in PATHS:
		out.append("%s: unknown path %s (%s)" % [where, path, PATHS])
	if stages != &"" and fork_of(stages) == &"" and not ResourceLoader.exists(STAGE_SETS_DIR + "%s.tres" % stages):
		out.append("%s: no stage set %s" % [where, stages])
	# M50.3c: a stage set plays under goal stages or, in parts on enemy counts, under clear.
	if (goal == STAGES and stages == &"") or (stages != &"" and not goal in [STAGES, CLEAR]):
		out.append("%s: goal stages and a stage set go together" % where)
	var fork_id := fork_of(stages)
	if fork_id != &"":
		var f := ChangeDB.get_fork(fork_id)
		for c in (f.changes() if f != null else ([] as Array[Change])):
			if c.take == null or not c.take.preset is StageSet:
				out.append("%s: stages: %s's option %s has no stage set" % [where, fork_id, c.id])
	if goal == BOSS and (boss == &"" or not checkpoint):
		out.append("%s: goal boss needs a boss and checkpoint" % where)
	if boss != &"" and goal != BOSS:
		out.append("%s: a boss needs goal boss" % where)
	if hud != &"" and fork_of(hud) == &"":
		out.append("%s: hud must be a fork (fork:<id>)" % where)
	# M47.6c1: a weight is the chance a spawner pick is that enemy ("fork:<id>" = the answer's);
	# the rest of the roll keeps today's Tuning chances, so the weights sum below 1.
	var weight_sum := 0.0
	for k: Variant in spawn_weights:
		var fk := fork_of(k)
		if fk != &"" and ChangeDB.get_fork(fk) == null:
			out.append("%s: spawn_weights: no fork %s" % [where, fk])
		elif fk == &"" and not EnemyDB.has(StringName(String(k))):
			out.append("%s: spawn_weights: unknown enemy %s" % [where, k])
		elif not (spawn_weights[k] is float or spawn_weights[k] is int) or float(spawn_weights[k]) <= 0.0:
			out.append("%s: spawn_weights: %s must be > 0" % [where, k])
		else:
			weight_sum += float(spawn_weights[k])
	if weight_sum >= 1.0:
		out.append("%s: spawn_weights must sum below 1 (%.2f)" % [where, weight_sum])
	if hp_floor < 0:
		out.append("%s: hp_floor must be >= 0" % where)
	out.append_array(_part_rate_problems(where))
	return out


## M51: part_rate is empty, or one value > 0 per part of every stage set the session can play
## (a "fork:<id>" stages: each option's set).
func _part_rate_problems(where: String) -> Array[String]:
	var out: Array[String] = []
	if part_rate.is_empty():
		return out
	if stages == &"":
		out.append("%s: part_rate needs a stage set" % where)
		return out
	for r in part_rate:
		if r <= 0.0:
			out.append("%s: part_rate values must be > 0" % where)
			break
	var sets: Array[StageSet] = []
	var fork_id := fork_of(stages)
	if fork_id == &"":
		if ResourceLoader.exists(STAGE_SETS_DIR + "%s.tres" % stages):
			sets.append(StageSet.named(stages))
	else:
		var f := ChangeDB.get_fork(fork_id)
		for c in (f.changes() if f != null else ([] as Array[Change])):
			if c.take != null and c.take.preset is StageSet:
				sets.append(c.take.preset as StageSet)
	for s in sets:
		if s != null and s.size() != part_rate.size():
			out.append("%s: part_rate has %d values for %s's %d parts" % [where, part_rate.size(), s.id, s.size()])
	return out
