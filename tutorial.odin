package main

import "core:fmt"
import "core:math"
import rl "vendor:raylib"

// The guided tutorial: one hand-built room before room 1, played the first
// time the player starts a run and again whenever they pick Tutorial on the
// title screen.
//
// The room is a row of small sections, left to right, each teaching one
// thing. Locked gates stand between them, and a gate only opens once the
// player has actually done what its section asks, so nobody reaches the real
// rooms without having moved, felt the light drain them, healed in darkness,
// picked up a shard, dashed, slipped past a lantern bearer and struck down a
// shade. The instruction for the current step is written large above the
// room.
//
// The player cannot die here: health stops at TUTORIAL_MIN_HEALTH, so
// lingering in the light shows the danger without ending the run. The run's
// clock does not run either. Walking out through the exit marks the tutorial
// as done (see Progress) and starts a fresh run at room 1. Tab (Select on a
// controller) skips it at any time, which counts as done too, so a player
// who already knows the game is not made to play it again.

// --- Tunable values ---
TUTORIAL_ROOM        :: 0 // game.room while in the tutorial, the room before room 1
TUTORIAL_COLS        :: 19
TUTORIAL_ROWS        :: 3
TUTORIAL_GATE_ROW    :: 1 // the doorways and gates are in the middle row
TUTORIAL_MIN_HEALTH  :: 10.0
TUTORIAL_MOVE_DISTANCE :: 60.0 // pixels to move before the first gate opens
TUTORIAL_LIGHT_SECONDS :: 1.2  // time to stand in the light, so the drain is seen
TUTORIAL_DARK_SECONDS  :: 1.5  // time back in darkness, so the healing is seen

// Where everything is, in cells. Sections run between the gates' columns.
TUTORIAL_SPAWN_CELL  :: Cell{0, 1}
TUTORIAL_SHADE_CELL  :: Cell{15, 1}
TUTORIAL_BEARER_PATROL :: [2]Cell{{12, 0}, {12, 2}} // up and down across the sneaking section
TUTORIAL_SNEAK_PAST_COL :: 13 // reaching this column means the bearer was passed

// The tutorial's lights, in world pixels: the first to feel, the shard's,
// and the one to dash through.
TUTORIAL_LIGHTS :: [3]Light_Zone {
	{center = {3.5 * MAZE_CELL, 1.5 * MAZE_CELL}, radius = 95},
	{center = {6 * MAZE_CELL, 1.5 * MAZE_CELL}, radius = 85},
	{center = {8.5 * MAZE_CELL, 1.5 * MAZE_CELL}, radius = 110},
}
TUTORIAL_SHARD_LIGHT :: 1 // the shard sits in the middle of this light

TUTORIAL_TEXT_Y        :: 110
TUTORIAL_TEXT_SIZE     :: 32
TUTORIAL_STEP_Y        :: 70
TUTORIAL_STEP_SIZE     :: 20
TUTORIAL_SUBTEXT_GAP   :: 14
TUTORIAL_SUBTEXT_SIZE  :: 22
TUTORIAL_TEXT_COLOR    :: WICK_FLAME_COLOR
TUTORIAL_WARNING_COLOR :: ENEMY_OUTLINE_CHASE
TUTORIAL_SHADOW_COLOR  :: rl.Color{0, 0, 0, 255}
TUTORIAL_SHADOW_OFFSET :: 2
TUTORIAL_SKIP_TEXT     :: "Tab: skip tutorial"
TUTORIAL_SKIP_PAD_TEXT :: "Select: skip tutorial"
TUTORIAL_SKIP_SIZE     :: 20
TUTORIAL_SKIP_MARGIN   :: 36 // pixels from the bottom of the screen
TUTORIAL_GATE_COLOR    :: rl.Color{120, 90, 190, 255}
TUTORIAL_GATE_GLOW     :: rl.Color{170, 140, 230, 70}
TUTORIAL_GATE_BARS     :: 4
TUTORIAL_GATE_PULSE    :: 3.0 // radians per second

#assert(TUTORIAL_COLS <= MAZE_MAX_COLS && TUTORIAL_ROWS <= MAZE_MAX_ROWS)
#assert(len(TUTORIAL_LIGHTS) <= MAX_LIGHT_ZONES)

