defmodule Potion.PersistenceTest do
  use ExUnit.Case, async: true

  alias Atomboy.Screen
  alias Potion.Persistence
  alias Potion.ROM

  @fields [{:sword, 0xC100, 0}, {:key, 0xC101, 0}, {:door, 0xC102, 0}]

  test "a battery record survives a power cycle and a moved WRAM layout" do
    written = run([call(:new), write(0xC100, 1), write(0xC101, 2), call(:save)], @fields)
    assert written[:cram_enabled] == false
    assert written[:cram_dirty] == true

    moved = [{:sword, 0xC110, 0}, {:key, 0xC111, 0}, {:door, 0xC112, 0}]
    resumed = run([call(:new), call(:load)], moved, battery(written))
    assert values(resumed, moved) == [1, 2, 0]
    assert resumed[:cram_enabled] == false
  end

  test "missing, damaged, truncated and foreign records leave current values intact" do
    written = run([write(0xC100, 1), write(0xC101, 2), call(:save)], @fields)
    good = battery(written)

    for bad <- [<<>>, binary_part(good, 0, 8), replace(good, 0, 0), replace(good, 9, 3)] do
      ram = run([write(0xC100, 7), write(0xC101, 8), write(0xC102, 9), call(:load)], @fields, bad)
      assert values(ram, @fields) == [7, 8, 9]
      assert ram[:cram_enabled] == false
    end

    foreign = [{:sword, 0xC100, 4}, {:different_key, 0xC101, 5}, {:door, 0xC102, 6}]
    assert run([call(:new), call(:load)], foreign, good) |> values(foreign) == [4, 5, 6]
  end

  test "new game restores defaults without erasing the player's battery" do
    fields = [{:sword, 0xC100, 0}, {:health, 0xC101, 3}]
    ram = run([write(0xC100, 1), write(0xC101, 1), call(:save), call(:new)], fields)
    assert values(ram, fields) == [0, 3]
    assert run([call(:load)], fields, battery(ram)) |> values(fields) == [1, 1]
  end

  test "battery games identify an MBC1 RAM battery cartridge in their header" do
    program = [{:label, :forever}, {:jr, {:label, :forever}}]
    rom = ROM.build(program, battery: true)
    assert binary_part(rom, 0x147, 3) == <<0x03, 0x00, 0x02>>
    assert binary_part(ROM.build(program), 0x147, 3) == <<0, 0, 0>>
  end

  test "explicit routines named like save builtins retain precedence with and without persistence" do
    for declaration <- ["", "persist [:saved]"] do
      module = Module.concat(__MODULE__, "Routine#{System.unique_integer([:positive])}")

      Code.compile_string("""
      defmodule #{inspect(module)} do
        use Potion
        #{declaration}
        defactor :hero do
          variables saved: 0, loaded: 0, fresh: 0
          routine :save_game do
            saved = 3
          end
          routine :load_game do
            loaded = 4
          end
          routine :new_game do
            fresh = 5
          end
          every_frame do
            save_game()
            load_game()
            new_game()
          end
        end
      end
      """)

      rom = module.rom()

      {_, _, ram} =
        Enum.reduce(1..8, {<<>>, Screen.boot_state(rom), Screen.boot_ram(rom)}, fn _,
                                                                                   {_, state, ram} ->
          Screen.frame(state, rom, ram, false)
        end)

      cells = module.addresses()
      assert {ram[cells.saved], ram[cells.loaded], ram[cells.fresh]} == {3, 4, 5}
    end
  end

  defp run(body, fields, battery \\ <<>>) do
    program =
      List.flatten([
        [{:di}, {:ld, :sp, 0xDFFF}],
        body,
        [{:label, :finished}, {:jr, {:label, :finished}}],
        Persistence.program(fields)
      ])

    rom = ROM.build(program, battery: true)
    ram = Atomboy.Save.install(Screen.boot_ram(rom), battery)
    {_, _, ram} = Screen.frame(Screen.boot_state(rom), rom, ram, false)
    ram
  end

  defp call(:save), do: {:call, {:label, :potion_save_game}}
  defp call(:load), do: {:call, {:label, :potion_load_game}}
  defp call(:new), do: {:call, {:label, :potion_new_game}}
  defp write(address, value), do: [{:ld, :a, value}, {:ld, {:mem, address}, :a}]
  defp values(ram, fields), do: Enum.map(fields, fn {_, at, _} -> Map.get(ram, at, 0) end)
  defp battery(ram), do: for(at <- 0xA000..0xBFFF, into: <<>>, do: <<Map.get(ram, at, 0)>>)

  defp replace(binary, offset, byte) do
    <<head::binary-size(offset), _old, tail::binary>> = binary
    head <> <<byte>> <> tail
  end
end
