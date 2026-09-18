defmodule Potion.AdventureTest do
  use ExUnit.Case, async: false
  import Bitwise

  alias Atomboy.{Joypad, Screen}
  @moduletag :tmp_dir

  setup_all do
    {game, rom, cells} = Mix.Tasks.Atomboy.Live.build!("games/tide.exs")
    %{game: game, rom: rom, cells: cells}
  end

  test "a player finds the sword, defeats the guardian, unlocks the bell and saves the journey",
       ctx do
    game = boot(ctx)
    assert value(game, :mode) == 0
    capture(game, ctx.tmp_dir, "01-title")
    game = press(game, :start)
    assert value(game, :mode) == 1
    capture(game, ctx.tmp_dir, "02-shore")

    # Every milestone below is reached through actual joypad input, not RAM pokes.
    game = go(game, :right, :x, 64) |> go(:up, :y, 78) |> press(:a)
    assert value(game, :sword) == 1
    capture(game, ctx.tmp_dir, "03-sword")
    game = go(game, :up, :y, 68) |> until([:right], &(value(&1, :room_id) == 1))
    game = step(game, 12)
    assert value(game, :door_open) == 0
    capture(game, ctx.tmp_dir, "04-hall")

    # The guardian approaches a player who stands facing it, swinging on each
    # press. Holding A is tested separately; this walk-through uses distinct taps.
    game = fight(game, 40)
    assert value(game, :guardian_down) == 1
    assert value(game, :health) > 0
    capture(game, ctx.tmp_dir, "04-guardian")

    game = go(game, :right, :x, 104) |> go(:down, :y, 72) |> step(6)
    assert value(game, :key_taken) == 1
    assert value(game, :key_held) == 1
    capture(game, ctx.tmp_dir, "05-key")

    # Returning to the shore does not put the sword back into its chest.
    game = until(game, [:left], &(value(&1, :room_id) == 0)) |> step(12)
    assert value(game, :sword) == 1
    game = until(game, [:right], &(value(&1, :room_id) == 1)) |> step(12)
    assert value(game, :guardian_down) == 1

    game = go(game, :right, :x, 128) |> press(:a)
    assert value(game, :door_open) == 1
    assert value(game, :key_held) == 0
    capture(game, ctx.tmp_dir, "06-open-door")
    game = until(game, [:right], &(value(&1, :room_id) == 2)) |> step(12)
    capture(game, ctx.tmp_dir, "07-sanctum")
    game = go(game, :right, :x, 72) |> go(:up, :y, 64) |> press(:a)
    assert value(game, :finished) == 1
    assert value(game, :mode) == 3
    capture(game, ctx.tmp_dir, "08-ending")

    # Save.flush/load uses the same path as normal Atomboy battery persistence.
    save = Path.join(ctx.tmp_dir, "journey.sav")
    Atomboy.Save.flush(game.ram, save)
    assert File.stat!(save).size == 8192
    reboot = boot(ctx, File.read!(save)) |> press(:start)

    for field <- [:sword, :guardian_down, :key_taken, :door_open, :finished] do
      assert value(reboot, field) == 1, "#{field} did not survive a power cycle"
    end

    assert value(reboot, :key_held) == 0
    assert value(reboot, :health) == 3
  end

  test "walls, the locked door, held attack and damage recovery have gameplay consequences",
       ctx do
    game = boot(ctx) |> press(:start)
    game = until(game, [:up], &(value(&1, :y) == 24)) |> step(30, [:up])
    assert value(game, :y) == 24
    game = go(game, :down, :y, 68) |> until([:right], &(value(&1, :room_id) == 1)) |> step(12)

    # Focus this edge-case check on the gate without the guardian interfering.
    game =
      poke(game, guardian_down: 1, key_taken: 1)
      |> go(:right, :x, 136)
      |> step(30, [:right])
      |> press(:a)

    assert value(game, :room_id) == 1
    assert value(game, :door_open) == 0

    # The temple's interior pillar occupies x=24..39, y=40..47. The
    # character's feet stop below it, away from the outer movement clamps.
    game = poke(game, x: 24, y: 56) |> step(40, [:up])
    assert value(game, :y) == 40

    game = poke(game, sword: 1, x: 80, y: 68, facing: 2) |> step(4) |> step(30, [:a])
    assert value(game, :attack) == 0
    game = step(game, 4) |> step(4, [:a])
    assert value(game, :attack) > 0

    # The blade must face an enemy: a foe behind the hero is not hit.
    game =
      poke(game,
        guardian_down: 0,
        enemy_health: 2,
        enemy_x: 68,
        enemy_y: 68,
        enemy_speed: 255,
        enemy_tick: 0,
        enemy_hurt: 0,
        invincible: 60
      )
      |> step(8, [:a])

    assert value(game, :enemy_health) == 2

    game =
      poke(game, attack: 0, enemy_x: 120, enemy_y: 68, enemy_tick: 0)
      |> step(4)
      |> press(:a)

    assert value(game, :enemy_health) == 2

    game = poke(game, attack: 0, enemy_x: 80, enemy_y: 68, invincible: 0, health: 3) |> step(4)
    assert value(game, :health) == 2
    game = step(game, 20)
    assert value(game, :health) == 2
    game = poke(game, health: 1, invincible: 0, enemy_x: 80, enemy_y: 68) |> step(12)
    assert value(game, :mode) == 2
    game = press(game, :start)
    assert value(game, :mode) == 1
    assert value(game, :health) == 3
  end

  test "a new journey requires confirmation and cancellation preserves the battery", ctx do
    game = boot(ctx) |> press(:start) |> poke(sword: 1, door_open: 1) |> press(:start)
    game = game |> poke(mode: 0, drawn_mode: 255) |> step(12) |> press(:b)
    assert value(game, :mode) == 4
    assert value(game, :sword) == 1
    game = press(game, :b)
    assert value(game, :mode) == 0
    assert value(game, :door_open) == 1
    battery = for at <- 0xA000..0xBFFF, into: <<>>, do: <<Map.get(game.ram, at, 0)>>
    assert boot(ctx, battery) |> press(:start) |> value(:sword) == 1

    game = game |> press(:b) |> press(:a)
    assert value(game, :mode) == 1
    assert value(game, :sword) == 0
    assert value(game, :door_open) == 0
    battery = for at <- 0xA000..0xBFFF, into: <<>>, do: <<Map.get(game.ram, at, 0)>>
    assert boot(ctx, battery) |> press(:start) |> value(:sword) == 0
  end

  test "all six pre-adventure Potion games still compile and boot" do
    for name <- ~w(hero walk roam pong tower moananas) do
      {_module, rom, _cells} = Mix.Tasks.Atomboy.Live.build!("games/#{name}.exs")
      assert byte_size(rom) == 32768

      {pixels, _, _} =
        Enum.reduce(1..20, {<<>>, Screen.boot_state(rom), Screen.boot_ram(rom)}, fn _,
                                                                                    {_, state,
                                                                                     ram} ->
          Screen.frame(state, rom, ram, true)
        end)

      assert byte_size(pixels) == 160 * 144
    end
  end

  defp boot(ctx, battery \\ <<>>) do
    %{
      rom: ctx.rom,
      cells: ctx.cells,
      state: Screen.boot_state(ctx.rom),
      ram: Atomboy.Save.install(Screen.boot_ram(ctx.rom), battery),
      frames: 0
    }
    |> step(40)
  end

  defp step(game, count, keys \\ []) do
    {dpad, buttons} =
      Enum.reduce(keys, {15, 15}, fn key, {dpad, buttons} ->
        case key do
          :right -> {band(dpad, 14), buttons}
          :left -> {band(dpad, 13), buttons}
          :up -> {band(dpad, 11), buttons}
          :down -> {band(dpad, 7), buttons}
          :a -> {dpad, band(buttons, 14)}
          :b -> {dpad, band(buttons, 13)}
          :start -> {dpad, band(buttons, 7)}
        end
      end)

    Enum.reduce(1..count, game, fn _, game ->
      ram = Joypad.set(game.ram, dpad, buttons)
      {_, state, ram} = Screen.frame(game.state, game.rom, ram, false)
      %{game | state: state, ram: ram, frames: game.frames + 1}
    end)
  end

  defp press(game, key), do: game |> step(3) |> step(3, [key]) |> step(12)
  defp value(game, key), do: Map.get(game.ram, Map.fetch!(game.cells, key), 0)

  defp go(game, direction, field, target),
    do: until(game, [direction], &(value(&1, field) == target))

  defp until(game, keys, condition, left \\ 1200)

  defp until(game, _keys, _condition, 0),
    do: flunk("input path stalled: #{inspect(snapshot(game))}")

  defp until(game, keys, condition, left) do
    if condition.(game), do: game, else: until(step(game, 1, keys), keys, condition, left - 1)
  end

  defp fight(game, 0), do: flunk("guardian did not fall: #{inspect(snapshot(game))}")

  defp fight(game, remaining) do
    if value(game, :guardian_down) == 1 do
      game
    else
      assert value(game, :mode) == 1, "player died during the input path"
      fight(game |> press(:a) |> step(6), remaining - 1)
    end
  end

  defp poke(game, fields) do
    %{
      game
      | ram:
          Enum.reduce(fields, game.ram, fn {name, value}, ram ->
            Map.put(ram, game.cells[name], value)
          end)
    }
  end

  defp snapshot(game),
    do:
      Map.new(
        [:mode, :room_id, :x, :y, :health, :enemy_x, :enemy_y, :enemy_health, :sword],
        &{&1, value(game, &1)}
      )

  defp capture(game, dir, name) do
    {pixels, _, _} = Screen.frame(game.state, game.rom, game.ram, true)
    rgb = Screen.to_rgb(pixels, :dmg)
    File.write!(Path.join(dir, name <> ".png"), Atomboy.Library.png(rgb, 160, 144))
    assert byte_size(pixels) == 160 * 144
    assert length(Enum.uniq(:binary.bin_to_list(pixels))) >= 2
  end
end