// --- Data ---
Tutorial_Step :: enum {
	Move,     // walk a little
	Light,    // stand in the light and watch health drain
	Darkness, // step back into darkness and watch it return
	Shard,    // pick up the shard in the light
	Dash,     // dash once
	Sneak,    // get past the lantern bearer
	Shade,    // strike down the shade
	Exit,     // leave through the door to start the run
}

Tutorial_Gate :: struct {
	col:         int,           // the gate stands on the west edge of this column
	opens_after: Tutorial_Step, // it opens once the player is past this step
}

// The gates, west to east, each closing off the next section.
TUTORIAL_GATES :: [6]Tutorial_Gate {
	{col = 2, opens_after = .Move},
	{col = 5, opens_after = .Darkness},
	{col = 7, opens_after = .Shard},
	{col = 10, opens_after = .Dash},
	{col = 14, opens_after = .Sneak},
	{col = 17, opens_after = .Shade},
}

Tutorial :: struct {
	step:      Tutorial_Step,
	step_time: f32,        // seconds spent meeting the current step's condition
	spawn:     rl.Vector2, // for the movement step
}

is_tutorial_room :: proc(game: ^Game) -> bool {
	return game.room == TUTORIAL_ROOM
}

// Starts the tutorial like a new run: full health, no upgrades, and the
// progress and leaderboard kept.
start_tutorial :: proc(game: ^Game) {
	stats := default_run_stats()
	game^ = Game {
		state       = .Playing,
		stats       = stats,
		health      = stats.health_max,
		room        = TUTORIAL_ROOM,
		progress    = game.progress,
		leaderboard = game.leaderboard,
	}
	build_tutorial_room(game)
}

// Starts a run the way the title's Start option does: through the tutorial
// until it has been finished once, straight to room 1 after that.
start_run_or_tutorial :: proc(game: ^Game) {
	if game.progress.tutorial_done do start_run(game)
	else do start_tutorial(game)
}

// Builds the tutorial room: sections with every inner wall removed, divided
// by walls that each have one doorway in the middle row, where a gate
// stands until it opens.
build_tutorial_room :: proc(game: ^Game) {
	maze := &game.maze
	open_maze(maze, TUTORIAL_COLS, TUTORIAL_ROWS)
	gates := TUTORIAL_GATES
	for gate in gates {
		for r in 0 ..< TUTORIAL_ROWS {
			maze.wall_east[r][gate.col - 1] = r != TUTORIAL_GATE_ROW
		}
	}
	game.tutorial = Tutorial{spawn = cell_center(TUTORIAL_SPAWN_CELL)}
	game.player = new_player(game.tutorial.spawn, game.stats.dash_charges_max)
	game.finisher = {}

	lights := TUTORIAL_LIGHTS
	for light, i in lights do game.light_zones[i] = light
	game.light_zone_count = len(lights)

	// One shard to find; the others count as already found, so they are not
	// drawn and no arrow points to them.
	game.shards_collected = 0
	for &shard, i in game.shards {
		shard = Shard{position = lights[TUTORIAL_SHARD_LIGHT].center, collected = i > 0}
	}

	patrol := TUTORIAL_BEARER_PATROL
	start := cell_center(patrol[0])
	game.enemies[0] = Enemy {
		position      = start,
		state         = .Wander,
		wander_target = start,
		patrol        = {start, cell_center(patrol[1])},
		patrol_leg    = 1,
	}
	game.enemy_count = 1

	shade_position := cell_center(TUTORIAL_SHADE_CELL)
	game.shades[0] = Shade{position = shade_position, health = SHADE_HEALTH, wander_target = shade_position}
	game.shade_count = 1
	game.moth_count = 0

	exit_center := cell_center({TUTORIAL_COLS - 1, TUTORIAL_GATE_ROW})
	game.exit = rl.Rectangle {
		x      = f32(TUTORIAL_COLS) * MAZE_CELL - WALL_THICKNESS / 2 - EXIT_MARGIN - EXIT_SIZE.x,
		y      = exit_center.y - EXIT_SIZE.y / 2,
		width  = EXIT_SIZE.x,
		height = EXIT_SIZE.y,
	}
	build_tutorial_walls(game)
}

