package main

import "core:math/rand"
import rl "vendor:raylib"

// Rooms are mazes: a grid of cells with walls between them. The walls are
// carved into a maze, a few extra walls are knocked out so there are loops to
// run around a lantern bearer, and some 2x2 blocks are opened into chambers
// that hold the lights. Each room is bigger than the last, so the camera
// follows the player once a room no longer fits on screen.
//
// Every wall is also kept as a rectangle. Movement, line of sight and the
// paths enemies follow are all worked out from those rectangles, so the boss
// arena, which has pillars instead of maze walls, works the same way.

// --- Tunable values ---
MAZE_CELL      :: 112.0 // pixels per cell, wall to wall
WALL_THICKNESS :: 16.0  // corridors are MAZE_CELL - WALL_THICKNESS = 96 px wide

// Rooms grow by MAZE_COLS_ADDED and MAZE_ROWS_ADDED cells per step of
// difficulty (see room_difficulty). The first room is exactly one screen, so
// its camera does not move.
MAZE_COLS_FIRST  :: 11
MAZE_ROWS_FIRST  :: 6
MAZE_COLS_ADDED  :: 2
MAZE_ROWS_ADDED  :: 1
MAZE_LOOP_CHANCE :: 0.12 // chance that each remaining inner wall is knocked out to make a loop
MAZE_MAX_COLS    :: MAZE_COLS_FIRST + (MAX_DIFFICULTY - 1) * MAZE_COLS_ADDED
MAZE_MAX_ROWS    :: MAZE_ROWS_FIRST + (MAX_DIFFICULTY - 1) * MAZE_ROWS_ADDED
MAX_WALLS        :: 2 * MAZE_MAX_COLS * MAZE_MAX_ROWS + 4 + MAX_PILLARS
MAX_PILLARS      :: 16

PASSAGE_HALF_WIDTH :: 14.0 // half the width an enemy needs to pass between two cells
MOVE_SUBSTEP       :: 6.0  // longest single move, in pixels, so a fast dash cannot skip through a wall
CAMERA_MARGIN      :: 24.0 // pixels of the outside shown beyond the maze edge

// Two players side by side must fit in a corridor, so there is room to dodge.
#assert(MAZE_CELL - WALL_THICKNESS > 2 * PLAYER_SIZE)

// --- Data ---
Cell :: [2]int // column, row

Maze :: struct {
	cols, rows: int,
	// Walls on the right and bottom side of each cell, used while carving.
	wall_east:  [MAZE_MAX_ROWS][MAZE_MAX_COLS]bool,
	wall_south: [MAZE_MAX_ROWS][MAZE_MAX_COLS]bool,
	// Whether an enemy fits through to the next cell, worked out from `walls`.
	open_east:  [MAZE_MAX_ROWS][MAZE_MAX_COLS]bool,
	open_south: [MAZE_MAX_ROWS][MAZE_MAX_COLS]bool,
	walls:      [MAX_WALLS]rl.Rectangle,
	wall_count: int,
}

// Cell distances from one cell, filled in by maze_distances. -1 means the cell
// cannot be reached.
Maze_Distances :: [MAZE_MAX_ROWS][MAZE_MAX_COLS]int

// The grid size of maze room `room`.
maze_size_for_room :: proc(room: int) -> (cols, rows: int) {
	step := room_difficulty(room) - 1
	return MAZE_COLS_FIRST + step * MAZE_COLS_ADDED, MAZE_ROWS_FIRST + step * MAZE_ROWS_ADDED
}

// --- Building ---

