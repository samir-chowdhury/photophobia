package main

import "core:fmt"
import "core:reflect"
import "core:strconv"
import "core:strings"
import rl "vendor:raylib"

// The game's feel, read from TUNING_FILE when the game starts, so it can be
// tuned without rebuilding. Each value in the file is `name = value`, named
// like the fields of Tuning; `#` starts a comment.
//
// The constants in the other files are the defaults. A value missing from
// the file, or one that is not a positive number, keeps its default. If the
// values together break one of the game's rules (every chaser must stay
// slower than the player, for example), the whole file is ignored and the
// game runs on the defaults, printing why.
//
// `tuning` is the game's one global: it is set once at startup by main and
// only read after that. Tests never load the file, so they see the defaults.
//
// Values that size arrays or that #asserts depend on (counts, grid sizes,
// health in strikes) stay constants in code.

// --- Tunable values ---
TUNING_FILE :: "data/tuning.cfg" // relative to the folder the game is started from

// --- Data ---
Tuning :: struct {
	// The player
	player_speed:         f32,
	dash_distance:        f32,
	dash_duration:        f32,
	dash_recharge_time:   f32,
	health_max:           f32,
	health_drain_rate:    f32,
	health_recovery_rate: f32,
	player_hurt_time:     f32,
	attack_range:         f32,
	attack_cooldown:      f32,
	// Shades
	shade_wander_speed: f32,
	shade_hunt_speed:   f32,
	shade_sense_range:  f32,
	shade_damage:       f32,
	shade_lifesteal:    f32,
	// Lantern bearers
	enemy_light_radius: f32,
	enemy_wander_speed: f32,
	enemy_chase_speed:  f32,
	enemy_sight_range:  f32,
	enemy_lose_time:    f32,
	// Moths
	moth_dive_speed:   f32,
	moth_return_speed: f32,
	moth_sense_range:  f32,
	moth_damage:       f32,
	// The Beacon: how fast its beam turns after 0, 1, 2 and 3 wicks are out
	beacon_beam_speeds: [BOSS_WICK_COUNT]f32,
	// The Lamplighter
	lamplighter_walk_speed:    f32,
	lamplighter_speed_per_hit: f32,
	lamplighter_chase_speed:   f32,
	lamplighter_sight_range:   f32,
	lamplighter_lose_time:     f32,
	lamplighter_damage:        f32,
	// The Hollow
	hollow_speed:         f32,
	hollow_speed_per_hit: f32,
	hollow_solid_slow:    f32,
	hollow_damage:        f32,
	candle_burn_time:     f32,
	// The finisher
	finisher_time:    f32,
	finisher_slowest: f32,
	finisher_zoom:    f32,
}

DEFAULT_TUNING :: Tuning {
	player_speed              = PLAYER_SPEED,
	dash_distance             = DASH_DISTANCE,
	dash_duration             = DASH_DURATION,
	dash_recharge_time        = DASH_RECHARGE_TIME,
	health_max                = HEALTH_MAX,
	health_drain_rate         = HEALTH_DRAIN_RATE,
	health_recovery_rate      = HEALTH_RECOVERY_RATE,
	player_hurt_time          = PLAYER_HURT_TIME,
	attack_range              = ATTACK_RANGE,
	attack_cooldown           = ATTACK_COOLDOWN,
	shade_wander_speed        = SHADE_WANDER_SPEED,
	shade_hunt_speed          = SHADE_HUNT_SPEED,
	shade_sense_range         = SHADE_SENSE_RANGE,
	shade_damage              = SHADE_DAMAGE,
	shade_lifesteal           = SHADE_LIFESTEAL,
	enemy_light_radius        = ENEMY_LIGHT_RADIUS,
	enemy_wander_speed        = ENEMY_WANDER_SPEED,
	enemy_chase_speed         = ENEMY_CHASE_SPEED,
	enemy_sight_range         = ENEMY_SIGHT_RANGE,
	enemy_lose_time           = ENEMY_LOSE_TIME,
	moth_dive_speed           = MOTH_DIVE_SPEED,
	moth_return_speed         = MOTH_RETURN_SPEED,
	moth_sense_range          = MOTH_SENSE_RANGE,
	moth_damage               = MOTH_DAMAGE,
	beacon_beam_speeds        = BOSS_BEAM_SPEEDS,
	lamplighter_walk_speed    = LAMPLIGHTER_WALK_SPEED,
	lamplighter_speed_per_hit = LAMPLIGHTER_SPEED_PER_HIT,
	lamplighter_chase_speed   = LAMPLIGHTER_CHASE_SPEED,
	lamplighter_sight_range   = LAMPLIGHTER_SIGHT_RANGE,
	lamplighter_lose_time     = LAMPLIGHTER_LOSE_TIME,
	lamplighter_damage        = LAMPLIGHTER_DAMAGE,
	hollow_speed              = HOLLOW_SPEED,
	hollow_speed_per_hit      = HOLLOW_SPEED_PER_HIT,
	hollow_solid_slow         = HOLLOW_SOLID_SLOW,
	hollow_damage             = HOLLOW_DAMAGE,
	candle_burn_time          = CANDLE_BURN_TIME,
	finisher_time             = FINISHER_TIME,
	finisher_slowest          = FINISHER_SLOWEST,
	finisher_zoom             = FINISHER_ZOOM,
}

