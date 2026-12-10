extends CardModule
## LEVEL-UP (FORGE): enemies drop gems, gems fill the XP bar (the Auto path's Gems and
## LevelMeter). M74 (owner 2026-12-03): it is the ONLY source of weapon ranks in the run, and a
## level is no choice any more: no panel, no pause. Each level ranks up one held gun under the
## cap at once; when every held gun is at the cap it gives a heart (then +damage once the hearts
## reach Tuning.card_hearts_cap). A small pop flies from this widget to the weapon's card.
## Ejected: no more gems or levels; the ranks, hearts and damage it gave stay.
## States: PROTOTYPE a random held gun under the cap (RunState.pick_rng, slots in index order);
## 1.0 the gun in hand (the other one if that is maxed); OVERCLOCKED as 1.0.
## M74f (owner 2026-12-03): the state is the rank cap. Without Level-up nothing ranks (rank 1);
## PROTOTYPE up to Tuning.card_level_cap_proto (3), 1.0 up to Tuning.card_rank_cap (5),
## OVERCLOCKED one more (6), and rank 6 unlocks the gun's new mechanic (CardRankSix). The rule
## of an eject or a lower cap: a rank already given stays, with all it does (what a module GAVE
## stays); the cap only stops new levels. "Every held gun at the cap: a heart" uses the state's cap.
## M75 (owner, M74f play): the reward past the ranks is bonus max health, capped by the state:
## once every held gun is at the cap, a level gives +1 max heart, filled, up to
## Tuning.card_level_hearts (1 / 2 / 3) for the run (CardGame.level_hearts, kept through an
## eject); past that a level heals a heart when one is missing, else gives nothing. No +damage.
## The weapon card shows only the state's cells (3 / 5 / 6), no padlocked extras.
## M77d EVOLVED (Evolve overclocked): every level ALSO gives Tuning.card_evo_level_hearts max
## heart (filled), with no cap (not counted in level_hearts, past card_hearts_cap); a small lime
## sign over the player. Ejected: the hearts given stay.
## M77f (owner playtest 2026-12-04): a level needs Tuning.card_level_xp_mult times the Auto path's
## gems. When nothing can be levelled (every held gun at the cap, the state's bonus hearts given)
## the level is BLOCKED: the bar holds full and dims with a small lock, gems add nothing, and the
## held level is given as soon as something can level (a new gun, a higher cap). No heal-on-level
## any more. A heart level shows a heart with an up arrow over the "LVL UP" beat.
## M78b STEP MODE (with Slow motion and Anticipation in a run): every level also gives Slow motion
## Tuning.card_step_turns free turns (the spark runs from this module along the run).

const Gems := preload("res://paths/auto/gems.gd")
const LevelMeter := preload("res://paths/auto/level_meter.gd")

var meter: RefCounted
var waiting := 0            ## levels reached and not given yet (given at the next tick)
var picks := 0              ## levels given
var last := {}              ## what the last level gave: {kind: "upgrade" / "hp" / "heal" / "none", slot, rank}
var flash_at := -100000     ## msec: a level was given (the bar's flourish)
var evo_hearts := 0         ## M77d: max hearts the evolution gave
var _gems: Node


func on_slot() -> void:
	meter = LevelMeter.new()
	var def: PathDef = PathDB.get_def(&"auto").duplicate()
	def.threshold_mult = Tuning.card_level_xp_mult
	meter.def = def
	meter.on_level = func() -> void: waiting += 1
	_gems = Gems.new()
	_gems.name = "CardGems"
	_gems.gem_taken.connect(_on_gem)
	game.add_child(_gems)
	_cap()


func on_eject() -> void:
	if is_instance_valid(_gems):
		_gems.queue_free()
	_gems = null
	meter = null
	waiting = 0
	if is_instance_valid(game.player):
		game.loadout().rank_cap = Tuning.card_rank_cap


## M89.3: an armory upgrade keeps the bar (its level and gems) and the levels still owed.
func carry() -> Dictionary:
	var d := {"waiting": waiting, "picks": picks, "evo_hearts": evo_hearts, "xp_frac": _xp_frac}
	if meter != null:
		d["gems"] = meter.gems
		d["level"] = meter.level
	return d


func restore(d: Dictionary) -> void:
	waiting = int(d.get("waiting", 0))
	picks = int(d.get("picks", 0))
	evo_hearts = int(d.get("evo_hearts", 0))
	_xp_frac = float(d.get("xp_frac", 0.0))
	if meter != null and d.has("level"):
		meter.gems = int(d["gems"])
		meter.level = int(d["level"])


