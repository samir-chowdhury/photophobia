package main

import "core:math"
import rl "vendor:raylib"

// The last room of each act is a boss, and each one is beaten a different
// way:
//
// - Act 1, the Beacon (beacon.odin): strike out its four wicks, then strike it.
// - Act 2, the Lamplighter (lamplighter.odin): strike it from behind without
//   being seen.
// - Act 3, the Hollow (hollow.odin): light candles and catch it in their
//   light, the only place it can be struck.
//
// Every fight opens with an intro and ends with a defeat scene
// (boss_cinematics.odin). Beating the last boss wins the run. Beating the
// others restores health and offers an upgrade before the next act.
//
// This file holds what every boss shares and hands the rest to its own file.

// --- Tunable values ---
BOSS_HIT_FLASH_TIME :: 0.18 // seconds a boss flashes and shudders after a strike
BOSS_HIT_SHAKE      :: 5.0  // pixels it shudders when struck

Boss_Kind :: enum {
	Beacon,
	Lamplighter,
	Hollow,
}
#assert(len(Boss_Kind) == ACTS_PER_RUN) // one boss per act
#assert(LAMPLIGHTER_SHADES <= MAX_SHADES)

Boss_Info :: struct {
	name:     cstring,
	subtitle: cstring, // how to beat it: under the name during the intro, then under its health
	prompt:   cstring, // flashes under its health while it can be struck
	health:   int,     // strikes that land before it falls
	shades:   int,     // shades sharing its arena
}

@(rodata)
boss_info := [Boss_Kind]Boss_Info {
	.Beacon      = {"THE BEACON", "Strike its four wicks", "The Beacon is exposed. Strike it!", BEACON_HEALTH, 2},
	.Lamplighter = {"THE LAMPLIGHTER", "Strike it from behind, unseen", "Its back is turned. Strike!", LAMPLIGHTER_HEALTH, LAMPLIGHTER_SHADES},
	.Hollow      = {"THE HOLLOW", "Light the candles by striking them: \n -> Lure The Hollow into the light", "The Hollow is in the light. Strike it!", HOLLOW_HEALTH, 2},
}

// --- Data ---
Boss :: struct {
	kind:        Boss_Kind,
	position:    rl.Vector2, // its body; the Beacon stays at BOSS_CENTER, the others move
	health:      int,        // strikes left before it falls
	hit_flash:   f32,        // seconds left of the flash after a strike
	spark_at:    rl.Vector2, // where its latest candle changed, for the sparks
	intro_left:  f32,  // seconds of the intro still to play (see boss_cinematics.odin)
	defeated:    bool, // struck down, and the defeat is playing
	defeat_time: f32,  // seconds since it was struck down

	// The Beacon's (beacon.odin)
	beam_angle:    f32, // degrees, see BOSS_BEAM_START_ANGLE
	wicks:         [BOSS_WICK_COUNT]Wick,
	wicks_snuffed: int,
	exposed:       bool, // every wick is out, so it can be struck

	lamplighter: Lamplighter,
	hollow:      Hollow,
}

// The boss at the end of a room's act.
boss_kind_for_room :: proc(room: int) -> Boss_Kind {
	return Boss_Kind(clamp(act_of_room(room) - 1, 0, len(Boss_Kind) - 1))
}

// Sets up the boss room for this act: the boss's own arena, with no regular
// lights, shards, enemies, moths or exit, and its shades.
generate_boss_room :: proc(game: ^Game) {
	kind := boss_kind_for_room(game.room)
	game.light_zone_count = 0
	game.enemy_count = 0
	game.moth_count = 0
	game.shards_collected = 0
	for &shard in game.shards do shard = Shard{collected = true} // nothing to collect or draw

	game.boss = Boss{kind = kind, health = boss_info[kind].health, intro_left = BOSS_INTRO_TIME}
	spawn: rl.Vector2
	switch kind {
	case .Beacon:      spawn = build_beacon_arena(game)
	case .Lamplighter: spawn = build_lamplighter_arena(game)
	case .Hollow:      spawn = build_hollow_arena(game)
	}
	game.player = new_player(spawn, game.stats.dash_charges_max)
	place_shades(game, spawn, shades_for_room(game.room))
}

