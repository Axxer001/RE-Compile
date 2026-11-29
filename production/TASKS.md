# RE:Compile task board

**Producer:** Claude, the producer session. Only the producer assigns and reassigns work. Sir approves every commit.
**Deadline:** Map 1 playable by 2026-12-01.

## Team and file ownership
| Role | Who | Owns (writes) | Reads |
|---|---|---|---|
| Producer | Claude producer session | `production/TASKS.md` only | everything |
| Gameplay & World | Claude main (`local_82f5ee9b`) | `scripts/world/`, `scripts/main.gd`, `scripts/combat/`, `scripts/actors/`, `scripts/core/`, `scripts/player/`, `project.godot`, `tests/` (except `tests/ui_*`) | all |
| UI | Claude UI session | `scripts/ui/`, `scripts/player/held_rig.gd`, `scripts/player/page_ink.gd`, `tests/ui_*` | all |
| Technical Art | Astra (Codex, gpt-6.2-astra) | `assets/shaders/`, `assets/map1_*`, `assets/models/`, `.blend` sources, `docs/asset-licenses.md` rows | all; **no `.gd` edits** |
| QA | `qa-runner` subagent (`.claude/agents/qa-runner.md`, Sonnet), spawned by each worker | `production/qa/` | all; runs suites and captures and never fixes game code |

## Rules
1. Never write a file another role owns. If you need a change there, add a request to the board under "Requests" and the producer routes it.
2. **Verification gate:** before you report a task done, spawn `qa-runner` with the suites and captures that cover your change. If anything fails, fix it and run again. Report only after a pass, with the evidence path. Astra has no subagents, so the producer runs `qa-runner` for its deliveries.
3. **One Godot at a time:** check `tasklist` before any launch, wait if one is running, and close Godot when you're done.
4. Leave work uncommitted. The producer reviews it and Sir commits.
5. When a task is done, update its row (status and evidence path) and report back to the producer.
6. **Settled decisions live in `docs/decisions.md`.** Read it before asking Sir something that may already be decided. For system-wide context (hardware, other projects, standards), use the Irminsul vault, starting at `C:\Users\Axxer\Documents\Data\Irminsul\02_Projects\RE_Compile_Current_State.md`, before searching the web.
7. **Context:** compact (`/compact`) once your context passes about 60%, and always after finishing a task.

