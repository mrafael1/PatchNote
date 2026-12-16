class_name CardModule
extends RefCounted
## M71b (PLAN 0.16): a module of the Game Card: one mechanic, one widget on the tower, one chip
## in its bay, one tag. A module does nothing until it is slotted (GameCard.slot_in calls
## on_slot) and stops doing it when ejected (on_eject). The rule of an eject: what the module
## GAVE stays (ranks, weapons, hearts), what it DOES stops. Everything here is a no-op; a module
## overrides the hooks it needs.

var id := ""
var tag := ""
var title := ""
var game: CardGame          ## the run it is slotted in
var slot := -1              ## its bay, 0..3 (-1: not slotted)
var seq := 0                ## M73: the order it was slotted in (M78a: the hooks' order, GameCard.each)
## M74 (owner 2026-12-03): its state: PROTOTYPE as found, offered or sold, "1.0" after one
## upgrade, OVERCLOCKED after two. It lives on the module and survives an eject (the chip on
## the floor keeps it: GameCard.out_state, CardGame.dropped).
const PROTOTYPE := 0
const ONE := 1
const OVERCLOCKED := 2
const STATE_NAMES: Array[String] = ["PROTOTYPE", "1.0", "OVERCLOCKED"]
## M99.1 (owner 2026-12-09): the state it owns (found, offered, sold, upgraded): what an eject,
## the floor chip, the armory and the upgrade offers read (maxed()).
var base_state := PROTOTYPE
## M99.1: Evolve overclocked right above it lifts it one state while it stays there (0 or 1;
## mod_evolve.gd). Nothing keeps it: an eject or a move away drops it (GameCard.eject).
var lift := 0
## What it does now: its own state plus Evolve's lift (overclocked at most). Setting it sets the
## state it owns.
var state: int:
	get:
		return mini(OVERCLOCKED, base_state + lift)
	set(v):
		base_state = v


## One state up (false when it is overclocked already). A slotted module re-applies its effect.
## M99.1: the state it owns goes up (a lifted chip can still be upgraded).
func upgrade() -> bool:
	if maxed():
		return false
	var was := state
	base_state += 1
	if game != null and slot >= 0 and state != was:
		on_state_changed()
	return true


## M99.1: no upgrade left: the state it owns is overclocked (a lift does not count).
func maxed() -> bool:
	return base_state >= OVERCLOCKED


## M99.1: Evolve's lift on or off (`n` 0 or 1); a slotted module re-applies its effect when its
## state changed. False when nothing changed.
func set_lift(n: int) -> bool:
	if n == lift:
		return false
	var was := state
	lift = n
	if game != null and slot >= 0 and state != was:
		on_state_changed()
	return true


## M89.3 (owner 2026-12-06): an armory upgrade takes the chip out of its bay and gives it back one
## state up; what the module was building (the Bank's balance, Level-up's bar, the Booster's stack)
## goes with it instead of starting again. carry() runs just before that eject and empties what the
## eject would otherwise pay out or drop; restore() gets its Dictionary after the chip is slotted
## again (GameCard.carried). A module that builds nothing keeps the defaults.
func carry() -> Dictionary:
	return {}


func restore(_d: Dictionary) -> void:
	pass


## Its state changed while it is slotted: what it does now follows the new state.
func on_state_changed() -> void:
	pass


func on_slot() -> void:
	pass


func on_eject() -> void:
	pass


## M145.2: its bay went offline (on: a Kernel Jammer, ROOT; GameCard.knock_offline) or came back
## (off: GameCard.restore). No tick runs while it is offline, so an effect that only its tick ends
## (Slow motion's slow, Transform's form) ends here.
func on_offline(_on: bool) -> void:
	pass


## M145.2: in beast form from 1.0 the dash key is Transform's leap (Transform.take_keys): a module on
## the dash key (Teleport, Grapple, Slow motion, Trace) leaves the press alone.
func dash_eaten() -> bool:
	if game == null or game.card == null:
		return false
	var t := game.card.module("transform")
	return t != null and t.state >= ONE and bool(t.call(&"in_form"))


## M78a: the player moved units between bays (GameCard.move; `slot` is this module's bay now,
## maybe a new one). Every slotted module hears it. Not an eject: everything it holds stays.
func on_moved() -> void:
	pass


## A room was entered (its enemies are on their way in).
func on_room_entered(_room: StageRoom) -> void:
	pass


func on_room_cleared(_room: StageRoom) -> void:
	pass


func on_enemy_spawned(_enemy: Node) -> void:
	pass


## The player killed an enemy.
func on_kill(_enemy: Node, _info: DamageInfo) -> void:
	pass


## M73: an enemy died, whoever killed it (a bomb that blew itself up too).
func on_enemy_died(_enemy: Node) -> void:
	pass


## An action was pressed this tick (&"open_pack", &"reload", &"interact").
func on_action(_action: StringName) -> void:
	pass


## One physics tick of unpaused play.
func tick(_delta: float) -> void:
	pass


## M75: a player's shot left (a gun's: CardGame._on_shot, after its bullet mods).
func on_shot(_shot: Node2D) -> void:
	pass


## M75: a player's shot hit `target` at `pos` (world px).
func on_shot_hit(_shot: Node, _target: Node, _pos: Vector2) -> void:
	pass


## M75: a hit is about to land on the player: true stops it whole (Flask's shield, Bank's
## Ranter). Asked in slot-in order (M78a); the first that takes it ends the question.
func guard_hit(_info: DamageInfo) -> bool:
	return false


## M75: the wallet gained `n` bits (any source: pickups, bounties, the par, a core).
func on_bits(_n: int) -> void:
	pass


## True for a module that takes the dash's place (the dash is locked while it is slotted).
func replaces_dash() -> bool:
	return false


## What its widget shows now (KitCard.widget reads it). Plain values only.
func widget_state() -> Dictionary:
	return {}


## M77d: Evolve overclocked evolved this module (M78a: its widget wears the lime corner fold,
## Tower reads the meta): it gains its own extra (each module's on_evolved and the code that
## asks evolved()).
func evolved() -> bool:
	return has_meta(&"card_evolved")


## M77d: Evolve turns this module's evolution on or off (an eject of Evolve takes it off).
func set_evolved(on: bool) -> void:
	if on == evolved():
		return
	if on:
		set_meta(&"card_evolved", true)
	else:
		remove_meta(&"card_evolved")
	if game != null and slot >= 0:
		on_evolved(on)


## M77d: its evolution started (true) or stopped (false) while it is slotted.
func on_evolved(_on: bool) -> void:
	pass


## M77d: a small readable sign that its evolution's extra just fired at `at` (world px; INF: over
## the player): CardGame.evo_sign (a lime ring and a glint; at most one every
## Tuning.card_evo_sign_s per module; nothing under reduce_flashing).
func evo_sign(at := Vector2.INF) -> void:
	if game != null:
		game.evo_sign(self, at)
