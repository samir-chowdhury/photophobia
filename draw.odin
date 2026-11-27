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
TITLE_FONT_SIZE    :: 56
DETAIL_FONT_SIZE   :: 24
RESTART_TEXT       :: "Press R to start a new run"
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
UPGRADE_TITLE_FONT_SIZE :: 32
UPGRADE_KEY_FONT_SIZE   :: 24
UPGRADE_NAME_FONT_SIZE  :: 28
UPGRADE_TEXT_FONT_SIZE  :: 20

UPGRADE_OVERLAY_COLOR     :: rl.Color{0, 0, 0, 180}
UPGRADE_CARD_COLOR        :: rl.Color{22, 20, 34, 255}
UPGRADE_CARD_BORDER_COLOR :: rl.Color{170, 140, 230, 255}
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

EXIT_LOCKED_COLOR   :: rl.Color{60, 60, 75, 255}
EXIT_UNLOCKED_FILL  :: rl.Color{0, 0, 0, 255}
EXIT_UNLOCKED_COLOR :: rl.Color{170, 140, 230, 255}

BAR_BACK_COLOR   :: rl.Color{30, 30, 40, 255}
BAR_FILL_COLOR   :: rl.Color{120, 110, 160, 255}
BAR_BORDER_COLOR :: rl.Color{180, 180, 190, 255}
TEXT_COLOR       :: rl.Color{245, 245, 245, 255}

// Draws one frame, chosen by the game state. Later draws appear on top of
// earlier ones, so all lights come first, then shards, bodies and the HUD.
draw_game :: proc(game: ^Game) {
	rl.BeginDrawing()
	defer rl.EndDrawing()

	rl.ClearBackground(BACKGROUND_COLOR)
	switch game.state {
	case .Playing:
		draw_room(game)
		draw_hud(game)
	case .Choosing_Upgrade:
		// The cleared room stays visible, dimmed, behind the choices.
		draw_room(game)
		draw_upgrade_choice(game)
	case .Game_Over:
		draw_end_screen(GAME_OVER_TEXT, fmt.ctprintf("You reached room %d of %d", game.room, ROOMS_PER_RUN))
	case .Run_Won:
		draw_end_screen(RUN_WON_TEXT, fmt.ctprintf("You escaped all %d rooms", ROOMS_PER_RUN))
	}
}

// Draws everything in the room: exit, lights, shards, enemies and the player.
draw_room :: proc(game: ^Game) {
	enemies := game.enemies[:game.enemy_count]
	draw_exit(game.exit, game.shards_collected >= SHARDS_PER_ROOM)
	draw_light_zones(game.light_zones[:game.light_zone_count])
	draw_enemy_lights(enemies)
	draw_shards(game.shards[:])
	draw_enemy_bodies(enemies)
	player_color := is_dashing(game.player) ? PLAYER_DASH_COLOR : PLAYER_COLOR
	rl.DrawRectangleRec(player_rectangle(game.player), player_color)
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

// Draws the composure bar, the room and shard counts, and the dash pips.
draw_hud :: proc(game: ^Game) {
	draw_composure_bar(game.composure, game.stats.composure_max)
	text := fmt.ctprintf(
		"Room %d/%d    Shards %d/%d",
		game.room, ROOMS_PER_RUN, game.shards_collected, SHARDS_PER_ROOM,
	)
	rl.DrawText(text, HUD_TEXT_X, HUD_TEXT_Y, HUD_FONT_SIZE, TEXT_COLOR)
	draw_dash_pips(game.player, game.stats)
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
	row_width := f32(count) * UPGRADE_CARD_SIZE.x + f32(count - 1) * UPGRADE_CARD_GAP
	row_x := (WINDOW_WIDTH - row_width) / 2
	card_y := (WINDOW_HEIGHT - UPGRADE_CARD_SIZE.y) / 2

	title := fmt.ctprintf("Room %d cleared. Choose an upgrade.", game.room)
	draw_centered_text(title, i32(card_y) - UPGRADE_TITLE_GAP - UPGRADE_TITLE_FONT_SIZE, UPGRADE_TITLE_FONT_SIZE)

	for i in 0 ..< count {
		upgrade := game.upgrade_offers[i]
		info := upgrade_info[upgrade]
		card := rl.Rectangle {
			x      = row_x + f32(i) * (UPGRADE_CARD_SIZE.x + UPGRADE_CARD_GAP),
			y      = card_y,
			width  = UPGRADE_CARD_SIZE.x,
			height = UPGRADE_CARD_SIZE.y,
		}
		rl.DrawRectangleRec(card, UPGRADE_CARD_COLOR)
		rl.DrawRectangleLinesEx(card, UPGRADE_CARD_BORDER, UPGRADE_CARD_BORDER_COLOR)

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

// Draws an end-of-run screen: a title, one line of detail and the restart hint.
draw_end_screen :: proc(title, detail: cstring) {
	block_height: i32 = TITLE_FONT_SIZE + 2 * (END_SCREEN_LINE_GAP + DETAIL_FONT_SIZE)
	title_y := (WINDOW_HEIGHT - block_height) / 2
	detail_y := title_y + TITLE_FONT_SIZE + END_SCREEN_LINE_GAP
	hint_y := detail_y + DETAIL_FONT_SIZE + END_SCREEN_LINE_GAP

	draw_centered_text(title, title_y, TITLE_FONT_SIZE)
	draw_centered_text(detail, detail_y, DETAIL_FONT_SIZE)
	draw_centered_text(RESTART_TEXT, hint_y, DETAIL_FONT_SIZE)
}

// Draws one horizontally centered line. raylib draws text from its left edge,
// so the width is measured first to find where the line should start.
draw_centered_text :: proc(text: cstring, y, font_size: i32) {
	x := (WINDOW_WIDTH - rl.MeasureText(text, font_size)) / 2
	rl.DrawText(text, x, y, font_size, TEXT_COLOR)
}
