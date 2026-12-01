package main

import rl "vendor:raylib"

// Esc pauses and resumes. The game also pauses by itself when its window loses
// focus, so the player cannot lose composure while switching to another app.
// Nothing in the room updates while paused, so every timer stops with it.
//
// The pause screen is a menu: the up and down arrows (or W and S) move the
// highlight, and Enter picks the highlighted option. The mouse works too:
// pointing at an option highlights it and clicking picks it.
//
// Controls opens a page listing every key (or every controller button, while
// the player is using a controller) over the frozen room. Esc, Enter or a
// click (B or A on a controller) goes back to the menu.

// --- Tunable values ---
PAUSE_TEXT        :: "PAUSED"
PAUSE_HELP_TEXT   :: "Up and Down to choose, Enter to select, Esc to resume"
PAUSE_HELP_PAD_TEXT :: "D-pad or stick to choose, A to select, B or Start to resume"
PAUSE_TITLE_SIZE  :: 56
PAUSE_OPTION_SIZE :: 28
PAUSE_HELP_SIZE   :: 20
PAUSE_OPTION_SIZE_BOX :: rl.Vector2{360, 48} // the highlight behind an option
PAUSE_OPTION_GAP  :: 12 // pixels between option boxes
PAUSE_TITLE_GAP   :: 36 // pixels between the title and the first option
PAUSE_HELP_GAP    :: 32 // pixels between the last option and the help line
PAUSE_BOX_BORDER  :: 2.0

PAUSE_OVERLAY_COLOR :: rl.Color{0, 0, 0, 170}

CONTROLS_TITLE_TEXT    :: "CONTROLS"
CONTROLS_HELP_TEXT     :: "Esc, Enter or click to go back"
CONTROLS_HELP_PAD_TEXT :: "B or A to go back"
CONTROLS_SIZE          :: 24
CONTROLS_LINE_GAP      :: 12 // pixels between rows
CONTROLS_COLUMN_GAP    :: 28 // pixels between a key and what it does

// Every control while playing, shown from the pause menu.
PAUSE_CONTROLS :: [?][2]cstring {
	{"WASD", "Move"},
	{"Space", "Dash (passes through shades and moths)"},
	{"J or left click", "Strike (the mouse aims)"},
	{"1  2  3 or arrows, Enter", "Choose an upgrade"},
	{"Esc", "Pause, or go back"},
	{"F11", "Fullscreen"},
}
PAUSE_PAD_CONTROLS :: [?][2]cstring {
	{"Left stick or D-pad", "Move"},
	{"A, LB or LT", "Dash (passes through shades and moths)"},
	{"X, RB or RT", "Strike"},
	{"Right stick", "Aim the strike"},
	{"D-pad, A", "Choose an upgrade"},
	{"Start", "Pause"},
	{"B", "Go back"},
}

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

// Esc resumes straight away. Otherwise the arrows move the highlight, which
// wraps round from the last option to the first, and Enter or a click picks.
update_pause :: proc(game: ^Game) {
	pressed := game.input.pressed
	if game.controls_open {
		if .Pause in pressed || .Back in pressed || .Confirm in pressed || rl.IsMouseButtonPressed(.LEFT) {
			game.controls_open = false
		}
		return
	}
	if .Pause in pressed || .Back in pressed {
		game.state = .Playing
		return
	}
	if .Up in pressed do move_pause_selection(game, -1)
	if .Down in pressed do move_pause_selection(game, 1)

	hovered, on_option := pause_option_at(rl.GetMousePosition())
	if on_option && rl.GetMouseDelta() != {} do game.pause_selection = hovered

	if .Confirm in pressed {
		choose_pause_option(game)
	} else if on_option && rl.IsMouseButtonPressed(.LEFT) {
		game.pause_selection = hovered
		choose_pause_option(game)
	}
}

