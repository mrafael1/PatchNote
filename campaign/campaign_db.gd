extends Node
## Autoload "CampaignDB" (PLAN v8 1.1): loads campaign/campaign.tres, checks it, and
## answers which session the game plays. Loads after ChangeDB (sessions name forks and
## changes).
##
## `active` says the game scene runs the campaign: the start screen's New game and
## Continue, the bot's --campaign and the game's --session=<id> set it. While it is
## false (GUT, main.tscn booted directly, the --legacy-loop start screen) the game runs
## the v6 run loop, untouched.

const PATH := "res://campaign/campaign.tres"
const REACTIONS_DIR := "res://campaign/reactions/"
## The session order an M42.2 save's `campaign.index` counted in (frozen, PLAN v9 1.14):
## a save without `campaign.next` maps its index through it.
const M42_2_ORDER: Array[StringName] = [&"s1_00_nothing", &"s1_01_move", &"s1_02_enemies",
		&"s1_03_shooting", &"s1_04_level", &"s1_05_wrong", &"s1_06_playground"]
## M47 (frozen, PLAN v9 1.14, D3): the sessions a save may have in `done` from a stub that a
## later milestone replaced (the M43.2 S7 stub: the owner's v0.8.0 save). While the save is
## stub-era (_stub_era) they are ignored by the furthest-done scan and by stage_card_due(),
## so the real session plays, with its card; version_after() still sees them done (no
## second bump). Completing the real session points `next` past it: the rule turns off.
const STUB_DONE: Array[StringName] = [&"s2_01_tryout"]

var campaign: CampaignDef
## The AI's live reactions (PLAN v8 1.7), every file in REACTIONS_DIR, sorted by id.
var reactions: Array[ReactionDef] = []
var active := false
## M47.4: a --session= jump happened this process (a dev replay plays S7's full door beat).
var jumped := false
## M47.4 (PLAN 1.16): the session whose stage card brings the front door (S7).
const FRONT_DOOR_SESSION := &"s2_01_tryout"
## --session=<id> was read from the command line (once per process).
var _arg_read := false


func _ready() -> void:
	reload()
	print(summary_line())


func reload() -> void:
	campaign = load(PATH) as CampaignDef
	if campaign == null:
		push_error("No campaign at %s" % PATH)
		campaign = CampaignDef.new()
	reactions.clear()
	if DirAccess.dir_exists_absolute(REACTIONS_DIR):
		for entry in ResourceLoader.list_directory(REACTIONS_DIR):
			if not entry.ends_with(".tres"):
				continue
			var r := load(REACTIONS_DIR + entry) as ReactionDef
			if r == null or String(r.id) != entry.get_basename():
				push_error("Reaction at %s is not a ReactionDef named after its file" % (REACTIONS_DIR + entry))
				continue
			reactions.append(r)
	reactions.sort_custom(func(a: ReactionDef, b: ReactionDef) -> bool: return String(a.id) < String(b.id))
	for p in problems():
		push_error(p)
	# M60a: the opening's data (the reply matcher's buckets, the beats' lines), checked as the
	# sessions are (a bad line is an ERROR: line in every boot's log).
	for p in opening_problems():
		push_error(p)


## M60a: what is wrong with campaign/replies/ (ReplyBuckets, OpeningDef), or nothing.
static func opening_problems() -> Array[String]:
	var out: Array[String] = []
	var r := ReplyBuckets.load_default()
	var o := OpeningDef.load_default()
	if r == null:
		out.append("replies: no ReplyBuckets at %s" % ReplyBuckets.DEFAULT_PATH)
	else:
		out.append_array(r.problems())
	if o == null:
		out.append("opening: no OpeningDef at %s" % OpeningDef.DEFAULT_PATH)
	else:
		out.append_array(o.problems())
	return out


func summary_line() -> String:
	var ids: Array[String] = []
	for s in campaign.sessions:
		ids.append(String(s.id))
	return "[campaign] %d sessions: %s; %d reactions" % [ids.size(), ", ".join(ids), reactions.size()]


func size() -> int:
	return campaign.sessions.size()


func session(index: int) -> SessionDef:
	return campaign.sessions[index] if index >= 0 and index < size() else null


func index_of(id: StringName) -> int:
	for i in size():
		if campaign.sessions[i].id == id:
			return i
	return -1


func get_session(id: StringName) -> SessionDef:
	return session(index_of(id))


## The session `id` of campaign `c` (problems() checks any campaign), or null.
static func get_session_in(c: CampaignDef, id: StringName) -> SessionDef:
	for s in c.sessions:
		if s != null and s.id == id:
			return s
	return null


## M62a: the session's number as the player reads it ("S9"): its place in the campaign, the road
## chapters before it not counted (they are beats of the one flow, not sessions). -1: not listed.
func number_of(s: SessionDef) -> int:
	var i := index_of(s.id) if s != null else -1
	if i < 0:
		return -1
	var n := i
	for j in i:
		if session(j).road != &"":
			n -= 1
	return n


## Everything wrong with the campaign: each session's own problems, then the order:
## unique ids, stages never going back, each fork asked once, every "fork:" field asked
## by an earlier session, every stage titled, died_in: naming a session, and (PLAN v9
## D4) what is parsed but not built yet.
func problems(c: CampaignDef = campaign) -> Array[String]:
	var out: Array[String] = []
	var seen := {}
	var forks := {}
	var last_stage := 1
	var ids := {}
	var cooking_seen: StringName = &""   ## M43.2: the first cooking session
	for s in c.sessions:
		if s != null:
			ids[s.id] = true
	for s in c.sessions:
		if s == null:
			out.append("campaign: an empty session slot")
			continue
		out.append_array(s.problems())
		if seen.has(s.id):
			out.append("campaign: session %s is listed twice" % s.id)
		seen[s.id] = true
		if s.stage < last_stage:
			out.append("campaign: session %s goes back to stage %d" % [s.id, s.stage])
		last_stage = maxi(last_stage, s.stage)
		if not c.stage_titles.has(s.stage):
			out.append("campaign: stage %d (%s) has no title" % [s.stage, s.id])
		for f in s.fork_refs():
			if not forks.has(f):
				out.append("campaign: %s uses fork:%s before it is asked" % [s.id, f])
		out.append_array(_unbuilt_problems(s))
		if cooking_seen != &"" and not s.is_cooking():
			out.append("campaign: %s is playable after %s, which is still cooking" % [s.id, cooking_seen])
		if s.is_cooking() and cooking_seen == &"":
			cooking_seen = s.id
		if s.replaced_by != &"" and (not ids.has(s.replaced_by) or not seen.has(s.replaced_by) or s.replaced_by == s.id):
			out.append("campaign: %s is replaced_by %s, which is not a session before it" % [s.id, s.replaced_by])
		for cond in _session_conditions(s):
			out.append_array(_died_in_problems(cond, ids, "session %s" % s.id))
		var mine := {}   # a fork repeated within one session is the session's own problem
		for f in s.asked_forks():
			if mine.has(f):
				continue
			mine[f] = true
			# M62a: the look's chapters ask the same forks on the two roads; only one of them plays.
			var other := get_session_in(c, forks.get(f, &""))
			var replaced := other != null and s.replaced_by == other.id   # M63a: S7 replaced by G1's chapter
			# M63b: a branch chapter (road `both`: G1, G3-G5) asks it first; a later numbered session that
			# asks it again (S4 the enemy, S7 the genre, S9 the layout) asks only a save that never played
			# the chapter (an older one, a jump): an answered fork is never asked.
			replaced = replaced or (other != null and other.road == &"both" and s.road == &"")
			# M64.9: the newcomer's road asks the genre at its own place (the third tryout's end), as
			# the gameplay branch did: a later numbered session (S7) asks only a save that never did.
			replaced = replaced or (other != null and other.road == SessionDef.NEWCOMER and s.road == &"")
			# M64.9: a series fork (the tryouts) is asked once in each chapter that lists it, by design.
			var sf := ChangeDB.get_fork(f)
			replaced = replaced or (sf != null and sf.series)
			if forks.has(f) and not replaced and not (other != null and other.road != &"" and s.road != &"" and other.road != s.road):
				out.append("campaign: fork %s is asked twice (%s, %s)" % [f, forks[f], s.id])
			forks[f] = s.id
	var upgrades := c.sessions.filter(func(s: SessionDef) -> bool: return s != null and s.chat == SessionDef.CHAT_UPGRADE)
	if upgrades.size() > 1:   # M47.6b: the chat ships once
		out.append("campaign: %d sessions ship the chat (chat = upgrade); one at most" % upgrades.size())
	out.append_array(_item_order_problems(c))
	out.append_array(glitch_problems(c))
	for i in c.sessions.size() - 1:
		var s := c.sessions[i]
		var next := c.sessions[i + 1]
		if s == null or next == null:
			continue
		if s.item != &"" or s.is_show():
			continue   # M63b: an item chapter's next one follows the save's order; its adds carry (carried_basics)
			# M64.9: a tryout's adds are its genre's own (each tryout starts fresh), as the show's
		for cue in s.cue_list():
			# M45a: a path's own basic (PathDef.basics) is per path and per session: each
			# session adds it again, so it does not carry.
			if cue.action == &"add" and cue.problem == "" and not cue.target in next.basics \
					and PathDB.owner_of_basic(cue.target) == &"":
				out.append("campaign: %s adds %s but %s does not have it" % [s.id, cue.target, next.id])
	if c == campaign:
		for e in RuleDB.all():
			out.append_array(RuleDB.problems(e))
		for ev in EventDB.all():
			out.append_array(EventDB.problems(ev))
		for r in reactions:
			out.append_array(r.problems())
			out.append_array(reaction_problems(r, c))
	return out


