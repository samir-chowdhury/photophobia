package main

import "core:fmt"
import rl "vendor:raylib"

// The two screens that end a run, both menus like the pause screen (see
// menu.odin for how menus work). Each shows a title, lines about the run, any
// upgrades the run unlocked, then its options:
//
// - Death: the room where the player died stays on screen, dimmed. Retry the
//   room, New run, Return to title or Exit game. Retry is highlighted first,
//   so Enter (A) retries straight away.
// - Win: on the dark, with the run's time and deaths. It first asks for a
//   name for the leaderboard (see leaderboard.odin), then offers New run,
//   Leaderboard, Return to title or Exit game.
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
	Leaderboard,
	Title,
	Exit,
}

@(rodata)
win_option_labels := [Win_Option]cstring {
	.New_Run     = "New run",
	.Leaderboard = "Leaderboard",
	.Title       = "Return to title",
	.Exit        = "Exit game",
}

// One line of text under an end screen's title.
Detail_Line :: struct {
	text:  cstring,
	color: rl.Color,
}
MAX_DETAIL_LINES :: 4

// Ends the run in a death, with Retry highlighted.
die :: proc(game: ^Game) {
	game.state = .Game_Over
	game.events += {.Game_Over}
	game.death_selection = .Retry
	game.deaths += 1
}

// Ends the run in a win, with New run highlighted, asking for a name for the
// leaderboard first (see leaderboard.odin).
win_run :: proc(game: ^Game) {
	game.state = .Run_Won
	game.events += {.Run_Won}
	game.win_selection = .New_Run
	start_ranking(game)
}

update_death_screen :: proc(game: ^Game) {
	details := death_lines(game)
	if update_menu(game, &game.death_selection, end_menu_top(details.lines[:details.count], menu_block_height(len(Death_Option)))) do choose_death_option(game)
}

// Asks for a name first, then works as a menu, or shows the leaderboard
// while it is open.
update_win_screen :: proc(game: ^Game) {
	if game.leaderboard_open {
		update_leaderboard_page(game)
		return
	}
	if game.ranking == .Naming {
		update_name_entry(game)
		return
	}
	details := win_lines(game)
	if update_menu(game, &game.win_selection, end_menu_top(details.lines[:details.count], menu_block_height(len(Win_Option)))) do choose_win_option(game)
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
	case .New_Run:     start_run(game)
	case .Leaderboard: open_leaderboard(game, game.placed_rank)
	case .Title:       return_to_title(game)
	case .Exit:        game.quit_requested = true
	}
}

// --- Layout ---

// The lines under each screen's title. Empty ones are left out.
death_lines :: proc(game: ^Game) -> (lines: Detail_Lines) {
	add_detail(&lines, fmt.ctprintf(DEATH_DETAIL_TEXT, game.room, ROOMS_PER_RUN), TEXT_COLOR)
	add_detail(&lines, unlocked_summary(game.newly_unlocked), TITLE_KEY_COLOR)
	return
}

win_lines :: proc(game: ^Game) -> (lines: Detail_Lines) {
	add_detail(&lines, WIN_DETAIL_TEXT, TEXT_COLOR)
	add_detail(&lines, run_summary(game), TEXT_COLOR)
	add_detail(&lines, ranking_summary(game), WICK_FLAME_COLOR)
	add_detail(&lines, unlocked_summary(game.newly_unlocked), TITLE_KEY_COLOR)
	return
}

Detail_Lines :: struct {
	lines: [MAX_DETAIL_LINES]Detail_Line,
	count: int,
}

// Adds a line, unless it is empty.
add_detail :: proc(lines: ^Detail_Lines, text: cstring, color: rl.Color) {
	if text == "" || lines.count >= MAX_DETAIL_LINES do return
	lines.lines[lines.count] = {text, color}
	lines.count += 1
}

// The height of the lines under the title.
end_details_height :: proc(lines: []Detail_Line) -> i32 {
	count := i32(len(lines))
	return count * END_DETAIL_SIZE + max(0, count - 1) * END_DETAIL_GAP
}

