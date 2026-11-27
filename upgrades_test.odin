package main

@(require) import "core:math"
@(require) import "core:testing"

when ODIN_TEST {
	@(test)
	test_offers_are_distinct_and_respect_limits :: proc(t: ^testing.T) {
		game := test_game_in_room(1)
		for _ in 0 ..< 500 {
			roll_upgrade_offers(&game)
			testing.expect_value(t, game.upgrade_offer_count, UPGRADE_OFFER_COUNT)
			o := game.upgrade_offers
			testing.expect(t, o[0] != o[1] && o[1] != o[2] && o[0] != o[2], "duplicate offer")
		}
		// With everything else maxed, only Calm (no limit) is left.
		for info, upgrade in upgrade_info do game.upgrade_stacks[upgrade] = info.max_stacks
		roll_upgrade_offers(&game)
		testing.expect_value(t, game.upgrade_offer_count, 1)
		testing.expect_value(t, game.upgrade_offers[0], Upgrade.Calm)
	}

	@(test)
	test_upgrades_change_stats :: proc(t: ^testing.T) {
		game := test_game_in_room(1)
		base := game.stats

		apply_upgrade(&game, .Light_Feet)
		apply_upgrade(&game, .Light_Feet)
		testing.expect(t, math.abs(game.stats.move_speed - base.move_speed * 1.12 * 1.12) < 0.01, "Light Feet compounds")
		testing.expect_value(t, game.upgrade_stacks[.Light_Feet], 2)

		apply_upgrade(&game, .Extra_Charge)
		testing.expect_value(t, game.stats.dash_charges_max, base.dash_charges_max + 1)

		game.composure = 50
		apply_upgrade(&game, .Deep_Reserves)
		testing.expect_value(t, game.stats.composure_max, base.composure_max + 25)
		testing.expect_value(t, game.composure, f32(75))

		apply_upgrade(&game, .Long_Dash)
		p := new_player({100, 300}, game.stats.dash_charges_max)
		try_start_dash(&p, {1, 0})
		for is_dashing(p) do update_dash_movement(&p, game.stats, TEST_DT)
		testing.expectf(t, math.abs(p.position.x - (100 + DASH_DISTANCE * 1.35)) < 0.01, "Long Stride dashed to %v", p.position.x)

		apply_upgrade(&game, .Calm)
		testing.expect_value(t, game.composure, game.stats.composure_max)
	}

	@(test)
	test_new_run_resets_upgrades :: proc(t: ^testing.T) {
		game := test_game_in_room(1)
		apply_upgrade(&game, .Extra_Charge)
		apply_upgrade(&game, .Steady_Nerves)
		start_run(&game)
		testing.expect_value(t, game.stats, default_run_stats())
		testing.expect_value(t, game.upgrade_stacks[.Extra_Charge], 0)
	}
}
