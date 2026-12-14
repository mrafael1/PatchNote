# Modules: what each state gives (build M137.2)

Read from the code (each `card/modules/mod_*.gd` header and `core/tuning.gd`), 2026-12-07.
M90 reworked Quick-draw, Bank, Lucky Charm (was Lucky 7) and Evolve's widget.
M108 added Katana (Forge) and Parry (Time): teeth red / violet and violet / cyan.
M109 added Transform (Chaos) and Trainer (Control): teeth mint / red and cyan / mint. 28 modules.
M130 added Magnet (Loot): teeth mint / violet. 29 modules.
M131 added Trace (Move, rides the dash, never takes its place): teeth orange / mint. 30 modules.
M132 added Overheat (Risk): teeth orange / violet. 31 modules.
M132.2 reworked Overheat (a full bar's 2 s cooling delay) and Trace (live wire, easier loops, the blink line by default).
M132.5: Trace is drawn by holding the dash key from Prototype (Overclocked: whenever you move, no key; with Slow motion the held key slows and draws), SHORT CIRCUIT parked, BLADE DANCE's chain teleports.
M133 added Undo (Time, a module key): teeth cyan / orange. 32 modules.
M134 added Cursor (Control, a module key for its drag): teeth cyan / mint. 33 modules.
M135 added Port forwarding (Control, a module key): teeth cyan / orange. 34 modules.
M135.1: a closed Trace loop stays lit 2 s (no harm) and the rest of its line goes at once.
M136 added Clock (Time, no key): teeth orange / orange. 35 modules.
M137.1: Undo shows a ghost where its key would take you; Port forwarding re-split (1.0 the ports last for ever, OC enemy shots and the walk-through, Evolved overcharged shots); STRATEGY SQUAD is no legendary (STRATEGY MODE with the Trainer is the squad).
M137.2: three pairs (CLICK TO HOOK, COPY PASTE, IN TIME); the Trainer's E reaches 2.1 tiles (was 1.6).
M138.1: Cursor 1.0 moves the tower's chips in a fight; Undo's icons; CLICK TO HOOK flies all the way to the pointer; COPY PASTE drags crates from Proto; IN TIME marks the beat on the reload bar; QUANTIZE's track.
M138.2: four pairs (MUTAGEN, GUN DOG, BLOWBACK, CTRL+Z); the Grapple's hook goes through Port forwarding's ports (no pair).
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
| **Cursor** (M134. the mouse pointer is a body in the room: a circle of 15 world px at the pointer, shown by a ring; only on the room's floor, never over the HUD, never in the armory or a STRATEGY MODE turn fight. The DRAG: hold its module key (SPACE when it is your only key module) or the middle mouse button over a thing, it follows the pointer and stays where you let go; the right button stays the dash) | it POKES every enemy it touches: 1 damage, each enemy once a second | a poke also stuns 0.3 s (never a boss); the drag moves pickups (bits, hearts, keys, link chips: only over free floor) and crates (as a body: walls and bodies stop them); M138.1: the tower's chips can be dragged and swapped during a fight too (the usual swap, its installs and link previews) | the drag also lifts a common enemy (never an elite, a boss, a carrier or an ally): it does nothing while held but shots still hit it; it wriggles free after 3 s; dropped onto another enemy both take 2; not lifted again for 1 s | BOX-SELECT: a drag press on nothing draws a box; let go, every enemy inside takes 2 and is stunned 0.6 s (never a boss), then 4 s before the next box |
| **Port forwarding** (M135. its module key (SPACE when it is your only key module) places port A at the mouse pointer, the next press port B, a third press replaces the older one; a port is a ring about a tile across and stands only on free floor (never in a wall, on a block or under the HUD). A shot that enters one port leaves the other just outside it, same heading and speed; a shot is forwarded twice at most (no endless loop). Shots only: the guns' shots (laser and rail too), the blade's wave, the piggy's; the Katana's cut and the hook are not shots. A new room or the armory clears the ports. Overheat: each port heats 25%, its cooling delay refuses a port. STRATEGY MODE: the action PORT (1), a click places it; shots go through on both turns) | your shots; the pair goes 6 s after it stands | the ports last for ever (until replaced; M137.1: no damage boost) | enemy shots are forwarded too (at their own damage), and walking into a port carries you to the other (0.15 s of i-frames, then 0.6 s before the next carry; M137.1, was the evolution) | OVERCHARGE (M137.1): a shot of yours out of a port hits x1.5 and pierces one more enemy (once a shot, tinted lime) |

## Move (replace the dash; the highest one on the card owns the dash key)

| Module | Proto | 1.0 | OC | Evolved |
|---|---|---|---|---|
| **Teleport** (blink 4 tiles toward where you move, 1.6 s cooldown) | blink only | a blast where you left (2 damage) | 2 charges | leaves a decoy that enemies chase for 2.5 s |
| **Grapple** (hook up to 8 tiles: hurts 1, pulls a normal enemy to you; into a wall it pulls you; 1.8 s cooldown) | hurt and pull | the pulled enemy is stunned 0.8 s | the hook then jumps to a second enemy within 4 tiles | the pulled enemy explodes on arrival (2 damage, enemies only) |
| **Overheat** (M132; the dash and the module keys have NO cooldown: the dash, Teleport's blink (always full), Grapple's throw, Parry's miss cooldown, Transform's leap; meters stay: Slow motion's meter, Transform's gauge, Flask's charges; each use (a dash, a blink, a throw by the key, a parry stance, a slow started, a leap, a form started, an E capture) heats a bar 25%, it cools 20% a second; nothing heats in the armory; M132.2: a full bar starts a 2 s COOLING delay at every state: no dash, no module key, the bar drains, you glow red and smoke) | a full bar costs a heart and the delay (while you are invulnerable it waits at 100%, and the keys cool as usual meanwhile) | no heart, only the delay | a full bar vents a blast round you (3 tiles, 4 damage) and the delay, no heart | the first full bar of each room has no delay |
| **Trace** (M131; does NOT replace the dash: whatever dash you have, classic, Katana, Grapple's zip to a wall, lays a copper trace along its path; a dash starting within 1.5 tiles of a trace's end carries it on; a piece crossing or ending within 2 tiles of an older piece closes a loop; M132.2: a Teleport blink lays its straight line; every live trace is a live wire: 2 damage to an enemy touching it, once every 0.5 s; M132.5: holding the dash key lays the trace while you walk, at every state; with Slow motion on the card the same held key slows time and draws; M135.1: a closed loop stays lit 2 s, harmless, and the rest of that line disappears at once, so every copper line left can close a new loop) | the trace lasts 4 s after its last piece; a loop zaps every enemy inside (5 damage) | the trace lasts 5 s; the zapped are also stunned 0.5 s (never a boss) | it draws whenever you move, no key needed (M132.5; was: the held key) | a closed loop stays 3 s as a live fence: an enemy crossing it is zapped (2, stunned), once every 0.5 s |
| **Slow motion** (hold the dash key; a meter drains, refills after) | slows the world to 40%, you to 70% | time STOPS for everything but you | as 1.0, and a kill during it gives 15% meter back | your shots fired while time is stopped hang, then all go at once |

## Time

| Module | Proto | 1.0 | OC | Evolved |
|---|---|---|---|---|
| **Anticipation** (shows enemy attacks before they land) | attack tells only | also door signs (what waits behind a door) | also a short auto-slow (35% for 0.5 s) when an attack is about to hit you, every 6 s at most | enemy shots fly at 60% speed, wind-ups run at 60% |
| **Flask** (C drinks a charge: 1 heart; a charge refills every 25 kills) | 1 charge | 2 charges | 2 charges, and a drink blocks every hit for 3 s | +1 charge, and every drink heals 2 hearts |
| **Parry** (M108. SPACE takes a short stance, an arc around you; an enemy shot that reaches the arc goes back toward the cursor at x2 damage; a touch is parried too: the attacker slides back 1.25 tiles and is stunned 0.5 s; a boss's shots yes, its body, a slam or a blast no; a parry has no cooldown, a miss cools 1.5 s; the dash stays) | a 0.2 s stance | 0.3 s, and a parry gives the dash back at once | a parry starts OVERDRIVE: 3.5 s of +30% move speed, fire rate and swing speed with a trail; a parry during it refills it | one parry sends back every enemy shot within 2 tiles |
| **Undo** (M133. its module key rewinds YOU, not the world: you are back where you stood that long ago (the oldest point if the room is younger), a dash stops, 0.25 s of i-frames, a ghost runs back along the path; M138.1: what comes back rises as an icon, a heart with +n, a magazine with an up arrow; M137.1: while the key is ready a translucent cyan ghost of you stands where it would take you, walking your path that far behind you (hidden while the key cools, steady under reduce flashing; in STRATEGY MODE on REWIND's mark); never through a wall; a new room forgets the path; an 8 s cooldown at every state; nothing in a STRATEGY MODE turn fight; Overheat clears the cooldown and a rewind heats 25%) | 2 s back, position only (the magazine stays as it is) | 3 s back, and the gun in hand gets its magazine (and its reload) back | as 1.0, and the hearts lost in those 3 s come back, once a room (a heart lamp goes dark) | the rewind leaves a lime echo that walks the undone path again and fires the shots you fired on it |
| **Clock** (M136. no key: the CPU clock ticks every 0.6 s of game time (100 BPM, the same in every run; it slows with Slow motion); a shot or a dash within 0.1 s of a tick is ON THE BEAT. In a fight the room's light pulses on each tick (a slow, shallow breath under reduce flashing) and a soft tick plays; the widget's needle swings with it, the AIM pointer turns violet while the beat is open. An on-beat shot is ringed in violet, its hit shows ON BEAT. Every pellet of an on-beat trigger counts. STRATEGY MODE: your turn is the beat: its first SHOT is on it, later shots that turn are plain and neither count nor break the streak) | an on-beat shot hits x1.25 | x1.5, and an on-beat dash has no cooldown (the plain dash; a blink's or a hook's cooldown stays) | as 1.0, and three on-beat shots in a row (each on its own beat) fire a BURST: 4 extra shots in a 40 degree fan along the shot at the gun's own damage; an off-beat shot breaks the streak | the burst is a ring of 12 shots round you |

## Loot

| Module | Proto | 1.0 | OC | Evolved |
|---|---|---|---|---|
| **Bank** (15% of every bits gain goes into the bank; a piggy follows and shoots. The savings make it shoot faster and harder at every state: 0+ every 1.5 s for 0.5; 25+ 0.8 s for 1 and its kills bank 2 bits; 50+ 0.65 s for 1.25; 150+ 0.5 s for 1.5) | the piggy reaches 5 tiles | it reaches 9 tiles | it also fires x1.4 faster and x1.5 harder | a second piggy |
| **Booster** (kills fill a gauge; a full gauge stacks a pack; F opens it: bullet-mod cards on the floor) | 1 card a pack | 2 cards (take one, the other fizzles) | 2 cards, and each gun holds 2 mods | every card can be taken, no floor timer |
| **Crates** (crates in fight rooms; break one for loot) | 1 crate a room, bits (4) or a heart | up to 3 crates, and buffs: feet (x1.3 speed) or hands (x0.55 reload), 12 s | broken crates blast nearby enemies (2 damage); stronger buffs (x1.45, x0.4) that stack, up to 30 s | every crate also starts both buffs |
| **Magnet** (M130; every pickup the room drops, bits, hearts, keys, flies to you from across the room; a heart waits while your hearts are full; a wall stops the pull) | the pull | also bends enemy shots coming at you within 2.5 tiles (up to 3 rad/s at you, nothing at the edge: a nudge, not a shield) | a bit pulled from across the room circles you for 1 s and hits each enemy it passes (1 damage), up to 12 at once | the pull goes through walls, and guns lying in the room slide to your feet |
| **Lucky Charm** (was Lucky 7; M134.1 its icon is a four-leaf clover; changes other modules' luck draws only; a gold kill shows both rolls on two reels, other draws pop two dice) | each draw rolled twice, best kept | also no dud (no skull) | every draw is its jackpot | lucky draws happen twice (two reels, two crate contents, an extra card...) |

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
| **Katana** (M108, reworked M108.3. A blade takes the weapon slot in hand: that gun is stored and an eject gives it back. No magazine; fire is one strong slash toward the cursor: a 1.25-tile lunge (a wall stops it, it stops short of an enemy ahead, no invulnerability), then 8 damage across 150 degrees within 2.2 tiles (M108.4; a hit freezes the game a few frames, a kill a few more), then 0.9 s while the edge recovers (M108.8; was 0.65) (the card's tray and the widget show it); any dash, blink or hook gives the slash back at once (M108.4). The blade rests in a scabbard at the hip and leaves it only through the cut; a glint and a star show when the slash is ready (M108.7). Ranks like a gun: damage, +6% faster recovery a rank. Fusion and the Shop's SELL refuse it; a gun from the floor never takes its slot; Auto-fire slashes at a target within the lunge and the reach; Quick-draw's boost multiplies a cut) | the slash; it cuts no shot | DASH RESET (M108.9; the long dash is gone): a kill by the blade brings the dash back at once (Teleport's and the Grapple's cooldown too); the dash is the classic one and cuts nothing | SWORD WAVE: each slash throws its whole stroke toward the cursor (M108.5: the slash's size, cutting every enemy the stroke covers once), half the slash's damage, 6 tiles (its edge one reach further), through enemies; the slot's bullet mods ride it | slashes and waves cut enemy shots |

## Map

| Module | Proto | 1.0 | OC | Evolved |
|---|---|---|---|---|
| **Path** (you pick what the next new room becomes: fight, cache 12 bits, elite, restore 2 hearts) | 2 cards | 3 cards | 3 cards with their exact reward, 1 reroll a stage (R) | rooms you picked give double rewards |
| **Shop** (one shop room a stage: buy with E, SELL kiosk takes a chip or a gun) | heart 15, weapon 35, sell (proto 15, 1.0 40, OC 80) | also a bullet-mod card (25) and a reroll (10), prices 30% lower | everything free (once each) | one free item restocks after every room cleared |

## Chaos

| Module | Proto | 1.0 | OC | Evolved |
|---|---|---|---|---|
| **Mutation** (each fight room gets a rule: rush hour, mitosis, rubber walls, ice floor, giants, big shots; clearing a ruled room pays 8/16/24 by danger) | a rule a room, the bounty | bounty x1.5, and BIT BURST (+3 bits a kill) can show up | as 1.0, and every 3rd ruled room cleared drops an upgrade core | choose between 2 rules at the door (E to swap within 4 s) |
| **Transform** (M109; your kills fill a gauge of 12, kept between rooms; its **module key** (M109.2: Parry, Transform, Booster, Flask and Fusion take SPACE, Q, C, F, G from the top bay down; one alone is on SPACE) on a full gauge: the beast form. Big, a hit costs 1 s of form and not a heart, the fire button is a claw swipe: 4 damage, 2 tiles, a 140 degree cone, one every 0.32 s. In form the guns, the Katana and Auto-fire wait and the weapon cards show a lock; kills in form do not fill the gauge. Q stops being "previous weapon" while the module is slotted) | the form lasts 6 s | 9 s, and the dash key is a leap slam toward the cursor (up to 4.5 tiles, nothing hurts in the air, the landing does 3 within 2 tiles and stuns 0.5 s, one a second) | a kill in form adds 1.5 s (15 s a form at most); the form ends on a roar that stuns the whole room 2 s (never a boss) | Q in form throws the last elite's attack, a ring of 16 shots (2 damage each), once a form; needs an elite killed while the module was slotted |

**Trainer** (M109, a Control module; its row is here beside Transform because the two pair up):

| Module | Proto | 1.0 | OC | Evolved |
|---|---|---|---|---|
| **Trainer** (the guns stay, the cage starts empty. A common enemy at 25% HP or under, or on its last hit point, shows a mint dashed ring; **E** within 2.1 tiles (M137.2; was 1.6) captures it: no kill, no bits, it leaves the room's enemies and joins the team in mint. Never an elite, a boss or a module carrier; a horde enemy yes; a champion joins at LV 3. A monster keeps its kind's attack (melee; spy, pointer, jammer shoot; worm, racer lunge; bomb pops every 3 s), follows you between rooms and stages, has its own HP (3 to 5) and a level 1-5 from its own kills (2, 5, 9, 14), +25% damage a level. No orders: the team goes for the enemy you last hit, else the nearest. A monster at 0 HP sleeps where it fell until the room is cleared, then wakes at full HP. With the team full the ring is grey and E says TEAM FULL. An eject takes the team with it; a chip swapped or upgraded in the armory keeps it) | a team of 1 | a team of 2 | a team of 3; a LV 5 monster grows and gains a shockwave (2 damage, 2 tiles, every 4 s) | the team's shots carry the bullet mods of the gun in your hand |

**Swarm and Trainer are different things.** Swarm (evolved) gives anonymous extras: an extra horde
enemy that fights for you for 3 s after it spawns, stays one of the room's enemies the whole time
and then turns on you. Trainer's team is a roster you build by hand: each monster is its own body,
not an enemy at all (the room clears without it, enemy shots and touches hurt it, yours do not),
it lasts the whole run and it levels.

## Card-wide pairs and snaps

Some pairs interact anywhere on the card (for example Grapple + Auto-fire: the hook throws
itself every 3 s; Time-reload + Infinite ammo: free hot rounds every 3 s). **STRATEGY MODE**
(M128: Slow motion, Anticipation and Path, anywhere on the card) makes every fight turn-based:
on your turn the world waits and you have 3 actions, any mix (M132.4; each costs 1): MOVE in a
5-tile ring, DASH in a wider ring that clears enemy shots on its line, SHOT (it lands at once),
RELOAD; then END TURN (Space, free) plays one second of the normal game; Anticipation draws the enemies' next
second (red lines and rings) and a red "!" on the ghost where you would be hit. Outside fights
the game is real time. With Trainer anywhere on the card too, your team plays as a **squad** (M132.3; M137.1: no legendary of its own, no showcase or CODEX cell: it is how the team works in STRATEGY MODE): after your turn comes the squad's (M132.4): each awake
monster of the team (a HIVE MIND pack is one), one after the other in team order, gets 2 actions,
any mix of MOVE (a 4-tile ring) and ATTACK (its own attack on an enemy in its reach); Tab passes to
the next, and the monsters never act on their own in a turn fight.
M134.1: every module with a verb of its own is a **module action** on your turn, in the panel's
second row (keys 4-9 in bay order, its own module key too unless it is Space; 1 action each, dark
while it cannot act): BLINK (Teleport, a click in its 4-tile ring), HOOK (Grapple, a click: the hook
runs to its end at once), SLASH (Katana), STANCE (Parry: armed for the enemies' whole turn, it ends at
its first parry), DRINK (Flask), REWIND (Undo: back to where your last turn started), PACK (Booster),
FORM, then LEAP from 1.0 (Transform; SHOT is the claws in form), CAPTURE (Trainer, a click on a weak
enemy in reach), FUSE (Fusion), M135 PORT (Port forwarding: a click on free floor places its next
port; shots go through the ports on both turns). Every other module is a **bonus**: its passive works as ever (most on
the enemies' second, when time runs); Auto-fire fires the gun once by itself at END TURN, Cursor
pokes and drags on the enemies' turn, M136 Clock makes each turn's first SHOT the beat. Real-time module keys do nothing in a turn fight.
M128.2: in a turn fight nothing reloads by itself: RELOAD (R) fills the magazine at once for one
action (Time-reload makes the first a turn free; Infinite ammo needs none) and SHOT waits on an empty magazine; elites, champions and bosses take x1.6 damage;
T turns STRATEGY MODE off (real-time fights, the combo stays formed) and on again. (STEP MODE
and HOUSE EDGE are gone since M128.) Combos of three chips or
more (STRATEGY MODE, CHEATER, M129 STAMPEDE and BLADE DANCE, M137 HOTFIX, M138 QUANTIZE; M131's SHORT CIRCUIT parked in M132.5, STRATEGY SQUAD folded into STRATEGY MODE in M137.1) are **legendaries** (M127): the first time one forms in a run the game stops for its 3.3 s showcase
(its chips ride cables into sockets, its name and its rule), then its gold chip sits in the buff bar. **FOCUS** (M108.7: Katana + Anticipation, or Katana + Slow motion, anywhere): a slash that kills slows time for a moment. **ONE CUT** (M108: Katana + Parry, anywhere): a parry sends you dashing
through the attacker to its back (M108.3: a real dash, 0.12 s, nothing hurts, your dash's cooldown
untouched), then the blade strikes it, x3 its damage (never a dash through a boss: the strike lands
only within 3 tiles of it); Katana overclocked adds the sword wave, Parry overclocked the
Overdrive. **ALPHA** (M109: Trainer + Transform, anywhere): the beast takes the shape of your highest-level monster (blue, larger) and while the form lasts the team is in a frenzy: it attacks x1.5 as fast and cannot fall. **Katana meets Slow motion or Anticipation** (M108.4, anywhere, any state): a slash that
kills slows the world to 35% for 0.35 s (you too; `card_katana_kill_slow`, 0 turns it off).
**M129 pairs** (anywhere): **SPIN CYCLE** (Grapple + Katana, the blade in hand: the hook swings you
round the enemy it bites, then a 360 cut x1.5 hits everything within 2.4 tiles of it); **LAST CALL**
(Flask + Champion: a champion's kill refills a flask charge; a drink during CROWN RUSH adds 2 s);
**HIVE MIND** (Swarm + Trainer: capturing a horde enemy takes up to 4 more horde enemies within 2
tiles into one pack monster, its LV the bodies in it); **PATIENT ZERO** (Mutation + Swarm, a room
rule on: a horde death stuns the nearest horde enemy 0.8 s); **RICOCHET** (Parry + Infinite ammo: a
parried shot comes back as a 3-shot burst of your gun, and Infinite ammo's ramp keeps climbing);
**PIGGYBACK** (Bank + Trainer, or since M134.1 Bank + Level-up: the piggy levels 1-5 by its kills
like a monster, shoots the team's target (with no Trainer its own nearest), its kills bank double at
any tier); **TIME BOMB** (Timer + Teleport: while the par runs
every blink blasts, up to +75% bigger and harder with the full par left; a par beaten refills the
blinks); **DOUBLE OR NOTHING** (Lucky Charm + Locked room: the cache opens twice; the second time
it is its bits again, or 35% of the time the stage's elite climbs out, with no key); **SPEED
LOADER** (Time-reload + Quick-draw: a perfect reload counts as a switch and starts the draw boost).
**M129 legendaries** (anywhere): **STAMPEDE** (Trainer + Swarm + Grapple: with a monster awake the
hook key sends the whole team charging down the hook's line, trampling what is in the way for x2
their damage and a push); **BLADE DANCE** (Katana + Parry + Slow motion: while the slow runs every
parry queues a strike, x2 the blade, instead of ONE CUT; when the slow ends the chain plays: M132.5,
every 0.15 s you blink behind the next queued attacker (a floor spot clear of walls) and cut it,
an attacker already dead is skipped, you end at the last one, nothing hurts you meanwhile; a violet
sword path joins the stops, an afterimage stays where you stood, the last cut crosses an X; not
slowed, ONE CUT as before).
**M137 legendary** (anywhere): **HOTFIX** (Mutation + Path + Lucky Charm: walking into a fight room
not cleared, never the boss's, the run stops on a PATCH NOTES card for that room: three lines, one
NERF to them, one REMOVED, one TRADE, one of the three lucky (gold, stronger); 1 / 2 / 3 or a click
patches the room until it is over; the room's Mutation rule shows on the card and can be the
removed line; PLAN 2.70 has the 12 lines).
**M138 legendary** (anywhere): **QUANTIZE** (Timer + Clock + Infinite ammo: a fight room, never the
boss's, snaps to its floor tiles on the Clock's first tick: you step one tile a beat inside +-0.15 s
of the tick (off it a MISS: no step, that beat's shot skipped, the combo reset), the gun fires once
by itself at the pointer on every tick, the enemies step a tile a beat on patterns marked red a beat
ahead (chaser, shooter, charger), a combo of 4 / 8 on-beat actions hits x2 / x3 (damage and kill
bits); Timer's par counts in beats and a par beaten pays again times the best combo; PLAN 2.73;
M138.1: a track plays while the room is snapped, a kick on every tick, PLAN 2.74).
**M130 Magnet pairs** (anywhere): **POLARITY** (Magnet + Grapple: the pickups and enemy shots within
a tile of the flying hook's line ride it back; the pickups are yours, the shots are gone);
**COLD STORAGE** (Magnet + Bank: a bit pulled from across the room also puts 1 bit straight into
the bank); **LIGHTNING ROD** (Magnet 1.0 + Parry: the bend pulls shots in, toward you, instead of
away; a parry also sends back every shot bent in); **SCRAPYARD** (Magnet + Crates: a broken crate
flies at you in 4 pieces that hit each enemy on their way for 2, its loot pulled with them even
through walls).
**M131 Trace**: no combo today (M132.2: JUMPER is gone: a Teleport blink laying its line is Trace's
own behaviour now; M132.5: the legendary SHORT CIRCUIT, Trace + Trainer + Grapple, is parked in
FUTURE_MODULES: it could not really be procced).
**M132 Overheat** (anywhere): **COOLANT** (Overheat + Flask: a drink empties the heat bar); **RED
HOT** (Overheat + Parry: each parry vents 30% heat; a shot parried over half heat goes back burning,
x1.5 damage with a flame trail).
**M137.2 pairs** (anywhere): **CLICK TO HOOK** (Cursor + Grapple: while the pointer is on the floor
the hook key throws straight at it, all the way to it (M138.1; the hook's range capped it before), over what is in between, and catches
the enemy within 24 px of the point, else reels the pickup / chip / core / gun nearest it, else comes
back); **COPY PASTE** (Cursor + Crates: a crate dragged a tile or more and let go leaves a copy on the
tile it was picked up from, once a room; the copy is a normal crate, its loot drawn when it breaks; M138.1:
with the pair the Cursor drags crates from Proto, pickups still from 1.0);
**IN TIME** (Clock + Time-reload: an R press while reloading that lands on the beat, +-0.1 s of a
tick, is a perfect reload wherever the sweep is; M138.1: the reload bar marks the beat's windows in
violet).
**M138.2 pairs** (anywhere): **MUTAGEN** (Evolve + Mutation: the room's rule also works for you while
it is on, a small plate under your feet says how: RUSH HOUR you move x1.25 faster; GIANTS the room's
first hit on you is a heart smaller; ICE FLOOR your hits chill the enemy, x0.6 speed for 1.5 s;
MITOSIS a kill by your gun splits its shot in two half shots; BIG SHOTS the enemies' shots fly x0.7
slower; RUBBER WALLS a shot of yours that bounced hits x1.5; BIT BURST each kill bursts, 1 damage
round it); **GUN DOG** (Fusion + Trainer: the Fusion key with an awake monster beside you (2.1 tiles,
its key cap shows over it) and a second gun held feeds the gun not in hand to it instead of fusing; the
monster holds it and fires its shots, half their damage, half as often, for the rest of the stage;
one gun a monster, a new one replaces it; away from the team the key fuses as ever); **BLOWBACK** (Undo
+ Overheat: a rewind vents the heat bar as a blast at the spot you left, 1.5 to 3.5 tiles wide and up
to 6 damage by the heat; the bar empties and the rewind heats nothing); **CTRL+Z** (Undo + Crates: the
crates you broke inside the rewind's window stand again on their tiles, see-through and empty: cover,
no second loot). **The hook through the ports** (M138.2, no pair: Grapple and Port forwarding on the
card, any state): the hook flies into one port and out of the other, then bites, reels or zips from
there; what it pulls comes back through the same two ports. Touching pairs also **snap** for a small boost:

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
