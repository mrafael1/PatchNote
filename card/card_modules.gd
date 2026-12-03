class_name CardModules
extends RefCounted
## M71b (PLAN 0.16): the modules' registry, as data: id -> its tag, name and script. Ids are
## Strings and every list of them is sorted as Strings (never StringNames: their order is the
## interning order).

## M73: 13 modules; M74: 15 (Infinite ammo, Lucky 7). `dash`: the module takes the dash's place.
const DEFS := {
	"anticipation": {"tag": "TIME", "title": "Anticipation", "script": "res://card/modules/mod_anticipation.gd"},
	"auto_fire": {"tag": "CONTROL", "title": "Auto-fire", "script": "res://card/modules/mod_auto_fire.gd"},
	"booster": {"tag": "LOOT", "title": "Booster", "script": "res://card/modules/mod_booster.gd"},
	"champion": {"tag": "RISK", "title": "Champion", "script": "res://card/modules/mod_champion.gd"},
	"crates": {"tag": "LOOT", "title": "Crates", "script": "res://card/modules/mod_crates.gd"},
	"gold": {"tag": "RISK", "title": "Gold", "script": "res://card/modules/mod_gold.gd"},
	"infinite_ammo": {"tag": "CONTROL", "title": "Infinite ammo", "script": "res://card/modules/mod_infinite_ammo.gd"},
	"level_up": {"tag": "FORGE", "title": "Level-up", "script": "res://card/modules/mod_level_up.gd"},
	"locked_room": {"tag": "RISK", "title": "Locked room", "script": "res://card/modules/mod_locked_room.gd"},
	"lucky_7": {"tag": "LOOT", "title": "Lucky 7", "script": "res://card/modules/mod_lucky_7.gd"},
	"slow_motion": {"tag": "TIME", "title": "Slow motion", "script": "res://card/modules/mod_slow_motion.gd", "dash": true},
	"swarm": {"tag": "RISK", "title": "Swarm", "script": "res://card/modules/mod_swarm.gd"},
	"teleport": {"tag": "MOVE", "title": "Teleport", "script": "res://card/modules/mod_teleport.gd", "dash": true},
	"time_reload": {"tag": "CONTROL", "title": "Time-reload", "script": "res://card/modules/mod_time_reload.gd"},
	"timer": {"tag": "RISK", "title": "Timer", "script": "res://card/modules/mod_timer.gd"},
}


## True for a module that takes the dash's place (the swap panel shows it before it is slotted).
static func replaces_dash(id: String) -> bool:
	return DEFS.has(id) and bool((DEFS[id] as Dictionary).get("dash", false))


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


## A fresh, unslotted module (null for an unknown id), in `state` (M74: a prototype unless a chip
## that was upgraded comes back).
static func make(id: String, state := CardModule.PROTOTYPE) -> CardModule:
	if not DEFS.has(id):
		return null
	var m: CardModule = (load(String(DEFS[id]["script"])) as GDScript).new()
	m.id = id
	m.tag = tag_of(id)
	m.title = title_of(id)
	m.state = clampi(state, CardModule.PROTOTYPE, CardModule.OVERCLOCKED)
	return m
