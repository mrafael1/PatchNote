extends CardModule
## CHAMPION (RISK): one enemy of each fight room is a champion: the first of the room's common
## enemies, crowned, drawn bigger, with HP times Tuning.card_champion_hp and a life bar. When it
## dies the bounty is fixed: Tuning.card_champion_bits bits (M74: no weapon rank any more).
## Once a room: a room whose champion paid has none any more.
## Ejected: the champion standing loses its crown (its HP stays) and pays nothing; bits stay.
## M102 (owner 2026-12-09, friends' feedback: hard modules must pay so you feel it): every champion's
## kill gives CROWN RUSH (CardGame.crown_rush_start: +fire rate, +move speed, the player in gold);
## 1.0 and up pay Tuning.card_champion_bits_1 and may drop a LINK CHIP (card_champion_link_chance, one
## a room; evolved: the room's first champion always); gun chances 12% / 24% / 12% each (gun_chance).
## M74 states: PROTOTYPE one champion, it pays bits; 1.0 bits and a heart; OVERCLOCKED (M75,
## owner: was two a room) EVERY common enemy of the room is a champion, each paying its bits;
## the heart drops once a room, from the last champion to fall.
## M74f: the crowning is a short beat from this widget to the enemy (CardGame.transform_fx: the
## enemy is inactive for its half second; the HP is set at once, the crown when the spark lands).
## M77d EVOLVED (Evolve overclocked): a champion also drops a bullet-mod card (the Booster's
## cards: one mod drawn on RunState.pick_rng among CardBullets.IDS sorted, silver) where it fell.
## Walking onto it puts the mod on the gun in hand (as a Booster card; the room for mods is the
## Booster's when it is slotted, else 1). Champion owns its cards (no Booster needed); they wait
## Tuning.card_mod_card_life and go when the room is left. A small lime sign as it drops.
## M77e (owner playtest 2026-12-04): a champion drops a gun on the floor now and then, as the elite
## does (CardGame.gun_chance then drop_gun: its rarity by stage), at most one a room:
## Tuning.card_champion_gun_chance, overclocked card_champion_gun_chance_oc for each champion.
## M80 IDENTITY THEFT (Grapple in a touching bay): the hook that bites a champion pulls its crown
## off (steal): the champion becomes a common enemy (its HP back to a common one's share, no bar,
## no bounty; the hook then pulls it as any common enemy) and the crown sits on the player's head
## (KitActor.crown on the player). The next hit that would cost a heart knocks the crown off
## instead (guard_hit: i-frames, as Bank's Ranter); the bounty pays when the crown is lost or
## when a room is cleared with it on (the crown is cashed in then). One crown at a time: with a
## crown on, a hooked champion is only hurt. Ejected: the crown goes, unpaid (as a champion's).
## M117.6 (owner 2026-12-13: "your size increases too & get champion buff"): while the stolen crown
## is worn the player is drawn as big as a champion (the kit's px CROWN_PX; looks only, the body
## and its hit box are unchanged) and CROWN RUSH runs the whole time (kept full each tick, so the
## player is gilded and the buff bar shows it). Lost or cashed: the bounty's own 3 s rush follows;
## ejected: the rush ends with the crown.

const META := &"card_champion"
const ALL := 999             ## overclocked: every common enemy
const CROWN_PX := 4.0        ## M117.6: the crowned player's world px per art px (a champion's, _mark)

var spawned := 0
var paid := 0
var hearts := 0              ## hearts dropped (1.0 and up)
var guns := 0                ## M77e: guns dropped (at most one a room)
var _want := 0
var _champs: Array[Node] = []
var _said := false           ## the perch spoke this room
var cards: Array[ModCard] = []   ## M77d: the mod cards champions dropped, on the floor now
var dropped_cards := 0
var cards_taken := 0
var _serial := 0
var worn := false            ## M80 IDENTITY THEFT: a stolen crown sits on the player's head
var stolen := 0              ## crowns stolen
var crowns_paid := 0         ## stolen crowns that paid their bounty (lost or cashed in)
var link_chips := 0          ## M102: LINK CHIPs champions dropped (at most one a room)
var last_calls := 0          ## M129 LAST CALL: flask charges a champion's kill refilled


func _memo() -> Dictionary:
	if not game.memo.has(id):
		game.memo[id] = {}
	return game.memo[id]


## Champions a fight room gets (overclocked: all of them).
func count() -> int:
	return ALL if state >= OVERCLOCKED else 1



func on_eject() -> void:
	if worn:
		game.crown_until = minf(game.crown_until, RunState.game_time)   # M117.6: the worn crown's rush goes with it
	_wear(false)
	for c in _champs:
		if is_instance_valid(c):
			_mark(c, false)
	_champs = []
	_want = 0
	_clear_cards()


