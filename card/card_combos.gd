class_name CardCombos
extends RefCounted
## M78a (PLAN 0.17, v16 "position is the combo", owner 2026-12-04): chips that fit together link
## when their bays touch. Bays 0-1, 1-2 and 2-3 touch (0 and 3 do not: the tower is a column).
## A combo of n members needs an unbroken run of n filled bays holding exactly its members, in
## any order. Everything here reads slot positions only: no RNG, no state, no tag.
## M78a built 4 of the design's 9 combos, M78b the other 5 (two of them runs: STEP MODE's three in
## any order, HOUSE EDGE the full card). Ids are compared as Strings.
## M80 (owner picks 2026-12-04): five more pairs of the v15 design (IDENTITY THEFT, YEET, PAY TO
## WIN, HIGH NOON, PANIC ROOM). RIGGED was rejected (Lucky 7 already only boosts the others);
## CROSSBREED was not picked.
## M128 (owner 2026-12-14): STEP MODE (Level-up, Slow motion, Anticipation) and HOUSE EDGE (those
## three and Gold) are gone: STRATEGY MODE (Slow motion, Anticipation, Path; card-wide) takes their
## place, fights become turns (CardStrategy). An old save that found them keeps their names; every
## count reads this table, so they are simply not counted.
## M132.3 (owner 2026-12-14): STRATEGY DECK (STRATEGY MODE + Booster, the hand of cards) is gone the
## same way; STRATEGY SQUAD (STRATEGY MODE + Trainer, card-wide) takes its place in the table: in a
## turn fight you move your monsters too. An old save that found STRATEGY DECK keeps the name.
## M137.1 (owner 2026-12-15: "STRATEGY SQUAD isn't a legendary, just how the squad works in
## strategy"): STRATEGY SQUAD is gone from the table the same way (no row, no showcase, no CODEX cell,
## no buff-bar chip); CardStrategy.squad_on() is STRATEGY MODE + the Trainer on the card. An old save
## that found it keeps the name.

