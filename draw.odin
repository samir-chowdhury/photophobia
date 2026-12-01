package main

import "core:fmt"
import "core:math"
import rl "vendor:raylib"
import rlgl "vendor:raylib/rlgl"

// --- Tunable values ---
EXIT_BORDER :: 3.0

COMPOSURE_BAR        :: rl.Rectangle{20, 20, 300, 24} // x, y, width, height
COMPOSURE_BAR_BORDER :: 2.0
HUD_TEXT_X           :: 20
HUD_TEXT_Y           :: 54
HUD_FONT_SIZE        :: 20

GAME_OVER_TEXT     :: "You saw too much"
RUN_WON_TEXT       :: "The dark takes you in"
RUN_WON_DETAIL     :: "The Beacon goes dark"
TITLE_FONT_SIZE    :: 56
DETAIL_FONT_SIZE   :: 24
RESTART_TEXT       :: "Press R to start a new run"
TO_TITLE_TEXT      :: "Press T to return to the title"
RESTART_PAD_TEXT   :: "Press A to start a new run"
RESTART_AFTER_DEATH_PAD_TEXT :: "Press Start to start a new run" // A retries the room instead
RETRY_TEXT         :: "Press Enter to retry room %d"
RETRY_PAD_TEXT     :: "Press A to retry room %d"
TO_TITLE_PAD_TEXT  :: "Press B to return to the title"
END_SCREEN_LINE_GAP :: 24 // pixels between lines of text

DASH_PIP_SIZE   :: rl.Vector2{40, 10}
DASH_PIP_GAP    :: 8.0
DASH_PIP_Y      :: 84.0
DASH_PIP_BORDER :: 2.0

// The screen corner the HUD covers, plus some clearance. Room generation keeps
// shards out of it so they are never hidden behind the HUD. Everything in the
// HUD is at most as wide as the composure bar (the text is about 250 px, and
// four dash pips are 184 px), and the pips are the lowest element.
HUD_CLEARANCE :: 20.0
HUD_AREA :: rl.Rectangle {
	0,
	0,
	COMPOSURE_BAR.x + COMPOSURE_BAR.width + HUD_CLEARANCE,
	DASH_PIP_Y + DASH_PIP_SIZE.y + HUD_CLEARANCE,
}

UPGRADE_CARD_SIZE       :: rl.Vector2{300, 210}
UPGRADE_CARD_GAP        :: 40.0
UPGRADE_CARD_BORDER     :: 3.0
UPGRADE_CARD_PADDING    :: 20
UPGRADE_LINE_GAP        :: 14
UPGRADE_TITLE_GAP       :: 40 // pixels between the title and the cards
UPGRADE_HOW_TO_GAP      :: 28 // pixels between the cards and the line below them
UPGRADE_HOW_TO_TEXT     :: "Press 1, 2 or 3, or click a card"
UPGRADE_HOW_TO_PAD_TEXT :: "Choose with the D-pad or stick, confirm with A"
UPGRADE_TITLE_FONT_SIZE :: 32
UPGRADE_KEY_FONT_SIZE   :: 24
UPGRADE_NAME_FONT_SIZE  :: 28
UPGRADE_TEXT_FONT_SIZE  :: 20

UPGRADE_OVERLAY_COLOR     :: rl.Color{0, 0, 0, 180}
UPGRADE_CARD_COLOR        :: rl.Color{22, 20, 34, 255}
UPGRADE_CARD_BORDER_COLOR :: rl.Color{170, 140, 230, 255}
UPGRADE_CARD_HOVER_COLOR  :: rl.Color{40, 34, 62, 255}
UPGRADE_CARD_HOVER_BORDER :: rl.Color{235, 225, 255, 255}
UPGRADE_TAKEN_COLOR       :: rl.Color{140, 140, 160, 255}

BACKGROUND_COLOR    :: rl.Color{8, 8, 14, 255} // outside the maze
FLOOR_COLOR         :: rl.Color{14, 13, 22, 255}
WALL_EDGE_COLOR     :: rl.Color{18, 16, 30, 255}
WALL_TOP_COLOR      :: rl.Color{46, 42, 70, 255}
WALL_BEVEL          :: 3.0 // pixels of darker edge around each wall's top
DASH_PIP_FILL_COLOR :: rl.Color{170, 140, 230, 255}
DASH_PIP_BACK_COLOR :: rl.Color{30, 30, 40, 255}

