defmodule Potion.Sprites do
  @moduledoc false
  alias Potion.CompileError

  def declare(module, kind, name, opts) do
    key = :potion_characters
    entries = Module.get_attribute(module, key) || []

    if not is_atom(name) or is_nil(name) or Enum.any?(entries, &(elem(&1, 1) == name)),
      do: raise(CompileError, "invalid or duplicate character name: #{inspect(name)}")

    Module.put_attribute(module, key, entries ++ [{kind, name, opts}])
  end

  def compile(module, tiles) do
    entries = Module.get_attribute(module, :potion_characters) || []

    poses =
      for {:pose, name, opts} <- entries, into: %{} do
        options!(opts, [:tiles], [:tiles])
        rows = opts[:tiles]

        unless is_list(rows) and rows != [] and Enum.all?(rows, &(is_list(&1) and &1 != [])),
          do: raise(CompileError, "pose tiles must be a nonempty rectangle")

        width = length(hd(rows))

        unless Enum.all?(rows, &(length(&1) == width)) and width * length(rows) <= 40 and
                 width <= 32 and length(rows) <= 32,
               do: raise(CompileError, "pose dimensions must be rectangular and fit 40 OAM slots")

        unless Enum.all?(List.flatten(rows), fn tile ->
                 (is_integer(tile) and tile in 0..255) or Map.has_key?(tiles, tile)
               end),
               do: raise(CompileError, "pose contains an unknown tile")

        {name, rows}
      end

    clips =
      for {:animation, name, opts} <- entries, into: %{} do
        options!(opts, [:frames, :ticks, :loop], [:frames, :ticks])
        frames = opts[:frames]
        ticks = opts[:ticks]

        unless is_list(frames) and frames != [] and is_integer(ticks) and ticks in 1..255 and
                 length(frames) * ticks <= 256,
               do:
                 raise(CompileError, "animation frames and ticks must have a duration of 1..256")

        dimensions =
          Enum.map(frames, fn pose ->
            rows = fetch!(poses, pose, "pose")
            {length(rows), length(hd(rows))}
          end)

        unless length(Enum.uniq(dimensions)) == 1 and
                 Keyword.get(opts, :loop, true) in [true, false],
               do:
                 raise(
                   CompileError,
                   "animation poses must have matching dimensions and loop must be boolean"
                 )

        {name, %{frames: frames, ticks: ticks, loop: Keyword.get(opts, :loop, true)}}
      end

    %{poses: poses, animations: clips}
  end

  def fetch!(map, name, kind) do
    case Map.fetch(map, name) do
      {:ok, value} -> value
      :error -> raise CompileError, "unknown #{kind}: #{inspect(name)}"
    end
  end

  def options!(opts, allowed, required) do
    unless is_list(opts) and Keyword.keyword?(opts) and
             Keyword.keys(opts) -- allowed == [] and required -- Keyword.keys(opts) == [] and
             length(Keyword.keys(opts)) == length(Enum.uniq(Keyword.keys(opts))),
           do: raise(CompileError, "invalid character options: #{inspect(opts)}")
  end
end