const BULLET_TIME := "BULLET TIME"
const HOT_LOOP := "HOT LOOP"
const FISHING_BOT := "FISHING BOT"
const CARD_COUNTING := "CARD COUNTING"
const PARRY_BLINK := "PARRY BLINK"
const DEAD_EYE := "DEAD-EYE"
const ROULETTE_ROUTE := "ROULETTE ROUTE"
const IDENTITY_THEFT := "IDENTITY THEFT"
const YEET := "YEET"
const PAY_TO_WIN := "PAY TO WIN"
const HIGH_NOON := "HIGH NOON"
const PANIC_ROOM := "PANIC ROOM"
const ONE_CUT := "ONE CUT"   ## M108 (owner 2026-12-09): Katana + Parry
const FOCUS := "FOCUS"       ## M108.7 (owner 2026-12-10): Katana + Anticipation, or Katana + Slow motion (two rows, one name)
const ALPHA := "ALPHA"       ## M109 (owner 2026-12-09): Trainer + Transform
const HIGH_ROLLER := "HIGH ROLLER"   ## M117.6 (mockup v36h): Shop + Gold, the shop room's slot machine
const CHEATER := "CHEATER"           ## M117.6: the first legendary combo, Shop + Gold + Lucky 7 (PLAN 0.19.4 "CHEATING"): the rigged machine
const STRATEGY_MODE := "STRATEGY MODE"   ## M128 (owner 2026-12-14): Slow motion + Anticipation + Path: fights are turns
## M129 (owner picks 2026-12-14, FUTURE_MODULES "Ideas the owner liked, 2026-12-13"): nine pairs and
## two legendaries, all on modules that exist. Pairs work card-wide, as every pair does.
const SPIN_CYCLE := "SPIN CYCLE"           ## Grapple + Katana: the hook swings you round its catch, a 360 slash
const LAST_CALL := "LAST CALL"             ## Flask + Champion: a champion's kill refills a charge; a drink in CROWN RUSH lengthens it
const HIVE_MIND := "HIVE MIND"             ## Swarm + Trainer: a horde capture takes the horde near it, one pack monster
const PATIENT_ZERO := "PATIENT ZERO"       ## Mutation + Swarm: a horde death stuns the nearest horde enemy
const RICOCHET := "RICOCHET"               ## Parry + Infinite ammo: a parried shot comes back as a burst of your gun
const PIGGYBACK := "PIGGYBACK"             ## Bank + Trainer, or Bank + Level-up (M134.1: two rows, one name, as FOCUS): the piggy levels like a monster, its kills bank double
const TIME_BOMB := "TIME BOMB"             ## Timer + Teleport: the blink's blast grows with the par left; a par beaten refills the blinks
const DOUBLE_OR_NOTHING := "DOUBLE OR NOTHING"   ## Lucky Charm + Locked room: the cache opens twice; the second may be an elite
const SPEED_LOADER := "SPEED LOADER"       ## Time-reload + Quick-draw: a perfect reload starts the draw boost
const STAMPEDE := "STAMPEDE"               ## Trainer + Swarm + Grapple (legendary): the hook sends the team charging down its line
const BLADE_DANCE := "BLADE DANCE"         ## Katana + Parry + Slow motion (legendary): parries in the slow queue strikes, they land as it ends
## M130 (owner picks 2026-12-14, FUTURE_MODULES "New modules"): the Magnet's four pairs (card-wide).
const POLARITY := "POLARITY"               ## Magnet + Grapple: the hook drags the pickups and enemy shots near its line back with it
const COLD_STORAGE := "COLD STORAGE"       ## Magnet + Bank: a bit pulled from across the room banks double
const LIGHTNING_ROD := "LIGHTNING ROD"     ## Magnet + Parry: from Magnet 1.0 the bend pulls shots in; a parry returns every one bent in
const SCRAPYARD := "SCRAPYARD"             ## Magnet + Crates: a broken crate flies to you in pieces that hit enemies on the way
## M131 (owner picks 2026-12-14): the Trace module's legendary SHORT CIRCUIT (Trace + Trainer +
## Grapple) and pair JUMPER. M132.2 (owner 2026-12-14): JUMPER (Trace + Teleport: the blink lays
## trace) is gone: a blink laying its line is the Trace module's own behaviour now. M132.5 (owner
## 2026-12-15: "the effect can't really be procced"): SHORT CIRCUIT is parked (FUTURE_MODULES). As with
## M128's two, an old save that found either keeps the name; every count reads this table, so they
## are simply not counted.
## M132 (owner approved as drafted 2026-12-14): the Overheat module's pairs (card-wide).
const COOLANT := "COOLANT"                 ## Overheat + Flask: a drink empties the heat bar
const RED_HOT := "RED HOT"                 ## Overheat + Parry: a parry vents heat; over half heat the shot goes back burning
## M137 (owner go 2026-12-15, FUTURE_MODULES "Second brainstorm"): the HOTFIX legendary (card-wide).
const HOTFIX := "HOTFIX"                   ## Mutation + Path + Lucky Charm (legendary): each new fight room, pick one line of its patch notes
## M137.2 (owner picks 2026-12-15): three pairs on the Cursor and the Clock (card-wide).
const CLICK_TO_HOOK := "CLICK TO HOOK"     ## Cursor + Grapple: the hook flies to the pointer and takes what lies there
const COPY_PASTE := "COPY PASTE"           ## Cursor + Crates: a dragged crate leaves a copy where it was picked up, once a room
const IN_TIME := "IN TIME"                 ## Clock + Time-reload: a reload pressed on the beat is always perfect
## M138 (owner approved mockup v46 2026-12-15): the QUANTIZE legendary (card-wide).
const QUANTIZE := "QUANTIZE"               ## Timer + Clock + Infinite ammo (legendary): a fight snaps to its tiles, one step a beat, the gun keeps time (CardQuantize)
## M138.2 (owner picks 2026-12-15): four pairs (card-wide).
const MUTAGEN := "MUTAGEN"                 ## Evolve + Mutation: the room's rule also works for you, in your own way (mod_mutation.gd MINE)
const GUN_DOG := "GUN DOG"                 ## Fusion + Trainer: the Fusion key feeds the spare gun to the monster beside you; it fires it
const BLOWBACK := "BLOWBACK"               ## Undo + Overheat: a rewind vents the heat as a blast where you left
const CTRL_Z := "CTRL+Z"                   ## Undo + Crates: crates broken in the rewind's window stand again, empty
## M117.6: rows of more than two members that work card-wide (anywhere on the card, as the pairs do),
## not as a run of touching bays. M128: STRATEGY MODE too (the newest legendary's way; PLAN Still open).
const ANYWHERE: Array[String] = [CHEATER, STRATEGY_MODE, STAMPEDE, BLADE_DANCE, HOTFIX, QUANTIZE]   # M129: both new legendaries too (M131's SHORT CIRCUIT parked in M132.5); M137: HOTFIX; M137.1: STRATEGY SQUAD folded into STRATEGY MODE; M138: QUANTIZE