func on_room_entered(room: StageRoom) -> void:
	_clear_cards()
	_champs = []
	_want = 0
	_said = false
	if not room.cleared and room.kind != StageRoom.BOSS:
		_want = maxi(0, count() - int(_memo().get(room.index, 0)))


func on_enemy_spawned(enemy: Node) -> void:
	if _want <= 0 or enemy.get(&"card_plain") == true or int(enemy.get(&"generation")) > 0 or enemy.has_meta(META):
		return
	_want -= 1
	_champs.append(enemy)
	spawned += 1
	enemy.set_meta(META, true)
	var h := Component.find(enemy, Health) as Health
	if h != null:
		h.base_max_hp *= Tuning.card_champion_hp
	# M74f: a spark from the widget to the enemy, then it is crowned (it is inactive meanwhile).
	game.transform_fx(self, enemy, false, _crown)
	if not _said:
		_said = true
		game.perch.say("A CHAMPION." if count() == 1 else "THEY ARE ALL CHAMPIONS.", KitArt.BLOB_WORRIED)


## The spark landed on `enemy`: its crown (if it is still this module's champion).
func _crown(enemy: Node) -> void:
	if slot >= 0 and enemy in _champs:
		_mark(enemy, true)


func _mark(enemy: Node, on: bool) -> void:
	var kit := enemy.get_node_or_null(^"Kit") as KitActor
	if kit != null:
		kit.crown = on
		kit.bar = on
		kit.px = 4.0 if on else KitActor.PX


## The champions standing now.
func champions() -> Array[Node]:
	var out: Array[Node] = []
	for c in _champs:
		if is_instance_valid(c) and not c.is_queued_for_deletion():
			out.append(c)
	return out


## Champions still alive (a dying one may not be freed yet).
func _alive() -> int:
	var n := 0
	for c in champions():
		var h := Component.find(c, Health) as Health
		if h != null and not h.dead:
			n += 1
	return n


## The (first) champion standing now (null: none).
func champion() -> Node:
	var all := champions()
	return all[0] if not all.is_empty() else null


func on_enemy_died(enemy: Node) -> void:
	if not (enemy in _champs) or not enemy.has_meta(META):
		return
	_champs.erase(enemy)
	_pay((enemy as Node2D).global_position, game.current)
	_last_call()


## M129 LAST CALL (with Flask, card-wide): a champion's kill refills Tuning.card_lastcall_charges flask
## charges (to the flask's max). A drink during CROWN RUSH lengthens it (mod_flask.gd).
func _last_call() -> void:
	if not game.card.has_combo(CardCombos.LAST_CALL):
		return
	var flask := game.card.module("flask")
	if flask == null:
		return
	var was := int(flask.get(&"charges"))
	flask.set(&"charges", mini(was + maxi(1, Tuning.card_lastcall_charges), int(flask.call(&"max_charges"))))
	if int(flask.get(&"charges")) > was:
		last_calls += 1
		game.reward_fx("flask")
		game.combo_fired(CardCombos.LAST_CALL, id)


## A champion's bounty at `at` (it fell there; M80: or the stolen crown paid), counted for room
## `room_index` (once a room; -1: counted already, at the steal).
func _pay(at: Vector2, room_index: int) -> void:
	if room_index >= 0:
		_memo()[room_index] = int(_memo().get(room_index, 0)) + 1
	paid += 1
	var n := roundi(bits_each() * (1.0 + game.card.boost("champion_bits")))   # M89 BOUNTY HOOK, GILDED
	game.drop_bits(at, n)
	game.crown_rush_start()   # M102: every state
	game.reward_fx(id, n)
	if state >= ONE and (state < OVERCLOCKED or _alive() == 0):
		game.drop_heart(at + Vector2(0, 22))   # overclocked: once a room, the last one
		hearts += 1
	game.bounty_fx(at)
	if evolved():
		_drop_card(at)
	# M77e (owner playtest 2026-12-04): now and then a gun, as the elite's (its rarity by stage),
	# at most one a room.
	var memo := _memo()
	var key := "gun%d" % game.current
	if not memo.has(key):
		if game.gun_chance(gun_chance(), at) and game.drop_gun(at, Vector2(0, 50)) != "":
			memo[key] = true
			guns += 1
	# M102: a LINK CHIP, at most one a room: 1.0 and up by chance, evolved the room's first always.
	var lkey := "link%d" % game.current
	if state >= ONE and not memo.has(lkey):
		if evolved() or game.gun_chance(Tuning.card_champion_link_chance, at):
			memo[lkey] = true
			link_chips += 1
			game.drop_link_chip(at + Vector2(-50, 20))


## M102: the bits a champion pays: Tuning.card_champion_bits, card_champion_bits_1 at 1.0 and up.
func bits_each() -> int:
	return Tuning.card_champion_bits_1 if state >= ONE else Tuning.card_champion_bits


