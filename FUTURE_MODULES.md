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