## [name, members], in table order (combos() lists what it finds in this order).
const TABLE: Array = [
	[BULLET_TIME, ["slow_motion", "anticipation"]],
	[HOT_LOOP, ["infinite_ammo", "time_reload"]],
	[FISHING_BOT, ["grapple", "auto_fire"]],
	[CARD_COUNTING, ["path", "booster"]],
	[PARRY_BLINK, ["teleport", "parry"]],   # M117.6 (owner: "now that the Parry module exists"): was Teleport + Anticipation
	[DEAD_EYE, ["quick_draw", "slow_motion"]],
	[ROULETTE_ROUTE, ["path", "gold"]],
	[IDENTITY_THEFT, ["grapple", "champion"]],
	[YEET, ["grapple", "crates"]],
	[PAY_TO_WIN, ["bank", "shop"]],
	[HIGH_NOON, ["quick_draw", "timer"]],
	[PANIC_ROOM, ["locked_room", "booster"]],
	[ONE_CUT, ["katana", "parry"]],
	[FOCUS, ["katana", "anticipation"]],
	[FOCUS, ["katana", "slow_motion"]],
	[ALPHA, ["trainer", "transform"]],
	[HIGH_ROLLER, ["shop", "gold"]],
	[SPIN_CYCLE, ["grapple", "katana"]],   # M129: the nine pairs
	[LAST_CALL, ["flask", "champion"]],
	[HIVE_MIND, ["swarm", "trainer"]],
	[PATIENT_ZERO, ["mutation", "swarm"]],
	[RICOCHET, ["parry", "infinite_ammo"]],
	[PIGGYBACK, ["bank", "trainer"]],
	[PIGGYBACK, ["bank", "level_up"]],   # M134.1 (owner 2026-12-15): Level-up forms it too, no Trainer needed
	[TIME_BOMB, ["timer", "teleport"]],
	[DOUBLE_OR_NOTHING, ["lucky_7", "locked_room"]],
	[SPEED_LOADER, ["time_reload", "quick_draw"]],
	[POLARITY, ["magnet", "grapple"]],   # M130: the Magnet's four pairs
	[COLD_STORAGE, ["magnet", "bank"]],
	[LIGHTNING_ROD, ["magnet", "parry"]],
	[SCRAPYARD, ["magnet", "crates"]],
	[COOLANT, ["overheat", "flask"]],   # M132
	[RED_HOT, ["overheat", "parry"]],
	[CLICK_TO_HOOK, ["cursor", "grapple"]],   # M137.2
	[COPY_PASTE, ["cursor", "crates"]],
	[IN_TIME, ["clock", "time_reload"]],
	[MUTAGEN, ["evolve", "mutation"]],   # M138.2
	[GUN_DOG, ["fusion", "trainer"]],
	[BLOWBACK, ["undo", "overheat"]],
	[CTRL_Z, ["undo", "crates"]],
	[CHEATER, ["shop", "gold", "lucky_7"]],
	[STRATEGY_MODE, ["slow_motion", "anticipation", "path"]],
	[STAMPEDE, ["trainer", "swarm", "grapple"]],   # M129: HIVE MIND forms with it
	[BLADE_DANCE, ["katana", "parry", "slow_motion"]],   # M129: ONE CUT and FOCUS form with it (BLADE DANCE wins while slowed)
	[HOTFIX, ["mutation", "path", "lucky_7"]],   # M137: CardHotfix (card/card_hotfix.gd)
	[QUANTIZE, ["timer", "clock", "infinite_ammo"]],   # M138: CardQuantize (card/card_quantize.gd)
]

## M138.2 (owner 2026-12-15): each combo's CODEX number (U01...), frozen: the numbers are M138.1's table
## order (distinct names), new combos take the next free numbers in the order they were added, and a
## removed combo's number is never given again (STEP MODE, HOUSE EDGE, STRATEGY DECK, JUMPER, SHORT
## CIRCUIT and STRATEGY SQUAD left before M138.1 and never had one here). The board's places stay in
## table order; only the label reads this.
const REFS := {
	BULLET_TIME: 1, HOT_LOOP: 2, FISHING_BOT: 3, CARD_COUNTING: 4, PARRY_BLINK: 5, DEAD_EYE: 6, ROULETTE_ROUTE: 7,
	IDENTITY_THEFT: 8, YEET: 9, PAY_TO_WIN: 10, HIGH_NOON: 11, PANIC_ROOM: 12, ONE_CUT: 13, FOCUS: 14, ALPHA: 15,
	HIGH_ROLLER: 16, SPIN_CYCLE: 17, LAST_CALL: 18, HIVE_MIND: 19, PATIENT_ZERO: 20, RICOCHET: 21, PIGGYBACK: 22,
	TIME_BOMB: 23, DOUBLE_OR_NOTHING: 24, SPEED_LOADER: 25, POLARITY: 26, COLD_STORAGE: 27, LIGHTNING_ROD: 28,
	SCRAPYARD: 29, COOLANT: 30, RED_HOT: 31, CLICK_TO_HOOK: 32, COPY_PASTE: 33, IN_TIME: 34, CHEATER: 35,
	STRATEGY_MODE: 36, STAMPEDE: 37, BLADE_DANCE: 38, HOTFIX: 39, QUANTIZE: 40,
	MUTAGEN: 41, GUN_DOG: 42, BLOWBACK: 43, CTRL_Z: 44,   # M138.2
}


## M138.2: combo `name`'s CODEX number (0: none in REFS: a made-up row of a test).
static func ref_of(name: String) -> int:
	return int(REFS.get(name, 0))


