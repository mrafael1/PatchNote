# AGENTS.md: Patch Notes

Godot 4.7.x, GDScript, Windows (PowerShell + Git Bash). Tests use GUT (`addons/gut`, tests in `tests/gut/`).
`godot` is on PATH; `godot --version` must start with `4.7`.

For code conventions (names, APIs, patterns, commands), follow the existing code over this file or any doc, and list each mismatch you found in your final report. For what to build, PLAN.md wins (section 7).

## 1. Commands

| Purpose | Command |
|---|---|
| Import (fresh checkout, worktree, or any new `.gd`) | `godot --headless --path . --import` |
| Full check (definition of done) | `powershell -ExecutionPolicy Bypass -File tools\check.ps1`, which must print `CHECK PASSED` (import, two inert boots, all GUT, the card hash) |
| One GUT file | `godot --headless --path . --fixed-fps 60 -s addons/gut/gut_cmdln.gd -gtest=res://tests/gut/<file>.gd -gexit` |
| All GUT | `godot --headless --path . --fixed-fps 60 -s addons/gut/gut_cmdln.gd -gdir=res://tests/gut -ginclude_subdirs -gexit` |
| Card run hash | `godot --headless --path . --fixed-fps 60 -s tools/card_hash.gd -- --compare=.check/ref_<m>/card_a.jsonl 1 2 3` (`--out=` records) |
| Visual check (real window, no `--headless`) | `godot --path . -s tools/card_shots.gd -- <out dir>`; also `card_module_shots.gd`, `card_stage_shots.gd`, `card_gun_strip.gd` (usage in each file's header) |
| Preview exe (not for the owner) | `godot --headless --path . --export-release "Windows Desktop" builds/<name>/PatchNotes.exe` |
| Ship a playtest build | `powershell -ExecutionPolicy Bypass -File tools\export.ps1` (always overwrites `builds\windows\`, see 5) |
| Friends build (M87) | `powershell -ExecutionPolicy Bypass -File tools\export_friends.ps1` (its own `builds\friends\`, never `builds\windows\`; boots it on an inert save) |

The old game (campaign, bots, `run_hash.gd`, `bot_runs.gd`, the lines file) was deleted in M100; it is in git history at the tag `pre-cleanup`.

### Gotchas
- Always pass `--fixed-fps 60` to tests and hashes. Without it, results do not replay.
- Headless Godot can exit 0 on a broken script, so the log scan is the real gate. Any `SCRIPT ERROR`, `Parse Error`, `ERROR:`, `Could not find type` or `Failed to load script` line is a failure. check.ps1 scans for these; scan yourself when you run godot by hand.
- Script arguments go after `--` (for example `-- --inert-save`). Before `--`, Godot swallows them.
- Tool runs (`-s`: captures, hashes, tests) play no sound. Add `-- --sound` to hear one.
- A timeout is not a failure. Re-run the command in the background; never cut a gate to fit a timeout.
- Windowed checks never go into check.ps1. Run them separately, open every PNG, describe what you saw in the report, and compare with the previous milestone's shots. Required for looks, skins, UI, menus and hosting changes.

## 2. What to run for which change

| Change | Minimum gate |
|---|---|
| Docs, PLAN, comments only | nothing |
| One script, no play effect (UI text, a helper) | the affected GUT file(s), then `check.ps1` |
| Any new `.gd` | `--import`, commit its new `.gd.uid`, then `check.ps1` |
| Presentation (looks, HUD, widgets, menus) | `check.ps1` (the card hash must not move) plus windowed captures |
| Gameplay, RNG, modules, weapons, `.tres` data | `check.ps1`. The card hash moves only on purpose (3) |
| Save or telemetry fields | the above, plus an old save/log still loads |
| Anything shipped to the owner | all of the above, plus `export.ps1` |

The owner's standing rule for small patches (auto memory "efficient, no checks"): the affected GUT files plus captures; `check.ps1` at milestone ends.

New tests must fail without the change. Say which tests prove what.

## 3. Determinism and the hash gate

Seeded runs replay exactly. The refs live in `.check/` (gitignored, main checkout only).

- `tools/card_hash.gd` prints each stage's generated digest and 20 one-second digests of a live, invincible stage-1 run per seed; `check.ps1` compares seeds 1 2 3 against the newest `.check/ref_*/card_a.jsonl`. With no ref (a worktree, a fresh clone) it prints "hash gate not run": copy `.check/ref_*` from the main checkout, or report "hash gate not run".
- Pass: `summary: 0 failures`.
- A ref changes only when a milestone deliberately changes the run's play. Record it with `--out=.check/ref_<milestone>/card_a.jsonl` and state it in the milestone's "As built" Numbers. Otherwise the gate is "no ref changed".
- Only one `check.ps1` at a time across worktrees: they share one `user://` folder (`%APPDATA%\Godot\app_userdata\Patch Notes`). A failure seen while another check ran is not a real failure: re-run alone first.

## 4. Hard invariants

Lint-backed rules (`tests/gut/test_lint.gd` says exactly what it checks; do not "fix" its exempt files):
- RNG only from the `RunState` streams `director_rng`, `gameplay_rng`, `loot_rng`, `pick_rng` (drops: `loot_rng`; offers and shuffles: `pick_rng`). A new `gameplay_rng` draw shifts every hash. No bare `randf`/`randi`/`randomize()`/`.pick_random()`/`.shuffle()`/`get_instance_id()` ordering (skips `addons`, `tests`, `builds`, `tools`, dot-folders and four named presentation/core files; calls on a stream pass).
- Only `core/run_state.gd` writes `Engine.time_scale`.
- Looks stay out of gameplay: `systems/skins/` and `palette.gd` read no RNG, Tuning, WorldRules or `RunState.rules`; gameplay never reads Palette or Skins. Every hard-coded `Color` goes through Palette (white tints `Color(1, 1, 1, a)`, `Color.WHITE`, `Color.MAGENTA` allowed). No image files in game folders: art is drawn in GDScript or shaders.

Rules nothing enforces:
- In anything hashed, sort ids as Strings, never as StringNames (StringNames sort by interning order; this once moved a digest).
- Systems read `RunState.rules`; caps live in Tuning. Weapon ranks live on `Weapon`, never in RunState or the save.
- Save and telemetry schemas (`SaveGame.SCHEMA`, `Telemetry.CARD_SCHEMA`) only gain fields, because readers ignore unknown keys. Never rename or remove a key.
- Every `.gd` has a committed `.gd.uid`; a missing one breaks other machines. In `.tscn`/`.tres` text edits keep every `uid://` and `ext_resource` id as is (no renumbering); re-run `--import` if a uid or `class_name` changed.
- Line endings: the index is LF everywhere and `.gitattributes` sets the working-tree ending. Never convert a file's endings (it makes the whole diff noisy). Prefer exact-string edits over whole-file rewrites. Check with `git ls-files --eol <file>`.
- GDScript is Godot 4 only: `@export`, `@onready`, `await`, `instantiate()`, `signal.connect(callable)`, typed vars and `Array[T]`. If unsure an API exists in 4.7, check the class reference; do not guess.
- Every tween and flash respects the `reduce_flashing` setting.

## 5. Safety: the owner's data and builds

- Never read or write the real `user://save/save.json` or `user://playtest/card_runs.jsonl`.
  - Plain `godot --path .` and the editor's Run boot the start screen on the real save. Pass `-- --inert-save` or `-- --autostart`.
  - Tests reset with `SaveGame.go_inert()`; a test that writes a save uses its own scratch path. An unredirected test once wrote the owner's save.
- check.ps1 fails if the real save folder changed during the run. That means the owner is playing: stop and report it. Never restore or edit the save without the owner's OK. Backups under `.check/` are read-only snapshots; to experiment, copy one into `user://<scratch>/` and load the copy.
- `builds\windows\` holds the owner's playtest exe and `export.ps1` always overwrites it. Run `export.ps1` only when shipping a playtest build; previews use the preview command (1).
- Parallel builds run in sibling worktrees (`../IA-roguelike-<name>`). Never read, write or run godot in a worktree that belongs to another session. A new worktree: `git worktree add ../IA-roguelike-<name> -b build/<name>` (branch names must never match a tag), then `--import`, then copy `.check/ref_*` (3).
- Never edit `addons/`, `.godot/` or `builds/` by hand.
- The repo is public. Keep personal details (names, emails, local paths, links) out of commits, docs and web queries.

## 6. Boundaries

- Always: run the gate from section 2 before you report done. End with this report:
  1. What changed (files).
  2. Gates and results: GUT n/n, the card hash summary (or "hash gate not run" and why), `CHECK PASSED`.
  3. Captures looked at and what they showed.
  4. Doc/code mismatches found.
  5. Open questions and the defaults you took.
- Ask first (a builder agent: stop and put the question in the report; an interactive session: ask the owner): a new plan revision or large design, changing a hash ref, any push outside a milestone, touching the owner's save or `builds\windows\`.
- Never: delete an archived `PLAN.vN.md` / `ROADMAP.vN.md` without the owner's OK (v1-v8 went on the owner's request, 2026-12-10; git history keeps them), or retune difficulty from bot numbers alone.

## 7. Docs and decisions

- Authority, highest first: the owner's latest message > PLAN.md (v12, the card run) > `PLAN.v9.md` 6.90-6.144 As built (how the card run's pieces work today) > the rest of `PLAN.v9.md` and other `PLAN.v*.md` / `ROADMAP.v*.md` archives (read-only, the old game).
- Design rules: PLAN.md 0.3. Determinism, save and telemetry: PLAN.md 1. Modules: `MODULES.md`. Open defaults: PLAN.md "Still open".
- A default you took without the owner goes into PLAN.md "Still open" with a one-line question for the next report. Unanswered means the default stands. Do not re-ask settled decisions.
- `FEEDBACK.md` holds the owner's and friends' playtest notes; `FUTURE_MODULES.md` ideas for later. `ROADMAP.md` and `PLAYTEST.md` describe the old game (kept for the record).
- Before a long pause, save resumable state (map, WIP diff, results) in `.check/handoff/`. Workflow run ids do not survive a new session.

## 8. Milestone routine

Steps 1-3 are the builder's. Steps 4-5 are the orchestrator's: a worktree builder commits only to its own branch and never pushes or tags.

1. Build. A small or feedback patch (`Mxx.y`) gets one build agent plus the gates plus a look at the captures. The multi-reviewer pass is for big milestones only. Give a rough time estimate up front.
2. Gate (section 2) and look at the windowed captures.
3. Docs: `const BUILD := "<Mxx>"` in `card/card_game.gd`, a row in PLAN.md "Milestones", a new `As built (<Mxx>)` subsection under "Milestones" with Deviations / Numbers / Review, and a PLAYTEST.md entry when the owner will see the change.
4. Commit:
   ```
   <Mxx>: <short title>

   - <what changed>
   - Review: <findings and fixes>
   - Card hash unchanged (<ref>); <n>/<n> GUT; check.ps1 (and export.ps1 if shipped) passed

   Co-Authored-By: <agent attribution line>
   ```
5. Tag in lowercase (`<mxx>`), then push only this milestone's tag: `git push origin main refs/tags/<mxx>`. Never `--tags`: local tags from unmerged worktree branches would go public.

## 9. Design rules that shape code

Full list: PLAN.md "Read this first". The ones code reviews catch most:
- Irreversible changes are explicit: a flag, a UI lock, and tests that exclude them.
- Inspirations are used for mechanics only, never their names or art.
