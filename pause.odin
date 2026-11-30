package main

import rl "vendor:raylib"

// Esc pauses and resumes. The game also pauses by itself when its window loses
// focus, so the player cannot lose composure while switching to another app.
// Nothing in the room updates while paused, so every timer stops with it.
//
// The pause screen is a menu: the up and down arrows (or W and S) move the
// highlight, and Enter picks the highlighted option. The mouse works too:
// pointing at an option highlights it and clicking picks it.

// --- Tunable values ---
PAUSE_KEY         :: rl.KeyboardKey.ESCAPE
PAUSE_UP_KEYS     :: [?]rl.KeyboardKey{.UP, .W}
PAUSE_DOWN_KEYS   :: [?]rl.KeyboardKey{.DOWN, .S}
PAUSE_CHOOSE_KEYS :: [?]rl.KeyboardKey{.ENTER, .KP_ENTER}
PAUSE_TEXT        :: "PAUSED"
PAUSE_HELP_TEXT   :: "Up and Down to choose, Enter to select, Esc to resume"
PAUSE_TITLE_SIZE  :: 56
PAUSE_OPTION_SIZE :: 28
PAUSE_HELP_SIZE   :: 20
PAUSE_OPTION_SIZE_BOX :: rl.Vector2{360, 48} // the highlight behind an option
PAUSE_OPTION_GAP  :: 12 // pixels between option boxes
PAUSE_TITLE_GAP   :: 36 // pixels between the title and the first option
PAUSE_HELP_GAP    :: 32 // pixels between the last option and the help line
PAUSE_BOX_BORDER  :: 2.0

PAUSE_OVERLAY_COLOR :: rl.Color{0, 0, 0, 170}

Pause_Option :: enum {
	Resume,
	Settings,
	Title,
	Exit,
}

@(rodata)
pause_option_labels := [Pause_Option]cstring {
	.Resume   = "Resume",
	.Settings = "Settings",
	.Title    = "Return to title",
	.Exit     = "Exit game",
}

// Reports whether a playing game should pause this frame.
should_pause :: proc() -> bool {
	return rl.IsKeyPressed(PAUSE_KEY) || !rl.IsWindowFocused()
}

// Pauses the run with Resume highlighted.
pause_game :: proc(game: ^Game) {
	game.state = .Paused
	game.pause_selection = .Resume
}

// Esc resumes straight away. Otherwise the arrows move the highlight, which
// wraps round from the last option to the first, and Enter or a click picks.
update_pause :: proc(game: ^Game) {
	if rl.IsKeyPressed(PAUSE_KEY) {
		game.state = .Playing
		return
	}
	up_keys, down_keys, choose_keys := PAUSE_UP_KEYS, PAUSE_DOWN_KEYS, PAUSE_CHOOSE_KEYS
	if any_key_pressed(up_keys[:]) do move_pause_selection(game, -1)
	if any_key_pressed(down_keys[:]) do move_pause_selection(game, 1)

	hovered, on_option := pause_option_at(rl.GetMousePosition())
	if on_option && rl.GetMouseDelta() != {} do game.pause_selection = hovered

	if any_key_pressed(choose_keys[:]) {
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
	case .Title:
		game^ = Game{} // the zero Game_State is .Title
	case .Exit:
		game.quit_requested = true
	}
}

any_key_pressed :: proc(keys: []rl.KeyboardKey) -> bool {
	for key in keys {
		if rl.IsKeyPressed(key) do return true
	}
	return false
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
	draw_centered_text_color(PAUSE_HELP_TEXT, help_y, PAUSE_HELP_SIZE, TITLE_DIM_TEXT_COLOR)
}
