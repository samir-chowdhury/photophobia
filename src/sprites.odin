package main

import "core:math"
import rl "vendor:raylib"

// Character drawings in the "Hooded Wanderer" look: a hooded pilgrim, smoky
// shades, cloaked lantern bearers and a one-eyed lighthouse Beacon.
//
// Each shape is written in "design units" copied from the concept art, where
// the player's cloak is about 64 units tall, then scaled and moved to its
// place on screen. raylib cannot fill curved shapes, so each curve is sampled
// into points and the outline is filled as a fan of triangles from a point
// inside the shape. None of this changes the rules: hitboxes and lights stay
// exactly where they were.

// --- Tunable values ---
CURVE_STEPS      :: 8  // points sampled along each curve
ELLIPSE_STEPS    :: 20 // points around each ellipse
MAX_SHAPE_POINTS :: 64

// The player
PLAYER_ART_SCALE   :: 0.55 // pixels per design unit, about 35 px tall
PLAYER_BOB_SPEED   :: 14.0 // radians per second of walking
PLAYER_BOB_HEIGHT  :: 1.5  // pixels
PLAYER_HEM_SWAY    :: 2.5  // design units the hem swings while walking
PLAYER_EYE_LOOK    :: rl.Vector2{3, 1.5} // design units the eyes shift towards the facing direction
PLAYER_EYE_RADIUS  :: 2.6
PLAYER_SQUINT      :: 0.35 // eye height in light, as a fraction of the normal height
PLAYER_AURA_RADIUS :: 30.0 // pixels

PLAYER_CLOAK_COLOR :: rl.Color{110, 100, 160, 255}
PLAYER_DASH_COLOR  :: rl.Color{185, 174, 240, 255} // the cloak while dashing
PLAYER_RIM_COLOR   :: rl.Color{185, 174, 240, 255}
PLAYER_FOLD_COLOR  :: rl.Color{85, 76, 134, 255}
PLAYER_HOOD_COLOR  :: rl.Color{11, 10, 20, 255}
PLAYER_EYE_COLOR   :: rl.Color{242, 236, 255, 255}
PLAYER_AURA_COLOR  :: rl.Color{143, 127, 217, 40}
ART_SHADOW_COLOR   :: rl.Color{0, 0, 0, 150}

// Shades
SHADE_ART_SCALE     :: 0.65
SHADE_FLOAT_SPEED   :: 2.0 // radians per second
SHADE_FLOAT_HEIGHT  :: 2.0 // pixels
SHADE_TENDRIL_SPEED :: 3.0
SHADE_TENDRIL_SWAY  :: 5.0  // design units at the tip
SHADE_TENDRIL_STEPS :: 5
SHADE_EYE_LOOK      :: 3.0  // design units the eyes shift towards their target
SHADE_EYE_SIZE      :: rl.Vector2{3.6, 1.6} // design units, half width and half height
SHADE_EYE_TILT      :: 14.0 // degrees, so the slits look angry
SHADE_AURA_RADIUS   :: 34.0 // pixels

SHADE_AURA_COLOR      :: rl.Color{90, 50, 150, 130}
SHADE_AURA_EDGE_COLOR :: rl.Color{90, 50, 150, 0}
SHADE_BODY_COLOR      :: rl.Color{18, 10, 31, 255}
SHADE_TENDRIL_COLOR   :: rl.Color{70, 48, 112, 255} // lighter than the body so they show against the dark
SHADE_OUTLINE_COLOR   :: rl.Color{122, 90, 180, 255}
SHADE_WOUNDED_OUTLINE :: rl.Color{74, 58, 106, 255} // after the first strike
SHADE_EYE_HUNT_COLOR  :: rl.Color{240, 80, 127, 255}
SHADE_EYE_IDLE_COLOR  :: rl.Color{150, 130, 190, 255}

// Lantern bearers. The lantern is drawn where the enemy's light is centered,
// and the figure stands beside it, holding it out on the side it is walking towards.
BEARER_ART_SCALE     :: 0.6
BEARER_SWING_SPEED   :: 3.0  // radians per second
BEARER_SWING_DEGREES :: 14.0 // how far the lantern rocks either way
BEARER_LANTERN_AT    :: rl.Vector2{18, 15.5} // the lantern's center, in design units
BEARER_HOOK_AT       :: rl.Vector2{18, 4}    // where the lantern hangs from
BEARER_LANTERN_SIZE  :: 1.6 // the lantern is drawn this much bigger than in the concept, to read at game scale

BEARER_CLOAK_COLOR   :: rl.Color{42, 26, 20, 255}
BEARER_FLASH_COLOR   :: rl.Color{220, 40, 40, 255} // the whole figure, struck
BEARER_FACE_COLOR    :: rl.Color{10, 6, 5, 255}
BEARER_EYE_COLOR     :: rl.Color{255, 176, 96, 255}
BEARER_LANTERN_COLOR :: rl.Color{255, 207, 122, 255}
BEARER_FRAME_COLOR   :: rl.Color{138, 90, 42, 255}
BEARER_FLAME_COLOR   :: rl.Color{255, 246, 220, 255}