## M64 (PLAN v10 0.10.2 "Glitches"): the campaign's glitch cues as (session id, event id) pairs, in
## the list's order.
func glitch_cues(c: CampaignDef = campaign) -> Array[Array]:
	var out: Array[Array] = []
	for s in c.sessions:
		if s != null:
			for id in s.glitch_ids():
				out.append([s.id, id])
	return out


## M64: "two or three in the whole campaign": EventPlayer.MAX_GLITCHES glitch cues at most, each
## glitch cued once.
func glitch_problems(c: CampaignDef = campaign) -> Array[String]:
	var out: Array[String] = []
	var cues := glitch_cues(c)
	if cues.size() > EventPlayer.MAX_GLITCHES:
		out.append("campaign: %d glitches are cued (%d at most)" % [cues.size(), EventPlayer.MAX_GLITCHES])
	var where := {}
	for pair in cues:
		if where.has(pair[1]):
			out.append("campaign: glitch %s is cued twice (%s, %s)" % [pair[1], where[pair[1]], pair[0]])
		where[pair[1]] = pair[0]
	return out


## A reaction against the campaign's order (PLAN v9 1.13): after / until are known
## session ids, until not before after; its when and lines name known sessions.
func reaction_problems(r: ReactionDef, c: CampaignDef = campaign) -> Array[String]:
	var out: Array[String] = []
	var order := {}
	for i in c.sessions.size():
		if c.sessions[i] != null:
			order[c.sessions[i].id] = i
	for pair: Array in [[&"after", r.after], [&"until", r.until]]:
		if pair[1] != &"" and not order.has(pair[1]):
			out.append("reaction %s: %s names no session %s" % [r.id, pair[0], pair[1]])
	if r.after != &"" and r.until != &"" and order.has(r.after) and order.has(r.until) \
			and int(order[r.until]) < int(order[r.after]):
		out.append("reaction %s: until %s is before after %s" % [r.id, r.until, r.after])
	var conds: Array[String] = [r.when]
	for l in r.line_list():
		conds.append(String(l.when))
	for cond in conds:
		out.append_array(_died_in_problems(cond, order, "reaction %s" % r.id))
	return out


## Every condition a session's lines and cues hold (died_in: is checked against the order).
func _session_conditions(s: SessionDef) -> Array[String]:
	var out: Array[String] = []
	for l in s.intro_lines() + s.debrief_lines():
		out.append(String(l.when))
	for cue in s.cue_list():
		out.append(cue.cond)
		if cue.line != null:
			out.append(String(cue.line.when))
	return out


static func _died_in_problems(cond: String, ids: Dictionary, where: String) -> Array[String]:
	var out: Array[String] = []
	for part in Line.condition_parts(cond):
		if part.begins_with("died_in:") and not ids.has(StringName(part.trim_prefix("died_in:"))):
			out.append("%s: died_in names no session %s" % [where, part.trim_prefix("died_in:")])
	return out


## PLAN v9 D4: the fields, cue actions, whens and tags that parse but have no runtime
## yet. Each later milestone removes its own entry.
static func _unbuilt_problems(s: SessionDef) -> Array[String]:
	var out: Array[String] = []
	var where := "campaign: %s" % s.id
	for cue in s.cue_list():
		if cue.problem == "" and cue.unbuilt() != "":
			out.append("%s: cue '%s': %s" % [where, cue.source, cue.unbuilt()])
	for cue in s.cue_list():
		if cue.problem == "" and cue.action == &"give" and cue.rank > Loadout.MAX_RANK:
			out.append("%s: cue '%s': rank %d is not built yet (M50.1)" % [where, cue.source, cue.rank])
	# M45a: a path runs when PathDB has it (Auto); a fork:fork_path session fails
	# problems() already (no fork until M47).
	var path_id := s.resolve(&"path") if SessionDef.fork_of(s.path) == &"" else &""
	if path_id != &"" and not PathDB.has(path_id):
		out.append("%s: path %s is not built yet" % [where, path_id])
	# M50.3c: a stage set under a clear goal is built (S10); goal stages itself is not.
	if s.goal == SessionDef.STAGES:
		out.append("%s: stages are not built yet (M50)" % where)
	if s.hud != &"":
		out.append("%s: hud is not built yet (M51)" % where)
	# M65a (PLAN 0.13): The Count is the one boss built; its checkpoints are the fight's own.
	if (s.boss != &"" or s.goal == SessionDef.BOSS) and s.boss != CountFight.ID:
		out.append("%s: boss %s is not built (only %s is, M65)" % [where, s.boss, CountFight.ID])
	if s.checkpoint and s.boss != CountFight.ID:
		out.append("%s: checkpoint is not built yet (M49)" % where)
	return out


# --- The save's campaign -----------------------------------------------------------

## The index of the session the save plays next (PLAN v9 1.14), a pure function of the
## save: `campaign.next` (an id) when it names a known session; a save without the key
## (an M42.2 file) maps its `index` through M42_2_ORDER (7 or more: the session after
## s1_06_playground today); otherwise (next "" on a new or finished save) the session
## after the furthest one done, so content added after the end continues a finished save.
## M43.2: never past the first cooking session (cooking_index()): a save that played the
## old S7 stub (s2_01_tryout done, v0.8.0) lands on the cooking screen, not past it.
func current_index() -> int:
	return mini(_save_index(), cooking_index())


func _save_index() -> int:
	var camp := SaveGame.campaign()
	var next := String(camp.get("next", ""))
	if next != "" and index_of(StringName(next)) >= 0:
		var at_next := index_of(StringName(next))
		if _past_the_road(at_next, camp):
			return _on_road_from(at_next)   # M64.4: a late session off the road, on a save past the show
		return at_next
	if not camp.has("next"):
		var old := int(camp.get("index", 0))
		var mapped := -1
		if old < M42_2_ORDER.size():
			mapped = index_of(M42_2_ORDER[old])
		elif index_of(M42_2_ORDER[M42_2_ORDER.size() - 1]) >= 0:
			mapped = index_of(M42_2_ORDER[M42_2_ORDER.size() - 1]) + 1
		if mapped >= 0:
			return mapped
	var furthest := -1
	var stub := _stub_era(camp)
	for d: Variant in (camp.done as Array):
		if stub and StringName(String(d)) in STUB_DONE:
			continue
		var at := index_of(StringName(String(d)))
		if session(at) != null and session(at).road != &"":
			continue   # M62a: a road chapter is a detour; the main line goes on after the session before it
		furthest = maxi(furthest, at)
	return _on_road_from(furthest + 1)


## M64.4 (coordinator, PLAN 0.10.1 rule 9): after the genre's show comes the finale (M65), not the
## late sessions (S4-S6, S9-S11, all `off_road`). A save standing at one of them that is already past
## the show (it played the show, or the S8 the show replaces) lands on the road's end instead (the
## finale's cooking card, until M65). A jump (--session=, a test, a tool) never played the show: it
## still plays the session it stands at, so the cold runs and their refs keep their data.
func _past_the_road(at: int, camp: Dictionary) -> bool:
	var s := session(at)
	var show := item_chapter(&"genre")
	if s == null or not s.off_road or show == null or at <= index_of(show.id):
		return false
	var done: Array = camp.get("done", [])
	if String(show.id) in done:
		return true
	for o in campaign.sessions:
		if o != null and o.replaced_by == show.id and String(o.id) in done:
			return true
	return false


## M62a: the first session at or after index i that plays on the save's road (a road chapter
## off the road, or one already done, is passed by).
## M64.2 (PLAN v10.1 0.11.1 decision 1): the gameplay items play in list order (the dash, the
## enemies, then the genre's show; G2's saved order is not read here). `exclude`: a chapter being
## completed (not in `done` yet). When it sits among the item chapters the walk starts again at the
## first of them: an older save that played them in its own G2 order may have left one behind it.
func _on_road_from(i: int, shipping: Array[StringName] = [], exclude: StringName = &"") -> int:
	var at := index_of(exclude) if exclude != &"" else -1
	if at >= 0 and at >= _items_start() and at <= _items_end():
		i = _items_start()
	# M64.4: a save inside the off-road stretch (a jump to S4-S6 or S9-S11, a save standing there that
	# never played the show) plays on through it as before; the road itself passes it by.
	var off_stretch := at >= 0 and session(at).off_road and session(at).item == &""
	while session(i) != null:
		var s := session(i)
		if exclude != &"" and (s.id == exclude or s.replaced_by == exclude):
			i += 1   # the chapter being completed, or one it replaces (not in `done` yet)
			continue
		if _due(s, shipping):
			return i
		if off_stretch and s.off_road and s.item == &"" and s.road == &"" and not replaced(s):
			return i
		i += 1
	return i


