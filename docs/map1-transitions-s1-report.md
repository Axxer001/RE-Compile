# Map 1 transitions — S1 report (visibility continuity)

Date: 2026-11-25. Project: `C:/Users/Axxer/Documents/Codex/2026-11-08/how/outputs/RECompile-FPS`
Godot 4.7.2.stable.official.ed1daf0bf, Forward+, NVIDIA GeForce RTX 2050.
Stage: **S1 only** (presentation state). S2 (prefetch/readiness/coalesce) is not started.

## The transition frame budget

Agreed with Sir: **no frame > 33.3 ms and p95 ≤ 16.7 ms at 60 Hz on High, over the
transition window only.** A blackout longer than 0.5 s is allowed when preparation is
late; the swap still fires on the rules clock and only the presentation waits.

## What S1 changes

One object now owns Map 1's visibility per frame and moves it together
(`scripts/render/map1_presentation.gd`), replacing the zone ternaries and the raw
grass-reach call in `main._map1_step`:

* begin/curve follow the zone's approved look (camp 3.0/0.8, forest 0.0/0.9,
  closed field 8.0/2.2) through a frame-rate-independent rate limiter (2.5/s) that
  snaps to the target within 2 mm, so a settled view is bit-identical frame to frame
  (the still-pair render check stays exact);
* after every input the range is clamped to `0 ≤ begin ≤ end − 1 m`, so the
  fog's start can never outrun its end, whatever the phase or a long frame does;
