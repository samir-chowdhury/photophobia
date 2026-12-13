package main

@(require) import "core:testing"
@(require) import rl "vendor:raylib"

when ODIN_TEST {
	@(test)
	test_indicator_placement :: proc(t: ^testing.T) {
		center := rl.Vector2{WINDOW_WIDTH / 2, WINDOW_HEIGHT / 2}

		// On screen: no arrow.
		_, _, shown := indicator_placement(center + {100, 50})
		testing.expect(t, !shown, "an arrow for something already on screen")

		// Straight off the right edge: on the right edge, level with the center, pointing right.
		position, direction, right_shown := indicator_placement(center + {2000, 0})
		testing.expect(t, right_shown, "no arrow for something off screen")
		testing.expect_value(t, position, rl.Vector2{WINDOW_WIDTH - INDICATOR_MARGIN, center.y})
		testing.expect_value(t, direction, rl.Vector2{1, 0})

		// Far off a corner: the arrow stays on screen, inside the margin.
		for far in ([4]rl.Vector2{{-5000, -3000}, {5000, -3000}, {-5000, 3000}, {5000, 3000}}) {
			corner, _, corner_shown := indicator_placement(center + far)
			testing.expect(t, corner_shown, "no arrow for something off a corner")
			testing.expect(t, corner.x >= INDICATOR_MARGIN - 0.01 && corner.x <= WINDOW_WIDTH - INDICATOR_MARGIN + 0.01, "arrow off screen sideways")
			testing.expect(t, corner.y >= INDICATOR_MARGIN - 0.01 && corner.y <= WINDOW_HEIGHT - INDICATOR_MARGIN + 0.01, "arrow off screen vertically")
		}
	}
}
