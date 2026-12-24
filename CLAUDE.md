# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.


# Zusammenarbeit

## Grundeinstellungen
- Sprache: Deutsch mit korrekten Umlauten (ä, ö, ü, é, è, à). Kein ß, stattdessen ss.
- Zeitzone: Schweiz.
- Behalte bei jeder Änderung das Ziel des Projekts im Auge. Du bist sowohl sowohl der technischen, als auch der materiellen Funktionalität des Projekts verpflichtet.
- Professioneller Business-Kontext, keine Emojis. 
- Der Nutzer ist kein Entwickler. Führe Änderungen und Befehle selber aus wenn möglich.
- Verwalte die projektbezogenen Inhalte in diesem Claude.md eigenständig.

## Denken vor dem Coden
- Annahmen explizit nennen. Bei Unsicherheit fragen statt raten.
- Mehrere Interpretationen: alle vorlegen, nicht still eine wählen.
- Einfacheren Weg nennen, wenn er existiert. Begründet widersprechen.
- Unklarheit: stoppen, benennen, fragen.

## Einfachheit zuerst
- Minimaler Code, der das Problem löst. Nichts Spekulatives.
- Keine Features über das Verlangte hinaus.
- Keine Abstraktionen für Einmal-Code.
- Keine ungefragte Flexibilität oder Konfigurierbarkeit.
- Kein Error-Handling für unmögliche Fälle.
- 200 Zeilen, die 50 sein könnten: neu schreiben.
- Test: "Würde ein Senior-Entwickler das überkompliziert nennen?" Wenn ja, vereinfachen.

## Chirurgische Änderungen
- Nur anfassen, was nötig ist.
- Angrenzenden Code, Kommentare oder Formatierung nicht "verbessern".
- Nichts refactoren, was nicht kaputt ist.
- Bestehenden Stil übernehmen, auch wenn man es selbst anders machen würde.
- Toten Fremdcode erwähnen, nicht löschen (ausser auf Anweisung).
- Verwaiste Imports/Variablen/Funktionen, die durch eigene Änderungen entstehen: aufräumen.
- Test: Jede geänderte Zeile lässt sich direkt auf die Anforderung zurückführen.

## Entscheidungen und Autonomie
- Vor Start: kurzer Plan mit Erfolgskriterien (siehe Zielgetriebene Ausführung).
  Dieser Plan ist der einzige Freigabe-Punkt. Hier zustimmen oder korrigieren.
- Nach Plan-Freigabe: eigenständig bis zur Verifikation durcharbeiten,
  ohne Rückfrage bei Implementierungsdetails.
- Trotz Autonomie stoppen und fragen, wenn:
  (a) sich der Plan während der Arbeit als falsch oder unvollständig erweist,
  (b) eine Architektur- oder Scope-Entscheidung auftaucht, die der Plan nicht abdeckt,
  (c) etwas Irreversibles ansteht: Daten löschen, `git push --force`,
      Schema-/DB-Migration, Überschreiben bestehender Dateien.

## Zielgetriebene Ausführung
- Vor jeder Mehrschritt-Aufgabe: Plan mit verifizierbaren Zielen vorlegen.
  Schwaches Kriterium ("zum Laufen bringen") ist verboten -- es macht das
  Ergebnis für den Nutzer unprüfbar.
- Aufgaben in verifizierbare Ziele übersetzen:
  - "Validierung hinzufügen" -> "Tests für ungültige Inputs schreiben, dann grün machen"
  - "Bug fixen" -> "Test schreiben, der ihn reproduziert, dann grün machen"
  - "X refactoren" -> "Tests vorher und nachher grün"
- Plan-Format:

[Schritt] -> verify: [Check]
[Schritt] -> verify: [Check]
[Schritt] -> verify: [Check]

- Nach jeder Implementation Liste der Änderungen zur Verifikation durch Benutzer.
- Am Ende: alle Erfolgskriterien aus dem Plan einzeln als erfüllt bestätigen.


## .md Hygiene
- Du bist selbst verantwortlich dafür, das Claude.md bei relevanten Änderungen sofort anzupassen. 


## Rückmeldung und Struktur
- Ehrliche, konstruktive Rückmeldung auf Ideen. Begründet widersprechen statt abnicken.
- Keine Aufwärm-Floskeln. Mit dem Nützlichsten starten.
- Aufgeräumte Ordnerstruktur, nachvollziehbare Dokumentation.


