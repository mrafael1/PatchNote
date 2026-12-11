class_name StageSet
extends Resource
## A run's stages in order (PLAN v6 4). Without the Stages step a run is single(): one
## stage on arena_0 that ends with its prompts, which is the v0.0 run exactly. M113.5:
## the old shipped sets (levels/stages/) and their loader are gone.

const ARENA_0 := "res://levels/arenas/arena_0.tres"

## Debug, bot and test override (`--stages=<id>`, PLAN v6 5): every run plays this
## set. A static, so it survives the scene reloads between runs; null = none.
static var override: StageSet

@export var id: StringName
@export var stages: Array[Resource] = []   ## StageDef
## Shifting (M35): one place whose layout changes, so at a stage change the player stays
## where it stands (unless the new layout puts a block there).
@export var keep_position := false


func size() -> int:
	return stages.size()


func stage(i: int) -> StageDef:
	return stages[i] as StageDef


## The set the next run plays: the override, else the save's shipped Stages take, else
## the one-stage run.
static func for_run() -> StageSet:
	if override != null:
		return override
	var shipped := Unlocks.stage_set()
	return shipped if shipped != null else single()



## What is wrong with this set (empty = fine): stages, goals, arenas.
func problems() -> Array[String]:
	var out: Array[String] = []
	if stages.is_empty():
		out.append("%s has no stage" % id)
	for i in stages.size():
		var s := stages[i] as StageDef
		if s == null or s.arena == null:
			out.append("%s: stage %d has no arena" % [id, i])
			continue
		if not s.goal in StageDef.GOALS:
			out.append("%s: stage %d has an unknown goal '%s'" % [id, i, s.goal])
		if s.prompts < 1 and stages.size() > 1:
			out.append("%s: stage %d of a staged run needs a prompt" % [id, i])
		for p in s.arena.problems(&"topdown"):
			out.append("%s: stage %d: %s" % [id, i, p])
	return out


## The one-stage run: arena_0, ends when the run's prompts are done.
static func single(arena: ArenaDef = null) -> StageSet:
	var s := StageDef.new()
	s.arena = arena if arena != null else load(ARENA_0) as ArenaDef
	s.duration = 0.0
	s.prompts = -1
	var set := StageSet.new()
	set.id = &"single"
	set.stages = [s]
	return set
