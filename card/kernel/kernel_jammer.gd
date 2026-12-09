extends KernelFoe
## M81a JAMMER (`jammer`; v15 4.3.3): a tall tripod antenna that keeps its distance (it floats: the
## gravity bug does not pull it). When the player is within Tuning.kernel_jammer_range and in sight
## it charges (Tuning.kernel_jammer_charge x kernel_tell): a thin red dashed beam reaches for the
## player and the targeted bay on the tower flashes red (GameCard.jam_target). If the beam
## completes, that module is OFFLINE while the beam holds (GameCard.knock_offline, up to
## Tuning.kernel_jammer_hold; an overclocked chip resists, x card_offline_oc). Breaking line of
## sight or range, or killing it, reconnects the module at once. The target is the lowest bay that
## holds a module (GameCard.lowest_online); an empty card is ignored; one module offline at a time.
## M103 (owner 2026-12-09: it should not have to come close; it switches on as the player enters the
## room): it spawns in BOOT (Tuning.kernel_jammer_boot: radio rings rise from its dish, its lamp
## blinks), then charges at once from anywhere in the room (kernel_jammer_range is room-wide) while
## the player is in sight.
## Fixed cycles: no draws.

enum Jam { ROAM, CHARGE, HOLD, REST, BOOT }   # M103: BOOT last (tests set ROAM = 0)

var jam: Jam = Jam.BOOT
var target := -1                     ## the bay it reaches for / holds (-1 none)
var charges := 0                     ## beams started (tests)
var jams := 0                        ## modules it knocked offline (tests)
var _held: CardModule = null
var _left := 0.0


func _init() -> void:
	heap_kind = "jammer"
	card_look = "jammer"
	floats = true


func _ready() -> void:
	super()
	_left = Tuning.kernel_jammer_boot   # M103: it boots as the room starts, then reaches at once
	health.died.connect(func(_info: DamageInfo) -> void: _let_go())   # killed: the module reconnects at once


func _exit_tree() -> void:
	_let_go()


## The beam drops: the module it holds comes back at once; the bay stops flashing.
func _let_go() -> void:
	var g := game_of()
	if g != null and g.card != null:
		if _held != null and _held.slot >= 0:
			g.card.restore(_held.slot)
		if g.card.jam_target == target:
			g.card.jam_target = -1
	_held = null


func _reach_ok(p: Node2D) -> bool:
	return p != null and global_position.distance_to(p.global_position) <= Tuning.kernel_jammer_range \
			and in_sight(global_position, p.global_position)


func _attack_step(delta: float, to_player: Vector2, distance: float) -> bool:
	var p := body()
	var g := game_of()
	var card: GameCard = g.card if g != null else null
	_left -= delta
	match jam:
		Jam.BOOT:
			mover.wish = Vector2.ZERO
			if _left <= 0.0:
				jam = Jam.ROAM
				_left = 0.0
		Jam.ROAM:
			keep_off(to_player, distance, Tuning.kernel_jammer_keep, Tuning.kernel_jammer_speed)   # M103: its own distance (the range is room-wide)
			if card != null and _left <= 0.0 and _reach_ok(p) and card.offline.is_empty():
				target = card.lowest_online()
				if target >= 0:
					jam = Jam.CHARGE
					charges += 1
					_left = ktell(Tuning.kernel_jammer_charge)
					card.jam_target = target
		Jam.CHARGE:
			mover.wish = Vector2.ZERO
			visual.telegraph = clampf(1.0 - _left / maxf(ktell(Tuning.kernel_jammer_charge), 0.001), 0.05, 1.0)
			if not _reach_ok(p) or card == null or card.at(target) == null:
				_rest()
			elif _left <= 0.0:
				visual.telegraph = 0.0
				var m := card.at(target)
				if card.knock_offline(target, Tuning.kernel_jammer_hold):
					_held = m
					jams += 1
					jam = Jam.HOLD
					card.jam_target = -1
				else:
					_rest()
		Jam.HOLD:
			mover.wish = Vector2.ZERO
			if _held == null or _held.slot < 0 or card == null or not card.is_offline(_held.slot) or not _reach_ok(p):
				_rest()
	visual.rim = 0.0
	if jam == Jam.REST:
		mover.wish = Vector2.ZERO
		if _left <= 0.0:
			jam = Jam.ROAM
	return true


func _rest() -> void:
	visual.telegraph = 0.0
	_let_go()
	target = -1
	jam = Jam.REST
	_left = Tuning.kernel_jammer_rest


func heap_marks() -> Array[Dictionary]:
	var p := body()
	var tip := global_position + Vector2(0, -30)
	if jam == Jam.BOOT:
		return [{"kind": "boot", "at": tip, "u": clampf(1.0 - _left / maxf(Tuning.kernel_jammer_boot, 0.001), 0.0, 1.0)}]
	if p == null or (jam != Jam.CHARGE and jam != Jam.HOLD):
		return []
	var to := tip.lerp(p.global_position, visual.telegraph) if jam == Jam.CHARGE else p.global_position
	return [{"kind": "beam", "from": tip, "to": to, "u": 1.0 if jam == Jam.HOLD else visual.telegraph}]


## Anticipation: the beam as a lane.
func card_tells() -> Array[Dictionary]:
	var p := body()
	if p == null or jam != Jam.CHARGE:
		return []
	return [{"kind": "lane", "from": global_position, "to": p.global_position}]
