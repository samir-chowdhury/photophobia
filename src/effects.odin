package main

import "core:math"
import "core:math/rand"
import rl "vendor:raylib"

// Visual feedback that does not affect the rules: a glow at the screen edges
// while the player is lit, particles for dashes, shards and wicks, and fades
// between rooms. Like Audio, this lives outside Game, so the game logic never
// depends on it. It watches the game each frame to notice what changed.

// --- Tunable values ---
MAX_PARTICLES :: 256

// The glow creeps in from the screen edges while the player is lit, and gets
// stronger as health runs out. A red layer over it says health is draining.
GLOW_SIZE         :: 90.0  // pixels the glow reaches in from each edge
GLOW_MAX_ALPHA    :: 60.0  // 0..255, at full strength; playtesting found 150 and 100 too strong
GLOW_MIN_STRENGTH :: 0.2   // strength while lit with full health
GLOW_FADE_RATE    :: 6.0   // how fast the glow follows the light, per second
GLOW_COLOR        :: rl.Color{255, 230, 170, 255}
GLOW_DRAIN_COLOR  :: rl.Color{220, 40, 40, 255} // the red layer, as strong as the glow
GLOW_DRAIN_ALPHA  :: 50.0  // 0..255, the red layer at full strength

DASH_GHOST_LIFE  :: 0.18 // seconds each afterimage lasts
DASH_GHOST_ALPHA :: 0.5

SHARD_SPARK_COUNT :: 14
SHARD_SPARK_SPEED :: [2]f32{60, 160} // pixels per second, min and max
SHARD_SPARK_LIFE  :: 0.5
SHARD_SPARK_SIZE  :: 3.0

WICK_SPARK_COUNT :: 20
WICK_SPARK_SPEED :: [2]f32{80, 220}
WICK_SPARK_LIFE  :: 0.7
WICK_SPARK_SIZE  :: 3.5
WICK_RING_RADIUS :: 80.0 // how far the ring spreads before it is gone
WICK_RING_LIFE   :: 0.5
WICK_RING_WIDTH  :: 3.0

// A struck-down shade bursts into violet sparks, and a ring closes in on the
// player to show the health it gave back.
SHADE_SPARK_COUNT  :: 18
SHADE_SPARK_SPEED  :: [2]f32{70, 200}
SHADE_SPARK_LIFE   :: 0.6
SHADE_SPARK_SIZE   :: 3.5
SHADE_SPARK_COLOR  :: rl.Color{150, 110, 220, 255}
HEAL_RING_RADIUS   :: 60.0 // where the ring starts before closing in
HEAL_RING_LIFE     :: 0.4
HEAL_RING_COLOR    :: rl.Color{170, 140, 230, 255}

// Being touched by a shade flashes red at the screen edges, like the light glow.
// A boss's defeat: a shower of embers as it is struck down, then a
// burst of light, two great rings and a white flash when it shatters.
BOSS_FAIL_SPARKS     :: 24
BOSS_HIT_SPARKS      :: 12 // when a strike lands on a boss
BOSS_BLOCK_SPARKS    :: 6  // when a strike reaches a boss but cannot hurt it
BOSS_BLOCK_COLOR     :: rl.Color{150, 140, 170, 255}
BOSS_SHATTER_SPARKS  :: 70
BOSS_SHATTER_SPEED   :: [2]f32{150, 520}
BOSS_SHATTER_LIFE    :: 1.1
BOSS_SHATTER_RING    :: 520.0 // how far the rings spread
BOSS_SHATTER_FLASH   :: 0.9   // seconds the white flash takes to fade
BOSS_SHATTER_COLOR   :: rl.Color{255, 245, 215, 255}

MOTH_DUST_COUNT :: 12 // pale dust when a moth is swatted
MOTH_DUST_SPEED :: [2]f32{40, 140}
MOTH_DUST_LIFE  :: 0.5
MOTH_DUST_SIZE  :: 2.5

HURT_FLASH_TIME  :: 0.4 // seconds the flash takes to fade
HURT_FLASH_ALPHA :: 110.0 // 0..255 at the start of the flash
HURT_COLOR       :: rl.Color{200, 30, 50, 255}

SPARK_DRAG :: 3.0 // sparks lose this fraction of their speed per second

ROOM_FADE_TIME      :: 0.5 // seconds of fading in from black
GAME_OVER_FADE_TIME :: 0.8 // seconds of fading out of the white flash

