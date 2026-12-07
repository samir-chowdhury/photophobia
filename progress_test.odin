package main

@(require) import "core:testing"

when ODIN_TEST {
	// A first run offers only the starting upgrades; the rest appear once
	// earned, and stay earned across new runs and trips to the title.
	@(test)
	test_upgrades_unlock_with_progress :: proc(t: ^testing.T) {
		game: Game
		start_run(&game) // room 1, nothing achieved yet
		locked := bit_set[Upgrade]{.Long_Reach, .Swift_Strike, .Thick_Skin, .Shroud}
		for _ in 0 ..< 300 {
			roll_upgrade_offers(&game)
			for offer in game.upgrade_offers[:game.upgrade_offer_count] {
				testing.expect(t, offer not_in locked, "offered a locked upgrade")
			}
		}

		// Reaching room 3 unlocks the first two, and says so.
		game.room = 2
		generate_room(&game)
		game.room = 3
		generate_room(&game)
		testing.expect_value(t, game.progress.best_room, 3)
		testing.expect_value(t, game.newly_unlocked, bit_set[Upgrade]{.Long_Reach, .Swift_Strike})
		testing.expect(t, game.progress_changed, "progress should be marked for saving")

		// A win unlocks Shroud. Progress outlives the run and the title screen.
		note_run_won(&game)
		testing.expect(t, .Shroud in game.newly_unlocked, "a win should unlock Shroud")
		return_to_title(&game)
		start_run(&game)
		testing.expect_value(t, game.progress, Progress{best_room = 3, wins = 1})
		testing.expect_value(t, game.newly_unlocked, bit_set[Upgrade]{}) // a new run starts with nothing new

		seen: bit_set[Upgrade]
		for _ in 0 ..< 500 {
			roll_upgrade_offers(&game)
			for offer in game.upgrade_offers[:game.upgrade_offer_count] do seen += {offer}
		}
		testing.expect(t, .Long_Reach in seen && .Swift_Strike in seen && .Shroud in seen, "unlocked upgrades never offered")
		testing.expect(t, .Thick_Skin not_in seen, "Thick Skin needs room 4")
	}

	@(test)
	test_new_upgrades :: proc(t: ^testing.T) {
		// Long Reach: a shade just beyond the normal reach is now struck.
		game: Game
		test_one_shade(&game, {600 + ATTACK_RANGE + SHADE_RADIUS + 10, 360}, {600, 360})
		apply_upgrade(&game, .Long_Reach)
		try_start_attack(&game.player, {1, 0})
		strike_shades(&game)
		testing.expect_value(t, game.shades[0].health, SHADE_HEALTH - ATTACK_DAMAGE)

		// Swift Strike: the cooldown is shorter.
		apply_upgrade(&game, .Swift_Strike)
		game.player.attack_cooldown = 0
		try_start_attack(&game.player, {1, 0}, game.stats.attack_cooldown)
		testing.expect_value(t, game.player.attack_cooldown, ATTACK_COOLDOWN * 0.8)

		// Thick Skin: a shade's touch costs less.
		test_one_shade(&game, {600, 360}, {600, 360})
		apply_upgrade(&game, .Thick_Skin)
		update_shades(&game, TEST_DT)
		testing.expect_value(t, game.health, game.stats.health_max - SHADE_DAMAGE * 0.65)

		// Shroud: no drain from light while dashing, but drain as usual otherwise.
		test_one_shade(&game, {1000, 600}, {300, 300})
		game.light_zone_count = 1
		game.light_zones[0] = Light_Zone{center = {300, 300}, radius = 100}
		apply_upgrade(&game, .Shroud)
		try_start_dash(&game.player, {1, 0})
		update_health(&game, TEST_DT)
		testing.expect_value(t, game.health, game.stats.health_max)
		game.player.dash_time_left = 0
		update_health(&game, TEST_DT)
		testing.expect(t, game.health < game.stats.health_max, "light should drain when not dashing")
	}

	@(test)
	test_progress_file_text :: proc(t: ^testing.T) {
		progress := Progress{best_room = 4, wins = 2, tutorial_done = true}
		testing.expect_value(t, parse_progress(progress_to_text(progress)), progress)
		progress.tutorial_done = false
		testing.expect_value(t, parse_progress(progress_to_text(progress)), progress)
		testing.expect_value(t, parse_progress(""), Progress{})
		testing.expect_value(t, parse_progress("best_room=99\nwins=-3\nwins=abc\n"), Progress{best_room = ROOMS_PER_RUN})
	}

	// The title and end screen lines read as intended.
	@(test)
	test_progress_summaries :: proc(t: ^testing.T) {
		testing.expect_value(t, string(progress_summary({})), "")
		testing.expect_value(t, string(unlocked_summary({})), "")
		testing.expect_value(t, string(unlocked_summary({.Shroud})), "New upgrade unlocked: Shroud")
		testing.expect_value(t, string(unlocked_summary({.Long_Reach, .Swift_Strike})), "New upgrades unlocked: Long Reach, Swift Strike")
	}
}
