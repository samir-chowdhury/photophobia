package main

import "core:fmt"
import rl "vendor:raylib"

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

BACKGROUND_COLOR    :: rl.Color{8, 8, 14, 255}
PLAYER_COLOR        :: rl.Color{120, 110, 160, 255}
PLAYER_DASH_COLOR   :: rl.Color{200, 190, 240, 255} // brighter while dashing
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
ENEMY_BODY_COLOR         :: rl.Color{35, 22, 18, 255}
ENEMY_OUTLINE_WANDER     :: rl.Color{200, 150, 90, 255}
ENEMY_OUTLINE_CHASE      :: rl.Color{230, 60, 50, 255}
ENEMY_OUTLINE_THICKNESS  :: 3.0
ENEMY_ALERT_TEXT         :: "!"
ENEMY_ALERT_FONT_SIZE    :: 24
ENEMY_ALERT_GAP          :: 6 // pixels between the body and the "!"

// Shades are nearly as dark as the room, so a faint violet haze shows where
// they are, and their eyes turn red while they hunt.
SHADE_AURA_RADIUS       :: 32.0
SHADE_AURA_COLOR        :: rl.Color{90, 50, 150, 120}
SHADE_AURA_EDGE_COLOR   :: rl.Color{90, 50, 150, 0}
SHADE_BODY_COLOR        :: rl.Color{14, 8, 24, 255}
SHADE_OUTLINE_COLOR     :: rl.Color{120, 90, 180, 255}
SHADE_WOUNDED_OUTLINE   :: rl.Color{70, 55, 100, 255} // after the first strike
SHADE_OUTLINE_THICKNESS :: 2.0
SHADE_EYE_RADIUS        :: 2.5
SHADE_EYE_SPACING       :: 5.0 // pixels from the center line to each eye
SHADE_EYE_LOOK          :: 4.0 // pixels the eyes shift towards where the shade is going
SHADE_EYE_HUNT_COLOR    :: rl.Color{240, 80, 130, 255}
SHADE_EYE_IDLE_COLOR    :: rl.Color{150, 120, 190, 255}

// The swing sweeps across its arc for the first part of the animation, then
// fades out.
SWING_SWEEP_PART   :: 0.6 // fraction of ATTACK_DURATION spent sweeping
SWING_INNER_GAP    :: 4.0 // pixels between the player's square and the arc
SWING_EDGE_DEGREES :: 12.0 // width of the bright leading edge
SWING_SEGMENTS     :: 24
SWING_COLOR        :: rl.Color{200, 190, 240, 110}
SWING_EDGE_COLOR   :: rl.Color{240, 235, 255, 230}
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

WICK_FLAME_RADIUS  :: 6.0
WICK_RING_INNER    :: WICK_RADIUS + 3
WICK_RING_OUTER    :: WICK_RADIUS + 7
WICK_RING_START    :: -90.0 // top of the circle, in raylib's clockwise degrees
WICK_RING_SEGMENTS :: 32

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

// Draws one frame, chosen by the game state. Later draws appear on top of
// earlier ones, so all lights come first, then shards, bodies, particles, the
// light glow and the HUD, with any fade covering everything.
draw_game :: proc(game: ^Game, effects: ^Effects, hints: ^Hints) {
	rl.BeginDrawing()
	defer rl.EndDrawing()

	rl.ClearBackground(BACKGROUND_COLOR)
	switch game.state {
	case .Title:
		draw_title_screen(rl.GetTime())
	case .Playing:
		draw_room(game)
		draw_particles(effects)
		draw_glow(effects)
		draw_hud(game)
		draw_hint(hints)
	case .Paused:
		draw_pause_screen(game)
	case .Choosing_Upgrade:
		// The cleared room stays visible, dimmed, behind the choices.
		draw_room(game)
		draw_particles(effects)
		draw_upgrade_choice(game)
	case .Game_Over:
		draw_end_screen(GAME_OVER_TEXT, fmt.ctprintf("You reached room %d of %d", game.room, ROOMS_PER_RUN))
	case .Run_Won:
		draw_end_screen(RUN_WON_TEXT, RUN_WON_DETAIL)
	}
	draw_fade(effects)
}

