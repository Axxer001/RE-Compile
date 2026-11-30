# Plan: Breakthrough Chanting [Sir, 2026-11-30] (accepted)

A written-code lock on portals. The player types a whole C++ program from scratch in a
code editor to break the lock. Code Assembly stays as the page-unlock puzzle;
Breakthrough Chanting is pure writing. The HUD is designed by Claude (Section 10).

## 1. Locks
- The Boss Node portal (chunk 5's main-line portal) is always locked.
- Other main-line portals lock by depth: out of chunk 1 0%, 2→3 15%, 3→4 25%, 4→5 35%.
  Never two locked main-line portals in a row before the Boss Node.
- Side chunks and way-back portals never lock.
- A life has about 1.6 chants on average.

## 2. Lives and seeds
- Test hook [Sir, 2026-11-30]: on every respawn the field's Training Field portal is locked, so a chant can be tested at once. Its problem uses owned pages only.
- A death re-rolls the map and every problem: the run seed changes per life.
- Owned pages and Adventure Rank survive a death.
- Within a life a portal's problem is fixed: retries show the same problem.

## 3. Topics
- Every problem lists the Grimoire pages it covers, by title.
- A topic is drawn only from pages that exist in the game and can be obtained in this
  life's map. Nothing outside the pages is ever needed (no `if`, no arithmetic, until
  pages teach them).
- At least 1 topic is always from an owned page.

| Depth | 2 topics | 3 | 4 | 5 | Chance each topic is an unowned page on the map |
|---|---|---|---|---|---|
| 2-3 | 70% | 30% | - | - | 0% |
| 4 | 40% | 40% | 20% | - | 10% |
| 5 | 20% | 40% | 30% | 10% | 20% |
| Boss Node | - | 30% | 40% | 30% | 35% |

## 4. The chant
- Press F at a locked portal to open the Breakthrough Chanting HUD: the problem, the
  pages covered and the variables to use, then an empty editor.