tuning := DEFAULT_TUNING

// Reads TUNING_FILE into `tuning`. With no file, or a file that breaks a
// rule, the defaults stay, and any problem is printed.
load_tuning :: proc(path: string = TUNING_FILE) {
	cpath := strings.clone_to_cstring(path, context.temp_allocator)
	if !rl.FileExists(cpath) {
		fmt.eprintfln("%s not found, using the built-in tuning", path)
		return
	}
	data := rl.LoadFileText(cpath)
	defer rl.UnloadFileText(data)
	result, problems := parse_tuning(string(cstring(data)), context.temp_allocator)
	for problem in problems do fmt.eprintfln("%s: %s", path, problem)
	if broken, ok := tuning_rule_broken(result); !ok {
		fmt.eprintfln("%s: %s, so the whole file is ignored and the built-in tuning is used", path, broken)
		return
	}
	tuning = result
}

// Reads `name = value` lines over the defaults. Lists are written
// `a, b, c, d`. Unknown names and values that are not positive numbers are
// reported and leave the default alone.
parse_tuning :: proc(text: string, allocator := context.allocator) -> (result: Tuning, problems: [dynamic]string) {
	result = DEFAULT_TUNING
	problems = make([dynamic]string, allocator)
	lines := strings.split_lines(text, context.temp_allocator)
	for raw, i in lines {
		line := raw
		if hash := strings.index_byte(line, '#'); hash >= 0 do line = line[:hash]
		line = strings.trim_space(line)
		if line == "" do continue
		eq := strings.index_byte(line, '=')
		if eq < 0 {
			append(&problems, fmt.aprintf("line %d: expected name = value", i + 1, allocator = allocator))
			continue
		}
		name := strings.trim_space(line[:eq])
		value := strings.trim_space(line[eq + 1:])
		if !set_tuning_value(&result, name, value) {
			append(&problems, fmt.aprintf("line %d: cannot use %q = %q, keeping the default", i + 1, name, value, allocator = allocator))
		}
	}
	return
}

// Sets the field called `name` from `value`, if both make sense.
set_tuning_value :: proc(t: ^Tuning, name, value: string) -> bool {
	field := reflect.struct_field_by_name(Tuning, name)
	if field.name == "" do return false
	address := uintptr(t) + field.offset
	switch field.type.id {
	case f32:
		number, ok := parse_positive(value)
		if !ok do return false
		(^f32)(address)^ = number
		return true
	case [BOSS_WICK_COUNT]f32:
		parts := strings.split(value, ",", context.temp_allocator)
		if len(parts) != BOSS_WICK_COUNT do return false
		list: [BOSS_WICK_COUNT]f32
		for part, i in parts {
			number, ok := parse_positive(strings.trim_space(part))
			if !ok do return false
			list[i] = number
		}
		(^[BOSS_WICK_COUNT]f32)(address)^ = list
		return true
	}
	return false
}

parse_positive :: proc(text: string) -> (f32, bool) {
	number, ok := strconv.parse_f32(text)
	return number, ok && number > 0
}

// The rules the defaults are checked against with #assert, checked again for
// values from the file. Returns the first rule broken, if any.
tuning_rule_broken :: proc(t: Tuning) -> (rule: string, ok: bool) {
	if t.enemy_chase_speed >= t.player_speed do return "lantern bearers must chase slower than the player moves", false
	if t.shade_hunt_speed >= t.player_speed do return "shades must hunt slower than the player moves", false
	if t.moth_dive_speed >= t.player_speed do return "moths must dive slower than the player moves", false
	if t.lamplighter_chase_speed >= t.player_speed do return "the Lamplighter must chase slower than the player moves", false
	if t.lamplighter_walk_speed + LAMPLIGHTER_HEALTH * t.lamplighter_speed_per_hit >= t.lamplighter_chase_speed {
		return "the Lamplighter must always walk slower than it chases", false
	}
	if t.hollow_speed + HOLLOW_HEALTH * t.hollow_speed_per_hit >= t.player_speed {
		return "the Hollow must stay slower than the player, even at its fastest", false
	}
	if t.hollow_solid_slow > 1 do return "hollow_solid_slow must be at most 1", false
	if ATTACK_DURATION > t.attack_cooldown * 0.8 do return "attack_cooldown is too short for the swing (with Swift Strike)", false
	if t.attack_range + BOSS_BODY_RADIUS <= BOSS_EXPOSED_LIGHT_RADIUS + PLAYER_SIZE / 2 {
		return "attack_range is too short to strike the exposed Beacon from outside its light", false
	}
	if FINISHER_IN_TIME + FINISHER_OUT_TIME > t.finisher_time do return "finisher_time is shorter than its zoom in and out", false
	if t.finisher_slowest > 1 do return "finisher_slowest must be at most 1", false
	if t.finisher_zoom < 1 do return "finisher_zoom must be at least 1", false
	return "", true
}
