package main

@(require) import "core:math"
@(require) import "core:testing"
@(require) import rl "vendor:raylib"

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
	test_upgrade_cards_are_clickable :: proc(t: ^testing.T) {
		count := UPGRADE_OFFER_COUNT
		for i in 0 ..< count {
			card := upgrade_card_rect(i, count)
			testing.expect(t, card.x >= 0 && card.x + card.width <= WINDOW_WIDTH, "card off screen")
			center := rl.Vector2{card.x + card.width / 2, card.y + card.height / 2}
			testing.expect_value(t, upgrade_card_at(center, count), i)
		}
		// The gap between cards and the space around them pick nothing.
		first := upgrade_card_rect(0, count)
		gap := rl.Vector2{first.x + first.width + UPGRADE_CARD_GAP / 2, first.y + first.height / 2}
		testing.expect_value(t, upgrade_card_at(gap, count), -1)
		testing.expect_value(t, upgrade_card_at({10, 10}, count), -1)

		// The row stays centered with fewer cards (when most upgrades are maxed).
		single := upgrade_card_rect(0, 1)
		testing.expect_value(t, single.x + single.width / 2, f32(WINDOW_WIDTH / 2))
	}

	@(test)
	test_choosing_an_upgrade_starts_next_room :: proc(t: ^testing.T) {
		game := test_game_in_room(1)
		game.state = .Choosing_Upgrade
		game.upgrade_offers = {.Extra_Charge, .Light_Feet, .Calm}
		game.upgrade_offer_count = 3
		choose_upgrade(&game, 0)
		testing.expect_value(t, game.state, Game_State.Playing)
		testing.expect_value(t, game.room, 2)
		testing.expect_value(t, game.upgrade_stacks[.Extra_Charge], 1)
		testing.expect(t, .Upgrade_Chosen in game.events, "no upgrade event")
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
