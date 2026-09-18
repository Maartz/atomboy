# Tidebound — a small, complete adventure made with Potion.
# A is action / sword. Start saves. At the title, Start continues and B offers
# a new journey. Build: mix run games/tide.exs. Live: bin/live games/tide.exs.
defmodule Tidebound do
  use Potion

  tiles from: "art/tide_coast.png",
        names: [
          :floor,
          :wall,
          :water,
          :path,
          :grass,
          :flower,
          :shore,
          :dark,
          :heart,
          :empty_heart,
          :key,
          :sword_icon,
          :arch_tl,
          :arch_tr,
          :arch_bl,
          :arch_br,
          :gate_tl,
          :gate_tr,
          :gate_bl,
          :gate_br,
          :hero_down_0_tl,
          :hero_down_0_tr,
          :hero_down_0_bl,
          :hero_down_0_br,
          :hero_down_1_tl,
          :hero_down_1_tr,
          :hero_down_1_bl,
          :hero_down_1_br,
          :hero_up_0_tl,
          :hero_up_0_tr,
          :hero_up_0_bl,
          :hero_up_0_br,
          :hero_up_1_tl,
          :hero_up_1_tr,
          :hero_up_1_bl,
          :hero_up_1_br,
          :hero_right_0_tl,
          :hero_right_0_tr,
          :hero_right_0_bl,
          :hero_right_0_br,
          :hero_right_1_tl,
          :hero_right_1_tr,
          :hero_right_1_bl,
          :hero_right_1_br,
          :crab_0_tl,
          :crab_0_tr,
          :crab_0_bl,
          :crab_0_br,
          :crab_1_tl,
          :crab_1_tr,
          :crab_1_bl,
          :crab_1_br,
          :chest_closed_tl,
          :chest_closed_tr,
          :chest_closed_bl,
          :chest_closed_br,
          :chest_open_tl,
          :chest_open_tr,
          :chest_open_bl,
          :chest_open_br,
          :bell_tl,
          :bell_tr,
          :bell_bl,
          :bell_br,
          :blade_up,
          :blade_down,
          :blade_right,
          :blade_left
        ]

  # Resource banks share named slots, and each room selects its resident art.
  tileset(:temple, from: "art/tide_temple.png")
  tileset(:sanctum, from: "art/tide_sanctum.png")

  pose(:down_0, tiles: [[:hero_down_0_tl, :hero_down_0_tr], [:hero_down_0_bl, :hero_down_0_br]])
  pose(:down_1, tiles: [[:hero_down_1_tl, :hero_down_1_tr], [:hero_down_1_bl, :hero_down_1_br]])
  pose(:up_0, tiles: [[:hero_up_0_tl, :hero_up_0_tr], [:hero_up_0_bl, :hero_up_0_br]])
  pose(:up_1, tiles: [[:hero_up_1_tl, :hero_up_1_tr], [:hero_up_1_bl, :hero_up_1_br]])

  pose(:right_0,
    tiles: [[:hero_right_0_tl, :hero_right_0_tr], [:hero_right_0_bl, :hero_right_0_br]]
  )

  pose(:right_1,
    tiles: [[:hero_right_1_tl, :hero_right_1_tr], [:hero_right_1_bl, :hero_right_1_br]]
  )

  pose(:crab_0, tiles: [[:crab_0_tl, :crab_0_tr], [:crab_0_bl, :crab_0_br]])
  pose(:crab_1, tiles: [[:crab_1_tl, :crab_1_tr], [:crab_1_bl, :crab_1_br]])

  pose(:chest_closed,
    tiles: [[:chest_closed_tl, :chest_closed_tr], [:chest_closed_bl, :chest_closed_br]]
  )

  pose(:chest_open, tiles: [[:chest_open_tl, :chest_open_tr], [:chest_open_bl, :chest_open_br]])
  pose(:gate, tiles: [[:gate_tl, :gate_tr], [:gate_bl, :gate_br]])
  pose(:bell, tiles: [[:bell_tl, :bell_tr], [:bell_bl, :bell_br]])

  animation(:walk_down, frames: [:down_0, :down_1], ticks: 8)
  animation(:walk_up, frames: [:up_0, :up_1], ticks: 8)
  animation(:walk_right, frames: [:right_0, :right_1], ticks: 8)
  animation(:scuttle, frames: [:crab_0, :crab_1], ticks: 8)

  # Saving is a game decision. Positions and combat timers are deliberately
  # transient; the six facts below survive room changes and power cycles.
  persist([:sword, :guardian_down, :key_taken, :key_held, :door_open, :finished])

  @blank Enum.join(List.duplicate(String.duplicate(" ", 20), 18), "\n")
  room :title, @blank

  @coast """
                      
                      
  ####################
  #..*.......*.......#
  #...gg......gg.....#
  #..................#
  #..................#
  #..................#
  #...................
  #...................
  #..................#
  #..................#
  #..gg......gg......#
  #..................#
  #~~~~~~~~~~~~~~~~~~#
  #wwwwwwwwwwwwwwwwww#
  #wwwwwwwwwwwwwwwwww#
  ####################
  """
  room :coast, @coast,
    tiles: %{?# => :wall, ?. => :floor, ?g => :grass, ?* => :flower, ?~ => :shore, ?w => :water}

  @temple """
                      
                      
  ####################
  #..................#
  #..................#
  #..##.........##...#
  #..................#
  #..................#
  ....................
  ....................
  #..................#
  #..................#
  #..##.........##...#
  #..................#
  #..................#
  #..................#
  #..................#
  ####################
  """
  room :temple, @temple, tiles: %{?# => :wall, ?. => :floor}, tileset: :temple

  @sanctum """
                      
                      
  ####################
  #..................#
  #...##......##.....#
  #..................#
  #..................#
  #..................#
  ...................#
  ...................#
  #..................#
  #..................#
  #...##......##.....#
  #..................#
  #..................#
  #..................#
  #..................#
  ####################
  """
  room :sanctum, @sanctum, tiles: %{?# => :wall, ?. => :floor}, tileset: :sanctum

  # Original phrases: a quiet counterline leaves channel 2 room for effects.
  music :shore,
        [
          lead:
            "e5 . g5 a5 b5 . a5 - | g5 . e5 d5 e5 . . - | a5 . c6 b5 a5 . g5 - | fs5 . e5 ds5 b4 . . -",
          harmony:
            "- - b4 . . - g4 . | - - c5 . . - b4 . | - - e5 . . - c5 . | - - b4 . fs4 . . -",
          bass:
            "e2 . b2 . e3 . b2 - | c2 . g2 . c3 . g2 - | a2 . e3 . a2 . e3 - | b2 . fs3 . b2 . . -"
        ],
        beat: 8,
        gap: 2,
        duty: [lead: :quarter, harmony: :eighth],
        envelope: [lead: :organ, harmony: :pluck],
        vibrato: :gentle

  music :temple,
        [
          lead:
            "e4 . . g4 fs4 . e4 - | b4 . a4 g4 fs4 . . - | a4 . . c5 b4 . a4 - | fs4 . e4 ds4 b3 . . -",
          harmony:
            "- - b3 . - - e4 . | - - d4 . - - b3 . | - - e4 . - - c4 . | - - b3 . fs3 . . -",
          bass:
            "e2 . . b2 e2 . . - | d2 . . a2 d2 . . - | c2 . . g2 c2 . . - | b1 . . fs2 b1 . . -"
        ],
        beat: 8,
        gap: 2,
        duty: [lead: :half, harmony: :eighth],
        envelope: [lead: :organ, harmony: :pluck]

  music :found, [lead: "e5 g5 b5 e6 . . . -", bass: "e2 . b2 . e3 . . -"], beat: 6, gap: 1

  music :ending,
        [
          lead: "e5 . g5 . b5 a5 g5 - | a5 . fs5 . e5 . . -",
          harmony: "- - e4 . - - b4 . | - - b3 . e4 . . -",
          bass: "c2 . g2 . c3 . . - | b1 . b2 . e2 . . -"
        ],
        beat: 8,
        gap: 2,
        duty: [lead: :quarter, harmony: :eighth],
        envelope: [lead: :organ, harmony: :pluck]

  defactor :journey do
    variables mode: 0,
              drawn_mode: 255,
              room_id: 0,
              room_loaded: 255,
              x: 24,
              y: 80,
              facing: 0,
              health: 3,
              invincible: 0,
              anim: 0,
              moving: 0,
              old_x: 0,
              old_y: 0,
              foot_x: 0,
              foot_y: 0,
              far_x: 0,
              far_y: 0,
              attack: 0,
              attack_x: 0,
              attack_y: 0,
              blade_x: 0,
              blade_y: 0,
              blink: 0,
              jingle: 0,
              notice: 0,
              sword: 0,
              guardian_down: 0,
              key_taken: 0,
              key_held: 0,
              door_open: 0,
              finished: 0

    every_frame do
      if mode == 0 do
        if drawn_mode != 0 do
          clear_sprites()
          show(:title)
          text(5, 4, "TIDEBOUND")
          text(3, 7, "THE SILENT BELL")
          text(2, 11, "START  CONTINUE")
          text(2, 13, "B  NEW JOURNEY")
          text(1, 16, "A ACTION START SAVE")
          play(:shore)
          drawn_mode = 0
        end

        if just_pressed?(:start) do
          load_game()
          begin_journey()
        end

        if just_pressed?(:b), do: mode = 4
      end

      if mode == 4 do
        if drawn_mode != 4 do
          show(:title)
          text(3, 6, "START ANEW?")
          text(2, 9, "REPLACES YOUR SAVE")
          text(3, 12, "A YES   B BACK")
          drawn_mode = 4
        else
          if just_pressed?(:a) do
            new_game()
            save_game()
            begin_journey()
          end

          if just_pressed?(:b), do: mode = 0
        end
      end

      if mode == 1 do
        if room_loaded != room_id, do: enter_room()
        if invincible > 0, do: invincible = invincible - 1
        if attack > 0, do: attack = attack - 1

        if jingle > 0 do
          jingle = jingle - 1
          if jingle == 0, do: room_music()
        end

        if notice > 0, do: notice = notice - 1
        moving = 0

        if attack == 0 do
          old_x = x
          old_y = y

          if pressed?(:right) do
            facing = 2
            moving = 1
            if x < 136, do: x = x + 1
          else
            if pressed?(:left) do
              facing = 3
              moving = 1
              if x > 8, do: x = x - 1
            else
              if pressed?(:up) do
                facing = 1
                moving = 1
                if y > 24, do: y = y - 1
              else
                if pressed?(:down) do
                  facing = 0
                  moving = 1
                  if y < 120, do: y = y + 1
                end
              end
            end
          end

          collide_walls()
          if just_pressed?(:a), do: action()
        end

        if moving == 1 do
          anim = anim + 1
          if anim >= 16, do: anim = 0
        else
          anim = 0
        end

        # The two entrances line up; an arrival starts away from the threshold.
        if y >= 60 and y <= 76 do
          if x >= 136 and pressed?(:right) do
            if room_id == 0 do
              room_id = 1
              x = 12
            else
              if room_id == 1 and door_open == 1 do
                room_id = 2
                x = 12
              end
            end
          end

          if x <= 8 and pressed?(:left) do
            if room_id > 0 do
              room_id = room_id - 1
              x = 132
            end
          end
        end

        if room_loaded != room_id, do: enter_room()

        if room_id == 1 and guardian_down == 1 and key_taken == 0 do
          if overlapping?(x, y, 16, 16, 104, 72, 8, 8) do
            key_taken = 1
            key_held = 1
            save_game()
            play(:found)
            jingle = 48
          end
        end

        if just_pressed?(:start) and drawn_mode == 1 do
          save_game()
          notice = 90
          beep(:c6)
        end

        draw_world()
        draw_hero()
        hud()
        drawn_mode = 1
        if health == 0, do: mode = 2
      end

      if mode == 2 do
        if drawn_mode != 2 do
          clear_sprites()
          show(:title)
          text(4, 6, "WASHED ASHORE")
          text(2, 10, "START TO TRY AGAIN")
          text(1, 13, "YOUR FINDS ARE SAFE")
          silence()
          drawn_mode = 2
        end

        if just_pressed?(:start) do
          load_game()
          begin_journey()
        end
      end

      if mode == 3 do
        if drawn_mode != 3 do
          clear_sprites()
          show(:title)
          text(4, 4, "THE BELL SINGS")
          text(1, 8, "THE TIDE COMES HOME")
          text(6, 11, "THANK YOU")
          text(3, 15, "START FOR TITLE")
          play(:ending)
          drawn_mode = 3
        end

        if just_pressed?(:start), do: mode = 0
      end
    end

    routine :begin_journey do
      mode = 1
      drawn_mode = 255
      room_id = 0
      room_loaded = 255
      x = 24
      y = 80
      facing = 0
      health = 3
      attack = 0
      invincible = 0
      jingle = 0
      notice = 0
    end

    routine :enter_room do
      clear_sprites()
      if room_id == 0, do: show(:coast)
      if room_id == 1, do: show(:temple)
      if room_id == 2, do: show(:sanctum)
      scroll(0, 0)
      room_loaded = room_id
      attack = 0
      enemy_x = 104
      enemy_y = 72
      enemy_health = 2
      enemy_hurt = 0
      enemy_tick = 0
      jingle = 0
      room_music()
    end

    routine :room_music do
      if room_id == 0, do: play(:shore)
      if room_id == 1, do: play(:temple)
      if room_id == 2, do: play(:ending)
    end

    routine :collide_walls do
      foot_x = x + 3
      far_x = x + 12
      foot_y = y + 8
      far_y = y + 15

      if touching?(:wall, foot_x, foot_y) or touching?(:wall, far_x, foot_y) or
           touching?(:wall, foot_x, far_y) or touching?(:wall, far_x, far_y) or
           touching?(:water, foot_x, far_y) do
        x = old_x
        y = old_y
      end
    end

    routine :action do
      if room_id == 0 and sword == 0 and facing == 1 and
           overlapping?(x, y, 16, 16, 64, 64, 16, 20) do
        sword = 1
        save_game()
        play(:found)
        jingle = 48
      else
        if room_id == 1 and door_open == 0 and key_held == 1 and facing == 2 and
             overlapping?(x, y, 16, 16, 128, 60, 24, 24) do
          door_open = 1
          key_held = 0
          save_game()
          play(:found)
          jingle = 48
        else
          if room_id == 2 and facing == 1 and overlapping?(x, y, 16, 16, 72, 48, 16, 28) do
            finished = 1
            save_game()
            mode = 3
          else
            if sword == 1 do
              attack = 12
              noise(:tick)
            end
          end
        end
      end
    end

    routine :clear_sprites do
      hide(:down_0, slot: 0)
      hide(:crab_0, slot: 4)
      hide(:chest_closed, slot: 8)
      hide(:gate, slot: 12)
      sprite(16, x: 0, y: 160, tile: 0)
      sprite(17, x: 0, y: 160, tile: 0)
    end

    routine :draw_world do
      hide(:chest_closed, slot: 8)
      hide(:gate, slot: 12)
      sprite(17, x: 0, y: 160, tile: 0)

      if room_id == 0 do
        if sword == 0 do
          metasprite(:chest_closed, slot: 8, x: 64, y: 56)
        else
          metasprite(:chest_open, slot: 8, x: 64, y: 56)
        end
      end

      if room_id == 1 do
        if door_open == 0, do: metasprite(:gate, slot: 12, x: 144, y: 64)
        if guardian_down == 1 and key_taken == 0, do: sprite(17, x: 104, y: 72, tile: :key)
      end

      if room_id == 2, do: metasprite(:bell, slot: 12, x: 72, y: 48)
    end

    routine :draw_hero do
      blink = rem(invincible, 8)

      if invincible == 0 or blink < 4 do
        if facing == 0, do: animate(:walk_down, slot: 0, x: x, y: y, clock: anim)
        if facing == 1, do: animate(:walk_up, slot: 0, x: x, y: y, clock: anim)
        if facing == 2, do: animate(:walk_right, slot: 0, x: x, y: y, clock: anim)
        if facing == 3, do: animate(:walk_right, slot: 0, x: x, y: y, clock: anim, flip: :x)
      else
        hide(:down_0, slot: 0)
      end

      sprite(16, x: 0, y: 160, tile: 0)

      if attack > 0 do
        attack_x = x + 2
        attack_y = y + 12
        if facing == 1, do: attack_y = y - 8

        if facing == 2 do
          attack_x = x + 12
          attack_y = y + 2
        end

        if facing == 3 do
          attack_x = x - 8
          attack_y = y + 2
        end

        blade_x = attack_x + 2
        blade_y = attack_y + 2
        if facing == 0, do: sprite(16, x: blade_x, y: blade_y, tile: :blade_down)
        if facing == 1, do: sprite(16, x: blade_x, y: blade_y, tile: :blade_up)
        if facing == 2, do: sprite(16, x: blade_x, y: blade_y, tile: :blade_right)
        if facing == 3, do: sprite(16, x: blade_x, y: blade_y, tile: :blade_left)
      end
    end

    routine :hud do
      background(1, 0, tile: :empty_heart)
      background(2, 0, tile: :empty_heart)
      background(3, 0, tile: :empty_heart)
      if health > 0, do: background(1, 0, tile: :heart)
      if health > 1, do: background(2, 0, tile: :heart)
      if health > 2, do: background(3, 0, tile: :heart)
      background(6, 0, tile: 1)
      background(8, 0, tile: 1)
      if sword == 1, do: background(6, 0, tile: :sword_icon)
      if key_held == 1, do: background(8, 0, tile: :key)

      if notice > 0 do
        text(13, 0, "SAVED")
      else
        if room_id == 0, do: text(13, 0, "SHORE")
        if room_id == 1, do: text(13, 0, "HALL ")
        if room_id == 2, do: text(13, 0, "BELL ")
      end
    end
  end

  defactor :guardian do
    variables enemy_x: 104,
              enemy_y: 72,
              enemy_health: 2,
              enemy_tick: 0,
              enemy_speed: 3,
              enemy_hurt: 0,
              enemy_anim: 0,
              enemy_blink: 0,
              enemy_old_x: 0,
              enemy_old_y: 0,
              enemy_left: 0,
              enemy_right: 0,
              enemy_top: 0,
              enemy_bottom: 0

    every_frame do
      hide(:crab_0, slot: 4)

      if mode == 1 and room_id == 1 and guardian_down == 0 do
        if enemy_hurt > 0, do: enemy_hurt = enemy_hurt - 1
        enemy_tick = enemy_tick + 1
        enemy_anim = enemy_anim + 1
        if enemy_anim >= 16, do: enemy_anim = 0

        if enemy_tick >= enemy_speed do
          enemy_tick = 0

          if enemy_hurt == 0 do
            enemy_old_x = enemy_x
            enemy_old_y = enemy_y
            if enemy_x < x, do: enemy_x = enemy_x + 1
            if enemy_x > x, do: enemy_x = enemy_x - 1
            if enemy_y < y, do: enemy_y = enemy_y + 1
            if enemy_y > y, do: enemy_y = enemy_y - 1
            enemy_left = enemy_x + 3
            enemy_right = enemy_x + 12
            enemy_top = enemy_y + 8
            enemy_bottom = enemy_y + 15

            if touching?(:wall, enemy_left, enemy_top) or touching?(:wall, enemy_right, enemy_top) or
                 touching?(:wall, enemy_left, enemy_bottom) or
                 touching?(:wall, enemy_right, enemy_bottom) do
              enemy_x = enemy_old_x
              enemy_y = enemy_old_y
            end
          end
        end

        if attack > 0 and enemy_hurt == 0 and
             overlapping?(attack_x, attack_y, 12, 12, enemy_x, enemy_y, 16, 16) do
          enemy_health = enemy_health - 1
          enemy_hurt = 16
          noise(:hit)

          if enemy_health == 0 do
            guardian_down = 1
            save_game()
            beep(:e6)
          end
        end

        if guardian_down == 0 do
          if invincible == 0 and overlapping?(x, y, 16, 16, enemy_x, enemy_y, 16, 16) do
            if health > 0, do: health = health - 1
            invincible = 60
            noise(:thud)
          end

          enemy_blink = rem(enemy_hurt, 4)

          if enemy_hurt == 0 or enemy_blink < 2 do
            animate(:scuttle, slot: 4, x: enemy_x, y: enemy_y, clock: enemy_anim)
          end
        end
      end
    end
  end
end

path = Path.join(__DIR__, "tide.gb")
File.write!(path, Tidebound.rom())
IO.puts("#{path} — Tidebound. A: action / sword. Start: save. Arrows: move.")
