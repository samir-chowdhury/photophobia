package main

import rl "vendor:raylib"

main :: proc() {
	rl.InitWindow(1280, 720, "Photophobia")
	defer rl.CloseWindow()
	rl.SetTargetFPS(60)

	for !rl.WindowShouldClose() {
		rl.BeginDrawing()
		rl.ClearBackground(rl.BLACK)
		rl.DrawText("Photophobia", 20, 20, 32, rl.RAYWHITE)
		rl.EndDrawing()
	}
}