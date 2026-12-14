class_name CardModules
extends RefCounted
## M71b (PLAN 0.16): the modules' registry, as data: id -> its tag, name and script. Ids are
## Strings and every list of them is sorted as Strings (never StringNames: their order is the
## interning order).

## M73: 13 modules; M74: 15 (Infinite ammo, Lucky 7); M75: 21 (Quick-draw, Grapple, Flask,
## Mutation, Bank, Shop); M76: 22 (Path); M77: 24 (Fusion, Evolve); M108: 26 (Katana, Parry); M109: 28 (Transform, Trainer); M130: 29 (Magnet); M131: 30 (Trace); M132: 31 (Overheat); M133: 32 (Undo); M134: 33 (Cursor); M135: 34 (Port forwarding); M136: 35 (Clock). `dash`: the module takes the dash's place.
const DEFS := {
	"anticipation": {"tag": "TIME", "title": "Anticipation", "script": "res://card/modules/mod_anticipation.gd"},
	"auto_fire": {"tag": "CONTROL", "title": "Auto-fire", "script": "res://card/modules/mod_auto_fire.gd"},
	"bank": {"tag": "LOOT", "title": "Bank", "script": "res://card/modules/mod_bank.gd"},
	"booster": {"tag": "LOOT", "title": "Booster", "script": "res://card/modules/mod_booster.gd"},
	"champion": {"tag": "RISK", "title": "Champion", "script": "res://card/modules/mod_champion.gd"},
	"clock": {"tag": "TIME", "title": "Clock", "script": "res://card/modules/mod_clock.gd"},   # M136
	"crates": {"tag": "LOOT", "title": "Crates", "script": "res://card/modules/mod_crates.gd"},
	"cursor": {"tag": "CONTROL", "title": "Cursor", "script": "res://card/modules/mod_cursor.gd"},   # M134
	"evolve": {"tag": "FORGE", "title": "Evolve", "script": "res://card/modules/mod_evolve.gd"},
	"flask": {"tag": "TIME", "title": "Flask", "script": "res://card/modules/mod_flask.gd"},
	"fusion": {"tag": "FORGE", "title": "Fusion", "script": "res://card/modules/mod_fusion.gd"},
	"gold": {"tag": "RISK", "title": "Gold", "script": "res://card/modules/mod_gold.gd"},
	"grapple": {"tag": "MOVE", "title": "Grapple", "script": "res://card/modules/mod_grapple.gd", "dash": true},
	"infinite_ammo": {"tag": "CONTROL", "title": "Infinite ammo", "script": "res://card/modules/mod_infinite_ammo.gd"},
	"katana": {"tag": "FORGE", "title": "Katana", "script": "res://card/modules/mod_katana.gd"},
	"level_up": {"tag": "FORGE", "title": "Level-up", "script": "res://card/modules/mod_level_up.gd"},
	"locked_room": {"tag": "RISK", "title": "Locked room", "script": "res://card/modules/mod_locked_room.gd"},
	"lucky_7": {"tag": "LOOT", "title": "Lucky Charm","script": "res://card/modules/mod_lucky_7.gd"},
	"magnet": {"tag": "LOOT", "title": "Magnet", "script": "res://card/modules/mod_magnet.gd"},   # M130
	"mutation": {"tag": "CHAOS", "title": "Mutation", "script": "res://card/modules/mod_mutation.gd"},
	"overheat": {"tag": "RISK", "title": "Overheat", "script": "res://card/modules/mod_overheat.gd"},   # M132
	"parry": {"tag": "TIME", "title": "Parry", "script": "res://card/modules/mod_parry.gd"},
	"path": {"tag": "MAP", "title": "Path", "script": "res://card/modules/mod_path.gd"},
	"port_forwarding": {"tag": "CONTROL", "title": "Port forwarding", "script": "res://card/modules/mod_port_forwarding.gd"},   # M135
	"quick_draw": {"tag": "CONTROL", "title": "Quick-draw", "script": "res://card/modules/mod_quick_draw.gd"},
	"shop": {"tag": "MAP", "title": "Shop", "script": "res://card/modules/mod_shop.gd"},
	"slow_motion": {"tag": "TIME", "title": "Slow motion", "script": "res://card/modules/mod_slow_motion.gd", "dash": true},
	"swarm": {"tag": "RISK", "title": "Swarm", "script": "res://card/modules/mod_swarm.gd"},
	"teleport": {"tag": "MOVE", "title": "Teleport", "script": "res://card/modules/mod_teleport.gd", "dash": true},
	"time_reload": {"tag": "CONTROL", "title": "Time-reload", "script": "res://card/modules/mod_time_reload.gd"},
	"timer": {"tag": "RISK", "title": "Timer", "script": "res://card/modules/mod_timer.gd"},
	"trace": {"tag": "MOVE", "title": "Trace", "script": "res://card/modules/mod_trace.gd"},   # M131
	"trainer": {"tag": "CONTROL", "title": "Trainer", "script": "res://card/modules/mod_trainer.gd"},
	"transform": {"tag": "CHAOS", "title": "Transform", "script": "res://card/modules/mod_transform.gd"},
	"undo": {"tag": "TIME", "title": "Undo", "script": "res://card/modules/mod_undo.gd"},   # M133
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


## M75 (found by the hitch run): the first slot of a module loaded its script inside that frame
## (12-48 ms each, old modules too). The run asks for every module's script on a loader thread at
## boot; `make` then finds it ready (or waits for the rest of that load only).
static var _warm := false
static var _scripts := {}   ## path -> GDScript, held so a script is never compiled twice


static func warm() -> void:
	if _warm:
		return
	_warm = true
	var paths: Array[String] = []
	for id: String in DEFS:
		paths.append(String(DEFS[id]["script"]))
	paths.sort()
	for p in paths:
		if not ResourceLoader.has_cached(p):
			ResourceLoader.load_threaded_request(p, "GDScript")


## A fresh, unslotted module (null for an unknown id), in `state` (M74: a prototype unless a chip
## that was upgraded comes back).
static func make(id: String, state := CardModule.PROTOTYPE) -> CardModule:
	if not DEFS.has(id):
		return null
	var path := String(DEFS[id]["script"])
	var script: GDScript = _scripts.get(path)
	if script == null and ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		script = ResourceLoader.load_threaded_get(path) as GDScript   # warmed (waits if still loading)
	if script == null:
		script = load(path) as GDScript
	_scripts[path] = script
	var m: CardModule = script.new()
	m.id = id
	m.tag = tag_of(id)
	m.title = title_of(id)
	m.state = clampi(state, CardModule.PROTOTYPE, CardModule.OVERCLOCKED)
	return m