## M98 (owner 2026-12-09): what each secret combo does, one tag line (22 characters at most): the
## second line under its passive chip.
const DESC := {
	BULLET_TIME: "KILLS REFILL SLOW-MO", HOT_LOOP: "BAR RELOADS ITSELF", FISHING_BOT: "HOOK THROWS ITSELF",
	CARD_COUNTING: "BEST OF 2 ROUTE HANDS", PARRY_BLINK: "BLINK PARRIES ITS PATH", DEAD_EYE: "SLOW-MO SPLITS SHOTS",
	ROULETTE_ROUTE: "LAST DOOR IS A SPIN",
	IDENTITY_THEFT: "HOOK STEALS CROWNS", YEET: "HOOK THROWS CRATES", PAY_TO_WIN: "SHOP SELLS ON CREDIT",
	HIGH_NOON: "FREE DRAW EACH FIGHT", PANIC_ROOM: "CACHES GIVE PACKS",
	ONE_CUT: "PARRY STRIKES BEHIND", FOCUS: "BLADE KILLS SLOW TIME",
	ALPHA: "BEAST LEADS THE TEAM",
	HIGH_ROLLER: "SHOP RACKS PLAY SLOTS", CHEATER: "THE SLOTS ALWAYS WIN",
	STRATEGY_MODE: "FIGHTS ARE TURNS NOW",
	SPIN_CYCLE: "HOOK SPINS A 360 CUT", LAST_CALL: "CROWNS REFILL FLASKS", HIVE_MIND: "HORDE JOINS AS A PACK",
	PATIENT_ZERO: "HORDE DEATHS STUN", RICOCHET: "PARRIES FIRE BURSTS", PIGGYBACK: "PIGGY LEVELS UP",
	TIME_BOMB: "PAR TIME FEEDS BLINKS", DOUBLE_OR_NOTHING: "CACHES OPEN TWICE", SPEED_LOADER: "PERFECT RELOAD DRAWS",
	STAMPEDE: "HOOK SENDS THE TEAM", BLADE_DANCE: "SLOWED PARRIES CHAIN",
	POLARITY: "HOOK DRAGS LOOT+SHOTS", COLD_STORAGE: "PULLED BITS BANK X2", LIGHTNING_ROD: "PARRY THE BENT SHOTS",
	SCRAPYARD: "CRATES FLY AT YOU",
	COOLANT: "DRINKS EMPTY THE HEAT", RED_HOT: "PARRIES VENT, BURN",   # M132
	HOTFIX: "PATCH EACH FIGHT ROOM",   # M137
	CLICK_TO_HOOK: "HOOK GOES TO POINTER", COPY_PASTE: "DRAGGED CRATES COPY", IN_TIME: "ON-BEAT RELOAD PERFECT",   # M137.2
	QUANTIZE: "FIGHTS SNAP TO A GRID",   # M138
	MUTAGEN: "RULES WORK FOR YOU TOO", GUN_DOG: "FEED A GUN TO A PET",   # M138.2
	BLOWBACK: "REWIND VENTS THE HEAT", CTRL_Z: "REWIND REBUILDS CRATES",
}

## M127 (owner 2026-12-14, mockup v44): a combo of three chips or more is a LEGENDARY: it gets its own
## showcase (LegendShow) instead of the SECRET COMBO plate, the first time it forms in a run. Its
## rule, [the line under its name (drawn x2), the smaller line under that]: what changed, in caps.
const LEGEND := {
	CHEATER: ["THE SLOTS ALWAYS WIN", "THE SHOP'S MACHINE IS RIGGED FOR YOU"],
	STRATEGY_MODE: ["FIGHTS ARE TURNS NOW", "3 ACTIONS A TURN, THEN THE ENEMIES PLAY"],   # M132.4
	STAMPEDE: ["THE HOOK SENDS THE TEAM", "YOUR MONSTERS CHARGE DOWN ITS LINE"],
	BLADE_DANCE: ["SLOWED PARRIES CHAIN", "YOU BLINK TO EACH PARRIED FOE AND CUT"],   # M132.5: the chain teleports
	HOTFIX: ["PATCH EVERY FIGHT", "EACH NEW ROOM: PICK ONE LINE OF ITS NOTES"],   # M137
	QUANTIZE: ["THE FIGHT SNAPS TO THE GRID", "ONE TILE PER BEAT. THE GUN KEEPS TIME."],   # M138 (mockup v46)
}


## M127: true for a legendary: a TABLE row of three members or more (a pair never is).
static func legendary(name: String) -> bool:
	for row: Array in TABLE:
		if String(row[0]) == name and (row[1] as Array).size() >= 3:
			return true
	return false


## M127: legendary `name`'s two rule lines (LEGEND; one not written yet: its DESC, no sub line).
static func legend_lines(name: String) -> Array[String]:
	var l: Array = LEGEND.get(name, [String(DESC.get(name, "")), ""])
	var out: Array[String] = [String(l[0]), String(l[1])]
	return out


