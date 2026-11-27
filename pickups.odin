package main

import rl "vendor:raylib"

// Picks up any shard the player's square touches.
collect_shards :: proc(game: ^Game) {
	player_rect := player_rectangle(game.player)
	for &shard in game.shards {
		if shard.collected do continue
		if rl.CheckCollisionCircleRec(shard.position, SHARD_RADIUS, player_rect) {
			shard.collected = true
			game.shards_collected += 1
			game.events += {.Shard_Collected}
			if game.shards_collected == SHARDS_PER_ROOM do game.events += {.Exit_Unlocked}
		}
	}
}

// Once every shard is collected, touching the exit opens the upgrade choice
// before the next room, or wins the run after the last room.
try_exit :: proc(game: ^Game) {
	if game.shards_collected < SHARDS_PER_ROOM do return
	if !rl.CheckCollisionRecs(player_rectangle(game.player), game.exit) do return

	if game.room >= ROOMS_PER_RUN {
		game.state = .Run_Won
		game.events += {.Run_Won}
		return
	}
	roll_upgrade_offers(game)
	game.state = .Choosing_Upgrade
}