// The edge color keeps some alpha so the player can see where a zone ends.
LIGHT_CENTER_COLOR :: rl.Color{255, 244, 200, 230}
LIGHT_EDGE_COLOR   :: rl.Color{255, 220, 140, 30}

// Shards are dark so they stand out against the bright light they sit in.
SHARD_COLOR         :: rl.Color{50, 25, 80, 255}
SHARD_OUTLINE_COLOR :: rl.Color{170, 140, 230, 255}

// Lanterns are warmer and more orange than room lights, so they read as enemies.
ENEMY_LIGHT_CENTER_COLOR :: rl.Color{255, 170, 80, 200}
ENEMY_LIGHT_EDGE_COLOR   :: rl.Color{255, 140, 50, 30}
ENEMY_OUTLINE_WANDER     :: rl.Color{200, 150, 90, 255}
ENEMY_OUTLINE_CHASE      :: rl.Color{230, 60, 50, 255}
ENEMY_ALERT_TEXT         :: "!"
ENEMY_ALERT_FONT_SIZE    :: 24
ENEMY_ALERT_GAP          :: 4 // pixels between the hood and the "!"

PLAYER_HURT_BLINK  :: 10.0 // blinks per second while the player cannot be hurt again
PLAYER_HURT_ALPHA  :: 0.3  // how see-through the player is on the dim half of a blink

// The Beacon (boss)
BOSS_BEAM_SEGMENTS    :: 24
BOSS_BODY_OUTLINE     :: 6.0
BOSS_EYE_RADIUS       :: 14.0
BOSS_EYE_MIN_RADIUS   :: 5.0 // with every wick snuffed
BOSS_HEADER_Y         :: 20
BOSS_HEADER_FONT_SIZE :: 28
BOSS_PIP_SIZE         :: rl.Vector2{50, 12}
BOSS_PIP_GAP          :: 8.0
BOSS_PIP_TOP_GAP      :: 10
BOSS_HEALTH_PIP_SIZE  :: rl.Vector2{38, 12}
BOSS_EXPOSED_PROMPT   :: "The Beacon is exposed. Strike it!"
BOSS_PROMPT_SIZE      :: 20
BOSS_PROMPT_GAP       :: 10

WICK_FLAME_RADIUS  :: 6.0
// The snuffing progress runs round the edge of the wick's pool of light,
// where the player stands from the moment snuffing starts.
WICK_RING_INNER    :: WICK_LIGHT_RADIUS - 6
WICK_RING_OUTER    :: WICK_LIGHT_RADIUS - 1
WICK_RING_START    :: -90.0 // top of the circle, in raylib's clockwise degrees
WICK_RING_SEGMENTS :: 64
WICK_RING_TRACK_ALPHA :: 0.25 // the faint full ring the progress fills

BOSS_LIGHT_CENTER_COLOR :: rl.Color{255, 250, 225, 240}
BOSS_LIGHT_EDGE_COLOR   :: rl.Color{255, 230, 160, 40}
BOSS_BEAM_COLOR         :: rl.Color{255, 240, 190, 110}
BOSS_BEAM_CORE_COLOR    :: rl.Color{255, 250, 225, 90} // drawn over BOSS_BEAM_COLOR
BOSS_BODY_COLOR         :: rl.Color{40, 34, 30, 255}
BOSS_BODY_OUTLINE_COLOR :: rl.Color{200, 170, 110, 255}
BOSS_EYE_COLOR          :: rl.Color{255, 252, 235, 255}
BOSS_EYE_DIM_COLOR      :: rl.Color{90, 75, 60, 255}
WICK_BASE_COLOR         :: rl.Color{35, 25, 20, 255}
WICK_FLAME_COLOR        :: rl.Color{255, 170, 60, 255}
WICK_SNUFFED_COLOR      :: rl.Color{70, 65, 70, 255}
WICK_RING_COLOR         :: rl.Color{170, 140, 230, 255}