## M89 (owner 2026-12-06, "snap boosts"): every module works on the whole card. The two-module
## rows of TABLE are card-wide interactions now (both slotted, anywhere: formed()); only the runs
## (M128: none left; STEP MODE and HOUSE EDGE were the two) still need their bays to touch. What snaps is BOOSTS: two modules that
## work well together, in touching bays, give one small named stat boost (GameCard.boost).
## [tag, [source, other], stat, amount, readout]. The source is the snap's colour (as SOURCE).
## Amounts are fractions (0.15 = +15%; a cooldown or reload stat shortens by it), except
## bank_share (points of share) and flask_clear (a fraction of a flask charge's kills).
const BOOSTS: Array = [
	["AUTO FIRE ++", ["auto_fire", "infinite_ammo"], "fire_rate", 0.15, "+15% FIRE RATE"],
	["HAIR TRIGGER", ["auto_fire", "quick_draw"], "draw_time", 0.25, "+25% DRAW TIME"],
	["LOCK-ON", ["auto_fire", "anticipation"], "autofire_range", 0.2, "+20% AUTO RANGE"],
	["OVERVOLT", ["time_reload", "infinite_ammo"], "damage", 0.1, "+10% DAMAGE"],
	["QUICK MAG", ["time_reload", "crates"], "reload", 0.15, "-15% RELOAD TIME"],
	["STEADY HAND", ["quick_draw", "slow_motion"], "draw_damage", 0.2, "+20% DRAW BOOST"],
	["OVERTIME", ["timer", "quick_draw"], "par_time", 0.2, "+20% PAR TIME"],
	["DEEP FOCUS", ["slow_motion", "anticipation"], "slow_meter", 0.2, "+20% SLOW METER"],
	["SIDESTEP", ["teleport", "anticipation"], "dash_cooldown", 0.15, "-15% BLINK COOLDOWN"],
	["BLINK BOMB", ["teleport", "swarm"], "blink_radius", 0.25, "+25% BLINK BLAST"],
	["REEL-IN", ["grapple", "auto_fire"], "dash_cooldown", 0.15, "-15% HOOK COOLDOWN"],
	["SLINGSHOT", ["grapple", "crates"], "crate_throw", 0.5, "+50% THROWN CRATE"],
	["BOUNTY HOOK", ["grapple", "champion"], "champion_bits", 0.25, "+25% BOUNTY"],
	["SPEEDRUN", ["timer", "teleport"], "move_speed", 0.1, "+10% MOVE SPEED"],
	["GROWTH SPURT", ["level_up", "evolve"], "xp", 0.15, "+15% XP"],
	["HOT FORGE", ["fusion", "evolve"], "forged_damage", 0.15, "+15% FORGED GUN DAMAGE"],
	["JACKPOT", ["gold", "lucky_7"], "skull_cut", 0.5, "-50% SKULLS"],
	["GILDED", ["gold", "champion"], "champion_bits", 0.25, "+25% BOUNTY"],
	["INTEREST", ["bank", "shop"], "bank_share", 0.05, "+5% BANK SHARE"],
	["STACKED DECK", ["booster", "path"], "pack_gauge", 0.15, "+15% PACK GAUGE"],
	["TOLL ROAD", ["gold", "path"], "gold_bits", 0.2, "+20% REEL BITS"],
	["LOCKDOWN", ["locked_room", "booster"], "pack_gauge", 0.2, "+20% PACK GAUGE"],
	["SAFE ROOM", ["flask", "locked_room"], "flask_clear", 0.25, "+1/4 FLASK ON CLEAR"],
	["CHAOS ENGINE", ["mutation", "swarm"], "kill_bits", 0.15, "+15% KILL BITS"],
]


## M117.3 (owner 2026-12-13: a secret combo shows which modules made it): the modules of secret
## combo `name` on a card holding `ids`: the first TABLE row of that name all on it (FOCUS has
## two rows), else its first row's.
static func members_on(name: String, ids: Array) -> Array[String]:
	var out: Array[String] = []
	for row: Array in TABLE:
		if String(row[0]) != name:
			continue
		var all := true
		for m in row[1]:
			if not String(m) in ids:
				all = false
		if all:
			for m in row[1]:
				out.append(String(m))
			return out
	for m in members(name):
		out.append(String(m))
	return out


## M89: true for a row that needs touching bays (a run of 3+ or a boost). M128: never a row that
## works anywhere (ANYWHERE: CHEATER, STRATEGY MODE, STAMPEDE, ...).
static func snaps(name: String) -> bool:
	return boost_row(name).size() > 0 or (members(name).size() > 2 and not name in ANYWHERE)


## M89: the BOOSTS row of tag `name` ([] for none). M95: a LINKS row first (what snaps now).
static func boost_row(name: String) -> Array:
	for row: Array in LINKS:
		if String(row[0]) == name:
			return row
	for row: Array in BOOSTS:
		if String(row[0]) == name:
			return row
	return []


## M93: the modules `id` snaps with (a BOOSTS row with it), in table order.
static func partners(id: String) -> Array[String]:
	var out: Array[String] = []
	for row: Array in BOOSTS:
		var pair: Array = row[1]
		if String(pair[0]) == id:
			out.append(String(pair[1]))
		elif String(pair[1]) == id:
			out.append(String(pair[0]))
	return out


