package main

import rl "vendor:raylib"

// Keyboard and controller input, turned into the same actions so the rest of
// the game does not care which one the player uses. main reads the input
// once a frame into game.input, and every screen reads that.
//
// Keyboard: WASD to move, Space to dash, J to strike (the mouse also aims and
// strikes, and clicks menus, handled where it is used), Esc to pause or go
// back, arrows or WASD and Enter in menus.
//
// Controller (the first one connected): left stick or D-pad to move and to
// move through menus, A to dash and confirm, X, RB or RT to strike (aimed
// with the right stick when it is pushed), LB or LT also dash, Start to
// pause, B to go back, Y or Select for the settings on the title screen.

// --- Tunable values ---
GAMEPAD          :: 0    // which controller is read
STICK_DEAD_ZONE  :: 0.25 // stick movement smaller than this is ignored, so a resting stick does not drift
STICK_MENU_PUSH  :: 0.6  // how far the stick must be pushed to move through a menu

// --- Data ---
Action :: enum {
	Dash,
	Strike,
	Pause,
	Confirm,
	Back,
	Up,
	Down,
	Left,
	Right,
	Settings,
	Restart,  // a new run, from the end screens
	To_Title, // from the end screens
	Skip,     // the boss intro
}

Input :: struct {
	move:          rl.Vector2, // movement, at most 1 long
	aim:           rl.Vector2, // the right stick's direction while pushed, else zero
	pressed:       bit_set[Action], // actions started this frame
	using_gamepad: bool, // the controller was used more recently than the keyboard or mouse
}

// What read_input remembers between frames.
Input_History :: struct {
	stick_step:    [2]int, // the menu direction the left stick was held in last frame
	using_gamepad: bool,
}

// Reads the keyboard and the controller into this frame's actions.
read_input :: proc(history: ^Input_History) -> (input: Input) {
	keyboard_move: rl.Vector2
	if rl.IsKeyDown(.W) do keyboard_move.y -= 1
	if rl.IsKeyDown(.S) do keyboard_move.y += 1
	if rl.IsKeyDown(.A) do keyboard_move.x -= 1
	if rl.IsKeyDown(.D) do keyboard_move.x += 1
	input.move = rl.Vector2Normalize(keyboard_move)

	keys :: proc(input: ^Input, action: Action, list: ..rl.KeyboardKey) {
		for key in list {
			if rl.IsKeyPressed(key) do input.pressed += {action}
		}
	}
	keys(&input, .Dash, .SPACE)
	keys(&input, .Strike, .J)
	keys(&input, .Pause, .ESCAPE)
	keys(&input, .Confirm, .ENTER, .KP_ENTER)
	keys(&input, .Back, .ESCAPE)
	keys(&input, .Up, .UP, .W)
	keys(&input, .Down, .DOWN, .S)
	keys(&input, .Left, .LEFT, .A)
	keys(&input, .Right, .RIGHT, .D)
	keys(&input, .Settings, .S)
	keys(&input, .Restart, .R)
	keys(&input, .To_Title, .T)
	keys(&input, .Skip, .SPACE, .J, .ENTER)
	if rl.GetKeyPressed() != .KEY_NULL || rl.IsMouseButtonPressed(.LEFT) || rl.GetMouseDelta() != {} {
		history.using_gamepad = false
	}

	if rl.IsGamepadAvailable(GAMEPAD) {
		read_gamepad(&input, history)
	}
	input.using_gamepad = history.using_gamepad
	return
}

