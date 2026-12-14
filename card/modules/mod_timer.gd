extends CardModule
## TIMER (RISK): each fight room has a par time (Tuning.card_timer_base seconds plus
## card_timer_per_enemy per enemy standing when the fight starts), shown on the widget and
## small in the room. The room cleared under par pays Tuning.card_timer_bits bits; over par
## nothing happens. The clock counts game time (it runs slower in slow motion). Once a room.
## Ejected: no clock; the bits stay.
## M74 states: PROTOTYPE a par pays the bits; 1.0 consecutive pars multiply the pay (the streak,
## up to Tuning.card_timer_streak_max; a par missed resets it); OVERCLOCKED a clear in under
## half the par pays double on top.
## M102: 1.0 and up, a full streak (x Tuning.card_timer_streak_max) drops a LINK CHIP by the player
## and the streak starts again; overclocked, a clear under half the par also drops a heart.
## M74f: a par beaten is a beat (CardGame.par_fx): M75 (owner): the room's clock readout (time
## left) pops over the player with a ring of sparks (a small "x3" with the multiplier at 1.0 and
## overclocked; no "PAR" text), the bits fly from it to the counter (added at once, no pickups
## on the floor any more) and the widget stamps (`stamp`). Nothing stops.
## M77d EVOLVED (Evolve overclocked): the par time is Tuning.card_evo_par_mult (25%) longer; a
## small lime sign as the clock starts. (Overclocked's "under half the par" reads the longer par.)
## M80 HIGH NOON (Quick-draw in a touching bay): each draw-shot kill adds Tuning.card_noon_par_s to
## the par while the clock runs (add_par: the par and the time left both grow).
## M129 TIME BOMB (with Teleport, card-wide): the blink's blast grows with the par left (mod_teleport.gd);
## a par beaten gives the blinks back (every charge).

var par := 0.0
var left := 0.0
var running := false
var clock := ""              ## "", "run", "won", "lost" for the room shown now (M74: it was `state`)
var streak := 0              ## consecutive pars beaten
var link_chips := 0          ## M102: LINK CHIPs full streaks dropped
var hearts := 0              ## M102: hearts the overclocked half-par clears dropped
var last_pay := 0            ## bits the last par paid
var beaten := 0
var passed := 0
var _arm := false
var added := 0.0             ## M80 HIGH NOON: par seconds the draw-shot kills added
var recharges := 0           ## M129 TIME BOMB: pars beaten that refilled the blinks
var _tag: Node2D
var _stamp_until := -1.0


func _memo() -> Dictionary:
	if not game.memo.has(id):
		game.memo[id] = {}
	return game.memo[id]


func on_slot() -> void:
	_tag = ParTag.new()
	_tag.name = "ParTag"
	(_tag as ParTag).module = self
	game.ui_add(_tag, Vector2.ZERO)
	_tag.position = game.par_tag_at   # M116.2: right of the buff bar (ParTag follows it)


## M89.3: an armory upgrade keeps the par streak.
func carry() -> Dictionary:
	return {"streak": streak, "beaten": beaten, "passed": passed}


func restore(d: Dictionary) -> void:
	streak = int(d.get("streak", 0))
	beaten = int(d.get("beaten", 0))
	passed = int(d.get("passed", 0))


func on_eject() -> void:
	if is_instance_valid(_tag):
		_tag.queue_free()
	_tag = null
	running = false


func on_room_entered(room: StageRoom) -> void:
	running = false
	clock = ""
	_arm = not room.cleared and room.kind != StageRoom.BOSS and not _memo().has(room.index)


func tick(delta: float) -> void:
	if _arm and game.enemies_left() > 0:
		# The fight starts: the par is set on what stands in the room (Swarm's too).
		_arm = false
		par = par_for(game.enemies_left())
		left = par
		if evolved():
			evo_sign()
		running = true
		clock = "run"
	elif running:
		var before := left
		left = maxf(0.0, left - delta)
		if left <= 0.0 and before > 0.0:
			passed += 1
			clock = "lost"
			running = false
			streak = 0


## M80 HIGH NOON: `s` more seconds of par (the time left too). False when no clock runs.
func add_par(s: float) -> bool:
	if not running or s <= 0.0:
		return false
	par += s
	left += s
	added += s
	return true


func on_room_cleared(room: StageRoom) -> void:
	if not running:
		return
	running = false
	clock = "won"
	beaten += 1
	streak += 1
	_memo()[room.index] = true
	last_pay = pay()
	_stamp_until = RunState.real_time() + 0.7
	game.par_fx(last_pay, text(), par_mult())
	game.reward_fx(id, last_pay)
	var tele := game.card.module("teleport")
	if tele != null and game.card.has_combo(CardCombos.TIME_BOMB):
		tele.call(&"recharge")
		recharges += 1
		game.combo_fired(CardCombos.TIME_BOMB, id)
	# M102 (owner 2026-12-09, option A): a full streak pays something you pick up: 1.0 and up, the
	# x4 streak drops a LINK CHIP by the player and the streak starts again; overclocked, a clear
	# under half the par also drops a heart.
	var near := game.player.global_position + Vector2(60, 30) if is_instance_valid(game.player) else Vector2.INF
	if state >= OVERCLOCKED and par > 0.0 and left >= par / 2.0 and near != Vector2.INF:
		hearts += 1
		game.drop_heart(near + Vector2(-120, 0))
	if state >= ONE and streak >= maxi(1, Tuning.card_timer_streak_max) and near != Vector2.INF:
		link_chips += 1
		game.drop_link_chip(near)
		streak = 0


## The par for a fight of `n` enemies (M77d: longer, evolved).
func par_for(n: int) -> float:
	var p := Tuning.card_timer_base + Tuning.card_timer_per_enemy * n
	p *= 1.0 + game.card.boost("par_time")   # M89 OVERTIME (Timer snapped to Quick-draw)
	return p * Tuning.card_evo_par_mult if evolved() else p


## The multiplier the beat shows beside the readout (1: none; 1.0 and up).
func par_mult() -> int:
	return last_pay / maxi(1, Tuning.card_timer_bits) if state >= ONE else 1


## Bits the par beaten now pays: the base, times the streak (1.0), doubled under half par
## (overclocked).
func pay() -> int:
	var n := Tuning.card_timer_bits
	if state >= ONE:
		n *= clampi(streak, 1, maxi(1, Tuning.card_timer_streak_max))
	if state >= OVERCLOCKED and par > 0.0 and left >= par / 2.0:
		n *= 2
	return n


## "m:ss" left.
func text() -> String:
	var s := ceili(left - 0.001)
	return "%d:%02d" % [mini(9, s / 60), s % 60]


func low() -> bool:
	return running and left <= Tuning.card_timer_low


func widget_state() -> Dictionary:
	return {"txt": text() if clock != "" else "0:00", "low": low(), "on": running, "won": clock == "won", "streak": streak,
		"stamp": RunState.real_time() < _stamp_until and (SaveGame.reduce_flashing() or int(RunState.real_time() * 8.0) % 2 == 0),
		"ticks": ceili(11.0 * left / par) if par > 0.0 and clock in ["run", "won"] else 0}