## M95 (owner 2026-12-08, "colour is the boost"): what snaps. Every module has a colour on its top
## teeth and a colour on its bottom teeth (EDGES). Two modules in touching bays snap when, and
## only when, the upper one's bottom colour is the lower one's top colour, whatever the modules
## are; the snap gives that colour's boost. The 24 named pairs of BOOSTS (M89) no longer snap:
## that table stays as a record (partners(), old tests). The secret combos (TABLE) are untouched.
## [tag, [the module whose colour is this link's: its strip, its chip's rim], stat, amount,
## readout, colour (a KitArt ramp)]. Only stats every build has: the gun's and the player's.
const LINKS: Array = [
	["RAPID LINK", ["auto_fire"], "fire_rate", 0.15, "+15% FIRE RATE", "cyan"],
	["POWER LINK", ["swarm"], "damage", 0.1, "+10% DAMAGE", "red"],
	["SWIFT LINK", ["slow_motion"], "move_speed", 0.1, "+10% MOVE SPEED", "violet"],
	["LOADER LINK", ["level_up"], "reload", 0.15, "-15% RELOAD TIME", "orange"],
	["BITS LINK", ["bank"], "kill_bits", 0.15, "+15% KILL BITS", "mint"],
]
## M95: each module's teeth, [top colour, bottom colour].
## M95.2 (owner 2026-12-08, after the playtest): every module has teeth on both edges again (the
## rack keeps one silhouette). The nine one-colour modules (M95.1's terminals: Bank, Champion,
## Flask, Fusion, Locked room, Lucky Charm, Mutation, Shop, Timer) wear their one colour on both
## edges and snap on both; the other fifteen have two colours. 103 of the 552 ordered pairs snap.
## M108: Katana and Parry bring 26 modules: 125 of the 650 ordered pairs snap.
## M109: Transform (mint / red) and Trainer (cyan / mint) bring 28: 149 of the 756.
## M130: Magnet (mint / violet) brings 29: 161 of the 812.
## M131: Trace (orange / mint) brings 30: 172 of the 870.
## M132: Overheat (orange / violet) brings 31: 183 of the 930.
## M133: Undo (cyan / orange) brings 32: 196 of the 992.
## M134: Cursor (cyan / mint) brings 33: 210 of the 1056.
## M135: Port forwarding (cyan / orange) brings 34: 223 of the 1122.
## M136: Clock (orange / orange) brings 35: 235 of the 1190.
## M99 (owner 2026-12-08, FEEDBACK 7): Infinite ammo's top teeth were orange (LOADER LINK, a
## shorter reload, which does nothing with endless ammo): red now (POWER LINK, damage). 105 snap.
const EDGES := {
	"anticipation": ["violet", "cyan"], "auto_fire": ["cyan", "red"], "bank": ["orange", "orange"],
	"booster": ["orange", "mint"], "champion": ["cyan", "cyan"], "crates": ["mint", "red"],
	"evolve": ["red", "violet"], "flask": ["mint", "mint"], "fusion": ["cyan", "cyan"],
	"gold": ["mint", "red"], "grapple": ["mint", "violet"], "infinite_ammo": ["red", "cyan"],
	"katana": ["red", "violet"], "parry": ["violet", "cyan"],   # M108
	"transform": ["mint", "red"], "trainer": ["cyan", "mint"],   # M109
	"magnet": ["mint", "violet"],   # M130: BITS LINK on top (it brings bits), SWIFT LINK under (it bends shots: dodge)
	"overheat": ["orange", "violet"],   # M132: LOADER LINK on top (a hot barrel), SWIFT LINK under (the dash it frees; test_m94: red / mint tops were full)
	"undo": ["cyan", "orange"],   # M133: RAPID LINK on top (TIME's tape), LOADER LINK under (1.0 gives the magazine back; test_m94: cyan tops and orange bottoms had room)
	"cursor": ["cyan", "mint"],   # M134: RAPID LINK on top (CONTROL's cyan), BITS LINK under (it drags the bits; test_m94: cyan tops 5 -> 6, mint bottoms 6 -> 7)
	"port_forwarding": ["cyan", "orange"],   # M135: RAPID LINK on top (shots), LOADER LINK under (test_m94: the only room left: cyan / orange tops 6, orange bottoms 5; now cyan tops 7, orange bottoms 6)
	"clock": ["orange", "orange"],   # M136: LOADER LINK on both edges (test_m94: orange was the only colour under 7 on either edge: tops 6 -> 7, bottoms 6 -> 7)
	"trace": ["orange", "mint"],   # M131: copper (LOADER LINK) on top, BITS LINK under (test_m94 keeps 3-7 of a colour an edge: violet / red were full)
	"level_up": ["orange", "red"], "locked_room": ["orange", "orange"], "lucky_7": ["mint", "mint"],
	"mutation": ["red", "red"], "path": ["violet", "cyan"], "quick_draw": ["red", "cyan"],
	"shop": ["violet", "violet"], "slow_motion": ["violet", "red"], "swarm": ["red", "mint"],
	"teleport": ["violet", "orange"], "time_reload": ["red", "orange"], "timer": ["violet", "violet"],
}


## M95.1: the readout of link `name` with `n` seams of its colour: the amounts add up
## ("+15% FIRE RATE" twice: "+30% FIRE RATE"). "" for an unknown tag. `extra`: what the armory's
## LINK BOOST added to each seam (GameCard.link_extra).
static func stacked_readout(name: String, n: int, extra := 0.0) -> String:
	var row := boost_row(name)
	if row.size() < 5:
		return ""
	var base := String(row[4])
	var cut := base.find("%")
	if cut < 1 or (n <= 1 and extra <= 0.0):
		return base
	return "%s%d%s" % [base[0], roundi((float(row[3]) + extra) * maxi(n, 1) * 100.0), base.substr(cut)]


