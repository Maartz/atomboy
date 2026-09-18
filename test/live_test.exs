defmodule Atomboy.LiveTest do
  use ExUnit.Case, async: false

  alias Mix.Tasks.Atomboy.Live

  @game """
  defmodule LiveFixture do
    use Potion

    defactor :thing do
      variables x: 40

      every_frame do
        sprite(0, x: x, y: 40, tile: 0)
      end
    end
  end

  IO.puts("this line is below the module and must not run")
  """

  setup do
    path = Path.join(System.tmp_dir!(), "live_#{:erlang.unique_integer([:positive])}.exs")
    File.write!(path, @game)
    on_exit(fn -> File.rm(path) end)
    %{path: path}
  end

  # The file ends with a line that would print into a raw alternate screen. The
  # builder stops at the module's closing `end` for that reason, and this is
  # what says it did.
  test "the lines under the module are not run", %{path: path} do
    assert ExUnit.CaptureIO.capture_io(fn -> Live.build!(path) end) == ""
  end

  test "a build gives a cartridge and the cells", %{path: path} do
    {module, rom, cells} = Live.build!(path)

    assert byte_size(rom) == 32_768
    assert Map.keys(cells) == [:x]
    assert function_exported?(module, :rom, 0)
  end

  # The watch, from the cells a build returns to the text the status line
  # shows: names in declaration order (which is address order), values padded
  # to three so the line holds still while they run.
  test "the watch line reads the game's cells by name" do
    cells = %{y: 0xC101, x: 0xC100, score: 0xC102}
    ram = %{0xC100 => 80, 0xC101 => 7, 0xC102 => 255}

    assert Atomboy.Play.watch_line(cells, ram) == "x  80 · y   7 · score 255"
  end

  test "a cell nobody wrote yet reads as the zero the init left" do
    assert Atomboy.Play.watch_line(%{x: 0xC100}, %{}) == "x   0"
  end

  test "the watch reads a booted game truthfully", %{path: path} do
    {module, rom, cells} = Live.build!(path)

    {_pixels, _state, ram} =
      Enum.reduce(
        1..8,
        {<<>>, Atomboy.Screen.boot_state(rom), Atomboy.Screen.boot_ram(rom)},
        fn _, {_p, state, ram} ->
          Atomboy.Screen.frame(state, rom, ram, false)
        end
      )

    assert Atomboy.Play.watch_line(cells, ram) == "x  40"
    assert function_exported?(module, :addresses, 0)
  end

  # The listener's sentence, from the text to the RAM. `poke` is pure -- the
  # machine is never half-written -- which is what makes it testable here
  # without a terminal.
  test "the listener writes a named cell, and the game reads it next frame", %{path: path} do
    {_module, rom, cells} = Live.build!(path)

    {_pixels, state, ram} =
      Enum.reduce(
        1..8,
        {<<>>, Atomboy.Screen.boot_state(rom), Atomboy.Screen.boot_ram(rom)},
        fn _, {_p, state, ram} ->
          Atomboy.Screen.frame(state, rom, ram, false)
        end
      )

    assert {:ok, ram, "x ← 120"} = Atomboy.Play.poke(cells, ram, "x = 120")

    {_pixels, _state, ram} = Atomboy.Screen.frame(state, rom, ram, false)

    # The game's own frame put the poked value into the sprite: the mirror
    # holds x + 8, the hardware's offset. The write reached the machine, not
    # just the map.
    assert Map.get(ram, 0xC001) == 120 + 8
  end

  test "the listener reads a cell back, and honours the language's negatives" do
    cells = %{vx: 0xC100}

    assert {:ok, ram, "vx ← 255"} = Atomboy.Play.poke(cells, %{}, "vx = -1")
    assert {:ok, ^ram, "vx = 255"} = Atomboy.Play.poke(cells, ram, "vx")
  end

  test "the listener refuses whole: bad names and bad bytes write nothing" do
    cells = %{x: 0xC100}

    assert {:error, "no cell named vy"} = Atomboy.Play.poke(cells, %{}, "vy = 3")
    assert {:error, message} = Atomboy.Play.poke(cells, %{}, "x = 300")
    assert message =~ "a cell holds a byte"
    assert {:error, message} = Atomboy.Play.poke(cells, %{}, "x = fast")
    assert message =~ "not a number"

    # A typo must not mint an atom: the name is looked up among the existing.
    assert {:error, "no cell named xyzzy_never_seen"} =
             Atomboy.Play.poke(cells, %{}, "xyzzy_never_seen = 1")
  end

  test "a file that has not moved asks for nothing", %{path: path} do
    {_module, _rom, cells} = Live.build!(path)
    seed(path, cells)

    assert Live.reload(path) == :unchanged
  end

  test "a changed constant comes back as a new cartridge", %{path: path} do
    {_module, before, cells} = Live.build!(path)
    seed(path, cells)

    touch(path, String.replace(@game, "x: 40", "x: 100"))

    assert {:ok, %{rom: rom}} = Live.reload(path)
    refute rom == before
  end

  # The one thing a reload cannot carry. The cells are an allocation, and a new
  # line moves the addresses -- the values already in WRAM would then be read
  # under a map that does not describe them.
  test "a moved cell layout is refused, and the message says which name did it", %{path: path} do
    {_module, _rom, cells} = Live.build!(path)
    seed(path, cells)

    touch(path, String.replace(@game, "variables x: 40", "variables x: 40, y: 8"))

    assert {:error, message} = Live.reload(path)
    assert message =~ "the cells moved"
    assert message =~ "added :y"
    assert message =~ "restart"
  end

  test "a game that does not compile leaves the running one alone", %{path: path} do
    {_module, _rom, cells} = Live.build!(path)
    seed(path, cells)

    # `x = x * 2` stood here until the day it compiled; `/` is refused for
    # good — a byte has no halves.
    touch(path, String.replace(@game, "sprite(0, x: x, y: 40, tile: 0)", "x = x / 2"))

    assert {:error, message} = Live.reload(path)
    assert message =~ "halves"
  end

  defp seed(path, _cells) do
    {module, _, _} = Live.build!(path)
    Live.watch(path, module)
  end

  test "rejected layouts never become the baseline, including rapid same-size edits", %{
    path: path
  } do
    {module, _, cells} = Live.build!(path)
    Live.watch(path, module)
    File.write!(path, String.replace(@game, "variables x: 40", "variables x: 40, y: 8"))
    assert {:error, _} = Live.reload(path)
    File.write!(path, String.replace(@game, "variables x: 40", "variables x: 40, y: 9"))
    assert {:error, _} = Live.reload(path)
    File.write!(path, String.replace(@game, "x: 40", "x: 41"))
    assert {:ok, _} = Live.reload(path)
    assert cells == module.addresses()
  end

  test "a running cartridge waits for scheduler halt and preserves listener cells", %{path: path} do
    {module, rom, cells} = Live.build!(path)
    Live.watch(path, module)
    {_, state, ram} = boot(rom)
    {:ok, ram, _} = Atomboy.Play.poke(cells, ram, "x = 77")

    File.write!(
      path,
      String.replace(@game, "tile: 0", "tile: 0)\n        background(0, 0, tile: 1")
    )

    assert {:ok, pending} = Live.reload(path)
    busy = %{state | halted: false, sp: 0xDFFD}
    assert {^busy, ^ram, ^rom, ^pending} = Potion.Live.apply_pending(busy, ram, rom, pending)
    {_, _, ram, next, left} = Potion.Live.frame(state, rom, ram, true, pending)
    assert left == nil
    assert next == pending.rom
    assert ram[cells.x] == 77
    assert ram[0xC001] == 85
  end

  test "asset-only named tileset edit refreshes rendered pixels and shifted room pointers", %{
    path: path
  } do
    png_path = path <> ".png"
    File.write!(png_path, png(255))
    on_exit(fn -> File.rm(png_path) end)

    source = """
    defmodule LiveSceneFixture do
      use Potion
      tiles from: #{inspect(png_path)}, names: [:wall]
      tileset :dark, from: #{inspect(png_path)}
      room :entry, String.duplicate(String.duplicate("#", 20) <> "\\n", 18), tiles: %{?# => :wall}
      room :hall, String.duplicate(String.duplicate("#", 20) <> "\\n", 18), tiles: %{?# => :wall}, tileset: :dark
      defactor :hero do
        variables x: 40, health: 3, installed: 0
        every_frame do
          if installed == 0 do
            show(:hall)
            installed = 1
          end
          sprite(0, x: x, y: 40, tile: 0)
        end
      end
    end
    """

    File.write!(path, source)
    {module, rom, cells} = Live.build!(path)
    Live.watch(path, module)
    {pixels, state, ram} = boot(rom)
    assert :binary.at(pixels, 0) == 0
    File.write!(png_path, png(0))
    assert {:ok, pending} = Live.reload(path)
    {_, state, ram, rom, nil} = Potion.Live.frame(state, rom, ram, true, pending)
    {pixels, state, ram} = Atomboy.Screen.frame(state, rom, ram, true)
    assert :binary.at(pixels, 0) == 3
    assert ram[cells.x] == 40 and ram[cells.health] == 3

    changed = String.replace(source, "use Potion", "use Potion\n persist [:health]")
    # Save schemas cannot change under a running machine.
    File.write!(path, changed)
    assert {:error, _} = Live.reload(path)

    File.write!(
      path,
      source
      |> String.replace(
        ~s|room :entry, String.duplicate(String.duplicate("#", 20)|,
        ~s|room :entry, String.duplicate(String.duplicate("#", 21)|
      )
      |> String.replace("sprite(0", "background(1, 1, tile: 0)\n sprite(0")
    )

    assert {:ok, pending} = Live.reload(path)
    {_, _, ram, _, nil} = Potion.Live.frame(state, rom, ram, true, pending)
    assert ram[cells.health] == 3
    at = Potion.Runtime.room_cell()
    assert ram[at] + 256 * ram[at + 1] == pending.after.labels.potion_room_hall + 2
    refute pending.before.labels.potion_room_hall == pending.after.labels.potion_room_hall
  end

  test "an actor longer than a frame cannot be swapped mid-routine", %{path: path} do
    source = String.replace(@game, "sprite(0", String.duplicate("x = x\n", 2600) <> "sprite(0")
    File.write!(path, source)
    {module, rom, cells} = Live.build!(path)
    Live.watch(path, module)
    metadata = Potion.Live.metadata(module)

    {state, ram} =
      Enum.reduce_while(
        1..40,
        {Atomboy.Screen.boot_state(rom), Atomboy.Screen.boot_ram(rom)},
        fn _, {state, ram} ->
          {_, state, ram} = Atomboy.Screen.frame(state, rom, ram, false)

          if state.sp == 0xDFFD and state.pc >= metadata.labels.actor_0,
            do: {:halt, {state, ram}},
            else: {:cont, {state, ram}}
        end
      )

    refute Potion.Live.safe?(state, metadata)
    assert state.sp == 0xDFFD
    File.write!(path, String.replace(source, "y: 40", "y: 41"))
    assert {:ok, pending} = Live.reload(path)

    {state, ram, next, pending} =
      Enum.reduce(1..8, {state, ram, rom, pending}, fn _, {state, ram, rom, pending} ->
        {_, state, ram, rom, pending} = Potion.Live.frame(state, rom, ram, false, pending)
        {state, ram, rom, pending}
      end)

    assert pending == nil
    refute next == rom
    assert ram[cells.x] == 40
    assert ram[0xC000] == 57
    assert state.sp in [0xDFFD, 0xDFFF]
  end

  test "Tide accepts a live enemy movement edit while retaining player progress", %{path: path} do
    source =
      File.read!("games/tide.exs")
      |> String.replace(
        "\"art/",
        inspect(Path.expand("games/art")) |> String.trim_trailing("\"") |> Kernel.<>("/")
      )

    File.write!(path, source)
    {module, rom, cells} = Live.build!(path)
    Live.watch(path, module)
    {_, state, ram} = boot(rom)

    ram =
      Enum.reduce(
        [
          mode: 1,
          drawn_mode: 1,
          room_id: 1,
          room_loaded: 255,
          x: 40,
          health: 2,
          sword: 1,
          invincible: 200
        ],
        ram,
        fn {name, value}, ram -> Map.put(ram, cells[name], value) end
      )

    {_, state, ram} =
      Enum.reduce(1..8, {<<>>, state, ram}, fn _, {_, state, ram} ->
        Atomboy.Screen.frame(state, rom, ram, true)
      end)

    changed = String.replace(source, "enemy_tick >= enemy_speed", "enemy_tick >= 1")
    File.write!(path, changed)
    assert {:ok, pending} = Live.reload(path)
    {_, state, ram, next, nil} = Potion.Live.frame(state, rom, ram, true, pending)
    assert ram[cells.x] == 40 and ram[cells.health] == 2 and ram[cells.sword] == 1
    old_x = ram[cells.enemy_x]
    {_, _, ram} = Atomboy.Screen.frame(state, next, ram, true)
    assert ram[cells.enemy_x] < old_x
  end

  test "relocating a remembered song preserves a silenced voice" do
    {cursor, base, _} = Potion.Runtime.music_cells()
    before = %{labels: %{main_loop: 100, potion_tune_song: 1000}, rooms: [], art: <<>>}
    after_ = %{before | labels: %{main_loop: 120, potion_tune_song: 1020}}
    pending = %{before: before, after: after_, rom: <<1>>}
    state = %{Atomboy.Screen.boot_state() | pc: 101, sp: 0xDFFF, halted: true}
    ram = %{base => 232, (base + 1) => 3, cursor => 0, (cursor + 1) => 0}
    {_, ram, <<1>>, nil} = Potion.Live.apply_pending(state, ram, <<0>>, pending)
    assert ram[base] + 256 * ram[base + 1] == 1020
    assert ram[cursor] == 0 and ram[cursor + 1] == 0
  end

  test "installed reload clears rewind and refuses snapshots from the prior ROM" do
    ctx = %{
      rom: <<0>>,
      reload: fn -> :unchanged end,
      pending_reload: nil,
      note: nil,
      history: [:old_frame],
      movie: nil,
      state: Atomboy.Screen.boot_state(),
      ram: %{},
      apu: %Atomboy.APU{}
    }

    snapshot = {ctx.state, Atomboy.Play.stamp(ctx, ctx.ram), ctx.apu}
    assert {:ok, _} = Atomboy.Play.restore(ctx, snapshot, "loaded")
    assert Atomboy.Play.finish_reload(ctx, ctx.rom, nil).history == [:old_frame]
    pending_ctx = %{ctx | pending_reload: %{rom: <<1>>}}

    assert Atomboy.Play.finish_reload(pending_ctx, ctx.rom, pending_ctx.pending_reload).history ==
             [:old_frame]

    installed = Atomboy.Play.finish_reload(pending_ctx, <<1>>, nil)
    assert installed.history == []
    assert Atomboy.Play.restore(installed, snapshot, "loaded") == :refused
    new_snapshot = {ctx.state, Atomboy.Play.stamp(installed, ctx.ram), ctx.apu}
    assert {:ok, restored} = Atomboy.Play.restore(installed, new_snapshot, "loaded")
    refute Map.has_key?(restored.ram, :live_rom)
  end

  test "movies defer cartridge polling and a pending cartridge defers movie start" do
    ctx = %{
      movie: {:recording, :fixture},
      reload: fn -> flunk("polled during movie") end,
      pending_reload: nil,
      note: nil
    }

    assert Atomboy.Play.reload(ctx) == ctx
    replaying = %{ctx | movie: {:replaying, :fixture, 0}}
    assert Atomboy.Play.reload(replaying) == replaying
    pending = %{ctx | movie: nil, pending_reload: %{rom: <<1>>}}
    assert %{movie: nil, note: {message, _}} = Atomboy.Play.start_recording(pending)
    assert message =~ "pending cartridge reload"
    assert %{movie: nil, note: {^message, _}} = Atomboy.Play.start_replay(pending, :fixture)
  end

  defp png(shade) do
    raw = :binary.copy(<<0>> <> :binary.copy(<<shade>>, 8), 8)

    <<137, 80, 78, 71, 13, 10, 26, 10>> <>
      chunk("IHDR", <<8::32, 8::32, 8, 0, 0, 0, 0>>) <>
      chunk("IDAT", :zlib.compress(raw)) <> chunk("IEND", <<>>)
  end

  defp chunk(type, bytes),
    do: <<byte_size(bytes)::32>> <> type <> bytes <> <<:erlang.crc32(type <> bytes)::32>>

  defp boot(rom) do
    Enum.reduce(1..8, {<<>>, Atomboy.Screen.boot_state(rom), Atomboy.Screen.boot_ram(rom)}, fn _,
                                                                                               {_,
                                                                                                state,
                                                                                                ram} ->
      Atomboy.Screen.frame(state, rom, ram, true)
    end)
  end

  # A second's worth of stat resolution is a real thing on some filesystems, so
  # the size is part of what the watcher compares and the rewrites here all
  # change it.
  defp touch(path, contents) do
    File.write!(path, contents <> "\n# #{:erlang.unique_integer([:positive])}\n")
  end
end