## M62a: session s plays now: not a road chapter, or one on the save's road not done yet.
func _due(s: SessionDef, shipping: Array[StringName] = []) -> bool:
	if s.off_road:
		return false   # M64.2: out of the flow (the map's chapter, S4); a jump or a save at it plays it
	if replaced(s):
		return false   # M63a: a branch chapter done took its place (S7's tastes after G1)
	if s.road == &"":
		return true
	if s.item != &"" and not item_ready(s, shipping):
		return false   # M63b: a gameplay item already in the save (its forks answered) is passed by
	return on_road(s, shipping) and not String(s.id) in (SaveGame.campaign().get("done", []) as Array)


## M62a (PLAN v10 0.10.2, "The road"): road chapter s is on the save's road. `assets`: X1 picked
## how it looks first; `gameplay`: anything else (how it plays first, or no road: a save that
## passed B6 before X1, a tool's jump), so a look always lands before S9. `shipping`: change ids
## about to ship with the session being completed (its road is not in the save yet).
func on_road(s: SessionDef, shipping: Array[StringName] = []) -> bool:
	if s == null or s.road == &"":
		return true
	var first := road_first()
	for id in shipping:
		var c := ChangeDB.get_change(id)
		if c != null and c.kind == &"road" and c.take != null:
			first = c.take.id
	# M64.9 (PLAN v10.5 0.15.4): the newcomer's road plays its own chapters and the older ones flagged
	# `newcomer` (the look, the enemies); the older roads never play the newcomer's.
	if first == NEWCOMER:
		return s.on_newcomer_road()
	if s.road == SessionDef.NEWCOMER:
		return false
	if s.road == &"both":
		return true   # M63a: `both`, the gameplay branch's chapter, plays on either road
	return (first == &"assets") == (s.road == &"assets")


## M62a: the session after s on the save's road (null past the end): the next one in the list,
## a road chapter off the road or already done passed by. `shipping`: as on_road.
func next_after(s: SessionDef, shipping: Array[StringName] = []) -> SessionDef:
	var i := index_of(s.id) if s != null else -1
	if i < 0:
		return null
	var owed := hud_pass_owed(s)
	if owed != null:
		return owed
	# M64.16 (owner: look, the genre's slot, the enemies, the genres): on the newcomer's road the
	# enemies' chapter plays after the slot's. The list keeps its order (the older roads and every
	# saved index are as they were); only this walk defers it.
	var slot := slot_chapter()
	var en := item_chapter(&"enemies")
	if road_first() == NEWCOMER and slot != null and en != null and index_of(en.id) < index_of(slot.id):
		if s.id == slot.id:
			if _due(en, shipping):
				return en
		elif s.id == en.id:
			return session(_on_road_from(index_of(slot.id) + 1, shipping, s.id))
		elif s.on_newcomer_road():
			var n := _on_road_from(i + 1, shipping, s.id)
			if n == index_of(en.id) and not String(slot.id) in (SaveGame.campaign().get("done", []) as Array):
				n = _on_road_from(n + 1, shipping)
			return session(n)
	return session(_on_road_from(i + 1, shipping, s.id))


## M64.16: the newcomer's chapter that places the genre's slot (the genre's HUD pass), or null.
func slot_chapter() -> SessionDef:
	for g in campaign.sessions:
		if g != null and g.road == SessionDef.NEWCOMER and HudBeats.GENRE in g.pre_forks:
			return g
	return null


## M64.15 (owner: the HUD is finalized before the genres are explored): the genre's HUD pass sits
## before the tryouts now. A save that played its tryouts in the older order (M64.9 to M68) never met
## it: after its last tryout (the one that asks the genre) it still plays that pass, then goes on.
## M64.16 (owner: the enemies come after the genre's slot): the enemies' chapter sits after the pass
## too. A save that played its enemies first (M64.9 to M64.15) and had not reached the pass plays it
## right after them.
func hud_pass_owed(s: SessionDef) -> SessionDef:
	if s == null or road_first() != NEWCOMER:
		return null
	if not (s.tryout_slot > 0 and s.fork == &"fork_path") and not (s.item == &"enemies" and s.on_newcomer_road()):
		return null
	var done := SaveGame.campaign().get("done", []) as Array
	var g := slot_chapter()
	return g if g != null and g.id != s.id and not String(g.id) in done else null


## M47 (D3): the save finished a stub session in STUB_DONE and nothing after it: a STUB_DONE
## id is in `done`, no `done` id comes after it in the campaign, and `next` is "", absent or
## a STUB_DONE id.
func _stub_era(camp: Dictionary = SaveGame.campaign()) -> bool:
	var next := StringName(String(camp.get("next", "")))
	if next != &"" and not next in STUB_DONE:
		return false
	var done: Array = camp.get("done", [])
	var stub_at := -1
	for id in STUB_DONE:
		if String(id) in done:
			stub_at = maxi(stub_at, index_of(id))
	if stub_at < 0:
		return false
	for d: Variant in done:
		if index_of(StringName(String(d))) > stub_at:
			return false
	return true


## M47.6b (PLAN v9.4 0.8, design 2.8): the chat the always-on host opens on, derived (never
## saved): &"chat" once the save is past the session whose `chat` is &"upgrade" (S2) by
## `done`, or by its position (an M42.2-era save maps its index and may have an empty
## `done`), else &"raw" (the terminal).
func chat_style() -> StringName:
	if campaign == null:
		return &"raw"
	# M64.9 (PLAN v10.5 0.15.4 item 4): on the newcomer's road the raw terminal stays until the look's
	# chapter (the cabinet's morph upgrades it there, GameHost; FLAT at that chapter's end): the chat
	# once the save has its look (fork_look answered), never at S3.
	if road_first() == NEWCOMER:
		var look := ChangeDB.get_fork(&"fork_look")
		return &"chat" if look != null and look.is_answered() else &"raw"
	for i in campaign.sessions.size():
		var s := campaign.sessions[i]
		if s != null and s.chat == SessionDef.CHAT_UPGRADE:
			var done: Array = SaveGame.campaign().get("done", [])
			if String(s.id) in done or current_index() > i:
				return &"chat"
			return &"raw"
	return &"raw"


## M64.9 (PLAN v10.5 0.15.4 item 4): session s's end ships the chat (DebriefScreen.chat_upgrade): its
## `chat = upgrade` (S3) on an older road; on the newcomer's road the look's chapter instead (its
## cabinet morph already upgraded it with a drawn look: then nothing is left to do; FLAT: here).
func ships_chat(s: SessionDef) -> bool:
	if s == null:
		return false
	if road_first() == NEWCOMER:
		return s.on_newcomer_road() and &"fork_look" in s.asked_forks()
	return s.chat == SessionDef.CHAT_UPGRADE


## M47.6b (owner answer, design 10 Q9): the forks of earlier sessions the save finished
## (`done`) without answering them, in campaign order. fork_mascot moved from S3's end to
## S2's, so a save that finished S2 before the move gets the body pick at its next beat.
func late_forks(s: SessionDef) -> Array[StringName]:
	var out: Array[StringName] = []
	var at := index_of(s.id) if s != null else -1
	if at <= 0:
		return out
	var done: Array = SaveGame.campaign().get("done", [])
	for j in at:
		var earlier := session(j)
		if earlier == null or not String(earlier.id) in done:
			continue
		for f in earlier.asked_forks():
			var fork := ChangeDB.get_fork(f)
			if fork != null and fork.late and not fork.is_answered() and not f in out:
				out.append(f)
	return out


## M61 (PLAN v10 0.10.3, X1): what the save grows first, its fork_road answer: &"assets" (how it
## looks), &"gameplay" (how it plays), &"" before B6's ask (or a save that passed it before M61).
## M62/M63 route on it.
## M64.9 (PLAN v10.5 0.15.4): with no fork_road answer, NEWCOMER (the newcomer's road: the look, the
## enemies, the tryouts) unless the save already started the older order (legacy_order(): the
## gameplay road, &"" as before). An answered fork_road (an older save's ASSETS) keeps its road.
func road_first() -> StringName:
	var f := ChangeDB.get_fork(&"fork_road")
	var c := f.answer() if f != null else null
	if c != null and c.take != null:
		return c.take.id
	return &"" if legacy_order() else NEWCOMER


const NEWCOMER := SessionDef.NEWCOMER


## M64.9 (PLAN v10.5 0.15.4, "a save standing in an older chapter keeps its order"): the save stands at,
## or finished, a session after S3 that the newcomer's road never plays (the genre's G1, the gameplay
## road's look, the show, S4 to S11 on an older save or a jump). Its `next` and its `done` are read;
## the finale's cooking stub and the chapters the newcomer's road shares are not counted.
func legacy_order() -> bool:
	if campaign == null:
		return false
	var camp := SaveGame.campaign()
	var ids: Array = (camp.get("done", []) as Array).duplicate()
	ids.append(String(camp.get("next", "")))
	if not camp.has("next"):   # an M42.2 save: its index in the old order (as _save_index maps it)
		var old := int(camp.get("index", 0))
		ids.append(String(M42_2_ORDER[mini(old, M42_2_ORDER.size() - 1)]) if old > 3 else "")
	var first := _newcomer_start()
	if first < 0:
		return true
	for id: Variant in ids:
		var at := index_of(StringName(String(id)))
		var o := session(at)
		if o == null or at < first or o.on_newcomer_road() or o.is_cooking():
			continue
		return true
	return false


## M64.9: the index of the first chapter on the newcomer's road (-1: none).
func _newcomer_start() -> int:
	for i in size():
		if session(i) != null and session(i).road != &"" and session(i).on_newcomer_road():
			return i
	return -1


