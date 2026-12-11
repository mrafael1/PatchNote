class_name Look
extends RefCounted
## The active look (PLAN v5 1.7). Static state, like Telemetry and SaveGame: tier 1
## `punchy` (today's feel).
## Presentation only: Feedback, CameraRig, the projectile and the screen overlay read
## it, no gameplay value does (a test greps for that).

const DIR := "res://systems/looks/"
const DEFAULT := DIR + "look_1_punchy.tres"

## M113.5: the card run only ever plays this preset; the other presets and use() are gone.
static var preset: LookPreset = load(DEFAULT)


## "1:punchy" for the F1 overlay.
static func label() -> String:
	return "%d:%s" % [preset.tier, preset.take if preset.take != &"" else "-"]
