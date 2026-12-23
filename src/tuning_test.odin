package main

@(require) import "core:reflect"
@(require) import "core:strings"
@(require) import "core:testing"
@(require) import rl "vendor:raylib"

when ODIN_TEST {
	@(test)
	test_default_tuning_keeps_the_rules :: proc(t: ^testing.T) {
		rule, ok := tuning_rule_broken(DEFAULT_TUNING)
		testing.expectf(t, ok, "the built-in tuning breaks a rule: %s", rule)
	}

	@(test)
	test_parse_tuning_reads_values_over_the_defaults :: proc(t: ^testing.T) {
		text := "# a comment\nplayer_speed = 300  # faster\n\nbeacon_beam_speeds = 1, 2, 3, 4\n"
		result, problems := parse_tuning(text, context.temp_allocator)
		testing.expect_value(t, len(problems), 0)
		testing.expect_value(t, result.player_speed, 300)
		testing.expect_value(t, result.beacon_beam_speeds, [BOSS_WICK_COUNT]f32{1, 2, 3, 4})
		testing.expect_value(t, result.shade_damage, DEFAULT_TUNING.shade_damage) // not in the text
	}

	@(test)
	test_parse_tuning_keeps_defaults_for_bad_lines :: proc(t: ^testing.T) {
		text := "no_such_value = 3\nplayer_speed = fast\nshade_damage = -5\nmoth_damage\nbeacon_beam_speeds = 1, 2\n"
		result, problems := parse_tuning(text, context.temp_allocator)
		testing.expect_value(t, len(problems), 5)
		testing.expect_value(t, result, DEFAULT_TUNING)
	}

	@(test)
	test_tuning_rules_catch_a_chaser_faster_than_the_player :: proc(t: ^testing.T) {
		fast := DEFAULT_TUNING
		fast.enemy_chase_speed = fast.player_speed + 1
		_, ok := tuning_rule_broken(fast)
		testing.expect(t, !ok)
	}

	// The shipped data/tuning.cfg must name every value, each one readable,
	// and keep the rules. Tests run from the project folder.
	@(test)
	test_shipped_tuning_file_is_complete_and_valid :: proc(t: ^testing.T) {
		data := rl.LoadFileText(TUNING_FILE)
		if !testing.expectf(t, data != nil, "could not read %s", TUNING_FILE) do return
		defer rl.UnloadFileText(data)
		text := string(cstring(data))
		result, problems := parse_tuning(text, context.temp_allocator)
		for problem in problems do testing.expectf(t, false, "%s: %s", TUNING_FILE, problem)
		rule, ok := tuning_rule_broken(result)
		testing.expectf(t, ok, "%s breaks a rule: %s", TUNING_FILE, rule)
		// Every field is named in the file, so nothing silently uses a default.
		lines := strings.split_lines(text, context.temp_allocator)
		for name in reflect.struct_field_names(Tuning) {
			found := false
			for line in lines {
				eq := strings.index_byte(line, '=')
				if eq >= 0 && !strings.has_prefix(strings.trim_space(line), "#") && strings.trim_space(line[:eq]) == name {
					found = true
				}
			}
			testing.expectf(t, found, "%s does not set %s", TUNING_FILE, name)
		}
	}
}