// --- Data ---
Particle_Kind :: enum {
	Spark,        // a dot that flies outwards and slows down
	Ghost,        // a fading copy of the player's cloak
	Ring,         // a circle that spreads outwards
	Closing_Ring, // a circle that shrinks inwards, following the player
}

Particle :: struct {
	kind:     Particle_Kind,
	position: rl.Vector2,
	velocity: rl.Vector2,
	life:     f32, // seconds left
	max_life: f32,
	size:     f32, // spark radius, or the ring's final radius
	color:    rl.Color,
}

Effects :: struct {
	particles:      [MAX_PARTICLES]Particle,
	particle_count: int,
	glow:           f32, // 0..1, eased towards the target each frame
	hurt:           f32, // 0..1, the red flash after the player is touched

	fade:       f32, // 1 is fully covered, 0 is clear
	fade_time:  f32, // seconds the current fade takes
	fade_color: rl.Color,

	// What the game looked like last frame, to notice changes.
	last_state:        Game_State,
	last_room:         int,
	last_shards_done:  [SHARDS_PER_ROOM]bool,
	last_wicks_done:   [BOSS_WICK_COUNT]bool,
	last_shades_alive: [MAX_SHADES]bool,
	last_moths_alive:  [MAX_MOTHS]bool,
	player_position:   rl.Vector2, // for rings that follow the player
}

// Compares the game with last frame and starts the matching effects, then
// moves everything along. Nothing moves while paused.
update_effects :: proc(effects: ^Effects, game: ^Game, dt: f32) {
	if game.state == .Paused || game.state == .Settings {
		effects.last_state = game.state
		return
	}
	detect_changes(effects, game)

	for i := 0; i < effects.particle_count; {
		p := &effects.particles[i]
		p.life -= dt
		if p.life <= 0 {
			// Swap with the last one: order does not matter, and it avoids shifting.
			effects.particle_count -= 1
			effects.particles[i] = effects.particles[effects.particle_count]
			continue
		}
		p.position += p.velocity * dt
		p.velocity *= max(0, 1 - SPARK_DRAG * dt)
		i += 1
	}

	if game.state == .Playing && is_dashing(game.player) {
		spawn_particle(effects, Particle {
			kind     = .Ghost,
			position = game.player.position,
			life     = DASH_GHOST_LIFE,
			max_life = DASH_GHOST_LIFE,
			color    = PLAYER_DASH_COLOR,
		})
	}

	target: f32 = 0
	if game.state == .Playing && is_lit(game, game.player.position) {
		danger := 1 - game.health / game.stats.health_max
		target = GLOW_MIN_STRENGTH + (1 - GLOW_MIN_STRENGTH) * danger
	}
	effects.glow += (target - effects.glow) * min(1, GLOW_FADE_RATE * dt)

	if .Player_Hurt in game.events do effects.hurt = 1
	if .Boss_Exposed in game.events {
		spawn_particle(effects, Particle{kind = .Ring, position = BOSS_CENTER, life = 0.6, max_life = 0.6, size = BOSS_CORE_LIGHT_RADIUS, color = WICK_FLAME_COLOR})
	}
	if .Boss_Hit in game.events {
		burst(effects, game.boss.position, BOSS_HIT_SPARKS, WICK_SPARK_SPEED, WICK_SPARK_LIFE, WICK_SPARK_SIZE, BOSS_SHATTER_COLOR)
	}
	if .Boss_Defeated in game.events {
		burst(effects, game.boss.position, BOSS_FAIL_SPARKS, WICK_SPARK_SPEED, WICK_SPARK_LIFE, WICK_SPARK_SIZE, WICK_FLAME_COLOR)
	}
	if .Boss_Shattered in game.events {
		burst(effects, game.boss.position, BOSS_SHATTER_SPARKS, BOSS_SHATTER_SPEED, BOSS_SHATTER_LIFE, WICK_SPARK_SIZE + 1, BOSS_SHATTER_COLOR)
		burst(effects, game.boss.position, BOSS_FAIL_SPARKS, BOSS_SHATTER_SPEED, BOSS_SHATTER_LIFE, WICK_SPARK_SIZE, WICK_FLAME_COLOR)
		for life in ([2]f32{0.7, 1.1}) {
			spawn_particle(effects, Particle{kind = .Ring, position = game.boss.position, life = life, max_life = life, size = BOSS_SHATTER_RING, color = BOSS_SHATTER_COLOR})
		}
		start_fade(effects, rl.WHITE, BOSS_SHATTER_FLASH)
	}
	// The Hollow's candles, which have no list of their own here: the boss
	// notes where the change happened.
	if game.boss.kind == .Hollow && is_boss_room(game) {
		if .Wick_Snuffed in game.events {
			burst(effects, game.boss.spark_at, WICK_SPARK_COUNT, WICK_SPARK_SPEED, WICK_SPARK_LIFE, WICK_SPARK_SIZE, WICK_FLAME_COLOR)
		}
		if .Candle_Lit in game.events {
			burst(effects, game.boss.spark_at, WICK_SPARK_COUNT, WICK_SPARK_SPEED, WICK_SPARK_LIFE, WICK_SPARK_SIZE, CANDLE_FLAME_CORE)
			spawn_particle(effects, Particle{kind = .Ring, position = game.boss.spark_at, life = WICK_RING_LIFE, max_life = WICK_RING_LIFE, size = WICK_RING_RADIUS, color = WICK_FLAME_COLOR})
		}
	}
	if .Boss_Blocked in game.events {
		burst(effects, game.boss.position, BOSS_BLOCK_SPARKS, WICK_SPARK_SPEED, WICK_SPARK_LIFE, WICK_SPARK_SIZE, BOSS_BLOCK_COLOR)
	}
	effects.hurt = max(0, effects.hurt - dt / HURT_FLASH_TIME)

	if effects.fade > 0 do effects.fade = max(0, effects.fade - dt / effects.fade_time)
}