## M62a (PLAN v10 0.10.2 A1-A3): the look the save picked, its fork_look answer: &"pixel", &"flat"
## (no look: the dev desktop), &"" before A1 (Skins.apply_session then follows each session's own
## skin, as before v10). Presentation reads it at boot (Main -> Skins); no gameplay system does.
static func look_pick() -> StringName:
	var f := ChangeDB.get_fork(&"fork_look")
	var c := f.answer() if f != null else null
	return c.take.id if c != null and c.take != null else &""


## M62b (PLAN v10 0.10.2 A4-A5): the HUD style the save picked, its fork_hud answer: a Change.HUDS
## take id (&"player", &"panel", &"plate"), &"" before A4 (or after FLAT: no HUD asked;
## HudStyle then shows ON THE PLAYER, today's). Presentation reads it at boot (Main -> HudStyle).
static func hud_pick() -> StringName:
	var f := ChangeDB.get_fork(&"fork_hud")
	var c := f.answer() if f != null else null
	return c.take.id if c != null and c.take != null else &""


## M63a (PLAN v10 0.10.2 G2): the gameplay branch's items in the player's order (Change.ORDERS take
## ids: &"enemies", &"map", &"dash", &"genre"), from the save's fork_start answers as shipped; the
## ones not placed yet follow in their fork's order. Empty before G2 (or a save that never asked it).
## M63b / M63c read it to order G3-G6.
## M63b: `shipping`, change ids about to ship with the session being completed (G2's places, not in
## the save yet), read after the save's.
static func start_order(shipping: Array[StringName] = []) -> Array[StringName]:
	var out: Array[StringName] = []
	var f := ChangeDB.get_fork(&"fork_start")
	var ids: Array = SaveGame.shipped().duplicate()
	for id in shipping:
		ids.append(String(id))
	if f == null or not (f.is_answered() or shipping.any(func(id: StringName) -> bool: return id in f.options)):
		return out
	for id in ids:
		var c := ChangeDB.get_change(id)
		if c != null and c.fork == f.id and c.take != null and not c.take.id in out:
			out.append(c.take.id)
	for c in f.changes():
		if c.take != null and not c.take.id in out:
			out.append(c.take.id)
	return out


## M63a (owner 2026-11-29): session s is passed by on the way: the branch chapter that replaced it
## (`replaced_by`) is done in the save (S7 after G1's chapter).
func replaced(s: SessionDef) -> bool:
	if s == null or s.replaced_by == &"":
		return false
	if String(s.replaced_by) in (SaveGame.campaign().get("done", []) as Array):
		return true
	# M64.9: on the newcomer's road the chapter that replaced it never plays (the genre's G1 and show,
	# the gameplay road's look): the newcomer's own chapters stand for it, so it is passed by too.
	var by := get_session(s.replaced_by)
	return by != null and by.road != &"" and not by.on_newcomer_road() and road_first() == NEWCOMER


# --- M63b: the gameplay items (PLAN v10 0.10.2 G3-G6) --------------------------------

## M63b: the item chapters (SessionDef.item), in list order.
func item_chapters(c: CampaignDef = campaign) -> Array[SessionDef]:
	var out: Array[SessionDef] = []
	for s in c.sessions:
		if s != null and s.item != &"":
			out.append(s)
	return out


## M64.5 (the road's end, until the finale M65 is built; PLAN 0.10.1 rule 1: no stage card): in a
## live host the cooking finale is not a card but a calm roam in the player's own game. A runtime
## copy of `cooking_def` (the save stays at it; tools and bots still stop at its card): a flow
## chapter in Stage 1 with the genre live (fork_path's answer, the show's weapons and enemies), a
## slow spawner, no ending (a death respawns it), its intro the road-end lines. `roam` marks it.
func roam_session(cooking_def: SessionDef) -> SessionDef:
	var r := cooking_def.duplicate() as SessionDef
	var show := genre_chapter()
	r.roam = true
	r.cooking = PackedStringArray()
	r.flow = true
	r.stage = show.stage if show != null else 1
	r.title = ROAM_TITLE
	r.before_play = PackedStringArray()
	r.auto_start = false
	r.path = &"fork:fork_path"
	if show != null:
		r.weapons = show.weapons.duplicate()
		r.enemies = show.enemies.duplicate()
	# M64.11 (owner 2026-12-01): the roam keeps the chosen genre's mechanics. Its cues are the road-end
	# lines, so the genre's pieces the road's chapter added by cue (the show's or the kept tryout's
	# `answer:path_<id> ...: add <basic>`: packs and the draw shot, gems and levels, crates and the hot
	# reload) are on from the start, and the picked enemies spawn at that chapter's weight.
	var played := genre_played()
	if played != null:
		r.basics = r.basics.duplicate()
		for b in genre_adds(played):
			if not b in r.basics:
				r.basics.append(b)
		if not played.spawn_weights.is_empty():
			r.spawn_weights = played.spawn_weights.duplicate()
	r.goal = SessionDef.SURVIVE
	r.goal_value = ROAM_FOREVER
	r.time_limit = 0.0
	r.enemy_total = -1
	r.enemy_total_by_path = {}
	r.spawn_after = 4.0
	r.spawn_rate = ROAM_SPAWN_RATE
	r.spawn_cap = ROAM_SPAWN_CAP
	r.intro = PackedStringArray(ROAM_INTRO)
	r.resume = PackedStringArray(ROAM_RESUME)
	r.cues = PackedStringArray(ROAM_CUES)
	r.debrief = PackedStringArray()
	r.fork = &""
	r.more_forks = [] as Array[StringName]
	return r


const ROAM_TITLE := "The finale"
const ROAM_FOREVER := 1.0e9
const ROAM_SPAWN_RATE := 0.35
const ROAM_SPAWN_CAP := 0.5
const ROAM_INTRO := ["happy: that's your game. a small one, but yours.",
		"proud: next: one full build, start to end. i'm still building that part.",
		"thinking: stay as long as you like. a few of them will wander in."]
const ROAM_RESUME := ["happy: you're back. the finale's still cooking. the game's yours meanwhile."]
const ROAM_CUES := ["at 90: say thinking: still building. the boss has a face now. no body yet.",
		"at 240: say happy: still here? good. it's nice having a player."]


## M64.9: the chapter the road's end takes its genre from: on the newcomer's road the one that places
## the chosen genre's pieces (its path fork:fork_path, after the tryouts), else the genre's show.
func genre_chapter() -> SessionDef:
	if road_first() == NEWCOMER:
		for s in campaign.sessions:
			if s != null and s.road == SessionDef.NEWCOMER and s.path == &"fork:fork_path":
				return s
	return item_chapter(&"genre")


## M64.11: the chapter where the save's genre was played: on the newcomer's road the tryout that
## tried the genre kept (fork_path's answer), else the genre's show. Null with no genre picked.
func genre_played() -> SessionDef:
	var picked := Unlocks.answer(&"fork_path")
	if picked == null:
		return null
	var path := StringName(String(picked.id).trim_prefix("path_"))
	if road_first() == NEWCOMER:
		for s in campaign.sessions:
			if s != null and s.tryout_slot > 0 and s.resolve(&"path") == path:
				return s
	return item_chapter(&"genre")


## M64.11: the genre's own basics chapter `s` adds by cue for the save's genre (its cues whose
## `answer:path_<id>` parts hold for that genre), in cue order. Data only; nothing is shipped.
func genre_adds(s: SessionDef) -> Array[StringName]:
	var out: Array[StringName] = []
	var picked := Unlocks.answer(&"fork_path")
	if s == null or picked == null:
		return out
	for c in s.cue_list():
		if c.problem != "" or c.action != &"add" or c.target in out or PathDB.owner_of_basic(c.target) == &"":
			continue
		var ok := true
		for part in c.cond.split("&", false):
			var neg := part.begins_with("!")
			var p := part.trim_prefix("!")
			if p.begins_with("answer:path_") and (StringName(p.trim_prefix("answer:")) == picked.id) == neg:
				ok = false
		if ok:
			out.append(c.target)
	return out


## M63b: the item chapter that builds `item` (a Change.ORDERS take id), or null (YOUR GENRE until
## M63c: its slot has no chapter yet, so today's genre sessions play it after the others).
func item_chapter(item: StringName) -> SessionDef:
	for s in item_chapters():
		if s.item == item:
			return s
	return null


## M63b: the campaign's sessions with the item chapters in the save's G2 order (start_order(), the
## rest in list order) where the first of them stands: the order they play and bump the version in.
func play_list() -> Array[SessionDef]:
	var out: Array[SessionDef] = []
	var items := item_chapters()
	var ordered: Array[SessionDef] = []
	if start_order().is_empty():
		# M64.2: no G2 any more: a save that never answered it shipped in the campaign's order.
		for s in campaign.sessions:
			if s != null:
				out.append(s)
		# M64.16: the newcomer's enemies shipped after the genre's slot (unless the save, an older
		# one, has them done first).
		var slot := slot_chapter()
		var en := item_chapter(&"enemies")
		if road_first() == NEWCOMER and slot != null and en != null and out.find(en) < out.find(slot):
			var done := SaveGame.campaign().get("done", []) as Array
			var e_at := done.find(String(en.id))
			var s_at := done.find(String(slot.id))
			if not (e_at >= 0 and (s_at < 0 or e_at < s_at)):
				out.erase(en)
				out.insert(out.find(slot) + 1, en)
		return out
	for item in start_order():
		var s := item_chapter(item)
		if s != null and not s in ordered:
			ordered.append(s)
	for s in items:
		if not s in ordered:
			ordered.append(s)
	var placed := false
	for s in campaign.sessions:
		if s != null and s.item != &"":
			if not placed:
				out.append_array(ordered)
				placed = true
			continue
		out.append(s)
	return out