// The Beacon's outer ring of dashes turns with its beam.
BEACON_RING_RADIUS   :: 54.0 // pixels
BEACON_RING_DASHES   :: 16
BEACON_RING_WIDTH    :: 2.5
BEACON_INNER_RADIUS  :: 26.0
BEACON_PUPIL_FRACTION :: 0.42 // pupil size, as a fraction of the eye
BEACON_PUPIL_LOOK    :: 0.35  // how far the pupil moves towards the player, as a fraction of the eye
BEACON_INNER_COLOR   :: rl.Color{58, 48, 42, 255}
BEACON_PUPIL_COLOR   :: rl.Color{42, 32, 24, 255}
BEACON_HUSK_COLOR    :: rl.Color{70, 60, 55, 255} // the burst Beacon's cracked shell
BEACON_HUSK_CRACKS   :: 7

// Moths
MOTH_BEAT            :: 18.0 // wing beats, in radians per second
MOTH_DIVE_BEAT       :: 32.0
MOTH_ART_SCALE       :: 1.4
MOTH_WING_COLOR      :: rl.Color{122, 100, 78, 255}
MOTH_HIND_WING_COLOR :: rl.Color{96, 78, 62, 255}
MOTH_WING_SPOT_COLOR :: rl.Color{214, 196, 160, 255}
MOTH_BODY_COLOR      :: rl.Color{70, 56, 44, 255}
MOTH_OUTLINE_COLOR   :: rl.Color{28, 20, 16, 255}
MOTH_EYE_COLOR       :: rl.Color{235, 220, 190, 255}
MOTH_EYE_DIVE_COLOR  :: rl.Color{240, 70, 60, 255}

// --- Shapes, in design units ---
Curve :: [4]rl.Vector2 // a cubic Bezier curve: start, two control points, end

// The player's cloak: a tall teardrop with a rounded hem.
@(rodata)
player_cloak := [?]Curve {
	{{0, -34}, {14, -20}, {22, 4}, {20, 28}},
	{{20, 28}, {6.7, 32}, {-6.7, 32}, {-20, 28}},
	{{-20, 28}, {-22, 4}, {-14, -20}, {0, -34}},
}
PLAYER_CLOAK_CENTER :: rl.Vector2{0, 6}

// A shade's head and wavy lower edge.
@(rodata)
shade_body := [?]Curve {
	{{-18, -4}, {-20, -28}, {20, -28}, {18, -4}},
	{{18, -4}, {18, 8}, {14, 14}, {12, 22}},
	{{12, 22}, {8, 17}, {6, 25}, {2, 29}},
	{{2, 29}, {0, 21}, {-4, 25}, {-8, 31}},
	{{-8, 31}, {-8, 21}, {-14, 19}, {-16, 25}},
	{{-16, 25}, {-16, 13}, {-18, 8}, {-18, -4}},
}
SHADE_BODY_CENTER :: rl.Vector2{0, 2}
SHADE_TENDRILS    :: [3]rl.Vector2{{-10, 18}, {2, 22}, {12, 16}} // where each tendril starts
SHADE_TENDRIL_LENGTH :: 26.0

// A lantern bearer's cloak, facing right.
@(rodata)
bearer_cloak := [?]Curve {
	{{-4, -38}, {8, -32}, {14, -6}, {14, 31}},
	{{14, 31}, {3, 31}, {-7, 31}, {-18, 31}},
	{{-18, 31}, {-18, -6}, {-14, -32}, {-4, -38}},
}
BEARER_CLOAK_CENTER :: rl.Vector2{-2, 6}

// --- Shape helpers ---
Shape :: struct {
	points: [MAX_SHAPE_POINTS]rl.Vector2,
	count:  int,
}

cubic_point :: proc(c: Curve, t: f32) -> rl.Vector2 {
	u := 1 - t
	return u * u * u * c[0] + 3 * u * u * t * c[1] + 3 * u * t * t * c[2] + t * t * t * c[3]
}

// Samples the curves into screen points: each design point p lands at
// origin + p * scale. A negative scale.x mirrors the shape. `sway` pushes the
// lower half sideways by up to that many design units at the bottom, for
// cloaks swinging as they walk.
build_shape :: proc(curves: []Curve, origin, scale: rl.Vector2, sway: f32 = 0) -> (shape: Shape) {
	for curve in curves {
		// The last point of each curve is the first of the next, so it is skipped.
		for i in 0 ..< CURVE_STEPS {
			p := cubic_point(curve, f32(i) / CURVE_STEPS)
			p.x += sway * clamp(p.y / 30, 0, 1)
			shape.points[shape.count] = origin + p * scale
			shape.count += 1
		}
	}
	return
}

