class_name CardGame
extends Node2D
## M71a (PLAN 0.16): the Game Card run, the scene the game boots into. One stage of connected
## rooms, one room a screen; the raw shooter (two weapon slots, the dash, hearts) on the
## existing player, weapons and enemies; the machine around the view (the left tower, the
## hearts, bits and minimap in the view, the mascot on its ledge).
##
## The art frame is between 534 x 300 (the mockup: 3 screen px per art px in a 1602 x 900
## window) and 640 x 360 (3 px on a 1920 x 1080 screen): frame_for(the screen) picks it once at
## boot, and the room takes what the frame gives beyond the tower (27 x 18 tiles to 33 x 21).
## The window shows the frame at a whole number of screen px per art px (k), centred, the
## case's dark tone around it; the root's content scaling is switched off while this scene
## lives and put back when it leaves. The world keeps Tuning.TILE = 48 = 16 art px x 3.
## A real boot is borderless fullscreen (`-- --windowed` for a window; F11 or Alt+Enter swaps).
##
## M71b: the Game Card (four slots, six modules: card/modules/), the AI's offer after a cleared
## room (E takes it, walking out declines), the swap on a full card, the pick panel of a pack
## or a level. `-- --modules=booster,gold` boots with modules slotted; F1 offers the next one.
##
## M71c: the stage's ends. The elite room (the virus elite drops the boss key card; the HUD's
## slot holds it), the fountain room (E at the restore station, once a stage), the boss door
## (shut until the card is held), the boss (CardBoss) and its reward (a module chip, through the
## offer and the swap), then the way out to the diagnostic terminal (CardTerminal) and the end
## of the run with its summary. `-- --room=elite|fountain|door|boss|terminal` boots there.
##
## M74 (owner 2026-12-03): module states (a chip keeps its state through an eject), the one
## luck helper (luck_roll), Level-up as the only source of weapon ranks (no panel), the
## Booster's bullet-mod cards on the floor, the free upgrade a boss gives.
## `-- --modules=booster:1,gold:2` boots modules at a state (0 prototype, 1 "1.0", 2 overclocked).
##
## The save is never opened here (SaveGame stays inert): every run is a fresh start.
## M86: except CardProfile's sparse keys (settings keys such as `tutorial_done`, `difficulty`,
## `first_run_done`, and top-level ones such as `card_bytes`), which it reads at the first boot and
## patches into the file (never in tests and tools, nor under --inert-save / --autostart). The
## first real boot opens the start screen (CardTitle) over the run's first room. M146: a save's
## first run opens with the tutorial corridor (CardTutorial, a reload into its fixed map), whose
## way out swaps BOOT SECTOR in place (_corridor_to_run): no reload, the run goes on.

## M100 (cleanup): the build name, moved here from the old main.gd (the run log and the boot line).
const BUILD := "M164"
## M110b (v21 stages_design.md 1): the mascot's armory line before the stage of this number.
const ARMORY_LINES := {4: "IT GOT OUT THROUGH THE SCREEN.\nDO NOT TRUST WHAT YOU SEE.",
	5: "IT IS ON THE WIRE NOW.\nEVERYTHING OUT THERE IS LATE.",   # M111b
	6: "THIS IS WHERE I AM WRITTEN.\nIT IS REWRITING US."}   # M112b
## M111b: what the mascot says when a mid-run boss past THE KERNEL's falls (by its stage): it is
## down, the bug is not. (The last boss ends the run instead.)
const BOSS_DOWN_LINES := {3: "ROOT IS DOWN. THE BUG GOT OUT.", 4: "VSYNC.SYS IS DOWN.\nTHE BUG IS ON THE WIRE.",
	5: "DDOS.EXE IS DOWN.\nTHE BUG IS IN THE SOURCE."}   # M112b
const ART_MIN := Vector2i(534, 300)
const ART_MAX := Vector2i(640, 360)
const TOWER_W := 102
const BAR_MIN := 6                     ## the case bar above and under the room, at least
const WORLD_PX := 3.0                  ## world px per art px
const PLAYER_SCENE := preload("res://entities/player.tscn")
const PICKUP_SCENE := preload("res://entities/pickup.tscn")
const DOOR := &"door"
const END := &"end"
## M97: an enemy of a room's spawn list carries its key ("s<i>", a module's own "<id><i>"); a
## killed key stays in StageRoom.killed, so re-entering the room does not bring it back.
const SPAWN_KEY := &"card_spawn_key"
const HITSTOP := &"card_install"      ## M74e: no longer set (the install's hit-stop is gone); cleared on exit
const INSTALL_SLOW := &"card_install_slow"   ## M74d: the slow-down after it (a RunState time factor)
const BIT := &"bit"                    ## a bit pickup's id (a Level-up gem has none)
const MUZZLE := 27.0                   ## world px from the player's middle to the gun's tip
const KEY := &"keycard"                ## the key card pickup's id
const STAGE_KEY := &"stagekey"         ## M85: the KEY STAGE's key pickup's id (an epic drops one)
const DEV_ROOMS: Array[String] = [StageRoom.ELITE, "fountain", "door", "boss", "terminal"]
const BUMP_MS := 900                   ## a shut door answers a push this often at most
const FUSE := &"card_fuse"             ## M77: the Fusion module's key (G), an action made at runtime
## M109.2 (owner 2026-12-10: "booster should be space too, flask too, fusion too; when multiple are
## held, keep ... E, Q, F, C, G as backup => 2 spaces, one goes to Q => 3, one space, one Q, one C
## (your call on keyboards keys, and they will be customizable by player later on)"): the module
## keys. Every module with an action of its own (KEYED) takes one: the first of them down the bays
## SPACE, the next Q, then C, F, G. One module on the card is always on SPACE. While a second one
## holds Q, Q leaves `weapon_prev` (the wheel and 1 / 2 still switch). E stays the interact key.
const MODULE_KEYS: Array[Key] = [KEY_SPACE, KEY_Q, KEY_C, KEY_F, KEY_G]
const MODULE_KEY_LABELS: Array[String] = ["SPACE", "Q", "C", "F", "G"]   ## on QWERTY (M114: module_key_label reads the layout)
const MODULE_ACTION := "card_key_%d"
## M141: the module keys on the pad (PadCursor), bay order: the d-pad up, right, down, left, then L3.
const MODULE_PADS: Array[JoyButton] = [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN,
	JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_STICK]
const KEYED: Array[String] = ["parry", "transform", "booster", "flask", "fusion", "undo", "cursor", "port_forwarding"]   # M133: Undo; M134: Cursor (its drag key); M135: Port forwarding (it places a port)

static var next_seed := 0              ## a test or a tool sets the run's seed (0: from the clock)
static var force_art := Vector2i.ZERO  ## a test or a tool sets the art frame (ZERO: from the screen)
static var next_room := ""             ## M71c: a test or a tool boots into a room (`-- --room=` does too)
static var no_carriers := false        ## M106: a test turns the carriers off (offer rooms still marked)
## M73: a test or a tool boots into a stage (`-- --stage=` does too). M85: 0 is the run's start, the
## KEY STAGE (shown as STAGE 1); 1 is the old first stage (THE BOARD, shown as STAGE 2), 2 THE HEAP,
## 3 THE KERNEL. Content keeps its stage numbers; only the shown number is one more (shown_stage).
static var next_stage_no := 0
## M159 (mockup v60): the variant a dev boot's stage plays ("": the slot's own; `-- --variant=` too).
## A dev boot (next_stage_no, --stage=) never draws one by the seed: its stages play what this says.
static var next_variant := ""
var _boot_variant := "-"   ## M159: "-": next_stage picks by the seed; else the dev boot's variant
## M84: a test or a tool sets the run's difficulty (-1: `-- --difficulty=easy|normal`, else EASY; a
## real boot reads the last choice, M86: the start screen changes it).
static var next_difficulty := -1
const PICK_PAUSE := &"card_difficulty"  ## M84: the run waits under the difficulty choice
static var _window_set := false        ## the window mode is chosen once, at the first boot
## M86: the start screen opens once a process, at the first real boot (never in tests or tools,
## under --autostart or a boot flag); `force_title` opens it anyway (tests, the capture tool).
const TITLE_PAUSE := &"card_title"
static var title_shown := false
static var force_title := false
## M86: the next boot plays the tutorial (the start screen's TUTORIAL, M146: a save's first RUN 1-4,
## a death in the tutorial, `-- --tutorial`).
static var next_tutorial := false
## M88 (owner 2026-12-06): SPACE on the end screen boots the next scene on the start screen.
static var next_title := false
static var next_hub := false   ## M123: the next boot lands on the hub (the title zoomed in under it)
## M151: HUB was picked on the report of a run that found new combos: the next hub opens the CODEX by
## itself and reveals them (RUN AGAIN and the pause menu's QUIT never set it).
static var reveal_next := false
## M117: the tutorial was opened from the hub's TUTORIAL folder: its way out (or its skip) goes back
## to the hub, not into the run (M146: a first run's corridor hands over to BOOT SECTOR in place).
static var tutorial_to_hub := false
static var _tutorial_arg_used := false
## M120.1 (owner 2026-12-13): the hub's RUN 1-4 drive (the run as it was before stages 5-7, ROOT
## last). Kept across reloads (the tutorial first, a restart) until the hub chooses again.
static var next_quick := false
## M120.2: the next boot is the training ground (the hub's DEBUG ROOM; CardTraining).
static var next_training := false
## M87 (the friends build): the dev aids F1 (the next module) and F2 (a module one state up) answer in
## debug builds only (the editor, tests, tools); an exported release build ignores them. -1: the
## engine says (OS.is_debug_build()); 0 / 1: a test's override.
static var dev_keys_override := -1
const DEBUG_BITS := 500                ## what F4 gives
## M87: the controls card shows once a process before the first tutorial room (a real boot; tests and
## the capture tool set `force_controls`).
static var controls_seen := false
static var force_controls := false
const CONTROLS_PAUSE := &"card_controls"   ## M87: the game waits under the controls card
const FEEDBACK_PAUSE := &"card_feedback"   ## M87: the end waits under the feedback panel
const MENU_PAUSE := &"menu"                ## M114: the run waits under the pause menu
const SETTINGS_PAUSE := &"card_settings"   ## M114: the game waits under the SETTINGS board
const LINKS_PAUSE := &"card_links"         ## M117.4: the run waits under the LINKS chart
const BOARD_PAUSE := &"card_board"         ## M118: the game waits under the Patch Notes board
const NEWS_PAUSE := &"card_news"           ## M118: the title waits under WHAT'S NEW

var stage: Stage
var current := 0
## M75: every gain of bits (whatever adds them) is told to the slotted modules (Bank keeps a
## share); spending is not. `quiet_bits`: a gain the modules do not hear (Bank's own payout).
var bits := 0:
	set(v):
		var gain := v - bits
		bits = v
		if gain > 0 and card != null and not quiet_bits:
			card.each(&"on_bits", [gain])
var quiet_bits := false
var kills := 0
var rooms_cleared := 0
var ended := &""                       ## &"", &"clean" (the exit was reached), &"crashed"
## M81c: ROOT is down: the run ends clean as v1.0 (the end screen's title and first row).
var shipped := false
var bytes_run := 0                     ## M126: BYTES this run earned (the end screen)
var codex_new: Array[String] = []      ## M144: the secret combos this run found for the first time (the end card's NEW IN CODEX)
var combos_run := {}                   ## M144: every secret combo formed this run (the end card's SECRET COMBOS)
var end_card: EndCard                  ## M144: the run-end card (null until the run ends)
var records_beat: Array[String] = []   ## M144: the records this run beat (CardProfile.record_run)
var upgrades_on := false               ## M126: the permanent upgrades were applied to this run
var backup_left := false               ## M126: BACKUP SAVE's revive is still there this run
var backup_spent := false              ## M145: ...and it fired this run (the low-HP split is a step stronger)
var locker := -1                       ## M126: GUN LOCKER's level this run (-1: none)
const STARTER := -1                    ## M126: the "reroll" group of the starter kit's chips
var player: CharacterBody2D
var world: Node2D
var room_view: RoomView
var tower: Tower
var hud: ViewHud
var perch: Perch
var camera: Camera2D
var k := 1                             ## screen px per art px
var art := ART_MIN                     ## the art frame this run was built for
var room_at := Vector2i(102, 6)        ## the room's top-left on the art frame
var _ui: Node2D
var _veil: RoomWipe
## M116: the player is teleporting out: {"left": physics ticks, "then": Callable}. Nothing else ticks.
var _warp := {}
const WARP_TICKS := 21               ## M116: TeleportFx.TIME at 60 ticks a second
const STAGE_WIPE := 0.5              ## M116: seconds the wipe takes on a stage's or the armory's arrival
var _end: Node2D
var _dim: Node2D                       ## M114.1: the dim under the menu on top (title, pause, settings...)
const VEIL_ALPHA := 0.7                ## the mockup's veil
var _bars: Node2D
var _spawned_frame := -1
var _swap_left := 0.0
var _prev_scale := []
var _serial := 0
## M71b: the Game Card, the AI's offers, and the panels that stop the game.
var card: GameCard
var offers: CardOffers
var offer := {}                        ## the offer standing in the room ({}: none)
var offer_spot := Vector2.ZERO         ## where it stands (world px)
var offer_view: OfferView
var panels: CardPanels
var room_hits := 0                     ## hits the player took in this room
## M106: the last cleared room's hits and seconds (a carrier's offer is made before its room is
## fought: these feed CardOffers.make's reactive picks); a carrier is picked the frame after spawning.
var _last_hits := 0
var _last_secs := 0.0
var _carrier_pending := false
var carriers := 0                       ## M106: carriers made this run (tests)
## M113 (owner 2026-12-10): the mascot's recompile, once a stage (recompile()).
const RECOMPILE_N := 3
var _recompile_stage := -1             ## M113.1: the stage the count below is for
var _recompile_n := 0                   ## ...recompiles used on it (recompile_used())
var recompiles := 0                     ## recompiles this run (tests)
var _recompile_hint_on := -1            ## the stage its "drop it on me" line was said on
var _recompile_group := 0               ## the last recompile's id on its floor chips ("reroll")
const CARRY_META := &"card_carrier"
var _boss_at := Vector2.ZERO            ## M106.1: where the stage's boss fell (its module pops from there)
var _pick_cards: Array[Dictionary] = []
var _pick_take := Callable()
## M71c.2: the stage's number (a pack's weapons arrive at this rank); the modules the card gave
## up, lying where they fell: [{id, room (TERMINAL_ROOM: the terminal's floor), spot (world px),
## lock (msec: not takeable before)}], and their views in the room shown now.
const TERMINAL_ROOM := -1
const DROP_LOCK_MS := 600
var stage_no := 0                      ## M85: 0 the KEY STAGE, then 1-5 (shown_stage: STAGE 1-6; M110b: 4 is THE RASTER, M111b: 5 THE NETWORK)
var sound: Sound                       ## M72
var music: MusicBox                    ## M140: its loops (CardSound says which)
var ears: CardSound
var dropped: Array[Dictionary] = []
var slow_veil: SlowVeil
## M92 (readability pass): the hit's screen effects, the one combo banner, and the hit-stop: the
## world nearly stops for `Tuning.card_hurt_stop_frames` drawn frames after a hit (counted in
## frames, not msec, so a fixed-fps run replays; never under reduce_flashing).
const HURT_STOP := &"card_hurt"
const BLADE_STOP := &"card_blade"      ## M108: the hit-stop of a parry, ONE CUT's strike, a slash that kills
const KILL_STOP := &"card_kill"        ## M145: the hit-stop of a heavy kill, an elite's, a boss's
const STATUS_Y := 1                    ## M94.2: art px from the frame's top edge to the status bar (owner: 1-2; M92.2: 3)
const STATUS_X := TOWER_W + 5          ## M94.2 / M94.4: the bar's left on the frame: its tongue of fingers (HudLinks.PLUG.x) sits in the slot on the rack's border
const COMBO_BANNER_Y := 34             ## art px from the room's top to the combo banner (under the rule banner)
var hurt_fx: HurtFx
var instability: InstabilityFx         ## M145: SYSTEM INSTABILITY's edge split, BACKUP SAVE's reboot
var combo_banner: ComboBanner
var legend_show: LegendShow   ## M127: a legendary combo's showcase (the game stops for it)
## M128: STRATEGY MODE's turn fights (made with the run; its two views the first time a fight runs).
var strategy: CardStrategy
var hotfix: CardHotfix   ## M137: the HOTFIX legendary's patch notes (a RefCounted: nothing the hash reads)
var coach: CardCoach   ## M146.1: SYSOP's first-time coach lines (a RefCounted: nothing the hash reads; silent off the profile)
var quantize: CardQuantize   ## M138: the QUANTIZE legendary's snapped fights (a RefCounted: nothing the hash reads)
var quantize_views: Array[QuantizeView] = []
var strategy_views: Array[StrategyView] = []
## M94 (owner 2026-12-07): the buff bar (the banner docks into it), and the HUD's connectors.
var buff_bar: BuffBar
var hud_links: HudLinks
var boot_fx: BootFx                    ## M92.2: the install's screen boot (owner: "install effect was perfect")
var _hurt_frames := 0
var _blade_frames := 0
var _kill_frames := 0
var kill_stops := 0                    ## M145: kill hit-stops started (tests)
var kill_stop_frames := 0              ## M145: ...the last one's length, drawn frames (tests)
var danger_beeps := 0                  ## M145: the BIOS beep played on a drop into danger (tests)
var blade_stop_frames := 0             ## M108.4: ...the last one's length, drawn frames (tests)
var blade_shakes := 0                  ## M108.4: camera shakes of a slash that hit (tests)
var _blade_shake_at := -100000         ## msec: the last one began
var _blade_shake_dir := Vector2.ZERO
var _blade_shake_px := 0.0
var _kill_shake_at := -100000          ## M124: msec the last kill's small camera kick began
var last_kill_at := Vector2.ZERO       ## M148: where the last foe died (world px): the cleanse runs from there
var props_broken := 0                  ## M148: floor props broken this run (tests)
## M149 (owner 2026-12-17, the feel pass): each shot of a held gun kicks the camera against the aim by
## its gun's weight (RECOIL_PX, art px; 1 if unlisted; 0 none), easing back over RECOIL_MS. A new
## shot sets the kick to the larger of what is left and its weight, never past RECOIL_CAP: auto-fire
## holds it, never stacks it. Times the shake setting (which reduce_flashing caps). Looks only.
const RECOIL_MS := 80
const RECOIL_CAP := 3.0
## M160.2 (feel tweak): the flamethrower no kick, the SMG half (no buzz at 16 Hz), the revolver 2.0,
## the laser 1.0; heavy guns settle slower (RECOIL_MS_BY).
const RECOIL_PX := {"pistol": 1.0, "packet_smg": 0.5, "bit_gun": 1.0, "tesla_gun": 1.0, "firewall": 0.0,
	"revolver": 2.0, "glitch_gun": 1.5, "laser": 1.0, "shotgun": 2.0, "launcher": 2.5, "ram_launcher": 2.5,
	"overflow_rail": 3.0, "katana": 0.0}
const RECOIL_MS_BY := {"launcher": 120, "ram_launcher": 120, "overflow_rail": 130}   ## else RECOIL_MS
var shot_kicks := 0                    ## M149: shot recoils started (tests)
var _recoil_at := -100000              ## msec the last one began
var _recoil_ms := RECOIL_MS            ## the last one's settle time
var _recoil_px := 0.0
var _recoil_dir := Vector2.ZERO
const KILL_SHAKE_MS := 120             ## M124: a kill's kick lasts this long...
const KILL_SHAKE_PX := 1.0             ## ...from this many art px (times the shake setting)
## M143 (owner 2026-12-15: "boss deaths feel small"): the boss's death weight: a flash (BossFlash),
## a slow-motion that eases back (a RunState time factor, real seconds) and a big damped shake; a
## small kick again when its glitch-out ends. No RNG; the shake times the shake setting.
const BOSS_SLOW := &"card_boss_slow"
const BOSS_SLOW_F := 0.3               ## the world's speed at the boss's death...
const BOSS_SLOW_HOLD := 0.3            ## ...held this many real seconds...
const BOSS_SLOW_EASE := 0.45           ## ...then eased back to full speed over these
const BOSS_SHAKE_MS := 620
const BOSS_SHAKE_PX := 5.0             ## art px, the first kick (times the shake setting)
const BOSS_KICK_MS := 200              ## the glitch-out's end: a small kick
const BOSS_KICK_PX := 2.0
var boss_flash: BossFlash
var boss_falls := 0                    ## M143: boss deaths given their weight (tests)
var _boss_slow_age := -1.0             ## real seconds since the boss's death (-1: no slow)
var _boss_shake_at := -100000          ## msec the death's shake began
var _boss_kick_at := -100000           ## msec the glitch-out's kick began
var blade_stops := 0                   ## M108: blade hit-stops started (tests)
## M92.3 (owner 2026-12-07): the combos and snaps on the card that the banner has shown. One that
## is lost (a module out, a pair pulled apart) leaves this set, so regaining it shows it again.
var combos_shown := {}
## M127 (owner default, v44): the legendaries whose showcase played this run (once a run, as the
## SECRET COMBO plate; formed again later: only its gold chip lands in the buff bar).
var legends_shown := {}
## M98.2 (owner 2026-12-09): the seams the banner last called out for each colour link, {tag: n}:
## a link that grows to two or three gets its own "x2" / "x3" callout; one that shrinks is
## lowered here, so growing again says it again.
var links_shown := {}
var crown_until := -1.0   ## M102: CROWN RUSH runs until this game second (a champion's kill)
var link_chips := 0       ## M102: LINK CHIPs picked up this run
var _shown_ids: Array[String] = []     ## the card's ids when the set was last pruned
var _drop_views: Array[ChipDrop] = []
var _offer_keep := {}
var _pick_held := -1                   ## the pack card waiting for its slot
var _shots_raised := false
var _unmuted := 1.0
var _stolen_keys: Array[InputEvent] = []
var _made_keys: Array[StringName] = []   ## M109.2: the module key actions made here
var _lent_f: Array[InputEvent] = []       ## ...the F events taken from `open_pack` for the scene
var _lent_q: Array[InputEvent] = []       ## ...the Q events taken from `weapon_prev` while a second module holds Q
var _made_interact := false
var _kick_until := 0                   ## msec: the install's screen kick ends
var installs := 0                      ## modules that seated (tests)
var bits_found := 0                    ## every bit picked up this run (the end's summary)
## M71c: the key card (&"none", &"floor", &"held", &"used"), the stage's special things.
var key := &"none"
var key_spot := Vector2.ZERO           ## where the card lies while it is on the floor
var key_room := -1                     ## M76: the room it lies in (-1: not dropped yet)
var trail: Array[int] = []             ## M76: the rooms entered this stage, in order (the route screen's left)
var route: RouteView                   ## M76: the Path module's route screen while it is up (null: none)
var pick: DifficultyPick               ## M84: the difficulty choice while it is up (null: none)
var title: CardTitle                   ## M86: the start screen while it is up (null: none)
var training: CardTraining             ## M120.2: the training ground while it runs (null: a run or the tutorial)
var quick := next_quick                ## M120.1: a RUN 1-4 (last_stage())
var hub: CardHub                       ## M123: SYSOP's desktop while it is up (null: none)
var tutorial: CardTutorial             ## M86: the tutorial while this run is it (null: a real run)
var dummy: TargetDummy                 ## M84: the armory's target dummy while it is open (null: none)
var controls: ControlsCard             ## M87: the controls card while it is up (null: none)
var links_chart: LinksChart            ## M117.4: the LINKS chart while it is up (null: none)
var patch_board: PatchBoard            ## M118: the Patch Notes board while it is up (null: none)
var reveal_due := false                ## M151: this boot's hub reveals the new combos on the board
var workshop: CardWorkshop             ## M126: the UPGRADES workshop while it is up (null: none)
var whats_new: WhatsNew                ## M118: the WHAT'S NEW card while it is up (null: none)
var feedback: FeedbackPanel            ## M87: the end-of-run feedback panel while it is up (null: none)
var menu: CardTitle                    ## M114: the pause menu while it is up (null: none)
var settings: SettingsBoard            ## M114: the SETTINGS board while it is up (null: none)
var setmenu: CardTitle                 ## M141: the title's SETTINGS menu (VIDEO & SOUND, CONTROLS, BACK)
                                       ## M88: opened from the start screen's FEEDBACK button only
var run_log := {}                      ## M87: the run's log line, waiting for the feedback ({}: none)
var run_seed := 0                      ## M87: the run's seed (the log line)
var rooms_entered := 0                 ## M87: rooms walked into, revisits included (the log line)
var last_hit := ""                     ## M87: the kind of the last hit the player took (the log line)
var upgrade_log: Array[String] = []    ## M87: "<module>:<state>" per upgrade taken (the log line)
var _logged := false                   ## M87: this run's line is written (or will never be)
var _tut_logged := false               ## M119: this tutorial's line is written
var _tut_first := false                ## M119: this tutorial is the save's first (not a replay)
var tutorial_reached := 0              ## M119: the tutorial rooms entered so far (the furthest, 1-based)
## M146: the five streams' states as _build left them for the corridor (director, gameplay, loot,
## pick, pack): restored at the handoff, so BOOT SECTOR starts as a corridor-less run of the seed.
var _streams_at: Array[int] = []
var snaps := 0                         ## M119: links snapped on the card this run (a lost one snapped again counts again)
var stage_log: Array = []              ## M119: one {stage, seconds, recompiles} per stage left (stage_times())
var _stage_from_msec := 0              ## M119: play_msec when this stage began
var _route_to := -1
var _route_side := ""
var _route_frame := -1                 ## the physics frame the route screen closed (its E opens nothing)
var station: CardStation
var terminal: CardTerminal
var install_fx: InstallFx      ## M74b: the last acquiring effect (null: none yet)
var hover_fx: InstallFx        ## M74d: the plate of the module unit under the mouse (null: none)
var _slow_from := -1           ## M74d: msec the install's slow-down started (-1: none)
var _slow_ids := {}            ## M74e: modules acquired from an offer whose seat gets the slow-down
var _mouse_ui := Vector2.INF   ## M74d: the mouse on the art frame (INF: never seen)
var pointer: GamePointer       ## M135.1: the game's own mouse pointer (set A)
var pad: PadCursor            ## M141: the gamepad drives the pointer (null in tool runs)
## Mobile Port Phase 1 (Mobile.is_mobile(): a phone, or `-- --mobile` on a desktop): the frame and the
## tower's drawer (MobileLayout), the thumbs' layer (TouchControls). Both null on a desktop.
var mobile: MobileLayout
var touch: TouchControls
var boss: Node                         ## the boss while it lives
var boss_dead := false
var reward := ""                       ## the boss's module ("" before it is drawn)
var reward_taken := false
var locked_bumps := 0                  ## pushes at a shut door (tests)
var play_msec := 0                     ## unpaused real time of the run
var _death_done := false
var _bump_at := -100000
var _door_hold := 0                    ## msec: a door that just opened lets nobody through before this
var _boss_seen := 0                    ## attacks of the boss already answered by the room's glitch
var _boss_phase := 1
var _last_msec := -1
## M73: what the modules remember of the stage's rooms across an eject (crates dealt and broken,
## champions paid, caches, pars paid): module id -> {room index -> ...}; emptied at each stage.
## `reload_mult`: a room buff on the lent reload time. `_sealed`: the doors Locked room shut.
var memo := {}
var reload_mult := 1.0
var _sealed: Array[String] = []
var behind := ""                       ## M153: the door shut behind the player until the room is clear
var behind_locks := 0                  ## ...how many times one shut (CardSound, tests)
## M74: `endless`: the Infinite ammo module is slotted (no rounds row, no reload, R is free).
## Luck draws made through luck_roll and how many the Lucky 7 module made better. Module
## upgrades given (the terminal's, a boss's) and the bay of the last one.
var endless := false
var luck_draws := 0
var luck_improved := 0
## M90 (Lucky Charm): the last luck draw as its own show needs it: "charm" (the module took part),
## "lost" (the roll it threw away: the worse of its two, or the plain roll its jackpot replaced;
## null without the module) and "improved". Gold's reel shows both rolls from it (ReelPop.lost).
var last_luck := {}
var upgrades := 0
var last_upgrade := -1
## M74e: the boss's upgrade core: {room, spot (world px), lock (msec)} while it lies on the floor
## ({} none); its view in the room shown now; cores taken this run; the bits one paid instead.
var core := {}
var gun_fx: GunFx                      ## M77: the Firewall's burning floor, the railgun's beam
var floor_guns: CardGunFloor           ## M77: guns the elite and the boss dropped
var core_view: CoreDrop
## M89.2: the teleporter that appears in the boss room after the boss (the way to the armory and the
## next stage), its view and its spot (world px; INF: not placed this stage).
var tele_view: Teleporter
var tele_spot := Vector2.INF
var cores_taken := 0
var core_bits := 0
## M74e: a test or a tool turns the run's texture pre-warm off (to measure what it saves).
static var prewarm_on := true
## M78a (PLAN 0.17, v16 "position is the combo"): the ids Evolve evolved once this run (its beat
## plays only the first time), the unit the mouse holds for a drag-swap ({} none: {bay, grab:
## the pointer from the widget's top-left, at: the pointer, tower art px}), units moved and
## combos fired (tests).
var evo_beats := {}
## M99.1: the module ids Evolve overclocked lifted this run (its line plays once per id: mod_evolve.gd _lifted).
var evo_tiers := {}
## M79a (stage 2, THE HEAP): the floor's tells, an offline bay's static, the dormant mimic of the
## room shown (null: none) and where it lies.
var heap_marks: HeapMarks
var offline_veil: OfflineVeil
var mimic_view: HeapChip
## M81a (stage 3, THE KERNEL): the room's GRAVITY BUG (null: none) and Blob's first word on it.
var gravity_bug: GravityBug
var gravity_said := false
## M110a: the map event of a stage past THE KERNEL running in the room shown (StageRoom.event; null
## none), stage 4's over-the-bodies marks, and whether Blob spoke of the first tear.
var stage_event: StageEvent
var greybox: SandboxDrops   ## M159a: SANDBOX's GREYBOX (null in any other stage)
var drift: CloudDrift       ## M159b: THE CLOUD's DRIFT (null in any other stage)
var arcs: PsuArcs           ## M159c: POWER SUPPLY's ARC (null in any other stage)
var restore: BinRestore     ## M159d: RECYCLE BIN's RESTORE (null in any other stage)
var full_clear_done := false   ## M160: this stage's FULL STAGE CLEAR has paid (once a stage)
var raster_marks: RasterMarks
var tear_said := false
## M111a: stage 5's floor marks (the echo lines, the link beams, a marked ghost) and whether Blob
## spoke of the first LAG room.
var network_marks: NetworkMarks
var lag_said := false
## M112a: stage 6's floor marks (the loop's ring, the compile bar, a lost half, the caret) and
## whether Blob spoke of the first REVERT room.
var source_marks: SourceMarks
var revert_said := false
## M81b: kills by kind (the look each wore) for ROOT's echoes; echoes, threads, elites and bosses not.
var tally := {}
var held := {}
var swaps := 0
var combos_fired := 0
## M79d (owner playtest): room index -> the pickups (bits, hearts) left on its floor when the player
## walked out ([{kind, id, value, serial, age, at}]); they lie there again when the room is shown.
## Forgotten at the next stage.
var floor_items := {}
## M84 (Normal): the fraction of a bit a crowded room's kills still owe (shared_bits).
var bits_carry := 0.0
## M85 (the KEY STAGE): stage keys picked up and dropped this stage; upgrade chips dropped on a bay.
var keys := 0
var keys_dropped := 0
var upgrade_drops := 0
## M115 (the BOOT SECTOR): the wings ("w", "e") whose stage key was taken, in order, and those whose
## trace the start room has shown lit (the light-up plays once, on the first view).
var keys_from: Array[String] = []
var _wires_shown := {}
## M147 (owner 2026-12-16, the "smart move"): this BOOT SECTOR's west wing is the tutorial corridor
## (a first run's handoff): its two rooms count as visited and cleared, its stage key is held from
## the start, and the start room's west door (the corridor's way in) stays shut. Each stage's swap
## sets it (_swap_in).
var corridor_wing := false


## M85: the stage number the player sees for stage `n` (the KEY STAGE 0 is STAGE 1).
static func shown_stage(n: int) -> int:
	return n + 1


## M120.1: the run's last stage: Tuning.card_stages, or Tuning.card_quick_stages on a RUN 1-4.
func last_stage() -> int:
	return mini(Tuning.card_quick_stages, Tuning.card_stages) if quick else Tuning.card_stages


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var root := get_tree().root
	_prev_scale = [root.content_scale_mode, root.content_scale_aspect, root.content_scale_size]
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var target := Vector2i(root.size)
	if Mobile.is_mobile():
		target = Vector2i(maxi(target.x, target.y), mini(target.x, target.y))   # a phone that wakes in portrait: the frame is still the landscape one
	var args := OS.get_cmdline_user_args()
	# M114: the profile (the save's settings keys) before the window: a real boot opens on the saved
	# WINDOW and WINDOW SCALE, and the volumes, vsync and FPS cap apply.
	var applied := false
	if not tool_run() and not CardProfile.loaded:
		CardProfile.load_profile()
		applied = true
	if Settings.window_applies() and not _window_set:
		_window_set = true
		Settings.window_owned = true   # M89.5: the boot's deferred Settings.apply() keeps this choice
		# A real boot: the saved WINDOW (borderless by default), or a window when asked for (not saved).
		if Mobile.is_mobile():
			# Mobile Port Phase 1: a phone's screen is the OS's; the desktop preview opens a 20:9 window.
			if not Mobile.native():
				target = _fit_preview()
		elif "--windowed" in args or int(Settings.get_value("window_mode")) == 0:
			art = ART_MIN
			target = _fit_window()
		else:
			target = DisplayServer.screen_get_size()
			DisplayServer.window_set_mode(Settings.window_mode_of(int(Settings.get_value("window_mode"))))
	if applied:
		Settings.apply()   # after window_owned: the volumes, vsync and the FPS cap (the window is ours)
	art = frame_for(target) if force_art == Vector2i.ZERO else force_art.clamp(ART_MIN, ART_MAX)
	var tiles := room_tiles(art)
	StageRoom.set_size(tiles.x, tiles.y)
	var room_px := StageRoom.art_size()
	room_at = Vector2i(TOWER_W + (art.x - TOWER_W - room_px.x) / 2, (art.y - room_px.y) / 2)
	RenderingServer.set_default_clear_color(KitArt.c("ink", 0))
	var seed_n := next_seed
	next_seed = 0
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			seed_n = int(a.trim_prefix("--seed="))
	if seed_n == 0:
		seed_n = int(Time.get_unix_time_from_system()) % 1000000 + 1
	_bind_interact()
	# M84: the difficulty before the run is built (RunState.reset folds it into the rules). M86: a
	# real boot reads the save's last choice (CardProfile, the first time) and the start screen
	# changes it; the pick before each run is gone. A tool or a test sets it, else EASY.
	var real := not tool_run()
	var show_title := force_title or (next_title and real) or wants_title(args, real)
	force_title = false
	next_title = false
	var hub_next := next_hub and show_title
	next_hub = false
	reveal_due = reveal_next and hub_next   # M151
	reveal_next = false
	# M114 (owner 2026-12-11): the pick shows Easy only; a real boot plays EASY whatever was saved
	# (NORMAL stays in the code, `-- --difficulty=normal` and tests).
	RunState.difficulty = Difficulty.EASY if real and next_difficulty < 0 else maxi(0, next_difficulty)
	next_difficulty = -1
	# `-- --tutorial` plays it at the process's first boot only (M146: its end hands over to BOOT SECTOR in place).
	var tut := next_tutorial or ("--tutorial" in args and not _tutorial_arg_used)
	_tutorial_arg_used = true
	next_tutorial = false
	var train := next_training and not tut
	next_training = false
	for a: String in args:
		if a.begins_with("--difficulty="):
			RunState.difficulty = Difficulty.from_name(a.trim_prefix("--difficulty="))
	if tut or train:
		show_title = false
	_build(seed_n, tut, train)
	var boot_room := next_room
	next_room = ""
	for a: String in args:
		if a.begins_with("--modules="):
			for id in a.trim_prefix("--modules=").split(",", false):
				var part := id.strip_edges().split(":")   # M74: "gold:2" boots it overclocked
				card.slot_in(part[0], -1, int(part[1]) if part.size() > 1 else 0)
		elif a.begins_with("--room="):
			boot_room = a.trim_prefix("--room=")
		elif a.begins_with("--stage="):
			next_stage_no = int(a.trim_prefix("--stage="))
		elif a.begins_with("--variant="):
			next_variant = a.trim_prefix("--variant=")
	var boot_stage := next_stage_no
	next_stage_no = 0
	if boot_stage > 0:
		_boot_variant = next_variant   # M159: the dev boot's stage plays this, the ones before it their own
	next_variant = ""
	# M110a: a dev boot (--stage=N, a tool's or a test's next_stage_no) may go past the run's last
	# stage, up to the last one built (Tuning.card_stages_built: stage 4, THE RASTER).
	while stage_no < mini(boot_stage, maxi(Tuning.card_stages, Tuning.card_stages_built)):
		next_stage()   # the stages before it are built and thrown away: the streams stay in step
	_boot_variant = "-"
	if boot_room != "":
		dev_room(boot_room)
	if Mobile.is_mobile():
		_make_touch()
	root.size_changed.connect(_layout)
	_layout()
	pointer = GamePointer.new()   # M135.1: the game's own mouse pointer (mockup v45, set A)
	pointer.name = "Pointer"
	pointer.game = self
	add_child(pointer)
	if not tool_run():
		# M141: the gamepad's pointer. Under the root, after the scene: its _input comes first, so a
		# pad button it turns into a click or a key reaches nothing else.
		pad = PadCursor.new()
		pad.name = "PadCursor"
		pad.game = self
		get_tree().root.add_child.call_deferred(pad)
	if not show_title and not tut and not train:
		apply_upgrades()   # M126: a run that starts at once (a restart, after the tutorial)
	if show_title:
		open_title()
		if hub_next and is_instance_valid(title):
			title.zoomed = true   # M123: back in the screen, on the hub
			open_hub(false, true)
	elif tut and ((real and not controls_seen) or force_controls):
		open_controls()   # M87: the keys once, before the first tutorial room
	force_controls = false


func _exit_tree() -> void:
	HumanInput.release_hud()   # M93
	HumanInput.turn_hold = false   # M128
	if is_instance_valid(pad):
		pad.queue_free()   # M141: it lives under the root; a restart makes its own
	_log_on_leave()   # M87: before the card lets go of its modules
	var root := get_tree().root
	if mobile != null:
		Mobile.set_zoom(root, 1.0)   # the phone's play zoom is this scene's
	if _prev_scale.size() == 3:
		root.content_scale_mode = _prev_scale[0]
		root.content_scale_aspect = _prev_scale[1]
		root.content_scale_size = _prev_scale[2]
	if card != null:
		for i in card.size():
			card.eject(i)   # modules let go of what they hold
	RunState.clear_pauses()
	RunState.clear_time_factor(&"card_slow")
	RunState.clear_time_factor(&"card_antic")
	RunState.clear_time_factor(HITSTOP)
	RunState.clear_time_factor(INSTALL_SLOW)
	RunState.clear_time_factor(BLADE_STOP)
	RunState.clear_time_factor(KILL_STOP)   # M145
	RunState.clear_time_factor(&"card_katana_slow")
	RunState.clear_time_factor(BOSS_SLOW)   # M143
	RunState.world = null
	if _made_interact and InputMap.has_action(&"interact"):
		InputMap.erase_action(&"interact")
	for act in _made_keys:
		if InputMap.has_action(act):
			InputMap.erase_action(act)
	_made_keys.clear()
	_lend_q(false)
	for ev in _lent_f:
		if InputMap.has_action(&"open_pack"):
			InputMap.action_add_event(&"open_pack", ev)
	_lent_f.clear()
	KitCard.mod_keys = {}
	for e in _stolen_keys:
		InputMap.action_add_event(&"weapon_next", e)
	_stolen_keys.clear()


## E takes an offer: the `interact` action is made here if the project has none, and E leaves
## `weapon_next` (the wheel and Q still switch) while this scene lives.
func _bind_interact() -> void:
	if not InputMap.has_action(&"interact"):
		InputMap.add_action(&"interact")
		var e := InputEventKey.new()
		e.physical_keycode = KEY_E
		InputMap.action_add_event(&"interact", e)
		# M141: the pad's confirm button takes and uses (A; a Switch pad's A on the NINTENDO layout).
		InputMap.action_add_event(&"interact", InputSetup.pad_event(JOY_BUTTON_A))
		_made_interact = true
	KitCard.use_key = KitCard.TOUCH_CAP if Mobile.is_mobile() else InputSetup.cap(&"interact", "E")   # M114: the interact caps, on the player's layout
	# M109.2: the module keys (module_key): one action a key, made here, gone with the scene.
	for i in MODULE_KEYS.size():
		var act := StringName(MODULE_ACTION % i)
		if not InputMap.has_action(act):
			InputMap.add_action(act)
			var kev := InputEventKey.new()
			kev.physical_keycode = MODULE_KEYS[i]
			InputMap.action_add_event(act, kev)
			var pev := InputEventJoypadButton.new()   # M141: the pad's d-pad and L3
			pev.button_index = MODULE_PADS[i]
			InputMap.action_add_event(act, pev)
			_made_keys.append(act)
	# The Fusion's action stays (the prompt's click and the tests press it), with no key of its own.
	if not InputMap.has_action(FUSE):
		InputMap.add_action(FUSE)
		_made_keys.append(FUSE)
	# F was the Booster's own key (`open_pack`): it is a module key now, so it leaves that action
	# for the scene (the pad's button stays on it).
	if InputMap.has_action(&"open_pack"):
		for ev in InputMap.action_get_events(&"open_pack"):
			var fev := ev as InputEventKey
			if fev != null and (fev.physical_keycode == KEY_F or fev.keycode == KEY_F):
				InputMap.action_erase_event(&"open_pack", ev)
				_lent_f.append(ev)
	if InputMap.has_action(&"weapon_next"):
		for ev in InputMap.action_get_events(&"weapon_next"):
			var kev := ev as InputEventKey
			if kev != null and (kev.physical_keycode == KEY_E or kev.keycode == KEY_E):
				InputMap.action_erase_event(&"weapon_next", ev)
				_stolen_keys.append(ev)


## The art frame a screen (or window) of `size` px gets: its size over the largest whole scale
## that still shows the mockup's 534 x 300, kept between ART_MIN and ART_MAX.
## 1920 x 1080 -> 640 x 360 at 3; 1602 x 900 -> 534 x 300 at 3; 2560 x 1440 -> 640 x 360 at 4.
static func frame_for(size: Vector2i) -> Vector2i:
	var scale_n := maxi(1, mini(size.x / ART_MIN.x, size.y / ART_MIN.y))
	return (size / scale_n).clamp(ART_MIN, ART_MAX)


## The room, in tiles, an art frame holds right of the tower and between the case bars.
static func room_tiles(frame: Vector2i) -> Vector2i:
	return Vector2i((frame.x - TOWER_W) / KitArt.T, (frame.y - 2 * BAR_MIN) / KitArt.T)


## The biggest whole-pixel window of the run's art frame the screen holds (3 px at most). M114: a
## saved WINDOW SCALE (x1 .. x3) picks a smaller one; the screen still caps it.
func _fit_window() -> Vector2i:
	var screen := DisplayServer.screen_get_usable_rect()
	var fit := mini((screen.size.x - 16) / art.x, (screen.size.y - 48) / art.y)
	var want := floori(float(Settings.get_value("window_scale")))
	var size := art * clampi(fit if want <= 0 else mini(want, fit), 1, 3)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(size)
	DisplayServer.window_set_position(screen.position + (screen.size - size) / 2)
	return size


## Mobile Port Phase 1: the desktop preview of a phone: a 20:9 window (Mobile.preview_size()),
## centred, never fullscreen.
func _fit_preview() -> Vector2i:
	var screen := DisplayServer.screen_get_usable_rect()
	var size := Mobile.preview_size()
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(size)
	DisplayServer.window_set_position(screen.position + (screen.size - size) / 2)
	return size


## Mobile Port Phase 1: the phone's layers (the tower's drawer, the dim, the thumbs' controls).
func _make_touch() -> void:
	mobile = MobileLayout.new(self)
	mobile.setup(_ui)
	var layer := CanvasLayer.new()
	layer.name = "Touch"
	layer.layer = 6
	add_child(layer)
	touch = TouchControls.new()
	touch.name = "TouchControls"
	touch.game = self
	touch.layout = mobile
	layer.add_child(touch)


## Mobile Port Phase 1: the frame placed again (MobileLayout: the title or the hub came or went).
func relayout() -> void:
	_layout()


## A screen point on the art frame (art px), as the tower's handlers read it (MobileLayout.map_ui on
## a phone: the drawer's points in the tower's own px; on a desktop the frame's px as ever).
func ui_point(p: Vector2) -> Vector2:
	var ui := (p - _ui.position) / k
	return mobile.map_ui(ui) if mobile != null else ui


## F11 / Alt+Enter: windowed <-> borderless. M114: it is the WINDOW setting now, kept in the save.
## Mobile Port Phase 1: never on a phone (nor its preview).
func toggle_fullscreen() -> void:
	if Mobile.is_mobile():
		return
	var windowed := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED
	Settings.set_value("window_mode", 2 if windowed else 0)
	CardProfile.store("window_mode", 2 if windowed else 0)
	apply_window()
	if is_instance_valid(settings):
		settings.queue_redraw()


## M114: the window as WINDOW and WINDOW SCALE say (a real window only: never headless or in a tool).
func apply_window() -> void:
	if not Settings.window_applies() or Mobile.is_mobile():
		return
	var mode := int(Settings.get_value("window_mode"))
	if mode == 0:
		_fit_window()
	else:
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		DisplayServer.window_set_mode(Settings.window_mode_of(mode))


## The world point under a screen point (what the mouse aims at).
func screen_to_world(p: Vector2) -> Vector2:
	return (p - _ui.position - Vector2(room_at * k)) * WORLD_PX / k


## M141: the screen point over world point `w` (screen_to_world's inverse).
func world_to_screen(w: Vector2) -> Vector2:
	return w * k / WORLD_PX + _ui.position + Vector2(room_at * k)


## M141.1: SYSOP's desktop takes a pointer now (the pad's right stick moves one over it): the hub is up
## on the screen, on its desk, no file window and no intro, nothing over it.
func hub_desk() -> bool:
	if not is_instance_valid(hub) or not hub.live or hub.mode != "desk" or hub.win != "" or hub.intro_on():
		return false
	for n: Variant in [menu, pick, setmenu, links_chart, patch_board, workshop, settings, controls, feedback, whats_new]:
		if is_instance_valid(n):
			return false
	return true


## M141.1: the screen point over hub frame px `p` (the hub's input `at`, inverted).
func hub_to_screen(p: Vector2) -> Vector2:
	return (p + hub.position) * k + _ui.position


## M141.1: the art frame on the screen, screen px.
func frame_rect() -> Rect2:
	return Rect2(_ui.position if _ui != null else Vector2.ZERO, Vector2(art * k))


## M141: a dialogue that reads the pad itself is up (the Shop's, the training ground's: d-pad, A, B),
## or the end screen (A: the hub, B: again): the pad passes through PadCursor untouched. M144: the
## end's report window (EndCard) is a menu instead (the d-pad picks, confirm takes, back is the hub).
func pad_native() -> bool:
	var shop_mod := card.module("shop") if card != null else null
	var shop_panel := (shop_mod.get(&"panel") if shop_mod != null else null) as ShopPanel
	if is_instance_valid(shop_panel) and not shop_panel.done:
		return true
	if training != null and training.panel_open():
		return true
	# M144: the end screen is a menu now (its buttons step with the d-pad, confirm takes the lit one).
	return ended != &"" and not is_instance_valid(end_card) and not is_instance_valid(feedback) and not is_instance_valid(settings) \
			and not is_instance_valid(controls) and not is_instance_valid(menu)


func _build(seed_n: int, tut := false, train := false) -> void:
	RunState.reset(seed_n)
	run_seed = seed_n
	if tut:
		_streams_at = _stream_states()   # M146: a variable only (no node, no draw): the run's path is unchanged
	world = Node2D.new()
	world.name = "World"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	world.y_sort_enabled = false
	add_child(world)
	RunState.world = world
	room_view = RoomView.new()
	room_view.name = "Room"
	world.add_child(room_view)
	camera = Camera2D.new()
	camera.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	add_child(camera)
	camera.make_current()
	sound = Sound.new()
	sound.name = "Sound"
	sound.card = true   # M72: the card run's own sounds (SoundKit), played by CardSound
	add_child(sound)
	music = MusicBox.new()   # M140 (mockup v48): the title / hub themes, the room tones, the stages' loops
	music.name = "Music"
	add_child(music)
	EventBus.entity_spawned.connect(_dress)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.player_hit.connect(_on_player_hit)
	EventBus.player_died.connect(_on_player_died)
	EventBus.pickup_taken.connect(_on_pickup)
	EventBus.projectile_fired.connect(_on_shot)
	EventBus.projectile_hit.connect(_on_shot_hit)
	EventBus.projectile_hit_wall.connect(_on_shot_hit_wall)
	EventBus.explosion.connect(_on_explosion)
	EventBus.weapon_changed.connect(_on_weapon_found)   # M120.3: a gun held is discovered (CardProfile)

	# M85: stage 0, the KEY STAGE. M86: the tutorial's fixed map instead (no draw at all).
	stage = CardTutorial.stage() if tut else (CardTraining.stage() if train else StageGen.generate(RunState.director_rng, -1, stage_no))
	room_view.biome = stage.look()   # M115: the first stage's look too (the BOOT SECTOR's)
	room_view.live = not tut and not train   # M150: a run's rooms are live (not the tutorial's, the training ground's)
	if not tut and not train:
		CardOffers.mark(stage)   # M106: the carrier rooms
	current = stage.start

	player = PLAYER_SCENE.instantiate()
	player.position = StageRoom.floor_rect().get_center()
	world.add_child(player)
	var health := Component.find(player, Health) as Health
	health.base_max_hp = Tuning.card_hearts
	health.heal(Tuning.card_hearts)
	health.guard = _guard_hit   # M75: Flask's shield, Bank's Ranter
	var loadout := Component.find(player, Loadout) as Loadout
	# M71c.1: the raw start is the pistol alone, slot 2 empty. The card run's ranks go to
	# Tuning.card_rank_cap on the deep curve (the old game keeps its own cap and curve).
	loadout.max_slots = 2
	loadout.rank_cap = Tuning.card_rank_cap
	loadout.curve = WeaponCurve.DEEP
	loadout.clear()
	loadout.select_slot(0)

	var layer := CanvasLayer.new()
	layer.name = "Machine"
	layer.layer = 5
	add_child(layer)
	_bars = Node2D.new()
	_bars.draw.connect(_draw_bars)
	layer.add_child(_bars)
	_ui = Node2D.new()
	_ui.name = "Art"
	_ui.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(_ui)
	var room_px := StageRoom.art_size()
	var view_w := art.x - TOWER_W
	# The case around the room: its side strips, then the bars above and under it.
	for x: int in [TOWER_W, room_at.x + room_px.x]:
		var strip := ColorRect.new()
		strip.color = KitArt.c("ink", 0) if Mobile.is_mobile() else KitArt.c("brick", 0)   # a phone: black beside the room, into the bezel
		strip.position = Vector2(x, 0)
		strip.size = Vector2(maxi(0, room_at.x - TOWER_W if x == TOWER_W else art.x - x), art.y)
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ui.add_child(strip)
	for top: bool in [true, false]:
		var bar_h := room_at.y if top else art.y - room_at.y - room_px.y
		var bar := Sprite2D.new()
		bar.centered = false
		bar.texture = KitArt.tex_of("bar|%d|%d|%d" % [int(top), view_w, bar_h], func() -> KitBuf: return KitTower.frame_bar(view_w, top, bar_h))
		bar.position = Vector2(TOWER_W, 0 if top else art.y - bar_h)
		_ui.add_child(bar)
	hud = ViewHud.new()
	hud.name = "Hud"
	hud.view_w = room_px.x
	hud.position = Vector2(room_at.x, room_at.y - BAR_MIN)
	hud.health = health
	hud.status_at = Vector2i(STATUS_X - int(hud.position.x), STATUS_Y - int(hud.position.y))   # M94.2: flush on the rack, 1 px under the top edge
	hud.stage = stage
	_ui.add_child(hud)
	hud.z_index = 3   # M71c.2: above the slow wash (the hearts keep their colour)
	_veil = RoomWipe.new()   # M116: the raster wipe (was a black ColorRect that faded). Left unnamed, as the ColorRect was: a name here shifts the auto-named nodes the card hash reads
	_veil.position = Vector2(room_at)
	_veil.size = Vector2(room_px)
	_ui.add_child(_veil)
	perch = Perch.new()
	perch.name = "Perch"
	perch.position = Vector2(room_at.x + KitTower.MASCOT_X, art.y - 1)   # M116.1: on the frame's bottom edge
	perch.band_w = room_px.x   # M116.1: the bezel band under the room and its console line
	perch.band_y = room_at.y + room_px.y - KitTower.BAND_OVER - int(perch.position.y)
	perch.band_h = art.y - room_at.y - room_px.y + KitTower.BAND_OVER
	perch.console_w = room_px.x - KitTower.MASCOT_X - KitSysop.LCD_X - 14
	_ui.add_child(perch)   # M116.1: before the tower, so a chip lifted from the rack draws over the mascot
	tower = Tower.new()
	tower.name = "Tower"
	tower.loadout = loadout
	tower.height = art.y
	card = GameCard.new(self)
	strategy = CardStrategy.new(self)   # M128 (a RefCounted: no node, nothing the hash reads)
	hotfix = CardHotfix.new(self)   # M137: does nothing (no draw) unless HOTFIX is on the card
	quantize = CardQuantize.new(self)   # M138: does nothing (no node, no pause) unless QUANTIZE is on the card
	coach = CardCoach.new(self)   # M146.1: says nothing, stores nothing, makes no node off the profile
	offers = CardOffers.new()
	tower.game_card = card
	tower.seated.connect(_on_seated)
	tower.snapped.connect(_on_snapped)   # M83: the mascot names a combo the first time it snaps
	_ui.add_child(tower)
	offline_veil = OfflineVeil.new()   # M79a: an offline bay's static, over the tower
	offline_veil.name = "OfflineVeil"
	offline_veil.card = card
	offline_veil.tower = tower   # M83: a meshed widget's veil follows it
	offline_veil.position = tower.position
	_ui.add_child(offline_veil)
	offer_view = OfferView.new()
	offer_view.name = "Offer"
	offer_view.visible = false
	_ui.add_child(offer_view)
	panels = CardPanels.new()
	panels.name = "Panels"
	panels.view = Rect2(Vector2(room_at), Vector2(room_px))
	panels.picked.connect(_on_picked)
	panels.swap_chosen.connect(_on_swap_chosen)
	panels.replaced.connect(_on_replaced)
	slow_veil = SlowVeil.new()
	slow_veil.name = "SlowVeil"
	slow_veil.view = Rect2(Vector2(room_at), Vector2(room_px))
	slow_veil.world_px = WORLD_PX
	_ui.add_child(slow_veil)
	world.add_child(slow_veil.make_tint(Vector2(room_px) * WORLD_PX))
	# M92: the hit's vignette and chromatic pulse over the room, the combo banner at its top.
	hurt_fx = HurtFx.new()
	hurt_fx.name = "HurtFx"
	hurt_fx.view = Rect2(Vector2(room_at), Vector2(room_px))
	_ui.add_child(hurt_fx.make_pulse())
	_ui.add_child(hurt_fx)
	boss_flash = BossFlash.new()   # M143: the boss's death flash, over the room only
	boss_flash.name = "BossFlash"
	boss_flash.view = Rect2(Vector2(room_at), Vector2(room_px))
	_ui.add_child(boss_flash)
	# M145 (mockup v50): the low-HP edge split and BACKUP SAVE's reboot, over the room as the hit's.
	instability = InstabilityFx.new()
	instability.name = "Instability"
	instability.view = Rect2(Vector2(room_at), Vector2(room_px))
	_ui.add_child(instability.make_rect())
	_ui.add_child(instability)
	combo_banner = ComboBanner.new()
	combo_banner.name = "ComboBanner"
	combo_banner.position = Vector2(room_at.x + room_px.x / 2, room_at.y + COMBO_BANNER_Y)
	_ui.add_child(combo_banner)
	# M94: the buff bar right of the status bar, the banner folding into it, the USB lead and jumpers.
	buff_bar = BuffBar.new()
	buff_bar.name = "BuffBar"
	buff_bar.z_index = BuffBar.BASE_Z
	_ui.add_child(buff_bar)
	hud.buffs_in_bar = true
	hud_links = HudLinks.new()
	hud_links.name = "HudLinks"
	hud_links.z_index = 3
	hud_links.wall_x = TOWER_W - 1
	_ui.add_child(hud_links)
	legend_show = LegendShow.new()
	legend_show.name = "LegendShow"
	legend_show.room = Rect2(Vector2(room_at), Vector2(room_px))
	legend_show.tower_at = tower.position
	legend_show.banner = combo_banner
	legend_show.dock_fn = func() -> Vector2: return buff_dock(0)
	legend_show.gate = func() -> bool: return ended == &""
	legend_show.docked.connect(_on_legend_docked)
	_ui.add_child(legend_show)
	combo_banner.dock_fn = buff_dock
	combo_banner.dock_name_fn = buff_dock_of
	combo_banner.docked.connect(_on_banner_docked)
	buff_bar.landed.connect(_on_buff_landed)
	hud.status.heart_lost.connect(hud_links.spark)
	hud.status.picked.connect(hud_links.surge)
	_place_buff_bar()
	boot_fx = BootFx.new()   # M92.2: the whole frame answers a module going in
	boot_fx.name = "BootFx"
	boot_fx.frame = Vector2(art)
	_ui.add_child(boot_fx)
	panels.cancelled.connect(close_swap)
	_ui.add_child(panels)
	# M74b: the terminal is a room in the world (under the player); its overlay (the chip the
	# mouse drags) is on the art layer over the tower.
	terminal = CardTerminal.new()
	terminal.name = "Terminal"
	terminal.size = room_px
	terminal.deployed.connect(_on_deployed)
	world.add_child(terminal)
	gun_fx = GunFx.new()
	gun_fx.name = "GunFx"
	gun_fx.game = self
	world.add_child(gun_fx)
	heap_marks = HeapMarks.new()   # M79a: stage 2's floor tells (it finds nothing in stage 1)
	heap_marks.name = "HeapMarks"
	world.add_child(heap_marks)
	raster_marks = RasterMarks.new()   # M110a: stage 4's marks over the bodies (it finds nothing before)
	raster_marks.name = "RasterMarks"
	world.add_child(raster_marks)
	network_marks = NetworkMarks.new()   # M111a: stage 5's floor marks (it finds nothing before)
	network_marks.name = "NetworkMarks"
	world.add_child(network_marks)
	var sniper_marks := SniperMarks.new()   # M158: the snipers' rays, cones and reticles
	sniper_marks.name = "SniperMarks"
	world.add_child(sniper_marks)
	source_marks = SourceMarks.new()   # M112a: stage 6's floor marks and its caret (it finds nothing before)
	source_marks.name = "SourceMarks"
	world.add_child(source_marks)
	floor_guns = CardGunFloor.new(self)
	var top := Node2D.new()
	top.name = "ArmoryTop"
	top.position = Vector2(room_at)
	top.z_index = 40
	top.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top.draw.connect(func() -> void: terminal.draw_top(top))
	top.draw.connect(func() -> void: _draw_offer_held(top))   # M78b: the offered chip in the mouse's hand
	_ui.add_child(top)
	terminal.top = top
	card.slotted.connect(_on_slotted)
	_end = Node2D.new()
	_end.name = "End"
	_end.visible = false
	# M97 (playtest: an upgrade drew over the pause menu): above the room's beats, the armory's top,
	# the tutorial and a flying core (45); under the title (48), the panels it opens (50+).
	_end.z_index = 47
	_end.draw.connect(_draw_end)
	_ui.add_child(_end)
	# M114.1 (owner: "no dim on background"): the mockup's veil over the whole frame, just under the
	# menu on top (its z follows it; the HUD and the room sit at 45 and under).
	_dim = Node2D.new()
	_dim.name = "Dim"
	_dim.visible = false
	_dim.draw.connect(func() -> void:
		_dim.draw_rect(Rect2(Vector2.ZERO, Vector2(art)), KitArt.alpha(KitArt.c("ink", 0), VEIL_ALPHA)))
	_ui.add_child(_dim)
	prewarm()
	if tut:
		tutorial = CardTutorial.new()
		tutorial.name = "Tutorial"
		tutorial.game = self
		tutorial.to_hub = tutorial_to_hub
		tutorial.can_skip = not (CardProfile.on() and CardProfile.tutorial_due())   # M126.2: a new player's first one is played through
		_tut_first = CardProfile.tutorial_due()   # M119: the log line's "first"
		tutorial.position = Vector2(room_at + StageRoom.art_size() - Vector2i(20, 34))   # the skip hint: the floor's bottom right
		if Mobile.is_mobile():   # a phone: the SKIP plate at the floor's bottom middle, clear of both thumbs
			tutorial.position.x = room_at.x + StageRoom.art_size().x / 2 + int(CardTutorial.skip_rect().size.x / 2.0) - 6
		tutorial.z_index = 45
		tutorial.finished.connect(_on_tutorial_done)
		_ui.add_child(tutorial)
	if train:
		_logged = true   # M120.2: the training ground writes no run line
		training = CardTraining.new()
		training.name = "Training"
		training.game = self
		world.add_child(training)
	enter_room(current, "")
	if training != null:
		training.greet()
	if stage.keys_needed > 0:
		perch.say("TWO EPIC BUGS HOLD THE ARMORY KEYS.")
	ears = CardSound.new()
	ears.name = "Ears"
	ears.game = self
	ears.sound = sound
	add_child(ears)


func _layout() -> void:
	var size := Vector2i(get_tree().root.size) if mobile == null else Mobile.view(get_tree().root)
	k = maxi(1, mini(size.x / art.x, size.y / art.y)) if mobile == null else mobile.scale_for(size)
	var origin := Vector2i((size.x - art.x * k) / 2, (size.y - art.y * k) / 2) if mobile == null else mobile.origin_for(size, k)
	if _ui == null:
		return
	_ui.position = Vector2(origin)
	_ui.scale = Vector2(k, k)
	var zoom := k / WORLD_PX
	camera.zoom = Vector2(zoom, zoom)
	camera.position = -Vector2(origin + room_at * k) / zoom
	if hurt_fx != null:
		hurt_fx.k = k   # M92: the pulse splits by whole art px
	if instability != null:
		instability.k = k   # M145
	if boot_fx != null:
		boot_fx.k = k
	if mobile != null:
		mobile.pin_hud()
	_bars.queue_redraw()


## Whatever the window shows beyond the art grid is the case's darkest tone.
func _draw_bars() -> void:
	var size := Vector2(get_tree().root.size) if mobile == null else Vector2(Mobile.view(get_tree().root)) + Vector2.ONE
	var a := _ui.position
	var b := a + Vector2(art * k)
	var col := KitArt.c("ink", 0)
	_bars.draw_rect(Rect2(0, 0, size.x, a.y), col)
	_bars.draw_rect(Rect2(0, b.y, size.x, size.y - b.y), col)
	_bars.draw_rect(Rect2(0, 0, a.x, size.y), col)
	_bars.draw_rect(Rect2(b.x, 0, size.x - b.x, size.y), col)


# --- rooms -----------------------------------------------------------------------------------

func room() -> StageRoom:
	return stage.rooms[current]


## Shows a room and puts the player in it: just inside the door they came through (`from` is
## the side of the NEW room they enter by), or in the middle at the run's start. What was left
## of the last room goes. A room not cleared yet gets its whole spawn list again.
## M79d: the bits and hearts on the last room's floor are kept in its memory (floor_items) and
## this room's lie where they were.
func enter_room(index: int, from: String) -> void:
	if shipped and ended == &"":
		# M145.2: the last boss is down and the run is won: leaving its room before the eject has
		# played (a door, a Path route) ends the run here, as the eject would have.
		for c in world.get_children():
			if c is BossDeath:
				(c as BossDeath).finished = true
		_finish(&"clean")
		return
	if quantize != null:
		quantize.on_room_entered(null)   # M138: a snapped fight left behind lets go of the world first
	_keep_floor(current)
	# M145.2: the rank-6 traits' mines, caltrops, overcharge beams and burn zones, and Teleport's
	# decoy, stay in the room they were left in (every room shares the world's coordinates).
	for group: StringName in [&"enemy", &"player_projectile", &"enemy_projectile", &"pickup",
			&"mine", &"caltrop", &"overcharge_beam", &"burn_line_zone", &"card_decoy"]:
		for e in get_tree().get_nodes_in_group(group):
			if e.get_parent() != null:
				e.get_parent().remove_child(e)
			e.queue_free()
	for c in world.get_children():
		if c is KitFx or c is Explosion or c is LanceLine or c is BossDeath:
			c.queue_free()
	_end_gravity()
	if boss_dead:
		_death_done = true
	_show_offer({})   # walking out declines
	room_hits = 0
	rooms_entered += 1
	if coach != null:
		coach.on_room()   # M146.1: one coach line a room
	if tutorial != null:
		tutorial_reached = maxi(tutorial_reached, index + 1)   # M119: the log's tutorial rooms
	_sealed = []
	behind = ""
	current = index
	_restore_floor(index)
	_show_drops()
	_show_core()
	if gun_fx != null:
		gun_fx.clear()
	if floor_guns != null:
		floor_guns.show_room()
	var r := room()
	r.visited = true
	if trail.is_empty() or trail[-1] != index:
		trail.append(index)
	room_view.show_room(r)
	hud.current = current
	hud.queue_redraw()
	if from != "":
		player.global_position = StageRoom.entry_point(from)
		player.velocity = Vector2.ZERO
	if r.spawns.is_empty():
		r.cleared = true
	_doors(r)
	room_view.contaminate(not r.cleared, depth_level(r))   # M148
	if is_instance_valid(station):
		station.queue_free()
	station = null
	boss = null
	if r.kind == StageRoom.FOUNTAIN:
		station = CardStation.new()
		station.name = "Station"
		station.position = StageRoom.middle().round()
		station.used = station_used()
		world.add_child(station)
		room_view.flow = not station_used()
	elif pit_stop(r) and r.cleared:
		_pit_station(false)   # M115
	if not r.cleared:
		RunState.start_grace(Tuning.card_room_grace)
		# M84 (Normal): the room's commons times RunState.rules.enemy_count_mult (none on Easy); the
		# room's commons, its own and the extras, share the bits its own would pay (CardFoes.SHARE).
		# M86: the tutorial's fight is the same on both difficulties (no extras).
		var extras := CardFoes.crowd(r, RunState.rules.enemy_count_mult) if tutorial == null else []
		var share := CardFoes.share_of(CardFoes.commons_in(r), extras.size())
		# M97: an enemy killed on an earlier visit stays dead (its key is in r.killed).
		var all: Array = r.spawns + extras
		for i in all.size():
			var s: Array = all[i]
			var foe_key := "s%d" % i
			if r.killed.has(foe_key):
				continue
			var at := _spawn_point(r, s[1], s[2])
			if String(s[0]) == StageRoom.ELITE and CardFoes.epic_anchored(stage.stage_no):
				at = StageRoom.middle()   # M120: shown STAGE 1-2's epic holds its room's centre
			var foe := CardFoes.spawn(s[0], at, stage.stage_no, stage.variant)   # M162: a variant's own elite
			if foe != null:
				foe.set_meta(SPAWN_KEY, foe_key)
				if restore != null and not foe.has_meta(BinRestore.ID_META):   # M163: a TEMP says its own (one, not its group)
					foe.set_meta(BinRestore.ID_META, VariantFoes.swap(stage.variant, String(s[0])))   # M159d: what its file restores
				if String(s[0]) != "boss" and foe.get(&"card_boss") != true:   # M117: no boss sleeps (the tutorial's INSTALLER.EXE)
					# M105: it goes about its business a moment before it aggroes (EnemyCommon.asleep).
					# M146: the corridor's sleepers sleep until shot (CardTutorial.sleep_for), set
					# here, before the foe is in the tree (the spawn is deferred).
					var nap := Tuning.card_aggro_delay if tutorial == null else tutorial.sleep_for(r, foe_key, Tuning.card_aggro_delay)
					foe.set_meta(EnemyCommon.SLEEP_META, RunState.game_time + nap)
					foe.set_meta(&"card_idle_phase", float((int(s[1]) * 7 + int(s[2]) * 3) % 10) / 10.0 * TAU)
			if foe != null and share < 1.0 and String(s[0]) in CardFoes.IDS:
				foe.set_meta(CardFoes.SHARE, share)
	_loose_chip(r)
	_spawned_frame = Engine.get_physics_frames()
	perch.on_room_entered(not r.cleared, r.kind == StageRoom.BOSS or tutorial != null)   # M116.1: a boss or the tutorial talks through the fight
	card.each(&"on_room_entered", [r])
	_lock_behind(r, from)   # M153: after Locked room's seal, which counts the doors it shut
	if hotfix != null:
		hotfix.on_room_entered(r)   # M137: HOTFIX's card (after Mutation's rule is on); the last room's line ends
	_offers_ahead(r)
	# M146: the corridor's room 3 has a preset carry (Parry): its carrier is made with no draw.
	_carrier_pending = (tutorial == null or not r.carry.is_empty()) and not no_carriers and r.offer and not r.cleared and not r.carry_done
	_gravity_room(r)
	_event_room(r)
	if greybox != null:
		greybox.enter(r)   # M159a: its boxes stand; a fight drops more
	if drift != null:
		drift.enter(r)   # M159b: its cloud banks
	if arcs != null:
		arcs.enter(r)   # M159c: its capacitors
	if restore != null:
		restore.enter(r)   # M159d: no file carries over
	if key == &"floor" and r.kind == StageRoom.ELITE and (key_room < 0 or key_room == current):
		_drop_key(key_spot)   # left behind: it waits where it fell
	if r.kind == StageRoom.BOSS and r.cleared:
		_reward()
	if tutorial != null:
		tutorial.on_room(r)


## M71c: the room's doors as the run stands: the boss door is shut until the key card opened
## it; the boss room is sealed while the boss lives (its way out to the terminal too).
func _doors(r: StageRoom) -> void:
	var gate := stage.gate()
	if gate.size() == 2 and int(gate[0]) == r.index and not stage.boss_open:
		room_view.set_door(gate[1], "boss")
	# M85: the KEY STAGE's armory door: shut until both stage keys open it; its plate counts them.
	room_view.key_sign = {}
	room_view.key_wires = {}
	room_view.key_paths = key_paths(r)
	room_view.key_wires_on = not room_view.key_paths.is_empty()
	if room_view.key_wires_on:
		_show_wires()
	if key_door(r) != "":
		room_view.key_sign = {r.exit_side: [keys, stage.keys_needed]}
		if not stage.keys_open:
			room_view.set_door(r.exit_side, "boss")
	room_view.sealed_sides = []
	var sealed := sealed_side(r)
	if sealed != "":
		room_view.set_door(sealed, "locked")   # M147: the corridor's way in, shut behind the player
		room_view.sealed_sides = [sealed]
	if r.kind == StageRoom.BOSS and not r.cleared:
		for side: String in r.sides():
			room_view.set_door(side, "locked")
	if tutorial != null:
		tutorial.doors(r)   # M86: the way on stays shut until its step is done


## M115: the start room's key traces: each wing whose key was taken lit; the first time it is shown
## lit, it lights up from its door to the gate (RoomView.WIRE_MS). M117.5: also in the wing rooms,
## each room's trace running up the first time that room shows it lit.
func _show_wires() -> void:
	for wing in keys_from:
		if not room_view.key_paths.has(wing):
			continue
		var seen := "%d|%s" % [here(), wing]
		room_view.key_wires[wing] = 0 if _wires_shown.has(seen) else Time.get_ticks_msec()
		_wires_shown[seen] = true


## M115 / M117.5 (owner 2026-12-13: "the line on room 1 & until each epic room"): the BOOT SECTOR's
## key traces in room `r`, wing -> art px points: the start room's two to the armory door, a wing
## room's own (classic: door to door; epic: a stub to its door). {} elsewhere.
func key_paths(r: StageRoom) -> Dictionary:
	var out := {}
	if stage == null or stage.biome != "boot":
		return out
	if key_door(r) != "":
		for side: String in ["w", "e"]:
			if r.doors.has(side):
				out[side] = KitBoot.trace_points(side, StageRoom.cols, StageRoom.rows)
	elif r.wing == "w" or r.wing == "e":
		out[r.wing] = KitBoot.wing_trace(r.wing, r.kind == StageRoom.ELITE, StageRoom.cols, StageRoom.rows)
	return out


## M115: the BOOT SECTOR's pit stop (the south room): a fight room whose restore station stands
## once it is clear.
func pit_stop(r: StageRoom) -> bool:
	return tutorial == null and stage != null and stage.biome == "boot" and r.wing == "s"


## M115: the pit stop's restore station (CardStation, a RESTORE room's: Tuning.card_pit_stop_hearts,
## once). `fresh`: it just came on (the room was cleared now): the mascot says so.
func _pit_station(fresh: bool) -> void:
	if is_instance_valid(station):
		return
	station = CardStation.new()
	station.name = "Station"
	station.position = StageRoom.middle().round()
	station.used = station_used()
	world.add_child(station)
	if fresh:
		perch.say(InputSetup.expand_caps("A RESTORE POINT. {key:interact} TO PATCH UP."), KitArt.BLOB_HAPPY)


## M85: the side of room `r` that is the KEY STAGE's armory door ("" none).
func key_door(r: StageRoom) -> String:
	return r.exit_side if stage != null and stage.keys_needed > 0 and r.exit_side != "" else ""


## Enemies of this room still alive or on their way in.
## M109.2: which module key module `id` holds: its place among the slotted KEYED modules down the
## bays (0: SPACE, 1: Q, ...); -1: none (not slotted, no action of its own).
func module_key(id: String) -> int:
	if card == null or not (id in KEYED):
		return -1
	var n := 0
	for other: String in card.ids():
		if other == id:
			return n if n < MODULE_KEYS.size() else -1
		if other in KEYED:
			n += 1
	return -1


## ...its cap's label ("SPACE", "Q", ...; "" none). M114: as printed on the player's layout (the
## keys are physical: "A", not "Q", on AZERTY).
func module_key_label(id: String) -> String:
	var i := module_key(id)
	if mobile != null:
		return KitCard.BUTTON_CAP if i >= 0 else ""   # a phone: its round button, drawn as one (no SPACE / Q / C)
	if i >= 0 and InputSetup.pad_used:
		return InputSetup.button_name(MODULE_PADS[i])   # M141: the d-pad / L3 while the pad is played
	return InputSetup.physical_cap(MODULE_KEYS[i]) if i >= 0 else ""


## ...its input action (&"" none).
func module_action(id: String) -> StringName:
	var i := module_key(id)
	return StringName(MODULE_ACTION % i) if i >= 0 else &""


## ...and whether it was pressed this tick.
func module_key_pressed(id: String) -> bool:
	var i := module_key(id)
	if i < 0:
		return false
	if Engine.get_physics_frames() <= _route_frame + 1:
		return false   # M145.2: the press that took a HOTFIX line (or closed the route screen) uses no module
	if MODULE_KEYS[i] == KEY_SPACE and strategy != null and (strategy.holding() or strategy.space_eaten()):
		return false   # M128: Space ends your turn; the module on it (Parry) waits for a fresh press
	if turn_fight():
		return false   # M134.1: in a turn fight a module's action is the turn panel's (CardStrategy.MOD_ACTIONS)
	var act := StringName(MODULE_ACTION % i)
	return InputMap.has_action(act) and Input.is_action_just_pressed(act)


## Every physics tick of play and of the armory: the caps the widgets draw, Q lent or given back,
## and the two modules that act on an action (the Booster's pack, the Fusion's merge).
func _module_keys_tick() -> void:
	var caps := {}
	var used := 0
	for id: String in card.ids():
		if id in KEYED:
			caps[id] = module_key_label(id)
			used += 1
	KitCard.mod_keys = caps
	KitCard.use_key = KitCard.TOUCH_CAP if Mobile.is_mobile() else InputSetup.cap(&"interact", "E")   # M141: the pad's button while the pad is played
	_lend_q(used >= 2)
	if module_key_pressed("booster"):
		press(&"open_pack")
	if module_key_pressed("fusion"):
		press(FUSE)


## Q is `weapon_prev` in the project's map: while a second keyed module holds it, the key leaves
## that action; it comes back when the module goes (and with the scene).
func _lend_q(lend: bool) -> void:
	if not InputMap.has_action(&"weapon_prev"):
		return
	if lend and _lent_q.is_empty():
		for ev in InputMap.action_get_events(&"weapon_prev"):
			var kev := ev as InputEventKey
			if kev != null and (kev.physical_keycode == KEY_Q or kev.keycode == KEY_Q):
				InputMap.action_erase_event(&"weapon_prev", ev)
				_lent_q.append(ev)
	elif not lend and not _lent_q.is_empty():
		for ev in _lent_q:
			InputMap.action_add_event(&"weapon_prev", ev)
		_lent_q.clear()


func enemies_left() -> int:
	return RunState.count(&"enemy") + RunState.pending_count(&"enemy")


func _physics_process(delta: float) -> void:
	if strategy != null and stage != null:
		strategy.tick(delta)   # M128: before the pause test (your turn holds the tree)
	if quantize != null and stage != null:
		quantize.tick(delta)   # M138: before the pause test too (a snapped room holds the tree between beats)
	if stage == null or ended != &"" or get_tree().paused:
		_held_interact()   # Polish (owner 2026-12-15): E in STRATEGY's turn and QUANTIZE's snap
		return
	if not _warp.is_empty():
		_warp_tick()
		return
	if terminal.is_open:
		# M74b: the armory: no enemies, no doors; E buys, the card stays live. M84: a test range:
		# the player shoots and swaps guns here, and no round is spent (Weapon.card_free).
		free_ammo(true)
		for action: StringName in [&"open_pack", &"reload", &"interact", FUSE]:
			if Input.is_action_just_pressed(action):
				press(action)
		_module_keys_tick()
		apply_boosts()
		lend_magazines()
		CardGuns.rail_tick(self, delta * RunState.player_rate())
		_blade_tick(delta)
		_beast_keys()
		card.each(&"tick", [delta])
		return
	var r := room()
	if _carrier_pending and Engine.get_physics_frames() > _spawned_frame:
		_carrier_pending = false
		_pick_carrier(r)
	if not r.cleared and Engine.get_physics_frames() > _spawned_frame + 1 and enemies_left() == 0 \
			and (restore == null or restore.pending() == 0):   # M159d: a deleted file still waits
		r.cleared = true
		rooms_cleared += 1
		if room_view.contam.cleanse(last_kill_at):   # M148: the cleanse runs out from the last kill
			sound.play(&"cleanse", 0.0)
		_unlock_behind()
		_end_gravity()   # M81a: the floor settles with the fight
		room_view.queue_redraw()
		card.each(&"on_room_cleared", [r])
		hotfix.on_room_cleared(r)   # M137: a TRADE line pays, the line ends
		quantize.on_room_cleared(r)   # M138: Timer's par paid, times the fight's best combo
		perch.on_fight_over()   # M116.1: a line that waited is said now
		if r.kind == StageRoom.BOSS:
			# The boss is down: the arena unseals; its reward comes when it has glitched out.
			# M145.2: not the last boss's: the run ends when it has ejected, so the arena stays shut.
			if not shipped:
				for s: String in r.sides():
					room_view.set_door(s, "open", true)
				_door_hold = Time.get_ticks_msec() + RoomView.OPEN_MS
			if not shipped:   # M81c: the last boss: Blob's "PATCHED. ...SHIP IT." stands, no offer
				if BOSS_DOWN_LINES.has(stage_no):
					# M110b: ROOT is a mid-run boss now: it is down, the bug is not. M111b: VSYNC.SYS too.
					var down := String(BOSS_DOWN_LINES[stage_no])
					perch.say(down + "\nGRAB ITS CORE!" if not core.is_empty() else down, KitArt.BLOB_SURPRISED)
				else:
					perch.say("IT IS GONE. GRAB ITS CORE!" if not core.is_empty() else "IT IS GONE.", KitArt.BLOB_SURPRISED)
			_reward()
		elif tutorial != null:
			tutorial.on_cleared(r)   # M86: no offer in the tutorial; its way out opens
		else:
			perch.on_room_cleared()
			if pit_stop(r):
				_pit_station(true)   # M115: the pit stop's restore point
			elif stage.biome == "boot" and r.wing == "e" and r.kind == StageRoom.NORMAL:
				drop_gun(player.global_position if is_instance_valid(player) else StageRoom.middle(), Vector2(0, 0))   # M115: the weapons wing
			# M106: no chip pops after a clear any more: a carrier brought it (or the room had none).
			_last_hits = room_hits
			_last_secs = (Engine.get_physics_frames() - _spawned_frame) / 60.0
			offers.cleared += 1
			full_clear()   # M160: the stage's last fight room
	for action: StringName in [&"open_pack", &"reload", &"interact", FUSE]:
		if (action == &"reload" or action == &"open_pack" or action == FUSE) and turn_fight():
			continue   # M128.2: in a turn fight R is the panel's RELOAD (an action on your turn), never a timed reload; M134.1: PACK and FUSE too
		if Input.is_action_just_pressed(action) and not (action == &"interact" and Engine.get_physics_frames() <= _route_frame + 1):
			press(action)
	_module_keys_tick()
	free_ammo(false)   # M84: a gun that left the armory's hand (dropped on its floor) spends again
	apply_boosts()
	lend_magazines()
	CardGuns.rail_tick(self, delta * RunState.player_rate())
	_blade_tick(delta)
	assist_shots(delta)
	card.tick_offline(delta)
	_beast_keys()
	card.each(&"tick", [delta])
	hotfix.tick()   # M137: the picked line lands on the room's enemies (and its shots)
	if mimic_view != null:
		_watch_mimic()
	if is_instance_valid(core_view):
		core_view.grey = card.upgradable(CardModule.ONE).is_empty()   # M113.6: nothing a core can raise
	if is_instance_valid(tower):
		tower.core_lock = not core.is_empty()   # M113.6: the 1.0+ chips show a lock while a core lies
	if core_near():
		take_core()
	_tele_tick()
	if is_instance_valid(station):
		station.near = station_near()
	if tutorial != null:
		tutorial.tick()
	for shut: String in r.sides():
		if room_view.door_shut(shut) and StageRoom.door_gap(shut).grow(Tuning.TILE * 0.55).has_point(player.global_position):
			try_door(shut)
	var side := r.leaving_side(player.global_position)
	if side != "" and not room_view.door_shut(side) and Time.get_ticks_msec() >= _door_hold:
		if side == r.exit_side:
			if tutorial != null:
				tutorial.finish()   # M86: the tutorial's way out is the door into the real run
				return
			open_terminal()
			return
		var path := card.module("path")
		if path != null and bool(path.call(&"deals", r.doors[side])):
			open_route(r.doors[side], side)
			return
		_wipe(Tuning.card_door_swap)
		enter_room(r.doors[side], Stage.OPPOSITE[side])


func _process(delta: float) -> void:
	_tick_dim()
	_strategy_views()
	if quantize != null:
		_quantize_views()
		quantize.frame()   # M138: the bodies' glides on the grid, the stumble
	if _swap_left > 0.0:
		_swap_left = maxf(0.0, _swap_left - delta)
	_veil.tick(delta)
	hud.bits = bits
	hud.key = key == &"held"
	perch.recompile_max = 0 if tutorial != null else Tuning.card_recompiles   # M113.1: the plate (M146: none in the corridor)
	perch.recompile_used = recompile_used()
	perch.recompile_now = can_rearrange()   # M116.1: the antenna's sign dims while a fight is on
	_teach_recompile()
	if coach != null:
		coach.tick()   # M146.1: a first-time line, out of a fight
	hud.keys = keys
	hud.keys_needed = stage.keys_needed if stage != null else 0
	var now_msec := Time.get_ticks_msec()
	if _last_msec >= 0 and ended == &"" and not get_tree().paused:
		play_msec += now_msec - _last_msec
	_last_msec = now_msec
	_watch_boss()
	var kit := player.get_node_or_null(^"Kit") as KitActor if is_instance_valid(player) else null
	if kit != null:
		# M73: the ring is the dash's, or what the module that owns the dash key makes of it.
		var owner := card.dash_owner()
		kit.ring = &"dash"
		# M102: CROWN RUSH gilds the player; its last half second blinks (steady under reduce_flashing).
		var cl := crown_left()
		kit.gold = cl > 0.0 and (cl > 0.5 or SaveGame.reduce_flashing() or int(cl * 10.0) % 2 == 0)
		kit.rush = overdrive() > 0.0   # M108: Parry's Overdrive leaves the dash's trail
		var blade_mod := card.at(card.find("katana"))
		kit.blade_ready = blade_mod != null and float(blade_mod.call(&"edge")) >= 1.0   # M108.7: the sheath shines when the slash is ready
		if owner != null and owner.id == "slow_motion":
			kit.ring = &"cells"
			kit.ring_v = float(owner.get(&"meter"))
			kit.ring_active = bool(owner.get(&"active"))
		elif owner != null and (owner.id == "teleport" or owner.id == "grapple"):
			kit.ring = &"blink"   # M75: the Grapple's cooldown wears the blink's ring too
			kit.ring_v = float(owner.call(&"ready"))
	# M74f: the Crates buffs running, under the hearts.
	var crates := card.module("crates")
	hud.buffs = crates.call(&"active_buffs") if crates != null else []
	var slow_now := card.module("slow_motion")
	slow_veil.on = slow_now != null and bool(slow_now.get(&"active"))
	slow_veil.meter = float(slow_now.get(&"meter")) if slow_now != null else 1.0
	# While the room is washed out the player and its shots draw above the wash.
	# M159b: in THE CLOUD the player and its shots draw over the cloud banks (z 1) too.
	var above := 2 if slow_veil.shown() or slow_veil.on or drift != null else 0
	if is_instance_valid(player) and player.z_index != above:
		player.z_index = above
	if above > 0 or _shots_raised:
		_shots_raised = above > 0
		for s in get_tree().get_nodes_in_group(&"player_projectile"):
			(s as Node2D).z_index = above
	if floor_guns != null:
		floor_guns.update()
	var near_drop := drop_near()
	for v in _drop_views:
		v.near = near_drop >= 0 and String(dropped[near_drop]["id"]) == v.id and not offer_near()
	if not offer.is_empty():
		offer_view.near = offer_near()
		var full := panels.mode == &"swap"
		if full and not offer_view.full:
			perch.say(CardOffers.FULL, KitArt.BLOB_THINKING)   # M74f: from the ledge
		offer_view.full = full
	tower.preview = String(offer["id"]) if offer_near() and not CardOffers.is_upgrade(offer) else ""
	tower.preview_state = int(offer.get("state", CardModule.PROTOTYPE))   # M147.2: the ghost shows the chip's own state
	var fusion := card.module("fusion")   # M77: the FUSE prompt between the weapon cards
	tower.fuse_ready = fusion != null and bool(fusion.call(&"ready"))
	tower.fuse_cap = module_key_label("fusion") if fusion != null else "G"
	tower.fuse_result = String(fusion.call(&"result")) if tower.fuse_ready else ""
	if terminal.is_open and terminal.sel == terminal.module_index() and terminal.module_id != "" and not terminal.module_sold:
		tower.preview = terminal.module_id
		tower.preview_state = CardModule.PROTOTYPE   # the Shop sells prototypes
	if kit != null:
		var w := loadout().current()
		kit.gun = CardGuns.look_of(w)   # M77: "@evo" when it evolved
		kit.charge = w.card_charge if w != null else 0.0
		var input: Variant = player.get(&"input")
		if input is PlayerInput and (input as PlayerInput).aim_dir != Vector2.ZERO:
			kit.aim = (input as PlayerInput).aim_dir
		# M73: Auto-fire turns the held gun to its target.
		var auto := card.module("auto_fire")
		kit.aim_locked = auto != null and auto.get(&"aim") != Vector2.ZERO
		if kit.aim_locked:
			kit.aim = auto.get(&"aim")
		kit.ammo_max = w.magazine() if w != null else 0
		if w != null:
			kit.ammo = w.mag_left
			kit.ammo_hot = w.hot_left
			kit.ammo_frac = w.reload_frac()
			kit.ammo_kind = String(w.def.id)
			kit.ammo_jam = w.reload_try == &"jam"
			var timed := loadout().hot_reload and w.reloading()
			var total := float(maxi(1, HotReload.ticks(maxf(w.reload_total, 0.01))))
			kit.ammo_from = clampf(HotReload.gold_from() / total, 0.0, 1.0) if timed else 0.0
			kit.ammo_to = clampf(HotReload.gold_to() / total, 0.0, 1.0) if timed else 0.0
			kit.ammo_pos = clampf(w.reload_ticks / total, 0.0, 1.0)
			# M138.1 IN TIME: the Clock's beat windows marked on the bar (an on-beat R is perfect too).
			var trm: CardModule = card.module("time_reload") if timed else null
			kit.ammo_beats = trm.call(&"beat_marks", w) if trm != null else []
			# M117.6: a perfect reload just landed on the gun in hand (the gold window hit, or
			# Evolve's): its beat over the player.
			if w == _try_weapon and w.reload_try == &"perfect" and _try_was != &"perfect":
				perfect_reload_fx()
			_try_weapon = w
			_try_was = w.reload_try
		if endless:
			# M74 (Infinite ammo): no rounds row and no reload bar. M78a HOT LOOP (Time-reload in a
			# touching bay): the bar (M117.6; the ring before) runs by itself (M74f: each full run is
			# a perfect reload), its gold cue at the end.
			kit.ammo_max = 0
			var combo := card.module("time_reload")
			if combo != null and w != null and card.has_combo(CardCombos.HOT_LOOP):
				kit.ammo_max = maxi(1, w.magazine())
				kit.ammo_frac = float(combo.call(&"ring_pos"))
				kit.ammo_pos = kit.ammo_frac
				kit.ammo_from = Tuning.card_combo_cue_from
				kit.ammo_to = 1.0
				kit.ammo_jam = false
	_ease_install_slow()
	_ease_boss_slow(delta)
	if (not offer_held.is_empty() and not can_rearrange()) or (not held.is_empty() and not can_swap_units()):
		cancel_held()   # M78a: an enemy appeared (or a panel opened): the layout stays as it was (M138.1: CURSOR keeps a chip held)
	update_hover()
	if mobile != null:
		_tap_tick(delta)
		mobile.tick()   # Mobile Port Phase 1: the frame's place, the drawer, a fight's collapse
	hud.map_covered = map_covered()
	# M93: a press on the module rack, or while a chip is held, is not a shot (HumanInput latches it).
	HumanInput.over_hud = pointer_over_hud()
	HumanInput.dragging_module = dragging_module()
	_forget_lost_combos()
	_place_buff_bar()
	buff_bar.mouse = _mouse_ui
	buff_bar.nudge = CardCoach.due("tab")   # Polish (owner 2026-12-16): the LINKS button's badge until the chart is opened once
	buff_bar.notes = strategy_notes() if strategy != null and strategy.on_card() else {}
	buff_bar.sync_timed(timed_buffs())
	var seams := link_counts()
	buff_bar.sync_counts(seams, combo_banner.held())   # M95.1: x2 / x3 on a colour's chip; M101.2: when it lands
	for tag: String in links_shown.keys():
		links_shown[tag] = mini(int(links_shown[tag]), int(seams.get(tag, 0)))   # M98.2
	_tick_hurt_stop()
	_tick_blade_stop()
	_tick_kill_stop()
	_tick_instability()
	camera.offset = (Vector2(0, WORLD_PX) if Time.get_ticks_msec() < _kick_until else Vector2.ZERO) \
			+ (hurt_fx.shake(Time.get_ticks_msec()) + blade_shake(Time.get_ticks_msec()) + kill_shake(Time.get_ticks_msec())
			+ perfect_shake(Time.get_ticks_msec()) + boss_shake(Time.get_ticks_msec()) + shot_recoil(Time.get_ticks_msec())) * WORLD_PX


## M135.1: the mouse on the art frame, art px (INF: never seen).
func mouse_ui() -> Vector2:
	return _mouse_ui


## M93: the pointer is on the left HUD (the tower: the weapon bay and the module rack), art px.
func pointer_over_hud() -> bool:
	return hud_at(_mouse_ui)


## M134: art px `ui` of the frame is on the left HUD (the tower) or the passives bar (M93, M117.4).
func hud_at(ui: Vector2) -> bool:
	if ui == Vector2.INF:
		return false
	var on_bar := buff_bar != null and buff_bar.visible and Rect2(buff_bar.position, Vector2(buff_bar.size())).has_point(ui)
	return Rect2(0, 0, TOWER_W, art.y).has_point(ui) or on_bar or bar_hit(ui)   # the bar (its chips' tags) and its LINKS button: no shot


## M93: a chip is in the hand (a rack chip being moved, or the offered chip being dropped).
func dragging_module() -> bool:
	return not held.is_empty() or not offer_held.is_empty()


## M92: something plays behind the minimap: the player, an enemy or a pickup stands inside its
## box (ViewHud.map_rect, a sprite's half around the map). The HUD fades the map while it is so.
func map_covered() -> bool:
	if hud == null or stage == null or hud.map_ripped:
		return false
	# The HUD's art px: the room's, BAR_MIN lower (the HUD starts on the case bar).
	var box := hud.map_rect()
	box.position -= Vector2(room_at) - hud.position
	for group: StringName in [&"player", &"enemy", &"pickup"]:
		for e in get_tree().get_nodes_in_group(group):
			if e is Node2D and box.has_point((e as Node2D).global_position / WORLD_PX):
				return true
	return is_instance_valid(player) and box.has_point(player.global_position / WORLD_PX)


## M92: the hit-stop's frames run out, then time is given back.
## M108: the blade's hit-stop (a parry, ONE CUT's strike, a slash that kills): a few drawn frames
## of slowed time through the RunState factor. Never under reduce_flashing.
## M108.4: `frames` the stop's length (a slash that hits, one that kills); the longer one wins.
func blade_stop(frames := Tuning.card_blade_stop_frames) -> void:
	if SaveGame.reduce_flashing() or frames <= 0 or ended != &"":
		return
	blade_stops += 1
	blade_stop_frames = frames
	_blade_frames = maxi(_blade_frames, frames)
	RunState.set_time_factor(BLADE_STOP, Tuning.card_hurt_stop)


## M108.4 (owner: "a stronger visual impact"): a slash that hit shakes the camera along the cut
## (`px` art px, damped, Tuning.card_katana_shake_s; times the shake setting, which
## reduce_flashing caps). No RNG.
func blade_shake_start(dir: Vector2, px: float) -> void:
	blade_shakes += 1
	_blade_shake_at = Time.get_ticks_msec()
	_blade_shake_dir = dir.normalized()
	_blade_shake_px = px


## M124 (the "Living light" pass: motion before detail): a kill kicks the camera a little, damped,
## on a fixed pattern (no RNG). Times the shake setting (which reduce_flashing caps).
func kill_shake(now: int) -> Vector2:
	var a := now - _kill_shake_at
	if a < 0 or a >= KILL_SHAKE_MS:
		return Vector2.ZERO
	var amp := KILL_SHAKE_PX * (1.0 - float(a) / KILL_SHAKE_MS) * Settings.shake_mult()
	return (Vector2(1, -0.5) * amp * (1.0 if (a / 30) % 2 == 0 else -1.0)).round()


## M149: the camera's kick for gun `id` (art px before the shake setting; 1 for a gun not listed).
static func recoil_weight(id: String) -> float:
	return float(RECOIL_PX.get(id, 1.0))


## M160.2: how long gun `id`'s kick takes to settle (msec).
static func recoil_ms(id: String) -> int:
	return int(RECOIL_MS_BY.get(id, RECOIL_MS))


## M149: a shot of a gun of `weight` left along `dir` at `now` (msec; -1: the clock): the camera
## kicks the other way (see RECOIL_PX).
func shot_recoil_start(dir: Vector2, weight: float, now := -1, settle_ms := RECOIL_MS) -> void:
	if weight <= 0.0 or dir == Vector2.ZERO:
		return
	if now < 0:
		now = Time.get_ticks_msec()
	_recoil_px = minf(RECOIL_CAP, maxf(_recoil_left(now), weight))
	_recoil_dir = -dir.normalized()
	_recoil_at = now
	_recoil_ms = maxi(1, settle_ms)
	shot_kicks += 1


func _recoil_left(now: int) -> float:
	var a := now - _recoil_at
	if a < 0 or a >= _recoil_ms:
		return 0.0
	return _recoil_px * (1.0 - float(a) / _recoil_ms)


## M149: the shot recoil's camera offset at `now`, whole art px.
func shot_recoil(now: int) -> Vector2:
	return (_recoil_dir * _recoil_left(now) * Settings.shake_mult()).round()


## M117.6 (owner: "improve the feel when reloading at the right time"): a perfect reload landed:
## the "PERFECT" pop and the bar's white flash over the player and a squash (KitActor.pop_perfect),
## and a short camera kick (perfect_shake). The sound is CardSound's reload_perfect. `perfect_pops`
## counts them (tests).
const PERFECT_SHAKE_MS := 120
const PERFECT_SHAKE_PX := 1.5
var perfect_pops := 0
var _perfect_shake_at := -100000
var _try_weapon: Weapon
var _try_was: StringName = &""


func perfect_reload_fx() -> void:
	perfect_pops += 1
	_perfect_shake_at = Time.get_ticks_msec()
	var kit := player.get_node_or_null(^"Kit") as KitActor if is_instance_valid(player) else null
	if kit != null:
		kit.pop_perfect()


## The perfect reload's kick: a short vertical bump, damped; times the shake setting (which
## reduce_flashing caps). No RNG.
func perfect_shake(now: int) -> Vector2:
	var a := now - _perfect_shake_at
	if a < 0 or a >= PERFECT_SHAKE_MS:
		return Vector2.ZERO
	var amp := PERFECT_SHAKE_PX * (1.0 - float(a) / PERFECT_SHAKE_MS) * Settings.shake_mult()
	return (Vector2(0, 1) * amp * (1.0 if (a / 30) % 2 == 0 else -1.0)).round()


func blade_shake(now: int) -> Vector2:
	var life := int(Tuning.card_katana_shake_s * 1000.0)
	var a := now - _blade_shake_at
	if a < 0 or a >= life or life <= 0:
		return Vector2.ZERO
	var amp := _blade_shake_px * (1.0 - float(a) / life) * Settings.shake_mult()
	return (_blade_shake_dir * amp * (1.0 if (a / 35) % 2 == 0 else -0.6)).round()


## M108.4: the blade killed something at `at`: a ring and sparks around it (nothing under reduce_flashing).
func cut_kill_fx(at: Vector2, dir: Vector2) -> void:
	if SaveGame.reduce_flashing() or not is_instance_valid(world):
		return
	KitFx.ring(world, at, 14, "bone")
	var side := dir.orthogonal()
	for off: Vector2 in [dir * 14.0, dir * 8.0 + side * 12.0, dir * 8.0 - side * 12.0]:
		KitFx.play(world, "fx_spark", at + off, 16.0)
	KitFx.play(world, "fx_glint", at + Vector2(0, -18), 12.0)


func _tick_blade_stop() -> void:
	if _blade_frames <= 0:
		return
	_blade_frames -= 1
	if _blade_frames == 0 or ended != &"":
		_blade_frames = 0
		RunState.clear_time_factor(BLADE_STOP)


func _tick_hurt_stop() -> void:
	if _hurt_frames <= 0:
		return
	_hurt_frames -= 1
	if _hurt_frames == 0 or ended != &"":
		_hurt_frames = 0
		RunState.clear_time_factor(HURT_STOP)


## M145: the hurt hit-stop for `frames` drawn frames (a hit, a shield's break, BACKUP SAVE's
## reboot); the longer one wins. Never under reduce_flashing, never once the run ended.
func hurt_stop(frames: int) -> void:
	if SaveGame.reduce_flashing() or frames <= 0 or ended != &"":
		return
	_hurt_frames = maxi(_hurt_frames, frames)
	RunState.set_time_factor(HURT_STOP, Tuning.card_hurt_stop)


## M145 (owner 2026-12-16, mockup v50): a kill's hit-stop: a heavy single hit's kill (the OVERFLOW
## RAIL, a LAUNCHER's or RAM LAUNCHER's blast, the revolver's dead-eye), an elite's or a champion's,
## a boss's. The longer one wins, so a blast that kills five stops once. Never on the fast guns,
## never under reduce_flashing, never once the run ended.
func kill_stop(frames: int) -> void:
	if SaveGame.reduce_flashing() or frames <= 0 or ended != &"":
		return
	kill_stops += 1
	kill_stop_frames = frames
	_kill_frames = maxi(_kill_frames, frames)
	RunState.set_time_factor(KILL_STOP, Tuning.card_hurt_stop)


func _tick_kill_stop() -> void:
	if _kill_frames <= 0:
		return
	_kill_frames -= 1
	if _kill_frames == 0 or ended != &"":
		_kill_frames = 0
		RunState.clear_time_factor(KILL_STOP)


## M145: the blast of a heavy gun (a LAUNCHER, a RAM LAUNCHER) killed: its hit-stop.
const HEAVY_BLASTS: Array[StringName] = [&"weapon:launcher", &"weapon:ram_launcher"]


func heavy_blast_kill(info: RefCounted) -> bool:
	return info is DamageInfo and (info as DamageInfo).faction == &"player" and (info as DamageInfo).kind == &"blast" \
			and (info as DamageInfo).source_patch in HEAVY_BLASTS


## M145: a heavy single shot (the OVERFLOW RAIL, the revolver's dead-eye) that killed `target`.
func heavy_shot_kill(projectile: Node, target: Node) -> bool:
	if projectile == null or StringName(projectile.get(&"faction")) != &"player":
		return false
	if StringName(projectile.get(&"weapon_id")) != &"overflow_rail" and not projectile.has_meta(&"card_deadeye"):
		return false
	var h: Health = Component.find(target, Health) as Health if is_instance_valid(target) else null
	return h != null and h.dead


## M145 SYSTEM INSTABILITY: the unit's hearts are at Tuning.card_danger_frac of its max or less (at
## least its last heart). Not once the run ended.
func in_danger() -> bool:
	if not is_instance_valid(player) or ended != &"":
		return false
	var h := Component.find(player, Health) as Health
	if h == null:
		return false
	var hp := h.hp()
	return hp > 0.001 and hp <= maxf(1.0, h.max_hp() * Tuning.card_danger_frac) + 0.001


## M145: the edge split on or off (the BIOS beep once, as it comes on), the unit's spot for the
## reboot, the floppy pip while BACKUP SAVE waits.
func _tick_instability() -> void:
	if instability == null:
		return
	if is_instance_valid(player):
		instability.unit_at = Vector2(room_at) + (player.global_position / WORLD_PX).round()
	instability.no_net = backup_spent
	if instability.set_danger(in_danger(), Time.get_ticks_msec()):
		danger_beeps += 1
		sound.play(&"bios_beep")
	hud.backup = backup_left


func _unhandled_input(event: InputEvent) -> void:
	# M127: a legendary's showcase takes everything while it plays (Enter / Space / Esc / a click
	# skip to its dock); not while the pause menu or a panel is over it.
	if legend_show != null and legend_show.on and not RunState.is_paused_except(LegendShow.PAUSE):
		if legend_show.handle(event):
			get_viewport().set_input_as_handled()
		return
	# M117.4: the LINKS chart takes everything while it is up (Esc closes it, not the pause menu).
	if is_instance_valid(links_chart):
		var lat := Vector2.INF
		if event is InputEventMouse:
			lat = (((event as InputEventMouse).position - _ui.position) / k - links_chart.position) / links_chart.scale.x
		if links_chart.handle(event, lat):
			get_viewport().set_input_as_handled()
		return
	# M118: the Patch Notes board, the same way (over the hub).
	if is_instance_valid(patch_board):
		var bat := Vector2.INF
		if event is InputEventMouse:
			bat = (((event as InputEventMouse).position - _ui.position) / k - patch_board.position) / patch_board.scale.x
		if patch_board.handle(event, bat):
			get_viewport().set_input_as_handled()
		return
	# M126: the UPGRADES workshop, the same way (over the hub).
	if is_instance_valid(workshop):
		var wat := Vector2.INF
		if event is InputEventMouse:
			wat = (((event as InputEventMouse).position - _ui.position) / k - workshop.position) / workshop.scale.x
		if workshop.handle(event, wat):
			get_viewport().set_input_as_handled()
		return
	# M117.6: the Shop's dialogue (ShopPanel) takes everything while it is up, the same way.
	var shop_mod := card.module("shop") if card != null else null
	var shop_panel := (shop_mod.get(&"panel") if shop_mod != null else null) as ShopPanel
	if is_instance_valid(shop_panel) and not shop_panel.done:
		var sat := Vector2.INF
		if event is InputEventMouse:
			sat = ((event as InputEventMouse).position - _ui.position) / k - shop_panel.position
		if shop_panel.handle(event, sat):
			get_viewport().set_input_as_handled()
		return
	# M120.3: the training ground's cable dialogue (TrainingPanel), the same way.
	if training != null and training.panel_open():
		var tat := Vector2.INF
		if event is InputEventMouse:
			tat = ((event as InputEventMouse).position - _ui.position) / k - training.panel.position
		if training.panel.handle(event, tat):
			get_viewport().set_input_as_handled()
		return
	# M87: the feedback panel types (M, - and = are letters there) and the controls card waits for a key.
	for overlay: Variant in [feedback, controls, settings, setmenu, whats_new]:
		if is_instance_valid(overlay):
			var at := Vector2.INF
			if event is InputEventMouse:
				at = ((event as InputEventMouse).position - _ui.position) / k - overlay.position
			if overlay.call(&"handle", event, at):
				get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		var pressed := event as InputEventKey
		if (pressed.keycode == KEY_F11 or (pressed.keycode == KEY_ENTER and pressed.alt_pressed)) and not Mobile.is_mobile():
			toggle_fullscreen()
			return
		# M72: - / = turn the master volume, M mutes. M114: the MASTER VOLUME setting, kept in the save.
		var step := -1 if pressed.unicode == 45 else (1 if pressed.unicode in [43, 61] else 0)
		if step != 0 or pressed.keycode == KEY_M:
			var vol := AudioBuses.volume(&"Master")
			if pressed.keycode == KEY_M:
				_unmuted = vol if vol > 0.0 else _unmuted
				vol = _unmuted if vol <= 0.0 else 0.0
			else:
				vol = clampf(snappedf(vol + 0.1 * step, 0.1), 0.0, 1.0)
			Settings.set_value("vol_master", vol)
			CardProfile.store("vol_master", vol)
			perch.say("VOLUME %d%%" % roundi(vol * 100.0) if vol > 0.0 else "MUTED.")
			return
	if is_instance_valid(pick):
		var at := Vector2.INF
		if event is InputEventMouse:
			at = ((event as InputEventMouse).position - _ui.position) / k - pick.position
		if pick.handle(event, at):
			get_viewport().set_input_as_handled()
		return   # M84: the run waits for the difficulty
	if is_instance_valid(hub):
		var hat := Vector2.INF
		if event is InputEventMouse:
			hat = ((event as InputEventMouse).position - _ui.position) / k - hub.position
		if hub.handle(event, hat):
			get_viewport().set_input_as_handled()
		return   # M123: the run waits under the hub
	if is_instance_valid(title):
		var at := Vector2.INF
		if event is InputEventMouse:
			at = ((event as InputEventMouse).position - _ui.position) / k - title.position
		if title.handle(event, at):
			get_viewport().set_input_as_handled()
		return   # M86: the run waits under the start screen
	if is_instance_valid(menu):
		var at := Vector2.INF
		if event is InputEventMouse:
			at = ((event as InputEventMouse).position - _ui.position) / k - menu.position
		if event is InputEventJoypadButton and event.is_action_pressed(&"pause"):
			close_menu()   # the pad's Start goes on too
		elif menu.handle(event, at):
			get_viewport().set_input_as_handled()
		return   # M114: the run waits under the pause menu
	if is_instance_valid(route):
		if route.handle(event):
			get_viewport().set_input_as_handled()
		return
	# M137: HOTFIX's patch notes card takes everything but Esc (the pause menu opens over it).
	if hotfix != null and hotfix.is_open():
		var hat := Vector2.INF
		if event is InputEventMouse:
			hat = ((event as InputEventMouse).position - _ui.position) / k - hotfix.view.position
		if hotfix.view.handle(event, hat):
			get_viewport().set_input_as_handled()
			return
		if not event.is_action_pressed(&"pause"):
			return
	if panels.mode != &"":
		_panel_input(event)
		return
	# M117.4: Tab, or a click on the LINKS button (Polish 2026-12-16; the passives bar before), opens the LINKS chart.
	if links_wanted(event):
		open_links()
		get_viewport().set_input_as_handled()
		return
	# M128: STRATEGY MODE: your turn's clicks, keys 1 2 3, Space and the wheel (M132.4: and the SQUAD
	# phase's, Tab its NEXT).
	if strategy != null and strategy.holding() and ended == &"":
		var sui := Vector2.INF
		var sw := Vector2.INF
		if event is InputEventMouse:
			sui = ((event as InputEventMouse).position - _ui.position) / k
			sw = screen_to_world((event as InputEventMouse).position)
		if strategy.handle(event, sui, sw):
			get_viewport().set_input_as_handled()
			return
	# M138: QUANTIZE: a snapped room's move keys step on the beat (the dash key does nothing).
	if quantize != null and quantize.snapped and ended == &"" and quantize.handle(event):
		get_viewport().set_input_as_handled()
		return
	# M128.2: T turns STRATEGY MODE off and on (real time, the enemy's turn; your turn: handle()).
	if strategy != null and ended == &"" and event is InputEventKey and event.pressed and not event.echo \
			and ((event as InputEventKey).physical_keycode == CardStrategy.TOGGLE_KEY or ((event as InputEventKey).physical_keycode == KEY_NONE \
			and (event as InputEventKey).keycode == CardStrategy.TOGGLE_KEY)) and strategy.on_card() and not get_tree().paused:
		strategy.toggle()
		get_viewport().set_input_as_handled()
		return
	# M78a: the drag-swap sees the mouse first (a press on a bay also starts the armory's and the
	# Shop's chip drag; a drop on another bay is the swap's, anywhere else theirs).
	if ended == &"" and card != null and _rearrange_input(event):
		get_viewport().set_input_as_handled()
		return
	if terminal.is_open and ended == &"" and _terminal_input(event):
		return
	# M75: the Shop module's SELL kiosk takes a chip dragged from the tower.
	var shop := card.module("shop") if card != null else null
	if shop != null and event is InputEventMouse and ended == &"" and not get_tree().paused:
		var ui := ui_point((event as InputEventMouse).position)
		if bool(shop.call(&"mouse", event, ui, ui - Vector2(room_at))):
			get_viewport().set_input_as_handled()
			return
	# M77: a click on the FUSE prompt fuses the two guns (as G does).
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT \
			and ended == &"" and not get_tree().paused and tower.fuse_ready:
		var at := ui_point((event as InputEventMouseButton).position) - tower.position + tower.base
		if tower.fuse_rect().has_point(at):
			var fusion := card.module("fusion")
			if fusion != null:
				fusion.call(&"try_fuse")
				get_viewport().set_input_as_handled()
				return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F1 \
			and ended == &"" and not get_tree().paused and dev_keys():
		_show_offer(offers.debug_next(card))   # the dev aid: the next module, now
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F2 \
			and ended == &"" and not get_tree().paused and dev_keys():
		debug_upgrade()   # M75b: the dev aid's twin: a slotted module one state up, now
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F3 			and ended == &"" and not get_tree().paused and dev_keys():
		debug_armory()   # straight to the armory: the stage's boss counts as beaten
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F4 			and ended == &"" and not get_tree().paused and dev_keys():
		debug_bits()   # bits to spend
		return
	if ended != &"" and is_instance_valid(end_card):
		# M144: the report window takes everything (it skips, picks and takes RUN AGAIN / HUB).
		var eat := Vector2.INF
		if event is InputEventMouse:
			eat = ((event as InputEventMouse).position - _ui.position) / k - end_card.position
		if end_card.handle(event, eat):
			get_viewport().set_input_as_handled()
		return
	if ended != &"":
		# M88 (owner 2026-12-06): SPACE goes back to the start screen; Enter or R runs again.
		if event.is_action_pressed(&"jump"):
			to_hub()   # M123: the hub, not the desk
		elif event.is_action_pressed(&"reload") \
				or (event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ENTER):
			restart()
		return
	if event.is_action_pressed(&"pause"):
		open_menu()   # M114: the pause menu (RESUME, SETTINGS, CONTROLS, QUIT TO TITLE)


# --- M114: the pause menu and the SETTINGS board -----------------------------------------------

## The menu on top (the highest z of those up), null none.
func top_menu() -> Node2D:
	var top: Node2D = null
	for n: Variant in [title, hub, menu, pick, feedback, setmenu, settings, controls, whats_new]:
		if is_instance_valid(n) and (top == null or (n as Node2D).z_index > top.z_index):
			top = n
	return top


## M114.1: the dim follows the menu on top.
func _tick_dim() -> void:
	if _dim == null:
		return
	var top := top_menu()
	if top == hub and is_instance_valid(title):
		top = title   # M123: the hub sits on the title's screen; nothing dims between them
	if _dim.visible != (top != null):
		_dim.visible = top != null
		_dim.queue_redraw()
	if top != null and _dim.z_index != top.z_index - 1:
		_dim.z_index = top.z_index - 1


## The pause menu over the room (the start screen's plate); the run waits under it.
func open_menu() -> void:
	if is_instance_valid(menu) or ended != &"":
		return
	menu = CardTitle.pause_menu()
	menu.name = "PauseMenu"
	menu.position = (Vector2(room_at) + (Vector2(StageRoom.art_size()) - Vector2(menu.plate_w(), menu.plate_h())) / 2.0).round()
	menu.z_index = 48
	menu.chosen.connect(_on_menu)
	_ui.add_child(menu)
	Sound.ui(&"pause_in")   # M140 (mockup v48, set B): the drive spinning down
	RunState.set_pause(MENU_PAUSE, true)


func close_menu() -> void:
	if is_instance_valid(menu):
		menu.queue_free()
	menu = null
	RunState.set_pause(MENU_PAUSE, false)


func _on_menu(id: String) -> void:
	match id:
		CardTitle.RESUME:
			close_menu()
		CardTitle.LINKS:   # a phone's pause menu
			close_menu()
			if card != null and ended == &"" and buff_bar != null:
				open_links()
		CardTitle.SETTINGS:
			open_settings()
		CardTitle.CONTROLS:
			open_controls()
		CardTitle.TO_TITLE:
			close_menu()
			if tutorial == null and training == null and stage != null:
				CardProfile.mark_first_run_done()   # M146: a quit after the corridor is an ending too (not inside it)
			to_hub()   # M123 (owner 2026-12-11): quit goes to the hub


## The SETTINGS board over the room (from the start screen or the pause menu, which wait under it).
func open_settings() -> void:
	if is_instance_valid(settings):
		return
	settings = SettingsBoard.new()
	settings.name = "Settings"
	settings.position = menu_at(Vector2(SettingsBoard.W, SettingsBoard.H + 9))
	settings.z_index = 54
	settings.changed.connect(_on_setting)
	settings.closed.connect(close_settings)
	_ui.add_child(settings)
	if mobile != null:
		# A phone: the board on the middle of the whole screen (the frame back at its fit scale).
		mobile.follow()
		var mid := (Vector2(Mobile.view(get_tree().root)) / 2.0 - frame_rect().position) / k
		settings.position = (mid - Vector2(SettingsBoard.W, SettingsBoard.H + 9) / 2.0).round()
	Sound.ui(&"ui_open")   # M140
	RunState.set_pause(SETTINGS_PAUSE, true)


## M141: the title's (and the hub's) SETTINGS menu, over the screen; the board or the card it opens
## sits over it, and closing that comes back to it.
func open_setmenu() -> void:
	if is_instance_valid(setmenu):
		return
	setmenu = CardTitle.settings_menu()
	setmenu.name = "SettingsMenu"
	setmenu.position = menu_at(Vector2(setmenu.plate_w(), setmenu.plate_h()))
	setmenu.z_index = 52
	setmenu.chosen.connect(_on_setmenu)
	_ui.add_child(setmenu)
	Sound.ui(&"ui_open")


func close_setmenu() -> void:
	if is_instance_valid(setmenu):
		setmenu.queue_free()
		Sound.ui(&"ui_back")
	setmenu = null


func _on_setmenu(id: String) -> void:
	match id:
		CardTitle.VIDEO:
			open_settings()
		CardTitle.CONTROLS:
			open_controls()
		CardTitle.BACK:
			close_setmenu()


## A setting changed on the board (already live): the window follows WINDOW and WINDOW SCALE.
func _on_setting(key: String) -> void:
	if key == "window_mode" or key == "window_scale":
		apply_window()


## The board closed: what changed goes to the save in one write (CardProfile; nothing in tests).
func close_settings(keys: Array = []) -> void:
	var values := {}
	for key: String in keys:
		values[key] = SettingsBoard.value_of(key)
	CardProfile.store_many(values)
	if is_instance_valid(settings):
		settings.queue_free()
	settings = null
	RunState.set_pause(SETTINGS_PAUSE, false)


# --- M84: the difficulty before a run ----------------------------------------------------------

## The difficulty choice over the room (a real boot; the run waits under it), on the last choice.
func open_difficulty() -> void:
	if is_instance_valid(pick):
		return
	pick = DifficultyPick.new()
	pick.name = "DifficultyPick"
	pick.level = RunState.difficulty
	pick.position = menu_at(Vector2(DifficultyPick.W, DifficultyPick.H))
	pick.z_index = 50
	pick.chosen.connect(_on_pick)
	_ui.add_child(pick)
	RunState.set_pause(PICK_PAUSE, true)


## The choice is made: kept (the save's settings, RunState for the next run), folded into the rules,
## and the run goes. M86: opened from the start screen, it goes back to it.
func _on_pick(level: int) -> void:
	Difficulty.remember(level)
	RunState.recompute()
	if is_instance_valid(pick):
		pick.queue_free()
	pick = null
	RunState.set_pause(PICK_PAUSE, false)
	perch.say("NORMAL. MORE BUGS, QUICKER ONES." if level == Difficulty.NORMAL else "EASY. THE GAME AS IT IS.")
	if is_instance_valid(title):
		title.set_level(level)


# --- M86: the start screen and the tutorial ----------------------------------------------------

## True for a tool or a test run (-s): no start screen, no profile, the difficulty from the statics.
static func tool_run() -> bool:
	for a: String in OS.get_cmdline_args():
		if a == "-s" or a == "--script":
			return true
	return false


## M86: the start screen is due at this boot: a real boot (not a tool), the first of the process,
## with no boot flag or static that jumps somewhere (--autostart, --room=, --stage=, --difficulty=,
## --tutorial, a test's next_room / next_stage_no / next_difficulty / next_tutorial).
static func wants_title(args: PackedStringArray, real: bool) -> bool:
	if not real or title_shown or next_difficulty >= 0 or next_room != "" or next_stage_no != 0 or next_tutorial:
		return false
	for a: String in args:
		if a == "--autostart" or a == "--tutorial" or a.begins_with("--room=") or a.begins_with("--stage=") 				or a.begins_with("--difficulty="):
			return false
	return true


## The start screen over the run's first room; the run waits under it. Prints the boot banner
## (check.ps1's boot step looks for it).
func open_title() -> void:
	if is_instance_valid(title):
		return
	title_shown = true
	print("[boot] Patch Notes %s, start screen, %s, difficulty %s, tutorial %s, dev keys %s, run log %s" % [BUILD,
			"real save" if CardProfile.on() else "inert save", Difficulty.name_of(RunState.difficulty),
			"due" if CardProfile.tutorial_due() else "done", "on" if dev_keys() else "off",
			"on" if CardRunLog.on() else "off"])   # M87: what a friends build has on
	# M122 (mockup v31): the computer on a desk fills the frame; the run waits under it, unseen.
	title = CardTitle.desk_screen(art, "BUILD " + BUILD)
	title.name = "Title"
	title.level = RunState.difficulty
	# M139.1 (owner 2026-12-15: "a fresh save should only have play"): until its first steps are done
	# (the intro; M146: the corridor and a first run) the start screen shows PLAY alone.
	if CardProfile.on() and (CardProfile.intro_due() or CardProfile.hub_locked()):
		title.ids = [CardTitle.PLAY] as Array[String]
	title.position = Vector2.ZERO
	title.z_index = 48
	title.chosen.connect(_on_title)
	title.pushing.connect(open_hub.bind(true))   # M123: the hub on the screen as the camera goes in
	_ui.add_child(title)
	RunState.set_pause(TITLE_PAUSE, true)
	# M118 (0.19.2): a returning player on a new build reads WHAT'S NEW once; the build is remembered.
	var due := CardProfile.returning(BUILD)
	CardProfile.mark_build(BUILD)
	if due:
		CardRunLog.whats_new = "auto"   # M119
		open_whats_new()


func close_title() -> void:
	if is_instance_valid(title):
		title.queue_free()
	title = null
	RunState.set_pause(TITLE_PAUSE, false)


## A menu of `size` art px: centred on the room, or on the whole frame over the start screen (M122:
## the computer on a desk fills the frame).
func menu_at(size: Vector2) -> Vector2:
	if is_instance_valid(title):
		return ((Vector2(art) - size) / 2.0).round()
	return (Vector2(room_at) + (Vector2(StageRoom.art_size()) - size) / 2.0).round()


# --- M123: the hub, SYSOP's desktop ---------------------------------------------------------------

## The hub. `glass`: on the title's screen, following its camera in (PLAY's push; it lands when the
## push ends); otherwise straight over the zoomed-in title, faded in.
func open_hub(glass := false, instant := false) -> void:
	if is_instance_valid(hub):
		return
	hub = CardHub.new()
	hub.name = "Hub"
	hub.frame = art
	hub.version = "BUILD " + BUILD
	hub.tutorial_due = CardProfile.tutorial_due()
	hub.combos = combo_counts()
	hub.bytes = CardProfile.bytes   # M126
	hub.workshop_due = not CardProfile.workshop_seen   # M146: UPGRADES' NEW tag until a first visit
	hub.run_due = CardProfile.hub_locked()   # M146: UPGRADES, CODEX, RUN 1-7, DEBUG wait for a first run
	hub.sel = hub.first_sel()
	hub.calm = SaveGame.reduce_flashing()
	hub.intro_due = CardProfile.intro_due()   # M139: a fresh save sees SYSOP infect its desktop first
	if not hub.intro_due:
		hub.coach_line = CardCoach.hub_line(CardProfile.bytes, CardHub.unlock_coming(hub.run_due))   # M146.1: UPGRADES after the first run (not over M146's unlock line)
	hub.auto_codex = reveal_due and not hub.run_due and not hub.intro_due and hub.combos.z > 0   # M151
	if not hub.auto_codex:
		reveal_due = false
	hub.z_index = 49
	hub.chosen.connect(_on_hub)
	hub.intro_over.connect(_on_intro_over)
	hub.modulate.a = 0.0
	if glass and is_instance_valid(title) and title.scene != null:
		hub.follow = title.scene
		hub.live = false
		_ui.add_child(hub)
		return
	_ui.add_child(hub)
	if instant:
		hub.modulate.a = 1.0
		return
	var tw := hub.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(hub, "modulate:a", 1.0, 0.12 if SaveGame.reduce_flashing() else 0.3)


## M139: the intro ended or was skipped: remembered in the save, and the title's own desktop shows
## the infected hub from now on.
func _on_intro_over() -> void:
	CardProfile.mark_intro_seen()
	if is_instance_valid(title) and title.scene != null and title.scene.desktop != null:
		title.scene.desktop.drop_intro()


func close_hub() -> void:
	if is_instance_valid(hub):
		hub.queue_free()
	hub = null


## A hub choice: RUN or RUN 1-4 (M146: a save's first run opens with the tutorial corridor), DEBUG ROOM (the training
## ground), TUTORIAL, SETTINGS, SHUT DOWN.
func _on_hub(id: String) -> void:
	match id:
		CardHub.RUN, CardHub.RUN_QUICK:
			next_quick = id == CardHub.RUN_QUICK   # M120.1: the drive's length, kept by the tutorial and restarts
			quick = next_quick
			tutorial_to_hub = false   # M146: a first run's corridor hands over to BOOT SECTOR
			if CardProfile.tutorial_due():
				close_hub()
				play_tutorial()
			else:
				_deploy()
		CardHub.DEBUG:
			close_hub()
			play_training()
		CardHub.TUTORIAL:
			close_hub()
			tutorial_to_hub = true   # M117: its way out comes back here
			play_tutorial()
		CardHub.SETTINGS:
			open_setmenu()   # M141: as the title's
		CardHub.PATCH_NOTES:
			open_patch_board()
		CardHub.UPGRADES:
			open_workshop()
		CardHub.QUIT:
			if is_instance_valid(title) and is_instance_valid(hub) and title.scene != null:
				title.unzoom()   # back out of the screen to the desk; the hub rides the glass out
				hub.lift(title.scene)
				hub = null
			else:
				close_hub()
				if is_instance_valid(title):
					title.unzoom()


## The unit is deployed: the title goes at once, the hub (its bars closed) fades off the run.
func _deploy() -> void:
	var h := hub
	hub = null
	close_title()
	apply_upgrades()   # M126: the run under the title starts now
	if not is_instance_valid(h):
		return
	var tw := h.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(h, "modulate:a", 0.0, 0.15 if SaveGame.reduce_flashing() else 0.35)
	tw.tween_callback(h.queue_free)


## A start screen button: PLAY (the tutorial first on a brand-new save), TUTORIAL, DIFFICULTY (the
## pick; "flip": left / right on it), QUIT.
func _on_title(id: String) -> void:
	match id:
		CardTitle.PLAY:
			if is_instance_valid(hub):
				hub.land()   # M123: the push is in: the screen is the hub
			else:
				open_hub()
		CardTitle.TUTORIAL:
			play_tutorial()
		CardTitle.DIFFICULTY:
			open_difficulty()
			if is_instance_valid(pick):
				pick.foot = DifficultyPick.FOOT_KEEP
		"flip":
			var level := Difficulty.NORMAL if RunState.difficulty == Difficulty.EASY else Difficulty.EASY
			Difficulty.remember(level)
			RunState.recompute()
			title.set_level(level)
		CardTitle.CONTROLS:
			open_controls()
		CardTitle.SETTINGS:
			open_setmenu()   # M141: VIDEO & SOUND, CONTROLS, BACK
		CardTitle.FEEDBACK:
			open_feedback()
		CardTitle.LOG:
			CardRunLog.open_folder()
			perch.say("THE LOG FOLDER. SEND CARD_RUNS.JSONL!", KitArt.BLOB_HAPPY)
		CardTitle.QUIT:
			RunState.clear_pauses()
			get_tree().quit()
		CardTitle.WHATS_NEW:
			if CardRunLog.whats_new == "":
				CardRunLog.whats_new = "opened"   # M119
			open_whats_new()   # M118: a click on the build number


## M86: this scene again (the next run). A copy that is not the current scene (a test's) only
## counts it: the statics say what the next boot would be.
## M87.1: the reload waits for the end of the frame. Its callers run inside an input handler (a
## start screen click, Enter on the end screen), and reload_current_scene pulls this scene out of the
## tree at once: the handler's next line (get_viewport().set_input_as_handled()) then hit null, a
## script error in the editor and a hard crash in the release exe (the friends build).
var restarts := 0
func _reload() -> void:
	restarts += 1
	if get_tree().current_scene == self:
		_reload_now.call_deferred()


func _reload_now() -> void:
	if is_inside_tree() and get_tree().current_scene == self:
		get_tree().reload_current_scene()


## M120.2: the hub's DEBUG ROOM: this scene again, on the training ground (CardTraining).
func play_training() -> void:
	close_title()
	_logged = true
	next_training = true
	RunState.clear_pauses()
	_reload()


## The tutorial's run: this scene again, on the tutorial's map.
func play_tutorial() -> void:
	close_title()
	_logged = true   # M87: no "quit" line for a run that never started
	next_tutorial = true
	RunState.clear_pauses()
	_reload()


## The tutorial ended (its way out) or was skipped. From the hub's TUTORIAL folder: back on the hub
## (a reload). M146: on a first run, BOOT SECTOR is swapped in place (_corridor_to_run): no reload.
func _on_tutorial_done(skipped: bool) -> void:
	next_tutorial = false
	CardRunLog.tutorial_result = "skipped" if skipped else "done"   # M87: the log line
	_log_tutorial(CardRunLog.tutorial_result)   # M119 (before `current` moves: the corridor's rooms)
	RunState.clear_pauses()
	if tutorial_to_hub:
		tutorial_to_hub = false
		to_hub()   # M117: opened from the hub: back on it
		return
	_corridor_to_run()


## M146 (PLAN 0.21.1): the corridor's way out is BOOT SECTOR's start room, entered from its west
## door behind a door's wipe (no loading screen). The corridor's node goes (every `tutorial`
## branch acts as the run's from here); the gun, the card (Parry), the bits wallet carry over; the
## hearts are full again; the five streams go back to where _build left them, so BOOT SECTOR plays
## as a corridor-less run of this seed; the run's clock, rooms and counts start here.
func _corridor_to_run() -> void:
	var t := tutorial
	var paid := t != null and t.paid
	var tab_line := InputSetup.expand_caps(CardTutorial.touch(CardTutorial.L_TAB))
	var tab_said := t != null and t.said.has(tab_line)   # Polish (owner 2026-12-16): said after the boss
	tutorial = null
	if is_instance_valid(t):
		t.queue_free()   # its marks, banner and guide go with it (CardTutorial._exit_tree)
	RunState.rules.hp_floor = 0   # the corridor's rooms only
	perch.visible = true
	if _streams_at.size() == 5:
		RunState.director_rng.state = _streams_at[0]
		RunState.gameplay_rng.state = _streams_at[1]
		RunState.loot_rng.state = _streams_at[2]
		RunState.pick_rng.state = _streams_at[3]
		RunState.pack_rng.state = _streams_at[4]
	_streams_at = []
	play_msec = 0
	_stage_from_msec = 0
	rooms_entered = 0
	rooms_cleared = 0
	kills = 0
	tally = {}
	last_hit = ""
	carriers = 0
	upgrades = 0
	upgrade_log = []
	snaps = 0
	swaps = 0
	bits_found = 0
	RunState.kills = 0
	RunState.kills_by_source.clear()
	room_hits = 0
	_last_hits = 0
	_last_secs = 0.0
	if paid:
		bytes_run += CardUpgrades.BYTES_TUTORIAL   # the end card shows them with the run's
	var h := Component.find(player, Health) as Health if is_instance_valid(player) else null
	if h != null:
		h.heal(h.max_hp())   # INSTALLER's hits stopped at one heart: the run starts whole
	_swap_in(StageGen.generate(RunState.director_rng, -1, stage_no), "w", true)   # M147: the corridor was the west wing
	_wipe(Tuning.card_door_swap)   # after the swap: the wipe wears BOOT SECTOR's look
	if corridor_wing:
		hud.pop_key()   # M147: the west key, held: the slot reads 1/2
	apply_upgrades()   # the 5th bay, BACKUP SAVE, the kit and the locker on BOOT SECTOR's start room
	var line := "" if tab_said else tab_line
	if stage.keys_needed > 0:
		# M147: the corridor was the west wing (its key is held): the east epic holds the other one.
		line += " ONE EPIC BUG HOLDS THE LAST KEY." if corridor_wing else " TWO EPIC BUGS HOLD THE ARMORY KEYS."
	line = line.strip_edges()
	if line != "":
		perch.say(line, KitArt.BLOB_HAPPY)
		if coach != null:
			coach.hint(line)   # Polish (owner 2026-12-16): on the room too, not only on the console


## M146: the five streams' states, in _streams_at's order.
static func _stream_states() -> Array[int]:
	return [RunState.director_rng.state, RunState.gameplay_rng.state, RunState.loot_rng.state,
			RunState.pick_rng.state, RunState.pack_rng.state]


# --- M76: the Path module's route screen ------------------------------------------------------

## The player walks out through `side` into room `to`, a room the Path module deals: the game
## waits (a choice, like the swap panel) under the route screen until a card is taken.
func open_route(to: int, side: String) -> void:
	var path := card.module("path")
	if path == null or is_instance_valid(route):
		return
	_route_to = to
	_route_side = side
	path.call(&"draw_hand", to)
	RunState.set_pause(&"card_path", true)
	route = RouteView.new()
	route.name = "Route"
	route.game = self
	route.path = path
	route.size = StageRoom.art_size()
	route.position = Vector2(room_at)
	route.chosen.connect(route_go)
	_ui.add_child(route)
	path.call(&"route_opened", to)


## Card `i` of the hand is taken: that room becomes it, the screen goes and the player walks in.
## A card whose room is still baking in the background (an ELITE or RESTORE taken at once) waits
## a few frames on the screen for it (RouteView.pending; at most RouteView.WAIT_FRAMES) rather
## than baking it inside one frame.
func route_go(i: int, now := false) -> void:
	if not is_instance_valid(route) or route.closing():
		return
	var path := card.module("path")
	var hand: Array = path.get(&"hand") if path != null else []
	if not now and path != null and i >= 0 and i < hand.size() and not bool(path.call(&"room_ready", _route_to, hand[i])):
		route.pending = i
		return
	route.close()   # it fades over the door's veil (a cut stalled the next frame ~40 ms)
	route = null
	RunState.set_pause(&"card_path", false)
	_route_frame = Engine.get_physics_frames()
	if path != null and i >= 0 and i < hand.size():
		path.call(&"deal", _route_to, hand[i])
	_wipe(Tuning.card_door_swap)
	enter_room(_route_to, Stage.OPPOSITE[_route_side])


# --- the Game Card ---------------------------------------------------------------------------

func loadout() -> Loadout:
	return Component.find(player, Loadout) as Loadout


## Polish (owner 2026-12-15: "during STRATEGY and QUANTIZE you should be able to break crates, equip a
## weapon, etc."): the held world (STRATEGY MODE's turn, QUANTIZE's snap) returned before the tick's
## `interact` poll, so E took nothing. On your turn (STRATEGY) or any time in a snapped room (QUANTIZE:
## not a beat action) E does what it does in real time, at the real reach, free (no action spent); a
## panel it opens pauses over the mode as in play. The caches' E cap is kept fresh (their module's tick
## is held). Runs only while one of the two holds the world (no real-time run reaches it).
func _held_interact() -> void:
	if stage == null or ended != &"":
		return
	var held := (strategy != null and strategy.your_turn() and not RunState.is_paused_except(CardStrategy.PAUSE)) \
			or (quantize != null and quantize.snapped and not RunState.is_paused_except(CardQuantize.PAUSE))
	if not held:
		return
	for id: String in ["locked_room", "path"]:
		var m := card.module(id)
		var cache := m.get(&"_cache") as CardCache if m != null else null
		if is_instance_valid(cache):
			cache.near = bool(m.call(&"cache_near"))
	if Input.is_action_just_pressed(&"interact"):
		press(&"interact")


## An action reached the run: the slotted modules hear it; `interact` takes the offer.
func press(action: StringName) -> void:
	card.each(&"on_action", [action])
	if action == &"reload" and not endless:
		# After this tick: the player's own reload press (Time-reload's timing) must not see it.
		reload_now.call_deferred()
	if action == &"interact":
		if terminal.rewire:
			terminal.interact()   # the serpent's overlay: E leaves it
		elif offer_near():
			take_offer()
		elif drop_near() >= 0:
			take_drop(drop_near())
		elif floor_guns != null and floor_guns.near() >= 0:
			floor_guns.take(floor_guns.near())   # M77: an elite's or a boss's gun
		elif station_near():
			use_station()
		elif training != null and training.near_cable():
			training.open_panel()   # M120.3: the training ground's cable
		elif terminal.is_open:
			terminal.interact()   # M74b: what the player stands at in the armory


## M71b.1: every weapon of the card run has a magazine and reloads (a weapon with its own keeps
## it). Called every tick: a pack can deal a new weapon at any time.
## M89: what the snapped boosts put on the guns and the player (every tick, after the layout).
var _kill_bits_frac := 0.0


func apply_boosts() -> void:
	var dmg := card.boost("damage")
	var forged := card.boost("forged_damage")
	var rate := card.boost("fire_rate") + crown_rush() + overdrive()
	for w in loadout().slots:
		if w == null:
			continue
		var d := 1.0 + dmg + (forged if not w.card_evo.is_empty() or not w.card_cycle.is_empty() else 0.0)
		var want := {}
		if d != 1.0:
			want[&"damage"] = d
		if rate > 0.0:
			want[&"cooldown"] = 1.0 / (1.0 + rate)
		if w.card_boost != want:
			w.card_boost = want
	if is_instance_valid(player):
		player.set(&"boost_speed", 1.0 + card.boost("move_speed") + crown_rush() + overdrive())


func lend_magazines() -> void:
	for w in loadout().slots:
		if CardGuns.is_blade(w):
			continue   # M108: the Katana's blade has no magazine
		if w.def.magazine <= 0 and w.card_mag <= 0:
			w.card_mag = mag_of(w.def.id)
			w.card_reload_s = Tuning.card_reload_s
			w.mag_left = w.magazine()
			w.card_hold = w.def.id == &"overflow_rail"   # M77: it fires on the trigger's release
		if w.card_mag > 0:
			w.card_reload_s = Tuning.card_reload_s * reload_mult * maxf(0.05, 1.0 - card.boost("reload"))   # M73: a room buff (1.0: none); M89 QUICK MAG


## The rounds the card run gives a weapon with no magazine of its own.
static func mag_of(id: StringName) -> int:
	var own := CardGuns.mag_of(String(id))   # M77: the epics' and the fused guns'
	if own > 0:
		return own
	match id:
		&"shotgun":
			return Tuning.card_mag_shotgun
		&"launcher":
			return Tuning.card_mag_launcher
		&"laser":
			return Tuning.card_mag_laser
	return Tuning.card_mag_default


## R on a magazine that is not full: a plain reload starts. False if nothing started.
func reload_now() -> bool:
	if not is_instance_valid(player) or ended != &"" or endless:
		return false
	var w := loadout().current()
	return w != null and w.start_reload()


## M71b.1: a player's shot hits what is DRAWN. An enemy's body (30 px square, for walls and
## contact) is about half its sprite, so a shot through the head or the flank used to pass. Each
## tick, before the shots move, a shot whose path crosses an enemy's drawn body (a little
## fatter: Tuning.card_shot_grace) lands there, through the shot's own hit code. Walls still stop
## it first. Returns the hits made.
func assist_shots(delta: float) -> int:
	var hits := 0
	var space := world.get_world_2d().direct_space_state
	for p in get_tree().get_nodes_in_group(&"player_projectile"):
		var shot := p as Node2D
		if shot == null or shot.is_queued_for_deletion() or bool(shot.get(&"_dead")) or bool(shot.get(&"_held")) \
				or shot.process_mode == Node.PROCESS_MODE_DISABLED:   # M77d: a shot hanging in Slow motion's stopped time
			continue
		var vel: Vector2 = shot.get(&"velocity")
		var a := shot.global_position
		var b := a + vel * delta
		var best: Node2D = null
		var best_t := 2.0
		var pierced: Array = shot.get(&"_pierced")
		for e in get_tree().get_nodes_in_group(&"enemy"):
			var foe := e as CollisionObject2D
			var kit := e.get_node_or_null(^"Kit") as KitActor
			if kit == null or not EnemyCommon.targetable(foe) or foe.get_rid() in pierced or foe.has_meta(&"card_ally"):
				continue   # M77d: a Swarm ally is not hit
			var mover := Component.find(foe, Mover) as Mover
			if mover != null and mover.is_airborne():
				continue
			var box := kit.body_rect().grow(Tuning.card_shot_grace + float(shot.get_meta(&"card_grace", 0.0)))
			box.position += foe.global_position
			var t := _segment_enters(a, b, box)
			if t >= 0.0 and t < best_t:
				best_t = t
				best = foe
		if best == null:
			continue
		var at := a.lerp(b, best_t)
		if best_t > 0.0:
			var query := PhysicsRayQueryParameters2D.create(a, at, Tuning.LAYER_WORLD)
			if not space.intersect_ray(query).is_empty():
				continue   # a wall first: the shot's own sweep handles it
		shot.global_position = at
		shot.call(&"_hit_entity", best, at, vel.normalized(), (best as CollisionObject2D).get_rid())
		hits += 1
	return hits


## Where along a -> b (0..1) the segment enters `box` (0 if a is inside); -1 if it misses.
static func _segment_enters(a: Vector2, b: Vector2, box: Rect2) -> float:
	var t0 := 0.0
	var t1 := 1.0
	var d := b - a
	for axis in 2:
		var lo := box.position[axis]
		var hi := box.end[axis]
		if absf(d[axis]) < 0.0001:
			if a[axis] < lo or a[axis] > hi:
				return -1.0
			continue
		var u := (lo - a[axis]) / d[axis]
		var v := (hi - a[axis]) / d[axis]
		t0 = maxf(t0, minf(u, v))
		t1 = minf(t1, maxf(u, v))
		if t0 > t1:
			return -1.0
	return t0


func offer_near() -> bool:
	return not offer.is_empty() and String(offer.get("flavour", "")) != "terminal" and is_instance_valid(player) \
			and player.global_position.distance_to(offer_spot) <= Tuning.card_offer_reach


## A floor spot for the offer: near the room's lower left (the ledge's side), off the blocks.
func _offer_tile() -> Vector2i:
	var r := room()
	var want := Vector2i(StageRoom.cols / 3, StageRoom.rows * 2 / 3)
	var best := want
	var best_d := 1 << 20
	for row in range(3, StageRoom.rows - 3):
		for col in range(4, StageRoom.cols - 9):
			var free := true
			for q: Array in r.blocks:
				# Room for the floating chip, the mascot on its right and the line above.
				if col >= int(q[0]) - 3 and col <= int(q[0]) + int(q[2]) + 1 and row >= int(q[1]) - 1 and row <= int(q[1]) + int(q[3]) + 4:
					free = false
					break
			var d := absi(col - want.x) + absi(row - want.y)
			if free and d < best_d:
				best_d = d
				best = Vector2i(col, row)
	return best


## An offer on the floor ({}: none). M74f (owner): the mascot stays parked on its ledge at the
## bottom left; it says the offer's line from there instead of hopping into the room.
func _show_offer(o: Dictionary) -> void:
	offer = o
	if panels != null and panels.mode == &"swap":
		close_swap()
	perch.away = false
	perch.queue_redraw()
	if o.is_empty():
		offer_view.show_offer({})
		return
	if CardOffers.is_upgrade(o):
		# M89.1 (owner 2026-12-06, "same item, same effect"): the mascot's upgrade is the boss's core:
		# it lies in the room and, taken, upgrades a random module (take_core). Choosing which module
		# is the armory's (paid). The chip offer and its drag no longer happen.
		offer = {}
		offer_view.show_offer({})
		mascot_core(String(o.get("line", CardOffers.UPGRADE_LINE)))
		return
	if String(o.get("line", "")) != "":
		perch.say(String(o["line"]))
	var t := _offer_tile()
	offer_spot = StageRoom.tile_center(t.x, t.y)
	offer_view.position = Vector2(room_at) + (offer_spot / WORLD_PX).round()
	offer_view.from = perch.position - offer_view.position
	offer_view.show_offer(o)


## Where the offered chip floats, on the art frame (its top-left): the flight to the bay starts there.
func chip_at() -> Vector2:
	if String(offer.get("flavour", "")) == "drop":
		return Vector2(room_at) + (Vector2(offer["spot"]) / WORLD_PX).round() + Vector2(-KitCard.CHIP.x / 2.0, -KitCard.CHIP.y - 6.0)
	if String(offer.get("flavour", "")) == "terminal":
		return Vector2(room_at + KitTerm.station_at(terminal.size.x)) + Vector2(34, 20)
	return offer_view.position + Vector2(-KitCard.CHIP.x / 2.0, offer_view.chip_top)


## M143: the boss died: its weight (see BOSS_SLOW). The flash only without reduce_flashing (BossFlash);
## the shake through the shake setting (which reduce_flashing caps); the slow-motion either way.
func boss_fall() -> void:
	boss_falls += 1
	_boss_shake_at = Time.get_ticks_msec()
	if boss_flash != null:
		boss_flash.flash()
	if ended == &"":
		_boss_slow_age = 0.0
		RunState.set_time_factor(BOSS_SLOW, BOSS_SLOW_F)


## M143: the boss's slow-motion: BOSS_SLOW_F for BOSS_SLOW_HOLD real seconds, eased back over
## BOSS_SLOW_EASE. Its clock stops with a pause (the tree's); a run end or the terminal clears it.
func _ease_boss_slow(delta: float) -> void:
	if _boss_slow_age < 0.0:
		return
	if not get_tree().paused:
		_boss_slow_age += delta / maxf(Engine.time_scale, 0.01)
	var a := _boss_slow_age - BOSS_SLOW_HOLD
	if a >= BOSS_SLOW_EASE or ended != &"" or terminal.is_open:
		_boss_slow_age = -1.0
		RunState.clear_time_factor(BOSS_SLOW)
	elif a > 0.0:
		RunState.set_time_factor(BOSS_SLOW, lerpf(BOSS_SLOW_F, 1.0, smoothstep(0.0, 1.0, a / BOSS_SLOW_EASE)))


## M143: the boss's death shake: big, damped (quadratic), on a fixed four-way pattern; then the
## glitch-out's small kick. Art px, times the shake setting (which reduce_flashing caps). No RNG.
func boss_shake(now: int) -> Vector2:
	var out := Vector2.ZERO
	var a := now - _boss_shake_at
	if a >= 0 and a < BOSS_SHAKE_MS:
		var u := 1.0 - float(a) / BOSS_SHAKE_MS
		var dirs := [Vector2(1, -0.6), Vector2(-0.8, 0.5), Vector2(0.5, 0.9), Vector2(-0.6, -0.8)]
		out += (dirs[(a / 40) % 4] as Vector2) * BOSS_SHAKE_PX * u * u
	var b := now - _boss_kick_at
	if b >= 0 and b < BOSS_KICK_MS:
		out += Vector2(0, 1) * BOSS_KICK_PX * (1.0 - float(b) / BOSS_KICK_MS) * (1.0 if (b / 35) % 2 == 0 else -1.0)
	return (out * Settings.shake_mult()).round()


## M143: how far below its position a foe's feet are (world px): its kit ground, else half its shape.
func _feet(enemy: Node) -> float:
	if enemy.get(&"kit_ground") != null:
		return float(enemy.get(&"kit_ground")) * 0.8
	return _half_height(enemy) * 0.6


## M74d: the install's slow-down: Tuning.card_install_slow for card_install_slow_s (real
## seconds), then eased back to full speed over card_install_ease_s.
func _ease_install_slow() -> void:
	if _slow_from < 0:
		return
	var a := (Time.get_ticks_msec() - _slow_from) / 1000.0 - Tuning.card_install_slow_s
	if a >= Tuning.card_install_ease_s or ended != &"" or terminal.is_open:
		_slow_from = -1
		RunState.clear_time_factor(INSTALL_SLOW)
	elif a > 0.0:
		RunState.set_time_factor(INSTALL_SLOW, lerpf(Tuning.card_install_slow, 1.0, smoothstep(0.0, 1.0, a / Tuning.card_install_ease_s)))


## M74b: a module went into bay `index` (any way in): its acquiring effect, the install plate by
## the bay and its hint in the room. One at a time: a newer one replaces it.
## M120.3: every gun in the hand is discovered for the training ground's cable (CardProfile): the
## signal names the gun in hand, a picked-up gun may sit in the other slot.
func _on_weapon_found(id: StringName, _rank: int) -> void:
	CardProfile.discover("guns", String(id))
	if is_instance_valid(player) and loadout() != null:
		for w: Weapon in loadout().slots:
			CardProfile.discover("guns", String(w.def.id))


func _on_slotted(index: int, id: String) -> void:
	CardProfile.discover("modules", id)   # M120.3: for the training ground's cable
	if is_instance_valid(install_fx):
		install_fx.queue_free()
	install_fx = InstallFx.new()
	install_fx.name = "InstallFx"
	install_fx.id = id
	install_fx.bay = index
	install_fx.game = self
	var m := card.at(index)
	install_fx.state = m.state if m != null else -1
	_ui.add_child(install_fx)


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_mouse_ui = ui_point((event as InputEventMouse).position)


## M74d: the module unit under the mouse shows its plate beside its bay (whole at once, its
## state, its icon row; no room hint, no slow-down), held while the mouse stays, gone shortly
## after it leaves. None while a chip is dragged or a panel is open.
func update_hover() -> void:
	var bay := tower.bay_at(_mouse_ui) if _mouse_ui != Vector2.INF and is_instance_valid(tower) else -1
	if mobile != null and not (pad != null and pad.rack_on):
		bay = tap_sel   # Mobile Port Phase 2: no hover on a phone: the tapped chip's plate
	var m := card.at(bay) if bay >= 0 else null
	var dragging := terminal.drag_active() or not held.is_empty() or tower.swapping()   # M78a: the drag-swap too
	if mobile != null and not held.is_empty() and not bool(held.get("moved", false)):
		dragging = terminal.drag_active() or tower.swapping()   # a tap's press is no drag yet: the plate stays
	if m == null or dragging or bay == tower.hold_bay or panels.mode != &"" or ended != &"" or (legend_show != null and legend_show.on) \
			or (is_instance_valid(install_fx) and install_fx.bay == bay and not install_fx.done()):
		if is_instance_valid(hover_fx):
			if dragging or (m == null and bay >= 0):
				hover_fx.queue_free()   # dragging, or the chip left: no linger
				hover_fx = null
			else:
				hover_fx.release()
		return
	if is_instance_valid(hover_fx) and hover_fx.bay == bay and hover_fx.id == m.id and hover_fx.state == m.state and hover_fx.held:
		return
	if is_instance_valid(hover_fx):
		hover_fx.queue_free()
	hover_fx = InstallFx.new()
	hover_fx.name = "HoverFx"
	hover_fx.hover = true
	hover_fx.id = m.id
	hover_fx.bay = bay
	hover_fx.state = m.state
	hover_fx.game = self
	_ui.add_child(hover_fx)


## M71b.2: a chip snapped into its bay (Tower.seated): the hit that sells it. A 1 px screen
## kick, the mascot's hop, a ring in the tag's colour under the player (Time-reload: the rounds
## blink instead). Nothing of it under reduce_flashing. M74e (owner: "a lot of small freezes"):
## the three frames of hit-stop are gone; M74d's short slow-down stays, but only for a module the
## run just acquired from an offer (a room's, the boss's), never for a chip taken back from the
## floor or anything else that re-slots one.
func _on_seated(index: int, id: String) -> void:
	if not tower.reinstalling(index):
		installs += 1   # M78a.1: a swap's landing seats too (its kick, hop and ring), but installs nothing
	perch.on_installed()
	call_out_secrets()
	if not tower.reinstalling(index):
		boot_fx.boot(KitStates.ramp(id)[3])   # M92.2: in the module's colour (calm: a thin line only)
	var fresh := _slow_ids.has(id)
	_slow_ids.erase(id)
	if SaveGame.reduce_flashing():
		return
	var now := Time.get_ticks_msec()
	_kick_until = now + 60
	# M74d: a short controlled slow-down while the plate types its title (not in the armory:
	# nothing fights there).
	if fresh and not terminal.is_open:
		_slow_from = now
		RunState.set_time_factor(INSTALL_SLOW, Tuning.card_install_slow)
	var kit := player.get_node_or_null(^"Kit") as KitActor if is_instance_valid(player) else null
	if kit != null:
		kit.flash_ring(CardModules.tag_of(id))
		if id == "time_reload":
			kit.flash_row()


## The offer is taken: into a free bay, or the swap on a full card. False without an offer.
func take_offer() -> bool:
	if offer.is_empty() or panels.mode != &"":
		return false
	if CardOffers.is_upgrade(offer):
		perch.say("DRAG IT ONTO A MODULE.", KitArt.BLOB_THINKING)   # M85: the chip needs a target
		return false
	var id := String(offer["id"])
	if card.has(id):
		_show_offer({})
		return false
	if not _mobile_may_take():
		return false
	if card.full():
		open_swap()
		return true
	_mobile_show_install()
	tower.fly_from = chip_at()
	_slow_ids[id] = true
	card.slot_in(id, -1, int(offer.get("state", 0)))
	tower.fly_from = Vector2.ZERO
	_offer_taken()
	_show_offer({})
	return true


## Mobile (owner 2026-12-19): a chip is taken only when the drawer may come out (never in a locked
## fight): its install is shown there. True on a desktop, always.
func _mobile_may_take() -> bool:
	if mobile == null or mobile.can_open():
		return true
	perch.say("BUGS FIRST. THEN THE CHIP.", KitArt.BLOB_THINKING)
	return false


## Mobile: the drawer slides out as a chip is slotted, so its fly-in, its seat and a combo's snap play
## on the screen (a tap on the tab or the room puts it back).
func _mobile_show_install() -> void:
	if mobile != null:
		mobile.show_install()


## The offer's module is on the card: the boss's reward is taken, the terminal's is paid.
func _offer_taken() -> void:
	match String(offer.get("flavour", "")):
		"boss":
			reward_taken = true


func open_swap() -> void:
	RunState.set_pause(&"card_swap", true)
	tower.swap_on = true
	panels.open_swap(0)
	_on_swap_chosen(-1)
	if mobile != null:
		perch.say("TAP A BAY, TAP IT AGAIN TO SWAP. TAP THE ROOM TO KEEP.", KitArt.BLOB_THINKING)   # Mobile Port Phase 2


## The swap: `index` < 0 the choice only moved; else bay `index` gives up its module.
func _on_swap_chosen(index: int) -> void:
	if offer.is_empty():
		close_swap()
		return
	var id := String(offer["id"])
	if index >= 0:
		_swap_offer(index, chip_at())
		return
	tower.swap_sel = panels.sel
	var out := card.at(panels.sel)
	panels.lose = {"id": out.id, "tag": out.tag, "dash": out.replaces_dash(), "state": out.state} if out != null else {}
	panels.gain = {"id": id, "tag": CardModules.tag_of(id), "dash": CardModules.replaces_dash(id), "state": int(offer.get("state", 0))}
	panels.queue_redraw()
	tower.queue_redraw()


## The offered module takes bay `index` (the swap panel's choice, or M78b the offered chip dropped
## on that bay): a real install, its chip flying from `from` (art px of the frame: the chip's
## top-left); what the bay gave up lands in the room (M71c.2; M74 in its state). True when it took.
func _swap_offer(index: int, from: Vector2) -> bool:
	var id := String(offer["id"])
	var out_id := card.at(index).id if card.at(index) != null else ""
	var flavour := String(offer.get("flavour", ""))
	_mobile_show_install()
	tower.fly_from = from
	if flavour != "drop":
		_slow_ids[id] = true
	var swapped := card.swap(index, id, int(offer.get("state", 0)))
	tower.fly_from = Vector2.ZERO
	if swapped:
		_offer_taken()
		if coach != null:
			coach.done("swap")   # M146.1: the swap is known
		if flavour == "drop":
			_forget_drop(id)
		drop_chip(out_id, index, here(), card.out_state)
	close_swap()
	if flavour != "drop":
		_show_offer({})
	return swapped


## The swap closes with the card as it is (the offer stays in the room).
func close_swap() -> void:
	RunState.set_pause(&"card_swap", false)
	tower.swap_on = false
	tower.swap_sel = -1
	if panels.mode == &"swap":
		panels.close()
	if String(offer.get("flavour", "")) == "terminal":
		offer = {}   # the socket keeps its module
	elif String(offer.get("flavour", "")) == "drop":
		offer = _offer_keep   # the mascot's offer, if one stands, is still there
		_offer_keep = {}


# --- M71c.2: an ejected module lies in the room ------------------------------------------------

## The card gave up module `id` from bay `bay`: it lands near the player in room `in_room` (the
## terminal: on its floor) and stays there for the rest of the stage. Not takeable for
## DROP_LOCK_MS (the press that swapped it out must not take it back). M74: the chip keeps the
## module's `state`.
func drop_chip(id: String, bay: int, in_room: int, state := 0) -> void:
	if id == "":
		return
	var spot := _drop_spot() if in_room == here() else Vector2.ZERO
	dropped.append({"id": id, "room": in_room, "spot": spot, "lock": Time.get_ticks_msec() + DROP_LOCK_MS, "state": state, "bay": bay})
	if in_room == here():
		_add_drop_view(dropped.back(), bay)
	terminal.queue_redraw()


## M74b: module `id` lands at `spot` (world px) of room `in_room`, flying in from `from` (art px
## of the frame; ZERO: it is just there): the armory's hatch and the upgrade machine's chute.
## `shine`: it glints until taken; `bay`: the bay it goes back into when taken, if still free.
func drop_at(id: String, in_room: int, state: int, spot: Vector2, from := Vector2.ZERO, shine := false, bay := -1) -> void:
	dropped.append({"id": id, "room": in_room, "spot": spot.round(), "lock": Time.get_ticks_msec() + DROP_LOCK_MS, "state": state,
		"bay": bay, "shine": shine})
	if in_room == here():
		_add_drop_view(dropped.back(), -1, from)


## M74b: the room the player is in for the chips on the floor (the armory: TERMINAL_ROOM).
func here() -> int:
	return TERMINAL_ROOM if terminal != null and terminal.is_open else current


## M74b: the floor the chips land on (world px): the room's, or the armory's under its wall.
func floor_area() -> Rect2:
	return terminal.floor_world() if terminal != null and terminal.is_open else StageRoom.floor_rect()


## The chips lying in room `in_room`.
func drops_in(in_room: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d in dropped:
		if int(d["room"]) == in_room:
			out.append(d)
	return out


## A floor spot for a dropped chip: near the player, toward the room's middle, off the blocks,
## away from the walls (so never in a doorway), from the offer and from the other chips.
func _drop_spot() -> Vector2:
	var floor_r := floor_area().grow(-72.0)
	var at := player.global_position if is_instance_valid(player) else floor_r.get_center()
	var toward := (floor_r.get_center() - at).normalized() if at.distance_to(floor_r.get_center()) > 1.0 else Vector2.RIGHT
	for radius: float in [78.0, 120.0, 170.0, 230.0]:
		for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4, 2.2, -2.2, PI]:
			var p := at + toward.rotated(turn) * radius
			if not floor_r.has_point(p) or _spot_taken(p):
				continue
			return p.round()
	return free_spot(floor_r.get_center())


## M74b: the free floor spot nearest `near` (world px): `near` itself, or rings round it, then a
## sweep of the floor (the armory's chips must not pile up on one spot).
func free_spot(near: Vector2) -> Vector2:
	var floor_r := floor_area().grow(-48.0)
	if floor_r.has_point(near) and not _spot_taken(near):
		return near.round()
	for radius: float in [60.0, 100.0, 150.0, 210.0, 280.0]:
		for i in 12:
			var p := near + Vector2.from_angle(PI / 2.0 + i * TAU / 12.0) * radius
			if floor_r.has_point(p) and not _spot_taken(p):
				return p.round()
	for y in range(int(floor_r.position.y), int(floor_r.end.y), 72):
		for x in range(int(floor_r.position.x), int(floor_r.end.x), 72):
			if not _spot_taken(Vector2(x, y)):
				return Vector2(x, y)
	return near.round()


func _spot_taken(p: Vector2) -> bool:
	if terminal.is_open:
		if terminal.machine_world().grow(40.0).has_point(p):
			return true
		if is_instance_valid(dummy) and p.distance_to(dummy.global_position + Vector2(0, -30)) < 80.0:
			return true   # M84: no chip lands on the target dummy
		for d in drops_in(TERMINAL_ROOM):
			if p.distance_to(Vector2(d["spot"])) < 70.0:
				return true
		return _gun_at(p)
	for q: Array in room().blocks:
		var r := Rect2(Vector2(StageRoom.tile_center(int(q[0]), int(q[1]))) - Vector2(24, 24), Vector2(int(q[2]), int(q[3])) * 48.0).grow(30.0)
		if r.has_point(p):
			return true
	if not offer.is_empty() and p.distance_to(offer_spot) < 150.0:
		return true
	for d in drops_in(current):
		if p.distance_to(Vector2(d["spot"])) < 70.0:
			return true
	return _gun_at(p)


## M77c: a gun lies within 70 world px of `p` in the room the player is in.
func _gun_at(p: Vector2) -> bool:
	if floor_guns == null:
		return false
	for d in floor_guns.guns:
		if int(d["room"]) == here() and p.distance_to(Vector2(d["spot"])) < 70.0:
			return true
	return false


func _add_drop_view(d: Dictionary, bay := -1, from := Vector2.ZERO) -> void:
	var v := ChipDrop.new()
	v.id = String(d["id"])
	v.state = int(d.get("state", 0))
	v.shine = bool(d.get("shine", false))
	v.position = Vector2(room_at) + (Vector2(d["spot"]) / WORLD_PX).round()
	if bay >= 0:
		v.from = tower.bay_chip_at(bay) - v.position
	elif from != Vector2.ZERO:
		v.from = from - v.position
	_ui.add_child(v)
	_drop_views.append(v)


## The chips of the room shown now.
func _show_drops() -> void:
	for v in _drop_views:
		if is_instance_valid(v):
			v.queue_free()
	_drop_views = []
	for d in drops_in(here()):
		_add_drop_view(d)


## M105 (owner 2026-12-09: "enemies can spawn really close to you"): a spawn tile closer to the
## player than Tuning.card_spawn_gap tiles moves to its mirror across the room's middle when that
## tile is open floor and farther; else it stays. Position only: no stream.
func _spawn_point(r: StageRoom, col: int, row: int) -> Vector2:
	var at := StageRoom.tile_center(col, row)
	if not is_instance_valid(player) or at.distance_to(player.global_position) >= Tuning.card_spawn_gap * Tuning.TILE:
		return at
	var m := Vector2i(StageRoom.cols - 1 - col, StageRoom.rows - 1 - row)
	var to := StageRoom.tile_center(m.x, m.y)
	if to.distance_to(player.global_position) <= at.distance_to(player.global_position):
		return at
	for b: Array in r.blocks:
		if Rect2i(b[0] - 1, b[1] - 1, b[2] + 2, b[3] + 2).has_point(m):
			return at
	return to


# --- M113: the mascot's recompile (owner 2026-12-10) ----------------------------------------------
## Once a stage, out of a fight (can_rearrange), outside the armory and the tutorial, a slotted
## module's chip dropped on the mascot is recompiled: it leaves the card for good (it flies into
## the mascot) and the mascot throws RECOMPILE_N modules the card does not hold onto the floor, at
## the module's state. Taking one scraps the others. pick_rng, only when it happens.
func can_recompile() -> bool:
	return tutorial == null and terminal != null and not terminal.is_open and recompile_used() < Tuning.card_recompiles and can_rearrange() \
			and not tower.busy()


## M113.1: recompiles used this stage (0 on a new stage); Tuning.card_recompiles a stage.
func recompile_used() -> int:
	return _recompile_n if _recompile_stage == stage_no else 0


## The mascot's spot for a drop (art px of the frame). M116.1: the terminal and its antenna's sign.
func perch_rect() -> Rect2:
	if perch == null:
		return Rect2()
	var s := perch.stage_scale   # Mobile: bigger, beside the open drawer (1 and ZERO anywhere else)
	return Rect2(perch.position + perch.stage_at + Vector2(-KitSysop.W / 2.0, 1 - KitSysop.H - KitSysop.SIGN_TOP) * s, Vector2(KitSysop.W, KitSysop.H + KitSysop.SIGN_TOP) * s)


## The pointer at `ui` (the tower's handlers' px) is on the mascot. Mobile: the drawer's px are the
## tower's own, so the test goes by the finger's place on the frame (MobileLayout.raw).
func _over_perch(ui: Vector2) -> bool:
	return perch_rect().grow(6.0 if mobile != null else 0.0).has_point(mobile.raw if mobile != null else ui)


## Mobile: a tap on the mascot beside the open drawer (`ui`: art px of the frame). With a chip picked
## by a tap it is recompiled (the tap-to-swap flow's other target); true when the tap was the mascot's.
func mobile_mascot_tap(ui: Vector2) -> bool:
	if mobile == null or not perch_rect().grow(6.0).has_point(ui):
		return false
	var bay := tap_sel
	if bay < 0 or card.at(bay) == null:
		perch.say("TAP A CHIP, THEN ME: I RECOMPILE IT." if can_recompile() else "NO RECOMPILE NOW.", KitArt.BLOB_THINKING)
		return true
	tap_select(-1)
	if can_recompile():
		recompile(bay)
	elif recompile_used() >= Tuning.card_recompiles:
		perch.say("NO RECOMPILE LEFT THIS STAGE.", KitArt.BLOB_THINKING)
	return true


## M116.1: the first time a recompile is ready with a module on the card, SYSOP says what its
## antenna's sign means (once a save: CardProfile's `recompile_taught`).
const RECOMPILE_TEACH := "I TURN GOLD WHEN A REROLL IS READY: DROP A MODULE ON ME, I RECOMPILE IT INTO 3."   # M117.2; M117.3 "TURN"


func _teach_recompile() -> void:
	if tutorial != null or perch.sign_state() != 2 or perch.spoken() != "" or card == null or card.count() == 0:
		return
	if bool(Settings.get_value("recompile_taught")) or not can_recompile():
		return
	CardProfile.store("recompile_taught", true)
	perch.say(RECOMPILE_TEACH, KitArt.BLOB_HAPPY)
	if coach != null:
		coach.hint(RECOMPILE_TEACH)   # Polish (owner 2026-12-16): on the room too


## Bay `bay`'s module is recompiled into new chips on the floor. False (nothing happens) when it
## cannot be now or no module is left to offer.
func recompile(bay: int) -> bool:
	var m := card.at(bay) if bay >= 0 and bay < card.size() else null
	if m == null or not can_recompile():
		return false
	var cands := _unslotted()
	cands.erase(m.id)
	for d in dropped:
		cands.erase(String(d["id"]))
	if cands.is_empty():
		perch.say("NOTHING NEW TO COMPILE.", KitArt.BLOB_THINKING)
		return false
	var st := m.base_state
	_recompile_n = recompile_used() + 1
	_recompile_stage = stage_no
	recompiles += 1
	_recompile_group += 1
	tower.pull_to = perch.position + Vector2(-KitCard.CHIP.x / 2.0, -KitCard.CHIP.y / 2.0 - 4)   # M116.1: into the drive
	if mobile != null and mobile.slide > 0.0:   # the drawer's own px: the big mascot beside it
		tower.pull_to = (perch_rect().get_center() - mobile.drawer_rect().position) / mobile.drawer_scale() - Vector2(KitCard.CHIP) / 2.0
	card.eject(bay)   # gone for good: what it was building goes with it
	var picks: Array[String] = []
	for i in mini(RECOMPILE_N, cands.size()):
		var j := RunState.pick_rng.randi_range(0, cands.size() - 1)
		picks.append(cands[j])
		cands.remove_at(j)
	var base := player.global_position if is_instance_valid(player) else floor_area().get_center()
	for i in picks.size():
		var spot := free_spot(base + Vector2((i - (picks.size() - 1) / 2.0) * 110.0, -110.0))
		drop_at(picks[i], here(), st, spot, perch.position + perch.stage_at + Vector2(0, -16) * perch.stage_scale)
		dropped.back()["reroll"] = _recompile_group
	perch.on_recompiled()
	perch.say("RECOMPILED! TAKE ONE.", KitArt.BLOB_HAPPY)
	return true


# --- M106: the carrier (owner 2026-12-09) ---------------------------------------------------------
## An offer room's chip is carried by one of its enemies, boosted by it (one boost per tag), named
## by the mascot as the player comes in; killed, it drops the chip on the floor (a prototype; 1.0
## when it was the room's champion). The chip is a pull request: E takes it as any floor chip.
## M117.5 (owner 2026-12-13: "remove the feature allowing to destroy a module with shots"): shots
## pass it (no more reject for bits). An UPGRADE offer is carried too (no boost): it drops the
## boss's core where the carrier fell.

## Offers are made for the rooms next door as the player comes in (so Anticipation's door signs can
## name them), and for this one; a chip slotted since is made again. pick_rng, CardOffers.make.
func _offers_ahead(r: StageRoom) -> void:
	_make_carry(r)
	var sides: Array = r.doors.keys()
	sides.sort()
	for side in sides:
		_make_carry(stage.rooms[int(r.doors[side])])


func _make_carry(r: StageRoom) -> void:
	if tutorial != null or no_carriers or not r.offer or r.carry_done or r.cleared:
		return
	if not r.carry.is_empty() and (CardOffers.is_upgrade(r.carry) or not card.has(String(r.carry["id"]))):
		return
	r.carry = offers.make(card, _last_hits, _last_secs, RunState.pick_rng, stage_no)
	if r.carry.is_empty():
		r.offer = false   # nothing left to offer
		hud.queue_redraw()


## The frame after the room spawned: its carrier is the champion if there is one, else its first
## spawned enemy that can carry (a plain body, not a split's mini).
func _pick_carrier(r: StageRoom) -> void:
	_make_carry(r)
	if r.carry.is_empty():
		return
	var best: Node = null
	var best_i := 1 << 20
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e.is_queued_for_deletion() or not e.has_meta(SPAWN_KEY) or e.get(&"card_plain") == true or int(e.get(&"generation")) > 0:
			continue
		if Component.find(e, Health) == null:
			continue
		var i := int(String(e.get_meta(SPAWN_KEY)).substr(1))
		if e.has_meta(&"card_champion"):   # ModChampion.META: the champion carries it
			i -= 1 << 16
		if i < best_i:
			best_i = i
			best = e
	if best != null:
		make_carrier(best, r.carry)


## `foe` carries `carry` (a CardOffers offer): marked, boosted by its tag (not in the KEY STAGE, not
## an upgrade), drawn with the chip and the tag's outline; its death drops the chip.
func make_carrier(foe: Node, carry: Dictionary) -> void:
	var up := CardOffers.is_upgrade(carry)
	var id := "" if up else String(carry["id"])
	var tag := "" if up else CardModules.tag_of(id)
	foe.set_meta(CARRY_META, carry)
	carriers += 1
	var boost := "" if up or stage_no == 0 else carrier_boost(tag)
	if boost != "":
		_boost_carrier(foe, boost)
	var kit := foe.get_node_or_null(^"Kit") as KitActor
	if kit != null:
		kit.carry = "upgrade" if up else id
		kit.carry_tag = tag
		kit.carry_speed = boost == "speed" or boost == "fire"
		kit.bar = kit.bar or boost == "hp"
	var h := Component.find(foe, Health) as Health
	h.died.connect(func(_info: DamageInfo) -> void: _carrier_down(foe), CONNECT_ONE_SHOT)
	var what := "UPGRADE" if up else CardModules.title_of(id).to_upper()
	if tutorial == null:   # M146 review: the corridor's room 3 keeps to its own two lines (PLAN 0.21.2)
		perch.say("THAT %s ATE MY %s!" % [CardFoes.look_of(foe).to_upper(), what], KitArt.BLOB_SURPRISED)


## M106: the boost a carrier gets from its chip's tag: "speed" (MOVE, TIME), "fire" (CONTROL,
## FORGE), "hp" (LOOT, MAP), "big" (RISK, CHAOS).
static func carrier_boost(tag: String) -> String:
	match tag:
		"MOVE", "TIME":
			return "speed"
		"CONTROL", "FORGE":
			return "fire"
		"LOOT", "MAP":
			return "hp"
		"RISK", "CHAOS":
			return "big"
	return ""


func _boost_carrier(foe: Node, boost: String) -> void:
	var h := Component.find(foe, Health) as Health
	match boost:
		"speed":
			if foe.get(&"_speed_mult") != null:
				foe.set(&"_speed_mult", float(foe.get(&"_speed_mult")) * Tuning.card_carry_speed)
			elif foe.get(&"card_speed_mult") != null:
				foe.set(&"card_speed_mult", Tuning.card_carry_speed)
		"fire":
			var sh: Variant = foe.get(&"shooter")
			if sh is Shooter:
				(sh as Shooter).cooldown *= Tuning.card_carry_fire
			elif foe.get(&"_speed_mult") != null:
				foe.set(&"_speed_mult", float(foe.get(&"_speed_mult")) * Tuning.card_carry_fire_speed)
			h.base_max_hp *= Tuning.card_carry_fire_hp
		"hp":
			h.base_max_hp *= Tuning.card_carry_hp
		"big":
			EnemyCommon.apply_size(foe, Tuning.card_carry_size)
			h.base_max_hp *= Tuning.card_carry_big_hp


## The carrier fell: its chip lands where it stood (or the core, for an UPGRADE).
func _carrier_down(foe: Node) -> void:
	var r := room()
	if r.carry_done or not is_instance_valid(foe) or r.carry.is_empty():
		return
	r.carry_done = true
	hud.queue_redraw()
	var at := StageRoom.floor_rect().grow(-48.0)
	var spot := (foe as Node2D).global_position.clamp(at.position, at.end).round()
	if CardOffers.is_upgrade(r.carry):
		mascot_core("", spot)
		return
	var id := String(r.carry["id"])
	if card.has(id):
		return
	var state := CardModule.ONE if foe.has_meta(&"card_champion") else CardModule.PROTOTYPE
	var from := Vector2(room_at) + ((spot - Vector2(0, 40)) / WORLD_PX).round()
	drop_at(id, current, state, spot, from)
	dropped.back()["carrier"] = true
	if tutorial == null:   # M146 review: the corridor says L_CHIP instead
		perch.say("MY %s! %s" % [CardModules.title_of(id).to_upper(), "AND IT GREW: 1.0!" if state == CardModule.ONE else "IT'S YOURS. TAKE IT."], KitArt.BLOB_HAPPY)


## M79a (stage 2): room `r`'s loose chip, the first time it is shown. A real one is a prototype
## module the card does not hold (the room's `pick` among them, sorted as Strings), lying on the
## floor like any dropped chip. A mimic wears one's look (HeapChip) until it is woken.
func _loose_chip(r: StageRoom) -> void:
	if mimic_view != null:
		mimic_view.queue_free()
		mimic_view = null
	if r.loose.is_empty() or bool(r.loose.get("done", false)) or terminal.is_open:
		return
	var cands := _unslotted()
	for d in dropped:
		cands.erase(String(d["id"]))
	var id := cands[int(r.loose["pick"]) % cands.size()] if not cands.is_empty() else ""
	var spot := StageRoom.tile_center(int(r.loose["col"]), int(r.loose["row"]))
	if not bool(r.loose["mimic"]):
		r.loose["done"] = true
		if id != "":
			drop_at(id, current, 0, spot)
		return
	mimic_view = HeapChip.new()
	mimic_view.name = "Mimic"
	mimic_view.id = id if id != "" else String(CardModules.ids()[int(r.loose["pick"]) % CardModules.ids().size()])
	if stage.stage_no >= 3:
		# M81a: the hacked mimic copies one of your slotted modules (in bay order: the room's pick
		# among the filled bays) and wears its chip; an empty card: it copies nothing.
		var filled: Array[int] = []
		for i in card.size():
			if card.at(i) != null:
				filled.append(i)
		mimic_view.copy_tag = ""
		if not filled.is_empty():
			var bay := filled[int(r.loose["pick"]) % filled.size()]
			mimic_view.id = card.at(bay).id
			mimic_view.copy_tag = CardModules.tag_of(card.at(bay).id)
		mimic_view.hacked = true
	mimic_view.spot = spot
	mimic_view.position = Vector2(room_at) + (spot / WORLD_PX).round()
	_ui.add_child(mimic_view)


## M81a GRAVITY BUG (v15 4.2): a stage 3 gravity room whose fight is on gets its event (never under
## Mutation's ICE FLOOR); it ends with the fight, on leaving the room or in the armory. The first
## flip of the run makes Blob speak.
func _gravity_room(r: StageRoom) -> void:
	_end_gravity()
	if not r.gravity or r.cleared or stage.stage_no != 3:
		return
	var mut := card.module("mutation")
	if mut != null and String(mut.get(&"rule")) == "ice":
		return
	start_gravity(Tuning.kernel_grav_flips)


## Starts a GRAVITY BUG in the room shown (`flips` -1: no cap; ROOT's phase 3 uses it too).
func start_gravity(flips: int) -> GravityBug:
	_end_gravity()
	gravity_bug = GravityBug.new()
	gravity_bug.name = "GravityBug"
	gravity_bug.game = self
	gravity_bug.max_flips = flips
	gravity_bug.flipped.connect(_on_gravity_flip)
	world.add_child(gravity_bug)
	return gravity_bug


func _end_gravity() -> void:
	if is_instance_valid(gravity_bug):
		gravity_bug.queue_free()
	gravity_bug = null
	_end_event()


## M110a: a map-event room (StageRoom.event) whose fight is on gets its event; like the GRAVITY BUG
## it ends with the fight, on leaving the room or in the armory (_end_gravity ends both). "tear":
## stage 4's V-SYNC TEAR; the first tear of the run makes Blob speak.
func _event_room(r: StageRoom) -> void:
	_end_event()
	if r.event == "" or r.cleared:
		return
	match r.event:
		"tear":
			var tear := VsyncTear.new()
			tear.name = "VsyncTear"
			tear.tore.connect(_on_tear)
			stage_event = tear
		"lag":
			# M111a: stage 5's LAG; the first LAG room of the run makes Blob speak.
			var lag := LagEvent.new()
			lag.name = "LagEvent"
			stage_event = lag
			if not lag_said:
				lag_said = true
				perch.say("YOU ARE LAGGING. WHAT HITS YOUR GHOST\nHITS YOU. KEEP MOVING.", KitArt.BLOB_SURPRISED)
		"revert":
			# M112a: stage 6's REVERT; the first REVERT room of the run makes Blob speak.
			var rev := RevertEvent.new()
			rev.name = "RevertEvent"
			stage_event = rev
			if not revert_said:
				revert_said = true
				perch.say("IT REVERTS THEM. WHEN THE WALLS FILL,\nTHEY GO BACK WHERE THEY STOOD.", KitArt.BLOB_SURPRISED)
	if stage_event != null:
		stage_event.game = self
		world.add_child(stage_event)


func _end_event() -> void:
	if greybox != null:
		greybox.stop()   # M159a: GREYBOX ends with the fight
	if arcs != null:
		arcs.stop()   # M159c: so does ARC
	if restore != null:
		restore.stop()   # M159d: and RESTORE
	if is_instance_valid(stage_event):
		stage_event.queue_free()
	stage_event = null


func _on_tear(_half: int, _dir: float) -> void:
	if not tear_said:
		tear_said = true
		perch.say("THE PICTURE IS TEARING. HOLD ON TO SOMETHING.", KitArt.BLOB_SURPRISED)


func _on_gravity_flip(_dir: Vector2) -> void:
	if not gravity_said:
		gravity_said = true
		perch.say("THAT'S NOT ME. SOMETHING IS PUSHING THE FLOOR.", KitArt.BLOB_SURPRISED)


## M81b: the `n` kinds killed most this run (looks; most first, ties by name as Strings).
func top_kills(n: int) -> Array[String]:
	var ids: Array[String] = []
	for k: String in tally:
		ids.append(String(k))
	ids.sort_custom(func(a: String, b: String) -> bool:
		var ca := int(tally[a])
		var cb := int(tally[b])
		return ca > cb or (ca == cb and a < b))
	return ids.slice(0, n)


## M79a: the dormant mimic wakes when the player comes close or a player's shot reaches it: the
## chip unfolds into the mimic (it bites), and stays a mimic.
## M81a: in stage 3 it is the hacked mimic: it wakes from further (Tuning.kernel_mimic_wake) and
## runs a twisted version of the tag it copied (KernelFoes "kmimic").
func _watch_mimic() -> void:
	var spot := mimic_view.spot
	mimic_view.tick = card.module("anticipation") != null
	var hacked := stage.stage_no >= 3   # M110a: stage 4 keeps the hacked one
	var reach := Tuning.kernel_mimic_wake if hacked else Tuning.heap_mimic_wake
	var wake := is_instance_valid(player) and player.global_position.distance_to(spot) <= reach
	for s in get_tree().get_nodes_in_group(&"player_projectile"):
		if not wake and (s as Node2D).global_position.distance_to(spot - Vector2(0, 51)) <= 40.0:
			wake = true
			s.queue_free()
	if not wake:
		return
	room().loose["done"] = true
	var tag := mimic_view.copy_tag
	mimic_view.queue_free()
	mimic_view = null
	if hacked:
		KernelFoes.spawn("kmimic", spot - Vector2(0, 24), {&"copy_tag": tag})
		perch.say("IT COPIED YOUR CARD!", KitArt.BLOB_SURPRISED)
		return
	HeapFoes.spawn("mimic", spot - Vector2(0, 24))
	perch.say("THAT CHIP HAS TEETH!", KitArt.BLOB_SURPRISED)


## The dropped chip the player can take now (an index of `dropped`), -1 none.
func drop_near() -> int:
	if not is_instance_valid(player):
		return -1
	var now := Time.get_ticks_msec()
	var best := -1
	var best_d: float = Tuning.card_offer_reach
	for i in dropped.size():
		var d := dropped[i]
		if int(d["room"]) != here() or now < int(d["lock"]):
			continue
		var dist := player.global_position.distance_to(Vector2(d["spot"]))
		if dist <= best_d:
			best_d = dist
			best = i
	return best


func _forget_drop(id: String) -> void:
	for i in dropped.size():
		if String(dropped[i]["id"]) == id and int(dropped[i]["room"]) == here():
			# M113: one of a recompile's three taken: the other two are scrapped.
			var group := int(dropped[i].get("reroll", 0))
			dropped.remove_at(i)
			if group != 0:   # M126: STARTER (-1), the starter kit's chips, the same way
				dropped = dropped.filter(func(d: Dictionary) -> bool: return int(d.get("reroll", 0)) != group)
			break
	_show_drops()


## Takes dropped chip `i` back: into a free bay, or through the swap on a full card. A module
## taken back is a fresh install: what it gave stays, what it does resumes. M74: its state is kept.
## M97: what it was building (the Bank's balance, the level bar, the Booster's stack) comes back too
## (GameCard.carried, filled by the swap that dropped it).
func take_drop(i: int) -> bool:
	if i < 0 or i >= dropped.size() or panels.mode != &"":
		return false
	var d := dropped[i]
	var id := String(d["id"])
	if card.has(id):
		# M145.2: a copy of a module the card holds goes alone: nothing was taken, so its starter
		# kit or recompile group stays on the floor.
		dropped.remove_at(i)
		_show_drops()
		return false
	if not _mobile_may_take():
		return false
	if card.full():
		_offer_keep = offer
		offer = {"id": id, "flavour": "drop", "spot": d["spot"], "line": CardOffers.FULL, "state": int(d.get("state", 0))}
		open_swap()
		return true
	_mobile_show_install()
	tower.fly_from = Vector2(room_at) + (Vector2(d["spot"]) / WORLD_PX).round() + Vector2(-KitCard.CHIP.x / 2.0, -KitCard.CHIP.y - 6.0)
	# M74b: back into its own bay when that is still free (the upgrade machine's chip).
	var bay := int(d.get("bay", -1))
	card.slot_in(id, bay if bay >= 0 and bay < card.size() and card.at(bay) == null else -1, int(d.get("state", 0)))
	tower.fly_from = Vector2.ZERO
	_forget_drop(id)
	if coach != null and tutorial == null:
		coach.done("chip")   # M146.1: a chip taken from the floor (M146.1 review: not the corridor's Parry, so the run's first floor chip still gets its line and arrow)
	return true


## True when a panel may open now (nothing else has stopped the game).
func can_pick() -> bool:
	return ended == &"" and panels.mode == &"" and not get_tree().paused


## M74: a new weapon asks which slot it replaces (both hold one): its card in the middle, the
## tower's two weapon cards blink; 1 / 2 or a click picks, Esc keeps the hand. `take` gets
## {id, slot}. (M71c.1's pack pick and level choice are gone: a pack deals bullet-mod cards on
## the floor, a level ranks a gun up by itself.)
func ask_replace(id: StringName, take: Callable) -> void:
	_pick_cards = [{"id": id, "kind": "new", "rank": 1, "from": 0}]
	_pick_take = take
	_pick_held = 0
	RunState.set_pause(&"card_pick", true)
	panels.open_replace({"title": String(id).capitalize(), "kind": "new", "gun": String(id), "rank": 1, "from": 0,
		"pips": cells_open() if card.module("level_up") != null else 0, "open": cells_open(), "mag": mag_of(id)})
	tower.replace_on = true
	tower.hot_opt = -1


func _on_picked(index: int) -> void:
	_end_pick(index, -1)


func _on_replaced(slot: int) -> void:
	_end_pick(_pick_held if slot >= 0 else -1, slot)


func _end_pick(index: int, slot: int) -> void:
	var cards := _pick_cards
	var take := _pick_take
	_pick_cards = []
	_pick_take = Callable()
	tower.replace_on = false
	tower.hot_opt = -1
	var ok := index >= 0 and index < cards.size() and take.is_valid()
	var c: Dictionary = cards[index].duplicate() if ok else {}
	if ok and slot >= 0:
		c["slot"] = slot
	panels.close()
	RunState.set_pause(&"card_pick", false)
	if ok:
		take.call(c)
		if slot >= 0:
			tower.stamp(slot)


func _panel_input(event: InputEvent) -> void:
	var at := Vector2.ZERO
	if event is InputEventMouse:
		at = ((event as InputEventMouse).position - _ui.position) / k
	# Mobile Port Phase 2: the tower's own points on a phone's drawer (ui_point; a desktop's are `at`).
	var tat := ui_point((event as InputEventMouse).position) if event is InputEventMouse and mobile != null else at
	if event is InputEventMouseMotion:
		panels.hover(at)
		tower.hot_opt = tower.opt_at(tat) if panels.mode == &"replace" else -1
	elif event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if panels.mode == &"swap":
			var bay := tower.bay_at(tat)
			if bay >= 0 and bay == panels.sel:
				_on_swap_chosen(bay)
			elif bay >= 0:
				panels.sel = bay
				_on_swap_chosen(-1)
			elif mobile != null and not mobile.drawer_rect().has_point(at):
				close_swap()   # a phone has no Esc: a tap on the room calls the swap off
		elif panels.mode == &"replace":
			if tower.opt_at(tat) >= 0:
				_on_replaced(tower.opt_at(tat))
			elif mobile != null and not mobile.drawer_rect().has_point(at):
				_on_replaced(-1)   # a tap on the room: the gun stays on the floor
		else:
			panels.click(at)
	elif event is InputEventKey and event.pressed and not event.echo:
		panels.key(event as InputEventKey)
	get_viewport().set_input_as_handled()


## M71c.1: the Gold reel's result over a kill at `world` (a ReelPop): where it flies depends on
## what it is. The widget's reel stops on the same symbol when the room's does.
## M90 (Lucky Charm): `lost` (0..4; -1 none) is the roll the charm threw away: the pop turns two
## reels at once, strikes that one out and keeps `sym`.
func reel_pop(world: Vector2, sym: int, label: String, lost := -1) -> ReelPop:
	var pop := ReelPop.new()
	pop.at = Vector2(room_at) + (world / WORLD_PX).round()
	pop.sym = sym
	pop.lost = lost
	pop.label = label
	pop.to = reel_target(sym)
	_ui.add_child(pop)
	return pop


## Where a reel's symbol applies (art px): the bits' count (M74: the seven pays bits too), the
## hearts.
func reel_target(sym: int) -> Vector2:
	match sym:
		0, 1, 2:
			return hud.position + Vector2(hud.bits_at()) + Vector2(8, 5)
		3:
			return hud.position + Vector2(hud.heart_at(hud.hearts())) + Vector2(0, 5)
	return Vector2.ZERO


## M75: bonus max hearts Level-up gave this run (its state caps them; an eject keeps the count).
var level_hearts := 0


## +1 heart container, filled (a pick's heart).
func gain_heart() -> void:
	var h := Component.find(player, Health) as Health
	var hp := h.hp()
	h.base_max_hp += 1.0
	h.hp_ratio = minf(1.0, (hp + 1.0) / h.max_hp())


func heal_heart() -> void:
	(Component.find(player, Health) as Health).heal(1.0)


## A fresh run: the scene again, a new seed.
func restart() -> void:
	RunState.clear_pauses()
	next_tutorial = tutorial != null and not tutorial.done   # M86: a death in the tutorial replays it
	_reload()


## M88: the start screen again (the end screen's SPACE): this scene, a new seed, the title over it.
func to_title() -> void:
	RunState.clear_pauses()
	next_tutorial = false
	next_title = true
	_reload()


## M123 (owner 2026-12-11: "in game quit => quit to hub instead of menu"): the pause menu's QUIT and
## the end screen's SPACE land on the hub (the title under it, zoomed in; SHUT DOWN backs out to it).
func to_hub() -> void:
	next_hub = true
	to_title()


func _finish(how: StringName) -> void:
	if ended != &"":
		return
	ended = how
	RunState.set_pause(END, true)
	# M145.2: the modules' slow-downs stop with the run (their ticks no longer run), so the end
	# card's sounds and the time scale behind it are not left at Slow motion's or the Katana's.
	for id: StringName in [&"card_slow", &"card_antic", &"card_katana_slow"]:
		RunState.clear_time_factor(id)
		RunState.clear_player_factor(id)
	var coach_rows: Array = coach.on_finish(how) if coach != null else []   # M146.1: the first death's line (before the log)
	# M87: a logged run (a real boot, not the tutorial) writes its line. M88 (owner 2026-12-06): no
	# feedback panel after each death any more (the start screen's FEEDBACK button has it); the line is
	# written at once with feedback "none".
	if tutorial == null and not _logged and CardRunLog.on():
		run_log = CardRunLog.record(self, "death" if how == &"crashed" else ("win" if shipped else "clean"))
		_write_log(null, "none")
	# M144: the run's records (a real run only), then the report window over the room.
	if tutorial == null and training == null:
		CardProfile.mark_first_run_done()   # M146: the hub's locks open (before any reload: the next hub sees it)
		records_beat = CardProfile.record_run("quick" if quick else "run", kills, bits_found,
				play_msec / 1000 if shipped and how == &"clean" else -1)
	_end.visible = true
	_end.queue_redraw()
	end_card = EndCard.new()
	end_card.name = "EndCard"
	end_card.data = EndCard.data_of(self, records_beat)
	if not coach_rows.is_empty():
		end_card.data["line"] = coach_rows   # M146.1: SYSOP's first-death tip in place of his quip
	end_card.position = Vector2(TOWER_W + (art.x - TOWER_W - KitEnd.W) / 2, (art.y - KitEnd.H) / 2)
	end_card.z_index = 47   # as _end (M97): under the title and the panels it opens
	end_card.chosen.connect(func(which: StringName) -> void:
		if which == &"hub":
			reveal_next = not codex_new.is_empty()   # M151: the CODEX reveals them (RUN AGAIN: they keep their NEW flags)
			to_hub()   # M123: the hub, not the desk
		else:
			restart())
	_ui.add_child(end_card)


# --- M87: the run log, the feedback panel, the controls card -----------------------------------

## The dev aids (F1 .. F4) answer: a debug build (the editor, tests, tools), never an exported release.
static func dev_keys() -> bool:
	return OS.is_debug_build() if dev_keys_override < 0 else dev_keys_override == 1


## The feedback panel over the room. M88: opened from the start screen (it waits under it); its
## answers go into their own "card_feedback" line (CardRunLog.feedback_line).
func open_feedback() -> void:
	if is_instance_valid(feedback):
		return
	feedback = FeedbackPanel.new()
	feedback.name = "Feedback"
	Sound.ui(&"ui_open")   # M140
	feedback.heading = ""
	feedback.position = menu_at(Vector2(FeedbackPanel.W, FeedbackPanel.H))
	feedback.z_index = 52
	feedback.done.connect(_on_feedback)
	feedback.log_folder.connect(func() -> void:   # M122: OPEN LOG FOLDER left the title for here
		CardRunLog.open_folder()
		perch.say("THE LOG FOLDER. SEND CARD_RUNS.JSONL!", KitArt.BLOB_HAPPY))
	_ui.add_child(feedback)
	RunState.set_pause(FEEDBACK_PAUSE, true)


## Sent: a "card_feedback" line with the answers (skipped: nothing); back to the start screen.
func _on_feedback(answers: Dictionary, skipped: bool) -> void:
	if not skipped:
		CardRunLog.write(CardRunLog.feedback_line(answers))
	if is_instance_valid(feedback):
		feedback.queue_free()
	feedback = null
	RunState.set_pause(FEEDBACK_PAUSE, false)
	perch.say("SKIPPED. NO WORRIES." if skipped else "NOTED. THANKS!", KitArt.BLOB_HAPPY)


## Writes the run's waiting line once (`state`: "sent", "skipped", "none").
func _write_log(answers: Variant, state: String) -> void:
	if run_log.is_empty() or _logged:
		return
	_logged = true
	CardRunLog.finish(run_log, answers, state)


## The scene goes (a restart, the window closed): a line still waiting is written as it stands, and a
## real run left mid-way (a second or more of play, nothing over it) is logged as "quit".
func _log_on_leave() -> void:
	if tutorial != null:
		_log_tutorial("quit")   # M119: left mid-way (a no-op once its end was logged)
	if not run_log.is_empty():
		_write_log(null, "none")
	elif (not _logged and ended == &"" and tutorial == null and card != null and stage != null
			and not is_instance_valid(title) and play_msec >= 1000 and CardRunLog.on()):
		_logged = true
		CardRunLog.write(CardRunLog.record(self, "quit"))


## M119: the tutorial's own line, once (CardRunLog.tutorial_line); the run lines after it carry the rooms.
func _log_tutorial(result: String) -> void:
	if stage != null:
		tutorial_reached = maxi(tutorial_reached, current + 1)
	CardRunLog.tutorial_rooms = tutorial_reached
	if _tut_logged:
		return
	_tut_logged = true
	if CardRunLog.on():
		CardRunLog.write(CardRunLog.tutorial_line(result, tutorial_reached, play_msec / 1000, _tut_first))


## M119: one {stage (as shown), seconds (its armory included), recompiles} per stage of the run so
## far, the stage being played last.
func stage_times() -> Array:
	var out := stage_log.duplicate(true)
	if stage != null:
		out.append(_stage_entry())
	return out


func _stage_entry() -> Dictionary:
	return {"stage": CardGame.shown_stage(stage_no), "seconds": (play_msec - _stage_from_msec) / 1000, "recompiles": recompile_used()}


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_log_on_leave()
	elif (what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_GO_BACK_REQUEST) and Mobile.is_mobile():
		backgrounded()


## Mobile Port Phase 1: the app went to the background (or Android's back): the thumbs let go, the
## run stops under the pause menu, and what an open SETTINGS board or CONTROLLER page changed is
## written now (the OS may kill a backgrounded app; CardProfile writes every other key at once, and
## an inert save writes nothing). The run itself has no mid-run save to flush.
func backgrounded() -> void:
	if touch != null:
		touch.release_all()
	if mobile != null:
		mobile.set_open(false)
	for board: Variant in [settings, controls]:
		if is_instance_valid(board):
			var values := {}
			for key: String in board.get(&"touched"):
				values[key] = SettingsBoard.value_of(key)
			if not values.is_empty():
				CardProfile.store_many(values)
	if ended == &"" and card != null and not get_tree().paused and not is_instance_valid(title) and not is_instance_valid(hub):
		open_menu()


## The controls card over the room (opened from the start screen, or before the first tutorial room).
func open_controls() -> void:
	if is_instance_valid(controls):
		return
	controls_seen = true
	Sound.ui(&"ui_open")   # M140
	controls = ControlsCard.new()
	controls.name = "Controls"
	controls.position = menu_at(Vector2(ControlsCard.W, ControlsCard.H + 9))
	controls.z_index = 54
	controls.closed.connect(close_controls)
	_ui.add_child(controls)
	RunState.set_pause(CONTROLS_PAUSE, true)


func close_controls() -> void:
	if is_instance_valid(controls):
		# M141: the CONTROLLER page's settings go to the save in one write, as SETTINGS' do.
		var values := {}
		for key: String in controls.touched:
			values[key] = Settings.get_value(key)
		if not values.is_empty():
			CardProfile.store_many(values)
		controls.queue_free()
	controls = null
	RunState.set_pause(CONTROLS_PAUSE, false)


# --- M117.4: the LINKS chart ---------------------------------------------------------------------

## True when the passives bar's LINKS button shows at `ui` (the art frame's px). Polish (owner
## 2026-12-16): the button, right of the bar, replaced a click on the bar itself.
func bar_hit(ui: Vector2) -> bool:
	return buff_bar != null and buff_bar.visible and buff_bar.button_rect().has_point(ui)


## The chart may open now: in a run or the tutorial, nothing else over the room, nothing paused.
func links_ok() -> bool:
	return ended == &"" and card != null and not is_instance_valid(links_chart) and not terminal.is_open \
			and panels.mode == &"" and not get_tree().paused and buff_bar != null and buff_bar.visible


## `event` asks for the chart: Tab (`patch_history`), or a left press on the LINKS button.
func links_wanted(event: InputEvent) -> bool:
	if not links_ok():
		return false
	if event is InputEventKey and event.is_action_pressed(&"patch_history") and not (event as InputEventKey).echo:
		return true
	var click := event as InputEventMouseButton
	return click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT \
			and bar_hit((click.position - _ui.position) / k)


## The chart over the paused run, on the page last seen. It keeps whole screen px where it can:
## 640 x 360 at the biggest whole scale the frame holds (cs = s / k art px per chart px), centred;
## when that would leave it under LINKS_FILL of the frame (a 1068 x 600 window: 1x), it fills the
## frame instead, at an uneven scale.
const LINKS_FILL := 0.75
func open_links() -> void:
	if is_instance_valid(links_chart):
		return
	links_chart = LinksChart.new()
	links_chart.name = "LinksChart"
	Sound.ui(&"ui_open")   # M140
	links_chart.build = BUILD   # M118: CODEX's rev line
	links_chart.calm = SaveGame.reduce_flashing()
	var cs := fit_full(links_chart, Vector2(KitLinks.W, KitLinks.H))
	links_chart.frame = Rect2(-links_chart.position / cs, Vector2(art) / cs)
	if mobile != null:
		# A phone's frame is placed for the room, not the screen: the chart is centred on the screen
		# and its dim covers all of it.
		var screen := Rect2(-frame_rect().position / k, Vector2(Mobile.view(get_tree().root)) / k)   # in the frame's art px
		links_chart.position = ((screen.get_center() - Vector2(KitLinks.W, KitLinks.H) * cs / 2.0) * k).floor() / k
		links_chart.frame = Rect2((screen.position - links_chart.position) / cs, screen.size / cs)
	links_chart.bar = Rect2((buff_bar.position - links_chart.position) / cs, Vector2(buff_bar.size()) / cs)
	links_chart.z_index = 54
	links_chart.closed.connect(close_links)
	_ui.add_child(links_chart)
	if coach != null:
		coach.done("tab")   # Polish (owner 2026-12-16): the button's badge goes for good
	RunState.set_pause(LINKS_PAUSE, true)


## M118: `node`, `full` art px, scaled and centred on the frame as the LINKS chart is; its scale.
func fit_full(node: Node2D, full: Vector2) -> float:
	var fit := minf(art.x * k / full.x, art.y * k / full.y)
	var s := floorf(fit)
	var cs := s / k if s >= 1.0 and s / fit >= LINKS_FILL else fit / k
	node.scale = Vector2(cs, cs)
	node.position = (((Vector2(art) - full * cs) * k / 2.0).floor() / k)
	return cs


# --- M118: the Patch Notes board and WHAT'S NEW ----------------------------------------------------

## The secret combos for the hub's PATCH NOTES tag: found, in all, NEW (found, not yet on the board).
static func combo_counts() -> Vector3i:
	var names := {}
	for row: Array in CardCombos.TABLE:
		names[String(row[0])] = true
	var got := 0
	for n: String in CardProfile.found("combos"):
		got += 1 if names.has(n) else 0
	var fresh := 0
	for n: String in CardProfile.fresh_combos():
		fresh += 1 if names.has(n) else 0
	return Vector3i(got, names.size(), fresh)


## The board over the hub (the robot is in its folder), as big as the LINKS chart.
func open_patch_board() -> void:
	if is_instance_valid(patch_board):
		return
	patch_board = PatchBoard.new()
	patch_board.name = "PatchBoard"
	patch_board.calm = SaveGame.reduce_flashing()
	patch_board.keyl = PatchBoard.q_label()
	patch_board.quiet = reveal_due   # M151: the reveal has its own sounds
	patch_board.setup(BUILD)
	var cs := fit_full(patch_board, Vector2(KitBoard.W, KitBoard.H))
	patch_board.frame = Rect2(-patch_board.position / cs, Vector2(art) / cs)
	if reveal_due:   # M151: HUB after a run that found new combos: they link one by one, out of the folder
		reveal_due = false
		var from := Rect2()
		for i in CardHub.ICONS.size():
			if is_instance_valid(hub) and String(CardHub.ICONS[i].id) == CardHub.PATCH_NOTES:
				var r := hub.icon_rect(i)
				from = Rect2((hub.position + r.position - patch_board.position) / cs, r.size / cs)
		if not patch_board.start_reveal(CardProfile.fresh_combos(), from):
			Sound.ui(&"codex_new")   # none to link after all: the board as it opens today
	patch_board.z_index = 54
	patch_board.closed.connect(close_patch_board)
	_ui.add_child(patch_board)
	RunState.set_pause(BOARD_PAUSE, true)


## The board closed: its NEW flags are spent (the save), the robot steps out of the folder.
func close_patch_board() -> void:
	if is_instance_valid(patch_board):
		patch_board.queue_free()
	patch_board = null
	RunState.set_pause(BOARD_PAUSE, false)
	CardProfile.mark_combos_seen()
	if is_instance_valid(hub):
		hub.board_closed(combo_counts())


## M126: the permanent upgrades on this run, once, at its start (a real run only): EXPANSION BAY's
## 5th bay, BACKUP SAVE's revive, STARTER KIT's chips and GUN LOCKER's guns on the first room's
## floor (take one: the others go). Without upgrades nothing is drawn or changed (the card hash).
func apply_upgrades() -> void:
	if upgrades_on or tutorial != null or training != null or card == null:
		return
	upgrades_on = true
	if CardUpgrades.level(CardUpgrades.BAY) >= 0 and card.size() < Tuning.card_slots + 1:
		card.slots.resize(Tuning.card_slots + 1)
		tower.set_units(card.size())
	backup_left = CardUpgrades.level(CardUpgrades.BACKUP) >= 0
	var said: Array[String] = []
	var kit := CardUpgrades.level(CardUpgrades.KIT)
	if kit >= 0:
		_starter_kit(kit)
		said.append("A MODULE")
	locker = CardUpgrades.level(CardUpgrades.GUN)
	if locker >= 0:
		_gun_locker(locker)
		said.append("A GUN")
	if not said.is_empty():
		perch.say("WORKSHOP PARTS: TAKE %s." % " AND ".join(said))


## STARTER KIT: 2 chips (V1.0 and OC: 3) not on the card, drawn on pick_rng, on the floor over the
## player; OC deals them at V1.0. One taken scraps the others (the recompile's way).
func _starter_kit(lv: int) -> void:
	var pool: Array[String] = []
	for id in CardUpgrades.kit_pool():
		if not card.has(id):
			pool.append(id)
	var n := mini(CardUpgrades.KIT_CHOICES[clampi(lv, 0, 2)], pool.size())
	var c := StageRoom.floor_rect().get_center()
	for i in n:
		var id: String = pool.pop_at(RunState.pick_rng.randi_range(0, pool.size() - 1))
		var spot := free_spot(c + Vector2((i - (n - 1) / 2.0) * 96.0, -96.0))
		drop_at(id, here(), CardModule.ONE if lv >= 2 else 0, spot, Vector2.ZERO, true)
		dropped.back()["reroll"] = STARTER


## GUN LOCKER: the common guns the hand lacks under the player (OC: and a rare one, drawn on
## pick_rng). V0.1: the one taken replaces the pistol; V1.0: it goes in the holster beside it.
func _gun_locker(lv: int) -> void:
	var ids: Array[String] = []
	for id in CardUpgrades.common_guns():
		if loadout().held(StringName(id)) == null:
			ids.append(id)
	if lv >= 2:
		ids.append(CardUpgrades.RARE_GUNS[RunState.pick_rng.randi_range(0, CardUpgrades.RARE_GUNS.size() - 1)])
	var c := StageRoom.floor_rect().get_center()
	for i in ids.size():
		var spot := free_spot(c + Vector2((i - (ids.size() - 1) / 2.0) * 110.0, 108.0))
		floor_guns.place(ids[i], here(), spot)
		floor_guns.guns.back()["starter"] = true


## A GUN LOCKER gun taken: V0.1 swaps it for the starting pistol (the pistol is gone, not dropped);
## V1.0 and OC put it in the free holster slot. True when it is in the hand.
## M145.2: any other hand (the pistol already swapped, the Katana's blade, a full holster, the gun
## already held) takes it as a floor gun (hand_gun): the gun it replaces drops at `spot`, the
## blade keeps its slot.
func take_starter_gun(id: String, spot := Vector2.INF) -> bool:
	var lo := loadout()
	var def := WeaponDB.get_weapon(StringName(id))
	if lo == null or def == null:
		return false
	var at := lo.active
	var pistol := -1   # V0.1: the run's starting pistol's slot (the one in hand first)
	for i in lo.slots.size():
		if lo.slots[i].def.id == lo.start_id and not CardGuns.is_blade(lo.slots[i]) and (pistol < 0 or i == at):
			pistol = i
	if lo.held(StringName(id)) == null and locker >= 1 and not lo.hand_full():
		lo.slots.append(Weapon.new(def, 1, lo.curve))
		at = lo.slots.size() - 1
		lo.select_slot(at)
	elif lo.held(StringName(id)) == null and locker == 0 and pistol >= 0:
		at = pistol
		if not lo.replace_slot(at, StringName(id), 1):
			return false
	else:
		if spot == Vector2.INF and is_instance_valid(player):
			spot = player.global_position
		return hand_gun(id, null, spot) != null
	tower.stamp(at)
	EventBus.weapon_changed.emit(lo.current().def.id, lo.current().rank)
	return true


## M126: `n` BYTES for the workshop, from a real run only (not the tutorial, not the training ground).
func earn_bytes(n: int) -> void:
	if tutorial != null or training != null or n <= 0:
		return
	CardProfile.earn(n)
	bytes_run += n


## M126: the UPGRADES workshop over the hub (the robot is in its folder), fitted like the board.
func open_workshop() -> void:
	if is_instance_valid(workshop):
		return
	workshop = CardWorkshop.new()
	workshop.name = "Workshop"
	workshop.calm = SaveGame.reduce_flashing()
	var cs := fit_full(workshop, Vector2(CardWorkshop.W, CardWorkshop.H))
	workshop.frame = Rect2(-workshop.position / cs, Vector2(art) / cs)
	workshop.z_index = 54
	workshop.closed.connect(close_workshop)
	_ui.add_child(workshop)
	CardProfile.mark_workshop_seen()   # M146: UPGRADES' NEW tag goes (the 5th bay came with the save: no gift)
	RunState.set_pause(BOARD_PAUSE, true)


## The workshop closed: the robot steps out of UPGRADES with the BYTES left.
func close_workshop() -> void:
	if is_instance_valid(workshop):
		workshop.queue_free()
	workshop = null
	RunState.set_pause(BOARD_PAUSE, false)
	if is_instance_valid(hub):
		hub.workshop_due = not CardProfile.workshop_seen
		hub.board_closed(combo_counts(), CardProfile.bytes)
	if is_instance_valid(title) and not CardProfile.hub_locked():
		title.ids = CardTitle.IDS   # M139.1: the first steps are done: the whole start screen again


## WHAT'S NEW over the title (or whatever is up), centred.
func open_whats_new() -> void:
	if is_instance_valid(whats_new):
		return
	whats_new = WhatsNew.new()
	whats_new.name = "WhatsNew"
	Sound.ui(&"whats_new")   # M140: the card pops
	whats_new.build = BUILD
	whats_new.position = menu_at(Vector2(WhatsNew.size()))
	whats_new.frame = Rect2(-whats_new.position, Vector2(art))
	whats_new.calm = SaveGame.reduce_flashing()
	if is_instance_valid(title) and title.scene != null and not title.zoomed:
		whats_new.note = Rect2(title.position + title.note_rect().position - whats_new.position, title.note_rect().size)
	whats_new.z_index = 55
	whats_new.closed.connect(close_whats_new)
	_ui.add_child(whats_new)
	RunState.set_pause(NEWS_PAUSE, true)


func close_whats_new() -> void:
	if is_instance_valid(whats_new):
		if whats_new.landed and is_instance_valid(title) and title.scene != null:
			title.scene.bump_note()   # M118: back in the sticky note
		whats_new.queue_free()
	whats_new = null
	RunState.set_pause(NEWS_PAUSE, false)


func close_links() -> void:
	if is_instance_valid(links_chart):
		if links_chart.codex_seen:
			CardProfile.mark_combos_seen()   # M118: CODEX was seen: its NEW flags are spent
		links_chart.queue_free()
	links_chart = null
	RunState.set_pause(LINKS_PAUSE, false)


## The end screen's lines: the run's summary (M71c: rooms, kills, bits, modules, time).
func end_rows() -> Array:
	var sum := summary()
	var secs := int(sum["seconds"])
	# M110b: the last boss by its name (it was "ROOT PATCHED" while ROOT ended the run).
	var head: Array = ["%s PATCHED" % KitStage.boss_title(stage_no)] if shipped and ended == &"clean" else []
	return head + ["ROOMS CLEANED %d" % int(sum["rooms"]), "BUGS REMOVED %d" % int(sum["kills"]), "BITS FOUND %d" % int(sum["bits"]),
		"BYTES EARNED %d" % bytes_run,   # M126: for the UPGRADES workshop
		"TIME %d:%02d" % [secs / 60, secs % 60], "MODULES %d" % (sum["modules"] as Array).size()] + ([] if Mobile.is_mobile() else ["", "SPACE: HUB", "ENTER: RUN AGAIN"])


## M113 (owner 2026-12-10): the passives the run ended with, for the end screen: the buff bar's
## lasting chips (secret combos and links, not the timed buffs), [{kind, name, src, n, lv}].
func end_passives() -> Array:
	var out: Array = []
	if buff_bar == null:
		return out
	for c: Dictionary in buff_bar.chips:
		if String(c["kind"]) == "timed":
			continue
		out.append({"kind": String(c["kind"]), "name": String(c["name"]), "src": String(c["src"]), "n": int(c.get("n", 1)),
			"lv": BuffBar.level_of(c, buff_bar.extras)})
	return out


## M113: one passive of the end screen: the armory's PASSIVES slot over its LV plate (a dash: no
## LINK BOOST bought).
static func end_passive(p: Dictionary) -> KitBuf:
	var kind := String(p["kind"])
	var src := String(p["src"])
	var g := KitBuf.new(KitTerm.PASSIVE_SLOT, KitTerm.PASSIVE_SLOT_H + 1 + KitTerm.PASSIVE_LEVEL_H)
	var tones: Array = KitArt.ramp("bone") if kind == "secret" or src == "" else KitStates.ramp(src, CardModules.tag_of(src))
	g.blit(KitTerm.passive_slot(BuffBar.glyph_of(kind, String(p["name"])), tones, BuffBar.rim_of(kind, src), -1.0, false, kind,
		int(p["n"]), int(p["lv"]) > 0), 0, 0)
	g.blit(KitTerm.passive_level(int(p["lv"])), 0, KitTerm.PASSIVE_SLOT_H + 1)
	return g


func _draw_end() -> void:
	if ended != &"" and is_instance_valid(end_card):
		# M144: the report window (EndCard) draws itself; the room dims under it as before.
		_end.draw_rect(Rect2(Vector2(room_at), Vector2(StageRoom.art_size())), KitArt.alpha(KitArt.c("ink", 0), 0.55))
		return
	var paused := ended == &""
	var title := "PAUSED" if paused else ("V1.0 SHIPPED" if shipped and ended == &"clean" else ("STAGE CLEAN" if ended == &"clean" else "CRASHED"))
	var sum := summary()
	var mods: Array = sum["modules"]
	var rows: Array = (["TAP RESUME TO GO ON"] if Mobile.is_mobile() else ["ESC TO GO ON", "ALT+F4 TO QUIT"]) if paused else end_rows()
	var pas: Array = [] if paused else end_passives()
	var chips := 0 if paused or mods.is_empty() else KitCard.CHIP.y + 8
	var pas_h := KitTerm.PASSIVE_SLOT_H + KitTerm.PASSIVE_LEVEL_H + 9   # M113: the passives' row
	var pas_step := KitTerm.PASSIVE_SLOT + 3
	var w := maxi(170, pas.size() * pas_step + 17)
	var h := 34 + rows.size() * 10 + chips + (pas_h if not pas.is_empty() else 0)
	var buf := KitArt.tex_of("end|%s|%s|%s|%s|%s" % [title, str(rows), str(mods), str(card.states()), str(pas)], func() -> KitBuf:
		var b := KitBuf.new(w + 3, h + 3)
		b.tint(3, 3, w, h, KitArt.SHADE)
		KitArt.panel(b, 0, 0, w, h, "plum")
		KitArt.text(b, title, (w - KitArt.text_width(title, true)) / 2, 8, KitArt.c("gold", 4), true, null, KitArt.ink())
		var y := 28
		for i in rows.size():
			if chips > 0 and String(rows[i]) == "":
				# The modules the run ended with, as their chips.
				var x := (w - mods.size() * (KitCard.CHIP.x + 4) + 4) / 2
				for id: String in mods:
					var st := card.module(id).state if card.module(id) != null else 0
					b.blit(KitCard.chip(id, CardModules.tag_of(id), st).outlined(KitArt.ink()), x - 1, y + 1)
					x += KitCard.CHIP.x + 4
				y += chips
			if not pas.is_empty() and String(rows[i]) == "":
				# M113: the passives beside them, each over its level plate.
				var px := (w - pas.size() * pas_step + 3) / 2
				for p: Dictionary in pas:
					b.blit(end_passive(p), px, y + 1)
					px += pas_step
				y += pas_h
			KitArt.text(b, String(rows[i]), (w - KitArt.text_width(String(rows[i]))) / 2, y, KitArt.c("bone", 4))
			y += 10
		return b)
	_end.draw_rect(Rect2(Vector2(room_at), Vector2(StageRoom.art_size())), KitArt.alpha(KitArt.c("ink", 0), 0.55))
	_end.draw_texture(buf, Vector2(TOWER_W + (art.x - TOWER_W - w) / 2, (art.y - h) / 2))


# --- what the run reacts to ------------------------------------------------------------------

## Every body gets the kit's look as it enters the world; enemies also stop at the doors.
func _dress(entity: Node) -> void:
	if not (entity is Node2D) or entity.has_node(^"Kit"):
		return
	if entity is Pickup and _late_drop(entity as Pickup):
		return
	if entity is Pickup and (entity as Pickup).weapon_id in [KEY, STAGE_KEY]:
		entity.remove_from_group(Pickup.GEM_GROUP)   # M87 review: Level-up's gem cap never merges a key away
	var kind := StringName(entity.get(&"kind")) if entity.get(&"kind") != null else &""
	var actor := KitActor.new()
	actor.name = "Kit"
	match kind:
		&"player":
			actor.mode = &"player"
			actor.look = "player"
		&"enemy":
			actor.look = CardFoes.look_of(entity)
			(entity as CollisionObject2D).collision_mask |= CardFoes.PLUG_LAYER
			if int(entity.get(&"generation")) > 0:
				actor.px = 2.0
			if entity.get(&"kit_hit") != null:
				actor.hit = entity.get(&"kit_hit")
			if entity.get(&"kit_ground") != null:
				actor.ground = float(entity.get(&"kit_ground"))   # M112a: a body drawn round its middle (the NULL hole)
			actor.bar = entity.get(&"kit_bar") == true
			actor.ghost = entity.get(&"kit_ghost") == true   # M81b: ROOT's echoes
			if entity.get(&"card_boss") == true:
				boss = entity
				_boss_seen = 0
				_boss_phase = 1
		&"player_projectile":
			actor.mode = &"shot"
			actor.look = "bolt"   # M149: a gold bolt with a stepped trail (the new guns keep their looks)
		&"enemy_projectile":
			actor.mode = &"shot"
			actor.look = "orb"    # M149: a ringed orb (a boss's heavy shot: the bigger one)
		&"pickup":
			actor.mode = &"pickup"
			actor.look = "heart" if StringName(entity.get(&"pickup_kind")) == &"heal" else "bit"
			if actor.look == "bit" and StringName(entity.get(&"weapon_id")) == KEY:
				actor.look = "keycard"
			elif actor.look == "bit" and StringName(entity.get(&"weapon_id")) == STAGE_KEY:
				actor.look = KitStage.STAGE_KEY   # M85
			elif actor.look == "bit" and is_link_chip(StringName(entity.get(&"weapon_id"))):
				actor.look = "linkchip_" + link_chip_colour(StringName(entity.get(&"weapon_id")))   # M102
			elif actor.look == "bit" and StringName(entity.get(&"weapon_id")) != BIT:
				actor.look = "xp"   # a Level-up gem
			actor.ground = 6.0
		_:
			actor.free()
			return
	var shape := _half_height(entity)
	if shape > 0.0 and kind != &"pickup":
		actor.ground = shape
	if entity.get(&"kit_ground") != null:
		actor.ground = float(entity.get(&"kit_ground"))
	(entity as CanvasItem).self_modulate.a = 0.0
	var visual := entity.get_node_or_null(^"Visual") as CanvasItem
	if visual != null:
		visual.self_modulate.a = 0.0
	if kind == &"player":
		var aim := entity.get_node_or_null(^"Aim") as CanvasItem
		if aim != null:
			aim.modulate.a = 0.0   # the player script rewrites `visible` every frame
	entity.add_child(actor)
	if kind == &"enemy" and card != null:
		card.each(&"on_enemy_spawned", [entity])
		if hotfix != null:
			hotfix.on_enemy_spawned(entity)   # M137


static func _half_height(entity: Node) -> float:
	for c in entity.get_children():
		if c is CollisionShape2D and (c as CollisionShape2D).shape is RectangleShape2D:
			return ((c as CollisionShape2D).shape as RectangleShape2D).size.y / 2.0
		if c is CollisionShape2D and (c as CollisionShape2D).shape is CircleShape2D:
			return ((c as CollisionShape2D).shape as CircleShape2D).radius
	return 0.0


func _on_enemy_killed(enemy: Node, info: RefCounted) -> void:
	kills += 1
	if enemy.has_meta(SPAWN_KEY) and stage != null and not room().cleared:
		room().killed[String(enemy.get_meta(SPAWN_KEY))] = true   # M97: it stays dead
	if enemy.get(&"card_boss") != true and enemy.get(&"card_elite") != true and enemy.get(&"card_no_bits") != true:
		var look := CardFoes.look_of(enemy)
		tally[look] = int(tally.get(look, 0)) + 1
	if info is DamageInfo and (info as DamageInfo).faction == &"player":
		card.each(&"on_kill", [enemy, info])
		hotfix.on_kill(enemy)   # M137: TRADE "bits"
		quantize.on_kill(enemy)   # M138: the combo's bits
	card.each(&"on_enemy_died", [enemy])
	var at := (enemy as Node2D).global_position if enemy is Node2D else Vector2.ZERO
	last_kill_at = at
	if restore != null:
		restore.on_kill(enemy, at)   # M159d: its deleted file
	var inside := StageRoom.floor_rect().grow(-12.0)
	# M143: what it leaves on the floor, at its feet (kept for the stage; no stream).
	room_view.mark_kill(at + Vector2(0, _feet(enemy)), FloorMarks.kind_for(CardFoes.look_of(enemy), enemy.get(&"card_boss") == true,
			enemy.get(&"card_elite") == true), CardFoes.look_of(enemy))
	if enemy.get(&"card_boss") == true:
		_boss_down(enemy as Node2D)
		return
	# M145: an elite's or a champion's kill stops the world a moment (a gold ring where it fell); a
	# heavy blast's kill a shorter one.
	if enemy.get(&"card_elite") == true or enemy.has_meta(&"card_champion"):
		kill_stop(Tuning.card_elite_kill_stop)
		if not SaveGame.reduce_flashing():
			KitFx.ring(world, at, 14, "gold")
	elif heavy_blast_kill(info):
		kill_stop(Tuning.card_heavy_kill_stop)
	room_view.light_kill(at)   # M124: its pulse runs along the nearest bus to its door
	_kill_shake_at = Time.get_ticks_msec()
	KitFx.play(world, "fx_poof", at, 10.0)
	if enemy.get(&"card_elite") == true:
		# The elite: more bits in a ring, and the boss key card where it fell. No stream.
		# M76: a stage can hold two elites (the Path module deals one): the first one down drops
		# the key card, the other one a bigger ring of bits instead.
		var ring := Tuning.card_elite_bits
		if enemy.has_meta(CardFoes.NO_KEY) and stage.keys_needed > 0:
			# M129 DOUBLE OR NOTHING: the cache's elite carries no stage key either: bits only.
			ring = Tuning.card_path_elite_bits
			perch.say("NO KEY ON THAT ONE. BITS.", KitArt.BLOB_HAPPY)
		elif stage.keys_needed > 0:
			# M85: the KEY STAGE: each epic drops a stage key where it fell (no key card here).
			keys_dropped += 1
			_drop_stage_key(_clamp(at, inside.grow(-24.0)))
			perch.say("A KEY! %d OF %d." % [mini(keys_dropped, stage.keys_needed), stage.keys_needed], KitArt.BLOB_SURPRISED)
		elif enemy.has_meta(CardFoes.NO_KEY):
			# M112b: the earlier stage's elite beside THE LINTER carries no key card: bits only.
			ring = Tuning.card_path_elite_bits
			perch.say("NO KEY ON THAT ONE.\nTHE LINTER HOLDS IT." if key == &"none" else "NO KEY ON THAT ONE. BITS.", KitArt.BLOB_HAPPY)
		elif key == &"none":
			key = &"floor"
			key_room = current
			key_spot = _clamp(at, inside.grow(-24.0))
			_drop_key(key_spot)
			perch.say("A KEY CARD.", KitArt.BLOB_SURPRISED)
		else:
			ring = Tuning.card_path_elite_bits
			perch.say("NO KEY THIS TIME. BITS.", KitArt.BLOB_HAPPY)
		for i in ring:
			var a := TAU * i / maxf(1.0, ring)
			_drop(&"gem", _clamp(at + Vector2(cos(a), sin(a)) * 44.0, inside))
		# M77: now and then a gun on the floor (a luck draw on loot_rng; the gun on pick_rng).
		# M77e (owner playtest): its rarity is drawn by stage (it was always an epic).
		# M155: the armory sells no gun now: in the late stages the elite drops one more often and rarer.
		var late: Variant = Tuning.card_elite_late_weights.get(stage_no)
		if gun_chance(Tuning.card_elite_gun_chance if late == null else Tuning.card_elite_late_gun_chance, at):
			# M156.2: the elite's own line (its key, or why there is none) stays: the gun is on the floor.
			drop_gun(at, Vector2(0, 70), drop_weights() if late == null else (late as Array), true)
	if enemy.get(&"card_no_bits") == true:
		return   # M79a: a fork's thread drops nothing
	var hoard := int(enemy.get(&"heap_bits")) if enemy.get(&"heap_bits") != null else 0
	for i in hoard:
		# M79a: what a collector ate (x1.25), a mimic's cache: a ring of bits, no draw.
		var a := TAU * i / maxf(1.0, hoard)
		_drop(&"gem", _clamp(at + Vector2(cos(a), sin(a) * 0.7) * (34.0 + 10.0 * (i % 3)), inside))
	var per_kill := Tuning.card_bits_per_kill
	if stage.stage_no == 2 and kills % maxi(1, Tuning.card_s2_bits_every) == 0:
		per_kill += 1   # M79a: stage 2's bits x1.25, a fixed cycle
	elif stage.stage_no == 3 and kills % maxi(1, Tuning.card_s3_bits_every) == 0:
		per_kill += 1   # M81a: stage 3's bits x1.5, a fixed cycle
	elif stage.stage_no == 4 and kills % maxi(2, Tuning.card_s4_bits_skip) != 0:
		per_kill += 1   # M110a: stage 4's bits x1.75 (three kills in four), a fixed cycle
	elif stage.stage_no == 5 and kills % maxi(1, Tuning.card_s5_bits_every) == 0:
		per_kill += 1   # M111a: stage 5's bits x2.0 (one more bit every kill), as the cycles above count
	elif stage.stage_no == 6:
		# M112a: stage 6's bits x2.25: one more bit every kill and another on every fourth, fixed cycles.
		per_kill += (1 if kills % maxi(1, Tuning.card_s6_bits_every) == 0 else 0) + (1 if kills % maxi(1, Tuning.card_s6_bits_bonus) == 0 else 0)
	if enemy.has_meta(CardFoes.SHARE):
		per_kill = shared_bits(per_kill, float(enemy.get_meta(CardFoes.SHARE)))   # M84: Normal's crowd
	# M89 CHAOS ENGINE (Mutation snapped to Swarm): a share of each kill's bits, carried.
	_kill_bits_frac += per_kill * card.boost("kill_bits")
	var extra := floori(_kill_bits_frac)
	_kill_bits_frac -= extra
	per_kill += extra
	for i in per_kill:
		var off := Vector2(RunState.loot_rng.randf_range(-22.0, 22.0), RunState.loot_rng.randf_range(-16.0, 16.0))
		_drop(&"gem", _clamp(at + off, inside))
	if RunState.loot_rng.randf() < Tuning.card_heart_chance:
		_drop(&"heal", _clamp(at, inside))
	# M77d review: Lucky 7 evolved draws every kill's heart chance a second time, so it works with no
	# other module slotted; a hit drops one more heart (the red "7" pops there). A loot_rng draw
	# only while it is evolved. (The elite's epic stays single: overclocked it is always epic.)
	if luck_twice() and RunState.loot_rng.randf() < Tuning.card_heart_chance:
		luck_again(at)
		_drop(&"heal", _clamp(at + Vector2(18, 0), inside))


## M84 (Normal): a crowded room's common pays `per_kill` times its `share` of the room's bits, in
## whole bits; the fraction is carried to the next such kill (bits_carry), so a room's commons pay
## what its own commons pay on Easy (a stage's cycle of +1 bits aside). No draw.
func shared_bits(per_kill: int, share: float) -> int:
	bits_carry += per_kill * share
	var n := floori(bits_carry + 0.0001)
	bits_carry -= n
	return n


static func _clamp(p: Vector2, r: Rect2) -> Vector2:
	return Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))


func _drop(what: StringName, at: Vector2, id: StringName = &"") -> void:
	if training != null and (what == &"gem" or what == &"heal"):
		return   # M120.3 (owner 2026-12-13): the training ground's targets drop no bits and no hearts
	_serial += 1
	var wid := id if id != &"" else (BIT if what == &"gem" else &"")
	var p := RunState.spawn(PICKUP_SCENE, at, {&"pickup_kind": what, &"serial": _serial, &"weapon_id": wid})
	if p != null:
		p.set_meta(&"card_room", [stage_no, current])   # M79d: the room it fell in (it enters the tree deferred)


## M79d: pickup `p` was dropped in a room the player has walked out of in the same frame (it enters
## the tree deferred): it goes to that room's floor memory instead of this room (a stage left
## behind: it just goes). True when it went.
func _late_drop(p: Pickup) -> bool:
	if not p.has_meta(&"card_room"):
		return false
	var at: Array = p.get_meta(&"card_room")
	if int(at[0]) == stage_no and int(at[1]) == current and not (terminal != null and terminal.is_open):
		return false
	if int(at[0]) == stage_no:
		var kept: Array = floor_items.get(int(at[1]), [])
		kept.append({"kind": p.pickup_kind, "id": p.weapon_id, "value": p.value, "serial": p.serial, "age": p.age, "at": p.position})
		floor_items[int(at[1])] = kept
	p.remove_from_group(&"pickup")
	p.remove_from_group(&"entities")
	p.remove_from_group(Pickup.GEM_GROUP)
	p.visible = false
	p.process_mode = Node.PROCESS_MODE_DISABLED
	p.queue_free()
	return true


## M79d (owner playtest): the player walks out of room `room_index`: the pickups lying on its floor
## (bits, hearts; the key card keeps its own memory) go into floor_items, as they are: their spot,
## worth, serial and age (a heart's 14 s clock stops while the player is away). Nothing is drawn.
func _keep_floor(room_index: int) -> void:
	if terminal != null and terminal.is_open:
		return
	var kept: Array[Dictionary] = []
	for e in get_tree().get_nodes_in_group(&"pickup"):
		var p := e as Pickup
		if p == null or p.is_queued_for_deletion() or p.weapon_id == KEY:
			continue
		kept.append({"kind": p.pickup_kind, "id": p.weapon_id, "value": p.value, "serial": p.serial, "age": p.age,
			"at": p.position})
	if kept.is_empty():
		floor_items.erase(room_index)
	else:
		floor_items[room_index] = kept


## M79d: room `room_index` is shown: its kept pickups lie where they were. They are added now (not
## deferred), so a second walk-out in the same frame keeps them again; the room's memory is
## emptied, so nothing is restored twice.
func _restore_floor(room_index: int) -> void:
	var kept: Array = floor_items.get(room_index, [])
	floor_items.erase(room_index)
	if not is_instance_valid(RunState.world):
		return
	for d: Dictionary in kept:
		var p := PICKUP_SCENE.instantiate() as Pickup
		p.pickup_kind = d["kind"]
		p.weapon_id = d["id"]
		p.value = int(d["value"])
		p.serial = int(d["serial"])
		p.age = float(d["age"])
		p.position = d["at"]
		RunState.world.add_child(p)


## The key card on the floor (a pickup that never expires and flies to the player from close).
func _drop_key(at: Vector2) -> void:
	_key_room()
	_serial += 1
	RunState.spawn(PICKUP_SCENE, at, {&"pickup_kind": &"gem", &"serial": _serial, &"weapon_id": KEY})


## M85: a stage key on the floor (a gem that never expires; the room's floor memory keeps it if the
## player walks out first, as it keeps bits).
func _drop_stage_key(at: Vector2) -> void:
	_key_room()
	_serial += 1
	var p := RunState.spawn(PICKUP_SCENE, at, {&"pickup_kind": &"gem", &"serial": _serial, &"weapon_id": STAGE_KEY})
	if p != null:
		p.set_meta(&"card_room", [stage_no, current])


## M87 review (softlock): a key always lands. At the pickup cap (Tuning.hard_max_pickups, where
## RunState.spawn refuses) the oldest bit on the floor is banked as if picked up, making room. No draw.
func _key_room() -> void:
	if RunState.count(&"pickup") + RunState.pending_count(&"pickup") < Tuning.hard_max_pickups:
		return
	var oldest: Pickup = null
	for e in get_tree().get_nodes_in_group(&"pickup"):
		var p := e as Pickup
		if p != null and not p.is_queued_for_deletion() and p.weapon_id == BIT and (oldest == null or p.serial < oldest.serial):
			oldest = p
	if oldest == null:
		return
	if oldest.get_parent() != null:
		oldest.get_parent().remove_child(oldest)
	oldest.queue_free()
	bits += 1
	bits_found += 1


# --- M71c: the stage's ends ------------------------------------------------------------------

## The player pushes at a shut door. The boss door with the key card held: it takes the card and
## slides open (true). Anything else: the door shakes; the boss door also makes the key slot ask.
func try_door(side: String) -> bool:
	var r := room()
	var gate := stage.gate()
	var now := Time.get_ticks_msec()
	var is_gate := gate.size() == 2 and int(gate[0]) == r.index and String(gate[1]) == side and not stage.boss_open
	# M85: the KEY STAGE's armory door takes both stage keys and slides open.
	var is_keys := key_door(r) == side and not stage.keys_open
	if is_keys and keys >= stage.keys_needed:
		stage.keys_open = true
		room_view.set_door(side, "open", true)
		_door_hold = 0 if SaveGame.reduce_flashing() else now + RoomView.OPEN_MS
		hud.pop_key()
		perch.say("OPEN. THE ARMORY'S THROUGH THERE.", KitArt.BLOB_HAPPY)
		if not SaveGame.reduce_flashing():
			KitFx.play(world, "fx_glint", StageRoom.door_gap(side).get_center(), 12.0)
		return true
	if is_gate and key == &"held":
		key = &"used"
		stage.boss_open = true
		room_view.set_door(side, "open", true)
		_door_hold = 0 if SaveGame.reduce_flashing() else now + RoomView.OPEN_MS
		hud.pop_key()
		perch.say("OPEN. CAREFUL IN THERE.", KitArt.BLOB_SURPRISED)
		if not SaveGame.reduce_flashing():
			KitFx.play(world, "fx_glint", StageRoom.door_gap(side).get_center(), 12.0)
		return true
	if now - _bump_at < BUMP_MS:
		return false
	_bump_at = now
	locked_bumps += 1
	room_view.shake_door(side)
	if is_gate:
		hud.want_key()
		perch.say("LOCKED. FIND THE KEY CARD.")
	elif is_keys:
		hud.want_key()
		perch.say("LOCKED. KEYS %d/%d." % [keys, stage.keys_needed])
	elif side == sealed_side(r):
		perch.say("THE WEST WING'S DONE. EAST.")   # M147: the corridor is behind that door
	elif tutorial != null:
		tutorial.bump(side)
	return false


func station_near() -> bool:
	return is_instance_valid(station) and not station_used() and is_instance_valid(player) \
			and player.global_position.distance_to(station.position) <= Tuning.card_station_reach


## M76: the station of the room shown was used (the stage's own restore room: fountain_used;
## a RESTORE room the Path module dealt: Stage.stations_used).
func station_used() -> bool:
	return stage.fountain_used if current == stage.fountain else stage.stations_used.has(current)


## E at the restore station: Tuning.card_fountain_heal hearts (all of them), once a stage.
## Nothing missing: it refuses and stays lit. True when it healed.
## M76: a RESTORE room the Path module dealt heals Tuning.card_path_restore_hearts, once.
func use_station() -> bool:
	if station_used() or not is_instance_valid(station):
		return false
	var h := Component.find(player, Health) as Health
	var had := ceili(h.hp() - 0.001)
	var missing := roundi(h.max_hp()) - had
	if missing <= 0:
		station.refuse()
		perch.say("YOU ARE FINE. SAVE IT.")
		return false
	var own := current == stage.fountain
	var path := card.module("path")
	var mult := int(path.call(&"reward_mult", current)) if path != null and not own else 1   # M77d: Path evolved
	var heal := Tuning.card_pit_stop_hearts if pit_stop(room()) else Tuning.card_path_restore_hearts * mult   # M115
	var gave := mini(missing, Tuning.card_fountain_heal if own else heal)
	h.heal(float(gave))
	if own:
		stage.fountain_used = true
	else:
		stage.stations_used[current] = true
	station.use(gave)
	room_view.flow = false
	hud.refill(had)
	perch.say("ALL PATCHED UP.", KitArt.BLOB_HAPPY)
	return true


## The boss as the run watches it: its bar, the room's tiles tearing at each attack, the phase.
func _watch_boss() -> void:
	if not is_instance_valid(boss) or boss.is_queued_for_deletion():
		hud.boss_frac = -1.0
		return
	var h := Component.find(boss, Health) as Health
	hud.boss_frac = h.hp_ratio if h != null else 0.0
	hud.boss_mark = float(boss.get(&"phase_mark")) if boss.get(&"phase_mark") != null else Tuning.card_boss_phase2   # M79b: DEFRAG's 0.6
	var done: Array = boss.get(&"attacks_done")
	if done.size() > _boss_seen:
		_boss_seen = done.size()
		room_view.glitch()
	if int(boss.get(&"phase")) != _boss_phase:
		_boss_phase = int(boss.get(&"phase"))
		room_view.glitch()
		# M110b: a boss may name its own phase (`phase_line()`).
		perch.say(String(boss.call(&"phase_line")) if boss.has_method(&"phase_line") else "IT IS MUTATING!", KitArt.BLOB_SURPRISED)


## The boss died: what it called goes with it, its shots too; it glitches out (BossDeath), bits
## burst in a ring (no stream). The reward comes when it is gone. M74e: no hit-stop any more,
## and the free upgrade is an item now: the upgrade core lies where the boss died.
func _boss_down(body: Node2D) -> void:
	kill_stop(Tuning.card_boss_kill_stop)   # M145: before its death plays
	boss_dead = true
	boss = null
	hud.boss_frac = -1.0
	var at := body.global_position.round()
	# M81c: the last boss: the run ends as v1.0. M110a: "last" is the boss of the run's last stage
	# (Tuning.card_stages), no longer ROOT by name: with a stage after THE KERNEL in the run, ROOT
	# dies as DEFRAG does (a core, an epic, its module, the teleporter to the armory).
	var final := stage_no >= last_stage() and stage.keys_needed == 0 and tutorial == null
	var inside0 := StageRoom.floor_rect().grow(-12.0)
	for group: StringName in [&"enemy", &"enemy_projectile"]:
		for e in get_tree().get_nodes_in_group(group):
			if e == body or e.is_queued_for_deletion():
				continue
			if group == &"enemy" and e is Node2D:
				KitFx.play(world, "fx_poof", (e as Node2D).global_position, 10.0)
				if e.get(&"heap_kind") == "ghost":
					_drop(&"gem", _clamp((e as Node2D).global_position, inside0))   # the echoes turn to bits
			if e.get_parent() != null:
				e.get_parent().remove_child(e)
			e.queue_free()
	var inside := StageRoom.floor_rect().grow(-12.0)
	for i in Tuning.card_boss_bits:
		var a := TAU * i / maxf(1.0, Tuning.card_boss_bits)
		var reach := Tuning.card_bits_boss_burst_r * (1.0 if i % 2 == 0 else 0.6)
		_drop(&"gem", _clamp(at + Vector2(cos(a), sin(a) * 0.7) * reach, inside))
	room_view.glitch()
	boss_fall()   # M143: the flash, the slow-motion, the shake
	var gone := BossDeath.new()
	gone.name = "BossDeath"
	gone.tex = KitArt.tex(String(body.get(&"card_look")), 0)
	if body.has_method(&"end_look") and (final or body is RootBoss):
		# M81c: the label reads 0000, the eye closes and the card ejects like a chip (scaled up).
		# M110b: any last boss with an `end_look` ends the run this way (VSYNC.SYS: its screen
		# off); ROOT keeps the beat as a mid-run boss, and then the run goes on.
		gone.tex = KitArt.tex(String(body.call(&"end_look")), 0)
		gone.eject = true
	if final:
		shipped = true
		earn_bytes(CardUpgrades.BYTES_STAGE + CardUpgrades.BYTES_WIN)   # M126: the last stage, and the win
		perch.say("PATCHED. ...SHIP IT.", KitArt.BLOB_HAPPY)
	var size := gone.tex.get_size() * WORLD_PX
	gone.origin = Vector2(-roundf(size.x / 2.0), float(body.get(&"kit_ground")) - size.y + WORLD_PX)
	gone.position = at
	gone.done.connect(_on_boss_gone)
	world.add_child(gone)
	if final or tutorial != null:
		return   # no core, no epic, no module offer: the v1.0 run end follows (M117: or the tutorial's door)
	_boss_at = at   # M106.1: its module pops out of here once the death plays
	# M74e (owner playtest): the boss drops an upgrade core; walking onto it upgrades a module.
	drop_core(at)
	if Tuning.card_boss_epic:
		drop_epic(at, Vector2(0, 110))   # M77: and an epic gun the hand lacks


func _on_boss_gone() -> void:
	_death_done = true
	_boss_kick_at = Time.get_ticks_msec()   # M143: the glitch-out ends with a small kick
	if boss_flash != null:
		boss_flash.flash(0.4)
	if shipped:
		_finish(&"clean")   # M81c: ROOT ejected: the run ends as v1.0, no offer
		return
	if ended == &"" and room().kind == StageRoom.BOSS:
		_reward()


## The boss's reward: one module the card does not hold, drawn once from RunState.pick_rng.
## It floats in the arena until it is taken (walking out leaves it there).
func _reward() -> void:
	if not boss_dead or reward_taken or shipped:
		return
	if reward == "":
		var roll := RunState.pick_rng.randi_range(0, 9999)
		var cands := _unslotted()
		if cands.is_empty():
			reward_taken = true
			return
		reward = cands[roll % cands.size()]
	elif card.has(reward):
		var left := _unslotted()   # slotted since (the F1 aid): the next one, no draw
		if left.is_empty():
			reward_taken = true
			return
		reward = left[0]
	if _death_done and offer.is_empty():
		# M106.1 (owner playtest 2026-12-09: "boss defeat should pop a random module instead of the
		# mascot throwing it"): the module pops out of the boss's body and lands on the floor beside
		# its core, a floor chip like a carrier's (no reject).
		reward_taken = true
		var spot := (_boss_at + Vector2(0, -110)).clamp(StageRoom.floor_rect().grow(-48.0).position, StageRoom.floor_rect().grow(-48.0).end).round()
		drop_at(reward, current, 0, spot, Vector2(room_at) + ((_boss_at - Vector2(0, 40)) / WORLD_PX).round())
		perch.say("IT DROPPED A MODULE!", KitArt.BLOB_HAPPY)


## Module ids the card does not hold, sorted as Strings.
func _unslotted() -> Array[String]:
	var out: Array[String] = []
	for id in CardModules.ids():
		if not card.has(id):
			out.append(String(id))
	out.sort()
	return out


## M84: the held guns spend no round (`on`: the armory) or spend as always.
func free_ammo(on: bool) -> void:
	if not is_instance_valid(player):
		return
	for w in loadout().slots:
		w.card_free = on


## M84: the target dummy on the armory's floor, between where the player comes in and the upgrade
## machine (art px, the armory's origin is the room's).
func _place_dummy() -> void:
	if is_instance_valid(dummy):
		dummy.queue_free()
	dummy = TargetDummy.new()
	dummy.name = "TargetDummy"
	dummy.game = self
	dummy.position = dummy_spot()
	world.add_child(dummy)


## M84: where the dummy stands (world px): halfway from the armory's entry to its machine, a little
## below the entry's line.
func dummy_spot() -> Vector2:
	var sz := terminal.size
	var x := (KitTerm.entry_at(sz.x, sz.y).x + KitTerm.machine_at(sz.x).x) / 2.0
	var y := KitTerm.WALL_H + (sz.y - KitTerm.WALL_H) * 0.62
	return (Vector2(x, y) * WORLD_PX).round()


## Through the boss room's far door: the diagnostic terminal (the run waits behind it).
func open_terminal() -> void:
	if terminal.is_open or ended != &"":
		return
	_show_offer({})
	# M74b: the armory is a room the player walks in, nothing paused: the last room's leftovers
	# go, its walls with it; the HUD (the map, the boss bar) is hidden. M84 (owner 2026-12-05): a
	# test range: the gun fires and swaps here, at the target dummy, with no round spent.
	for group: StringName in [&"enemy", &"player_projectile", &"enemy_projectile", &"pickup"]:
		for e in get_tree().get_nodes_in_group(group):
			if e.get_parent() != null:
				e.get_parent().remove_child(e)
			e.queue_free()
	if is_instance_valid(station):
		station.queue_free()
	station = null
	if is_instance_valid(tele_view):
		tele_view.queue_free()   # M89.2: the teleporter stays in the boss room
	tele_view = null
	if mimic_view != null:
		mimic_view.queue_free()
		mimic_view = null
	if heap_marks != null:
		heap_marks.pops.clear()   # M79a: a leak's pops stay in their room
	_end_gravity()
	room_view.hide_room()
	hud.visible = false
	if gun_fx != null:
		gun_fx.clear()
	# M116: the KEY STAGE's armory is behind a door (an airlock shuts behind the player); a boss
	# room's teleporter sets them down in the middle of the floor.
	var walked := stage != null and stage.keys_needed > 0
	terminal.open(self, RunState.pick_rng, stage_no, walked)
	player.global_position = terminal.entry_world()
	player.velocity = Vector2.ZERO
	_wipe(STAGE_WIPE, true)
	if not walked:
		_warp_in(STAGE_WIPE * 0.6)
	free_ammo(true)
	_place_dummy()
	_show_drops()
	if floor_guns != null:
		floor_guns.show_room()   # M77c: the room's guns go; the armory's (bought) show
	# M110b (v21 stages_design.md 1): what the mascot says in the armory before a stage past THE KERNEL.
	var deeper: String = ARMORY_LINES.get(stage_no + 1, "")
	perch.say(deeper if deeper != "" else "THE ARMORY. SHOP, THEN TAKE THE TELEPORTER.", KitArt.BLOB_SURPRISED if deeper != "" else -1)
	if coach != null:
		coach.on_armory()   # M146.1: the first armory's coach line (after this one)


## M116: the armory's exit is a teleporter booth: standing in it, the player is scanned away first
## (WARP_TICKS); a click on it from across the room goes at once, as before.
func _on_deployed() -> void:
	if not _warp.is_empty():
		return
	if terminal.in_door() and is_instance_valid(player):
		_warp_out(_leave_armory)
		return
	_leave_armory()


func _leave_armory() -> void:
	terminal.close()
	hud.visible = true
	free_ammo(false)
	if is_instance_valid(dummy):
		dummy.queue_free()
	dummy = null
	for e in get_tree().get_nodes_in_group(&"player_projectile"):
		if e.get_parent() != null:
			e.get_parent().remove_child(e)   # M84: the range's last shots stay in it
		e.queue_free()
	earn_bytes(CardUpgrades.BYTES_STAGE)   # M126: a stage cleaned
	if stage_no >= last_stage():
		_finish(&"clean")
	else:
		next_stage()
		_wipe(STAGE_WIPE, true)   # M116: out of the armory only (a dev boot into a stage stays a cut)
		_warp_in(STAGE_WIPE * 0.6)


## M73: the next stage (a plain copy of the first for now: same generator, drawn on from
## RunState.director_rng). The card, the weapons and their ranks, the hearts and the bits carry
## over; the key card, the boss, the chips left on the floor and the rooms' memory do not.
func next_stage() -> void:
	var reroll_back := recompile_used() > 0   # Polish (owner 2026-12-15): a reroll used on the stage left comes back
	stage_log.append(_stage_entry())   # M119: before the stage number moves (recompile_used() reads it)
	_stage_from_msec = play_msec
	stage_no += 1
	var s := StageGen.generate(RunState.director_rng, -1, stage_no)   # M79a: stage 2 is THE HEAP
	s.variant = variant_for(stage_no, s)   # M159: no draw: the seed's pick, or the dev boot's
	_swap_in(s)
	var vname := StageVariants.title(s.variant)
	perch.say("STAGE %d. STAY SHARP." % shown_stage(stage_no) if vname == "" else "STAGE %d: %s. STAY SHARP." % [shown_stage(stage_no), vname])
	if reroll_back:
		perch.on_reroll_reset(STAGE_WIPE * 0.6)   # Polish (owner 2026-12-15): "REROLL RESET" over the terminal, once the wipe is in


## M159: the variant stage `no` (`s`, just drawn) plays: a dev boot's (its own stage only), else the
## seed's pick (StageVariants.pick).
func variant_for(no: int, _s: Stage) -> String:
	if _boot_variant != "-":
		return _boot_variant if StageVariants.OF.get(no, "") == _boot_variant else ""
	return StageVariants.pick(RunState.run_seed, no)


## M146 (from next_stage, same order): stage `s` in place of the one played: the key card, the
## boss, the chips left on the floor and the rooms' memory go; the player in the middle of its start
## room, entered from `from` ("" the middle). No draw here.
func _swap_in(s: Stage, from := "", west_done := false) -> void:
	stage = s
	CardOffers.mark(stage)   # M106: the carrier rooms
	key = &"none"
	keys = 0
	keys_dropped = 0
	keys_from = []
	_wires_shown = {}
	key_spot = Vector2.ZERO
	key_room = -1
	trail = []
	boss = null
	tele_spot = Vector2.INF   # M89.2: a new stage, a new boss room
	boss_dead = false
	reward = ""
	reward_taken = false
	_death_done = false
	_boss_seen = 0
	_boss_phase = 1
	dropped = []
	for id: String in card.carried.keys():
		if not card.has(id):
			card.carried.erase(id)   # M97: a chip left on the last stage's floor took its state with it
	memo = {}
	core = {}
	floor_items = {}   # M79d: the last stage's bits and hearts stay behind
	corridor_wing = west_done and stage.biome == "boot"
	if corridor_wing:
		_corridor_wing(stage)
	for e in get_tree().get_nodes_in_group(&"pickup"):
		if e.get_parent() != null:
			e.get_parent().remove_child(e)
		e.queue_free()
	if floor_guns != null:
		floor_guns.clear()
	_show_core()
	hud.stage = stage
	hud.boss_frac = -1.0
	hud.forget_map()
	room_view.forget()
	room_view.biome = stage.look()   # M159: a variant's look
	room_view.live = true   # M150: a drawn stage (the corridor's handoff too)
	if greybox != null:
		greybox.queue_free()
		greybox = null
	if stage.variant == "sandbox":
		greybox = SandboxDrops.new()   # M159a: GREYBOX, for this stage (its boxes stay with it)
		greybox.name = "Greybox"
		greybox.game = self
		world.add_child(greybox)
	if drift != null:
		drift.queue_free()
		drift = null
	if stage.variant == "cloud":
		drift = CloudDrift.new()   # M159b: DRIFT, for this stage
		drift.name = "Drift"
		drift.game = self
		world.add_child(drift)
	if arcs != null:
		arcs.queue_free()
		arcs = null
	if stage.variant == "psu":
		arcs = PsuArcs.new()   # M159c: ARC, for this stage (burst capacitors stay burst)
		arcs.name = "Arcs"
		arcs.game = self
		world.add_child(arcs)
	if restore != null:
		restore.queue_free()
		restore = null
	if stage.variant == "bin":
		restore = BinRestore.new()   # M159d: RESTORE, for this stage
		restore.name = "Restore"
		restore.game = self
		world.add_child(restore)
	if room_view.signs != null:
		room_view.signs = stage
	full_clear_done = false   # M160: a new stage, a new 100%
	hud.full_clear_at = -1
	current = stage.start
	player.global_position = StageRoom.floor_rect().get_center()
	player.velocity = Vector2.ZERO
	prewarm()
	enter_room(current, from)


## M147 (owner 2026-12-16): a first run's BOOT SECTOR, entered from the tutorial corridor: the
## corridor was its west wing. The wing's rooms (StageRoom.wing "w": the classic room and the epic)
## count as visited and cleared (the minimap shows the west side done; no carrier, no Path deal, no
## fight), and the west epic's stage key is held (granted here, never on a floor: a rushed door cannot
## lose it), its mint trace lit. The stage itself was generated as any run's (no draw added or
## skipped). Before the start room is entered: its key plate, trace and minimap read 1 of 2 at once.
func _corridor_wing(s: Stage) -> void:
	for r in s.rooms:
		if r.wing == "w":
			r.visited = true
			r.cleared = true
			r.carry_done = true   # the hardware wing's offer: the corridor's Parry stands in for it
	keys = 1
	keys_dropped = 1
	keys_from = ["w"]


## M147: the start room's west door on a corridor-wing run: the corridor's way in, shut behind the
## player ("" when there is none).
func sealed_side(r: StageRoom) -> String:
	if corridor_wing and stage != null and r.index == stage.start and r.doors.has("w") \
			and stage.rooms[int(r.doors["w"])].wing == "w":
		return "w"
	return ""


## M147: a room the player can never walk into this stage (the corridor wing's rooms on a first
## run: the corridor stood in for them and the start room's west door stays shut).
func sealed_room(r: StageRoom) -> bool:
	return corridor_wing and r.wing == "w"


# --- M116: the wipe and the teleport ------------------------------------------------------------

## The room view goes dark now and the raster wipe clears it over `seconds` (real time).
func _wipe(seconds: float, raster := false) -> void:
	_swap_left = seconds
	_veil.cover(seconds, stage.look() if stage != null else "", raster)


func _player_kit() -> KitActor:
	return player.get_node_or_null(^"Kit") as KitActor if is_instance_valid(player) else null


## The player is scanned away where they stand (they hold still, nothing else ticks), then `then`
## runs: the swap. No draw on any stream.
func _warp_out(then: Callable) -> void:
	if not _warp.is_empty():
		return
	_warp = {"left": WARP_TICKS, "then": then, "at": player.global_position}
	player.velocity = Vector2.ZERO
	TeleportFx.play(world, player.global_position, _player_kit(), true)
	if sound != null:
		sound.play(&"tele_out", 0.0)


func _warp_tick() -> void:
	if is_instance_valid(player):
		player.velocity = Vector2.ZERO
		player.global_position = _warp["at"]
	_warp["left"] = int(_warp["left"]) - 1
	if int(_warp["left"]) > 0:
		return
	var then: Callable = _warp["then"]
	_warp = {}
	var kit := _player_kit()
	if kit != null:
		kit.material = null   # the swap shows the player again unless an arrival scans them in
	then.call()


## The player is scanned in where they stand, `delay` seconds from now (the wipe first).
func _warp_in(delay := 0.0) -> void:
	if not is_instance_valid(player) or not is_instance_valid(world):
		return
	for c in world.get_children():
		if c is TeleportFx:
			c.queue_free()
	TeleportFx.play(world, player.global_position, _player_kit(), false, delay)
	if sound != null:
		sound.play(&"tele_in", 0.0)


# --- M74: states, luck, levels, bullet-mod cards ------------------------------------------------

## One slotted module below overclocked goes one state up: which one is one draw on
## RunState.pick_rng (drawn whatever the card holds: the stream stays in step). The tower shows
## which one changed. Returns its bay (-1: nothing could be upgraded).
## M113.6: `below` CardModule.ONE for a free core (prototypes only).
func upgrade_random(below := CardModule.OVERCLOCKED) -> int:
	var roll := RunState.pick_rng.randi_range(0, 9999)
	var open := card.upgradable(below)
	if open.is_empty():
		return -1
	return upgrade_bay(open[roll % open.size()])


## The F3 playtest aid: straight to this stage's armory, as dev_room("terminal") does at boot (the
## boss counts as beaten, its reward as taken). The KEY STAGE has no boss: its armory just opens,
## as through its key door. False: already there, or in the tutorial.
func debug_armory() -> bool:
	if (is_instance_valid(terminal) and terminal.is_open) or tutorial != null:
		sound.play(&"fountain_no")
		return false
	if stage != null and stage.boss >= 0:
		return dev_room("terminal")
	open_terminal()
	return terminal.is_open


## The F4 playtest aid: DEBUG_BITS more bits to spend (not counted as found). No draw on any stream.
func debug_bits() -> void:
	bits += DEBUG_BITS
	sound.play(&"reel_coin")


## M75b (owner): the F2 playtest aid. The module unit under the mouse (M74d's hover) goes one
## state up, else the first upgradable bay in slot order; the normal feedback (the bay's blink,
## the pips, the mascot names the state). An overclocked module under the mouse, or nothing to
## upgrade: a small refusal cue. No draw on any stream. Returns the bay (-1: refused).
func debug_upgrade() -> int:
	var bay := tower.bay_at(_mouse_ui) if _mouse_ui != Vector2.INF and is_instance_valid(tower) else -1
	if bay < 0 or card.at(bay) == null:
		var open := card.upgradable()
		bay = open[0] if not open.is_empty() else -1
	var m := card.at(bay) if bay >= 0 else null
	if m == null or m.maxed():
		sound.play(&"fountain_no")
		perch.say("%s IS MAXED." % m.title.to_upper() if m != null else "NOTHING TO UPGRADE.", KitArt.BLOB_THINKING)
		return -1
	return upgrade_bay(bay)


## Bay `i`'s module goes one state up (-1: empty or overclocked already). The tower flashes that
## bay and its pips; the mascot names it.
func upgrade_bay(i: int) -> int:
	if not card.upgrade(i):
		return -1
	var m := card.at(i)
	upgrades += 1
	last_upgrade = i
	upgrade_log.append("%s:%s" % [m.id, CardModule.STATE_NAMES[m.base_state]])   # M87: the log line
	tower.state_flash(i)
	perch.say("%s: %s." % [m.title.to_upper(), CardModule.STATE_NAMES[m.state]], KitArt.BLOB_HAPPY)
	return i


## Every luck draw of the run goes through here (Gold's reel, the Booster's silver or gold card,
## a crate's content, the Locked room's cache): `roll` (a Callable taking the stream) makes one
## result on `rng`, the stream that draw has always used. Without the Lucky 7 module that
## result is returned as it is. With it: PROTOTYPE the draw is rolled twice and the better kept
## (`score`: a Callable giving a result's worth); 1.0 also no dud (`dud`: the result that is one,
## null: the draw has none; it is rolled again); OVERCLOCKED the result is `jackpot` (the first
## roll is still drawn: the stream stays in step).
## M74f: `at` (world px; INF: none) is where the draw happens: when Lucky 7 made it better a
## small red "7" flips and pops there (LuckyPop), besides its widget's blink.
func luck_roll(rng: RandomNumberGenerator, roll: Callable, score: Callable, jackpot: Variant, dud: Variant = null,
		at := Vector2.INF) -> Variant:
	luck_draws += 1
	var got: Variant = roll.call(rng)
	var lucky := card.module("lucky_7") if card != null else null
	if lucky == null:
		last_luck = {"charm": false, "lost": null, "improved": false}
		return got
	var best: Variant = got
	var lost: Variant = got
	if lucky.state >= CardModule.OVERCLOCKED:
		best = jackpot
	else:
		var second: Variant = roll.call(rng)
		if float(score.call(second)) > float(score.call(best)):
			best = second
		else:
			lost = second
		if lucky.state >= CardModule.ONE and dud != null:
			var tries := 0
			while best == dud and tries < 16:
				best = roll.call(rng)
				tries += 1
			if best == dud:
				best = jackpot
	var improved := float(score.call(best)) > float(score.call(got))
	last_luck = {"charm": true, "lost": lost, "improved": improved}
	if improved:
		luck_improved += 1
		lucky.call(&"on_improved")
		if at != Vector2.INF:
			lucky_pop(at)
	return best


## M74f: Lucky 7 made a draw better at `at` (world px): a small red "7" flips, pops and fades
## there (LuckyPop.LIFE). Never stops anything.
func lucky_pop(at: Vector2) -> LuckyPop:
	var pop := LuckyPop.new()
	pop.position = Vector2(room_at) + (at / WORLD_PX).round()
	_ui.add_child(pop)
	return pop


## Level-up gave a level: a pop flies from its widget (bay `bay`) to weapon card `slot` and that
## card's new rank cell flashes (`slot` < 0: a heart or damage, the hearts row pops). Under
## reduce_flashing: no fly, the cell just changes. M74f: `top`: the gun reached rank 6 (its new
## mechanic): the beat is the gold "MAX" one.
func level_fx(bay: int, slot: int, top := false, heart := false) -> void:
	var beat := level_beat()
	if beat != null and heart:
		beat.heart = true   # M77f (owner): a bonus heart: a heart with an up arrow over the text
	if beat != null and top:
		beat.max_rank = true
	if beat != null and slot >= 0 and slot < loadout().slots.size():
		beat.gun = String(loadout().slots[slot].def.id)   # M74f (owner): the ranked gun's icon
	if slot < 0:
		hud.queue_redraw()
		return
	tower.rank_flash(slot, 0 if SaveGame.reduce_flashing() else int(LevelPop.FLY * 1000.0))
	if SaveGame.reduce_flashing() or bay < 0:
		return
	var pop := LevelPop.new()
	pop.from = Vector2(KitTower.mount_rect(bay).get_center())
	pop.to = tower.card_rect(slot).get_center()
	_ui.add_child(pop)


## M74e (owner: the level-up froze the screen and showed no "LVL UP"): a short beat on the
## player, nothing stops: a small "LVL UP" pops over the head and floats away (LevelBeat.LIFE),
## a ring rises from the feet with a few sparkles. Under reduce_flashing: the text only.
func level_beat() -> LevelBeat:
	if not is_instance_valid(player):
		return null
	var beat := LevelBeat.new()
	beat.name = "LevelBeat"
	beat.game = self
	# M77b: beats that land together (a level to the cap with Evolve: LVL UP or MAX, then EVOLVED;
	# a fusion that evolves) play one after the other instead of on top of each other: a new one
	# waits until the last one starts to fade.
	for n in _ui.get_children():
		var other := n as LevelBeat
		if other != null and not other.is_queued_for_deletion():
			beat.delay = maxf(beat.delay, other.left_to_fade())   # counts its own wait too
	_ui.add_child(beat)
	return beat


## The player's feet on the art frame (where the level beat and other marks over it start).
func player_art() -> Vector2:
	return Vector2(room_at) + (player.global_position / WORLD_PX).round() if is_instance_valid(player) else Vector2(room_at)


## `n` free floor spots near the player (world px) for the Booster's cards: under them to the
## right and the left first, off the walls, the blocks, the crates, the offer and the chips.
func floor_spots(n: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var floor_r := floor_area().grow(-54.0)
	var here := player.global_position if is_instance_valid(player) else floor_r.get_center()
	var space := world.get_world_2d().direct_space_state
	for radius: float in [84.0, 110.0, 140.0, 190.0]:
		for turn: float in [0.9, PI - 0.9, -0.9, PI + 0.9, PI / 2.0, -PI / 2.0, 0.0, PI]:
			if out.size() >= n:
				return out
			var p := (here + Vector2.from_angle(turn) * radius).round()
			if not floor_r.has_point(p) or _spot_taken(p):
				continue
			var q := PhysicsPointQueryParameters2D.new()
			q.position = p
			q.collision_mask = Tuning.LAYER_WORLD
			if not space.intersect_point(q, 1).is_empty():
				continue
			var crowded := false
			for o in out:
				crowded = crowded or o.distance_to(p) < 60.0
			if not crowded:
				out.append(p)
	while out.size() < n:
		out.append((floor_r.get_center() + Vector2(48.0 * out.size(), 0)).round())
	return out


## A bullet-mod card on the floor at `spot` (world px), dropping from over the player's head.
func add_mod_card(mod_id: String, gold: bool, spot: Vector2, deal: int) -> ModCard:
	var c := ModCard.new()
	c.mod_id = mod_id
	c.gold = gold
	c.spot = spot
	c.deal = deal
	c.position = Vector2(room_at) + (spot / WORLD_PX).round()
	if is_instance_valid(player) and not SaveGame.reduce_flashing():
		c.from = Vector2(room_at) + (player.global_position / WORLD_PX).round() + Vector2(0, -34) - c.position
	_ui.add_child(c)
	return c


## The Booster's pack tears open over the player's head (a few frames; nothing stops).
func pack_fx() -> void:
	if SaveGame.reduce_flashing() or not is_instance_valid(player):
		return
	var tear := PackTear.new()
	tear.position = Vector2(room_at) + (player.global_position / WORLD_PX).round() + Vector2(0, -24)
	_ui.add_child(tear)


## A bullet-mod card was taken at `at`: weapon card `slot` on the tower stamps, a glint.
func mod_fx(at: Vector2, slot: int) -> void:
	tower.stamp(slot)
	if SaveGame.reduce_flashing():
		return
	KitFx.play(world, "fx_glint", at + Vector2(0, -24), 12.0)
	var kit := player.get_node_or_null(^"Kit") as KitActor if is_instance_valid(player) else null
	if kit != null:
		kit.flash_ring("LOOT")


# --- M74e: no freezes ------------------------------------------------------------------------------

## M74e (owner: "a lot of small freezes"): what would draw itself at a bad moment is drawn while
## a stage is made (the run's boot, the deploy out of the armory: both are cuts already): every
## room of the stage (the boss's and the elite's ~50 ms each) and the few textures a first level,
## core or pack would build. Returns the ms it took (`prewarm_on` false: nothing, -1).
func prewarm() -> float:
	if not prewarm_on:
		return -1.0
	var t0 := Time.get_ticks_usec()
	CardModules.warm()   # M75: every module's script on a loader thread
	# M75b (the stage deploy's ~165 ms frame): the rooms are queued and baked a few ms a frame
	# (RoomView.queue_bake); the room entered now is baked at once by show_room, and a room
	# entered before its turn finishes there.
	room_view.queue_bake(stage.rooms)
	for f in 4:
		KitArt.tex_of("core|%d" % f, func() -> KitBuf: return KitMods.core_item(f).outlined(KitArt.ink()))
	KitArt.tex_of("lvlup", func() -> KitBuf: return KitMods.lvl_up_text())
	# M75: the ice rule's frost (one room-sized buffer) is ready before a room with it opens.
	var room_px := StageRoom.art_size()
	KitArt.tex_of("frost|%d|%d" % [room_px.x, room_px.y], func() -> KitBuf: return KitMods2.frost(room_px.x, room_px.y))
	# The armory's serpent: its two breath frames (about 8 ms each) are ready before it opens.
	for f in 2:
		KitArt.tex_of("serpent|%d" % f, func() -> KitBuf: return KitSerpent.body(f))
	KitArt.tex_of("rewire_frame", func() -> KitBuf: return KitRewire.frame())
	return (Time.get_ticks_usec() - t0) / 1000.0


# --- M74e: the boss's upgrade core ---------------------------------------------------------------

## The boss fell at `at` (world px): its upgrade core drops near there on free floor (off the
## blocks, away from where the boss's module offer will stand) and lies there until the player
## walks onto it. Walking out of the room leaves it there; a new stage forgets it.
func drop_core(at: Vector2) -> void:
	core = {"room": current, "spot": _core_spot(at), "lock": Time.get_ticks_msec() + DROP_LOCK_MS}
	_show_core(at)


## M89.2: true while the boss room's teleporter stands: a stage with a boss (not the KEY STAGE, not
## the tutorial), in the boss room, the boss dead and its death played, the run going on.
func tele_ready() -> bool:
	return stage != null and stage.keys_needed == 0 and tutorial == null and current == stage.boss and boss_dead 			and _death_done and ended == &"" and not shipped and not terminal.is_open


## M89.2: the teleporter appears once the boss is gone (warping in, the mascot's line); walking onto
## it opens the armory, as the far door did. No draw on any stream.
func _tele_tick() -> void:
	if not tele_ready():
		if is_instance_valid(tele_view):
			tele_view.queue_free()
		tele_view = null
		return
	if tele_spot == Vector2.INF:
		# Where the old far door was (opposite the way in), a little into the room: off the boss's drops.
		var r := room()
		var mid := floor_area().get_center()
		var at := mid
		if not r.doors.is_empty():
			var far := String(Stage.OPPOSITE[String(r.doors.keys()[0])])
			at = StageRoom.door_gap(far).get_center().move_toward(mid, 140.0)
		tele_spot = free_spot(at)
	if not is_instance_valid(tele_view):
		tele_view = Teleporter.new()
		tele_view.name = "Teleporter"
		tele_view.tag = "ARMORY"
		# M116: in the world, under the player (on the art layer it drew over them and their scan).
		tele_view.position = (tele_spot / WORLD_PX).round() * WORLD_PX
		tele_view.scale = Vector2(WORLD_PX, WORLD_PX)
		tele_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		world.add_child(tele_view)
		tele_view.z_index = -1
	if is_instance_valid(player) and player.global_position.distance_to(tele_spot) <= Tuning.card_core_reach:
		_warp_out(open_terminal)   # M116: scanned away first


## M89.1: the mascot's upgrade: the boss's core, dropped where its offer would stand, with its
## line. A core already lying somewhere (a boss's, untaken) is not replaced: this one upgrades a
## random module at once (the same draw take_core makes).
func mascot_core(line: String, spot := Vector2.INF) -> void:
	if line != "":
		perch.say(line, KitArt.BLOB_HAPPY)
	if not core.is_empty():
		var bay := upgrade_random(CardModule.ONE)   # M113.6: a free core stops at 1.0
		if bay >= 0:
			upgrade_drops += 1
		return
	var t := _offer_tile()
	var at := StageRoom.tile_center(t.x, t.y) if spot == Vector2.INF else spot   # M106: where its carrier fell
	core = {"room": current, "spot": at.round(), "lock": Time.get_ticks_msec() + DROP_LOCK_MS, "mascot": true}
	_show_core(at + Vector2(0, -60))


## The core's spot (world px) while it lies in the room shown now (INF: none).
func core_spot() -> Vector2:
	if core.is_empty() or int(core["room"]) != here():
		return Vector2.INF
	return core["spot"]


func _core_spot(at: Vector2) -> Vector2:
	var floor_r := StageRoom.floor_rect().grow(-60.0)
	var ot := _offer_tile()
	var offer_at := StageRoom.tile_center(ot.x, ot.y)
	for radius: float in [0.0, 50.0, 100.0, 150.0, 210.0, 280.0]:
		for i in (1 if radius == 0.0 else 12):
			var p := at + Vector2.from_angle(i * TAU / 12.0) * radius
			if floor_r.has_point(p) and p.distance_to(offer_at) > 170.0 and not _on_block(p):
				return p.round()
	return floor_r.get_center().round()


## True when `p` (world px) is on one of the room's blocks or within `pad` of it.
func _on_block(p: Vector2, pad := 30.0) -> bool:
	for q: Array in room().blocks:
		var r := Rect2(Vector2(StageRoom.tile_center(int(q[0]), int(q[1]))) - Vector2(24, 24), Vector2(int(q[2]), int(q[3])) * 48.0).grow(pad)
		if r.has_point(p):
			return true
	return false


## The core's view in the room shown now (a fresh one; `from`: the boss's middle, world px, it
## pops out of there). A core in flight to the tower is not touched.
func _show_core(from := Vector2.INF) -> void:
	if is_instance_valid(core_view):
		core_view.queue_free()
	core_view = null
	if core.is_empty() or int(core["room"]) != here():
		return
	core_view = CoreDrop.new()
	core_view.name = "Core"
	core_view.position = Vector2(room_at) + (Vector2(core["spot"]) / WORLD_PX).round()
	if from != Vector2.INF and not SaveGame.reduce_flashing():
		core_view.from = Vector2(room_at) + (from / WORLD_PX).round() + Vector2(0, -20) - core_view.position
	_ui.add_child(core_view)


## True when the player stands on the core (and it may be taken: not in its first moment).
func core_near() -> bool:
	return not core.is_empty() and int(core["room"]) == here() and is_instance_valid(player) and not terminal.is_open \
			and Time.get_ticks_msec() >= int(core["lock"]) and player.global_position.distance_to(Vector2(core["spot"])) <= Tuning.card_core_reach


## The player walked onto the core: one draw on RunState.pick_rng now, among the slotted modules
## below overclocked. The core flies to that module's bay on the tower, then the module goes one
## state up (the bay and its pips blink, the mascot names the state, the install plate shows the
## new state: _core_lands). Nothing to upgrade: Tuning.card_core_bits bits instead and a line.
## M113.6 (owner 2026-12-10): a core raises a prototype to 1.0 only (overclocking is the armory's
## and Evolve's), so it draws among the slotted prototypes; none: the bits and CORE_CAP_LINE.
## Returns the bay it flies to (-1: bits).
func take_core() -> int:
	if core.is_empty():
		return -1
	var roll := RunState.pick_rng.randi_range(0, 9999)
	var open := card.upgradable(CardModule.ONE)
	if bool(core.get("mascot", false)) and not open.is_empty():
		upgrade_drops += 1   # M89.1: the mascot's upgrades used (the run log's count, as the chip's was)
	core = {}
	cores_taken += 1
	var view := core_view
	core_view = null
	if open.is_empty():
		bits += Tuning.card_core_bits
		core_bits += Tuning.card_core_bits
		if card.count() > 0:
			perch.say(CORE_CAP_LINE, KitArt.BLOB_THINKING)
		else:
			perch.say("NOTHING TO UPGRADE. +%d BITS." % Tuning.card_core_bits, KitArt.BLOB_HAPPY)
		if is_instance_valid(view):
			view.burst()
		return -1
	var bay := open[roll % open.size()]
	var id := card.at(bay).id
	if not is_instance_valid(view) or SaveGame.reduce_flashing():
		if is_instance_valid(view):
			view.queue_free()
		_core_lands(bay, id)
		return bay
	view.fly_to(tower.bay_chip_at(bay) + Vector2(0, -2), _core_lands.bind(bay, id))
	return bay


## The core reached bay `bay`: its module (`id`) goes one state up. If that module left the bay
## meanwhile, the module wherever it is now; gone or overclocked: the bits instead.
func _core_lands(bay: int, id: String) -> void:
	var i := bay if card.at(bay) != null and card.at(bay).id == id else card.find(id)
	if i >= 0 and card.at(i).base_state >= CardModule.ONE:
		i = -1   # M113.6: raised meanwhile (the armory): a core stops at 1.0
	if i < 0 or upgrade_bay(i) < 0:
		bits += Tuning.card_core_bits
		core_bits += Tuning.card_core_bits
		return
	var m := card.at(i)
	if is_instance_valid(install_fx):
		install_fx.queue_free()
	install_fx = InstallFx.new()
	install_fx.name = "UpgradeFx"
	install_fx.id = m.id
	install_fx.bay = i
	install_fx.game = self
	install_fx.state = m.state
	install_fx.upgrade = true
	_ui.add_child(install_fx)


# --- M73: what the second batch of modules asks of the run --------------------------------------

## A node on the machine's art layer, `at` art px from the game view's top-left (a module's
## small in-view display).
## M77: an epic gun the hand lacks (one pick_rng draw) lands on the floor near `at` (world px),
## `off` from it, in the room on screen. Returns its id ("": the hand holds every epic).
func drop_epic(at: Vector2, off := Vector2(0, 70)) -> String:
	var id := CardGuns.draw_epic(self, RunState.pick_rng)
	if id == "":
		return ""
	var spot := free_spot(_clamp(at + off, StageRoom.floor_rect().grow(-70.0)))
	floor_guns.place(id, current, spot, at)
	perch.say("AN EPIC GUN!", KitArt.BLOB_SURPRISED)
	return id


## M77e (owner playtest 2026-12-04): a luck draw on loot_rng that is true `chance` of the time (a
## floor gun's "does one drop"). Lucky 7 applies; `at` is where its pop shows.
func gun_chance(chance: float, at := Vector2.INF) -> bool:
	return bool(luck_roll(RunState.loot_rng, func(r: RandomNumberGenerator) -> bool: return r.randf() < chance,
			func(v: Variant) -> float: return 1.0 if v else 0.0, true, null, at))


## M77e: the rarity weights a dropped gun is drawn with on this stage (Tuning.card_drop_weights).
func drop_weights() -> Array[int]:
	var rows: Array = Tuning.card_drop_weights
	var out: Array[int] = []
	for n in rows[clampi(stage_no - 1, 0, rows.size() - 1)]:
		out.append(int(n))
	return out


## M77e: a gun the hand lacks, its rarity drawn by stage (CardGuns.draw: the tier through the luck
## helper, then the gun, on pick_rng), lands on the floor near `at` (world px), `off` from it, in
## the room on screen (the elite's and the champion's drop). Returns its id ("": none left).
## M155: `weights` overrides the stage's (the late elites', Tuning.card_elite_late_weights).
## M156.2: `quiet`: SYSOP does not call the gun out (an elite's key line said just before stays).
func drop_gun(at: Vector2, off := Vector2(0, 70), weights: Array = [], quiet := false) -> String:
	var id := CardGuns.draw(self, RunState.pick_rng, drop_weights() if weights.is_empty() else weights, [], at)
	if id == "":
		return ""
	var spot := free_spot(_clamp(at + off, StageRoom.floor_rect().grow(-70.0)))
	floor_guns.place(id, current, spot, at)
	var t := CardGuns.tier(id)
	if quiet:
		return id
	perch.say("AN EPIC GUN!" if t >= CardGuns.EPIC else "A RARE GUN!" if t == CardGuns.RARE else "A GUN!",
			KitArt.BLOB_SURPRISED if t >= CardGuns.RARE else KitArt.BLOB_HAPPY)
	return id


## M77c: the share of its time the dash takes to come back: Tuning.card_evo_dash_recovery with
## Evolve at 1.0 or more slotted, else 1. The modules that own the dash divide their recharge by it.
func dash_recovery() -> float:
	var e := card.module("evolve") if card != null else null
	# M82: the dash evolution is Evolve's (every state since the swap): ask the module.
	return maxf(0.05, Tuning.card_evo_dash_recovery) if e != null and bool(e.call(&"dash_evolved")) else 1.0


## M77c (owner 2026-12-04): a gun from the floor goes into the hand the way a module chip does:
## the free slot when there is one, else it takes the EQUIPPED gun's place (the gun in hand) and
## that gun drops to the floor where the new one lay (`spot`, world px), kept as it was: its rank,
## bullet mods, rarity and evolution (CardGunFloor). A gun the other slot already holds takes that
## slot's place instead (never two of one gun). No panel, no pause. `w`: the gun as it lay (null:
## a new rank-1 `id`). Returns the gun now in the hand (null: refused).
func hand_gun(id: String, w: Weapon, spot: Vector2) -> Weapon:
	if not is_instance_valid(player):
		return null
	var lo := loadout()
	if w == null:
		var def := WeaponDB.get_weapon(StringName(id))
		if def == null or def.is_passive():
			return null
		w = Weapon.new(def, 1, lo.curve)
	var at := -1
	for i in lo.slots.size():
		if lo.slots[i].def.id == w.def.id:
			at = i
	if at < 0 and not lo.hand_full():
		lo.slots.append(w)
		at = lo.slots.size() - 1
	else:
		if at < 0:
			at = lo.active
		if CardGuns.is_blade(lo.slots[at]):
			# M108: the Katana's blade never leaves its slot for a gun: the other slot gives way.
			if lo.slots.size() < 2:
				return null
			at = (at + 1) % lo.slots.size()
		var old := lo.slots[at]
		lo.slots[at] = w
		floor_guns.place(String(old.def.id), here(), spot, Vector2.INF, old, DROP_LOCK_MS)
	w.card_charge = 0.0
	tower.stamp(at)
	EventBus.weapon_changed.emit(lo.current().def.id, lo.current().rank)
	return w


func ui_add(node: Node2D, at: Vector2) -> void:
	node.position = Vector2(room_at) + at
	_ui.add_child(node)


## `n` bits in a ring around a point (pickups, no stream), kept on the floor.
func drop_bits(at: Vector2, n: int, reach := 30.0) -> void:
	var inside := StageRoom.floor_rect().grow(-12.0)
	for i in n:
		var a := TAU * i / maxf(1.0, n)
		_drop(&"gem", _clamp(at + Vector2(cos(a), sin(a) * 0.7) * reach, inside))


func drop_heart(at: Vector2) -> void:
	_drop(&"heal", _clamp(at, StageRoom.floor_rect().grow(-12.0)))


## M153 (owner 2026-12-18, door-camping): walking into a fight room not cleared yet, the door the
## player came through shuts behind them until the room is clear (no standing in the doorway to
## shoot in, no stepping out to reset the fight). Not the boss's arena (all its doors shut already),
## not the tutorial (its own doors), not at a run's start (no door came through), not a door
## something else already shut (Locked room's seal opens its own).
func _lock_behind(r: StageRoom, from: String) -> void:
	behind = ""
	if from == "" or r.cleared or r.kind == StageRoom.BOSS or tutorial != null:
		return
	if not r.doors.has(from) or room_view.door_kind(from) != "open":
		return
	room_view.set_door(from, "locked")
	behind = from
	behind_locks += 1


## ...the room is clear: it slides open again.
func _unlock_behind() -> void:
	if behind != "" and room_view.door_kind(behind) == "locked":
		room_view.set_door(behind, "open", true)
		if not SaveGame.reduce_flashing():
			_door_hold = Time.get_ticks_msec() + RoomView.OPEN_MS
	behind = ""


## Locked room: every open door of the room shown shuts (a door with a lock of its own keeps
## it). Returns the doors it shut.
func seal_room() -> int:
	_sealed = []
	for side: String in room().sides():
		if room_view.door_kind(side) == "open":
			room_view.set_door(side, "locked")
			_sealed.append(side)
	return _sealed.size()


## ...and they slide open again.
func unseal_room() -> void:
	for side in _sealed:
		if room_view.door_kind(side) == "locked":
			room_view.set_door(side, "open", true)
	if not _sealed.is_empty() and not SaveGame.reduce_flashing():
		_door_hold = Time.get_ticks_msec() + RoomView.OPEN_MS
	_sealed = []


func room_sealed() -> bool:
	return not _sealed.is_empty()


## M160 (owner 2026-12-18): FULL STAGE CLEAR. The rooms of the stage that hold a fight (every room
## with spawns but the boss's arena: normal, elite, cache, event rooms).
func fight_rooms() -> Array[StageRoom]:
	var out: Array[StageRoom] = []
	if stage == null:
		return out
	for r in stage.rooms:
		if r.kind != StageRoom.BOSS and not r.spawns.is_empty():
			out.append(r)
	return out


## M160: when the last of the stage's fight rooms is cleared, once a stage (not the tutorial, not
## the training ground, not a stage with no fight room): Tuning.card_full_clear_bits_base +
## card_full_clear_bits_per_stage a stage in, and card_full_clear_hearts healed (at full health
## card_full_clear_full_hp_bonus more bits instead). The beat: FullClearFx. No draw. True when it paid.
func full_clear() -> bool:
	if full_clear_done or tutorial != null or training != null or stage == null:
		return false
	var rooms := fight_rooms()
	if rooms.is_empty():
		return false
	for r in rooms:
		if not r.cleared:
			return false
	full_clear_done = true
	var n := Tuning.card_full_clear_bits_base + Tuning.card_full_clear_bits_per_stage * stage_no
	var hp := Component.find(player, Health) as Health if is_instance_valid(player) else null
	var healed := false
	if hp != null and hp.hp() < hp.max_hp():
		hp.heal(Tuning.card_full_clear_hearts)
		healed = true
	else:
		n += Tuning.card_full_clear_full_hp_bonus
	par_fx(n, "100%")
	hud.full_clear_at = Time.get_ticks_msec()
	var fx := FullClearFx.new()
	fx.name = "FullClear"
	fx.bits = n
	fx.healed = healed
	fx.position = combo_banner.position + Vector2(0, 2)
	_ui.add_child(fx)
	if is_instance_valid(player):
		FullClearFx.pulse(world, player.global_position)
	sound.play(&"full_clear", 0.0)
	perch.say("SECTOR 100% CLEAN. BONUS WIRED.", KitArt.BLOB_HAPPY)
	return true


## M74f: the Timer's par beaten: `bits` are added now (and counted as found), and the beat plays
## over the player (ParPop: the stamp `text`, the coins flying to the bits counter).
func par_fx(n: int, text: String, mult := 1) -> ParPop:
	bits += n
	bits_found += n
	if not is_instance_valid(player):
		return null
	var pop := ParPop.new()
	pop.name = "ParPop"
	pop.text = text
	pop.mult = mult
	pop.coins = n
	pop.position = player_art()
	pop.to = hud.position + Vector2(hud.bits_at()) + Vector2(8, 5) - pop.position
	_ui.add_child(pop)
	return pop


## M74f: Swarm / Champion turn `enemy` (module `m`): a spark from the module's widget to it, then
## a quick flash (TransformFx); the enemy is inactive meanwhile. `on_arrive` runs as the spark
## lands, with the enemy (at once under reduce_flashing, where no beat plays). `ghost`: a Swarm extra, faint until
## then. Returns the beat (null: none).
func transform_fx(m: CardModule, enemy: Node, ghost: bool, on_arrive := Callable()) -> TransformFx:
	if SaveGame.reduce_flashing() or not (enemy is Node2D) or m == null or m.slot < 0 or terminal.is_open:
		if on_arrive.is_valid():
			on_arrive.call(enemy)
		return null
	var fx := TransformFx.new()
	fx.name = "TransformFx"
	fx.game = self
	fx.enemy = enemy as Node2D
	fx.from = Vector2(KitTower.mount_rect(m.slot).get_center())
	fx.ramp = String(KitStates.COLOUR.get(m.id, "red"))
	fx.ghost = ghost
	fx.on_arrive = on_arrive
	_ui.add_child(fx)
	return fx


## M74f: the rank cells a weapon card may light: the Level-up state's cap, 1 without Level-up.
func cells_open() -> int:
	if card == null or card.module("level_up") == null or not is_instance_valid(player):
		return 1
	return loadout().rank_cap


## M74f: shot `p` made bigger by `scale` (its drawn sprite: KitActor reads the meta; its hit box
## against the drawn enemies: assist_shots' grace grows by the sprite's extra half) and its
## damage times `mult`. Time-reload overclocked's hot rounds, the revolver's dead-eye.
func big_shot(p: Node2D, scale: float, mult: float) -> void:
	p.set(&"size", float(p.get(&"size")) * scale)
	p.set(&"damage", float(p.get(&"damage")) * mult)
	var big := float(p.get_meta(&"card_big", 1.0)) * scale
	p.set_meta(&"card_big", big)
	p.set_meta(&"card_grace", KitArt.size("bullet").y * WORLD_PX / 2.0 * (big - 1.0))


## M74f: Infinite ammo + Time-reload: the ring completed a turn (a perfect reload by itself): a
## small tick over the player. Nothing under reduce_flashing.
func combo_tick() -> void:
	if SaveGame.reduce_flashing() or not is_instance_valid(player):
		return
	KitFx.play(world, "fx_glint", player.global_position + Vector2(0, -66), 14.0)
	var kit := player.get_node_or_null(^"Kit") as KitActor
	if kit != null:
		kit.flash_row()
		kit.flash_bar()   # M117.6: the HOT LOOP bar flashes white at each run's end


## M77d: an evolved module's extra fired at `at` (world px; INF: over the player, at the height
## combo_tick uses, clear of the ammo pips): a small lime ring there and the module's icon on a
## lime-rimmed plate rising from it (KitForge.evo_badge; the review: two modules can be evolved at
## once, a bare ring did not say which). Once every Tuning.card_evo_sign_s per module at most
## (Auto-fire's holstered shots would make a stream). Nothing stops; nothing under reduce_flashing.
## `evo_signs` counts them by module id (tests).
var evo_signs := {}
var _evo_sign_at := {}


func evo_sign(m: CardModule, at := Vector2.INF) -> void:
	if m == null:
		return
	var now := RunState.real_time()
	if now < float(_evo_sign_at.get(m.id, -100.0)) + Tuning.card_evo_sign_s:
		return
	_evo_sign_at[m.id] = now
	evo_signs[m.id] = int(evo_signs.get(m.id, 0)) + 1
	if SaveGame.reduce_flashing() or not is_instance_valid(player) or not is_instance_valid(world):
		return
	var p := player.global_position + Vector2(0, -66) if at == Vector2.INF else at
	KitFx.ring(world, p, 7, "lime")
	var mid := m.id
	var tag := CardModules.tag_of(m.id)
	KitFx.rise(world, KitArt.tex_of("evo_badge|%s" % mid, func() -> KitBuf: return KitForge.evo_badge(mid, tag)), p + Vector2(0, -16), 0.6)


## M77d: Lucky 7 evolved: every luck draw happens twice (each module that draws asks; the
## module counts it and blinks).
func luck_twice() -> bool:
	var lucky := card.module("lucky_7") if card != null else null
	return lucky != null and lucky.evolved()


## M77d: a draw that just happened at `at` (world px; INF: none) happens again: true when Lucky 7
## is evolved, and then its red "7" pops there and the module counts it.
func luck_again(at := Vector2.INF) -> bool:
	if not luck_twice():
		return false
	card.module("lucky_7").call(&"on_twice")
	if at != Vector2.INF:
		lucky_pop(at + Vector2(14, -8))
	return true


## M108: the Katana's swing, whether the module is jammed or not (a jammed Katana is a plain blade).
func _blade_tick(delta: float) -> void:
	var at := card.find("katana")
	if at >= 0 and not beast():   # M109: the blade waits in beast form
		card.at(at).call(&"blade_tick", delta)


## M109: the Transform module's beast form runs now: the guns, the Katana and Auto-fire wait.
func beast() -> bool:
	var t := card.module("transform") if card != null else null
	return t != null and bool(t.call(&"in_form"))


## M109: in beast form (from 1.0) the dash key is the leap: the module takes the press before the
## player's dash and the modules on its key read it.
func _beast_keys() -> void:
	var t := card.module("transform")
	if t != null:
		t.call(&"take_keys")


## M132.2: Overheat's COOLING delay runs (a full bar; Tuning.card_heat_lock): the dash and the module
## keys are refused (the player's dash_locked, the cooldowns held up by the module, and the uses with
## no cooldown ask here: Slow motion's start, Transform's form, Trainer's E).
func heat_locked() -> bool:
	var o := card.module("overheat") if card != null else null
	return o != null and bool(o.call(&"cooling"))


## M108: Parry's Overdrive running now: this much more move speed and fire rate (0.0: none).
func overdrive() -> float:
	var p := card.module("parry") if card != null else null
	return Tuning.card_parry_overdrive if p != null and bool(p.call(&"overdrive")) else 0.0


## M108: the Katana's slash at `at` toward `dir`: a crescent (`flip` mirrors it: the draw-cut
## rises from the hip the player carries the blade on; `hot`: overclocked). Under reduce_flashing
## its white frame is skipped. M108.7: `lunge`: the px the player lunged to get to `at`: a streak
## of light lies along it, behind the player (its white frames skipped under reduce_flashing).
func slash_fx(at: Vector2, dir: Vector2, flip: bool, hot: bool, lunge := 0.0) -> void:
	if not is_instance_valid(world):
		return
	if lunge >= 4.0:
		# From 10 art px behind where the lunge began to 4 short of the player.
		var n := roundi(lunge / KitFx.PX) + 6
		var trail := KitFx.new()
		for f in range(2 if SaveGame.reduce_flashing() else 0, KitMods3.STREAK_FRAMES):
			trail.frames.append(KitArt.tex_of("streak|%d|%d|%d" % [n, f, int(hot)], func() -> KitBuf: return KitMods3.lunge_streak(n, f, hot)))
		trail.fps = 20.0
		trail.position = (at - dir * (4.0 * KitFx.PX + n * KitFx.PX / 2.0)).round()
		trail.rotation = dir.angle()
		trail.z_index = -1   # under the player, as the dash's afterimages
		trail.set_meta(&"lunge_streak", true)
		world.add_child(trail)
	var r := roundi(Tuning.card_katana_reach / KitFx.PX)
	var span := roundi(Tuning.card_katana_arc_deg)
	var fx := KitFx.new()
	KitMods3.wave_r = r   # M108.5: the sword wave is drawn at the slash's size
	KitMods3.wave_span = span
	for f in range(KitMods3.SLASH_FULL if SaveGame.reduce_flashing() else 0, KitMods3.SLASH_FRAMES):
		fx.frames.append(KitArt.tex_of("slash|%d|%d|%d|%d" % [r, span, f, int(hot)], func() -> KitBuf: return KitMods3.slash(r, span, f, hot)))
	fx.fps = 20.0   # M108.5: six frames at 20: the stroke lives 0.3 s
	fx.position = at.round()
	fx.rotation = dir.angle()
	fx.scale.y = -1.0 if flip else 1.0
	fx.z_index = 20
	world.add_child(fx)
	var held := player.get_node_or_null(^"Kit") as KitActor if is_instance_valid(player) else null
	if held != null:
		held.swing(dir, float(span), flip)   # M108.1: the blade itself sweeps the cone
	sound.play(&"blade_swing", 0.06, 1.0)


## M108.9: a sword wave ended at `at` (flying along `dir`): its stroke thins out there (the slash's
## last two frames, the wave's crescent, cyan) instead of vanishing. Nothing under reduce_flashing.
func wave_fade_fx(at: Vector2, dir: Vector2) -> void:
	if SaveGame.reduce_flashing() or not is_instance_valid(world):
		return
	var r := KitMods3.wave_r
	var span := KitMods3.wave_span
	var fx := KitFx.new()
	for f in [KitMods3.SLASH_FRAMES - 2, KitMods3.SLASH_FRAMES - 1]:
		fx.frames.append(KitArt.tex_of("wavefade|%d|%d|%d" % [r, span, f], func() -> KitBuf: return KitMods3.slash(r, span, f, true, KitMods3.WAVE_THICK)))
	fx.fps = 14.0
	fx.position = at.round()
	fx.rotation = dir.angle()
	fx.scale.y = -1.0 if dir.x < 0.0 else 1.0
	fx.z_index = 20
	fx.set_meta(&"wave_fade", true)
	world.add_child(fx)


## M108.2 (owner: "enemy feedback should be improved on hit ... hit animation"): the blade cut
## `foe` along `dir`: its sprite jolts (KitActor.cut_hit) and a cut mark crosses it.
func cut_mark_fx(foe: Node2D, dir: Vector2, flip: bool) -> void:
	var kit := foe.get_node_or_null(^"Kit") as KitActor
	if kit != null:
		kit.cut_hit(dir)
	if not is_instance_valid(world):
		return
	var fx := KitFx.new()
	for f in range(1 if SaveGame.reduce_flashing() else 0, 4):
		fx.frames.append(KitArt.tex_of("cutmark|%d" % f, func() -> KitBuf: return KitMods3.cut_mark(f)))
	fx.fps = 24.0
	fx.position = foe.global_position.round()
	fx.rotation = dir.angle() + (-1.0 if flip else 1.0) * PI * 0.3
	fx.z_index = 21
	world.add_child(fx)


## M108: the blade cut something at `at` (an enemy on the dash's path, a shot): a spark; `big` the
## shadow strike's ring. Nothing under reduce_flashing.
func cut_fx(at: Vector2, big := false) -> void:
	if SaveGame.reduce_flashing() or not is_instance_valid(world):
		return
	KitFx.play(world, "fx_spark", at, 20.0)
	if big:
		KitFx.ring(world, at, 12, "red")
		KitFx.play(world, "fx_glint", at + Vector2(0, -20), 12.0)


## M108: Parry's stance: the arc around the player while the stance lasts (white; under
## reduce_flashing violet, steady). It follows the player. M156.1 (owner 2026-12-18: "when parry
## ends, the visual is still present before disappearing, creating confusion"): the arc no longer
## runs on its own clock with two full-ring fade frames after the stance; it holds the active look a
## little past `window` and `parry_fx_end` (the stance's end) takes it down at once.
const PARRY_ARC_SPARE := 0.25   ## seconds of active frames past the window (the stance ends it first)


func parry_fx(window: float) -> void:
	if not is_instance_valid(player):
		return
	_drop_parry_arcs()
	var calm := SaveGame.reduce_flashing()
	var r := roundi(Tuning.card_parry_arc / KitFx.PX)
	var fx := KitFx.new()
	fx.fps = 30.0
	for i in maxi(1, roundi((window + PARRY_ARC_SPARE) * fx.fps)):
		fx.frames.append(KitArt.tex_of("parryarc|%d|%d" % [r, 2 if calm else 0], func() -> KitBuf: return KitMods3.parry_arc(r, 2 if calm else 0)))
	fx.set_meta(&"parry_arc", true)
	fx.z_index = 20
	player.add_child(fx)
	sound.play(&"parry_stance", 0.0)


## M156.1: the stance just ended: its arc goes at once, and one dim dithered frame (KitMods3.parry_arc
## frame 3, never a whole ring) shows it broke. Nothing more under reduce_flashing.
func parry_fx_end() -> void:
	if not is_instance_valid(player):
		return
	if not _drop_parry_arcs() or SaveGame.reduce_flashing():
		return
	var r := roundi(Tuning.card_parry_arc / KitFx.PX)
	var fx := KitFx.new()
	fx.fps = 30.0
	fx.frames.append(KitArt.tex_of("parryarc|%d|3" % r, func() -> KitBuf: return KitMods3.parry_arc(r, 3)))
	fx.set_meta(&"parry_end", true)
	fx.z_index = 20
	player.add_child(fx)


## M156.1: frees the stance arcs on the player; true when one was there.
func _drop_parry_arcs() -> bool:
	var any := false
	for c in player.get_children():
		if c is KitFx and c.has_meta(&"parry_arc") and not c.is_queued_for_deletion():
			c.queue_free()
			any = true
	return any


## M108: a parry landed at `at`: a white ring, a glint (nothing under reduce_flashing), its sound.
func parry_hit_fx(at: Vector2) -> void:
	sound.play(&"parry_hit", 0.0)
	if SaveGame.reduce_flashing() or not is_instance_valid(world):
		return
	KitFx.ring(world, at, 10, "bone")
	KitFx.play(world, "fx_glint", at + Vector2(0, -14), 14.0)


## M108 ONE CUT: the player dashes from `from` to `to` (through the attacker): the cut's line between them.
func strike_fx(from: Vector2, to: Vector2) -> void:
	sound.play(&"blade_strike", 0.0)
	if SaveGame.reduce_flashing() or not is_instance_valid(world) or from.distance_to(to) < 8.0:
		return
	var n := maxi(2, roundi(from.distance_to(to) / KitFx.PX))
	var fx := KitFx.new()
	for f in 4:
		fx.frames.append(KitArt.tex_of("strikeline|%d|%d" % [n, f], func() -> KitBuf: return KitMods3.strike_line(n, f)))
	fx.fps = 18.0
	fx.position = ((from + to) / 2.0).round()
	fx.rotation = (to - from).angle()
	fx.z_index = 20
	world.add_child(fx)


## M117.6 PARRY BLINK (owner: "it does not call for a parry, it just looks like a new TP
## animation"): the Parry module's look on the blink. Its stance arc (KitMods3.parry_arc, as
## parry_fx draws it) flashes where the player left and where they land, a faint violet thread
## joins the two, and every reflected shot or hit foe (`sparks`, world px) gets the parry hit
## (parry_hit_fx: its sound, a bone ring and a glint). Every blink with the combo shows it (that is
## how it reads as on). Under reduce_flashing only the parry hit's sound. `parry_tp_fxs` counts
## them, `parry_tp_hits` the parry hits it gave (tests).
var parry_tp_fxs := 0
var parry_tp_hits := 0


func parry_tp_fx(from: Vector2, to: Vector2, sparks: Array) -> void:
	parry_tp_fxs += 1
	sound.play(&"parry_stance", 0.0)
	for s: Variant in sparks:
		if s is Vector2:
			parry_tp_hits += 1
			parry_hit_fx(s)
	if SaveGame.reduce_flashing() or not is_instance_valid(world):
		return
	var r := roundi(Tuning.card_parry_arc / KitFx.PX)
	for at: Vector2 in [from, to]:
		var arc := KitFx.new()
		arc.fps = 24.0
		for f: int in [0, 0, 0, 1, 1, 3]:
			arc.frames.append(KitArt.tex_of("parryarc|%d|%d" % [r, f], func() -> KitBuf: return KitMods3.parry_arc(r, f)))
		arc.position = at.round()
		arc.z_index = 20
		arc.set_meta(&"parry_tp", true)
		world.add_child(arc)
	if from.distance_to(to) >= 8.0:
		var n := maxi(2, roundi(from.distance_to(to) / KitFx.PX))
		var line := KitFx.new()
		for f in 4:
			line.frames.append(KitArt.tex_of("parrystreak|%d|%d" % [n, f], func() -> KitBuf: return KitMods3.parry_streak(n, f)))
		line.fps = 12.0
		line.position = ((from + to) / 2.0).round()
		line.rotation = (to - from).angle()
		line.z_index = 19
		line.set_meta(&"parry_tp", true)
		world.add_child(line)


## Teleport: a lime ring and a glint where the player lands (the blast where they left is the
## bomb's own). Nothing under reduce_flashing.
func blink_fx(_from: Vector2, to: Vector2) -> void:
	if SaveGame.reduce_flashing():
		return
	KitFx.ring(world, to + Vector2(0, 10), 9, "lime")
	KitFx.play(world, "fx_glint", to + Vector2(0, -30), 12.0)


## M75 Quick-draw: a draw shot left: a glint at the gun's tip, the CONTROL ring under the player.
## Nothing under reduce_flashing.
## M77e (owner playtest 2026-12-04): Quick-draw's draw shot: a small "x<mult>" over the player
## that drains like a fluid in `life` seconds (DrawMark). The one before it goes.
func draw_mark(mult: float, life: float) -> DrawMark:
	for c in _ui.get_children():
		if c is DrawMark:
			c.queue_free()
	var m := DrawMark.new()
	m.game = self
	m.text = DrawMark.label(mult)
	m.life = life
	_ui.add_child(m)
	return m


func draw_fx() -> void:
	if SaveGame.reduce_flashing() or not is_instance_valid(player):
		return
	var kit := player.get_node_or_null(^"Kit") as KitActor
	if kit != null:
		kit.flash_ring("CONTROL")
		KitFx.play(world, "fx_glint", player.global_position + kit.gun_tip() + Vector2(0, -6), 14.0)


## M75 Flask: a drink: a glint over the head and the TIME ring (the heart fills as it heals).
func flask_fx() -> void:
	if SaveGame.reduce_flashing() or not is_instance_valid(player):
		return
	KitFx.play(world, "fx_glint", player.global_position + Vector2(0, -60), 12.0)
	var kit := player.get_node_or_null(^"Kit") as KitActor
	if kit != null:
		kit.flash_ring("TIME")


## Champion: its bounty lands (a glint where it fell, the RISK ring under the player).
func bounty_fx(at: Vector2) -> void:
	perch.say("BOUNTY PAID.", KitArt.BLOB_HAPPY)
	if SaveGame.reduce_flashing():
		return
	KitFx.play(world, "fx_glint", at + Vector2(0, -24), 12.0)
	var kit := player.get_node_or_null(^"Kit") as KitActor if is_instance_valid(player) else null
	if kit != null:
		kit.flash_ring("RISK")


## --- M102: rewards you can feel ------------------------------------------------------------------
## A LINK CHIP is a gem pickup whose id is "link:<TAG>" (a CardCombos.LINKS tag): taken, it raises
## that link's boost by Tuning.card_link_chip_step per seam for the run (as one LINK BOOST bought),
## flies into its passive chip (the status bar and the jumpers pulse in its colour) and the mascot
## names it. CROWN RUSH: a champion's kill gives Tuning.card_crown_rush fire rate and move speed
## for Tuning.card_crown_rush_s (the player drawn in gold; a timed chip in the buff bar).

const LINK_CHIP := "link:"


static func is_link_chip(id: StringName) -> bool:
	return String(id).begins_with(LINK_CHIP)


## A LINK CHIP id's colour (a KitArt ramp), "orange" for an unknown tag.
static func link_chip_colour(id: StringName) -> String:
	var row := CardCombos.boost_row(String(id).trim_prefix(LINK_CHIP))
	return String(row[5]) if row.size() > 5 else "orange"


## A LINK CHIP lands near `at` (world px): its link drawn on RunState.loot_rng among the links the
## card snaps now (tags sorted as Strings), else among every link. Returns the tag.
func drop_link_chip(at: Vector2) -> String:
	var tags: Array[String] = []
	for t: String in link_counts().keys():
		if not CardCombos.boost_row(t).is_empty() and String(CardCombos.boost_row(t)[5]) != "":
			tags.append(t)
	if tags.is_empty():
		for row: Array in CardCombos.LINKS:
			tags.append(String(row[0]))
	tags.sort()
	var tag := tags[RunState.loot_rng.randi_range(0, tags.size() - 1)]
	_drop(&"gem", _clamp(at, StageRoom.floor_rect().grow(-12.0)), StringName(LINK_CHIP + tag))
	return tag


func take_link_chip(tag: String) -> void:
	if CardCombos.boost_row(tag).is_empty():
		return
	link_chips += 1
	card.link_extra[tag] = float(card.link_extra.get(tag, 0.0)) + Tuning.card_link_chip_step
	buff_bar.extras = card.link_extra
	buff_bar.refresh(tag)
	var src := String((CardCombos.boost_row(tag)[1] as Array)[0])
	_on_buff_landed("snap", src)
	perch.say("%s +%d%%!" % [tag, roundi(Tuning.card_link_chip_step * 100.0)], KitArt.BLOB_HAPPY)
	if is_instance_valid(player) and not SaveGame.reduce_flashing():
		KitFx.play(world, "fx_glint", player.global_position + Vector2(0, -40), 12.0)


## CROWN RUSH: a champion fell (every state); each kill restarts it.
func crown_rush_start() -> void:
	crown_until = RunState.game_time + Tuning.card_crown_rush_s


func crown_left() -> float:
	return maxf(0.0, crown_until - RunState.game_time)


## The fire rate and move speed CROWN RUSH adds now.
func crown_rush() -> float:
	return Tuning.card_crown_rush if crown_left() > 0.0 else 0.0


## A module paid out: its widget on the rack flashes in its colour and "+n" rises from it (n 0:
## the flash alone). Nothing under reduce_flashing.
func reward_fx(module_id: String, n := 0) -> void:
	var m := card.module(module_id) if card != null else null
	if m == null or m.slot < 0 or SaveGame.reduce_flashing():
		return
	tower.reward_flash(m.slot, n, String(KitStates.COLOUR.get(module_id, "gold")))


## M80 PANIC ROOM: a booster pack rises from the sealed room's cache (toward the Booster's stack).
func panic_fx(at: Vector2) -> void:
	KitFx.rise(world, KitArt.tex_of("panic_pack", func() -> KitBuf:
		var g := KitBuf.new(13, 19)
		KitCard.big_pack(g, 0, 0)
		return g), at, 1.0)
	perch.say("A PACK FOR THE ROAD.", KitArt.BLOB_HAPPY)


## M80 IDENTITY THEFT: the crown on the player's head was knocked off (or cashed in at a room
## clear): it rises off the head.
func crown_fx() -> void:
	if not is_instance_valid(player):
		return
	KitFx.rise(world, KitArt.tex("crown", 0), player.global_position + Vector2(0, -50), 0.7)


## Crates: one broke at `at`; a buff's icon rises from it.
func crate_fx(at: Vector2, kind: String) -> void:
	KitFx.play(world, "fx_poof", at, 10.0)
	if kind != "feet" and kind != "hands":
		return
	KitFx.rise(world, KitArt.tex_of("buff|%s" % kind, func() -> KitBuf: return KitMods.buff_buf(kind)), at + Vector2(0, -20))
	var kit := player.get_node_or_null(^"Kit") as KitActor if is_instance_valid(player) else null
	if kit != null and not SaveGame.reduce_flashing():
		kit.flash_ring("LOOT")


## M74b: the mouse in the armory: a press on a bay takes its chip (the Rewire overlay's socket),
## the release drops it, a click buys what it is on (in reach), a right click gives the chip back.
## Esc gives it back too. True when the event was the armory's (other keys go on: pause, volume).
func _terminal_input(event: InputEvent) -> bool:
	if event is InputEventMouse:
		var ui := ui_point((event as InputEventMouse).position)
		var at := ui - Vector2(room_at)
		if event is InputEventMouseMotion:
			terminal.pointer(at)
		elif event is InputEventMouseButton:
			var b := event as InputEventMouseButton
			if b.button_index == MOUSE_BUTTON_LEFT and b.pressed:
				var bay := tower.bay_at(ui)
				if not (bay >= 0 and card.at(bay) != null and terminal.drag_start(bay, at)):
					terminal.click(at)
			elif b.button_index == MOUSE_BUTTON_LEFT:
				terminal.drag_drop(at)
			elif b.button_index == MOUSE_BUTTON_RIGHT and b.pressed:
				terminal.cancel()
		get_viewport().set_input_as_handled()
		return true
	if event is InputEventKey and event.pressed and not event.echo and terminal.key(event as InputEventKey):
		get_viewport().set_input_as_handled()
		return true
	return false


## The run so far, for the end screen: {rooms, kills, bits, modules, seconds}.
func summary() -> Dictionary:
	return {"rooms": rooms_cleared, "kills": kills, "bits": bits_found, "modules": card.ids().filter(func(id: String) -> bool: return id != ""),
		"seconds": play_msec / 1000, "states": card.states().filter(func(st: int) -> bool: return st >= 0),
		"difficulty": Difficulty.name_of(RunState.difficulty)}   # M84


## The dev aid (`-- --room=`, CardGame.next_room): straight to one of the stage's special rooms.
## The elite's room, "fountain"; "door": the room before the boss door, emptied, the key card held;
## "boss": inside, the door already open; "terminal": the boss beaten, 60 bits to spend.
func dev_room(what: String) -> bool:
	if not (what in DEV_ROOMS) or stage == null or stage.boss < 0:
		return false
	var gate := stage.gate()
	match what:
		StageRoom.ELITE, "fountain":
			var r := stage.rooms[stage.elite if what == StageRoom.ELITE else stage.fountain]
			enter_room(r.index, String(r.doors.keys()[0]))
		"door":
			var before := stage.rooms[int(gate[0])]
			before.cleared = true
			key = &"held"
			enter_room(before.index, "")
			player.global_position = StageRoom.entry_point(String(gate[1])).lerp(StageRoom.middle(), 0.45)
		"boss":
			key = &"used"
			stage.boss_open = true
			enter_room(stage.boss, Stage.OPPOSITE[String(gate[1])])
		"terminal":
			key = &"used"
			stage.boss_open = true
			stage.rooms[stage.boss].cleared = true
			boss_dead = true
			_death_done = true
			reward_taken = true
			bits += 60
			enter_room(stage.boss, Stage.OPPOSITE[String(gate[1])])
			open_terminal()
	return true


func _on_pickup(what: StringName, id: StringName) -> void:
	if what == &"gem" and id == BIT:
		bits += 1
		bits_found += 1
	elif what == &"gem" and id == KEY:
		# The key card: into the HUD's slot, with a little shine. No halo.
		key = &"held"
		hud.pop_key()
		perch.say("NOW THE BIG DOOR.", KitArt.BLOB_HAPPY)
		if is_instance_valid(player) and not SaveGame.reduce_flashing():
			KitFx.play(world, "fx_glint", player.global_position + Vector2(0, -40), 12.0)
	elif what == &"gem" and id == STAGE_KEY:
		# M85: a stage key: the HUD's count goes up (a pop); both: the armory door can open.
		keys += 1
		var wing := room().wing   # M115: the trace this key lights
		if wing in ["w", "e"] and not wing in keys_from:
			keys_from.append(wing)
			if room_view.key_wires_on:
				_show_wires()
		hud.pop_key()
		if room_view.key_sign.size() == 1:
			room_view.key_sign[room_view.key_sign.keys()[0]] = [keys, stage.keys_needed]
		perch.say("BOTH KEYS. TO THE ARMORY DOOR!" if keys >= stage.keys_needed else "ONE KEY. ONE MORE EPIC.", KitArt.BLOB_HAPPY)
		if is_instance_valid(player) and not SaveGame.reduce_flashing():
			KitFx.play(world, "fx_glint", player.global_position + Vector2(0, -40), 12.0)
	elif what == &"gem" and is_link_chip(id):
		take_link_chip(String(id).trim_prefix(LINK_CHIP))
	elif what == &"heal":
		(Component.find(player, Health) as Health).heal(1.0)


## M75 (Health.guard): an enemy's hit about to land on the player: a slotted module may take it
## (Flask's shield, Bank's Ranter). Not while the room's grace or i-frames already stop it.
func _guard_hit(info: DamageInfo) -> bool:
	if card == null or info == null:
		return false
	if info.faction == &"enemy" and not RunState.in_grace():
		for m in card.in_seq():
			if m.slot >= 0 and m.guard_hit(info):
				hurt_stop(Tuning.card_shield_stop_frames)   # M145: a shield's break stops as a hit
				return true
		if hotfix != null and hotfix.guard_hit(info):
			hurt_stop(Tuning.card_shield_stop_frames)   # M145
			return true   # M137: REMOVED "THE FIRST HIT ON YOU"
	return _backup_revive(info)


## M126: BACKUP SAVE: the hit that would end the run restores the unit to 2 hearts instead (once a
## run). A hit nothing would let through (the grace, the invincible tool run) spends nothing.
func _backup_revive(info: DamageInfo) -> bool:
	if not backup_left or not is_instance_valid(player) or RunState.invincible or ended != &"":
		return false
	if info.faction == &"enemy" and RunState.in_grace():
		return false
	var h := Component.find(player, Health) as Health
	if h == null or h.hp() - info.amount > 0.001 or float(RunState.rules.hp_floor) > 0.0:
		return false
	backup_left = false
	backup_spent = true
	h.hp_ratio = minf(1.0, CardUpgrades.BACKUP_HEARTS / h.max_hp())
	h.grant_invulnerability(Tuning.card_backup_invuln)
	# M145 (mockup v50, A REBOOT): the hit lands as a hit (its vignette, its kick, its sound), the
	# world stops Tuning.card_backup_stop_frames, the room drops to ink and scans back in, the
	# floppy loads and breaks (InstabilityFx), the two hearts come back one by one.
	hurt_fx.hit(info.pos - player.global_position if info.pos != Vector2.ZERO else Vector2.ZERO)
	hurt_stop(Tuning.card_backup_stop_frames)
	instability.reboot(Time.get_ticks_msec())
	hud.refill(0, InstabilityFx.FREEZE * 1000.0 + 120.0)
	sound.play(&"hurt")
	sound.play(&"backup_restore")
	perch.say("BACKUP RESTORED. THAT WAS THE ONLY COPY.", KitArt.BLOB_HAPPY)
	return true


func _on_player_hit(info: RefCounted) -> void:
	room_hits += 1
	if info is DamageInfo:
		last_hit = String((info as DamageInfo).kind)   # M87: the log's cause of death
	perch.on_hit()
	# M92: the hit reads on the screen: the vignette from its side, the pulse, the shake (HurtFx,
	# the camera) and a few frames of hit-stop. The heart's flash is the HUD's, the blink the kit's.
	var toward := Vector2.ZERO
	if info is DamageInfo and is_instance_valid(player) and (info as DamageInfo).pos != Vector2.ZERO:
		toward = (info as DamageInfo).pos - player.global_position
	hurt_fx.hit(toward)
	hurt_stop(Tuning.card_hurt_stop_frames)


func _on_player_died() -> void:
	_finish(&"crashed")


func _on_shot(projectile: Node) -> void:
	if projectile is Node2D and StringName(projectile.get(&"faction")) == &"enemy":
		# M110a (owner 2026-12-10: enemy shots faster by stage): every enemy shot's travel speed
		# times the stage's Tuning.card_shot_speed. Exactly 1.0 up to THE KERNEL: nothing is touched.
		var fast := CardFoes.shot_speed(stage.stage_no if stage != null else 0)
		if tutorial != null:
			fast *= tutorial.slow()   # M146: the corridor's room 3 fires slow shots (the parry lesson)
		if fast != 1.0 and projectile.get(&"velocity") is Vector2:
			projectile.set(&"velocity", (projectile.get(&"velocity") as Vector2) * fast)
	if not (projectile is Node2D) or StringName(projectile.get(&"faction")) != &"player":
		return
	var p := projectile as Node2D
	room_view.light_shot(p.global_position)   # M124: a muzzle light in THE BOOT SECTOR
	# M74: the bullet mods of the gun that fired it (the Booster's cards) shape the shot.
	var fired_by: Variant = p.get(&"weapon_id")
	var gun: Weapon = null
	if fired_by != null and StringName(fired_by) != &"":
		gun = loadout().held(StringName(fired_by))
		CardBullets.apply(gun, p)
		CardGuns.on_shot(self, gun, p)   # M77: the epics' and the fused guns' shots
	# M74f: Time-reload overclocked makes a hot round a big one; the revolver's rank-6 dead-eye.
	if p.get(&"hot") == true:
		var tr := card.module("time_reload")
		if tr != null and bool(tr.call(&"big_rounds")):
			big_shot(p, Tuning.card_big_round_scale, Tuning.card_big_round_damage)
	CardRankSix.on_shot(self, gun, p)
	# M75: Quick-draw's draw shot, the room rules, Bank's crypto. M84: not in the armory (a test
	# range: no module hears its shots, so nothing there moves a meter or pays).
	if quantize != null:
		quantize.on_shot(p)   # M138: the beat's shot carries the combo (before the Clock hears it)
	if not terminal.is_open:
		card.each(&"on_shot", [p])
	# The shot enters the tree deferred (RunState.spawn), so its rotation is not set yet: read
	# the direction from its velocity.
	var vel: Variant = p.get(&"velocity")
	var dir := (vel as Vector2).normalized() if vel is Vector2 and (vel as Vector2) != Vector2.ZERO else Vector2.RIGHT.rotated(p.global_rotation)
	# At the gun's tip, not where the shot was born.
	var tip := player.global_position + dir * MUZZLE if is_instance_valid(player) else p.global_position
	var held := player.get_node_or_null(^"Kit") as KitActor if is_instance_valid(player) else null
	if held != null:
		held.kick()
		if held.gun != "":
			tip = player.global_position + dir * held.gun_out()   # the flash at the drawn barrel's tip
	var fx := KitFx.play(world, "fx_muzzle", tip, 24.0, false, false)
	fx.rotation = dir.angle()
	if SaveGame.reduce_flashing():
		fx.frames.pop_front()   # M149: no white-hot first frame under reduce_flashing (the burst, then its smoke)
	if gun != null:
		shot_recoil_start(dir, recoil_weight(String(gun.src_id())), -1, recoil_ms(String(gun.src_id())))   # M149: the camera kicks against the aim
		# M156 (mockup v57): the revolver's report leaves a bone ring at the muzzle, the launcher a
		# puff of smoke (looks only; its white first frame dropped under reduce_flashing).
		var ring_of := {"revolver": [5, "bone"], "launcher": [7, "grey"]}
		var rg: Variant = ring_of.get(String(gun.src_id()))
		if rg != null:
			var ring := KitFx.ring(world, tip + dir * 9.0, int(rg[0]), String(rg[1]))
			if SaveGame.reduce_flashing():
				ring.frames.pop_front()


func _on_shot_hit(projectile: Node, target: Node, pos: Vector2) -> void:
	KitFx.play(world, "fx_spark", pos, 20.0)
	if heavy_shot_kill(projectile, target):
		kill_stop(Tuning.card_heavy_kill_stop)   # M145
	if projectile != null and StringName(projectile.get(&"faction")) == &"player" and not terminal.is_open:
		card.each(&"on_shot_hit", [projectile, target, pos])   # M84: never the armory's dummy (Bank's crypto mines nothing there)


func _on_shot_hit_wall(projectile: Node, pos: Vector2, _normal: Vector2) -> void:
	KitFx.play(world, "fx_spark", pos, 20.0)
	if arcs != null and is_instance_valid(projectile):
		arcs.on_wall_hit(pos, projectile.is_in_group(&"player_projectile"))   # M159c: a shot bursts a capacitor
	_cover_hit(pos, Sniper.is_snipe(projectile))


func _on_explosion(pos: Vector2, radius: float) -> void:
	KitFx.blast(world, pos, radius)
	if arcs != null:
		arcs.on_blast(pos, radius)   # M159c
	if room_view != null and room_view.props_break() and not (terminal != null and terminal.is_open):
		var r := room()
		for i in r.props.size():
			if not i in r.broken and r.prop_rect(i).get_center().distance_to(pos) <= radius + COVER_REACH:
				break_prop(i)


# --- M148: THE BOOT SECTOR's floor props are cover that breaks ---------------------------------
## (owner 2026-12-17, mockup v52: "the current props that are indestructible can become
## destroyable"). Any shot that stops on a standing prop (the player's or a foe's) chips it: a crate
## takes COVER_CRATE_HP, a canister COVER_CAN_HP; a blast breaks the ones it reaches. A broken prop
## stays broken for the stage (StageRoom.broken): its body goes (RoomView.prop_broken), it bursts in
## pieces (PropDebris) and leaves scraps on the floor (FloorMarks SCRAP). No stream: the props are the
## stage's data and the shots decide. M150: every stage's props (RoomView.props_break: not the
## tutorial's or the training ground's).
const COVER_CRATE_HP := 3
const COVER_CAN_HP := 2
## M150 (every stage's props break): the two lighter ones. THE HEAP's freed-block stack (its
## "crate_cyan": three hollow blocks) takes 2; THE KERNEL's broken HUD shard (its "can_orange":
## a cracked heart frame) 1. The rest: a crate kind COVER_CRATE_HP, a canister kind COVER_CAN_HP.
const COVER_HP_OF := {"heap|crate_cyan": 2, "kernel|can_orange": 1}
const COVER_REACH := 5.0      ## world px round a prop's body a shot's stop still counts


## M158: a sniper's shot (`snipe`) breaks the prop it stops on outright.
func _cover_hit(pos: Vector2, snipe := false) -> void:
	if room_view == null or not room_view.props_break() or (terminal != null and terminal.is_open):
		return
	var r := room()
	for i in r.props.size():
		if i in r.broken or not r.prop_rect(i).grow(COVER_REACH).has_point(pos):
			continue
		var hits := int(r.prop_hits.get(i, 0)) + 1
		var hp := cover_hp(room_view.biome, String(r.props[i][0]))
		if hits >= hp or snipe:
			break_prop(i)
		else:
			r.prop_hits[i] = hits
			room_view.prop_hit(i)
		return


## M150: the shots floor prop `kind` takes in a stage of look `biome` before it breaks.
static func cover_hp(biome: String, kind: String) -> int:
	var key := "%s|%s" % [biome, kind]
	if COVER_HP_OF.has(key):
		return int(COVER_HP_OF[key])
	return COVER_CRATE_HP if kind.begins_with("crate") else COVER_CAN_HP


## Floor prop `i` of the shown room breaks.
func break_prop(i: int) -> void:
	var r := room()
	if i < 0 or i >= r.props.size() or i in r.broken:
		return
	r.broken.append(i)
	r.prop_hits.erase(i)
	props_broken += 1
	var q: Array = r.props[i]
	room_view.prop_broken()
	var debris := PropDebris.new()
	debris.setup(room_view.biome, String(q[0]), r.wing, (Vector2(int(q[1]), int(q[2])) - Vector2(KitLive.PAD)) * RoomView.PX)
	world.add_child(debris)
	room_view.mark_scrap(r.prop_rect(i).get_center())
	sound.play(&"prop_break")


## M148: room `r`'s depth in its stage, 0 (the start) to 1 (the deepest room).
func depth_level(r: StageRoom) -> float:
	var deepest := 1
	for q in stage.rooms:
		deepest = maxi(deepest, q.depth)
	return clampf(float(r.depth) / float(deepest), 0.0, 1.0)


# --- M78a: the drag-swap (PLAN 0.17, v16) -------------------------------------------------------

## True when units may be moved: no enemy alive or on its way (a cleared room, a corridor, the
## armory, the Shop), nothing paused, no panel or route screen, no upgrade flash in the armory.
## Polish (owner 2026-12-15: "debug room should allow drag & drop of modules"): its targets never count
## as a fight there, so the card is always open to drags and swaps.
func can_rearrange() -> bool:
	return card != null and ended == &"" and not get_tree().paused and panels.mode == &"" and not is_instance_valid(route) \
			and (enemies_left() == 0 or training != null) and not (is_instance_valid(boss) and not boss_dead) and (terminal == null or terminal.flashing.is_empty())


## M138.1 (owner 2026-12-15: "CURSOR: drag and drop modules too"): the tower's chips may be dragged and
## swapped now: as can_rearrange, or in a fight with CURSOR on the card at 1.0 or up (its drag's state;
## the same swap, install plays and link previews). Never with a panel, a route screen, the pause, the
## end screen or an upgrade flashing in the armory.
func can_swap_units() -> bool:
	if can_rearrange():
		return true
	if card == null or ended != &"" or get_tree().paused or panels.mode != &"" or is_instance_valid(route) \
			or (terminal != null and not terminal.flashing.is_empty()):
		return false
	var cur := card.module("cursor")
	return cur != null and cur.state >= CardModule.ONE


## The bay a tower point (art px) can drop on (-1 none).
func _swap_bay(ui: Vector2) -> int:
	if ui.x < 0.0 or ui.x >= KitTower.W:
		return -1
	var b := tower.bay_at(ui)
	return b if b >= 0 and b < mini(card.size(), KitTower.units) else -1


## The mouse takes bay `bay`'s chip at `ui` (tower art px). M78a.1 (owner): the chip is the
## handle; a press on the widget takes nothing. False (and nothing shows) in a fight, on an empty
## bay or while the tower is busy (an install: a swap's two installs lock the drag until settled).
func grab(bay: int, ui: Vector2) -> bool:
	if not held.is_empty() or bay < 0 or bay >= mini(card.size(), KitTower.units) or card.at(bay) == null \
			or not Tower.chip_rect(bay).has_point(ui) or not can_swap_units() or tower.busy():
		return false
	held = {"bay": bay, "grab": ui - Tower.seat_at(bay), "at": ui}
	if can_recompile() and _recompile_hint_on != stage_no:
		_recompile_hint_on = stage_no
		perch.say("DROP IT ON ME: I RECOMPILE IT.", KitArt.BLOB_THINKING)
	_held_view()
	return true


## The held chip follows the pointer (tower art px); the preview follows the bay under it.
func drag_to(ui: Vector2) -> void:
	if held.is_empty():
		return
	held["at"] = ui
	_held_view()


func _held_view() -> void:
	var bay := int(held["bay"])
	var ui: Vector2 = held["at"]
	var shop := card.module("shop")
	var room := ui.x >= KitTower.W and (terminal.drag_active() or (shop != null and not (shop.get(&"dragging") as Dictionary).is_empty()))
	tower.lift = {"bay": bay, "at": ui - (held["grab"] as Vector2) + Vector2(0, -1) + _touch_lift(), "shown": not room}
	var over := _swap_bay(ui)
	if mobile != null:
		tower.touch_sel = over if over != bay and bool(held.get("moved", false)) else tap_sel   # the drop target
	perch.lure = 0 if not can_recompile() else (2 if _over_perch(ui) else 1)   # M113
	tower.hint = CardCombos.preview(card.ids(), bay, over) if over >= 0 and over != bay else {}
	tower.hint_names = CardCombos.preview_names(card.ids(), CardCombos.moved(card.ids(), bay, over)) if over >= 0 and over != bay else {}


## The held chip is let go at `ui`: on another bay the two trade places (an empty bay takes it).
## False (the layout stays, no animation) anywhere else.
func drop(ui: Vector2) -> bool:
	if held.is_empty():
		return false
	var from := int(held["bay"])
	var at: Vector2 = tower.lift.get("at", Tower.seat_at(from))
	_clear_held()
	var to := _swap_bay(ui)
	if to < 0 or to == from or not can_swap_units():
		return false
	return swap_units(from, to, at)


## Bay `from`'s module goes to bay `to` (GameCard.move: a swap is not an eject) and both land
## with the real install (M78a.1, owner; Tower.reinstall, visual only): the dropped chip flies
## from where it was let go (`at`: its top-left; INF: its old bay), the other from its old bay.
func swap_units(from: int, to: int, at := Vector2.INF) -> bool:
	var other := card.at(to) != null
	var start := at if at != Vector2.INF else Tower.seat_at(from)
	if not card.move(from, to):
		return false
	swaps += 1
	tower.reinstall(to, start)
	if other:
		tower.reinstall(from, Tower.seat_at(to))
	return true


func _clear_held() -> void:
	held = {}
	if mobile != null:
		tower.touch_sel = tap_sel
	perch.lure = 0
	tower.lift = {}
	tower.hint = {}
	tower.hint_names = {}


## Right click, Esc, an enemy: the unit goes back, every preview clears (the armory's and the
## Shop's chip drag too). True when something was held.
func cancel_held() -> bool:
	if not offer_held.is_empty():
		_clear_offer_held()
		return true
	if held.is_empty():
		return false
	_clear_held()
	_end_other_drags()
	return true


func _end_other_drags() -> void:
	if terminal.drag_active():
		terminal.cancel()
	var shop := card.module("shop")
	if shop != null:
		shop.call(&"drop_drag")


## The mouse for the drag-swap. True when the event was used up (the swap's drop, a cancel).
func _rearrange_input(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key := event as InputEventKey
		if (not held.is_empty() or not offer_held.is_empty()) and key.pressed and not key.echo and (key.keycode == KEY_ESCAPE or event.is_action_pressed(&"pause")):
			cancel_held()
			return true
		return false
	if not (event is InputEventMouse):
		return false
	var ui := ui_point((event as InputEventMouse).position)
	if event is InputEventMouseMotion:
		tower.hover_gap = tower.gap_at(ui) if held.is_empty() and offer_held.is_empty() else -1
		tower.tags_out = can_rearrange()   # M83: in a fight a hover tag stays over the tower
		drag_offer(ui)
		_tap_moved((event as InputEventMouse).position)
		drag_to(ui)
		return false   # the armory's and the Shop's chip follow the pointer too
	var b := event as InputEventMouseButton
	if b == null:
		return false
	if b.button_index == MOUSE_BUTTON_RIGHT and b.pressed and (not held.is_empty() or not offer_held.is_empty()):
		cancel_held()
		return true
	if b.button_index != MOUSE_BUTTON_LEFT:
		return false
	if b.pressed and grab_offer(ui):
		return true   # M78b: the offered chip, on a full card
	if not b.pressed and not offer_held.is_empty():
		drop_offer(ui)
		return true
	if b.pressed:
		var bay := _swap_bay(ui)
		if mobile != null:
			_tap = {"bay": bay, "at": b.position, "last": b.position, "moved": false}   # Mobile Port Phase 2: a tap, until it moves
		if bay >= 0:
			grab(bay, ui)   # in a fight a grab does nothing at all
		return false        # the armory's and the Shop's chip drag start from the same press
	if mobile != null and not _tap.is_empty():
		var tap := _tap
		_tap = {}
		if not bool(tap["moved"]) and int(tap["bay"]) >= 0 and _swap_bay(ui) == int(tap["bay"]):
			return tap_bay(int(tap["bay"]))
	if held.is_empty():
		return false
	if mobile != null:
		tap_select(-1)   # a drag's drop: the tap's pick is over
	if _over_perch(ui):
		var from := int(held["bay"])
		_clear_held()
		perch.lure = 0
		if can_recompile():
			recompile(from)
		elif recompile_used() >= Tuning.card_recompiles:
			perch.say("NO RECOMPILE LEFT THIS STAGE.", KitArt.BLOB_THINKING)
		return true
	var to := _swap_bay(ui)
	if to >= 0 and to != int(held["bay"]):
		_end_other_drags()   # a drop on another bay is the swap's
		drop(ui)
		return true
	_clear_held()
	return false   # the socket and the SELL kiosk take their drop as before; elsewhere it goes back


# --- Mobile Port Phase 2: the drawer's taps ------------------------------------------------------

## A phone only (owner 2026-12-18): a TAP on a bay of the drawer, not a drag. The first tap on a chip
## picks it (its bay lit, its info plate beside it); a tap on another bay while one is picked trades
## the two at once (swap_units, the drag's and the pad rack's own swap; an empty bay takes the chip);
## a tap on the picked chip puts it down. With the armory's Rewire overlay open, a tap sends the chip
## to its socket (CHOOSE without a drag). A press that moves past TAP_PX is the hold-and-drag as ever.
const TAP_PX := 6.0            ## art px (of the frame) a tap's finger may wander
var tap_sel := -1              ## the bay a tap picked (-1 none)
var _tap := {}                 ## the press under way: {bay, at (screen px), last (screen px), moved}
const EDGE_PAN := 26.0         ## art px from the screen's top or bottom where a dragged chip pans the drawer
const EDGE_PAN_SPEED := 110.0  ## art px a second


## The finger moved to screen point `p`: past TAP_PX the press is a drag (the chip lifts off).
func _tap_moved(p: Vector2) -> void:
	if not _tap.is_empty():
		_tap["last"] = p
	if _tap.is_empty() or bool(_tap["moved"]) or (p - (_tap["at"] as Vector2)).length() <= TAP_PX * k:
		return
	_tap["moved"] = true
	if not held.is_empty():
		held["moved"] = true


## A phone: a dragged chip rides over the finger, not under it (tower art px; ZERO on a desktop and
## until the press has moved).
const TOUCH_LIFT := Vector2(0, -12)
func _touch_lift() -> Vector2:
	return TOUCH_LIFT if mobile != null and bool(held.get("moved", false)) else Vector2.ZERO


## The tap's pick is bay `bay` now (-1: none): its corners light, its plate shows (update_hover).
func tap_select(bay: int) -> void:
	tap_sel = bay
	if is_instance_valid(tower):
		tower.touch_sel = bay


## A tap landed on bay `bay`. True when it did something (picked, put down, swapped, socketed).
func tap_bay(bay: int) -> bool:
	_clear_held()
	if mobile == null or bay < 0 or bay >= mini(card.size(), KitTower.units) or not can_swap_units() or tower.busy():
		_end_other_drags()
		return false
	if terminal.rewire and card.at(bay) != null:
		# The Rewire overlay: the tapped chip goes into the socket, and the drawer gets out of its way.
		tap_select(-1)
		if terminal.drag_active():
			terminal.cancel()
		if terminal.load_bay(bay):
			Sound.ui(&"ui_click")
			mobile.set_open(false)
		return true
	_end_other_drags()
	if tap_sel < 0 or card.at(tap_sel) == null:
		if card.at(bay) == null:
			tap_select(-1)
			return false
		tap_select(bay)
		Sound.ui(&"ui_click")
		return true
	if bay == tap_sel:
		tap_select(-1)
		Sound.ui(&"ui_back")
		return true
	var from := tap_sel
	tap_select(-1)
	if swap_units(from, bay):
		Sound.ui(&"ui_click")
	return true


## Every frame on a phone: the tap's pick goes with the drawer, a fight, or its chip.
func _tap_tick(delta := 0.0) -> void:
	if tap_sel >= 0 and (not mobile.open or not can_swap_units() or card.at(tap_sel) == null):
		tap_select(-1)
	if not _tap.is_empty() and not mobile.open and held.is_empty():
		_tap = {}   # the drawer went in under the finger: no tap to finish
	# A dragged chip near the screen's top or bottom pans the drawer under it (the scaled tower is
	# taller than the screen): the bays past the edge come to the finger.
	if not held.is_empty() and bool(held.get("moved", false)) and _tap.has("last"):
		var safe := Mobile.safe_rect(Mobile.view(get_tree().root))
		var p: Vector2 = _tap["last"]
		var dir := 0.0
		if p.y > safe.end.y - EDGE_PAN * k:
			dir = -1.0
		elif p.y < safe.position.y + EDGE_PAN * k:
			dir = 1.0
		if dir != 0.0:
			mobile.pan_by(dir * EDGE_PAN_SPEED * delta)
			tower.base = mobile.drawer_at(mobile.slide)
			drag_to(ui_point(p))


# --- M78b: the full-card offer, dropped on a bay -------------------------------------------------

## The offered chip in the mouse's hand ({}: none): {grab (the pointer from the chip's top-left),
## at (the pointer, art px of the frame)}.
var offer_held := {}
var offer_drops := 0


## True when the offered chip can be dragged onto a bay: an offer in the room (not the armory's
## socket), a full card (else E slots it into the free bay), nothing open, no enemy alive, the
## tower at rest.
## M85: an UPGRADE chip is always dragged (onto the module it upgrades), the card full or not.
func can_drop_offer() -> bool:
	return not offer.is_empty() and String(offer.get("flavour", "")) != "terminal" and (card.full() or CardOffers.is_upgrade(offer)) \
			and panels.mode == &"" and can_rearrange() and not tower.busy()


## Where the offered chip can be taken with the mouse (art px of the frame).
func offer_chip_rect() -> Rect2:
	return Rect2(chip_at(), Vector2(KitCard.CHIP)).grow(2.0)


## A press at `ui` on the offered chip takes it (false: not on it, or it cannot be dragged now).
func grab_offer(ui: Vector2) -> bool:
	if not offer_held.is_empty() or not can_drop_offer() or not offer_chip_rect().has_point(ui):
		return false
	offer_held = {"grab": ui - chip_at(), "at": ui}
	HumanInput.hud_drag = true   # the press that takes the chip fires no shot
	_offer_view()
	return true


## The held offer chip follows the pointer; over a bay: that widget's red dashed edge (it would be
## replaced) and the links it would make or break.
func drag_offer(ui: Vector2) -> void:
	if offer_held.is_empty():
		return
	offer_held["at"] = ui
	_offer_view()


func _offer_view() -> void:
	var ui: Vector2 = offer_held["at"]
	var over := _swap_bay(ui)
	var at := (ui - (offer_held["grab"] as Vector2)).round() + Vector2(0, -1)
	offer_held["chip"] = at
	tower.lift = {"bay": -1, "offer": true, "at": at, "shown": false}
	if CardOffers.is_upgrade(offer):
		# M85: an upgrade replaces nothing and breaks no link: no red edge, no preview.
		tower.replace_bay = -1
		tower.hint = {}
		tower.hint_names = {}
		offer_view.modulate.a = 0.35
		terminal.top.queue_redraw()
		return
	tower.replace_bay = over
	tower.hint = CardCombos.preview_replace(card.ids(), over, String(offer["id"])) if over >= 0 else {}
	tower.hint_names = CardCombos.preview_names(card.ids(), CardCombos.replaced(card.ids(), over, String(offer["id"]))) if over >= 0 else {}
	offer_view.modulate.a = 0.35
	terminal.top.queue_redraw()


## Let go at `ui`: on a bay, the offered module replaces that bay's (a real install from where the
## chip was let go); anywhere else it goes back. True when it took.
func drop_offer(ui: Vector2) -> bool:
	if offer_held.is_empty():
		return false
	var from: Vector2 = offer_held.get("chip", chip_at())
	_clear_offer_held()
	var bay := _swap_bay(ui)
	if CardOffers.is_upgrade(offer):
		return bay >= 0 and can_drop_offer() and use_upgrade(bay)   # M85: anywhere else it goes back
	if bay < 0 or card.at(bay) == null or not can_drop_offer():
		return false
	offer_drops += 1
	return _swap_offer(bay, from)


## M85: the UPGRADE chip dropped on bay `bay`: its module goes one state up (upgrade_bay: the bay's
## state flash, the mascot names the state) and the offer is used. An empty bay or an overclocked
## module refuses it (the F2 aid's cue: the refusal sound and a line); the chip stays in the room.
## True when it took.
func use_upgrade(bay: int) -> bool:
	var m := card.at(bay) if bay >= 0 and bay < card.size() else null
	if m == null or m.maxed():
		sound.play(&"fountain_no")
		perch.say("%s IS MAXED." % m.title.to_upper() if m != null else "AN EMPTY BAY. PICK A MODULE.", KitArt.BLOB_THINKING)
		return false
	upgrade_bay(bay)
	upgrade_drops += 1
	_show_offer({})
	return true


## M85: the mascot offers an UPGRADE chip now (tests, tools; the run's own come from CardOffers).
func offer_upgrade() -> void:
	_show_offer({"id": CardOffers.UPGRADE, "flavour": CardOffers.UPGRADE, "line": CardOffers.UPGRADE_LINE})


func _clear_offer_held() -> void:
	offer_held = {}
	HumanInput.hud_drag = false
	tower.lift = {}
	tower.hint = {}
	tower.hint_names = {}
	tower.replace_bay = -1
	offer_view.modulate.a = 1.0
	terminal.top.queue_redraw()


## The held offer chip, over everything (the armory's top layer: origin the room's top-left).
func _draw_offer_held(node: Node2D) -> void:
	if offer_held.is_empty() or offer.is_empty():
		return
	var id := String(offer["id"])
	var st := int(offer.get("state", 0))
	var chip: Texture2D
	if CardOffers.is_upgrade(offer):
		chip = KitArt.tex_of("dragchip|@upgrade", func() -> KitBuf: return KitCard.upgrade_chip().outlined(KitArt.ink()))   # M85
	else:
		chip = KitArt.tex_of("dragchip|%s|%d" % [id, st], func() -> KitBuf: return KitCard.chip(id, CardModules.tag_of(id), st).outlined(KitArt.ink()))
	var at: Vector2 = (offer_held["chip"] as Vector2) - Vector2(room_at) - Vector2(1, 1)
	node.draw_texture(chip, at + Vector2(1, 1), KitArt.ink())
	node.draw_texture(chip, at)


## M128: a STRATEGY MODE turn fight runs (either side's turn): the modules that act on their own
## or on a key wait (Slow motion, Auto-fire, the dash modules, Transform).
func turn_fight() -> bool:
	return strategy != null and strategy.fighting()


## M128.2: STRATEGY MODE's chip tip on the buff bar: the toggle's key and state (M137.1: the squad
## has no chip of its own: it is STRATEGY MODE with a Trainer).
func strategy_notes() -> Dictionary:
	var cap := CardStrategy.toggle_cap()
	var line: Array = ["%s: REAL TIME" % cap, KitArt.c("gold", 3), false] if strategy.enabled \
			else ["OFF  %s: TURNS" % cap, KitArt.c("grey", 3), true]
	return {CardCombos.STRATEGY_MODE: line}


## M128: STRATEGY MODE's two views, made the first time a turn fight runs (never in a run without
## it: a node made here would shift the auto-named nodes the card hash reads).
func _strategy_views() -> void:
	if strategy == null or not strategy_views.is_empty() or not (strategy.fighting() or strategy.idle_off()):
		return
	for on_ui: bool in [false, true]:
		var v := StrategyView.new()
		v.name = "StrategyUi" if on_ui else "StrategyFloor"
		v.strategy = strategy
		v.ui = on_ui
		if on_ui:
			_ui.add_child(v)
		else:
			v.scale = Vector2(WORLD_PX, WORLD_PX)
			world.add_child(v)
		strategy_views.append(v)


## M138: QUANTIZE's three views, made the first time a room snaps or a boss fight runs with it (never in
## a run without it: a node made here would shift the auto-named nodes the card hash reads).
func _quantize_views() -> void:
	quantize_views.assign(quantize_views.filter(func(v: Variant) -> bool: return is_instance_valid(v)))   # M153.1: freed ones are not QuantizeViews
	if quantize == null or not quantize_views.is_empty() or not (quantize.snapped or quantize.boss_real_time()):
		return
	for layer: int in [QuantizeView.FLOOR, QuantizeView.MARKS, QuantizeView.UI]:
		var v := QuantizeView.new()
		v.name = ["QuantizeFloor", "QuantizeMarks", "QuantizeUi"][layer]
		v.q = quantize
		v.layer = layer
		if layer == QuantizeView.UI:
			_ui.add_child(v)
		else:
			v.scale = Vector2(WORLD_PX, WORLD_PX)
			world.add_child(v)
		quantize_views.append(v)


## M78a: combo `name` just acted because module `source` did (BULLET TIME's slow kill, HOT LOOP's
## ring, FISHING BOT's throw, CARD COUNTING's hand): its jumper fires from the source's bay.
func combo_fired(name: String, source: String) -> void:
	combos_fired += 1
	# M89: a pair works card-wide; its jumper fires only when the pair snaps (its boost tag).
	var mem := CardCombos.members(name)
	if mem.size() == 2 and not CardCombos.snaps(name):
		# M95: the pair's seam fires when its two modules touch and their facing teeth snap (by
		# colour: any link), from the source's side.
		var a := card.find(String(mem[0]))
		var b := card.find(String(mem[1]))
		var at := card.find(source)
		var g := mini(a, b)
		if a < 0 or b < 0 or absi(a - b) != 1 or (at != a and at != b) or not tower.pin_lit(g, 1):
			return
		tower.fire(g, at, 0, card.at(at).tag, source)
		return
	for f: Array in card.combos():
		if String(f[0]) != name:
			continue
		var from := card.find(source)
		if from < int(f[1]) or from > int(f[2]):
			return
		# M78b: a run passes the spark on, gap by gap, outward from the source (its tag's colour).
		var tag := card.at(from).tag
		var step := int(Tower.FIRE_RUN * 1000.0)
		for g in range(from, int(f[2])):
			tower.fire(g, g, (g - from) * step, tag, source)
		for g in range(from - 1, int(f[1]) - 1, -1):
			tower.fire(g, g + 1, (from - 1 - g) * step, tag, source)
		return


## M83 (v18 combo snap, owner 2026-12-05): the mascot reacts the first time each combo snaps in a
## run, one short perch line. A run's joints snap one after the other: the first snap of a block
## names its biggest new combo and every combo in that block counts as said (no line per joint).
## M113.6: a core taken with no prototype slotted (the owner's line).
const CORE_CAP_LINE := "EVERY MODULE IS V1.0. CORES STOP THERE.\nTHE ARMORY GOES FURTHER."
const SNAP_LINES: Array[String] = ["CLICK! %s.", "THEY FIT. %s!", "SNUG. %s."]
const SNAP_LINE_FULL := "ALL FOUR! %s!"
var combos_said := {}
var snap_lines := 0


const PAR_GAP := 4                      ## M116.2: art px between the buff bar and the par clock
var par_tag_at := Vector2()             ## M116.2: the par clock's top-left in the frame (_place_buff_bar)


## M94: the buff bar sits HudLinks.GAP right of the status bar (which grows with the hearts), same
## top; the connectors learn both places.
func _place_buff_bar() -> void:
	var at := hud.position + Vector2(hud.status_at)
	var sz := Vector2(KitReadout.status_size(hud.hearts_max(), bits, hud.keys_needed))
	buff_bar.position = at + Vector2(sz.x + HudLinks.GAP, 0)
	if mobile != null:
		buff_bar.no_button = true   # a phone: no TAB button (LINKS / CODEX is in the pause menu)
	# M116.2: the Timer's par clock right of the buff bar, centred on the status bar's height.
	par_tag_at = Vector2(buff_bar.button_rect().end.x + PAR_GAP, buff_bar.position.y + floorf((sz.y - KitMods.PAR_H) / 2.0))   # Polish: past the LINKS button
	hud_links.status = Rect2(at, sz)
	# In the armory the bar's chips are on the wall's PASSIVES display (CardTerminal): the bar and
	# its jumpers go, the pointer is the display's.
	var armory := terminal != null and terminal.is_open
	buff_bar.visible = not armory
	hud_links.bar = Rect2() if armory else Rect2(buff_bar.position, Vector2(buff_bar.size()))
	if terminal != null:
		terminal.mouse = _mouse_ui - Vector2(room_at) if armory else Vector2.INF


## Where the combo banner's chip `i` flies to (the art frame's px): the buff bar's next seat, or
## the armory's PASSIVES display while it is open.
func buff_dock(i: int) -> Vector2:
	if terminal != null and terminal.is_open:
		return Vector2(room_at) + terminal.passive_dock(buff_bar.chips.size() + i)
	return buff_bar.next_at(i)


## M98.2: where the chip named so already sits (the bar, or the armory's display); Vector2.INF: nowhere.
func buff_dock_of(name: String) -> Vector2:
	var i := buff_bar.index_of(name)
	if i < 0:
		return Vector2.INF
	if terminal != null and terminal.is_open:
		return Vector2(room_at) + terminal.passive_dock(i)
	return buff_bar.at_of(name)


## M94: the banner's entry is over: its chips dock, unless the card lost them meanwhile.
## M95.1: how many seams snap in each colour link now, {tag: count} (a run counts once).
func link_counts() -> Dictionary:
	var out := {}
	for f: Array in card.combos():
		out[String(f[0])] = int(out.get(String(f[0]), 0)) + 1
	return out


func _on_banner_docked(e: Dictionary) -> void:
	var on := combos_on()
	if String(e["secret"]) != "" and on.has(String(e["secret"])):
		buff_bar.add("secret", String(e["secret"]), "", String(e["src"]), 0.0, 1, e.get("mods", []))
	for st: Array in ComboBanner.strips(e):
		if on.has(String(st[0])):
			buff_bar.add("snap", String(st[0]), String(st[1]), String(st[2]), 0.0, int(st[4]))


## M127: legendary `n` formed. Its showcase the first time in this run (its chips in bay order, top
## to bottom: the cables never cross); after that only its gold chip lands in the buff bar.
func call_out_legend(n: String) -> void:
	var ids := card.ids()
	var mods := CardCombos.members_on(n, ids)
	if legends_shown.has(n):
		if not buff_bar.has(n):
			buff_bar.add("secret", n, "", CardCombos.source(n), 0.0, 1, mods)
		return
	legends_shown[n] = true
	var bays: Array = []
	for i in ids.size():
		if ids[i] in mods and not (i in bays):
			bays.append(i)
	var order: Array = []
	var states: Array = []
	for i: int in bays:
		order.append(ids[i])
		var m := card.at(i)
		states.append(m.state if m != null else 1)
	legend_show.play(n, order, bays, states)


## M127: the showcase is over: the legendary's gold chip lands, unless the card lost it meanwhile.
func _on_legend_docked(n: String, mods: Array) -> void:
	if combos_on().has(n) and not buff_bar.has(n):
		buff_bar.add("secret", n, "", CardCombos.source(n), 0.0, 1, mods)


## M94: a chip docked: the status bar's rivets flash, a pulse in its colour crosses the jumpers.
func _on_buff_landed(kind: String, src: String) -> void:
	hud.status.flash()
	hud_links.data(BuffBar.rim_of(kind, src)[3])


## M94: the timed buffs running now, for the buff bar: [[name, readout, src, left, in all], ...].
## Quick-draw's boost, then the Crates buffs (they left the wall rail for the bar).
func timed_buffs() -> Array:
	var out: Array = []
	var qd := card.module("quick_draw")
	if qd != null and bool(qd.call(&"boosting")):
		out.append(["QUICK-DRAW", "X%s DAMAGE" % String.num(float(qd.call(&"mult")), 1).trim_suffix(".0"), "quick_draw",
				float(qd.get(&"boost_left")), float(qd.call(&"boost_s"))])
	var pr := card.module("parry")
	if pr != null and bool(pr.call(&"overdrive")):
		out.append(["OVERDRIVE", "+%d%% SPEED, FIRE RATE" % roundi(Tuning.card_parry_overdrive * 100.0), "parry",
				float(pr.get(&"overdrive_left")), Tuning.card_parry_overdrive_s])   # M108
	if crown_left() > 0.0:
		out.append(["CROWN RUSH", "+%d%% FIRE RATE, SPEED" % roundi(Tuning.card_crown_rush * 100.0), "champion",
				crown_left(), Tuning.card_crown_rush_s])   # M102
	for b: Array in hud.buffs:
		var left := float(b[1])
		var frac := maxf(float(b[2]), 0.001)
		var feet := String(b[0]) == "feet"
		out.append(["CRATE BOOTS" if feet else "CRATE MAG", "MOVE FASTER" if feet else "QUICK RELOAD", "crates", left, left / frac])
	return out


## M94: the names of every secret combo and snap on the card now.
func combos_on() -> Dictionary:
	var ids := card.ids()
	var on := {}
	for n: String in CardCombos.formed(ids):
		on[n] = true
	for names: Array in CardCombos.gap_names(ids):
		for n: String in names:
			on[n] = true
	return on


## M92.3: the card changed: a combo or a snap that is no longer on it is forgotten, so the banner
## shows it again when it comes back.
func _forget_lost_combos() -> void:
	var ids := card.ids()
	if ids == _shown_ids:
		return
	_shown_ids = ids.duplicate()
	for n: String in CardCombos.formed(ids):
		combos_run[n] = true   # M144: the end card's count
		var first := CardProfile.discover("combos", n)
		if first:
			codex_new.append(n)   # M144: NEW IN CODEX
		if first and training == null:   # M118: found, for the board (any run, the tutorial)
			CardProfile.earn(CardUpgrades.BYTES_COMBO)   # M126: a combo found for the first time
			bytes_run += CardUpgrades.BYTES_COMBO
	var on := combos_on()
	if buff_bar != null:
		buff_bar.keep_combos(on)   # M94: a lost combo's chip leaves the bar
	for n: String in combos_shown.keys():
		if not on.has(n):
			combos_shown.erase(n)


## M92: the secret combos (CardCombos.TABLE's card-wide pairs; the runs come with their snap) on
## the card that the banner has not shown since they formed go to it (M92.3: again after a combo
## was lost and regained). A snap that follows hangs under it.
func call_out_secrets() -> Array[String]:
	_forget_lost_combos()
	var said: Array[String] = []
	for n: String in CardCombos.formed(card.ids()):
		if combos_shown.has(n) or (CardCombos.members(n).size() != 2 and not n in CardCombos.ANYWHERE):   # M117.6: CHEATER too
			continue
		combos_shown[n] = true
		said.append(n)
		if CardCombos.legendary(n):
			call_out_legend(n)   # M127: CHEATER, a legendary: its showcase, not the plate
			continue
		combo_banner.secret(n, CardCombos.members_on(n, card.ids()))   # M117.3: its modules' icons
	if not said.is_empty() and coach != null:
		coach.on_combo()   # M146.1: the first secret combo's coach line
	return said


func _on_snapped(g: int) -> void:
	snaps += 1   # M119: the log
	if coach != null:
		coach.on_link()   # M146.1: the first link's coach line
	var a := g
	var b := g
	while a > 0 and tower.link_shown(a - 1):
		a -= 1
	while b + 1 < tower.gap_count() and tower.link_shown(b + 1):
		b += 1
	var fresh := ""
	for q in range(a, b + 1):
		for n: String in tower.gap_names(q):
			if not combos_said.has(n) and (fresh == "" or CardCombos.members(n).size() > CardCombos.members(fresh).size()):
				fresh = n
	for q in range(a, b + 1):
		for n: String in tower.gap_names(q):
			combos_said[n] = true
	# M92: the snap's callout goes through the combo banner: a run is a SECRET COMBO of its own, a
	# boost hangs under the secret combo it came with (or shows its strip alone). M92.3: the banner
	# shows a snap again when it was lost and regained (the mascot's line stays once a run).
	_forget_lost_combos()
	# M92.4: every new snap of the block goes to the banner (they stack under one another); the
	# runs first, so the snaps hang under their plate.
	var show: Array[String] = []
	for q in range(a, b + 1):
		for n: String in tower.gap_names(q):
			if not combos_shown.has(n):
				combos_shown[n] = true
				show.append(n)
	for n in show:
		if CardCombos.boost_row(n).is_empty():
			if CardCombos.legendary(n):
				call_out_legend(n)   # M127: a run of 3+ is a legendary: its showcase (its snaps wait, then show alone)
			else:
				combo_banner.secret(n, CardCombos.members_on(n, card.ids()))
	# M98.2: a link is called out with its seams' count and total ("RAPID LINK x2", "+30% FIRE
	# RATE"): when it forms, and again each time a new seam of its colour raises it.
	var counts := link_counts()
	var raised: Array[String] = []
	for q in range(a, b + 1):
		for n: String in tower.gap_names(q):
			var c := int(counts.get(n, 1))
			if not show.has(n) and not raised.has(n) and c >= 2 and c > int(links_shown.get(n, 1)) and not CardCombos.boost_row(n).is_empty():
				raised.append(n)
			links_shown[n] = c
	for n in show + raised:
		if not CardCombos.boost_row(n).is_empty():
			var c := int(counts.get(n, 1))
			combo_banner.snap(n, c, CardCombos.stacked_readout(n, c, float(card.link_extra.get(n, 0.0))) if c > 1 else "")
	if fresh == "":
		return
	var full := CardCombos.members(fresh).size() >= KitTower.UNITS
	perch.say((SNAP_LINE_FULL if full else SNAP_LINES[snap_lines % SNAP_LINES.size()]) % fresh, KitArt.BLOB_HAPPY)
	snap_lines += 1