// Draws everything in the room: exit, lights, shards, enemies, shades and the player,
// or the Beacon's arena in the boss room.
draw_room :: proc(game: ^Game) {
	if is_boss_room(game) {
		draw_boss(game.boss)
	} else {
		enemies := game.enemies[:game.enemy_count]
		draw_exit(game.exit, game.shards_collected >= SHARDS_PER_ROOM)
		draw_light_zones(game.light_zones[:game.light_zone_count])
		draw_enemy_lights(enemies)
		draw_shards(game.shards[:])
		draw_enemy_bodies(enemies)
	}
	draw_shades(game.shades[:game.shade_count], game.player.position)
	draw_player(game.player)
}

// Draws the player's square, blinking while they cannot be hurt again, and
// the swing on top of it.
draw_player :: proc(player: Player) {
	color := is_dashing(player) ? PLAYER_DASH_COLOR : PLAYER_COLOR
	if player.hurt_time > 0 && int(player.hurt_time * PLAYER_HURT_BLINK) % 2 == 0 {
		color = rl.Fade(color, PLAYER_HURT_ALPHA)
	}
	rl.DrawRectangleRec(player_rectangle(player), color)
	draw_swing(player)
}

// Draws the swing as part of a ring around the player, growing from one side
// of the arc to the other with a bright leading edge.
draw_swing :: proc(player: Player) {
	if !is_attacking(player) do return
	progress := 1 - player.attack_time_left / ATTACK_DURATION // 0 to 1
	sweep := min(1, progress / SWING_SWEEP_PART)
	alpha := progress < SWING_SWEEP_PART ? 1 : (1 - progress) / (1 - SWING_SWEEP_PART)

	start := direction_angle(player.attack_direction) - ATTACK_HALF_ARC
	end := start + 2 * ATTACK_HALF_ARC * sweep
	inner: f32 = PLAYER_SIZE / 2 + SWING_INNER_GAP
	rl.DrawRing(player.position, inner, ATTACK_RANGE, start, end, SWING_SEGMENTS, rl.Fade(SWING_COLOR, alpha))
	edge_start := max(start, end - SWING_EDGE_DEGREES)
	rl.DrawRing(player.position, inner, ATTACK_RANGE, edge_start, end, 4, rl.Fade(SWING_EDGE_COLOR, alpha))
}

// Draws each living shade as a dark body in a violet haze, with two eyes
// looking towards the player while it hunts.
draw_shades :: proc(shades: []Shade, player_position: rl.Vector2) {
	for shade in shades {
		if !is_shade_alive(shade) do continue
		rl.DrawCircleGradient(shade.position, SHADE_AURA_RADIUS, SHADE_AURA_COLOR, SHADE_AURA_EDGE_COLOR)

		outline := shade.health < SHADE_HEALTH ? SHADE_WOUNDED_OUTLINE : SHADE_OUTLINE_COLOR
		body := shade.flash_time > 0 ? rl.WHITE : SHADE_BODY_COLOR
		rl.DrawCircleV(shade.position, SHADE_RADIUS, outline)
		rl.DrawCircleV(shade.position, SHADE_RADIUS - SHADE_OUTLINE_THICKNESS, body)

		target := shade.hunting ? player_position : shade.wander_target
		look := rl.Vector2Normalize(target - shade.position)
		side := rl.Vector2{-look.y, look.x} // at right angles to `look`
		eyes_center := shade.position + look * SHADE_EYE_LOOK
		eye_color := shade.hunting ? SHADE_EYE_HUNT_COLOR : SHADE_EYE_IDLE_COLOR
		rl.DrawCircleV(eyes_center + side * SHADE_EYE_SPACING, SHADE_EYE_RADIUS, eye_color)
		rl.DrawCircleV(eyes_center - side * SHADE_EYE_SPACING, SHADE_EYE_RADIUS, eye_color)
	}
}

