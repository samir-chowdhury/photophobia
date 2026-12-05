package main

@(require) import "core:testing"
@(require) import rl "vendor:raylib"

when ODIN_TEST {
	@(test)
	test_pause_menu_moves_and_wraps :: proc(t: ^testing.T) {
		game := test_game_in_room(1)
		game.pause_selection = .Exit
		pause_game(&game)
		testing.expect_value(t, game.state, Game_State.Paused)
		testing.expect_value(t, game.pause_selection, Pause_Option.Resume) // always starts on Resume

		move_pause_selection(&game, 1)
		testing.expect_value(t, game.pause_selection, Pause_Option.Settings)
		move_pause_selection(&game, -1)
		move_pause_selection(&game, -1) // up from the top wraps to the bottom
		testing.expect_value(t, game.pause_selection, Pause_Option.Exit)
		move_pause_selection(&game, 1) // down from the bottom wraps to the top
		testing.expect_value(t, game.pause_selection, Pause_Option.Resume)
	}

	@(test)
	test_pause_menu_options :: proc(t: ^testing.T) {
		game := test_game_in_room(2)
		pause_game(&game)
		choose_pause_option(&game)
		testing.expect_value(t, game.state, Game_State.Playing)

		pause_game(&game)
		game.pause_selection = .Settings
		choose_pause_option(&game)
		testing.expect_value(t, game.state, Game_State.Settings)
		close_settings(&game)
		testing.expect_value(t, game.state, Game_State.Paused)
		testing.expect_value(t, game.pause_selection, Pause_Option.Settings) // still where the player left it

		game.pause_selection = .Controls
		choose_pause_option(&game)
		testing.expect(t, game.controls_open, "Controls should open the list of controls")
		testing.expect_value(t, game.state, Game_State.Paused)
		pause_game(&game)
		testing.expect(t, !game.controls_open, "pausing again should start on the menu")

		game.pause_selection = .Exit
		choose_pause_option(&game)
		testing.expect(t, game.quit_requested, "Exit game should quit")

		game = test_game_in_room(2)
		pause_game(&game)
		game.pause_selection = .Title
		choose_pause_option(&game)
		testing.expect_value(t, game.state, Game_State.Title)
		testing.expect(t, !game.quit_requested, "returning to the title should not quit")
	}

	// The longer controls list (the controller's) fits on the screen with its
	// title and help line. Widths are checked by eye: text cannot be measured
	// without a window.
	@(test)
	test_controls_page_fits :: proc(t: ^testing.T) {
		rows := max(len(KEYBOARD_CONTROLS), len(PAD_CONTROLS))
		height := MENU_TITLE_SIZE + MENU_TITLE_GAP + rows * (CONTROLS_SIZE + CONTROLS_LINE_GAP) + MENU_HELP_GAP + MENU_HELP_SIZE
		testing.expect(t, height <= WINDOW_HEIGHT, "the controls page is taller than the screen")
	}

	// Every option is on screen, below the title, and none overlap, so a click
	// always means exactly one option.
	@(test)
	test_pause_menu_layout :: proc(t: ^testing.T) {
		previous_bottom := f32(pause_title_y() + MENU_TITLE_SIZE)
		for option in Pause_Option {
			box := pause_option_rect(option)
			testing.expect(t, box.y >= previous_bottom, "options overlap")
			testing.expect(t, box.y + box.height <= WINDOW_HEIGHT, "option off screen")
			center := rl.Vector2{box.x + box.width / 2, box.y + box.height / 2}
			found, ok := pause_option_at(center)
			testing.expect(t, ok && found == option, "clicking an option picks a different one")
			previous_bottom = box.y + box.height
		}
	}

	// Moving through a menu, picking an option and backing out each send the
	// event for their sound.
	@(test)
	test_menu_sound_events :: proc(t: ^testing.T) {
		game := test_game_in_room(1)
		pause_game(&game)

		game.events = {}
		game.input.pressed = {.Down}
		update_pause(&game)
		testing.expect_value(t, game.events, bit_set[Game_Event]{.Menu_Move})

		game.events = {}
		game.input.pressed = {.Confirm} // Settings
		update_pause(&game)
		testing.expect_value(t, game.events, bit_set[Game_Event]{.Menu_Select})

		game.events = {}
		game.input.pressed = {.Back}
		update_settings(&game, nil, nil)
		testing.expect_value(t, game.events, bit_set[Game_Event]{.Menu_Back})

		game.events = {}
		game.input.pressed = {}
		update_pause(&game)
		testing.expect_value(t, game.events, bit_set[Game_Event]{}) // nothing pressed, no sound

		game.input.pressed = {.Back}
		update_pause(&game)
		testing.expect_value(t, game.events, bit_set[Game_Event]{.Menu_Back})
		testing.expect_value(t, game.state, Game_State.Playing)
	}
}
