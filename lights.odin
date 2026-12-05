package main

import "core:math"
import "core:slice"
import rl "vendor:raylib"
import rlgl "vendor:raylib/rlgl"

// Animated drawing for every light: room lights, lanterns, the Beacon's core
// and the wick pools. Each one breathes slowly, has a bright core, a faint
// halo, a thin shimmering ring that marks exactly where the light ends, and
// specks of dust drifting through it. Lanterns flicker like flames instead of
// breathing. All of it is worked out from the time, so nothing is stored.
//
// Walls block light. Before drawing, rays are cast out from the light's
// center to find how far it reaches in every direction, with extra rays aimed
// just either side of every nearby wall corner so shadow edges are exact.
// Each layer is then drawn as a fan of triangles out to those distances,
// shaded from the center color to the edge color like a circle gradient. The
// rules use the same idea: a point is only lit if the light's center can see
// it (see is_in_light).

// --- Tunable values ---
LIGHT_BREATHE_SPEED  :: 1.4  // radians per second of the slow pulse
LIGHT_BREATHE_AMOUNT :: 0.16 // how much the brightness swings either way
LIGHT_CORE_SIZE      :: 0.45 // the bright core's radius, as a fraction of the light's
LIGHT_CORE_GROWTH    :: 0.06 // how much the core swells with each breath
LIGHT_HALO_SIZE      :: 1.25 // the faint halo reaches a little past the edge
LIGHT_HALO_GROWTH    :: 0.05 // how much the halo swells with each breath
LIGHT_HALO_ALPHA     :: 0.22 // the halo's strength, as a fraction of the center color's
LIGHT_RING_WIDTH     :: 2.0  // pixels
LIGHT_RING_ARC       :: 90.0 // degrees of the brighter arc running round the ring
LIGHT_FLICKER_AMOUNT :: 0.18 // how much a lantern's brightness jumps

LIGHT_MOTES        :: 7    // specks of dust per light
LIGHT_MOTE_SPEED   :: 0.25 // radians per second the specks circle at
LIGHT_MOTE_SIZE    :: [2]f32{1.2, 2.4}
LIGHT_MOTE_RANGE   :: [2]f32{0.2, 0.85} // how far out the specks drift, as fractions of the radius

LIGHT_BASE_RAYS   :: 72     // evenly spaced rays, which keep unblocked edges round
LIGHT_CORNER_NUDGE :: 0.002 // radians either side of a wall corner for the extra rays
MAX_LIGHT_WALLS   :: 64     // walls near one light that are considered
MAX_LIGHT_RAYS    :: LIGHT_BASE_RAYS + MAX_LIGHT_WALLS * 4 * 3
LIGHT_CONE_RAYS   :: 40     // rays across a cone of light (see draw_light_cone)

LIGHT_CORE_COLOR :: rl.Color{255, 252, 235, 120}
LIGHT_MOTE_COLOR :: rl.Color{255, 248, 220, 200}

Light_Style :: enum {
	Breathe, // a slow, calm pulse, for room lights and the Beacon
	Flicker, // a quick, uneven flame, for lanterns and wicks
}

// How far a light reaches in each direction before a wall stops it.
Light_Shape :: struct {
	center:     rl.Vector2,
	angles:     [MAX_LIGHT_RAYS]f32, // radians, sorted, from -pi to pi
	reach:      [MAX_LIGHT_RAYS]f32, // pixels to the first wall, at most the shape's radius
	count:      int,
	walls:      [MAX_LIGHT_WALLS]rl.Rectangle, // the walls close enough to matter
	wall_count: int,
}

