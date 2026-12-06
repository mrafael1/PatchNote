class_name CardFoes
extends RefCounted
## M71a (PLAN 0.16): the six common enemies of the Game Card run, each an existing behaviour
## under a new look:
##   beetle -> the chaser (runs at you, hurts on contact)
##   worm   -> the lancer (telegraphs a line, then lunges along it)
##   trojan -> the tank (slow, tough)
##   glitch -> the splitter variant of the chaser (breaks into two small ones)
##   spy    -> the shooter (keeps its distance, telegraphs each aimed shot)
##   bomb   -> the bomber (lights its fuse close to you, then blows)
## Nothing here is a new behaviour: the scenes, their Tuning and their hit rules are untouched.

const IDS: Array[String] = ["beetle", "worm", "trojan", "glitch", "spy", "bomb"]
const BASE := {"beetle": &"chaser", "worm": &"lancer", "trojan": &"tank", "glitch": &"chaser", "spy": &"shooter", "bomb": &"bomber"}
const SPLITTER := &"splitter"
## M71c: the virus elite (a walker with a bullet ring, card/card_elite.gd) and the stage's boss
## (card/card_boss.gd). Not common enemies: IDS stays the six.
const ELITE_SCENE := preload("res://card/elite.tscn")
const BOSS_SCENE := preload("res://card/boss.tscn")
## Enemies also stop at the doors (a plug the player and the shots pass): this body layer.
const PLUG_LAYER := 1 << 5
## M84 (PLAN 0.18, Normal): a common enemy of a crowded room carries its share of the room's bits
## (a float, base commons / all commons); CardGame pays per_kill times it, the fractions carried.
const SHARE := &"card_bits_share"
## M84: where a crowd's extra stands: the first free tile of these beside the common it copies
## (Swarm's NEAR, so the two read alike).
const NEAR: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1),
	Vector2i(1, -1), Vector2i(-1, -1), Vector2i(2, 0), Vector2i(0, 2), Vector2i(-2, 0), Vector2i(0, -2)]


## M84: how many enemies `mult` adds to `n` commons (rounded half away from zero; 0 when mult <= 1).
static func extra_for(n: int, mult: float) -> int:
	return maxi(0, roundi(n * (mult - 1.0)))


## M84 (Normal): the extra spawns a fight room gets on top of its own, [[id, col, row]], for the
## difficulty's RunState.rules.enemy_count_mult. Each copies one of the room's common enemies
## (CardFoes.IDS: never an elite, a boss or a stage 2-3 kind with its own placement rules), in
## spawn order, on the first free floor tile beside it. No draw: the same room gives the same
## extras. [] on Easy (mult 1.0), in a cleared room and in the boss's.
static func crowd(room: StageRoom, mult: float) -> Array:
	var out: Array = []
	if mult <= 1.0 or room == null or room.cleared or room.kind == StageRoom.BOSS:
		return out
	var commons: Array = []
	var taken := {}
	for s: Array in room.spawns:
		taken[Vector2i(int(s[1]), int(s[2]))] = true
		if String(s[0]) in IDS:
			commons.append(s)
	if not room.loose.is_empty():
		taken[Vector2i(int(room.loose.get("col", -1)), int(room.loose.get("row", -1)))] = true
	if commons.is_empty():
		return out
	for i in extra_for(commons.size(), mult):
		var src: Array = commons[i % commons.size()]
		var at := Vector2i(int(src[1]), int(src[2]))
		for off in NEAR:
			var c := at + off
			if taken.has(c) or not _floor(room, c):
				continue
			taken[c] = true
			out.append([String(src[0]), c.x, c.y])
			break
	return out


## M84: the bits share of a common enemy in a room whose `commons` get `extras` more (1.0: none).
static func share_of(commons: int, extras: int) -> float:
	if extras <= 0 or commons <= 0:
		return 1.0
	return float(commons) / float(commons + extras)


