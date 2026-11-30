# photophobia
A place where Light causes pain, and Darkness brings solace.

Photophobia is a top-down roguelite made with [Odin](https://odin-lang.org) and [raylib](https://www.raylib.com). Light drains your composure and darkness restores it. Each run takes you through randomly generated rooms, collecting shards hidden in the light, choosing upgrades between rooms and facing a boss at the end.

## How to play

- **Composure** is your health. It drains while you stand in any light and recovers in darkness. When it runs out, the run ends.
- **Shards:** each room hides 3 shards, each inside a pool of light. Collect them all to open the exit on the right edge of the room.
- **Lantern bearers** wander the rooms carrying their own light. If you are standing in light within their sight, they chase you. Stay in darkness for a moment to lose them. They cannot be fought.
- **Shades** lurk in the darkness and hunt you when you come close, but they can never enter light. Their touch costs composure. Strike them twice to bring them down, and each one you bring down gives composure back (lifesteal). Dashing passes straight through them.
- **Strike:** J swings in the direction you are facing, and a left click swings towards the mouse. Strikes only hurt shades.
- **Dash:** you have a short dash with 2 charges. Charges only come back while you are in darkness.
- **Upgrades:** after each of the first 4 rooms, choose 1 of 3 random upgrades. Upgrades last until the run ends.
- **The Beacon:** room 5 is the boss, a lamp that sweeps beams of light around the arena. Stand on each of its 4 wicks for a moment to snuff it out. Snuffing the last wick wins the run.

## Controls

| Key | Action |
| --- | --- |
| WASD | Move |
| Space | Dash |
| J or left click | Strike (J aims where you face, a click aims at the mouse) |
| 1, 2, 3 or click | Choose an upgrade |
| P | Pause (the game also pauses when its window loses focus) |
| R | Start a new run (end screens) |
| T | Return to the title (pause and end screens) |
| Esc | Quit |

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
| `title.odin`, `pause.odin` | Title and pause screens |
| `player.odin`, `dash.odin` | Movement and the dash |
| `composure.odin` | Composure drain and recovery, what counts as lit |
| `room.odin`, `pickups.odin` | Room generation, shards and the exit |
| `enemy.odin` | Lantern bearers |
| `shade.odin`, `attack.odin` | Shades and the player's strike |
| `upgrades.odin` | Run stats and upgrades |
| `boss.odin` | The Beacon |
| `draw.odin` | Drawing for rooms, HUD and menus |
| `sprites.odin` | Character art (player, shades, lantern bearers, the Beacon), drawn from curves in code |
| `effects.odin` | Light glow, particles and fades |
| `audio.odin` | Background music, and sound effects generated in code |
| `audio_background.mp3` | The background music, loaded from the folder the game is started from |
| `*_test.odin` | Tests. Each is wrapped in `when ODIN_TEST`, so it is only compiled by `odin test` |

Gameplay numbers are constants at the top of each file, under `Tunable values`.

## Debug key

While `DEBUG_KEYS` is `true` in `main.odin`, pressing **B** during a room jumps straight to the boss. Set it to `false` to remove the shortcut from the build.