EXIT_LOCKED_COLOR   :: rl.Color{60, 60, 75, 255}
EXIT_UNLOCKED_FILL  :: rl.Color{0, 0, 0, 255}
EXIT_UNLOCKED_COLOR :: rl.Color{170, 140, 230, 255}

BAR_BACK_COLOR   :: rl.Color{30, 30, 40, 255}
BAR_FILL_COLOR   :: rl.Color{120, 110, 160, 255}
BAR_BORDER_COLOR :: rl.Color{180, 180, 190, 255}
TEXT_COLOR       :: rl.Color{245, 245, 245, 255}

// Draws one frame into `canvas`, chosen by the game state, then shows it
// scaled to the window. Later draws appear on top of
// earlier ones, so all lights come first, then shards, bodies, particles, the
// light glow and the HUD, with any fade covering everything.
draw_game :: proc(game: ^Game, effects: ^Effects, hints: ^Hints, display: ^Display, audio: ^Audio) {
	rl.BeginTextureMode(display.canvas)
	apply_canvas_scale()
	rl.ClearBackground(BACKGROUND_COLOR)
	switch game.state {
	case .Title:
		draw_title_screen(rl.GetTime(), game.progress, game.input.using_gamepad)
	case .Playing:
		draw_room(game, effects)
		draw_glow(effects)
		draw_indicators(game)
		draw_cinematic_bars(game)
		if is_boss_room(game) do draw_boss_intro_card(game.boss)
		draw_hud(game)
		draw_hint(hints, game.input.using_gamepad)
	case .Paused:
		draw_pause_screen(game)
	case .Settings:
		draw_settings_screen(game, display, audio)
	case .Choosing_Upgrade:
		// The cleared room stays visible, dimmed, behind the choices.
		draw_room(game, effects)
		draw_upgrade_choice(game)
	case .Game_Over:
		draw_end_screen(GAME_OVER_TEXT, fmt.ctprintf("You reached room %d of %d", game.room, ROOMS_PER_RUN), unlocked_summary(game.newly_unlocked), game.input.using_gamepad, game.room)
	case .Run_Won:
		draw_end_screen(RUN_WON_TEXT, RUN_WON_DETAIL, unlocked_summary(game.newly_unlocked), game.input.using_gamepad)
	}
	draw_fade(effects)
	rl.EndTextureMode()
	present_canvas(display.canvas)
}

// Draws everything in the room through the camera: floor, exit, lights,
// walls, shards, enemies, shades, the player and any particles, or the
// Beacon's arena in the boss room. Walls go over the lights so the corridors
// stay readable, and under everyone moving.
draw_room :: proc(game: ^Game, effects: ^Effects = nil) {
	rl.BeginMode2D(scale_camera(room_camera(game)))
	defer {
		rl.EndMode2D()
		apply_canvas_scale()
	}

	size := maze_world_size(game.maze)
	rl.DrawRectangleRec({0, 0, size.x, size.y}, FLOOR_COLOR)
	if is_boss_room(game) {
		draw_boss_lights(game.boss, &game.maze)
		draw_outside(size)
		draw_walls(&game.maze)
		draw_boss(game.boss, game.player.position)
	} else {
		enemies := game.enemies[:game.enemy_count]
		draw_exit(game.exit, game.shards_collected >= SHARDS_PER_ROOM)
		draw_light_zones(game.light_zones[:game.light_zone_count], &game.maze)
		draw_enemy_lights(enemies, &game.maze)
		draw_outside(size)
		draw_walls(&game.maze)
		draw_shards(game.shards[:])
		draw_enemy_bodies(enemies, game.player.position)
	}
	draw_shades(game.shades[:game.shade_count], game.player.position)
	draw_moths(game.moths[:game.moth_count])
	draw_player(game.player, is_lit(game, game.player.position), game.stats.attack_range)
	if effects != nil do draw_particles(effects)
}

// Covers everything outside the maze, where lights and beam shadows would
// otherwise spill past the outer walls.
draw_outside :: proc(size: rl.Vector2) {
	far :: 4000.0
	rl.DrawRectangleRec({-far, -far, size.x + 2 * far, far}, BACKGROUND_COLOR)
	rl.DrawRectangleRec({-far, size.y, size.x + 2 * far, far}, BACKGROUND_COLOR)
	rl.DrawRectangleRec({-far, 0, far, size.y}, BACKGROUND_COLOR)
	rl.DrawRectangleRec({size.x, 0, far, size.y}, BACKGROUND_COLOR)
}

