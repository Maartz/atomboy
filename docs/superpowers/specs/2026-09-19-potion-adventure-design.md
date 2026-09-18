# Potion: a complete small adventure

Approved direction: the user asked to build the discussed Link's Awakening-like
adventure in Atomboy through Potion. The objective is both a playable game and
reusable language primitives, with live development preserved throughout.

## Deliverable

An original three-room top-down adventure, built as a standalone DMG cartridge.
The player opens a chest to obtain a sword, defeats an enemy to obtain a key,
unlocks a door and reaches an ending. Movement, four-direction animation,
directional attacks, damage, recovery, sound, room transitions and persistent
progression must work. Death and restarting must be deliberate and recoverable.
Returning to a room preserves collected items and opened doors. Quitting and
booting with the battery save restores progression. Existing Potion games keep
building and existing emulator behavior stays covered by the test suite.

The game will be a new `games/tide.exs` (working title: Tidebound), so the existing
Moananas example remains a useful compatibility witness. It uses original pixel
art and music. The implementation must make adding rooms/content possible without
changing the compiler.

## Language work

1. Named metasprite poses and timed animation clips, with whole-character flips,
   explicit OAM allocation and hide support. Compile to ordinary SM83 operations.
2. Rectangle overlap and button-edge queries, so combat and interaction are game
   behavior instead of repeated byte arithmetic.
3. Named graphical asset sets and room resource loading. Distinguish ROM storage
   from VRAM residency; report limits at compilation. Room entry is the safe
   loading boundary. Existing flat `tiles` remains supported.
4. Explicit persistent game variables and save/load operations, backed by cartridge
   SRAM rather than emulator snapshots. Version/checksum validation must reject
   incompatible or damaged saves without installing partial progression.
5. Live reload must keep compatible state, reject incompatible layouts repeatedly,
   observe external assets, and refresh or safely reinitialize resources whose
   pointers or uploaded bytes changed. Restarting a scene is permitted for resource
   changes; silently corrupting the running machine is not.

Actors, states, routines, rooms, tile collision queries and music already exist;
extend/reuse them. Game rules (inventory, enemy reset, key consumption) belong in
the game. Avoid an unrelated editor, ECS, language rewrite or general physics engine.

## Constraints

- Standalone DMG ROM; no host-only gameplay logic.
- No new runtime dependency.
- Keep existing Potion source compatible.
- Every nontrivial primitive is exercised by a running ROM test.
- Live inspection and mutation of named game state must remain available.
- The game must have an input-driven, reproducible start-to-ending check.
- Do not claim physical hardware validation without physical hardware evidence.

## Validation

Focused compiler/runtime tests cover animation pixels/OAM, collision boundaries,
input edges, asset switches, save round-trip and corruption, reload after multiple
rejected edits, and existing source compatibility. An integration test drives the
game using real joypad frames, proves the full item/key/door/ending progression,
revisits rooms and reboots with saved SRAM. Inspect rendered frames from that run.
Run the complete Mix suite including blargg/acid2 before completion, and exercise
the Atomboy launch path. Provide exact play/live commands and explain controls.