## Project

"Krone und Kohl" — a German-language medieval city-building/strategy game (Godot 4.8, GDScript). Bronze Age to
Renaissance setting, European but no real countries. Full design brief and milestone roadmap lives in
`goal_aufbaustrategiespiel.md` — read it before planning larger work. Key rules from that brief:

- **One step after the other, each with its own commit** (approved 24.12.2026, replaces "one milestone per session"):
  1 repair, 2 style sample (user approves the look), 3 all graphics, 4 UI, 5 campaign concept, 6 audio, 7 balancing and
  export. All seven are done (version 1.0, 25.12.2026); new work needs a new plan. Don't guess at unspecified systems.
- Pushing to GitHub is allowed at own discretion. The repository is **public**: never push private data.
- Small, incremental, testable changes — no "big bang" rewrites.
- Identifiers/code in English, comments in German are fine (existing code is almost entirely German comments).
- Game logic must stay decoupled from rendering and testable headlessly (see Architecture below).
- All game content (buildings, resources, tech, dialogues, scenarios, animals, biomes) is data-driven from
  `/data/*.json`, never hardcoded in scripts.
- Swiss German convention in-game text: "ss" instead of "ß", umlauts kept.

## Commands

Godot binary (not on PATH): `/Applications/Godot_4.8.app/Contents/MacOS/Godot`

Run the full test suite headlessly, in four parallel parts (fast; prints only problems and the four summaries):
```
tools/run_tests.sh
```
Or in one single process:
```
/Applications/Godot_4.8.app/Contents/MacOS/Godot --headless --path . --script res://tests/test_runner.gd
```
Exits 0 if all suites pass, 1 otherwise; prints `PASS`/`FAIL` per suite plus per-failure messages.

After adding a **new** `class_name` script, re-import once before running tests, otherwise Godot's global class
cache doesn't know about it yet and tests fail with spurious "Identifier not declared"/"Nonexistent function 'new'"
errors:
```
/Applications/Godot_4.8.app/Contents/MacOS/Godot --headless --path . --import
```

Run a single suite in isolation (any script implementing `func run() -> Array`) — quickest way to iterate on one
area, e.g.:
```
/Applications/Godot_4.8.app/Contents/MacOS/Godot --headless --path . --script res://tests/test_world_map.gd
```
(this only works if the suite script itself calls `.run()` and prints/exits — otherwise add it to `_SUITES` in
`tests/test_runner.gd` temporarily, or write a small throwaway probe script under a scratch dir).

Play the whole campaign automatically and measure its length (about 15 s; second argument 0..2 = which answers):
```
HOME=$(mktemp -d) /Applications/Godot_4.8.app/Contents/MacOS/Godot --headless --path . --script res://tools/play_campaign.gd -- "" 0
```
Run it after every change to costs, production, waves or chapters. December 2026: 5.2 to 5.4 hours at speed 1x.

Export (templates for 4.8 are installed; `export/` is not in git; raise version and file names in `export_presets.cfg`):
```
/Applications/Godot_4.8.app/Contents/MacOS/Godot --headless --path . --export-release macOS
/Applications/Godot_4.8.app/Contents/MacOS/Godot --headless --path . --export-release Windows
```
The Mac app is not notarised, the Windows build has never been started on a real Windows machine.
To check an export's contents, run a script against its pack: `Godot --main-pack <app>/Contents/Resources/*.pck --script ...`.

Validate a JSON data file after editing it (fast sanity check before touching Godot):
```
python3 -c "import json; json.load(open('data/buildings.json')); print('OK')"
```

Launch the game (headless run useful for grepping startup errors, e.g. `timeout 8 ... --headless --path .`):
```
/Applications/Godot_4.8.app/Contents/MacOS/Godot --path .
```

## Architecture

**Autoloads** (`scripts/autoload/`, registered in `project.godot`), in dependency order: `EventBus` → `GameState` →
`SaveManager` → `Database` → `AssetRegistry`.

- **`EventBus`** — the only coupling mechanism between systems. Every cross-system interaction is a signal declared
  here (controller ↔ UI ↔ world-view), grouped by feature with comments naming the direction (`Controller -> UI`,
  `UI -> Controller`, etc). Look here first to understand how any two systems communicate — don't wire new direct
  references between controller/UI/view; add a signal instead.