// Draws every wall as a dark block with a lighter top. All the edges go down
// first and all the tops after, so where walls meet they join into one shape.
draw_walls :: proc(maze: ^Maze) {
	walls := maze.walls[:maze.wall_count]
	for wall in walls do rl.DrawRectangleRec(wall, WALL_EDGE_COLOR)
	for wall in walls {
		top := rl.Rectangle{wall.x + WALL_BEVEL, wall.y + WALL_BEVEL, wall.width - 2 * WALL_BEVEL, wall.height - 2 * WALL_BEVEL}
		rl.DrawRectangleRec(top, WALL_TOP_COLOR)
	}
}

// Draws the player, blinking while they cannot be hurt again, with the blade
// in front, or behind while swinging upwards. `lit` makes the eyes narrow,
// and `reach` is how far the strike reaches, which sets the blade's length.
draw_player :: proc(player: Player, lit: bool, reach: f32) {
	alpha: f32 = 1
	if player.hurt_time > 0 && int(player.hurt_time * PLAYER_HURT_BLINK) % 2 == 0 do alpha = PLAYER_HURT_ALPHA
	behind := blade_behind_player(player)
	if behind do draw_blade_swing(player, alpha, reach)
	figure := player
	figure.position += blade_lunge(player)
	draw_player_figure(figure, lit, alpha)
	if !behind do draw_blade_swing(player, alpha, reach)
}

// Draws each living shade, looking at the player while it hunts and at
// where it is wandering otherwise.
draw_shades :: proc(shades: []Shade, player_position: rl.Vector2) {
	for shade, i in shades {
		if !is_shade_alive(shade) do continue
		target := shade.hunting ? player_position : shade.wander_target
		draw_shade_figure(shade, target, i)
	}
}

draw_moths :: proc(moths: []Moth) {
	for moth, i in moths {
		if moth.alive do draw_moth_figure(moth, i)
	}
}

// Draws each light as a breathing glow from a bright center to a faint edge,
// stopped by walls, with a thin ring showing exactly where the light reaches
// (see lights.odin).
draw_light_zones :: proc(zones: []Light_Zone, maze: ^Maze) {
	for zone, i in zones {
		draw_glowing_light(maze, zone.center, zone.radius, LIGHT_CENTER_COLOR, LIGHT_EDGE_COLOR, f32(i) * 1.7)
	}
}

// Lanterns flicker like flames instead of breathing.
draw_enemy_lights :: proc(enemies: []Enemy, maze: ^Maze) {
	for enemy, i in enemies {
		draw_glowing_light(maze, enemy.position, ENEMY_LIGHT_RADIUS, ENEMY_LIGHT_CENTER_COLOR, ENEMY_LIGHT_EDGE_COLOR, f32(i) * 2.9 + 11, .Flicker)
	}
}

// Draws each lantern bearer. The outline turns red and a "!" appears while
// it is chasing, so the player knows they have been seen.
draw_enemy_bodies :: proc(enemies: []Enemy, player_position: rl.Vector2) {
	for enemy, i in enemies {
		chasing := enemy.state == .Chase
		outline := chasing ? ENEMY_OUTLINE_CHASE : ENEMY_OUTLINE_WANDER
		target := chasing ? player_position : enemy.wander_target
		head_top := draw_bearer_figure(enemy, target, outline, i)

		if chasing {
			text_width := rl.MeasureText(ENEMY_ALERT_TEXT, ENEMY_ALERT_FONT_SIZE)
			x := i32(head_top.x) - text_width / 2
			y := i32(head_top.y) - ENEMY_ALERT_GAP - ENEMY_ALERT_FONT_SIZE
			rl.DrawText(ENEMY_ALERT_TEXT, x, y, ENEMY_ALERT_FONT_SIZE, ENEMY_OUTLINE_CHASE)
		}
	}
}