// The gate standing in a doorway, as a wall.
tutorial_gate_rect :: proc(gate: Tutorial_Gate) -> rl.Rectangle {
	return {f32(gate.col) * MAZE_CELL - WALL_THICKNESS / 2, TUTORIAL_GATE_ROW * MAZE_CELL, WALL_THICKNESS, MAZE_CELL}
}

is_gate_open :: proc(game: ^Game, gate: Tutorial_Gate) -> bool {
	return game.tutorial.step > gate.opens_after
}

// Builds the walls with every closed gate as an extra wall, so gates block
// the player, the bearer, the shade and the light alike.
build_tutorial_walls :: proc(game: ^Game) {
	closed: [len(TUTORIAL_GATES)]rl.Rectangle
	count := 0
	gates := TUTORIAL_GATES
	for gate in gates {
		if is_gate_open(game, gate) do continue
		closed[count] = tutorial_gate_rect(gate)
		count += 1
	}
	build_walls(&game.maze, closed[:count])
}

// Checks the current step each frame and moves on once it is done, opening
// the gate it unlocks. Called while playing in the tutorial room.
update_tutorial :: proc(game: ^Game, dt: f32) {
	if .Skip_Tutorial in game.input.pressed {
		finish_tutorial(game)
		return
	}
	tutorial := &game.tutorial
	lit := is_lit(game, game.player.position)
	done := false
	switch tutorial.step {
	case .Move:
		done = rl.Vector2Distance(game.player.position, tutorial.spawn) >= TUTORIAL_MOVE_DISTANCE
	case .Light:
		if lit do tutorial.step_time += dt
		done = tutorial.step_time >= TUTORIAL_LIGHT_SECONDS
	case .Darkness:
		if !lit do tutorial.step_time += dt
		done = tutorial.step_time >= TUTORIAL_DARK_SECONDS
	case .Shard:
		done = game.shards_collected >= 1
	case .Dash:
		done = .Dash in game.events
	case .Sneak:
		done = game.player.position.x >= f32(TUTORIAL_SNEAK_PAST_COL) * MAZE_CELL + PLAYER_SIZE
	case .Shade:
		done = !any_shade_alive(game)
	case .Exit:
		if rl.CheckCollisionRecs(player_rectangle(game.player), game.exit) do finish_tutorial(game)
		return
	}
	if done do advance_tutorial(game)
}

// Moves on to the next step, opening any gate that was waiting for it.
advance_tutorial :: proc(game: ^Game) {
	before := game.tutorial.step
	game.tutorial.step = Tutorial_Step(int(before) + 1)
	game.tutorial.step_time = 0
	gates := TUTORIAL_GATES
	for gate in gates {
		if gate.opens_after == before {
			build_tutorial_walls(game)
			game.events += {.Gate_Opened}
		}
	}
}

// Remembers that the tutorial has been finished or skipped, and starts the
// run proper.
finish_tutorial :: proc(game: ^Game) {
	game.progress.tutorial_done = true
	start_run(game)
	// Marked after start_run, which clears the flag along with the rest of
	// the old run.
	game.progress_changed = true
}

any_enemy_chasing :: proc(game: ^Game) -> bool {
	for enemy in game.enemies[:game.enemy_count] {
		if enemy.state == .Chase do return true
	}
	return false
}

// Whether the exit is open: in the tutorial once the last step is reached,
// elsewhere once every shard is collected.
is_exit_open :: proc(game: ^Game) -> bool {
	if is_tutorial_room(game) do return game.tutorial.step == .Exit
	return game.shards_collected >= SHARDS_PER_ROOM
}

// --- Words ---

// The instruction for a step, naming controller buttons when the player is
// using a controller.
tutorial_text :: proc(step: Tutorial_Step, gamepad: bool) -> cstring {
	switch step {
	case .Move:     return gamepad ? "Move with the left stick" : "Move with WASD"
	case .Light:    return "Step into the light, and watch your health bar"
	case .Darkness: return "Light drains your health! Get back into the darkness"
	case .Shard:    return "Shards hide in the light. Grab this one, then get out"
	case .Dash:     return gamepad ? "Press A to dash through the light" : "Press Space to dash through the light"
	case .Sneak:    return "Lantern bearers chase you if they spot you in light"
	case .Shade:    return gamepad ? "Shades hunt in the dark. Strike it twice with X" : "Shades hunt in the dark. Strike it twice with J or a click"
	case .Exit:     return "That's everything. Go through the door to begin your run"
	}
	return ""
}