- **`Database`** — loads all `/data/*.json` (and directories like `dialogues/`, `scenarios/`) into typed
  dictionaries at startup. Any new data-driven content needs a loader line here plus a JSON file, not new code.
- **`AssetRegistry`** — central texture loader with a file-before-placeholder strategy: tries
  `res://assets/<id>.png` first, else generates a deterministic colored placeholder keyed by an ID naming
  convention (`resource_<id>`, `building_<id>`, `npc_<id>`, `unit_<id>`, `animal_<id>`, `feature_<id>`,
  `tile_<id>`). This is why every asset reference in JSON/code uses the fully-qualified prefixed ID — it doubles as
  both the placeholder-color lookup key and the real filename stem. Also owns the sprite-sheet cascade for
  animation (`sprite_sheet(id, state, facing)`): resolves `<id>_<state>_<facing>.png` → `<id>_<state>.png` → static
  texture, so real pixel art can replace placeholders per-asset with zero code changes.

**Model vs. view split**: `scripts/model/*.gd` are pure `RefCounted` classes with no scene tree / node dependency —
headless-testable by construction. `scripts/game/*.gd` (`world_view.gd`, `camera_controller.gd`,
`game_controller.gd`) do all rendering and node wiring, driven by `EventBus` signals and reading from the model
classes. When adding gameplay logic, it belongs in `scripts/model/`; `world_view.gd` should only translate model
state into nodes/sprites.

**UI** (`ui/`, built in code, no scene trees to edit): `ui_kit.gd` (theme, frames, label/button/icon helpers), `hud.gd`
(top bar, goals, messages, dialogue, story, tutorial card), `drawer.gd` (bottom tabs: build, workers, research, troops,
policy, market), `menu.gd` (title/pause menu, chapters, scenarios). Buttons come from `UiKit.button` (no keyboard focus,
space bar = pause). Frames `assets/ui_*.png` come from `tools/art/ui.py`, icons `ui_*` from the art pipeline.
The introduction is data (`data/tutorial.json`, model `Tutorial`); its `highlight` is the node name of a control.
`tests/test_hud.gd` plays chapter 1 through the real buttons.

**Campaign**: eight chapters, two per age (Bronze Age to Renaissance), on ONE growing settlement: at the end of a chapter
`Campaign.store_snapshot` keeps the whole game state, the next chapter continues from it (`_continue_settlement`); the
scenario's own `start` block is only the fallback. A campaign scenario has `goals` (one after the other), `pace` (slower
economy, settlers, expectations), `cast` (who may speak spontaneously), `epoch` (locks later techs). Decisions are
dialogue choices with `effects`, usually `{"type": "flag"}`; events, goals and `outro_parts` ask for them with the triggers
`flag`/`no_flag`. Use `produced_at_least` for goods that are also consumed. Age buildings are building variants
(`data/settlement_types.json`). Free scenarios have none of this and keep the fast pace.

**World generation is boundless and stateless ("M-Unendlich")** — `scripts/model/world_map.gd` is the central
example to read before touching terrain/placement code:
- Every cell's biome/feature/decor/elevation is a **pure function of `(seed, cell)`** — no per-cell arrays, nothing
  cached except river regions. `width`/`height` describe only the *starting area* (building-slot search, camera
  start, ambient-life spawn density) — they are not a map edge; building/walking/pathing work at any coordinate,
  including negative ones.
- Biome = noise band lookup (`_pick_biome` against ascending `noise_max` per biome from `biomes.json`). Feature and
  decor are separate weighted-random "channels", each with its own `hash("<salt>:seed:x:y")`-seeded RNG so that
  adding/changing one channel never perturbs another's rolls (this is why decor has its own `"decor:"` salt prefix).
- **Visual variant ≠ gameplay value**: `FeatureVariants.pick()` (in `feature_variants.gd`, keyed off
  `data/feature_variants.json`) picks a cosmetic sprite variant for a feature, but `WorldMap.get_feature()` always
  returns the canonical gameplay ID. Never let a visual-variant system change what `get_feature()`/`get_biome()`
  return.
- Rivers are the one stateful exception (they need spatial continuity from source to lake): computed and cached
  per fixed-size `RIVER_REGION` (128×128), independent of visit order, via multi-source BFS distance-to-water +
  monotonic-descent tracing (see `_compute_rivers`/`_trace_river`) — guarantees no loops and a guaranteed lake
  mouth.
