extends CardModule
## BANK (LOOT, M75; the owner's design): Tuning.card_bank_share of every bits gain goes from
## the wallet into the bank (its balance on the widget; whole bits, the fractions carried). The
## banked bits cannot be spent at the armory. A piggy bank (drawn as the memory-bank chip) follows
## the player and shoots the nearest enemy.
## M90 (owner 2026-12-07: the Bank was "too hard to understand"; upgrades and savings scale the
## piggy, they no longer change what the module does: the Ranter's paid hits and the Crypto rounds
## are gone). What the balance gives, at every state (TIERS, tier()):
##   small spender  (under card_bank_investor)  the piggy shoots slow and weak
##   investor       (card_bank_investor+)       faster and harder; its kills pay
##                                              Tuning.card_piggy_pay bits into the bank
##   banker         (card_bank_banker+)         faster and harder again
##   tycoon         (card_bank_tycoon+)         its fastest and hardest
## (Tuning.card_piggy_fire_s.._3 and card_piggy_damage.._3.) States: PROTOTYPE the piggy as it
## was (it reaches Tuning.card_piggy_range); 1.0 it reaches card_piggy_range_1 (it had to stand
## too close); OVERCLOCKED it also fires card_piggy_oc_rate times faster and card_piggy_oc_damage
## times harder, whatever the tier.
## M84 (owner 2026-12-05, the friends playtest): the tiers at 0 / 25 / 50 / 150 banked bits (were
## 0 / 100 / 500 / 1000): every number stays in Tuning.
## Ejected: the balance is paid out into the wallet as bits; the piggy goes.
## M77d EVOLVED (Evolve overclocked): the piggy bank gets a twin: a second piggy trots on the
## player's other side and shoots as the first one does (same tier, same pay into the bank); it
## pops in with a small lime sign.
## M80 PAY TO WIN (Shop in a touching bay): a credit line. While the two touch, the Shop sells
## even when the wallet is short: the wallet goes to 0 and the rest becomes the bank's `debt`, up
## to Tuning.card_credit_limit in all (credit()). In debt the piggy is red and grumpy (on the floor
## and on the widget) and a red bar under the balance shows the debt. Every gain of bits repays
## the debt FIRST (taken back out of the wallet), and only what is left is shared into the bank;
## a piggy kill's pay repays it before it is banked too. The debt outlives a broken link (it is
## owed, only new credit needs the link) and is whole bits, never below 0. Ejected in debt: the
## balance settles it first, then the wallet down to 0; what is left is written off. A run ends
## with the module (a new run builds a new card): no debt crosses a run.
## M129 PIGGYBACK (with Trainer, card-wide): the piggy joins the team: it levels as a monster does
## (pig_lv 1-5 by its own kills, Tuning.card_trainer_levels; its shots hit card_trainer_damage_lv
## harder a level), it shoots the team's target first (the enemy the player last hit), and each of
## its kills banks Tuning.card_piggy_pay x card_piggyback_pay at every tier. Its level is the
## module's (an armory upgrade carries it); it stays when the pair breaks, and counts only with it.
## M134.1 (owner 2026-12-15): Bank + Level-up forms PIGGYBACK too (a second TABLE row, the same
## name): the piggy levels on its own kills the same way (Level-up's XP levels are the gun's, not
## the piggy's); without a Trainer there is no team target, so it shoots its own nearest enemy.

## M130 COLD STORAGE (with Magnet, card-wide): a bit the magnet pulled from across the room also puts
## Tuning.card_cold_bank bits straight into the bank (deposit; a debt is repaid first).

const TIERS: Array[String] = ["SMALL SPENDER", "INVESTOR", "BANKER", "TYCOON"]
const PIGGY := &"card_piggy"

var balance := 0
var banked := 0              ## bits it has taken in all
var piggy_kills := 0
var paid_out := 0
var debt := 0                ## M80 PAY TO WIN: bits owed (0 .. Tuning.card_credit_limit)
var borrowed := 0            ## ...lent in all
var repaid := 0              ## ...paid back in all
var piggy: Piggy
var twin: Piggy              ## M77d: the evolved bank's second piggy (null: none)
var _frac := 0.0
var pig_lv := 1              ## M129 PIGGYBACK: the piggy's level (1-5)...
var pig_kills := 0           ## ...and its kills toward the next


