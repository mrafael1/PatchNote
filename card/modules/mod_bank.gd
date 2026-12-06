extends CardModule
## BANK (LOOT, M75; the owner's design): Tuning.card_bank_share of every bits gain goes from
## the wallet into the bank (its balance on the widget; whole bits, the fractions carried). The
## banked bits cannot be spent at the armory. What the balance unlocks (TIERS):
##   small spender  (under card_bank_investor)  a piggy bank follows the player and shoots the
##                                              nearest enemy (slow, weak)
##   investor       (card_bank_investor+)       it shoots faster and harder; its kills pay
##                                              Tuning.card_piggy_pay bits into the bank
##   ranter         (card_bank_ranter+)         a hit costs card_bank_rant_cost banked bits
##                                              instead of a heart (it can drop a tier)
##   crypto         (card_bank_crypto+)         the player's shots are crypto-green and a hit
##                                              mines a bit drop with card_crypto_chance (loot_rng,
##                                              a luck draw: Lucky 7 applies)
## States: PROTOTYPE small spender and investor only; 1.0 up to ranter; OVERCLOCKED up to crypto.
## M84 (owner 2026-12-05, the friends playtest): the tiers at 0 / 25 / 50 / 150 banked bits (were
## 0 / 100 / 500 / 1000) and a rant costs 15 (was 50): every number stays in Tuning.
## Ejected: the balance is paid out into the wallet as bits; the piggy goes.
## M77d EVOLVED (Evolve overclocked): the piggy bank gets a twin: a second piggy trots on the
## player's other side and shoots as the first one does (same tier, same pay into the bank); it
## pops in with a small lime sign. Lucky 7 evolved: crypto mines two bits instead of one.
## M80 PAY TO WIN (Shop in a touching bay): a credit line. While the two touch, the Shop sells
## even when the wallet is short: the wallet goes to 0 and the rest becomes the bank's `debt`, up
## to Tuning.card_credit_limit in all (credit()). In debt the piggy is red and grumpy (on the floor
## and on the widget) and a red bar under the balance shows the debt. Every gain of bits repays
## the debt FIRST (taken back out of the wallet), and only what is left is shared into the bank;
## a piggy kill's pay repays it before it is banked too. The debt outlives a broken link (it is
## owed, only new credit needs the link) and is whole bits, never below 0. Ejected in debt: the
## balance settles it first, then the wallet down to 0; what is left is written off. A run ends
## with the module (a new run builds a new card): no debt crosses a run.

const TIERS: Array[String] = ["SMALL SPENDER", "INVESTOR", "RANTER", "CRYPTO"]
const PIGGY := &"card_piggy"

var balance := 0
var banked := 0              ## bits it has taken in all
var rants := 0               ## hits the bank paid for
var mined := 0               ## bits crypto mined
var piggy_kills := 0
var paid_out := 0
var debt := 0                ## M80 PAY TO WIN: bits owed (0 .. Tuning.card_credit_limit)
var borrowed := 0            ## ...lent in all
var repaid := 0              ## ...paid back in all
var piggy: Piggy
var twin: Piggy              ## M77d: the evolved bank's second piggy (null: none)
var _frac := 0.0


func on_slot() -> void:
	_show_piggy()


## M89.3: an armory upgrade keeps the balance and the debt (the eject neither pays nor settles).
func carry() -> Dictionary:
	var d := {}
	for k: String in ["balance", "debt", "banked", "rants", "mined", "piggy_kills", "paid_out", "borrowed", "repaid", "_frac"]:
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


## The highest tier the state allows.
func max_tier() -> int:
	return [1, 2, 3][clampi(state, 0, 2)]


## The tier the balance has reached (0 small spender .. 3 crypto), capped by the state.
func tier() -> int:
	var t := 0
	if balance >= Tuning.card_bank_investor:
		t = 1
	if balance >= Tuning.card_bank_ranter:
		t = 2
	if balance >= Tuning.card_bank_crypto:
		t = 3
	return mini(t, max_tier())


## The next tier's threshold (-1: none left for this state).
func next_at() -> int:
	var th: Array[int] = [Tuning.card_bank_investor, Tuning.card_bank_ranter, Tuning.card_bank_crypto]
	var t := tier()
	return th[t] if t < max_tier() else -1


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


func on_kill(_enemy: Node, info: DamageInfo) -> void:
	if info != null and info.source_patch == PIGGY:
		piggy_kills += 1
		if tier() >= 1:
			# M80: in debt, the piggy's pay repays it before it is banked.
			var pay := Tuning.card_piggy_pay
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


func guard_hit(_info: DamageInfo) -> bool:
	if tier() < 2 or balance < Tuning.card_bank_rant_cost:
		return false
	balance -= Tuning.card_bank_rant_cost
	rants += 1
	var h := Component.find(game.player, Health) as Health
	if h != null:
		h.grant_invulnerability(maxf(h.invuln_time, 0.5))
	game.rant_fx()
	return true


func on_shot(shot: Node2D) -> void:
	if tier() >= 3:
		shot.set_meta(&"card_crypto", true)


func on_shot_hit(shot: Node, _target: Node, pos: Vector2) -> void:
	if tier() < 3 or shot == null or not shot.has_meta(&"card_crypto"):
		return
	var hit: bool = game.luck_roll(RunState.loot_rng, func(rng: RandomNumberGenerator) -> bool: return rng.randf() < Tuning.card_crypto_chance,
		func(v: bool) -> float: return 1.0 if v else 0.0, true, null, pos)
	if hit:
		var n := 2 if game.luck_again(pos) else 1   # M77d: Lucky 7 evolved mines twice
		mined += n
		game.drop_bits(pos, n, 0.0 if n == 1 else 10.0)


func widget_state() -> Dictionary:
	return {"balance": balance, "debt": debt, "limit": Tuning.card_credit_limit, "tier": tier(), "next": next_at(), "max_tier": max_tier(), "rant": Tuning.card_bank_rant_cost, "shoot": (is_instance_valid(piggy) and piggy.shot_flash()) or (is_instance_valid(twin) and twin.shot_flash())}