// Draws uncollected shards as small diamonds (a 4-sided polygon).
draw_shards :: proc(shards: []Shard) {
	for shard in shards {
		if shard.collected do continue
		rl.DrawPoly(shard.position, 4, SHARD_RADIUS, 0, SHARD_COLOR)
		rl.DrawPolyLinesEx(shard.position, 4, SHARD_RADIUS, 0, 2, SHARD_OUTLINE_COLOR)
	}
}

// Draws the exit as a dim outline while locked and an open void once unlocked.
draw_exit :: proc(exit: rl.Rectangle, unlocked: bool) {
	if unlocked {
		rl.DrawRectangleRec(exit, EXIT_UNLOCKED_FILL)
		rl.DrawRectangleLinesEx(exit, EXIT_BORDER, EXIT_UNLOCKED_COLOR)
	} else {
		rl.DrawRectangleLinesEx(exit, EXIT_BORDER, EXIT_LOCKED_COLOR)
	}
}

// Draws the composure bar, the room and shard counts, and the dash pips. In
// the boss room the shard count is replaced by the boss header.
draw_hud :: proc(game: ^Game) {
	draw_composure_bar(game.composure, game.stats.composure_max)
	text: cstring
	if is_boss_room(game) {
		text = fmt.ctprintf("Room %d/%d", game.room, ROOMS_PER_RUN)
		draw_boss_header(game.boss)
	} else {
		text = fmt.ctprintf(
			"Room %d/%d    Shards %d/%d",
			game.room, ROOMS_PER_RUN, game.shards_collected, SHARDS_PER_ROOM,
		)
	}
	rl.DrawText(text, HUD_TEXT_X, HUD_TEXT_Y, HUD_FONT_SIZE, TEXT_COLOR)
	draw_dash_pips(game.player, game.stats)
}

// Draws the Beacon's lights. Order matters: the core light and beams first,
// then the pillars' shadows painted back over the beams in the floor color,
// then the pools around the wicks, which pillars do not block.
draw_boss_lights :: proc(boss: Boss, maze: ^Maze) {
	// During the defeat the core light shrinks and the beams fade away.
	left := boss_light_left(boss)
	if left > 0.01 {
		draw_glowing_light(maze, BOSS_CENTER, boss_core_light_radius(boss) * (0.4 + 0.6 * left), scale_alpha(BOSS_LIGHT_CENTER_COLOR, left), scale_alpha(BOSS_LIGHT_EDGE_COLOR, left), 0)
	}

	// Each beam is a wide faint slice with a narrower, brighter slice inside it.
	for i in 0 ..< boss_beam_count(boss) {
		if left <= 0.01 do break
		angle := boss_beam_angle(boss, i)
		half := f32(BOSS_BEAM_HALF_WIDTH)
		rl.DrawCircleSector(BOSS_CENTER, BOSS_BEAM_LENGTH, angle - half, angle + half, BOSS_BEAM_SEGMENTS, scale_alpha(BOSS_BEAM_COLOR, left))
		rl.DrawCircleSector(BOSS_CENTER, BOSS_BEAM_LENGTH, angle - half / 2, angle + half / 2, BOSS_BEAM_SEGMENTS, scale_alpha(BOSS_BEAM_CORE_COLOR, left))
	}

	// A shadow runs from the pillar's two outer corners straight away from the Beacon.
	for pillar in BOSS_PILLARS {
		left, right := pillar_shadow_corners(pillar)
		far_left := left + rl.Vector2Normalize(left - BOSS_CENTER) * BOSS_BEAM_LENGTH
		far_right := right + rl.Vector2Normalize(right - BOSS_CENTER) * BOSS_BEAM_LENGTH
		draw_triangle(left, right, far_right, FLOOR_COLOR)
		draw_triangle(left, far_right, far_left, FLOOR_COLOR)
	}

	for wick, i in boss.wicks {
		if !wick.snuffed do draw_glowing_light(maze, wick.position, WICK_LIGHT_RADIUS, LIGHT_CENTER_COLOR, LIGHT_EDGE_COLOR, f32(i) * 2.3 + 5, .Flicker)
	}
}

