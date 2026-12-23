package main

import "core:math/rand"
import rl "vendor:raylib"

// After clearing each room except the last, the player picks one of a few
// random upgrades. Upgrades change the run's stats and last until the run ends.
// Some upgrades start locked and join the pool for good once the player has
// got far enough in any run (see progress.odin).

// --- Tunable values ---
UPGRADE_OFFER_COUNT :: 3
UPGRADE_KEYS        :: [UPGRADE_OFFER_COUNT]rl.KeyboardKey{.ONE, .TWO, .THREE}

// --- Data ---

// Every stat an upgrade can change. A run starts from default_run_stats, and
// gameplay code reads these instead of the constants they start from.
Run_Stats :: struct {
	move_speed:         f32,
	dash_distance:      f32,
	dash_charges_max:   int,
	dash_recharge_time: f32,
	health_max:         f32,
	drain_rate:         f32,
	recovery_rate:      f32,
	enemy_sight_range:  f32,
	lifesteal:          f32, // health restored per shade struck down
	attack_range:       f32, // how far a strike reaches from the player's center
	attack_cooldown:    f32, // seconds from one strike to the next
	contact_damage:     f32, // multiplies the health shades and moths take on contact
	shroud:             bool, // light does not drain health while dashing
}

Upgrade :: enum {
	Extra_Charge,
	Quick_Recharge,
	Long_Dash,
	Steady_Nerves,
	Nights_Embrace,
	Light_Feet,
	Deep_Reserves,
	Dim_Presence,
	Devour,
	Calm,
	// Unlocked by progress across runs.
	Long_Reach,
	Swift_Strike,
	Thick_Skin,
	Shroud,
}

Upgrade_Info :: struct {
	name:        cstring,
	description: cstring, // may contain "\n", which raylib draws as a new line
	max_stacks:  int,     // 0 means it can be taken any number of times
	unlock:      Unlock_Rule, // the zero rule means it is always available
}

// What any run so far must have achieved for an upgrade to be offered.
Unlock_Rule :: struct {
	room: int, // reached this room
	wins: int, // won this many runs
}

// Read-only table, so it is shared data rather than global mutable state.
@(rodata)
upgrade_info := [Upgrade]Upgrade_Info {
	.Extra_Charge   = {"Second Breath", "+1 dash charge", 2, {}},
	.Quick_Recharge = {"Restless", "Dash charges recover\n25% faster", 2, {}},
	.Long_Dash      = {"Long Stride", "Dashes go 35% further", 2, {}},
	.Steady_Nerves  = {"Steady Nerves", "Light drains you\n20% slower", 3, {}},
	.Nights_Embrace = {"Night's Embrace", "Recover health\n40% faster in darkness", 3, {}},
	.Light_Feet     = {"Light Feet", "Move 12% faster", 2, {}},
	.Deep_Reserves  = {"Deep Reserves", "+25 max health", 2, {}},
	.Dim_Presence   = {"Dim Presence", "Lantern bearers spot\nyou from 20% closer", 2, {}},
	.Devour         = {"Devour", "Striking down a shade\nrestores 50% more", 2, {}},
	.Calm           = {"Calm", "Restore health\nto full", 0, {}},
	.Long_Reach     = {"Long Reach", "Strikes reach\n25% further", 2, {room = 2}},
	.Swift_Strike   = {"Swift Strike", "Strike again\n20% sooner", 1, {room = 3}},
	.Thick_Skin     = {"Thick Skin", "Shades and moths\nhurt 35% less", 2, {room = 4}},
	.Shroud         = {"Shroud", "Light cannot drain\nyou while you dash", 1, {wins = 1}},
}

default_run_stats :: proc() -> Run_Stats {
	return {
		move_speed         = tuning.player_speed,
		dash_distance      = tuning.dash_distance,
		dash_charges_max   = DASH_CHARGES_MAX,
		dash_recharge_time = tuning.dash_recharge_time,
		health_max         = tuning.health_max,
		drain_rate         = tuning.health_drain_rate,
		recovery_rate      = tuning.health_recovery_rate,
		enemy_sight_range  = tuning.enemy_sight_range,
		lifesteal          = tuning.shade_lifesteal,
		attack_range       = tuning.attack_range,
		attack_cooldown    = tuning.attack_cooldown,
		contact_damage     = 1,
	}
}

