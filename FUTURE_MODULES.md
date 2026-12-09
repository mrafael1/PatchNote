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

## 1. Katana (`katana`)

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

## 2. Parry (`parry`)

- **Tag:** active utility / defense.
- **Key:** SPACE (free in a run: movement, the SHIFT / right-click dash and G / E stay as they are).

| State | Effect |
|---|---|
| PROTOTYPE | A short parry stance. A timed parry sends the incoming shot back toward the cursor with bonus damage and resets the parry cooldown (a miss: the normal cooldown). |
| 1.0 | A wider parry window, and a successful parry resets the dash cooldown (and/or shortens the other active cooldowns). |
| OVERCLOCKED | **Overdrive:** a successful parry starts a 3-4 s trance: faster movement, faster fire / swings, a visible trail. |

Open: does it parry melee contact too, or only shots? What does an evolved Parry do?

---

## 3. Secret combo: ONE CUT (`katana` + `parry`)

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

## 5. Monster Tamer (`tamer`), from FEEDBACK 2026-12-08 item 14

- **Idea:** the player's weapons go; the run starts with a small allied creature instead. Up to
  **2** monsters captured in total.
- **Control:** left click sends the monsters to attack a target, or moves them across the arena.
- **Progression (1.0 / OVERCLOCKED):** captured monsters evolve and get stronger.
- **To define:** how a capture happens (weaken then grab? the Grapple?); what PROTOTYPE gives
  beyond the starting creature; what happens to the weapon slots, gun drops and the gun modules
  (Auto-fire, Infinite ammo, Quick-draw, Fusion) while it is slotted; what an eject does (the
  monsters stay, as "what it gave stays", or leave with it).

---

## 6. Monster Transform (`transform`)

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
