package main

@(require) import "core:testing"
@(require) import rl "vendor:raylib"

when ODIN_TEST {
	test_count_particles :: proc(e: ^Effects, kind: Particle_Kind) -> int {
		n := 0
		for p in e.particles[:e.particle_count] do if p.kind == kind do n += 1
		return n
	}

	@(test)
	test_fades :: proc(t: ^testing.T) {
		game: Game // title screen
		e: Effects
		update_effects(&e, &game, TEST_DT)
		testing.expect_value(t, e.fade, f32(0))

		start_run(&game)
		update_effects(&e, &game, TEST_DT)
		testing.expect(t, e.fade > 0.9 && e.fade_color == rl.BLACK, "no fade on run start")
		for _ in 0 ..< 60 do update_effects(&e, &game, TEST_DT)

		game.state = .Paused // pausing and resuming must not fade
		update_effects(&e, &game, TEST_DT)
		game.state = .Playing
		update_effects(&e, &game, TEST_DT)
		testing.expect_value(t, e.fade, f32(0))

		game.state = .Game_Over
		update_effects(&e, &game, TEST_DT)
		testing.expect(t, e.fade > 0.9 && e.fade_color == rl.WHITE, "no white flash on game over")
	}

	@(test)
	test_bursts_only_on_change :: proc(t: ^testing.T) {
		game: Game
		e: Effects
		start_run(&game)
		update_effects(&e, &game, TEST_DT)
		testing.expect_value(t, e.particle_count, 0)

		game.shards[1].collected = true
		update_effects(&e, &game, TEST_DT)
		update_effects(&e, &game, TEST_DT)
		testing.expect_value(t, test_count_particles(&e, .Spark), SHARD_SPARK_COUNT)

		// The boss room's shards are all marked collected, but entering it is not a burst.
		for _ in 0 ..< 60 do update_effects(&e, &game, TEST_DT)
		game.room = BEACON_ROOM
		generate_room(&game)
		update_effects(&e, &game, TEST_DT)
		testing.expect_value(t, e.particle_count, 0)

		game.boss.wicks[2].snuffed = true
		update_effects(&e, &game, TEST_DT)
		testing.expect_value(t, test_count_particles(&e, .Spark), WICK_SPARK_COUNT)
		testing.expect_value(t, test_count_particles(&e, .Ring), 1)
	}

	@(test)
	test_pause_freezes_particles :: proc(t: ^testing.T) {
		game: Game
		e: Effects
		start_run(&game)
		update_effects(&e, &game, TEST_DT)
		game.shards[0].collected = true
		update_effects(&e, &game, TEST_DT)
		before := e.particles[0]
		game.state = .Paused
		for _ in 0 ..< 120 do update_effects(&e, &game, TEST_DT)
		testing.expect_value(t, e.particles[0], before)

		game.state = .Playing
		for _ in 0 ..< 60 do update_effects(&e, &game, TEST_DT)
		testing.expect_value(t, e.particle_count, 0)

		for _ in 0 ..< 40 do burst(&e, {100, 100}, 20, {10, 20}, 1, 2, rl.WHITE)
		testing.expect_value(t, e.particle_count, MAX_PARTICLES)
	}

	@(test)
	test_glow_follows_light_and_composure :: proc(t: ^testing.T) {
		game: Game
		e: Effects
		start_run(&game)
		for _ in 0 ..< 120 do update_effects(&e, &game, TEST_DT)
		testing.expect(t, e.glow < 0.01, "glow in darkness")

		game.light_zone_count = 1
		game.light_zones[0] = Light_Zone{center = game.player.position, radius = 100}
		for _ in 0 ..< 120 do update_effects(&e, &game, TEST_DT)
		testing.expect(t, abs(e.glow - GLOW_MIN_STRENGTH) < 0.01, "glow at full composure")

		game.composure = 0.01 * game.stats.composure_max
		for _ in 0 ..< 120 do update_effects(&e, &game, TEST_DT)
		testing.expect(t, e.glow > 0.98, "glow near empty composure")
	}
}
