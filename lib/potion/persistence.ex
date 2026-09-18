defmodule Potion.Persistence do
  @moduledoc """
  Cartridge save routines for explicitly named game bytes.

  The schema identifies the ordered names, not their WRAM addresses: recompiling
  code may move a cell without changing what a saved sword means. A load checks
  the whole record before changing any game byte. Missing or damaged data leaves
  the current values alone. The game chooses when to load, save or start anew.

  SRAM holds a two-byte commit marker, a four-byte schema, two checksum bytes and
  the payload. RAM access is enabled only for the duration of each operation.
  The commit marker is invalidated before a write and installed last.
  """

  import Bitwise

  @base 0xA000
  @payload @base + 8

  @type field :: {atom(), 0..0xFFFF, byte()}

  @spec schema([field()]) :: binary()
  def schema(fields) do
    names = Enum.map(fields, fn {name, _, _} -> Atom.to_string(name) end)
    <<:erlang.crc32(Enum.join(["Potion save 1" | names], "\0"))::32-big>>
  end

  @spec program([field()]) :: list()
  def program([]), do: []

  def program(fields) do
    header = :binary.bin_to_list(<<0x50, 0x54, schema(fields)::binary>>)

    [{:label, :potion_save_game}] ++
      enable() ++
      store(@base, 0) ++
      Enum.flat_map(Enum.with_index(Enum.drop(header, 2), 2), fn {byte, offset} ->
        store(@base + offset, byte)
      end) ++
      checksum_start() ++
      Enum.flat_map(Enum.with_index(fields), fn {{_name, address, _default}, offset} ->
        [{:ld, :a, {:mem, address}}, {:ld, {:mem, @payload + offset}, :a}] ++ checksum_byte()
      end) ++
      [
        {:ld, :a, :b},
        {:ld, {:mem, @base + 6}, :a},
        {:ld, :a, :c},
        {:ld, {:mem, @base + 7}, :a}
      ] ++
      store(@base + 1, 0x54) ++
      store(@base, 0x50) ++
      disable() ++
      [{:ret}] ++
      [{:label, :potion_load_game}] ++
      enable() ++
      Enum.flat_map(Enum.with_index(header), fn {byte, offset} ->
        [
          {:ld, :a, {:mem, @base + offset}},
          {:cp, :a, byte},
          {:jp, :nz, {:label, :potion_load_done}}
        ]
      end) ++
      checksum_start() ++
      Enum.flat_map(Enum.with_index(fields), fn {_field, offset} ->
        [{:ld, :a, {:mem, @payload + offset}}] ++ checksum_byte()
      end) ++
      [
        {:ld, :a, {:mem, @base + 6}},
        {:cp, :a, :b},
        {:jp, :nz, {:label, :potion_load_done}},
        {:ld, :a, {:mem, @base + 7}},
        {:cp, :a, :c},
        {:jp, :nz, {:label, :potion_load_done}}
      ] ++
      Enum.flat_map(Enum.with_index(fields), fn {{_name, address, _default}, offset} ->
        [{:ld, :a, {:mem, @payload + offset}}, {:ld, {:mem, address}, :a}]
      end) ++
      [{:label, :potion_load_done}] ++
      disable() ++
      [{:ret}] ++
      [{:label, :potion_new_game}] ++
      Enum.flat_map(fields, fn {_name, address, default} -> store(address, band(default, 255)) end) ++
      [{:ret}]
  end

  defp store(address, byte), do: [{:ld, :a, byte}, {:ld, {:mem, address}, :a}]
  defp enable, do: store(0x0000, 0x0A)
  defp disable, do: store(0x0000, 0)
  defp checksum_start, do: [{:ld, :b, 0}, {:ld, :c, 0}]
  defp checksum_byte, do: [{:add, :a, :b}, {:ld, :b, :a}, {:add, :a, :c}, {:ld, :c, :a}]
end