// Draws one animated light, blocked by the walls of `maze` (nil for none).
// `seed` keeps neighbouring lights out of step, and the colors are the same
// center and edge colors the plain gradient used.
draw_glowing_light :: proc(maze: ^Maze, center: rl.Vector2, radius: f32, center_color, edge_color: rl.Color, seed: f32, style := Light_Style.Breathe) {
	t := seconds()
	pulse: f32 // -1 to 1
	switch style {
	case .Breathe:
		pulse = math.sin(t * LIGHT_BREATHE_SPEED + seed)
	case .Flicker:
		// Three sines at unrelated speeds never quite repeat, which reads as fire.
		pulse = (math.sin(t * 9.1 + seed) + math.sin(t * 13.7 + seed * 2.3) * 0.6 + math.sin(t * 4.3 + seed * 0.7) * 0.4) / 2
	}
	amount: f32 = style == .Flicker ? LIGHT_FLICKER_AMOUNT : LIGHT_BREATHE_AMOUNT
	brightness := 1 + pulse * amount

	// One shape, as big as the halo can get, serves every layer.
	shape := light_shape(maze, center, radius * (LIGHT_HALO_SIZE + LIGHT_HALO_GROWTH))

	// Halo, main pool, then the core on top.
	clear := edge_color
	clear.a = 0
	halo_radius := radius * (LIGHT_HALO_SIZE + LIGHT_HALO_GROWTH * pulse)
	fill_light_shape(&shape, halo_radius, scale_alpha(center_color, LIGHT_HALO_ALPHA * brightness), clear)
	fill_light_shape(&shape, radius, scale_alpha(center_color, brightness), scale_alpha(edge_color, brightness))
	core_radius := radius * (LIGHT_CORE_SIZE + LIGHT_CORE_GROWTH * pulse)
	core_clear := LIGHT_CORE_COLOR
	core_clear.a = 0
	fill_light_shape(&shape, core_radius, scale_alpha(LIGHT_CORE_COLOR, brightness), core_clear)

	// The ring at the true edge, only where the light gets that far, with a
	// brighter arc running slowly round it.
	ring_start := math.mod(t * 40 + seed * 57, 360)
	draw_light_ring(&shape, radius, ring_start, scale_alpha(edge_color, 1.2), scale_alpha(center_color, 0.6))

	draw_light_motes(&shape, radius, seed, t)
}

// Casts the rays for a light of `radius` at `center`.
light_shape :: proc(maze: ^Maze, center: rl.Vector2, radius: f32) -> (shape: Light_Shape) {
	shape.center = center
	if maze != nil {
		bounds := box_around(center, radius)
		for wall in maze.walls[:maze.wall_count] {
			if shape.wall_count >= MAX_LIGHT_WALLS do break
			if rl.CheckCollisionRecs(wall, bounds) {
				shape.walls[shape.wall_count] = wall
				shape.wall_count += 1
			}
		}
	}

	add_angle :: proc(shape: ^Light_Shape, angle: f32) {
		if shape.count >= MAX_LIGHT_RAYS do return
		shape.angles[shape.count] = math.atan2(math.sin(angle), math.cos(angle)) // into -pi..pi
		shape.count += 1
	}
	for i in 0 ..< LIGHT_BASE_RAYS {
		add_angle(&shape, -math.PI + 2 * math.PI * f32(i) / LIGHT_BASE_RAYS)
	}
	for wall in shape.walls[:shape.wall_count] {
		corners := [4]rl.Vector2{{wall.x, wall.y}, {wall.x + wall.width, wall.y}, {wall.x, wall.y + wall.height}, {wall.x + wall.width, wall.y + wall.height}}
		for corner in corners {
			offset := corner - center
			if rl.Vector2Length(offset) > radius * 1.5 do continue
			angle := math.atan2(offset.y, offset.x)
			add_angle(&shape, angle - LIGHT_CORNER_NUDGE)
			add_angle(&shape, angle)
			add_angle(&shape, angle + LIGHT_CORNER_NUDGE)
		}
	}
	slice.sort(shape.angles[:shape.count])

	for i in 0 ..< shape.count {
		direction := rl.Vector2{math.cos(shape.angles[i]), math.sin(shape.angles[i])}
		shape.reach[i] = cast_ray(center, direction, radius, shape.walls[:shape.wall_count])
	}
	return
}

