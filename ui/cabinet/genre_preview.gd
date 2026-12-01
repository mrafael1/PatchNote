class_name GenrePreview
extends RefCounted
## M64.15 (owner 2026-12-01: "the HUD is finalized before exploring the genres"): the genre slot's
## preview. Before any genre is tried the player reserves the place of "the new gameplay" on the HUD;
## the slot shows one genre's pieces there (Survival's by default, a switch swaps to Arcade's and
## Auto's). No genre runs then, so the cabinet's docks draw from this sample reading: the same shape
## RailState gives for a live path (`path`), with a starting hand, a first level, a full revolver.
##
## Presentation only: fixed data, no RNG, nothing read from or written to the game.

## The kinds in the switch's order (RailState's path kinds): Survival first (owner), Arcade, Auto.
const KINDS: Array[StringName] = [&"ammo", &"hand", &"items"]
const NAMES := {&"ammo": "SURVIVAL", &"hand": "ARCADE", &"items": "AUTO"}


static func _title(id: StringName) -> String:
	var w := WeaponDB.get_weapon(id)
	return w.title if w != null else String(id).capitalize()


static func _card(id: StringName, active: bool, key: String) -> Dictionary:
	return {"title": _title(id), "rank": 1, "active": active, "deep": false, "levels": [] as Array[int], "fused": false,
			"parents": [] as Array[String], "icon": &"", "key": key, "id": id, "tier": &"common", "parent_ids": [],
			"ring": -1.0, "full": false, "armed": false, "draw": ""}


## The sample `path` reading for kind `kind` (an empty path for anything else). Its id is empty: the
## marquee names no genre.
static func path(kind: StringName) -> Dictionary:
	var d := {"kind": &"", "id": &"", "title": "", "preview": true}
	match kind:
		&"hand":
			d.kind = &"hand"
			d.hand = {"cards": [_card(&"pistol", true, "1"), _card(&"shotgun", false, "2")], "max": 2, "link": 0,
					"misfuse": false, "draw_live": false, "misfuse_title": "", "recipe": "", "pair": "", "pack_open": false}
			d.pack = {"on": true, "x": 3, "every": 6, "left": 3, "next": 1, "stack": 1, "key": "", "waiting": 1,
					"cards_next": 3, "cards_max": 3, "tiers": PackedInt32Array([1, 0, 0]), "golds": 0, "plats": 0,
					"pointing": false}
		&"items":
			d.kind = &"items"
			d.items = {"weapons": [{"title": _title(&"pistol"), "rank": 2, "icon": &"", "evo": false, "id": &"pistol",
					"tier": &"common", "launch": false, "rate": 0.0}], "passives": [], "slots": 3, "passive_slots": 2,
					"cap": 6, "hint": "", "level": 1, "xp": 0.4, "gems": 4, "need": 10, "owed": false, "next_choices": 3,
					"evo": {}, "nerfed": [] as Array[StringName]}
		&"ammo":
			d.kind = &"ammo"
			d.ammo = {"title": _title(&"revolver"), "rank": 1, "cap": 3, "left": -1, "total": -1, "icon": &"",
					"sidearm": _title(&"revolver"), "on_sidearm": true, "crates": 0, "magazine": 6, "mag": 4, "reload": -1.0,
					"id": &"revolver", "name": _title(&"revolver"), "sidearm_id": &"revolver", "battery_title": "",
					"battery": -1.0, "battery_full": 0.0, "battery_drops": 0, "sweep": {}}
	return d