func on_slot() -> void:
	_show_piggy()


## M89.3: an armory upgrade keeps the balance and the debt (the eject neither pays nor settles).
func carry() -> Dictionary:
	var d := {}
	for k: String in ["balance", "debt", "banked", "piggy_kills", "paid_out", "borrowed", "repaid", "_frac", "pig_lv", "pig_kills"]:
		d[k] = get(k)
	balance = 0
	debt = 0
	return d


func restore(d: Dictionary) -> void:
	for k: String in d:
		set(k, d[k])


func on_eject() -> void:
	if is_instance_valid(piggy):
		piggy.queue_free()
	piggy = null
	_drop_twin()
	if debt > 0:
		# M80: in debt, the balance settles it first, then the wallet (never below 0).
		var from_bank := mini(balance, debt)
		balance -= from_bank
		debt -= from_bank
		var from_wallet := mini(game.bits, debt)
		game.bits -= from_wallet
		repaid += from_bank + from_wallet
		debt = 0
	if balance > 0:
		paid_out += balance
		var n := balance
		balance = 0
		game.quiet_bits = true
		game.bits += n
		game.quiet_bits = false


func on_room_entered(_room: StageRoom) -> void:
	_show_piggy()


func _show_piggy() -> void:
	if not is_instance_valid(game.player) or game.terminal.is_open:
		return
	if not is_instance_valid(piggy):
		piggy = Piggy.new()
		piggy.name = "Piggy"
		piggy.bank = self
		piggy.game = game
		piggy.global_position = game.player.global_position + Vector2(-40, 10)
		game.world.add_child(piggy)
	if evolved() and not is_instance_valid(twin):
		twin = Piggy.new()
		twin.name = "PiggyTwin"
		twin.bank = self
		twin.game = game
		twin.twin = true
		twin.global_position = game.player.global_position + Vector2(40, 10)
		game.world.add_child(twin)
		evo_sign(twin.global_position + Vector2(0, -40))


func _drop_twin() -> void:
	if is_instance_valid(twin):
		twin.queue_free()
	twin = null


## M77d: the twin comes with the evolution and goes with it.
func on_evolved(on: bool) -> void:
	if on:
		_show_piggy()
	else:
		_drop_twin()


## The tier the balance has reached (0 small spender .. 3 tycoon), at every state (M90: the state
## no longer caps it).
func tier() -> int:
	var t := 0
	if balance >= Tuning.card_bank_investor:
		t = 1
	if balance >= Tuning.card_bank_banker:
		t = 2
	if balance >= Tuning.card_bank_tycoon:
		t = 3
	return t


## The next tier's threshold (-1: none left).
func next_at() -> int:
	var th: Array[int] = [Tuning.card_bank_investor, Tuning.card_bank_banker, Tuning.card_bank_tycoon]
	var t := tier()
	return th[t] if t < 3 else -1


## M90: how far the piggy reaches (world px): further from 1.0.
func reach() -> float:
	return Tuning.card_piggy_range_1 if state >= ONE else Tuning.card_piggy_range


## M90: seconds between the piggy's shots: by the tier, and faster overclocked.
func fire_s() -> float:
	var by: Array[float] = [Tuning.card_piggy_fire_s, Tuning.card_piggy_fire_s_1, Tuning.card_piggy_fire_s_2, Tuning.card_piggy_fire_s_3]
	return by[tier()] / (maxf(1.0, Tuning.card_piggy_oc_rate) if state >= OVERCLOCKED else 1.0)


## M90: a piggy shot's damage: by the tier, and harder overclocked.
func shot_damage() -> float:
	var by: Array[float] = [Tuning.card_piggy_damage, Tuning.card_piggy_damage_1, Tuning.card_piggy_damage_2, Tuning.card_piggy_damage_3]
	return by[tier()] * (Tuning.card_piggy_oc_damage if state >= OVERCLOCKED else 1.0) * piggyback_mult()


## M129 PIGGYBACK: the piggy's level adds to its shots as a monster's does (1.0 without the pair).
func piggyback_mult() -> float:
	if not game.card.has_combo(CardCombos.PIGGYBACK):
		return 1.0
	return 1.0 + (pig_lv - 1) * Tuning.card_trainer_damage_lv


