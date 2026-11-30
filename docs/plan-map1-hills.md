# Plan: Map 1 becomes "Stillmoon Heights" [Sir, 2026-11-29]

Replaces the Dark Forest corridor and its pathway chunks (docs/plan-map1-branching-route.md
§1-2) to cut rendering cost and the clipping at chunk joins. The route tree, spawn budgets,
pages, compass, death sequence and Boss node carry over. Defaults marked [default] were
accepted by Sir by not overriding them.

## 1. Removed
- Pathway chunks and their streaming (two-way loading, seals, curtains).
- Bamboo (all corridor and chunk scatter).
- The camp (its roles move to the field, §2).

## 2. The field (start)
- A well-lit open field ringed by fog; a fog wall at ~40 m makes the stairs the only way on [default].
- It takes the camp's jobs: run start, Training Field portal, character switch, death return
  (you wake at the foot of the stairs) [default].
- Up ahead, a weathered wooden sign "Stillmoon Heights" with a warning [default text]:
  "Beyond these steps the hills turn on themselves. Many climb; few find the way back."

## 3. The stairs
- One long stone flight upward, ~60 m [default].
- While climbing, the fog behind closes in fast until the field is gone and unloaded.
  Turning back past that point meets only fog [default].
- At the top: In-Combat starts. Fog to 3 m, the stairs unload, the player is in the first
  looping combat chunk.

## 4. Combat chunks
- 100 m x 100 m, always looping (wrapped) in and out of combat; the player is never moved
  to the centre after a clear.
- Visibility 60 m in and out of combat; the fog starts at ~40 m and is opaque by 60 m so the
  wrap's repeats are never seen clearly [default]. Entry, clear and portal arrival still dip
  to 3 m, then open [default].
- Scatter: rolling grass hills, dead trees, rocks, grave markers; low-poly and cheap [default].
- Spawn budgets, slot costs, rates and waves: unchanged (plan-map1-branching-route §3).
- Chunk cooldown 90 s, unchanged.

## 5. Node portals (replace pathways)
- Summoned only after a clear, or on arriving at a chunk whose combat is on cooldown. After a
  clear: fog to 3 m, then 2-3 portals appear scattered 15-40 m away in different directions.
- One portal continues the main line (depth 5's leads to the Boss node); the others lead to
  side chunks; one is always the way back, marked differently [default]. The compass marks
  the correct one.
- Entering a portal: on the other side In-Combat starts at once if that chunk is off
  cooldown (no portals until it is cleared); if it is on cooldown, its portals appear.
- Route tree unchanged: 5 main chunks deep, side chunks 1-2 deep, 6 pages per tree weighted
  to side chunks [default].
- Look (reference image from Sir, used only as a reference, not as a texture): a tall stone
  Gothic arch on a short flight of steps, climbing red roses on both pillars, a cyan nebula
  fog filling the arch with three interlocking rings of light turning slowly, sparkles, and
  low mist rolling over the steps. Built original, low-poly: arch mesh + rose cards +
  additive ring quads + particles. The way-back portal uses a dimmer, pale variant [default].

## 6. Boss node
- Reached by depth 5's correct portal (violet). [Sir, 2026-11-29, overriding "non-looping"]: one
  combat chunk looping without end, no pathways or bamboo, Mortis alive or dead. When Mortis falls
  (main.boss_defeated(), the boss's hook) a way-back portal opens; it returns to chunk 5 with its
  portals out. Mortis later.

## 7. Saves and checkpoint
- Commit the current route work first as a checkpoint, on Sir's word [default].
- Old saves with corridor or camp positions fall back to the field start [default].

## 8. Build order (each: verify.ps1 suite + retained evidence)
| # | Phase | Proof |
|---|---|---|
| 1 | Field, sign, stairs; camp roles moved; stairs fog chase and unload | Render shots + Simulation |
| 2 | 100 m looping combat chunk, 60 m fog, new scatter; bamboo and pathways removed | Render + Performance before/after |
| 3 | Node portals: summon rules, cooldown arrival, way back, compass marker | Simulation |
| 4 | Portal art (arch, roses, rings, mist) | Render shots |
| 5 | Tests and Playthrough migrated; old saves fall back | Playthrough |