// Runs the boss for one frame of play.
update_boss :: proc(game: ^Game, dt: f32) {
	game.boss.hit_flash = max(0, game.boss.hit_flash - dt)
	switch game.boss.kind {
	case .Beacon:
		rotate_boss_beams(&game.boss, dt)
	case .Lamplighter:
		update_lamplighter(game, dt)
	case .Hollow:
		update_hollow(game, dt)
	}
}

// Reports whether a point is in any of the boss's lights. `maze` blocks the
// lights that walls stop (the Beacon's beams are stopped by its pillars
// whatever `maze` is).
is_in_boss_light :: proc(boss: Boss, point: rl.Vector2, maze: ^Maze = nil) -> bool {
	switch boss.kind {
	case .Beacon:      return is_in_beacon_light(boss, point)
	case .Lamplighter: return is_in_lamplighter_light(boss, point, maze)
	case .Hollow:      return is_in_hollow_light(boss, point, maze)
	}
	return false
}

// Lets the current swing hit the boss, in whatever way its fight allows.
strike_boss :: proc(game: ^Game) {
	if !is_boss_room(game) || game.boss.defeated || game.boss.intro_left > 0 do return
	switch game.boss.kind {
	case .Beacon:      strike_beacon(game)
	case .Lamplighter: strike_lamplighter(game)
	case .Hollow:      strike_hollow(game)
	}
}

// One strike lands. The strike that brings the boss down starts its defeat;
// what follows plays out in update_boss_cinematics.
damage_boss :: proc(game: ^Game) {
	boss := &game.boss
	boss.health -= 1
	boss.hit_flash = BOSS_HIT_FLASH_TIME
	if boss.health > 0 {
		game.events += {.Boss_Hit}
		return
	}
	boss.defeated = true
	game.events += {.Boss_Defeated}
}

// Reports whether a strike from the player would land right now, for the
// prompt under the boss's health.
can_boss_be_struck :: proc(game: ^Game) -> bool {
	boss := game.boss
	if boss.defeated do return false
	switch boss.kind {
	case .Beacon:
		return boss.exposed
	case .Lamplighter:
		close := rl.Vector2Distance(game.player.position, boss.position) <= tuning.lamplighter_sight_range / 2
		return close && is_behind_lamplighter(boss, game.player.position)
	case .Hollow:
		return boss.hollow.solid
	}
	return false
}

// How far its body shakes: harder and harder during its defeat, and a short
// shudder after each strike.
boss_body_shake :: proc(boss: Boss) -> rl.Vector2 {
	shake := boss_shake(boss)
	if boss.hit_flash > 0 {
		t := seconds()
		shake += rl.Vector2{math.sin(t * 90), math.cos(t * 77)} * BOSS_HIT_SHAKE * boss.hit_flash / BOSS_HIT_FLASH_TIME
	}
	return shake
}

// --- Drawing ---

// The boss's lights, under the walls.
draw_boss_lights :: proc(game: ^Game) {
	switch game.boss.kind {
	case .Beacon:      draw_beacon_lights(game.boss, &game.maze)
	case .Lamplighter: draw_lamplighter_lights(game.boss, &game.maze)
	case .Hollow:      draw_hollow_lights(game.boss, &game.maze)
	}
}

// The boss and the things in its arena, over the walls.
draw_boss :: proc(game: ^Game) {
	switch game.boss.kind {
	case .Beacon:      draw_beacon(game.boss, game.player.position)
	case .Lamplighter: draw_lamplighter(game.boss)
	case .Hollow:      draw_hollow(game.boss, game.player.position)
	}
}

