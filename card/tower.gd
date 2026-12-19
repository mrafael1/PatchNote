class_name Tower
extends Node2D
## M71a / M71b (PLAN 0.16): the machine's left tower on screen (art px; the game scales this
## node): the kit's fixed tower art, the live board's lights, the two weapon cards read from the
## player's Loadout, and the Game Card: each slotted module's live widget on its mount, its
## chip in its bay, its traces lit in its tag's colour.
## M78a (PLAN 0.17, v16 "position is the combo"; the gold pair rail and its "x2" tab are gone):
## the 13-row gap between two touching widgets holds their coupler (KitSlots): two bare pin
## headers, or the PCB jumper of a combo (it forms in 2 frames with a relay click and a blink,
## breaks with its pins retracting, fires a spark in the source module's tag colour toward the
## target, whose border lights white for 2 frames). Evolve's conduit runs across the gap to the
## chip it evolves (the lime fold). The drag-swap (M78a.1, owner): the CHIP is the handle. The
## chip in the mouse's hand (`lift`) draws above everything, risen 1 px on a crisp 1 px shadow;
## its bay shows the empty socket tray and its widget stays where it is, unplugged (dimmed). The
## preview (`hint`) sits in the gaps between the widgets only: the links it would make (lime
## dashes), break (a red X) and an amber border on each widget that would lose one. The drop
## plays the real install on both bays (`reinstall`: the chip flies in, seats, the traces, the
## frame, the panels, the blink, the sweep), visual only: the modules moved, nothing was slotted.
## Under reduce_flashing: the jumper appears in place, no spark, no border, the LED lit 0.3 s, the
## chevrons steady, no conduit flash.
## M83 (v18 combo snap, owner 2026-12-05): the pin headers and the jumper are gone. Every widget
## wears copper puzzle teeth on its top and bottom edges (KitSlots.joint, built in the gap). A combo
## SNAPS: charge, lurch, slam (the teeth bite, white tips, sparks, the tower drops 1 px, `snapped`:
## the relay click), recoil, frame lines, a white blink, 0.37 s; then the two widgets STAY MESHED,
## pulled together (offsets(): a pair +4 / -4; a 3- or 4-widget block, option C, +4 / -3 / -10
## (/ -17)); a run cascades joint by joint (CASCADE). Chips, bays and pips stay on their pitch; the
## traces and tubes bend (KitSlots.bend); the widget's hit area follows it (bay_at). A swap's drop
## unmeshes (0.13 s, the modules spring back). A fire lights the source's teeth in its colour, then
## the target's white border. reduce_flashing: one cut to the meshed rest, one cut home; a fire lights
## the source's teeth 0.3 s. Names show only in the swap preview and the hover tags.
##
## M71b.2, the install (seconds since the module was slotted; the mechanic is live from 0):
##   0.00 - 0.28  FLY    the chip arcs from the room (fly_from) to its bay, a short trail behind
##   0.28         SEAT   the chip snaps in (pressed 1 px for 2 frames), `seated` is emitted: the
##                       tower shakes 0.12 s, pin sparks fly until 0.46
##   0.30 - 0.56  TRACES the three traces light one after the other, bay to mount
##   0.50 - 0.60  FRAME  the widget's frame draws in
##   0.60 - 0.84  PANELS three panels drop in, left to right, each with a 1 px overshoot
##   0.84 - 0.90  BLINK  its lights blink on once
##   0.86 - 1.12  SWEEP  its gauge sweeps once (KitCard.sweep_state)
##   then         LINK   M78a: a combo it made with a touching chip forms its jumper (after a
##                       swap: the old jumpers popped off at the drop, the new ones meet now)
## The eject is the mirror, 0.35 s: the widget powers down and folds, the chip pops out and
## tumbles off with three sparks; after a swap the install starts when it ends.
## Under reduce_flashing: the chip slides to its bay in 0.2 s and the widget fades in over 0.2 s;
## no shake, no sparks, no blink.

signal seated(index: int, id: String)
signal linked(gap: int)     ## M78a: gap `gap`'s link shows (M83: its snap starts, after a run's cascade delay)
signal unlinked(gap: int)   ## M78a: gap `gap`'s link went (M83: its teeth unmesh; link_pop)
signal snapped(gap: int)    ## M83: gap `gap`'s teeth bite (the slam; reduce_flashing: the cut): link_click
signal reinstalled(index: int, id: String)   ## M78a.1: a swapped module's install starts (its score)

const FLY := 0.28
const SPARKS_END := 0.46
const TRACE_AT := 0.30
const FRAME_AT := 0.50
const PANELS_AT := 0.60
const BLINK_AT := 0.84
const SWEEP_AT := 0.86
const SWEEP_END := 1.12
const IN_TIME := 1.15
const OUT_TIME := 0.35
const PLAIN_FLY := 0.2
const PLAIN_TIME := 0.4
const SHAKE := 0.12
## M83 (v18): a joint's snap, by seconds since its link showed: [t, the rows it has closed (the
## first joint of its block; capped at its seated closure), du (a later joint: the group already
## locked above lurches this far toward the newcomer, then springs home at the slam)].
const SNAP: Array = [[0.0, 0, 0], [0.033, 2, 1], [0.066, 4, 3], [0.1, 4, 3], [0.133, 8, 0], [0.166, 6, 0],
	[0.2, 8, 0], [0.233, 8, 0], [0.266, 8, 0], [0.3, 8, 0]]
const SNAP_PHASE: Array[String] = ["charge", "lurch", "lurch", "lurch", "slam", "recoil", "seat", "seat", "seat", "seat"]
const SLAM_AT := 0.133    ## the teeth bite: white tips, sparks, the tower 1 px down, the relay click
const SNAP_TIME := 0.366  ## then the joint rests meshed
const CASCADE := 0.133    ## a run's joints snap one after the other, from the top
const UNMESH: Array = [[0.0, 8], [0.033, 6], [0.066, 3], [0.1, -2]]   ## [t, closure]: pop, apart, 1 px past home
const UNMESH_TIME := 0.133
const FIRE_RUN := 0.133   ## a run passes a fire on, gap by gap (CardGame.combo_fired)
const FIRE_LIT := 0.1     ## M83: the source's teeth flash in its colour (33 ms white tips, 33 lit, 33 fading)...
const FIRE_BORDER := 0.066 ## ...then the target's border lights (2 frames)
const FIRE_PLAIN := 0.3   ## reduce_flashing: the source's teeth stay lit this long instead
const EVO_FLASH := 0.066  ## an evolution: the conduit flashes (1-2 frames)
const REWARD_FLASH := 0.2  ## M102: a module that pays out: its widget's ring in its colour...
const REWARD_RISE := 0.7   ## ...and its "+n" rising off the widget
## M101 (owner 2026-12-09): the snap in its link's colour. From the slam, sparks burst off the seam's
## ends (SPARK_TIME) and a surge of current runs out of the joint through both widgets (SURGE_TIME,
## one wave per seam of that colour: x2 two, x3 three, SURGE_GAP apart); the frame lines and the
## blink take the colour too. Nothing under reduce_flashing (the cut stays).
const SPARK_TIME := 0.25
const SURGE_TIME := 0.2
const SURGE_GAP := 0.07
const SURGE_SPEED := 240.0  ## px a second: one widget's half span in SURGE_TIME (M101.1: the speed holds over a block)
const SNAP_FX_TIME := 1.1   ## the longest beat (a 4-widget block's far end, x3's last wave), rounded up

var loadout: Loadout
var game_card: GameCard:
	set(v):
		game_card = v
		if game_card != null:
			game_card.slotted.connect(_on_slotted)
			game_card.ejected.connect(_on_ejected)
var height := 300   ## the art frame's height (the game sets it before the tower enters the tree)
## The swap: every bay is a target, `swap_sel` the chosen one (-1: no swap).
var swap_on := false
var swap_sel := -1
## M141: the pad's rack selector's bay (PadCursor; -1: none), drawn with the swap's "hl" corners.
var pad_sel := -1:
	set(v):
		pad_sel = v
		queue_redraw()
## Mobile Port Phase 2: the bay a tap picked in the drawer, or the bay a dragged chip is over (its
## drop target): the same "hl" corners (-1: none; never set on a desktop).
var touch_sel := -1:
	set(v):
		if v != touch_sel:
			touch_sel = v
			queue_redraw()
## M71b.1: the offered module while the player stands by its chip ("" none): the bay it would
## take is lit and its widget shows dimmed there (a full card: every bay could give way).
var preview := "":
	set(v):
		if v != preview:
			preview = v
			queue_redraw()
## M147.2 (owner 2026-12-17): the previewed chip's state (CardModule.PROTOTYPE..OVERCLOCKED): its
## ghost shows the widget it would really install, not always 1.0.
var preview_state := 0:
	set(v):
		if v != preview_state:
			preview_state = v
			queue_redraw()
## Where the next slotted chip flies from (art px; ZERO: from just beside its bay).
var fly_from := Vector2.ZERO
## Mobile Port Phase 1 (MobileLayout): the tower's rest on the art frame, under its shake: ZERO on a
## desktop; on a phone it slides off the left edge in a fight and out as the drawer (scaled).
var base := Vector2.ZERO
var _base: Texture2D
var _tick := -1
var _anims := {}     ## bay -> {t0 (msec), into, plain, from, out: {id, tag} or absent, seated}
var _widgets: Array[ImageTexture] = []
var _shake_until := 0
var time_shift := 0   ## msec added to the install's clock (tests)
var _clock := 0
var _last_msec := -1
const GILD_TIME := 0.4   ## M71c.1: the sweep over a card that just reached the rank cap
const STATE_FLASH := 0.6 ## M74: a module that changed state: its bay and pips blink this long
const RANK_FLASH := 0.45 ## M74: a rank Level-up just gave: its cell blinks this long
const PLUS_TAG_Y := -6    ## M155.1: the +N tag's top over the card's face (its ink foot meets the window's rim)
## `replace_on`: a new weapon asks for a slot (both cards blink in brackets). `hot_opt`: the
## card under the cursor (0 / 1). (M74: a level is no choice any more: no level options here.)
var replace_on := false
var hot_opt := -1
var _state_at := {}      ## M74: bay -> msec its module changed state
var core_lock := false   ## M113.6: a core lies in the stage: the 1.0+ chips show a lock by their pips
var _rank_at := {}       ## M74: slot -> msec its new rank cell starts to blink
var _plus_at := {}       ## M155.1: slot -> msec the armory raised its gun's +N (the tag blinks)
## M74b, the armory's upgrade machine: `hold_bay` is the bay whose chip the mouse took or that
## waits in the machine's socket (its bay shows empty with white corners, its widget dimmed;
## -1 none). `pull_to` (art px, ZERO none): the next eject flies its chip there (the socket)
## instead of tumbling off; `quiet_eject`: the next eject shows nothing (the chip is already
## in the socket).
var hold_bay := -1:
	set(v):
		if v != hold_bay:
			hold_bay = v
			queue_redraw()
var pull_to := Vector2.ZERO
var quiet_eject := false
var _sweep_at := {}      ## slot -> msec a bright band started across the card
var _was_maxed := {}     ## slot -> its card was gold at the last draw
var _gild_at := {}       ## slot -> msec the card turned gold
## M74e: a blink or a sweep is running: the next frame redraws. (It used to be
## `queue_redraw.call_deferred()` from inside _draw: the deferred call ran in the same frame's
## message flush, which drew again and queued again, so the whole frame stalled until the blink
## ended: the 0.4-0.6 s "freeze" at every level, every bullet-mod card taken, every upgrade.)
var _hot := false
## M77 (the Fusion module): the FUSE prompt between the two weapon cards while both qualify
## (`fuse_result`: the gun they fuse into, its small drawing on the prompt), and the fusion's
## beat (FUSE_TIME: the two cards fold into slot 1 in a magenta-white flash; nothing stops).
var fuse_ready := false
var fuse_result := ""
var fuse_cap := "G"
var _fuse_at := -100000
const FUSE_TIME := 0.45
const FUSE_SIZE := Vector2i(26, 20)
## M78a, the drag-swap: `lift` the chip in the mouse's hand ({} none): {bay, at (the chip's
## top-left now, as `seat_at`, tower art px), shown (false: the pointer is out in the room, where
## the armory's or the Shop's chip shows instead)}. `hint` the preview of a drop on the bay under it ({}
## none): {link: [gaps], break: [gaps], lose: [bays]} (CardCombos.preview). `hover_gap` the
## jumper the mouse rests on (its combo's name shows; -1 none).
var lift := {}:
	set(v):
		lift = v
		queue_redraw()
var hint := {}:
	set(v):
		if v != hint:
			hint = v
			queue_redraw()
## M78b: the bay the offered chip would replace (its widget's red dashed edge; -1 none).
var replace_bay := -1:
	set(v):
		if v != replace_bay:
			replace_bay = v
			queue_redraw()
var hover_gap := -1:
	set(v):
		if v != hover_gap:
			hover_gap = v
			queue_redraw()