- The editor takes the keyboard (WASD, F and Q don't fire). On Mobile the phone keyboard
  opens.
- The player may edit the variables, but values other than the problem's count as wrong.
- The game doesn't pause, and the player isn't safe.

## 5. Checking: a built-in C++ interpreter
- It supports exactly the C++ the pages teach. It grows as pages are added.
- It checks variable names, types and values against the problem, then the exact output.
- It reruns the code with hidden variable values to defeat hardcoded output.
- Errors are written for beginners and point at the line.
- Build gate: every bank problem's reference solution, plus a set of wrong answers, runs
  through both g++ (`-std=c++17 -Wall -Werror`) and the interpreter. The build fails on
  any disagreement.
- Not a bundled compiler: Mobile can't run one, it adds 150-300 MB, antivirus flags
  runtime .exe files, and its errors are unreadable for beginners.

## 6. Failure
- A wrong answer closes the HUD and deals 20% of max HP. Retries are unlimited.
- Dying this way plays the normal death fall.

## 7. Cooldown expiry during a chant
- 10 s before the chunk's combat cooldown ends, the HUD shows a countdown.
- At 1 s:
  - the player is forced out of the HUD;
  - a pulse from the portal pushes them back far enough to trigger the combat
    entry's Low Visibility (3 m);
  - the portals unload under it, and combat starts.

## 8. Problem bank
- Written by hand: about 10 problems per depth band, each tagged with its pages and
  depth. They live in `data/puzzles/breakthrough.json`.
- Each problem has a reference solution and hidden value sets, all checked by g++
  at build time (as `tools/make_code_assembly_bank.py` does today).

## 9. Sample problem
> **Breakthrough Chant: The Second Seal**
> Covers: *STRING: Curse of Ra*, *INT: Initialized Blast*, *CHAR: Rune Amplification*,
> *COUT: Revelation*
> 1. Declare exactly: `string foe = "Forest Ghoul";` `int beams = 4.7;` `char rune = 'K';`
> 2. Print foe's length, a space, beams, a space, rune, using a separate `cout` for each.
> 3. Expected output: `12 4 K`
>
> Hidden check: `"Kostas Mortus"`, `2.9`, `'M'` must print `13 2 M`.

## 10. Open
- The pages teach no arithmetic, `if`, `endl`, `<<` chaining or bool printing. That
  makes problems thin until such pages exist. The CHAR page's code shows an `if` its
  lesson doesn't teach.
- `scripts/core/chant_engine.gd` (the old masked-token Spell Chanting) still
  describes removed spells. Decide: reuse its checking, or retire it.
- HUD look: **the bronze/parchment restyle, Sir-approved [2026-11-30]**. The earlier blue holographic "system window" design is superseded.
- `chant_engine.gd`: retired its dead tiers 8-14 and the stale header [2026-11-30]; it stays as the Spell Chant (stat chants), now one blank at a time.

## 11. Build order (each: verify.ps1 suite + retained evidence)
| # | Phase | Proof |
|---|---|---|
| 1 | Interpreter for the page subset + g++ cross-check gate | Simulation + tool run |
| 2 | Bank format, 10 problems per depth band, topic/lock rolls, per-life seed | Simulation |
| 3 | Locks, F → HUD, editor input capture, failure damage, cooldown pulse | Simulation + Playthrough |
| 4 | HUD (bronze/parchment restyle, Sir-approved; the blue system window superseded) | Render shots |

## 12. Built [2026-11-30]
| Phase | Where | Proof |
|---|---|---|
| 1 Interpreter + gate | `scripts/core/cpp_interpreter.gd`; `tools/make_breakthrough_bank.py` (g++ `-std=c++17 -Wall -Werror`) | SimForest `test_breakthrough.gd`: every solution and hidden set prints what g++ printed; 30 wrong or edge programs get g++'s verdict |
| 2 Bank, rolls, seed | `data/puzzles/breakthrough.json` (39 problems: 2-3 11, depth 4 10, depth 5 9, boss 9); `scripts/core/breakthrough.gd` | lock odds over 3000 lives, never two in a row, ~1.6 chants a life, topic rules, per-life re-roll |
| 3 Locks, F, editor, failure, pulse | `main.gd` (`chant_*`), `node_portal.gd` (`set_sealed`), `training_field.gd` | the Training Field seal on every respawn; error vs wrong; 20% HP; death fall; countdown at 10 s; pulse at 1 s, 3 m fog, combat; Playthrough chants its way to the Boss Node |
| 4 HUD | `scripts/ui/breakthrough_hud.gd`, the bronze/parchment restyle (Sir-approved [2026-11-30]); the written skeleton dimmed (muted parchment, ~40%) | Render shots in `production/qa/evidence/breakthrough/` at 1280x720 and 1920x1080; a pixel check that a skeleton line's text is dimmer than a chant line's |

Decisions taken while building (flag to Sir):
- **Interpreter errors vs wrong answers: Sir's decision [2026-11-30], kept as built.** A program the interpreter refuses (a missing `;`, an undeclared name, a
  char in double quotes) stays in the window with its line and a beginner message: no damage. A program that runs
  but isn't the chant (wrong variable, value or output, or one the hidden values catch) closes the window and
  costs 20% of max HP, with the reason as a notice.
- **Only C++ the pages teach: Sir's rule [2026-11-30], "never require C++ that no page in the game teaches".** The
  bank's reference solutions are gated (`tools/make_breakthrough_bank.py`, `untaught()`) against a whitelist taken
  from the Grimoire pages' own code (`page_library.gd`): the first program, one value per `cout` (no `<<` chaining,
  no `endl`: no page shows them), declarations and reassignment, `!` (BOOL), `==` (CHAR), `.length()` (STRING),
  comments. No arithmetic, `+` or `+=` until a page teaches them. The build fails on any other construct.
  `joined_name`, `joined_length` and `boss_names` (string `+`) were replaced by `two_names`, `two_lengths` and
  `boss_turned_chant` in the same bands. The interpreter still accepts more (chaining, `endl`, arithmetic, `+`), so a
  player who writes them isn't refused; no problem needs them.
- **Unused variables are errors**, as under g++ `-Wall -Werror`.
- **Damage closes the window**: the game's rule that applied damage closes every overlay (chants included) is kept.
- **A character switch re-seals** a seal broken before the switch. The locks re-roll from the restored map's seed;
  the open flags are not saved.
- **`scripts/core/chant_engine.gd`: kept, not reused.** It still drives the Grimoire's stat Spell Chant
  (`grimoire_panel.gd`). Its masked-token checking can't judge a whole program. Its tier table still names the old
  spells; retire or rewrite it when the stat chant is revisited.
