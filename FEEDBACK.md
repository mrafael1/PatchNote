# Playtest feedback

Raw notes from playtests, newest first. Not decisions: each item becomes work only once the owner
picks it (then PLAN.md gets the milestone). Logs named here stay outside the repo.

## 2026-12-07: friend playtest, build M89.4

Source: the owner watching a friend play (notes), plus that friend's `card_runs.jsonl`
(3 runs; the two downloaded copies are the same file).

### What the player said or showed

1. **Fusion leaves one gun.** After a fusion the player could only hold 1 gun (the hand should
   stay 2). Bug to confirm.
2. **Idea: a "friendly" module.** No details yet: to discuss.
3. **Idea: a "Pokémon" module.** No details yet: to discuss (mechanics only, no names or art).
4. **Upgrades are hard to read.** What an upgrade does is not clear; a mouse-over on the module
   (what the next state gives) seems to be missing.
5. **The armory's 250 CHOOSE reads like selling.** Dragging a chip into the machine for 250 feels
   like a sell feature more than an upgrade. The shop itself is liked ("pretty good").
6. **UI bug: the upgrade draws over the pause menu.** The upgrade (its flash, or the core and its
   tag) sits on top of everything and shows in front of the pause menu.
7. **Getting hit lacks feedback.** The player does not feel hits enough.
8. **Hearts and bits are too hidden.** The health and bits HUD should be more prominent.
9. **Better damage feedback, as a small UI impact.** A small visual hit mark on the UI when
   damage lands (goes with item 7).
10. **A dropped module resets when picked up again.** A module the player drops loses its
    state (upgrades) when it is picked back up. Bug to confirm.
11. **Some modules are a bit too hard to understand.** Not only the upgrades (item 4): what
    some modules do at all is unclear. Named: **Quick-draw**, **Bank**, **Lucky 7**, **Evolve**.

### What the log shows (bot-free, one player)

| Run | Difficulty | Result | Time | Kills | Bits left | Modules at the end | Snaps formed |
|---|---|---|---|---|---|---|---|
| 1 | easy | **win** (ROOT) | 16:16 | 174 | 211 | Teleport 1.0, Evolve OC, Level-up proto, Fusion 1.0 | GROWTH SPURT, OVERVOLT, QUICK MAG |
| 2 | easy | death after 11 s (contact, 0 kills): likely a restart | 0:11 | 0 | 0 | none | none |
| 3 | normal | **win** (ROOT) | 15:44 | 240 | 684 | Lucky 7 proto, Teleport OC, Infinite ammo OC, Champion OC | SPEEDRUN |

- Both real runs won, on easy and on normal, in about 16 minutes each: the game may be too easy
  for this player (one player only, not a tuning verdict).
- 9 upgrades a run, many overclocked modules: upgrades are used, even if they are not well
  understood (item 4).
- 684 bits left at the end of the normal win: late money has little to buy.
- Few snaps: one combo on the card at the end of run 1 and none in run 3. Snaps are rare in
  real play.
- Swaps: 6 in run 1, 2 in run 3.
- The in-game FEEDBACK form was not filled in (`feedback: null`).