var _gap_on: Array[bool] = []
var _gap_t0: Array[int] = []
var _snapped: Array[bool] = []   ## M83: gap -> its slam has played (snapped emitted)
var _fires := {}          ## gap -> {t0, down (the source is the upper bay), col (the source's colour name)}
var _evo_at := -100000
var _rewards := {}         ## M102: bay -> {t0 (msec), n (bits, 0: none), col (its module's colour)}
## M83: the swap preview's names ({"gain": {gap: names}, "lose": {gap: names}}, CardCombos.preview_names).
var hint_names := {}:
	set(v):
		if v != hint_names:
			hint_names = v
			queue_redraw()
## M83: name tags sit outside the tower (no enemy alive); in a fight a hover tag sits over it, as before.
var tags_out := true:
	set(v):
		if v != tags_out:
			tags_out = v
			queue_redraw()
static var _edge_memo := {}
static var _base_memo := {}


## True while slot `i`'s card is gold (its weapon is at the rank cap).
func gold_card(i: int) -> bool:
	return bool(card(i).get("maxed", false))


## M77: where the FUSE prompt sits (tower art px): over the two cards' meeting edges.
func fuse_rect() -> Rect2:
	var mid := (KitTower.CARD_X[0] + KitTower.CARD_W + KitTower.CARD_X[1]) / 2.0
	return Rect2(roundf(mid - FUSE_SIZE.x / 2.0), KitTower.CARD_Y + 14, FUSE_SIZE.x, FUSE_SIZE.y)


## M77: the guns just fused: the fold's beat starts (none under reduce_flashing; the stamp only).
func fuse_flash() -> void:
	if not SaveGame.reduce_flashing():
		_fuse_at = Time.get_ticks_msec()
	stamp(0)
	queue_redraw()


func fusing() -> bool:
	return (Time.get_ticks_msec() + time_shift - _fuse_at) / 1000.0 < FUSE_TIME


func card_rect(i: int) -> Rect2:
	return Rect2(KitTower.CARD_X[i], KitTower.CARD_Y, KitTower.CARD_W, KitTower.CARD_H)


## Where bay `i`'s chip sits on the tower (its middle): an ejected chip leaves from there.
func bay_chip_at(i: int) -> Vector2:
	return Vector2(KitTower.W - 22, KitTower.unit_y(i) + 24)


## What a point of the tower chooses now: 0 / 1 a weapon card (a new weapon asks for its
## slot), -1 nothing.
func opt_at(p: Vector2) -> int:
	for i in card_count():
		if card_rect(i).has_point(p) and replace_on:
			return i
	return -1


## M74: bay `i`'s module just changed state (an upgrade): the bay's corners and its pips blink
## (STATE_FLASH seconds; the tower shakes once). Under reduce_flashing only the pips change.
func state_flash(i: int) -> void:
	_state_at[i] = Time.get_ticks_msec()
	if not SaveGame.reduce_flashing():
		_shake_until = _now() + int(SHAKE * 1000.0)
	queue_redraw()


## True while bay `i` shows that its module changed state.
func state_flashing(i: int) -> bool:
	return (Time.get_ticks_msec() + time_shift - int(_state_at.get(i, -100000))) / 1000.0 < STATE_FLASH


## M74: weapon card `i` just gained a rank from Level-up: its newest rank cell blinks, starting
## `delay_ms` from now (when the pop lands). Nothing blinks under reduce_flashing.
func rank_flash(i: int, delay_ms := 0) -> void:
	_rank_at[i] = Time.get_ticks_msec() + delay_ms
	queue_redraw()


## M155.1: the armory just raised the +N of card `i`'s gun: its tag blinks (not under reduce_flashing).
func plus_flash(i: int) -> void:
	_plus_at[i] = Time.get_ticks_msec()
	queue_redraw()


## True while card `i`'s +N tag blinks.
func plus_flashing(i: int) -> bool:
	var since := (Time.get_ticks_msec() + time_shift - int(_plus_at.get(i, -100000))) / 1000.0
	return since >= 0.0 and since < RANK_FLASH * 2.0 and not SaveGame.reduce_flashing()


## True while card `i`'s newest rank cell blinks.
func rank_flashing(i: int) -> bool:
	var since := (Time.get_ticks_msec() + time_shift - int(_rank_at.get(i, -100000))) / 1000.0
	return since >= 0.0 and since < RANK_FLASH and not SaveGame.reduce_flashing()


## A weapon card just changed (a rank, a new weapon): the seat's snap and a band across it.
func stamp(i: int) -> void:
	_sweep_at[i] = Time.get_ticks_msec()
	if not SaveGame.reduce_flashing():
		_shake_until = _now() + int(SHAKE * 1000.0)


## True while a band sweeps slot `i`'s card.
func sweeping(i: int) -> bool:
	return (Time.get_ticks_msec() - int(_sweep_at.get(i, -100000))) / 1000.0 < GILD_TIME


## True while the gilding sweep runs over slot `i`.
func gilding(i: int) -> bool:
	return gold_card(i) and (Time.get_ticks_msec() - int(_gild_at.get(i, -100000))) / 1000.0 < GILD_TIME


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_units(game_card.size() if game_card != null else KitTower.UNITS)


## M126: the tower holds `n` bays (EXPANSION BAY: 5); its board is drawn again for them.
func set_units(n: int) -> void:
	KitTower.layout(n, height)
	var h := height
	_base = KitArt.tex_of(_base_key(h), func() -> KitBuf: return KitTower.base(h))
	queue_redraw()


static func _base_key(h: int) -> String:
	return "tower|base|%d|%d|%d" % [h, KitTower.units, KitTower.pitch]


## The parts a test can ask for: the weapon card slots and the four bays (M126: or five).
func card_count() -> int:
	return KitTower.CARD_X.size()


func bay_count() -> int:
	return KitTower.units


## What a card slot shows: {id, active, rank, rounds, max_rounds} or {} when the slot is empty.
## M74: `mods` (the gun's bullet mods: [[id, gold]], oldest first), `endless` (Infinite ammo).
func card(i: int) -> Dictionary:
	if loadout == null or i < 0 or i >= loadout.slots.size():
		return {}
	var w := loadout.slots[i]
	var cap := loadout.rank_cap if loadout.rank_cap > 0 else Loadout.MAX_RANK
	var mods: Array = []
	for m in w.card_mods:
		mods.append([String(m["id"]), bool(m["gold"])])
	# M74f: a rank a gun already has always shows. Owner: no cells at all unless Level-up is
	# slotted or the gun was ranked up. M75 (owner): only the state's cells (3 / 5 / 6), no
	# padlocked extras; a gun ranked past them shows its own ranks.
	var leveling := game_card != null and game_card.module("level_up") != null
	var open := cap if leveling else 1
	var pips := maxi(cap if leveling else w.rank, w.rank) if leveling or w.rank > 1 else 0
	var beast := game_card.module("transform") if game_card != null else null
	var locked := beast != null and bool(beast.call(&"in_form"))   # M109: the beast form: the guns wait, their cards dim under a lock
	return {"id": String(w.def.id), "active": i == loadout.active and not locked, "locked": locked, "rank": w.rank, "pips": pips,
		"open": maxi(open, w.rank), "maxed": w.rank >= cap, "six": CardRankSix.has(w),
		"rounds": w.mag_left if w.has_magazine() else 0, "max_rounds": w.magazine(), "mods": mods, "endless": w.card_endless,
		"look": CardGuns.look_of(w), "rarity": CardGuns.tier(String(w.def.id)), "evo": CardGuns.evolved(w),   # M77
		"blade": _blade_step(w),   # M108: the Katana's blade: its edge's cells lit (-1: a gun)
		"inside": CardGuns.inside(w),   # M117.6: the guns a fused gun holds (its card shows them)
		"plus": w.card_plus}   # M155.1: the armory's +N (a gold tag on the card)


## M108 / M108.3: how far the Katana's edge has recovered (0..8 cells; 8: a slash is ready) when `w`
## is its blade; -1 for a gun.
func _blade_step(w: Weapon) -> int:
	if not CardGuns.is_blade(w):
		return -1
	var at := game_card.find("katana") if game_card != null else -1
	return floori(float(game_card.at(at).call(&"edge")) * 8.0) if at >= 0 else 8


## The module id whose widget bay `i` shows now ("" none).
func widget_of(i: int) -> String:
	var m := game_card.at(i) if game_card != null else null
	return m.id if m != null else ""


## The install's phase in bay `i` now: "" (none), "out", "fly", "seat", "build", "sweep".
func phase_of(i: int) -> String:
	return phase_at(_since(i), bool(_anims.get(i, {}).get("plain", false))) if _anims.has(i) else ""


## The install's phase `since` seconds after the module was slotted.
static func phase_at(since: float, plain := false) -> String:
	if since < 0.0:
		return "out"
	if plain:
		return "fly" if since < PLAIN_FLY else ("build" if since < PLAIN_TIME else "")
	if since < FLY:
		return "fly"
	if since < FRAME_AT:
		return "seat"
	if since < SWEEP_AT:
		return "build"
	return "sweep" if since < IN_TIME else ""


## The bay under a point of the tower (art px), -1 none.
func bay_at(p: Vector2) -> int:
	if p.x < 0 or p.x >= KitTower.W:
		return -1
	# M83: over the widget column a moved widget is hit where it is drawn (the bays never move).
	if p.x < KitTower.UX + KitTower.WW + 1 and game_card != null:
		var pos := offsets()
		for i in KitTower.units:
			var y0 := KitTower.unit_y(i) + pos[i]
			if pos[i] != 0 and game_card.at(i) != null and p.y >= y0 - 2 and p.y < y0 + KitTower.WH + 2:
				return i
	for i in KitTower.units:
		if p.y >= KitTower.unit_y(i) - 2 and p.y < KitTower.unit_y(i) + 50:
			return i
	return -1


func _on_slotted(index: int, _id: String) -> void:
	var a: Dictionary = _anims.get(index, {})
	var bay := KitTower.bay_rect(index)
	var from := fly_from if fly_from != Vector2.ZERO else Vector2(bay.position) + Vector2(70, 24)
	var fresh := {"t0": _now(), "into": true, "plain": SaveGame.reduce_flashing(), "from": from, "seated": false}
	if a.has("out") and _elapsed(a) < OUT_TIME:
		fresh["out"] = a["out"]
		fresh["t0"] = a["t0"]
	_anims[index] = fresh


func _on_ejected(index: int, id: String) -> void:
	if quiet_eject:
		quiet_eject = false
		pull_to = Vector2.ZERO
		_anims.erase(index)
		queue_redraw()
		return
	_anims[index] = {"out": {"id": id, "tag": CardModules.tag_of(id), "state": game_card.out_state if game_card != null else 0},
		"t0": _now(), "into": false, "plain": SaveGame.reduce_flashing(), "seated": true}
	if pull_to != Vector2.ZERO:
		_anims[index]["to"] = pull_to
		pull_to = Vector2.ZERO


## The install's clock, msec: real time, but a slow frame counts 50 ms at most (the first
## install builds its textures: the flight must not be skipped), and a test moves it on with
## time_shift.
func _now() -> int:
	return _clock + time_shift


func clock() -> int:
	return _clock


func _elapsed(a: Dictionary) -> float:
	return (_now() - int(a["t0"])) / 1000.0


## Seconds since bay `i`'s module began its install (negative while the eject before it runs).
func _since(i: int) -> float:
	var a: Dictionary = _anims.get(i, {})
	if a.is_empty() or not bool(a.get("into", false)):
		return IN_TIME
	return _elapsed(a) - (OUT_TIME if a.has("out") else 0.0)


func _process(_delta: float) -> void:
	var real := Time.get_ticks_msec()
	if _last_msec >= 0:
		_clock += mini(real - _last_msec, 50)
	_last_msec = real
	for i: int in _anims.keys():
		var a: Dictionary = _anims[i]
		if bool(a.get("into", false)) and not bool(a["seated"]) and _since(i) >= (PLAIN_FLY if bool(a["plain"]) else FLY):
			a["seated"] = true
			var m := game_card.at(i) if game_card != null else null
			if m != null:
				if not bool(a["plain"]):
					_shake_until = _now() + int(SHAKE * 1000.0)
				seated.emit(i, m.id)
	_update_links()
	# M83: the slam (reduce_flashing: the cut) plays the relay click and tells the mascot.
	var plain := SaveGame.reduce_flashing()
	var slam := false
	for g in mini(_gap_on.size(), gap_count()):
		if not _gap_on[g] or not _settled(g):
			continue
		var since := _gap_since(g)
		if not _snapped[g] and since >= (0.0 if plain else SLAM_AT):
			_snapped[g] = true
			if not plain and snap_level(g) >= 2:
				_shake_until = _now() + int(SHAKE * 1000.0 * (snap_level(g) - 1))   # M101: x2 / x3 hit harder
			snapped.emit(g)
		slam = slam or (not plain and since >= SLAM_AT and since < SNAP[5][0])
	if not lift.is_empty() or not _fires.is_empty() or _gap_busy() or not _rewards.is_empty():
		_hot = true
	var shaking := _now() < _shake_until
	position = base + (Vector2([1, -1, 0, 1][int(_now() / 30.0) % 4], [0, 1, -1, 0][int(_now() / 30.0) % 4]) if shaking else Vector2.ZERO)
	if slam and not shaking:
		position = base + Vector2(0, 1)   # M83: the slam drops the tower 1 px for one frame
	var t := int(_now() / (33.0 if not _anims.is_empty() else 66.0))
	if t != _tick or _hot:
		_tick = t
		_hot = false
		queue_redraw()


