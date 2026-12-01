class_name Change
extends Resource
## One change a dev session can ship (PLAN v5 1.6), in devsession/changes/<id>.tres.
## Shipping it adds its id to the save's `shipped` list; what it unlocks follows from
## that (Unlocks). The cards, the screens and the content come with M29.

## basic: one of the game's basics (Unlocks.BASICS), shipped by the AI before anything else.
## stages: a genre's Stages step (M35); its take's preset is a StageSet.
## mascot: the AI's body (PLAN v8 1.6, fork_mascot); its take's id is a body (MASCOTS).
## dash: the player's dash (PLAN v8 6.8, fork_dash); its take's id is a style (DASHES).
## dash_aim: where the dash goes (PLAN v8 6.9, fork_dash_aim); its take's id is in DASH_AIMS.
## path: the shooter path (PLAN v9 1.12, fork_path, M47); its take's id is a PathDB id.
## layout: a level's shape (PLAN v9 1.8, fork_layout, M50.3c); its take's preset is a StageSet
## (the v6 sets, under campaign names). Never the v6 `stages` kind: no genre, campaign only.
## hud: the HUD style (PLAN v10 0.10.2 A4, fork_hud, M62b; S11 asked it at M51 before); its take's
## id is in HUDS. Presentation reads it at boot (CampaignDB.hud_pick -> HudStyle).
## road: what the game grows first (PLAN v10 0.10.3, X1, fork_road, M61); its take's id is in ROADS.
## Saved only (CampaignDB.road_first); M62/M63 route on it.
## skin: the game's code-drawn look (PLAN v10 0.10.2 A1, fork_look, M62a); its take's id is in SKINS
## (`flat`: no look, the dev desktop). Not the v6 `look` kind (a juice preset).
## like: an answer to "do you like it?" (A3, fork_like, M62a); its take's id is in LIKES. It ships
## nothing (FlowAsks.shipped_picks leaves it out): only the look it judged is saved.
## order: one of the gameplay branch's items (G2, fork_start, M63a); its take's id is in ORDERS.
## Every place ships, in the player's order (CampaignDB.start_order); it adds no changelog line.
## hud_pass: an answer of the HUD passes (PLAN v10.1 0.11.1 decisions 4-5, M64.3): a pass's CONFIRM,
## the last ask (perfect / rework) or the part to rework; its take's id is in HUD_PASSES. Like a
## `like`, it ships nothing (FlowAsks.shipped_picks leaves it out): where the pieces sit is the
## player's settings.
## tryout: a genre to try (PLAN v10.5 0.15.4 item 3, fork_tryout, M64.9): its take's id is a PathDB id. Its
## places ship in the player's order (Fork.series); the tryout chapters play them (SessionDef.path
## "fork:fork_tryout@n"). It adds no changelog line: the genre itself ships at "which one is your game?".
const KINDS: Array[StringName] = [&"patch", &"enemy", &"look", &"basic", &"stages", &"mascot", &"dash",
		&"dash_aim", &"path", &"layout", &"hud", &"road", &"skin", &"like", &"order", &"hud_pass", &"tryout"]
## M64.3: the HUD passes' answers.
const HUD_PASSES: Array[StringName] = [&"confirm", &"perfect", &"rework", &"base", &"player", &"genre"]
## M63a (PLAN v10 0.10.2 G2): the gameplay branch's four items, as "where do we start?" names them.
const ORDERS: Array[StringName] = [&"enemies", &"map", &"dash", &"genre"]
## M62a: the looks a skin change can pick (Pixel is built; Minimal and Splat are cards marked
## `unbuilt` until M66 / M67 (M66: Minimal is built); flat keeps the game unstyled).
const SKINS: Array[StringName] = [&"pixel", &"minimal", &"splat", &"flat"]
## M62a: A3's two answers.
const LIKES: Array[StringName] = [&"yes", &"no"]
## The HUD styles a hud change can pick (M62b, HudStyle.STYLES: on the player, a panel in the deck,
## plates on the view's corners; M51's clean / arcade / onyou were never built and are gone).
const HUDS: Array[StringName] = [&"player", &"panel", &"plate"]
## The mascot bodies a mascot change can pick (MascotBody.IDS draws them).
const MASCOTS: Array[StringName] = [&"cursor", &"window", &"blob"]
## The dash styles a dash change can pick (Dasher.style plays them).
const DASHES: Array[StringName] = [&"classic", &"grapple", &"teleport"]
## Where the dash goes (M42.2): along the player's aim, or along the move direction.
const DASH_AIMS: Array[StringName] = [&"aim", &"move"]
## M61: X1's two roads: how it looks first, or how it plays first.
const ROADS: Array[StringName] = [&"assets", &"gameplay"]

@export var id: StringName
@export var title := ""
@export var pitch := ""                          ## the AI's line on the card
@export var kind: StringName = &"patch"          ## patch, enemy, look or basic
@export var genre: StringName = &""              ## &"" = shared by every genre
@export var bump: StringName = &"patch"          ## GameVersion.PATCH or GameVersion.MINOR
@export var requires: Array[StringName] = []     ## change ids, all shipped first
@export var unlocks: Array[StringName] = []      ## mutation ids or enemy archetypes
@export var tags: Array[StringName] = []         ## taste
@export var weight := 1.0
@export var due_after_run := 0                   ## offered first once runs >= this
## An option of a mockup fork (PLAN v6 1.1): its still, line and (for a look) preset.
@export var take: MockupTake
## M62a (PLAN v10 0.10.6): shown as a card that cannot be picked ("not built yet": Minimal, Splat).
@export var unbuilt := false
## M66: a card tools and bots never pick on their own (run_hash, bot_runs: a look newer than their
## refs, Minimal, so every recorded run keeps the answer it had); `--answer=` still names it, and a
## player picks it as any card.
@export var tools_skip := false

## The fork this change answers (set by ChangeDB from devsession/forks/; &"" = none).
var fork: StringName = &""


## The name the AI's lines use: a mockup option is its take ("Punchy"), an enemy
## change its archetype ("Tank"), anything else its title.
func short_name() -> String:
	if take != null:
		return take.title
	if kind == &"enemy" and not unlocks.is_empty():
		return String(unlocks[0]).capitalize()
	return title


func is_basic() -> bool:
	return kind == &"basic"


func is_mockup() -> bool:
	return take != null
