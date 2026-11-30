class_name Fork
extends Resource
## One question a dev session asks (PLAN v6 1.1), in devsession/forks/<id>.tres. Its
## options are changes; picking one ships it and shelves the others. "Answered" and
## "shelved" are derived from the save's shipped list, so a fork has no state of its own.

@export var id: StringName
@export var question := ""                        ## the AI's line, e.g. "Who joins the fight?"
@export var options: Array[StringName] = []       ## 2 or 3 change ids
@export var requires_forks: Array[StringName] = [] ## those forks answered first, whatever the answer
@export var due_after_run := 0                    ## > 0: asked first once runs >= this
@export var genre: StringName = &""               ## &"" = shared by every genre
@export var play_runs := 0                        ## the genre's runs in the save first (hidden threshold)
@export var bump: StringName = &"patch"           ## GameVersion.PATCH or GameVersion.MINOR
@export var tags: Array[StringName] = []          ## taste: which fork comes up
@export var weight := 1.0
@export var mockup := false                       ## options are shown as stills
## Asked only by a campaign session's debrief (PLAN v8 1.6); the v6 dev session never
## offers it.
@export var campaign := false
## M61: false: a save that finished its session without answering it is never asked it later
## (CampaignDB.late_forks skips it). X1's road is only asked at its beat.
@export var late := true
## M62a (PLAN v10 0.10.2 A3): options shown only when a flow chapter asks this fork again (FlowAsks
## .again): fork_look's FLAT card comes back with the row after a "no". They count in `options`.
@export var again_options: Array[StringName] = []
## M62a: the question when the fork is asked again in the same chapter ("" = `question`).
@export var again_question := ""
## M63a (PLAN v10 0.10.2 G2): the player puts the options in an order (2 to 4 of them, `order`
## changes): a flow chapter asks it again with the ones left until one is (FlowAsks), and every
## place ships, in order (CampaignDB.start_order reads it back).
@export var order := false
## M64.3 (PLAN v10.1 0.11.1 decisions 4-5): one option, the pass's CONFIRM (P2 to P4, `hud_pass`
## changes). The answer says only "this pass is done"; where the pieces went is presentation.
@export var confirm := false
## M64.3 (0.11.3 "Chat propositions"): the options are buttons in the chat (clicks or number keys),
## not a card row (Main's ChatAsk; the cabinet's HUD setup opens P3's and P4's itself).
@export var in_chat := false


## The options as changes, in order (unknown ids skipped).
func changes() -> Array[Change]:
	var out: Array[Change] = []
	for o in options:
		var c := ChangeDB.get_change(o)
		if c != null:
			out.append(c)
	return out


## The shipped option, or null.
func answer() -> Change:
	for c in changes():
		if SaveGame.has_shipped(c.id):
			return c
	return null


func is_answered() -> bool:
	return answer() != null


## The options not shipped of an answered fork (empty while unanswered).
func shelf() -> Array[Change]:
	var out: Array[Change] = []
	if not is_answered():
		return out
	for c in changes():
		if not SaveGame.has_shipped(c.id):
			out.append(c)
	return out