## M102: a champion's gun chance by state (prototype 12%, 1.0 24%, overclocked 12% each).
func gun_chance() -> float:
	if state >= OVERCLOCKED:
		return Tuning.card_champion_gun_chance_oc
	return Tuning.card_champion_gun_chance_1 if state >= ONE else Tuning.card_champion_gun_chance


## M77d evolved: a mod card where the champion fell.
func _drop_card(at: Vector2) -> void:
	var ids: Array[String] = CardBullets.IDS.duplicate()
	ids.sort()
	var id_ := ids[RunState.pick_rng.randi_range(0, ids.size() - 1)]
	var spot := game.free_spot(game._clamp(at + Vector2(0, 30), game.floor_area().grow(-54.0)))
	_serial += 1
	var c := game.add_mod_card(id_, false, spot, -_serial)
	cards.append(c)
	dropped_cards += 1
	evo_sign(at + Vector2(0, -40))


# --- M80: IDENTITY THEFT ---------------------------------------------------------------------------

## The hook bit champion `enemy` with IDENTITY THEFT formed: its crown goes onto the player's head
## and it becomes a common enemy. False (it is only hurt) when it is no champion of this module
## or a crown is worn already.
func steal(enemy: Node) -> bool:
	if worn or not is_instance_valid(enemy) or not (enemy in _champs) or not enemy.has_meta(META):
		return false
	_champs.erase(enemy)
	enemy.remove_meta(META)
	_mark(enemy, false)
	var h := Component.find(enemy, Health) as Health
	if h != null:
		var ratio := h.hp_ratio
		h.base_max_hp /= maxf(Tuning.card_champion_hp, 0.001)
		h.hp_ratio = ratio
	stolen += 1
	# The room's champion is spent at the steal (leaving and coming back crowns no new one).
	_memo()[game.current] = int(_memo().get(game.current, 0)) + 1
	_wear(true)
	game.perch.say("NICE HAT.", KitArt.BLOB_HAPPY)
	return true


## The player wears the stolen crown (or not).
func _wear(on: bool) -> void:
	var was := worn
	worn = on
	var kit := game.player.get_node_or_null(^"Kit") as KitActor if is_instance_valid(game.player) else null
	if kit != null:
		kit.crown = on
		if on or was:
			kit.px = CROWN_PX if on else KitActor.PX   # M117.6: drawn as big as a champion (looks only)
		kit.queue_redraw()
	if on:
		game.crown_rush_start()   # M117.6: the champion's buff, kept while it is worn (tick)


## The worn crown pays its bounty (where the player stands) and leaves the head.
func _cash_crown() -> void:
	if not worn:
		return
	_wear(false)
	crowns_paid += 1
	game.crown_fx()
	_pay(game.player.global_position + Vector2(0, 30) if is_instance_valid(game.player) else Vector2.ZERO, -1)


## A hit that would cost a heart knocks the crown off instead (and pays its bounty).
func guard_hit(_info: DamageInfo) -> bool:
	if not worn:
		return false
	var h := Component.find(game.player, Health) as Health
	if h != null:
		h.grant_invulnerability(maxf(h.invuln_time, 0.5))
	_cash_crown()
	return true


func on_room_cleared(_room: StageRoom) -> void:
	_cash_crown()


func tick(delta: float) -> void:
	if worn:
		game.crown_rush_start()   # M117.6: CROWN RUSH lasts while the crown is worn
	if cards.is_empty() or not is_instance_valid(game.player):
		return
	var me: Vector2 = game.player.global_position
	for c in cards.duplicate():
		if not is_instance_valid(c) or c.out != "":
			cards.erase(c)
			continue
		c.age += delta
		if c.age >= Tuning.card_mod_card_life:
			cards.erase(c)
			c.leave("fizzled")
		elif c.landed() and me.distance_to(c.spot) <= Tuning.card_mod_reach:
			_take(c)


func _take(c: ModCard) -> void:
	var lo := game.loadout()
	var w := lo.current()
	if w == null:
		return
	var bo := game.card.module("booster")
	CardBullets.give(w, c.mod_id, c.gold, int(bo.call(&"mod_room")) if bo != null else 1)
	cards.erase(c)
	c.leave("taken")
	game.mod_fx(c.spot, lo.active)
	cards_taken += 1


func _clear_cards() -> void:
	for c in cards:
		if is_instance_valid(c) and c.out == "":
			c.leave("fizzled")
	cards = []


func widget_state() -> Dictionary:
	var c := champion()
	var h := Component.find(c, Health) as Health if c != null else null
	return {"hp": maxf(0.02, h.hp_ratio) if h != null else 0.0, "stars": mini(3, paid)}