## M64.2: the index of the first item chapter (-1: none).
func _items_start() -> int:
	for i in size():
		if session(i).item != &"":
			return i
	return -1


## M63b: the index of the last item chapter (-1: none).
func _items_end() -> int:
	var end := -1
	for i in size():
		if session(i).item != &"":
			end = i
	return end


## M63b: item chapter s is still to play: not done, not replaced, and some fork it asks still
## unanswered in the save (and not about to ship): a save that already has the item (an older one
## that picked its dash at B6) passes it by.
func item_ready(s: SessionDef, shipping: Array[StringName] = []) -> bool:
	if s == null or s.item == &"" or s.off_road or String(s.id) in (SaveGame.campaign().get("done", []) as Array) or replaced(s):
		return false   # M64.2: an off-road item (the map) is never ready
	# M64.3: the HUD passes a chapter asks at its start (pre_forks: the show's P4) never make it ready.
	if s.end_forks().is_empty():
		# M63c (G6, the genre's show asks nothing): ready once the genre is picked (or about to ship),
		# unless the save already played a session it replaces (an older save past S8 passes it by).
		var done := SaveGame.campaign().get("done", []) as Array
		for o in campaign.sessions:
			if o != null and o.replaced_by == s.id and String(o.id) in done:
				return false
		var path_fork := ChangeDB.get_fork(&"fork_path")
		return path_fork != null and (path_fork.is_answered()
				or shipping.any(func(id: StringName) -> bool: return id in path_fork.options))
	for f in s.end_forks():
		var fork := ChangeDB.get_fork(f)
		if fork != null and not fork.is_answered() and not shipping.any(func(id: StringName) -> bool: return id in fork.options):
			return true
	return false


## M63b (G3-G6): the index of the item chapter that plays next, or -1 when none is left.
## M64.2 (PLAN v10.1 0.11.1 decision 1): in list order (the dash, the enemies, the genre's show),
## whatever G2 order an older save holds; the off-road map is never one. `exclude`: the chapter
## being completed.
func next_item_index(shipping: Array[StringName] = [], exclude: StringName = &"") -> int:
	for s in item_chapters():
		if s.id != exclude and item_ready(s, shipping):
			return index_of(s.id)
	return -1


## M63b (PLAN v10 0.10.3, "the world rebuilt from the beats done and the answers given"): the basics
## an item chapter starts with from the items the save already has: the walls (`level`) once the
## map's fork_layout is answered, the dash once fork_dash is. Empty for every other session (their
## data lists what they have). Main hands them to RunState.carried_basics at boot.
func carried_basics(s: SessionDef) -> Array[StringName]:
	var out: Array[StringName] = []
	if s == null or (s.item == &"" and s.road == &""):
		return out
	# M64.4 (the flow review's C3): the assets road's look chapter (before the dash's) lists no dash
	# of its own, so it carries the dash only from a save that already has it.
	var item_like := s.item != &"" or s.road == &"assets"
	var layout := ChangeDB.get_fork(&"fork_layout")
	if item_like and layout != null and layout.is_answered() and not &"level" in s.basics:
		out.append(&"level")
	if not &"dash" in s.basics and dash_carried(s, item_like):
		out.append(&"dash")
	return out


## M64.6 (PLAN v10.3 0.15.1 item 4): road chapter s starts with the dash: an item chapter or the
## assets road's look once fork_dash is answered (as M64.4); any road chapter once the save got its
## dash by playing (the dash's old chapter done, or a chapter that asks P3 done: the dash was taught
## there, or an older save placed its HUD before the dash existed and gets the basic one). A jump
## (no `done`) to the gameplay road's look leaves the dash to its P3, so the lesson plays there.
func dash_carried(s: SessionDef, item_like: bool) -> bool:
	var f := ChangeDB.get_fork(&"fork_dash")
	if item_like and f != null and f.is_answered():
		return true
	return dash_played()


## M64.6: the save played its way to a dash: the dash's chapter (s1_dash, off the road since M64.6)
## or a chapter that asks P3 (the dash is taught there) is done.
func dash_played() -> bool:
	var done := SaveGame.campaign().get("done", []) as Array
	for o in campaign.sessions:
		if o == null or not String(o.id) in done:
			continue
		if o.item == &"dash" or DashLesson.PLAYER_FORK in o.asked_forks():
			return true
	return false


## M64.6: session s is where this save got its dash from the AI (DashLesson: fork_dash answered with a
## patch of its own, inside the chapter): the first session in play order that asks P3 and plays on
## the save, on a save that has the dash and never played the dash's own chapter. The version folds
## (the title's odometer) add that patch after s.
func taught_dash(s: SessionDef) -> bool:
	if s == null or not DashLesson.teaches(s):
		return false
	var f := ChangeDB.get_fork(&"fork_dash")
	if f == null or not f.is_answered():
		return false
	var done := SaveGame.campaign().get("done", []) as Array
	var dash_chapter := item_chapter(&"dash")
	if dash_chapter != null and String(dash_chapter.id) in done:
		return false
	for o in play_list():
		if o != null and DashLesson.teaches(o) and plays(o):
			return o == s
	return false


## M63b: the item chapters build each item once and sit side by side in the list (the routing plays
## them in the save's order from the first one).
func _item_order_problems(c: CampaignDef) -> Array[String]:
	var out: Array[String] = []
	var seen := {}
	var first := -1
	var last := -1
	for i in c.sessions.size():
		var s := c.sessions[i]
		if s == null or s.item == &"":
			continue
		if seen.has(s.item):
			out.append("campaign: item %s is built twice (%s, %s)" % [s.item, seen[s.item], s.id])
		seen[s.item] = s.id
		first = i if first < 0 else first
		last = i
	for i in range(maxi(first, 0), last + 1):
		# M64.2: a road chapter may sit among them (the gameplay road's look, before the genre's show)
		if c.sessions[i] != null and c.sessions[i].item == &"" and c.sessions[i].road == &"":
			out.append("campaign: %s sits among the item chapters" % c.sessions[i].id)
	return out


## M63a: session s plays on this save, done or still ahead (the title's odometer counts the versions
## of the sessions that play): on its road; a session a branch chapter replaces plays only when that
## chapter does not (S7 on a save that passed Stage 1 before G1 existed); a branch chapter the save
## went past without playing it does not.
func plays(s: SessionDef) -> bool:
	if s == null or not on_road(s):
		return false
	if s.off_road:
		return String(s.id) in (SaveGame.campaign().get("done", []) as Array)   # M64.2: only if it was played
	if s.replaced_by != &"":
		if road_first() == NEWCOMER and replaced(s):   # M64.9: passed by on the newcomer's road
			return String(s.id) in (SaveGame.campaign().get("done", []) as Array)
		return not plays(get_session(s.replaced_by))
	var done := SaveGame.campaign().get("done", []) as Array
	if String(s.id) in done or not _replaces_some(s):
		return true
	var at := index_of(s.id)
	for id in done:
		if index_of(StringName(str(id))) > at:
			return false   # passed by: the save was past it before it existed
	return true


func _replaces_some(s: SessionDef) -> bool:
	for o: SessionDef in campaign.sessions:
		if o != null and o.replaced_by == s.id:
			return true
	return false


## M63a: the session that opens the front door on this save: FRONT_DOOR_SESSION (S7), or, once a
## branch chapter replaced it, the session after it on the save's road (S8), whose stage card then
## plays S7's door beat.
func front_door_session() -> SessionDef:
	var s := get_session(FRONT_DOOR_SESSION)
	if s == null or not replaced(s):
		return s
	# M63c: the first Stage 2 session that takes its place, done or not (S8 once G1 replaced S7; the
	# gameplay road's look once G6 replaced S8 too), so the door does not move on as it is done.
	for i in range(index_of(s.id) + 1, size()):
		var o := session(i)
		if o != null and not replaced(o) and (o.road == &"" or on_road(o)):
			return o
	return null


## M63a: the door beat's lines session s's stage card plays: its own, or S7's when s opens the front
## door in S7's place (front_door_session).
func door_lines(s: SessionDef) -> Array[Line]:
	if s == null:
		return [] as Array[Line]
	if not s.door_beat.is_empty():
		return s.door_beat_lines()
	var front := get_session(FRONT_DOOR_SESSION)
	if front != null and front != s and replaced(front) and front_door_session() == s:
		return front.door_beat_lines()
	return [] as Array[Line]


## Is the save stub-era (M47, D3)? Tests and the report read it.
func stub_era() -> bool:
	return _stub_era(SaveGame.campaign())


## The session the save plays next; the cooking session (M43.2) when nothing playable is
## left (is_done() is true then: the flow shows the cooking screen, a dev jump plays it);
## null past the end.
func current() -> SessionDef:
	return session(current_index())


## Nothing playable is left: the save stands at the first cooking session (M43.2) or past
## the last session.
func is_done() -> bool:
	return current_index() >= cooking_index()


