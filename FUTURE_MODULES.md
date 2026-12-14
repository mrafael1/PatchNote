# Future modules

Owner ideas for modules not built yet. Not decisions: each one becomes work only once the owner
picks it (then PLAN.md gets the milestone). States use the game's names: PROTOTYPE (V0.1), 1.0
(V1), OVERCLOCKED (OC). Each module also needs its tag, its two teeth colours (CardCombos.EDGES),
its widget per state (the M90 rule: each state its own widget look, no tooltips) and its evolution
(what Evolve overclocked right above it gives).

Design rules that apply to all of them (AGENTS.md 9, PLAN "Read this first"): inspirations give
mechanics only, never names or art; nothing exists until the module is slotted; an eject stops what
it does and keeps what it gave.

---

## 1. Katana (`katana`): BUILT in M108

Built as settled below (PLAN.md 2.10, MODULES.md, `card/modules/mod_katana.gd`). Kept for the record.

- **Tag:** weapon / offense.
- **Slot behaviour:** takes one weapon slot: a fast melee katana.

| State | Effect |
|---|---|
| PROTOTYPE | The katana: fast directional slashes, high close-range burst. Does not destroy enemy shots. |
| 1.0 | **Lethal dash:** the dash passes through enemies and slashes everything along its path. |
| OVERCLOCKED | **Sword wave:** each swing also throws a mid-range energy slash toward the cursor. |

Open: what an evolved Katana does; whether it ranks up like a gun (it sits in a weapon slot) and
whether Fusion may merge it.

---

## 2. Parry (`parry`): BUILT in M108

Built as settled below (PLAN.md 2.10, MODULES.md, `card/modules/mod_parry.gd`). Kept for the record.

- **Tag:** active utility / defense.
- **Key:** SPACE (free in a run: movement, the SHIFT / right-click dash and G / E stay as they are).

| State | Effect |
|---|---|
| PROTOTYPE | A short parry stance. A timed parry sends the incoming shot back toward the cursor with bonus damage and resets the parry cooldown (a miss: the normal cooldown). |
| 1.0 | A wider parry window, and a successful parry resets the dash cooldown (and/or shortens the other active cooldowns). |
| OVERCLOCKED | **Overdrive:** a successful parry starts a 3-4 s trance: faster movement, faster fire / swings, a visible trail. |

Open: does it parry melee contact too, or only shots? What does an evolved Parry do?

---

## 3. Secret combo: ONE CUT (`katana` + `parry`): BUILT in M108

Built as settled below (PLAN.md 2.10). Kept for the record.

Both on the card (anywhere: a secret combo is card-wide, CardCombos.TABLE).

- **Shadow strike:** a successful parry (a shot or a melee hit) teleports the player behind the
  attacker and lands an automatic critical katana strike.
- With Katana overclocked the strike also throws a sword wave; with Parry overclocked it starts or
  extends Overdrive.

The owner's working name was a real game's title; the combo takes its own name (design rule).

---

## 4. Friendly (`friendly`), from FEEDBACK 2026-12-08 item 15

- **Idea:** every enemy in the room turns friendly / non-hostile. The room is cleared another way,
  without the usual combat, with its own non-combat mechanic for bosses.
- **To define:** the clearing mechanic (a timer to survive, a calm meter, touching each enemy,
  a mini task per room?); the boss version; what the states add; whether kill-based modules
  (Level-up, Bank kill bits, Swarm, Champion) get another source of pay.

---

## 5. Monster Tamer (`tamer`): BUILT in M109 as Trainer (`trainer`), from FEEDBACK 2026-12-08 item 14

Built as settled below ("Settled by the owner, 2026-12-09"); what follows is the first idea, kept for the record. As built: MODULES.md and PLAN.md "As built (M109)".

- **Idea:** the player's weapons go; the run starts with a small allied creature instead. Up to
  **2** monsters captured in total.
- **Control:** left click sends the monsters to attack a target, or moves them across the arena.
- **Progression (1.0 / OVERCLOCKED):** captured monsters evolve and get stronger.
- **To define:** how a capture happens (weaken then grab? the Grapple?); what PROTOTYPE gives
  beyond the starting creature; what happens to the weapon slots, gun drops and the gun modules
  (Auto-fire, Infinite ammo, Quick-draw, Fusion) while it is slotted; what an eject does (the
  monsters stay, as "what it gave stays", or leave with it).

