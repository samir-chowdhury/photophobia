package main

@(require) import "core:testing"

when ODIN_TEST {
	// The title menu starts on Start run, wraps round, and each option does
	// what it says.
	@(test)
	test_title_menu_options :: proc(t: ^testing.T) {
		game: Game
		testing.expect_value(t, game.title_selection, Title_Option.Start)
		game.input.pressed = {.Up} // up from the top wraps to the bottom
		update_title(&game)
		testing.expect_value(t, game.title_selection, Title_Option.Exit)
		game.input.pressed = {.Down}
		update_title(&game)
		testing.expect_value(t, game.title_selection, Title_Option.Start)

		game.title_selection = .Controls
		game.input.pressed = {.Confirm}
		update_title(&game)
		testing.expect(t, game.controls_open, "Controls should open the list of controls")
		testing.expect_value(t, game.state, Game_State.Title)
		game.input.pressed = {.Back}
		update_title(&game)
		testing.expect(t, !game.controls_open, "Esc should close the controls page")
		testing.expect_value(t, game.title_selection, Title_Option.Controls) // still where the player left it

		game.title_selection = .Settings
		game.input.pressed = {.Confirm}
		update_title(&game)
		testing.expect_value(t, game.state, Game_State.Settings)
		close_settings(&game)
		testing.expect_value(t, game.state, Game_State.Title)
		testing.expect_value(t, game.title_selection, Title_Option.Settings)

		game.title_selection = .Exit
		update_title(&game)
		testing.expect(t, game.quit_requested, "Exit game should quit")

		// Start run goes through the tutorial until it has been finished once.
		game = {}
		game.input.pressed = {.Confirm}
		update_title(&game)
		testing.expect_value(t, game.state, Game_State.Playing)
		testing.expect_value(t, game.room, TUTORIAL_ROOM)

		game = {}
		game.progress.tutorial_done = true
		game.input.pressed = {.Confirm}
		update_title(&game)
		testing.expect_value(t, game.room, 1)

		// The Tutorial option always starts it.
		game.state = .Title
		game.title_selection = .Tutorial
		game.input.pressed = {.Confirm}
		update_title(&game)
		testing.expect_value(t, game.room, TUTORIAL_ROOM)
	}

	// The menu sits below the rules and above the progress line, and its help
	// line fits between them too.
	@(test)
	test_title_menu_layout :: proc(t: ^testing.T) {
		rules_bottom := f32(TITLE_Y + TITLE_NAME_SIZE + TITLE_TAGLINE_GAP + TITLE_TAGLINE_SIZE + TITLE_RULES_GAP + 2 * TITLE_RULES_SIZE + TITLE_LINE_GAP)
		testing.expect(t, title_option_rect(.Start).y > rules_bottom, "the menu overlaps the rules")
		help_bottom := title_menu_top() + menu_height(len(Title_Option)) + MENU_HELP_GAP + MENU_HELP_SIZE
		testing.expect(t, help_bottom < TITLE_PROGRESS_Y, "the help line overlaps the progress line")
		testing.expect(t, TITLE_PROGRESS_Y + TITLE_PROGRESS_SIZE <= WINDOW_HEIGHT, "the progress line is off screen")
	}
}
