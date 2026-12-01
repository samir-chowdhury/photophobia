package main

@(require) import "core:testing"

when ODIN_TEST {
	// Reports whether two games are in the same room layout: walls, lights,
	// shards, exit, spawn, enemies, shades and moths.
	test_same_layout :: proc(a, b: ^Game) -> bool {
		if a.maze.wall_count != b.maze.wall_count || a.light_zone_count != b.light_zone_count do return false
		for i in 0 ..< a.maze.wall_count do if a.maze.walls[i] != b.maze.walls[i] do return false
		for i in 0 ..< a.light_zone_count do if a.light_zones[i] != b.light_zones[i] do return false
		for i in 0 ..< SHARDS_PER_ROOM do if a.shards[i] != b.shards[i] do return false
		if a.exit != b.exit || a.player.position != b.player.position do return false
		if a.enemy_count != b.enemy_count || a.shade_count != b.shade_count || a.moth_count != b.moth_count do return false
		for i in 0 ..< a.enemy_count do if a.enemies[i].position != b.enemies[i].position do return false
		for i in 0 ..< a.shade_count do if a.shades[i].position != b.shades[i].position do return false
		return true
	}

	// Dying and retrying rebuilds the very same room, with the run as it was
	// when the room began, not as it was at the moment of death.
	@(test)
	test_retry_rebuilds_the_room :: proc(t: ^testing.T) {
		game := test_game_in_room(3)
		apply_upgrade(&game, .Light_Feet)
		game.composure = 70
		generate_room(&game) // enter the room with this run
		entered := game

		// Play badly: take damage, collect a shard, gain an upgrade, then die.
		game.composure = 0
		game.shards[0].collected = true
		game.shards_collected = 1
		apply_upgrade(&game, .Deep_Reserves)
		game.player.position = {5, 5}
		game.state = .Game_Over

		retry_room(&game)
		testing.expect_value(t, game.state, Game_State.Playing)
		testing.expect_value(t, game.room, 3)
		testing.expect_value(t, game.composure, f32(70))
		testing.expect_value(t, game.stats, entered.stats)
		testing.expect_value(t, game.upgrade_stacks, entered.upgrade_stacks)
		testing.expect_value(t, game.shards_collected, 0)
		testing.expect(t, test_same_layout(&game, &entered), "the retried room is laid out differently")

		// A new room is still a different, random one.
		other := game
		generate_room(&other)
		testing.expect(t, !test_same_layout(&game, &other), "a new room should not repeat the old one")
	}

	@(test)
	test_retrying_the_boss_skips_the_intro :: proc(t: ^testing.T) {
		game := test_game_in_room(BEACON_ROOM)
		game.state = .Game_Over
		retry_room(&game)
		testing.expect(t, is_boss_room(&game), "should be back in the boss room")
		testing.expect_value(t, game.boss.intro_left, f32(0))
		testing.expect_value(t, game.boss.health, BEACON_HEALTH)
	}

	// On the game over screen, confirming retries the room; restart still
	// starts a new run from room 1.
	@(test)
	test_game_over_choices :: proc(t: ^testing.T) {
		game := test_game_in_room(2)
		game.state = .Game_Over
		game.input.pressed = {.Confirm}
		update_game(&game, nil, nil, TEST_DT)
		testing.expect_value(t, game.state, Game_State.Playing)
		testing.expect_value(t, game.room, 2)

		game.state = .Game_Over
		game.input.pressed = {.Restart}
		update_game(&game, nil, nil, TEST_DT)
		testing.expect_value(t, game.room, 1)
	}
}
