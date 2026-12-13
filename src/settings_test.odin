package main

@(require) import "core:testing"
@(require) import rl "vendor:raylib"

when ODIN_TEST {
	// Settings go back to the screen they were opened from, and the run in
	// progress is untouched.
	@(test)
	test_settings_return_where_they_came_from :: proc(t: ^testing.T) {
		game: Game // the title screen
		open_settings(&game)
		testing.expect_value(t, game.state, Game_State.Settings)
		close_settings(&game)
		testing.expect_value(t, game.state, Game_State.Title)

		game = test_game_in_room(2)
		game.state = .Paused
		position := game.player.position
		open_settings(&game)
		close_settings(&game)
		testing.expect_value(t, game.state, Game_State.Paused)
		testing.expect_value(t, game.room, 2)
		testing.expect_value(t, game.player.position, position)
	}

	// The canvas fills a screen of the same shape, and gets bars on a screen
	// of another shape, never stretched.
	@(test)
	test_canvas_fits_any_screen :: proc(t: ^testing.T) {
		testing.expect_value(t, canvas_destination(WINDOW_WIDTH, WINDOW_HEIGHT), rl.Rectangle{0, 0, WINDOW_WIDTH, WINDOW_HEIGHT})
		testing.expect_value(t, canvas_destination(1920, 1080), rl.Rectangle{0, 0, 1920, 1080})
		testing.expect_value(t, canvas_destination(1440, 900), rl.Rectangle{0, 45, 1440, 810}) // 16:10: bars top and bottom
		testing.expect_value(t, canvas_destination(2560, 1080), rl.Rectangle{320, 0, 1920, 1080}) // ultrawide: bars at the sides
	}

	// The music setting flips each way and leaves the display alone. (The
	// display's canvas is never touched, so no window is needed.)
	@(test)
	test_music_setting :: proc(t: ^testing.T) {
		display: Display
		audio: Audio
		change_setting(&display, &audio, .Music, 1)
		testing.expect(t, audio.music_muted, "music should be muted")
		change_setting(&display, &audio, .Music, -1)
		testing.expect(t, !audio.music_muted, "music should be back on")
		testing.expect_value(t, display.resolution, Resolution.HD_720)
	}

	@(test)
	test_settings_menu_and_resolutions :: proc(t: ^testing.T) {
		game: Game
		game.settings_selection = .Resolution
		open_settings(&game)
		testing.expect_value(t, game.settings_selection, Settings_Option.Fullscreen) // always starts at the top
		move_settings_selection(&game, -1) // wraps up to the bottom
		testing.expect_value(t, game.settings_selection, Settings_Option.Music)
		move_settings_selection(&game, 1)
		testing.expect_value(t, game.settings_selection, Settings_Option.Fullscreen)

		// Resolutions step both ways and wrap round, from 720p up to 4K.
		testing.expect_value(t, next_resolution(.HD_720, 1), Resolution.HD_900)
		testing.expect_value(t, next_resolution(.HD_720, -1), Resolution.UHD_2160)
		testing.expect_value(t, next_resolution(.UHD_2160, 1), Resolution.HD_720)
		testing.expect_value(t, resolution_sizes[.FHD_1080], [2]i32{1920, 1080})
		testing.expect_value(t, resolution_sizes[.UHD_2160], [2]i32{3840, 2160})

		// Every resolution has the game's shape, so nothing is ever stretched.
		for size in resolution_sizes {
			testing.expect_value(t, size.x * WINDOW_HEIGHT, size.y * WINDOW_WIDTH)
		}
		// The rows do not overlap, so a click always means one option.
		first := settings_row_rect(.Fullscreen)
		second := settings_row_rect(.Resolution)
		testing.expect(t, first.y + first.height <= second.y, "rows overlap")
		third := settings_row_rect(.Music)
		testing.expect(t, second.y + second.height <= third.y, "rows overlap")
		testing.expect(t, third.y + third.height <= WINDOW_HEIGHT, "row off screen")
	}

	// Settings written to the file read back the same, and a missing, partial
	// or broken file falls back to the defaults for whatever it lacks.
	@(test)
	test_settings_file_text :: proc(t: ^testing.T) {
		chosen := Saved_Settings{fullscreen = true, resolution = .QHD_1440, music_on = false}
		text := settings_to_text(chosen)
		testing.expect_value(t, parse_settings(text[:len(text) - 1]), chosen) // without the terminating zero
		testing.expect_value(t, parse_settings(text), chosen)

		testing.expect_value(t, parse_settings(""), DEFAULT_SETTINGS)
		testing.expect_value(t, parse_settings("nonsense\n=\nresolution=123x45\n"), DEFAULT_SETTINGS)
		partial := parse_settings("  music = false \r\n")
		testing.expect(t, !partial.music_on, "music=false was not read")
		testing.expect_value(t, partial.resolution, START_RESOLUTION)
		testing.expect(t, !partial.fullscreen, "fullscreen should default to off")
	}
}
