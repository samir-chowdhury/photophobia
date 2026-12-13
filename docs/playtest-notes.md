# Playtest and tuning notes

Changes to the game's values and design, with the value **before** and **after**. Each one is taken from the commit history or a comment in the code. The **Source** column says where the change came from:

- **Playtest:** the commit or code says testers ran into it.
- **Design:** an iteration while building, with no playtest recorded.

Current values live in [`data/tuning.cfg`](../data/tuning.cfg).

## Changes driven by playtesting

| Date | What changed | Before | After | Finding | Commit |
| --- | --- | --- | --- | --- | --- |
| 2026-11-26 | Edge glow strength while lit (`GLOW_MAX_ALPHA`, 0–255) | 150, then 100 | 60 | Both earlier values were too strong ("playtesting found 150 and 100 too strong", `src/effects.odin`) | 1bc5cd1 |
| 2026-12-04 | Room 1 hints | Small text at the top of the screen | A box under the player | Players missed the hints at the top of the screen | eae739f |
| 2026-12-04 | Room 1 hints | Box following the player | Large orange text near the bottom, with a dash hint added | Rework after the previous change | b0dce72 |
| 2026-12-07 | Onboarding | Hints during room 1 | A gated tutorial room before the first run | "Playtesters did not know what to do from the bottom-of-screen hints" | 1a1a8f1 |
| 2026-12-07 | Tutorial | Had to be played through | Skippable with Tab / Select | Follow-up to the tutorial | 8a09741 |

## Design iterations

| Date | What changed | Before | After | Reason | Commit |
| --- | --- | --- | --- | --- | --- |
| 2026-11-30 | Strike swing duration | 0.15 s | 0.22 s | Longer swing for the new sword animation | 7541cc4 |
| 2026-11-30 | Room light radius | 110–170 px | 100–150 px | Rooms became mazes of narrow corridors | b907414 |
| 2026-11-30 | Room light radius | 100–150 px | 75–110 px | "Smaller light pockets" to suit the mazes, now that walls block light | daa1f5c |
| 2026-11-30 | Light spacing (fraction of the two radii) | 0.6 | 0.8 | Lights spread out more in mazes | b907414 |
| 2026-11-30 | Shard scatter from a light's center | 50 px | 35 px | Shards stay inside the smaller lights | daa1f5c |
| 2026-11-30 | Wick light radius (Beacon) | 90 px | 70 px | Smaller pools to match room lights | daa1f5c |
| 2026-11-30 | Beacon beam length | 760 px | 1000 px | The arena grew; beams must reach every corner | b907414 |
| 2026-11-30 | Rooms per extra lantern bearer | 2 | 1 | One more bearer every room, as mazes grow | b907414 |
| 2026-11-30 | Exit size | 40×90 px | 36×72 px | Fits a maze cell | b907414 |
| 2026-11-30 | Beacon wicks | Snuffed by standing in their light | Snuffed from the edge of their light | Snuffing starts the moment the light starts to drain | fbfc973 |
| 2026-12-04 | Beacon wicks | Snuffed by standing in their light over time | Struck out with a strike | Strikes became the one way to act on the world | b0dce72 |
| 2026-12-04 | The Hollow's health | 6 | 5 | One strike per candle, and each candle it swallows is gone, so there are no spare hits | 2af7c21 |
| 2026-12-06 | Leaderboard size | — | 10 runs | Added with the run timer | bf8e30d |
| 2026-12-13 | Leaderboard size | 10 runs | 50 runs, 12 shown, scrolling | More room to compete | 9b44d1a |

## Template for new sessions

Copy this for each playtest session.

```markdown
### Session N: YYYY-MM-DD

**Testers:** (how many, how familiar with the game)
**Build:** (commit hash)

| Observation | Value or feature | Before | After | Result next session |
| --- | --- | --- | --- | --- |
|  |  |  |  |  |
```