// Starts fades on room and screen changes, and bursts where a shard was
// collected or a wick was snuffed since last frame.
detect_changes :: proc(effects: ^Effects, game: ^Game) {
	state_changed := game.state != effects.last_state
	room_changed := game.room != effects.last_room
	from_a_screen := effects.last_state == .Title || effects.last_state == .Game_Over || effects.last_state == .Run_Won

	switch {
	case state_changed && game.state == .Game_Over:
		start_fade(effects, rl.WHITE, GAME_OVER_FADE_TIME)
	case state_changed && game.state == .Run_Won:
		start_fade(effects, rl.BLACK, ROOM_FADE_TIME)
	case room_changed || (state_changed && game.state == .Playing && from_a_screen):
		start_fade(effects, rl.BLACK, ROOM_FADE_TIME)
	}

	// A new room has fresh shards and wicks, so they are not bursts.
	if room_changed || from_a_screen {
		for &done, i in effects.last_shards_done do done = game.shards[i].collected
		for &done, i in effects.last_wicks_done do done = game.boss.wicks[i].snuffed
		for &alive, i in effects.last_shades_alive do alive = is_shade_alive(game.shades[i])
		for &alive, i in effects.last_moths_alive do alive = game.moths[i].alive
	}
	effects.player_position = game.player.position

	for shard, i in game.shards {
		if shard.collected && !effects.last_shards_done[i] {
			burst(effects, shard.position, SHARD_SPARK_COUNT, SHARD_SPARK_SPEED, SHARD_SPARK_LIFE, SHARD_SPARK_SIZE, SHARD_OUTLINE_COLOR)
		}
		effects.last_shards_done[i] = shard.collected
	}
	for wick, i in game.boss.wicks {
		if wick.snuffed && !effects.last_wicks_done[i] {
			burst(effects, wick.position, WICK_SPARK_COUNT, WICK_SPARK_SPEED, WICK_SPARK_LIFE, WICK_SPARK_SIZE, WICK_FLAME_COLOR)
			spawn_particle(effects, Particle {
				kind     = .Ring,
				position = wick.position,
				life     = WICK_RING_LIFE,
				max_life = WICK_RING_LIFE,
				size     = WICK_RING_RADIUS,
				color    = WICK_FLAME_COLOR,
			})
		}
		effects.last_wicks_done[i] = wick.snuffed
	}

	for shade, i in game.shades {
		alive := is_shade_alive(shade)
		if !alive && effects.last_shades_alive[i] {
			burst(effects, shade.position, SHADE_SPARK_COUNT, SHADE_SPARK_SPEED, SHADE_SPARK_LIFE, SHADE_SPARK_SIZE, SHADE_SPARK_COLOR)
			spawn_particle(effects, Particle {
				kind     = .Closing_Ring,
				life     = HEAL_RING_LIFE,
				max_life = HEAL_RING_LIFE,
				size     = HEAL_RING_RADIUS,
				color    = HEAL_RING_COLOR,
			})
		}
		effects.last_shades_alive[i] = alive
	}
	for moth, i in game.moths {
		if !moth.alive && effects.last_moths_alive[i] {
			burst(effects, moth.position, MOTH_DUST_COUNT, MOTH_DUST_SPEED, MOTH_DUST_LIFE, MOTH_DUST_SIZE, MOTH_WING_SPOT_COLOR)
		}
		effects.last_moths_alive[i] = moth.alive
	}

	effects.last_state = game.state
	effects.last_room = game.room
}

