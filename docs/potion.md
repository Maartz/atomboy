# Potion — writing Game Boy games in Elixir

<p align="center"><img src="potion.gif" width="320" alt="A Potion-compiled square walking around under d-pad control"></p>

Atomboy runs in both directions. **Potion** is a language in the lineage of
Andy Gavin's GOOL (the Lisp that Crash Bandicoot was written in): the surface
is Elixir, the semantics are the console's, and the output is a real 32 KB
cartridge — header, Nintendo logo, checksums — that runs in atomboy or on
hardware via flashcart.

```elixir
defmodule Hero do
  use Potion

  defactor :hero do
    variables x: 80, y: 72

    every_frame do
      if pressed?(:right), do: x = x + 1
      if pressed?(:left), do: x = x - 1
      if pressed?(:up), do: y = y - 1
      if pressed?(:down), do: y = y + 1
      sprite(0, x: x, y: y, tile: 0)
    end
  end
end
```

`mix run games/hero.exs` compiles that into `games/hero.gb` — the GIF above is
that ROM, running in atomboy. Variables are WRAM cells, `x = x + 1` is three
SM83 instructions that wrap at 255, and anything the console cannot do is
refused at `mix compile` time with a message that explains what Potion knows.

The assembler is derived from the same instruction table as the emulator's
decoder, so the two can never disagree; the emulator is the compiler's test
harness, down to pixel-exact assertions on the rendered frame.

## The machinery

Everything lives under `lib/potion/`:

| | |
|---|---|
| `assembler.ex` | the reversed instruction table — mnemonics back to bytes |
| `rom.ex` | the cartridge builder: header, logo, checksums |
| `runtime.ex` | a GOOL-style kernel — vblank heartbeat, OAM DMA from HRAM, one slot per actor |
| `compiler.ex` | the macro compiler |
| `music.ex` | the notation and the driver |
| `png.ex`, `tiles.ex` | a PNG reader written rather than depended on, and the tile packer |

## The surface

Declarations: `defactor`, `variables`, `every_frame`, `state` and `on_enter`,
`routine`, `tiles`, `picture`, `screen`, `room`, `music`.

Statements inside a frame: assignment, `if`, `sprite`, `background`, `text`,
`show`, `picture`, `scroll`, `become`, `fade`, `beep`, `noise`, `play`,
`silence`.

Arithmetic: `+`, `-`, `*` by a literal, `div` and `rem` by a literal, and
`random`. The console has neither multiplication nor division, so the compiler
makes them out of additions, shifts and a small routine. `/` is refused, because
a byte has no halves.

Questions: `==`, `!=`, `<`, `>`, `<=`, `>=`, `pressed?`, `negative?` and
`touching?`, joined by `and` or `or`. Comparisons are unsigned, so ask
`negative?(vx)` and not `vx < 0`, which is never true.

Every one of them was asked for by a game rather than designed in advance —
`and` after a collision needed three nested ifs to ask one question, absolute
jumps after that same block overran the 127 bytes a relative jump reaches,
states and `on_enter` because a title screen wants painting once rather than
sixty times a second, `text` and a drawn tile sheet, `beep` for a note, and the
named routine so the collision stops being written twice.

```elixir
tiles from: "art/pong.png", names: [:ball, :paddle]

state :title do
  on_enter do
    text(4, 12, "PRESS START")
  end

  every_frame do
    if pressed?(:start), do: become(:playing)
  end
end

if bx <= 16 and by >= ptop and by <= pbot do
  vx = 1
  beep(:e5)
  bounce()
end
```

## The games

They live in `games/`, each one written as much to teach the compiler
something as to be played. `mix run games/<name>.exs` writes the cartridge next
to the source; `bin/play games/<name>.gb` plays it.

| | |
|---|---|
| `hero.exs` | the first one: a square hero who walks under your thumb |
| `walk.exs` | two screens and a walker between them — and walls that are solid |
| `roam.exs` | a room bigger than the screen, and a camera that chases instead of computing |
| `pong.exs` | a title screen, a rally, an opponent that can lose, GAME OVER at five |
| `tower.exs` | a platformer, upward: three storeys, a tap-or-hold jump, a flag at the top |
| `moananas.exs` | Moananas Island — walk the island, dodge the totems, gather the pineapples |

## The console stays hot

```sh
ELIXIR_ERL_OPTIONS="-noinput" mix atomboy.live games/pong.exs
```

Play the game, edit the file, save it: the running console picks up the new
cartridge without restarting. The ball keeps its position, the score its count,
and what you changed is different on the next frame — the trick GOAL played on
the PlayStation, which cost six lines here because `Screen.frame/4` already
takes the ROM as an argument every frame.

The status line shows the game's variables by name, live; `w` switches it with
the help. And `:` opens a listener: type `x = 20`, Enter, and the game reads the
new value on its next frame. `x` alone reads it back.

Adding, removing or reordering `variables` moves them in memory, so that change
is not picked up: the running game carries on and the status line asks for a
restart.

## The two deep dives

* **[From Elixir to a cartridge](pipeline.md)** follows one line — `if
  pressed?(:right), do: x = x + 1` — all the way down to the thirty-nine bytes
  it becomes, with every listing generated by the compiler rather than typed
  out.
* **[Sound in Potion](sound.md)** is the sound system on one page: four
  channels, three voices, the notation, and what was measured rather than
  described.

---

[← back to the README](../README.md) · [Emulator design](design.md) ·
[Emulator features](features.md) · [The native core](native.md)
