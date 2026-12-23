package main

@(require) import "core:math"
@(require) import "core:testing"
@(require) import rl "vendor:raylib"

when ODIN_TEST {
	BEACON_ROOM      :: ROOMS_PER_ACT
	LAMPLIGHTER_ROOM :: 2 * ROOMS_PER_ACT
	HOLLOW_ROOM      :: 3 * ROOMS_PER_ACT

	// A point `dist` pixels from the Beacon at `deg` degrees (raylib's clockwise convention).
	test_at_angle :: proc(deg, dist: f32) -> rl.Vector2 {
		r := math.to_radians(deg)
		return BOSS_CENTER + rl.Vector2{math.cos(r), math.sin(r)} * dist
	}

	@(test)
	test_beam_geometry :: proc(t: ^testing.T) {
		testing.expect(t, is_in_beam(test_at_angle(0, 300), 0), "center line")
		testing.expect(t, is_in_beam(test_at_angle(13, 300), 0), "inside half width")
		testing.expect(t, !is_in_beam(test_at_angle(16, 300), 0), "outside half width")
		testing.expect(t, !is_in_beam(test_at_angle(0, BOSS_BEAM_LENGTH + 5), 0), "beyond length")
		testing.expect(t, is_in_beam(test_at_angle(5, 300), 355), "wraparound 355 -> 5")
		testing.expect(t, is_in_beam(test_at_angle(90, 300), 90), "down is +90")
		testing.expect_value(t, angle_difference(5, 355), f32(10))
		testing.expect_value(t, angle_difference(355, 5), f32(-10))

		w := f32(BOSS_ARENA_COLS * MAZE_CELL)
		h := f32(BOSS_ARENA_ROWS * MAZE_CELL)
		corners := [4]rl.Vector2{{0, 0}, {w, 0}, {0, h}, {w, h}}
		for c in corners do testing.expect(t, rl.Vector2Distance(c, BOSS_CENTER) <= BOSS_BEAM_LENGTH, "corner out of reach")
	}

	@(test)
	test_second_beam_and_speeds :: proc(t: ^testing.T) {
		boss := Boss{beam_angle = 0}
		opposite := test_at_angle(180, 300)
		testing.expect(t, !is_in_boss_light(boss, opposite), "second beam too early")
		boss.wicks_snuffed = BOSS_SECOND_BEAM_AFTER
		testing.expect(t, is_in_boss_light(boss, opposite), "second beam missing")

		speeds := BOSS_BEAM_SPEEDS
		for phase in 0 ..< BOSS_WICK_COUNT {
			b := Boss{beam_angle = 350, wicks_snuffed = phase}
			for _ in 0 ..< 60 do rotate_boss_beams(&b, TEST_DT)
			want := math.mod(350 + speeds[phase], 360)
			testing.expectf(t, math.abs(b.beam_angle - want) < 0.05, "phase %d: %v, want %v", phase, b.beam_angle, want)
		}
	}

	@(test)
	test_boss_arena :: proc(t: ^testing.T) {
		game := test_game_in_room(BEACON_ROOM)
		testing.expect_value(t, game.enemy_count, 0)
		testing.expect_value(t, game.light_zone_count, 0)
		testing.expect(t, !is_lit(&game, game.player.position), "spawn is lit")
		for w in game.boss.wicks {
			testing.expect(t, !rl.CheckCollisionCircleRec(w.position, WICK_RADIUS, HIDDEN_BY_HUD), "wick behind the HUD")
			testing.expect(t, !rect_hits_wall(&game.maze, box_around(w.position, WICK_RADIUS)), "wick inside a pillar")
		}
	}

	// A pillar casts a shadow: the far side is dark while a beam points at it,
	// and the near side is lit. The spawn is shaded by the slab beside it.
	@(test)
	test_pillars_block_beams :: proc(t: ^testing.T) {
		pillar := BOSS_PILLARS[4] // the slab left of the Beacon
		middle := rl.Vector2{pillar.x + pillar.width / 2, pillar.y + pillar.height / 2}
		boss := Boss{beam_angle = direction_angle(middle - BOSS_CENTER)}
		near := BOSS_CENTER + (middle - BOSS_CENTER) * 0.7
		far := BOSS_CENTER + (middle - BOSS_CENTER) * 1.3
		testing.expect(t, is_in_boss_light(boss, near), "in front of the pillar should be lit")
		testing.expect(t, !is_in_boss_light(boss, far), "behind the pillar should be shaded")
		boss.beam_angle = 180
		testing.expect(t, !is_in_boss_light(boss, BOSS_SPAWN), "the spawn should be shaded")
	}

	// Swings at the wick `i` from beside it, on the side away from the Beacon.
	test_strike_wick :: proc(game: ^Game, i: int) {
		wick := game.boss.wicks[i].position
		away := rl.Vector2Normalize(wick - BOSS_CENTER)
		game.player.position = wick + away * (WICK_RADIUS + PLAYER_SIZE)
		game.player.attack_cooldown = 0
		game.events = {}
		try_start_attack(&game.player, -away)
		strike_boss(game)
	}

	// Standing in a wick's light no longer puts it out: only a strike does,
	// and a swing that misses it, aimed away or from too far, leaves it lit.
	@(test)
	test_striking_a_wick_snuffs_it :: proc(t: ^testing.T) {
		game := test_game_in_room(BEACON_ROOM)
		game.boss.intro_left = 0
		wick := game.boss.wicks[0].position
		away := rl.Vector2Normalize(wick - BOSS_CENTER)

		game.player.position = wick
		for _ in 0 ..< 120 do update_boss(&game, TEST_DT)
		testing.expect(t, !game.boss.wicks[0].snuffed, "standing on a wick snuffed it")

		game.player.position = wick + away * (WICK_RADIUS + PLAYER_SIZE)
		try_start_attack(&game.player, away) // facing away
		strike_boss(&game)
		testing.expect(t, !game.boss.wicks[0].snuffed, "a swing aimed away snuffed it")

		game.player.position = wick + away * (ATTACK_RANGE + WICK_RADIUS + 10)
		game.player.attack_cooldown = 0
		try_start_attack(&game.player, -away)
		strike_boss(&game)
		testing.expect(t, !game.boss.wicks[0].snuffed, "a swing from too far snuffed it")

		test_strike_wick(&game, 0)
		testing.expect(t, game.boss.wicks[0].snuffed, "the strike should snuff it")
		testing.expect_value(t, game.boss.wicks_snuffed, 1)
		testing.expect(t, .Wick_Snuffed in game.events, "no snuffed event")

		// Striking it again does nothing more.
		test_strike_wick(&game, 0)
		testing.expect_value(t, game.boss.wicks_snuffed, 1)
		testing.expect(t, .Wick_Snuffed not_in game.events, "snuffed twice")
	}

	@(test)
	test_snuffing_wicks_wins :: proc(t: ^testing.T) {
		game := test_game_in_room(BEACON_ROOM)
		game.boss.intro_left = 0
		for i in 0 ..< BOSS_WICK_COUNT {
			test_strike_wick(&game, i)
			testing.expectf(t, game.boss.wicks[i].snuffed, "wick %d was not snuffed", i)
			if i < BOSS_WICK_COUNT - 1 do testing.expect(t, !game.boss.exposed, "exposed too early")
		}
		// The last wick exposes the Beacon rather than beating it.
		testing.expect(t, game.boss.exposed, "the Beacon should be exposed")
		testing.expect(t, .Boss_Exposed in game.events, "no exposed event")
		testing.expect(t, !game.boss.defeated, "beaten without being struck")

		// Struck down from just outside its shrunken core light, it starts
		// the defeat scene. When that ends, with the Beacon bursting partway
		// through, act 1 is cleared: health comes back and an upgrade is
		// offered.
		game.health = 30
		test_strike_beacon_down(&game)
		testing.expect(t, game.boss.defeated, "the defeat should have started")
		testing.expect(t, .Boss_Defeated in game.events, "no defeat event")
		testing.expect_value(t, game.state, Game_State.Playing)
		game.boss.intro_left = 0
		shattered := false
		frames := 0
		for game.state == .Playing && frames < 600 {
			game.events = {}
			testing.expect(t, update_boss_cinematics(&game, TEST_DT, false), "the room should stay frozen")
			if .Boss_Shattered in game.events do shattered = true
			frames += 1
		}
		testing.expect(t, shattered, "the Beacon never burst")
		testing.expect_value(t, game.state, Game_State.Choosing_Upgrade)
		testing.expect(t, .Act_Cleared in game.events, "no act cleared event")
		testing.expect_value(t, game.health, game.stats.health_max)
		testing.expectf(t, math.abs(f32(frames) * TEST_DT - BOSS_DEFEAT_TIME) <= 1.5 * TEST_DT, "the defeat took %v s", f32(frames) * TEST_DT)
	}

	// Strikes the Beacon from the left until it falls, standing just outside
	// its exposed core light.
	test_strike_beacon_down :: proc(game: ^Game) {
		game.boss.intro_left = 0 // strikes do nothing during the intro
		game.player.position = BOSS_CENTER - {BOSS_EXPOSED_LIGHT_RADIUS + 5, 0}
		for game.boss.health > 0 && !game.boss.defeated {
			game.events = {}
			game.player.attack_cooldown = 0
			try_start_attack(&game.player, {1, 0})
			strike_boss(game)
		}
	}

	@(test)
	test_striking_the_beacon :: proc(t: ^testing.T) {
		game := test_game_in_room(BEACON_ROOM)
		game.boss.intro_left = 0

		// Before the wicks are out, strikes do nothing.
		game.player.position = BOSS_CENTER - {BOSS_EXPOSED_LIGHT_RADIUS + 5, 0}
		try_start_attack(&game.player, {1, 0})
		strike_boss(&game)
		testing.expect_value(t, game.boss.health, BEACON_HEALTH)

		// Exposed: its core light shrinks so it can be struck from outside it.
		game.boss.exposed = true
		testing.expect(t, !rl.CheckCollisionPointCircle(game.player.position, BOSS_CENTER, boss_core_light_radius(game.boss)), "the striking spot is inside the core light")
		game.player.attack_cooldown = 0
		try_start_attack(&game.player, {1, 0})
		strike_boss(&game)
		testing.expect_value(t, game.boss.health, BEACON_HEALTH - 1)
		testing.expect(t, .Boss_Hit in game.events, "no hit event")
		testing.expect(t, game.boss.hit_flash > 0, "no flash")

		// Swinging away from it, or from too far, misses.
		game.player.attack_cooldown = 0
		try_start_attack(&game.player, {-1, 0})
		strike_boss(&game)
		testing.expect_value(t, game.boss.health, BEACON_HEALTH - 1)
		game.player.position = BOSS_CENTER - {ATTACK_RANGE + BOSS_BODY_RADIUS + 10, 0}
		game.player.attack_cooldown = 0
		try_start_attack(&game.player, {1, 0})
		strike_boss(&game)
		testing.expect_value(t, game.boss.health, BEACON_HEALTH - 1)

		// The last strike starts the defeat, once.
		test_strike_beacon_down(&game)
		testing.expect(t, game.boss.defeated, "not defeated after its last strike")
		testing.expect_value(t, game.boss.health, 0)
	}

	// The intro freezes the room until it ends, and a skip key ends it at once.
	@(test)
	test_boss_intro :: proc(t: ^testing.T) {
		game := test_game_in_room(BEACON_ROOM)
		testing.expect_value(t, game.boss.intro_left, f32(BOSS_INTRO_TIME))
		testing.expect(t, update_boss_cinematics(&game, TEST_DT, false), "the intro should freeze the room")
		testing.expect_value(t, room_camera(&game).target, BOSS_CENTER) // still holding on the Beacon

		frames := 1
		for update_boss_cinematics(&game, TEST_DT, false) && frames < 600 do frames += 1
		testing.expectf(t, math.abs(f32(frames) * TEST_DT - BOSS_INTRO_TIME) <= 1.5 * TEST_DT, "the intro took %v s", f32(frames) * TEST_DT)
		testing.expect(t, !update_boss_cinematics(&game, TEST_DT, false), "the room should run after the intro")

		game = test_game_in_room(BEACON_ROOM)
		update_boss_cinematics(&game, TEST_DT, true)
		testing.expect_value(t, game.boss.intro_left, f32(0))
	}

	@(test)
	test_room_before_boss_leads_to_it :: proc(t: ^testing.T) {
		game := test_game_in_room(BEACON_ROOM - 1)
		game.shards_collected = SHARDS_PER_ROOM
		game.player.position = {game.exit.x + 5, game.exit.y + 5}
		try_exit(&game)
		testing.expect_value(t, game.state, Game_State.Choosing_Upgrade)
		game.room += 1
		generate_room(&game)
		testing.expect(t, is_boss_room(&game), "not the boss room")
		testing.expect_value(t, game.player.position, BOSS_SPAWN)
	}
}
