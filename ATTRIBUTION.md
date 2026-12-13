# Attribution

Everything Photophobia uses that its author didn't make from scratch, and how the rest was made.

## Music

| Asset | File | Track | Artist | License | Source |
| --- | --- | --- | --- | --- | --- |
| Background music | `assets/music/background.mp3` | Everything In Its Right Place (Instrumental) | Radiohead | **Not licensed.** Copyrighted by its rights holders | [YouTube](https://www.youtube.com/watch?v=WDjMC5Gn63M) |

This track is copyrighted and is used without a license, only because Photophobia is a non-commercial school project. It would have to be replaced with licensed or original music before the game or its trailer could be published or sold.

## Made for this game

- **Sound effects:** every sound effect is synthesized in code from tones at startup (`src/audio.odin`). There are no sound files.
- **Character art and visuals:** the player, shades, moths, lantern bearers and bosses, the lights and all effects are drawn in code from curves and shapes (`src/sprites.odin`, `src/lights.odin`, `src/effects.odin`). There are no image files.
- **Fonts:** the game uses raylib's built-in default font. There are no font files.

## Libraries and tools

| Name | Used for | License |
| --- | --- | --- |
| [Odin](https://odin-lang.org) | Programming language and core library | BSD 3-Clause |
| [raylib](https://www.raylib.com) (Odin `vendor:raylib`) | Window, input, drawing, audio, and the default font | zlib/libpng |

raylib bundles its own dependencies (such as GLFW for windows and input, and miniaudio for sound) under their own permissive licenses. See the raylib repository for details.

## AI assistance

The game was developed with [Claude Code](https://claude.com/claude-code) (Anthropic) as a coding assistant: 53 of the repository's 57 commits are marked `Co-Authored-By: Claude`.

> **TODO:** in your own words, say which parts you designed, decided and wrote yourself.