// Draws each light as a gradient from a bright center to a faint edge, which
// looks soft while still showing exactly where the light reaches.
draw_light_zones :: proc(zones: []Light_Zone) {
	for zone in zones {
		rl.DrawCircleGradient(zone.center, zone.radius, LIGHT_CENTER_COLOR, LIGHT_EDGE_COLOR)
	}
}

draw_enemy_lights :: proc(enemies: []Enemy) {
	for enemy in enemies {
		rl.DrawCircleGradient(enemy.position, ENEMY_LIGHT_RADIUS, ENEMY_LIGHT_CENTER_COLOR, ENEMY_LIGHT_EDGE_COLOR)
	}
}

// Draws each enemy as a dark circle. The outline turns red and a "!" appears
// while it is chasing, so the player knows they have been seen.
draw_enemy_bodies :: proc(enemies: []Enemy) {
	for enemy in enemies {
		chasing := enemy.state == .Chase
		outline := chasing ? ENEMY_OUTLINE_CHASE : ENEMY_OUTLINE_WANDER

		rl.DrawCircleV(enemy.position, ENEMY_RADIUS, outline)
		rl.DrawCircleV(enemy.position, ENEMY_RADIUS - ENEMY_OUTLINE_THICKNESS, ENEMY_BODY_COLOR)

		if chasing {
			text_width := rl.MeasureText(ENEMY_ALERT_TEXT, ENEMY_ALERT_FONT_SIZE)
			x := i32(enemy.position.x) - text_width / 2
			y := i32(enemy.position.y - ENEMY_RADIUS) - ENEMY_ALERT_GAP - ENEMY_ALERT_FONT_SIZE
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

// Draws the Beacon's arena. Order matters: lights first, then the beams over
// them, then the wicks and the Beacon's body on top so they stay readable.
draw_boss :: proc(boss: Boss) {
	rl.DrawCircleGradient(BOSS_CENTER, BOSS_CORE_LIGHT_RADIUS, BOSS_LIGHT_CENTER_COLOR, BOSS_LIGHT_EDGE_COLOR)
	for wick in boss.wicks {
		if !wick.snuffed do rl.DrawCircleGradient(wick.position, WICK_LIGHT_RADIUS, LIGHT_CENTER_COLOR, LIGHT_EDGE_COLOR)
	}

	// Each beam is a wide faint slice with a narrower, brighter slice inside it.
	for i in 0 ..< boss_beam_count(boss) {
		angle := boss_beam_angle(boss, i)
		half := f32(BOSS_BEAM_HALF_WIDTH)
		rl.DrawCircleSector(BOSS_CENTER, BOSS_BEAM_LENGTH, angle - half, angle + half, BOSS_BEAM_SEGMENTS, BOSS_BEAM_COLOR)
		rl.DrawCircleSector(BOSS_CENTER, BOSS_BEAM_LENGTH, angle - half / 2, angle + half / 2, BOSS_BEAM_SEGMENTS, BOSS_BEAM_CORE_COLOR)
	}

	for wick in boss.wicks do draw_wick(wick)

	rl.DrawCircleV(BOSS_CENTER, BOSS_BODY_RADIUS, BOSS_BODY_OUTLINE_COLOR)
	rl.DrawCircleV(BOSS_CENTER, BOSS_BODY_RADIUS - BOSS_BODY_OUTLINE, BOSS_BODY_COLOR)
	// The eye shrinks and dims as wicks go out, so the boss looks weaker.
	burning := f32(BOSS_WICK_COUNT - boss.wicks_snuffed) / BOSS_WICK_COUNT
	eye_radius := BOSS_EYE_MIN_RADIUS + (BOSS_EYE_RADIUS - BOSS_EYE_MIN_RADIUS) * burning
	eye_color := rl.ColorLerp(BOSS_EYE_DIM_COLOR, BOSS_EYE_COLOR, burning)
	rl.DrawCircleV(BOSS_CENTER, eye_radius, eye_color)
}

// Draws a wick as a flame on a dark base, or a cold stub once snuffed. While
// the player stands on it, a ring fills clockwise from the top to show how
// close it is to going out.
draw_wick :: proc(wick: Wick) {
	if wick.snuffed {
		rl.DrawCircleV(wick.position, WICK_RADIUS, WICK_SNUFFED_COLOR)
		return
	}
	rl.DrawCircleV(wick.position, WICK_RADIUS, WICK_BASE_COLOR)
	rl.DrawCircleV(wick.position, WICK_FLAME_RADIUS, WICK_FLAME_COLOR)

	if wick.snuff_progress > 0 {
		end_angle := WICK_RING_START + 360 * wick.snuff_progress / WICK_SNUFF_TIME
		rl.DrawRing(wick.position, WICK_RING_INNER, WICK_RING_OUTER, WICK_RING_START, end_angle, WICK_RING_SEGMENTS, WICK_RING_COLOR)
	}
}

// Draws the boss's name at the top center with one pip per wick still burning,
// which works as the boss's health bar.
draw_boss_header :: proc(boss: Boss) {
	draw_centered_text(BOSS_NAME, BOSS_HEADER_Y, BOSS_HEADER_FONT_SIZE)

	row_width := BOSS_WICK_COUNT * BOSS_PIP_SIZE.x + (BOSS_WICK_COUNT - 1) * BOSS_PIP_GAP
	row_x := (WINDOW_WIDTH - row_width) / 2
	pip_y := f32(BOSS_HEADER_Y + BOSS_HEADER_FONT_SIZE + BOSS_PIP_TOP_GAP)
	for wick, i in boss.wicks {
		pip := rl.Rectangle{row_x + f32(i) * (BOSS_PIP_SIZE.x + BOSS_PIP_GAP), pip_y, BOSS_PIP_SIZE.x, BOSS_PIP_SIZE.y}
		rl.DrawRectangleRec(pip, wick.snuffed ? DASH_PIP_BACK_COLOR : WICK_FLAME_COLOR)
		rl.DrawRectangleLinesEx(pip, DASH_PIP_BORDER, BAR_BORDER_COLOR)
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
	draw_centered_text_color(UPGRADE_HOW_TO_TEXT, how_to_y, UPGRADE_TEXT_FONT_SIZE, UPGRADE_TAKEN_COLOR)

	// The card under the mouse is highlighted, which shows it can be clicked.
	hovered := upgrade_card_at(rl.GetMousePosition(), count)

	for i in 0 ..< count {
		upgrade := game.upgrade_offers[i]
		info := upgrade_info[upgrade]
		card := upgrade_card_rect(i, count)
		is_hovered := i == hovered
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

// Draws an end-of-run screen: a title, one line of detail and the two hints.
draw_end_screen :: proc(title, detail: cstring) {
	block_height: i32 = TITLE_FONT_SIZE + 3 * (END_SCREEN_LINE_GAP + DETAIL_FONT_SIZE)
	title_y := (WINDOW_HEIGHT - block_height) / 2
	detail_y := title_y + TITLE_FONT_SIZE + END_SCREEN_LINE_GAP
	restart_y := detail_y + DETAIL_FONT_SIZE + END_SCREEN_LINE_GAP
	to_title_y := restart_y + DETAIL_FONT_SIZE + END_SCREEN_LINE_GAP

	draw_centered_text(title, title_y, TITLE_FONT_SIZE)
	draw_centered_text(detail, detail_y, DETAIL_FONT_SIZE)
	draw_centered_text(RESTART_TEXT, restart_y, DETAIL_FONT_SIZE)
	draw_centered_text(TO_TITLE_TEXT, to_title_y, DETAIL_FONT_SIZE)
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
