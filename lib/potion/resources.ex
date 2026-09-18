defmodule Potion.Resources do
  @moduledoc false

  # ponytail: same-layout sheets in a 32 KiB ROM; larger adventures need actual
  # ROM banking. Only the sheet is replaced, leaving pictures and fonts intact.
  def program([], _default, _rooms, _sets), do: []

  def program(variants, default, rooms, sets) do
    Enum.flat_map(variants, fn {name, bytes} ->
      [{:label, :"potion_tileset_#{name}"}, {:bytes, bytes}]
    end) ++
      Enum.flat_map(rooms, fn {name, _} ->
        set = Map.get(sets, name, :default)
        source = if set == :default, do: :art_data, else: :"potion_tileset_#{set}"

        [
          {:label, :"potion_show_#{name}"},
          {:di},
          {:ldh, :a, {:high, 0x40}},
          {:bit, 7, :a},
          {:jr, :z, {:label, :"potion_copy_#{name}"}},
          {:label, :"potion_wait_#{name}"},
          {:ldh, :a, {:high, 0x44}},
          {:cp, :a, 144},
          {:jr, :c, {:label, :"potion_wait_#{name}"}},
          {:xor, :a, :a},
          {:ldh, {:high, 0x40}, :a},
          {:label, :"potion_copy_#{name}"},
          {:ld, :hl, {:label, source}},
          {:ld, :de, 0x8000 + Potion.Runtime.art_base() * 16},
          {:ld, :bc, byte_size(default)},
          {:label, :"potion_copy_loop_#{name}"},
          {:ld, :a, {:mem, :hl_inc}},
          {:ld, {:mem, :de}, :a},
          {:inc, :de},
          {:dec, :bc},
          {:ld, :a, :b},
          {:or, :a, :c},
          {:jr, :nz, {:label, :"potion_copy_loop_#{name}"}},
          {:ld, :hl, {:label, :"potion_room_#{name}"}},
          {:call, {:label, :show_room}},
          {:ei},
          {:ret}
        ]
      end)
  end
end
