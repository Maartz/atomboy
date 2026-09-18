defmodule Mix.Tasks.Atomboy.Live do
  @shortdoc "Plays a Potion game and reloads it into the running console on save"

  @moduledoc """
  The game, hot.

      ELIXIR_ERL_OPTIONS="-noinput" mix atomboy.live games/pong.exs

  Plays the game exactly as `mix atomboy.play` does — same keyboard, same sound,
  same status line — and watches the source file. Save it, and the running
  console picks up the new cartridge without restarting: the ball keeps its
  position, the score its count, the cells their values, and whatever you
  changed is different on the next frame.

  ## The watch

  The status line opens on the game's variables instead of the help: every
  cell by name, its value live, in declaration order. `w` toggles it back to
  the help and forth. It is the GOAL listener's reading half: the game is not
  a black box being fed a cartridge, it is a machine whose state has names —
  this task built the cartridge, so it knows them. Debugging a wall that
  does not stop the walker becomes *watching* `x` refuse to grow, rather than
  sprinkling probes.

  ## The listener

  And the writing half: press `:` and the status line becomes a prompt. Type
  `x = 20`, Enter, and the cell is written between two frames — the game reads
  it on its next one and the square jumps. `x` alone reads the cell back;
  negatives take the two's complement the language writes; Escape closes the
  prompt. The game keeps running while you type — the pad is released, the
  letters belong to the sentence — because watching the world go on around
  the value you are about to change is what a listener *is*.

  Reloads wait for the halted actor scheduler, preserve compatible cells, rebind
  room/music pointers and refresh the current scene's graphics. Allocation,
  state topology, save schema, and song changes require a restart.

  ## When it does not compile

  Nothing happens to the game. The error's first line goes into the status bar
  and the console carries on with the last cartridge that built — a typo halfway
  through an edit should cost a note on screen, not the state that took a minute
  to reach.
  """

  use Mix.Task

  alias Atomboy.Play

  @impl true
  def run(argv) do
    Mix.Task.run("compile")
    Mix.Task.run("app.start")

    {opts, rest} =
      OptionParser.parse!(argv,
        strict: [save: :string, palette: :string, frames: :integer],
        aliases: []
      )

    path =
      case rest do
        [path] -> path
        _ -> Mix.raise("usage: mix atomboy.live <game.exs> [--save file] [--frames n]")
      end

    unless File.regular?(path), do: Mix.raise("no such game: #{path}")

    {module, rom, addresses} = build!(path)
    cartridge = Path.join(Mix.Project.build_path(), Path.basename(path, ".exs") <> ".gb")
    File.mkdir_p!(Path.dirname(cartridge))
    File.write!(cartridge, rom)

    Mix.shell().info("""
    #{module} — #{map_size(addresses)} cells, live from #{path}
    Save the file and the running console picks it up.
    The status line shows the cells, live — `w` toggles the help back.
    """)

    # Keep accepted allocation metadata separate from observed file contents.
    watch(path, module)

    play =
      [
        save: opts[:save],
        palette: palette(opts[:palette]),
        reload: fn -> reload(path) end,
        # The watch: the cell map this task just built is exactly the thing the
        # status line needs to show the game's variables by name, live. The
        # layout cannot move under it -- a reload that moves cells is refused
        # above -- so the map handed over here stays true for the whole run.
        watch: addresses
      ]
      |> then(&if(opts[:frames], do: [{:frames, opts[:frames]} | &1], else: &1))

    Play.run(cartridge, play)
  end

  @doc false
  def reload(path) do
    seen = :persistent_term.get({__MODULE__, :seen})
    now = fingerprint(path, seen.resources)

    if now == seen.fingerprint do
      :unchanged
    else
      :persistent_term.put({__MODULE__, :seen}, %{seen | fingerprint: now})

      try do
        {module, rom, cells} = build!(path)
        candidate = Potion.Live.metadata(module)

        cond do
          cells != seen.cells ->
            {:error, "the cells moved — #{changed(seen.cells, cells)} — restart to pick this up"}

          candidate.layout != seen.metadata.layout ->
            {:error, "actor/state layout changed — restart to pick this up"}

          candidate.resource_layout != seen.metadata.resource_layout ->
            {:error, "tile layout changed — restart to pick this up"}

          candidate.save_fields != seen.metadata.save_fields ->
            {:error, "save schema changed — restart to pick this up"}

          candidate.songs != seen.metadata.songs ->
            {:error, "music changed — restart to pick this up"}

          Keyword.keys(candidate.rooms) != Keyword.keys(seen.metadata.rooms) ->
            {:error, "room names changed — restart to pick this up"}

          true ->
            watch(path, module)
            {:ok, %{rom: rom, before: seen.metadata, after: candidate}}
        end
      rescue
        error -> {:error, Exception.message(error)}
      end
    end
  end

  @doc false
  def watch(path, module) do
    resources = module.resources()

    :persistent_term.put({__MODULE__, :seen}, %{
      fingerprint: fingerprint(path, resources),
      resources: resources,
      cells: module.addresses(),
      metadata: Potion.Live.metadata(module)
    })
  end

  defp fingerprint(path, resources),
    do:
      Enum.map([path | resources], fn path ->
        {path, :erlang.md5(:erlang.term_to_binary(File.read(path)))}
      end)

  # Which names came or went, for a message that says what to do rather than
  # that something is wrong. A reordering shows as neither, so the count of
  # cells is named too.
  defp changed(before, now) do
    gone = Map.keys(before) -- Map.keys(now)
    new = Map.keys(now) -- Map.keys(before)

    cond do
      new != [] -> "added #{Enum.map_join(new, ", ", &inspect/1)}"
      gone != [] -> "removed #{Enum.map_join(gone, ", ", &inspect/1)}"
      true -> "#{map_size(now)} of them, reordered"
    end
  end

  @doc false
  def build!(path) do
    source = File.read!(path)

    old =
      case Regex.run(~r/defmodule\s+([A-Z][\w.]*)\s+do/, source) do
        [_, name] -> name
        _ -> raise "#{path} does not define a module"
      end

    # One bounded module name per source module; metadata is copied before the
    # next compilation, so no running console calls this module.
    new = "#{old}_AtomboyLive"
    module = Module.concat([new])
    :code.purge(module)
    :code.delete(module)

    source
    |> module_only()
    |> String.replace("defmodule #{old} do", "defmodule #{new} do")
    |> Code.compile_string(Path.absname(path))

    module = Module.concat([new])
    {module, module.rom(), module.addresses()}
  end

  # Everything up to and including the file's last unindented `end` -- that is,
  # the module and not the three lines under it that write a .gb and announce
  # it. Those lines are why: the console is running in a raw alternate screen,
  # and an `IO.puts` from a reload would land in the middle of the picture.
  defp module_only(source) do
    lines = String.split(source, "\n")

    last =
      lines
      |> Enum.with_index()
      |> Enum.filter(fn {line, _index} -> line == "end" end)
      |> List.last()

    case last do
      {_line, index} -> lines |> Enum.take(index + 1) |> Enum.join("\n")
      nil -> source
    end
  end

  defp palette(nil), do: :dmg
  defp palette(name), do: String.to_existing_atom(name)
end
