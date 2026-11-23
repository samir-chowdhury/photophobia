# AI Use Log

## Prototype: light/dark mechanic

- **Date:** 2026-11-23
- **Tool:** Claude Code (Claude Opus 5.5)
- **Branch:** `prototype-light-mechanic`
- **Request:** The student specified the concept, requirements and code structure in a written prompt. The AI wrote the code, comments and this log.

### What was done

1. WASD movement in 8 directions, with delta time and a normalized direction.
2. Four circular light zones, drawn as gradients.
3. Composure with a bar, drain in light, recovery in darkness, a game-over state and restart on R.

### Files changed

| File | Change |
| --- | --- |
| `main.odin` | Replaced the starter window code with the prototype |
| `AI_LOG.md` | Created |

### Decisions and assumptions

- **"Inside" a light zone** means the player's center point is within the radius. A corner touching the light does not count.
- **Overlapping zones** would not stack. Composure drains at one rate however many lights cover the player.
- **Light brightness is only visual.** Drain is the same at the center and the edge of a zone.
- **Zone edges** stay faintly visible instead of fading to nothing, so the safe boundary can be seen.
- **Rates:** drain is 25 per second (4 seconds from full to empty) and recovery is 12 per second. These are starting guesses for playtesting.
- **Start:** the player begins at the screen center, in darkness, with 100 composure.
- **Screen edges:** the player is kept inside the window. This was not specified, but prevents walking out of view.
- **Game over** hides the play area and shows a "Press R to restart" hint under the required text. R does nothing while playing.
- **Starter title text** drawn on screen was removed. The title remains on the window.
- **Structure:** everything stayed in `main.odin`. The `Game` value is local to `main` and passed by pointer, so there are no global variables.

### Verification

- `odin check .` and `odin build .` passed after each code step. The built executable was deleted and not committed.
- The AI did not run the game. Movement feel, visuals, game over and restart still need to be tested by hand.