## Backlog
| ID | Task | Owner | Status | Notes / evidence |
|---|---|---|---|---|
| M-01 | Bamboo walls: real stalks in the front band only (3.75–6 m), plus layered image cards at 7.5 m and 10.5 m | Gameplay & World | review | Uses A-01 `grove_0N_*.tres`. Simulation 1007 PASS, Render PASS. Shots `production/qa/evidence/bamboo-cards-2026-11-27/`; frame time flat (`tests/performance/bamboo_cards.tscn`) |
| A-01 | Bamboo backdrop images: 4 variants, 8×24 m tiles, hard-edged alpha + normal map, near and far sets | Technical Art | delivered | `grove_0N_near/far.tres`, used by M-01; A-01b revised all 12 PNGs. Near rings use twice the measured median pitch with ±20% stalk variation; far rings suppressed, shared normals softened. No grid in 25% and 12.5% offline comparisons: `production/qa/evidence/a01b-grove-rings/`. Opus confirmed cards clean after the 07:05 reimport. A-01c revised the real culm shader with staggered 48–60 cm dark rings and a 25 m cutoff. QA captures pending: `cards-1-camp`, `camp-east`, and a 3 m close-up. A-01d sets resolved node contrast to 28% through 8 m, 9% at 16 m and zero at 25 m. QA pending: cards-1-stalk-3m. |
| A-02 | Soft fog curtain shader to replace `seal_mist.gdshader` (depth fade, near fade, world noise, `cover` 0–1) | Technical Art | delivered | `assets/shaders/map1/fog_curtain.gdshader` includes M-03 handoff. Uniforms and coverage endpoints checked. Render pending QA. |
| A-03 | Licence ledger row for `assets/map1_vista/` | Technical Art | delivered | Dedicated 3-file row in `docs/asset-licenses.md` credits Sir's Dark Forest Retro Remodel pack. Row format checked. Content pending QA. |
| A-04 | Map 1 town rebuild with Quaternius Medieval Village MegaKit (Standard) | Technical Art | delivered to Opus / QA | `assets/map1_town/HANDOFF.md` and `town.tscn`. 12 houses + watchtower, 24/95 warm windows, 3 lamps. Offline count 143,986 triangles, 10 estimated colour-pass draws. World integration and QA import/render pending. A-04b bakes irregular lanes 2.5 cm above the valley triangles with lighter earth. QA pending: cards-1-camp-yaw180, cards-1-camp-yaw135 and cards-1-trail-town. |
| A-05 | Ground mist FogVolume shader (world-space drift, no visible bounds) | Technical Art | ready for visual QA | Shader and placement guide in assets/shaders/map1/. **Acceptance:** capture the same hollow with a still camera, then walking across the volume's edge. The mist stays low, drifts independently of the camera, and shows no rectangular edge or pop |
| M-02 | Camp edges: hide terrain slabs with fog, treeline or vista (bug 3) | Gameplay & World | review | Camp fog 260 m; town = A-04 scene (windows `glow` + 3 lamps fade with the fog; Kenney build removed). The grove wraps the camp: real stalks down both flanks, cards up the west flank, along the north, down the east and on round the town to z 300; cards sit on the lowest of 5 ground samples. SimForest PASS (evidence/20261127-071202). Shots `production/qa/evidence/camp-flanks-2026-11-27/r4/` (overhead, yaw ±90/±135/180). The dark plate before the town is A-04's `EarthenLanes` (Astra) |
| M-03 | Curtains use A-02; tween `cover`; town lights fade on Pathway #0 | Gameplay & World | review (needs QA run) | Curtains were dead code at HEAD (no caller). Now each seal gets one `SealCurtain` (fog_curtain.gdshader, own material, 13.2×10 m, cover 0→1 over 1.2 s), 1.8 m in front of its invisible wall and ≥2.5 m before the thicket. Town lights already fade (and are dark: camp vis 30 m < 30–260 ramp); the glow is now hidden when dark. Check in `test_map1.gd`; capture `cards-5-seal-*` in `tests/render/bamboo_cards.tscn`. Parse-checked only |
| M-04 | Bamboo floating above hills | Gameplay & World | review | Pathway stalks and verge tufts now stand on the floor mesh as built (`_tri_grid`/`_surface_y`). Before: 25 of 806 stalks floated up to 0.85 m on the inside of bends; after: 0. Camp and field treeline measured planted. Check "no bamboo floats" in `tests/simulation/test_map1.gd`, watched failing |
| M-05 | HUD zone text says "Camp · enter the forest" while in the field | Gameplay & World | review | It was the Training Field: the rules stay at "camp" there. `main.gd` `zone_line()` shows "Training Field · the portal leads back". Check watched failing, then Simulation 1010 PASS |
| M-06 | Void after combat (bug 2): find Sir's spot | Gameplay & World | needs Sir's screenshot | Include the seed, the direction of travel, and whether it was before or after taking an exit |
| M-07 | Performance regression and transition hitches | Gameplay & World | review | 1920x1080, Sir's settings.cfg (custom: shadows off, vol. fog on, grass/trees 20 m), 60 Hz, `tests/render/map1_transitions.tscn`. Warm, 0 frames > 33.3 ms in windows 1/2/3, seeds 7 and 11 (worst 24.0/24.3/28.9 ms seed 7; 25.2/24.6/32.2 seed 11); cold, 0 as well (before: warm 0/2/3 frames, worst 70.5 ms). Builds are budgeted jobs (6 ms/frame), the next field's surface precomputed and 6x cheaper, nav split walker/climber over 2 frames and never on a building frame, exit reveal waits for its jobs (~21 frames). Evidence `production/qa/evidence/m07-2026-11-27/` (before, a4, a4s11). Suites: SimForest/SimArena/Render/Playthrough PASS; Performance (combat stress, not a transition) 9.48 ms vs 7.7, unchanged by M-07 |
| Q-01 | Split the Simulation suite (61–68 s against the 60 s limit in `verify.ps1`) | Gameplay & World | in progress | Split done: SimArena 887 checks / 32.5 s, SimForest 126 / 32.0 s. SimArena hit 40 s on 2 of 4 runs (test_roster): raise the limit to 50 s or move a test. Report `production/qa/2026-11-27-baseline.md` |
| Q-02 | Mobile fog-drift check (the Render suite under `--rendering-method mobile`): sample only fog banks and sheets, or mark it as known until A-05 lands | Gameplay & World | needs Sir's call | Verify the Mobile renderer on its own; A-05 alone doesn't close this |
| Q-03 | Full regression and screenshot pass after each delivery | QA | ongoing | |
| U-01 | Page 5 effects readability check after the redesign | UI | review | `scripts/ui/page_ink.gd` + capture `tests/ui_page5_capture.tscn` (uncommitted). Simulation PASS 1013 (evidence/20261127-062236); 1920×1080 shots `production/qa/evidence/2026-11-27-u01-page5/` |
| S-01a | Skill **data layer**: ability_page fields + roster_no, run_state code-values API, the 20 ★ page entries in page_library.gd | UI (temporary owner of ability_page, run_state code values, page_library, grimoire.gd) | review (uncommitted): Simulation PASS 1015 (evidence/20261127-120240); Render 187/188, the 1 fail is Flight/Call rings (run_render.gd:233, not S-01a files; evidence/20261127-120413); capture PASS 25 `production/qa/evidence/2026-11-27-s01a-r2/` | Reassigned 2026-11-27 for the deadline |
| S-01b | Skill **mechanics**: volley scheduler, hit/kill/MP hooks, the 20 mechanics, code_traced on main, loadout swap | Gameplay & World | **ON HOLD (Sir, 2026-11-28): Sir is rewriting all skills.** Code in the tree (roster_skills.gd etc.), uncommitted; Simulation was green at the checkpoint | All 20 unlocked; rank display only |
| S-01c | UI follow-ups: the live MP line (`pg.mp_text`), and dropping the view_mode phase reference | UI | **done before the hold** (Simulation 1043 PASS); uncommitted | Also: loadout one-line titles, 120 px slot buttons, the n = 4 shot in tests/ui_pages_for_sir.gd |
| S-04 | Remove the player's Atk Spd stat from the game and the Player ID. The basic attack is a fixed 0.2 s (5/s). Buff and debuff Atk Spd parts are dropped. The enemies keep their own attack speeds | Claude main (stats, combat, tests) + UI (grimoire_panel) | **done, uncommitted** (2026-11-28). Gameplay: Simulation 1044 (evidence/20261128-041905), Content 220 (evidence/20261128-041722). UI: Simulation 1044 (evidence/20261128-042157), Player ID capture PASS 13 `production/qa/evidence/2026-11-28-s02-playerid/` (the 'S-02' in the evidence folder name means this task) | Sir. The Phoenix Concuss text keeps Atk Spd because it applies to enemies only. Code Assembly bank regenerated (120 programs pass g++ -Werror) |
| S-05 | Build Sir's 10 E-rank spells per `production/skills/e_rank_spells.md` (approved 2026-11-28): mechanics, LMB/RMB casting, effects (Reveal, Burn, Amplify, Curse of Ra, the extra-HP/MP layer), new page data with lesson text; remove the 20 roster skills, the Gambler set and the Phoenix (S-01b superseded); new start loadout; tests | Claude main | **review** (2026-11-28, uncommitted): all 10 in `scripts/combat/e_spells.gd`; 5 start pages + 5 Code Assembly pages (new banks, g++ -Werror); roster/Gambler/Phoenix/legacy removed; gate PASS: Simulation 832, Content 161, Render 165, Playthrough 28 (0 SCRIPT ERROR); evidence `production/qa/evidence/s05/` | Sir. Deadline Map 1 2026-12-01 |
| S-06 | UI for the E-rank spells: page text + lesson descriptions, INT/DOUBLE phase prompts (click count, MP level, timer), VARIABLE's see-through HP/MP reserve, MAIN FUNCTION extra-HP/MP layer, Burn charge meter, Barrier HP, the new effect rows; loadout with 4 spell + 1 passive slot | UI | review (uncommitted, 2026-11-28): Simulation PASS 832, 0 errors (evidence/20261128-071705); capture PASS 61 checks, HUD + 10 pages `production/qa/evidence/2026-11-28-s06/`. Files: scripts/ui/{hud,view_pages,view_mode,grimoire_panel,page_ink,status_icons}.gd, scripts/player/held_rig.gd, tests/ui_s06_capture.* | Sir |
| S-07 | E-spell cleanup: drop hud.die from run_render.gd; remove the old Gambler HUD pieces; clear the dead Phoenix/Gambler VFX/SFX data, the Ring of Fire orbit code and the old Code Assembly banks; delete the obsolete UI captures; make the held book show the active page; reshoot the INT beam mid-sustain | Claude main + UI | **done, uncommitted** (2026-11-28): Claude main gate Simulation 817, Content 161, Render 163; UI re-gate Simulation 817 (evidence/20261128-074136), Render 163 (evidence/20261128-074308); held-book capture `production/qa/evidence/2026-11-28-s07/`; dice_view.gd deleted; Quick Step step_flash kept (test_vfx) | Producer, from the S-05/S-06 review |
| S-08 | Playtest fixes (Sir, 2026-11-28): INT/DOUBLE 1 s preparation; DOUBLE RMB readies and LMB fires; beams come out of the player; 70% slow and camera lock while a beam is active; the Barrier is targeted by hostiles and blocks arrows; CIN Burn's blast visual and fireball scale with the charge; HUD 'Preparing' state and page text | Claude main + UI | **review, uncommitted** (2026-11-28): gameplay Simulation 827, Render 169, Playthrough 28 (`production/qa/evidence/s08/`); UI Simulation 827 (evidence/20261128-085041), HUD capture 68 (`production/qa/evidence/2026-11-28-s08/`); readout nudge pending. Awaiting Sir's playtest | Spec tags '[playtest, 2026-11-28]' in `production/skills/e_rank_spells.md` |
| S-09 | (1) INT/DOUBLE beams follow the player during wind-up/sustain/fade (Zoltraak-style; origin was frozen at fire time). (2) Integrate Sir's finalized Rank E effects: `Desktop\GAME ASSETS\RECompile - Finalized Rank E Skill Effects.md` (8 base scenes + 2 beam-circle scenes; shoulder origin (0.76, 0.045, -0.98) for visual and damage; PixelFX sheets not used) | Claude main | **review** (2026-11-28, uncommitted): beams follow the player; finalized Rank E effects wired (assets/vfx_rank_e/); evidence `production/qa/evidence/s09/` | Sir |
| S-10 | Sir's S-09 playtest: INT/DOUBLE beams go from the shoulder seal to the crosshair point (dead centre); INT has no blast timer (beams last until used or another spell is cast); the STRING field follows the player. HUD and page text to match | Claude main + UI | **review** (2026-11-28, uncommitted): beams from the shoulder seal to the crosshair point, INT no expiry, STRING field follows the player; Simulation 835, Render 180, Playthrough 28 PASS; evidence `production/qa/evidence/s10/` | Spec tags '[playtest S-09, 2026-11-28]' |
| H-01 | Animated wand vitals HUD (Sir, 2026-11-29): replace the top-left HP/MP bars and the Barrier meter with `scenes/ui/wand_vitals/` (approved "Animated Wand Vitals"), mirrored to the wand side, shield break latched from `barrier_broken`, silent reset on respawn | Claude (solo) | **review** (2026-11-29, uncommitted): Simulation 844, Render 254, Playthrough 28, ui_s06_capture 68 PASS; evidence `production/qa/evidence/wand_vitals/` | Not yet seen: the fatal cue under the death panel, a small window |
| A-05 | `T_Plaster_BaseColor` is a WebP inside a .png and causes flaky import crashes. Re-encode it as a real PNG | Astra | **closed, no change** (2026-11-28): the file is a valid 2048² PNG (CRCs OK, cache hashes match). The crash log (`evidence/20261128-071221/import.err.log`) shows a null allocation then signal 11, i.e. memory pressure during import, and the next 3 gate imports passed. Keep the one-Godot rule | From the S-06 gate |
| S-02 | View-mode **code values** editor (n, stones, word) on each skill page, plus the HUD **trace line** (`i = 3 → castFireball()`), plus page layout per Sir's mockup (Loadout left, Skill Details right) using the short descriptions | UI | review (uncommitted): Simulation PASS 1013 (evidence/20261127-110935), Render PASS 188 (evidence/20261127-110457), capture PASS 13 `production/qa/evidence/2026-11-27-s02-r2/`. Waits on Gameplay & World for page fields, run_state code values, code_traced, roster_no | Mockup: `Downloads\RECOMPILE SKILLS\Field Grimoire_ Repeating Fireball Loadout.png` |
| S-03 | Skill icons for the 20: import from `Downloads\RECOMPILE SKILLS`, fix file-name typos, add rank and element frames, nearest-friendly sizes; make the missing #46 icon later | Technical Art | done | 20 originals and 20 framed icons verified at 256×256. See assets/ui/skill_icons/INDEX.md. |

