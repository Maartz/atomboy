defmodule Potion.AdventureRuntimeTest do
  use ExUnit.Case, async: true
  alias Atomboy.Screen

  defp compile(declarations, body) do
    module = Module.concat(__MODULE__, "Game#{System.unique_integer([:positive])}")

    Code.compile_string("""
    defmodule #{inspect(module)} do
      use Potion
      #{declarations}
      defactor :hero do
        variables sword: 0, health: 3, mode: 0, wall: 0, singleton: [0]
        state :play do
          on_enter do
            load_game()
          end
          every_frame do
            #{body}
          end
        end
      end
    end
    """)

    module
  end

  defp frames(game, state, ram, count) do
    Enum.reduce(1..count, {<<>>, state, ram}, fn _, {_, state, ram} ->
      Screen.frame(state, game.rom(), ram, true)
    end)
  end

  test "DSL saves selected bytes, reboots and resets without overwriting battery" do
    game =
      compile("persist [:sword, :health]", """
      if mode == 1 do
        sword = 1
        health = 2
        save_game()
        mode = 2
      end
      if mode == 3 do
        new_game()
        mode = 4
      end
      """)

    {_, state, ram} = frames(game, Screen.boot_state(game.rom()), Screen.boot_ram(game.rom()), 8)
    {_, state, ram} = frames(game, state, Map.put(ram, game.addresses().mode, 1), 3)
    battery = for at <- 0xA000..0xBFFF, into: <<>>, do: <<Map.get(ram, at, 0)>>

    {_, _, resumed} =
      frames(
        game,
        Screen.boot_state(game.rom()),
        Atomboy.Save.install(Screen.boot_ram(game.rom()), battery),
        8
      )

    assert resumed[game.addresses().sword] == 1
    assert resumed[game.addresses().health] == 2
    {_, _, fresh} = frames(game, state, Map.put(ram, game.addresses().mode, 3), 3)
    assert fresh[game.addresses().sword] == 0
    assert fresh[game.addresses().health] == 3
    assert fresh[0xA008] == 1
    assert Enum.map(game.save_fields(), &elem(&1, 0)) == [:sword, :health]
  end

  test "loading in the first actor preserves a later actor's saved fields" do
    module = Module.concat(__MODULE__, "Multiple#{System.unique_integer([:positive])}")

    Code.compile_string("""
    defmodule #{inspect(module)} do
      use Potion
      persist [:sword]
      defactor :loader do
        variables loaded: 0
        every_frame do
          if loaded == 0 do
            load_game()
            loaded = 1
          end
          if loaded == 2 do
            sword = 9
            save_game()
            loaded = 3
          end
        end
      end
      defactor :inventory do
        variables sword: 3
        every_frame do
        end
      end
    end
    """)

    {_, state, ram} =
      frames(module, Screen.boot_state(module.rom()), Screen.boot_ram(module.rom()), 8)

    {_, _, ram} = frames(module, state, Map.put(ram, module.addresses().loaded, 2), 3)
    battery = for at <- 0xA000..0xBFFF, into: <<>>, do: <<Map.get(ram, at, 0)>>

    {_, _, ram} =
      frames(
        module,
        Screen.boot_state(module.rom()),
        Atomboy.Save.install(Screen.boot_ram(module.rom()), battery),
        8
      )

    assert ram[module.addresses().sword] == 9
  end

  test "persist rejects unknown, duplicate, array and malformed declarations" do
    for declaration <- [
          "persist []",
          "persist [:absent]",
          "persist [:singleton]",
          "persist [:sword, :sword]",
          "persist sword: 1",
          "persist [:sword]; persist [:health]"
        ] do
      assert_raise Potion.CompileError, fn -> compile(declaration, "") end
    end

    assert_raise Potion.CompileError, fn -> compile("", "save_game()") end
  end

  test "room variants replace rendered pixels, preserve named collisions, and restore default art" do
    dir = Path.join(System.tmp_dir!(), "potion-resources-#{System.unique_integer([:positive])}")
    File.mkdir_p!(dir)
    on_exit(fn -> File.rm_rf!(dir) end)

    for {name, shade} <- [{"default", 255}, {"dark", 0}],
        do: File.write!(Path.join(dir, name <> ".png"), png(shade))

    game =
      compile(
        """
        persist [:sword]
        tiles from: #{inspect(Path.join(dir, "default.png"))}, names: [:wall]
        tileset :dark, from: #{inspect(Path.join(dir, "dark.png"))}
        room :light, String.duplicate(String.duplicate("#", 20) <> "\\n", 18), tiles: %{?# => :wall}
        room :dark, String.duplicate(String.duplicate("#", 20) <> "\\n", 18), tiles: %{?# => :wall}, tileset: :dark
        """,
        """
        if mode == 0 do
          show(:light)
          mode = 1
        end
        if mode == 2 do
          show(:dark)
          mode = 3
        end
        if mode == 4 do
          show(:light)
          mode = 5
        end
        wall = 0
        if touching?(:wall, 0, 0), do: wall = 1
        """
      )

    {light, state, ram} =
      frames(game, Screen.boot_state(game.rom()), Screen.boot_ram(game.rom()), 10)

    assert :binary.at(light, 0) == 0
    assert ram[game.addresses().wall] == 1
    {dark, state, ram} = frames(game, state, Map.put(ram, game.addresses().mode, 2), 6)
    assert :binary.at(dark, 0) == 3
    assert ram[game.addresses().wall] == 1
    {restored, _, ram} = frames(game, state, Map.put(ram, game.addresses().mode, 4), 6)
    assert restored == light
    assert ram[game.addresses().wall] == 1
    assert length(game.resources()) == 2
  end

  test "tilesets reject mismatched sheets, duplicate names, and unknown room resources" do
    sheet = inspect(Path.join(__DIR__, "fixtures/shades.png"))
    bigger = inspect(Path.join(__DIR__, "fixtures/noise.png"))

    for declaration <- [
          "tiles from: #{sheet}; tileset :dark, from: #{bigger}",
          "tiles from: #{sheet}; tileset :dark, from: #{sheet}; tileset :dark, from: #{sheet}",
          "tiles from: #{sheet}; tileset :dark, from: #{sheet}, names: [:changed]",
          "tileset :dark, from: #{sheet}",
          "room :bad, String.duplicate(String.duplicate(\" \", 20) <> \"\\n\", 18), tileset: :missing"
        ] do
      assert_raise Potion.CompileError, fn -> compile("persist [:sword]\n" <> declaration, "") end
    end
  end

  defp png(shade) do
    raw = :binary.copy(<<0>> <> :binary.copy(<<shade>>, 8), 8)

    <<137, 80, 78, 71, 13, 10, 26, 10>> <>
      chunk("IHDR", <<8::32, 8::32, 8, 0, 0, 0, 0>>) <>
      chunk("IDAT", :zlib.compress(raw)) <> chunk("IEND", <<>>)
  end

  defp chunk(type, bytes),
    do: <<byte_size(bytes)::32>> <> type <> bytes <> <<:erlang.crc32(type <> bytes)::32>>
end