// How far a ray from `origin` along `direction` (normalized) travels before
// hitting one of `walls`, up to `max_distance`. Each wall is clipped against
// the ray one axis at a time, as in segment_hits_rect.
cast_ray :: proc(origin, direction: rl.Vector2, max_distance: f32, walls: []rl.Rectangle) -> f32 {
	best := max_distance
	walls_loop: for wall in walls {
		t_near: f32 = 0
		t_far := best
		low := [2]f32{wall.x, wall.y}
		high := [2]f32{wall.x + wall.width, wall.y + wall.height}
		for axis in 0 ..< 2 {
			if direction[axis] == 0 {
				if origin[axis] < low[axis] || origin[axis] > high[axis] do continue walls_loop
				continue
			}
			t0 := (low[axis] - origin[axis]) / direction[axis]
			t1 := (high[axis] - origin[axis]) / direction[axis]
			if t0 > t1 do t0, t1 = t1, t0
			t_near = max(t_near, t0)
			t_far = min(t_far, t1)
			if t_near > t_far do continue walls_loop
		}
		best = t_near
	}
	return best
}

// The reach of a shape at any angle, read from the nearest ray before it.
shape_reach_at :: proc(shape: ^Light_Shape, angle: f32) -> f32 {
	for i := shape.count - 1; i >= 0; i -= 1 {
		if shape.angles[i] <= angle do return shape.reach[i]
	}
	return shape.reach[shape.count - 1] // before the first ray: wrap round to the last
}

// Fills a shape out to `layer_radius`, shaded from `inner` at the center to
// `outer` at the full radius. raylib only shades triangles corner by corner,
// so each corner gets the color for its distance from the center.
fill_light_shape :: proc(shape: ^Light_Shape, layer_radius: f32, inner, outer: rl.Color) {
	if shape.count < 2 || layer_radius <= 0 do return
	center := shape.center
	rlgl.CheckRenderBatchLimit(i32(shape.count * 3))
	rlgl.Begin(rlgl.TRIANGLES)
	defer rlgl.End()
	for i in 0 ..< shape.count {
		j := (i + 1) % shape.count
		a := min(shape.reach[i], layer_radius)
		b := min(shape.reach[j], layer_radius)
		point_a := center + rl.Vector2{math.cos(shape.angles[i]), math.sin(shape.angles[i])} * a
		point_b := center + rl.Vector2{math.cos(shape.angles[j]), math.sin(shape.angles[j])} * b
		color_a := rl.ColorLerp(inner, outer, a / layer_radius)
		color_b := rl.ColorLerp(inner, outer, b / layer_radius)
		// raylib skips triangles wound the wrong way round (see draw_triangle).
		cross := (point_a.x - center.x) * (point_b.y - center.y) - (point_a.y - center.y) * (point_b.x - center.x)
		if cross > 0 {
			point_a, point_b = point_b, point_a
			color_a, color_b = color_b, color_a
		}
		light_vertex(center, inner)
		light_vertex(point_a, color_a)
		light_vertex(point_b, color_b)
	}
}

light_vertex :: proc(point: rl.Vector2, color: rl.Color) {
	rlgl.Color4ub(color.r, color.g, color.b, color.a)
	rlgl.Vertex2f(point.x, point.y)
}

// Draws the edge ring along every stretch where the light reaches its full
// radius, with the brighter arc where it overlaps [arc_start, arc_start + LIGHT_RING_ARC].
draw_light_ring :: proc(shape: ^Light_Shape, radius, arc_start: f32, color, arc_color: rl.Color) {
	reaches :: proc(shape: ^Light_Shape, i: int, radius: f32) -> bool {
		return shape.reach[i] >= radius - 0.5
	}
	for i in 0 ..< shape.count {
		j := (i + 1) % shape.count
		if !reaches(shape, i, radius) || !reaches(shape, j, radius) do continue
		start := shape.angles[i] * math.DEG_PER_RAD
		end := shape.angles[j] * math.DEG_PER_RAD
		if end < start do end += 360 // the stretch that wraps round past 180 degrees
		rl.DrawRing(shape.center, radius - LIGHT_RING_WIDTH, radius, start, end, 2, color)

		// The bright arc, tried at three turns so it is found however the angles wrap.
		for turn in ([3]f32{-360, 0, 360}) {
			arc_low := max(start, arc_start + turn)
			arc_high := min(end, arc_start + turn + LIGHT_RING_ARC)
			if arc_low < arc_high do rl.DrawRing(shape.center, radius - LIGHT_RING_WIDTH, radius, arc_low, arc_high, 2, arc_color)
		}
	}
}