// Adds the controller's movement and buttons to `input`.
read_gamepad :: proc(input: ^Input, history: ^Input_History) {
	stick := apply_dead_zone({
		rl.GetGamepadAxisMovement(GAMEPAD, .LEFT_X),
		rl.GetGamepadAxisMovement(GAMEPAD, .LEFT_Y),
	})
	pad: rl.Vector2
	if rl.IsGamepadButtonDown(GAMEPAD, .LEFT_FACE_UP) do pad.y -= 1
	if rl.IsGamepadButtonDown(GAMEPAD, .LEFT_FACE_DOWN) do pad.y += 1
	if rl.IsGamepadButtonDown(GAMEPAD, .LEFT_FACE_LEFT) do pad.x -= 1
	if rl.IsGamepadButtonDown(GAMEPAD, .LEFT_FACE_RIGHT) do pad.x += 1
	pad = rl.Vector2Normalize(pad)
	if stick != {} {
		input.move = stick
	} else if pad != {} {
		input.move = pad
	}
	input.aim = rl.Vector2Normalize(apply_dead_zone({
		rl.GetGamepadAxisMovement(GAMEPAD, .RIGHT_X),
		rl.GetGamepadAxisMovement(GAMEPAD, .RIGHT_Y),
	}))

	buttons :: proc(input: ^Input, action: Action, list: ..rl.GamepadButton) {
		for button in list {
			if rl.IsGamepadButtonPressed(GAMEPAD, button) do input.pressed += {action}
		}
	}
	buttons(input, .Dash, .RIGHT_FACE_DOWN, .LEFT_TRIGGER_1, .LEFT_TRIGGER_2)
	buttons(input, .Strike, .RIGHT_FACE_LEFT, .RIGHT_TRIGGER_1, .RIGHT_TRIGGER_2)
	buttons(input, .Pause, .MIDDLE_RIGHT)
	buttons(input, .Confirm, .RIGHT_FACE_DOWN)
	buttons(input, .Back, .RIGHT_FACE_RIGHT)
	buttons(input, .Up, .LEFT_FACE_UP)
	buttons(input, .Down, .LEFT_FACE_DOWN)
	buttons(input, .Left, .LEFT_FACE_LEFT)
	buttons(input, .Right, .LEFT_FACE_RIGHT)
	buttons(input, .Settings, .RIGHT_FACE_UP, .MIDDLE_LEFT)
	buttons(input, .Restart, .RIGHT_FACE_DOWN, .MIDDLE_RIGHT)
	buttons(input, .To_Title, .RIGHT_FACE_RIGHT)
	buttons(input, .Skip, .RIGHT_FACE_DOWN, .RIGHT_FACE_LEFT, .MIDDLE_RIGHT)

	// Pushing the stick also moves through menus, once per push.
	input.pressed += stick_menu_steps(history, stick)

	// raylib's "last button pressed" stays set after the press, so the
	// buttons are checked one by one for presses this frame instead.
	button_pressed := false
	for button in rl.GamepadButton {
		if button != .UNKNOWN && rl.IsGamepadButtonPressed(GAMEPAD, button) do button_pressed = true
	}
	if button_pressed || stick != {} || input.aim != {} {
		history.using_gamepad = true
	}
}

// Ignores stick movement inside the dead zone, then rescales the rest so
// movement still starts gently just outside it. The result is at most 1 long.
apply_dead_zone :: proc(stick: rl.Vector2) -> rl.Vector2 {
	length := rl.Vector2Length(stick)
	if length < STICK_DEAD_ZONE do return {}
	scaled := (min(length, 1) - STICK_DEAD_ZONE) / (1 - STICK_DEAD_ZONE)
	return stick / length * scaled
}

// The menu directions a stick push starts this frame: one step when it is
// pushed past STICK_MENU_PUSH, and no more until it comes back.
stick_menu_steps :: proc(history: ^Input_History, stick: rl.Vector2) -> (steps: bit_set[Action]) {
	current: [2]int
	if abs(stick.y) >= STICK_MENU_PUSH && abs(stick.y) >= abs(stick.x) do current.y = stick.y < 0 ? -1 : 1
	if abs(stick.x) >= STICK_MENU_PUSH && abs(stick.x) > abs(stick.y) do current.x = stick.x < 0 ? -1 : 1
	if current != history.stick_step {
		if current.y < 0 do steps += {.Up}
		if current.y > 0 do steps += {.Down}
		if current.x < 0 do steps += {.Left}
		if current.x > 0 do steps += {.Right}
	}
	history.stick_step = current
	return
}