// Picks up to UPGRADE_OFFER_COUNT different unlocked upgrades the player has
// not maxed out yet. Calm has no limit, so there is always at least one offer.
roll_upgrade_offers :: proc(game: ^Game) {
	available: [len(Upgrade)]Upgrade
	available_count := 0
	for upgrade in Upgrade {
		if !is_upgrade_unlocked(game.progress, upgrade) do continue
		max_stacks := upgrade_info[upgrade].max_stacks
		if max_stacks == 0 || game.upgrade_stacks[upgrade] < max_stacks {
			available[available_count] = upgrade
			available_count += 1
		}
	}
	rand.shuffle(available[:available_count])

	game.upgrade_offer_count = min(available_count, UPGRADE_OFFER_COUNT)
	copy(game.upgrade_offers[:], available[:game.upgrade_offer_count])
	game.upgrade_selection = 0
}

// Waits for the player to pick one of the offers, then applies it and moves
// on to the next room. An offer is picked with its number key, by clicking
// it, or by moving the highlight with left and right (keyboard or
// controller) and confirming.
update_upgrade_choice :: proc(game: ^Game) {
	keys := UPGRADE_KEYS
	for i in 0 ..< game.upgrade_offer_count {
		if rl.IsKeyPressed(keys[i]) {
			choose_upgrade(game, i)
			return
		}
	}
	count := game.upgrade_offer_count
	pressed := game.input.pressed
	before := game.upgrade_selection
	defer if game.state == .Choosing_Upgrade && game.upgrade_selection != before do game.events += {.Menu_Move}
	if .Left in pressed do game.upgrade_selection = (game.upgrade_selection - 1 + count) % count
	if .Right in pressed do game.upgrade_selection = (game.upgrade_selection + 1) % count

	hovered := upgrade_card_at(rl.GetMousePosition(), count)
	if hovered >= 0 && rl.GetMouseDelta() != {} do game.upgrade_selection = hovered

	if .Confirm in pressed {
		choose_upgrade(game, game.upgrade_selection)
	} else if hovered >= 0 && rl.IsMouseButtonPressed(.LEFT) {
		choose_upgrade(game, hovered)
	}
}

// Takes offer number `i`, then moves on to the next room.
choose_upgrade :: proc(game: ^Game, i: int) {
	apply_upgrade(game, game.upgrade_offers[i])
	game.events += {.Upgrade_Chosen}
	game.room += 1
	generate_room(game)
	game.state = .Playing
}

// Where card number `i` of `count` sits on screen: a centered row. Both
// drawing and mouse clicks use this, so they always agree.
upgrade_card_rect :: proc(i, count: int) -> rl.Rectangle {
	row_width := f32(count) * UPGRADE_CARD_SIZE.x + f32(count - 1) * UPGRADE_CARD_GAP
	return {
		x      = (WINDOW_WIDTH - row_width) / 2 + f32(i) * (UPGRADE_CARD_SIZE.x + UPGRADE_CARD_GAP),
		y      = (WINDOW_HEIGHT - UPGRADE_CARD_SIZE.y) / 2,
		width  = UPGRADE_CARD_SIZE.x,
		height = UPGRADE_CARD_SIZE.y,
	}
}

// The number of the card under `point`, or -1 when it is between or outside
// the cards.
upgrade_card_at :: proc(point: rl.Vector2, count: int) -> int {
	for i in 0 ..< count {
		if rl.CheckCollisionPointRec(point, upgrade_card_rect(i, count)) do return i
	}
	return -1
}

// Applies one upgrade to the run. Percentages multiply, so taking an upgrade
// twice compounds (two Light Feet is 1.12 * 1.12, about 25% faster).
apply_upgrade :: proc(game: ^Game, upgrade: Upgrade) {
	game.upgrade_stacks[upgrade] += 1
	stats := &game.stats

	switch upgrade {
	case .Extra_Charge:
		stats.dash_charges_max += 1
	case .Quick_Recharge:
		stats.dash_recharge_time *= 0.75
	case .Long_Dash:
		stats.dash_distance *= 1.35
	case .Steady_Nerves:
		stats.drain_rate *= 0.8
	case .Nights_Embrace:
		stats.recovery_rate *= 1.4
	case .Light_Feet:
		stats.move_speed *= 1.12
	case .Deep_Reserves:
		// The new capacity arrives full, so the upgrade also heals by that much.
		stats.health_max += 25
		game.health += 25
	case .Dim_Presence:
		stats.enemy_sight_range *= 0.8
	case .Devour:
		stats.lifesteal *= 1.5
	case .Calm:
		game.health = stats.health_max
	case .Long_Reach:
		stats.attack_range *= 1.25
	case .Swift_Strike:
		stats.attack_cooldown *= 0.8
	case .Thick_Skin:
		stats.contact_damage *= 0.65
	case .Shroud:
		stats.shroud = true
	}
}
