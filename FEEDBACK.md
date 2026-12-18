# Playtest feedback

Raw notes from playtests, newest first. Not decisions: each item becomes work only once the owner
picks it (then PLAN.md gets the milestone). Logs named here stay outside the repo.

## 2026-12-18: owner playtest notes after M153

Source: owner notes, 2026-12-18. Not built yet; each becomes work once picked (PLAN.md "Still open" lists them).

1. **A shield that leaves and does not come back (visual):** at the end of its animation the shield starts to go and is never shown again, which reads as a bug; a friend thought the hitbox was broken. Likely Flask's OVERCLOCKED shield ring (`kit_actor.gd` `shield`, `mod_flask.gd` `_shield_look`): to check which shield and make its end read as an end.
2. **Under QUANTIZE the beat's shot is sometimes not on the cursor** (owner, same day: "during quantize, sometimes shot wasn't on cursor"). Suspects: `CardQuantize.aim_point` sends the shot to the middle of a body whose tile or drawn sprite is under the pointer (the 2026-12-15 hitbox polish), so a cursor near an enemy fires at that enemy instead; and `CardQuantize.pointer_world` reads the mouse from `room_at` without the M149 recoil kick / shake offset.
3. **Locked room needs a rework:** with M153's door shut behind you, Locked room's seal adds little and can leave you stuck. Idea: replace the sealed doors with a chest that gives bonuses when you kill every enemy of the room.
4. **Weapon damage and late-game balance (to study):** the armory upgrades no weapons, only passives and links; the only damage raises are Fusion, Level-up and the Booster (plus the red link). Without those modules it gets frustrating. Idea: weapon upgrades (+1, +2, +3) for a bit more damage, with harder mob scaling in the last stages so the content does not go by too fast. (Owner's own idea: it lifts the old "only Level-up ranks" rule for this study.)
5. **Weapons need more difference, the commons most:** the enemy and allied shots look great (M149); the guns should read more apart, starting with the commons (the pistol, shotgun and revolver shots are the same bolt now). Not to fix right away.
6. **Rewards for clearing rooms (to study):** the rooms cleanse and the polish works; what a clear gives as a reward is to study.
8. **Too many chasers:** a lot of the enemies run at you; the stages need more "sniper" types (keep their distance, aim, long telegraphed shots) to vary the fights.
9. **Weapon upgrades replace the armory's guns** (owner, same night, on mockup v56): the +1 / +2 / +3 upgrade of the gun in hand takes the place of the two guns on the armory wall (v56b: https://claude.ai/artifact/KF8ZKWvEqK7GKCzP8grLXw). Open: +15% a step, 50 / 80 / 120 bits, stage 6-7 HP x2.05 / x2.3, M154's late gun odds moved to the elites' drops.
7. **Liked:** the intro, the game and the end; the enemy shots and the allied bolts; the cleansing rooms.

## 2026-12-15: owner picks on the second round of pairs

Source: owner picks, 2026-12-15. All built as M138.2 (PLAN 2.75).

1. **MUTAGEN** (Evolve + Mutation): the room's Mutation rule also works FOR YOU, in your own way.
2. **GUN DOG** (Fusion + Trainer): instead of fusing a spare gun, feed it to a monster; it fires that gun's shots for the rest of the stage, drawn holding it. One gun a monster; a new feed replaces it.
3. **BLOWBACK** (Undo + Overheat): a rewind vents your heat as a blast at the spot you left.
4. **CTRL+Z** (Undo + Crates): crates broken during the rewind window are rebuilt on rewind, without their loot.
5. **CABLE MANAGEMENT, as plain behaviour (not a pair):** the Grapple's hook passes through Port forwarding's ports like a shot, whenever both are on the card.
6. **Rejected:** ADAPTATION, SIDEARM, PACKET SNIFFER, CROSS CUT, INDUCTION, SHORT FUSE, OSCILLATOR, TIME LOOP. Trace stays without a pair.

## 2026-12-15: owner notes after M138 (Clock, Cursor, UNDO, QUANTIZE, the new pairs)

Source: owner notes, 2026-12-15. All built as M138.1 (PLAN 2.74).

1. **Clock, OVERCLOCKED:** the third box's icons (the streak pips) overlap the box's edge; making the burst 2 on-beat shots instead of 3 is fine if that is what it takes to fit.
2. **CURSOR:** drag and drop modules too.
3. **UNDO (rollback):** icons instead of text for what comes back (the heart; the magazine at 1.0).
4. **QUANTIZE:** it needs a beat / a melody during the snapped fight, so the beat is easier to follow and it feels better.
5. **IN TIME (Clock + Time-reload):** show the reload bar when reloading.
6. **CLICK TO HOOK:** the hook's visual must also go to the destination.
7. **COPY PASTE:** the drag should be available from PROTOTYPE.
(From the review of the M138 captures: a MISS sign still floated at x3; the "KEYS: STEP  GUN: AUTO / PAR n BEATS" text sat on the room's bottom-left wall.)

## 2026-12-15: owner picks on the new pairs, the showcase, the Trainer and the rhythm mockup v46

Source: owner notes, 2026-12-15. Items 1-4 built as M137.2 (PLAN 2.72); 5 is M138.

1. **Pairs picked:** CLICK TO HOOK (Cursor + Grapple: the hook goes where you point, a precise grab), COPY PASTE (Cursor + Crates: a dragged crate leaves a copy where it was, once a room), IN TIME (Clock + Time-reload: a reload on the beat is always perfect). UNDO gets no pairs (those interactions are normal module combos); no Port forwarding pair picked.
2. **Legendary showcase:** during the title announcement the cables between the modules should come out of the golden pins on the chips' sides (today they leave from between the pins).
3. **The showcase must not replay** when you leave a room and come back.
4. **Trainer's E capture range a bit bigger.**
5. **Rhythm legendary mockup v46:** "UI is perfect", "overall really good". Shooting A (the gun fires by itself on the beat). Name: QUANTIZE. Timer instead of Slow motion: Timer + Clock + Infinite ammo.

## 2026-12-15: owner notes on Undo, Port forwarding, Clock and STRATEGY SQUAD after M137

Source: owner notes, 2026-12-15. Items 1, 2 and 5 built as M137.1 (PLAN 2.71); 3 nothing to do; 4 and 6 open.

1. **UNDO: a ghost should show where you will go**, so you can read where the key takes you.
2. **PORT FORWARDING re-split:** 1.0 = the ports are infinite (they last until replaced); OVERCLOCKED = enemy shots go through too AND you can walk into a port to come out of the other. The evolution needs a new rule.
3. **CLOCK is perfect.**
4. **A rhythm legendary:** Slow motion + Clock + Infinite ammo, with tile-by-tile movement on the beat. Mockup first.
5. **STRATEGY SQUAD isn't a legendary:** it is just how the squad works in strategy (STRATEGY MODE with the Trainer).
6. **Why do the new modules have no pairs?** (Undo, Cursor, Port forwarding, Clock.)

## 2026-12-15: owner notes on the mouse pointer and Trace after M135

Source: owner notes, 2026-12-15. Built as M135.1 (PLAN 2.68).

1. **There is no game pointer currently:** take the mockup (v45) and use set A.
2. **Trace: the old trace is confusing after a circuit.** When a circuit is created, the "old" trace can't form a circle any more, so it is confusing if you want to make a new circuit. Either the old circuit gets another colour or it disappears after creating the circuit (the circuit could last longer).

## 2026-12-15: owner notes on STRATEGY MODE, PIGGYBACK and the Lucky Charm after M134

Source: owner notes, 2026-12-15. Built as M134.1 (PLAN 2.66).

1. **STRATEGY MODE is a lot better.**
2. **Modules that give mechanics become an action or a bonus in STRATEGY MODE:** a module with a verb of its own (blink, hook, slash, parry, drink, rewind...) should be an action on your turn (it costs an action); every other module keeps working as a bonus.
3. **PIGGYBACK should also form with Level-up** (Bank + Level-up), not only Bank + Trainer.
4. **The Lucky Charm's icon should be a four-leaf clover.**

## 2026-12-15: owner notes on Trace, BLADE DANCE and SHORT CIRCUIT after M132.4

Source: owner notes, 2026-12-15. Built as M132.5 (PLAN 2.63).

1. **Trace: hold to draw from V0.1.** Holding the dash key should lay the trace while walking at every state, not only Overclocked. The dash still lays it too.
2. **Trace Overclocked: it always draws** (no key needed) whenever you move.
3. **Trace + Slow motion: drawing does not work.** Slow motion owns the dash key, so holding it slows time and no line is drawn. Owner pick: with Slow motion on the card, the held key both slows time and draws.
4. **BLADE DANCE: teleport to each parried attacker,** one after the other, a more stylised chain (afterimages, a sword path, a slash on each, a final flourish).
5. **SHORT CIRCUIT can't really be procced:** remove it for now.

## 2026-12-15: owner play of STRATEGY MODE / STRATEGY SQUAD after M132.3

Source: owner notes after playing M132.3, read at 1280 x 720. Built as M132.4 (PLAN 2.62).

1. **The T key tag is still hard to read** (the "T" cap beside REAL TIME on the turn plate, and its copy on the panel at the top and the STRATEGY OFF tag): not polished. It must be a properly sized key cap, like the action bar's caps (1, SPACE), which read well.
2. **Actions become points:** 3 actions a turn, each choice (MOVE, DASH, SHOT, RELOAD) costs 1; no separate move and shot allowances. END TURN costs nothing.
3. **STRATEGY SQUAD: the squad's turn comes after the player's turn.** You play your actions and end the turn; then the monsters play, one after the other, each with its own actions (each choice costs 1); then the enemies.

## 2026-12-14: owner play of STRATEGY MODE after M128.3

Source: owner notes after playing STRATEGY MODE (M128-M128.3), read at 1280 x 720. Built as M132.3 (PLAN 2.61).

1. **A lot better than the first iteration.**
2. **YOUR TURN plate:** a bit lower, so it reads better.
3. **The T key cap** (the toggle tag) is stuck to the top edge: give it margin.
4. **REAL TIME** is not centred inside its box.
5. **The UI at the top** (the panel taking the plate's place when you stand low): same problem, it sits too high; it must come lower.
6. **Remove the legendary STRATEGY DECK.** Make the Trainer the legendary's fourth module instead.
7. **You control your monsters:** in a turn fight each monster gets its own turn, **1 move + 1 action** each.

## 2026-12-14: owner play of Overheat (M132) and Trace (M131)

Source: owner playtest notes after M132.1. Built as M132.2 (PLAN 2.60).

### Overheat

1. **Near perfect.** Keep the feel; only the full bar needs more presence.
2. **Full bar:** the player turns red with smoke rising off it, and a **2 s cooling delay** starts: no dash and no module keys until it ends.
3. **V1.0 is too abstract:** drop the "x1.25 over half heat" boost. At V1.0 a full bar costs no heart, only the delay.
4. **OC is good** as it is (the vent blast).

### Trace

5. **Too hard and the reward too small at V0.1 and V1.0:** a loop is hard to close and pays little. It must be doable from V0.1.
6. **The blink line should be the default** (not a combo): a Teleport blink lays its line, and the line hurts enemies that cross it.

## 2026-12-08: owner review & M95 HUD/snapping pass

Source: owner review of M95 captures and follow-up design notes.

### Visuals & UI / UX

1. **Floating pixels on top teeth:** On the upper teeth of the module housings, 2 pixels remain detached and floating instead of connecting cleanly to the housing body.
2. **Snap visual overlapping cables:** The active connection effect (cables/bridges drawn when a snap triggers) overlaps and messes up the cables above the modules, especially across slots 2, 3, and 4.
3. **OC snapped border vs. teeth:** The extra 1–2 px border added when a module enters the **OC snapped** state slightly degrades the readability of the teeth where they touch (the dark outline of the teeth merges into the dark border outline).
4. **Timer clipping bug (Slot 4):** The internal card/display of the **Timer** module disappears when clipped at the bottom of the rack (slot 4).
5. **Top-left Status Bar & Active Buff Bar:** The M.2/SSD mount, jumper cables, and overall alignment work well for now. Minor micro-polish passes can be saved for later (low priority).
6. **Module Upgrade Station UX rework (Inter-stage / Armory):** Only 2 out of 4 testers understood that the **dice button (`100`)** triggers a random upgrade, and the drop slot for targeted upgrades (`250`) is even less intuitive. Needs a visual and ergonomic overhaul to make the distinction between **Targeted Upgrade (drag-and-drop)** and **Random Upgrade (dice roll)** immediately obvious.

### Balancing & Progression

7. **Useless synergy on Infinite Ammo:** The **Infinite Ammo** module currently has orange teeth granting a reload speed bonus (`-X% reload time`), which serves no purpose with infinite ammo. Replace with a relevant color/stat.
8. **Targeted Upgrade cost:** Lower the cost of choosing a specific module to upgrade from **250 bits to 150 bits** (at 250 bits, the feature isn't worth the investment relative to a run's economy).
9. **Room-oriented module rewards (`Champion`, `Swarm`, `Mutation`, `Locked`):** Too many of these modules pay out almost exclusively in **Bits**, especially at `V0.1` and `V1`. Introduce more rewarding and varied payouts to incentivize equipping them (e.g., healing / max heart, upgrading an equipped module's tier, item/module drops, weapon charges, or permanent stat boosts).
10. **Combat pacing, difficulty & Dash importance:** Increase overall combat pacing and enemy lethality so the **Dash** mechanic and defensive positioning become significantly more important.
11. **Evolve tier-up behavior:** When **Evolve** triggers, it should directly upgrade the boosted module by **1 tier** if it is not already Overclocked (`V0.1 → V1`, `V1 → OC`).
12. **Fusion (`V0.1` → `V1` → `OC`) tier scaling:** Remove the level requirement and give each module tier one direct merge charge into the existing merged gun:
    - **`V0.1`:** Merges 2 guns into 1 (1 merge total).
    - **`V1`:** Allows merging 1 additional gun into the already-merged gun (up to 3 guns combined).
    - **`OC`:** Allows merging 1 more gun into the merged gun (up to 4 guns combined).
13. **Room exit/re-entry spawn reset exploit:** Entering a room, killing an enemy, exiting, and re-entering resets the room's enemy spawns, allowing infinite farming of kills/bits/drops. Room state and killed enemies should persist until the room is cleared (or locking doors on combat start).

### New Gameplay & Module Ideas

14. **"Pokémon / Monster Tamer" Module:** Removes the player's weapons and starts them with a small allied creature. Allows capturing up to **2 monsters** total. **Progression (`V1` / `OC`):** Evolves and strengthens captured monsters. **Active control:** Left-click commands monsters to attack a target or directs their movement across the arena.
15. **"Friendly / Pacifist" Module:** Turns all enemies in the room friendly/non-hostile. Introduces an alternative mechanic to clear or "defeat" rooms without standard combat (including a dedicated non-combat mechanic adapted for **Bosses**).
16. **Grapple (`Grab`) interaction on Modules:** Allow the grapple hook to grab and pull module chips lying on the ground (niche, but fun and fluid for looting).

---

## 2026-12-07: player 2 playtest, build M89.4

Source: `card_runs.jsonl` session `9c4b93406b15ed50` (3 runs in easy difficulty + 1 in-game feedback entry).

### What the log shows

| Run | Difficulty | Result | Time | Kills | Bits left | Modules at the end | Snaps formed |
|---|---|---|---|---|---|---|---|
| 1 | easy | death (Stage 2 `VIRUS.EXE`, projectile) | 9:10 | 60 | 193 | Lucky 7 proto, Champion 1.0, Mutation proto, Crates 1.0 | none |
| 2 | easy | **win** (ROOT) | 19:56 | 244 | 847 | Shop OC, Mutation OC, Evolve OC, Auto-fire OC | HAIR TRIGGER |
| 3 | easy | **win** (ROOT) | 13:47 | 207 | 817 | Timer OC, Lucky 7 OC, Infinite ammo OC, Evolve OC | none |

- **Tutorial skipped, fast adaptation:** The player skipped the tutorial, died on Stage 2 in Run 1 (only 2 upgrades), then immediately adapted and won Runs 2 and 3 with **all 4 modules Overclocked** (8 upgrades per winning run).
- **In-game feedback form (after Run 2):** `again: "yes"`, `difficulty: "right"`, `fun: 5/5`, `note: "NOICE"`.
- **Excess late-game economy:** Both winning runs ended with over **800+ bits unspent** (`847` and `817` out of `985` and `1247` found), confirming that late-game bits lack meaningful sinks.
- **Almost zero swapping / snapping:** Only **1 swap total across all 3 runs** (`0`, `1`, `0`) and only 1 snap formed (`HAIR TRIGGER` in Run 2), confirming that players naturally left modules in pickup order without discovering slot-routing before the M95 color-coded teeth pass.

---

## 2026-12-07: friend playtest, build M89.4

Source: the owner watching a friend play (notes), plus that friend's `card_runs.jsonl`
(3 runs; the two downloaded copies are the same file).

### Remaining open items

1. **Fusion leaves one gun.** After a fusion the player could only hold 1 gun (the hand should
   stay 2). Bug to confirm.
2. **UI bug: the upgrade draws over the pause menu.** The upgrade (its flash, or the core and its
   tag) sits on top of everything and shows in front of the pause menu.
3. **A dropped module resets when picked up again.** A module the player drops loses its
   state (upgrades) when it is picked back up. Bug to confirm.

### What the log shows (bot-free, one player)

| Run | Difficulty | Result | Time | Kills | Bits left | Modules at the end | Snaps formed |
|---|---|---|---|---|---|---|---|
| 1 | easy | **win** (ROOT) | 16:16 | 174 | 211 | Teleport 1.0, Evolve OC, Level-up proto, Fusion 1.0 | GROWTH SPURT, OVERVOLT, QUICK MAG |
| 2 | easy | death after 11 s (contact, 0 kills): likely a restart | 0:11 | 0 | 0 | none | none |
| 3 | normal | **win** (ROOT) | 15:44 | 240 | 684 | Lucky 7 proto, Teleport OC, Infinite ammo OC, Champion OC | SPEEDRUN |

- Both real runs won, on easy and on normal, in about 16 minutes each: the game may be too easy
  for this player (one player only, not a tuning verdict).
- 9 upgrades a run, many overclocked modules: upgrades are used.
- 684 bits left at the end of the normal win: late money has little to buy.
- The in-game FEEDBACK form was not filled in (`feedback: null`).
```[cite: 3, 5]
---

## 2026-12-09: owner playtest, build M102.3

1. **The mascot:** the owner preferred the windowed mascot (to clarify: which window).
2. **The mascot's module offer gives no feedback:** the chip just pops after a clear. Why does it come, and how do other games do it? (Hades: a god shows up and offers a choice.)
3. **Quick-draw boost:** prototype 3 s -> 2 s; 1.0 and OC 6 s -> 4 s.
4. **Jammer (antenna) and other module cancellers:** they should not need to come close. They switch on when the player enters the room, with a short animation.
5. **Enemies die too fast** most of the time.
6. **Threat:** enemies feel more threatening than before. Stage 1 is right and should not be hard. Stage 2, 3 and later still feel easy and need to ramp up.
7. **Bosses:** could be a little more aggressive.
8. **(after M103) The trojan:** do not raise its HP, it already had plenty. Done in M103.1.
9. **(after M103) Enemies sometimes flee:** the stuck detector sent walkers wandering off in the open. Fixed in M103.1.
10. **Module offers:** original, not a classic choice of 3. The owner liked A (a carrier bug holds the stolen chip) + B (a bounty sets its state). Mockup: `.check/mockups/v19/carrier_bounty.html`.
11. **Level-up:** a small nerf (a bit less damage, it is too strong) and no effect at rank 6. Done in M104.
12. **Quick-draw:** a switch during the boost must not refresh it. Done in M104.
13. **Module offers, after mockup v19 (correction: A + D, not A + B; no bounties):** the minimap's generic module icon on an offer room is good. The door must not show the chip's icon; the Anticipation module will. Instead of bounties, other modules interact with the carrier (for example, a carrier made champion by Champion drops its chip at 1.0). Locked room stops a carrier running away, and the player must always have time to kill it. The carrier's boost: per-tag behaviour, or simply a boosted carrier (fire rate, speed or health)? Which is clearer and more thematic? Yes to two carriers in one room later (you choose by which one you kill first).
14. **Spawns:** enemies can spawn really close to the player. Enemies should already be going about their business in the room (as in Enter the Gungeon) and aggro after about 0.3-0.5 s. Proposal: M105.
15. **Module offers, after mockup v20:** destroying (rejecting) the dropped chip takes 3-4 hits, not one (no misclicks). The pull request is only what happens to the chip a carrier drops. A boost per tag is simpler: confirmed. A reject pays bits only (no "another tag next"). Two carriers: you choose one; the second chip vanishes (never both). Built as M106 (first slice: the carrier, the drop, the reject; other modules' hooks and two carriers next).
16. **(playing M106)** Stage 2 had 1 module and 2 upgrades: until stage 4, modules should outnumber upgrades. The boss's defeat should pop a random module (not the mascot throwing it). Anticipation should show the upgrade item, not the module with "+1" on it. "Other than that, pretty happy with the balancing and the new way to get modules." Built as M106.1.
17. **(playing M106)** All enemies seem to be chasers, even the shooters: they should stay away and shoot, and run away when approached. Then: hold position matters most; the run only for the spy and the pointer. Built as M107.