## The room's common enemies (CardFoes.IDS) in its own spawn list.
static func commons_in(room: StageRoom) -> int:
	var n := 0
	for s: Array in room.spawns:
		if String(s[0]) in IDS:
			n += 1
	return n


static func _floor(room: StageRoom, c: Vector2i) -> bool:
	if c.x < 2 or c.x > StageRoom.cols - 3 or c.y < 3 or c.y > StageRoom.rows - 3:
		return false
	for b: Array in room.blocks:
		if Rect2i(b[0], b[1], b[2], b[3]).has_point(c):
			return false
	return true


## Spawns one enemy of the stage's id at a world point (through RunState.spawn, under the caps).
## M79a: stage 2's kinds (HeapFoes); `stage_no` 2 gives stage 1's kinds Tuning.card_s2_hp HP.
static func spawn(id: String, at: Vector2, stage_no := 1) -> Node:
	if id == KitStage.ELITE:
		if stage_no == 2:
			return HeapFoes.spawn("warden", at)   # M79b: stage 2's elite
		if stage_no == 3:
			return KernelFoes.spawn("keylogger", at)   # M81b: stage 3's elite
		return RunState.spawn(ELITE_SCENE, at, {&"from_spawner": true})
	if id == "boss":
		if stage_no == 2:
			return HeapFoes.spawn("defrag", at)   # M79b: stage 2's boss
		if stage_no == 3:
			return KernelFoes.spawn("root", at)   # M81b: stage 3's boss, the final one
		return RunState.spawn(BOSS_SCENE, at, {&"from_spawner": true})
	if KernelFoes.has(id):
		return KernelFoes.spawn(id, at)   # M81a: stage 3's kinds
	if HeapFoes.has(id):
		if stage_no == 3:
			return HeapFoes.spawn(id, at, {&"hp_mult": Tuning.card_s3_hp_heap})   # M81a: stage 2's kinds in stage 3
		return HeapFoes.spawn(id, at)
	if not BASE.has(id):
		return null
	if id == "glitch":
		return Spawner.spawn_variant(EnemyDB.variant(SPLITTER), at, Vector2.ZERO)
	if stage_no == 3:
		return RunState.spawn(Spawner.SCENES[BASE[id]], at, {&"from_spawner": true, &"hp_mult": Tuning.card_s3_hp})
	if stage_no == 2:
		return RunState.spawn(Spawner.SCENES[BASE[id]], at, {&"from_spawner": true, &"hp_mult": Tuning.card_s2_hp})
	return RunState.spawn(Spawner.SCENES[BASE[id]], at, {&"from_spawner": true})


## The look an enemy body wears (the kit's sprite name).
static func look_of(enemy: Node) -> String:
	if enemy.get(&"card_look") != null:
		return String(enemy.get(&"card_look"))   # M71c: the elite, the boss
	if enemy.get(&"archetype") == null:
		return "spy"
	match StringName(enemy.get(&"archetype")):
		&"tank":
			return "trojan"
		&"bomber":
			return "bomb"
		&"lancer":
			return "worm"
	if StringName(enemy.get(&"variant")) == SPLITTER or int(enemy.get(&"generation")) > 0:
		return "glitch"
	return "beetle"


## M71c: one enemy bullet from `from` along `dir` (the shooter's projectile, through RunState.spawn
## and under its caps), `out` px ahead of the point. Returns it (null at the cap).
static func shoot(from: Vector2, dir: Vector2, speed: float, out := 0.0) -> Node:
	if dir == Vector2.ZERO:
		return null
	var aim := dir.normalized()
	var shot := RunState.spawn(Shooter.PROJECTILE, from + aim * out, {&"kind": &"enemy_projectile", &"faction": &"enemy",
		&"velocity": aim * speed, &"damage": 1.0})
	if shot != null:
		EventBus.projectile_fired.emit(shot)
	return shot