// A smaller line under the instruction, adding why it matters, or a warning
// when the player is in trouble.
tutorial_subtext :: proc(game: ^Game) -> cstring {
	if game.tutorial.step == .Sneak && any_enemy_chasing(game) do return "Spotted! Get out of the light and it will lose you"
	switch game.tutorial.step {
	case .Move:     return "Gates open as you learn each thing"
	case .Light:    return "Light hurts you here"
	case .Darkness: return "Darkness restores your health"
	case .Shard:    return "Every room hides shards in its lights. Collect them all to open the exit"
	case .Dash:     return "Dashes recharge while you stand in darkness"
	case .Sneak:    return "Slip past in the dark: watch its lantern and wait for your moment"
	case .Shade:    return "Striking one down gives you health back"
	case .Exit:     return ""
	}
	return ""
}

// --- Drawing ---

// Draws the closed gates over their walls: glowing bars, so they look like
// something that will open rather than more wall.
draw_tutorial_gates :: proc(game: ^Game) {
	pulse := 0.7 + 0.3 * f32(math.sin(rl.GetTime() * TUTORIAL_GATE_PULSE))
	gates := TUTORIAL_GATES
	for gate in gates {
		if is_gate_open(game, gate) do continue
		rect := tutorial_gate_rect(gate)
		rl.DrawRectangleRec({rect.x - 6, rect.y, rect.width + 12, rect.height}, rl.Fade(TUTORIAL_GATE_GLOW, pulse))
		rl.DrawRectangleRec(rect, BACKGROUND_COLOR)
		for i in 0 ..< TUTORIAL_GATE_BARS {
			y := rect.y + (f32(i) + 0.5) * rect.height / TUTORIAL_GATE_BARS
			rl.DrawLineEx({rect.x, y}, {rect.x + rect.width, y}, 3, TUTORIAL_GATE_COLOR)
		}
		rl.DrawRectangleLinesEx(rect, 2, TUTORIAL_GATE_COLOR)
	}
}

// Draws the step count and the current instruction above the room, with the
// smaller line beneath.
draw_tutorial_text :: proc(game: ^Game) {
	step_line := fmt.ctprintf("TUTORIAL   %d / %d", int(game.tutorial.step) + 1, len(Tutorial_Step))
	draw_centered_text_color(step_line, TUTORIAL_STEP_Y, TUTORIAL_STEP_SIZE, TITLE_DIM_TEXT_COLOR)
	draw_shadowed_centered_text(tutorial_text(game.tutorial.step, game.input.using_gamepad), TUTORIAL_TEXT_Y, TUTORIAL_TEXT_SIZE, TUTORIAL_TEXT_COLOR)
	subtext := tutorial_subtext(game)
	if subtext != "" {
		color := game.tutorial.step == .Sneak && any_enemy_chasing(game) ? TUTORIAL_WARNING_COLOR : TEXT_COLOR
		draw_shadowed_centered_text(subtext, TUTORIAL_TEXT_Y + TUTORIAL_TEXT_SIZE + TUTORIAL_SUBTEXT_GAP, TUTORIAL_SUBTEXT_SIZE, color)
	}
	skip: cstring = game.input.using_gamepad ? TUTORIAL_SKIP_PAD_TEXT : TUTORIAL_SKIP_TEXT
	draw_centered_text_color(skip, WINDOW_HEIGHT - TUTORIAL_SKIP_MARGIN - TUTORIAL_SKIP_SIZE, TUTORIAL_SKIP_SIZE, TITLE_DIM_TEXT_COLOR)
}

draw_shadowed_centered_text :: proc(text: cstring, y, size: i32, color: rl.Color) {
	x := (WINDOW_WIDTH - rl.MeasureText(text, size)) / 2
	rl.DrawText(text, x + TUTORIAL_SHADOW_OFFSET, y + TUTORIAL_SHADOW_OFFSET, size, TUTORIAL_SHADOW_COLOR)
	rl.DrawText(text, x, y, size, color)
}