## The index of the first session still cooking (SessionDef.cooking), or size() if none.
func cooking_index() -> int:
	for i in size():
		if campaign.sessions[i] != null and campaign.sessions[i].is_cooking():
			return i
	return size()


## The session the cooking screen shows (M43.2), or null when no session is cooking.
func cooking() -> SessionDef:
	return session(cooking_index())


## Has the save started the campaign (a session done or attempted)?
func started() -> bool:
	return current_index() > 0 or not (SaveGame.campaign().attempts as Dictionary).is_empty()


## M60a (PLAN v10 0.10.2, the opening O1-O4): due on a fresh campaign only: no beat finished,
## no session done or tried, the save at the first session, and no --session= jump this
## process. A save with campaign progress from the session structure never sees it (M60a; the
## old-save rule of 0.10.6 is M60b's). The boot's own checks (--autostart) are StartScreen's.
func opening_due() -> bool:
	if campaign == null or jumped:
		return false
	var c := SaveGame.campaign()
	if SaveGame.campaign_beat() != "" or not (c.get("done", []) as Array).is_empty():
		return false
	return not started()


## M60b (PLAN v10 0.10.3, "Save and versions"): every beat campaign.beat can hold, in play
## order: the opening's last (O4, Opening.DONE_BEAT), then the basics' (SessionDef.beats, chapter
## by chapter). A chapter is the checkpoint: when it is done its last beat is saved, and a Continue
## resumes at the start of the chapter after it.
## M61: x1_road (B6's chapter asks X1 after its kills) closes the basics.
## M62a: a1_style, a2_land, a3_like (the look's chapter, on either road).
## M62b: a4_hud, a5_hud_land, a6_done (the HUD, in the same chapter; A6 closes the assets branch).
## M63a: g1_genre, g2_start (the gameplay branch's chapter: the genre, then where to start; it plays
## after x1_road on the gameplay road, after a6_done on the assets road).
## M63b: g3_enemies, g4_map, g5_dash (the gameplay items, one chapter each, in list order; they play
## in the save's G2 order).
const BEATS: Array[String] = ["o4_joy", "b1_square", "b2_movement", "b3_enemies", "b4_fix", "b5_again",
		"b6_gun", "x1_road", "a1_style", "a2_land", "a3_like", "a4_hud", "a5_hud_land", "a6_done",
		"g1_genre", "g2_start", "g3_enemies", "g4_map", "g5_dash", "g6_genre",
		"t1_explore", "t2_tryout", "t3_tryout", "t4_tryout", "t5_genre_hud", "t6_doors", "f2_count"]


## M60b: where beat `id` sits in BEATS (-1: none or unknown).
func beat_index(id: String) -> int:
	return BEATS.find(id)


## M60b (PLAN v10 0.10.6): the save holds campaign progress from the session structure (before
## v10): no beat saved, and a session done or attempted or the save past S0. StartScreen starts
## such a save over at O1 (settings kept; the old file is kept aside, SaveGame.keep_aside_v9).
func old_progress() -> bool:
	if campaign == null or SaveGame.campaign_beat() != "":
		return false
	var c := SaveGame.campaign()
	return not (c.get("done", []) as Array).is_empty() or not (c.get("attempts", {}) as Dictionary).is_empty() \
			or current_index() > 0


## The attempt the save is on at session id (1 = first try).
func attempt(id: StringName) -> int:
	return SaveGame.attempts(id) + 1


## The game scene's session: the save's current one while the campaign is active, else
## null (the run loop). A --session=<id> argument makes the campaign active and jumps
## there, once per process. --dash=<style> (M42.1, with --session=) answers fork_dash with
## that style first, so a jump plays S4-S6 with any dash (keep --autostart with it: the
## pick is shipped like a debrief's, and only --autostart keeps it off the real save).
## --dash-aim=<aim|move> (M42.2) answers fork_dash_aim the same way. PLAN v9 1.1 (M43):
## --answer=<fork>=<change> (repeatable) answers any fork (the dash flags are its aliases),
## then every fork an earlier session asks that is still unanswered gets option 0. All of
## it is read only inside the --session= branch (the bot's own --dash= / --answer= flags
## never reach here; read_jump_args).
func session_for_game() -> SessionDef:
	if not _arg_read:
		_arg_read = true
		read_jump_args(OS.get_cmdline_user_args())
	return current() if active else null


## The game's command-line jump (session_for_game, split out so a test can hand it any
## args): a --session=<id> jumps there, makes the campaign active and answers forks from
## --answer= / --dash= / --dash-aim= (answers_from_args) then every earlier fork with
## option 0. Without --session= nothing is parsed, shipped or activated. True on a jump.
func read_jump_args(args: PackedStringArray) -> bool:
	var did_jump := false
	for arg in args:
		if arg.begins_with("--session="):
			var id := StringName(arg.trim_prefix("--session="))
			if jump_to(id):
				active = true
				did_jump = true
				self.jumped = true   # M47.4: a dev jump replays S7's full door beat
				var answers := answers_from_args(args)
				for f: StringName in answers:
					answer_fork(f, answers[f])
				answer_earlier_forks(id)
			else:
				push_warning("No session %s" % id)
	return did_jump


## fork id -> change id from command-line arguments: every --answer=<fork>=<change>, then
## the aliases --dash=<style> (fork_dash=dash_<style>; "none" and unknown styles answer
## nothing) and --dash-aim=<aim> (fork_dash_aim=dashdir_<aim>). One rule, the bot's too
## (bot_runs builds its answers with this function): an --answer= wins over an alias for
## the same fork wherever it stands, and among valid flags of one kind the first wins
## (a first --dash=none answers nothing and a later --dash= does not either).
static func answers_from_args(args: PackedStringArray) -> Dictionary:
	var out := {}
	for a in args:
		if a.begins_with("--answer="):
			var pair := a.trim_prefix("--answer=")
			var eq := pair.find("=")
			if eq <= 0 or eq == pair.length() - 1:
				push_warning("Bad %s (--answer=<fork>=<change>)" % a)
				continue
			var f := StringName(pair.left(eq))
			if not out.has(f):
				# M63a: fork=a,b is the tools' list of a fork's asks in turn (G2); the first answers.
				out[f] = StringName(pair.substr(eq + 1).get_slice(",", 0))
	var dash_seen := false   # the first --dash= decides, "none" too (it answers nothing)
	for a in args:
		if a.begins_with("--dash="):
			var style := StringName(a.trim_prefix("--dash="))
			if not style in Change.DASHES and style != &"none":
				push_warning("No dash %s (%s)" % [style, Change.DASHES])
				continue
			if dash_seen:
				continue
			dash_seen = true
			if style != &"none" and not out.has(&"fork_dash"):
				out[&"fork_dash"] = StringName("dash_%s" % style)
		elif a.begins_with("--dash-aim="):
			var aim := StringName(a.trim_prefix("--dash-aim="))
			if not aim in Change.DASH_AIMS:
				push_warning("No dash direction %s (%s)" % [aim, Change.DASH_AIMS])
			elif not out.has(&"fork_dash_aim"):
				out[&"fork_dash_aim"] = StringName("dashdir_%s" % aim)
	return out


## Answers fork_id with change_id unless it is answered: shipped like a debrief pick (a
## patch, as the dash flags always did; in memory until a write), and a mascot option
## gives the AI its body. False (with a warning) for an unknown fork or a change that is
## not one of its options.
func answer_fork(fork_id: StringName, change_id: StringName) -> bool:
	var f := ChangeDB.get_fork(fork_id)
	if f == null:
		push_warning("No fork %s" % fork_id)
		return false
	if not change_id in f.options or ChangeDB.get_change(change_id) == null:
		push_warning("%s is not an option of %s (%s)" % [change_id, fork_id, f.options])
		return false
	if f.series:   # M64.9: a place, unless placed; the last one left follows the second pick
		if not f.is_answered() and not SaveGame.has_shipped(change_id):
			SaveGame.ship(change_id, GameVersion.PATCH)
			var rest := f.unplaced()
			if rest.size() == 1 and f.changes().size() > 1:
				SaveGame.ship(rest[0].id, GameVersion.PATCH)
		return true
	if not f.is_answered():
		SaveGame.ship(change_id, GameVersion.PATCH)
		var c := ChangeDB.get_change(change_id)
		if c.kind == &"mascot" and c.take != null:
			SaveGame.set_mascot(c.take.id)
	return true


## Ships dash_<style> unless fork_dash is answered (the bot's --dash=; answer_fork).
## False for a style that is not in Change.DASHES.
func answer_dash(style: StringName) -> bool:
	if not style in Change.DASHES:
		push_warning("No dash %s (%s)" % [style, Change.DASHES])
		return false
	answer_fork(&"fork_dash", StringName("dash_%s" % style))
	return true


## Ships dashdir_<aim> unless fork_dash_aim is answered (the bot's --dash-aim=; answer_fork).
## False for a direction that is not in Change.DASH_AIMS.
func answer_dash_aim(aim: StringName) -> bool:
	if not aim in Change.DASH_AIMS:
		push_warning("No dash direction %s (%s)" % [aim, Change.DASH_AIMS])
		return false
	answer_fork(&"fork_dash_aim", StringName("dashdir_%s" % aim))
	return true


