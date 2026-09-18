# Potion Adventure Implementation Plan

> **For agentic workers:** Use superpowers:subagent-driven-development for bounded
> implementation tasks, with root integration and independent review.

**Goal:** Build the complete three-room adventure and the reusable Potion primitives
needed to author and change it live.

**Architecture:** Keep the SM83 compiler and runtime. Compile character descriptions
to existing sprite operations; keep room and gameplay rules in Potion source.
Persistence is cartridge SRAM, and the host handles authoring/inspection only.

**Tech Stack:** Elixir, generated SM83 assembly, ExUnit, existing Atomboy DMG engine.

**Spec:** `docs/superpowers/specs/2026-09-19-potion-adventure-design.md`

## Global Constraints

- Standalone DMG ROM; no host-only gameplay logic.
- No new runtime dependency.
- Keep existing Potion source compatible.
- Every nontrivial primitive is exercised by a running ROM test.
- Live inspection and mutation of named game state must remain available.
- The game must have an input-driven, reproducible start-to-ending check.
- Do not claim physical hardware validation without physical hardware evidence.

## Task 1: Characters and interactions

Files: `lib/potion.ex`, `lib/potion/compiler.ex`, optional focused
`lib/potion/sprites.ex`, `lib/potion/runtime.ex`, `test/potion/characters_test.exs`.

Interfaces: declare named rectangular metasprite poses from named tiles; declare
animation clips containing pose names and integer frame durations. Draw by clip
name, OAM start slot, coordinates and caller-owned clock. Hide all slots belonging
to the pose. Provide `overlapping?` using rectangle bounds and `just_pressed?` for
one event per physical press. Compile to existing sprite and condition machinery;
use widened comparisons where byte addition could wrap.

- [x] Add a small ROM with a 16x16 two-frame character and a rectangle interaction.
  Assert OAM positions/tiles at two times, flip ordering, hidden slots, exact-edge
  separation and near-255 overlap correctness. Assert held A triggers once.
- [x] Run `mix test test/potion/characters_test.exs` to witness missing primitives.
- [x] Implement declarations/validation, compiler expansion and required runtime
  input history. Reject missing poses, bad durations, OAM overflow and dimensions.
- [x] Run focused tests plus `mix test test/potion/dsl_test.exs`.
- [x] Review diff and commit the coherent task.

## Task 2: Persistent progression and scene resources

Files: `lib/potion.ex`, `lib/potion/compiler.ex`, `lib/potion/runtime.ex`,
`lib/potion/rom.ex`, focused persistence/resource modules if needed,
`test/potion/adventure_runtime_test.exs`.

Interfaces: module-level persistent byte declarations join the existing named
address map; `save_game()`/`load_game()` transfer those values to/from validated
SRAM records. ROM opts identify a battery cartridge. Named tilesets use the same
tile names/layout when occupying the same VRAM region; `show` selects a room's
resources, or an explicit load operation precedes it.

- [x] Write a ROM test that changes progression, saves, boots with
  `Atomboy.Save.install(Screen.boot_ram(rom), battery)` and restores exactly those
  values. Corrupt/truncate the record and assert declared defaults survive.
- [x] Add a two-room ROM with different graphic sets occupying the same indices;
  assert both rendered outputs and collisions after entry.
- [x] Implement minimal generated cartridge routines, compile-time size checks,
  explicit save schema and battery header. Preserve old ROM header by default.
- [x] Run focused tests and the Potion suite; review and commit.

## Task 3: Complete adventure

Files: `games/tide.exs`, `games/art/tide*`, `test/potion/adventure_test.exs`.

Interfaces: use Tasks 1-2 APIs and existing rooms/states/music. Game exports the
ordinary `rom/0`, `program/0`, `addresses/0`; source footer writes `games/tide.gb`.

- [x] Author original tiles, character poses, three room maps and music.
- [x] Implement title/continue, exploration, sword chest, directional attacks,
  enemy damage/death, key pickup, locked door, ending, save and death recovery.
- [x] Drive only joypad inputs from boot to ending, assert named progression and
  rendered room changes; revisit rooms, then save/reboot/continue.
- [x] Check held attack, wrong-facing/out-of-range attack, walls, damage cooldown,
  door without key and death recovery. Capture frames for visual inspection.
- [x] Compile existing six games as compatibility witnesses; review and commit.

## Task 4: Live adventure authoring

Files: `lib/mix/tasks/atomboy.live.ex`, `lib/atomboy/play.ex`,
`test/live_test.exs`, Potion metadata helpers if needed.

- [x] Reproduce consecutive incompatible layout edits; the second must not be
  accepted against the old machine. Test same-size rapid edits and asset-only edits.
- [x] Keep accepted metadata separate from observed candidate metadata; watch
  content/dependencies rather than only second-resolution source mtime.
- [x] Swap ROMs at an actual safe boundary. Rebind resource pointers or restart
  the scene explicitly while preserving compatible persistent/player state.
- [x] Test a live enemy-speed edit and an art edit against running emulated frames.
- [x] Review and commit.

## Task 5: Acceptance and documentation

Files: `docs/potion.md`, `README.md`, focused adventure usage documentation.

- [x] Run `mix test --include blargg`, confirm corpus/tool coverage and failures.
- [x] Launch compiled game through Atomboy; inspect gameplay screenshots.
- [x] Independently review primitives, save safety, full game path and live reload.
- [x] Fix identified issues, rerun affected checks, document concrete commands,
  controls, authoring workflow and actual limitations.
- [x] Audit every requirement in the spec against current evidence before marking
  the goal complete.
