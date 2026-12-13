class_name CardTraining
extends Node2D
## M120.2 (owner 2026-12-13: "debug room should be a real simulation. real assets, real training
## ground => open a room with the bug not moving"): the hub's DEBUG ROOM is a real room of the run.
## CardGame boots it as the tutorial is booted (a reload on a fixed map, no generation): one BOOT
## SECTOR room, the player with the run's start (the pistol, an empty card), and the six stage-1
## commons in two rows on the room's right side. They are the run's own enemies (scenes, looks, HP,
## hits, deaths, drops) held still: EnemyCommon.TRAINING_META keeps them asleep for good, so they
## never target the player, walk or attack (a splitter's halves too: every enemy in the room gets
## the meta). A killed one comes back on its spot after RESPAWN seconds. The player cannot drop
## below its HP (WorldRules.hp_floor), nothing is logged, and the pause menu's QUIT TO HUB leaves.
## Lives under the world (pausable): the pause menu stops the respawns.

const FOES: Array[String] = ["beetle", "worm", "trojan", "glitch", "spy", "bomb"]
const RESPAWN := 1.5                 ## seconds (game time) before a killed target is back
const SALT := 1999                   ## the room's look

var game: CardGame
## One per target: {id, at, foe, wait}.
var slots: Array[Dictionary] = []


## The training ground's map: one room, no doors, no generation (no RNG drawn).
static func stage() -> Stage:
	var s := Stage.new()
	s.grid = Vector2i(1, 1)
	s.stage_no = 0
	var r := StageRoom.new()
	r.index = 0
	r.stage_no = 0
	r.cell = Vector2i.ZERO
	r.kind = StageRoom.START
	r.salt = SALT
	r.depth = 0
	s.rooms.append(r)
	s.start = 0
	s.exit = 0
	return s


## The targets' spots (world px): two rows of three on the room's right side.
static func spots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var cols := StageRoom.cols
	var mid := StageRoom.door_row()
	for row: int in [mid - 2, mid + 2]:
		for f: float in [0.55, 0.7, 0.85]:
			out.append(StageRoom.tile_center(roundi(cols * f), row))
	return out


## Where the player starts (world px): the left side, on the door row.
static func start_at() -> Vector2:
	return StageRoom.tile_center(roundi(StageRoom.cols * 0.2), StageRoom.door_row())


func _ready() -> void:
	if game == null:
		return
	RunState.rules.hp_floor = 1 << 20   # no hit lowers the player's HP (RunState.reset makes new rules)
	if is_instance_valid(game.player):
		game.player.global_position = start_at()
	var at := spots()
	for i in FOES.size():
		slots.append({"id": FOES[i], "at": at[i], "foe": null, "wait": 0.0})
		_spawn(slots[i])


## SYSOP's line once the room is shown (CardGame calls it after entering the room).
func greet() -> void:
	if game != null and game.perch != null:
		game.perch.say("TRAINING GROUND. THE BUGS STAND STILL.\nESC, QUIT TO HUB TO LEAVE.")


func _physics_process(delta: float) -> void:
	for s: Dictionary in slots:
		if _alive(s.foe):
			continue
		s.wait = float(s.wait) + delta
		if float(s.wait) >= RESPAWN:
			_spawn(s)
	hold_all()


## Every enemy in the room stands still (the targets, and what they leave: a splitter's halves).
func hold_all() -> void:
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not e.has_meta(EnemyCommon.TRAINING_META):
			e.set_meta(EnemyCommon.TRAINING_META, true)


func _spawn(s: Dictionary) -> void:
	s.wait = 0.0
	var foe := CardFoes.spawn(String(s.id), s.at as Vector2, 0)
	s.foe = foe
	if foe != null:
		foe.set_meta(EnemyCommon.TRAINING_META, true)


static func _alive(n: Variant) -> bool:
	if n == null or not is_instance_valid(n) or (n as Node).is_queued_for_deletion():
		return false
	var h := Component.find(n as Node, Health) as Health
	return h == null or h.hp_ratio > 0.0