## M95: module `id`'s teeth colours, [top, bottom] ("" for an unknown module: no teeth).
static func edge_colours(id: String) -> Array[String]:
	var e: Array = EDGES.get(id, ["", ""])
	var out: Array[String] = [String(e[0]), String(e[1])]
	return out


## M95: the colour two modules snap in, `upper` in the bay right over `lower`'s: the upper one's
## bottom colour when it is the lower one's top colour, else "" (no snap).
static func link_colour(upper: String, lower: String) -> String:
	if upper == "" or lower == "":
		return ""
	var c := edge_colours(upper)[1]
	return c if c != "" and c == edge_colours(lower)[0] else ""


## M95: the LINKS tag of colour `colour` ("" for none).
static func link_name(colour: String) -> String:
	for row: Array in LINKS:
		if String(row[5]) == colour:
			return String(row[0])
	return ""


## M94.3: true when `upper` over `lower` snaps. M95: by colour (link_colour).
static func snaps_down(upper: String, lower: String) -> bool:
	return link_colour(upper, lower) != ""


## M89: the boost tag two modules snap into ("" for none).
static func boost_of(a: String, b: String) -> String:
	for row: Array in BOOSTS:
		if (a in row[1]) and (b in row[1]) and a != b:
			return String(row[0])
	return ""


## M89: the module a snap or combo fires from, the colour of its lines ("" for none).
static func source(name: String) -> String:
	if SOURCE.has(name):
		return String(SOURCE[name])
	var row := boost_row(name)
	return String((row[1] as Array)[0]) if row.size() > 0 else ""


## M89: the interactions on now: a pair of TABLE with both members anywhere on the card, a run
## only when its bays touch (find). Table order.
static func formed(ids: Array) -> Array[String]:
	var touching := {}
	for f: Array in find(ids):
		touching[String(f[0])] = true
	var out: Array[String] = []
	for row: Array in TABLE:
		var mem: Array = row[1]
		if mem.size() > 2 and not String(row[0]) in ANYWHERE:   # M117.6: CHEATER works anywhere, as a pair does
			if touching.has(String(row[0])):
				out.append(String(row[0]))
		elif mem.all(func(m: String) -> bool: return m in ids) and not out.has(String(row[0])):   # M108.7: FOCUS has two rows: listed once
			out.append(String(row[0]))
	return out

## M83 (looks only): the module a combo fires from (combo_fired's source; the first one where two
## can fire it). Its colour is the snap's frame lines and the hover tag's text.
const SOURCE := {
	BULLET_TIME: "slow_motion", HOT_LOOP: "time_reload", FISHING_BOT: "auto_fire", CARD_COUNTING: "booster",
	PARRY_BLINK: "teleport", DEAD_EYE: "quick_draw", ROULETTE_ROUTE: "gold",
	IDENTITY_THEFT: "grapple", YEET: "grapple", PAY_TO_WIN: "bank", HIGH_NOON: "quick_draw",
	PANIC_ROOM: "locked_room", ONE_CUT: "parry", FOCUS: "katana", ALPHA: "transform",
	HIGH_ROLLER: "shop", CHEATER: "shop", STRATEGY_MODE: "slow_motion",
	SPIN_CYCLE: "grapple", LAST_CALL: "champion", HIVE_MIND: "trainer", PATIENT_ZERO: "mutation",
	RICOCHET: "parry", PIGGYBACK: "bank", TIME_BOMB: "timer", DOUBLE_OR_NOTHING: "locked_room",
	SPEED_LOADER: "time_reload", STAMPEDE: "grapple", BLADE_DANCE: "parry",
	POLARITY: "magnet", COLD_STORAGE: "magnet", LIGHTNING_ROD: "magnet", SCRAPYARD: "magnet",   # M130
	COOLANT: "overheat", RED_HOT: "overheat",   # M132
	HOTFIX: "mutation",   # M137: the room's rules are Mutation's
	CLICK_TO_HOOK: "cursor", COPY_PASTE: "cursor", IN_TIME: "clock",   # M137.2
	QUANTIZE: "clock",   # M138: the beat is the Clock's
	MUTAGEN: "mutation", GUN_DOG: "trainer", BLOWBACK: "overheat", CTRL_Z: "undo",   # M138.2
}


## The members of combo `name` ([] for an unknown one).
static func members(name: String) -> Array:
	for row: Array in TABLE:
		if String(row[0]) == name:
			return row[1]
	var b := boost_row(name)
	return b[1] if b.size() > 0 else []


## M89: the rows find() matches by their members: the runs of TABLE (M95: no longer BOOSTS; the
## colour links are found seam by seam).
static func snap_rows() -> Array:
	var out: Array = []
	for row: Array in TABLE:
		if (row[1] as Array).size() > 2 and not String(row[0]) in ANYWHERE:
			out.append(row)
	return out