## A jump to `id` (--session=, PLAN v9 1.1): every fork a session before it asks, still
## unanswered, gets its option 0, then the session's own "fork:" enemies (answer_forks).
func answer_earlier_forks(id: StringName) -> void:
	var i := index_of(id)
	if i < 0:
		return
	# M64.9: a jump to a chapter of the newcomer's road answers that road's earlier asks too (the
	# tryouts' places, the genre), never the look; a jump anywhere else answers them never.
	var to_newcomer := session(i).road == SessionDef.NEWCOMER
	for j in i:
		var new_road := to_newcomer and session(j).road == SessionDef.NEWCOMER
		if session(j).road != &"" and session(j).item == &"" and not new_road:
			continue   # M62a: a jump picks no look (the session's own skin plays, as before v10)
		for f in session(j).asked_forks():
			var fork := ChangeDB.get_fork(f)
			if session(j).item != &"" and _numbered_asker(f) != null:
				continue   # M63b: a gameplay item's fork a numbered session asks is left to it (S4, S9)
			if fork != null and not fork.is_answered() and not fork.changes().is_empty():
				var first: Change = fork.unplaced()[0] if fork.series else fork.placing_order()[0]
				answer_fork(f, first.id)
	answer_forks(session(i))


## M63b: the numbered session (road "") that asks fork `fork_id`, or null: a jump answers a
## gameplay item's fork where it did before the items existed (fork_enemy at S4, fork_layout at S9;
## the dash forks, which only G5 asks now, at G5's place).
func _numbered_asker(fork_id: StringName) -> SessionDef:
	for s in campaign.sessions:
		if s != null and s.road == &"" and fork_id in s.asked_forks():
			return s
	return null


## Answers, with their first option, the forks a session's enemies name ("fork:<id>")
## that the save has not answered: a session jumped to (--session=) still gets its
## forked enemy. Ships the change like a debrief pick would (in memory until a write).
func answer_forks(s: SessionDef) -> void:
	if s == null:
		return
	for e in s.enemies:
		var fork_id := SessionDef.fork_of(e)
		if fork_id == &"":
			continue
		var f := ChangeDB.get_fork(fork_id)
		if f != null and not f.is_answered() and not f.changes().is_empty():
			answer_fork(fork_id, f.changes()[0].id)


## Every shelved option of the forks asked by stage `stage`'s sessions, in order (PLAN v9
## 1.1: the shelf for Phase 8). Empty for a fork still unanswered (Fork.shelf()). M63b: each fork
## once, at its first place (an item chapter asks a fork the session it replaces still lists).
func shelf(stage: int) -> Array[Change]:
	var out: Array[Change] = []
	var seen: Array[StringName] = []
	for s in campaign.sessions:
		if s == null or s.stage != stage:
			continue
		for f in s.asked_forks():
			var fork := ChangeDB.get_fork(f)
			if fork != null and not f in seen:
				seen.append(f)
				out.append_array(fork.shelf())
	return out


## The next session becomes `id` (in memory; written with the next session done).
func jump_to(id: StringName) -> bool:
	var i := index_of(id)
	if i < 0:
		return false
	SaveGame.set_campaign_position(i, id)
	return true


## A stage card plays before session s (PLAN v9 2): its stage is past 1, has a title, and
## no session of it is done or retried yet (Retry does not show it again).
func stage_card_due(s: SessionDef) -> bool:
	if s == null or s.stage <= 1 or not campaign.stage_titles.has(s.stage):
		return false
	var camp := SaveGame.campaign()
	var stub := _stub_era(camp)
	for other in campaign.sessions:
		if other == null or other.stage != s.stage or (stub and other.id in STUB_DONE):
			continue   # M47 (D3): the old stub's done entry does not count
		if String(other.id) in (camp.done as Array) or int((camp.attempts as Dictionary).get(String(other.id), 0)) > 0:
			return false
	return true


## M47.4 (PLAN 1.16): the title replaces the raw start screen once the save's progress is at
## S7 or later: S7 done (the old stub's done S7 counts) or attempted, the save past it, or
## standing at it after the door beat played (quit mid-S7). A save standing at S7 that never
## played it (the end of Stage 1) still gets the raw screen: the beat shows it change.
## M63a: once a branch chapter replaced S7, the session that opens the door in its place (S8) counts.
func front_door_open() -> bool:
	var door := front_door_session()
	var at := index_of(door.id) if door != null else -1
	if at < 0:
		return false
	var camp := SaveGame.campaign()
	if String(door.id) in (camp.done as Array):
		return true
	if int((camp.attempts as Dictionary).get(String(door.id), 0)) > 0:
		return true
	var now := current_index()
	return now > at or (now >= at and bool(Settings.get_value("front_door_seen")))


## M47.4 (PLAN 3.2): S7's stage card plays its door beat first when the save has not seen
## the front door yet, or on a dev jump (--session=), which replays it in full.
## M63a: S8's card plays S7's beat once a branch chapter replaced S7 (door_lines).
func door_beat_due(s: SessionDef) -> bool:
	if s == null or door_lines(s).is_empty() or not stage_card_due(s):
		return false
	return jumped or not bool(Settings.get_value("front_door_seen"))


## The context Line conditions read (Line.passes).
## events: the scripted events played this attempt (String ids; the debrief's event:<id>).
## moved_on: the player chose Move on after a death (the `ended` condition, M42).
func line_context(s: SessionDef, outcome: StringName = &"", hits := -1, events: Array = [],
		moved_on := false) -> Dictionary:
	var ctx := {"attempt": attempt(s.id), "mascot": SaveGame.mascot(), "shipped": SaveGame.shipped(),
			"events": events, "dash": Unlocks.dash_answer(), "dash_aim": Unlocks.dash_aim_answer(),
			"attempts_by_session": SaveGame.campaign().attempts, "looked": look_pick() != &"",
			"seen": (SaveGame.campaign().events_seen as Array).duplicate()}
	# M64.9: a tryout's `answer:path_<id>` lines read the genre it tries (the show's own cues, unchanged),
	# as if that genre were picked; nothing is shipped.
	if s != null and s.tryout_slot > 0:
		var tried := s.resolve(&"path")
		if tried != &"" and not StringName("path_%s" % tried) in (ctx.shipped as Array):
			var shipped: Array = (ctx.shipped as Array).duplicate()
			shipped.append(StringName("path_%s" % tried))
			ctx.shipped = shipped
	if outcome != &"":
		ctx.outcome = outcome
		ctx.moved_on = moved_on
	if hits >= 0:
		ctx.hits = hits
	# M50.1b: the `fused` / `misfused` conditions (this attempt's run log; Arsenal only).
	ctx.fused = false
	ctx.misfused = false
	ctx.evolved = false   # M50.4c1: an evolution this attempt (Auto only)
	# M50.2b: give_kept / give_taken (this attempt's give steps), made:<id> (its fusions).
	ctx.give_kept = false
	ctx.give_taken = false
	ctx.made = []
	for e: Dictionary in RunState.run_log:
		if e.get("event") == &"evolved":
			ctx.evolved = true
		elif e.get("event") == &"fused":
			ctx.fused = true
			(ctx.made as Array).append(String(e.get("weapon", "")))
		elif e.get("event") == &"fuse_fail":
			ctx.misfused = true
		elif e.get("event") == &"give_choice":
			if String(e.get("choice", "")) == "keep":
				ctx.give_kept = true
			else:
				ctx.give_taken = true
	return ctx


## The version the save reaches when `s` is done.
func version_after(s: SessionDef) -> GameVersion:
	var v := SaveGame.version()
	if not String(s.id) in (SaveGame.campaign().done as Array):
		v.bump(s.bump)
	return v


## Session s is done (won, stopped, or moved on after a death): ship and move on.
## pick: the option chosen in the debrief's first fork (shipped with the session; a
## mascot option also gives the AI its body), or null. more_picks: the options of its
## later forks (M42.1), in order. One version bump for the session, none per pick.
func complete(s: SessionDef, pick: Change = null, more_picks: Array[Change] = []) -> void:
	var ships: Array[StringName] = s.ships.duplicate()
	var all: Array[Change] = []
	if pick != null:
		all.append(pick)
	all.append_array(more_picks)
	for c in all:
		if c == null:
			continue
		ships.append(c.id)
		if c.kind == &"mascot":
			SaveGame.set_mascot(c.take.id)
	# M62a: the next session on the save's road (a road chapter is passed by off its road), read
	# with this session's picks: S3's road ships here.
	var after := next_after(s, ships)
	if not s.roam:
		SaveGame.add_campaign_kills(RunState.kills)   # M65a: the number The Count counts up from
	SaveGame.campaign_done(s.id, s.bump, ships, index_of(after.id) if after != null else size(),
			after.id if after != null else &"")
	# M60b (PLAN v10 0.10.3): a flow chapter saves its last beat, by its own way on or a debrief's.
	if s.flow and s.done_beat() != "":
		SaveGame.set_campaign_beat(s.done_beat())


## A death, then Retry: one more attempt, same session.
func retry(s: SessionDef) -> void:
	SaveGame.count_attempt(s.id)


