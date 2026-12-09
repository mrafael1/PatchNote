class_name Unlocks
extends RefCounted
## What is unlocked. M100 (cleanup): the old game gated basics, enemies, the dash, the look and the
## stage set on its save and its campaign sessions (git tag pre-cleanup). The card run always
## played with everything on, which these return: every base enemy, every basic, the classic
## dash moving where you move, no shipped stage set, the tier 1 `punchy` look.

## Every base enemy (EnemyDB.BASES).
const ARCHETYPES: Array[StringName] = EnemyDB.BASES
const FULL_LOOK := {"tier": 1, "take": "punchy"}


## Enemy archetypes that may spawn: all of them.
static func enemies() -> Array[StringName]:
	return ARCHETYPES.duplicate()


## Whether a basic is on: always.
static func has_basic(_id: StringName) -> bool:
	return true


## The classic dash.
static func dash_style() -> StringName:
	return &"classic"


## The dash goes where the player moves (never along the aim).
static func dash_aims() -> bool:
	return false


## No shipped stage set: the base stages.
static func stage_set() -> StageSet:
	return null


## {tier, take}: the full look.
static func look() -> Dictionary:
	return FULL_LOOK.duplicate()