func on_state_changed() -> void:
	_cap()


## The rank cap while it is slotted: its state's.
func _cap() -> void:
	game.loadout().rank_cap = cap_of(state)


## The rank cap at state `st` (M74f: 3 / 5 / 6).
static func cap_of(st: int) -> int:
	if st <= PROTOTYPE:
		return Tuning.card_level_cap_proto
	return Tuning.card_rank_cap + (Tuning.card_level_cap_bonus if st >= OVERCLOCKED else 0)


## M89 GROWTH SPURT (Level-up snapped to Evolve): a share of each gem, carried until it makes one more.
var _xp_frac := 0.0


func _on_gem(value: int) -> void:
	if meter != null and not blocked():
		_xp_frac += value * game.card.boost("xp")
		var extra := floori(_xp_frac)
		_xp_frac -= extra
		meter.add(value + extra)


## M77f: something can be levelled now: a held gun under the cap, or a bonus heart left.
func can_level() -> bool:
	if not is_instance_valid(game.player):
		return false
	if not open_slots().is_empty():
		return true
	var h := Component.find(game.player, Health) as Health
	return h != null and game.level_hearts < hearts_of(state) and h.base_max_hp < float(Tuning.card_hearts_cap)


## M77f: a level waits and nothing can take it: the bar holds full.
func blocked() -> bool:
	return waiting > 0 and not can_level()


func tick(_delta: float) -> void:
	while waiting > 0 and can_level():
		waiting -= 1
		level_now()


## The held slots a level may rank up (under the cap), in index order.
func open_slots() -> Array[int]:
	var lo := game.loadout()
	var out: Array[int] = []
	for i in lo.slots.size():
		# M113.3 (owner 2026-12-10: overclocked "upgrades the other weapon first even with katana
		# held"): the blade ranks to 6 as any gun (M108 stopped it at 5 for want of a rank-6
		# mechanic; since M104 rank 6 is numbers only, for every gun).
		var top := lo.rank_cap
		if top <= 0 or lo.slots[i].rank < top:
			out.append(i)
	return out


## The bonus max hearts levels may give at state `st` (M75: 1 / 2 / 3).
static func hearts_of(st: int) -> int:
	return int(Tuning.card_level_hearts[clampi(st, 0, 2)])


## One level, given now: a rank for one held gun under the cap (which one: the state), else a
## bonus max heart (up to the state's), else a heal. Returns what it gave.
func level_now() -> Dictionary:
	var lo := game.loadout()
	picks += 1
	var slow := game.card.module("slow_motion")
	if slow != null and game.card.has_combo(CardCombos.STEP_MODE):
		slow.call(&"add_turns", Tuning.card_step_turns)
		game.combo_fired(CardCombos.STEP_MODE, id)
	if evolved() and is_instance_valid(game.player):
		for i in Tuning.card_evo_level_hearts:
			game.gain_heart()
		evo_hearts += Tuning.card_evo_level_hearts
		evo_sign()
	flash_at = Time.get_ticks_msec()
	var open := open_slots()
	if not open.is_empty():
		var i := open[0]
		if state == PROTOTYPE:
			i = open[RunState.pick_rng.randi_range(0, open.size() - 1)]
		elif lo.active in open:
			i = lo.active
		lo.upgrade(lo.slots[i].def.id)
		last = {"kind": "upgrade", "slot": i, "rank": lo.slots[i].rank}
		game.level_fx(slot, i, lo.slots[i].rank >= CardRankSix.RANK)
		return last
	var h := Component.find(game.player, Health) as Health
	if h != null and game.level_hearts < hearts_of(state) and h.base_max_hp < float(Tuning.card_hearts_cap):
		game.level_hearts += 1
		game.gain_heart()
		last = {"kind": "hp"}
		game.level_fx(slot, -1, false, true)
		return last
	last = {"kind": "none"}   # M77f: the tick never gives a blocked level; no heal any more
	game.level_fx(slot, -1)
	return last


func widget_state() -> Dictionary:
	var stuck := blocked()
	return {"xp": 1.0 if stuck else (meter.progress() if meter != null else 0.0), "lv": meter.level if meter != null else 1, "pips": waiting,
		"flash": Time.get_ticks_msec() - flash_at < 300, "blocked": stuck,
		# M82 (v17): the widget shows the state's rank cap and bonus hearts.
		"cap": cap_of(state), "hearts": Tuning.card_level_hearts[clampi(state, 0, Tuning.card_level_hearts.size() - 1)]}
