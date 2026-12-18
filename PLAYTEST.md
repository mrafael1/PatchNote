# Next playtest: M117, the tutorial (PLAN 2.37)

- **The new stages have their own bosses (M164, mockup v61):** OVERVOLT (POWER SUPPLY): four pylons, arcs along three sides of their square, the resting side moves round each time. THE BIN (RECYCLE BIN): throws rubbish on marked rings, its adds leave files, it swallows files to heal (walk over them first), its lid shuts in phase 2. DEFAULT CUBE (SANDBOX): drops copies of itself on a marked spot and shoves them along a shown lane. NIMBUS (THE CLOUD): curtains of rain with one gap, lightning rings, and the arena goes dark for a few seconds at a time in phase 2. Each has its own music. To judge: every number is a first guess. Too easy, too hard, unclear?
- **The new stages have their own monsters (M163, mockup v61):** two new enemies a stage, in place of some of the slot's. POWER SUPPLY: FUSE (blows a ring of sparks just after it dies: do not kill it at your feet) and SURGE (plugs into a capacitor: that pair arcs twice as often). RECYCLE BIN: TEMP (weak, in fours, each leaves a file) and CRUMPLE (rolls in a line, bounces three times, rests; it shreds files it rolls over). SANDBOX: T-POSE (slides in straight lines through boxes) and GIZMO (drags a box onto a marked spot). THE CLOUD: DRIZZLE (floats over you and rains down) and UPLINK (its shot lands on a gold ring, even when you hide in a bank). To judge: readable? Too many of one kind?
- **The new stages have their own elites (M162, mockup v61):** on POWER SUPPLY, RECYCLE BIN, SANDBOX and THE CLOUD the elite room now holds that stage's own elite. THE BREAKER drops its lever and every capacitor pair charges at once. UNDELETE restores every deleted file at once (walk over the files first). NOCLIP floats through boxes and its fan of three shots passes through cover. THUNDERHEAD turns the nearest cloud bank dark (it hurts inside) and marks spots that lightning strikes a second later. To judge: fair? Are the tells clear?
- **The new stages have their own music (M161, mockup v61):** POWER SUPPLY, RECYCLE BIN, SANDBOX and THE CLOUD no longer borrow the music of the stage they replace. Each has its own loop (calm, and a fight layer while a room's enemies live), one more layer while the stage's elite is alive, and a boss theme at its own tempo that takes over in the boss room and hands back when the boss dies. The other seven stages are unchanged. Their own monsters, elites and bosses come next (M162 on).
- **Fixes (M160.1):** a perfect reload's hot rounds keep their gun's pierce and bounces (they used to blow up on the first enemy and stop, so a laser lost most of its damage on a line); the boss's health bar moved down under the top row (it was hidden under the passives bar).
- **FULL STAGE CLEAR (M160):** clear every fight room of a stage (all but the boss's) and the stage pays a bonus: 40 bits plus 15 per stage, and a heart back (at full health, 15 more bits instead). Once per stage. The map lights up gold room by room and keeps a gold frame and a "100%" tag; a gold pulse runs over the floor and a "100% STAGE CLEAR" banner shows the pay.
- **RECYCLE BIN, a new stage 3 (M159d, mockup v60):** some runs play RECYCLE BIN in THE HEAP's place (half the seeds): a floor of flattened paper, manila folders for cover, the bin's green mesh walls. Same rooms and enemies as THE HEAP. Its hazard is RESTORE: a bug you kill leaves its deleted file (a page with a red cross). A lime ring fills round it, and in 4 seconds the bug comes back. Walk over the file first to shred it for 2 bits. The room only clears once every file is gone. Go straight there: `godot --path . -- --inert-save --stage=2 --variant=bin`.
- **POWER SUPPLY, a new stage 2 (M159c, mockup v60):** some runs play POWER SUPPLY in THE BOARD's place (half the seeds): black steel plates, hazard stripes, copper transformer coils. Same rooms and enemies as THE BOARD. Its hazard is ARC: pairs of blue capacitors stand in the fight rooms; a pair lights up and draws a dashed line, then an arc snaps along it, hurting you and any enemy on it. Lure bugs into the line, or shoot a capacitor to burst it and kill its pair for good. Go straight there: `godot --path . -- --inert-save --stage=1 --variant=psu`.
- **THE CLOUD, a new stage 6 (M159b, mockup v60):** some runs play THE CLOUD in NETWORK's place (half the seeds): the one bright stage, a sky-blue floor, white cloud walls, floating white server cabinets. Same rooms, enemies, elite and boss as NETWORK. Its hazard is DRIFT: two cloud banks float slowly across each room. A bank breaks sight both ways: snipers cannot see you through or inside one (a PORT SCANNER's cone stops at it), and it hides the bugs and shots under it. You are always drawn on top, so you never lose yourself. Go straight there: `godot --path . -- --inert-save --stage=5 --variant=cloud`.
- **SANDBOX, a new stage 5 (M159a, mockup v60):** some runs now play SANDBOX in stage 5's place (half the seeds; the same seed always plays the same stages): a test level inside a virtual machine, a grey dev grid with its X and Y axes, untextured grey boxes (now and then one missing its texture). Same rooms, enemies, elite and boss as RASTER. Its hazard is GREYBOX: during a fight a dotted gold square marks a spot near you, and a second later a box drops there as new cover (walls for everyone: it blocks shots and a RAYTRACER's sight). Standing under it costs a heart and pushes you out; a bug under it is crushed. Up to four boxes a room; they stay for the stage. The stage's name shows under the minimap. To go straight there: `godot --path . -- --inert-save --stage=4 --variant=sandbox`.
- **Snipers (M158, mockup v58):** three new enemies keep their distance and fire long, telegraphed shots. RASTER's **RAYTRACER** is a lens on a tripod: its dashed ray trails you, fills a bar while it sees you, then turns solid red for half a second and fires one fast shot down it, so side-step after the red. NETWORK's **PORT SCANNER** sits on the north wall and sweeps a cyan cone: get caught and it turns red, a reticle closes on your spot, and three shots land there. NETWORK's **REROUTE** stands on the cable-tray crossings, charges a lime line, fires once and hops along the trays away from you; catch it in the moment after it lands. Their shots smash the prop they hit, and walls and props block their sight. A room can hold any number of them. The two static ones also come back in SOURCE.
- **NETWORK is easier to read (M157):** stage 6 has one light now: the packets running the cable trays light the floor under them, and that is all (the trays no longer glow, packets have no halo). Fewer packets run at once, in cyan or lime instead of white, so they no longer look like shots. The floor's blue byte stamps and the tray clamps are dimmer and fewer, so enemies and their shots stand out.
- **Parry's ring ends when the parry does (M156.1):** the ring around you used to stay a moment after the parry window had closed, so it looked active when it was not. Now it disappears the instant the stance ends, with one faint dotted flicker; if the ring is there, you are parrying.
- **Every gun its own shot (M156, mockup v57):** the pistol keeps its gold bolt; the shotgun now fires small amber diamond pellets with short smoky tails, the revolver a long heavy slug with a bone-and-gold contrail and a ring at the muzzle, the laser a white needle in a cyan glow with a solid cyan beam behind it, and the launcher a little finned rocket that puffs grey smoke (a smoke ring at the muzzle). Only the looks changed: damage, speed and spread are as before.
- **Bigger gun upgrades (M155.3):** each bench step is now +25% damage on the gun (was +15%), so +3 is +75%. The old +15% often left an enemy needing the same number of shots at +1, +2 and +3; now every step saves a shot somewhere, and a +3 pistol drops most stage 2 bugs one or two shots sooner.
- **The bench, cleaned up (M155.2):** the three squares under UPGRADE are now a little gauge of bars climbing in height; the next one is outlined in mint when you can afford it. At +3 the bench shows +45% DMG and says MAX only on its price plate. The E key sits inside the bench, and the price plate runs across the whole bottom row.
- **Your gun card shows its +N (M155.1, moved in M155.2):** after a bench upgrade, the gun's card in the top-left slot wears a small gold +1 / +2 / +3 tag on its top edge, right side (off the gun's drawing); it blinks white right after the buy and the card gets its bright band. The tag follows the gun (switch, drop, pick up).
- **The armory upgrades your gun (M155, mockup v56b):** the armory's screen no longer sells two guns. In their place, the GUN BENCH shows the gun in your hand: buy +1, +2, +3 on it (80 / 100 / 120 bits), each +15% damage on that gun (+45% at MAX). The +N stays on the gun when you switch, drop it or pick it back up, and a fusion keeps the higher +N of its two guns. Switch guns (Q / the wheel) and the bench shows the other one. Module upgrades at the serpent are cheaper again: RANDOM 100, CHOOSE 150 (were 150 / 200). Enemies hit harder from stage 4 on (HP x1.5, 1.7, 2.05, 2.3 in stages 4-7). New guns now come from the run: in stages 5-7 an elite drops a gun half the time (was a third), more often rare or epic.
- **QUANTIZE and the later armories (M154):** with QUANTIZE, a katana in hand now cuts toward your pointer on every beat (in place, no lunge). In SOURCE, a NULL hole no longer walks the grid and bites, and once it is alone in a snapped room it closes at once (it used to stay for ever and keep the room snapped). The armories at the end of KERNEL, RASTER and NETWORK now lean to rare and epic guns (into NETWORK: 10% common, 50% rare, 40% epic; into SOURCE: no common).
- **The door shuts behind you (M153):** walk into a room with bugs in it and the door you came through slams shut with a red lock (a seal sound); you cannot step back out to shoot from the doorway or reset the fight. The other doors stay open. Kill the last bug and it slides open again with the cleanse. The boss's arena, the tutorial and Locked room work as before.
- **The install ends on the chip's verdict (M152, sound page v55b C1):** taking a chip plays the same pluck whatever its state; the install keeps its whirr, its CLUNK and the gauge sweep (the six little ticks and clicks are gone), and ends on the module family's chord, a touch lower for a prototype and higher for an OVERCLOCKED chip, with the verdict over it: a soft falling third for a prototype ("not finished"), the clean ding for 1.0, the hot spark-up for OVERCLOCKED. Swapping chips ends the same way.
- **The CODEX shows what you found (M151, mockup v53):** end a run that found a secret combo for the first time and pick HUB on the report: the robot walks to CODEX by itself and the board grows out of the folder. Each new combo then wires itself, one every 0.6 s: its cell waits dark with "???", the sockets' legs light up, copper traces grow across and SNAP together in the middle with a little white spark, the link turns gold, the chips fade in through a pixel dither, the name types in, the COMBOS counter ticks up and SYSOP reads it out. A gold NEW: n plate sits by the CODEX title; past three the rest come in at once (NEW: 3+k). Any key, click or pad button shows them all at once, a second one closes the board; on its own it closes after a short hold and the robot stands on CODEX with the new count. RUN AGAIN is still instant (no reveal; the combos keep their NEW flags for your next CODEX visit). With reduce flashing the traces still grow but the snap has no white spark and nothing blinks. To see it: play a run, form a combo you never found (two matching chips side by side), end the run and pick HUB.
- **Every stage's rooms are alive now (M150):** what BOOT SECTOR got in M148 is in all the stages after it. A room with bugs in it is contaminated with magenta corruption (more the deeper the room), and killing the last bug sends a cleanse wave out in that stage's own colour (gold on THE BOARD, cyan in THE HEAP, violet in THE KERNEL, orange in RASTER, lime in NETWORK, gold in SOURCE); the ERR plate on the north wall turns OK in that colour. Every stage's floor props (bins, pylons, heat sinks, floor racks, comment slabs...) are cover that breaks: most take 3 shots, the small ones 2 (THE KERNEL's broken heart frame just 1), a blast breaks them; they burst in their own colours, leave scraps and stay broken for the stage. Each stage's north wall has a few new small details of its own. SOURCE's tab bar is shorter so the plate has room. The tutorial and the debug room are unchanged.
- **Shots you can read at a glance (M149, mockup v53):** enemy shots are now round red orbs with a dark ring, a magenta rim and a pulsing white core (a boss's rings are bigger orbs); your shots are gold bolts with a white tip that point where they fly and leave a short gold-to-mint trail. Guns with their own shot look (SMG packets, the rail, flames, Tesla...) keep it and get the same trail, so yours always trail and theirs never do. The Firewall's flames are now orange and gold (they read red, like an enemy's), and the shots MITM catches are your gold bolts. Each shot also kicks the camera a little against your aim: a pistol barely, a shotgun more, the rail the most; the SHAKE setting scales it (0 turns it off). With reduce flashing the orbs do not pulse and the muzzle flash skips its white frame.
- **BOOT SECTOR's rooms are alive (M148, mockup v52):** a room with bugs in it is contaminated: magenta corruption grows at the foot of the walls and in patches on the floor, with veins, drifting spores, glitch tears on the north wall and a blinking ERR plate; the deeper the room on the map, the more of it. Kill the last bug and a cleanse wave spreads out from where it fell and wipes it all away; the plate turns to OK. The crates and canisters on the floor are now cover you can break: a crate takes 3 shots, a canister 2, a blast breaks them at once; they burst in pieces, leave scraps and stay broken for the stage. The walls have new details (fuse boxes, hazard stickers, cable bundles). Only BOOT SECTOR for now; the other stages come one by one.
- **Chips sound like their state (M147.2):** picking up a prototype chip plays the usual pluck a touch lower, a 1.0 chip adds a clean ding, an OVERCLOCKED chip a short hot spark-up. The ghost on the tower that shows where a chip will go now shows that chip's real state (it always showed 1.0).
- **Playtest polish (M147.1):** the hub puts gold brackets and an arrow on RUN 1-4 while everything else is locked, then on UPGRADES after your first run. SYSOP's hub lines show on a plate next to the folder they talk about, and the coach tips in a run show on the big banner (not just the console at the bottom). A LINKS button (your Tab key) sits right of the module slots at the top: click it or press Tab for the LINKS chart and the CODEX; it wears a small red ! until you open the chart once. The tutorial tells you about Tab after you beat INSTALLER.EXE, and every key in its lines is drawn as a key cap (R, Tab, the space bar, your move keys...). BACKUP SAVE's floppy now sits on your first heart. On the title screen the desk and everything on it slide against the wall when you move the mouse, the mug stands in its holder, and the SAVES box no longer shows a dark band under the floppies.
- **SYSOP coaches your first runs (M146.1):** on a new save SYSOP says a short tip the first time each thing comes up, on his console and never in a fight (one tip a room, once the room is clear): a chip on the floor (an arrow points at it), two chips that could link, your first link, a full card with a new chip (an arrow too), your first armory, your first core (an arrow), your first secret combo. Your first death shows a tip on the FATAL ERROR card about what that run did not do, and the next hub points at UPGRADES. Each tip plays once a save and is skipped if you already did the thing. SETTINGS > VIDEO & SOUND > COMFORT > SYSOP TIPS turns them off (the board is a little tighter to fit the new row). An existing save hears none: start a fresh save to see them.
- **The tutorial is BOOT SECTOR's west wing (M147):** on your first run, the tutorial's way out drops you into BOOT SECTOR's first room through its west door with the west key already in your pocket: KEYS 1/2 on the HUD and on the armory door, the mint line on the floor lit from the west door to the armory, and the west rooms shown done on the minimap. That door stays shut behind you; only the east wing's epic bug is left for the second key (the south pit stop stays optional). SYSOP now says "ONE EPIC BUG HOLDS THE LAST KEY." Run 2 and later play the whole map as before.
- **Bug sweep before the playtest (M145.2):** beating the last boss always ends the run now (walking out of its arena during the death used to leave you stuck in a won run); MUSIC, AMBIENCE and the controller settings are saved; you can no longer get stuck unable to shoot (Auto-fire ejected with a crate held, the beast form ending in the armory, Slow motion or Transform knocked offline by a Jammer); a GUN LOCKER gun no longer deletes the gun in your hand; Infinite ammo stays with the guns in hand; Flask keeps its charges; the beast's leap no longer also blinks or slows time; a HOTFIX key does nothing else; the shop's SELL page and the armory's REWIRE work with a pad (left / right to pick, up / down to load a chip); ROOT's minimap rip and the GARBAGE COLLECTOR's bits behave; three blinks stay still with reduce flashing.
- **Your first run starts with the tutorial, and the hub opens up after it (M146, mockup v51c):** on a new save the hub's robot stands on RUN 1-4 and UPGRADES, CODEX, RUN 1-7 and the DEBUG ROOM read LOCKED (FINISH A RUN FIRST). PLAY a run and it opens with a short four-room tutorial: walk and dash through a firewall; three bugs asleep until you shoot (R reloads when you run dry); a bug that drops PARRY, then a slow shooter to send a shot back with it; then the INSTALLER.EXE mini-boss. Its east door leads straight into BOOT SECTOR, no loading: your hearts are full, the tutorial's 20 BYTES are yours even if the run dies, and SYSOP tells you Tab opens LINKS and CODEX. When that first run ends (a death, a win, or QUIT TO HUB from the pause menu), the hub unlocks UPGRADES, CODEX and RUN 1-7 with a short effect. Quit inside the tutorial and the next PLAY starts it again. The free 5th bay is no longer a first-visit gift: the workshop shows it INSTALLED FOR THE PLAYTEST. An existing save is not affected. To see it, start a fresh save. For the corridor alone, open the hub's TUTORIAL folder (its door leads back to the desk); `godot --path . -- --tutorial --inert-save` plays the corridor and then goes straight on into a BOOT SECTOR run without touching your save (without `--inert-save` that run writes to your save).
- **Fix (M145.1):** with QUANTIZE, a ROOTKIT that was under the floor when the room snapped stayed there for ever and could not be hit; now it comes up as the room snaps and walks the beats like the others.
- **Low HP, the last life, and hit-stop (M145, mockup v50):** at 25% of your hearts or less (1 of 4) the room's very edges split their colour (red out, blue in) and a soft BIOS beep plays once on the hit that put you there; heal above and it goes. BACKUP SAVE's revive is now a reboot: the world freezes, the room drops to dark dither with only you in colour, a floppy loads above you while the colour scans back in, your two hearts come back one by one and the floppy breaks: that was the only copy. While you still have it, a small floppy sits right of your hearts. After it is spent the edge split comes back a step stronger. New hit-stops: a short one on a kill with the rail, a launcher blast or the revolver's dead-eye; longer on an elite's or champion's kill and a boss's kill; a shield breaking stops like a hit; getting hit stops a frame longer. None with reduce flashing on. Try it: `godot --path . -- --inert-save` with BACKUP SAVE bought.
- **A new end screen: SYSOP's report window (M144, mockup v49e):** when a run ends you get a window from SYSOP's desktop: a blue REPORT.LOG for a cleaned stage, a red FATAL ERROR when you crash, a gold RELEASE.LOG when you ship v1.0. It shows the stage you ended on, a strip of the run's stages, your numbers counting up one by one (rooms, bugs, bits, secret combos, time, then the BYTES you earned), a BEST tag when you beat your record for that run length (most bugs, most bits, fastest v1.0), the modules on your card and your combos and links as tags, SYSOP's last word, and NEW IN CODEX with each combo you found for the first time. Any key or click skips the count; then RUN AGAIN (Enter) or HUB (Space), or pick with the arrows / the pad's d-pad.
- **Boss deaths have weight, rooms keep their fights (M143):** when a boss dies the room flashes white for an instant, the world drops into slow motion and eases back, and the camera shakes hard (no flash with reduce flashing; the shake follows your shake setting). Every kill now leaves a mark on the floor where it fell: a scorch for a bomber, a bug's squashed remains in its colours, a cracked crater for a boss, a few dim stray bits (never pickups). Marks stay for the stage, so a room you walk back into still shows its fight. Each room's middle also has a few faint floor details in its stage's style (cracks, solder pads, vents, cables, faded code...).
- **Controller polish (M141.1):** with a pad, the right stick's aim now locks onto an enemy within a few degrees of where you point it (guns only, never the mouse; the reticle shows it; CONTROLS > CONTROLLER > AIM ASSIST turns it off). On SYSOP's desktop the right stick moves the pointer (A clicks what it is on, files too), and the d-pad still jumps between icons with the pointer snapping onto them. Plugging a pad in or pulling it out shows a small CONTROLLER CONNECTED / DISCONNECTED plate at the top of the screen.
- **Our own boot screen (M142):** the Godot logo at boot is gone: the game opens on PATCH NOTES with SYSOP booting the patch on the game's dark ink; SYSOP bobs and the boot bar fills while the game really loads.
- **Controller support, Xbox and Switch (M141):** plug in a pad and play everything with it. Menus, the title, the hub and the boards work like a console menu: the d-pad or the left stick moves the lit button (hold to repeat), A takes it, B goes back. In a room: left stick moves, right stick aims (the reticle circles you), RT / ZR shoots, LT / ZL dashes, A takes, B reloads, X opens a pack, the bumpers swap guns, the d-pad and L3 are your module keys, VIEW / - opens the LINKS chart, MENU / + pauses; In a cleared room R3 opens the module rack: pick a bay, A lifts the chip, move it, A drops it. STRATEGY turns: the d-pad steps the target, A acts, the bumpers pick the action, Y ends the turn. The aim reticle stays under QUANTIZE. The title's SETTINGS now opens VIDEO & SOUND, CONTROLS, BACK. Every prompt shows your pad's button while you play with it (E becomes A). CONTROLS (pause menu) has a CONTROLLER page: CONNECT A CONTROLLER until one is in, then its name, BUTTON LAYOUT (AUTO: a Switch pad's A, on the right, takes; NINTENDO / XBOX to force it) and STICK DEAD ZONE. Touch the mouse and it takes over again.
- **The feedback asks three more things, the log measures more (M119):** FEEDBACK now also asks LINKS CLEAR? (yes / sort of / no), USED REROLL? (yes / no / what reroll?) and RUN LENGTH (too short / right / too long). `card_runs.jsonl` now records your recompiles and time on each stage, the links you snapped, how far you got in the tutorial (and a line of its own if you quit inside it), and whether WHAT'S NEW was shown.
- **Music and menu sounds (M140, from the v48 sound page):** the start screen has its own theme over a room tone (it fades out with PLAY's dive); SYSOP's desktop has its theme once the robot boots; each of the 7 stages plays its own ambient loop, and when a room's enemies wake a fight layer comes in on the beat (it fades out once the room is clear; not under a boss or QUANTIZE). Every menu button now uses the HARDWARE set you picked (the TV knob hover everywhere); the hub, the workshop, the CODEX, the pause menu and the intro have their own sounds, the robot's feet tick and SYSOP's console line types. SETTINGS has two new sliders, MUSIC (the title and hub themes) and AMBIENCE (the room tones and stage loops), both at 100%.
- **A new save's first steps go in order (M139.1):** the start screen shows only PLAY; then the intro; then only the TUTORIAL folder opens (everything else reads LOCKED); after it only UPGRADES, where your first visit installs the 5th bay for free with the install animation; then everything is open and the start screen shows its whole menu.
- **The intro (M139, mockup v47c):** a brand-new save now opens on SYSOP's desktop clean (blue drives, no bugs, no robot) and SYSOP infects it: it opens the WEBSPIDER browser, searches FREE BITS GENERATOR, takes the AD on top, downloads FREE_BITS.EXE, hesitates, runs it; the screen freezes (NOT RESPONDING, an hourglass, three short tears), the browser tears apart, the exe cracks and the nine bugs fly into the drives and the tutorial (each drive's bar wipes red, the rot blooms, the pips go red); SYSOP panics, wakes the antivirus (you: a dark shell that fills with colour, hops and looks round, gold brackets and YOU) and sends you to TUTORIAL. About 23 s; Esc, Enter, Space or a click skips straight to the hub. SYSOP talks in a text box for this scene only. Your save gets one new key, `has_seen_intro`; an existing save never plays it. Four small files now sit on the desktop's edges (grey labels, the arrows skip them, the mouse finds them): WEBSPIDER, NOTES.TXT and TRASH (click: each opens its own little window, SYSOP's to-do list and a trash bin with one file; any click or Esc closes it), and the cracked FREE_BITS.EXE: double-click it to watch the intro again. To see it without a new save, double-click FREE_BITS.EXE on the hub (`godot --path . -- --inert-save`).
- **Four new secret pairs, and the hook through the ports (M138.2), anywhere on your card:** MUTAGEN (Evolve + Mutation): the room's rule works for you too, a small plate under your feet says how (RUSH HOUR: you run faster too; GIANTS: the room's first hit on you is a heart smaller; ICE FLOOR: your hits slow the enemy; MITOSIS: a kill by your gun splits the shot in two; BIG SHOTS: the enemies' shots fly slower; RUBBER WALLS: a shot that bounced hits x1.5; BIT BURST: your kills burst). GUN DOG (Fusion + Trainer): stand by one of your monsters (the Fusion key shows over it) with two guns held and press the Fusion key: the gun not in your hand goes to the monster, which holds it and shoots it (half damage, half as often) until the stage ends; away from your monsters the key fuses as ever. BLOWBACK (Undo + Overheat): a rewind vents your heat as a blast where you were (bigger with more heat) and empties the bar. CTRL+Z (Undo + Crates): crates you broke in the last 2-3 seconds stand again after a rewind, see-through and empty (cover, no second loot). And with Grapple and Port forwarding on the card, the hook flies into one port and out of the other, then grabs, pulls or zips from there.
- **Polish from your notes after M138 (M138.1):** QUANTIZE now has its own track while a room is snapped: a kick on every tick (it replaces the Clock's tick), a hat between, a bass line and a 4-bar melody at the same 100 BPM, a last hit when the room is cleared (it just stops if you leave). A MISS sign now fades within a beat and the next good beat clears it; the KEYS / PAR and BPM texts sit on dark plates on the floor (off the walls). The Clock's OVERCLOCKED streak lamp is wider so its three pips sit inside (still 3 on-beat shots for the burst). CURSOR at 1.0 lets you drag and swap the module chips on the tower during a fight (no more red no-sign). UNDO shows icons for what comes back: a heart with +1, a magazine with an up arrow (no more HEART BACK text). IN TIME: the reload bar marks the beat's windows in violet (press R in one: perfect). CLICK TO HOOK: the hook now flies all the way to your pointer (it used to stop at its 8-tile range while still grabbing what was at the pointer). COPY PASTE: a Prototype Cursor can drag crates (bits and hearts still need 1.0). Try it: `godot --path . -- --inert-save --modules=timer:1,clock:2,infinite_ammo:1` and `--modules=cursor:0,crates:1,grapple:0`.
- **A new legendary combo, QUANTIZE (M138): Timer + Clock + Infinite ammo anywhere on the card.** On the Clock's first tick in a fight room (not the boss's: bosses stay real time for now, a plate says so) the room snaps to its floor tiles: the seams light up row by row and everyone lands on a tile. From then on you move ONE tile per key (WASD, arrows, the stick), and only on the beat: 0.15 s either side of a tick (the bar at the bottom slides the beats into the metronome; the gold blocks are the window; your aim pointer turns violet while it is open). A key off the beat is a MISS: you stumble, no step and no shot that beat, the combo drops to x1. A beat with no key is fine. Walls and enemies just block the step. Your gun fires by itself once on every tick, at your mouse pointer (the shot lands at once). 4 on-beat steps in a row make the combo x2, 8 make it x3: damage and kill bits multiplied (the plate at the top, the Clock's widget and a dithered floor round you show it). The enemies step a tile a beat too, and show what they will do next beat in red: beetle-like ones step toward you every other beat (a red X on your tile: leave it before the window closes or it bites), spy-like ones aim (a dotted red lane) then fire a shot that moves a tile a beat, trojan-like ones (and elites) walk their row, stop a beat when you share their row or column, then charge 3 tiles a beat and stay dizzy 2 beats. Timer's par counts in beats (PAR n BEATS under the KEYS line); beat it and its reward pays again times your best combo (x3: three times). No dash in a snapped room. Bits wait where they fell (step on them); when the room is clear they all fly to you. Try it: `godot --path . -- --inert-save --modules=timer:1,clock:1,infinite_ammo:1`.
- **Three new secret pairs, the showcase's cables on the gold pins, a longer Trainer reach (M137.2):** CLICK TO HOOK (Cursor + Grapple, anywhere on the card): the hook flies straight to your mouse pointer, over anything in between, and grabs what lies there (an enemy, else bits, a heart, a chip...); nothing there, it comes back. COPY PASTE (Cursor + Crates): drag a crate (Cursor 1.0, hold its key or the middle button) at least a tile away and let go: a copy of it appears where you picked it up, once a room; the copy is a normal crate with its own loot. IN TIME (Clock + Time-reload): press R on the Clock's beat while you reload and it is a perfect reload wherever the bar is. In a legendary's showcase the cables now come in on the sockets' gold pins and the gold traces run pin to pin. The Trainer's E reaches about 30% farther (2.1 tiles; STRATEGY MODE's CAPTURE too). Try it: `godot --path . -- --inert-save --modules=cursor:1,grapple:0,crates:1` and `--modules=clock:0,time_reload:0`.
- **UNDO shows where it takes you, PORT FORWARDING re-split, the squad without its legendary (M137.1):** UNDO: while its key is ready, a see-through cyan ghost of you stands where the key would put you (it walks your own path 2 or 3 seconds behind you); while it winds up again the ghost is gone, and it fades back in when ready. In STRATEGY MODE it stands where REWIND goes. PORT FORWARDING: at 1.0 the ports simply last for ever (no more 25% boost); Overclocked, enemy shots go through and you can walk into a port to come out of the other (it was the evolution); Evolved, a shot of yours that comes out of a port is OVERCHARGED: 50% harder and it pierces one more enemy (it turns green). STRATEGY SQUAD is no longer a legendary combo (no showcase, no CODEX cell, no chip): with STRATEGY MODE and the Trainer on your card, your monsters' SQUAD TURN just happens. Try it: `godot --path . -- --inert-save --modules=undo:1,port_forwarding:2`.
- **A new legendary combo, HOTFIX (M137): Mutation + Path + Lucky Charm anywhere on the card.** Each time you walk into a fight room you have not cleared (not the boss's), the game stops on a PATCH NOTES card for that room: three lines, one NERF to the enemies (less HP, slower, slower shots, or they wake later), one REMOVED (an enemy, the toughest one, the room's rule, or the first hit on you), one TRADE (a reward for a cost: bits a kill for faster enemies, double damage for faster shots, a heart on clear for one more enemy, bits on clear for tougher enemies). One of the three is LUCKY: gold, with the clover, a stronger version. Press 1, 2 or 3 or click a line; it holds for that room only (its tag sits in the top-left corner) and goes when you clear or leave it. Try it: `godot --path . -- --inert-save --modules=mutation,path,lucky_7`.
- **A new module, CLOCK (M136, TIME):** no key. A CPU clock ticks steadily (100 beats a minute): in a fight the room's light pulses on every tick, a soft tick plays, the needle on its widget swings with it and your aim pointer turns violet while the beat is open. Shoot on the tick (a tenth of a second either side) and the shot hits 25% harder (it gets a violet ring, its hit says ON BEAT). At 1.0 it hits 50% harder and a dash on the tick has no cooldown. Overclocked, three on-beat shots in a row (on three ticks, no off-beat shot between) fire a burst of 4 extra shots in a fan. Evolved, the burst is a ring of 12 shots all round you. In STRATEGY MODE your turn is the beat: the first SHOT of each turn counts. With reduce flashing on, the room only breathes gently with the beat. Try it: `godot --path . -- --inert-save --modules=clock:1` (and `--modules=clock:2`).
- **The game has its own mouse pointer; a closed Trace circuit clears its old trace (M135.1):** the Windows arrow is gone: a cream pixel arrow on menus, the title, the hub and the module rack, gold over anything you can click (a button, a folder, a chip you can move); a claw while you hold a chip; in the room four gold ticks round a white dot (they kick out on a shot), red over an enemy, a ring that fills while you reload; a red no-sign over a chip you cannot move during a fight. Trace: when a loop closes, the circuit stays lit in cyan for 2 seconds and every other piece of that line disappears at once, so all the copper you still see can close a new loop; the lit circuit no longer hurts or joins anything.
- **A new module, PORT FORWARDING (M135, CONTROL):** its key (SPACE when it is your only key module, else the next free one: Q, C, F, G) puts an orange port where your mouse points, the next press a blue one; a third press moves the older one. Any shot of yours that flies into one port comes out of the other, same direction and speed (a shot goes through twice at most). Ports only stand on open floor. At Prototype the pair disappears 6 seconds after the second one is down; at 1.0 they stay until you move them, and a shot that went through hits 25% harder (it turns orange). Overclocked, enemy shots go through too (aim them away from you). Evolved, walking into a port carries you to the other. In STRATEGY MODE it is the action PORT (1 action, click where it goes). Try it: `godot --path . -- --inert-save --modules=port_forwarding:1`
- **STRATEGY MODE: your modules join the turn; PIGGYBACK with Level-up; a clover (M134.1):** in a turn fight every module with a move of its own is now an action in a second row of the panel (keys 4, 5, 6... in the order of your bays; a keyed module's own key works too, never Space): BLINK (Teleport: click where to land, inside its ring), HOOK (Grapple: click; the hook pulls or zips at once), SLASH (Katana), STANCE (Parry: the stance lasts the enemies' whole turn and ends at the first shot it sends back), DRINK (Flask), REWIND (Undo: back where your last turn started), PACK (Booster), FORM then LEAP (Transform; SHOT swipes in form), CAPTURE (Trainer: click a weak enemy next to you), FUSE (Fusion). Each costs 1 of your 3 actions and is dark (with the reason) when it can't act. Every other module keeps working as a bonus: Auto-fire fires once by itself when you end your turn, Cursor pokes and drags during the enemies' turn, the damage boosts apply to your shots. PIGGYBACK now also forms with Bank + Level-up (no Trainer needed: the piggy shoots its own nearest enemy and still levels on its kills). The Lucky Charm's icon is a four-leaf clover. Try it: `godot --path . -- --inert-save --modules=slow_motion:1,anticipation:1,path:1,teleport:0` (and `--modules=bank:0,level_up:0`).
- **A new module, CURSOR (M134, CONTROL):** your mouse pointer becomes a body in the room (a small ring shows it when it is over the floor). It pokes any enemy it touches for 1 damage, each enemy once a second. At 1.0 a poke also stuns for 0.3 s (never a boss), and you can DRAG: hold its key (SPACE when it is your only key module, else the next free one: Q, C, F, G; or the middle mouse button) with the pointer on bits, a heart, a key or a crate, move the mouse, let go where you want it (right click stays your dash). Overclocked, the drag also picks up a common enemy (never an elite or a boss): it can't act while you hold it but your shots still hit it, it wriggles free after 3 s, and dropping it onto another enemy hurts both. Evolved, holding the key on empty floor draws a selection box: let go and every enemy inside takes 2 and is stunned (then 4 s before the next box). It does nothing over the HUD or in STRATEGY MODE's turn fights. Try it: `godot --path . -- --inert-save --modules=cursor:1,crates:1` (and `--modules=cursor:2`).
- **A new module, UNDO (M133, TIME):** its key (SPACE when it is your only key module, else the next free one: Q, C, F, G) takes YOU back, not the world: you are put back where you stood 2 seconds ago (3 s at 1.0), with a quarter second of invincibility and a cyan ghost running back along the way you came. Then it needs 8 s to wind up again (the dial on its widget). At 1.0 the gun in your hand also gets back the rounds you fired in those 3 s. Overclocked, the hearts you lost in those 3 s come back too, once a room (the heart lamp on the widget goes dark when used). Evolved, a green echo of you walks the undone path again and fires the shots you fired on it. A new room forgets the path; it does nothing in STRATEGY MODE's turn fights; with Overheat it has no cooldown and each rewind heats the bar. Try it: `godot --path . -- --inert-save --modules=undo:1` (and `--modules=undo:2,overheat:0`).
- **Trace held from Prototype, BLADE DANCE teleports, SHORT CIRCUIT parked (M132.5):** Trace: hold the dash key (SHIFT / right click / the left trigger) to draw the trace while you walk, at every state; the dash still lays it too. Overclocked, it draws whenever you move, no key. With Slow motion on the card the same held key slows time AND draws (before, nothing was drawn). The widget shows the key cap (lit while held) below Overclocked and a trail lamp at Overclocked. BLADE DANCE: when the slow ends you blink behind each parried attacker in turn and cut it (a violet sword path joins the stops, an afterimage stays where you stood, an X on the last cut); a dead one is skipped, nothing hurts you during the chain, and you end at the last one. The legendary SHORT CIRCUIT (Trace + Trainer + Grapple) is gone for now: it could not really be triggered. Try it: `godot --path . -- --inert-save --modules=trace:0,slow_motion:0` and `--modules=katana:0,parry:0,slow_motion:0`.
- **STRATEGY MODE: 3 actions, the squad's own turn, a readable T (M132.4):** your turn is now 3 actions, any mix: MOVE, DASH, SHOT and RELOAD cost 1 each (three shots, three moves, a dash then two shots...; Time-reload still makes the first reload a turn free), END TURN costs nothing; the panel's top row shows ACTIONS with 3 pips. With STRATEGY SQUAD your monsters no longer take orders inside your turn: END TURN starts the SQUAD TURN (mint plate, the world still stopped), one monster after the other in team order, each with 2 actions (MOVE or ATTACK, any mix); it passes on by itself when spent, Tab (NEXT) skips it, Space ends the squad's turn; then the enemies play. T's key cap on its tag is bigger now (the plate's own bold letter, with room round it), on the turn plate, the panel at the top and STRATEGY OFF. Try it: `godot --path . -- --inert-save --modules=slow_motion:1,anticipation:1,path:1,trainer:1` (capture a weakened enemy with E first).
- **STRATEGY SQUAD replaces STRATEGY DECK (M132.3):** the hand of cards is gone. Add the Trainer to STRATEGY MODE instead and you command your monsters in turn fights: on your turn each awake monster gets 1 MOVE (a 4-tile ring) and 1 ACTION (its own attack on an enemy in its reach: a bite, a shot, a lunge or a blast; its kills level it as usual). Tab (or a click on a monster) selects the next unit with something left, its panel shows MOVE (1), ATTACK (2), NEXT (Tab) and END TURN; a monster that has used both hands the turn on. Your monsters no longer act on their own while a turn fight runs. Also: the YOUR TURN plate and the panel at the top of the room sit lower, the T key on its tag has room and REAL TIME is centred. Try it: `godot --path . -- --inert-save --modules=slow_motion:1,anticipation:1,path:1,trainer:1` (capture a weakened enemy with E first).
- **Overheat and Trace after your play (M132.2):** Overheat: a full bar now turns you red with smoke rising and starts a 2 s cooling delay (no dash, no module keys, the bar drains); Prototype also costs a heart, 1.0 costs only the delay (the 25% boost is gone), Overclocked vents a blast and the delay with no heart; a COOLANT drink ends the delay. Trace: every trace on the floor is a live wire (2 damage to an enemy touching it, once every half second), loops close when you end within 2 tiles of your trace, the trace lasts 4 s (5 s at 1.0), and a loop zaps everything inside from Prototype. A Teleport blink now lays its line as a live wire on its own: JUMPER is no longer a combo. Try it: `godot --path . -- --inert-save --modules=trace:0,teleport:0,overheat:0`.
- **STAMPEDE reads better (M132.1):** your monsters now charge side by side in their own lanes from beside you, with speed lines and dust, and each enemy they trample flashes and is knocked off the line.
- **A new module, OVERHEAT (M132, RISK):** no cooldown on your dash and your module keys (blink, hook, parry, the beast's leap). Each use heats a bar under your feet by 25%; it cools 20% a second. A full bar costs a heart (it waits until any invincibility ends). At 1.0 your active modules hit 25% harder while the bar is over half; Overclocked a full bar vents a blast round you and costs a heart only every other time. New combos: COOLANT (+ Flask: a drink empties the bar) and RED HOT (+ Parry: a parry vents 30% heat, and over half heat the shot goes back burning, x1.5 damage). Try it: `godot --path . -- --inert-save --modules=overheat:1,parry:0,flask:0`.
- **A new module, TRACE (M131, MOVE):** your dash, whatever it is, lays a copper trace on the floor that lasts 2 s. Close a loop (dash round enemies so the trace crosses or meets itself) and everything inside is zapped: 2 enemies at Prototype, all of them and a short stun at 1.0 (the trace lasts 3 s). Overclocked, hold the dash key to lay the trace while you walk. New combos: JUMPER (+ Teleport: the blink lays a straight trace, so loops close in one move) and the legendary SHORT CIRCUIT (+ Trainer + Grapple: a loop captures the enemies inside for your team, and the flying hook's line counts as trace). Try it: `godot --path . -- --inert-save --modules=trace:1,teleport:0`.
- **A new module, MAGNET (M130, LOOT):** everything the room drops (bits, hearts, keys) flies to you from across the room (a heart waits while your hearts are full; walls stop the pull). At 1.0 it also bends enemy shots coming at you a little off course (a nudge, not a shield). Overclocked, the bits it pulls from far away circle you for a second and hit the enemies they pass before you take them. Evolved, the pull goes through walls and the guns lying in the room slide to your feet. Four new secret pairs with it, anywhere on your card: POLARITY (+ Grapple: the hook drags the pickups and enemy shots near its line back with it; the shots are gone), COLD STORAGE (+ Bank: every bit pulled from far also puts a bit in the bank), LIGHTNING ROD (+ Parry, from Magnet 1.0: the bend pulls shots IN toward you instead, and a parry sends them all back), SCRAPYARD (+ Crates: a broken crate flies at you in pieces that hit the enemies on their way). Try it: `godot --path . -- --inert-save --modules=magnet:1,parry:0`.
- **Nine new secret combos and two legendaries (M129), all on modules you already have, anywhere on your card:** SPIN CYCLE (Grapple + Katana: with the blade in hand the hook swings you round the enemy it catches and you cut all round it), LAST CALL (Flask + Champion: a champion's kill refills a flask charge; drinking during CROWN RUSH makes it last longer), HIVE MIND (Swarm + Trainer: capture a horde enemy and the horde around it joins as one big pack monster, a level per body), PATIENT ZERO (Mutation + Swarm: each horde death stuns the nearest horde enemy), RICOCHET (Parry + Infinite ammo: a parried shot comes back as a burst from your gun), PIGGYBACK (Bank + Trainer: the piggy levels up like a monster and its kills bank double), TIME BOMB (Timer + Teleport: the blink's blast grows with the par time left; beating the par refills your blinks), DOUBLE OR NOTHING (Lucky Charm + Locked room: the cache opens twice, but the second time an elite may climb out), SPEED LOADER (Time-reload + Quick-draw: a perfect reload starts the draw boost). Legendaries: STAMPEDE (Trainer + Swarm + Grapple: the hook sends your whole team charging down its line) and BLADE DANCE (Katana + Parry + Slow motion: parries during slow motion queue strikes that all land when it ends). The CODEX now has two boards (Q / E).
- **STRATEGY DECK hand (M128.3):** the hand's cards sit side by side now, so every card's key (1-4) and text stays visible, the selected one too.
- **STRATEGY MODE, round 2 (M128.2):** your turn's actions are a panel that rises over the bottom of the room (or sits at the top when you stand low), with big buttons and the key on each: 1 MOVE, 2 DASH, 3 SHOT, R RELOAD, SPACE END TURN, and what you have left (MOVE, SHOTS). Guns no longer reload by themselves in a turn fight: RELOAD (R) fills the magazine at once but costs one of your two shots (in the deck, one of your 3 plays, no card needed; with Time-reload the first reload each turn is free; Infinite ammo never needs one). An empty gun can't SHOT until you reload. Elites, champions and bosses take more damage in turn fights (x1.6), so those fights end sooner. Press T to switch STRATEGY MODE off (fights are real time again, the chip greys out) and T again to switch it back on. In STRATEGY DECK each turn opens a booster pack and deals the 4 cards into a fanned hand with keys 1-4; any key or click skips the deal, and played cards leave the hand.
- **STRATEGY DECK (M128.1):** add Booster to STRATEGY MODE and your turn becomes a hand of cards: draw 4 each turn (MOVE, DASH, SHOT, and PIERCE / SPLIT / HEAVY cards for the bullet mods your guns carry), play up to 3. Keys 1-4 or a click pick a card, a click in the room plays it. Try it: `godot --path . -- --inert-save --modules=slow_motion:1,anticipation:1,path:1,booster:1`.
- **STRATEGY MODE (M128):** Slow motion + Anticipation + Path, anywhere on your card, turn every fight into turns. On your turn the room stops: take one movement (MOVE, a ring of 5 tiles, or DASH, a wider ring that wipes the enemy shots on its line but costs a shot) and two shots that hit at once, then END TURN (Space): the enemies play one second. Keys 1 2 3 pick MOVE / DASH / SHOT, a click in the room does it. Anticipation shows where the enemies and their shots will be (red lines), and a red "!" over your ghost if that spot gets hit. Outside fights the game is normal. STEP MODE and HOUSE EDGE are gone. Try it: `godot --path . -- --inert-save --modules=slow_motion:1,anticipation:1,path:1`.
- **Legendary combos (M127):** a combo of three chips or more (STEP MODE, HOUSE EDGE, CHEATER; since M128 STRATEGY MODE and CHEATER) is a LEGENDARY. The first time you make one in a run, the game stops: the room goes dark, your chips leave the rack along cables into sockets in the middle of the room, lock together, and its name and its new rule are spelled out. About 3 seconds; Enter, Esc or a click skips it. Its chip in the passives bar is gold and pulses slowly.
- **First steps (M126.2):** a new player plays the tutorial first (no skip the first time; it now also shows the CODEX on Tab), then opens UPGRADES once; both runs open after that. The 5th bay is installed from the start; the other upgrades cost BYTES.
- **Upgrades (M126):** the hub's UPGRADES folder is open: a workshop where your robot stands on a pad under a big screen, with four holograms to pick from. Spend BYTES (earned by cleaning stages, winning, finding a secret combo for the first time, and finishing the tutorial) on: STARTER KIT (a module chip to pick on the first room's floor), GUN LOCKER (pick your starting gun; later a second one, then a rare in the pick), EXPANSION BAY (a 5th bay on your card) and BACKUP SAVE (once a run, a killing hit leaves you on 2 hearts instead). The end screen shows the BYTES a run earned.
- **CODEX (M126):** the PATCH NOTES folder on the hub is now called CODEX.
- **The Patch Notes board (M118):** a new PATCH NOTES folder on the hub, under the two drives. The robot walks in and the board opens: every secret combo has its pair of chip sockets. The ones you have made in any run (or the tutorial) show their chips and their name, with a NEW flag the first time; the others are empty, with only their modules' colours as a hint. Point at one and SYSOP says what it is (or which kinds of module to plug together). Esc goes back. The folder's tag says how many you have found, or NEW.
- **CODEX on Tab (M118):** the LINKS chart (Tab) has a second section, CODEX: the same combo board, in a run. Click CODEX at the top, or press 5; Q / E go round LINKS' pages then the board.
- **What's new (M118):** coming back on a new build, a card over the title lists what changed. When you close it, it flies back into the sticky note on the monitor's border; click the note to read it again.
- **Training ground extras (M120.3):** a HUB teleporter pad takes you back. The USB cable gives you, for free, any module you have ever owned (in the state you pick: prototype, 1.0 or overclocked), any gun you have held, and link level ups. A DPS meter replaces the minimap (live DPS, best, total). The targets drop no bits or hearts.
- **DEBUG ROOM is a real training ground (M120.2):** it opens a real room with the six stage-1 bugs standing still. They take real hits and die, then come back after a moment, and you can't lose health. Esc, QUIT TO HUB to leave.
- **Two runs on the hub (M120.1):** two drives sit side by side on SYSOP's desktop. RUN 1-4 is the quick run: stages 1-4, and beating ROOT ships v1.0. RUN 1-7 is the whole run. Both are open; pick either.
- **Balance (M120):** enemies have less HP as the run goes on (about 14 % less by stage 7); Ladybugs and the Troy Horse are much less spongy. The spy no longer dashes away in stages 1-2, and every ranged common shoots a quarter less often. The epic in stages 1-2 stays in the middle of its room. The gravity bug and the well only pull you: enemies and every shot fly straight.
- **Module polish (M117.6):** the Shop is now a room with the serpent's tail coming out of the floor: E opens one dialogue to buy or sell. With Shop + Gold a slot machine stands on the wall; add Lucky Charm and you can CHEAT: it always wins, but the suspicion fills and on the 5th win security shows up. The grapple pulls in hearts, bits, modules, cores and guns; with Crates it catches a crate and you throw it with a click (harder hit). A stolen crown makes you big and fast until you lose it. Reloads are a bar: hit the gold zone for a PERFECT. Slow motion 1.0 and OC slow enemies to a quarter instead of stopping them (OC refills on kills), and no longer jump you forward when it starts. A fused gun keeps every gun's mods and shows the guns inside on its card. PARRY BLINK is now Teleport + Parry and flashes a parry at both ends of the blink. The hook catches modules from a bit farther. Module icons are centred on their chips. The slot machine's wins spill bits on the floor to collect; getting caught cheating sets off red alarms and the cable hides in its hole. An overclocked shop sometimes sells a free link level up.
- **Polish (M117.5):** the title's monitor shows SYSOP's desktop behind the menu, so PLAY zooms straight into it. Hovering a module shows a clear scheme for every module (no more cross on Anticipation, Champion and others), left aligned, and Infinite ammo shows a real infinity. In stage 1 the key lines now run through the side rooms to each epic room. Shooting a dropped module no longer breaks it.
- **The LINKS chart:** click the passives bar (beside your hearts) or press Tab: the game pauses on a four-page picture card (1 EDGES, 2 COLOURS, 3 STACKING, 4 LEVELS). Keys 1-4 or the tabs pick a page, Q / E flip, Tab or Esc closes. It reopens on the page you last read. In the tutorial, your first link sends you straight to it (no more lines about links), then one line on the secret combo. Room 2's hook post is a tile farther, so the zip never drops you on the void. After room 4's fight, SYSOP points at your bits and says they are your money. Chips lying on the floor (and offered) glow in their two edge colours. The controls card lists the LINKS chart and no longer lists fullscreen and volume (they are in SETTINGS).
- **Room 3: the three modules land together** and can't be picked up until SYSOP has explained the colour bars on their top and bottom. Each line waits for you (Enter or click: NEXT) and an arrow points at the bar it talks about.
- **After your first link, SYSOP explains the passives bar** beside your hearts (X2 = two links of one colour, a gold corner = its LV from the armory) **and secret combos** (green rim: two modules anywhere on the card, like Grapple + Crates = YEET), one NEXT at a time. The door opens after that.
- **Secret combos show which modules made them:** their two icons under the name on the SECRET COMBO plate, and next to its name when you point at its chip on the passives bar.
- **SYSOP turns gold** (its whole case, not only a glow around it) when a reroll is ready.
- **Room 2 fixes:** grappling a side wall over the gap no longer leaves you floating above the void (you're put back on solid floor), and the bridge's edge now matches what you see.

- **Six rooms, each lit by what you learn.** Each room starts dark; doing what SYSOP asks powers it, and a lit door is open.
- **1 POWER ON.** Walking powers the room, then a red FIREWALL across it: walking into it bounces you back, a dash goes through.
- **2 FIRST MODULE.** Take GRAPPLE, then cross a gap in the floor by grappling to the far wall. A bridge lights up behind you.
- **3 LINKS** (three modules and the snap) and **4 FIRST FIGHT** as before.
- **5 WORKSHOP.** A free core (a module goes up to V1.0), then drop a module on SYSOP's antenna: it recompiles it into three, and you take one.
- **6 MINI-BOSS: INSTALLER.EXE.** A setup window on legs. Its progress bar fills, and at 100% it fires a ring (step into a gap or dash through). At half health it gets stuck at 99%, then fires twice. The tutorial can't kill you (you keep one heart).
- **Room 2 has a post past the gap** to hook onto.
- **Links explained:** modules have edges; when two touching edges match in colour they link, a passive boost. A chart in room 3 shows each colour's power (cyan fire rate, red damage, violet move speed, orange reload, mint kill bits).
- **Hints:** stand still for a moment and a gold arrow shows what to do (the firewall, the chip, the post with an aim line, the two bays to swap on your card, the core, SYSOP, the door).
- **SYSOP talks beside its line** in the tutorial; in the workshop it goes back to its spot for the reroll.
- **SYSOP glows gold when a reroll is ready** (in the run too).
- **SYSOP's lines show big on the room** (top middle; low in the boss room), not only on the console below.
- **Leaving.** On your first RUN the last door leads into the real run; from the hub's TUTORIAL folder it brings you back to the hub. Hold Enter to skip, as before.

One-liner (PLAN 3, M117): Is INSTALLER.EXE too easy, or about right for a first fight?

# Earlier: M124 to M124.6, living light (PLAN 2.30-2.36)

- **Every stage lights itself.** The floor is a step darker and is lit by the room's own machine: the buses from each door (cyan in stage 1, gold in stage 2), the key traces, the server racks, the wall lamps and monitors, the door locks, you, your shots and the bits.
- **A fight room wakes.** When you walk into a room with enemies it starts dim, then power runs along the buses from the doors inward.
- **Kills and clears move the light.** Each kill sends a pulse along the nearest bus to its door. Clearing the room sends power out to every door, the room settles a little brighter, and slow pulses keep it alive.
- **THE HEAP's memory blinks.** Its floor blocks light up and go dark as memory is allocated and freed; a kill frees the block under it (a flash, then dark); clearing the room defrags it, a sweep of light from the middle out.
- **THE KERNEL's rings carry power.** In a fight a ripple runs out from the middle ring to the outer one; a kill flashes the ring it fell on; a cleared room keeps all three lit.
- **RASTER refreshes.** A scanline beam sweeps the floor; the stuck RGB pixels flare as it passes and fade; the hot patches glow; a kill redraws its row in a flash line; VSYNC's tells freeze the beam.
- **NETWORK carries traffic.** Packets of light run along the cable trays; a kill bursts some out; DDOS's tells flood every packet toward it.
- **SOURCE runs its code.** A line of code lights as it runs, a short trace behind it, looping now and then; the line you stand on is faintly highlighted; a kill sets a red breakpoint on its line; clearing the room compiles it in a sweep of light.
- **Boss brownout.** When a boss (VIRUS.EXE, DEFRAG.EXE, ROOT, VSYNC.SYS, DDOS.EXE, THE COMPILER) winds up an attack, it pulls the power: the room dims, the buses drain toward it and it glows red. When it attacks, a short flash (none with reduce flashing) and the light comes back.
- **Enemy shots read redder:** a thicker (2 px) red edge round a small white middle.
- **Glow.** Shots (yours gold, theirs red), doors, pulses, lamps and bits wear a soft ringed glow.
- **A kill kicks the camera** a tiny bit (the screen shake setting scales it).

One-liner (PLAN 3, M124): Dark enough, or too dark? Is the boss brownout too dark to fight in?

# Earlier: M123, the hub (PLAN 2.29)

- **A hub before the run.** PLAY now goes into the monitor: the desktop appears on the screen as the camera goes in, and you land on it. Folders: TUTORIAL, UPGRADES, DEBUG ROOM on the left, RUN (the infected drive) in the middle. SETTINGS and SHUT DOWN are the two buttons at the bottom right.
- **Choosing.** Arrows (or WASD) or the mouse. Your robot walks to the folder you pick and SYSOP says what it is on the console line. Enter, Space or a click sends the robot in.
- **RUN.** Black bars close over the desktop, "DEPLOYING UNIT...", then the run starts (a brand-new save plays the tutorial first).
- **DEBUG ROOM.** A safe room in a big window: move, aim with the mouse (your pistol follows it), click to shoot a dummy, Esc to leave.
- **Quitting a run.** QUIT TO HUB in the pause menu, and SPACE after a run ends, bring you back to the hub.
- **SHUT DOWN** pulls the camera back out to the desk and the title menu. **UPGRADES** is not there yet.

One-liners (PLAN 3, M123): Walk on the desktop, or snappier? RUN as one drive, or 7 sector folders?

# Earlier: M122 / M122.1, the title (PLAN 2.27, 2.28)

- **New title screen.** A computer on a desk in a dark room, lit only by its screen; the game's menu is on the screen over a real room: PLAY, SETTINGS, FEEDBACK, QUIT. Bugs and the player wander the screen.
- **Play with the desk.** Move the mouse: the wall and the desk slide a little (depth). Click the mug, the WANTED poster, or the bugs on the desk. Every key you press pushes its key on the desk keyboard.
- **PLAY.** The menu fades, the screen brightens and the camera goes into the monitor, then the run fades in.
- **QUIT.** The screen powers off like an old CRT (a line, then a dot) and the room goes dark. Any key skips it.
- **Moved.** TUTORIAL and CONTROLS are gone from the title (a new save still starts with the tutorial; CONTROLS is in the pause menu). OPEN LOG FOLDER is now a button in FEEDBACK.

One-liners (PLAN 3, M122 / M122.1): Night or room light? Scanlines on or off? Is the push into the screen the right length? Should TUTORIAL be replayable somewhere?

# Earlier: M114, settings (PLAN 2.25)

- **SETTINGS.** A new screen, opened from the title (where DIFFICULTY was) and from the pause menu. It looks like a circuit board. Sound: master, SFX and UI volume, mute when the window loses focus. Display: window mode (windowed, fullscreen, borderless), window scale (in windowed only), vsync, FPS cap. Comfort: screen shake, reduce flashing. Arrows or the mouse; Esc goes back. Your choices are saved.
- **Pause menu.** Esc now opens a real menu: RESUME, SETTINGS, CONTROLS, QUIT TO TITLE. It and the controls card are circuit boards like SETTINGS.
- **Dim.** Every menu (title, pause, settings, controls) darkens the game behind it.
- **Difficulty.** The title no longer has DIFFICULTY: every run is Easy for now.
- **Your keys.** Key prompts show the keys on your own keyboard. On AZERTY the second module key shows A (not Q) and moving shows ZQSD. F11 and the volume keys (- = M) are saved too.

One-liners (PLAN 3, M114): Board as drawn, title stays a purple plate, QUIT TO TITLE only: right? Does an AZERTY keyboard read right?

# Earlier: M116.1, SYSOP (PLAN 2.22)

- **Timer (M116.2).** The par clock now sits in the top row, right of the buff bar, instead of under the keys.
- **New mascot.** The blob is gone. The AI dev is SYSOP, an old beige terminal sitting on the bottom edge of the screen, at the bottom-left. Its screen shows its mood.
- **Console line.** Its lines now type out on a console line under the room. No speech bubble covers the floor anymore.
- **Quiet in fights.** While enemies are alive it only talks in the first 2 seconds of a room. After that it only reacts with its face, plus a "!" when you are hit. Anything it wanted to say comes when the room is clear. Bosses and the tutorial still talk.
- **Recompile on the mascot.** The 0/1 plate is gone. SYSOP's antenna is a reroll sign: gold and softly glowing when a recompile is ready, dim during a fight, grey once used. The first time it is ready, SYSOP tells you what it means. Pick up a chip and a gold arrow appears over SYSOP. Drag the chip over it and the screen turns amber. Drop it and the chip goes into the drive. The chip you drag now stays in front of the mascot.

One-liners (PLAN 3, M116.1): Should bosses talk through the fight, or only at phase changes? Is the reroll sign's explanation once per save enough?

# Earlier: M116, the polish pass (PLAN 2.21)

- **Transitions.** Room doors keep the smooth fade. Arriving in the armory or a new stage opens top to bottom in raster bars with a scanline, tinted per stage.
- **Teleporter pad.** The boss room's teleporter is a copper pad with cyan rings, rising pixels and a light column. Its tag now says ARMORY.
- **Teleport animation.** Step on the pad: you hold still for a third of a second while a scan line erases you, then you are scanned back in on the other side. Same when a stage starts.
- **Armory entry (stage 1).** You come in at the bottom of the room, and the airlock shuts behind you.
- **Armory exit.** The door at the top is now a teleporter booth with a pad. Walk in: scan, next stage. The pad is dark for a moment when you arrive, and while a chip is still on the floor.

One-liners (PLAN 3, M116): The booth in every armory or only stage 1's? Is the 0.35 s hold right? Airlock at the bottom, or on a side wall?
# Earlier: M115, Stage 1 is THE BOOT SECTOR (PLAN 2.20)

- **New look.** Stage 1 is a BIOS screen: blue floor, grey walls, a POST line and SAFE MODE on the floor. Stage 2 onwards looks as before.
- **Key traces.** Two traces run from the side doors to the armory door: west mint, east orange. Take an epic's key and, back in the start room, its trace lights up all the way to the door.
- **Wings.** West is the hardware wing (server boxes; its fight room brings a module). East is the weapons wing (gun cases; its fight room drops a gun when you clear it).
- **Pit stop.** The south room is still a fight; once it is clear, a restore point appears (and the minimap shows it as the fountain): E heals 2 hearts, once.

One-liners (PLAN 3, M115): 2 hearts at the pit stop, or 1, or all?
# Earlier: M113.6, upgrade pacing (PLAN 2.19)

- **Cores stop at V1.0.** A free core (the boss's, the mascot's, and the module ones) only raises a V0.1 prototype to V1.0. Every core has a small "V1.0" plate under it.
- **Nothing to raise.** If no prototype is slotted, the core lies grey with "+75" under it. Taking it gives 75 bits and Blob says: "EVERY MODULE IS V1.0. CORES STOP THERE. THE ARMORY GOES FURTHER." The mascot stops offering cores until you slot a prototype.
- **Locks.** While a core lies in the stage, every V1.0 or overclocked module shows a small lock next to its pips.
- **Armory.** RANDOM upgrade 150 bits (was 100), the module you choose 200 (was 150). Both still overclock. Evolve still overclocks for free.

One-liners (PLAN 3, M113.6): Should module cores (Locked Room, Mutation) stop at V1.0 too? Should Blob say the line when the grey core drops instead of when you take it?
# Earlier: M113, the QOL pass (PLAN 2.18)

- **Mascot recompile.** Once a stage, out of a fight: drag a module chip from the rack onto the mascot (it lights up gold). The module is gone; three new ones land on the floor at the same version. Take one; the other two vanish. The plate right of the mascot shows it: gold "0/1" while you have it, grey "1/1" once used.
- **Carried chips.** A chip an enemy dropped no longer breaks from your shots while the fight is on. Once the room is clear, 4 shots still scrap it for bits.
- **Summary.** The end screen shows your passives (links and secret combos) under your modules, each with its LV.
- **Status bar.** Its gold fingers now sit half inside the socket on the rack.
- **Katana.** It now cuts what the stroke covers, measured to the enemy's body (bosses were missed when their centre was out of reach). An overclocked Level-up takes the held katana to level 6 before your other gun.

One-liners (PLAN 3, M113): Drag onto the mascot, or a three-card screen? Keep the version, or start the new ones at V0.1? Is 2 px of fingers the right amount?
# Earlier: M112b, a run of seven stages: THE LINTER and THE COMPILER (PLAN 2.17)

Straight to the new stage: `godot --path . -- --inert-save --stage=6` (add `--room=elite` or `--room=boss` to start in that room).

- **Seven stages.** DDOS.EXE is no longer the end: it drops its core and a module, the teleporter opens, and the armory's door says STAGE 7. The minimap has seven pips.
- **THE LINTER (elite).** Three plates at the top of the room: NO STANDING STILL, NO DASH, NO FIRING. One is red for 3 s, then 1.5 s free, then the next. Its icon rides over you. Break it and a red squiggle and a lane appear, then a zap: step out of the lane. Right after NO FIRING it takes double damage for 1.5 s.
- **Two elites.** Its room also holds one earlier elite with a grey key card. Only THE LINTER drops the key.
- **THE COMPILER, LEX.** It first reads your card as a build log: one line a module, one armour plate per overclocked module. Then volleys of ";" "{" "}" key-caps.
- **LINK (65%).** A conveyor and a BUILD bar. Each quarter of the bar ships three enemies, chosen by your first module's tag. Shoot the lit gear to stall the bar 3 s.
- **RELEASE (30%).** White and mint, alone: two rings of glyphs turn opposite ways, a fan of three lanes, then a dash.
- **The end.** "V1.0 SHIPPED" now comes after THE COMPILER.
- **Fix.** DDOS.EXE's WALL node and its stuck ball no longer hide behind the mascot.

One-liners (PLAN 3, M112b): Should the game count module uses for "most-used"? Is the wave table right? Does Parry count as firing? Should the rings follow the dash? Should the second elite scale to stage 7? Are the two new mascot lines right?
# Earlier: M111b, a run of six stages: MAN-IN-THE-MIDDLE and DDOS.EXE (PLAN 2.15)

Straight to the new stage: `godot --path . -- --inert-save --stage=5` (add `--room=elite` or `--room=boss` to start in that room).

- **Six stages.** VSYNC.SYS is no longer the end: it drops its core and a module, the teleporter opens, and the armory's door says STAGE 6. The minimap has six (smaller) pips.
- **MAN-IN-THE-MIDDLE (elite).** A grey relay with a violet cone that turns slowly toward you. Shots fired into the cone are caught ("CAUGHT n"); a red lane then shows where they come back ("RESEND n"). Go round it and shoot its back, or stop firing and step off the lane.
- **DDOS.EXE, NODES.** The tower is shielded. Four small nodes on the walls (PING, BOTS, WALL, LAG) each run one attack; kill all four. Each one takes a piece of the boss's bar.
- **FLOOD (60%).** Lit bars on two walls and light strips on the floor, then two walls of rings cross the room. Stand where two strips cross.
- **UNPLUGGED (25%).** A ball of cable. A red lane, then it rolls and sticks to the wall for 1.5 s: hit it then.
- **The end.** "V1.0 SHIPPED" now comes after DDOS.EXE.
- **Fix.** VSYNC.SYS no longer hops under the minimap in FRAME DROP.

One-liners (PLAN 3, M111b): Should a caught shot come back on its own path? Should piercing shots get through the cone? Is 10% a node right? Two flood walls a wave, or all four? Should the ball be hittable only when stuck? Are the two new mascot lines right? Are the smaller pips readable?
# Earlier: M110b, a run of five stages: THE THROTTLER and VSYNC.SYS (PLAN 2.13)

Straight to the new stage: `godot --path . -- --inert-save --stage=4` (add `--room=elite` or `--room=boss` to start in that room).

- **Five stages.** ROOT is no longer the end: it drops its core and a module, the teleporter opens, and the armory's door says STAGE 5. The minimap has five pips.
- **THE THROTTLER (elite).** A big fan that walks at you. Every 6 s a bar fills on the top wall ("HEAT PULSE"), then the whole floor burns for 1.2 s. Stand in the blue circle round one of the four floor fans. The fan you used stops for the next pulse: pick another.
- **VSYNC.SYS, SCAN.** Two lit columns show where the beam will have gaps; the beam then sweeps down the room. Between sweeps it fires two fans of fragments.
- **DOUBLE BUFFER (65%).** Two screens. FRONT is real, BACK is a picture: its shots are white outlines and cannot hit, and your shots go through it. The SWAP meter fills in four ticks; on the fourth they trade places.
- **FRAME DROP (30%).** "12 FPS": the beam is three times thicker and moves in steps, its next two steps shown; the boss jumps between spots, its next two shown as ghosts.
- **The end.** "V1.0 SHIPPED" now comes after VSYNC.SYS.

One-liners (PLAN 3, M110b): Is one hit a heat pulse right? Is the cool circle big enough? BACK as a picture that swaps with the real one, or two bodies? Should DOUBLE BUFFER keep the beam? Is the mid-run ROOT line right?
# Earlier: M109, Transform, Trainer and ALPHA (PLAN 2.11)

Boot with them: `-- --inert-save --modules=transform:1`, `--modules=trainer:2`, or both for ALPHA (`--modules=trainer:2,transform:2`).

- **Module keys.** Parry, Transform, Booster, Flask and Fusion share the keys: with one of them on the card it is on SPACE; with two, the upper one is on SPACE and the lower on Q; then C, F, G. The cap on each widget shows its key. Q is "previous weapon" again whenever no module holds it.
- **Transform: the gauge.** Kills fill six cells on the widget (12 kills). Full, the key cap on the widget lights.
- **The beast.** SPACE: you are a big blue beast for 6 s (9 s at 1.0), a bar above you drains. Fire is a claw swipe toward the cursor. The gun cards go dark with a lock; Auto-fire and the Katana wait too. A hit costs 1 s of form ("-1 S"), not a heart. When the form ends nothing hurts for 0.6 s.
- **Leap slam (1.0).** The dash key jumps toward the cursor and lands on a zone: damage and a short stun.
- **Overclocked.** Each kill in form adds 1.5 s ("+1.5 S", 15 s at most); the form ends on a roar that stuns the room 2 s.
- **Trainer: capture.** Shoot a common enemy down to its last quarter: a mint dashed ring turns around it, an E key shows when you are close. E: it is yours, in mint, with its HP pips and level above it.
- **The team.** 1 / 2 / 3 monsters by state. They attack what you last hit. Each levels from its own kills (LV 2 at 2 kills, LV 5 at 14). One that falls turns grey and sleeps until the room is cleared. Overclocked, a LV 5 one is bigger and sends a shockwave.
- **ALPHA.** Both on the card: in form you are your best monster, in blue, and the team goes into a frenzy (orange chevrons): faster, and nothing can drop it.

One-liners (PLAN 3, M109): The module keys go SPACE, Q, C, F, G from the top bay down: right order, or should a module keep its key when you move it? Capture at 25% or the last hit point: right, or too easy on 3 HP enemies? Should a bomb monster pop once and be gone, or keep popping every 3 s as built? Is one shot ring the right "elite attack" for every elite?
# Earlier: M108.9, Katana 1.0, the wave's end, the module's look (PLAN 2 "M108.9")

- **1.0.** No longer dash: the classic one. A kill by the blade still brings the dash back at once.
- **Recovery.** 0.9 s between slashes (M108.8); a dash still gives the slash back.
- **The wave's end.** Overclocked, a wave thins out at the end of its 6 tiles instead of vanishing.
- **The module.** The chip and the widget show a katana: curved blade, small guard, wrapped handle.

# Earlier: M108.7, the sheath, the ready shine, the sheet and FOCUS (PLAN 2.10 "M108.7")

Boot with it: `-- --inert-save --modules=katana:1` (add `,slow_motion` or `,anticipation` for FOCUS).

- **Sheathed.** The blade rests in a scabbard at the hip, nearer level, its handle out in front. It leaves the scabbard only through a cut.
- **Ready.** When the slash is back, a white glint runs down the scabbard and a small white star shows at the guard.
- **Sheet + lunge streak.** The slash fills the whole hit cone, then thins out; a streak of light lies along the lunge behind you. The overclocked wave is still the crescent.
- **FOCUS.** The kill slow-motion is a secret combo now, with its banner and chip: Katana + Anticipation, or Katana + Slow motion.

One-liners (PLAN 3, M108.7): the wave as a crescent or the full sheet? The star only when the slash comes back, or for as long as it is ready? The scabbard's colours?

# Earlier: M108.5, the Katana's carry and a full slash (PLAN 2.10 "M108.5")

Boot with it: `-- --inert-save --modules=katana:1` (add `,slow_motion` or `,anticipation` for the kill slow-motion).

- **At the hip, behind you.** The blade is back where M108.3 had it: low at the hip, trailing behind and a little down, now drawn behind the body. A slash is the draw-cut from the hip again.
- **A full slash.** The cut is a solid stroke: white (cyan when overclocked), thick in the middle, sharp at both ends, growing in two frames and thinning out.
- **The wave is the slash.** Overclocked, the whole stroke flies off at the slash's size and cuts everything it covers, not only what is on its centre line.
- **Smaller blade.** About a fifth shorter in hand; the reach is the same 2.2 tiles.
- **Heavier hit.** 8 damage, 0.65 s of recovery. A slash that hits freezes the game for 4 frames (7 on a kill), the camera shakes, the crescent is thicker and stays longer, the cut mark is larger, a kill bursts.
- **Slash, dash, slash.** Any dash (the blink and the hook too) gives the slash back at once: the bar on the blade's card snaps to full.
- **Kill slow-motion.** With Slow motion or Anticipation on the card, a killing slash slows everything (you too) to about a third for 0.35 s.

One-liners (PLAN 3, M108.5): is the stroke the look you meant, is the wide wave too strong at half damage? (M108.4: is the freeze the right length, keep the kill slow-motion?)

# Earlier: M108.3, the Katana around the dash and one strong slash (PLAN 2.10 "M108.3")

Boot with it: `-- --inert-save --modules=katana:1,parry` (`katana` alone for the prototype, `katana:2,parry:2` overclocked).

- **The hold.** Standing, the blade hangs from the hip behind you, on the side away from the cursor; it is never aimed like a gun.
- **One strong slash.** Fire: you lunge about a tile and a quarter toward the cursor and cut everything in a wide cone (6 damage: one slash for a common enemy of stages 1-2). Then the edge recovers for 0.5 s: the bar on the blade's card and the gauge on the widget refill, gold when ready. Holding fire slashes again as soon as it is. The lunge stops short of an enemy in front of you, a wall stops it, and nothing protects you during it.
- **1.0, the long dash.** The dash goes 1.6 times as far and takes 1.2 s to come back (0.8 s without the Katana). Kill something with the blade: the dash is back at once (the ring under you opens, the widget's dash strip flashes white). The dash cuts nothing any more.
- **Overclocked.** The slash still throws the sword wave; a wave's kill refreshes the dash too.
- **ONE CUT.** With Parry slotted, a parry sends you dashing through the attacker to its back, then the x3 strike lands. Your own dash stays ready. On a boss you stay where you are (the strike lands within 3 tiles).

One-liners (PLAN 3, M108.3): is 6 damage strong enough, are the lunge and the long dash the right length, should the lunge stop short of enemies?

# Next playtest: M108, Katana, Parry and ONE CUT (PLAN 2.10)

Boot with them: `-- --inert-save --modules=katana,parry` (add `:1` or `:2` for 1.0 / overclocked, for example `katana:2,parry:2`).

- **Katana.** Slot it: the gun in hand goes into the module and the blade takes its card (no rounds: three small cuts in the tray). Hold fire: two cuts then a wide third, toward the cursor (3 / 3 / 5 damage, about 1.75 tiles). Eject it: your gun is back. Level-up ranks it; Fusion and the Shop's SELL refuse it.
- **Katana 1.0.** Dash through a line of enemies: each one on the path is slashed (4). The same along Teleport's blink.
- **Katana overclocked.** Each swing throws a cyan crescent (half the swing, 6 tiles, through enemies).
- **Parry.** SPACE: a white arc around you for 0.2 s. A shot that reaches it goes back at the cursor (x2). A touch is parried too: the enemy slides back and sees stars for 0.5 s. A parry has no cooldown; a miss costs 1.5 s (the red column on the widget). A boss's shots can be parried, its body cannot.
- **Parry 1.0.** 0.3 s, and a parry gives the dash back.
- **Parry overclocked.** A parry starts OVERDRIVE: 3.5 s faster (move, fire, swings), a trail behind you, the meter on the widget; parry again to refill it.
- **ONE CUT.** With both slotted (anywhere), a parry puts you behind the attacker and the blade strikes it for x3. On a boss you stay where you are; the strike lands if it is within 3 tiles.
- A short hit-stop on a parry, a shadow strike and a lethal-dash kill (off under "reduce flashing").

One-liners (PLAN 3, M108): the blade's numbers and my other defaults are listed there; the art of both widgets, the cut and the arc is a first pass: what should change?

# Next playtest: M98, passive chips polish (PLAN 6.143)

- **Chips.** Each icon sits in the middle of its chip and never touches the coloured border.
- **Stacks.** Snap the same colour twice, three times: the chip's foot lights two, then three pips (no x2 badge on the icon).
- **Callout.** The second and third snap of a colour show the combo banner again, "RAPID LINK x2" with the total.
- **Secret combos** have cut corners; hover one: the second line says what it does.
- **Link boosts.** Buy a LINK BOOST in the armory: the chip gets a small gold corner, its hover name reads "... (LV 1)" in gold, with a "+1% PER LINK" line.
- **Armory.** The PASSIVES display shows the same chips, larger, with the level under each boosted one.

One-liner (PLAN 9, M98): the 14 combo lines and the icons are my drafts: change any?

# Next playtest: M97, playtest bug fixes (PLAN 6.142)

- **Rooms.** Kill a few enemies, walk out, come back: only the survivors are there.
- **Dropped modules.** Swap a Bank or Level-up out, take it back: its balance / level is still there (dropping a Bank pays nothing out).
- **Pause.** Pause while a core flies to the rack: the menu is on top.
- **Rack.** Prototype top teeth: no stray pixels at the right end. Snapped pairs and OC snaps show the black zigzag seam with a coloured rail. A snapped Timer keeps its mount round the bells. A snapped prototype's rainbow wires stay clean.

One-liner (PLAN 9, M97): Fusion's second-gun bug did not reproduce: where did the gun come from?

# Next playtest: M95, the colour is the boost (PLAN 6.141)

- **The rule.** Each module has coloured teeth on top and below. Two facing rows of the same colour snap, always; two of different colours never do. Try Anticipation over Auto-fire (cyan on cyan), then swap them (red on violet: nothing).
- **The boost is the colour's.** Cyan fire rate, red damage, violet move speed, orange reload, mint kill bits. Two seams of one colour add up.
- **Secret combos** are as before: card-wide named pairs, no colour needed.

- **M95.1.** Two seams of one colour: the chip in the buff bar shows x2 and its tooltip the total (+30%). Nine modules have teeth on one edge only (a flat edge never snaps): Champion, Flask, Fusion, Locked room, Mutation, Shop end a stack; Bank, Lucky Charm, Timer start one.

- **M95.2.** Every module has teeth on both edges again; the nine one-colour modules (Bank, Champion, Flask, Fusion, Locked room, Lucky Charm, Mutation, Shop, Timer) wear their colour top and bottom and snap on both. A chip on the floor shows its top and bottom teeth colours as small bars on its own top and bottom borders. Buff bar glyphs sit centred in their seats; the x2 badge is in the chip's corner.

One-liners (PLAN 9, M95): the five colours, their boosts and each module's colours are my picks: change any? 103 of 552 orders snap: right? Floor pips: readable?

# Earlier: M94, HUD hardware and the buff bar (PLAN 6.140)

(M94.3 to M94.5 below, the partner tables, are replaced by M95.)

- **USB plug.** Top left, between the rack and the hearts. Take a hit: a spark at the plug, the LED flickers. Pick up a bit or a key: a pulse runs into the bar.
- **Buff bar.** Right of the keys, on two sagging cables. Make a combo: the banner folds, its chips fly into the bar, a coloured pulse crosses the data cable. Hover a chip: name on top, stat under it. Quick-draw's boost and the Crates buffs show there with a draining bar.
- **Coloured teeth (M94.1).** The big teeth of each module box wear a partner's colour: one colour on top, one below, dimmed at rest. A module with one partner has no top teeth. Snap two modules: the teeth go full bright. Lift a chip: the teeth where it would snap blink bright. The small chips are plain again.

- **M94.2.** Hover a seam between two snapped modules: no floating combo tags any more. The two bars sit 1 px under the top edge, the USB plug right on the rack's wall. Buff chips are smaller (12 px), each with its own glyph.

- **M94.3: the teeth are the rule.** A pair snaps only when the colours line up: a module's top teeth name the module that must sit right above it, its bottom teeth the one right below. Put Quick-draw over Auto-fire: nothing. Swap them: HAIR TRIGGER. Top or bottom partner from the table's order; nine pairs snap either way up: right?

- **M94.4.** Facing teeth name each other: the upper module's bottom teeth are the lower module's icon colour and the other way round, saturated, never grey. Four boosts have no edge left and cannot snap (HAIR TRIGGER, SIDESTEP, REEL-IN, GILDED): accept? The status bar plugs into the rack with gold fingers in a slot (no USB plug): the spark and the pickup pulse play on the fingers.

One-liners (PLAN 9, M94): Crates buffs in the bar? One colour per edge clear? M83 jumper as the bridge? Second module's icon on a snap chip? Buff bar over the north door on the smallest frame?

# Earlier: M93, no shot from the left HUD (PLAN 6.139)

- **In the game.** Click or drag a chip on the module rack: no shot. Hold fire in the room and sweep the aim over the rack: it keeps firing.
- **Mockups to judge** (not in the game): `godot --path . -s tools/card_m93_preview.gd`, keys on screen. F1 the edge-pins board (single bridge, sandwich, held chip). F2 / F3 the banner folding into chips that dock in the buff bar; F4 a timed buff; hover a chip.

One-liners (PLAN 9, M93): the press latch right? Pins per partner on both edges: readable? Pins over the teeth, or instead? The buff bar as shown; Crates buffs into it?

# Earlier: M92, the readability pass (PLAN 6.138)

In the game:
- **Minimap.** Walk behind it (top right), or let an enemy or a bit get there: it goes see-through, then comes back.
- **Combos.** Slot Grapple and Auto-fire side by side: one SECRET COMBO banner (FISHING BOT), the snap (REEL-IN) as a small tab under it. Slot a pair that only snaps: a small SNAP plate, nothing else.
- **Getting hit.** Red on the side the hit came from, a short freeze, a colour split, a shake, your sprite blinks, the lost heart flashes.

- **Status bar** (M92.2). Hearts, bits and keys on one board, top left, 3 px under the top edge. Lose a heart, pick up bits and a key: each pulses.
- **Install** (M92.2). Slot a module: the whole screen boots (a colour split at the rim, one scan bar in the module's colour).

To trigger each one by key: `godot --path . -s tools/card_m92_preview.gd` (keys on screen).

One-liners (PLAN 9, M92): a secret combo called out once when it forms, or each time it acts? Hit-stop, vignette and minimap amounts right? Enemy shots behind the minimap: fade it too? The status bar with many hearts (Level-up): cap or wrap?

# Earlier: M90, the module pass (PLAN 6.136)

Four modules your friend could not read (FEEDBACK.md item 11), reworked. Watch each widget change when you upgrade it.

- **Quick-draw.** Nothing to charge any more. Switch guns: every shot hits x2 for 3 s (an "x2" drains over your head, the dial drains on the widget). 1.0: 6 s. Overclocked: x3. Switch again to restart it.
- **Bank.** The piggy only gets better: more savings make it shoot faster and harder (25 / 50 / 150 bits, at every state). 1.0: it reaches much further (it had to stand too close). Overclocked: faster and harder again. No more paid hits, no more green rounds.
- **Lucky Charm** (was Lucky 7; a horseshoe now). With Gold: a gold kill turns two reels, the worse one is struck out, the better one pays. Any other lucky draw (crate, cache, pack) pops two dice, the low one struck out.
- **Evolve.** Its screen shows what it evolves at this state: your dash (V0.1), your gun (1.0), the module below it (overclocked). No gun on the prototype any more.

One-liners (PLAN 9, M90): Quick-draw x2 on every shot for 3 / 6 s: too strong with a fast gun? The Bank without the Ranter and Crypto: missed? Piggy numbers (reach 9 tiles, overclock x1.4 pace / x1.5 damage): right? Two dice for the non-reel draws: clear enough? Quick-draw evolved (a kill refills the boost): fine?

# Earlier: M89, snap boosts (PLAN 6.130)

- **Modules work card-wide.** Every pair interaction (HOT LOOP, BULLET TIME, YEET, PAY TO WIN...) now works wherever the two chips sit. Try Auto-fire and Infinite ammo apart, then together.
- **Snaps are boosts.** Two chips that work well together snap when they touch and give one small boost with a tag: AUTO FIRE ++ (+15% fire rate), QUICK MAG, OVERVOLT, HAIR TRIGGER... Hover the joint: the tag and its number. Dragging a chip previews the "+ TAG" it would make.
- Every module has at least one snap partner (24 boosts, PLAN 6.130 has the table).
- **Fullscreen at boot (M89.5).** The game opens borderless fullscreen again (it had fallen back to a 1280 x 720 window). F11 for a window.
- **Tutorial room 2 (M89.4).** Three modules (Infinite ammo, Crates, Auto-fire); Blob shows the drag-swap on the card and asks to make Auto-fire and Ammo touch; the door opens on the first snap.
- **Armory upgrade keeps progress (M89.3).** Upgrading the Bank, Level-up, Booster or Timer at the armory keeps its balance, level bar, packs or streak.
- **Boss teleporter (M89.2).** After a boss, no far door: a teleporter appears where it was, a yellow NEXT STAGE arrow over it. Step on it for the armory.
- **One upgrade item (M89.1).** The mascot's upgrade is now the boss's core: it lies in the room, you walk onto it, it flies to a random module. To choose the module, buy the upgrade at the armory.

One-liners (PLAN 9, M89): do boosts feel worth a snap? Any boost you never notice? Any pair that should snap and doesn't?

# Earlier: M88, the friends build with your feedback (PLAN 6.129)

Rebuild with `powershell -ExecutionPolicy Bypass -File tools\export_friends.ps1` (writes `buildsriends\`), then zip it as in the M87 checklist below.

- **STAGE 1 (the key stage):** six rooms now. A classic fight room on each side of the start room and one south of it; each epic is behind a side room. The armory door is still in the start room and still needs both keys.
- **Feedback:** a FEEDBACK button on the start screen (between DIFFICULTY and OPEN LOG FOLDER). It opens the same questions; SEND saves them as their own line in `card_runs.jsonl`. Nothing pops up after a death any more.
- **After a death:** SPACE goes back to the start screen. Enter (or R) still starts a new run straight away.

One-liners (PLAN 9, M88): three classic rooms in stage 1: right count? Enter still restarting beside SPACE: fine?

# Earlier: M87, the friends build (PLAN 0.18, 6.128)

A checklist for your first friends playtest.

**1. Build and zip.** Run `powershell -ExecutionPolicy Bypass -File tools\export_friends.ps1`. It exports the release build to `builds\friends\` (never `builds\windows\`, your own exe), boots it twice on an inert save and prints `FRIENDS EXPORT PASSED`. Zip the whole `builds\friends\` folder (`PatchNotes.exe`, `PatchNotes.console.exe`, `FRIENDS.txt`) and send the zip. The console exe is only for you, if a friend's game crashes: run it to see the log.

**2. What to tell friends** (also in `FRIENDS.txt`):
- Unzip, run `PatchNotes.exe`. Windows may warn about an unknown app: More info, then Run anyway. It opens fullscreen; F11 gives a window, Alt+F4 quits.
- Press PLAY. A 3-room tutorial comes first (hold Enter to skip it). CONTROLS on the start screen shows every key.
- Easy is the game as it is; Normal has twice the bugs. Pick on the start screen.
- FEEDBACK on the start screen asks 3 quick questions (M88; before, they popped up after each run).

**3. Their log file.** Each run adds one line to `card_runs.jsonl`, in `%APPDATA%\Godot\app_userdata\Patch Notes\playtest\`. The start screen's OPEN LOG FOLDER opens that folder. Ask them to send the file back. It holds game numbers only: build, date, difficulty, the tutorial (done / skipped), stage reached, rooms, kills, time, the cause of death or the win, the modules with their states, combos, bits, upgrades, and their answers. No name, nothing uploaded. (On your own PC the same folder also holds your `runs.jsonl`; the friends build never writes that file.)

**4. What to ask them** (short answers, after they have played):
- Did the tutorial teach you enough to start? Anything you never understood (modules, snaps, upgrade chips, the key stage)?
- Where did you get stuck or lost? Did a door ever refuse to open with no reason you could see?
- Which module or combo felt best? Which did you never take?
- Easy or Normal, and was it right?
- Would you play again, and what would make you?

**Watch for** (you, if you sit with them): the key stage's two keys, the upgrade chip drag, the armory, the first death. Write down the moments they stop and look confused.

Changes in this build:
- **Start screen:** two new buttons, CONTROLS (the controls card) and OPEN LOG FOLDER (Blob says "THE LOG FOLDER. SEND CARD_RUNS.JSONL!").
- **Controls card:** one plate with every key (read from the input map), also shown once before the first tutorial room. Enter, Esc or a click closes it.
- **Feedback panel:** after a death or the v1.0 win: FUN 1-5, DIFFICULTY too easy / right / too hard, PLAY AGAIN? yes / no, an optional typed note, then SEND or SKIP (Esc). Then the usual summary.
- **Release builds:** F1 (next module) and F2 (upgrade) do nothing in an exported build; they still work in the editor.
- **F3 / F4 (same rule, debug builds only):** F3 goes straight to this stage's armory (the boss counts as beaten); F4 gives 500 bits.
- **Review fixes:** a key can no longer vanish (at the pickup cap, or merged by Level-up's gem cap); a held Enter on the summary no longer starts the next run by itself; the pause screen says ALT+F4 TO QUIT.

One-liners (PLAN 9, M87): the feedback panel after every run, or only the first few? The log written on your own PC too when you play the card run: fine?

# Earlier: M86, tutorial and start screen (PLAN 0.18.5, 6.127)

Straight in: `godot --path .` (your real save: the start screen, then your run; at M86 your save got only `difficulty` written if you changed it, and `tutorial_done` once a tutorial ended; since then the game also saves your settings, BYTES, upgrades, CODEX, records and first steps there), `godot --path . -- --inert-save` (the start screen without touching any save), `-- --tutorial` (straight into the tutorial). To see the tutorial without a new save, press TUTORIAL on the start screen.

- **Start screen:** "PATCH NOTES" over the first room, then PLAY, TUTORIAL, DIFFICULTY and QUIT. Arrows / W-S move, Enter takes, or use the mouse. DIFFICULTY opens the Easy / Normal plate (left / right on the button flips it too); the choice is kept for the next launch. The plate before every run is gone. The screen shows once per launch: SPACE after a run goes straight into the next one.
- **Tutorial (three rooms):** room 1, walk, then dash; Blob then throws GRAPPLE into the room, E takes it, and Shift now throws the hook. Room 2 gives AUTO-FIRE: it lands next to Grapple and the two snap (FISHING BOT); Blob says a snap is a hidden bonus and that modules work on each other even without one. Room 3 is a short fight with both; when it is clean, the east door is the way into the real run, which starts empty again (pistol, no modules). Hold Enter for a second to skip (the plate at the bottom right).
- **New players:** with no save file, PLAY plays the tutorial first; your existing save never forces it.

One-liners (PLAN 9, M86): PLAY on a new save plays the tutorial first, after the start screen: right? The real run starts empty after the tutorial: right? Hold Enter to skip: fine? Any line to reword?

# Earlier: M85, stage restructure: the key stage and upgrade offers (PLAN 0.18.4, 6.126)

Straight in: `godot --path . -- --inert-save` (the difficulty pick, then STAGE 1, the new key stage), `--stage=1` (straight to STAGE 2, the old first stage; a `--stage=` boot skips the pick and plays Easy), `--stage=1 --modules=booster,gold:2` (to see an upgrade chip refused on an overclocked module), `--difficulty=normal` (Normal).

- **STAGE 1 is new and short:** three rooms in stage 1's look. Two epic bugs (the virus elite with a few adds), one each side of the start room. Each drops a key (a gold key on the floor). The armory door in the start room's top wall shows a KEYS plate, 0/2, 1/2, 2/2, and the key slot in the HUD counts them too. Walk into the door with both keys and it slides open. No boss in this stage: through the door is the armory, as after every stage.
- **Then STAGE 2, 3 and 4** are the old stages 1, 2 and 3, unchanged (the virus boss, THE HEAP, THE KERNEL and ROOT). The armory door says STAGE 2 after the key stage, the mascot says "STAGE 2. STAY SHARP." and the minimap has four stage pips.
- **Upgrade chips:** from STAGE 2 on, the mascot's first offer in each stage is a lime UPGRADE chip (an up-arrow and +1) instead of a module, and later offers sometimes are (1 in 4). Drag it onto any module: that module goes one state up. An empty bay or an overclocked module refuses it and the chip stays in the room. If nothing can go up, you get a module as before.
- **Normal is x2 now** (your call): twice the common bugs in each fight room, spread over the room instead of standing beside the originals. A room still pays the bits Easy pays.

One-liners (PLAN 9, M85): the key stage at three rooms: enough? The door opens when you walk into it with both keys: fine? Upgrade chips at the first offer of each stage, then 1 in 4: right? None in the key stage: right?

# Earlier: M84, friends playtest tweaks: bank, armory, difficulty (PLAN 0.18, 6.125)

Straight in: `godot --path . -- --inert-save` (the difficulty pick comes first), `--modules=bank:2` (the Bank, overclocked) or `--room=terminal` (straight to the armory; a `--room=` or `--stage=` boot skips the pick and plays Easy, `--difficulty=normal` forces Normal).

- **Difficulty pick:** before every run (and after SPACE on the end screen) a plate asks EASY or NORMAL. It opens on your last choice (Easy the first time). Arrows / A-D move, Enter / Space / E or a click takes it, 1 / 2 pick at once.
- **Normal:** about half again as many common bugs in each fight room (copies standing beside the room's own), and they strike a little sooner and move a little faster. Bosses are unchanged. A room still drops the bits it drops on Easy (each bug pays a share).
- **Bank:** the tiers come much sooner: Investor at 25 banked bits, Ranter at 50, Crypto at 150 (they were 100 / 500 / 1000). A Ranter hit costs 15 banked bits (was 50).
- **Armory:** you can shoot and swap guns in there now, with no ammo spent, at a target dummy on the floor between the door you came in by and the upgrade machine. It flashes, wobbles and shows the damage, never breaks, and pays nothing.

One-liners (PLAN 9, M84): Normal at x1.5 or x2 (see `.check/m84/room_normal_x1_5.png` and `room_normal_x2.png`)? A room's bits the same on Normal (each kill pays less): right? Ranter at 15: right? The target dummy: keep it? Easy preselected the first time, then your last choice: right? Tutorial modules Grapple + Auto-fire (M86): right?

# Earlier: M83, combo snap (PLAN 6.124)

Straight in: `godot --path . -- --inert-save --modules=grapple:1,auto_fire:1,bank:1,timer:1` (a pair: FISHING BOT), `--modules=slow_motion:1,level_up:1,anticipation:1,crates:1` (a 3-run: STEP MODE), `--modules=gold:1,level_up:1,slow_motion:1,anticipation:1` (the full card: HOUSE EDGE) or `--modules=teleport:2,anticipation:2,slow_motion:2,quick_draw:2` (overclocked, three combos). To see a snap form, clear the room and drag a module next to its partner.

- **Puzzle teeth on every widget:** dark copper knobs under each widget and pegs on top, where the pin headers and the black jumper were. No LED any more.
- **The snap:** when a combo forms, the two widgets lurch, slam together, the teeth bite with sparks and a short shake, then they stay meshed on a bright copper seam. A run of 3 or the full card snaps gap by gap and every seam looks like a pair's. The chips on the right never move; only their traces bend.
- **Unplug and fire:** swapping a module out unmeshes the teeth and both widgets spring back. When a combo fires, the source module's teeth flash in its colour, then the target's white border.
- **Names:** only while you drag (+NAME for a combo you would gain, a struck-out red tag for one you would lose) and on hover over a seam. Blob says a short line the first time each combo forms in a run.

One-liners (PLAN 9, M83): option C for runs: fine? Copper teeth (not module-coloured): right? Blob's snap lines: keep them?

# Earlier: M82, the v17 HUD polish in game (PLAN 6.122, 6.123)

Straight in: `godot --path . -- --inert-save --modules=bank:0,booster:1,level_up:2,gold:2` (`:0` prototype, `:1` 1.0, `:2` overclocked; swap ids to see the others, e.g. `evolve:1,infinite_ammo:2,lucky_7:1,shop:2`).

- **Batch 1 as you approved it:** Evolve reads D G M in three cells; Fusion's G key off the frame; Shop's coin on the counter and its "30%" tag; Locked room's chevrons centred; Lucky 7 shows its tier (one reel, three reels, 7 7 7); an overclocked widget wears the 2 px coolant tube; one spacing grid everywhere. The empty board under the fourth unit stays: it is the slot 5 reserve.
- **Batch 2:** the Bank is a memory-bank chip (bare chip with tin pins, then a labelled chip, then gold pins and a glowing die), also the chip that follows you and the install sign; Booster, Level-up, Gold and Infinite ammo redrawn to show their state's rules; Gold's icon is a gold coin (one coin family with Shop and the reels); Infinite ammo's rounds are yellow like the HUD ammo; every overclocked bay chip gets the tube colour; the last seven widgets are on the grid.
- **Evolve swap (default taken, one commit to revert):** the prototype now speeds up the dash, 1.0 evolves your gun, overclocked unchanged, so D G M lights left to right.

One-liners (PLAN 9, M82): keep the Evolve swap? The memory-bank chip for the Bank? Gold keeps its name with the coin icon: right? Yellow icon rounds (HUD ammo unchanged): right? OC tube 2 px: fine?

# Earlier: M81c, ROOT's phases 2 and 3 and the v1.0 ending (PLAN 6.120)

Straight in: `godot --path . -- --inert-save --stage=3 --room=boss` (a straight jump has few kills, so 2 plates; slot some modules first to see their copies).

- **Phase 2 (under two thirds of its HP):** a red line scans down your tower, then ROOT's chest fills with red-pinned copies of your chips, in your bay order (an empty bay copies your gun). Each copy is one attack by tag: fake bits that pop (LOOT), rank pips and bigger volleys (FORGE), a sweeping shard line (CONTROL), slowing clock bubbles (TIME), a dash to a red X whose old spot explodes (MOVE), a crowned champion echo (RISK), side walls stepping in (MAP), faster attacks for 10 s (CHAOS). When it uses one, that chip pops over its head and your bay shows red static for a moment: your module still works. Shoot a copy off its chest to take that attack back.
- **Phase 3 (under one third):** the casing cracks off, leaving a faster core. Gravity flips wall to wall and the core floats to the far side. Every 12 s one of your modules is corrupted and a magenta pixel flies into the arena: shoot or touch it to get the module back at once.
- **The end:** the label hits 0000, the card ejects like one of your chips, Blob says "Patched. ...Ship it.", and the run ends on the V1.0 SHIPPED screen. No module offer.

One-liners (PLAN 9, M81c): did you see which copy was which? The copies' attacks: too many to read? Does the ending feel like an ending?

# Earlier: M81b, the KEYLOGGER and ROOT's first phase (PLAN 6.119)

Straight in: `godot --path . -- --inert-save --stage=3 --room=elite` (the KEYLOGGER) or `godot --path . -- --inert-save --stage=3 --room=boss` (ROOT; a straight jump has few kills, so it brings 2 plates and beetle echoes).

- **KEYLOGGER (stage 3's elite):** a keyboard beetle with the key card on its back. Your own footprints trail behind you: that is what it records. Every few seconds a red lane follows your last 3 s, then shards run along it. Don't repeat yourself; standing still leaves it a "?". At half HP it runs your path itself.
- **ROOT (the final boss, first phase only):** a giant broken copy of your card. Its label counts up to your kills, which buy its grey armour plates. Grey ghosts of the bugs you killed most come in waves (killing them chips a plate), a ring of shards with two gaps, a red rectangle it slams. At 85% it tears your minimap out: shoot the frame by its side to snap it back.

One-liners (PLAN 9, M81b): ROOT's toughness? Echoes chipping plates: worth it? Phases 2-3 and the ending come in M81c.

# Earlier: M81a, Stage 3, THE KERNEL (PLAN 6.118)

Straight in: `godot --path . -- --inert-save --stage=3` (add `--modules=anticipation:0,lucky_7:0,booster:0` to see the jammer take a bay offline and the tells; the gravity rooms show a red down-arrow on the minimap once you stand next to them).

- **A third stage after stage 2's boss:** 13 rooms on a 5 x 4 map, white monolith walls, a dark violet floor with faint rings that grows more corrupt (dead pixels, cracks) the deeper you go.
- **Four new enemies.** ROOTKIT: a bump moving under the floor (shots do nothing); it stops, the floor cracks into a red cross, spikes burst along it, then it stands up for a moment: hit it then. STACK: a crate that grows a block each time you shoot it while it walks; at 8 hits it leans toward you and topples, hurting you and its friends on the line. JAMMER: a magenta tripod that keeps its distance; its dashed red beam reaches for you while one of your bays flashes red; if it lands, that module goes offline (static on its widget) until you break line of sight, get out of range or kill it. GRAVITY WELL: a ringed planet that pulls you and bends every bullet, yours included.
- **The hacked mimic:** some loose chips are one of your own modules with static in the label and red pins that twitch. Close, it wakes, shows your module's tag and does a twisted version of it once (fake bits, a shard stream, a slow bubble, a blink behind you, a sealed door, a puddle, more HP or double bits).
- **GRAVITY BUG** in 2 rooms: a red bar fills along a wall, then everything slides toward it for 4 s (you keep 60% walking against it); walls go N, E, S, W, 3 flips, and it stops when the room is clear.

One-liners (PLAN 9, M81a): the jammer always aims at your lowest filled bay: fine? 2.5 s calm between pulls: fine? The 5 x 4 map: fits? Stage 3's elite and boss are still stage 1's (M81b).

# Earlier: M79d, the hidden head is no target; a room keeps its drops (PLAN 6.121)

Straight in: `godot --path . -- --inert-save --stage=2 --room=boss --modules=auto_fire:0` (Auto-fire on DEFRAG), or a plain `godot --path . -- --inert-save` for the drops.

- **No more aiming at the empty middle.** In DEFRAG's last phase (four little worms) the head is hidden, and Auto-fire used to shoot at the middle where it hid. Now Auto-fire, Grapple, DEAD-EYE, homing shots, chains and sparks aim only at what you can see, and your shots fly through the empty middle. Same while the head hides in the pile in phase 2 (it is a target again when it peeks out).
- **Drops stay on the floor.** Leave bits or a heart on the floor, walk to another room and come back: they lie exactly where they were, until you take them. Guns, chips and the core already did this. The next stage starts clean. A heart's 14 s timer pauses while you are away.

One-liners (PLAN 9, M79d): the heart's timer pausing while you are away: right?

# Also in this playtest: M80, five more combos (PLAN 0.17, 6.117)

Each line sets up one combo on touching bays (clear the room first to drag chips; **F2** upgrades a module as before):

- **IDENTITY THEFT** (Grapple + Champion): `godot --path . -- --inert-save --modules=grapple:0,champion:0`. Hook a champion (the dash key): its crown comes off onto your head and it becomes a common enemy. Your next hit knocks the crown off instead of costing a heart, and the bounty pays; clear the room with it on and it pays too.
- **YEET** (Grapple + Crates): `godot --path . -- --inert-save --modules=grapple:0,crates:0`. Hook a crate: it flies back along the pull, past you, and breaks on the first enemy it meets, hurting it; its loot spills there.
- **PAY TO WIN** (Bank + Shop): `godot --path . -- --inert-save --modules=bank:0,shop:0`. In the shop room, buy with too few bits: it sells anyway. The piggy turns red and grumpy and a red bar on the Bank shows the debt (40 bits at most). The bits you pick up pay it back before anything goes into the bank.
- **HIGH NOON** (Quick-draw + Timer): `godot --path . -- --inert-save --modules=quick_draw:0,timer:0`. With two guns (the armory, a drop), enter a fight: for the first 3 s the holstered gun's ring is full, so switch to fire a draw shot. Each kill by a draw shot adds 1 s to the par.
- **PANIC ROOM** (Locked room + Booster): `godot --path . -- --inert-save --modules=locked_room:0,booster:0`. Clear a sealed room and open its cache (E): a pack rises from it onto the Booster's stack (F opens it).

One-liners (PLAN 9, M80): PANIC ROOM at any state: right? The crate thrown back toward you: right way? Every bit you gain repays the debt: right? 40 bits of credit: right? The ring full for all 3 s: right?

# Also in this playtest: M79c, DEFRAG stays in the room and moves smoothly (PLAN 6.116)

Straight in: `godot --path . -- --inert-save --stage=2 --room=boss`.

- **The bite never leaves the room now.** A bite aimed slant-wise at a wall used to miss the end of its red lane and fly off the map for good. Now it always stops at the lane's end, and the head and every block stay on the floor in all three phases.
- **Smooth motion.** The blocks used to hop from point to point, which looked like lag, especially in the slow crawl before a side volley. Now the chain glides at even spacing and takes the corners in curves. The bite slows into a wind-up while its lane fills, then strikes fast and eases into the lane's end. The phase changes, the gather on the wall and the four worms of phase 3 glide into place instead of snapping (the worms now start where the blocks lay, not on the corners).

One-liners (PLAN 9, M79c): does the chain read as smooth now? The bite's wind-up (a slowed crawl) then the strike: clear enough? Is the first sweep's start (a short speed-up) fine?

# Also in this playtest: M79b, Stage 2's WARDEN and DEFRAG (PLAN 6.114)

Straight in: `godot --path . -- --inert-save --stage=2 --room=elite` (the Warden) or `godot --path . -- --inert-save --stage=2 --room=boss` (DEFRAG).

- **The WARDEN (stage 2's elite):** the magenta core inside a ring of three cyan plates that turn. Shots that hit a plate stop with a spark; aim through the gaps (explosions get round). Every few seconds it stops, red spokes point out of the gaps, then packets stream out of them: stand where no gap points. The ring turns the other way after each burst. At half HP a plate breaks off and the gaps get wider.
- **DEFRAG.EXE (stage 2's boss):** a screen head and a chain of grey blocks. Only the cyan LIT block takes full damage; every 6 hits the light moves one block back, and when it reaches the tail the head opens (its mouth) and takes double for 2 s. Phase 1: it crawls round the room, fires packets sideways from every block (yellow ticks first) and bites along a red lane. At 60%: the blocks line up on a side wall under a red bar and sweep across the room; find the dark hole in the bar and stand in its row. The head hides in the pile and peeks out now and then. At 25%: four little worms, each with its own lit block.

One-liners (PLAN 9, M79b): sweeps from the side walls only: fine? The VIRUS's sounds on DEFRAG: fine for now? Is the lit block easy to see?

# Earlier: M79a, Stage 2, THE HEAP (PLAN 0.16.2, 6.113)

Straight in: `godot --path . -- --inert-save --stage=2` (add `--modules=anticipation:0` to see the tells on the new enemies and the mimic's tick).

- **A new stage after stage 1's boss:** 11 rooms on a wider map, a teal floor in memory blocks, walls made of RAM sticks with tiny bone pins.
- **Five new enemies and a mimic.** Orange LEAK: grows every few seconds and leaves violet puddles that slow you (a dash crosses them); kill it and the puddles pop. Two green RACERS: they spread around you, show two red lanes, then dash in together; kill one and the other freezes under an hourglass and takes double damage. GARBAGE COLLECTOR: eats the bits on the floor (the number over its lid), gives them back with a bonus when it dies. FORK: a box that spawns little cyan threads; kill the box and they all die. POINTER: a white cursor that shoots where you stood a moment ago (pink crosshair), and its shot hurts the enemies standing there. A loose chip on the floor is a free module, unless it has two red pixels on its label: then it bites.

One-liners (PLAN 9, M79a): the wider map? The mimic's 8 bits? Stage 1 enemies in stage 2 tougher but same speed: right?
# Also in this playtest: M78c, bullet time and STEP MODE as an upgrade (PLAN 0.17, 6.115)

- **Slow motion alone** is now bullet time: the world goes at 0.4 and you at 0.7 (moving, firing, reloading and your shots). `godot --path . -- --inert-save --modules=slow_motion:0`. Upgraded to 1.0 it still stops time and you keep full speed.
- **STEP MODE** is now an upgrade: `godot --path . -- --inert-save --modules=level_up:0,slow_motion:0,anticipation:0`. Hold slow motion and stand still: the world freezes and the meter does not move, so plan for free. Move, shoot, reload or switch: the world runs at the slow speed and the meter drains. A level gives 3 free turns: your next actions keep the world frozen for half a second each.
- **HOUSE EDGE** on top: `godot --path . -- --inert-save --modules=level_up:0,slow_motion:0,anticipation:0,gold:0`. Each action still stops one reel window.

One-liners (PLAN 9, M78c): 0.7 for you in slow motion: right? Full speed at the 1.0 stop: right? Free turns cost no meter: right?

# Earlier: M78b, the other five combos and the offer dropped on a bay (PLAN 0.17, 6.112)

Each line sets up one combo (clear the room first for the drag; **F2** upgrades a module as before):

- **PARRY BLINK** (Teleport + Anticipation; Teleport + Parry since M117.6b): `godot --path . -- --inert-save --modules=teleport:0,parry:0`. Blink (the dash key) through enemy shots or a glowing enemy: the shots fly back as yours, the enemy on your line takes a hit.
- **DEAD-EYE** (Quick-draw + Slow motion): `godot --path . -- --inert-save --modules=quick_draw:0,slow_motion:0`. Once you hold a second gun (the armory, a drop), fire to charge the holstered gun's ring, then hold slow motion (S) and switch to it: the draw shot splits to the three nearest enemies.
- **ROULETTE ROUTE** (Path + Gold): `godot --path . -- --inert-save --modules=path:0,gold:0`. At a door the hand's last card is SPIN: take it and Gold's reel picks the room.
- **STEP MODE** (Level-up, Slow motion, Anticipation, any order): `godot --path . -- --inert-save --modules=level_up:0,slow_motion:0,anticipation:0`. Hold slow motion: the world crawls at 5% while you stand still and runs only while you move, shoot, reload, switch or dash. Each level gives 3 free turns: your next actions stop the world for half a second.
- **HOUSE EDGE** (the full card): `godot --path . -- --inert-save --modules=level_up:0,slow_motion:0,anticipation:0,gold:0`. In STEP MODE every action stops one of three reel windows over you; the third pays the line (x3 on three of a kind).
- **The offer on a full card**: with four modules slotted, when the mascot offers one, drag its chip from the floor onto a bay. The widget it would replace gets a red dashed edge and the gaps show what links or breaks; let go and it installs, the old one lands on the floor. E still opens the swap panel.

One-liners (PLAN 9, M78b): STEP MODE's feel (5% still, free turns of 0.5 s)? The SPIN card's odds? PARRY BLINK's reach? HOUSE EDGE's payout?

# Earlier: M78a.1, the chip is the handle (PLAN 0.17, 6.111)

Straight in: `godot --path . -- --inert-save --modules=slow_motion:0,anticipation:0,booster:0,path:0`.

- **Drag the small chip** in its bay on the right (not the big widget). Only the chip lifts; its widget stays where it is, dimmed, so you see the whole board and the previews (lime dashes, red X, amber edges), which now sit only in the gaps between the widgets.
- **The drop plays the real install** on both modules: the chips fly in, seat with the bounce and sparks, the widgets power up, then the new jumpers click together. Nothing is reset (meters, the Booster's stack, the Bank). You can grab again once both have settled. Right click or Esc still puts it back at once.

One-liner (PLAN 9, M78a.1): the full install for every swap: right length, or a lighter power-up?

# Earlier: M78a, positional slots (PLAN 0.17, 6.110)

Straight in: `godot --path . -- --inert-save --modules=slow_motion:0,anticipation:0,evolve:2,auto_fire:2`. **F2** upgrades a module as before.

- **Position is the combo.** Two chips that fit together link only when their bays touch (1-2, 2-3, 3-4). A small black jumper with a lime light snaps across the gap between them; bare pins mean no link. The pairs by tag (the gold rail, ROLLING UPDATE) are gone.
- **Move units with the mouse** when no enemy is left: drag a unit onto another bay and they trade places (onto an empty bay it just moves). It is free and keeps everything (state, meters, the Bank's bits). While you hold it: lime dashes show a link you would make, a red X a link you would break, an amber edge the module that would lose one. Right click or Esc puts it back. In a fight a grab does nothing.
- **The four combos:** BULLET TIME (Slow motion + Anticipation: a kill while slowed gives 12% of the meter back), HOT LOOP (Infinite ammo + Time-reload: the reload ring), FISHING BOT (Grapple + Auto-fire: the hook throws itself), CARD COUNTING (Path + Booster: the route is dealt with luck). A spark runs through the jumper when one fires; rest the mouse on a jumper to read its name.
- **Evolve** (overclocked) now evolves the chip right below it, if that one is overclocked too: an orange conduit runs down to it and it wears a lime corner. Move another chip under it and that one evolves instead; the big "EVOLVED!" beat plays only the first time per module.
- **The dash** belongs to the dash module highest on the tower: swap to pick yours.

One-liners (PLAN 9, M78a): the name tag at once on hover? A sound when a combo fires? CARD COUNTING as "the better of two hands": right?

# Earlier: M77e and M77f, your playtest fixes (PLAN 6.108, 6.109)

**M77f, Level-up:** a level needs twice the gems (level 2 at 6, level 3 at 16). When both guns are at the cap and the bonus hearts are given, the bar stops full in grey with a small lock: no level is wasted, it waits until something can level (a new gun, a module upgrade). Levelling no longer heals. A heart level shows a heart with an up arrow over "LVL UP". Try: `godot --path . -- --inert-save --modules=level_up:0`.

## M77e

Straight in: `godot --path . -- --inert-save --modules=quick_draw:0,champion:0`.

- **Guns on the floor** are the size of the gun in your hand. No bar under them: the outline shows the rarity (dark = common, cyan = rare, violet = epic, shifting colours = legendary).
- **Drops:** the elite drops a gun more often (35%) and a champion now and then (12%, one a room). Their rarity depends on the stage: mostly commons and rares in stage 1, more epics later. The boss still drops an epic.
- **Quick-draw:** the prototype charges in 3 s (was 4). A draw shot shows a small "X2" over you that drains like a liquid.

One-liners (PLAN 9, M77e): the floor guns' size and outline? Champion 12%, elite 35%: about right?

# Earlier: M77d, the evolutions (PLAN 6.107)

Straight in: `godot --path . -- --inert-save --modules=evolve:2,teleport:2` (swap `teleport` for any module). Evolve overclocked evolves itself and the other overclocked module: the EVOLVED tab on both. **F2** upgrades a module, so `--modules=evolve:1,<module>:2` then F2 (Evolve is the only module left to upgrade) shows the moment it evolves.

- **Evolve:** the holstered gun evolves too. **One other module evolves** (a small lime ring and the module's icon mark where its evolution fires; an evolved gun's card has a lime corner): Time-reload every reload perfect; Infinite ammo full ramp at once; Auto-fire the holstered gun at full rate; Quick-draw every switch a draw shot; Slow motion shots hang in stopped time then go together; Anticipation enemy shots and wind-ups slowed; Flask +1 charge, a drink heals 2; Teleport a decoy the enemies chase (they still hurt you if they reach you; a rest between decoys); Grapple the pulled enemy explodes; Level-up a max heart each level; Fusion G gives a legendary the other gun's rank-6 trick; Booster no card fizzles; Crates two buffs a crate (the buffs now sit on the top row, right of the north door); Lucky 7 lucky draws twice (alone: every kill's heart chance twice); Bank a twin piggy; Gold every spin 7 bits or more; Swarm extras fight for you 3 s, then turn; Champion a mod card drop; Timer par 25% longer; Locked room an upgrade core in the cache; Mutation E swaps to a second rule (4 s); Shop a free restock after each room; Path double rewards on a picked room.

One-liners (PLAN 9, M77d): Evolve picks the module for you: fine? Swarm's allies stand and shoot: or walk? Mutation's 4 s window: enough? Level-up hearts uncapped: cap?

# Earlier: M77c, your M77 feedback (PLAN 6.106)

Straight in: `godot --path . -- --inert-save --modules=fusion:0,evolve:1,lucky_7:0,mutation:0`. **F1** / **F2** work as before.

- **Guns swap like modules:** E on a gun on the floor puts it in your hand; the gun you held drops where it lay, with its rank, bullet mods, rarity and evolution, so you can take it back. With a free slot, E just fills it. No "which slot" panel any more. The armory and the Shop drop the gun you buy on the floor (paid at once), like a bought module; walk over and press E. A gun left on the armory's floor is lost at DEPLOY (the mascot warns once).
- **Fusion:** any two guns fuse at any rank, no Level-up needed (prototype: the result is rank 1; 1.0: the higher rank; overclocked: also both rank-6 tricks). Fusing drops both guns' evolutions; the mascot says so.
- **Evolve:** prototype: the gun in your hand evolves at once, and every gun you switch to or pick up after (one evolved form per gun; a fused gun too). 1.0: no burning trail any more: the dash comes back faster (x0.6 time), and so does Slow motion's meter, Teleport's charge or Grapple's hook when they own the dash.
- **Looks:** the Mutation banner shows its danger as red bars (like Path and the door plates); Gold's icon is a coin, Lucky 7's 7 is red; the route screen says "YOUR CALL."; the offer line "TRY THIS?"; the prototype chip redrawn after the v14 mockup (a DIP die with pins, a thin red jumper, a socketed LED, the stray pixels by the "1" gone); a cleared door's chevron hides behind Anticipation's plate; the armory's canister moved off the mascot's ledge; the Evolve prototype's "D" reads.

One-liners (PLAN 9, M77c): bought guns drop on the floor (one more E) rather than going straight to the hand: right? The holstered gun evolves only when drawn: fine? A legendary still never fuses again: keep?

# Earlier: M77b, the polish review (PLAN 6.105)

Nothing new to learn: the same run, tidied. Straight in: `godot --path . -- --inert-save --modules=level_up:2,evolve:2,fusion:1,crates:2`.

- **Icons:** Fusion, Lucky 7, Auto-fire, Level-up and Anticipation sit in the middle of their window now (one px off before).
- **Beats in a row:** a level that takes a gun to the cap with Evolve slotted shows LVL UP (or MAX), then EVOLVED, one after the other (they were drawn on top of each other). FUSED and EVOLVED look like LVL UP now (same shadow), with a magenta / lime ring instead of gold.
- **Evolve:** the widget's EVO sits in its own plate when full (the bar ran through it); the EVOLVED tab on an evolved module shows the whole word, and it goes away when Evolve is ejected.
- **Crate buffs** under the hearts have a dark plate (they sat on the orange wall rail).
- **The mascot** says its offers in capitals like everything else ("TRY THIS?").

One-liners (PLAN 9, M77b): danger as gold stars (Mutation) and red bars (Path, door plates): one look? The 7 on Gold's and Lucky 7's icons? "your call." in lowercase on the route screen? "UNTESTED BUILD." with no risk: drop it? Fusing drops the parents' evolutions: fine? The short slow-down when a module seats: keep?

# Earlier: M77, weapons: rarity, three epics, Fusion and Evolve (PLAN 6.104)

Straight in: `godot --path . -- --inert-save --modules=level_up:2,fusion:1,evolve:1`. `fusion:0` / `evolve:0` for the prototypes, `:2` for overclocked; add `lucky_7:2` to see the luck on the draws. **F1** / **F2** work as before.

- **Rarity:** each weapon card's plate now shows its tier: common bone (pistol, shotgun, revolver), rare cyan (laser, launcher), epic violet, legendary magenta with a prism rim and a light band crossing it. The armory's wall, the Shop's weapon and a gun on the floor show the same colours; the armory prices them 40 / 60 / 90.
- **Epics:** every boss drops one, an elite sometimes (15%), an overclocked Locked room's cache often (35%). Walk to it and press E. Try each:
  - **Packet SMG:** very fast, 30 rounds, a wide fixed spray. Rank 6: a packet that hits a wall jumps once at the nearest enemy.
  - **Overflow railgun:** hold to charge (a bar over you), let go to fire one rail through everything to the wall. Rank 6: a full charge fires a second rail.
  - **Firewall:** a short flamethrower; the floor burns where the flames end and hurts what stands there. Rank 6: the burning tiles are walls of fire that stop enemy shots.
- **Fusion (FORGE, new):** when both your guns qualify, a FUSE plate appears between the two weapon cards with the result drawn on it. Press **G** or click it: the two guns fold into one legendary in slot 1, slot 2 is free again. Pistol + laser = Bit gun (1s pierce, 0s bounce), shotgun + launcher = RAM launcher (blocks that stick and blow, three touching blow together), laser + revolver = Tesla gun (every hit arcs to three more), anything else = Glitch gun (shots alternate its two parents). Prototype: both guns at max rank; 1.0: both at rank 3; overclocked: the fused gun also keeps both parents' rank-6 tricks. Too early, G just tells you what is missing.
- **Evolve (FORGE, new):** a gun reaching max rank evolves by itself ("EVOLVED" over you, a new drawing, more damage and a family bonus: the shotgun more pellets, the laser a bigger beam...). 1.0: your dash also leaves a burning trail and longer invulnerability. Overclocked: also one of your overclocked modules evolves (an EVOLVED tab on its widget and a small extra by its tag).

One-liners (PLAN 9): the tier split and the colours: right? Epic drop rates: too generous? G for Fusion: right key? More recipes wanted? Fusion and Evolve need Level-up's ranks: fine? Borrowed sounds for the new guns: good enough for now?

# Earlier: M76, the Path module and the new door plates (PLAN 6.103)

Straight in: `godot --path . -- --inert-save --modules=path:1,anticipation:1`. `path:0` for a prototype, `path:2` for overclocked; add `lucky_7:2` or `booster:0` to see the luck. **F1** / **F2** work as before.

- **Path (MAP, new):** walk out through a door into a fight room you have not been in, and the game stops on the route screen (the mockup's scene 8). Left: the rooms behind you, ticked, and the room you are in (gold frame). Middle: the next room as cards. Right: the rest of the stage as question marks, wired to the boss room and its lock; an ELITE card that drops the key card has a gold line to the lock. **Up / down (W / S) or the mouse choose, E (Enter, Space or a click) goes.** The room you walk into IS the card you took:
  - **FIGHT:** the room as it was (its enemies, its bits).
  - **CACHE:** the same fight, then a data cache appears when it is clean (E: 12 bits).
  - **ELITE:** an elite and its adds. The first elite you kill in a stage drops the key card; the other one (the stage's own, or a second dealt one) pays 15 bits instead.
  - **RESTORE:** no enemies, a restore station (E: 2 hearts, once).
  The stage's own elite, restore room, boss and rooms you have been in are never dealt. Prototype: 2 cards. 1.0: 3. Overclocked: 3, each with its exact reward (+N), and **R** rerolls the hand once a stage.
- **Path + Lucky 7 or Booster:** the cards are drawn with luck: richer cards, fewer plain fights (Lucky 7 overclocked always deals ELITE, CACHE, RESTORE).
- **Anticipation's door plates (scene 7):** at 1.0 each door projects a small hologram in front of it: the room's icon, then 1 to 3 red danger bars, or a green tick when nothing waits there. With Path slotted, a room not dealt yet shows a question mark. Prototype: no plates (as before); overclocked: the plates and the auto-slow.

One-liners (PLAN 9): Path deals only rooms never entered (a room keeps its card): right? Four cards FIGHT / CACHE / ELITE / RESTORE (weights 4 / 3 / 2 / 2): want others (SHOP, a rule room)? A second elite pays 15 bits, no second key: fine? The screen waits for you (a choice): or should it time out? The question marks on the right are a sketch of the rest, not the real map: fine?

# Earlier: M75b, the M75 feedback patch (PLAN 6.102)

Straight to a fight: `godot --path . -- --inert-save --modules=grapple:0,mutation:2,lucky_7:1,shop:0`. **F1** offers the next module now; **F2** upgrades the module under the mouse (on the tower) one state, else the first one that can go up (a small "no" when it is overclocked). Both are playtest aids: no draw, nothing moves.

- **The four new logos:** Grapple a grappling hook on its chain, Bank a piggy bank with a coin dropping in, Quick-draw a pistol with speed lines, Shop a striped stall. All centred like the old ones.
- **Prototypes (the breadboard):** the general one is tidier: no solder blobs piling up, nothing in the bottom-right corner (where the jumper wires leave), pin legs under the read-outs as on the mockup's boards, no gold screws on the perfboard, holes never touching a read-out, the Timer's cut corner at its plate (it floated over the bells).
- **Grapple:** reaches 8 tiles (was 6). A hook that hits a WALL pulls YOU to it, stopping just short. Enemies are still pulled to you as before. The Auto-fire throw never pulls you.
- **Mutation:** each rule has stars on its banner: Rubber walls and Big shots one, Rush hour, Giants and Ice floor two, Mitosis three (Bit burst one). Clearing a ruled room pays a bounty of 8 / 16 / 24 bits that bursts out of the middle; a luck roll can raise it (x1.25, x1.5 or x2; Lucky 7 helps). 1.0 and overclocked: x1.5. Overclocked: every third ruled room cleared drops an upgrade core (the boss's) in the middle. The old overclocked +1 bit a kill is gone.
- **Shop:** the awnings stay inside their outlines; SELL says SELL once. **Selling a weapon:** drag its card from the tower onto SELL, or E under SELL (E goes through your chips, then the gun in hand). Common 20, rare 35, epic 60, +10 a rank above 1. Your last weapon is refused ("KEEP ONE GUN.").
- **The stage deploy hitch** is gone: the stage's rooms are drawn a few ms a frame after you go through the door (the longest frame there 200 ms -> 29 ms on the dev machine).

One-liners (PLAN 9): Grapple: stop distance at the wall right? Bounty 8 / 16 / 24 and the luck roll's odds (x1 60%, x1.25 20%, x1.5 10%, x2 10%): right? Gun prices 20 / 35 / 60 +10 a rank: right? E for the gun in hand after the chips: fine, or a key of its own?

# Earlier: M75, the third batch of modules (PLAN 6.101)

Straight to a fight with all six at 1.0: `godot --path . -- --inert-save --modules=quick_draw:1,grapple:1,flask:1,mutation:1`. The other two: `--modules=bank:2,shop:1` (the shop room is the one with the awning on the minimap). Use `:0` for a prototype and `:2` for overclocked.

- **Quick-draw (CONTROL):** while you fire, the gun in your other hand charges (a ring on its weapon card, bottom-left). Switch (Q, 1 / 2 or the mouse wheel) onto a full ring: a big draw shot fires at once. Prototype: 4 s of firing, x2 damage. 1.0: 2 s, still x2, it pierces. Overclocked: as 1.0, then 1.5 s of double fire rate.
- **Grapple (MOVE):** the dash key throws a hook toward your aim. It hurts the first enemy and pulls a normal one to you (never you to anything). Elites, champions and bosses are only hurt. 1.0: the pulled enemy is stunned 0.8 s (stars). Overclocked: the hook jumps to a second enemy within 4 tiles. With Auto-fire slotted it throws itself at the nearest enemy every 3 s.
- **Flask (TIME):** C drinks: one heart back. At full health it refuses (a small "no"). Refills after 25 kills. Prototype 1 charge, 1.0 2 charges, overclocked a 3 s shield with each drink.
- **Mutation (CHAOS):** each fight room gets a room rule: Rush hour (faster enemies, +1 bit a kill), Giants (bigger, tougher, slower), Ice floor (you slide), Rubber walls (your shots bounce), Mitosis (common enemies split in two), Big shots (your shots bigger and harder). A short banner shows its name and icon; it lifts when the room is cleared. No preview by the doors. 1.0: a bonus rule joins the draw, Bit burst (every kill bursts into 3 more bits). Overclocked: +1 bit a kill in a ruled room (+50%).
- **Bank (LOOT):** 15% of every bit you earn goes into the bank (it cannot be spent at the armory; eject pays it all out). A piggy follows you and shoots. 100+ banked: the investor (it shoots faster and harder, its kills pay the bank). 1.0 adds 500+: the ranter (a hit costs 50 banked bits instead of a heart). Overclocked adds 1000+: crypto (green hex rounds; hits may mine a bit). **In a normal run you will not reach 100**: see the one-liner.
- **Shop (MAP):** one ordinary room each stage is a shop (its icon on the minimap from the start). Walk under a kiosk and press E. Prototype: a heart (15), a weapon (35) and SELL. 1.0: also a bullet-mod card for the gun in hand (25) and a reroll (10), all 30% off. Overclocked: everything free (once each). **SELL:** drag a chip from the tower onto the SELL kiosk (or E under it loads your next chip); E again or a click sells it: 15 for a prototype, 40 for a 1.0, 80 overclocked. Walk away or right-click to take it back. The Shop can't sell itself. No enemies; the kiosks block nothing.
- **Your M74f notes:** Timer: no PAR text; a beaten par shows the room's clock over you, big, with sparks (x2 / x3 with the streak), then the bits fly to the counter. Level-up: the card shows only its cells (3 / 5 / 6); once every gun is at the cap, a level gives +1 max heart (prototype 1, 1.0 2, overclocked 3 in the run), then a heal if you are hurt. Champion overclocked: every enemy of the room is a champion (one heart a room). The mascot throws an offered chip from its ledge (an arc and a bounce; nothing waits for it).
- **Fixes:** a shotgun or launcher with a big magazine keeps its shells in the card's tray; the bullet-mod tiles sit at the bottom-right of the card's window, off the barrel.

One-liners (PLAN 9): the Bank's 100 / 500 / 1000 are out of reach (about 40 banked in a whole run): lower them (25 / 60 / 100, ranter cost 10) or bank more? Flask on C: right key? The room rules lift when the room is cleared: fine? Shop kiosks stand on the floor (the wall is under the HUD): fine? SELL prices 15 / 40 / 80: right? Overclocked Champion: one heart a room: fine? Level-up past its hearts heals: right?

# Earlier: M74f, the module states' verdict (PLAN 6.100)

Straight to a fight with the new beats: `godot --path . -- --inert-save --modules=level_up:2,time_reload:2,crates:2,lucky_7:1`. The rest: `--modules=gold:2,swarm:1,champion:1,timer:1` and `--modules=locked_room:2,infinite_ammo:1,time_reload:1`.

- **Time-reload overclocked:** hot rounds are big rounds (1.6x the sprite and the hit box, x1.25 damage). The shock wave is gone.
- **Level-up = the rank cap.** No Level-up: rank 1. Prototype cap 3, 1.0 cap 5, overclocked cap 6. Rank 6 gives each gun a new mechanic (pistol CHAIN, shotgun CALTROPS, laser OVERCHARGE, launcher MINES, revolver DEAD-EYE: the cylinder's last round is big, x3 and pierces everything). A gun reaching 6 pops a gold MAX with a gold ring; its card gets a small gold star. Ranks already given stay when Level-up leaves.
- **Rank cells** only show with Level-up slotted or on a gun that was ranked up; the cells past the cap are dark with a padlock.
- **The LVL UP beat** shows the ranked gun's icon over the text.
- **Crates:** a buff lasts 12 s, shown under the hearts (icon + bar, red and blinking in its last 3 s). Overclocked: stronger, and buffs stack (the same one adds time, up to 30 s).
- **Lucky 7:** a small red 7 flips and pops where it made a draw better.
- **Gold:** prototype 22 skulls and no seven (its jackpot is the gem); 1.0 10 skulls, the seven pays 77; overclocked 10 skulls, the seven pays 154 and a heart. The seven's number is big and gold and stays longer.
- **Swarm / Champion:** a spark flies from the module's widget to the enemy (0.3 s), then it flashes; the enemy does nothing meanwhile (no attack, no contact). Nothing pauses.
- **Locked room overclocked:** the cache throws a weapon you do not hold onto the floor (E takes it; a full hand asks which slot). Bits and the heart stay.
- **Timer:** a beaten par stamps PAR! (PAR x2, x3 ... at 1.0 / overclocked) in the room, the bits fly to the counter and the widget stamps PAR.
- **Infinite ammo + Time-reload:** the ring turns by itself; every completed turn is a perfect reload (a small tick and the row flashes). No R.
- **The ammo tray** stays inside the card with a big magazine (narrower rounds, two rows past 8) and shows the infinity mark alone with Infinite ammo.
- **The mascot** stays on its ledge bottom left: it no longer hops into the room with an offer; it says the offer's line from there.

One-liners (PLAN 9): the five rank-6 mechanics: right ones? Ranks kept after Level-up leaves: fine? Crate buffs 12 s and kept across rooms: right? The gun on the floor with E: right, or straight into the hand?

# Earlier: M74e, no freezes, the boss core, the armory door (PLAN 6.99)

Straight to a boss: `godot --path . -- --inert-save --room=boss --modules=gold:0,level_up:1,booster:1`. The armory: `godot --path . -- --inert-save --room=terminal --modules=gold:0,booster:1,timer:2`.

- **No freezes.** A level-up, a bullet-mod card and the boss's death no longer stop the screen (the tower's blinks used to run inside one frame). No hit-stops; the short slow-down only when you take a new module from an offer.
- **LVL UP** pops over your head with a ring and sparkles (text only with reduce flashing).
- **The boss's core.** The boss drops an upgrade core: walk onto it, it flies to one of your modules and upgrades it (50 bits when everything is overclocked).
- **The armory door.** STAGE n (EXIT on the last stage) is a door in the back wall: walk into it. With a chip still on the floor it blinks red once; step out and in again to go.
- **Rank cells** were always drawn on the weapon card; without Level-up the rank stays 1, so only one cell is lit.

One-liners (PLAN 9): core by walking: fine? Lost if you leave the stage: fine? Slow-down only for new modules: right?

# Earlier: M74d, armory feedback patch (PLAN 6.98)

Straight to the armory: `godot --path . -- --inert-save --room=terminal --modules=gold:0,booster:1,timer:2`.

- **DEPLOY works.** The upgrade machine blocked the way under the DEPLOY plate; there is a walkway between the wall and the machine now. In reach the plate lights up with its E key; a click on it works from anywhere. With a chip still on the floor, the first press blinks the plate red and the mascot tells you; press again to go.
- **The acquiring plate** stays about 2 s and shows the module's state (V0.1 / 1.0 / OC); the fight slows briefly as the chip seats (not in the armory, not with reduce flashing).
- **Hover** a module on the tower with the mouse: its plate shows beside it.

One-liners (PLAN 9): plate time and slow-down: right dose? Hover linger 0.25 s: right?

# Earlier: M74c, the widgets by state (PLAN 6.97)

Every module's widget now shows its state: `godot --path . -- --inert-save --modules=time_reload:0,slow_motion:1,booster:2,auto_fire:2`.

- **Prototype:** a breadboard (brown perfboard, loose LEDs, tape, solder) with three coloured jumper wires to its bay.
- **1.0:** as before.
- **Overclocked:** the 1.0 widget pushed in its own colours (white bevel, brighter screens, white-hot read-outs, a scan line), two cooling tubes and a small pump to its bay. The overclocked chip is in the module's colour now, not gold.

One-liners (PLAN 9): do the eleven modules the mockup did not draw look right as breadboards? Booster magenta, Lucky 7 red, Crates bone: right colours?

# Earlier: M74b, the armory and the upgrade machine (PLAN 6.96)

Between stages the terminal is a room now. Straight there: `godot --path . -- --inert-save --room=terminal --modules=gold:0,booster:1,timer:2`.

- **Walk.** Nothing is paused and there are no enemies; your gun is holstered here. The tower stays live.
- **Buy.** Walk up to a thing on the wall and press E (or click it when you are close): a weapon, the heart, the module. A price too high turns the bits count red. The module drops out of the hatch onto the floor as a prototype: pick it up with E.
- **Upgrade machine** (right of the floor). The dice (100): a random chip flies from its bay into the socket. Or drag a chip from its bay into the socket with the mouse, then CONFIRM (250, E beside the machine or a click). Right click, Esc or walking away gives it back for free; an overclocked chip is refused. After the flash the chip pops out onto the floor one state up: pick it up with E.
- **DEPLOY.** Walk to the STAGE plate and press E (with a chip still on the floor it asks once).
- **Overclocked chips** have a white-hot icon and a heat line (M74c: in the module's colour, no longer gold). Prototypes have a small "V0.1" corner tape.
- **Acquiring.** Every time a chip goes into a bay a small plate types its name beside the bay, and some modules show a hint around you (Time-reload's ring, Auto-fire's bracket, Infinite ammo's belt, ...). Under a second, the fight goes on. Too much, too little?

One-liners (PLAN 9): drag only with the mouse: need a key for it? Gun off in the armory: OK? The plate and hints: keep, trim, or more modules?

# Earlier: M74, module states, bullet-mod cards, the terminal's minimum (PLAN 6.95)

Fifteen modules; each has three states. All numbers are first guesses.

- Any set at any state from the start: `godot --path . -- --inert-save --modules=booster:1,level_up:0,gold:2,lucky_7:1` (`id:state`, 0 prototype, 1 "1.0", 2 overclocked; new ids: `infinite_ammo`, `lucky_7`). `--stage=2` still works.
- **States.** Everything you find is a prototype: a bare green board with a "V0.1" tape. 1.0 is the cased chip, overclocked has gold pins and fins. Three pips under each bay (orange / mint / gold). Swap one out and take it back: it keeps its state. Do the three looks read at a glance?
- **Upgrades.** Each boss upgrades one random module for free (its bay blinks). The terminal sells a random upgrade (100) and a chosen one (250: then 1-4 or click the bay, Esc to back out).
- **Weapons rank up only through Level-up**, and it no longer asks: prototype a random held gun, 1.0 the gun in hand, overclocked one rank past the cap. A small pop flies to the weapon card. Missed the choice, or better?
- **Booster (F).** No pause: the pack tears open over your head and bullet-mod cards land beside you; walk onto one. Six mods (pierce, ricochet, split, explosive tip, chain spark, big magazine), silver or gold; the icon sits on the weapon's card. Left on the floor 12 s or when you leave, they fizzle. Readable in a fight?
- **Infinite ammo.** No magazine, no reload. With Time-reload too, R is a timing ring over your head.
- **Lucky 7.** Better luck on the reel, the pack's gold cards, crates and the cache. Its plate blinks when it helped.
- **Cache.** Solid now; stand beside it and press E.
- **Terminal.** Two weapons (rank 1; with a full hand it asks which slot), a heart, the socket, the two upgrades, DEPLOY. (M74b: now a room you walk in, see above.)
- Per-state effects of the other modules: PLAN 6.95.

One-liners (PLAN 9): which state numbers feel wrong? Overclocked Booster: take one of two, or both? Lucky 7 overclocked = always the jackpot: too strong? Time stop: enough that only enemies and their shots freeze?

# Earlier: M73, seven more modules and three stages (PLAN 6.94)

Thirteen modules now; a run is three stages (2 and 3 are copies of stage 1 for now). All numbers are first guesses.

- Any set on the card from the start: `godot --path . -- --inert-save --modules=teleport,crates,champion,timer` (ids: `auto_fire`, `teleport`, `crates`, `swarm`, `champion`, `locked_room`, `timer`, plus the six old ones). F1 in a run still brings the next module as an offer.
- Start in a later stage: add `--stage=2` or `--stage=3`.
- **Auto-fire.** The gun shoots the nearest enemy it can see; your trigger is off. Relaxing or boring?
- **Teleport.** The dash key blinks you toward the mouse and blasts where you left; the ring under you is its cooldown.
- **Crates.** Shoot them: bits, a heart, or a boot / hand buff for the room.
- **Swarm.** More enemies, each weaker.
- **Champion.** One crowned, bigger enemy per room; killing it ranks up the weapon in your hand.
- **Locked room.** Doors shut until the room is clean, then a cache drops: walk onto it.
- **Timer.** A small clock by your bits; clear the room before it runs out for bits. Nothing is lost if you do not.
- With Slow motion and Teleport both slotted, the one slotted last has the dash key; the other's widget dims.
- New sounds for all of these: `.check/m73/sounds.md`.

One-liners (PLAN 9): which numbers feel wrong? Is the dash-key rule right? Is +1 rank the right Champion reward? Timer with no penalty: OK? Three plain stages a run: OK for now?

# Earlier: M72, the sound pass (PLAN 6.93)

Nobody has heard these sounds yet: they were built from waveforms. You are the first ears.

- Audition all 106 in order, each named in the console: `godot --path . -s tools/sound_sheet.gd -- --play` (one family: `-- --play --only=gun_pistol,gun_shotgun,...`). The list with each sound's moment: `.check/m72/sounds.md`.
- Volume in the run: `-` / `=`, `M` mutes (not saved).
- Listen for: the five weapons (distinct? tiring at full fire rate?), hit / kill weight, the install (whirr, CLUNK, three ticks, the chord, which differs per tag), the bit chain climbing, slow motion (drone + everything pitched down), the pack (rip, three flips), the reel, the boss (a different tell per attack: can you learn them by ear?), its death.
- Tell me which are wrong, too loud, too quiet, too long. The terminal's hum and the boss's pulse are optional (one constant each).

# Earlier: M71c.2, juice on your feedback (PLAN 6.92)

- Hold Slow motion: the room turns violet-grey with a pixel frame, you and your shots keep their colours, enemy shots trail. Strong enough? Too much?
- Level up: the +1 heart tile (key 3) is under the hearts now.
- Swap a module out: its chip lands on the floor near you; E takes it back (its counters restart). It stays in that room.
- Open a pack: the cards show their rank as pips (stage 1 = rank 1).
- Booster widget: one pack with its count top-right.

# Earlier: M71c.1, your feedback on the stage (PLAN 6.92)

- **Gun in hand.** The player holds its weapon toward the mouse (16 drawn directions, behind the body when you aim up); shots still go exactly where you aim. Each weapon has its own drawing, the same on the tower.
- **Pistol only.** You start with the pistol; slot 2 is an empty seat. A second weapon: a Booster pack, or the terminal (40 bits).
- **Booster (F).** A pack now opens (rise, shake, tear, three cards flip; any key skips) and holds **new weapons only**. 1-3 or click. With two weapons it asks which one to replace (1 / 2 or click its tower card; the new one keeps that rank). Esc: keep your hand.
- **Level-up.** No cards: "LEVEL" pops over you and the answer is on the tower: 1 or 2 ranks that weapon up, 3 is the heart tile.
- **Ranks.** Five pips now. A weapon at rank 5 turns its card gold.
- **Gold.** The reel pops over the kill and its result flies to where it counts.
- **Terminal.** Smaller computer, the room around it, big bits count, the module floating beside it, prices dimmed when you cannot pay.
- **Also.** Key cap letters are centred; the boss door's gold threshold sits on the floor.

One-liners (PLAN 9): rank 5 or back to 3, and is rank 5 too strong? Level-up pauses the room: OK? Pack weapon takes the replaced weapon's rank: OK? No Booster means pistol-only for the whole stage: add another source? Does the held gun match your mockup (I could not open it here)?

---

# Next playtest: M71c, the stage's ends (PLAN 0.16)

A stage is now 9 rooms and has an end. On the minimap, special rooms show an icon once you have seen them (stood next to them): the virus (elite), the cross (fountain), the skull (boss) with a gold lock on its door.
- **Elite room.** A big virus with three bugs. It hops at you and, every few seconds, stops and throws a ring of shots. Dead, it drops the **boss key card**: walk over it, the slot beside your bits fills.
- **Fountain.** No enemy. Stand by the station and press **E**: every heart back, once a stage. At full hearts it refuses and keeps its charge.
- **Boss door.** Without the card it shakes and the key slot blinks. With the card it opens and takes it. The room closes behind you.
- **Boss: VIRUS.EXE.** Bar at the top. Four attacks, each shown on the floor first: a ring of shots with two gaps (stand in a gap), a rush along a lit lane (step off it), two spots where bugs land, and from half its life on, zones of bad pixels on and around you (walk out before they burn). At half life it tears itself open for a second (no damage then) and speeds up. It glitches; with "reduce flashing" on, none of that shows.
- **Reward.** The mascot brings a module chip: **E** takes it (full card: the swap).
- **Terminal.** Walk out by the far door of the boss room. Spend bits: a rank for either weapon (20, then 40; three ranks at most), a heart (15), one module (50). Up / down + Enter, 1-5, or the mouse. **DEPLOY** ends the run for now: the end screen shows rooms, kills, bits, time and your modules.
- **Also.** Weapon cards show 3 rank pips (the real cap). Nothing hangs behind the minimap or the hearts any more.
- **Dev aid.** `-- --room=elite`, `fountain`, `door` (before the boss door, card held), `boss`, `terminal` (60 bits) boot straight there; they combine with `--seed=` and `--modules=`.

One-liners (defaults taken, PLAN 9): 9 rooms? Full heal at the fountain? Elite and boss toughness and the boss's tell lengths? One random module as the boss's reward? Terminal prices (20 x rank / 15 / 50)? Is the boss readable: which attack is not?

---

# Next playtest: M71b.2 on M71b, the Game Card (PLAN 0.16)

**M71b.2 (your second pass).** The offered chip is small again (the player's size). Taking it is an event now: the chip flies to its bay, snaps in, the traces light, the widget builds and sweeps once, the mascot hops, a ring opens under you; a pair stamps its x2 tab. The rounds over your head are bullets (shells for the shotgun), and a reload is a small ring that fills; with Time-reload the ring carries the gold arc: press R when the marker is on it.

**M71b.1 (your feedback).** Shots now hit what is drawn (head and flanks of every bug; before, only the small box in the middle counted). The offered module is a big floating chip: walk near it, the E key pops and the tower lights the bay it would take; no name card. Every weapon has a magazine: the pips over your head are the rounds, R reloads, empty reloads by itself (1.3 s); Time-reload adds the gold timing window on top. Below, read "Time-reload" and the offer with that in mind.

Clear the first fight room: the mascot hops off its ledge with a chip. Walk to it and press **E** to slot the module; walk out a door to say no. Offers come after cleared rooms 1, 3 and 5.
- **Booster (F).** 6 kills make a pack (3 wait at most); F opens it: pick 1 of up to 3 (1-3 or click).
- **Level-up.** Enemies drop orange gems; a full bar is a pick for your two weapons.
- **Time-reload (R).** Weapons have magazines (6, shotgun 4). R reloads early; R again when the marker is in the gold zone is a perfect reload (hot rounds). Outside it jams.
- **Slow motion (hold Shift / right mouse).** Takes the dash's place. The violet cells under you are the meter.
- **Gold.** Enemies are gold and tougher; each kill spins the reel (bits, a heart, a rank on a 7, or nothing).
- **Anticipation.** Pins, the spy's line, the bomb's circle; doors show how many wait behind them.
- **Pair.** Slow motion + Anticipation light the x2 tab: a kill in slow motion gives meter back.
- **Full card.** Take a 5th module: the game stops, 1-4 or up / down picks the bay, Enter confirms, Esc cancels.
- **Dev aid (not shown in the UI).** F1 makes the mascot offer the next module at once. `-- --modules=booster,gold` boots with modules slotted.

One-liners (defaults taken, PLAN 9): offer rhythm 1 / 3 / 5? The TIME x2 bonus? A pack's new weapon replaces the one not in hand? Rank cap 3? Gold's odds and HP x1.5? Slow motion 0.4 for about 2.2 s? E no longer switches weapon?

---

# Next playtest: M71a, the Game Card run's foundation (PLAN 0.16)

The old campaign no longer boots. Start the game: you are in the start room of a 7-room stage, no title, no chat.
- **Controls.** WASD move, mouse aim, left click shoot, Shift or right click dash, 1 / 2 or the wheel to change weapon, Esc pause.
- **The room.** One room fills the view. Walk through a door to change room. Enemies wait in every room but the first and the exit; the doors are never locked, but they only light up (mint arrows) once the room is clean. A room you leave before cleaning is full again when you come back.
- **The six bugs.** Beetle (runs at you), worm (lines up, then lunges), trojan (slow and tough), glitch (splits in two), spy (shoots), bomb (lights its fuse near you).
- **The machine.** Left tower: your two weapon cards (pistol, shotgun; the one in hand is lit) and the Game Card with four empty bays (nothing goes in yet: that is M71b). In the view: hearts and bits top-left, the minimap top-right (gold = you, blue = seen, dark = not yet), a ring under your feet for the dash. The mascot sits bottom-left and reacts when you are hit and when a room is clean.
- **The end.** The exit room (the arrow on the minimap) ends the stage for now; Space runs again on a new seed. No elite, key, fountain, boss, terminal or module yet.

One-liners (defaults taken, PLAN 9): pistol + shotgun at the start: right pair? 4 hearts: fine? Enemies do not follow you through a door and an uncleaned room refills: fine? 3 to 7 enemies per room, more the further from the start: right amount? The actors at the mockup's size on a full-screen room: readable, or a closer camera? The game opens borderless fullscreen (F11 or Alt+Enter for a window); on 1920 x 1080 the room is 33 x 21 tiles, bigger than the mockup's 27 x 18: right size?

---

# Next playtest (G15b): M64.12 and M64.11 (feedback on M64.10), then M64.10, the chat tab and the bubble on the arena, on top of M64.9

- **M64.16.** P2: the bubble stays beside the camera you drag and flips near an edge; it is as big as its sentence. P3 / P4: the pieces fall out of the game and lie on the cabinet's bottom edge; grab each one by what you see. Put only the dash in the panel: the box is the dash's size. During a pass, grab the AI's camera again and drop it on another edge. Then the NEW GAMEPLAY slot, then the enemies: drag one to three into the cartridge (hover for a line; 1 / 2 / 3 and Enter work), CONFIRM. The three games play Arcade, Survival, Auto with no question between. "Which one is your game?": drop one icon in the cartridge. The chat stays on its tab for all of it (Enter or the tab opens it). Auto on a bottom band: the XP bar is right of the bubble. To check: do the pieces land in a good place? Is the cartridge clear? Is anything missed with the chat closed?
- **M65 (M65b).** The boss, the turns: after ATTACK is the only word left, press 1 (or Space, or click it). Each turn the AI adds one piece with a line and a PATCH slip: the HP numbers and its next move, a dodge (use it on CRUNCH), your genre as commands (cards / Nova and Evolve / Fire and Reload), then two hotfixes and the frame. You cannot die until every piece is in. At 35 HP its head opens (the BUG) and it hits harder. Beat it: v1.0.0 ships and the AI keeps the turns. A death in the turns restarts at the turns with every piece kept. To check: do the pieces arrive at a readable pace? Is the last form a real threat? Does your genre's kit feel like your genre? Does v1.0 land as an ending?
- **M64.15.** S2 to S3: no "hot-reload game" row. P2: the real mascot is in the camera you drag; shake it, hold it, drop it and watch its face. P3: life and kills show where the game has them, then fall loose; pick them up from there (the dash too). Something in the panel: two chips HEARTS / CAMERA by the panel switch its style, any time the HUD is being customized. After the enemies and before the genres: place the NEW GAMEPLAY slot (strip or panel); it previews Survival, the chips show Arcade and Auto; after "which one is your game?" the piece is just there. Columns: the camera is level with its bubble, and each genre's piece is stacked. The Auto tryout has 40 enemies and spawns faster.
- **M65a.** The boss, its shooter half: after the doors chapter comes "The boss". The room has one door, BOSS; step in. The room is empty, then your kill count rattles, leaves its corner, counts up to its HP and grows a jaw, horns and arms: THE COUNT. Its HP is the number on its forehead and the bar at the top (the mark is 70%). It shoots bone volleys and slams where you stand (red ring first); after a slam it is open (gold ring, hits count x3). At 70% it eats your genre's piece (your hand, the XP bar, the cylinder), grows, the frame closes in and it gains an attack made of what it ate. At 0 it breaks, the number goes 0, -1, 99, it comes back, and the walls, the hearts, the bar, your HUD and the floor go; one word is left, ATTACK, and the chapter ends there (the turns are M65b). Dying restarts at the phase you reached; from the second death in a phase the chat offers "go again, with help". To check: is the fight the right length and difficulty on your genre? Does the morph read as "the kill plate is the boss"? Is the frame closing in fair? Try FLAT too (desktop windows close in).
- **M68.** The map: after you pick your genre and place its pieces, the box becomes a room with doors in its right wall. Each door's sign shows its reward and its risk in skulls; walk close to see the room behind it; step into the doorway to pick it. Clear the room, walk on the prize in the middle, pick the next door. Three picks: HEAL or your genre's prize, then the AI adds an ELITE door, then a GUARDED one. Rewards follow your genre (packs and ranks, gems and passives, rounds and gun parts). With 2 hearts or less one door is always HEAL.
- **M64.14.** The left and right columns are narrow now, with the AI's camera at the top like in the bands. Put a HUD piece in the panel: the AI asks once, hearts or its camera's screen. Hearts: rows of ten in a band, stacks of ten in a column, a dash bar that stays one size. Camera: battery packs of five cells (one more pack every five max health), a tick meter for the dash, a tape counter. Options > HUD > "The panel's look" switches it.
- **M64.13.** Before P2 the game fills the screen (only the top banner). Drag the AI's camera toward an edge: that border grows in; drop it and the border pops in, the AI in it. Four seats now: bottom, top, right, and a new left column. The game view fills the whole width the border leaves (no black bars), showing a little more of the arena.
- **M64.12.** P2 is drag and drop now: the AI's camera waits in the middle of the game; drag it (or click it, then a seat) to the bottom band, the top band or the side column. While you hold it, the seat lights up and the layout it gives is outlined. Dropping it there sets the layout.
- **M64.11.** The bubble's tail points at the AI's camera (down on the bottom layout, up on top, right on side), and the bubble never covers an ask's cards or the pack panel. The open chat now lies over the right of the game instead of pushing it: cards, CONFIRM and the hint centre in what is left. A gold arrow on the open chat's left edge (or a click on the tab) slides it shut. At the road's end the free roam plays your genre: Arcade packs and draw shots, Auto gems and levels, Survival crates and the hot reload.

PLAN 0.15.4 items 5-6 and the booster dock mockup. Start a new game (or `--autostart`) and play past the look (P2's cabinet), then into the Arcade tryout.
- **The chat is a tab.** Once the cabinet is on, the chat is a slim CHAT tab on the right edge while you play, and the game takes the width. The tab counts the lines said while it is closed. It slides open (about a third of the screen) when the AI asks something (the game pauses), when you press Enter to talk, or when you click the tab; it slides closed when play goes on, on Enter, or when you click the game. With reduce flashing it opens and closes at once. While you place HUD pieces (P3, P4) it stays closed until the CONFIRM. The raw terminal before the look is as before.
- **The AI's bubble is on the game screen.** Bottom layout: bottom-left of the arena, its camera still in the panel. Top layout: top-left. Side layout: the AI's camera and its bubble in the arena's top-right corner. While the chat is open the bubble steps aside (the chat has the line). When you place HUD pieces that corner is hatched ("no HUD here: the AI talks") and offers no place; a piece that used to sit there moves to the corner across.
- **Arcade's boosters.** The packs waiting show as boosters with a big count on each ("x1" too): red for plain, gold for gold, side by side. With none waiting, one dimmed booster. Under [F] OPEN ALL, a six-segment kill gauge; it turns gold with a little gold booster at its end when the next pack will melt two plain into a gold. A merge plays as three boosters sliding together, a squash, then a gold pop with sparks (reduce flashing: no sparks, no blink). The pack panel reads "PICK 1" (with a GOLD +3 tag on a gold pack) and "game paused".
- Minimal and Splat use the same layout in their own style.

One-liners (defaults taken): the open chat pushes the game aside on the bottom and top layouts (the mockup laid it over the game): fine, or overlay? The chat stays shut while you place HUD pieces: fine? A tab click during an ask keeps it open until you click the game or press Enter: fine? The unread count on the tab: keep? The slide (0.22 s): right speed?

---

# Next playtest (G15b): M64.9, the newcomer's road, on top of M69b

PLAN 0.15.4 items 1-4 (your M64.8 Arcade playtest of 2026-12-01). Start a new game (or `--autostart`) and play to the road's end.
- **After S3, the look.** No genre question and no chat upgrade at S3. The AI breathes first ("i've got some ideas for you!", "hmmm. but i need assets first...", "ok. first, a proper scene."), then the look's question, "do you like it?", P2 and P3 (the dash lesson) as before. The chat changes once, at P2's cabinet morph (in FLAT, with the look's patch).
- **The enemies: pick 1 to 3.** "ok. now we need some enemies." / "here's what i've got in mind.", the three new ones shown, then "which ones go in the game? one, two, or all three." Each card's preview shows that enemy alone in your look; ADD IT (the card's number again) marks a card IN THE GAME, again to take it out; CONFIRM (n) needs at least one. Every one you pick shows up from then on.
- **Three games, played.** "ok. now the game itself." then "which one do we explore first?" (Arcade, Auto, Survival). Each tryout is a fresh short round (about 15 enemies, roughly a minute) with the show's gift and tips, and your picked enemies in it. After the first: "two left. which one next?"; the last one follows by itself. The genre's dock sits in the bottom panel without asking.
- **Then your pick.** At the third tryout's end: "so. which one is your game? this one stays." Then P4 (your genre's pieces, already in the panel; move them or CONFIRM), IT'S PERFECT or REWORK, and the road's end.
- An older save already past S3 keeps the M64.8 order; a save at S3 or earlier takes this road.

One-liners (defaults taken): the new lines are drafts. Tryout length (15 / 19 / 13 enemies, about a minute each): right? Your picked enemies share 30% of the tryouts' spawns: right mix? The genre question bumps the version (v0.5.0): fine? P4 still says "before i show it: your genre's own pieces." after three tryouts: reword? On the old gameplay road the enemies chapter also takes 1 to 3 picks now: fine?

---

# Next playtest (G15b): M69b, Arcade's draw shot, on top of M69a

Genre depth, Arcade's turn (PLAN 0.14.1 item 1; you said "the current switch wasn't doing much"). Start a new game (or `--autostart`), pick ARCADE at the genre question and play the show.
- **Two cards in your hand, then a ring.** Once your hand holds two cards, the card you are not using gets a ring around its slot in the dock. It fills while you shoot with the other card (about 3 s of shooting) and holds when you stop. Full, it turns gold and glows (steady with reduce flashing on).
- **Full ring: switch.** Switch to it (Q, 1, 2) and its next shot is its **draw shot**, one per card: the pistol fires a 5-shot fan, the shotgun a wall (twice the pellets), the laser one beam through the whole room, the launcher a big shell (twice the blast), the Prism a 9-beam spectrum, the Cluster a carpet. The card's tab reads DRAW! until it fires. Switching before the ring is full is the old quick-draw (the next shot hits twice as hard), as before.
- **The AI explains it once**, on your first full ring: "switching cards always had a trick. nobody knew. it was invisible. my fault." then "see the ring? it filled while you fired. full: switch to it."; your first draw shot gets "that was its draw shot. every card has its own."
- **FLAT** shows it as text over the card ("ring ●●○○○", "DRAW READY", "DRAW!").
- **Survival's dock fix:** while the revolver reloads the word RELOAD shows once (under the cylinder); the hot reload's tile is now called GOLD (perfect count, MISS n). FLAT's corner line reads "in the gold n · miss n".
- Auto is unchanged (its piece is M69c).

One-liners (defaults taken): 3 s of shooting to fill a ring: right? x2 damage plus the shape: strong enough, too strong? The shapes per card: any you'd change? The lines are drafts. GOLD for the reload tile: fine?

---

# Next playtest (G15b): M69a, Survival's hot reload, on top of M64.8

Genre depth, Survival first (PLAN 0.14.1 item 3, "the best idea"). Start a new game (or `--autostart`), pick SURVIVAL at the genre question and play the show.
- **The first empty cylinder teaches it.** The AI: "empty. it reloads by itself. or hit R in the gold: instant." From then on, every time the revolver empties a short bar runs over your head with a gold zone (about half a second in).
- **R in the gold: a perfect reload.** The cylinder is full at once and the next two rounds are hot (orange pips; they blow up where they land, a small blast). The first one gets "perfect. those next two rounds are hot."
- **R outside the gold: a jam** (the bar turns red, the reload takes 0.45 s longer). One press per reload. No press: the plain 1.2 s reload as before. Clicking while empty still does nothing.
- **The dock counts them:** a RELOAD tile beside CRATES (perfect big in gold, MISS n under it); while the bar runs the hint says "R in the gold: instant, 2 hot.". In FLAT the bar is text over your head ("--|---===----") and the corner line says "reload: perfect n · missed n". Pad: B.
- Arcade and Auto are unchanged (their pieces are M69b and M69c).

One-liners (defaults taken): the bar is the reload itself (1.2 s, 0.9 s once the revolver is rank II) with the gold at 0.5-0.7 s: too easy, too hard? The two hot rounds are the next two of the new six (not two extra rounds): fine? MISS counts only presses outside the gold (a reload you let run is not a miss): fine? The lines are drafts. Stage 2's sessions (off the road today) do not have the hot reload: add it there when they come back?

---

# Next playtest (G15b): M64.8, the start's last fixes, on top of M64.7

The coordinator's replay review of M64.7, with your decisions of 2026-11-30. Start a new game (or `--autostart`) and play to the end of the genre's show.
- **No road question.** After S3's "three for three" the chat upgrades and the genre's question comes next ("ok. now the game itself. the big question first."). Everyone plays the same order: the genre, the enemies, the look with the HUD passes (and the dash in P3), then the show. An older save that picked "how it looks first" keeps its road.
- **The look's bug is on screen.** Just before "that's you. why are they all you? fixing!" three enemies appear near you and stand still (they can't hurt you and you can't hurt them) while they look like you, then while they are upside down; after "upside down. they don't mind. i do." they come for you.
- **The dash lesson waits for you.** In P3 place your life and your kills first; the AI talks about the dash a moment after both are placed (or after 25 s anyway).
- **No dead air before the show.** Right after IT'S PERFECT the AI answers in the chat ("perfect. let's play.") and the gift comes about 2 s later (it was 14 s, 24 s after a rework).
- **Auto's gift** opens a normal level-up with three cards (drawn from the shotgun, haste, area and your pistol's upgrade), not a single card.
- **Arcade's packs only merge to GOLD.** Three gold stay three gold: no platinum (kept for the roguelike). "wait. packs, still closed." now only comes near the end for a pack you left closed at least 10 s.

One-liners (defaults taken): the gameplay order for everyone (not the assets order): fine? "perfect. let's play." is a draft. The bug's enemies stand still while frozen: fine, or should they wander harmlessly? 10 s before the pack nudge, 25 s before the dash lesson gives up waiting: right lengths?

---

# Next playtest (G15b): M64.7, the genre shows taught by play, on top of M64.6

The show after the HUD passes is no longer a rigged demo: you get one small gift, then a real fight of 30-40 enemies, and the AI explains things as they happen. Play it once on each genre if you can (a new game, or `--autostart`).
- **Arcade.** "here. a free pack. F opens it.": one free pack of level-1 cards (nothing rigged). Pick one and the fight starts; every 6 kills is a real pack. Tips as they happen: your first earned pack, the first copy that ranks a card up, and the first time two cards sit at rank 4 (the fuse). If packs are still closed when about 6 enemies are left, the AI pauses for a moment and points at them.
- **Packs merge.** Keep packs closed: at three they melt into one GOLD pack ("you're saving them? at three they melt into gold."), and three gold melt into one PLATINUM. The chips under the pack show each tier with its count and dots toward the next merge; the word GOLD floats over you when it happens (no slow-mo). A gold pick is +3 ranks (a new card starts at 3) with at least one rare; platinum is +5 with at least one epic when a fusion is possible (else a rare). Cards wear `GOLD · +3` / `PLAT · +5`.
- **One press opens the whole stack**, best tier first, in one panel ("PACK 2 of 3"); the panel stays up until every pack's pick is done (Pixel, Minimal, Splat and FLAT).
- **Auto.** "kills drop gems. a full bar is a level. here, one on me.": one free level-up, then 40 enemies with real gems. Tips: your first earned level, and the first gun at rank 6 with its partner item (the evolve). Gems left lying on the floor for a while: the AI points at the nearest one.
- **Survival.** The revolver, then 32 enemies with real crates and found guns. Tips: the first empty cylinder (it reloads by itself), the first crate, a found gun running low, a found gun running dry. On the revolver with a crate near you for 5 s: the AI pauses and points at it.
- **The end** is the last enemy, then the road-end lines as before.

One-liners (defaults taken): all the show's lines are drafts: edit them? 36 / 40 / 32 enemies (Arcade / Auto / Survival): right length? F opens the whole stack: fine? The fuse and evolve tips come only if you get there in the show (else later in the run): fine? Platinum is silver-blue and does not merge further: fine?

---

# Next playtest (G15b): M64.6, the dash in the HUD pass, on top of M64.5

No dash choice any more: the dash comes with your HUD. Start a new game (or `--autostart`) and play through to the genre's show, once on each road if you can.
- **The gameplay road is shorter.** After X1 "how it plays": the genre, then the enemies (no dash chapter, no dash yet), then the look and the HUD passes, then the show. The genre's closing line is now "good. next: something to shoot at."
- **The dash is taught in P3** (the player HUD pass), on both roads. Your life and kills appear in the tray; a few seconds later the AI says "oh. i forgot to tell you about the dash.", the dash ships (a patch row in the chat, the version goes up one patch), "shift or right click. go on, try it." Dash once: the AI goes on a second later (or after about 7 s if you don't), asks "where do you want it?" and the dash piece appears in the tray. Place it like the others; CONFIRM shows once all three are placed.
- **It is the basic dash only:** a quick burst where you move. The hook and the teleport are not offered (they stay in the code for the paths or the roguelike).
- **FLAT** (say no to the look, then FLAT): there is no HUD to place, so the same three lines play at the end of the look chapter and the flat HUD shows "dash ready" from then on ("there. it sits with the rest of your stats.").
- **An older save** that already picked a dash (grapple, teleport, aim) keeps it and is never taught again.

One-liners (defaults taken): the three lesson lines and FLAT's closing line are drafts: edit them? The AI waits for one dash, or 7 s: right length? The dash keeps its own patch (the look chapter ships two): fine?

---

# Next playtest (G15b): M64.5, the start, polished, on top of M64.4

The rest of the flow review, plus your M64.4 notes. Start a new game (or `--autostart`) and play through to the end of the road.
- **Lines on time.** In S0-S3 each line now comes with its moment: a line with another waiting behind it is read for a short time, not the full read, so they no longer pile up (S3's "three of them. aim and shoot." came 3.7 s after the enemies; now at once).
- **The opening.** Say yes: the AI's joy ("yes! a player! i have a player!") comes right away, then the installer's question; the burst and "ok ok ok. stay there. i'm making the window." after your answer.
- **The new chat comes before X1.** S3's "three for three" lines finish, the chat window opens, then the question and its cards in it.
- **Old lines rewritten** (no fake gun, no walls to hook): see PLAN section 9 for the list; edit any.
- **The look's bugs are on screen.** At the landing three red squares come in near you, and they look like you for as long as the AI talks about it ("that's you. why are they all you? fixing!"); the upside-down bug lasts through its line too.
- **HUD sizes.** Pieces in the PANEL now fill their box (bigger hearts, ring and number); the corner plates sit further from the view's edge. Check BOTTOM, TOP and SIDE.
- **Less chatter.** The generic reactions ("more coming.", "Ooh, that one.") stay quiet while a chapter's script runs.
- **Labels and pitches.** The marquee reads "STAGE 1 · YOUR GENRE" (no S-number); the version only in its pill. New pitches on the X1 and genre cards; Arcade's P4 line ends "1 and 2 swap them. q too."
- **The chat survives the cabinet.** What the AI said in the plain chat is still there once the cabinet builds itself.
- **The road's end is in the game.** No cooking card: you roam your game, the AI says the road-end lines, the marquee's version pill reads "· finale in progress", the corner plate counts your kills (no clock), a few enemies wander in. Continue on a finished save lands there too.
- **Visual fixes.** No empty box in the band (a dashed "drop here" while a pass is open); the rework and tray tips fit their box and stay off your ring; the pack's card line moves above the cards when your hand is a strip; Survival's dock says "open a crate: a new gun." / "batteries: 0 of 1 found"; a Haste card that changes nothing reads "still 5.5/s (lv 3: 6/s)"; the strip's place says it covers the arena's bottom.

One-liners (defaults taken): joy before the installer, burst after it: right order? The rewritten lines: edit them? The road's end lines and "finale in progress": edit them? The strip stays an overlay (labelled), not a reserved band: fine?

---

# Next playtest (G15b): M64.4, flow fixes, on top of M64.3

The flow review's fixes. Start a new game (or `--autostart`) and play through to the genre's show.
- **The cards wait for the question.** B6 ("ok. what first: how it looks, or how it plays?") and every card row now open only once the AI has started saying the question.
- **P3 on the assets road** offers your life and your kills only: the dash is not built yet. When the dash ships later it sits next to your life (move it with a rework).
- **Rework a part.** At "so. is everything fine?" pick I WANT TO REWORK A PART, then PLAYER or GENRE HUD: no tray this time. Every piece stays where it is, outlined, and you drag any of them again ("drag an outlined piece. confirm in the chat."). BASE HUD shows the three layout cards again. After CONFIRM the last ask comes back ("and now? is everything fine?").
- **The AI's voice** is lowercase on the whole new road (S0-S3, the look, the genre, the dash, the enemies, the show, the reactions). Buttons stay in CAPS.
- **No terminal tab** above the chat any more.
- **The show (Arcade).** Packs and level-ups never pop back to back: at least 2.5 s between two pick panels. Check Auto's level-ups too.
- **After the show the road ends.** The AI says "that's your game. a small one, but yours." and "next: one full build, start to end. i'm still building that part.", then the finale's cooking card. S5, S6 and S9-S11 no longer play on a new save; an older save already past the show lands on that card. `--session=` still jumps to any of them.

One-liners (defaults taken): the dash by the life when it ships after P3: fine? 2.5 s between two pick panels in the show: right? The end line and the cooking card's three lines are my drafts: edit them? The stage card still says "Okay. Now we make it a real game." in capitals: lowercase it too?

---

# Next playtest (G15b): M64.3, the HUD passes, on top of M67

Start a new game (or `--autostart`) and pick a look (Pixel, Minimal or Splat). The HUD is now built by you, in three passes, and the old presets (on the player / panel / plates) are no longer asked (they stay in Options > HUD).
- **P2, where the AI sits.** After "do you like it?" the three layout cards (BOTTOM / TOP / SIDE COLUMN) show the HUD alone, no gameplay clip. Pick one: the cabinet builds itself part by part (the marquee, the view's border, the band or column, the AI's camera, the chat), about 2.4 s. With Reduce flashing on it is instant.
- **P3, your HUD.** Your life, kills and dash appear side by side over the game, one line each. Drag each one where you want it (on you, the panel, or one of the four corners), or click it then a place. Pick a placed one up again as often as you like. You can move and shoot the whole time. When all three are placed, a big CONFIRM shows in the chat: click it or press 1.
- **P4, your genre's HUD.** At the start of the genre's show: Arcade the hand (the pack gauge rides with it), Auto the XP bar (the cartridges stay in the panel), Survival the gun with its cylinder, then the ammo. Each comes with one line from the AI; place it the same way (the strip at the bottom or the panel; the ammo goes anywhere your life can), then CONFIRM.
- **The last ask.** "so. is everything fine?" with IT'S PERFECT / I WANT TO REWORK A PART as buttons in the chat (click, or 1 / 2). Rework: BASE HUD / PLAYER HUD / GENRE HUD reopens that pass with everything where it is, then the question comes back. IT'S PERFECT starts the show.
- **FLAT** skips all of it, as before.
- **Quit in the middle**: a reload resumes at the pass you were in.

One-liners (defaults taken): FLAT skips the passes: fine? P4 and the last ask at the start of the show (both roads), and Stage 2's look chapter only asks P2 and P3: fine? The pack gauge and the cartridges are not placed on their own: fine? The P4 lines are mine: edit any. The transform's speed? The number keys answer the chat's buttons and still swap weapons: fine?

# Next playtest (G15b): M67, the Splat look, on top of M66.1

A1 ("ok. what should it look like? I made three. pick one, they all still smell of paint.") now has three looks you can pick: PIXEL, MINIMAL and **SPLAT**.
- **Open SPLAT** (3 or a click): the same fight clip as a 3D scan rebuilt live: a dark ground with a dotted lattice, bodies made of soft colour points with a film of colour that turns with the view, walls with height leaning away from the view's centre.
- **Pick it:** it lands piece by piece, as the other two do. Each new piece runs the **scan line** once down the view with a "+ chaser" / "+ player" tag; each single body gathers from scattered points over **0.9 s** inside its own autofocus brackets ("SCAN n%"). Its own lines: "splat. a scan of a room that never existed. hold still, it's still focusing." and "too many points. the floor is a wall now. rescanning." The frame, the chat and the Blob land on the first HUD question; the scan line runs again then.
- **In play:** a kill falls apart (its points puff out, drop and fade, 0.75 s); a hit tears the body (its scan rows slide apart) instead of a white flash; your shots are cyan with pink and blue fringes, theirs warm orbs; the cabinet is a dark glass "scan viewer" with a splat counter, an axis gizmo and the Blob as a cloud on a projector pad.
- **"do you like it?"** NO brings the row back with SPLAT marked CURRENT; MINIMAL or PIXEL then swaps the look, FLAT takes it off.
- **Reduce flashing:** no hit tear, no glow on the scan line, the film and the foil stand still, fewer blast points.

Please judge the timings in play (owner, 2026-11-29): the 0.9 s gather, the 0.75 s fall apart, the 1.25 s scan line. One-liners (defaults taken): A1's new line and Splat's lines: edit them? The Arcade / Auto / Survival UI is Minimal's layout on dark glass (no new pieces): enough of its own identity?

---

# Next playtest (G15b): M66.1, Minimal finished, on top of M66

Pick MINIMAL at A1, then play to a genre show (or S8). Nothing in Minimal should look like Pixel's drawings now.
- **Arcade:** the pack is a paper envelope with a "v" seal; it tears with a RIP! pill and deals hatched card backs that flip into paper cards (a glyph in a circle, the name, two lines, rank dots, the tier word at the foot). FUSE shows the two parents' glyphs joined by "+".
- **Auto:** the dock is paper cartridges (cut-corner weapons, round-top passives, dots for ranks, a star for rare, "max" when capped); empty slots are dashed. The XP bar is a thin paper bar with a teal fill ("LV 7  63%", gold UP!). The level-up and EVOLVE cards are paper cards; EVOLVED! is a pill.
- **Survival:** the revolver is a glyph tile; the cylinder has gold chambers and a teal arc while reloading; crates and the found gun are flat paper icons; the rounds are small capsules.
- **Lettering:** ARCADE / AUTO / SURVIVAL and the counts are plain ink, no gold outline. The flat HUD ("HP 5 / dash ready") and the "do you like it?" row are ink on paper, no white outline.
- **Pixel is unchanged.** Reduce flashing: no card shimmer, softer washes.

One-liners (defaults taken): the marquee title as plain ink text: fine, or do you want a drawn title? The "+" between the two parents on FUSE / EVOLVE: clear? Soft washes instead of white flashes in Minimal: enough?

---

# Next playtest (G15b): M66, the Minimal look, on top of M64.2

A1 ("ok. what should it look like?") now has two looks you can pick: PIXEL and **MINIMAL**. SPLAT is still "not built yet".
- **Open MINIMAL** (2 or a click): the same fight clip, drawn on paper: flat bodies of one colour each with a thin ink line and one white eye, a teal player, paper slabs for walls, coral rings for enemy shots.
- **Pick it:** it lands piece by piece, as Pixel does (the specimen, you, the shots and the enemies, the two bugs, then the room), with its own lines ("minimal. paper and ink. hold still, I'm ruling lines.", "too much paper. the floor is a wall now."). The frame, the chat and the Blob land on the first HUD question, as with Pixel.
- **The cabinet in Minimal:** a paper sheet on a dotted desk, the view in a thin ink frame with crop marks, the chat a white sheet, the Blob flat with a thin line, gold-ruled version pills, the Arcade hand as paper cards.
- **"do you like it?"** NO brings the row back with MINIMAL marked CURRENT; PIXEL then swaps the look, FLAT takes it off.
- **Reduce flashing:** softer hit flashes, a half-strength blast disc, four shards instead of seven.

One-liners (defaults taken): the Auto cartridges and the Survival revolver / crate docks keep Pixel's drawings in Minimal's colours (not redrawn yet): fine for now? Minimal's lines: edit them? The F10 key still toggles Pixel only (Minimal is in the F2 console): fine?

---

# Next playtest (G15b): M64.2, the road straightened, on top of M64.1

Start a new game (or `--autostart`); the road after "how it looks / how it plays" changed.
- **No "where do we start?".** After the genre pick the AI says "the dash first. then something to dash away from." and builds the dash, then the enemies.
- **No map chapter, no S4.** The arena stays the plain box until "The wrong slider" (S5), which has its walls and its gravity gag again.
- **The look does not touch the HUD.** Pick Pixel: the room, you, the shots and the enemies turn Pixel inside the dev desktop window. The window, the chat and the Blob stay as they were. "do you like it?" and FLAT work there.
- **The frame lands on the first HUD question.** "first: where do i sit while you play?" (BOTTOM / TOP / SIDE COLUMN) is asked on the dev desktop; on your pick the cabinet, the camera and the chat fade in. Then the HUD questions as in M62c.
- **Your genre is shown after the HUD, on both roads.** How it plays first: genre, dash, enemies, then "your genre next. ...I can't explain it on this HUD.", the look, the HUD, then the show. How it looks first: the look and the HUD, "it's prettier. there is still no game in here.", genre, dash, enemies, then the show.
- **The show plays its animations.** Arcade: all four of the AI's packs drop, tear and deal a card into your hand (three used to be a line of text), then the fuse. Auto: the gems, the level-up cards, EVOLVE. Survival: the reload, the crate, the found gun.
- **The look is asked once.** Stage 2 no longer opens on a second look chapter; "Fresh paint" (S9) opens it and asks the level layout.
- The version reads v0.7.0 at the end of Stage 1 (it was v0.8.0: the map's step is gone).

One-liners (defaults taken): the frame landing on the BOTTOM / TOP / SIDE pick: right moment? Four pack openings in the Arcade show: good, or too many pauses? S5's gravity is back because the map's glitch is gone: fine for now? An old save's "where do we start?" order is no longer followed: fine? v0.7.0 at the end of Stage 1: fine? My new lines: edit any.

---

# Next playtest (G15): M64.1, one mascot and cards that follow the look, on top of M64

A small patch on your two notes after M64. Nothing in play changed.
- **One mascot.** Before a look (the dev desktop): the chat's header no longer shows a small Blob; the one in the game's corner, with the bubble, is the only one. After Pixel (the cabinet): the chat's header has no Blob either; the one in the camera box is the only one, in all three layouts. The headers keep their name, role and status, moved to the left.
- **Bigger in the cabinet.** The camera box and the Blob in it are about a quarter bigger (BOTTOM, TOP and the side column). The bubble is 12 px narrower; nothing else moved.
- **The cards.** Before a look they are small dev-desktop windows: a key chip, the name, the pitch, a chip for CURRENT / NOT BUILT YET. Opened: a title bar, the preview in a thin frame, and two keys under it (`[1] [Enter] pick it`, `[Esc] back`). After Pixel they are the cabinet's own plates in its pixel font: a key cap, a ring under the mouse, a gold ring on the open one; opened, a small cabinet with the preview in a screen bezel, a gold PICK IT key and a BACK key. The question and the hint over the game are in the pixel font too.
- **Yes / no.** "want to move anything?" uses the same plates, and the one under the mouse lights up gold.
- New: a click on BACK closes an open card (Esc still does).

One-liners (defaults taken): is the Blob big enough now? The chat's header without a Blob: fine, or should it be shorter? In Pixel the cards are a little bigger than before and the preview a little smaller when the row is tall: fine? The "B" letter boxes beside the chat's bubbles stay: fine?

---

# Next playtest (G15): M64, the glitches, on top of M62c

Play to the gameplay branch and its items. Two accidents now happen between beats, once each per save:
- **In THE MAP (G4)**, after the walls grow in and before the layout cards: the AI says "hm. the levels. let me think." and gravity goes left, then down, then up (about 4 s each). It panics, then fixes it: "fixed. gravity's off again. you saw nothing." About 14 s in all. The chat shows `$ think --about levels`.
- **In THE DASH (G5)**, after the third dash and before the dash cards: "three dashes. one stays. let me think.", then your keys flip and time slows (the arrows around you show which key goes where). About 9 s, then "there. full speed, keys the right way. sorry."
- **Never during a question**: the cards wait until the glitch is fixed. Nothing of it stays: gravity off, keys back, full speed. No heal, no speed change.
- **Reduce flashing** (Options): no screen glitch and the arrows do not pulse.
- **Not again later.** After these two, "The wrong slider" (S5) no longer flips gravity (it is a short fight with your new enemy, about 22 s), and "Playground" (S6) no longer flips your keys. A save that already saw S5's gravity gets no gravity glitch in the map.
- **Gravity through the screen is not in.** It was never built (S11 only has its empty slot), and as designed it freezes the game for 9 s, which the new "never frozen" rule forbids. Tell me how you want it (see the questions).

One-liners (defaults taken): two glitches, not three: enough? Their places (the map before its cards, the dash before its cards): right, or elsewhere (a transition between two chapters)? About 14 s and 9 s: too long, too short? The inversion with nothing to dodge but two chasers: does it read? S5 and S6 lose their own accident after the glitches (S5 gets short): fine until the finale replaces them? Gravity through the screen: build it without the freeze, keep the freeze as an exception, or drop it? The lines are drafts: edit them?

---

# Next playtest (G15): M62c, the HUD layout, on top of M63c

Pick a look (Pixel) and go on to the HUD question. What is new:
- **First, where the AI sits.** Three cards: BOTTOM (today), TOP (the band over the game), SIDE COLUMN (a column on the right with the camera, the bubble, the chat and the panel). Walk around while they are up; open a card to see that layout drawn small; pick one and the screen moves.
- **Then the preset** (ON THE PLAYER, PANEL, CORNER PLATE: M62b's three styles), then **"want to move anything?"**.
  - **Yes:** each piece stops in the middle as it lands (hearts, the dash, the count). Drag it to a place, click a place, press 1-6, or Enter to keep it. Places: around you, the panel, any of the four corners. Two pieces on one corner share one plate. Try: life on you; kills, dash (and ammo) top right.
  - **No:** the pieces land one by one by themselves, as before.
- **The genre's own UI.** The first time your genre's panel shows (S8 on, or G6), the AI asks: a strip at the bottom of the game, or in the panel. On Survival it asks where the ammo goes first. Arcade: the hand and the pack gauge. Auto: the XP bar (the cartridges stay in the panel). Survival: the gun, the cylinder, the crates.
- **Options > HUD** (pause menu): the same six choices, and "Move the pieces on screen" to drag them again.
- Everything is kept in the save. The flat game (no look) is unchanged.

One-liners (defaults taken): Auto's cartridges stay in the panel, only the XP bar moves: right? On TOP the presets mirror (the count goes bottom left): right? The side column leaves empty room under a short dock: fine? The flat game has none of this: fine? The lines are drafts: edit them?

---
# Next playtest (G15): M63c, your genre shows (G6), on top of M63b

Play B6, then the genre (G1) and the order (G2): YOUR GENRE now has its own chapter, in the place you gave it.
- **Arcade.** "cards come in packs." A first pack waits: open it (a shotgun). Six chasers come; six kills fill the gauge and give a second pack: a copy of the shotgun ranks it up. Then a laser at rank four ("i may have stacked that deck."), then a pack with **FUSE**: shotgun and laser melt into a Prism. Then "that's arcade. now play it."
- **Auto.** "kills drop gems." Four chasers, their gems, a level-up pick. Then the AI pours gems in: several level-ups in a row. Then the pistol at rank six with Haste, and the next level-up shows **EVOLVE**: a Minigun. Then "that's auto. now play it."
- **Survival.** The revolver (six shots, then it reloads), three chasers, then seven at once (count your shots). A crate with a shotgun (it runs dry, the revolver comes back), an ammo crate, then the orbit on a battery and a battery crate. Then crates come on their own and kills heal.
- **Then the free play:** about a minute of your genre with everything it has (Arcade 45 enemies, Auto 70, Survival 25), and the chapter ends when they are gone.
- **After it:** S5 and S6 as before (S5 starts one patch later), and the old S8 ("Day one") is skipped: Stage 2 opens on the look's chapter (or S9 on the assets road). An older save past S8 never plays it.
- **The AI's lines in the items (G3-G6) now wait for each other**: a step comes once the line before it is said, and a question opens only after the lines before it. Lines no longer pile up or get dropped there.

One-liners (defaults taken): the steps are chained on your actions (open the pack, kill the six): right pace? The free play lengths: right? Survival shows the gun before the ammo crate (the revolver never needs ammo): fine? S8 is skipped once the show ran: fine, or keep it as a Stage 2 opener? The lines are drafts: edit them?

---# Next playtest (G15): M63b, enemies, the map and the dash (G3-G5), on top of M63a

Play B6, then the genre (G1) and the order (G2): the three items now play in the order you picked (your genre's own chapter comes in M63c; for now today's sessions play it after them).
- **G3, the enemies.** The AI builds each new enemy alone in front of you: a shooter ("this one shoots back"), then once it dies a tank, a lancer (it lines up, then charges) and a bomber (it pops when it dies: shoot it from afar), each about 6 tiles in front of you. Then **"the last three: which one goes in the game?"**: three cards, **TANK**, **BOMBER**, **LANCER** (text cards: you just met them). The pick joins the later sessions, as before.
- **G4, the map.** It starts as a box. "walls. watch." and the walls grow in from the middle; two chasers to walk around. Then **"and the levels: what shape should they be?"**: **ROOMS**, **GAUNTLET**, **SHIFTING**, each card with a short clip of that level. The pick builds in live (its first room grows in), with a short walk; SHIFTING moves once while you walk ("see? it moves.").
- **G5, the dash.** You get each dash for a few seconds, in turn: classic (shift or right click), then the hook (it grabs a wall and pulls you), then the teleport (through walls). Then **"so. which dash stays?"** and **"and where does it go: where you aim, or where you move?"**; each pick works at once.
- **After them:** the old S4 is skipped (the items built its walls, dash and enemy); S5 starts at v0.6.0 to v0.6.2 (the map is a minor, the other two patches, so it depends on where the map came) and S6 ends Stage 1 at v0.8.0 as before. B6 no longer asks the dash (only "what first?"). A chapter starts with what the items before it built (the walls after G4, your dash after G5).
- An older save that picked its dash at B6 skips G5; a save that never played G1-G2 plays the items in the list order (enemies, map, dash).

One-liners (defaults taken): one enemy at a time, each after the last one's death: right pace? Are the layout clips readable? Each dash for about 7 s: long enough? The YOUR GENRE place in your order is saved but not played until M63c: fine? On the assets road you have had a classic dash since the look: fine before G5? The lines are drafts: edit them?

---# Next playtest (G15): M63a, the genre (G1-G2), on top of M62b

Play B6 and pick **GAMEPLAY** (the genre comes right after), or pick **ASSETS** and finish the look and the HUD (the genre comes right after them).
- **G1: "what kind of game is it? pick carefully: this one stays."** Three cards: **ARCADE**, **AUTO** and **SURVIVAL**. Each opens on a clip of a bot playing that game at full power, drawn in your look (flat, or Pixel if you picked it), with the game's own moments drawn over it: ARCADE the PACK gauge, packs opening and a FUSE; AUTO the XP bar, LEVEL UP cards and an EVOLVE; SURVIVAL the revolver's cylinder, RELOAD and the guns and ammo you find. The pick is final.
- **G2: "where do we start? all four happen. you pick the order."** Four cards: **ENEMIES**, **THE MAP**, **THE DASH** and your genre's name. Pick one, then "and then?" with three, then two; the last one is placed for you. The AI closes with "that's the plan. I wrote it on my hand."
- **After it:** S4, S5 and S6 play as today (the order you picked is saved for the next builds, not played yet). The three tastes (old S7) are skipped: your genre is already picked, and S8 opens Stage 2 with its card and the title screen's beat. On the gameplay road, the look's chapter before S9 now opens with "It plays. It still looks like a spreadsheet."
- A save that never played G1 (an older one) still gets the three tastes in S7.

One-liners (defaults taken): are the three clips readable (the packs, the level-ups, the revolver)? Is "you pick the order" with the last one placed for you right? S4-S6 keep today's order for now: fine until M63b? Losing S7's tastes (and its title-screen notes) once G1 has picked: fine? The lines are drafts: edit them?

---# Next playtest (G15): M62b, the HUD (A4-A6), on top of M62a

Play B6, pick **ASSETS**, pick **PIXEL** and say **yes** to "do you like it?" (or play the gameplay road to S8: the same comes right before S9).
- **A4: "now the HUD. where should your health go?"** Three cards: **ON THE PLAYER** (hearts over your head, the dash ring around you, the count on a plate top left), **PANEL** (everything in one panel in the bottom bar, beside the caption; nothing on the game view) and **CORNER PLATE** (the count top left, the hearts top right, the dash bottom right). Each card opens on the same short clip, with its HUD drawn over it.
- **A5: the HUD lands, piece by piece**, with a few enemies around: first the health, then the dash, then the count (about 10 s; the chat shows `$ hud install ...` for each). Then **"keep it, or try another?"**: **KEEP IT** ends the chapter; **TRY ANOTHER** brings the three cards back with your current one marked CURRENT, and the new pick lands faster (about 3 s), then the same question.
- **A6:** the AI closes the chapter ("it's prettier. there is still no game in here.") and S4 starts with your HUD. On the gameplay road the line is "It plays, and now it looks like a game. Back to the toys." and S9 starts with it.
- **After it:** every session keeps your HUD, Stage 2 too. On **Survival** the revolver's rounds go where the dash goes (over your head, in the panel, or on the bottom-right plate).
- **FLAT** at A1 (after a no) skips the HUD question: there is no cabinet to put a HUD in, so the flat HUD stays.
- Smaller fixes: the card row fades when you walk under it; its hint line is brighter over the brick wall.

One-liners (defaults taken): are the three styles placed right (the panel between the caption and the dock; the corner plates top right and bottom right)? Is the landing's pace right (about 10 s, then about 3 s after "try another")? Should FLAT ever get a HUD question? The lines are drafts: edit them?

---# Next playtest (G15): M62a, the look (A1-A3), on top of M61

Play B6 and pick **ASSETS** at "what first?" (the look comes right after); or pick **GAMEPLAY** and play on to S8 (the look comes right before S9).
- **A1: "ok. what should it look like?"** Three cards: **PIXEL**, **MINIMAL** and **SPLAT**. Minimal and Splat are dimmed with NOT BUILT YET; they do not open and cannot be picked. 1 (or a click) opens PIXEL with its clip.
- **A2: the look lands, live.** Pick Pixel: first one enemy is drawn (it holds still, then you may shoot it), then you, then your shots and the enemies, three more enemies to fight, then the room, then the window's frame and the chat, then the AI's body. On the way the AI's bugs show: everyone drawn as you for a moment, things upside down, too much brick. About 30 seconds.
- **A3: "so. do you like it?"** once the arena is empty again. **Yes** keeps it and the game goes on in Pixel. **No** brings the row back with a 4th card, **FLAT** (no look: the boxes stay), and Pixel marked CURRENT. Pixel again lands it again, faster (about 6 s), and asks again; FLAT takes the look off for good.
- **After it:** every session is drawn whole in your look from its first frame (S4 with its square in the middle), or stays flat everywhere (S9 to S11 too). On the gameplay road S8 no longer promises "a drawing", and S9 does not install the look a second time.
- With **reduce flashing** on, the cards open with no grow.

One-liners (defaults taken): is the look its own short chapter right (one per road)? Is 30 s of landing too long or too short? Should FLAT be offered only after a no (as you said), or from the start? The lines are drafts (the same lowercase ones in Stage 2): edit them? Should a FLAT save ever be offered the look again later?

---# Next playtest (G15): M61, choice cards and tapes (X1), on top of M60a + M60b

Play B6 (the gun and three red squares) as below; the rest of G15 (the opening, B1-B5) is unchanged.
- **After the third kill, the arena stays empty and the AI asks** "ok. what first: how it looks, or how it plays?". Two cards come up at the bottom of the game: **ASSETS** and **GAMEPLAY**. Nothing spawns, and you can still walk around.
- **Press 1 (or click ASSETS):** the card opens big and plays a short clip of the game drawn in the Pixel look; the game pauses under it. **Press 2 (or click GAMEPLAY):** the clip changes to a busier fight, drawn flat. Only one clip plays at a time.
- **Press the same number again, Enter, or click the big card** to pick it. Esc or a click outside closes the big card and play goes on. The AI says a line about your pick ("looks first. ok..." or "plays first. good...").
- **Then the dash, the same way:** classic / grapple / teleport as three cards (no clip, text only), then "where you aim or where you're moving?". No frozen debrief screen any more.
- **Then the chat window upgrade and S4**, with its "play" gate as before. Both answers go on into the same S4 for now; the game remembers which one you picked.
- With **reduce flashing** on, the big card opens with no grow.

One-liners (defaults taken): are the two clips the right ones (ASSETS: a later Stage 1 fight in Pixel; GAMEPLAY: a Stage 2 fight with gems, flat)? Is pausing under the big card right? Should Enter open the chat while the cards are up (default: no, Enter picks)? The wording of the question and the two answers is a draft: edit it?

---# Next playtest (G15): M60a + M60b, the opening and the basics (PLAN v10)

Start a **new game** (`-- --new-game`, or a fresh save) and play from the blob's first line to S4's start. Look for:
- **The opening** (M60a): the chat and the blob alone, your replies, "do you want to play my game?", the burst, the game window.
- **B1: the square.** The window comes in on a white square that strains when you push a key and cannot move. The AI talks in the chat while the game runs; nothing stops for "play".
- **B2: movement ships.** The AI puts the keys in; your next key shoots the square off, far too fast, to a wall. Then "...too fast. fixing." and it moves normally.
- **B3: red squares** that go right through you. The AI adds more and more until the arena is crowded. Nothing hurts.
- **B4: the fix.** The AI turns the hurting on and every square bites at once: you die on the spot. No question. The AI apologises, and a new arena is back within about a second and a half.
- **B5: the empty arena**, then **B6: the gun** and three red squares. Three kills.
- **Then the dash pick** (today's: classic / grapple / teleport, then its direction), the chat window upgrade, and S4 starts with its "play" gate as today.
- **Enter opens the chat** at any time in B1-B6: say something, the AI answers; Enter or Esc closes it. While it is open the square does not move. With the chat closed, Esc opens the pause menu. 1 / 2 / 3 or a click answer the dash pick.
- **Quit and Continue** in the middle: you come back at the start of the chapter you were in (B1, B2, B3-B4 or B5-B6) with one AI line, no "play".
- **An old save** (one that played sessions before this build) starts over at the opening; your settings stay, and the old file is kept beside the save as `save.v9.json`.

One-liners (defaults taken): the blob is the body from the start (no body pick): right? Is the B2 slide funny or confusing? Is B3's crowd big enough before the fix? The B4 death has no question and comes back in about 1.25 s: right? Is the dash pick right after B6 the right place (kept as today's beat, with its frozen screen)? Should Continue go back to the chapter's start (default) or to the exact beat? All B1-B6 lines are drafts: edit them?

---
# Next playtest: M60a, the opening (PLAN v10, first step)

Start a **new game** (`-- --new-game`, or a fresh save): this is the first thing a new player sees.
- **No game window yet.** Only the chat on the desktop and the blob, alone where the game window will be. The blob talks to itself, a line every few seconds ("i'd love to make a game, but i've got no one to try it...").
- **Type anything and press Enter** (every key types, the movement keys too). The AI answers what you typed: try a hello, "bonjour", a question, an insult, a compliment, its name, keyboard mash, a very long line, or just Enter. Each kind has its own lines, in order (the same kind twice gives the next one).
- **"do you want to play my game?"** Say no, several times: each no gets a new answer and the ask comes back in new words. Anything like a yes ("ok", "oui", "sure", "why not") passes.
- **On a first install**, the installer's reduce-flashing question comes right after your yes (1 / 2).
- **The burst of joy**, then the game window fades in beside the chat and S0 starts as before. With reduce flashing: no flash, no sparks, only a soft ring.
- **Every line the AI says is in its bubble too**, in the opening and after it (the lines before a session, the replies to what you type, the lines after a session).
- **Continue** after the opening never shows it again; a save with progress never sees it.

One-liners (defaults taken): are the lines right (all drafts: edit them)? Is the installer's question in the right place, between your yes and the burst? Is one line every 5 s right for the blob alone? S0 after it is still today's (the caret in the corner, "hi. i'm the ai making this game."): M60b replaces S0-S3.

---

# Next playtest: M48.6f, the Survival dock (last of six UI steps: the whole cabinet)

What changed since M48.6e (play S9 on Survival past its `skin ui` moment, then S10 and S11 on Survival; let the revolver run dry and reload, pick up a gun from a crate, and in S11 take the batteries):
- **The Survival dock.** In the deck, right of the AI's caption: the gun tile (the held gun's art, its name, a gold rank chip, rank pips, a SIDEARM or FOUND tab), then the revolver's cylinder (six chambers, brass when loaded, dark when spent; an orange arc fills around it while it reloads; "4/6" or "RELOAD" under it). A scavenged gun shows its ammo left instead ("18/24", a six-part bar, "LOW" in red near the end). Then the pickups: CRATES with the count taken, and once a passive runs on a battery its charge (seconds and a bar). A short hint at the end: "battery: 1 of 3" in S11, otherwise what crates or the sidearm do. The old small AMMO panel is gone.
- **On you.** The rounds over your head are pixel pips now (lighting up in orange as the revolver reloads), clear of the dash ring; a gun's ammo left is a small number there; a battery cell sits beside you while a passive runs on one.
- **Pickups fly to the dock.** A crate, a battery or ammo flashes where you take it and flies into its tile, which flashes with "+1", "FULL" or "+AMMO". With reduce flashing: the icon only fades where you took it.
- **The rail is gone from the cabinet.** No small module panel is built any more on any path.

**The whole cabinet, what to look at (S9 to S11):**
- **Every path, from S9's reveal:** the frame, the marquee (stage, session, path, version plate), the CRT glass; hearts and the dash ring on you; the corner plate (bugs left, or on Survival a clock and the time left); the AI on its deck camera with a caption that types every line; the pixel dev-chat with bubbles, PATCH / HOTFIX slips and reply pills.
- **Arcade:** the two-card hand and the package in the deck; one press opens every stacked pack in rows; the reveals; the fuse moment.
- **Auto:** the XP bar on the screen's bottom edge; cartridges and tokens in the deck; level-ups as cards; the evolve moment; the HOTFIX slip.
- **Survival:** the dock above, the pips over your head, the pickups flying in.
- **With reduce flashing:** fades only, everywhere. **Before S9, and with no look, nothing changes.**

One-liners (defaults taken): "battery: n of 3" counts the batteries you took out of the session's scripted ones (S11 has 3): right, or should it say something else? Does a pickup flying to the dock help or distract? Should the battery tile show before a passive runs on one?

---

# Next playtest: M48.6e, the Auto dock (fifth of six UI steps)

What changed since M48.6d (play S9 on Auto past its `skin ui` moment, then S10 on Auto until a gun reaches rank 6 with its passive, and evolve it):
- **The XP bar is on the screen's bottom edge.** A gold "LV n" plate, a segmented green bar that fills as you pick up gems (each gem flies into it), the percent at its end ("UP!" in gold when a level-up waits), and over it what the next level brings: "NEXT LEVEL: PICK 1 OF 3", or in pink "EVOLVE NEXT: PISTOL + HASTE > MINIGUN".
- **The Auto dock.** In the deck, right of the AI's caption: one cartridge per gun (its icon, its name, six level lights; gold lights and MAX at rank 6; a small crown on a rare gun; a pink READY on the gun the next level will evolve), then one round-top token per passive (pink lights). A free slot is dashed with "GUN" or "PASSIVE" inside it. Right of them a short hint: the next evolve pair, or EVOLVED / HOTFIXED once made. The old small ITEMS panel is gone from the deck.
- **Level-ups are cards in the cabinet.** "LEVEL n", then one card per choice: a gun as a cartridge card (NEW, MAX, GIFT tags), a passive as a round-top token card (READY when it completes an evolve), EVOLVE as a burning forge card. Keys 1-4 or click; the card you point at rises and its full line is written under the row. Your pick flies into its slot and the slot flashes "LV 3 > 4".
- **The evolve moment.** Pick EVOLVE: your gun and its passive fly up out of the dock, stand over a forge, spiral into the fire, a flash and a shake, the evolved cartridge slams in under an "EVOLVED!" stamp with the recipe, then drops into the gun's slot.
- **The hotfix.** When the AI patches the evolved gun down, a small HOTFIX slip sits on its cartridge.
- **With reduce flashing:** fades only. **Before S9, and with no look, nothing changes.**

One-liners (defaults taken): EVOLVE is a 4th card next to the three: fine, or should it replace one? Is the evolve moment (4 s, paused) too long? Do the gems flying into the bar help or distract?

---

# Next playtest: M48.6d, the Arcade dock and packs (fourth of six UI steps)

What changed since M48.6c (play S9 on Arcade past its `skin ui` moment, then S10 on Arcade; let two or three packs stack before you open them, and fuse once):
- **The Arcade dock.** In the deck, right of the AI's caption: your hand as two card slots (the gun's art, its name, a gold rank chip, the key 1 / 2, an ACTIVE or HELD tab; a free slot says EMPTY; a rare gun wears a small crown) and, right of them, the package (the pack, a red `x3` badge when several wait, a small gauge of the kills toward the next one, "[F] OPEN ALL" when one waits, "n kills to next"). The old small HAND / PACK panel is gone from the deck.
- **The fuse link** sits between the two slots: dim when the two cards are a recipe, lit and sparking when they can fuse now.
- **One press opens every pack.** The packs fly up from the dock, shake and tear together. Each pack is one row of cards: the front row is yours to pick (keys 1 2 3, or click), the rows behind wait face-down, smaller and darker; past four packs a note says "+N more packs waiting". Your pick pops and flies into its hand slot, the slot flashes with "RANK 2 > 3" or "NEW · RANK 1", and the next row comes forward. The game stays paused until the last row is picked.
- **New card faces.** Common (plum), rare (gold, a crown), epic (holo, arched), fuse (prism stripes, a PERMANENT tag): a tier ribbon, the gun's splash art, the name on a plate, two or three short lines inside the paper box, rank pips, the key. The full line of the card you point at is written under the row.
- **Reveals.** Every card turns over at the same speed. A rare gets a gold burst, a ring and sparks; an epic a bigger burst of shards, a short flash and a small shake. No rays, no halo, no banner over a card.
- **The fuse moment.** When the hand can fuse, the fuse card is the row's 4th (key 4). Pick it: your two cards fly up, meet, a flash, the fused card slams in under a "FUSED!" stamp with what it keeps and loses written beside it, then it drops into your hand and the same pack comes back.
- **With reduce flashing:** fades only (no flash, shake, sparks or flips).
- **Before S9, and with no look, nothing changes** (the old panel, one pack a press). A NEW card on a full hand still asks which card goes out on the old screen, and so does the card the AI gives you.

One-liners (defaults taken): is it right that every pack opens on one press, with no way to stop after one? The cards of a row behind are only drawn when the row before is picked (so a pick can change what the next pack offers, as today): fine? The cards say a short form ("point blank x2 within 2 T") and the full line is under the row: readable enough? The "which card goes out" step keeps the old look for now: redo it in this style next?

---

# Next playtest: M48.6c, the chat (third of six UI steps)

What changed since M48.6b (play S9 past its `skin ui` moment, then S10 on each path; die once, and answer the question from the chat):
- **The chat is a pixel dev-chat now.** The cream paper log and the reply box are gone. The column beside the cabinet is one dark chat: at the top the AI's body, its name, "your developer (AI)", a blinking "live · patching" and the version; under it two lines of build log (the last `$` commands).
- **Messages are bubbles.** The AI's lines sit left under its name and mood, your replies sit right in violet, sessions and chapters are thin dividers. A patch is a PATCH card with ADD / CHANGE / FIX tags; a live fix is a taped yellow HOTFIX slip. While the AI thinks you see three dots.
- **Answer from the chat.** A question shows its choices as pills (`[1] ...`, the first one lit); when a choice has a description it is also written in full in the chat. Click a pill or the choice, or press its number. At a play gate the pill says `play` and the input shows a ghost `play`: type it, press Enter, or click.
- **The mouse wheel scrolls back** through the chat; a new line brings you back to the end.
- **No "terminal (legacy)" tab** in the cabinet. Before S9, and with no look, the chat is the old one, tab included.

One-liners (defaults taken): is the text a good size at your window? The chat starts empty at the S9 reveal (earlier lines stay in the old chat): fine? The pills only appear when there is something to answer: fine, or always there? Is the AI's name over the first bubble of a run enough, or over every bubble?

---

# Next playtest: M48.6b, the view's HUD and the host (second of six UI steps)

What changed since M48.6a (play S9 past its `skin ui` moment, then S10 on each path):
- **Your HP and dash are on you.** A row of hearts floats over your head and a thin ring runs around you: mint when the dash is ready, filling in orange while it cools down. At 2 hearts or fewer the full hearts beat (not with reduce flashing). On Survival the hearts sit under your feet, because the rounds are over your head.
- **A corner plate at the screen's top left** shows a skull and the bugs left in the session, counting down; the number hops when it changes and turns mint at 0. On Survival it shows a clock and the time left before the session is called.
- **The AI talks in the deck.** Next to its camera there is a name plate with its mood and a caption that types every line, also while a pack or a level-up is open and between sessions. The camera gets a gold ring while it talks. The speech bubble over the game is gone in the cabinet.
- **KILLS, HP and DASH left the deck.** Your path's panel (hand and pack, items, ammo) still sits there, small, right of the caption, until its own step (M48.6d to f).
- **The cabinet fills the window now.** On a 1920x1080 screen it is no longer a 1600x900 island: it scales to 1.2 (pixels are 3.6 screen px there, so some are 3 and some 4 wide).
- **Before S9, and with no look, nothing changes.**

One-liners (defaults taken): on Survival the plate shows the time left before the AI stops the session (the bugs are not counted there): right, or bugs like the other paths? Are the hearts and the ring the right size around you? Should the hearts hide at full HP? Is the caption's text a good size, and is a long line scrolling inside it fine (the chat keeps it whole)?

---

# Next playtest: M48.6a, the cabinet frame (first of six UI steps)

What changed since M51 (play S9 through its `skin ui` moment, then S10 on any path):
- **From S9's UI reveal on, the game sits in an arcade cabinet** instead of on the version rail: a frame with gold side trims, a marquee over the screen, the screen's bezel with a little CRT glass (scanlines, a glare, dark corners), and a deck under it. The dev-chat stands in a column on the right.
- **The marquee** names where you are: "STAGE 2 · S10 · LEVEL ONE" on the left (plus the part and "DOOR OPEN" in a level), your path in the centre (ARCADE / AUTO / SURVIVAL), the version on a gold plate on the right. The old version track is gone.
- **Everything else is the old rail, moved in:** KILLS, HP, DASH and your path's panel sit small in the deck, the AI's body is on a little camera at the deck's left, the chat and the reply box are the same paper ones, narrower. They look cramped on purpose: each is rebuilt in the next five steps (M48.6b to f).
- **Before S9, and with no look, nothing changes.**
- The cabinet keeps whole pixels: on a 1920x1080 screen it stays 1600x900 in the middle, with a checker margin around it.

One-liners (defaults taken): is the margin at 1080p fine, or should the cabinet fill the screen with slightly uneven pixels? Do the scanlines over the game bother you? Is the marquee's text the right size?

---

# Next playtest: M47.7b, the handover slide

What changed since M47.7a (the start of S1 only; everything else is the same):
- **Press a direction in S0** (the square cannot move yet; it leans). The game remembers the last direction you tried.
- **When the keys land in S1, the square shoots off that way**, three times too fast, and ignores your keys until it hits a wall. It leans that way while the AI types "ok. the keys are in. try now."
- **The AI then says "...too fast. fixing."** and the speed and the keys are normal.
- If you press nothing in S0, nothing slides: S1 starts as before.
- After a death, a restart, or a launch straight into S1 there is no slide.

One-liners (defaults taken): a left or right slide crosses half the room (about 1.7 s): too long a ride, or the joke? Is 3x the right "too fast"? Is the line right (mine, yours to edit)?

---

# Next playtest: M47.7a, Stage 1 chains on its own

What changed since M51 (Stage 1 only, S0 to S3; play is the same):
- **No more `play` between S0, S1, S2 and S3.** The AI says its lines in the chat, and about 1 s after the last one the session starts. There is no ghost `play`, no "(type play)" hint and no play button there.
- **S0 hands over by itself:** "hang on. wiring the keys." and then the square can move in S1 (the too-fast slide comes in the next build, M47.7b).
- **Real choices still wait for you:** the body pick at the end of S2, the dash picks at the end of S3, and "again / move on" after a death.
- **`play` is still asked** from S4 on, when you launch or Continue into S1-S3 (once; you may not be at the keyboard), and after "move on" from a death.
- Enter skips the AI's typing; Esc still opens the pause menu.

One-liners (defaults taken): is 1 s after the last line the right breath? Are the new lines right (mine, yours to edit)? Should S4 and later chain too?

---

# Next playtest: M51, S11 "Depth" (the new last session; no event yet)

What is new since M50.3c (play S10 to its end):
- **S10 now offers Next.** S11 "Depth" (v0.8.4) plays your layout's three parts again.
- **The three new enemies are regulars:** shielders, snipers and swarms now come mixed in with the others, about one spawn in seven each, from the start. No new lines for them.
- **The orbit** arrives 15 s into part 1 on every path: two little shields that spin around you. On Arcade it fills the passive slot; on Auto it leads your next level-up (the AI mentions it once you take it); on Survival it is a crate, and it runs on a 20 s battery (three batteries are dropped near you during the level; the AMMO panel shows the seconds left).
- **The well** joins Auto's level-ups 30 s into part 1.
- **Part 3 is a breather:** fewer spawns, and about 8 s in, for 10 s, the enemies are scared of you and walk away (shooters still shoot).
- **Snipers get a line:** the first one in S11 makes the AI shout "Red line! Move!".
- **The debrief asks a new question:** "How should the screen show things?" Clean / Arcade / On you. The cards are text only for now; nothing changes until a later session shows your pick.
- Not in this build: the event planned for part 2 ("depth"). Its slot is silent, so part 2 plays like part 1 in your layout's next arena.

One-liners (defaults taken): could you see the orbit, and did the Survival battery make sense? Does part 3 feel like a break, or like the enemies ran off? About 3 minutes: right? Which HUD did you pick, from text alone?

---

# Next playtest: M51b, the version odometer title

What changed since M50.6b (the title screen only, from S7 on; play is the same):
- **The title is your version.** A big odometer shows it (v + three wheels). When the title opens, the wheels rewind to v0.0.0 and tick through every version you shipped, naming what each session added ("Movement", "Enemies", ... "A new look: Pixel"), then land on your version with a thunk and sparks. The mascot drops onto the odometer.
- **The menu is a row of five cards.** Moving the focus (arrows, pad or mouse) rolls the wheels to where the card leads: Continue spins the last wheel as "?", New game rolls all the way back to v0.0.0 in red, Replay rolls to the build that session started on, Options shows a gear and Quit a lock. A line under the odometer explains each, and the mascot walks to the wheel that changes and says one line.
- Everything else works as before: New game still asks "Start over? Your progress goes; your settings stay.", Replay (session, path, seed) appears once S8 is done, Esc goes back.
- With "reduce flashing" on there is no roll, no spin and no sparks: the wheels just change.

One-liners (defaults taken): is the boot roll (about 4 s) too long to sit through every launch? Should a key skip it? Should the name "Patch Notes" appear anywhere on the title? The module names are each session's first patch note: right words?

---

# Next playtest: M50.7, polish on packs, fuses and Auto cards

What changed since M50.6b (play S8 and S9 on Arcade and on Auto):
- **Opening a pack has beats.** The pack drops, tears open, then the cards are dealt; your pick slides into your hand. With "reduce flashing" each beat is short and only fades. New sounds for the tear, the deal, the slot and a fuse.
- **A fuse shows its two cards first**, then the fused gun.
- **The give and replace steps show your real hand cards.** The one you point at has the gold ring; the one that makes a recipe has a green edge; a locked card is dim with a lock.
- **Hovering a card picks it out** (no more tooltip).
- **Your hand reacts.** A card that ranks up flashes "RANK 5!"; a new pack in the stack pulses once. On the rail, the PACK module counts packs you carried over, says "pick 1 of 2" when a pack holds two cards, and PRISM READY says "[F] open a pack to fuse".
- **Auto cards say more truth.** Breakpoints count the path's enemy HP; Haste shows the shots a second you really get; odd ranks tease the next trick ("next: ..."); a card the AI gave you says GIFT.
- **The live nerf is a hotfix** in the chat (`$ hotfix minigun`), with its patch note.
- **F2 has ITEMS and EVOLUTIONS rows**: try the Supernova and the Thunderclap in S9 Auto.
- The AI says "Good pick" less often, and its bubble hides while a pick panel is open.

Please judge: **Auto S8 difficulty** (not retuned on purpose; is it too hard, too easy, fine?). One-liners (defaults taken): are the pack beats too long when you open three in a row? Is "Good pick" now rare enough? Do the block-capital names on Auto's Pixel cards read? Does moving the mouse over a pack card light only that card (no capture could show it)? When space is short the hotfix slip keeps only the first part of the note ("Minigun 30 -> 15 shots/s"): fine, or wrap to two lines?

---

# Next playtest: M50.3c, S10 "Level one" (the new last session)

What is new since M50.6b (play S9 to its end):
- **S9 now ends with a question:** "What shape should levels be?" Rooms (clear one, the door opens), Gauntlet (three arenas back to back) or Shifting (one arena that rebuilds itself).
- **S10 "Level one" (v0.8.3)** plays your answer in three parts. Each part ends when its share of enemies is dead; the HUD and the rail say "part 1/3".
- **The launcher** joins every path at the start: an Arcade card, the first choice of Auto's next level-up, a crate in Survival. On Arcade the AI writes a second recipe: Shotgun + Launcher = Cluster.
- **Three new enemies, one per part, then mixed:** the shielder (shots on its front stop; go around it, or use blasts and beams), the sniper (a red line, then one fast shot), the swarm (five tiny ones at once).
- **Hot edges** in part 3: the outer two tiles hurt.

One-liners (defaults taken): which layout did you pick, and was it fun? About 3-4 minutes: right? Could you tell the shielder, sniper and swarm apart (they wear their old bodies plus an arc or a line)? Too hard compared with S9? Cluster or Prism: did you feel a choice?

---

# Next playtest: M51a, creature mascots

What changed since M50.6b (looks only; play is the same):
- **The AI's three bodies are little creatures now**, from the mockup you approved: the cursor is a pointed white hood on orange feet, the window has blue ears, a cap with its three buttons, stub arms and feet, the blob is round and green with a leaf sprout and feet.
- **One set of faces for all three**, with cheeks: happy, proud, thinking, worried and surprised from the mockup, plus idle, guilty and panic in the same style. They blink, talk, and move over planted feet (happy hops, worried shivers, surprised jumps). With "reduce flashing" on they do not shiver or shake.
- **Both looks.** Without a look they are smooth; in the Pixel look they are the mockup's pixel grids.

One-liners (defaults taken): are they cute enough, and which one would you pick now? Keep the names Cursor, Window and Blob, or use the mockup's Pip, Tab and Mochi? Do the idle, guilty and panic faces read? In Pixel the corner creature is a bit smaller than before: fine?

---

# Next playtest: M50.6b, pixel projectiles

What changed since M50.6a (the Pixel look only; play is the same):
- **Every shot is redrawn from your projectile sheet.** The pistol fires a pointed bolt, the shotgun shards, the laser a lance, the launcher a finned shell with a flame, Prism a three-colour beam, the Minigun a thin warm tracer, Cluster a shell with gold bomblets. Tails trail behind whatever the heading.
- **Enemy orbs pulse.**
- **A muzzle flash and a cyan hit spark**, drawn as sprites. With "reduce flashing" on there is no muzzle flash and the spark is dimmer.

One-liners (defaults taken): do the shots read at game size, and does any look bigger or smaller than what it hits? Prism's beam is thinner than on the sheet, so five of them read: fine? Is the flash too much on the Minigun?

---

# Next playtest: M50.6a, readable ribbons (small fixes on M50.6)

What changed since M50.6 (Arcade only):
- **Card ribbons read right on Pixel.** "COMMON", "RARE" and "EPIC" are drawn letter by letter now ("DOMMON" and "EPID" are gone). The rail's small labels ("PACK", "CURSOR") no longer close their C on a 1280 px window.
- **The try-out's pack opens by itself again.** In S7's Arcade taste a pack opens when you earn it, as before M50.6. From S8 on packs wait for F; the AI teaches the key at your first S8 pack.

One-liners (defaults taken): any letter still misread on a card or the rail? Should the try-out teach F too?

---

# Next playtest: M50.6, stacked packs and weapon rarity (Arcade)

What is new since M50.5a (Arcade path only; play S7 to S9 as usual):
- **Packs wait for you.** Six kills still deal a pack, but it no longer opens by itself: it joins a stack in the HUD ("3 packs", or "PACK x3" on the rail). Press **F** (pad: X) when you want to open the top one; the game pauses and you pick 1 of 3 as before. Open the next with another press. The AI tells you the key at your first pack and reminds you once when three are waiting. Packs you did not open are still there in the next session.
- **Every card is +1 rank.** No more "RARE +2".
- **Rarity is the gun's:** Pistol, Shotgun and Launcher are common; the Laser is rare (gold frame, shows up less often); a fused gun is **epic** (violet frame). The ribbon on each card says which.
- **Your own guns come up more often** in the second and third card.
- **Epic cards (S9, after the AI adds fusion):** now and then a pack holds a ready-made fused gun (Prism), at rank 4. If you hold one of its parents it takes that card's slot (and keeps its rank if it was higher); if your hand is full and you hold neither, you choose which card it replaces.

One-liners (defaults taken): F as the key: fine? Did you ever forget a pack was waiting? Did stacking and opening three in a row feel good or like a chore? Epic at rank 4 and about one pack in ten: right? Should the first pack open by itself to teach it? "COMMON" ribbon on plain cards: keep?

---

# Next playtest: M50.5a, card art and small-font letters (polish on M50.5)

What is new since M50.5 (no extra steps; play as usual):
- Arcade's pack cards now show the gun, as in the approved card mockup, not the bullet: Pistol, Shotgun, Laser, Launcher, and the fused Prism and Cluster (FUSE shows the new gun with both parents small below). The hand under a pack, the 1-card toast and the rail's HAND cards show the gun too. Both looks (flat before S9's "skin ui", pixel after).
- The small pixel text no longer turns "fi" into an "A": "first", "fire rate", "five", "fifty" read right in the chat, on the cards and on the rail.

One-liners (defaults taken): F, B and Z still look a little soft at the smallest sizes (10-12 px): still misread anywhere? Cluster's picture (a launcher with a bomb ring ahead; the mockup had none): reads as Cluster?

---

# Next playtest: M47.6d2, S8 and S9 endings (Stage 1 rework, part 6)

What is new since M47.6d1 (no extra steps; play as usual):
- S8 and S9 have no clock any more: each ends when its wave is dead (Arcade 100 then 120 enemies, Auto 180 then 220, Survival 55 then 70). No timer is shown; the AI calls the last ones ("That's all of them. Clean up.", "Last one."). The intro says "One wave." instead of "Two minutes" / "Ninety seconds".
- S8 starts where you stood at the end of S7 (no reload); S9 always starts at the room's start (its first drawing is placed there).

One-liners (defaults taken): S8 / S9 about 105-155 s by bot (bot numbers): too long on Auto? Survival's waves (55 / 70): enough?

---

# Next playtest: M47.6d1, path titles, a quicker S7 and the revolver (Stage 1 rework, part 5)

What is new since M47.6c2 (no extra steps; play as usual):
- S7 is quicker (about 117 s, was 152 s) and each taste opens with its name in big letters: ARCADE, SURVIVAL, AUTO. The Arsenal path is called "Arcade" on the fork card too (your old answer still counts).
- Survival has fewer enemies (about two thirds) and you start with a revolver instead of the pistol: strong, slower, six shots, then it reloads by itself. The rounds left show above your square (a small arc while it reloads); a gun you pick up shows its ammo there.

One-liners (defaults taken): the revolver: strong enough, too slow? Fewer enemies on Survival: enough? The title cards: too big, too short?

---

# Next playtest: M47.6c2, no reload between sessions (Stage 1 rework, part 4)

What is new since M47.6c1 (no extra steps; play as usual):
- From S0 to S6 the next session starts where you stood: same room, same view, no glitch. What was left on the field pops out while the AI talks, and your HP refills.
- A death, "again", Restart, a resume or S7's chapter still reload at the room's start, with the glitch.

One-liners (defaults taken): the pop of the leftovers: visible enough? Standing against a wall at the end moves you to the nearest free tile: noticeable?

---

# Next playtest: M47.6c1, Stage 1's endings (Stage 1 rework, part 3)

What is new since M47.6b (no extra steps; play as usual):
- No goal text anywhere: a session ends when its set of enemies is dead, or a few seconds after the AI's script is done, or when you die. The AI calls it in its bubble.
- S0 and S1 end about 5 s after the AI's last line. S3 is three enemies. S4's walls grow in from the middle after "Walls. Watch this.", and the dash line comes after them.
- S5 brings the enemy you picked much more often (the rest of the crowd as before) and ends 4.5 s after the gravity ("Okay. That's the test."), or when all are dead. S6 ends when its 28 are dead.
- When the last ones are left the AI says so ("That's all of them. Clean up.", "Two left. Finish it.", "Last one.") and the last three come to you.

One-liners (defaults taken): S5's new enemy share (40 % plus 8): more or less? The walls' 2.5 s: too slow or fine? The last three coming to you: helpful or too easy?

---

# Next playtest: M47.6b, the dev desktop and the chat upgrade (Stage 1 rework, part 2)

What is new since M47.6a (no extra steps; play as usual):
- The game now sits on a dev "desktop": the game window (title "Patch Notes - vX (debug)", a status bar) on the left, the AI's raw terminal window on the right, a taskbar at the bottom.
- At the end of S2 the AI says the window is ugly, asks which body is it (the body pick moved here from S3), then builds itself a chat app: a short build, a crossfade, and the terminal becomes "dev-chat - <body name>" with its avatar, bubbles, a build.log strip and a "Talk to <name>..." input. The old terminal stays collapsed under "terminal (legacy)".
- In the chat, `play` and every choice are quick-reply pills above the input (click, or keys 1-3 as before). A fork also posts each option as a card with its full description.
- At 1920x1080 the game shows at 1512x851 with the chat 360 px wide.

One-liners (defaults taken): legacy terminal rows not copied into the chat: ok? Game smaller at 1080p (k 1.18) for a 360 px chat: ok? The upgrade lines' wording ok? Option cards plus short pills: readable?

---

# Next playtest: M47.6a, the play gate and the voice (Stage 1 rework, part 1)

What is new since the last build you played (no extra steps; play as usual):
- Every session now waits for you in the chat on the right: the AI types a line or two, then the `you>` input is focused with a dim "play". Type `play` and Enter (or, once the lines are typed, just Enter or `p`). Esc still opens the pause menu.
- While you are at the chat your movement keys never type: in S0 the square leans and stretches toward the key it cannot follow yet, and the "play" ghost pulses.
- Keycaps at the bottom left (ZQSD on AZERTY) light up as you press them: in S0, and for the first 6 s of S1.
- The AI talks again during play (its bubble is back, each line also shown dim in the chat). S0, S1 and S3 lines were rewritten.
- A death no longer counts down: "[1] again" / "[2] move on" waits for you (`1` is again at once; Enter counts once the lines are typed).
- Anything else you type gets a short canned reply (counted, never logged).

One-liners (defaults taken): canned reply wording ok? Enter / `p` arm 0.4 s after the lines: too slow or fine?

---

# Patch Notes: G14a (M47.2 build, ~15 min): the three paths

One page. The G13 sheet is kept below for reference.

## G14a feedback (M47.2, from your notes of 2026-11-25)
- The level bar (Auto) and the ammo line (Survival) moved to the top right, next to HP, so the AI no longer hides them. The AI sits a little lower (12 px) and its hops never reach the HP line.
- Arsenal: your guns are a hand of cards at the bottom left (key, picture, rank pips); the one in your hand is raised and lit; the card meter sits next to them.
- Survival's S8 lasts 1:30 (Arsenal and Auto 2:00).

## Before
- In `%APPDATA%\Godot\app_userdata\Patch Notes\`, back up, then move aside `save\save.json` and `playtest\runs.jsonl` (e.g. rename them `*.before-g14a.*`).
- Or keep playing your own save: it goes straight to S7, with the Stage 2 card first. It stays at v0.8.0 after S7 (the old stub already gave you that number), then S8 makes it v0.8.1.
- A new game reaches S7 in about 6 minutes (Stage 1 as before).
- Run `PatchNotes.exe`. F-keys work in this build. The observer stays silent.

## What to play
1. **S7 "Three games"** once (2.5 min, you can't lose). The AI swaps the whole game twice: cards (Arsenal), guns on the floor (Survival), then auto-fire (Auto). At the end it asks which one to build.
2. **S8 "Day one"** on the path you picked (it ends when you clear its enemies; 1:30 on Survival; you can lose; Retry or Move on).
3. Back on the title screen, the **Replay** row (new): pick S8 and another path, then Replay. Do it for both other paths. A replay never touches your save: it plays a copy, and the title restores it.

## Controls added
| | Keyboard and mouse | Pad |
|---|---|---|
| Arsenal: switch card | Q / E, mouse wheel, 1-3 | Bumpers |
| Arsenal: open the top stacked pack (M50.6) | F | X |
| Survival: take a gun, ammo or a heal | Walk over it (your old gun drops at your feet) | Walk over it |

## Files to send back
- `playtest\runs.jsonl` (the `fp` lines are your play fingerprints, next to the bots').
- `lines_stage2.md` (next to this sheet) if you edit any line.

## Questions (build-changing first, one line each)
1. Arsenal's cards and Auto's level-ups, next to "no 3-way choices for patches": fine?
2. Back to the pistol every session: fun or a loss?
3. 13 forks in the plan: drop `fork_hud`?
4. Do they feel like three games? Score each pair 1-5: Arsenal-Auto, Arsenal-Survival, Auto-Survival.
5. Which would you keep, and why?
6. The look comes after S8 (next build) instead of at the end of Stage 1: right moment?
7. The lines file (`lines_stage2.md`): any tone edits?
8. G13's 7a-7j (the sheet below), one line each.

## Open one-liners
- M50.4f (Auto, looks only): the level-up cards now follow the approved mockup: big guns in the card window, MAX cards in gold, tall pips for new mechanics, the mechanic named on the effect line, READY on the passive whose EVOLVE is offered, "focused" under the selected card, and the rail's slot that would change lifts (flat look: a slot bar under the cards). Does anything still read differently from the mockup?
- M50.4c2 (Auto, F2 for now): two more evolutions. Nova 6 + Might becomes the Supernova (a bigger blast every 2 s with a 6-tile ring). Shotgun 6 + Area becomes the Thunderclap (each volley claps a blast ahead). Neither shows up in S9 on its own yet: try them from F2. Do their EVOLVE cards and pictures read right?
- M50.4c1 (Auto, S9): at 84 s the AI adds EVOLVE. Pistol 6 + Haste turns into the Minigun (a sweeping stream), at 30 shots/s for 8 s, then the AI patches it to 15/s live ("Too strong. Patched it down live.") and the debrief changelog lists the change. Questions, one line each: (Q3) should EVOLVE be free like FUSE, instead of spending the level-up? (Q4) too easy with the passive at any level, or should it need the passive maxed? (Q5) did the nerf read as a joke, or did it feel like losing something? (Q6) too much in S9 (paint + evolve): move evolve to S10? (Q13) do the EVOLVE card and the level-up cards look right?
- M50.4b (Auto): level-ups now show dressed cards and two passive slots (Haste, Area; Might in S9). Do the cards read at a glance, and does S8 offer the second passive soon enough after the 42 s line?
- Arsenal's first card in S8 comes at 25 kills (the plan said 15): ok?
- Auto's nova shakes the screen every 3 s: ok? (F2 WEAPONS gives it, and since M50.7 F2 EVOLUTIONS gives the Supernova; nothing offers it before S9.)
- Path line budget (250 own lines per path): nova and well counted as shared code (Auto 182) or as Auto's own (315, over)? Survival is at 250 exactly (paths/survival/) on the first reading, or about 485 if its shared Loadout / Pickup / bot / pickup-field lines count as its own.
- S7's timings moved from the plan: the swaps cue at 13 / 56 / 99 / 143 s (planned 2 / 48 / 96 / 143), because the three intro lines take 12 s and no swap may start while the AI is still talking. Each line inside a taste moved 1-12 s with it; the tastes are 43 / 43 / 44 s instead of ~48 / 46 / 47. Ok?
- The "AI cooking" beat now plays on S7's stage card, before its title ("Building v0.8.0", four progress lines, the bar fills). Is that what you meant by "the AI cooking on the chat screen", or did you mean S6's debrief tail?

If G14a goes unanswered, M48 goes ahead on the plan's defaults. M47.1 only happens if you score a pair 2 or less.

---

# Patch Notes: playtest sheet (G13.2, Stage 1 with your G13 feedback)

One page. The player reads **Before** and **Controls** only. The observer keeps the rest until the end.

## G13b changes (M43.2, from your S3-S7 notes of 2026-11-24)
- **S3:** 10 kills (was 15).
- **S4:** unchanged.
- **S5:** 20 kills (was 90 s; 25 in M43.2; 2.5 min at most, "Time's up" after that). The gravity mix-up comes at ~20 s, right after the AI's version line, and each direction lasts 2.5 s longer (~17.5 s in all, the counter and the spawns paused). The session cannot end in the middle of it: reach 20 during the mix-up and the counter waits at 20/20 until gravity is fixed.
- **S6:** 40 kills (was 60). Explosive shots at ~11 s, big enemies at ~14 kills, then at ~27 kills the AI says your controls flip and that it will slow time down: the flip and slow-mo land together (10 s), and arrows around you show where each key goes now for the first few seconds (with reduce flashing on they stay still and only fade).
- **S7:** no longer playable. After S6 the Stage 2 card shows the AI cooking the next version (a few progress lines, a bar that never quite fills), then "To be continued"; a key goes back to the title. The real three-game tryout comes in a later build.
- **Your save** goes straight to that screen: nothing replays. It already reads v0.8.0 from the old S7 stub; the real S7 keeps that number. A new chain now ends Stage 1 at v0.7.0 and shows "Building v0.8.0".
- The cooking lines ("Trying three kinds of shooter...", "Compiling... mostly.", "One of them is on fire.", "Not ready yet. Soon.") are my draft: tone edits welcome.

## Before
- In `%APPDATA%\Godot\app_userdata\Patch Notes\`, back up, then move aside `save\save.json` (e.g. rename it to `save.before-g13.json`) and `playtest\runs.jsonl`. Without this the first-launch question is skipped and the logs mix.
- A New game is needed: the dash pick and where it goes are asked at S3's end. An old save stays on the classic dash, going where you move, for good.
- Run `PatchNotes.exe`. The screen reads "New campaign". Answer the flashing question the way you like.
- Play Stage 1 **in one sitting** until "To be continued" (about 6 min). After a death, Retry or Move on as you like.
- No F-keys (F1–F9 work in this build). The observer is silent: no help, no explaining, no reacting.
- **No spoilers** beforehand: not the mascot pick, not the gravity "mistake", not that the early sessions are broken on purpose.

## Controls
| | Keyboard and mouse | Pad |
|---|---|---|
| Move | WASD (ZQSD on AZERTY), arrows | Left stick |
| Aim and shoot | Mouse, left click | Right stick, right trigger |
| Dash / hook / teleport (the one you pick, once the game has it) | Shift or right click | Left trigger |
| Jump (only when the game lets you) | Space | A |
| Hold the AI's speech bubble | Hold Tab | – |
| Debrief: next line | Space, Enter or click | Lines move on by themselves |
| Pick a card | Click, or 1 / 2 / 3 | A on the card |
| Next / Retry | 1 or Enter | A on the button |
| Move on | 2 | A on the button |
| Pause | Esc | Start |

## What should happen (observer only)
- **S0:** nothing works, 5 s.
- **S1:** movement, 5 s.
- **S2:** things appear, no damage until ~11 s, then the overrun. A death is expected (Next, not Retry).
- **S3:** shots pass through until ~9.5 s, 10 kills, then the mascot pick, then the dash pick (classic / grappling hook / teleport), then where it goes (where you aim / where you move).
- **S4:** the AI's body, walls and the dash you picked (its line says how and where it goes), 30 s; bouncy walls ~13.5–23.5 s; then the enemy pick.
- **S5:** the picked enemy arrives at ~6 s; the version stamp appears at ~15 s (the AI says so); 20 kills (2.5 min at most). At 20 s the "speed" warning becomes gravity left / up / down (6.5 / 5.5 / 5.5 s, clock and spawns paused; the session cannot end during it), then +1 HP as an apology. A bomber you shoot blinks and explodes too (bigger blast); the AI says so the first time.
- **S6:** explosive shots at ~11 s, big enemies at 14 kills, inverted controls and slow-mo together at 27 kills (one warning for both, arrows around the player for ~3.5 s); a bomber you shoot blinks and explodes too (bigger blast); 40 kills (or 4 min), then Next session: the Stage 2 card with the AI cooking, "To be continued" and the title screen.

## Observer: write down during the session
- Per session: attempts, deaths, Retry or Move on, wall-clock time including the debrief.
- Laughs, sighs, "is it broken?", wanting to quit.
- Whether they read the AI's lines or skip them, and whether the bubble hides anything.
- Each rule-change warning: did they notice the marker before it landed, and was it fair? (Q4)
- Gravity: confusion or laughter, "a bug?" (Q3)
- Time on each pick, and which one.
- Did the dash pick feel like the AI asking, or like a menu?
- S0–S2: does the wordless start read as a story, or as broken? (Q5)
- The version stamp appearing in S5: noticed?
- Real bugs (not the AI's doing), with the time.

## After: ask in this order (short free answers, no rating grids)
1. Fun and quick? Too long, too short? Something new every session? (Q1)
2. The AI: charming or annoying? Too chatty or too quiet? Which body did you pick, and why? (Q2)
3. The gravity moment: a funny accident, or a bug? (Q3)
4. The rule changes: did they feel like the AI running the game? Did the warning make them fair? (Q4)
5. Nothing → words → a face: did it feel like a small story? (Q5)
6. Do you want to know what Stage 2 brings? (Q6)
7. **Owner only: new since G13.**
   - **a.** The dash pick comes at the end of S3, after the face, and the AI then says how to use it at S4's start. Right moment, or should it be asked live in S4, when the AI adds it?
   - **b.** Which dash did you take, and does it feel good? (You now choose: where you aim or where you move. Which did you take? Would you switch?)
   - **b2.** (Hook only) Did the hook miss too often?
   - **b3.** (Teleport with "where you aim") It goes a fixed 4 tiles along your aim, not to the cursor. Did you expect a blink to the cursor?
   - **c.** A shot bomber blinks for a moment, then blows up. It hurts you if you're within about 2 tiles, and its victims count as your kills. Too strong, too weak? Is the blink long enough to get away?
   - **d.** Your G13 questions still open, updated to this build: answer any you care about.
     - Explosive shots for all of S6, or ~20 s?
     - The gravity gag counts as seen when it starts (dying mid-event never shows its end). Keep, or when it finishes?
     - S5 difficulty: fair for you?
     - My own lines and titles (S5 "The wrong slider", S6 "Playground", the version line, S4's hit_none line): edit any.
     - Length (M43.2): about 4 min of action (bot chain 242 s, was 290 s), about 6 min in all, then the cooking screen. Right, or should S6 grow?
     - Move on after the first death? The mascot top-right? The names Cursor / Window / Blob?
     - The S0 glyphs as ASCII? The version stamp without "build N"?
     - Fun without the AI (`PatchNotes.exe -- --autostart --mute-ai`)?
     - S6 now: 40 kills, big enemies at 14 kills, then at 27 kills the flip and slow-mo together (one warning, arrows around you for ~3.5 s). Keep, or move any of them?
     - S6 now ends on the cooking screen (Stage 2's card, the AI building v0.8.0, then "To be continued"). Enough, or too long / too short?

## Files to send back (before Part B)
From `%APPDATA%\Godot\app_userdata\Patch Notes\`:
- `playtest\runs.jsonl`: one `"type":"campaign"` line per session attempt (outcome, attempt, Retry / Move on, play and wall time, reactions, rule changes, events, the picks, the flashing setting);
- `save\save.json`.

They contain no personal data. **Send them before Part B**: a replayed session writes to `runs.jsonl` too.

For the analyst: keep `"build":"M42.2"`, `"type":"campaign"` and the first process's `session_id`. First-try deaths = `attempt==1 && outcome=="died"` per session. `real_duration` is the attempt's wall time from the session's start to the end of play (pauses and the intro included, **the debrief not included**: the record is taken when play ends). Each line's `timestamp` is written when the debrief's button is pressed, so the total time with debriefs = last `timestamp` − first `timestamp` + the first line's `real_duration`. `forks` lists every pick of an attempt (3 at S3: face, dash, direction); `dash` is the style and `dash_aim` is `aim` or `move`.

## Part B (optional, owner)
A second New game with a different mascot and enemy (back up the first `save.json` first), or replay one session in memory:
`PatchNotes.exe -- --autostart --session=s1_05_wrong` (or `--session=s1_06_playground`).
To try another dash: `PatchNotes.exe -- --autostart --session=s1_04_level --dash=grapple --dash-aim=aim` (or `teleport`, `classic`; `--dash-aim=move`; also works with S5 and S6). Without `--dash-aim=` the dash goes where you move.
- On a pad with "where you aim", move the right stick once before dashing: until then the dash (like the gun) aims at the mouse cursor's spot.
- Use `--autostart` in every Part B command: it starts the session at once and never touches the save. Without it, pressing Continue or New game makes the real save live and the replay moves it.
- The jumped session answers the enemy pick with its first option, and the version stamp reads "v0.0.1" ("v0.0.2" in S5/S6 jumps with `--dash=`; `--dash-aim=` adds one more patch). That is expected. Without `--autostart`, `--dash=` and `--dash-aim=` would ship into the real save.
