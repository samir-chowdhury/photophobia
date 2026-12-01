package main

import "core:math"
import rl "vendor:raylib"

// Arrows at the edge of the screen pointing at things the player needs but
// cannot see: shards still to collect, the exit once it opens, and in the
// boss rooms the Beacon's wicks still burning and the boss itself (the Beacon
// only once it can be struck). They matter in the bigger mazes, where
// most of the room is off screen. Anything already on screen gets no arrow.

// --- Tunable values ---
INDICATOR_MARGIN      :: 34.0 // pixels between an arrow and the edge of the screen
INDICATOR_SIZE        :: 13.0 // length of the arrowhead
INDICATOR_ICON_RADIUS :: 9.0
INDICATOR_PULSE_SPEED :: 4.0  // radians per second
INDICATOR_SHARD_COLOR :: rl.Color{170, 140, 230, 255}
INDICATOR_EXIT_COLOR  :: rl.Color{235, 225, 255, 255}
INDICATOR_WICK_COLOR  :: rl.Color{255, 170, 60, 255}
INDICATOR_BACK_COLOR  :: rl.Color{10, 8, 18, 200}

Indicator_Kind :: enum {
	Shard,
	Exit,
	Wick,
	Boss, // the Beacon once exposed, and the Lamplighter and the Hollow always
}

// Draws an arrow for each thing the player still needs that is off screen.
draw_indicators :: proc(game: ^Game) {
	camera := room_camera(game)
	if is_boss_room(game) {
		boss := game.boss
		if boss.intro_left > 0 || boss.defeated do return // the camera is on the boss
		if boss.kind == .Beacon {
			for wick in boss.wicks {
				if !wick.snuffed do draw_indicator(rl.GetWorldToScreen2D(wick.position, camera), .Wick)
			}
			if !boss.exposed do return
		}
		draw_indicator(rl.GetWorldToScreen2D(boss.position, camera), .Boss)
		return
	}
	for shard in game.shards {
		if !shard.collected do draw_indicator(rl.GetWorldToScreen2D(shard.position, camera), .Shard)
	}
	if game.shards_collected >= SHARDS_PER_ROOM {
		exit_center := rl.Vector2{game.exit.x + game.exit.width / 2, game.exit.y + game.exit.height / 2}
		draw_indicator(rl.GetWorldToScreen2D(exit_center, camera), .Exit)
	}
}

// Where the arrow for something at `screen_point` goes: on the edge of the
// screen (less the margin), on the line from the screen's center towards
// it. `shown` is false when the thing is on screen and needs no arrow.
indicator_placement :: proc(screen_point: rl.Vector2) -> (position, direction: rl.Vector2, shown: bool) {
	half := rl.Vector2{WINDOW_WIDTH / 2 - INDICATOR_MARGIN, WINDOW_HEIGHT / 2 - INDICATOR_MARGIN}
	center := rl.Vector2{WINDOW_WIDTH / 2, WINDOW_HEIGHT / 2}
	offset := screen_point - center
	if abs(offset.x) <= half.x && abs(offset.y) <= half.y do return {}, {}, false

	// Shrink the offset until it just touches the edge on whichever side it
	// leaves first.
	scale := min(
		offset.x != 0 ? half.x / abs(offset.x) : math.F32_MAX,
		offset.y != 0 ? half.y / abs(offset.y) : math.F32_MAX,
	)
	return center + offset * scale, rl.Vector2Normalize(offset), true
}

// Draws one arrow: a small icon of what it points at, with an arrowhead on
// the side facing it. It pulses gently so it catches the eye.
draw_indicator :: proc(screen_point: rl.Vector2, kind: Indicator_Kind) {
	position, direction, shown := indicator_placement(screen_point)
	if !shown do return
	color: rl.Color
	switch kind {
	case .Shard: color = INDICATOR_SHARD_COLOR
	case .Exit:  color = INDICATOR_EXIT_COLOR
	case .Wick:  color = INDICATOR_WICK_COLOR
	case .Boss: color = INDICATOR_EXIT_COLOR
	}
	pulse := 0.75 + 0.25 * math.sin(seconds() * INDICATOR_PULSE_SPEED)
	color = rl.Fade(color, pulse)

	rl.DrawCircleV(position, INDICATOR_ICON_RADIUS + 3, INDICATOR_BACK_COLOR)
	switch kind {
	case .Shard:
		rl.DrawPolyLinesEx(position, 4, INDICATOR_ICON_RADIUS - 2, 0, 2, color)
	case .Exit:
		rl.DrawRectangleLinesEx({position.x - 4, position.y - 7, 8, 14}, 2, color)
	case .Wick:
		rl.DrawCircleV(position, 4, color)
	case .Boss:
		rl.DrawRing(position, 4, 6.5, 0, 360, 16, color)
	}

	side := rl.Vector2{-direction.y, direction.x}
	base := position + direction * (INDICATOR_ICON_RADIUS + 5)
	tip := base + direction * INDICATOR_SIZE
	draw_triangle(tip, base + side * INDICATOR_SIZE * 0.6, base - side * INDICATOR_SIZE * 0.6, color)
}