// Moves the highlight by `step` options, wrapping round at either end.
move_pause_selection :: proc(game: ^Game, step: int) {
	count := len(Pause_Option)
	game.pause_selection = Pause_Option((int(game.pause_selection) + step + count) % count)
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

// Where each option's box sits, with the title above and the help line below,
// the whole block centered on the screen.
pause_title_y :: proc() -> i32 {
	options_height := len(Pause_Option) * int(PAUSE_OPTION_SIZE_BOX.y) + (len(Pause_Option) - 1) * PAUSE_OPTION_GAP
	block_height := PAUSE_TITLE_SIZE + PAUSE_TITLE_GAP + options_height + PAUSE_HELP_GAP + PAUSE_HELP_SIZE
	return i32((WINDOW_HEIGHT - block_height) / 2)
}

pause_option_rect :: proc(option: Pause_Option) -> rl.Rectangle {
	top := f32(pause_title_y() + PAUSE_TITLE_SIZE + PAUSE_TITLE_GAP)
	return {
		x      = (WINDOW_WIDTH - PAUSE_OPTION_SIZE_BOX.x) / 2,
		y      = top + f32(option) * (PAUSE_OPTION_SIZE_BOX.y + PAUSE_OPTION_GAP),
		width  = PAUSE_OPTION_SIZE_BOX.x,
		height = PAUSE_OPTION_SIZE_BOX.y,
	}
}

// The option under a point, if any.
pause_option_at :: proc(point: rl.Vector2) -> (option: Pause_Option, found: bool) {
	for candidate in Pause_Option {
		if rl.CheckCollisionPointRec(point, pause_option_rect(candidate)) do return candidate, true
	}
	return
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

	draw_centered_text(PAUSE_TEXT, pause_title_y(), PAUSE_TITLE_SIZE)
	last: rl.Rectangle
	for option in Pause_Option {
		box := pause_option_rect(option)
		text_y := i32(box.y + (box.height - PAUSE_OPTION_SIZE) / 2)
		if option == game.pause_selection {
			rl.DrawRectangleRec(box, UPGRADE_CARD_HOVER_COLOR)
			rl.DrawRectangleLinesEx(box, PAUSE_BOX_BORDER, UPGRADE_CARD_HOVER_BORDER)
			draw_centered_text(pause_option_labels[option], text_y, PAUSE_OPTION_SIZE)
		} else {
			draw_centered_text_color(pause_option_labels[option], text_y, PAUSE_OPTION_SIZE, TITLE_DIM_TEXT_COLOR)
		}
		last = box
	}
	help_y := i32(last.y + last.height) + PAUSE_HELP_GAP
	help: cstring = game.input.using_gamepad ? PAUSE_HELP_PAD_TEXT : PAUSE_HELP_TEXT
	draw_centered_text_color(help, help_y, PAUSE_HELP_SIZE, TITLE_DIM_TEXT_COLOR)
}

// The list of controls, centered on the screen with its title above and how
// to go back below.
draw_controls_page :: proc(gamepad: bool) {
	keyboard := PAUSE_CONTROLS
	pad := PAUSE_PAD_CONTROLS
	controls := gamepad ? pad[:] : keyboard[:]
	rows_height := len(controls) * (CONTROLS_SIZE + CONTROLS_LINE_GAP) - CONTROLS_LINE_GAP
	block_height := PAUSE_TITLE_SIZE + PAUSE_TITLE_GAP + rows_height + PAUSE_HELP_GAP + PAUSE_HELP_SIZE
	y := i32((WINDOW_HEIGHT - block_height) / 2)

	draw_centered_text(CONTROLS_TITLE_TEXT, y, PAUSE_TITLE_SIZE)
	y += PAUSE_TITLE_SIZE + PAUSE_TITLE_GAP
	y = draw_control_rows(controls, y, CONTROLS_SIZE, CONTROLS_LINE_GAP, CONTROLS_COLUMN_GAP)
	y += PAUSE_HELP_GAP - CONTROLS_LINE_GAP
	draw_centered_text_color(gamepad ? CONTROLS_HELP_PAD_TEXT : CONTROLS_HELP_TEXT, y, PAUSE_HELP_SIZE, TITLE_DIM_TEXT_COLOR)
}
