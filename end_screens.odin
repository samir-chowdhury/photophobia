package main

import "core:fmt"
import rl "vendor:raylib"

// The two screens that end a run, both menus like the pause screen (see
// menu.odin for how menus work). Each shows a title, a line about the run, any
// upgrades the run unlocked, then its options:
//
// - Death: the room where the player died stays on screen, dimmed. Retry the
//   room, New run, Return to title or Exit game. Retry is highlighted first,
//   so Enter (A) retries straight away.
// - Win: on the dark. New run, Return to title or Exit game.
//
// Esc does nothing on either, so a player pressing it just as the run ends
// does not quit the game by accident.

// --- Tunable values ---
DEATH_TEXT        :: "You saw too much"
DEATH_DETAIL_TEXT :: "You reached room %d of %d"
DEATH_RETRY_TEXT  :: "Retry room %d"
WIN_TEXT          :: "The dark takes you in"
WIN_DETAIL_TEXT   :: "The Hollow is gone, and every light with it"

END_HELP_TEXT     :: "Up and Down to choose, Enter to select"
END_HELP_PAD_TEXT :: "D-pad or stick to choose, A to select"
END_DETAIL_SIZE   :: 24
END_DETAIL_GAP    :: 12 // pixels between the lines under the title

DEATH_OVERLAY_COLOR :: rl.Color{0, 0, 0, 190}

Death_Option :: enum {
	Retry,
	New_Run,
	Title,
	Exit,
}

@(rodata)
death_option_labels := [Death_Option]cstring {
	.Retry   = DEATH_RETRY_TEXT, // filled in with the room when drawn
	.New_Run = "New run",
	.Title   = "Return to title",
	.Exit    = "Exit game",
}

Win_Option :: enum {
	New_Run,
	Title,
	Exit,
}

@(rodata)
win_option_labels := [Win_Option]cstring {
	.New_Run = "New run",
	.Title   = "Return to title",
	.Exit    = "Exit game",
}

// Ends the run in a death, with Retry highlighted.
die :: proc(game: ^Game) {
	game.state = .Game_Over
	game.events += {.Game_Over}
	game.death_selection = .Retry
}

// Ends the run in a win, with New run highlighted.
win_run :: proc(game: ^Game) {
	game.state = .Run_Won
	game.events += {.Run_Won}
	game.win_selection = .New_Run
}

update_death_screen :: proc(game: ^Game) {
	if update_menu(game, &game.death_selection, end_menu_top(game, len(Death_Option))) do choose_death_option(game)
}

update_win_screen :: proc(game: ^Game) {
	if update_menu(game, &game.win_selection, end_menu_top(game, len(Win_Option))) do choose_win_option(game)
}

choose_death_option :: proc(game: ^Game) {
	switch game.death_selection {
	case .Retry:   retry_room(game)
	case .New_Run: start_run(game)
	case .Title:   return_to_title(game)
	case .Exit:    game.quit_requested = true
	}
}

choose_win_option :: proc(game: ^Game) {
	switch game.win_selection {
	case .New_Run: start_run(game)
	case .Title:   return_to_title(game)
	case .Exit:    game.quit_requested = true
	}
}

// --- Layout ---

// The height of the lines under the title: one about the run, and one more
// naming any new unlocks.
end_details_height :: proc(game: ^Game) -> i32 {
	lines: i32 = game.newly_unlocked == {} ? 1 : 2
	return lines * END_DETAIL_SIZE + (lines - 1) * END_DETAIL_GAP
}

// The title, the lines under it, the `count` options and the help line are
// centered on the screen as one block.
end_title_y :: proc(game: ^Game, count: int) -> i32 {
	block_height := MENU_TITLE_SIZE + MENU_TITLE_GAP + end_details_height(game) + MENU_TITLE_GAP + i32(menu_height(count)) + MENU_HELP_GAP + MENU_HELP_SIZE
	return (WINDOW_HEIGHT - block_height) / 2
}

end_menu_top :: proc(game: ^Game, count: int) -> f32 {
	return f32(end_title_y(game, count) + MENU_TITLE_SIZE + MENU_TITLE_GAP + end_details_height(game) + MENU_TITLE_GAP)
}

// --- Drawing ---

// Draws the room where the player died, dimmed, with the menu on top.
draw_death_screen :: proc(game: ^Game, effects: ^Effects) {
	draw_room(game, effects)
	rl.DrawRectangle(0, 0, WINDOW_WIDTH, WINDOW_HEIGHT, DEATH_OVERLAY_COLOR)
	draw_end_header(game, DEATH_TEXT, fmt.ctprintf(DEATH_DETAIL_TEXT, game.room, ROOMS_PER_RUN), len(Death_Option))

	top := end_menu_top(game, len(Death_Option))
	for option in Death_Option {
		label := death_option_labels[option]
		if option == .Retry do label = fmt.ctprintf(DEATH_RETRY_TEXT, game.room)
		draw_menu_option(menu_option_rect(top, int(option)), label, option == game.death_selection)
	}
	draw_end_help(game, top, len(Death_Option))
}

draw_win_screen :: proc(game: ^Game) {
	draw_end_header(game, WIN_TEXT, WIN_DETAIL_TEXT, len(Win_Option))

	top := end_menu_top(game, len(Win_Option))
	for option in Win_Option {
		draw_menu_option(menu_option_rect(top, int(option)), win_option_labels[option], option == game.win_selection)
	}
	draw_end_help(game, top, len(Win_Option))
}

// Draws the title, the line about the run and any new unlocks, for a menu of
// `count` options.
draw_end_header :: proc(game: ^Game, title, detail: cstring, count: int) {
	y := end_title_y(game, count)
	draw_centered_text(title, y, MENU_TITLE_SIZE)
	y += MENU_TITLE_SIZE + MENU_TITLE_GAP
	draw_centered_text(detail, y, END_DETAIL_SIZE)
	if game.newly_unlocked != {} {
		y += END_DETAIL_SIZE + END_DETAIL_GAP
		draw_centered_text_color(unlocked_summary(game.newly_unlocked), y, END_DETAIL_SIZE, TITLE_KEY_COLOR)
	}
}

draw_end_help :: proc(game: ^Game, top: f32, count: int) {
	draw_menu_help(game.input.using_gamepad ? END_HELP_PAD_TEXT : END_HELP_TEXT, top, count)
}
