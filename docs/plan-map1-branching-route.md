# Plan: Map 1 branching route, compass, minimap [Sir, 2026-11-29]

> **§1-2 superseded 2026-11-29** by `docs/plan-map1-hills.md` (Stillmoon Heights): node portals and
> 100 m looping chunks replace the pathways, the camp and their streaming. §3-5 (spawns, pages,
> compass) and the route tree still hold. The minimap and full map (§5) were removed [Sir].

Replaces the fixed camp -> boss corridor (docs/spec-map1-endless-corridor.md) and
the hostile page drops. The first boss (Mortis, docs/plan-mortis-boss.md, pending)
waits behind the Boss node portal. Defaults marked [default] are Sir-accepted.

## 1. Layout (per character)
- On entering the dimension, a run seed is fixed. Each character's route tree is
  generated from `hash(run_seed, character)`: wizard and wizardess walk different trees
  that both start at the camp and end at the Boss node.
- Main line: Camp > Pathway > Combat Chunk 1 > ... > Combat Chunk 5 > Boss node portal.
- Every combat chunk has 2-3 exit pathways; exactly one continues the main line. The
  correct exit's direction is random among the exits [default]; side exits lead to Side
  Combat Chunks, 1-2 deep, ending in a dead end.
- Pathway length 40-60 m [default].
- Clearing Combat Chunk 5 opens the portal to the Boss node. Pages are optional loot
  (Grimoire), not a portal condition [default].
- After any clear (main or side), every pathway of that chunk reloads under the 3 m fade-out,
  the way back included, so cleared ground can be crossed again (backtracking) [review #1].

## 2. Chunk lifecycle and loading
- The whole tree, each chunk's spawn rolls and its cooldown timer live as data from
  the start; cooldowns tick while unloaded.
- Loaded set: current chunk + its pathways + the chunk at the far end of each pathway
  (max ~4). Stepping onto a pathway starts a background load of its destination; past
  the pathway midpoint the other branches unload. Entering a chunk unloads the one behind.
- A chunk's hostiles spawn only once the player is inside it.
- Combat entry: 0.5 s inside -> In-Combat; fog closes to `VIS.blackout` 3 m (was 5 m),
  the entry pathway and other pathways unload, only the combat chunk remains, fog opens
  to `VIS.combat` 40 m (was 30 m), spawns begin. Exit reverses through the 3 m fog.
- On clear: fog to 3 m, the chunk's pathways and their far chunks load, fog opens to the
  pathway's 20 m [review #2].
- Chunk cooldown 90 s [default]; when ready again (or In-Combat) the chunk shows a sword icon.

## 3. Hostile spawns
- Spawn slot budget per main chunk depth 1..5: 3, 6, 9, 12, 15. Side chunk budget =
  main budget at its parent's depth x (1.5 + 0.1 x depth) [review #5, #7].
- Slot cost: Blighted Sprite 1, Forest Ghoul 2, Kostas Mortus 3. A spawn never exceeds
  the remaining budget.
- Base rates Sprite 60 / Ghoul 30 / Mortus 10 %; Ghoul and Mortus gain +5 points per depth
  past 1, the Sprite takes the remainder (depth 5: 40 / 40 / 20) [review #6].
- Spawned in groups of 2-5; each kill releases the next; deeper chunks favour larger
  groups.
- Re-entering a cleared chunk re-rolls hostiles with the same odds.
- Replaces the 20-alive pool spawner for Map 1 combat chunks.

## 4. Pages
- No hostile drops. Exactly 6 pages per character tree, placed at generation by weighted
  pick without repeats: side chunks weight 3, main chunks weight 1 [review #4].

## 5. HUD
All pixelated in the HP/MP bar style; assets via pixelfx / pixelwright (confirm the
connector by listing its projects) / spritecook (needs /mcp auth).
- **Compass** (top middle): heading strip; boss marker at the Boss node's real position
  from the start (a guide); the map pins the Boss node only once seen [review #3];
  aggroed hostiles as icons whose size grows with closeness; an icon recolours at the
  start of that hostile's skill wind-up (pounce charge, Mortus charge, Mortis casts) [default].
- **Minimap** (replaces the Objectives panel): unexplored = black; reveal radius = current
  vision (40 m in combat); aggroed hostiles = red dots.
- **Full map [M]**: explored layout only, zoomable; pauses outside combat, live inside
  [default]. Plain pixel grid, not the painted map_base.png (that stays for the switch cinematic).
- **Markers** (minimap + map): a seen page is pinned at its spot; taken -> greyscale page icon.
  A seen Boss node is pinned. Sword icon on chunks In-Combat or off cooldown.
- **Character switch map**: draws both characters' explored trees over map_base.png; the
  marker travels from the departing character's node to the arriving one's.

## 5b. Saves and tests
- Save per character: explored chunks, pinned pages/boss, chunk cooldowns, current node;
  run seed shared. Unknown/old layouts fall back to the camp [review #9].
- Corridor tests and Playthrough are migrated in Phase 2; the corridor spec is marked
  superseded [review #8].

## 6. Build order (each phase: verify.ps1 suite + retained evidence)
| # | Phase | Proof |
|---|---|---|
| 1 | Route tree generator (data only, seeded per character) | Simulation: same seed -> same tree; one correct line of 5; side depth <= 2 |
| 2 | Chunk lifecycle + streaming + new VIS values | Simulation + Performance before/after |
| 3 | Spawn budget, slots, groups, re-roll | Simulation with fixed seed |
| 4 | Pages placement, remove drops | Simulation |
| 5 | Compass | Render screenshot |
| 6 | Minimap + full map [M] + markers | Render screenshots |
| 7 | Switch cinematic draws both trees | Render check (no void frame) |
| 8 | Portal to Boss node (placeholder arena until Mortis) | Playthrough |