// Carves a perfect maze (exactly one route between any two cells) with a
// depth-first search: walk to a random unvisited neighbour, knocking down the
// wall between, and back up when stuck. The rectangles are not built yet, so
// chambers and loops can still be added before calling build_walls.
carve_maze :: proc(maze: ^Maze, cols, rows: int) {
	maze^ = Maze{cols = cols, rows = rows}
	for r in 0 ..< rows {
		for c in 0 ..< cols {
			maze.wall_east[r][c] = c < cols - 1
			maze.wall_south[r][c] = r < rows - 1
		}
	}

	visited: [MAZE_MAX_ROWS][MAZE_MAX_COLS]bool
	stack: [MAZE_MAX_ROWS * MAZE_MAX_COLS]Cell
	top := 0
	start := random_cell(maze)
	visited[start.y][start.x] = true
	stack[0] = start
	top = 1

	for top > 0 {
		cell := stack[top - 1]
		options: [4]Cell
		count := 0
		for step in ([4]Cell{{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) {
			next := cell + step
			if !is_cell_inside(maze, next) || visited[next.y][next.x] do continue
			options[count] = next
			count += 1
		}
		if count == 0 {
			top -= 1
			continue
		}
		next := options[rand.int_max(count)]
		remove_wall_between(maze, cell, next)
		visited[next.y][next.x] = true
		stack[top] = next
		top += 1
	}
	sync_open_with_walls(maze)
}

// An empty grid with only the outer walls, for the boss arena.
open_maze :: proc(maze: ^Maze, cols, rows: int) {
	maze^ = Maze{cols = cols, rows = rows}
}

// Removes the wall between two cells that are next to each other.
remove_wall_between :: proc(maze: ^Maze, a, b: Cell) {
	low := Cell{min(a.x, b.x), min(a.y, b.y)}
	if a.y == b.y {
		maze.wall_east[low.y][low.x] = false
	} else {
		maze.wall_south[low.y][low.x] = false
	}
}

// Opens the 2x2 block of cells whose top-left cell is `corner` into one room.
open_chamber :: proc(maze: ^Maze, corner: Cell) {
	c, r := corner.x, corner.y
	maze.wall_east[r][c] = false
	maze.wall_east[r + 1][c] = false
	maze.wall_south[r][c] = false
	maze.wall_south[r][c + 1] = false
}

// Knocks out some of the remaining inner walls, so the maze has loops and a
// lantern bearer in one corridor can be avoided by going round.
add_loops :: proc(maze: ^Maze, chance: f32) {
	for r in 0 ..< maze.rows {
		for c in 0 ..< maze.cols {
			if maze.wall_east[r][c] && rand.float32() < chance do maze.wall_east[r][c] = false
			if maze.wall_south[r][c] && rand.float32() < chance do maze.wall_south[r][c] = false
		}
	}
}

// Turns the walls into rectangles: the outer border, one rectangle per inner
// wall (each reaching half a wall into the corners so corners are filled),
// and any extra pillars. Then works out which neighbouring cells are open.
build_walls :: proc(maze: ^Maze, pillars: []rl.Rectangle = nil) {
	size := maze_world_size(maze^)
	t := f32(WALL_THICKNESS)
	maze.wall_count = 0
	add_wall(maze, {-t / 2, -t / 2, size.x + t, t})
	add_wall(maze, {-t / 2, size.y - t / 2, size.x + t, t})
	add_wall(maze, {-t / 2, -t / 2, t, size.y + t})
	add_wall(maze, {size.x - t / 2, -t / 2, t, size.y + t})

	for r in 0 ..< maze.rows {
		for c in 0 ..< maze.cols {
			x := f32(c) * MAZE_CELL
			y := f32(r) * MAZE_CELL
			if maze.wall_east[r][c] do add_wall(maze, {x + MAZE_CELL - t / 2, y - t / 2, t, MAZE_CELL + t})
			if maze.wall_south[r][c] do add_wall(maze, {x - t / 2, y + MAZE_CELL - t / 2, MAZE_CELL + t, t})
		}
	}
	for pillar in pillars do add_wall(maze, pillar)

	// A passage is open when a strip as wide as an enemy, from one cell's
	// center to the next, touches no wall.
	for r in 0 ..< maze.rows {
		for c in 0 ..< maze.cols {
			center := cell_center({c, r})
			east := rl.Rectangle{center.x, center.y - PASSAGE_HALF_WIDTH, MAZE_CELL, 2 * PASSAGE_HALF_WIDTH}
			south := rl.Rectangle{center.x - PASSAGE_HALF_WIDTH, center.y, 2 * PASSAGE_HALF_WIDTH, MAZE_CELL}
			maze.open_east[r][c] = c < maze.cols - 1 && !rect_hits_wall(maze, east)
			maze.open_south[r][c] = r < maze.rows - 1 && !rect_hits_wall(maze, south)
		}
	}
}

add_wall :: proc(maze: ^Maze, wall: rl.Rectangle) {
	if maze.wall_count >= MAX_WALLS do return
	maze.walls[maze.wall_count] = wall
	maze.wall_count += 1
}

// Copies the carved walls into the open flags, so distances can be measured
// before the rectangles exist.
sync_open_with_walls :: proc(maze: ^Maze) {
	for r in 0 ..< maze.rows {
		for c in 0 ..< maze.cols {
			maze.open_east[r][c] = c < maze.cols - 1 && !maze.wall_east[r][c]
			maze.open_south[r][c] = r < maze.rows - 1 && !maze.wall_south[r][c]
		}
	}
}

// --- Cells ---

maze_world_size :: proc(maze: Maze) -> rl.Vector2 {
	return {f32(maze.cols) * MAZE_CELL, f32(maze.rows) * MAZE_CELL}
}

cell_center :: proc(cell: Cell) -> rl.Vector2 {
	return {(f32(cell.x) + 0.5) * MAZE_CELL, (f32(cell.y) + 0.5) * MAZE_CELL}
}

// The cell a point is in, clamped to the grid.
cell_of :: proc(maze: ^Maze, point: rl.Vector2) -> Cell {
	return {
		clamp(int(point.x / MAZE_CELL), 0, max(0, maze.cols - 1)),
		clamp(int(point.y / MAZE_CELL), 0, max(0, maze.rows - 1)),
	}
}

is_cell_inside :: proc(maze: ^Maze, cell: Cell) -> bool {
	return cell.x >= 0 && cell.y >= 0 && cell.x < maze.cols && cell.y < maze.rows
}

random_cell :: proc(maze: ^Maze) -> Cell {
	return {rand.int_max(maze.cols), rand.int_max(maze.rows)}
}

// Reports whether an enemy can step straight from a cell to a neighbour.
is_passage_open :: proc(maze: ^Maze, from, to: Cell) -> bool {
	if !is_cell_inside(maze, from) || !is_cell_inside(maze, to) do return false
	switch to - from {
	case {1, 0}:  return maze.open_east[from.y][from.x]
	case {-1, 0}: return maze.open_east[to.y][to.x]
	case {0, 1}:  return maze.open_south[from.y][from.x]
	case {0, -1}: return maze.open_south[to.y][to.x]
	}
	return false
}

// Steps from `start` to every cell it can reach, breadth first, so each
// cell's number is the fewest cells walked to get there.
maze_distances :: proc(maze: ^Maze, start: Cell) -> (distances: Maze_Distances) {
	for &row in distances do for &d in row do d = -1
	if !is_cell_inside(maze, start) do return

	queue: [MAZE_MAX_ROWS * MAZE_MAX_COLS]Cell
	head, tail := 0, 1
	queue[0] = start
	distances[start.y][start.x] = 0
	for head < tail {
		cell := queue[head]
		head += 1
		for step in ([4]Cell{{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) {
			next := cell + step
			if !is_passage_open(maze, cell, next) || distances[next.y][next.x] >= 0 do continue
			distances[next.y][next.x] = distances[cell.y][cell.x] + 1
			queue[tail] = next
			tail += 1
		}
	}
	return
}

// --- Walls ---

rect_hits_wall :: proc(maze: ^Maze, rect: rl.Rectangle) -> bool {
	for wall in maze.walls[:maze.wall_count] {
		if rl.CheckCollisionRecs(rect, wall) do return true
	}
	return false
}

box_around :: proc(center: rl.Vector2, half: f32) -> rl.Rectangle {
	return {center.x - half, center.y - half, 2 * half, 2 * half}
}

// Moves a square of half size `half` by `step`, sliding along any wall it
// meets instead of stopping. Long moves are split into short ones so nothing
// can pass through a wall in one frame. A nil maze has no walls. Returns true
// if a wall got in the way.
move_box :: proc(maze: ^Maze, position: ^rl.Vector2, step: rl.Vector2, half: f32) -> (blocked: bool) {
	if maze == nil {
		position^ += step
		return false
	}
	pieces := max(1, int(rl.Vector2Length(step) / MOVE_SUBSTEP) + 1)
	piece := step / f32(pieces)
	for _ in 0 ..< pieces {
		for axis in 0 ..< 2 {
			if piece[axis] == 0 do continue
			position[axis] += piece[axis]
			for wall in maze.walls[:maze.wall_count] {
				if !rl.CheckCollisionRecs(box_around(position^, half), wall) do continue
				wall_start := axis == 0 ? wall.x : wall.y
				wall_size := axis == 0 ? wall.width : wall.height
				position[axis] = piece[axis] > 0 ? wall_start - half : wall_start + wall_size + half
				blocked = true
			}
		}
	}
	return
}

// Reports whether the line from `a` to `b` crosses a rectangle, by clipping
// the line to the rectangle's x range and then its y range (Liang-Barsky).
segment_hits_rect :: proc(a, b: rl.Vector2, rect: rl.Rectangle) -> bool {
	t_enter: f32 = 0
	t_exit: f32 = 1
	delta := b - a
	low := [2]f32{rect.x, rect.y}
	high := [2]f32{rect.x + rect.width, rect.y + rect.height}
	for axis in 0 ..< 2 {
		if delta[axis] == 0 {
			if a[axis] < low[axis] || a[axis] > high[axis] do return false
			continue
		}
		t0 := (low[axis] - a[axis]) / delta[axis]
		t1 := (high[axis] - a[axis]) / delta[axis]
		if t0 > t1 do t0, t1 = t1, t0
		t_enter = max(t_enter, t0)
		t_exit = min(t_exit, t1)
		if t_enter > t_exit do return false
	}
	return true
}

// Reports whether nothing solid stands between two points.
has_line_of_sight :: proc(maze: ^Maze, a, b: rl.Vector2) -> bool {
	for wall in maze.walls[:maze.wall_count] {
		if segment_hits_rect(a, b, wall) do return false
	}
	return true
}

// Like has_line_of_sight, but for something `half` pixels wide: the lines
// along both its sides must be clear too, or it would catch on a corner.
has_clear_path :: proc(maze: ^Maze, a, b: rl.Vector2, half: f32) -> bool {
	side := rl.Vector2Normalize(b - a)
	side = {-side.y, side.x} * half
	return has_line_of_sight(maze, a, b) && has_line_of_sight(maze, a + side, b + side) && has_line_of_sight(maze, a - side, b - side)
}

// Where something at `from` should head next to reach `to` through the maze:
// straight at `to` when the way is clear, otherwise the center of the next
// cell on the shortest route. If `to` cannot be reached, it heads straight
// at it and slides along the walls.
next_waypoint :: proc(maze: ^Maze, from, to: rl.Vector2, half: f32) -> rl.Vector2 {
	if maze == nil || has_clear_path(maze, from, to, half) do return to
	here := cell_of(maze, from)
	distances := maze_distances(maze, cell_of(maze, to))
	best := distances[here.y][here.x]
	if best <= 0 do return to

	for step in ([4]Cell{{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) {
		next := here + step
		if is_passage_open(maze, here, next) && distances[next.y][next.x] == best - 1 {
			center := cell_center(next)
			// Hug the middle of the corridor when not lined up with it yet.
			if !has_clear_path(maze, from, center, half) do return cell_center(here)
			return center
		}
	}
	return to
}

// Moves something towards `target` by up to `distance`, sliding along walls.
// Returns false if it could not move at all.
move_through_maze :: proc(maze: ^Maze, position: ^rl.Vector2, target: rl.Vector2, distance, half: f32) -> bool {
	offset := target - position^
	length := rl.Vector2Length(offset)
	if length == 0 do return true
	before := position^
	move_box(maze, position, offset / length * min(distance, length), half)
	return position^ != before
}

// --- Camera ---

// The camera follows the player, but stops at the maze's edges. A room
// smaller than the window in one direction is centered that way instead.
// During the finisher it zooms in and slides towards the final blow, and in
// the boss room the intro and defeat move it too (boss_cinematics.odin).
room_camera :: proc(game: ^Game) -> rl.Camera2D {
	strength := finisher_strength(game.finisher)
	zoom := 1 + (tuning.finisher_zoom - 1) * strength
	target := game.player.position + (game.finisher.focus - game.player.position) * strength
	if is_boss_room(game) do target, zoom = boss_camera_override(game.boss, target, zoom)

	size := maze_world_size(game.maze)
	screen := rl.Vector2{WINDOW_WIDTH, WINDOW_HEIGHT}
	view := screen / zoom // the part of the world that fits on screen
	for axis in 0 ..< 2 {
		low := -CAMERA_MARGIN + view[axis] / 2
		high := size[axis] + CAMERA_MARGIN - view[axis] / 2
		target[axis] = low >= high ? size[axis] / 2 : clamp(target[axis], low, high)
	}
	if is_boss_room(game) do target += boss_shake(game.boss) * 0.4 // the screen trembles a little with the boss
	return {offset = screen / 2, target = target, zoom = zoom}
}

// The part of the maze that sits under the HUD when the camera is pushed into
// the top-left corner. Nothing the player has to reach is put there.
HIDDEN_BY_HUD :: rl.Rectangle{HUD_AREA.x - CAMERA_MARGIN, HUD_AREA.y - CAMERA_MARGIN, HUD_AREA.width, HUD_AREA.height}