## M129 PIGGYBACK: the team's target (the enemy the player last hit) for the piggy, null for none
## (M134.1: Bank + Level-up with no Trainer: none, the piggy's own nearest).
func team_focus() -> Node2D:
	if not game.card.has_combo(CardCombos.PIGGYBACK):
		return null
	var tr := game.card.module("trainer")
	var f: Variant = tr.get(&"focus") if tr != null else null
	return f as Node2D if is_instance_valid(f) and EnemyCommon.targetable(f as Node2D) else null


## M129 PIGGYBACK: one kill for the piggy; a level when it has enough (Trainer's steps).
func _pig_credit() -> void:
	pig_kills += 1
	var steps: Array[int] = Tuning.card_trainer_levels
	while pig_lv < 5 and pig_lv - 1 < steps.size() and pig_kills >= steps[pig_lv - 1]:
		pig_lv += 1
		game.sound.play(&"monster_level", 0.0)
		if is_instance_valid(piggy) and is_instance_valid(game.world):
			var text := "LV %d" % pig_lv
			var ramp := "gold" if pig_lv >= 5 else "mint"
			KitFx.rise(game.world, KitArt.tex_of("m109sign|%s|%s" % [text, ramp], func() -> KitBuf: return KitMods4.sign(text, ramp)),
					piggy.global_position + Vector2(0, -50), 0.8)


func on_bits(n: int) -> void:
	n -= _repay(mini(n, game.bits))
	if n <= 0:
		return
	_frac += n * (Tuning.card_bank_share + game.card.boost("bank_share"))   # M89 INTEREST
	var w := floori(_frac + 0.0001)
	if w <= 0:
		return
	_frac -= w
	w = mini(w, game.bits)
	balance += w
	banked += w
	game.bits -= w


## M130 COLD STORAGE (Magnet): `n` bits straight into the bank (not out of the wallet). In debt
## (PAY TO WIN) they repay it first, as a piggy's pay does.
func deposit(n: int) -> void:
	var owed := mini(maxi(0, n), debt)
	debt -= owed
	repaid += owed
	n -= owed
	if n <= 0:
		return
	balance += n
	banked += n


func on_kill(_enemy: Node, info: DamageInfo) -> void:
	if info != null and info.source_patch == PIGGY:
		piggy_kills += 1
		var back := game.card.has_combo(CardCombos.PIGGYBACK)
		if back:
			_pig_credit()
			game.combo_fired(CardCombos.PIGGYBACK, id)
		if tier() >= 1 or back:
			# M80: in debt, the piggy's pay repays it before it is banked. M129 PIGGYBACK: double, any tier.
			var pay := Tuning.card_piggy_pay * (maxi(1, Tuning.card_piggyback_pay) if back else 1)
			var owed := mini(pay, debt)
			if owed > 0:
				debt -= owed
				repaid += owed
				pay -= owed
				game.combo_fired(CardCombos.PAY_TO_WIN, id)
			balance += pay
			banked += pay


# --- M80: PAY TO WIN ---------------------------------------------------------------------------------

## Bits the Shop may still lend now (0 unless PAY TO WIN is formed).
func credit() -> int:
	if not game.card.has_combo(CardCombos.PAY_TO_WIN):
		return 0
	return maxi(0, Tuning.card_credit_limit - debt)


## The Shop lends `n` bits (the price the wallet is short of). False when the credit is short.
func borrow(n: int) -> bool:
	if n <= 0:
		return true
	if n > credit():
		return false
	debt += n
	borrowed += n
	return true


## `n` bits just gained (and in the wallet) repay the debt first. Returns the bits it took back.
func _repay(n: int) -> int:
	var owed := mini(maxi(0, n), debt)
	if owed <= 0:
		return 0
	debt -= owed
	repaid += owed
	game.bits -= owed   # a spend: no module hears it
	game.combo_fired(CardCombos.PAY_TO_WIN, id)
	return owed


func in_debt() -> bool:
	return debt > 0


func widget_state() -> Dictionary:
	return {"balance": balance, "debt": debt, "limit": Tuning.card_credit_limit, "tier": tier(), "next": next_at(), "level": state,
		"pig_lv": pig_lv if game.card.has_combo(CardCombos.PIGGYBACK) else 0,   # M129
		"shoot": (is_instance_valid(piggy) and piggy.shot_flash()) or (is_instance_valid(twin) and twin.shot_flash())}
