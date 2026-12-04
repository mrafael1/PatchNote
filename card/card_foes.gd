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
