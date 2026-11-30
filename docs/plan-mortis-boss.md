# Plan: Mortis the Necromancer, the first boss [Sir, 2026-11-30]

> **Status [Sir, 2026-11-30]: every [default] below is ACCEPTED ("Accept all"), as built.** The rig's licence is still TBC (flagged).

The Boss node (`plan-map1-hills.md` §6) gets its boss. Skills, clips and timings come from
`docs/prompt-mortis-animations.md`; this plan holds the spec, Sir's approved defaults, and the
defaults chosen here, which are marked **[default]** and flagged for Sir.

## 1. Rig and clips
- Source: `C:\Users\Axxer\Desktop\GAME ASSETS\Mortis the Necromancer\Mortis Animated.glb`, copied to
  `assets/hostiles/mortis_the_necromancer.glb`. Licence row in `docs/asset-licenses.md` (source and
  licence: **asked, TBC**).
- The file (re-exported 2026-11-29 21:42) already carries **all 10 clips**, at the prompt's lengths:
  Idle_loop 3.2 s, Walk_loop 1.6, Cast_Plasma 1.8, Death 2.0, Staff_Swing 0.9, Summon_Charge 2.0,
  SoulSteal_Charge 3.0, SoulSteal_Release 1.0 (loops), Hit_React 0.4, Shackle_Cast 1.5. They are played;
  the stand-ins remain as data, used only if a clip is missing (a later re-export drops in).
- Clip names are data (`data/bosses/boss_mortis.json` `clips`: role -> [clip, stand-in]). Gameplay timings
  are driven by code, never by animation events.
- 21 joints, about 3.1 m tall with the staff. Faces +Z like the other hostiles (turned by PI).
  Collision capsule: 0.5 m radius, 2.6 m tall.

## 2. Numbers (all in `data/bosses/boss_mortis.json`; this table is its schema: keys `staff`, `siphon`, `snatch`, `summon`, `steal`, `shackle`, `hit_react`, `clips` hold the rows below)
| Value | Spec | Number |
|---|---|---|
| HP | 10 x Kostas Mortus HP | 10 x 3000 = 30,000 |
| Soul Staff melee | every 1.5 s, 3 m reach, hit frame 0.45 s, 1.5 x a Mortus hit | 1.5 x 80 = 120 |
| Siphon (on a melee hit) | 2% of the player's max HP per second for 4 s; Mortis heals the same | ticks every 0.5 s; refreshes on a new hit |
| Soul Snatch | at 10 m or more, every 4 s, one homing orb, 5 s life | release 0.9 s into Cast_Plasma; **[default]** 60 damage, 7 m/s, turn 2.0 rad/s |
| 3-10 m | walks to the player, swings once within 3 m | **[default]** walk 2.6 m/s; he also walks in between Snatch casts at 10 m+ |
| Call of the Undead | 2 s charge, release at 1.85 s, CC-immune while charging, 20 s cooldown | raises 3, odds 60/30/10 Sprite/Ghoul/Mortus, outside the spawn budget, 6 raised alive at most; **[default]** first cast 8 s into the fight; raised 4-6 m round him |
| Soul Steal | 3 s charge, then 5 orbs at 1 per second, each aimed at where the player is when it fires; orbs end after 6 s or 30 m | **[default]** 25 s cooldown, first 15 s into the fight, any range; 40 damage, 14 m/s, straight |
| Soul Shackle | once, at 50% HP; 1.5 s cast, burst at 1.1 s; a 15 m Soul Field for 15 s | the field is a 15 m radius disc round where he stood, fixed in place |
| Hit_React | plays over other actions, never interrupts an attack | **[default]** plays only when he is idle or walking, at most once per 1.2 s; never during a cast or a swing |
| Death | the existing soul flame | then `main.boss_defeated()` opens the way back |
| Rewards | level-up XP and one guaranteed Grimoire page | XP = exactly what the player's current level still needs; the page drops at his feet. **[default]** if the player leaves without it, it is taken on the way out |