// Specks of dust circling slowly inside a light, each drifting in and out
// and twinkling at its own pace. A speck the light cannot reach is not drawn.
draw_light_motes :: proc(shape: ^Light_Shape, radius, seed, t: f32) {
	for i in 0 ..< LIGHT_MOTES {
		k := f32(i) + seed * 3.1
		// Cheap repeatable "random" numbers from the index, between 0 and 1.
		a := fraction(math.sin(k * 12.9898) * 43758.5453)
		b := fraction(math.sin(k * 78.233) * 12543.1234)

		angle := a * 2 * math.PI + t * LIGHT_MOTE_SPEED * (b < 0.5 ? -1 : 1) * (0.6 + b)
		angle = math.atan2(math.sin(angle), math.cos(angle))
		drift := 0.5 + 0.5 * math.sin(t * (0.3 + b * 0.4) + a * 6)
		reach := LIGHT_MOTE_RANGE[0] + (LIGHT_MOTE_RANGE[1] - LIGHT_MOTE_RANGE[0]) * drift
		distance := radius * reach
		if distance > shape_reach_at(shape, angle) do continue
		position := shape.center + rl.Vector2{math.cos(angle), math.sin(angle)} * distance

		twinkle := 0.5 + 0.5 * math.sin(t * (1.5 + a * 2) + b * 6)
		size := LIGHT_MOTE_SIZE[0] + (LIGHT_MOTE_SIZE[1] - LIGHT_MOTE_SIZE[0]) * b
		rl.DrawCircleV(position, size, scale_alpha(LIGHT_MOTE_COLOR, twinkle))
	}
}

// Draws a cone of light from `center`, pointing at `angle` (degrees, raylib's
// convention) and `half_angle` either side, out to `length`, stopped by the
// walls of `maze` like every other light. It is a fan of rays, shaded from
// `inner` at the center to `outer` at full length, flickering like a flame.
draw_light_cone :: proc(maze: ^Maze, center: rl.Vector2, angle, half_angle, length: f32, inner, outer: rl.Color, seed: f32) {
	t := seconds()
	flicker := 1 + LIGHT_FLICKER_AMOUNT * (math.sin(t * 9.1 + seed) + math.sin(t * 13.7 + seed * 2.3) * 0.6) / 2
	walls: [MAX_LIGHT_WALLS]rl.Rectangle
	wall_count := 0
	bounds := box_around(center, length)
	for wall in maze.walls[:maze.wall_count] {
		if wall_count >= MAX_LIGHT_WALLS do break
		if rl.CheckCollisionRecs(wall, bounds) {
			walls[wall_count] = wall
			wall_count += 1
		}
	}

	points: [LIGHT_CONE_RAYS + 1]rl.Vector2
	colors: [LIGHT_CONE_RAYS + 1]rl.Color
	for i in 0 ..= LIGHT_CONE_RAYS {
		ray_angle := (angle - half_angle + 2 * half_angle * f32(i) / LIGHT_CONE_RAYS) * math.RAD_PER_DEG
		direction := rl.Vector2{math.cos(ray_angle), math.sin(ray_angle)}
		reach := cast_ray(center, direction, length, walls[:wall_count])
		points[i] = center + direction * reach
		colors[i] = scale_alpha(rl.ColorLerp(inner, outer, reach / length), flicker)
	}
	core := scale_alpha(inner, flicker)
	rlgl.CheckRenderBatchLimit(LIGHT_CONE_RAYS * 3)
	rlgl.Begin(rlgl.TRIANGLES)
	defer rlgl.End()
	for i in 0 ..< LIGHT_CONE_RAYS {
		a, b := points[i], points[i + 1]
		color_a, color_b := colors[i], colors[i + 1]
		cross := (a.x - center.x) * (b.y - center.y) - (a.y - center.y) * (b.x - center.x)
		if cross > 0 {
			a, b = b, a
			color_a, color_b = color_b, color_a
		}
		light_vertex(center, core)
		light_vertex(a, color_a)
		light_vertex(b, color_b)
	}
}

// A color with its alpha multiplied by `factor`, kept within 0..255.
scale_alpha :: proc(color: rl.Color, factor: f32) -> rl.Color {
	result := color
	result.a = u8(clamp(f32(color.a) * factor, 0, 255))
	return result
}

fraction :: proc(x: f32) -> f32 {
	return x - math.floor(x)
}
