class_name CardUpgrades
extends RefCounted
## M126 (mockup v42, owner 2026-12-13: "perfect"): the permanent upgrades, bought with BYTES in the
## hub's UPGRADES workshop and kept by the save (CardProfile: `card_bytes`, `card_upgrades`).
## STARTER KIT and GUN LOCKER go V0.1 -> V1.0 -> OC; EXPANSION BAY and BACKUP SAVE are one install.
## Owner rule 2026-12-13: "rank up is exclusive to level up": no upgrade gives a gun rank.
## The data here is read by the workshop (CardWorkshop) and by the run (CardGame.apply_upgrades);
## a level is -1 (not installed), 0 (V0.1, or the single install), 1 (V1.0), 2 (OC).
## BYTES come from play, never from bits: BYTES_STAGE a stage cleaned, BYTES_WIN more for a won
## run, BYTES_COMBO a secret combo found for the first time, BYTES_TUTORIAL the tutorial done once.

const KIT := "kit"
const GUN := "gun"
const BAY := "bay"
const BACKUP := "backup"
const IDS: Array[String] = [KIT, GUN, BAY, BACKUP]   ## the holograms' order, left to right

const BYTES_STAGE := 10
const BYTES_WIN := 30
const BYTES_COMBO := 15
const BYTES_TUTORIAL := 20

const STATES: Array[String] = ["V0.1", "V1.0", "OC"]

const DEFS := {
	KIT: {"name": "STARTER KIT", "price": [20, 50, 120],
		"lines": ["START WITH 1 OF 2 MODULES", "PICK 1 OF 3", "IT STARTS AT V1.0"],
		"say": "A MODULE BEFORE THE FIRST ROOM."},
	GUN: {"name": "GUN LOCKER", "price": [20, 50, 120],
		"lines": ["PICK YOUR STARTING COMMON GUN", "A SECOND GUN IN THE HOLSTER", "A RARE GUN JOINS THE PICK"],
		"say": "PISTOL, REVOLVER OR SHOTGUN."},
	BAY: {"name": "EXPANSION BAY", "price": [100],
		"lines": ["A 5TH BAY ON YOUR CARD"],
		"say": "ONE MORE SLOT. IT LINKS LIKE THE REST."},
	BACKUP: {"name": "BACKUP SAVE", "price": [60],
		"lines": ["ONCE A RUN: REVIVE WITH 2 HEARTS"],
		"say": "I KEEP A COPY OF YOU. ONE."},
}

## The starter kit's chips (V0.1 two, V1.0 and OC three) and the locker's rare guns (OC adds one).
const KIT_CHOICES: Array[int] = [2, 3, 3]
const RARE_GUNS: Array[String] = ["laser", "launcher"]
const BACKUP_HEARTS := 2.0
## M126.2 (owner 2026-12-13: "5th will be unlocked from the start"): installed on every save for the
## playtest; the rest is bought with BYTES.
const FREE: Array[String] = [BAY]


static func def(id: String) -> Dictionary:
	return DEFS.get(id, {})


## The versions `id` has (3, or 1 for a single install).
static func steps(id: String) -> int:
	return (def(id).get("lines", []) as Array).size()


static func single(id: String) -> bool:
	return steps(id) == 1


## The price of `id`'s next version from `level` (-1: none left).
static func price(id: String, level: int) -> int:
	var p: Array = def(id).get("price", [])
	return int(p[level + 1]) if level + 1 >= 0 and level + 1 < p.size() else -1


## The state tag a level shows ("V0.1", "V1.0", "OC"; "ON" for a single install).
static func tag(id: String, level: int) -> String:
	if level < 0:
		return ""
	return "ON" if single(id) else STATES[clampi(level, 0, 2)]


# --- the save (CardProfile) ------------------------------------------------------------------

static func level(id: String) -> int:
	return CardProfile.upgrade_level(id)


static func bytes() -> int:
	return CardProfile.bytes


## Buys `id`'s next version: true when paid and installed (the save written when on).
static func buy(id: String) -> bool:
	var lv := level(id)
	var cost := price(id, lv)
	if cost < 0 or CardProfile.bytes < cost:
		return false
	return CardProfile.install(id, lv + 1, cost)


## The modules the starter kit may deal: every module the card can hold at the start (sorted ids).
static func kit_pool() -> Array[String]:
	return CardModules.ids()


## The common guns the locker lays out, sorted.
static func common_guns() -> Array[String]:
	var out: Array[String] = []
	for id: String in CardGuns.POOL:
		if CardGuns.TIER[id] == CardGuns.COMMON:
			out.append(id)
	out.sort()
	return out
