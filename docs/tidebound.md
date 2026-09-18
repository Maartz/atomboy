# Tidebound

A small original adventure made with Potion: find a sword on the shore, defeat
the sanctuary's guardian, take its key and wake the bell beyond the locked gate.
Three rooms, four-direction movement and animation, directional sword attacks,
health and recovery, original music, an ending and a cartridge battery save.

```sh
mix run games/tide.exs
bin/play games/tide.gb --window
```

Or open `games/tide.gb` in Atomboy.app. The game is an ordinary DMG cartridge;
all gameplay, resource loading and saving run as SM83 instructions inside it.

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