// Draws the wicks and the Beacon's body, on top of the lights and pillars.
// A strike makes it flash white and shudder. During the defeat the body shakes, and once it has burst only a dark,
// cracked husk is left.
draw_boss :: proc(boss: Boss, player_position: rl.Vector2) {
	for wick in boss.wicks do draw_wick(wick)
	if has_boss_shattered(boss) {
		draw_beacon_husk()
		return
	}
	shake := boss_shake(boss)
	if boss.hit_flash > 0 {
		// Shudder from a strike, in a direction that changes every frame.
		t := seconds()
		shake += rl.Vector2{math.sin(t * 90), math.cos(t * 77)} * BOSS_HIT_SHAKE * boss.hit_flash / BOSS_HIT_FLASH_TIME
	}
	rlgl.PushMatrix()
	rlgl.Translatef(shake.x, shake.y, 0)
	draw_beacon_figure(boss, player_position)
	if boss.hit_flash > 0 {
		rl.DrawCircleV(BOSS_CENTER, BOSS_BODY_RADIUS, rl.Fade(rl.WHITE, 0.8 * boss.hit_flash / BOSS_HIT_FLASH_TIME))
	}
	rlgl.PopMatrix()
}

// Draws a wick as a flame on a dark base, or a cold stub once snuffed. While
// the player is in its light, a ring round the edge of the pool fills
// clockwise from the top to show how close it is to going out, and the flame
// shrinks.
draw_wick :: proc(wick: Wick) {
	if wick.snuffed {
		rl.DrawCircleV(wick.position, WICK_RADIUS, WICK_SNUFFED_COLOR)
		return
	}
	progress := wick.snuff_progress / WICK_SNUFF_TIME // 0 to 1
	rl.DrawCircleV(wick.position, WICK_RADIUS, WICK_BASE_COLOR)
	rl.DrawCircleV(wick.position, WICK_FLAME_RADIUS * (1 - 0.7 * progress), WICK_FLAME_COLOR) // the flame gutters as it goes out

	if progress > 0 {
		rl.DrawRing(wick.position, WICK_RING_INNER, WICK_RING_OUTER, 0, 360, WICK_RING_SEGMENTS, rl.Fade(WICK_RING_COLOR, WICK_RING_TRACK_ALPHA))
		end_angle := WICK_RING_START + 360 * progress
		rl.DrawRing(wick.position, WICK_RING_INNER, WICK_RING_OUTER, WICK_RING_START, end_angle, WICK_RING_SEGMENTS, WICK_RING_COLOR)
	}
}

// Draws the boss's name at the top center with one pip per wick still burning,
// which works as the boss's health bar.
draw_boss_header :: proc(boss: Boss) {
	draw_centered_text(BOSS_NAME, BOSS_HEADER_Y, BOSS_HEADER_FONT_SIZE)
	pip_y := f32(BOSS_HEADER_Y + BOSS_HEADER_FONT_SIZE + BOSS_PIP_TOP_GAP)

	if !boss.exposed {
		row_width := BOSS_WICK_COUNT * BOSS_PIP_SIZE.x + (BOSS_WICK_COUNT - 1) * BOSS_PIP_GAP
		row_x := (WINDOW_WIDTH - row_width) / 2
		for wick, i in boss.wicks {
			pip := rl.Rectangle{row_x + f32(i) * (BOSS_PIP_SIZE.x + BOSS_PIP_GAP), pip_y, BOSS_PIP_SIZE.x, BOSS_PIP_SIZE.y}
			rl.DrawRectangleRec(pip, wick.snuffed ? DASH_PIP_BACK_COLOR : WICK_FLAME_COLOR)
			rl.DrawRectangleLinesEx(pip, DASH_PIP_BORDER, BAR_BORDER_COLOR)
		}
		return
	}

	// Once exposed, the pips show the strikes it can still take instead, and
	// a line underneath says what to do.
	row_width := BOSS_HEALTH * BOSS_HEALTH_PIP_SIZE.x + (BOSS_HEALTH - 1) * BOSS_PIP_GAP
	row_x := (WINDOW_WIDTH - row_width) / 2
	for i in 0 ..< BOSS_HEALTH {
		pip := rl.Rectangle{row_x + f32(i) * (BOSS_HEALTH_PIP_SIZE.x + BOSS_PIP_GAP), pip_y, BOSS_HEALTH_PIP_SIZE.x, BOSS_HEALTH_PIP_SIZE.y}
		rl.DrawRectangleRec(pip, i < boss.health ? BOSS_EYE_COLOR : DASH_PIP_BACK_COLOR)
		rl.DrawRectangleLinesEx(pip, DASH_PIP_BORDER, BAR_BORDER_COLOR)
	}
	if !boss.defeated {
		pulse := 0.7 + 0.3 * math.sin(seconds() * 4)
		prompt_y := i32(pip_y + BOSS_HEALTH_PIP_SIZE.y) + BOSS_PROMPT_GAP
		draw_centered_text_color(BOSS_EXPOSED_PROMPT, prompt_y, BOSS_PROMPT_SIZE, rl.Fade(WICK_FLAME_COLOR, pulse))
	}
}