func _draw() -> void:
	draw_texture(_base, Vector2.ZERO)
	var t := RunState.real_time()
	for q: Array in KitTower.lights(t):
		draw_rect(Rect2(q[0], q[1], q[2], q[3]), q[4])
	_draw_weapons(t)
	_draw_fuse(t)
	if game_card == null:
		return
	var held := int(lift.get("bay", -1))
	var pos := offsets()
	_draw_clear(pos)
	for i in mini(game_card.size(), KitTower.units):
		if bool(unit_view(i)["dim"]):
			_draw_unplugged(i, pos[i])
		else:
			_draw_unit(i, t, pos[i])
	_draw_teeth(pos)
	_draw_snaps(pos)
	_draw_conduit(t, pos)   # M99.1: over the teeth and the snap's frame
	_draw_hint(pos)
	_draw_fires(pos)
	_draw_rewards(pos)
	# Above everything: the chips in the air, then the chip in the mouse's hand.
	for i: int in _anims.keys():
		_draw_flight(i)
	if held >= 0 and game_card.at(held) != null and unit_view(held)["chip"] != Vector2.INF:
		_draw_lifted(held, unit_view(held)["chip"])
	_draw_preview_tags(pos)


## M75 (owner, from the M74f captures): bullet-mod tile `j`'s place on a weapon card's face: the
## window's bottom-right corner, right to left (in the top-right corner it covered the barrel).
## M117.6: a fused gun keeps every parent's mods (up to all six): past four of them (`count`) the
## tiles close up, overlapping, so the row stays on the card.
static func mod_tile_at(j: int, count := 1) -> Vector2:
	var step := 10 if count <= 4 else floori((KitTower.CARD_W - 12 - 3) / float(count - 1))
	return Vector2(KitTower.CARD_W - 12 - j * step, KitTower.CARD_H - 29)


## M77: the FUSE prompt (the result's drawing on a magenta plate, the key cap), and the fold.
func _draw_fuse(t: float) -> void:
	if fusing():
		var u := (Time.get_ticks_msec() + time_shift - _fuse_at) / 1000.0 / FUSE_TIME
		var r1 := card_rect(1)
		# Card 2's ghost slides into card 1, a flash spreads from where they meet.
		var gx := lerpf(r1.position.x, KitTower.CARD_X[0], u)
		draw_rect(Rect2(gx, r1.position.y, r1.size.x, r1.size.y), KitArt.alpha(KitArt.c("magenta", 3), 0.55 * (1.0 - u)))
		var w := lerpf(4.0, KitTower.CARD_X[1] + KitTower.CARD_W - KitTower.CARD_X[0], minf(1.0, u * 2.0))
		var mid := (KitTower.CARD_X[0] + KitTower.CARD_W + KitTower.CARD_X[1]) / 2.0
		draw_rect(Rect2(mid - w / 2.0, KitTower.CARD_Y, w, KitTower.CARD_H), Color(1, 1, 1, 0.6 * (1.0 - u)))
		_hot = true
	if not fuse_ready or fusing():
		return
	var lit := int(t * 3.0) % 2 == 0 and not SaveGame.reduce_flashing()
	var res := fuse_result
	var cap := fuse_cap
	var tex := KitArt.tex_of("fuse_prompt|%s|%s|%d" % [res, cap, int(lit)], func() -> KitBuf: return KitForge.fuse_prompt(res, cap, lit))
	draw_texture(tex, fuse_rect().position)


func _draw_weapons(t: float) -> void:
	# The held card first, the card in hand on top (its ring overlaps its neighbour).
	for pass_active: bool in [false, true]:
		for i in card_count():
			var c := card(i)
			if c.is_empty():
				_was_maxed.erase(i)
				if not pass_active:
					# M71c.1: an honest empty slot (the raw start holds the pistol only).
					var n := i + 1
					draw_texture(KitArt.tex_of("card|empty|%d" % n, func() -> KitBuf: return KitTower.empty_card(n)),
							Vector2(KitTower.CARD_X[i] - KitTower.CARD_PAD.x, KitTower.CARD_Y - KitTower.CARD_PAD.y))
				continue
			if bool(c["active"]) != pass_active:
				continue
			var id: String = c["id"]
			var active: bool = c["active"]
			var rounds: int = c["rounds"]
			var max_rounds: int = c["max_rounds"]
			var bob := active and (int(t * 2.0) % 2) == 1
			var pips: int = c["pips"]
			var maxed: bool = c["maxed"]
			var open: int = c["open"]
			var six: bool = c["six"]
			if bool(c.get("endless", false)):
				rounds = 0   # M74f: the infinity mark alone in the tray, no rounds under it
				max_rounds = 0
			# M77: the card shows the gun's look ("@evo": evolved) and its rarity; a legendary's prism
			# shine crosses it now and then (still under reduce_flashing).
			var look := String(c.get("look", id))
			var rarity := int(c.get("rarity", 0))
			var prism := -1
			if rarity >= 3:
				var st := int(t * 10.0) % (KitTower.SHINE * 3)
				prism = st if st < KitTower.SHINE and not SaveGame.reduce_flashing() else -1
			var tex := KitArt.tex_of("card|%s|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d" % [look, int(active), i, int(c["rank"]), int(bob), rounds, max_rounds, pips, int(maxed), open, int(six), rarity, prism], func() -> KitBuf:
				return KitTower.weapon_card(look, active, i + 1, int(c["rank"]), rounds, max_rounds, bob, pips, maxed, true, open, six, rarity, prism))
			var at := Vector2(KitTower.CARD_X[i] - KitTower.CARD_PAD.x, KitTower.CARD_Y - KitTower.CARD_PAD.y)
			draw_texture(tex, at)
			var face := at + Vector2(KitTower.CARD_PAD.x, KitTower.CARD_PAD.y + (0 if active else 2))
			if look.ends_with(KitGuns.EVO):
				# M77d review: an evolved gun's card wears a lime corner fold on its window's top-right
				# corner, held or holstered (the dimmed drawing alone read as the plain gun).
				var pip := KitArt.tex_of("evo_pip", func() -> KitBuf: return KitForge.evo_pip())
				draw_texture(pip, face + Vector2(KitTower.CARD_W - pip.get_width() - 2, 2))
			# M74: the gun's bullet mods, small tiles in the window's top-right corner.
			var mods: Array = c.get("mods", [])
			for j in mods.size():
				var mid := String(mods[j][0])
				var mgold := bool(mods[j][1])
				draw_texture(KitArt.tex_of("modtile|%s|%d" % [mid, int(mgold)], func() -> KitBuf: return KitCard.mod_tile(mid, mgold)),
						face + mod_tile_at(j, mods.size()))
			# M117.6 (owner: "I wasn't sure all weapons were inside"): a fused gun's card wears a tab on
			# its top edge with a tiny drawing of every gun inside it, held or holstered.
			var inside: Array = c.get("inside", [])
			if not inside.is_empty():
				var tab := KitArt.tex_of("inside_tab|" + "+".join(inside), func() -> KitBuf: return KitForge.inside_tab(inside))
				draw_texture(tab, face + Vector2(roundf((KitTower.CARD_W - tab.get_width()) / 2.0) + 2, -4))
			# M155.1 (owner): the armory's +N, a gold tag on the card's top edge, right-aligned: the
			# slot key's mirror, above the window (off the gun's drawing and an evolved gun's fold;
			# over a fused gun's tab). It blinks white a moment after a buy.
			var plus := int(c.get("plus", 0))
			if plus > 0:
				var lit := plus_flashing(i) and int(Time.get_ticks_msec() / 90.0) % 2 == 0
				var tag := KitArt.tex_of("plus_tag|%d|%d" % [plus, int(lit)], func() -> KitBuf: return KitTower.plus_tag(plus, lit))
				draw_texture(tag, face + Vector2(KitTower.CARD_W - tag.get_width(), PLUS_TAG_Y), Color.WHITE if active else Color(1, 1, 1, 0.75))
			if plus_flashing(i):
				_hot = true
			# M90: Quick-draw charges nothing any more (a switch boosts at once): the M75 ring on the
			# holstered gun's card is gone.
			if bool(c.get("locked", false)):
				var lt := KitArt.tex_of("beast_lock", func() -> KitBuf: return KitMods4.lock())
				draw_rect(Rect2(face + Vector2(1, 1), Vector2(KitTower.CARD_W - 2, KitTower.CARD_H - 4)), KitArt.alpha(KitArt.ink(), 0.45))
				draw_texture(lt, face + Vector2((KitTower.CARD_W - lt.get_width()) / 2, 12))
			var blade_step := int(c.get("blade", -1))
			if blade_step >= 0:
				# M108: the blade has no rounds: its tray shows the edge recovering.
				draw_texture(KitArt.tex_of("blade_tray|%d" % blade_step, func() -> KitBuf: return KitMods3.blade_tray(blade_step)), face + Vector2(4, KitTower.CARD_H - 12),
						Color.WHITE if active else Color(1, 1, 1, 0.7))
			elif bool(c.get("endless", false)):
				# M74 (Infinite ammo): the tray shows the infinity mark, not a count.
				draw_texture(KitArt.tex_of("endless_tray", func() -> KitBuf: return KitCard.endless_tray()), face + Vector2(4, KitTower.CARD_H - 12),
						Color.WHITE if active else Color(1, 1, 1, 0.7))
			if rank_flashing(i) and pips > 0 and int(c["rank"]) > 0 and int(Time.get_ticks_msec() / 60.0) % 2 == 0:
				# M74: the rank cell Level-up just gave blinks (M74f: the card's own cell width).
				var pw := KitTower.pip_w(pips)
				draw_rect(Rect2(face + Vector2(5 + (int(c["rank"]) - 1) * pw, KitTower.CARD_H - 26 + 8), Vector2(pw - 3, 3)), Color.WHITE)
			if rank_flashing(i):
				_hot = true
			if replace_on:
				_draw_ask(i, face, t)
			# The gilding: the moment a card turns gold a bright band sweeps across it once.
			if maxed and not bool(_was_maxed.get(i, false)):
				_gild_at[i] = Time.get_ticks_msec()
				_sweep_at[i] = _gild_at[i]
			_was_maxed[i] = maxed
			var since := (Time.get_ticks_msec() - int(_sweep_at.get(i, -100000))) / 1000.0
			if since < GILD_TIME and not SaveGame.reduce_flashing():
				var bx := roundf(lerpf(-6.0, KitTower.CARD_W + 2.0, since / GILD_TIME))
				for j in KitTower.CARD_H:
					var px := KitTower.CARD_PAD.x + bx + (KitTower.CARD_H - j) / 4
					if px >= KitTower.CARD_PAD.x and px + 3 <= KitTower.CARD_PAD.x + KitTower.CARD_W:
						draw_rect(Rect2(at + Vector2(px, KitTower.CARD_PAD.y + j + (0 if active else 2)), Vector2(3, 1)), Color(1, 1, 1, 0.7))
				_hot = true


## A card that is an answer (a new weapon's slot): its key lit, a bright frame under the
## cursor, brackets blinking.
func _draw_ask(i: int, at: Vector2, t: float) -> void:
	var w := KitTower.CARD_W
	var h := KitTower.CARD_H
	var on := int(t * 5.0) % 2 == 0 or SaveGame.reduce_flashing()
	if hot_opt == i:
		for q: Rect2 in [Rect2(-1, -1, w + 2, 1), Rect2(-1, h, w + 2, 1), Rect2(-1, 0, 1, h), Rect2(w, 0, 1, h)]:
			draw_rect(Rect2(at + q.position, q.size), Color.WHITE)
	if on:
		for q: Rect2 in [Rect2(-2, -2, 6, 2), Rect2(-2, -2, 2, 6), Rect2(w - 4, -2, 6, 2), Rect2(w, -2, 2, 6),
				Rect2(-2, h, 6, 2), Rect2(-2, h - 4, 2, 6), Rect2(w - 4, h, 6, 2), Rect2(w, h - 4, 2, 6)]:
			draw_rect(Rect2(at + q.position, q.size), KitArt.c("gold", 4))
	var n := i + 1
	draw_texture(KitArt.tex_of("askkey|%d" % n, func() -> KitBuf: return KitCard.key_buf(str(n), true)), at + Vector2(-2, -3))


## Bay `i`'s edge `e` (0 top, 1 bottom) is live. M94.3: the module on that side is exactly the
## partner this edge asks for (its teeth's colour).
func pin_lit(i: int, e: int) -> bool:
	var m := game_card.at(i) if game_card != null and i >= 0 and i < game_card.size() else null
	var j := i - 1 if e == 0 else i + 1
	var other := game_card.at(j) if m != null and j >= 0 and j < game_card.size() else null
	if other == null:
		return false
	# M95: the two facing rows of teeth are one colour.
	return CardCombos.snaps_down(other.id, m.id) if e == 0 else CardCombos.snaps_down(m.id, other.id)


## A bay's frame, cached (a texture made inside _draw would be freed before it is drawn).
## M74b: `heat` the overclocked chip's heat line step (-1 none).
static func _bay_tex(id: String, tag: String, n: int, lift: int, mark: String, blink: bool, state := 0, heat := -1) -> Texture2D:
	return KitArt.tex_of("bay|%s|%d|%d|%s|%d|%d|%d" % [id, n, lift, mark, int(blink), state, heat], func() -> KitBuf:
		return KitCard.bay_with_chip(id, tag, n, lift, mark, blink, state, heat))