## The combos a layout makes: `ids` the bays' module ids in slot order ("" an empty bay).
## Returns [[name, first bay, last bay]]: the runs in table order (any order of their members),
## then, M95, one colour link per seam whose two edges match (top to bottom; the same tag twice
## when two seams snap in one colour: their boosts add up).
static func find(ids: Array) -> Array:
	var out: Array = []
	for row: Array in snap_rows():
		var want: Array[String] = []
		for m: String in row[1]:
			want.append(m)
		want.sort()
		var n := want.size()
		for a in range(0, ids.size() - n + 1):
			var win: Array[String] = []
			for j in n:
				win.append(String(ids[a + j]))
			if "" in win:
				continue
			win.sort()
			if win == want:
				out.append([String(row[0]), a, a + n - 1])
	for a in range(0, ids.size() - 1):
		var col := link_colour(String(ids[a]), String(ids[a + 1]))
		if col != "":
			out.append([link_name(col), a, a + 1])
	return out


## The combo names spanning each gap (gap g: between bays g and g + 1), size ids.size() - 1.
static func gap_names(ids: Array) -> Array:
	var out: Array = []
	for g in maxi(0, ids.size() - 1):
		out.append([])
	for f: Array in find(ids):
		for g in range(int(f[1]), int(f[2])):
			(out[g] as Array).append(String(f[0]))
	return out


## Which gaps hold a link (a combo spans both its bays).
static func links(ids: Array) -> Array[bool]:
	var out: Array[bool] = []
	for names: Array in gap_names(ids):
		out.append(not names.is_empty())
	return out


## The layout after the unit in bay `from` is dropped on bay `to` (the two trade places; an
## empty bay just takes it).
static func moved(ids: Array, from: int, to: int) -> Array:
	var out := ids.duplicate()
	var a: Variant = out[from]
	out[from] = out[to]
	out[to] = a
	return out


## The swap preview (the whole tutorial): what dropping bay `from`'s unit on bay `to` would do.
## {"link": gaps that would gain a link, "break": gaps that would lose one (and gain none),
## "lose": the bays (today's positions) whose module would lose a combo it is in now}.
static func preview(ids: Array, from: int, to: int) -> Dictionary:
	if from == to or from < 0 or to < 0 or from >= ids.size() or to >= ids.size():
		return {"link": [], "break": [], "lose": []}
	return compare(ids, moved(ids, from, to))


## The layout after the offered module `id` replaces bay `bay`'s.
static func replaced(ids: Array, bay: int, id: String) -> Array:
	var out := ids.duplicate()
	out[bay] = id
	return out


## M78b: the full-card offer's preview: what dropping the offered chip `id` on bay `bay` would do
## (as preview; the replaced bay itself is never in "lose": its widget shows the red dashed edge).
static func preview_replace(ids: Array, bay: int, id: String) -> Dictionary:
	if bay < 0 or bay >= ids.size():
		return {"link": [], "break": [], "lose": []}
	var out := compare(ids, replaced(ids, bay, id))
	(out["lose"] as Array).erase(bay)
	return out


## What going from layout `ids` to layout `then` does to the links (the previews' sets).
static func compare(ids: Array, then: Array) -> Dictionary:
	var out := {"link": [], "break": [], "lose": []}
	var now_g := gap_names(ids)
	var then_g := gap_names(then)
	var then_names := {}
	for f: Array in find(then):
		then_names[String(f[0])] = true
	for g in now_g.size():
		var gained := (then_g[g] as Array).any(func(n: String) -> bool: return not (n in (now_g[g] as Array)))
		# A combo that only moves to another gap is not broken: no red X for it (its old jumper
		# still retracts on the drop). The X warns only of a combo the swap really loses.
		var lost := (now_g[g] as Array).any(func(n: String) -> bool: return not (n in (then_g[g] as Array)) and not then_names.has(n))
		if gained:
			(out["link"] as Array).append(g)
		elif lost:
			(out["break"] as Array).append(g)
	for f: Array in find(ids):
		if then_names.has(String(f[0])):
			continue
		for b in range(int(f[1]), int(f[2]) + 1):
			if not (b in (out["lose"] as Array)):
				(out["lose"] as Array).append(b)
	(out["lose"] as Array).sort()
	return out


## M83: the names the swap preview shows (compare's gaps): {"gain": {gap: names that would form
## there}, "lose": {gap: names the drop would lose for good}}.
static func preview_names(ids: Array, then: Array) -> Dictionary:
	var cmp := compare(ids, then)
	var now_g := gap_names(ids)
	var then_g := gap_names(then)
	var then_names := {}
	for f: Array in find(then):
		then_names[String(f[0])] = true
	var gain := {}
	var lose := {}
	for g: int in cmp["link"]:
		gain[g] = (then_g[g] as Array).filter(func(n: String) -> bool: return not (n in (now_g[g] as Array)))
	for g: int in cmp["break"]:
		lose[g] = (now_g[g] as Array).filter(func(n: String) -> bool: return not then_names.has(n))
	return {"gain": gain, "lose": lose}
