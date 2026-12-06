class_name Difficulty
extends RefCounted
## M84 (PLAN 0.18, the friends playtest; owner 2026-12-05/06): the card run's difficulty. Nothing
## branches on it: it is a set of multipliers RunState.preview_rules folds into WorldRules (after the
## base, before the patches), and the systems read RunState.rules as always.
##   EASY    the game as it was: the identity (every multiplier stays 1.0, an exact no-op, so an
##           Easy run replays draw for draw as before M84).
##   NORMAL  Tuning.card_normal_*: a fight room's common enemies x2 (M85, owner 2026-12-06; M84 had x1.5;
##           CardFoes.crowd, one Tuning value, the extras spread over the room), enemy attack / fire cooldowns and aim / wind-up pauses x0.8, enemy speed x1.1.
##           A room pays the bits Easy pays: its commons share them (CardFoes.SHARE). Bosses read
##           none of it.
## The choice lives in RunState.difficulty (set before a run is built; RunState.reset keeps it) and
## the save's sparse `settings.difficulty` (an old save has none: Easy).

const EASY := 0
const NORMAL := 1
const NAMES: Array[String] = ["easy", "normal"]
const TITLES: Array[String] = ["EASY", "NORMAL"]


## `level` folded into `r` (multiplied, as the patches compose). EASY (or anything unknown) leaves `r` as it is.
static func apply(r: WorldRules, level: int) -> void:
	if level != NORMAL:
		return
	r.enemy_count_mult *= Tuning.card_normal_enemies
	r.enemy_cooldown_mult *= Tuning.card_normal_cooldown
	r.enemy_pause_mult *= Tuning.card_normal_pause
	r.enemy_speed_mult *= Tuning.card_normal_speed


## "easy" / "normal" (telemetry, the tools' --difficulty=).
static func name_of(level: int) -> String:
	return NAMES[clampi(level, 0, NAMES.size() - 1)]


## The level a name stands for (unknown: EASY).
static func from_name(s: String) -> int:
	return maxi(0, NAMES.find(s.strip_edges().to_lower()))


## The saved choice (Settings: absent or wrong reads as EASY).
static func saved() -> int:
	return int(Settings.get_value("difficulty"))


## Keeps `level` as the last choice: in the save's settings, and live for the next run. M86: the
## card run's save stays inert, so CardProfile patches this one key into the file (off in tests
## and tools); SaveGame.set_setting still writes a save that is live (the old game, tests).
static func remember(level: int) -> void:
	level = clampi(level, EASY, NORMAL)
	RunState.difficulty = level
	SaveGame.set_setting("difficulty", level)
	CardProfile.store("difficulty", level)
