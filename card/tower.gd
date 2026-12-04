class_name Tower
extends Node2D
## M71a / M71b (PLAN 0.16): the machine's left tower on screen (art px; the game scales this
## node): the kit's fixed tower art, the live board's lights, the two weapon cards read from the
## player's Loadout, and the Game Card: each slotted module's live widget on its mount, its
## chip in its bay, its traces lit in its tag's colour, the gold pair link and its "x2" tab
## between two modules of one tag.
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
##   0.55 - 1.00  PULSE  a pulse in the tag's colour runs down the rail
##   0.92 - 1.11  PAIR   if it made a pair: the rail links, then the "x2" tab stamps in
## The eject is the mirror, 0.35 s: the widget powers down and folds, the chip pops out and
## tumbles off with three sparks; after a swap the install starts when it ends.
## Under reduce_flashing: the chip slides to its bay in 0.2 s and the widget fades in over 0.2 s;
## no shake, no sparks, no blink, no pulse.

signal seated(index: int, id: String)

const FLY := 0.28
const SPARKS_END := 0.46
const TRACE_AT := 0.30
const FRAME_AT := 0.50
const PANELS_AT := 0.60
const BLINK_AT := 0.84
const SWEEP_AT := 0.86
const SWEEP_END := 1.12
const PULSE_AT := 0.55
const PULSE_END := 1.0
const PAIR_AT := 0.92
const TAB_AT := 1.05
const IN_TIME := 1.15
const OUT_TIME := 0.35
const PLAIN_FLY := 0.2
const PLAIN_TIME := 0.4
const SHAKE := 0.12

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
## M71b.1: the offered module while the player stands by its chip ("" none): the bay it would
## take is lit and its widget shows dimmed there (a full card: every bay could give way).
var preview := "":
	set(v):
		if v != preview:
			preview = v
			queue_redraw()
## Where the next slotted chip flies from (art px; ZERO: from just beside its bay).
var fly_from := Vector2.ZERO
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
## `replace_on`: a new weapon asks for a slot (both cards blink in brackets). `hot_opt`: the
## card under the cursor (0 / 1). (M74: a level is no choice any more: no level options here.)
var replace_on := false
var hot_opt := -1
var _state_at := {}      ## M74: bay -> msec its module changed state
var _rank_at := {}       ## M74: slot -> msec its new rank cell starts to blink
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
	_base = KitArt.tex_of("tower|base|%d" % height, func() -> KitBuf: return KitTower.base(height))


## The parts a test can ask for: the weapon card slots and the four bays.
func card_count() -> int:
	return KitTower.CARD_X.size()


func bay_count() -> int:
	return KitTower.UNITS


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
	return {"id": String(w.def.id), "active": i == loadout.active, "rank": w.rank, "pips": pips,
		"open": maxi(open, w.rank), "maxed": w.rank >= cap, "six": CardRankSix.has(w),
		"rounds": w.mag_left if w.has_magazine() else 0, "max_rounds": w.magazine(), "mods": mods, "endless": w.card_endless,
		"look": CardGuns.look_of(w), "rarity": CardGuns.tier(String(w.def.id)), "evo": CardGuns.evolved(w)}   # M77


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
	for i in KitTower.UNITS:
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
	var shaking := _now() < _shake_until
	position = Vector2([1, -1, 0, 1][int(_now() / 30.0) % 4], [0, 1, -1, 0][int(_now() / 30.0) % 4]) if shaking else Vector2.ZERO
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
	for i in mini(game_card.size(), KitTower.UNITS):
		_draw_unit(i, t)
	for p: Array in game_card.pairs():
		if maxi(p[0], p[1]) >= KitTower.UNITS:
			continue
		_draw_pair(p, t)
	# Above everything: the chips in the air.
	for i: int in _anims.keys():
		_draw_flight(i)


func _draw_pair(p: Array, t: float) -> void:
	# A pair just made waits for its install, then links and stamps.
	var since := minf(_since(p[0]), _since(p[1]))
	var plain := bool(_anims.get(p[0], {}).get("plain", false)) or bool(_anims.get(p[1], {}).get("plain", false))
	if plain:
		since = IN_TIME if since >= PLAIN_TIME else -1.0
	if since < PAIR_AT:
		return
	var ya := KitTower.unit_y(p[0])
	var yb := KitTower.unit_y(p[1])
	var grow := clampf((since - PAIR_AT) / (TAB_AT - PAIR_AT), 0.0, 1.0)
	var cut := ya + 27 + (yb + 35 - ya - 27) * grow
	for q: Array in KitCard.pair_rects(ya, yb, t):
		var h := minf(q[3], cut - q[1])
		if h > 0.0:
			draw_rect(Rect2(q[0], q[1], q[2], h), q[4])
	if since < TAB_AT:
		return
	var lit := int(t * 4.0) % 2 == 1 or since < IN_TIME
	var tab := KitArt.tex_of("pair_tab|%d" % int(lit), func() -> KitBuf: return KitCard.pair_tab(lit))
	var drop := -4 if since < TAB_AT + 0.03 else (1 if since < TAB_AT + 0.06 else 0)
	draw_texture(tab, Vector2(82, ya + 48 + drop))
	if since >= TAB_AT + 0.03 and since < TAB_AT + 0.06:
		draw_rect(Rect2(80, ya + 47, 20, 1), Color.WHITE)
		draw_rect(Rect2(80, ya + 61, 20, 1), Color.WHITE)


