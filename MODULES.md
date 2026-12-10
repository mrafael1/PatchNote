# Modules: what each state gives (build M108)

Read from the code (each `card/modules/mod_*.gd` header and `core/tuning.gd`), 2026-12-07.
M90 reworked Quick-draw, Bank, Lucky Charm (was Lucky 7) and Evolve's widget.
M108 added Katana (Forge) and Parry (Time): teeth red / violet and violet / cyan.
A module works on the whole card. **Proto** = PROTOTYPE (as found), **1.0** = one upgrade,
**OC** = OVERCLOCKED (two upgrades). **Evolved** = the module sits right below an overclocked
Evolve and is overclocked too. Snap boosts (touching pairs) are listed at the end.

## Control

| Module | Proto | 1.0 | OC | Evolved |
|---|---|---|---|---|
| **Auto-fire** (the gun in hand fires by itself at the nearest visible enemy, 11 tiles; manual fire off) | fires at 75% of the gun's rate | full rate | full rate, and the holstered gun fires too at 40% of its rate | the holstered gun fires at its full rate |
| **Infinite ammo** (no magazine, no reload) | fire rate x0.8 | no penalty | holding fire ramps the rate up to x1.8 over 2.5 s (resets on release) | the ramp starts full (x1.8 from the first shot) |
| **Time-reload** (press R again in the gold window: perfect reload; outside it jams) | a perfect reload makes the first 2 rounds hot | the whole magazine is hot | the whole magazine as BIG rounds (x1.6 size, x1.25 damage) | every reload is perfect, no timing needed (both guns) |
| **Quick-draw** (switching guns boosts every shot's damage for a few seconds; no charge, no condition) | x2 damage for 3 s | x2 for 6 s | x3 for 6 s | a kill during the boost fills it back up |

## Move (replace the dash; the highest one on the card owns the dash key)

| Module | Proto | 1.0 | OC | Evolved |
|---|---|---|---|---|
| **Teleport** (blink 4 tiles toward where you move, 1.6 s cooldown) | blink only | a blast where you left (2 damage) | 2 charges | leaves a decoy that enemies chase for 2.5 s |
| **Grapple** (hook up to 8 tiles: hurts 1, pulls a normal enemy to you; into a wall it pulls you; 1.8 s cooldown) | hurt and pull | the pulled enemy is stunned 0.8 s | the hook then jumps to a second enemy within 4 tiles | the pulled enemy explodes on arrival (2 damage, enemies only) |
| **Slow motion** (hold the dash key; a meter drains, refills after) | slows the world to 40%, you to 70% | time STOPS for everything but you | as 1.0, and a kill during it gives 15% meter back | your shots fired while time is stopped hang, then all go at once |

## Time

| Module | Proto | 1.0 | OC | Evolved |
|---|---|---|---|---|
| **Anticipation** (shows enemy attacks before they land) | attack tells only | also door signs (what waits behind a door) | also a short auto-slow (35% for 0.5 s) when an attack is about to hit you, every 6 s at most | enemy shots fly at 60% speed, wind-ups run at 60% |
| **Flask** (C drinks a charge: 1 heart; a charge refills every 25 kills) | 1 charge | 2 charges | 2 charges, and a drink blocks every hit for 3 s | +1 charge, and every drink heals 2 hearts |
| **Parry** (M108. SPACE takes a short stance, an arc around you; an enemy shot that reaches the arc goes back toward the cursor at x2 damage; a touch is parried too: the attacker slides back 1.25 tiles and is stunned 0.5 s; a boss's shots yes, its body, a slam or a blast no; a parry has no cooldown, a miss cools 1.5 s; the dash stays) | a 0.2 s stance | 0.3 s, and a parry gives the dash back at once | a parry starts OVERDRIVE: 3.5 s of +30% move speed, fire rate and swing speed with a trail; a parry during it refills it | one parry sends back every enemy shot within 2 tiles |

## Loot

| Module | Proto | 1.0 | OC | Evolved |
|---|---|---|---|---|
| **Bank** (15% of every bits gain goes into the bank; a piggy follows and shoots. The savings make it shoot faster and harder at every state: 0+ every 1.5 s for 0.5; 25+ 0.8 s for 1 and its kills bank 2 bits; 50+ 0.65 s for 1.25; 150+ 0.5 s for 1.5) | the piggy reaches 5 tiles | it reaches 9 tiles | it also fires x1.4 faster and x1.5 harder | a second piggy |
| **Booster** (kills fill a gauge; a full gauge stacks a pack; F opens it: bullet-mod cards on the floor) | 1 card a pack | 2 cards (take one, the other fizzles) | 2 cards, and each gun holds 2 mods | every card can be taken, no floor timer |
| **Crates** (crates in fight rooms; break one for loot) | 1 crate a room, bits (4) or a heart | up to 3 crates, and buffs: feet (x1.3 speed) or hands (x0.55 reload), 12 s | broken crates blast nearby enemies (2 damage); stronger buffs (x1.45, x0.4) that stack, up to 30 s | every crate also starts both buffs |
| **Lucky Charm** (was Lucky 7; changes other modules' luck draws only; a gold kill shows both rolls on two reels, other draws pop two dice) | each draw rolled twice, best kept | also no dud (no skull) | every draw is its jackpot | lucky draws happen twice (two reels, two crate contents, an extra card...) |

## Risk

| Module | Proto | 1.0 | OC | Evolved |
|---|---|---|---|---|
| **Champion** (one enemy a room is crowned: x3 HP, pays 12 bits, 18 from 1.0; its kill gives CROWN RUSH: 3 s of +20% fire rate and speed, the player in gold; gun chance 12% / 24% / 12% each) | one champion, bits | 18 bits and a heart; 8% LINK CHIP (one a room) | EVERY common enemy is a champion (each pays; one heart a room; 12% gun each, one a room; 8% LINK CHIP) | a champion also drops a bullet-mod card; the room's first always drops a LINK CHIP |
| **Gold** (all enemies gold, x1.5 HP; each kill spins a reel: coin 3, gem 6, heart, 7, skull) | 22% skulls, no seven | 10% skulls, a seven pays 77 | 10% skulls, a seven pays 154 and a heart | every spin pays at least 7 bits |
| **Swarm** (x1.5 common enemies; every common enemy of the room (the horde) at 75% HP, drawn smaller with a mint mark) | as described | every horde kill pays double bits | every horde enemy pops on death (2 damage, 1.5 tiles, enemies only; the pops chain, each enemy once; allies spared) | an extra fights for you for 3 s after it spawns |
| **Timer** (each room has a par: 5 s + 2.5 s an enemy; under par pays 6 bits) | a par pays the bits | consecutive pars multiply the pay (up to x4); the x4 drops a LINK CHIP and the streak starts again | also a clear under half the par pays double and drops a heart | the par is 25% longer |
| **Locked room** (a fight room seals until clean; then a data cache: 8 bits, 30% rich +6; the opening glints) | bits; 30% a heart | bits, a heart and a gun by the stage's rarity | bits, a heart, a rare-or-better gun (35% epic) and a LINK CHIP | the cache also offers an upgrade core (or 50 bits) |

## Forge

| Module | Proto | 1.0 | OC | Evolved |
|---|---|---|---|---|
| **Level-up** (enemies drop gems; each level ranks a gun up, the only source of ranks) | ranks a random held gun, cap rank 3; then up to +1 max heart | ranks the gun in hand, cap rank 5; then up to +2 max hearts | cap rank 6 (rank 6 unlocks the gun's new mechanic); then up to +3 max hearts | every level also gives +1 max heart, no cap |
| **Evolve** (transforms what it touches; its screen shows what the state evolves: the dash, the gun, the module) | the dash (or the dash module) recovers in 60% of its time | also the gun in hand evolves (family bonus, x1.2 damage) | also the holstered gun, and the overclocked chip right below it evolves; M99.1: a chip below that is not overclocked works one state up while it stays there | (Evolve evolves itself at OC) |
| **Fusion** (G fuses the two held guns into a legendary; slot 2 empties; M99: it keeps the higher rank and both parents' rank-6 mechanics at every state) | two guns fuse into one | a third gun can merge into the legendary (its rank-6 mechanic, the higher rank) | a fourth gun can merge | one more merge (5 guns) |
| **Katana** (M108, reworked M108.3. A blade takes the weapon slot in hand: that gun is stored and an eject gives it back. No magazine; fire is one strong slash toward the cursor: a 1.25-tile lunge (a wall stops it, it stops short of an enemy ahead, no invulnerability), then 8 damage across 150 degrees within 2.2 tiles (M108.4; a hit freezes the game a few frames, a kill a few more), then 0.9 s while the edge recovers (M108.8; was 0.65) (the card's tray and the widget show it); any dash, blink or hook gives the slash back at once (M108.4). The blade rests in a scabbard at the hip and leaves it only through the cut; a glint and a star show when the slash is ready (M108.7). Ranks like a gun: damage, +6% faster recovery a rank. Fusion and the Shop's SELL refuse it; a gun from the floor never takes its slot; Auto-fire slashes at a target within the lunge and the reach; Quick-draw's boost multiplies a cut) | the slash; it cuts no shot | LONG DASH: the classic dash goes 1.6 x as far and cools 1.5 x as long; a kill by the blade brings the dash back at once (Teleport's and the Grapple's cooldown too); the dash cuts nothing | SWORD WAVE: each slash throws its whole stroke toward the cursor (M108.5: the slash's size, cutting every enemy the stroke covers once), half the slash's damage, 6 tiles (its edge one reach further), through enemies; the slot's bullet mods ride it | slashes and waves cut enemy shots |

## Map

| Module | Proto | 1.0 | OC | Evolved |
|---|---|---|---|---|
| **Path** (you pick what the next new room becomes: fight, cache 12 bits, elite, restore 2 hearts) | 2 cards | 3 cards | 3 cards with their exact reward, 1 reroll a stage (R) | rooms you picked give double rewards |
| **Shop** (one shop room a stage: buy with E, SELL kiosk takes a chip or a gun) | heart 15, weapon 35, sell (proto 15, 1.0 40, OC 80) | also a bullet-mod card (25) and a reroll (10), prices 30% lower | everything free (once each) | one free item restocks after every room cleared |

## Chaos

| Module | Proto | 1.0 | OC | Evolved |
|---|---|---|---|---|
| **Mutation** (each fight room gets a rule: rush hour, mitosis, rubber walls, ice floor, giants, big shots; clearing a ruled room pays 8/16/24 by danger) | a rule a room, the bounty | bounty x1.5, and BIT BURST (+3 bits a kill) can show up | as 1.0, and every 3rd ruled room cleared drops an upgrade core | choose between 2 rules at the door (E to swap within 4 s) |

## Card-wide pairs and snaps

Some pairs interact anywhere on the card (for example Grapple + Auto-fire: the hook throws
itself every 3 s; Time-reload + Infinite ammo: free hot rounds every 3 s). Two runs work only
when touching: **STEP MODE** (Level-up, Slow motion, Anticipation in a row) and **HOUSE EDGE**
(those three plus Gold). **FOCUS** (M108.7: Katana + Anticipation, or Katana + Slow motion, anywhere): a slash that kills slows time for a moment. **ONE CUT** (M108: Katana + Parry, anywhere): a parry sends you dashing
through the attacker to its back (M108.3: a real dash, 0.12 s, nothing hurts, your dash's cooldown
untouched), then the blade strikes it, x3 its damage (never a dash through a boss: the strike lands
only within 3 tiles of it); Katana overclocked adds the sword wave, Parry overclocked the
Overdrive. **Katana meets Slow motion or Anticipation** (M108.4, anywhere, any state): a slash that
kills slows the world to 35% for 0.35 s (you too; `card_katana_kill_slow`, 0 turns it off). Touching pairs also **snap** for a small boost:

| Snap | Pair | Boost |
|---|---|---|
| AUTO FIRE ++ | Auto-fire + Infinite ammo | +15% fire rate |
| HAIR TRIGGER | Auto-fire + Quick-draw | +25% draw time |
| LOCK-ON | Auto-fire + Anticipation | +20% auto range |
| OVERVOLT | Time-reload + Infinite ammo | +10% damage |
| QUICK MAG | Time-reload + Crates | -15% reload time |
| STEADY HAND | Quick-draw + Slow motion | +20% draw boost |
| OVERTIME | Timer + Quick-draw | +20% par time |
| DEEP FOCUS | Slow motion + Anticipation | +20% slow meter |
| SIDESTEP | Teleport + Anticipation | -15% blink cooldown |
| BLINK BOMB | Teleport + Swarm | +25% blink blast |
| REEL-IN | Grapple + Auto-fire | -15% hook cooldown |
| SLINGSHOT | Grapple + Crates | +50% thrown crate |
| BOUNTY HOOK | Grapple + Champion | +25% bounty |
| SPEEDRUN | Timer + Teleport | +10% move speed |
| GROWTH SPURT | Level-up + Evolve | +15% XP |
| HOT FORGE | Fusion + Evolve | +15% forged gun damage |
| JACKPOT | Gold + Lucky Charm | -50% skulls |
| GILDED | Gold + Champion | +25% bounty |
| INTEREST | Bank + Shop | +5% bank share |
| STACKED DECK | Booster + Path | +15% pack gauge |
| TOLL ROAD | Gold + Path | +20% reel bits |
| LOCKDOWN | Locked room + Booster | +20% pack gauge |
| SAFE ROOM | Flask + Locked room | +1/4 flask on clear |
| CHAOS ENGINE | Mutation + Swarm | +15% kill bits |
