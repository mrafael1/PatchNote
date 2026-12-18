extends NetworkFoe
## M111a BOTNET (`botnet`; v21 stages_design.md 4 and the owner's review 2026-12-10: the stage's
## hunter): a violet master box that keeps Tuning.network_botnet_keep from the player and holds
## its bots (Tuning.network_botnet_bots, one more on every other spawn tile: no draw) on link beams.
## The bots are orange, 1 HP, and rush the player (NetworkBot); a beam hurts the player who stands
## on its line (once the bot is network_botnet_beam_arm old). A dead bot is back
## network_botnet_back seconds later beside the master (a red SPOT shows where for the last
## network_botnet_tell x kernel_tell) until the master dies: then every bot dies with it. Fixed
## cycles: no draws.

var bots: Array[Node] = []           ## its bots alive
var want := 3                        ## how many it holds (set at spawn from its tile)
var backs: Array[Dictionary] = []    ## [{left, at}] a dead bot on its way back (seconds, the SPOT)
var made := 0                        ## bots made, the first ones too (tests)
var beam_hits := 0                   ## hits its beams landed (tests)
var _started := false


func _init() -> void:
	super()
	heap_kind = "botnet"
	card_look = "botmaster"


## How many bots the master spawned at `at` holds (by its tile: the same room gives the same).
static func bots_at(at: Vector2) -> int:
	return Tuning.network_botnet_bots + posmod(int(at.x / Tuning.TILE) + int(at.y / Tuning.TILE), 2)


func _ready() -> void:
	super()
	want = bots_at(global_position)


func alive_bots() -> int:
	bots.assign(bots.filter(func(t: Variant) -> bool: return is_instance_valid(t) and not (t as Node).is_queued_for_deletion()))   # M153.1: freed ones are not Nodes
	return bots.size()


## Where bot `i` of `n` comes in: on a ring round the master, inside the floor.
func slot_at(i: int, n: int) -> Vector2:
	return inside(global_position + Vector2.from_angle(TAU * i / maxi(1, n) + PI / 6.0) * 1.4 * Tuning.TILE, 40.0)


func _before_tick(delta: float) -> bool:
	if not _started:
		_started = true
		for i in want:
			_make(slot_at(i, want))
	# A bot died: it is on its way back.
	var alive := alive_bots()
	while alive + backs.size() < want:
		backs.append({"left": Tuning.network_botnet_back, "at": Vector2.INF})
	var telling := false
	for b in backs.duplicate():
		b["left"] = float(b["left"]) - delta
		var tell := ktell(Tuning.network_botnet_tell)
		if float(b["left"]) <= tell:
			telling = true
			if (b["at"] as Vector2) == Vector2.INF:
				b["at"] = slot_at(made, want)   # the spot is fixed when its tell starts
			visual.telegraph = maxf(visual.telegraph, clampf(1.0 - float(b["left"]) / maxf(tell, 0.001), 0.05, 1.0))
		if float(b["left"]) <= 0.0:
			backs.erase(b)
			_make(b["at"] if (b["at"] as Vector2) != Vector2.INF else slot_at(made, want))
	if not telling:
		visual.telegraph = 0.0
	# The link beams hurt.
	for t in bots:
		var bot := t as NetworkFoe
		if bot != null and bot.get(&"age") != null and float(bot.get(&"age")) >= Tuning.network_botnet_beam_arm \
				and hit_on_line(global_position, bot.global_position, Tuning.network_botnet_beam):
			beam_hits += 1
			break
	return false


func _make(at: Vector2) -> void:
	var t := NetworkFoes.spawn("bot", at, {&"master": self})
	if t != null:
		bots.append(t)
		made += 1


func _attack_step(_delta: float, to_player: Vector2, distance: float) -> bool:
	keep_off(to_player, distance, Tuning.network_botnet_keep, Tuning.network_botnet_speed)
	visual.rim = 0.0
	return true


## The net dies with its master: every bot is killed (no bits, no kill credit).
func _on_died(info: DamageInfo) -> void:
	for t in bots.duplicate():
		if not is_instance_valid(t) or t.is_queued_for_deletion():
			continue
		var h := Component.find(t, Health) as Health
		if h != null and not h.dead:
			h.kill(DamageInfo.make(999.0, &"chain", &"enemy", (t as Node2D).global_position))
	bots.clear()
	backs.clear()
	super(info)


func heap_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b in backs:
		if (b["at"] as Vector2) != Vector2.INF:
			out.append({"kind": "spot", "at": b["at"]})
	return out


func network_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t in bots:
		var bot := t as Node2D
		if bot != null and is_instance_valid(bot) and not bot.is_queued_for_deletion():
			out.append({"kind": "beam", "from": global_position + Vector2(0, -24), "to": bot.global_position,
				"live": float(bot.get(&"age")) >= Tuning.network_botnet_beam_arm})
	return out


func card_tells() -> Array[Dictionary]:
	var out := super()
	for t in bots:
		var bot := t as Node2D
		if bot != null and is_instance_valid(bot) and not bot.is_queued_for_deletion():
			out.append({"kind": "lane", "from": global_position, "to": bot.global_position})
	return out