---

## 6. Monster Transform (`transform`): BUILT in M109

Built as settled below; the draft that follows was replaced (a kill gauge and a beast form, not a worn monster). The secret combo ALPHA (Trainer + Transform) was built with it.

The owner named it with no details yet. A first draft to react to (my proposal, not the owner's):

- **Idea:** the player takes a defeated monster's form for a while: its body, its attack, its
  speed.
- **States (draft):** PROTOTYPE the last elite killed can be worn for 10 s (a key); 1.0 longer, and
  the form keeps the player's hearts; OVERCLOCKED any monster killed in the room, and its attack
  is stronger.
- **To define:** everything: is it a timed form or permanent until swapped; can it pair with
  Monster Tamer (become one of your monsters)?

---

## Implementation notes (all of them)

- **Hit-stop:** a 2-3 frame freeze, a white flash and a sharp metallic sound on a successful
  parry, a shadow strike's teleport and a lethal-dash kill. Only `core/run_state.gd` writes
  `Engine.time_scale` (lint): use a RunState time factor, as the hit's `CardGame.HURT_STOP` does.
  Every flash respects `reduce_flashing`.
- **Readability:** a clear radial arc around the player during the parry's active frames, so the
  window can be read.
- **RNG:** any random part draws on the RunState streams only (`gameplay_rng` shifts every hash).

---

## Settled by the owner, 2026-12-09 (the v21 modules mockup)

The owner reviewed the mockup (`.check/mockups/v21/modules.html`, design doc beside it) and
confirmed all 16 of its defaults. These win over the open points above. Katana, Parry and ONE CUT
were built in M108; Transform, Trainer and ALPHA were built in M109.

- **Tags and teeth:** Katana FORGE red / violet; Parry TIME violet / cyan; Transform CHAOS mint /
  red; Trainer CONTROL cyan / mint.
- **Keys:** Parry SPACE, Transform Q, capture E.
- **Katana:** ranks up like a gun (cap 5); Fusion refuses it; Evolve counts it as a gun. Slotting it
  stores the gun in hand, an eject gives that gun back. Auto-fire swings at an enemy in reach;
  Quick-draw boosts swings; Infinite ammo and Time-reload do nothing for the blade's slot; bullet
  mods ride the sword wave only. Evolved: swings and waves cut enemy shots.
- **Parry:** also parries a touch (push back, stun 0.5 s); boss shots yes, a boss's body slam no.
  Window 0.2 s (0.3 s from 1.0), miss cooldown 1.5 s, returned shot x2, Overdrive 3.5 s at x1.3.
  Evolved: one parry returns every shot within 2 tiles.
- **ONE CUT** (Katana + Parry): the name stands; a x3 critical; no teleport into a boss.
- **Replaced by the owner, 2026-12-10 (after playing M108.2; built in M108.3):** the blade is held like
  a katana (at the hip, drawn through the cut), fire is one strong slash with a short lunge instead
  of a 3-cut string, the 1.0 lethal dash became a longer classic dash that a blade kill refreshes
  (it cuts nothing), and ONE CUT dashes through the attacker to its back instead of teleporting
  there. Where the tables above say otherwise, this wins.
- **Transform:** a gauge of about 12 kills, kept between rooms; a beast form of 6 s (9 s from 1.0)
  where a hit costs 1 s instead of a heart; 1.0 adds a leap slam on the dash key; OVERCLOCKED: kills
  extend the form (+1.5 s) and it ends with a roar that stuns the room 2 s. In form the guns, the
  Katana and the gun modules wait. Evolved: the form holds the last elite's attack, once per form.
- **Trainer:** the guns stay and the cage starts empty (this replaces "the weapons go, a starting
  creature"). Capture: E beside a common enemy under 25% HP; never an elite, a boss or a module
  carrier; horde enemies yes; a champion joins at LV 3. Team of 1 / 2 / 3 by state; levels 1-5 from
  its own kills; a fallen monster sleeps until the room is cleared; OVERCLOCKED: a LV 5 monster
  grows and gains a second attack. No orders: the team focuses the enemy last hit. A full team
  cannot capture. On eject the team leaves with the module. Evolved: the team shares your bullet
  mods.
- **ALPHA** (Trainer + Transform): the beast takes the form of your highest-level monster and the
  team goes into a frenzy (x1.5, cannot fall).

---

## Ideas the owner liked, 2026-12-13 (after the M118 board mockup v38; not decisions yet)

Drafts from a brainstorm; numbers and details are open. The board (M118) already scales to them
(20 pairs and a 3+ chip row a board, then a second board). **M129 (owner picks 2026-12-14):** the
nine pairs below (all but SMELTER) and the legendaries STAMPEDE and BLADE DANCE are BUILT (PLAN
2.55, MODULES.md); SMELTER and LIVE WIRE stay unpicked.

### Secret pairs

| Name | Pair | Draft effect |
|---|---|---|
| SPIN CYCLE (BUILT M129) | Grapple + Katana | Hooking an enemy with the blade in hand swings you around it in a 360 degree slash. |
| LAST CALL (BUILT M129) | Flask + Champion | A champion's kill refills a flask charge; a drink during CROWN RUSH extends it. |
| HIVE MIND (BUILT M129) | Swarm + Trainer | Capturing a horde enemy captures every horde enemy within 2 tiles as one pack monster. |
| PATIENT ZERO (BUILT M129) | Mutation + Swarm | The room's rule infects the horde: each horde kill passes a short stun (or the pop) on. |
| RICOCHET (BUILT M129) | Parry + Infinite ammo | A parried shot comes back as a burst from your own gun (the rate ramp kept). |
| PIGGYBACK (BUILT M129) | Bank + Trainer | The piggy joins the team: it levels like a monster and its kills bank double. |
| TIME BOMB (BUILT M129) | Timer + Teleport | The blink's blast grows with the par time left; a clear under par recharges both blinks. |
| DOUBLE OR NOTHING (BUILT M129) | Lucky Charm + Locked room | The cache opens twice, but the second opening can spawn an elite instead. |
| SPEED LOADER (BUILT M129) | Time-reload + Quick-draw | A perfect reload counts as a gun switch: it starts the draw boost. |
| SMELTER (owner unsure: explained, awaiting a verdict) | Fusion + Crates | A spare gun dropped on a crate is melted: the crate pays bits and a bullet-mod card. |

### Legendary (3+ chips)

- **BLADE DANCE** (BUILT M129; Katana + Parry + Slow motion; extends ONE CUT): in stopped time every parry
  queues a strike; when time resumes they all land in a chain (as the hung shots do).
  M132.5 (owner 2026-12-15): the chain teleports you to each queued attacker in turn (BUILT).
- **STAMPEDE** (BUILT M129; Trainer + Swarm + Grapple; liked by the owner): the hook, instead of pulling one
  enemy, sends the whole team and pack charging along its line, trampling what is in the way.
- **Turn-by-turn combat** (owner question 2026-12-13, a draft answer, not picked): STEP MODE
  (Level-up + Slow motion + Anticipation, built) plus Trainer, the full card as HOUSE EDGE is. Time
  already moves only when you do; each of your steps becomes a turn in which every monster plays
  its order, and Anticipation shows what each enemy does next turn.
- BULLET HELL (Infinite ammo + Auto-fire + Slow motion): too close to what the three already do
  together (Slow motion evolved hangs the shots); dropped unless it gets its own twist.
- Rejected by the owner: PUPPET MASTER, MARGIN CALL, SPEEDRUN ANY%, OUTBREAK.

### New modules

- **Magnet** (BUILT M130, PLAN 2.56; LOOT): bits, hearts and gems fly to you from across the room; 1.0 bends enemy shots
  slightly off course; OC the pulled bits orbit you and hit enemies. Its four pairs (owner picks
  2026-12-14), BUILT M130: POLARITY (+ Grapple: the hook drags pickups and enemy shots near its
  line), COLD STORAGE (+ Bank: pulled bits bank double), LIGHTNING ROD (+ Parry: from 1.0 the bend
  pulls shots in; a parry returns them all), SCRAPYARD (+ Crates: a broken crate flies at you in
  pieces that hit enemies on the way).
- **Overheat** (RISK; BUILT M132, PLAN 2.58): no cooldown on the dash and the module keys, but each
  use fills a heat bar; a full bar costs a heart. 1.0 makes the active modules x1.25 over half heat,
  OC vents a blast and pays every other time. Reworked M132.2 (PLAN 2.60, owner 2026-12-14): a full
  bar starts a 2 s cooling delay (no keys, red and smoking) at every state; P also a heart, 1.0 only
  the delay (the boost is gone), OC vents and the delay, no heart. Its pairs, BUILT M132: COOLANT (+ Flask: a drink empties
  the bar), RED HOT (+ Parry: a parry vents heat; over half heat the shot goes back burning).
- **Hacking**: later. It needs stage furniture to hack first (turrets and the like).
- Dropped: the "cooler" (an adjacent module acts one state higher): it is what Evolve already does.

---

## Second brainstorm, 2026-12-13: new verbs (liked by the owner; drafts, not decisions)

The owner liked all five modules ("some need tuning, a bit too strong: drag and drop as V1 for
example"), and the combos STRATEGY MODE, SHORT CIRCUIT and HOTFIX. States below are the toned-down
second draft; tags and teeth colours are not chosen.

### Modules

| Module | The verb | PROTOTYPE | 1.0 | OVERCLOCKED |
|---|---|---|---|---|
| TRACE (BUILT M131, PLAN 2.57; MOVE) | Encircle: the dash lays a copper trace; a closed loop short-circuits what is inside | a 2 s trace from the dash only; a loop zaps 2 (M132.2: 4 s, a live wire, loops meet at 2 tiles and zap all) | the trace lasts 3 s and the zap stuns 0.5 s (M132.2: 5 s) | hold the key to lay the trace while walking |
| UNDO (BUILT M133, PLAN 2.64; TIME) | Take it back: a key rewinds you (not the world) | 2 s back, position only, an 8 s cooldown | 3 s back, the magazine too | also the hearts lost in those 3 s, once a room |
| CURSOR (BUILT M134, PLAN 2.65; CONTROL) | The mouse pointer is a body in the room | it pokes what it touches (1 damage, each enemy once a second) | a poke stuns 0.3 s; click-drag moves pickups and crates | click-drag a common enemy and drop it (never an elite or a boss) |
| PORT FORWARDING (BUILT M135, PLAN 2.67; CONTROL) | Redirect: two linked ports, a shot that enters one leaves the other | your shots; the ports last 6 s | the ports stay until replaced; a forwarded shot hits x1.25 (M137.1: the ports last for ever, no boost) | enemy shots are forwarded too (M137.1: and walking into a port carries you) |
| CLOCK (BUILT M136, PLAN 2.69; TIME) | Act on the beat: the CPU clock ticks, the room's light pulses with it | an on-beat shot hits x1.25 | x1.5, and an on-beat dash has no cooldown | three perfect beats in a row fire a burst |

Kept out of the states on purpose (for an evolution or a combo): UNDO's echo that replays and
shoots (BUILT M133 as UNDO's evolution), CURSOR's box-select (BUILT M134 as CURSOR's evolution), PORT FORWARDING carrying the player (BUILT M135 as PORT FORWARDING's evolution; M137.1, owner 2026-12-15: moved to OVERCLOCKED, the evolution is now OVERCHARGE: a shot of yours out of a port hits x1.5 and pierces one more enemy). CLOCK had no evolution drafted: BUILT M136 with the burst as a ring of 12 round the player.

### Combos

- **STRATEGY MODE** (BUILT M128, PLAN 2.51; the Booster hand BUILT M128.1 as STRATEGY DECK, 2.52, removed M132.3 for STRATEGY SQUAD, the Trainer's turn-by-turn team, 2.61; M137.1, owner 2026-12-15: STRATEGY SQUAD is no legendary, the squad's turn simply happens with STRATEGY MODE and the Trainer on the card; owner's design, 2026-12-13; replaces STEP MODE, where Level-up "felt weird"):
  Slow motion + Anticipation + a third module (open; my proposal: Path). Fights become turns, as in
  a tactics game: you input one movement (a move or a dash) and 2 or 3 attacks, your turn ends, the
  enemies play theirs. With Booster as a fourth chip your actions are drawn from a booster each
  turn, by the cards you took. Owner's answers, 2026-12-13: movement is free but limited to a
  distance (a range ring, no grid); always on in fights for now; bosses play in turns too (to be
  revisited if a boss needs changes); HOUSE EDGE is on standby (the owner was not a fan of it).
  **HOUSE EDGE (removed M128, standby):** Level-up + Slow motion + Anticipation + Gold in a row, on
  top of STEP MODE: every action spun one reel, a match paid bits x3, the whole card played the
  house. Removed from the game with STEP MODE (owner 2026-12-14); kept here as a design to revisit.
  Playable mockup: `.check/mockups/v43/strategy.html` (my assumptions, unconfirmed: move 80 px,
  dash 130 px and costs a shot, 2 shots that land at once, the enemies' turn = one second of the
  normal game; with Booster, draw 4 cards and play up to 3).
- **Legendary showcase** (owner approved the mockup 2026-12-14: `.check/mockups/v44/legendary.html`):
  a combo of 3+ chips gets its own 3.3 s skippable moment instead of the SECRET COMBO plate. The
  game stops, the room goes to a dark dither, a board band opens, each member chip rides a cable
  from its bay to a socket, gold traces lock them, "LEGENDARY COMBO" + the name at x3 + one line
  saying the new rule, then a gold chip docks in the buff bar. No rays or halos. Defaults: once a
  run, full stop, reduce_flashing shows the band complete with no white frames or flying chips.
- **SHORT CIRCUIT** (BUILT M131, PLAN 2.57; TRACE + Trainer + Grapple): everything inside a closed loop is captured at
  once; the hook closes loops from afar. **Parked, owner 2026-12-15: could not be procced** (removed
  in M132.5: a loop round enemies while the team has room and the hook flying is too rare to see;
  an old save that found it keeps the name). To bring it back, give it a trigger you meet in a
  normal fight. With it, the pair **JUMPER** (TRACE + Teleport: the blink
  lays trace from where you start to where you land; BUILT M131, owner pick 2026-12-14; removed
  M132.2: the blink line is Trace's default now, a live wire hurting crossers).
- **HOTFIX** (Mutation + Path + Lucky Charm): at each room's door, pick one line of patch notes for
  that room (a nerf to them, a removal, a trade for you). BUILT M137, PLAN 2.70.
- **QUANTIZE** (the rhythm legendary; owner idea 2026-12-15, mockup v46 APPROVED 2026-12-15: "UI is
  perfect", "overall really good"): **Timer + Clock + Infinite ammo** (Timer replaces the idea's Slow
  motion); the player moves tile by tile on the beat; shooting A: the gun fires by itself on the beat.
  BUILT M138, PLAN 2.73 (boss rooms stay real time: their beat patterns are a follow-up).
- **Pairs for the new modules (owner question 2026-12-15):** picked and BUILT M137.2 (PLAN 2.72):
  CLICK TO HOOK (Cursor + Grapple), COPY PASTE (Cursor + Crates), IN TIME (Clock + Time-reload).
  UNDO gets no pairs (owner: those interactions are normal module combos); no Port forwarding pair
  picked.
- Not picked: FORK() (UNDO + Trainer + Slow motion: each undo leaves a replaying past self). The
  four pairs GRIND, THROWAWAY, GRAZE, FRIENDLY FIRE were not commented on.
- **Pairs, round 2 (owner picks 2026-12-15):** picked and BUILT M138.2 (PLAN 2.75): MUTAGEN (Evolve +
  Mutation: the room's rule works for you too), GUN DOG (Fusion + Trainer: feed a spare gun to a
  monster, it fires it), BLOWBACK (Undo + Overheat: a rewind vents the heat where you left), CTRL+Z
  (Undo + Crates: a rewind rebuilds the crates you broke, empty); and CABLE MANAGEMENT as plain
  behaviour, no pair (the hook goes through Port forwarding's ports). Rejected: ADAPTATION, SIDEARM,
  PACKET SNIFFER, CROSS CUT, INDUCTION, SHORT FUSE, OSCILLATOR, TIME LOOP. Trace has no pair yet.
