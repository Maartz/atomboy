defmodule Potion.Live do
  @moduledoc false
  import Bitwise
  alias Atomboy.{Screen, PPU}
  alias Potion.Runtime

  def metadata(module),
    do:
      Map.put(
        module.live_metadata(),
        :labels,
        Potion.Assembler.addresses(module.program(), origin: 0x150)
      )

  # A frame can end inside an actor. Only a halted scheduler with an empty
  # stack can discard every old instruction/return address safely.
  def safe?(state, metadata),
    do: state.halted and state.sp == 0xDFFF and state.pc == metadata.labels.main_loop + 1

  def frame(state, rom, ram, render?, nil) do
    {pixels, state, ram} = Screen.frame(state, rom, ram, render?)
    {pixels, state, ram, rom, nil}
  end

  def frame(state, rom, ram, render?, pending) do
    {pixels, state, ram, rom, pending, _} =
      Enum.reduce(0..153, {<<>>, state, ram, rom, pending, 0}, fn ly,
                                                                  {pixels, state, ram, rom,
                                                                   pending, window} ->
        {state, ram, rom, pending} = apply_pending(state, ram, rom, pending)
        {state, ram} = Screen.step_line(state, rom, ram, ly)

        if render? and ly < 144 do
          {line, window} = PPU.render_line(ram, ly, window)
          {pixels <> line, state, ram, rom, pending, window}
        else
          {pixels, state, ram, rom, pending, window}
        end
      end)

    {pixels, state, ram, rom, pending}
  end

  def apply_pending(state, ram, rom, nil), do: {state, ram, rom, nil}

  def apply_pending(state, ram, rom, %{before: before, after: after_, rom: next} = pending) do
    if safe?(state, before) do
      ram = relocate_music(ram, before, after_)
      wobble = word(ram, Runtime.wobble_cell())

      ram =
        if wobble == 0,
          do: ram,
          else:
            (
              {label, ^wobble} =
                Enum.find(before.labels, fn {_, address} -> address == wobble end)

              put_word(ram, Runtime.wobble_cell(), Map.fetch!(after_.labels, label))
            )

      ram = refresh_scene(ram, before, after_)
      {%{state | pc: after_.labels.main_loop + 1}, ram, next, nil}
    else
      {state, ram, rom, pending}
    end
  end

  defp relocate_music(ram, before, after_) do
    Enum.reduce(
      [Runtime.music_cells(), Runtime.bass_cells(), Runtime.harmony_cells()],
      ram,
      fn {cursor, base, _}, ram ->
        old = word(ram, base)

        if old == 0 do
          ram
        else
          {label, ^old} = Enum.find(before.labels, fn {_, address} -> address == old end)
          target = Map.fetch!(after_.labels, label)
          position = word(ram, cursor)
          position = if position == 0, do: 0, else: position + target - old
          ram |> put_word(base, target) |> put_word(cursor, position)
        end
      end
    )
  end

  defp refresh_scene(ram, before, after_) do
    pointer = word(ram, Runtime.room_cell())

    room =
      Enum.find(before.rooms, fn {name, _} ->
        before.labels[:"potion_room_#{name}"] + 2 == pointer
      end)

    ram = copy(ram, 0x8000 + Runtime.art_base() * 16, after_.art)

    case room do
      nil ->
        ram

      {name, old_bytes} ->
        bytes = Keyword.fetch!(after_.rooms, name)
        <<width, _height, tiles::binary>> = bytes

        ram =
          ram
          |> put_word(Runtime.room_cell(), after_.labels[:"potion_room_#{name}"] + 2)
          |> Map.put(Runtime.width_cell(), width)

        set = Map.get(after_.room_sets, name, :default)

        ram =
          if set == :default,
            do: ram,
            else:
              copy(ram, 0x8000 + Runtime.art_base() * 16, Keyword.fetch!(after_.variants, set))

        if bytes == old_bytes do
          ram
        else
          tiles
          |> :binary.bin_to_list()
          |> Enum.with_index()
          |> Enum.reduce(ram, fn {tile, i}, ram ->
            Map.put(ram, 0x9800 + div(i, width) * 32 + rem(i, width), tile)
          end)
        end
    end
  end

  defp copy(ram, address, bytes),
    do:
      bytes
      |> :binary.bin_to_list()
      |> Enum.with_index(address)
      |> Enum.reduce(ram, fn {byte, at}, ram -> Map.put(ram, at, byte) end)

  defp word(ram, at), do: Map.get(ram, at, 0) + 256 * Map.get(ram, at + 1, 0)

  defp put_word(ram, at, value),
    do: ram |> Map.put(at, band(value, 255)) |> Map.put(at + 1, value >>> 8)
end