// Draws one pip per dash charge: full pips are filled, and the next pip to
// come back fills from left to right as it recharges in darkness.
draw_dash_pips :: proc(player: Player, stats: Run_Stats) {
	for i in 0 ..< stats.dash_charges_max {
		pip := rl.Rectangle {
			x      = COMPOSURE_BAR.x + f32(i) * (DASH_PIP_SIZE.x + DASH_PIP_GAP),
			y      = DASH_PIP_Y,
			width  = DASH_PIP_SIZE.x,
			height = DASH_PIP_SIZE.y,
		}
		fill_fraction: f32
		if i < player.dash_charges {
			fill_fraction = 1
		} else if i == player.dash_charges {
			fill_fraction = player.dash_recharge / stats.dash_recharge_time
		}
		fill := pip
		fill.width *= fill_fraction

		rl.DrawRectangleRec(pip, DASH_PIP_BACK_COLOR)
		rl.DrawRectangleRec(fill, DASH_PIP_FILL_COLOR)
		rl.DrawRectangleLinesEx(pip, DASH_PIP_BORDER, BAR_BORDER_COLOR)
	}
}

// Draws the composure bar. The fill width is the fraction of composure left,
// so the player can read their remaining safety at a glance. The bar keeps
// the same size when max composure goes up; only the fraction matters.
draw_composure_bar :: proc(composure, composure_max: f32) {
	fill := COMPOSURE_BAR
	fill.width *= composure / composure_max

	rl.DrawRectangleRec(COMPOSURE_BAR, BAR_BACK_COLOR)
	rl.DrawRectangleRec(fill, BAR_FILL_COLOR)
	rl.DrawRectangleLinesEx(COMPOSURE_BAR, COMPOSURE_BAR_BORDER, BAR_BORDER_COLOR)
}

// Dims the room and draws one card per upgrade offer, each with the key that
// picks it, its name, what it does and how many times it was already taken.
draw_upgrade_choice :: proc(game: ^Game) {
	rl.DrawRectangle(0, 0, WINDOW_WIDTH, WINDOW_HEIGHT, UPGRADE_OVERLAY_COLOR)

	count := game.upgrade_offer_count
	card_y := upgrade_card_rect(0, count).y

	title := fmt.ctprintf("Room %d cleared. Choose an upgrade.", game.room)
	draw_centered_text(title, i32(card_y) - UPGRADE_TITLE_GAP - UPGRADE_TITLE_FONT_SIZE, UPGRADE_TITLE_FONT_SIZE)
	how_to_y := i32(card_y + UPGRADE_CARD_SIZE.y) + UPGRADE_HOW_TO_GAP
	how_to: cstring = game.input.using_gamepad ? UPGRADE_HOW_TO_PAD_TEXT : UPGRADE_HOW_TO_TEXT
	draw_centered_text_color(how_to, how_to_y, UPGRADE_TEXT_FONT_SIZE, UPGRADE_TAKEN_COLOR)

	// The highlighted card follows the mouse, the arrow keys and the controller.

	for i in 0 ..< count {
		upgrade := game.upgrade_offers[i]
		info := upgrade_info[upgrade]
		card := upgrade_card_rect(i, count)
		is_hovered := i == game.upgrade_selection
		rl.DrawRectangleRec(card, is_hovered ? UPGRADE_CARD_HOVER_COLOR : UPGRADE_CARD_COLOR)
		rl.DrawRectangleLinesEx(card, UPGRADE_CARD_BORDER, is_hovered ? UPGRADE_CARD_HOVER_BORDER : UPGRADE_CARD_BORDER_COLOR)

		x := i32(card.x) + UPGRADE_CARD_PADDING
		y := i32(card.y) + UPGRADE_CARD_PADDING
		rl.DrawText(fmt.ctprintf("[%d]", i + 1), x, y, UPGRADE_KEY_FONT_SIZE, UPGRADE_CARD_BORDER_COLOR)
		y += UPGRADE_KEY_FONT_SIZE + UPGRADE_LINE_GAP
		rl.DrawText(info.name, x, y, UPGRADE_NAME_FONT_SIZE, TEXT_COLOR)
		y += UPGRADE_NAME_FONT_SIZE + UPGRADE_LINE_GAP
		rl.DrawText(info.description, x, y, UPGRADE_TEXT_FONT_SIZE, TEXT_COLOR)

		stacks := game.upgrade_stacks[upgrade]
		if stacks > 0 {
			taken: cstring
			if info.max_stacks == 0 {
				taken = fmt.ctprintf("Taken %d", stacks)
			} else {
				taken = fmt.ctprintf("Taken %d/%d", stacks, info.max_stacks)
			}
			taken_y := i32(card.y + card.height) - UPGRADE_CARD_PADDING - UPGRADE_TEXT_FONT_SIZE
			rl.DrawText(taken, x, taken_y, UPGRADE_TEXT_FONT_SIZE, UPGRADE_TAKEN_COLOR)
		}
	}
}