// Draws the boss's name at the top center with its health under it (the
// Beacon shows a pip per wick still burning until it is exposed), and under
// that how to beat it. While a strike would land, a flashing prompt takes
// that line's place.
draw_boss_header :: proc(game: ^Game) {
	boss := game.boss
	info := boss_info[boss.kind]
	draw_centered_text(info.name, BOSS_HEADER_Y, BOSS_HEADER_FONT_SIZE)
	pip_y := f32(BOSS_HEADER_Y + BOSS_HEADER_FONT_SIZE + BOSS_PIP_TOP_GAP)

	if boss.kind == .Beacon && !boss.exposed {
		row_width := BOSS_WICK_COUNT * BOSS_PIP_SIZE.x + (BOSS_WICK_COUNT - 1) * BOSS_PIP_GAP
		row_x := (WINDOW_WIDTH - row_width) / 2
		for wick, i in boss.wicks {
			pip := rl.Rectangle{row_x + f32(i) * (BOSS_PIP_SIZE.x + BOSS_PIP_GAP), pip_y, BOSS_PIP_SIZE.x, BOSS_PIP_SIZE.y}
			rl.DrawRectangleRec(pip, wick.snuffed ? DASH_PIP_BACK_COLOR : WICK_FLAME_COLOR)
			rl.DrawRectangleLinesEx(pip, DASH_PIP_BORDER, BAR_BORDER_COLOR)
		}
	} else {
		health := info.health
		row_width := f32(health) * BOSS_HEALTH_PIP_SIZE.x + f32(health - 1) * BOSS_PIP_GAP
		row_x := (WINDOW_WIDTH - row_width) / 2
		for i in 0 ..< health {
			pip := rl.Rectangle{row_x + f32(i) * (BOSS_HEALTH_PIP_SIZE.x + BOSS_PIP_GAP), pip_y, BOSS_HEALTH_PIP_SIZE.x, BOSS_HEALTH_PIP_SIZE.y}
			rl.DrawRectangleRec(pip, i < boss.health ? BOSS_EYE_COLOR : DASH_PIP_BACK_COLOR)
			rl.DrawRectangleLinesEx(pip, DASH_PIP_BORDER, BAR_BORDER_COLOR)
		}
	}
	line, flashing := boss_header_line(game)
	if line == "" do return
	// Both rows of pips are the same height, so the line sits in the same place.
	#assert(BOSS_PIP_SIZE.y == BOSS_HEALTH_PIP_SIZE.y)
	prompt_y := i32(pip_y + BOSS_HEALTH_PIP_SIZE.y) + BOSS_PROMPT_GAP
	// Both lines are in the flame color, like the Beacon's: the strike prompt
	// flashes, how to beat the boss stays steady.
	color := WICK_FLAME_COLOR
	if flashing do color = rl.Fade(WICK_FLAME_COLOR, 0.7 + 0.3 * math.sin(seconds() * 4))
	draw_centered_text_color(line, prompt_y, BOSS_PROMPT_SIZE, color)
}

// The line under the boss's health: the flashing strike prompt while a strike
// would land, otherwise how to beat it from the moment the fight starts (the
// intro card says it before that). Once the player has done what a line
// says, it is not shown again: the Beacon's hint goes once the first wick is
// out, the Lamplighter's hint and strike prompt both once a strike has
// landed, and the Hollow's hint once a candle has been lit and its strike
// prompt once a strike has landed.
boss_header_line :: proc(game: ^Game) -> (line: cstring, flashing: bool) {
	boss := game.boss
	info := boss_info[boss.kind]
	struck_once := boss.health < info.health
	if boss.kind == .Lamplighter && struck_once do return "", false
	if can_boss_be_struck(game) && !(boss.kind == .Hollow && struck_once) do return info.prompt, true
	if boss.kind == .Beacon && boss.wicks_snuffed > 0 do return "", false
	if boss.kind == .Hollow && boss.hollow.candle_lit_once do return "", false
	if !boss.defeated && boss.intro_left <= 0 do return info.subtitle, false
	return "", false
}
