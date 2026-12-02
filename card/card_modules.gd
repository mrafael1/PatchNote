class_name CardModules
extends RefCounted
## M71b (PLAN 0.16): the modules' registry, as data: id -> its tag, name and script. Ids are
## Strings and every list of them is sorted as Strings (never StringNames: their order is the
## interning order).

const DEFS := {
	"anticipation": {"tag": "TIME", "title": "Anticipation", "script": "res://card/modules/mod_anticipation.gd"},
	"booster": {"tag": "LOOT", "title": "Booster", "script": "res://card/modules/mod_booster.gd"},
	"gold": {"tag": "RISK", "title": "Gold", "script": "res://card/modules/mod_gold.gd"},
	"level_up": {"tag": "FORGE", "title": "Level-up", "script": "res://card/modules/mod_level_up.gd"},
	"slow_motion": {"tag": "TIME", "title": "Slow motion", "script": "res://card/modules/mod_slow_motion.gd"},
	"time_reload": {"tag": "CONTROL", "title": "Time-reload", "script": "res://card/modules/mod_time_reload.gd"},
}


## Every module id, sorted.
static func ids() -> Array[String]:
	var out: Array[String] = []
	for id: String in DEFS:
		out.append(id)
	out.sort()
	return out


static func has(id: String) -> bool:
	return DEFS.has(id)


static func tag_of(id: String) -> String:
	return String(DEFS[id]["tag"]) if DEFS.has(id) else ""


static func title_of(id: String) -> String:
	return String(DEFS[id]["title"]) if DEFS.has(id) else id


## A fresh, unslotted module (null for an unknown id).
static func make(id: String) -> CardModule:
	if not DEFS.has(id):
		return null
	var m: CardModule = (load(String(DEFS[id]["script"])) as GDScript).new()
	m.id = id
	m.tag = tag_of(id)
	m.title = title_of(id)
	return m