start_fade :: proc(effects: ^Effects, color: rl.Color, time: f32) {
	effects.fade = 1
	effects.fade_time = time
	effects.fade_color = color
}

// Throws `count` sparks out from `position` in random directions.
burst :: proc(effects: ^Effects, position: rl.Vector2, count: int, speed: [2]f32, life, size: f32, color: rl.Color) {
	for _ in 0 ..< count {
		angle := rand.float32_range(0, 2 * math.PI)
		spawn_particle(effects, Particle {
			kind     = .Spark,
			position = position,
			velocity = rl.Vector2{math.cos(angle), math.sin(angle)} * rand.float32_range(speed[0], speed[1]),
			life     = life,
			max_life = life,
			size     = size,
			color    = color,
		})
	}
}

// Adds a particle, or drops it if the list is full. Dropping a spark is
// invisible in practice and keeps the list a fixed size.
spawn_particle :: proc(effects: ^Effects, particle: Particle) {
	if effects.particle_count >= MAX_PARTICLES do return
	effects.particles[effects.particle_count] = particle
	effects.particle_count += 1
}

draw_particles :: proc(effects: ^Effects) {
	for p in effects.particles[:effects.particle_count] {
		left := p.life / p.max_life // 1 when new, 0 when gone
		switch p.kind {
		case .Spark:
			rl.DrawCircleV(p.position, p.size * left, rl.Fade(p.color, left))
		case .Ghost:
			draw_player_silhouette(p.position, rl.Fade(p.color, DASH_GHOST_ALPHA * left))
		case .Ring:
			radius := p.size * (1 - left)
			rl.DrawRing(p.position, max(0, radius - WICK_RING_WIDTH), radius, 0, 360, 48, rl.Fade(p.color, left))
		case .Closing_Ring:
			radius := PLAYER_SIZE / 2 + (p.size - PLAYER_SIZE / 2) * left
			rl.DrawRing(effects.player_position, radius - WICK_RING_WIDTH, radius, 0, 360, 48, rl.Fade(p.color, left))
		}
	}
}

// Draws the light glow and the red hurt flash at the screen edges.
draw_glow :: proc(effects: ^Effects) {
	draw_edge_glow(GLOW_COLOR, GLOW_MAX_ALPHA * effects.glow)
	draw_edge_glow(GLOW_DRAIN_COLOR, GLOW_DRAIN_ALPHA * effects.glow)
	draw_edge_glow(HURT_COLOR, HURT_FLASH_ALPHA * effects.hurt)
}

// Draws four gradients fading inwards from the screen edges. `alpha` is
// 0..255 at the very edge.
draw_edge_glow :: proc(color: rl.Color, alpha: f32) {
	if alpha < 1 do return
	edge := color
	edge.a = u8(alpha)
	clear := color
	clear.a = 0
	size: i32 = GLOW_SIZE

	rl.DrawRectangleGradientV(0, 0, WINDOW_WIDTH, size, edge, clear)
	rl.DrawRectangleGradientV(0, WINDOW_HEIGHT - size, WINDOW_WIDTH, size, clear, edge)
	rl.DrawRectangleGradientH(0, 0, size, WINDOW_HEIGHT, edge, clear)
	rl.DrawRectangleGradientH(WINDOW_WIDTH - size, 0, size, WINDOW_HEIGHT, clear, edge)
}

// Covers the whole screen with the fade color, drawn last so it is on top.
draw_fade :: proc(effects: ^Effects) {
	if effects.fade <= 0 do return
	rl.DrawRectangle(0, 0, WINDOW_WIDTH, WINDOW_HEIGHT, rl.Fade(effects.fade_color, effects.fade))
}