## M75 (owner, from the M74f captures): bullet-mod tile `j`'s place on a weapon card's face: the
## window's bottom-right corner, right to left (in the top-right corner it covered the barrel).
static func mod_tile_at(j: int) -> Vector2:
	return Vector2(KitTower.CARD_W - 12 - j * 10, KitTower.CARD_H - 29)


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
						face + mod_tile_at(j))
			# M75 (Quick-draw): the holstered gun's charge ring, in its window's bottom-left corner
			# (the mod tiles hold the bottom-right; the top corners cover the barrel or the stock).
			var qd := game_card.module("quick_draw") if game_card != null else null
			if qd != null and not active:
				var fr := float(qd.call(&"ring_of", i))
				var full := fr >= 1.0
				var shine := int(t * 4.0) % 2 if full and not SaveGame.reduce_flashing() else 0
				draw_texture(KitArt.tex_of("qd_ring|%d|%d|%d" % [roundi(fr * 12.0), int(full), shine], func() -> KitBuf: return KitMods2.qd_ring(fr, full, shine)),
						face + Vector2(2, 17))
			if bool(c.get("endless", false)):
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


func _draw_unit(i: int, t: float) -> void:
	var m := game_card.at(i)
	var a: Dictionary = _anims.get(i, {})
	var mount := KitTower.mount_rect(i)
	var bay := KitTower.bay_rect(i)
	var bay_at_px := Vector2(bay.position - KitCard.BAY_PAD)
	var mark := ""
	if swap_on:
		mark = "hl" if i == swap_sel else "swap"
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
			draw_texture(KitArt.tex_of("ghost|%s" % pid, func() -> KitBuf: return KitCard.widget_off(pid, {}, false)), Vector2(mount.position))
			draw_texture(_bay_tex(pid, CardModules.tag_of(pid), i, 4 if blink else 5, "hl", blink), bay_at_px)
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
				Vector2(mount.position))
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
	draw_texture(KitArt.tex_of("statepips|%d|%d" % [st, int(pips_lit)], func() -> KitBuf: return KitCard.state_pips(st, pips_lit)),
			Vector2(bay.position.x + 1, bay.end.y + 2))
	if state_flashing(i):
		_hot = true
	if not plain and since < SPARKS_END:
		var u := (since - FLY) / (SPARKS_END - FLY)
		for s in 6:
			var dir := Vector2([-7, -4, -1, 2, 5, 8][s], [-9, -13, -11, -14, -10, -8][s])
			var p := Vector2(bay.position) + Vector2(4 + s * 4, 26) + dir * u + Vector2(0, 16.0 * u * u)
			draw_rect(Rect2(p.round(), Vector2(2, 2) if u < 0.5 else Vector2(1, 1)), Color.WHITE if s % 2 == 0 else ramp[4])
	# Its three traces, lighting one after the other from the bay to the mount.
	for k in (0 if wires else 3):
		var tx := 67 + 6 + k * 7
		var ty := wy + 12 - k * 4
		var up := wy + 16 - ty
		var length := up + (tx - 64)
		var lit := 1.0 if plain else clampf((since - TRACE_AT - k * 0.07) / 0.12, 0.0, 1.0)
		var n := roundi(length * lit)
		if n <= 0:
			continue
		var n_up := mini(n, up)
		draw_rect(Rect2(tx, wy + 16 - n_up, 1, n_up), col)
		if n > up:
			draw_rect(Rect2(tx - (n - up), ty, n - up, 1), col)
		if lit < 1.0:
			var head := Vector2(tx, wy + 16 - n_up) if n <= up else Vector2(tx - (n - up), ty)
			draw_rect(Rect2(head - Vector2(1, 1), Vector2(3, 3)), Color.WHITE)
		else:
			var ph := (int(t * 14.0) + k * 9) % (length + 10)
			if ph < up:
				draw_rect(Rect2(tx, wy + 15 - ph, 1, 2), Color.WHITE)
			elif ph < length:
				draw_rect(Rect2(tx - (ph - up) - 1, ty, 2, 1), Color.WHITE)
	# A pulse in the tag's colour runs down the rail.
	if not plain and since >= PULSE_AT and since < PULSE_END:
		var u3 := (since - PULSE_AT) / (PULSE_END - PULSE_AT)
		var py := wy + 30 + (height - wy - 40) * u3
		draw_rect(Rect2(95, py, 2, 7), col)
		draw_rect(Rect2(95, py + 5, 2, 2), Color.WHITE)
	# The widget.
	var lose := swap_on and i == swap_sel
	var state := m.widget_state()
	if not plain and since >= SWEEP_AT and since < SWEEP_END:
		state = KitCard.sweep_state(m.id, state, (since - SWEEP_AT) / (SWEEP_END - SWEEP_AT))
	var anim := not SaveGame.reduce_flashing()
	var buf := KitCard.widget_off(m.id, state, true, m.state) if lose else KitCard.widget(m.id, state, t, m.state, anim)
	while _widgets.size() <= i:
		_widgets.append(null)
	if _widgets[i] == null:
		_widgets[i] = ImageTexture.create_from_image(buf.img)
	else:
		_widgets[i].update(buf.img)
	var at := Vector2(mount.position)
	if m.state >= CardModule.OVERCLOCKED and (plain or since >= BLINK_AT):
		# M74c: the overclocked widget's ink ring and short shadow.
		draw_texture(KitArt.tex_of("oc_case", func() -> KitBuf: return KitStates.oc_case()), at - Vector2.ONE)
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
	if m.has_meta(&"card_evolved"):
		# M77 (Evolve overclocked): the evolved module's widget wears an "EVOLVED" tab on its top edge.
		# M77d review: from x = WW - 20, right of the board's "0.1" tape label (x 25..43 of the gap
		# above bay 2), which a tab at WW - 34 covered when two stacked widgets were evolved.
		draw_texture(KitArt.tex_of("evolved_tab", func() -> KitBuf: return KitForge.evolved_tab()), at + Vector2(KitCard.WW - 20, -4))