## The telemetry line of one played attempt (PLAN v8 1.8, schema 4). choice: next,
## retry or move_on. Call before complete()/retry(), so attempt and version are this
## attempt's. reactions, edits, events and fork fill in from M38-M41. M42.1 (additive,
## schema still 4): `fork` stays the first pick's record; `forks` lists every pick of the
## attempt (pick, then more_picks), `dash` is the dash style after them. M42.2 (additive):
## `dash_aim` is where the dash goes after them (aim or move).
func telemetry_record(s: SessionDef, run_record: Dictionary, outcome: StringName, hits: int,
		choice: StringName, build := "", pick: Change = null, reactions: Array[String] = [],
		edits: Array = [], events: Array = [], more_picks: Array[Change] = [],
		path_runner: Node = null) -> Dictionary:
	var fork_record: Variant = null
	var mascot := SaveGame.mascot()
	var dash := Unlocks.dash_answer()
	var dash_aim := Unlocks.dash_aim_answer()
	var all: Array[Change] = []
	if pick != null:
		all.append(pick)
	all.append_array(more_picks)
	var fork_records: Array = []
	for c in all:
		if c == null:
			continue
		var rec := _fork_record(c)
		fork_records.append(rec)
		if c == pick:
			fork_record = rec
		if c.kind == &"mascot":
			mascot = c.take.id
		elif c.kind == &"dash":
			dash = c.take.id
		elif c.kind == &"dash_aim":
			dash_aim = c.take.id
	var rec := {
		"schema": Telemetry.CAMPAIGN_SCHEMA,
		"type": "campaign",
		"session_id": Telemetry.session(),
		"timestamp": Time.get_datetime_string_from_system(true),
		"build": build,
		"seed": RunState.run_seed,
		"session": String(s.id),
		"stage": s.stage,
		"index": index_of(s.id),
		"attempt": attempt(s.id),
		"outcome": String(outcome),
		"choice": String(choice),
		"moved_on": choice == &"move_on",
		"duration": run_record.get("duration", snappedf(RunState.game_time, 0.01)),
		"real_duration": run_record.get("real_duration", snappedf(RunState.real_time(), 0.01)),
		"goal": run_record.get("goal", {}),
		# M47.6c1 (design 2.10, additive): why it ended and the fixed set it had.
		"end": run_record.get("end", ""),
		"enemy_total": run_record.get("enemy_total", -1),
		"spawned": run_record.get("spawned", 0),
		"start": run_record.get("start", []),   # M47.6c2: where the player started
		"deaths": 1 if outcome == &"died" else 0,
		"kills": RunState.kills,
		"hits_taken": hits,
		"reactions": reactions,
		"edits": edits,
		"events": events,
		"fork": fork_record,
		"forks": fork_records,
		"dash": String(dash),
		"dash_aim": String(dash_aim),
		"mascot": String(mascot),
		"reduce_flashing": bool(SaveGame.setting("reduce_flashing")),
		"game_version": SaveGame.version().label(),
		"bot": bool(run_record.get("bot", false)),
		"invincible": RunState.invincible,
		# PLAN v9 1.15 (M45b, additive: the schema stays 4): shots refused at their cap.
		"enemy_shots_refused": RunState.enemy_shots_refused,
		"player_shots_refused": RunState.player_shots_refused,
	}
	rec.merge(path_record(s, path_runner))
	return rec


## PLAN v9 1.15 (M47, additive: the schema stays 4): the path keys of a campaign line. path:
## the answered path ("" in a tryout and Stage 1); fp: the play fingerprint (null in a
## tryout and without a path); fp_tastes / swaps: a tryout's per-taste fingerprints and its
## swaps ("arsenal@14.5"); weapons {id: rank}; pickups {kind: n}; kill_heal n; picks
## [{at, offer, pick}]; replay (a replay-as-path, SaveGame.in_replay()).
func path_record(s: SessionDef, runner: Node = null) -> Dictionary:
	var tryout := s != null and s.tryout
	var out := {"path": "" if tryout or s == null else String(s.resolve(&"path")), "fp": null,
			"fp_tastes": {}, "swaps": [], "weapons": {}, "pickups": {}, "kill_heal": 0, "picks": [],
			"replay": SaveGame.in_replay()}
	for e: Dictionary in RunState.run_log:
		match e.get("event"):
			&"path_swapped":
				if tryout:
					(out.swaps as Array).append("%s@%.1f" % [e.get("to", ""), float(e.get("time", 0.0))])
			&"pick":
				(out.picks as Array).append({"at": snappedf(float(e.get("time", 0.0)), 0.1),
						"offer": e.get("offer", []), "pick": e.get("pick", "")})
			&"kill_heal":
				out.kill_heal = int(out.kill_heal) + 1
			&"door":   # M68 (additive, only in a doors session): [{at, offer, pick}]
				if not out.has("doors"):
					out.doors = []
				(out.doors as Array).append({"at": snappedf(float(e.get("time", 0.0)), 0.1),
						"offer": e.get("offer", []), "pick": e.get("pick", "")})
	if runner == null:
		return out
	out.pickups = (runner.get(&"pickup_kinds") as Dictionary).duplicate()
	var lo: Loadout = runner.call(&"loadout")
	if lo != null:
		for w in lo.slots + lo.passives:
			(out.weapons as Dictionary)[String(w.def.id)] = w.rank
	if tryout:
		out.fp_tastes = (runner.get(&"taste_fps") as Dictionary).duplicate()
	elif String(out.path) != "":
		out.fp = runner.call(&"fingerprint")
	# M50.4a (additive, Auto's level-ups only, not a tryout): levels reached, what each
	# level-up took, ranks at the end.
	var pdef: PathDef = runner.get(&"def")
	if not tryout and pdef != null and pdef.growth == &"levelups" and String(out.path) != "":
		out.levels = int(runner.call(&"level"))
		out.level_picks = (runner.get(&"level_picks") as Dictionary).duplicate()
		out.ranks_end = (out.weapons as Dictionary).duplicate()
		# M50.4b (additive): the passive items held at the end, id -> level.
		var items_end := {}
		if lo != null:
			for it in lo.items:
				items_end[String(it.def.id)] = it.level
		out.items_end = items_end
		# M50.4c1 (additive): the evolutions made, the nerf and when EVOLVE first lit (-1 never).
		out.evolutions = (runner.get(&"evolutions") as Array).duplicate(true)
		out.nerf = (runner.get(&"nerf") as Dictionary).duplicate()
		out.evolve_ready_s = float(runner.get(&"evolve_ready_t"))
	# M50.1a (additive, Arsenal's packs only): packs, what was taken, ranks at the end.
	if runner.has_method(&"pack_path") and bool(runner.call(&"pack_path")):
		out.packs = int(runner.call(&"packs"))
		out.pack_picks = (runner.get(&"pack_picks") as Dictionary).duplicate()
		# M50.2a (additive): packs with fewer than 3 cards, 1-card toasts, rare cards shown.
		out.packs_short = int(runner.get(&"packs_short"))
		out.packs_toast = int(runner.get(&"packs_toast"))
		out.rares_shown = int(runner.get(&"rares_shown"))
		# M50.6 (additive): the stack: packs opened, left unopened, carried in, the most stacked,
		# and the epic cards shown.
		out.packs_opened = int(runner.get(&"packs_opened"))
		out.packs_left = int(runner.call(&"pack_stack"))
		out.packs_carried = int(runner.get(&"packs_carried"))
		out.stack_peak = int(runner.get(&"stack_peak"))
		out.epics_shown = int(runner.get(&"epics_shown"))
		# M50.3a (additive): the launcher's mines laid and blown (the run log's mine events).
		var mines := {"laid": 0, "blown": 0}
		for e: Dictionary in RunState.run_log:
			if e.get("event") == &"mine_laid":
				mines.laid = int(mines.laid) + 1
			elif e.get("event") == &"mine_blown":
				mines.blown = int(mines.blown) + 1
		out.mines = mines
		# M50.3b (additive): Cluster's bomblets thrown and refused at the player budget.
		var bomblets := 0
		var bomblets_refused := 0
		for e: Dictionary in RunState.run_log:
			if e.get("event") == &"cluster_burst":
				bomblets += int(e.get("bomblets", 0))
				bomblets_refused += int(e.get("refused", 0))
		out.bomblets = bomblets
		out.bomblets_refused = bomblets_refused
		out.ranks_end = (out.weapons as Dictionary).duplicate()
		var top := 0
		for r: Variant in (out.weapons as Dictionary).values():
			top = maxi(top, int(r))
		out.max_rank = top
		# M50.1b (additive): fusions made, the misfuse, the seconds FUSE sat available, the
		# recipes the save knows.
		out.fusions = (runner.get(&"fusions") as Array).duplicate(true)
		# M50.2b (additive): each give step closed ({weapon, rank, choice, t}).
		out.gives = (runner.get(&"gives") as Array).duplicate(true)
		var mf: Dictionary = runner.get(&"misfuse")
		out.misfuse = {"t": mf.t, "pair": mf.pair, "restored": mf.restored} if not mf.is_empty() else null
		out.link_lit_s = snappedf(float(runner.get(&"link_lit_ticks")) / Engine.physics_ticks_per_second, 0.1)
		out.recipes_known = SaveGame.recipes().map(func(id: StringName) -> String: return String(id))
	return out


## {id, pick, shelved} of one fork pick (telemetry).
func _fork_record(pick: Change) -> Dictionary:
	var shelved: Array[String] = []
	var f := ChangeDB.fork_of(pick)
	if f != null:
		for c in f.changes():
			if c != pick:
				shelved.append(String(c.id))
	return {"id": String(pick.fork), "pick": String(pick.id), "shelved": shelved}