## M74b: the heat line of an overclocked chip in bay `i` now (-1: none, or reduce_flashing).
static func heat_of(state: int, salt: int) -> int:
	if state < CardModule.OVERCLOCKED or SaveGame.reduce_flashing():
		return -1
	return KitCard.heat_phase(Time.get_ticks_msec(), salt * 5)


## M74c: what runs from bay `n`'s widget to its bay for a module in `state`: a prototype's three
## jumper wires (still), an overclocked module's cooling tubes (12 frames at 8 fps: the coolant
## flows, the impeller turns, the temp LED blinks; under reduce_flashing frame 0, still).
static func wires_tex(id: String, state: int, n: int) -> Texture2D:
	if state <= CardModule.PROTOTYPE:
		var odd := n % 2
		return KitArt.tex_of("jumpers|%d" % odd, func() -> KitBuf: return KitStates.jumpers(odd))
	var f := 0 if SaveGame.reduce_flashing() else posmod(floori(Time.get_ticks_msec() / 125.0) + n * 3, 12)
	return KitArt.tex_of("tubes|%s|%d" % [id, f], func() -> KitBuf: return KitStates.tubes(id, f))


static func _chip_tex(id: String, turn: int, state := 0) -> Texture2D:
	return KitArt.tex_of("chipfly|%s|%d|%d" % [id, turn, state], func() -> KitBuf:
		var b := KitCard.chip(id, CardModules.tag_of(id), state)
		for i in posmod(turn, 4):
			b = b.rot90()
		return b.outlined(KitArt.ink()))


## Where the flying chip is `u` (0..1) of the way from `from` to its bay: an arc.
static func fly_pos(from: Vector2, to: Vector2, u: float) -> Vector2:
	var e := 1.0 - (1.0 - u) * (1.0 - u)   # fast out of the room, easing into the bay
	return from.lerp(to, e) - Vector2(0, sin(u * PI) * 26.0)


func _draw_flight(i: int) -> void:
	var a: Dictionary = _anims[i]
	var bay := KitTower.bay_rect(i)
	var seat := Vector2(bay.position) + Vector2(3, 2)
	if a.has("to") and _elapsed(a) < OUT_TIME:
		# M74b: the upgrade machine pulls the chip out of its bay into its socket, over an arc.
		var pulled: Dictionary = a["out"]
		var up := _elapsed(a) / OUT_TIME
		var plain_p := bool(a["plain"])
		var to: Vector2 = a["to"]
		var p := seat.lerp(to, up) if plain_p else fly_pos(seat, to, up)
		if not plain_p:
			var pc: Color = KitCard.tag_ramp(String(pulled["tag"]))[3]
			for s in range(1, 4):
				var back := fly_pos(seat, to, maxf(0.0, up - s * 0.07)) + Vector2(10, 12)
				draw_rect(Rect2(back.round(), Vector2(2, 2)), Color.WHITE if s == 1 else pc)
		draw_texture(_chip_tex(String(pulled["id"]), 0, int(pulled.get("state", 0))), (p - Vector2(1, 1)).round())
		return
	if a.has("out") and _elapsed(a) < OUT_TIME:
		# The old chip pops out and tumbles off.
		var old: Dictionary = a["out"]
		var u := _elapsed(a) / OUT_TIME
		if u < 0.23:
			return   # still lifting in its bay
		var v := (u - 0.23) / 0.77
		var plain := bool(a["plain"])
		var at := seat + Vector2(-8, -8) + Vector2(-30.0 * v, -18.0 * sin(v * PI * 0.6) + 46.0 * v * v)
		var tex := _chip_tex(String(old["id"]), 0 if plain else int(v * 5.0), int(old.get("state", 0)))
		draw_texture(tex, at.round(), Color(1, 1, 1, 1.0 - v) if plain else Color.WHITE)
		if not plain:
			var gd: Color = KitCard.tag_ramp(String(old["tag"]))[4]
			for s in 3:
				var d := Vector2([-9, 4, 11][s], [-12, -15, -8][s]) * v + Vector2(0, 14.0 * v * v)
				draw_rect(Rect2((seat + Vector2(11, 0) + d).round(), Vector2(1, 1) if v > 0.6 else Vector2(2, 2)), Color.WHITE if s == 1 else gd)
		return
	if not bool(a.get("into", false)):
		return
	var m := game_card.at(i)
	var since := _since(i)
	var plain_in := bool(a["plain"])
	var fly := PLAIN_FLY if plain_in else FLY
	if m == null or since < 0.0 or since >= fly:
		return
	var from: Vector2 = a["from"]
	var u2 := since / fly
	var at2 := from.lerp(seat, u2) if plain_in else fly_pos(from, seat, u2)
	if not plain_in:
		var col: Color = KitCard.tag_ramp(m.tag)[3]
		for s in range(1, 5):
			var back := fly_pos(from, seat, maxf(0.0, u2 - s * 0.07)) + Vector2(10, 12)
			draw_rect(Rect2(back.round(), Vector2(3, 3) if s < 3 else Vector2(2, 2)), Color.WHITE if s == 1 else col)
	draw_texture(_chip_tex(m.id, 0, m.state), (at2 - Vector2(1, 1)).round())


## `dy`: M83, the widget's offset (a meshed combo pulls it toward its partner; chip and bay stay).
func _draw_unit(i: int, t: float, dy := 0) -> void:
	var m := game_card.at(i)
	var a: Dictionary = _anims.get(i, {})
	var mount := KitTower.mount_rect(i)
	var bay := KitTower.bay_rect(i)
	var bay_at_px := Vector2(bay.position - KitCard.BAY_PAD)
	var mark := ""
	if swap_on:
		mark = "hl" if i == swap_sel else "swap"
	elif i == pad_sel or i == touch_sel:
		mark = "hl"
	var blink := int(t * 3.0) % 2 == 1
	if mark == "" and preview != "" and game_card.full():
		mark = "swap"
	# Leaving: the old widget powers down and folds; its chip lifts, then _draw_flight throws it.
	if a.has("out") and _elapsed(a) < OUT_TIME:
		var old: Dictionary = a["out"]
		var u := _elapsed(a) / OUT_TIME
		var old_id: String = old["id"]
		var old_st := int(old.get("state", 0))
		var off := KitArt.tex_of("off|%s|%d" % [old_id, old_st], func() -> KitBuf: return KitCard.widget_off(old_id, {}, false, old_st))
		var keep := 1.0 if u < 0.35 else clampf(1.0 - (u - 0.35) / 0.5, 0.0, 1.0)
		var rows := roundi(KitCard.WH * keep)
		if rows > 0:
			var top := (KitCard.WH - rows) / 2
			draw_texture_rect_region(off, Rect2(mount.position.x, mount.position.y + top, KitCard.WW, rows), Rect2(0, top, KitCard.WW, rows),
					Color(1, 1, 1, 1.0 - u) if bool(a["plain"]) else Color.WHITE)
			if not bool(a["plain"]) and rows < KitCard.WH:
				draw_rect(Rect2(mount.position.x, mount.position.y + top, KitCard.WW, 1), KitCard.tag_ramp(String(old["tag"]))[3])
		if a.has("to"):
			draw_texture(_bay_tex("", "", i, 0, "hl", false), bay_at_px)
		elif u < 0.23:
			draw_texture(_bay_tex(old_id, String(old["tag"]), i, roundi(u / 0.23 * 8.0), "", false, int(old.get("state", 0))), bay_at_px)
		return
	if m == null:
		_anims.erase(i)
		if preview != "" and not swap_on and i == game_card.free_slot():
			var pid := preview
			var pst := preview_state
			draw_texture(KitArt.tex_of("ghost|%s|%d" % [pid, pst], func() -> KitBuf: return KitCard.widget_off(pid, {}, false, pst)), Vector2(mount.position))
			draw_texture(_bay_tex(pid, CardModules.tag_of(pid), i, 4 if blink else 5, "hl", blink, pst), bay_at_px)
			return
		if mark != "":
			draw_texture(_bay_tex("", "", i, 0, mark, blink), bay_at_px)
		return
	if i == hold_bay:
		# M74b: its chip is in the mouse's hand or the machine's socket: an empty bay with white
		# corners, the widget dimmed, no pips.
		var held_id := m.id
		var held_st := m.state
		draw_texture(KitArt.tex_of("off|%s|%d" % [held_id, held_st], func() -> KitBuf: return KitCard.widget_off(held_id, {}, false, held_st)),
				Vector2(mount.position) + Vector2(0, dy))
		draw_texture(_bay_tex("", "", i, 0, "hl", false), bay_at_px)
		return
	var since := _since(i)
	var plain := bool(a.get("plain", false))
	if since >= (PLAIN_TIME if plain else IN_TIME):
		_anims.erase(i)
		since = IN_TIME
		plain = false
	var ramp := KitCard.tag_ramp(m.tag)
	var col: Color = ramp[3]
	var wy := KitTower.unit_y(i)
	var fly := PLAIN_FLY if plain else FLY
	if since < fly:
		return   # the chip is in the air
	# The chip in its bay: pressed 1 px as it snaps in.
	var snap := 1 if not plain and since < FLY + 0.07 else 0
	# M74: its state changed: the bay's corners blink white for a moment.
	var changed := state_flashing(i) and not SaveGame.reduce_flashing()
	if changed and mark == "":
		mark = "hl" if int(Time.get_ticks_msec() / 80.0) % 2 == 0 else ""
	# M74c: a prototype's jumper wires or an overclocked module's cooling tubes take the traces'
	# place (from the traces' moment of the install), under the bay and its marks; "1.0" keeps
	# the lit traces.
	var wires := m.state != CardModule.ONE
	if wires and (plain or since >= TRACE_AT):
		draw_texture(wires_tex(m.id, m.state, i), Vector2(KitStates.WIRES_AT + Vector2i(0, wy)))
	draw_texture(_bay_tex(m.id, m.tag, i, 0, mark, blink, m.state, heat_of(m.state, i)), bay_at_px + Vector2(0, snap))
	# M74: the state, as pips under the bay (1 orange, 2 mint, 3 gold).
	var st := m.state
	var pips_lit := changed and int(Time.get_ticks_msec() / 80.0) % 2 == 1
	var pips_tex := KitArt.tex_of("statepips|%d|%d" % [st, int(pips_lit)], func() -> KitBuf: return KitCard.state_pips(st, pips_lit))
	draw_texture(pips_tex, Vector2(bay.position.x + 7, bay.end.y + 2))   # M82: under the bay's middle (7 | 13 | 8)
	if core_lock and m.base_state >= CardModule.ONE:
		# M113.6: a free core cannot raise it: a small lock right of its pips.
		var lock := KitArt.tex_of("core_lock", func() -> KitBuf: return KitMods.lock_pip())
		draw_texture(lock, Vector2(bay.position.x + 7 + pips_tex.get_width() + 1, bay.end.y + 1))
	if state_flashing(i):
		_hot = true
	if not plain and since < SPARKS_END:
		var u := (since - FLY) / (SPARKS_END - FLY)
		for s in 6:
			var dir := Vector2([-7, -4, -1, 2, 5, 8][s], [-9, -13, -11, -14, -10, -8][s])
			var p := Vector2(bay.position) + Vector2(4 + s * 4, 26) + dir * u + Vector2(0, 16.0 * u * u)
			draw_rect(Rect2(p.round(), Vector2(2, 2) if u < 0.5 else Vector2(1, 1)), Color.WHITE if s % 2 == 0 else ramp[4])
	# Its three traces, lighting one after the other from the bay to the mount. M82 (v17): in the
	# tube colour (KitStates.hue), so the 1.0 -> overclocked step keeps the hue.
	var trace_c: Color = KitStates.hue_ramp(m.id, m.tag)[3]
	var ex := mount.position.x + KitCard.WW - 1
	for k in (0 if wires else 3):
		var tx := bay.position.x + 6 + k * 7
		var ty := wy + 12 - k * 4
		var up := wy + 16 - ty
		var length := up + (tx - ex)
		var lit := 1.0 if plain else clampf((since - TRACE_AT - k * 0.07) / 0.12, 0.0, 1.0)
		var n := roundi(length * lit)
		if n <= 0:
			continue
		var n_up := mini(n, up)
		draw_rect(Rect2(tx, wy + 16 - n_up, 1, n_up), trace_c)
		if n > up:
			draw_rect(Rect2(tx - (n - up), ty, n - up, 1), trace_c)
		if lit < 1.0:
			var head := Vector2(tx, wy + 16 - n_up) if n <= up else Vector2(tx - (n - up), ty)
			draw_rect(Rect2(head - Vector2(1, 1), Vector2(3, 3)), Color.WHITE)
		else:
			var ph := (int(t * 14.0) + k * 9) % (length + 10)
			if ph < up:
				draw_rect(Rect2(tx, wy + 15 - ph, 1, 2), Color.WHITE)
			elif ph < length:
				draw_rect(Rect2(tx - (ph - up) - 1, ty, 2, 1), Color.WHITE)
	# M83: a moved widget's traces / tubes bend toward it (the chip and its bay stay).
	if dy != 0:
		var bt := _bend_tex(i, m, dy)
		if bt != null:
			draw_texture(bt, Vector2(KitSlots.BEND_X0, wy - KitSlots.BEND_TOP))
	# The widget.
	var lose := swap_on and i == swap_sel
	var state := m.widget_state()
	if not plain and since >= SWEEP_AT and since < SWEEP_END:
		state = KitCard.sweep_state(m.id, state, (since - SWEEP_AT) / (SWEEP_END - SWEEP_AT))
	var anim := not SaveGame.reduce_flashing()
	var buf := KitCard.widget_off(m.id, state, true, m.state) if lose else KitCard.widget(m.id, state, t, m.state, anim)
	_set_widget(i, buf)
	var at := Vector2(mount.position) + Vector2(0, dy)
	if m.state >= CardModule.OVERCLOCKED and (plain or since >= BLINK_AT):
		# M74c: the overclocked widget's case (M82: the tube's ink casing, no shadow).
		var case_id := m.id
		draw_texture(KitArt.tex_of("oc_case|" + case_id, func() -> KitBuf: return KitStates.oc_case(case_id)), at - Vector2.ONE)
	if plain:
		draw_texture(_widgets[i], at, Color(1, 1, 1, clampf((since - PLAIN_FLY) / (PLAIN_TIME - PLAIN_FLY), 0.0, 1.0)))
		return
	if since < FRAME_AT:
		return
	if since < PANELS_AT:
		# The frame draws in from two corners.
		var u4 := (since - FRAME_AT) / (PANELS_AT - FRAME_AT)
		var w := roundi(KitCard.WW * u4)
		var h := roundi(KitCard.WH * u4)
		draw_rect(Rect2(at.x, at.y, w, 1), Color.WHITE)
		draw_rect(Rect2(at.x, at.y, 1, h), Color.WHITE)
		draw_rect(Rect2(at.x + KitCard.WW - w, at.y + KitCard.WH - 1, w, 1), col)
		draw_rect(Rect2(at.x + KitCard.WW - 1, at.y + KitCard.WH - h, 1, h), col)
		return
	if since < BLINK_AT:
		draw_rect(Rect2(at, Vector2(KitCard.WW, KitCard.WH)), KitArt.c("ink", 0))
		draw_rect(Rect2(at.x, at.y, KitCard.WW, 1), col)
		draw_rect(Rect2(at.x, at.y + KitCard.WH - 1, KitCard.WW, 1), col)
		# Three panels drop in, left to right, each landing 1 px low before it settles.
		for j in 3:
			var x0 := [0, 21, 43][j] as int
			var x1 := [21, 43, KitCard.WW][j] as int
			var u5 := (since - PANELS_AT - j * 0.06) / 0.12
			if u5 <= 0.0:
				continue
			var off := 0
			if u5 < 0.75:
				off = -roundi((1.0 - u5 / 0.75) * KitCard.WH * 0.6)
			elif u5 < 1.0:
				off = 1
			if off < 0:
				draw_texture_rect_region(_widgets[i], Rect2(at.x + x0, at.y, x1 - x0, KitCard.WH + off), Rect2(x0, -off, x1 - x0, KitCard.WH + off))
			else:
				draw_texture_rect_region(_widgets[i], Rect2(at.x + x0, at.y + off, x1 - x0, KitCard.WH - off), Rect2(x0, 0, x1 - x0, KitCard.WH - off))
		return
	draw_texture(_widgets[i], at)
	if since < BLINK_AT + 0.06:
		draw_rect(Rect2(at + Vector2(1, 1), Vector2(KitCard.WW - 2, KitCard.WH - 2)), Color(1, 1, 1, 0.4))
	_draw_fold(m, at)


