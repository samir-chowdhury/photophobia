package main

@(require) import "core:testing"
@(require) import rl "vendor:raylib"

when ODIN_TEST {
	@(test)
	test_stick_dead_zone :: proc(t: ^testing.T) {
		testing.expect_value(t, apply_dead_zone({0.1, -0.15}), rl.Vector2{}) // a resting stick does not drift
		testing.expect_value(t, apply_dead_zone({1, 0}), rl.Vector2{1, 0})
		half := apply_dead_zone({0.625, 0}) // halfway between the dead zone and the edge
		testing.expect(t, abs(half.x - 0.5) < 0.001 && half.y == 0, "movement should start gently past the dead zone")
		testing.expect(t, rl.Vector2Length(apply_dead_zone({1, 1})) <= 1.0001, "a corner push should not be faster")
	}

	// A stick push moves through a menu once, and again only after it returns.
	@(test)
	test_stick_moves_through_menus_once_per_push :: proc(t: ^testing.T) {
		history: Input_History
		testing.expect_value(t, stick_menu_steps(&history, {0, 0.9}), bit_set[Action]{.Down})
		testing.expect_value(t, stick_menu_steps(&history, {0, 0.95}), bit_set[Action]{}) // still held
		testing.expect_value(t, stick_menu_steps(&history, {0, 0.3}), bit_set[Action]{}) // let go
		testing.expect_value(t, stick_menu_steps(&history, {0, 0.9}), bit_set[Action]{.Down})
		testing.expect_value(t, stick_menu_steps(&history, {-0.9, 0.2}), bit_set[Action]{.Left})
		testing.expect_value(t, stick_menu_steps(&history, {0, -0.9}), bit_set[Action]{.Up})
	}

	// The same actions drive every screen, whichever device they came from.
	@(test)
	test_actions_drive_the_menus :: proc(t: ^testing.T) {
		// Title: confirm starts a run (the tutorial is already done here).
		game: Game
		game.progress.tutorial_done = true
		game.input.pressed = {.Confirm}
		update_title(&game)
		testing.expect_value(t, game.state, Game_State.Playing)

		// Pause: back resumes.
		pause_game(&game)
		game.input.pressed = {.Back}
		update_pause(&game)
		testing.expect_value(t, game.state, Game_State.Playing)

		// Upgrade cards: move the highlight left (wrapping round) and confirm.
		game.state = .Choosing_Upgrade
		game.upgrade_offers = {.Extra_Charge, .Light_Feet, .Calm}
		game.upgrade_offer_count = 3
		game.upgrade_selection = 0
		game.input.pressed = {.Left}
		update_upgrade_choice(&game)
		testing.expect_value(t, game.upgrade_selection, 2)
		game.input.pressed = {.Confirm}
		update_upgrade_choice(&game)
		testing.expect_value(t, game.room, 2)
		testing.expect_value(t, game.upgrade_stacks[.Calm], 1)

		// Playing: the move action moves the player, and dash starts a dash.
		game.input = {move = {1, 0}}
		start := game.player.position
		update_player(&game.player, game.stats, nil, game.input, TEST_DT)
		testing.expect(t, game.player.position.x > start.x, "the player should move right")
		game.input = {pressed = {.Dash}}
		testing.expect(t, update_player(&game.player, game.stats, nil, game.input, TEST_DT), "the dash should start")
	}
}
