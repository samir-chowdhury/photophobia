# Photophobia: Postmortem

> **Draft outline.** The prompts under each heading are for you to answer in your own words; replace them as you write. The project facts at the end are taken from the repository, to help you get dates and numbers right.

## 1. Summary

*In a few sentences: what Photophobia is, what you set out to make, and how close the final game is to that.*

## 2. What went right

*Pick 3–5 things. For each: what it was, why it worked, and the evidence (a playtest reaction, a number, a moment). Ideas to consider:*

- *The inverted light mechanic as the core of every system.*
- *Bosses that each add a new rule.*
- *Retry from a seed: deaths cost time, not the run.*
- *Generating all art and sound in code.*
- *Automated tests (122) catching regressions.*

## 3. What went wrong

*Pick 3–5 problems. For each: what happened, what it cost you, and what you did about it. Ideas to consider:*

- *Onboarding: playtesters didn't know what to do from the hints, leading to two hint reworks and then a tutorial room.*
- *Visual feedback that was too strong at first (the edge glow).*
- *Mechanics that changed late (the Beacon's wicks went from standing in light to striking).*
- *Scope: how the game grew from 5 rooms and one boss to 12 rooms and three acts.*

## 4. What I learned

*About game design (light as a resource, readable danger, teaching mechanics), about the tools (Odin, raylib), and about your process (scoping, testing, playtesting).*

## 5. Working with AI assistance

*Most commits were made with Claude Code (see ATTRIBUTION.md). What did you decide and design yourself? What did you delegate? Where did it help or get in the way? What would you do differently?*

## 6. If I did it again

*What you would keep, cut, or start earlier. What the next version of the game would add.*

---

## Appendix: project facts

| | |
| --- | --- |
| First commit | 2026-11-15 |
| Prototype (movement, light zones, health) | 2026-11-23 |
| Commits | 57, plus 6 merged pull requests |
| Tests | 122 |

**Timeline**

| Date | Milestone |
| --- | --- |
| 2026-11-23 | Player movement, light zones, health that drains in light |
| 2026-11-26 | Random rooms, shards and exit; lantern bearers; dash; upgrades; the Beacon; generated sound; title, pause, feedback effects; first tests |
| 2026-11-27 | Onboarding hints; shades, the strike and lifesteal |
| 2026-11-30 | Music; character art; rooms become growing mazes; lights blocked by walls; the finisher; settings; moths; unlocks; Beacon intro and defeat |
| 2026-12-01 | Controller support; retry room; three acts with the Lamplighter and the Hollow |
| 2026-12-02 | Debug boss picker; composure renamed to health |
| 2026-12-04 | End-screen menus; Beacon wicks struck out; boss polish; red drain glow; sword of dark light |
| 2026-12-06 | Run timer and leaderboard |
| 2026-12-07 | Tutorial room, then skippable |
| 2026-12-13 | Scrolling 50-run leaderboard; repository restructured; tuning moved to `data/tuning.cfg` |