# --- M78a: the positional slots (couplers, the conduit, the drag-swap) -------------------------

## The gaps between touching bays (gap g: between bays g and g + 1).
func gap_count() -> int:
	return maxi(0, mini(game_card.size() if game_card != null else 0, KitTower.units) - 1)


## Gap `g`'s first row (tower art px): right under bay g's widget.
static func gap_y(g: int) -> int:
	return KitTower.unit_y(g) + KitTower.WH


## Bay `i`'s widget top-left (where its unit rests).
static func unit_at(i: int) -> Vector2:
	return Vector2(KitTower.mount_rect(i).position)


## Where bay `i`'s chip sits when seated (its top-left, tower art px): the install's flight ends here.
static func seat_at(i: int) -> Vector2:
	return Vector2(KitTower.bay_rect(i).position) + Vector2(3, 2)


## The chip's handle: a press here takes the chip (the widget is no handle).
static func chip_rect(i: int) -> Rect2:
	return Rect2(KitTower.bay_rect(i))


## M78a.1 (owner): a swap's landing. The module now in bay `index` plays the real install (the
## same timeline, easing, flight, seat, build and sweep as a slot, and CardSound's same score),
## its chip flying from `from` (the chip's top-left, tower art px: where it was dropped, or its
## old bay). Visual only: GameCard.move already moved the module (no on_slot, nothing reset).
## The jumpers on its two edges pop off now; whatever links when both bays rest meets then.
func reinstall(index: int, from: Vector2) -> void:
	var m := game_card.at(index) if game_card != null else null
	if m == null:
		return
	_anims[index] = {"t0": _now(), "into": true, "plain": SaveGame.reduce_flashing(), "from": from, "seated": false, "moved": true}
	for g: int in [index - 1, index]:
		if g >= 0 and g < _gap_on.size() and _gap_on[g]:
			_gap_on[g] = false
			_gap_t0[g] = _now()
			unlinked.emit(g)
	reinstalled.emit(index, m.id)
	queue_redraw()


## M78a.1: what bay `i` shows now: {widget: its widget's top-left (it never moves), dim (true:
## unplugged, its chip in the mouse's hand), chip: the chip's top-left (seat_at; the lifted
## chip's place; INF while it flies in or the bay is empty)}.
func unit_view(i: int) -> Dictionary:
	var out := {"widget": widget_at(i), "dim": false, "chip": seat_at(i)}
	if game_card == null or game_card.at(i) == null:
		out["chip"] = Vector2.INF
	elif int(lift.get("bay", -1)) == i:
		out["dim"] = true
		out["chip"] = (lift["at"] as Vector2).round() if bool(lift.get("shown", true)) else Vector2.INF
	elif phase_of(i) == "fly":
		out["chip"] = Vector2.INF
	return out


## M78a.1 (owner): every rect the swap preview draws (tower art px), each inside a gap between
## two widgets (the couplers) or on a widget's own edge (the amber border): nothing on the bays'
## side, over the bus lines and traces.
## M83: the lime ghost of a seam that would form (between the open teeth), the red X on a seam that
## would break, the amber / red dashed borders on the widgets where they are drawn.
func hint_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if lift.is_empty() or (hint.is_empty() and replace_bay < 0):
		return out
	var pos := offsets()
	for g: int in hint.get("link", []):
		out.append(Rect2(KitSlots.TBX0, seam(g, pos)["cy"] - 3, KitSlots.TBX1 - KitSlots.TBX0 + 1, 7))
	for g: int in hint.get("break", []):
		out.append(Rect2(28, seam(g, pos)["cy"] - 4, 12, 9))
	for b: int in hint.get("lose", []):
		out.append(Rect2(unit_at(b) + Vector2(0, pos[b]), Vector2(KitCard.WW, KitCard.WH)))
	if replace_bay >= 0:
		out.append(Rect2(unit_at(replace_bay) + Vector2(0, pos[replace_bay]), Vector2(KitCard.WW, KitCard.WH)))
	return out


## True while bay `i` plays a swap's install (not a slot's).
func reinstalling(i: int) -> bool:
	return bool(_anims.get(i, {}).get("moved", false)) and phase_of(i) != ""


## True while any swapped module is still installing.
func swapping() -> bool:
	for i: int in _anims.keys():
		if reinstalling(i):
			return true
	return false


## Bay `i` holds a module that is not installing (its widget is whole, its lips are there).
func _resting(i: int) -> bool:
	return game_card.at(i) != null and phase_of(i) == ""


## True while the tower plays something a new grab must wait for: an install (a swap's too), an eject.
func busy() -> bool:
	for i: int in _anims.keys():
		var a: Dictionary = _anims[i]
		if bool(a.get("into", false)) and phase_of(i) != "":
			return true
		if not bool(a.get("into", false)) and a.has("out") and _elapsed(a) < OUT_TIME:
			return true
	return false


## Both bays of gap `g` are filled and at rest (no install running).
func _settled(g: int) -> bool:
	return _resting(g) and _resting(g + 1)


## Follows the card's links: a link that appears seats its jumper once both units rest (the
## relay click: `linked`); one that goes pops off at once (`unlinked`).
func _update_links() -> void:
	if game_card == null:
		return
	var want := game_card.links()
	var n := gap_count()
	while _gap_on.size() < n:
		_gap_on.append(false)
		_gap_t0.append(-100000)
		_snapped.append(false)
	for g in n:
		var on := g < want.size() and want[g]
		if on == _gap_on[g]:
			continue
		if on and not _settled(g):
			continue
		_gap_on[g] = on
		var t0 := _now()
		# M83: a run cascades: a joint whose upper neighbour is still snapping waits its turn.
		var step := int(CASCADE * 1000.0)
		if on and g > 0 and _gap_on[g - 1] and _gap_t0[g - 1] > t0 - step:
			t0 = _gap_t0[g - 1] + step
		_gap_t0[g] = t0
		if on:
			_snapped[g] = false
			linked.emit(g)
		else:
			unlinked.emit(g)
		queue_redraw()


## True while a joint snaps or unmeshes (every frame redraws).
func _gap_busy() -> bool:
	for g in _gap_t0.size():
		if _gap_since(g) < SNAP_FX_TIME:
			return true
	return false


## M83: the last frame of `list` ([[t, ...]]) that has started at `since`.
static func _frame_of(list: Array, since: float) -> int:
	var f := 0
	for i in list.size():
		if since >= float(list[i][0]):
			f = i
	return f


## M83: gap `g` unmeshes now (its link just went; not under reduce_flashing: one cut home).
func _breaking(g: int) -> bool:
	if g < 0 or g >= _gap_on.size() or _gap_on[g] or SaveGame.reduce_flashing():
		return false
	var since := _gap_since(g)
	return since >= 0.0 and since < UNMESH_TIME


## M83: the widgets joined across gap `g`'s block, counted (2: a pair; 3 or 4: a run's block).
func _block_len(g: int) -> int:
	var a := g
	var b := g
	while a > 0 and (link_shown(a - 1) or _breaking(a - 1)):
		a -= 1
	while b + 1 < gap_count() and (link_shown(b + 1) or _breaking(b + 1)):
		b += 1
	return b - a + 2


## M83: [top, bottom]: 1 where a widget's edge has no ink row across the tooth band (the Timer's
## bells and button): its carriage stands 1 row further out, on a 1-row ink plate. An overclocked
## case's ink row is that plate (M97: 1; it was the carriage, 0).
static func edge_shift(id: String, state: int) -> Vector2i:
	var key := "%s|%d" % [id, state]
	if not _edge_memo.has(key):
		var oc := state >= CardModule.OVERCLOCKED
		var b := KitCard.widget(id, {}, 0.0, state, false)
		# M97 (owner 2026-12-09: on OC the seam's ink met the case's ink): an overclocked edge's carriage
		# stands 1 row out too, a coloured rail on the case's ink row, as on V0.1 and 1.0.
		var top := 1 if oc and int(KitStates.TOP.get(id, 0)) == 0 else _bare_row(b, 0)
		_edge_memo[key] = Vector2i(top, 1 if oc else _bare_row(b, KitCard.WH - 1))
	return _edge_memo[key]


## 1 when more than a quarter of the tooth band's row is not ink (the Timer's bells miss 46 of 56;
## a V0.1 perfboard's 2 px detail on its frame row does not count).
static func _bare_row(b: KitBuf, y: int) -> int:
	var k := KitArt.ink().to_rgba32()
	var miss := 0
	for x in range(KitSlots.TBX0 - KitTower.UX, KitSlots.TBX1 - KitTower.UX + 1):
		if b.at(x, y).to_rgba32() != k:
			miss += 1
	return 1 if miss * 4 > KitSlots.TBX1 - KitSlots.TBX0 + 1 else 0


func edges(i: int) -> Vector2i:
	var m := game_card.at(i) if game_card != null and i >= 0 else null
	return edge_shift(m.id, m.state) if m != null else Vector2i.ZERO


## True when an edge of bay `i`'s widget is its overclocked case's ink row (`bottom`: its lower edge).
func case_edge(i: int, bottom: bool) -> bool:
	var m := game_card.at(i) if game_card != null and i >= 0 else null
	return m != null and m.state >= CardModule.OVERCLOCKED and (bottom or int(KitStates.TOP.get(m.id, 0)) == 0)


## M83: the rows joint `g` closes when seated: 8 for a pair (a 5-row seam), 7 in a block of 3 or 4
## (option C: 2 of 3 tooth rows mesh, a 6-row seam), less the rows an ornamented edge took.
func _seated_closure(g: int) -> int:
	# M97 (owner 2026-12-09: a lone pair lost the ink seam between its teeth): a pair seats like a
	# block's joint (2 of 3 tooth rows meshed), so its zigzag ink seam shows too.
	return KitSlots.JOIN_RUN - edges(g).y - edges(g + 1).x