* the camera's far plane and the grass reach come from the same resolved end
  (`far = max(40, end + 8)`, grass = the zone's budget), and the grass cull range
  follows the rate-limited reach, so the pop becomes a ~1 s growth instead of a snap.

Changed paths:

    scripts/render/map1_presentation.gd   (new: the resolved state)
    scripts/main.gd                       (fog/far/grass block, reset, diagnostics)
    scripts/world/map1_world.gd           (per-frame grass reach cost, stage profiler)
    scripts/actors/endurance_component.gd (stray leading tab removed; file was otherwise identical to HEAD)
    tests/simulation/test_map1_presentation.gd (new, 7 checks)
    tests/simulation/run_simulation.gd    (registers it)
    tests/render/map1_transitions.gd|.tscn (new evidence harness)

## The causes, with costs

Measured with the harness below on the pre-S1 code, seed 7, 3 passes (pass 0 cold,
1–2 warm), over the three transition windows (1 = entering a chunk, 2 = combat end,
3 = an exit taken).

The hitch is **synchronous construction, not graphics**: the same run with fog and
volumetric fog disabled (`--fog-off`) keeps the same maxima (527 vs 519 ms at
window 3, 291 vs 282 at window 2), while the stage profiler names the builders:

| stage | total / calls | per call |
|---|---|---|
| build_chunk (9 tiles + border + grass) | 330.0 ms / 3 | 110 ms |
| take_exit (build_chunk + nav) | 330.1 ms / 3 | 110 ms |
| end_combat (2 pathways + border) | 203.9 ms / 3 | 68 ms |
| nav_rebuild | 1184.3 ms / 16 | 74 ms |
| field_grass | 166.1 ms / 3 | 55 ms |
| build_pathway | 152.3 ms / 3 | 51 ms |
| build_border | 114.1 ms / 6 | 19 ms |
| free_chunk | 13.8 ms / 3 | 4.6 ms |

Seven nav rebuilds happen in one pass (`entered_pathway`, `camp_sealed`,
`entered_chunk`, `combat_start`, `exits_open`, `exit_taken`, the next pathway), and
1–3 of them land in the same frame as a build — so a 110 ms build frame is really
~260 ms of scripted work plus engine-side collision/mesh registration, which is what
the 519–537 ms frame shows.

The visibility faults, from the same frames CSV:

* the fog's start jumps **0.00 → 8.00 m in one frame** at 1.5 m into a field
  (frame 116, `entering`, end 25.85 m) — the closed field's near-field profile
  switched on in a single frame while the fog's end was still on the rule clock;
* at the cooldown the range inverts: `begin 8.00, end 8.00` (frame 569), i.e.
  begin > end − 1 m, for the ~0.45 s it takes the fog to close;
* the grass reach drops 40 → 25 m at combat start while visibility is still 60 m.

## Before / after: the resolved state

Same route, seed 7, all logged frames:

| measure | before | after |
|---|---|---|
| max fog-start step | **8.000 m/frame** | **0.326 m/frame** |
| max fog-curve step | 0.9 → 2.2 in one frame | 0.056/frame |
| max (begin − (end − 1 m)) | **+1.000 m (inverted range)** | **0.000 m** |
| frames with begin ≥ end | present | none |

The settled frames are unchanged: the camp still reads 3.0/0.8, a closed field
8.0/2.2, the forest 0.0/0.9, and the still-pair render check stays exact.

## Before / after: frame time (with a caveat)

The machine drifted mid-session: every untouched stage (including `free_chunk` and
`place_tiles`) ran **1.5–1.9× slower** at 00:36 than at 00:04, and the stashed
control run at 00:41 reproduces the slow numbers with my `main.gd` removed:

| 60 Hz, seed 7 | before (00:04) | S1 (00:36) | old code again (00:41, control) |
|---|---|---|---|
| window 1 max, cold | 115.3 ms | 211.6 ms | — |
| window 2 max, cold / warm | 281.6 / 308.2 ms | 401.8 / 441.6 ms | 416.7 / 402.4 ms |
| window 3 max, cold / warm | 518.7 / 537.2 ms | 839.4 / 924.3 ms | 908.5 / 670.7 ms |
| frames > 33.3 ms, cold (1/2/3) | 2 / 2 / 2 | 2 / 2 / 2 | 2 / 2 / 2 |

So the spikes are unchanged by S1 (S1 adds ~0.18 ms/frame of grass-range work during
transitions, 954 calls, 170 ms spread over ~16 s of transition frames). **The budget
is not met, before or after: window 2 and 3 still drop 2–4 frames per transition.**
That is construction work, and it is S2's job.

One experiment did regress and was reverted: giving the grass a broad stable cull
range (45 m instead of the reach) cost **+350 ms** on the exit frame, because nine
fresh tiles then upload roughly twice the instance data in the frame they are built
(839 vs 519 ms). The rate-limited reach keeps the cull cost exactly what it was.

## Evidence

    evidence/20261125-transitions-before/   frames-before.csv, summary-before.json, prof-before.json,
                                            strip-before-*.png, run.log; run-fogoff.log; run-uncapped.log
    evidence/20261125-transitions-after/    frames-s1-final.csv, summary-s1-final.json, prof-s1-final.json,
                                            strip-s1-final-*.png, run-s1-final.log, run-s1-final-u.log,
                                            sim.log, render-suite.log, run-ab2-before.log (stashed control)
    evidence/20261125-transitions-ab/       the first A/B attempt (before half produced no rows)

Commands (also in each log's first lines):

    godot --path . res://tests/render/map1_transitions.tscn -- --out=<dir> --seed=7 --passes=3 --tag=<t>
    godot --path . res://tests/render/map1_transitions.tscn -- --out=<dir> --seed=7 --passes=3 --tag=<t> --uncapped
    ... --fog-off        (the graphics-vs-construction A/B)
    powershell -NoProfile -ExecutionPolicy Bypass -File ./verify.ps1 -Suite Render -Godot "<godot>"
    godot --headless --path . -s res://tests/simulation/run_simulation.gd

## Existing suites

* **Render: PASS** (188 checks, `--suite Render`, import 50.3 s). No check was loosened.
* **Simulation: 1000 checks, 1 failure**, and it is not this change:
  `D: the book closes and goes down; the card waits for it (the held book stays tucked)`
  — held-grimoire/wand state, on no visibility path; it failed identically in the
  earlier run where the player could not move at all.
* `scripts/actors/endurance_component.gd` (Sir's pending edit) had one stray tab before
  `extends Node` and failed to parse, which made 72 unrelated sim checks fail. The file
  was otherwise byte-identical to HEAD, so removing the tab restores it exactly.

## Not available here

* GPU frame time is not exposed to GDScript in 4.7; only the frame interval is measured.
* No video: `--write-movie` forces a fixed fps and would invalidate the timings. The
  frame strips plus the CSV are the clip evidence; a `--write-movie` pass can be run
  separately for motion, excluded from the timing table.

## Rollback

    git checkout -- scripts/main.gd scripts/world/map1_world.gd
    rm scripts/render/map1_presentation.gd scripts/render/map1_presentation.gd.uid
    rm tests/render/map1_transitions.gd tests/render/map1_transitions.gd.uid tests/render/map1_transitions.tscn
    rm tests/simulation/test_map1_presentation.gd
    # and drop the one registration line in tests/simulation/run_simulation.gd

## S2, next (not started)

Readiness gate with a cancellable prepare keyed by `(seed, chunk, exit)`; prefetch the
exit chunk during the cooldown and build the combat-end border and exits in the
`ending` fade; coalesce nav rebuilds to at most one per frame; then re-run this harness
and require no frame > 33.3 ms in windows 2 and 3, with p95 ≤ 16.7 ms uncapped.
