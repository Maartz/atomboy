defmodule Potion.CharactersTest do
  use ExUnit.Case, async: true
  alias Atomboy.{Screen, Joypad}

  defp game do
    module = Module.concat(__MODULE__, "Game#{System.unique_integer([:positive])}")

    Code.compile_string("""
    defmodule #{inspect(module)} do
      use Potion
      pose :one, tiles: [[1, 2], [3, 4]]
      pose :two, tiles: [[5, 6], [7, 8]]
      animation :walk, frames: [:one, :two, :one], ticks: 3
      animation :stop, frames: [:one, :two], ticks: 3, loop: false
      defactor :hero do
        variables clock: 0, mode: 0, hits: 0, near: 0, edge: 0, reverse: 0, distant: 0, width: 0, empty: 0
        every_frame do
          animate(:walk, slot: 0, x: 20, y: 30, clock: clock, flip: :x)
          if mode == 1, do: hide(:one, slot: 0)
          if mode == 2, do: animate(:stop, slot: 0, x: 20, y: 30, clock: clock, flip: :both)
          if mode == 3, do: metasprite(:one, slot: 0, x: 20, y: 30, flip: :y)
          if just_pressed?(:a), do: hits = hits + 1
          if overlapping?(250, 10, 10, 8, 255, 10, 8, 8), do: near = 1
          if overlapping?(10, 10, 8, 8, 18, 10, 8, 8), do: edge = 1
          if overlapping?(255, 10, 8, 8, 250, 10, 10, 8), do: reverse = 1
          if overlapping?(255, 10, 8, 8, 0, 10, 8, 8), do: distant = 1
          if overlapping?(10, 10, width, 8, 10, 10, 8, 8), do: empty = 1
        end
      end
    end
    """)

    module
  end

  defp frames(game, state, ram, n) do
    Enum.reduce(1..n, {state, ram}, fn _, {state, ram} ->
      {_, state, ram} = Screen.frame(state, game.rom(), ram, false)
      {state, ram}
    end)
  end

  test "poses, three-frame animation, flips, hiding, nonwrapping rectangles and input edges execute on ROM" do
    game = game()
    {state, ram} = frames(game, Screen.boot_state(game.rom()), Screen.boot_ram(game.rom()), 8)
    a = game.addresses()

    assert Enum.map(0..15, &ram[0xC000 + &1]) == [
             46,
             36,
             1,
             32,
             46,
             28,
             2,
             32,
             54,
             36,
             3,
             32,
             54,
             28,
             4,
             32
           ]

    assert ram[a.near] == 1
    assert ram[a.edge] == 0
    assert ram[a.reverse] == 1
    assert ram[a.distant] == 0
    assert ram[a.empty] == 0
    {state, ram} = frames(game, state, Map.put(ram, a.clock, 3), 2)
    assert ram[0xC002] == 5
    {state, ram} = frames(game, state, Map.put(ram, a.clock, 9), 2)
    assert ram[0xC002] == 1
    {state, ram} = frames(game, state, Joypad.set(ram, 15, 14), 5)
    assert ram[a.hits] == 1
    {state, ram} = frames(game, state, Joypad.set(ram, 15, 15), 2)
    {state, ram} = frames(game, state, Joypad.set(ram, 15, 14), 3)
    assert ram[a.hits] == 2
    {state, ram} = frames(game, state, ram |> Map.put(a.mode, 2) |> Map.put(a.clock, 250), 2)
    assert Enum.map(0..3, &ram[0xC000 + &1]) == [54, 36, 5, 96]
    {state, ram} = frames(game, state, Map.put(ram, a.mode, 3), 2)
    assert Enum.map(0..3, &ram[0xC000 + &1]) == [54, 28, 1, 64]
    {_, ram} = frames(game, state, Map.put(ram, a.mode, 1), 2)
    assert Enum.all?(0..3, &(ram[0xC000 + 4 * &1] == 0))
  end

  test "malformed declarations and OAM overflow are rejected" do
    for {declarations, body} <- [
          {"pose :p, tiles: []", ""},
          {"", "if overlapping?(0, 0, -1, 8, 200, 0, 8, 8), do: sprite(0, x: 0, y: 0, tile: 0)"},
          {"pose :p, tiles: [[1], [1, 2]]", ""},
          {"pose :p, tiles: [[:missing]]", ""},
          {"pose :p, tiles: [[1]]; animation :a, frames: [:missing], ticks: 1", ""},
          {"pose :p, tiles: [[1]]; animation :a, frames: [:p], ticks: 0", ""},
          {"pose :p, tiles: [[1]]; animation :a, frames: [:p, :p], ticks: 200", ""},
          {"pose :p, tiles: [[1, 2]]", "metasprite(:p, slot: 39, x: 0, y: 0)"},
          {"pose :p, tiles: [[1]]", "hide(:missing, slot: 0)"}
        ] do
      module = Module.concat(__MODULE__, "Bad#{System.unique_integer([:positive])}")

      assert_raise Potion.CompileError, fn ->
        Code.compile_string("""
        defmodule #{inspect(module)} do
          use Potion
          #{declarations}
          defactor :hero do
            every_frame do
              #{body}
            end
          end
        end
        """)
      end
    end
  end
end