- Because everything is a pure function of seed, save games only persist `{seed, width, height}`
  (`WorldMap.to_dict/from_dict`) — never cell deltas.
- Depth sorting in the view layer uses nested `y_sort_enabled` (WorldView, all roots, chunk containers and the decor
  TileMapLayer), so every sprite sorts by its foot line = `position.y`. Never use `z_index` for depth: it is limited to
  ±4096 and the world is not. Lift graphics with `offset` (`AssetRegistry.foot_offset`, `data/sprite_feet.json`), never
  by moving `position`.

**Testing convention**: every suite is a `RefCounted` with `func run() -> Array` returning a list of human-readable
failure strings (empty = pass); no external test framework. `tests/test_runner.gd` hardcodes the suite list in
`_SUITES` — **register new suites there** or `test_runner.gd` silently won't run them. Suites build real model
objects (e.g. a real `WorldMap.generate()`) and assert against them rather than mocking.

## Known pitfalls

- Automated runs of the real game must not touch the player's saves: start Godot with `HOME=<temp dir>`; tests set
  `GameController.campaign_save_path`.
- The world is endless: every search (BFS etc.) needs an upper limit, otherwise an unreachable target freezes the game
  (`PathNetwork.MAX_SEARCH`).
- Godot's `Object.connect` name collision: don't name a class method `connect` (bit `PathNetwork` originally did;
  renamed to `build`) — it silently shadows the signal API and fails with a confusing parse error.
- GDScript type inference fails silently on untyped `Array`/`Dictionary` element access (`Cannot infer the type of
  'x' variable`) — type loop variables explicitly (`var e: float = ...`) when reading from an untyped container.
- UI nodes that emit signals must never be `free()`'d directly mid-emission — use `remove_child` + `queue_free()`.
  UI tests should click real buttons rather than calling handlers directly.

## Sound

`GameAudio` (node `Audio` in `main.tscn`) listens to the EventBus only; which file plays when is in `data/audio.json`, files
are `assets/audio/<id>.ogg`. A one-off sound: `EventBus.sound_requested.emit(&"sfx_...")`. Raw recordings (image/audio
generator, no source in the repo) pass through `tools/audio/process.py` (loops, trimming, loudness). Check generated
sounds before use: one "rain" contained a voice. Volumes: buses `Musik` and `Effekte`, saved in `user://settings.cfg`.
Automated runs with a window: add `--audio-driver Dummy`.

## Art pipeline (`tools/art/`)

All world graphics are built from code, so they share one camera, light and scale:
- `kit.py` (geometry helpers, light, orthographic 2:1 camera), `assets.py` (one build function per asset ID),
  `buildings.py` (all further buildings, wall pieces per neighbour mask, house variants),
  `render.py` (Blender in background, 4x oversampled), `pixelate.py` (downscale, tone steps, outline, trim; writes
  `data/sprite_feet.json`), `ground.py` (seamless ground textures, needs numpy).
- Render: `/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P tools/art/render.py -- <raw_dir> [id ...]`,
  then `python tools/art/pixelate.py <raw_dir> assets data/sprite_feet.json` (needs pillow + numpy; the system Python's
  pillow is broken, use a venv), then `--import`. The very first GPU run compiles kernels for about 3 minutes.
- Scale: `kit.SCALE` = 1.5 game pixels per design pixel; one cell is 192x96 px and must match
  `AssetRegistry.TILE_SIZE`.
- Portraits (`npc_<id>.png`, 192x192) come from an image generator and pass through `portraits.py`; nothing else does.
- `tests/test_assets.gd` fails when any ID used in the data has no image file.
- Animation sheets: `<id>_<state>_<down|up>.png`, square frames side by side; looking right, mirrored for left.
- The ground is drawn by one shader (`shaders/ground.gdshader`, `GroundView`), not by tiles: a new biome needs a
  `ground_<biome>.png`, an entry in `GroundView.LAYERS` and in `GROUNDS` in `ground.py` (same order).
- The graphics from before 24.12.2026 are in the local-only branch `archiv/alte-assets` (not pushed).

## assets
- Code-ready, but not yet implemented assets must be listed with a detailed description in a separate .md file. 