## M83: per gap [closure (rows closed now: 0 open, negative sprung apart), du (the lurch of a locked
## group above a snapping joint)].
func _joints() -> Array:
	var n := gap_count()
	var c: Array[int] = []
	var du: Array[int] = []
	var plain := SaveGame.reduce_flashing()
	for g in n:
		c.append(0)
		du.append(0)
		var since := _gap_since(g)
		if link_shown(g):
			if not _settled(g) or since < 0.0:
				continue
			var full := _seated_closure(g)
			if plain or since >= SNAP_TIME:
				c[g] = full
				continue
			var fr: Array = SNAP[_frame_of(SNAP, since)]
			c[g] = mini(full, int(fr[1]))
			du[g] = 0 if g == 0 or not link_shown(g - 1) else int(fr[2])
		elif _breaking(g):
			c[g] = mini(_seated_closure(g), int(UNMESH[_frame_of(UNMESH, since)][1]))
	return [c, du]


## M83: each bay's widget offset now (art px, + down). The joined bays of a block close up: the
## block centres, but its top widget moves down DOWN_MAX at most (none under Evolve's conduit).
## Pair +4 / -4; a 3-block +4 / -3 / -10; a full card +4 / -3 / -10 / -17. Tower height unchanged.
func offsets() -> Array[int]:
	var pos: Array[int] = []
	pos.resize(maxi(KitTower.units, KitTower.UNITS))   # M126: 5 with EXPANSION BAY (zeros)
	if game_card == null or KitTower.packed():   # M126: packed bays do not slide together
		return pos
	if game_card == null:
		return pos
	var j := _joints()
	var c: Array[int] = j[0]
	var du: Array[int] = j[1]
	var cg := conduit_gap()
	var m0 := 0
	while m0 < KitTower.units:
		var m1 := m0
		while m1 < c.size() and c[m1] != 0:
			m1 += 1
		if m1 > m0:
			var cum: Array[int] = [0]
			var total := 0
			for q in range(m0, m1):
				cum.append(cum[cum.size() - 1] + c[q])
			for v: int in cum:
				total += v
			var cap := 0 if m0 > 0 and cg == m0 - 1 else KitSlots.DOWN_MAX
			var a := mini(cap, floori(float(total) / cum.size()))
			for b in range(m0, m1 + 1):
				pos[b] = a - cum[b - m0]
				for q in range(b, m1):
					pos[b] += du[q]
		m0 = m1 + 1
	return pos


## M83: bay `i`'s widget top-left where it is drawn now (unit_at + its offset).
func widget_at(i: int) -> Vector2:
	return unit_at(i) + Vector2(0, offsets()[i])


func widget_rect(i: int) -> Rect2:
	return Rect2(widget_at(i), Vector2(KitCard.WW, KitCard.WH))


## M83: gap `g`'s two carriage rows at offsets `pos` ({fa: the upper's, fb: the lower's, cy: the
## seam's middle row}).
func seam(g: int, pos: Array[int]) -> Dictionary:
	var fa := KitTower.unit_y(g) + KitTower.WH + pos[g] + edges(g).y
	var fb := KitTower.unit_y(g + 1) - 1 + pos[g + 1] - edges(g + 1).x
	return {"fa": fa, "fb": fb, "cy": floori((fa + fb) / 2.0)}


## M83: bay `i`'s teeth show (its widget is whole: resting, or past its install's blink).
func teeth_on(i: int) -> bool:
	if KitTower.packed():
		return false   # M126: 5 bays on a short frame: no gap for the teeth (the links still work)
	if game_card == null or i < 0 or i >= mini(game_card.size(), KitTower.units) or game_card.at(i) == null:
		return false
	var a: Dictionary = _anims.get(i, {})
	if a.is_empty():
		return true
	if a.has("out") and _elapsed(a) < OUT_TIME:
		return false
	if not bool(a.get("into", false)):
		return true
	return _since(i) >= (PLAIN_FLY if bool(a["plain"]) else BLINK_AT)


## M83: the module colour a gap's combo fires from (its snap's frame lines, its hover tag).
func source_of(g: int) -> String:
	var names := gap_names(g)
	for n: String in names:
		if CardCombos.source(n) != "":
			return CardCombos.source(n)
	var m := game_card.at(g) if game_card != null else null
	return m.id if m != null else ""


## True while gap `g` shows a jumper (the link is formed and seated).
func link_shown(g: int) -> bool:
	return g >= 0 and g < _gap_on.size() and _gap_on[g]


func _gap_since(g: int) -> float:
	return (_now() - _gap_t0[g]) / 1000.0 if g < _gap_t0.size() else 100.0


## What gap `g` shows now: "open" (open teeth), M83's snap phases ("charge", "lurch", "slam",
## "recoil", "seat"), "meshed" (at rest), "lit" (meshed, the source's teeth flashing), "unmesh"
## (its link just went), or "" (a bay is empty or installing). M99.1: Evolve's gap keeps its teeth
## (the conduit draws over them, conduit_shown).
func gap_state(g: int) -> String:
	if g < 0 or g >= gap_count():
		return ""
	var plain := SaveGame.reduce_flashing()
	var since := _gap_since(g)
	var rest := _settled(g)
	if link_shown(g):
		if not rest:
			return ""
		if since < 0.0:
			return "open"   # a run's later joint waits its turn
		if not plain and since < SNAP_TIME:
			return SNAP_PHASE[_frame_of(SNAP, since)]
		return "lit" if fire_lit(g) > 0 else "meshed"
	if _breaking(g):
		return "unmesh"
	return "open" if rest else ""


## M101: the colour gap `g` snaps in (a KitArt ramp: "cyan", "red", "violet", "orange", "mint"), or
## "" when its two modules do not match by colour (a secret combo's joint alone).
func snap_colour(g: int) -> String:
	if game_card == null or g < 0 or g >= gap_count():
		return ""
	var a := game_card.at(g)
	var b := game_card.at(g + 1)
	return CardCombos.link_colour(a.id, b.id) if a != null and b != null else ""


## M101: how many shown seams snap in gap `g`'s colour (1 to 3: the link's x2 / x3), 1 without one.
func snap_level(g: int) -> int:
	var col := snap_colour(g)
	if col == "":
		return 1
	var n := 0
	for q in gap_count():
		if link_shown(q) and snap_colour(q) == col:
			n += 1
	return clampi(n, 1, 3)


## M99.1: Evolve's conduit shows on gap `g` now (its target below, both bays resting, neither held).
func conduit_shown(g: int) -> bool:
	return g >= 0 and conduit_gap() == g and _settled(g) and int(lift.get("bay", -1)) not in [g, g + 1]


## M78a: combo `gap` fires from bay `from_bay` toward the other bay, whose border then lights.
## M83: the source's teeth flash in its colour first (`src` the source module, `tag` its tag; a run
## passes the fire on gap by gap, `delay_ms`). Under reduce_flashing its teeth stay lit FIRE_PLAIN s
## instead, no border. Nothing while the joint is not meshed. A newer fire restarts the gap's.
func fire(gap: int, from_bay: int, delay_ms := 0, tag := "", src := "") -> void:
	if not link_shown(gap) or game_card.at(from_bay) == null:
		return
	var m := game_card.at(from_bay)
	var id := src if src != "" else m.id
	_fires[gap] = {"t0": _now() + delay_ms, "down": from_bay == gap, "col": KitStates.colour(id, tag if tag != "" else m.tag)}
	queue_redraw()


func _fire_since(g: int) -> float:
	var f: Dictionary = _fires.get(g, {})
	return (_now() - int(f["t0"])) / 1000.0 if not f.is_empty() else 100.0


## M83: the source's teeth on gap `g` now: 0 dark, 1 lit with white tips, 2 lit, 3 fading. Under
## reduce_flashing: 2 for FIRE_PLAIN s, still.
func fire_lit(g: int) -> int:
	var since := _fire_since(g)
	if since < 0.0 or not link_shown(g):
		return 0
	if SaveGame.reduce_flashing():
		return 2 if since < FIRE_PLAIN else 0
	if since < 0.033:
		return 1
	if since < 0.066:
		return 2
	return 3 if since < FIRE_LIT else 0


## The bay whose border lights white now after the flash (-1 none).
func border_bay(g: int) -> int:
	var since := _fire_since(g)
	if SaveGame.reduce_flashing() or since < FIRE_LIT or since >= FIRE_LIT + FIRE_BORDER or not link_shown(g):
		return -1
	return g + 1 if bool(_fires[g]["down"]) else g


## M102 (owner 2026-12-09): bay `i`'s module paid out (CardGame.reward_fx): its widget's ring blinks in
## its colour for REWARD_FLASH s and "+n" (n bits; 0: none) rises off its top edge for REWARD_RISE s.
func reward_flash(i: int, n: int, col: String) -> void:
	if SaveGame.reduce_flashing():
		return
	_rewards[i] = {"t0": _now(), "n": n, "col": col}
	_hot = true
	queue_redraw()


## True while bay `i`'s payout shows.
func rewarding(i: int) -> bool:
	return _rewards.has(i) and (_now() - int(_rewards[i]["t0"])) / 1000.0 < REWARD_RISE


func _draw_rewards(pos: Array[int]) -> void:
	for i: int in _rewards.keys():
		var r: Dictionary = _rewards[i]
		var since := (_now() - int(r["t0"])) / 1000.0
		if since >= REWARD_RISE or i >= pos.size():
			_rewards.erase(i)
			continue
		_hot = true
		var ramp := KitArt.ramp(String(r["col"]))
		if since < REWARD_FLASH:
			_ring(i, pos[i], ramp[4], 0.7 if since < 0.066 else 0.45)
		var n := int(r["n"])
		if n > 0:
			var tex := _tag_tex("+%d" % n, ramp[4], false, false)
			var u := since / REWARD_RISE
			var y := KitTower.unit_y(i) + pos[i] + 4 - roundi(u * 12.0)
			var x := KitTower.UX + KitTower.WW - tex.get_width() - 3
			draw_texture(tex, Vector2(x, y), Color(1, 1, 1, 1.0 if u < 0.6 else (1.0 - u) / 0.4))


## M78a: Evolve just evolved a chip (the first time for that id): its conduit flashes.
func evo_flash() -> void:
	if not SaveGame.reduce_flashing():
		_evo_at = _now()
	queue_redraw()


## The gap Evolve's conduit runs across (-1: no target, or Evolve is not overclocked).
func conduit_gap() -> int:
	var e := game_card.module("evolve") if game_card != null else null
	if e == null or e.slot < 0 or e.slot + 1 >= mini(game_card.size(), KitTower.units):
		return -1
	var tgt: Variant = e.call(&"target")
	return e.slot if tgt != null and String(e.get(&"evolved_module")) == (tgt as CardModule).id else -1


## The meshed seam under a point of the tower (art px; -1 none): its combo's name shows there.
## M83: the seam where it is drawn (the tooth band, its carriage rows and 1 row each side).
func gap_at(p: Vector2) -> int:
	var pos := offsets()
	for g in gap_count():
		if not link_shown(g):
			continue
		var s := seam(g, pos)
		if Rect2(KitSlots.TBX0, int(s["fa"]) - 1, KitSlots.TBX1 - KitSlots.TBX0 + 1, int(s["fb"]) - int(s["fa"]) + 3).has_point(p):
			return g
	return -1


## The combo names gap `g`'s jumper carries now.
func gap_names(g: int) -> Array:
	var names := CardCombos.gap_names(game_card.ids())
	return names[g] if g >= 0 and g < names.size() else []


func _set_widget(i: int, buf: KitBuf) -> void:
	while _widgets.size() <= i:
		_widgets.append(null)
	if _widgets[i] == null:
		_widgets[i] = ImageTexture.create_from_image(buf.img)
	else:
		_widgets[i].update(buf.img)


## M78a.1: the chip in the mouse's hand at `at` (its top-left, as seat_at): risen 1 px (the
## caller's `at`) on a crisp 1 px ink shadow, whole pixels.
func _draw_lifted(i: int, at: Vector2) -> void:
	var m := game_card.at(i)
	var chip := _chip_tex(m.id, 0, m.state)
	var pos := (at - Vector2(1, 1)).round()
	draw_texture(chip, pos + Vector2(1, 1), KitArt.ink())
	draw_texture(chip, pos)


## M78a.1: the bay whose chip is in the mouse's hand: the empty socket tray (the bay's own empty
## art: no chip, no pins, no traces lit) and its widget where it is, unplugged (dimmed), so the
## board and the previews stay in view.
func _draw_unplugged(i: int, dy := 0) -> void:
	var m := game_card.at(i)
	var id := m.id
	var st := m.state
	draw_texture(KitArt.tex_of("off|%s|%d" % [id, st], func() -> KitBuf: return KitCard.widget_off(id, {}, false, st)), unit_at(i) + Vector2(0, dy))
	draw_texture(_bay_tex("", "", i, 0, "", false), Vector2(KitTower.bay_rect(i).position - KitCard.BAY_PAD))