| A-06 | Low priority: re-save BinbunVFX_Vol2 scenes (e.g. `vfx_fire_area_01.tscn`) to refresh the invalid ext_resource UIDs that warn in every run | Technical Art | done | Corrected 106 sidecar-verified UID values in 23 scenes. UID-only diff verified. |
## Awaiting Sir's commit approval (uncommitted)
- Pathway floor uses the field's ground material, and the camp sky uses Binbun's clouds
- Bug 1: exits on the field's edge
- Chant auto-submit and shake, and the stat sparkle
- T overlay removed, and page 5 redesigned

## Added 2026-11-29
| ID | Task | Owner | Status | Notes / evidence |
|---|---|---|---|---|
| U-02 | Animated wand vitals HUD (HP/MP/shield, 13 cues), replaces the old HP/MP bars and the Barrier meter | Claude main | review (built as H-01; sliver-quad engine error fixed 11-29) | Spec: `C:\Users\Axxer\Documents\Codex\Implement Animated Wand Vitals HUD.md`; source: `Desktop\GAME ASSETS\Animated Wand Vitals\` |
| A-AUD-01 | Dark Forest ambience and combat music (plan `Codex/RECompile-Forest-Ambience-Plan.md`; the song is In_combat, no tension layer) | Claude main | review (ledger row added: Sir's own work, 11-29; all gates pass) | 7 files normalised to `assets/audio/map1/*.ogg` (bed −24 LUFS, music −28 LUFS, plain gain). DUCK 0; music default 0.55. Camp low-pass opens over 12 m; entry sting once per run; fog seal at most 1 per 4 s; seeded watched layer. Sim test `test_audio.gd`. Evidence `production/qa/evidence/a-aud-01-combat-loudness.{png,json}`: music ≤ forest 100% of 60 s of combat, worst −8.3 LU. The Content gate needs Sir's sources for the ledger rows |
| A-07 | A-07 character switch art: delivered | Astra · Technical Art | delivered | Six PNGs checked offline. Placement and atlas regions in `assets/ui/character_switch/HANDOFF.md`. Producer handles in-engine QA. |
| A-07b | Soften the map corridor edges | Astra · Technical Art | delivered | Verified offline at 1920 × 1080. Live-route clearance is 640 px, x = 640–1279 inclusive. |

## Requests
- ~~(Gameplay & World) Playthrough exit_job~~ Adopted by Gameplay & World: the incremental exit build is kept (2–3 frames, ~50 ms; rules_delta = 0 pauses the 120 s cooldown only for those frames, no spawns in cooldown). `run_playthrough.gd` now waits while `exit_job` exists (bounded 60 frames) and logs the frame count. Needs a QA Playthrough run.
- (UI, 2026-11-27) U-01: `effect_rows()` in `main.gd` gives no stack count. Please add `"stacks": int` to each row; page 5's ×N badge reads it (defaults to 1, so nothing breaks until it's added). **Done (Gameplay & World):** each row has `"stacks": int` (passed through from the effect; nothing on the player stacks today, so 1). Check in `test_r14.gd`; needs a QA Simulation run.
- (UI, 2026-11-27) S-02: please add `roster_no: int` to AbilityPage (alongside the approved code_values / element / concept / how_it_works / behavior fields), so pages read "Page 31 of 50". Page text to copy is in `production/skills/page_text.md`.

## Retro VFX — Phase 0 inventory (2026-11-29, Claude solo; plan: `Codex/RECompile-VFX-Retro-Plan.md`)
Layers: 1 charge · 2 release · 3 travel · 4 impact · 5 aftermath. Sources: `scripts/render/vfx.gd` (Binbun bursts, decals, flashes, trails), `scripts/combat/e_spells_fx.gd` (finalized Rank E scenes), `projectile_service.gd` (shot visuals, light pop), wand pose (`player_combat._pose`).
| Skill | 1 Charge | 2 Release | 3 Travel | 4 Impact | 5 Aftermath | Missing for the 5-layer rule |
|---|---|---|---|---|---|---|
| CIN Scorch (basic) | — | wand kick + tip glow | Rank E faceted fireball ridden on the shot (Binbun core hidden) | Binbun air blast (aoe-scaled) + 0.15 s light flash + scorch decal + asset spray | Burn embers loop on the enemy | charge, muzzle flash + FOV punch, shell + 2 ribbons + sparks, white flash frame, shockwave ring, shards, enemy hit-flash, hitstop, shake, smoke chunks |
| CIN Burn (special) | wand channel glow only (HUD meter) | wand kick | charged faceted fireball, 1–2x size | Binbun nuke scaled 3–6 m + light + decal + spray | Burn embers | tip charge ring, muzzle, ribbons/sparks, ring, shards, hit-flash, hitstop, shake, smoke |
| COUT | — | wand kick | cyan pulse jewel on the shot | reveal eye (asset) + light flash | — | charge, muzzle, ribbons, ring/shards, hit-flash, hitstop, glyph aftermath |
| INT | seal intro (streaks whip in), 1 s prep | beam fades in | flared column, scrolling rings, end spray | end spray only | seal outro streaks | muzzle/FOV punch, impact shards + hit-flash on each enemy, hitstop, shake, glyph fragments |
| DOUBLE | as INT (violet, wide) | as INT | sustained column | end spray | outro | as INT |
| BOOL | — | dome lattice (activation) | — (dome) | HUD shield hit/fracture only | — | world-space hit ripple, break shards, activation burst |
| CHAR | — | wand kick | gold jewel to the target | rune letter over the target | — | muzzle, impact ring, Amplify aura/aftermath |
| STRING | — | — | 6 m chain ring following the player | — (no per-enemy mark) | — | cast burst, per-enemy curse mark, aftermath glyphs |
| CONST | — | — | tether target → wand; Consume motes | — | — | latch flash, target hit-flash pulses, aftermath |
| MAIN FUNCTION | — | gold rings + spires on combat entry | — | — | — | aftermath motes (utility: layers 1, 3, 5) |
| VARIABLE | — | — | motes from the fallen hostile to the player | — | — | fill-in pulse when the reserve lands (utility) |
| Enemy hits / deaths | — | — | — | Binbun hit / arrow hit / Mortus dust + impact | — | hit-flash on the body, chunky shards, death burst (Phase 6) |

## Retro VFX — Phase 1 style frame (2026-11-29, Claude solo) — REVIEW (gate: Sir)
- CIN's Scorch and Burn now play all five layers through `scripts/render/retro_fx.gd`. The layers:
  - charge orb and ring at the tip;
  - muzzle flash, −1°/−2° FOV punch (`fps_controller.fov_punch`) and shake;
  - centred orb core (fog off), gyroscope shell, 2 ribbons and a spark stream;
  - white flash, impact flipbook, shockwave ring, gravity shards, light pop, scorch decal (kept), enemy hit-flash and 40/80 ms hitstop;
  - smoke puff, smoke chunks and embers.
- Pooled. Density halves and ribbons drop on Low effects. The old Binbun burst and its light are skipped for these shots; COUT still rides its asset.
- Sheets: `assets/vfx_retro/scorch_and_burn/` (pixelfx, MIT; lossless, no mipmaps). Licence rows added.
- Evidence:
  - `production/qa/evidence/retro-vfx-phase1-cin-fog.gif`, 140 frames: Scorch, then the charge, then Burn on a Blighted Sprite in the fog;
  - stills `retro-vfx-phase1-cin-*.png`;
  - Simulation test (each layer once; the reset ends hitstop) and a Render capture check.
- Perf (combat scenario, 20 enemies, held LMB): retro on p95 12.16 ms vs off 12.33 ms. The difference is noise; both runs sit over 7.7 ms, as in every Performance run since 11-20 (stock suite 8.56 ms either way).
- Found and fixed on the way:
  - wand vitals sub-pixel and sliver quads raised a "triangulation failed" engine error (regression test watched failing);
  - the Render Burn comparison now waits for the DOUBLE seal's new outro.
- Open:
  - Astra's shader library and mesh kit: Codex usage limit, retry pending;
  - `baseline.gd:115` SCRIPT ERROR (`terrain` on a Dictionary) in `_setup_population`, pre-existing.

## Retro VFX — Phase 2: COUT, INT, DOUBLE, CONST + click feedback (2026-11-29, Claude solo) — REVIEW (gate: Sir)
- `scripts/render/retro_code_fx.gd` (new), on RetroFx's pools and driven by ESpells' `spell_event`. Code palette #F2FFFF / #2FD9FF / #0B3A8C; CONST in red-violet.
- Sheets in `assets/vfx_retro/code/` (pixelfx, MIT, ledger row added): code_orb, code_spark, code_burst, code_endcap, drain_spark.
- COUT:
  - charge pop and muzzle ring;
  - the pulse (orb, gyroscope, ribbons);
  - the 4 m reveal burst (ring, glyph shards, rune burst);
  - a marker flash on each Revealed enemy.
- INT and DOUBLE:
  - a jagged core;
  - rings scrolling from 15% down the beam;
  - source and end caps;
  - pierce sparks;
  - hitstop and a shake per beam.
- DOUBLE also gets a held shake, a pulse on each of its 6 ticks and a large end-cap blast.
- CONST:
  - the tether and motes flowing back;
  - a heal pulse per 0.25 s tick;
  - a snap when the latch breaks.
- Clicks (INT 1-5, DOUBLE level 1-5):
  - shake 0.04 → 0.22 over 0.12 s;
  - FOV −0.5° per click, released on fire;
  - wand recoil and a brighter glow;
  - one more lit segment on the click circle;
  - a growing spark burst;
  - click pitch +0.12 per step.
- The 5th click locks in: a white flash, 60 ms hitstop, a heavy shake and a low thump. A rising rumble (shake and sound) then runs until it fires.
- Settings → Screen shake is now a 0-100% slider (default 100; old checkbox saves migrate to 100 / 0). It scales every kick, shake and rumble on the render camera only, so the aim never moves (tested).
- Tests:
  - Sim `test_retro_code.gd` (10 checks);
  - a Render capture check (counts of every layer).
- Evidence: `production/qa/evidence/retro-vfx-phase2-{cout,int,double,const}-fog.gif` + stills.
- Perf:
  - stock suite p95 8.60 ms (8.56 before Phase 2; it has failed since 11-20);
  - combat scenario with retro on 12.13 ms vs off 13.22 ms (noise).
  - No perf scenario casts INT/DOUBLE/COUT/CONST yet.
- Note: Render had two WASAPI "output device invalidated" failures (Windows audio device dropping); each rerun passed.

## Retro VFX — uniqueness pass + A-06 circles (2026-11-29, Claude solo) — REVIEW (gate: Sir)
- Each skill has its own pixelfx sheets in its own folder (3 refine rounds; all pass pixelfx `check.mjs`), with ledger rows naming each source id and seed:
  - `assets/vfx_retro/cout|int|double|const/`
- Palettes: COUT teal-white, INT cyan, DOUBLE blue-violet, CONST crimson-violet.
- Silhouettes (`retro_code_fx.gd`):
  - COUT: sonar pings in flight, a scan dome, a glyph sigil, 3 expanding ping rings, and a scan line sweeping each Revealed enemy.
  - INT: a hair-thin segmented bolt (racing dashes plus 2 staccato strands), square bracket rings, zap and square chips on pierce, a crisp cap.
  - DOUBLE: a twin twisting core, slow rolling heavy rings, a ground scorch line, chunky debris on each of its 6 ticks, a big cap and slam.
  - CONST: a wavering twin-vein tether, droplets flowing back, a lub-dub heartbeat ring, a vine-snap.
- Click feel:
  - INT: crisp short shakes 0.03→0.16, rising pitch, square chips.
  - DOUBLE: longer, heavier shakes 0.08→0.26, a thud per level, DEEPER pitch steps.
- A-06 circles (Astra hit its usage limit, so Claude built them in `beam_circle.gd`):
  - INT: 5 separate square segments, 20 ticks, and a square plate with pixel "[n]" glyphs, at 12 fps steps.
  - DOUBLE: 2 counter-rotating thick rings, 5 thick wedges, an inner ring 1.0→1.35 by level, an "x2" plate, at 8 fps steps.
  - Both seals now form on the first click. `lit` follows the clicks (then the beams left / the level); `flash` = 1 for 60 ms at lock-in. Anchors, shoulder placement and crosshair aim are unchanged.
- Evidence:
  - `production/qa/evidence/retro-vfx-uniqueness-5-skills.png`;
  - `retro-vfx-phase2-{cout,int,double,const}-fog.gif`;
  - `retro-vfx-phase1-cin-fog.gif`.
- Gates: Sim 869, Content 170 and Render 721 pass. Performance p95 is 8.63 ms (before: 8.60; failing since 11-20).
- `assets/vfx_retro/code/` (the superseded shared set) deleted on Sir's OK, 2026-11-29, with its ledger row.
- Fixes from Sir's review of the 5-skill image (2026-11-29):
  - DOUBLE: the circle is now 1.15× INT's size, off to the side, and its column is lighter so the target shows through. The weight stays in the beam: twin cores, rolling rings, debris and the scorch line.
  - A new Render check proves the crosshair stays outside both circles in every phase: INT init / prep / blast; DOUBLE init / prep / ready / strike.
  - CONST:
    - a vein of constant on-screen width (body, twisting strand, white-hot centre) that reads at 12 m;
    - droplets sized by distance, flowing back;
    - a flat lub-dub heartbeat ring round the player on each 0.25 s tick;
    - the snap: a whip back into the wand, a white flash, the vine-snap, shards and droplets, a light pop and a shake.
  - Captured at 11.5 m.
  - Gates: Sim 869 and Render 722 pass.

## CH-01 Character switch: Wizard and Wizardess (Sir, 2026-11-29) — IN PROGRESS (Claude main; plan `docs/plan-character-switch.md`)
- Stage 1, the wands: DONE.
  - `assets/wands/` holds both retro wands on the Ember rig's Gesture node (same length in the hand).
  - CastTip drives `tip_rest_global()`, and through it `hand_origin()`, the beams and the VFX.
  - `Settings.character` defaults to the Wizard.
  - Tests: `test_character.gd` (9 checks) and Render `fp-wand-*.png`.
  - Gates: Sim 878 and Render pass. Perf p95 8.75 ms (was 8.63; noise).
- Stage 2, slots and snapshot: DONE (2026-11-29).
  - The route journal plus `replay()`: Map 1 rebuilds the same pathways, seals, borders, exits and rng.
  - `scripts/core/world_snapshot.gd` captures and restores the run clock, profile, map, rules, player, MP and cooldowns, ESpells' kept state, timed effects, enemies, dropped pages and audio.
  - `scripts/core/character_slots.gd` writes `user://characters/<id>.json` (versioned, `.tmp` then `.bak`) and `<id>_profile.cfg`; the Wizard inherits `profile.cfg`.
  - In `main`: `switch_character_now()`, save on quit, load on start, a death clears only that slot, and a fallback to the camp keeps the progression.
  - Tests: `test_character_snapshot.gd`, with a round trip per region (camp, pathway, cooldown field with exits, sealed exit pathway) plus separation, switching, death, relaunch, backup and fallback.
  - Two bugs were caught and fixed:
    - found pages leaked across a switch;
    - test saves hit the real `user://characters`. Root is now "" under tests; the test-made files were removed, and `profile.cfg` and `settings.cfg` were never touched.
  - Gates: Sim 896, Playthrough and Render pass.
- Stage 3, rules and UI: DONE (2026-11-29).
  - `main.switch_block_reason()` refuses with a reason when:
    - dead;
    - in a boss or regular fight, or while a fight is entering, starting or ending;
    - while the fog seals the way (the curtain) or the field is closing;
    - in the Training Field;
    - with the Grimoire open or while chanting;
    - mid INT/DOUBLE, mid-beam, charging or draining;
    - with spells in flight, or during the cast pose.
  - `request_switch()` is the one path; the menus never set the character directly.
  - The pause menu has "Switch to the <other>", greyed out with the reason underneath. Settings has a "Character" tab (Wizard / Wizardess, Switch, the reason).
  - Death: no switch from the death screen (the dead reason).
  - Tests: `run_rules` in `test_character.gd` plus the Map 1 states in `test_character_snapshot.gd`.
  - Evidence: `production/qa/evidence/ui-pause-switch.png`, `ui-pause-switch-blocked.png` and `ui-settings-character-blocked.png`.
  - Gates: Sim 903 and Render 660 pass.
- Stage 4, the 5 s sequence: DONE (2026-11-29). `scripts/ui/character_switch.gd`:
  - A cinematic camera rises from first person to 12 m, then to 30 m with a hold.
  - It cross-fades (1.8–2.4 s) into Astra's map, drawn live: the route nodes in the x 640–1279 corridor, both character icons, and the "you are here" ring gliding between them.
  - The arriving world loads behind the fully opaque map at 2.45 s; the clock holds there if a load runs long.
  - The map zooms to the arrival and fades out (3.45–3.8 s) while the camera is already descending, so the 3D view opens at about 21 m.
  - The camera warms back and snaps into first person at 5.0 s with an FOV punch.
  - A grade shader handles desaturate/cool, vignette, grain and the chromatic shift at the cuts. A thump and a shake mark each of the 6 beats, with a whoosh swelling.
  - The departing world's sounds stop at the map. The HUD and the held book and wand hide during the flight.
  - The game is paused and input blocked; the sequence can't be skipped.
  - Tests:
    - `run_sequence` in `test_character.gd` (7 checks): one load behind the opaque map, never above 30 m, about 5 s with 6 beats, slow frames held, paused and blocked, landing state, route in the corridor;
    - the capture runner `tests/switch_capture.gd`: Pathway #0 to the camp, 152 frames, worst near-black share 1%.
  - Evidence: `production/qa/evidence/ch01-switch-sequence.gif` plus stills.
  - Gates: Sim 910 passes.
- CH-01: all 4 stages done; review by Sir.
- Astra's A-07 art is in `assets/ui/character_switch/`.