// Draws an end-of-run screen: a title, one line of detail, any new unlocks,
// the option to retry the room after a death, and the other two choices.
// `unlocked` names any upgrades the run unlocked, in the highlight color, or
// is "" when there were none. `gamepad` names controller buttons in the hints.
// `retry_room` is the room that can be retried after a death, or 0 when there
// is none (after a win).
draw_end_screen :: proc(title, detail, unlocked: cstring, gamepad: bool, retry_room := 0) {
	lines: i32 = unlocked == "" ? 3 : 4
	if retry_room > 0 do lines += 1
	block_height: i32 = TITLE_FONT_SIZE + lines * (END_SCREEN_LINE_GAP + DETAIL_FONT_SIZE)
	y := (WINDOW_HEIGHT - block_height) / 2

	draw_centered_text(title, y, TITLE_FONT_SIZE)
	y += TITLE_FONT_SIZE + END_SCREEN_LINE_GAP
	draw_centered_text(detail, y, DETAIL_FONT_SIZE)
	if unlocked != "" {
		y += DETAIL_FONT_SIZE + END_SCREEN_LINE_GAP
		draw_centered_text_color(unlocked, y, DETAIL_FONT_SIZE, TITLE_KEY_COLOR)
	}
	if retry_room > 0 {
		y += DETAIL_FONT_SIZE + END_SCREEN_LINE_GAP
		retry := fmt.ctprintf(gamepad ? RETRY_PAD_TEXT : RETRY_TEXT, retry_room)
		draw_centered_text_color(retry, y, DETAIL_FONT_SIZE, TITLE_KEY_COLOR)
	}
	restart: cstring = RESTART_TEXT
	if gamepad do restart = retry_room > 0 ? RESTART_AFTER_DEATH_PAD_TEXT : RESTART_PAD_TEXT
	y += DETAIL_FONT_SIZE + END_SCREEN_LINE_GAP
	draw_centered_text(restart, y, DETAIL_FONT_SIZE)
	y += DETAIL_FONT_SIZE + END_SCREEN_LINE_GAP
	draw_centered_text(gamepad ? TO_TITLE_PAD_TEXT : TO_TITLE_TEXT, y, DETAIL_FONT_SIZE)
}

// Draws one horizontally centered line. raylib draws text from its left edge,
// so the width is measured first to find where the line should start.
draw_centered_text :: proc(text: cstring, y, font_size: i32) {
	draw_centered_text_color(text, y, font_size, TEXT_COLOR)
}

draw_centered_text_color :: proc(text: cstring, y, font_size: i32, color: rl.Color) {
	x := (WINDOW_WIDTH - rl.MeasureText(text, font_size)) / 2
	rl.DrawText(text, x, y, font_size, color)
}