// Fills a shape as a fan of triangles from `center`, which must be a point
// from where the whole outline can be seen.
fill_shape :: proc(shape: Shape, center: rl.Vector2, color: rl.Color) {
	for i in 0 ..< shape.count {
		draw_triangle(center, shape.points[i], shape.points[(i + 1) % shape.count], color)
	}
}

outline_shape :: proc(shape: Shape, thickness: f32, color: rl.Color) {
	for i in 0 ..< shape.count {
		rl.DrawLineEx(shape.points[i], shape.points[(i + 1) % shape.count], thickness, color)
	}
}

// raylib only draws triangles whose corners go counter-clockwise on screen,
// so the corners are swapped when they go the other way. Mirrored shapes
// reverse every triangle, and this keeps them visible.
draw_triangle :: proc(a, b, c: rl.Vector2, color: rl.Color) {
	cross := (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
	if cross > 0 {
		rl.DrawTriangle(a, c, b, color)
	} else {
		rl.DrawTriangle(a, b, c, color)
	}
}

// An ellipse with half sizes `radii`, turned by `angle` degrees. Unlike
// rl.DrawEllipse it accepts a fractional center, so small ellipses do not
// jitter as they move.
fill_ellipse :: proc(center, radii: rl.Vector2, angle: f32, color: rl.Color) {
	turn := angle * math.RAD_PER_DEG
	previous: rl.Vector2
	for i in 0 ..= ELLIPSE_STEPS {
		a := 2 * math.PI * f32(i) / ELLIPSE_STEPS
		point := center + rl.Vector2Rotate({math.cos(a) * radii.x, math.sin(a) * radii.y}, turn)
		if i > 0 do draw_triangle(center, previous, point, color)
		previous = point
	}
}

seconds :: proc() -> f32 {
	return f32(rl.GetTime())
}

// --- Characters ---

// Draws the player as a small hooded figure. The cloak bobs and sways while
// walking, the eyes look the way the player faces and narrow in light, and
// only the back of the hood shows while walking upwards.
draw_player_figure :: proc(player: Player, lit: bool, alpha: f32 = 1) {
	s := f32(PLAYER_ART_SCALE)
	walking := player.walk_time > 0
	bob := walking ? math.sin(player.walk_time * PLAYER_BOB_SPEED) * PLAYER_BOB_HEIGHT : 0
	sway := walking ? math.sin(player.walk_time * PLAYER_BOB_SPEED / 2) * PLAYER_HEM_SWAY : 0
	origin := player.position + {0, -bob}
	scale := rl.Vector2{s, s}

	rl.DrawCircleGradient(player.position, PLAYER_AURA_RADIUS, rl.Fade(PLAYER_AURA_COLOR, alpha), {0, 0, 0, 0})
	fill_ellipse(player.position + {0, 30 * s}, {18 * s, 4 * s}, 0, rl.Fade(ART_SHADOW_COLOR, alpha))

	cloak := build_shape(player_cloak[:], origin, scale, sway)
	cloak_color := is_dashing(player) ? PLAYER_DASH_COLOR : PLAYER_CLOAK_COLOR
	fill_shape(cloak, origin + PLAYER_CLOAK_CENTER * s, rl.Fade(cloak_color, alpha))
	outline_shape(cloak, 1.5 * s, rl.Fade(PLAYER_RIM_COLOR, alpha))

	fold := rl.Fade(PLAYER_FOLD_COLOR, alpha)
	rl.DrawLineEx(origin + {0, 4} * s, origin + {sway, 29} * s, 1.5 * s, fold)

	facing_away := player.facing.y < -0.7
	if facing_away {
		// The back of the hood: just a seam down the middle.
		rl.DrawLineEx(origin + {0, -30} * s, origin + {0, -4} * s, 1.5 * s, fold)
		return
	}
	look := player.facing * PLAYER_EYE_LOOK
	hood := origin + (rl.Vector2{0, -10} + look * 0.5) * s
	fill_ellipse(hood, rl.Vector2{10, 8} * s, 0, rl.Fade(PLAYER_HOOD_COLOR, alpha))

	eye_height: f32 = lit ? PLAYER_EYE_RADIUS * PLAYER_SQUINT : PLAYER_EYE_RADIUS
	eye_color := rl.Fade(PLAYER_EYE_COLOR, alpha)
	for side in ([2]f32{-1, 1}) {
		eye := origin + (rl.Vector2{4 * side, -10} + look) * s
		fill_ellipse(eye, rl.Vector2{PLAYER_EYE_RADIUS, eye_height} * s, 0, eye_color)
	}
}

// Draws just the cloak in one color, for the dash afterimages.
draw_player_silhouette :: proc(position: rl.Vector2, color: rl.Color) {
	s := f32(PLAYER_ART_SCALE)
	cloak := build_shape(player_cloak[:], position, {s, s})
	fill_shape(cloak, position + PLAYER_CLOAK_CENTER * s, color)
}

// Draws a shade as living smoke: a dark body floating up and down, three
// tendrils swaying below it, and slit eyes looking at its target. `index`
// keeps neighbouring shades from moving in step. `s` sizes it (the Hollow is
// a giant shade) and `alpha` fades all of it.
draw_shade_figure :: proc(shade: Shade, target: rl.Vector2, index: int, s: f32 = SHADE_ART_SCALE, alpha: f32 = 1) {
	time := seconds() + f32(index) * 1.7
	origin := shade.position + {0, math.sin(time * SHADE_FLOAT_SPEED) * SHADE_FLOAT_HEIGHT}
	scale := rl.Vector2{s, s}
	size := s / SHADE_ART_SCALE // the aura grows with the figure

	rl.DrawCircleGradient(origin, SHADE_AURA_RADIUS * size, scale_alpha(SHADE_AURA_COLOR, alpha), SHADE_AURA_EDGE_COLOR)

	tendrils := SHADE_TENDRILS
	for start, i in tendrils {
		previous := origin + start * s
		for step in 1 ..= SHADE_TENDRIL_STEPS {
			along := f32(step) / SHADE_TENDRIL_STEPS // 0 at the body, 1 at the tip
			wave := math.sin(time * SHADE_TENDRIL_SPEED + f32(i) * 2.1 + along * 2.5)
			point := origin + (start + {wave * SHADE_TENDRIL_SWAY * along, SHADE_TENDRIL_LENGTH * along}) * s
			rl.DrawLineEx(previous, point, (3.2 - 2.2 * along) * s, scale_alpha(SHADE_TENDRIL_COLOR, alpha))
			previous = point
		}
	}

	body := build_shape(shade_body[:], origin, scale)
	body_color := shade.flash_time > 0 ? rl.WHITE : SHADE_BODY_COLOR
	outline := shade.health < SHADE_HEALTH ? SHADE_WOUNDED_OUTLINE : SHADE_OUTLINE_COLOR
	fill_shape(body, origin + SHADE_BODY_CENTER * s, scale_alpha(body_color, alpha))
	outline_shape(body, 1.3 * s, scale_alpha(outline, alpha))

	look := rl.Vector2Normalize(target - shade.position) * SHADE_EYE_LOOK
	eye_color := shade.hunting ? SHADE_EYE_HUNT_COLOR : SHADE_EYE_IDLE_COLOR
	for side in ([2]f32{-1, 1}) {
		eye := origin + (rl.Vector2{6.5 * side, -8} + look) * s
		fill_ellipse(eye, SHADE_EYE_SIZE * s, -SHADE_EYE_TILT * side, scale_alpha(eye_color, max(alpha, 0.6))) // the eyes stay visible
	}
}

// Draws a lantern bearer as a tall cloaked figure holding out a swinging
// lantern. The lantern sits at the enemy's position, where its light is.
// Returns the top of the hood, so the "!" can be drawn above it. `s` sizes
// it (the Lamplighter is a giant bearer). `flash`, 0 to 1, tints the whole
// figure red, for a strike that hurt it.
draw_bearer_figure :: proc(enemy: Enemy, target: rl.Vector2, outline: rl.Color, index: int, s: f32 = BEARER_ART_SCALE, flash: f32 = 0) -> (head_top: rl.Vector2) {
	mirror: f32 = target.x < enemy.position.x ? -1 : 1 // hold the lantern out on the side it walks towards
	scale := rl.Vector2{s * mirror, s}
	origin := enemy.position - BEARER_LANTERN_AT * scale
	cloak_color := rl.ColorLerp(BEARER_CLOAK_COLOR, BEARER_FLASH_COLOR, flash)
	outline := rl.ColorLerp(outline, BEARER_FLASH_COLOR, flash)

	fill_ellipse(origin + rl.Vector2{-2, 32} * scale, {18 * s, 4 * s}, 0, ART_SHADOW_COLOR)
	cloak := build_shape(bearer_cloak[:], origin, scale)
	fill_shape(cloak, origin + BEARER_CLOAK_CENTER * scale, cloak_color)
	outline_shape(cloak, 1.5 * s, outline)

	fill_ellipse(origin + rl.Vector2{-3, -23} * scale, {6 * s, 5 * s}, 0, rl.ColorLerp(BEARER_FACE_COLOR, BEARER_FLASH_COLOR, flash))
	eye_color := enemy.state == .Chase ? ENEMY_OUTLINE_CHASE : BEARER_EYE_COLOR
	rl.DrawCircleV(origin + rl.Vector2{-1, -23} * scale, max(1, 1.6 * s), eye_color)

	// The arm reaches out to the hook, and the lantern rocks below it.
	elbow := origin + rl.Vector2{14, -5} * scale
	hook := origin + BEARER_HOOK_AT * scale
	rl.DrawLineEx(origin + rl.Vector2{6, -8} * scale, elbow, 4 * s, cloak_color)
	rl.DrawLineEx(elbow, hook, 4 * s, cloak_color)

	swing := math.sin(seconds() * BEARER_SWING_SPEED + f32(index) * 1.3) * BEARER_SWING_DEGREES
	down := rl.Vector2Rotate({0, 1}, swing * math.RAD_PER_DEG)
	lantern := hook + down * (BEARER_LANTERN_AT.y - BEARER_HOOK_AT.y) * s
	rl.DrawLineEx(hook, lantern, 1.2 * s, BEARER_FRAME_COLOR)
	ls := s * BEARER_LANTERN_SIZE
	fill_ellipse(lantern, {6.2 * ls, 7.6 * ls}, swing, BEARER_FRAME_COLOR)
	fill_ellipse(lantern, {5 * ls, 6.4 * ls}, swing, BEARER_LANTERN_COLOR)
	rl.DrawCircleV(lantern, 2.4 * ls, BEARER_FLAME_COLOR)

	return origin + rl.Vector2{-3, -38} * scale
}

// Draws the Beacon as an old lighthouse lamp: a ring of dashes turning with
// the beam, a heavy body and an eye whose pupil follows the player. The eye
// shrinks and dims as wicks go out, so the boss looks weaker.
// Draws a moth: a dusky body with two pairs of wings beating fast, faster
// still while it dives, and eyes that turn red when it does. Moths live in
// bright light, so like the shards they are dark with a darker outline to
// stand out against it. It bobs a little as it flies.
draw_moth_figure :: proc(moth: Moth, index: int) {
	t := seconds() + f32(index) * 0.37
	s := f32(MOTH_ART_SCALE)
	beat_speed: f32 = moth.diving ? MOTH_DIVE_BEAT : MOTH_BEAT
	beat := 0.35 + 0.65 * abs(math.sin(t * beat_speed)) // how open the wings are
	center := moth.position + {0, math.sin(t * 5) * 1.5}

	for side in ([2]f32{-1, 1}) {
		fore := center + rl.Vector2{side * 7 * beat, -2} * s
		hind := center + rl.Vector2{side * 5 * beat, 4} * s
		fill_ellipse(fore, rl.Vector2{7 * beat + 1, 6.5} * s, side * -25, MOTH_OUTLINE_COLOR)
		fill_ellipse(hind, rl.Vector2{5 * beat + 1, 5} * s, side * 30, MOTH_OUTLINE_COLOR)
	}
	for side in ([2]f32{-1, 1}) {
		fill_ellipse(center + rl.Vector2{side * 7 * beat, -2} * s, rl.Vector2{7 * beat, 5.5} * s, side * -25, MOTH_WING_COLOR)
		fill_ellipse(center + rl.Vector2{side * 5 * beat, 4} * s, rl.Vector2{5 * beat, 4} * s, side * 30, MOTH_HIND_WING_COLOR)
		rl.DrawCircleV(center + rl.Vector2{side * 8 * beat, -3} * s, 1.3 * s, MOTH_WING_SPOT_COLOR) // an eyespot on each wing
		rl.DrawLineEx(center + rl.Vector2{side * 1, -5} * s, center + rl.Vector2{side * 4, -11} * s, 1.2, MOTH_OUTLINE_COLOR)
	}
	fill_ellipse(center, rl.Vector2{2.8, 6.5} * s, 0, MOTH_OUTLINE_COLOR)
	fill_ellipse(center, rl.Vector2{2, 5.5} * s, 0, MOTH_BODY_COLOR)
	eye_color: rl.Color = moth.diving ? MOTH_EYE_DIVE_COLOR : MOTH_EYE_COLOR
	rl.DrawCircleV(center + rl.Vector2{-1.4, -3.8} * s, 1.2 * s, eye_color)
	rl.DrawCircleV(center + rl.Vector2{1.4, -3.8} * s, 1.2 * s, eye_color)
}

// What is left of the Beacon after it bursts: a dark shell with cracks
// running out from where the eye was.
draw_beacon_husk :: proc() {
	rl.DrawCircleV(BOSS_CENTER, BOSS_BODY_RADIUS, BEACON_HUSK_COLOR)
	rl.DrawCircleV(BOSS_CENTER, BOSS_BODY_RADIUS - BOSS_BODY_OUTLINE, BOSS_BODY_COLOR)
	for i in 0 ..< BEACON_HUSK_CRACKS {
		angle := f32(i) * 2 * math.PI / BEACON_HUSK_CRACKS + 0.4 * f32(i % 2)
		direction := rl.Vector2{math.cos(angle), math.sin(angle)}
		bend := rl.Vector2{-direction.y, direction.x} * 4
		middle := BOSS_CENTER + direction * BOSS_BODY_RADIUS * 0.5 + bend
		rl.DrawLineEx(BOSS_CENTER, middle, 2, BEACON_HUSK_COLOR)
		rl.DrawLineEx(middle, BOSS_CENTER + direction * (BOSS_BODY_RADIUS - 2), 2, BEACON_HUSK_COLOR)
	}
}

draw_beacon_figure :: proc(boss: Boss, player_position: rl.Vector2) {
	dash_degrees := f32(360) / BEACON_RING_DASHES
	for i in 0 ..< BEACON_RING_DASHES {
		start := boss.beam_angle + f32(i) * dash_degrees
		rl.DrawRing(BOSS_CENTER, BEACON_RING_RADIUS - BEACON_RING_WIDTH, BEACON_RING_RADIUS, start, start + dash_degrees / 2, 4, BOSS_BODY_OUTLINE_COLOR)
	}

	rl.DrawCircleV(BOSS_CENTER, BOSS_BODY_RADIUS, BOSS_BODY_OUTLINE_COLOR)
	rl.DrawCircleV(BOSS_CENTER, BOSS_BODY_RADIUS - BOSS_BODY_OUTLINE, BOSS_BODY_COLOR)
	rl.DrawCircleV(BOSS_CENTER, BEACON_INNER_RADIUS, BEACON_INNER_COLOR)

	burning := f32(BOSS_WICK_COUNT - boss.wicks_snuffed) / BOSS_WICK_COUNT
	eye_radius := BOSS_EYE_MIN_RADIUS + (BOSS_EYE_RADIUS - BOSS_EYE_MIN_RADIUS) * burning
	rl.DrawCircleV(BOSS_CENTER, eye_radius, rl.ColorLerp(BOSS_EYE_DIM_COLOR, BOSS_EYE_COLOR, burning))

	look := rl.Vector2Normalize(player_position - BOSS_CENTER) * eye_radius * BEACON_PUPIL_LOOK
	rl.DrawCircleV(BOSS_CENTER + look, eye_radius * BEACON_PUPIL_FRACTION, BEACON_PUPIL_COLOR)
}

// --- The blade ---

// The player's weapon: a sword of dark light, the only kind of blade that
// can cut a shade. A blade of pure darkness that shines: pitch black, edged
// in bright violet light, inside a soft pulsing aura, with a shimmer running
// up it and motes of light drifting off it. The guard, grip and pommel are
// blackened iron. It swings from one side of the arc to the other, easing out
// so it snaps fast and settles, and leaves a crescent of darkness rimmed with
// light behind it before fading. Its shape (reach,
// arc, timing) is the same as any sword's; only the look is its own.

// --- Tunable values ---
BLADE_SWEEP_PART    :: 0.55 // fraction of the swing spent sweeping; the rest it lingers and fades
BLADE_HAND_DISTANCE :: 14.0 // pixels from the player's center to the hand
BLADE_GRIP_BEHIND   :: 4.0  // pixels of grip between the pommel and the hand
BLADE_GRIP_AHEAD    :: 5.0  // pixels of grip between the hand and the guard
BLADE_HALF_WIDTH    :: 2.8  // pixels from the middle of the blade to each edge
BLADE_SHOULDER      :: 0.8  // fraction of the blade's length where it starts narrowing to the point
GUARD_HALF_WIDTH    :: 8.0  // pixels the crossguard reaches either side
GUARD_THICKNESS     :: 3.5
POMMEL_RADIUS       :: 2.6
GRIP_WRAPS          :: 3    // dark bands of leather on the grip
BLADE_LUNGE         :: 3.0  // pixels the figure leans into the swing
TRAIL_DEGREES       :: 110.0 // how far behind the blade the smear reaches
TRAIL_SLICES        :: 36

AURA_LAYERS         :: 3    // soft rings of light round the blade, each wider and fainter
AURA_WIDTH          :: 2.2  // pixels each ring adds round the blade
AURA_PULSE_SPEED    :: 6.0  // radians per second of the aura's slow pulse
SHIMMER_SPEED       :: 2.5  // shimmers per second running from the guard to the tip
MOTE_COUNT          :: 6    // motes of light drifting off the trailing edge
MOTE_DRIFT          :: 9.0  // pixels a mote drifts before it is gone

BLADE_CORE_COLOR    :: rl.Color{4, 2, 10, 255}      // pure darkness
BLADE_RIM_COLOR     :: rl.Color{200, 170, 255, 255} // the light that edges it
AURA_COLOR          :: rl.Color{130, 80, 220, 255}
SHIMMER_COLOR       :: rl.Color{225, 205, 255, 255}
MOTE_COLOR          :: rl.Color{190, 150, 255, 255}
BLADE_OUTLINE_COLOR :: rl.Color{12, 8, 20, 255}
BLADE_FLARE_COLOR   :: rl.Color{215, 190, 255, 255} // the flare at the tip while it moves
GUARD_COLOR         :: rl.Color{60, 54, 72, 255}    // blackened iron
GUARD_SHADE_COLOR   :: rl.Color{30, 26, 38, 255}
GRIP_COLOR          :: rl.Color{58, 36, 28, 255}
GRIP_WRAP_COLOR     :: rl.Color{30, 18, 14, 255}
TRAIL_COLOR         :: rl.Color{14, 6, 28, 150}     // the crescent of darkness it leaves
TRAIL_RIM_COLOR     :: rl.Color{170, 120, 255, 170} // the light along its outer edge
TRAIL_RIM_WIDTH     :: 2.0

// How far through the swing the blade is: `sweep` goes 0 to 1 while it moves,
// and `fade` goes 1 to 0 once it has stopped.
blade_swing_progress :: proc(player: Player) -> (sweep, fade: f32) {
	progress := 1 - player.attack_time_left / ATTACK_DURATION
	t := min(1, progress / BLADE_SWEEP_PART)
	sweep = 1 - (1 - t) * (1 - t) * (1 - t) // ease out
	fade = progress < BLADE_SWEEP_PART ? 1 : (1 - progress) / (1 - BLADE_SWEEP_PART)
	return
}

// The opposite of blade_swing_progress: the attack_time_left at which the
// blade has swept `sweep` (0..1) of the way across.
blade_time_left_at_sweep :: proc(sweep: f32) -> f32 {
	t := 1 - math.cbrt(1 - clamp(sweep, 0, 1)) // undoes the ease out
	return ATTACK_DURATION * (1 - t * BLADE_SWEEP_PART)
}

// Pixels the figure leans towards the swing, strongest at the start.
blade_lunge :: proc(player: Player) -> rl.Vector2 {
	if !is_attacking(player) do return {}
	sweep, _ := blade_swing_progress(player)
	return player.attack_direction * BLADE_LUNGE * (1 - sweep)
}

// Reports whether the blade should be drawn behind the figure, which it is
// while swinging upwards, away from the camera.
blade_behind_player :: proc(player: Player) -> bool {
	return player.attack_direction.y < -0.3
}

// Draws the smear, then the arm, grip, guard and blade at the current angle.
draw_blade_swing :: proc(player: Player, alpha: f32 = 1, reach: f32 = ATTACK_RANGE) {
	if !is_attacking(player) do return
	sweep, fade := blade_swing_progress(player)
	a := alpha * fade

	start := direction_angle(player.attack_direction) - ATTACK_HALF_ARC
	angle := start + 2 * ATTACK_HALF_ARC * sweep
	center := player.position + blade_lunge(player)

	// The smear: thin slices, faint and narrow at the tail, bright at the blade.
	// It shrinks towards the blade as the swing fades.
	tail := max(start, angle - TRAIL_DEGREES * fade)
	outer := reach // the blade's tip is exactly as far as the strike reaches
	for i in 0 ..< TRAIL_SLICES {
		t0 := f32(i) / TRAIL_SLICES
		t1 := f32(i + 1) / TRAIL_SLICES
		inner := outer - (outer - BLADE_HAND_DISTANCE - BLADE_GRIP_AHEAD) * t1 * 0.85
		color := rl.Fade(TRAIL_COLOR, a * t1 * t1)
		rl.DrawRing(center, inner, outer, tail + (angle - tail) * t0, tail + (angle - tail) * t1, 2, color)
		rim := rl.Fade(TRAIL_RIM_COLOR, a * t1 * t1)
		rl.DrawRing(center, outer - TRAIL_RIM_WIDTH, outer, tail + (angle - tail) * t0, tail + (angle - tail) * t1, 2, rim)
	}

	// The sword's frame: `along` points out from the player, `side` across it.
	turn := angle * math.RAD_PER_DEG
	along := rl.Vector2{math.cos(turn), math.sin(turn)}
	side := rl.Vector2{-along.y, along.x}
	hand := center + along * BLADE_HAND_DISTANCE
	pommel := hand - along * BLADE_GRIP_BEHIND
	guard := hand + along * BLADE_GRIP_AHEAD
	tip := center + along * outer
	length := outer - BLADE_HAND_DISTANCE - BLADE_GRIP_AHEAD
	outline := rl.Fade(BLADE_OUTLINE_COLOR, a)

	// Arm, grip with leather wraps, and pommel.
	rl.DrawLineEx(center, hand, 4, rl.Fade(PLAYER_CLOAK_COLOR, alpha))
	rl.DrawLineEx(pommel, guard, 4.5, outline)
	rl.DrawLineEx(pommel, guard, 3, rl.Fade(GRIP_COLOR, a))
	for i in 1 ..= GRIP_WRAPS {
		at := pommel + (guard - pommel) * (f32(i) / (GRIP_WRAPS + 1))
		rl.DrawLineEx(at - side * 1.5 - along * 0.6, at + side * 1.5 + along * 0.6, 1, rl.Fade(GRIP_WRAP_COLOR, a))
	}
	rl.DrawCircleV(pommel, POMMEL_RADIUS + 1, outline)
	rl.DrawCircleV(pommel, POMMEL_RADIUS, rl.Fade(GUARD_COLOR, a))
	rl.DrawCircleV(pommel, POMMEL_RADIUS * 0.45, rl.Fade(BLADE_RIM_COLOR, a * 0.8)) // a point of the same light set in the pommel

	// The blade's outline: straight and double-edged, narrowing to a point
	// near the end. `blade_outline(grow)` widens it by `grow` pixels all round.
	w := f32(BLADE_HALF_WIDTH)
	time := seconds()
	shoulder := guard + along * (length * BLADE_SHOULDER)
	blade_outline :: proc(guard, shoulder, tip, along, side: rl.Vector2, w, grow: f32) -> [5]rl.Vector2 {
		return {
			guard - side * (w + grow) - along * grow,
			shoulder - side * (w * 0.9 + grow),
			tip + along * grow,
			shoulder + side * (w * 0.9 + grow),
			guard + side * (w + grow) - along * grow,
		}
	}
	fill_blade :: proc(corners: [5]rl.Vector2, middle: rl.Vector2, color: rl.Color) {
		for i in 0 ..< len(corners) do draw_triangle(middle, corners[i], corners[(i + 1) % len(corners)], color)
	}
	middle := guard + along * (length * 0.45)

	// A soft aura of light, pulsing slowly, wider and fainter ring by ring.
	pulse := 0.75 + 0.25 * math.sin(time * AURA_PULSE_SPEED)
	for layer := AURA_LAYERS; layer >= 1; layer -= 1 {
		corners := blade_outline(guard, shoulder, tip, along, side, w, AURA_WIDTH * f32(layer))
		fill_blade(corners, middle, rl.Fade(AURA_COLOR, a * pulse * 0.22 / f32(layer)))
	}

	// The blade itself: pure darkness, edged in bright light.
	corners := blade_outline(guard, shoulder, tip, along, side, w, 0)
	for i in 0 ..< len(corners) {
		rl.DrawLineEx(corners[i], corners[(i + 1) % len(corners)], 1.6, rl.Fade(BLADE_RIM_COLOR, a))
	}
	fill_blade(blade_outline(guard, shoulder, tip, along, side, w, -0.6), middle, rl.Fade(BLADE_CORE_COLOR, a))

	// A shimmer of light runs from the guard to the tip, over and over.
	run := time * SHIMMER_SPEED
	run -= math.floor(run)
	at := guard + along * (length * run)
	reach_across := run < BLADE_SHOULDER ? w : w * (1 - run) / (1 - BLADE_SHOULDER)
	rl.DrawLineEx(at - side * reach_across, at + side * reach_across, 1.4, rl.Fade(SHIMMER_COLOR, a * 0.8))

	// Motes of light drift off the trailing (-side) edge while it sweeps.
	if sweep < 1 {
		for k in 0 ..< MOTE_COUNT {
			life := time * 1.7 + f32(k) * 0.37
			life -= math.floor(life) // 0 to 1, each mote on its own cycle
			t := (f32(k) + 0.5) / MOTE_COUNT
			start := guard + along * (length * t) - side * w
			mote := start - side * (MOTE_DRIFT * life) - along * (MOTE_DRIFT * 0.3 * life)
			rl.DrawCircleV(mote, 1.3 * (1 - life) + 0.4, rl.Fade(MOTE_COLOR, a * (1 - life) * (1 - sweep * 0.5)))
		}
	}

	// Crossguard, with rounded ends and a darker underside.
	guard_left := guard - side * GUARD_HALF_WIDTH
	guard_right := guard + side * GUARD_HALF_WIDTH
	rl.DrawLineEx(guard_left, guard_right, GUARD_THICKNESS + 1.5, outline)
	rl.DrawCircleV(guard_left, GUARD_THICKNESS * 0.75 + 0.75, outline)
	rl.DrawCircleV(guard_right, GUARD_THICKNESS * 0.75 + 0.75, outline)
	rl.DrawLineEx(guard_left, guard_right, GUARD_THICKNESS, rl.Fade(GUARD_COLOR, a))
	rl.DrawLineEx(guard_left - along * 0.9, guard_right - along * 0.9, 1, rl.Fade(GUARD_SHADE_COLOR, a))
	rl.DrawCircleV(guard_left, GUARD_THICKNESS * 0.75, rl.Fade(GUARD_COLOR, a))
	rl.DrawCircleV(guard_right, GUARD_THICKNESS * 0.75, rl.Fade(GUARD_COLOR, a))

	// The gloved hand over the grip, and a violet flare at the tip while moving.
	rl.DrawCircleV(hand, 2.6, rl.Fade(PLAYER_RIM_COLOR, alpha))
	if sweep < 1 {
		flare := 4 * (1 - sweep) + 1.5
		flare_color := rl.Fade(BLADE_FLARE_COLOR, a)
		rl.DrawCircleV(tip, flare * 0.9, rl.Fade(AURA_COLOR, a * 0.4))
		rl.DrawLineEx(tip - along * flare, tip + along * flare, 1.2, flare_color)
		rl.DrawLineEx(tip - side * flare, tip + side * flare, 1.2, flare_color)
		rl.DrawCircleV(tip, 1.3, flare_color)
	}
}
