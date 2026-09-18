# Tidebound

A small original adventure made with Potion: find a sword on the shore, defeat
the sanctuary's guardian, take its key and wake the bell beyond the locked gate.
Three rooms, four-direction movement and animation, directional sword attacks,
health and recovery, original music, an ending and a cartridge battery save.

```sh
mix run games/tide.exs
bin/play games/tide.gb --window
```

The game is an ordinary DMG cartridge: gameplay, resource loading and saving
run as SM83 instructions inside it.

| Game control | Terminal / wx default | Action |
|---|---|---|
| D-pad | Arrows | Walk and face a direction |
| A | X | Open a chest, use a key, ring the bell, or swing the sword |
| Start | Enter | Continue at the title; save while playing; recover after defeat |
| B | C | Offer a new journey at the title; cancel its confirmation |

Face the chest from below and press A. The sword strikes in the direction the
character faces; holding A does not repeatedly attack. The guardian needs two
hits. Pick up the key it leaves in the middle of the hall, face the eastern gate
and press A. Face the bell from below and press A to finish.

The sword, defeated guardian, collected key, opened gate and ending are saved at
each milestone. Start saves on demand. Continue returns to the shore at full
health with those discoveries intact. New Journey asks for confirmation before
replacing that progression. These are `.sav` battery records managed by Atomboy's
normal library, independently of emulator save states.

## A running workshop

```sh
bin/live games/tide.exs
```

The source, its sprite sheets and its music are in the same project. Press `:`
while playing to use the existing live listener:

```text
enemy_speed
enemy_speed = 6
health = 3
x = 64
room_loaded = 255
```

The enemy's speed is the number of frames between steps, so a larger number is
slower. `room_loaded = 255` deliberately re-enters the current room, resetting its
transient enemy and redrawing its resources without removing collected items.
The watch reads the same named cells that the cartridge uses.

Saving a compatible source edit or one of the three PNG sheets reloads it at the
actor scheduler's next safe pause. Positions, health and collected items survive;
the loaded room's graphics and ROM pointers are refreshed. Try changing the
guardian's `enemy_x = enemy_x - 1` step to `enemy_x = enemy_x - 2`, or editing the
temple PNG while standing in the hall. Changing a variable's initial value does
not overwrite its current value: use the listener for that.

Adding/reordering variables, changing actor/state topology, tile-name layout,
save fields, songs, or room names requires restarting the live session. The
status line explains rejected edits and the running game keeps its last accepted
cartridge. Code, map content and same-layout PNG edits are the supported live
path. Rewind history is cleared when a new cartridge is installed, and old live
save states are refused after the ROM changes. Battery progression is separate
and continues to work. Movie recording/replay defers reloads until the movie
ends; finish a pending reload before starting a movie.

## Where the game lives

- [Game source](../games/tide.exs): rooms, character poses, animations, music,
  inventory rules, combat and transitions.
- [Pixel source](../games/art/tide_art.py): original four-shade art. Running
  `python3 games/art/tide_art.py` regenerates the three editable PNG sheets.
- [Adventure test](../test/potion/adventure_test.exs): an input-driven journey
  from title to ending, revisits and a battery save/power-cycle/continue check.

The sheets have identical named slots and different room art. `tileset` gives
each room its resident graphics; `pose` and `animation` describe characters once,
and `persist` selects the ordinary game variables that belong in a save.
Another room is another `room` declaration and game transition, not a compiler
change.

The current resource implementation swaps same-layout sheets within a 32 KiB ROM.
It does not yet allocate arbitrary assets across larger banked ROMs. The compiler
rejects a cartridge or VRAM set that exceeds its budget. Hardware timing follows
the [Pan Docs VRAM rules](https://gbdev.io/pandocs/Accessing_VRAM_and_OAM.html) and
[MBC1 RAM access](https://gbdev.io/pandocs/MBC1.html); physical hardware acceptance
is separate from the emulator tests.

Run the game checks with `mix test test/potion/adventure_test.exs`. They also
write actual rendered PNGs under `tmp/Potion.AdventureTest/` for inspection.

Acceptance on September 18, 2026: `mix test --include blargg` passed 1,271 tests
and 9 doctests with no exclusions, including the DMG/CGB acid2 frames. The game
test reaches the ending through joypad input and restores battery progression;
the live tests change running behavior and PNG graphics while preserving state.

The source-based wx launch above was exercised for 120 frames with a rendered
title capture. The older `burrito_out/Atomboy.app` bundle dated August 9 opened a
black window during this validation; use the source command above for this
checkout. That packaged application's UI has not been validated with Tidebound.