## M78b: a 1 px red dashed border on a widget's edge at `at` (the bay the offered chip would take):
## 2 px on, 2 off, whole pixels.
func _dashed_at(at: Vector2, col: Color) -> void:
	var w := KitCard.WW
	var h := KitCard.WH
	for x in range(0, w, 4):
		draw_rect(Rect2(at.x + x, at.y, mini(2, w - x), 1), col)
		draw_rect(Rect2(at.x + x, at.y + h - 1, mini(2, w - x), 1), col)
	for y in range(0, h, 4):
		draw_rect(Rect2(at.x, at.y + y, 1, mini(2, h - y)), col)
		draw_rect(Rect2(at.x + w - 1, at.y + y, 1, mini(2, h - y)), col)


## A 1 px border inside a widget's edge at `at` (its top-left).
func _border_at(at: Vector2, col: Color) -> void:
	var w := KitCard.WW
	var h := KitCard.WH
	draw_rect(Rect2(at.x, at.y, w, 1), col)
	draw_rect(Rect2(at.x, at.y + h - 1, w, 1), col)
	draw_rect(Rect2(at.x, at.y, 1, h), col)
	draw_rect(Rect2(at.x + w - 1, at.y, 1, h), col)


## Evolve's target wears the lime corner fold (Evolve's own evolution shows on its widget).
func _draw_fold(m: CardModule, at: Vector2) -> void:
	if m.evolved() and m.id != "evolve":
		# M82: an overclocked widget's tube runs round its corner, so the fold sits inside its inset ring.
		var fa := KitSlots.FOLD_AT_OC if m.state >= CardModule.OVERCLOCKED else KitSlots.FOLD_AT
		draw_texture(KitArt.tex_of("slot_fold", func() -> KitBuf: return KitSlots.fold()), at + Vector2(fa))


## M83: the board under the teeth and under a moved widget's home is bare (the slot silk over bay 0
## and the bracket under bay 3 go while those widgets wear their teeth; the bare mount, its
## flickering header and the idle trace pulses never show through a moved widget's old place).
func _draw_clear(pos: Array[int]) -> void:
	var bd := KitStates.board()
	for i in mini(game_card.size(), KitTower.units):
		if not teeth_on(i):
			continue
		var wy := KitTower.unit_y(i)
		if i == 0:
			draw_rect(Rect2(5, wy - 5, 58, 5), bd)
		if i == KitTower.units - 1:
			draw_rect(Rect2(KitTower.UX, wy + KitTower.WH, KitTower.WW, 9), bd)
		if pos[i] != 0:
			if game_card.at(i).state >= CardModule.OVERCLOCKED:
				draw_rect(Rect2(KitTower.UX - 1, wy - 1, KitTower.WW + 2, KitTower.WH + 2), bd)
			else:
				draw_rect(Rect2(KitTower.UX, wy, KitTower.WW, KitTower.WH), bd)
			var top := int(KitStates.TOP.get(game_card.at(i).id, 0))
			if top > 0:
				# M97 (owner 2026-12-09: the Timer lost the mount round its bells when it snapped): the
				# board's mount behind a top ornament moves with the widget instead of going bare.
				draw_texture(_mount_tex(i, top), Vector2(0, wy + pos[i]))


## M97: the board's rows 0..top-1 of unit `i` (the mount a top ornament like the Timer's bells
## leaves in view), x 0..UX + WW - 1, as a texture.
func _mount_tex(i: int, top: int) -> Texture2D:
	var h := height
	return KitArt.tex_of("mount|%d|%d|%d|%d|%d" % [h, i, top, KitTower.units, KitTower.pitch], func() -> KitBuf:
		if not _base_memo.has(_base_key(h)):
			_base_memo[_base_key(h)] = KitTower.base(h)
		var b := KitBuf.new(KitTower.UX + KitTower.WW, top)
		b.blit(_base_memo[_base_key(h)], 0, -KitTower.unit_y(i))
		return b)


## M83: one half of a joint for bay `i` (`bottom`: its lower edge, the knobs).
## M94.1 (owner 2026-12-07): the teeth are coloured, one colour an edge (`pin`). M95: the colour
## is the rule: two facing edges of one colour snap, two of different colours never do.
func _half(i: int, bottom: bool, outer := false) -> Dictionary:
	var h := {"oc": false, "tone": "open", "outer": outer}   # M97: an OC edge has its own rail (edge_shift)
	var m := game_card.at(i) if game_card != null and i >= 0 and i < game_card.size() else null
	if m == null:
		return h
	# M95 (owner 2026-12-08): the colour is the boost: `pin` is this edge's own colour (a ramp's
	# name, CardCombos.EDGES); it snaps with any facing edge of the same colour.
	var pin := CardCombos.edge_colours(m.id)[1 if bottom else 0]
	if pin == "":
		return {}
	h["pin"] = pin
	if not bottom and m.state <= CardModule.PROTOTYPE:
		h["x1"] = KitSlots.PROTO_TOP_X1   # M97: the perfboard's bevelled top-right corner
	return h


## M94.1: the colour bay `i`'s teeth wear on an edge ("" none: the edge is bare).
func tooth_pin(i: int, bottom: bool) -> String:
	return String(_half(i, bottom).get("pin", ""))


func _joint_tex(d: int, u: Dictionary, l: Dictionary) -> Texture2D:
	return KitArt.tex_of("joint|%d|%s|%s" % [d, KitSlots.half_key(u), KitSlots.half_key(l)], func() -> KitBuf: return KitSlots.joint(d, u, l))


## M83: every whole widget's teeth: open on an edge with no neighbour or no link, meshed across a
## combo (the upper half lit, the lower in shadow), the slam's white tips and flared carriages, a
## firing source's half in its colour. M99.1: Evolve's gap keeps its teeth (the conduit on top).
func _draw_teeth(pos: Array[int]) -> void:
	var units := mini(game_card.size(), KitTower.units)
	var on: Array[bool] = []
	for i in KitTower.units:
		on.append(i < units and teeth_on(i))
	var k := KitArt.ink()
	var band := KitSlots.TBX1 - KitSlots.TBX0 + 1
	for i in KitTower.units:
		if not on[i]:
			continue
		var e := edges(i)
		var wy := KitTower.unit_y(i) + pos[i]
		if e.x > 0:
			draw_rect(Rect2(KitSlots.TBX0, wy - 1, band, 1), k)
		if e.y > 0:
			draw_rect(Rect2(KitSlots.TBX0, wy + KitTower.WH, band, 1), k)
		if not (i > 0 and on[i - 1]):
			var rt := wy - 1 - e.x
			var top := _half(i, false, i == 0)
			if not top.is_empty():
				draw_texture(_joint_tex(KitSlots.OPEN_D, {}, top), Vector2(0, rt - KitSlots.OPEN_D))
		if not (i + 1 < KitTower.units and on[i + 1]):
			var low := _half(i, true)
			if not low.is_empty():
				draw_texture(_joint_tex(KitSlots.OPEN_D, low, {}), Vector2(0, wy + KitTower.WH + e.y))
	var plain := SaveGame.reduce_flashing()
	# M94.1: a held chip's drop would link these seams: their teeth go full bright (on the blink).
	var would: Array = hint.get("link", []) if not lift.is_empty() else []
	var blink := plain or int(Time.get_ticks_msec() / 160.0) % 2 == 0
	for g in gap_count():
		if not (on[g] and on[g + 1]):
			continue
		var s := seam(g, pos)
		var d := int(s["fb"]) - int(s["fa"])
		var since := _gap_since(g)
		var lk := link_shown(g) and _settled(g) and since >= 0.0
		var fi := _frame_of(SNAP, since) if lk and not plain and since < SNAP_TIME else -1
		var u := _half(g, true)
		var l := _half(g + 1, false)
		if u.is_empty() and l.is_empty():
			continue
		if lk and d <= KitSlots.MESH_D and (fi < 0 or fi >= 4):
			# M94.3: a half is full bright only when its own directional link is the live one.
			if not u.is_empty() and pin_lit(g, 1):
				u["tone"] = "hi"
			if not l.is_empty() and pin_lit(g + 1, 0):
				l["tone"] = "hi"
		elif g in would and blink:
			if not u.is_empty():
				u["tone"] = "hi"
			if not l.is_empty():
				l["tone"] = "hi"
		if fi == 4:
			for h: Dictionary in [u, l]:
				if not h.is_empty():
					h["white"] = true
					h["flare"] = true
		var lit := fire_lit(g)
		if lit > 0 and not (u if bool(_fires[g]["down"]) else l).is_empty():
			# M94.3: a firing half flashes bright with white tips, still in its partner's colour
			# (M83 lit it in the source module's own).
			var h: Dictionary = u if bool(_fires[g]["down"]) else l
			h["tone"] = "hi"
			h["lit"] = true
			h["white"] = lit == 1
		draw_texture(_joint_tex(d, u, l), Vector2(0, int(s["fa"])))


## M83: a widget's facing edge lit full width (its frame's outer row; the case's on an OC edge).
func _edge_line(i: int, dy: int, bottom: bool, col: Color) -> void:
	var oc := case_edge(i, bottom)
	var wy := KitTower.unit_y(i) + dy
	var y := (wy + KitTower.WH - 1 + (1 if oc else 0)) if bottom else (wy - (1 if oc else 0))
	draw_rect(Rect2(2 if oc else 3, y, 64 if oc else 62, 1), col)


## M83: the install's frame lines, grown from the pixel pair x 33-34 of the widget's facing edge
## outward round it (`p` 0..1): top / left white, bottom / right in `col`; the corner cuts stay.
func _frame_run(i: int, dy: int, p: float, from_bottom: bool, col: Color) -> void:
	var x0 := KitTower.UX
	var x1 := KitTower.UX + KitTower.WW - 1
	var y0 := KitTower.unit_y(i) + dy
	var y1 := y0 + KitTower.WH - 1
	var per: Array[Vector3i] = []
	for x in range(x0, x1 + 1):
		per.append(Vector3i(x, y0, 1))
	for y in range(y0 + 1, y1 + 1):
		per.append(Vector3i(x1, y, 0))
	for x in range(x1 - 1, x0 - 1, -1):
		per.append(Vector3i(x, y1, 0))
	for y in range(y1 - 1, y0, -1):
		per.append(Vector3i(x0, y, 1))
	var n := per.size()
	var row := y1 if from_bottom else y0
	var i33 := 0
	var i34 := 0
	for q in n:
		if per[q].y == row:
			if per[q].x == 33:
				i33 = q
			elif per[q].x == 34:
				i34 = q
	var lo := mini(i33, i34)
	var hi := maxi(i33, i34)
	for dd in floori(p * n / 2.0) + 1:
		for q: Vector3i in [per[(hi + dd) % n], per[(lo - dd + n) % n]]:
			if (q.x == x0 or q.x == x1) and (q.y == y0 or q.y == y1):
				continue
			draw_rect(Rect2(q.x, q.y, 1, 1), Color.WHITE if q.z == 1 else col)


## M83: the install's 40% white blink on a widget's frame edge only (a 2 px ring; read-outs clear).
## M101: the snap's blink in its link's colour (`tint`, `alpha`).
func _ring(i: int, dy: int, tint := Color.WHITE, alpha := 0.4) -> void:
	var y := KitTower.unit_y(i) + dy
	var c := Color(tint, alpha)
	for r: Rect2 in [Rect2(3, y, 62, 1), Rect2(2, y + 1, 64, 1), Rect2(2, y + KitTower.WH - 2, 64, 1), Rect2(3, y + KitTower.WH - 1, 62, 1),
			Rect2(2, y + 2, 2, KitTower.WH - 4), Rect2(64, y + 2, 2, KitTower.WH - 4)]:
		draw_rect(r, c)


