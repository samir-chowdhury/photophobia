package main

import rl "vendor:raylib"

// Esc pauses and resumes. The game also pauses by itself when its window loses
// focus, so the player cannot lose health while switching to another app.
// Nothing in the room updates while paused, so every timer stops with it.
//
// The pause screen is a menu (see menu.odin for how menus work): Resume,
// Settings, Controls, Return to title and Exit game.

// --- Tunable values ---
PAUSE_TEXT          :: "PAUSED"
PAUSE_HELP_TEXT     :: "Up and Down to choose, Enter to select, Esc to resume"
PAUSE_HELP_PAD_TEXT :: "D-pad or stick to choose, A to select, B or Start to resume"

PAUSE_OVERLAY_COLOR :: rl.Color{0, 0, 0, 170}

Pause_Option :: enum {
	Resume,
	Settings,
	Controls,
	Title,
	Exit,
}

@(rodata)
pause_option_labels := [Pause_Option]cstring {
	.Resume   = "Resume",
	.Settings = "Settings",
	.Controls = "Controls",
	.Title    = "Return to title",
	.Exit     = "Exit game",
}

// Reports whether a playing game should pause this frame: Esc or the
// controller's Start, or the window losing focus.
should_pause :: proc(input: Input) -> bool {
	return .Pause in input.pressed || !rl.IsWindowFocused()
}

// Pauses the run with Resume highlighted.
pause_game :: proc(game: ^Game) {
	game.state = .Paused
	game.pause_selection = .Resume
	game.controls_open = false
}

// Esc resumes straight away. Otherwise the menu moves and picks as usual.
update_pause :: proc(game: ^Game) {
	if game.controls_open {
		update_controls_page(game)
		return
	}
	pressed := game.input.pressed
	if .Pause in pressed || .Back in pressed {
		game.state = .Playing
		game.events += {.Menu_Back}
		return
	}
	if update_menu(game, &game.pause_selection, pause_menu_top()) do choose_pause_option(game)
}

// Moves the highlight by `step` options, wrapping round at either end.
move_pause_selection :: proc(game: ^Game, step: int) {
	game.pause_selection = Pause_Option(step_menu(int(game.pause_selection), step, len(Pause_Option)))
}

// Does what the highlighted option says. Returning to the title resets the
// whole game, so the run in progress is abandoned.
choose_pause_option :: proc(game: ^Game) {
	switch game.pause_selection {
	case .Resume:
		game.state = .Playing
	case .Settings:
		open_settings(game)
	case .Controls:
		game.controls_open = true
	case .Title:
		return_to_title(game)
	case .Exit:
		game.quit_requested = true
	}
}

// The title, the options and the help line are centered on the screen as
// one block.
pause_title_y :: proc() -> i32 {
	block_height := MENU_TITLE_SIZE + MENU_TITLE_GAP + i32(menu_height(len(Pause_Option))) + MENU_HELP_GAP + MENU_HELP_SIZE
	return (WINDOW_HEIGHT - block_height) / 2
}

pause_menu_top :: proc() -> f32 {
	return f32(pause_title_y() + MENU_TITLE_SIZE + MENU_TITLE_GAP)
}

pause_option_rect :: proc(option: Pause_Option) -> rl.Rectangle {
	return menu_option_rect(pause_menu_top(), int(option))
}

// The option under a point, if any.
pause_option_at :: proc(point: rl.Vector2) -> (option: Pause_Option, found: bool) {
	index: int
	index, found = menu_option_at(point, pause_menu_top(), len(Pause_Option))
	return Pause_Option(index), found
}

// Draws the frozen room dimmed, with the menu on top. The highlighted option
// sits in a lit box; the others are dimmer.
draw_pause_screen :: proc(game: ^Game) {
	draw_room(game)
	draw_hud(game)
	rl.DrawRectangle(0, 0, WINDOW_WIDTH, WINDOW_HEIGHT, PAUSE_OVERLAY_COLOR)
	if game.controls_open {
		draw_controls_page(game.input.using_gamepad)
		return
	}

	draw_centered_text(PAUSE_TEXT, pause_title_y(), MENU_TITLE_SIZE)
	for option in Pause_Option {
		draw_menu_option(pause_option_rect(option), pause_option_labels[option], option == game.pause_selection)
	}
	draw_menu_help(game.input.using_gamepad ? PAUSE_HELP_PAD_TEXT : PAUSE_HELP_TEXT, pause_menu_top(), len(Pause_Option))
}
