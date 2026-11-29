# Plan: death animations [Sir, 2026-11-29]

## 1. Hostile death: soul burn-out (every hostile: Sprite, Ghoul, Mortus, later Mortis)
| Time | Beat |
|---|---|
| 0-0.35 s | The body flashes blue-white and shrinks into a column of blue flame (blue light). |
| 0.35-1.2 s | The flame rises and thins; sparks drift up. |
| 1.2-1.6 s | It burns out to an ember and a wisp; the hostile is pooled. |
- Replaces the `death` clip in `blighted_sprite._die()`; the Ghoul and Mortus inherit it.
- Kill EXP, counts and the respawn clock are unchanged (they fire on the kill).

## 2. Player death: the fall and the light (4.2 s)
| Time | Beat |
|---|---|
| 0-0.8 s | The camera falls to the ground and rolls onto its side; input locked. |
| 0.4-1.2 s | The wand and grimoire drop and land beside the player's face. |
| 1.4-2.4 s | The grimoire falls open on its own. |
| 2.4-3.4 s | A beam of light erupts from the pages and grows to a full white screen. |
| 3.4 s | Under the white: automatic return to the camp (the existing restart; found pages kept). |
| 3.4-4.2 s | The white fades back to the camp view. |
- The "YOU DIED" panel is removed entirely (no summary) [Sir].
- On the player's death every hostile drops aggro and stops moving or attacking, so none
  clip into the fallen view [Sir].

## 3. Tests
- Simulation: hostile soul burn-out ends pooled at 1.6 s; player death returns to camp at
  3.4 s with no panel; no hostile aggroed or moving during the sequence.
- Render: screenshots of the soul flame, the grimoire on the ground, the white-out.
