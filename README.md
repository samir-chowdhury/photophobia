# photophobia
A place where Light causes pain, and Darkness brings solace.

Photophobia is a top-down roguelite made with [Odin](https://odin-lang.org) and [raylib](https://www.raylib.com). Light drains your composure and darkness restores it. Each run takes you through randomly generated maze rooms, each bigger than the last, collecting shards hidden in the light, choosing upgrades between rooms and facing a boss at the end.

## How to play

- **Composure** is your health. It drains while you stand in any light and recovers in darkness. When it runs out, the run ends, but you can retry the room you died in: the same room, with the composure and upgrades you had when you entered it. Walls block light, so a wall between you and a light keeps you in darkness.
- **Mazes:** every room is a randomly carved maze of narrow corridors, with a few loops so you can double back around danger. The first room fits on one screen. Each room after it adds more corridors, and the camera follows you.
- **Shards:** each room hides 3 shards, each inside a pool of light in an open chamber. Collect them all to open the exit on the right edge of the maze, placed as far along the corridors from the start as possible. Arrows at the edge of the screen point to shards you cannot see, and to the exit once it opens.
- **Lantern bearers** guard posts in the maze, patrolling back and forth along a short route with their own light. Rooms 1 to 4 have 1, 2, 3 and 4 of them. If they can see you standing in light, with no wall in the way, they chase you through the corridors. Stay out of sight in darkness for a moment to lose them. They cannot be fought.
- **Shades** lurk in the darkness and hunt you through the maze once they can see you, but they can never enter light. Their touch costs composure. Strike them twice to bring them down, and each one you bring down gives composure back (lifesteal). Dashing passes straight through them. Striking down the last shade in a room plays a short slow-motion moment that zooms in on the final blow.
- **Moths** circle the lights from room 2 on (1, 2, then 3 of them). When they see you standing in any light, they leave their light and dive at you through the corridors; back in darkness, they flutter home. Their touch costs a little composure, and one strike swats them.
- **Strike:** J swings in the direction you are facing, and a left click swings towards the mouse. Strikes hurt shades and moths.
- **Dash:** you have a short dash with 2 charges. Charges only come back while you are in darkness.
- **Upgrades:** after each of the first 4 rooms, choose 1 of 3 random upgrades. Upgrades last until the run ends.
- **Unlocks:** four more upgrades join the pool for good as you progress across runs: Long Reach (reach room 2), Swift Strike (room 3), Thick Skin (room 4) and Shroud (beat the Beacon). Your best room and wins are shown on the title screen and saved in `progress.cfg`.
- **The Beacon:** room 5 is the boss, a lamp that sweeps beams of light around a large arena. Pillars block the beams and leave shadows to hide in. Stay in the pool of light around each of its 4 wicks for a moment to snuff it out; the snuffing starts as soon as you step into the pool, and a ring round the pool shows how close it is. The fight opens with a short introduction (Space, J or Enter skips it), and once the last wick is out the Beacon is exposed: its core light shrinks and you can strike it. Its beams keep sweeping, so time your approach. Five strikes make it shake, burst and go dark, which wins the run.

## Controls

| Key | Action |
| --- | --- |
| WASD | Move |
| Space | Dash |
| J or left click | Strike (J aims where you face, a click aims at the mouse); hurts shades, moths and the exposed Beacon |
| 1, 2, 3 or click | Choose an upgrade |
| Esc | Pause and resume (the game also pauses when its window loses focus). Quits from the title and end screens, and goes back from the settings |
| Settings | Settings, from the title or pause menu: Up/Down to choose, Enter or Left/Right to change Fullscreen, Music (on or off) or Resolution (1280x720, 1600x900, 1920x1080, 2560x1440, 3840x2160; the game starts at 1920x1080 until you pick another). Your choices are saved in `settings.cfg`, Esc goes back |
| Up/Down, Enter | Menus. Title: Start run, Controls, Settings or Exit game. Pause: Resume, Settings, Controls, Return to title or Exit game. Controls lists every key, or every button while using a controller (W/S and the mouse work too) |
| F11 | Switch fullscreen at any time |
| Enter | After a death: retry the room you died in, exactly as you entered it |
| R | Start a new run (end screens) |
| T | Return to the title (end screens) |

### Controller

The first controller connected works alongside the keyboard and mouse (Xbox, PlayStation and most others; the names below are Xbox buttons). The title screen, hints and menus show controller buttons while you are using one.

| Button | Action |
| --- | --- |
| Left stick or D-pad | Move; move through menus |
| A | Dash; confirm in menus; start a run; retry the room after a death (Start begins a new run instead) |
| X, RB or RT | Strike (aims with the right stick when it is pushed, otherwise where you face) |
| LB or LT | Dash |
| Start | Pause and resume |
| B | Back in menus; return to the title from the end screens |

## Building

You need the [Odin compiler](https://odin-lang.org/docs/install/). raylib comes with Odin's `vendor` library, so nothing else needs installing. The game was developed with Odin `dev-2026-11` on macOS.

```sh
odin run .     # build and play
odin test .    # run the tests
```

In VS Code, these are also available as the `odin run` and `odin test` tasks.

## Project structure

Every `.odin` file in the folder belongs to one package, `main`.

| File | Contents |
| --- | --- |
| `main.odin` | Window, game loop, `Game` and game states |
| `input.odin` | Keyboard and controller input, turned into the same actions |
| `menu.odin` | The boxed menus and the controls page, shared by the title and pause screens |
| `title.odin`, `pause.odin` | Title screen and pause menu |
| `settings.odin` | Settings menu, fullscreen, resolution (drawing detail; the window keeps its size), music, saving them in `settings.cfg`, and fitting the picture to any window |
| `player.odin`, `dash.odin` | Movement and the dash |
| `composure.odin` | Composure drain and recovery, what counts as lit |
| `room.odin`, `pickups.odin` | Room generation, shards and the exit |
| `maze.odin` | Maze carving, walls, movement against walls, line of sight, paths through the maze and the camera |
| `enemy.odin` | Lantern bearers |
| `moth.odin` | Moths |
| `shade.odin`, `attack.odin` | Shades and the player's strike |
| `upgrades.odin` | Run stats and upgrades |
| `progress.odin` | Progress across runs (best room, wins), upgrade unlocks, saved in `progress.cfg` |
| `boss.odin` | The Beacon |
| `boss_cinematics.odin` | The Beacon's introduction and defeat |
| `draw.odin` | Drawing for rooms, HUD and menus |
| `indicators.odin` | Arrows at the screen edge pointing to shards, the exit and wicks out of sight |
| `sprites.odin` | Character art (player, shades, moths, lantern bearers, the Beacon), drawn from curves in code |
| `lights.odin` | Animated drawing for lights, blocked by walls: breathing glow, lantern flicker, edge ring and drifting dust |
| `finisher.odin` | The slow-motion zoom when the last shade in a room falls |
| `effects.odin` | Light glow, particles and fades |
| `audio.odin` | Background music, and sound effects generated in code |
| `audio_background.mp3` | The background music, loaded from the folder the game is started from |
| `*_test.odin` | Tests. Each is wrapped in `when ODIN_TEST`, so it is only compiled by `odin test` |

Gameplay numbers are constants at the top of each file, under `Tunable values`.

## Debug key

While `DEBUG_KEYS` is `true` in `main.odin`, pressing **B** during a room jumps straight to the boss. Set it to `false` to remove the shortcut from the build.