## M101: the snap's burst and surge at gap `g`, `since` s after its link showed. At the slam, sparks
## fly off both ends of the seam (3 a side per level, fanned outward, no RNG: fixed angles), white for
## two frames, then the link's light, with a one-pixel tail. Then `level` waves of current leave the
## joint: a 2 px band runs up the upper widget and down the lower one (light over mid, see-through),
## SURGE_GAP apart. At x3 the last wave ends in a faint wash over both widgets.
func _draw_snap_fx(g: int, pos: Array[int], since: float, ramp: Array, level: int) -> void:
	var t := since - SLAM_AT
	if t < 0.0:
		return
	var cy := int(seam(g, pos)["cy"])
	if t < SPARK_TIME:
		var u := t / SPARK_TIME
		var reach := (10.0 + 4.0 * level) * (1.0 - (1.0 - u) * (1.0 - u))
		var head: Color = Color.WHITE if t < 0.066 else ramp[4]
		var tail: Color = ramp[3] if u < 0.6 else ramp[2]
		var per := 3 * level
		for side: int in [-1, 1]:
			var x0 := float(KitSlots.TBX0 - 3) if side < 0 else float(KitSlots.TBX1 + 3)
			for k in per:
				var a := (k + 0.5) / per * PI * 0.8 - PI * 0.4   # -72..72 degrees around the outward axis
				var d := Vector2(cos(a) * side, sin(a))
				var r := reach * (0.7 + 0.3 * float((k * 7) % 5) / 4.0)
				var p := Vector2(x0, cy) + d * r
				for b2 in 2:
					var q := Vector2(x0, cy) + d * maxf(r - 1.5 * (b2 + 1), 0.0)
					draw_rect(Rect2(floorf(q.x), floorf(q.y), 1, 1), tail if b2 == 0 else Color(tail, 0.5))
				var hs := 2.0 if level >= 2 and u < 0.5 else 1.0
				draw_rect(Rect2(floorf(p.x), floorf(p.y), hs, hs), head)
	# M101.1 (owner 2026-12-09): the current runs through every widget linked to the joint, not only
	# the new pair: up to the block's top widget and down to its bottom one, at SURGE_SPEED.
	var a := g
	while a > 0 and link_shown(a - 1):
		a -= 1
	var bb := g + 1
	while bb < gap_count() and link_shown(bb):
		bb += 1
	var up_top := KitTower.unit_y(a) + pos[a]
	var lo_bot := KitTower.unit_y(bb) + pos[bb] + KitTower.WH - 1
	var span := maxi(cy - up_top, lo_bot - cy)
	var run := span / SURGE_SPEED
	for w in level:
		var tw := t - w * SURGE_GAP
		if tw < 0.0 or tw >= run:
			continue
		var d2 := int(tw * SURGE_SPEED)
		var fade := 1.0 - tw / run * 0.6
		# The wash the wave leaves behind it, from the seam to the front (both widgets).
		var top := maxi(cy - d2 + 2, up_top + 1)
		var bot := mini(cy + d2 - 2, lo_bot - 1)
		if bot > top:
			draw_rect(Rect2(3, top, 62, bot - top + 1), Color(ramp[3], 0.22 * fade))
		for y: int in [cy - d2, cy + d2]:
			if y < up_top or y > lo_bot:
				continue
			var ahead := y - 1 if y < cy else y + 1
			draw_rect(Rect2(3, mini(y, ahead), 62, 2), Color(ramp[4], 0.9 * fade))
			var behind := y + 1 if y < cy else y - 1
			draw_rect(Rect2(3, behind if y < cy else behind, 62, 1), Color(ramp[3], 0.6 * fade))
	# A chained widget beyond the pair blinks its ring in the colour as the first wave reaches its far edge.
	for i in range(a, bb + 1):
		if i == g or i == g + 1:
			continue
		var far := (KitTower.unit_y(i) + pos[i]) if i < g else (KitTower.unit_y(i) + pos[i] + KitTower.WH - 1)
		var reach_at := absi(far - cy) / SURGE_SPEED
		if t >= reach_at and t < reach_at + 0.066:
			_ring(i, pos[i], ramp[4], 0.45 if level < 3 else 0.7)
	if level >= 3:
		var tl := t - (level - 1) * SURGE_GAP - run
		if tl >= 0.0 and tl < 0.1:
			draw_rect(Rect2(3, up_top + 1, 62, lo_bot - up_top - 1), Color(ramp[3], 0.18 * (1.0 - tl / 0.1)))


## M83: the snap's beat around each joint (not under reduce_flashing: one cut): the facing edges
## light (charge, lurch; white on the slam), sparks off the seam's ends (slam, recoil), the frame
## lines run round both widgets, then the ring blinks. In a cascade each widget gets the lines and
## the blink once, from the first joint that holds it. An unmeshing joint throws two dull chips.
## M101: all of it in the link's colour (snap_colour; a secret combo's joint alone keeps its source's),
## plus the spark burst and the surge (_draw_snap_fx), stronger at x2 and x3 (snap_level).
func _draw_snaps(pos: Array[int]) -> void:
	if SaveGame.reduce_flashing():
		return
	var order: Array[int] = []
	for g in gap_count():
		if link_shown(g) and _settled(g) and _gap_since(g) < SNAP_FX_TIME:
			order.append(g)
	order.sort_custom(func(a: int, b: int) -> bool: return _gap_t0[a] < _gap_t0[b])
	var claimed := {}
	for g in order:
		var own: Array[int] = []
		for b: int in [g, g + 1]:
			if not claimed.has(b):
				own.append(b)
				claimed[b] = true
		var since := _gap_since(g)
		if since < 0.0:
			continue
		var link := snap_colour(g)
		var ramp: Array = KitArt.ramp(link) if link != "" else KitStates.ramp(source_of(g))
		var level := snap_level(g)
		_draw_snap_fx(g, pos, since, ramp, level)
		if since >= SNAP_TIME:
			continue
		var fi := _frame_of(SNAP, since)
		var col: Color = ramp[3]
		if fi <= 4:
			var ec: Color = ramp[2] if fi == 0 else (Color.WHITE if fi == 4 else ramp[4])
			_edge_line(g, pos[g], true, ec)
			_edge_line(g + 1, pos[g + 1], false, ec)
		if fi >= 6:
			for b in own:
				_frame_run(b, pos[b], [0.33, 0.66, 1.0, 1.0][fi - 6], b == g, col)
		if fi == 9:
			for b in own:
				_ring(b, pos[b], ramp[4], 0.45 if level < 3 else 0.7)

	for g in gap_count():
		if not _breaking(g):
			continue
		var fu := _frame_of(UNMESH, _gap_since(g))
		if fu == 1 or fu == 2:
			var cy2 := int(seam(g, pos)["cy"])
			var d2 := 0 if fu == 1 else 3
			var gr := KitArt.c("grey", 3)
			draw_rect(Rect2(KitSlots.TBX0 - 3 - d2, cy2 - 2 - d2, 2, 1), gr)
			draw_rect(Rect2(KitSlots.TBX1 + 2 + d2, cy2 - 1 + d2, 2, 1), gr)


## M83: the bend overlay of bay `i`'s lines for a widget offset `dy` (null: nothing bends).
func _bend_tex(i: int, m: CardModule, dy: int) -> Texture2D:
	var oc := m.state >= CardModule.OVERCLOCKED
	var s := clampi(dy, -KitSlots.BEND_UP, 0 if oc else KitSlots.BEND_DN)
	if s == 0:
		return null
	var f := 0
	if oc and not SaveGame.reduce_flashing():
		f = posmod(floori(Time.get_ticks_msec() / 125.0) + i * 3, 12)   # the tubes' frame (wires_tex)
	var h := height
	var id := m.id
	var tag := m.tag
	var st := m.state
	return KitArt.tex_of("bend|%d|%d|%s|%d|%d|%d|%d|%d" % [h, i, id, st, s, f, KitTower.units, KitTower.pitch], func() -> KitBuf: return bend_strip(h, i, id, tag, st, s, f))


## M83: bay `i`'s lines as drawn at home (the board, its lit traces, its jumper wires or its tubes
## at frame `f`), bent for an offset `s` (KitSlots.bend: only the pixels that change).
static func bend_strip(h: int, i: int, id: String, tag: String, state: int, s: int, f: int) -> KitBuf:
	if not _base_memo.has(_base_key(h)):
		_base_memo[_base_key(h)] = KitTower.base(h)
	var wy := KitTower.unit_y(i)
	var y0 := wy - KitSlots.BEND_TOP
	var x0 := KitSlots.BEND_X0
	var src := KitBuf.new(KitSlots.BEND_W, KitSlots.BEND_H)
	src.blit(_base_memo[_base_key(h)], -x0, -y0)
	if state == CardModule.ONE:
		var c: Color = KitStates.hue_ramp(id, tag)[3]
		var bay := KitTower.bay_rect(i)
		var ex := KitTower.UX + KitCard.WW - 1
		for k in 3:
			var tx := bay.position.x + 6 + k * 7
			var ty := wy + 12 - k * 4
			src.rect(ex - x0, ty - y0, tx - ex, 1, c).rect(tx - x0, ty - y0, 1, wy + 16 - ty, c)
	elif state <= CardModule.PROTOTYPE:
		# M97 (owner 2026-12-09: a snapped prototype's jumper wires were chopped into stray blocks): the
		# curved wires do not bend like traces; they are drawn again from the moved widget's edge.
		src.blit(KitStates.jumpers(i % 2), KitStates.WIRES_AT.x - x0, KitStates.WIRES_AT.y + wy - y0)
		var dst := KitBuf.new(KitSlots.BEND_W, KitSlots.BEND_H)
		dst.blit(_base_memo[_base_key(h)], -x0, -y0)
		dst.blit(KitStates.jumpers(i % 2, s), KitStates.WIRES_AT.x - x0, KitStates.WIRES_AT.y + wy - y0)
		var out := KitBuf.new(src.w, src.h)
		for y in src.h:
			for x in src.w:
				if dst.at(x, y).to_rgba32() != src.at(x, y).to_rgba32():
					out.put(x, y, dst.at(x, y))
		return out
	else:
		src.blit(KitStates.tubes(id, f), KitStates.WIRES_AT.x - x0, KitStates.WIRES_AT.y + wy - y0)
	return KitSlots.bend(src, state >= CardModule.OVERCLOCKED, s)


## M99.1: over the gap's teeth, centred on the seam (open or meshed).
func _draw_conduit(t: float, pos: Array[int]) -> void:
	var g := conduit_gap()
	if not conduit_shown(g):
		return
	var plain := SaveGame.reduce_flashing()
	var lit := -1 if plain else int(t * 8.0) % 3
	var flash := not plain and _now() - _evo_at < int(EVO_FLASH * 1000.0)
	draw_texture(KitArt.tex_of("conduit|%d|%d" % [lit, int(flash)], func() -> KitBuf: return KitSlots.conduit(lit, flash)),
			Vector2(KitSlots.CONDUIT_X, int(seam(g, pos)["cy"]) - floori(KitSlots.GAP_H / 2.0)))
	_hot = _hot or flash


## The swap preview while a chip is held over another bay (the tower does not move until the drop):
## M83: a lime ghost of the 5-row seam that would form, centred between the open teeth, a red X
## over a seam that would break, an amber border on each widget that would lose a link (the held
## chip's widget too, where it is), the red dashed edge of a full-card offer's target.
func _draw_hint(pos: Array[int]) -> void:
	if lift.is_empty() or (hint.is_empty() and replace_bay < 0):
		return
	var gh := KitArt.tex_of("slot_ghost", func() -> KitBuf: return KitSlots.ghost())
	var cr := KitArt.tex_of("slot_crack", func() -> KitBuf: return KitSlots.crack())
	for g: int in hint.get("link", []):
		draw_texture(gh, Vector2(KitSlots.TBX0, int(seam(g, pos)["cy"]) - 3))
	for g: int in hint.get("break", []):
		draw_texture(cr, Vector2(28, int(seam(g, pos)["cy"]) - 4))
	for b: int in hint.get("lose", []):
		_border_at(unit_at(b) + Vector2(0, pos[b]), KitArt.c("orange", 3))
	if replace_bay >= 0:
		_dashed_at(unit_at(replace_bay) + Vector2(0, pos[replace_bay]), KitArt.c("red", 3))


## A combo firing (M83): the light bleeds 1 px onto the source's frame edge facing the seam while its
## teeth are bright, then the target's white border.
func _draw_fires(pos: Array[int]) -> void:
	for g: int in _fires.keys():
		if _fire_since(g) >= maxf(FIRE_LIT + FIRE_BORDER, FIRE_PLAIN):
			_fires.erase(g)
			continue
		_hot = true
		var lit := fire_lit(g)
		if (lit == 1 or lit == 2) and not SaveGame.reduce_flashing() and gap_state(g) == "lit":
			var sb := g if bool(_fires[g]["down"]) else g + 1
			_edge_line(sb, pos[sb], sb == g, KitArt.c(String(_fires[g]["col"]), 3))
		var b := border_bay(g)
		if b >= 0 and _resting(b) and b != int(lift.get("bay", -1)):
			_border_at(unit_at(b) + Vector2(0, pos[b]), Color.WHITE)


## M83: a name tag, cached: outside the tower (pointer at TAG_X) or over it (in a fight).
func _tag_tex(name: String, col: Color, struck: bool, out: bool) -> Texture2D:
	return KitArt.tex_of("slot_tag2|%s|%s|%d|%d" % [name, col.to_html(), int(struck), int(out)], func() -> KitBuf: return KitSlots.tag(name, col, struck, out))


## M83: the swap preview's names, outside the tower beside their seams: lime "+ NAME" for a combo
## the drop would form, red struck "- NAME" for one it would lose.
func _draw_preview_tags(pos: Array[int]) -> void:
	if lift.is_empty() or hint_names.is_empty():
		return
	for kind: String in ["gain", "lose"]:
		var by: Dictionary = hint_names.get(kind, {})
		for g: int in by:
			if g < 0 or g >= gap_count():
				continue
			var cy := int(seam(g, pos)["cy"])
			var gain := kind == "gain"
			# M89: a boost's readout ("+15% FIRE RATE") sits under its tag; lines stack upward.
			var lines: Array[String] = []
			for n: String in by[g]:
				var row := CardCombos.boost_row(n)
				if row.size() > 0:
					lines.append(String(row[4]))
				lines.append(("+ " if gain else "- ") + n)
			for j in lines.size():
				draw_texture(_tag_tex(lines[j], KitArt.c("lime", 3) if gain else KitArt.c("red", 3), not gain, true),
						Vector2(KitSlots.TAG_X, cy - 6 - (KitSlots.GAP_H + 1) * j))


## M94.2 (owner 2026-12-07): the mouse on a meshed seam shows no name tags any more (the combo and
## its stat are in the buff bar, top left). `hover_gap` is still kept for the seam's own look.