### Soul Field's effect: **flagged, a different default**
The spec default ("the player's MP regen halves inside it") cannot apply: the game has **no passive MP
regen**. MP only comes back from CONST's consume and VARIABLE's Medical Reserve. **[default]** Inside the
field the player's Mov Spd is -30% (a stat modifier, refreshed while inside, gone 0.2 s after leaving),
shown as a "Soul Field" status. Alternative for Sir: halve the MP that CONST and Medical Reserve return
inside it.

## 3. Behaviour
- **Arrival**: entering the Boss node (not yet defeated), Mortis stands 22 m ahead of the player, facing
  them, and engages at once (Map 1's 100 m detection). The notice reads "Mortis the Necromancer".
- **Priority** each think, when no action is running: Shackle (HP <= 50%, once) > Call of the Undead
  (off cooldown, fewer than 6 raised alive) > Soul Steal (off cooldown) > Soul Staff (within 3 m, off its
  1.5 s cycle) > Soul Snatch (10 m or more, off its 4 s cooldown) > walk toward the player.
- Actions run to their end; damage never interrupts them. While charging Call of the Undead he cannot be
  pulled, knocked back or launched.
- **Defeat persists**: the Boss node's route node is marked cleared. A later visit finds no Mortis and the
  way back already open.
- **Raised undead** fall with him **[default]** (their soul flames play) when Mortis dies.
- **Player death in the Boss node**: death_fall plays unchanged; Mortis and his summons `calm()`; his orbs
  and the Soul Field end. Returning to the Boss node finds Mortis at full HP.
- **The wrap**: the arena loops; Mortis, his summons, his orbs and the Soul Field move with the wrap.

## 4. Presentation
- **Compass**: Mortis is an aggroed hostile; his icon turns the wind-up amber during the swing's wind-up
  (to 0.45 s) and every cast's charge (Snatch to its release, Call of the Undead, Soul Steal's charge,
  Shackle).
- **Boss HP bar** (`scripts/ui/boss_bar.gd`): top centre under the compass, in the vitals' plate style
  (steel frame, dark plate, red fill, the pixel lettering). It carries the band "MORTIS THE NECROMANCER"
  and shows while he is alive and fighting in the Boss node. Every glyph it needs already exists in
  `vitals_lettering`. His over-head bar stays hidden.
- **Orbs** (`scripts/combat/soul_orbs.gd`): emissive viridian spheres with a glow. Snatch orbs are larger
  and pulse; Steal orbs are smaller.
- **Soul Field**: a flat translucent viridian disc on the ground, its edge brighter, fading in and out.

## 5. Not modified
death_fall, soul_flame, the vitals band and the crystal glow are only called.

## 6. Tests and evidence
- Simulation (`tests/simulation/test_mortis.gd`, SimForest):
  - each skill's timing and range;
  - Siphon's drain and heal;
  - Shackle fires once;
  - the summon cap;
  - defeat opens the portal, and the rewards.
- Playthrough: reaches the Boss node and kills Mortis (test damage boost, as the run already uses).
- Render: Mortis idle, each skill's telegraph, the HP bar, the Soul Field.
  Evidence goes in `production/qa/evidence/mortis/`.
- Performance: the boss fight, before (the empty arena) and after (Mortis fighting with summons and orbs).

## 7. Build notes [2026-11-30]
- **Hidden parts**: the GLB's 50 `Fragment*` meshes (its own Death clip's shatter) are hidden, because his
  death is the soul flame. The 25 `SpiritEmber*` and the `PlasmaOrb` keep their look but cast no shadow.
  77 mesh nodes and 162 surfaces were all drawn and shadowed before.
- **Performance** (`tests/performance/boss_fight.tscn`, measurements only; 1920x1080 Forward+, the machine
  still throttling; avg / p95 ms over two rounds):

  | Case | avg | p95 |
  |---|---|---|
  | empty Boss node (before) | 5.2-5.8 | 6.2-9.8 |
  | Mortis standing | 6.1 | 7.2-7.7 |
  | Mortis casting, player untouched | 6.6 | 10.1 |
  | Mortis casting, player hit about 3 times a second (god mode) | 9.1-9.4 | 12.0-13.4 |
  | worst case: Mortis, 6 raised, Soul Field, orbs | 9.3-13.9 | 12.7-17.6 |

  The ~3 ms between "untouched" and "hit" is the player's existing on-hit screen reactions, not Mortis.
