package main

import "core:fmt"
import "core:math"
import rl "vendor:raylib"

// The screen the game opens on: the name, how to play, and a menu (see
// menu.odin for how menus work) to start a run, see the leaderboard or the
// controls, change the settings or exit. Esc also quits from here.

// --- Tunable values ---
TITLE_TEXT    :: "PHOTOPHOBIA"
TITLE_TAGLINE :: "A place where light causes pain, and darkness brings solace."
TITLE_RULE_LIGHT :: "Light drains your health. Darkness restores it."
// %d is filled in with ROOMS_PER_RUN, so the text follows the constant.
TITLE_RULE_GOAL  :: "Collect the shards hidden in the light to open the exit. Survive %d rooms."
TITLE_HELP_TEXT     :: "Up and Down to choose, Enter to select, Esc to quit"
TITLE_HELP_PAD_TEXT :: "D-pad or stick to choose, A to select"
TITLE_CREDIT        :: "- by Samir"

TITLE_Y               :: 40
TITLE_NAME_SIZE       :: 80
TITLE_TAGLINE_GAP     :: 16
TITLE_TAGLINE_SIZE    :: 24
TITLE_RULES_GAP       :: 28
TITLE_RULES_SIZE      :: 20
TITLE_LINE_GAP        :: 10
TITLE_MENU_GAP        :: 24 // pixels between the rules and the menu
TITLE_PROGRESS_Y      :: 676
TITLE_PROGRESS_SIZE   :: 18
TITLE_CREDIT_SIZE     :: 24
TITLE_CREDIT_MARGIN   :: 20 // pixels from the bottom right corner

// The light behind the title grows and shrinks slowly, like breathing.
TITLE_LIGHT_CENTER     :: rl.Vector2{WINDOW_WIDTH / 2, TITLE_Y + TITLE_NAME_SIZE / 2}
TITLE_LIGHT_RADIUS     :: 260.0
TITLE_LIGHT_BREATH     :: 30.0 // pixels the radius grows and shrinks by
TITLE_LIGHT_PERIOD     :: 6.0  // seconds per breath

TITLE_LIGHT_CENTER_COLOR :: rl.Color{255, 244, 200, 70}
TITLE_LIGHT_EDGE_COLOR   :: rl.Color{255, 220, 140, 0}
TITLE_KEY_COLOR          :: rl.Color{170, 140, 230, 255}
TITLE_DIM_TEXT_COLOR     :: rl.Color{170, 170, 185, 255}

Title_Option :: enum {
	Start,
	Tutorial,
	Leaderboard,
	Controls,
	Settings,
	Exit,
}

@(rodata)
title_option_labels := [Title_Option]cstring {
	.Start       = "Start run",
	.Tutorial    = "Tutorial",
	.Leaderboard = "Leaderboard",
	.Controls    = "Controls",
	.Settings    = "Settings",
	.Exit        = "Exit game",
}

// Moves through the menu and does what the picked option says, or closes the
// controls page or the leaderboard.
update_title :: proc(game: ^Game) {
	if game.controls_open {
		update_controls_page(game)
		return
	}
	if game.leaderboard_open {
		update_leaderboard_page(game)
		return
	}
	if !update_menu(game, &game.title_selection, title_menu_top()) do return
	switch game.title_selection {
	case .Start:
		start_run_or_tutorial(game) // the tutorial comes first until it has been finished
	case .Tutorial:
		start_tutorial(game)
	case .Leaderboard:
		open_leaderboard(game)
	case .Controls:
		game.controls_open = true
	case .Settings:
		open_settings(game)
	case .Exit:
		game.quit_requested = true
	}
}

// Where the menu's first box starts: below the name, the tagline and the two
// rules.
title_menu_top :: proc() -> f32 {
	rules_y := TITLE_Y + TITLE_NAME_SIZE + TITLE_TAGLINE_GAP + TITLE_TAGLINE_SIZE + TITLE_RULES_GAP
	return f32(rules_y + 2 * TITLE_RULES_SIZE + TITLE_LINE_GAP + TITLE_MENU_GAP)
}

title_option_rect :: proc(option: Title_Option) -> rl.Rectangle {
	return menu_option_rect(title_menu_top(), int(option))
}

// Draws the title screen, or the controls page when it is open. `time` is
// seconds since the game started and drives the breathing light.
// `gamepad` shows the controller's buttons instead of the keys.
draw_title_screen :: proc(game: ^Game, time: f64) {
	gamepad := game.input.using_gamepad
	if game.controls_open {
		draw_controls_page(gamepad)
		return
	}
	if game.leaderboard_open {
		draw_leaderboard_page(&game.leaderboard, 0, game.leaderboard_scroll, gamepad)
		return
	}

	breath := f32(math.sin(2 * math.PI * time / TITLE_LIGHT_PERIOD))
	radius := TITLE_LIGHT_RADIUS + TITLE_LIGHT_BREATH * breath
	rl.DrawCircleGradient(TITLE_LIGHT_CENTER, radius, TITLE_LIGHT_CENTER_COLOR, TITLE_LIGHT_EDGE_COLOR)

	y: i32 = TITLE_Y
	draw_centered_text(TITLE_TEXT, y, TITLE_NAME_SIZE)
	y += TITLE_NAME_SIZE + TITLE_TAGLINE_GAP
	draw_centered_text_color(TITLE_TAGLINE, y, TITLE_TAGLINE_SIZE, TITLE_DIM_TEXT_COLOR)

	y += TITLE_TAGLINE_SIZE + TITLE_RULES_GAP
	rules := [2]cstring{TITLE_RULE_LIGHT, fmt.ctprintf(TITLE_RULE_GOAL, ROOMS_PER_RUN)}
	for line in rules {
		draw_centered_text(line, y, TITLE_RULES_SIZE)
		y += TITLE_RULES_SIZE + TITLE_LINE_GAP
	}

	for option in Title_Option {
		draw_menu_option(title_option_rect(option), title_option_labels[option], option == game.title_selection)
	}
	draw_menu_help(gamepad ? TITLE_HELP_PAD_TEXT : TITLE_HELP_TEXT, title_menu_top(), len(Title_Option))

	// Progress across runs, once there has been one.
	draw_centered_text_color(progress_summary(game.progress), TITLE_PROGRESS_Y, TITLE_PROGRESS_SIZE, TITLE_DIM_TEXT_COLOR)

	// The credit, tucked in the bottom right corner.
	credit_x := WINDOW_WIDTH - TITLE_CREDIT_MARGIN - rl.MeasureText(TITLE_CREDIT, TITLE_CREDIT_SIZE)
	rl.DrawText(TITLE_CREDIT, credit_x, WINDOW_HEIGHT - TITLE_CREDIT_MARGIN - TITLE_CREDIT_SIZE, TITLE_CREDIT_SIZE, TITLE_DIM_TEXT_COLOR)
}