// The height of a menu of `count` options and its help line.
menu_block_height :: proc(count: int) -> i32 {
	return i32(menu_height(count)) + MENU_HELP_GAP + MENU_HELP_SIZE
}

// The height of the name entry and its help line.
name_block_height :: proc() -> i32 {
	return NAME_BLOCK_HEIGHT + MENU_HELP_GAP + MENU_HELP_SIZE
}

// The title, the lines under it and the block below them (a menu, or the
// name entry) are centered on the screen together.
end_title_y :: proc(lines: []Detail_Line, block_height: i32) -> i32 {
	total := MENU_TITLE_SIZE + MENU_TITLE_GAP + end_details_height(lines) + MENU_TITLE_GAP + block_height
	return (WINDOW_HEIGHT - total) / 2
}

// Where the block below the lines starts.
end_menu_top :: proc(lines: []Detail_Line, block_height: i32) -> f32 {
	return f32(end_title_y(lines, block_height) + MENU_TITLE_SIZE + MENU_TITLE_GAP + end_details_height(lines) + MENU_TITLE_GAP)
}

// --- Drawing ---

// Draws the room where the player died, dimmed, with the menu on top.
draw_death_screen :: proc(game: ^Game, effects: ^Effects) {
	draw_room(game, effects)
	rl.DrawRectangle(0, 0, WINDOW_WIDTH, WINDOW_HEIGHT, DEATH_OVERLAY_COLOR)
	details := death_lines(game)
	lines := details.lines[:details.count]
	block := menu_block_height(len(Death_Option))
	draw_end_header(DEATH_TEXT, lines, block)

	top := end_menu_top(lines, block)
	for option in Death_Option {
		label := death_option_labels[option]
		if option == .Retry do label = fmt.ctprintf(DEATH_RETRY_TEXT, game.room)
		draw_menu_option(menu_option_rect(top, int(option)), label, option == game.death_selection)
	}
	draw_end_help(game, top, len(Death_Option))
}

// Draws the win screen: the name entry first, then the menu, or the
// leaderboard while it is open.
draw_win_screen :: proc(game: ^Game) {
	if game.leaderboard_open {
		draw_leaderboard_page(&game.leaderboard, game.placed_rank, game.leaderboard_scroll, game.input.using_gamepad)
		return
	}
	details := win_lines(game)
	lines := details.lines[:details.count]
	if game.ranking == .Naming {
		block := name_block_height()
		draw_end_header(WIN_TEXT, lines, block)
		top := i32(end_menu_top(lines, block))
		draw_name_entry(&game.name_entry, top)
		help: cstring = game.input.using_gamepad ? NAME_HELP_PAD_TEXT : NAME_HELP_TEXT
		draw_centered_text_color(help, top + NAME_BLOCK_HEIGHT + MENU_HELP_GAP, MENU_HELP_SIZE, TITLE_DIM_TEXT_COLOR)
		return
	}
	block := menu_block_height(len(Win_Option))
	draw_end_header(WIN_TEXT, lines, block)
	top := end_menu_top(lines, block)
	for option in Win_Option {
		draw_menu_option(menu_option_rect(top, int(option)), win_option_labels[option], option == game.win_selection)
	}
	draw_end_help(game, top, len(Win_Option))
}

// Draws the title and the lines under it, for a block of `block_height` below.
draw_end_header :: proc(title: cstring, lines: []Detail_Line, block_height: i32) {
	y := end_title_y(lines, block_height)
	draw_centered_text(title, y, MENU_TITLE_SIZE)
	y += MENU_TITLE_SIZE + MENU_TITLE_GAP
	for line in lines {
		draw_centered_text_color(line.text, y, END_DETAIL_SIZE, line.color)
		y += END_DETAIL_SIZE + END_DETAIL_GAP
	}
}

draw_end_help :: proc(game: ^Game, top: f32, count: int) {
	draw_menu_help(game.input.using_gamepad ? END_HELP_PAD_TEXT : END_HELP_TEXT, top, count)
}
