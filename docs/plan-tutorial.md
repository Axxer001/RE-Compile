# Plan: Introduction and tutorial [Sir, 2026-11-30] (accepted)

The introduction is told in picture panels with dialogue. Then, in the field before
Stillmoon Heights, the Grimoire teaches the game: unlocking pages, stat chanting,
Breakthrough Chanting, and the loadout and combat. It runs once per save, is split into
4 skippable parts, and can be replayed from a menu.

## 1. Grimoire dialogue [Sir, 2026-11-30: two styles, Space to advance]
Text only, in two presentations. Sir's two reference images set the format only. All art,
colours and wording are our own: the parchment and bronze palette, EB Garamond.

**A. Talking (visual-novel style)**: used when the Grimoire only speaks.
- The world behind is blurred (a screen-space blur plus a slight dim); gameplay is
  paused for the line.
- The Grimoire's own 3D model stands as the "portrait": centred above the box, rendered
  live, with idle floating, the pages fluttering, and a slight bob or tilt per line for
  emotion (calm, excited, warning). No flat image.
- The box sits across the bottom ~25% of the screen, parchment with bronze edges. A
  name tab ("Grimoire") sits on its top-left edge.
- The text reveals with a typewriter effect, and a ▶ marker at the bottom-right shows
  when you can continue.
- [Space] advances; Space mid-line finishes the line first. While a dialogue is open,
  Space does nothing else (no jump).

**B. Pointing (coach mark)**: used when the player must click or do something.
- A rounded callout bubble with an arrow, anchored next to the exact UI element or
  world object (the Grimoire's [Tab], a stat's Chant button, the dome, a Sprite).
- It holds a short title ("Open your Grimoire"), 1-2 lines of what to do and why, and
  the key to press.
- No blur. The target gets a soft glowing outline and everything else dims slightly,
  so the target stays clickable and visible.
- **[Sir, 2026-12-01] It freezes the player** (no movement, look, keys or casting) until
  [Space] dismisses it. Its instruction then moves to the objective panel (top left), and the
  step completes by doing the action (pick up the page, open the Grimoire...). This replaces
  "advances by doing the action, not by Space". A close × appears only on optional tips.
- While paused, the coach mark and the objective hide under the pause menu and come back on
  resume.
- The arrow re-anchors when the target moves (world targets track on screen); if the
  target is off screen, the bubble points to the screen edge toward it.

**C. Showing (style C, "show") [Sir, 2026-12-01]**: used when the Grimoire talks about something
on screen (the open book, the Player ID, the Breakthrough window, the Training Field's Sprites).
- A compact parchment box (~30% of the screen wide, sized to its line) with the same bronze
  edge, EB Garamond, "Grimoire" name tab, typewriter, voice blips and ▶ marker. A small live
  Grimoire (the closed book, bobbing) sits at its left edge. No full-screen portrait.
- No blur and no dim: what it explains stays fully visible. Input is frozen as for talk, and
  [Space] advances (mid-line, it finishes the line first).
- It docks to the corner (or the side beside its target) farthest from the step's `target`
  (view:book, view:card, chant:hud, hud:<control>, world:<object>) and never overlaps it;
  bottom-left without one.
- Big "talk" stays only for moments with nothing to look at: hello, points_intro,
  loadout_intro, the first summon line, and the recap at the stairs.

**Step goals [Sir, 2026-12-01]**: an event alone never moves a step on. Before advancing, the
game checks that the step's goal holds: the page is in the book (page_found), the book is open,
the page is unlocked in the profile, the Player ID is showing, no points are left, a stat
really rose by a chant, the Breakthrough window is open, the seal is gone, the player is in
(or out of) the Training Field, COUT and CIN are in spell slots with MAIN the passive, the 3
Sprites are out, all revealed, all dead. If not, the step stays and its objective shows again.

**Both**
- Lines are short, at a 10-12-year-old level, stored as data (`data/tutorial/*.json`,
  each line marked `talk` or `point` with its target) so they can be edited without
  touching code.
- Lines are short, at a 10-12-year-old level, stored as data (`data/tutorial/*.json`)
  so they can be edited without touching code.
- While a step waits on the player, a coach mark (B) shows the instruction ("Press [Tab] to
  open the Grimoire").
- Anything the step doesn't allow is blocked with a reason: climbing the stairs, other
  menus, or a character switch.

## 2. Story panels (art by Astra)
- Full-screen panels, each with 1-3 dialogue lines underneath.
- [F] advances; [Esc] skips the story (asked once: "Skip the story?").
- The Grimoire's lines are new and ours. The panel format is a genre convention; no art
  or text is borrowed.
- Scene list (§9). The text there is a draft for Sir to edit.

## 3. Part 1: Finding and unlocking pages
- Starting pages change: a new save owns only COUT and CIN, both sealed (the two pages
  left in the found grimoire). MAIN is found on the path; every other page is found on
  the map.
- Part 1 opens with the Grimoire speaking to the player for the first time. The story
  already told why the pages scattered, so it isn't repeated.
- MAIN lies on the path. The player picks it up, then [Tab] opens view mode (the Grimoire).
- The Grimoire explains that every page is sealed and its puzzle unlocks it.
- ~~"Magical preview": a panel that played the solution step by step.~~ **Removed [Sir, 2026-12-01]**
  from Parts 1-3: the player assembles each page's code themselves.
- **One fixed puzzle per page [Sir, 2026-12-01]:** each page's Code Assembly is always the same
  problem (its bank's first variant; the generator writes only that one, still g++-checked).
  A failed Submit deals it again at once, reshuffled, never already right and never the order
  just tried. The stat chant still cuts its blanks from each page's full set (chant-only
  sources, chant_engine.SOURCE_BANK).
- **CIN's Code Assembly teaches cin [Sir, 2026-12-01]:** each of its 8 variants declares an
  int box, reads into it with `cin >>` and shows it with cout (the run shows what was typed
  in). The C++ Intro it used to share is now the stat chant's tier-1 source only.
- The player unlocks MAIN, then COUT and CIN, which are already in the book but
  sealed. Before each one, the Grimoire explains what the command does.
- After the third unlock, a fixed XP grant takes the player exactly to level 2.

## 4. Part 2: Stat chanting
- The Grimoire says to press [A]/[D] to reach the Player ID and spend the stat points.
- Once the points are spent, it points at the Chant buttons: another way to raise
  stats without points, normally only for high-ranked mages, but the Grimoire knows
  the incantations.
- Before the first chant, it explains how a chant works (fill in the blanks), what
  it covers (the pages you own) and its limit: a stat at its cap can't be chanted
  higher.
- The player completes one chant. (The magical preview before it: removed [Sir, 2026-12-01].)

## 5. Part 3: Breakthrough Chanting
- The Grimoire summons the Training Field portal beside the player, sealed under the
  5 m dome. It explains the dome and when seals appear: some main-line portals, and
  always the Boss Node.
- [F] at the dome opens the Breakthrough HUD. The Grimoire explains the problem, the
  prefilled skeleton, the variables, Ctrl+Enter, and the risk: a wrong answer
  normally costs 20% HP. It warns about that clearly, but in the tutorial a wrong
  answer costs no HP.
- The player types their own chant on a fixed tutorial problem. (The magical preview of a full
  solution before it: removed [Sir, 2026-12-01].)
- Solved: the dome drops and the Training Field portal is open.

## 6. Part 4: Loadout and combat (the new Training Field)
- The Training Field becomes a linear combat chunk in the Stillmoon look.
- **Built [Sir, 2026-12-01: option A, a full replacement].** The old 200 x 200 m daylight practice ground is gone:
  its movement drills, rock formations, 18-dummy yard, 13-dummy AoE cluster and target range, and the tests that
  covered only them (scripts/world/training_field.gd, tests/simulation/test_training.gd, the Render suite's
  daylight shots). It used no asset files of its own, so none were deleted. The new chunk is a 24 m-wide,
  90 m-long walled path at Stillmoon's night (its ground and grass, dead trees, graves, lanterns). Walking 22 m
  up it brings the 3 Sprites (all within 1.7 m of their middle). MAIN takes the passive slot by itself in the
  lesson. The lesson's Sprites have 1.5 x the player's Pow in HP (a tapped fireball and its whole Burn: 0.35 x;
  a full Burn: 1.8 x up front). The exit portal sits behind the arrival pad.
- **Seal rule [Sir, 2026-12-01].** The Training Field portal is sealed only in the tutorial's Part 3, never
  after it and never on a pre-tutorial save (Breakthrough.lock_training, called at Part 3's first step).
  test_breakthrough's fixture moved to a main-line portal seal.
- Steps:
  1. Open the loadout and equip spells (COUT and CIN).
  2. Walk forward: 3 stationary Blighted Sprites spawn and don't attack. In-Combat
     starts, so MAIN's passive activates.
  3. The Grimoire names each loadout spell and what it does.
  4. COUT on the sprites: Revealed. The Grimoire ties the debuff to cout
     ("revealing" information).
  5. CIN: one fireball (tap) is not enough. Hold [RMB] for a charged Burn, which
     defeats all 3. The Grimoire ties it to cin (input charged in).
     Tuning: the sprites stand clustered inside the 6 m blast, and their HP is set
     so one tap can't kill them but one full Burn (with Reveal) kills all 3.
  6. The Grimoire points out MAIN's active bonus and ties it to main ("everything
     starts here").
  7. An exit portal appears and leads to the foot of the stairs.
- At the stairs the Grimoire recaps: pages are scattered, look for them, and the
  goal is the boss at the end. Then it leaves the player to it.
- After the tutorial the Training Field stays enterable for practice: its hostiles
  are invulnerable, and its exit portal is always available, even In-Combat.
- The respawn test seal on the Training Field portal goes away.

## 7. Stillmoon Heights entry change
- An open portal stands at the top of the stairs. Entering it ([F]) leads to main
  chunk 1, which replaces stepping straight into the first combat chunk.

- **Built [2026-12-01].** The portal is a NodePortal on the stairs' top landing ("F  Enter"); walking to
  the top no longer starts the fight. Like every node portal it builds itself first (Sir's assembly
  animation); [F] works once it is done.

## 8. Save, skip and replay
- **Built [2026-12-01].** "Skip this part" (pause menu, while a part runs; an in-menu confirm saying what
  it gives) pays the part's results once each through the grant ledger: Part 1 MAIN, COUT and CIN
  unlocked and level 2; Part 2 nothing; Part 3 the Training Field opened; Part 4 COUT and CIN equipped,
  MAIN the passive. "Tutorials" (pause menu) lists the 4 parts; Replay runs a finished one alone, from the
  field and when calm. Its done steps move on by themselves, nothing is paid again (no level, XP, points,
  grants; the Training Field's Sprites give no EXP), no next part follows, and a Part 3 replay stopped
  early leaves no seal. During a replay, Skip reads "Stop replaying Part N?".
- One tutorial per save, whichever character starts it. Character switching is
  locked until it's done.
- Progress is saved per part. Quitting mid-part resumes at the start of that part.
- Each of the 4 parts can be skipped. Skipping grants that part's results: the 3
  pages unlocked, level 2, and the Training Field opened.
- Replay from a menu ("Tutorials"): any part can be replayed on its own. It never
  takes away progress or gives rewards twice.
- **"Restart Tutorial" (pause menu) is a pages reset [Sir, 2026-12-01]**, replacing "never
  takes away progress" for this button. After an in-menu confirm ("Restart the tutorial? This
  resets your pages, level and spells to the tutorial start."; calm only, as for Switch):
  - pages back to the tutorial start: only COUT and CIN owned, both sealed; MAIN back on the
    path; every other found or unlocked page (INT, BOOL...) removed, to be found again on the
    map. The loadout is emptied and not given back;
  - level and XP back to a new save's (level 1, 0 XP); rank, records and chant tiers stay;
  - the rewards ledger is cleared, so this pass pays level 2 and the three pages again (each
    still once per pass);
  - the Training Field portal is gone until Part 3 summons it;
  - then the intro from panel 1, the Grimoire's hello, the walk-in and Part 1.
- **Tutorial entry [Sir, 2026-12-01]:** the intro panels, then the Grimoire's hello (world
  blurred), then a walk-in: the player walks in from ~30 m down the road, holding the Grimoire
  and wand, for 4.5 s, ending ~8 m short of the MAIN page (which lies on the path between there
  and the stairs). Only then do the controls, the HUD and "Pick up the page" appear. No Training
  Field portal exists until Part 3. During the tutorial the loadout is empty; the first spells
  are equipped in Part 4, and after the tutorial only MAIN, CIN and COUT are available.
- **Saves from before the tutorial: Sir's decision [2026-11-30].** A profile saved before the tutorial
  existed counts it as done (its player has played on without it); a new save gets the tutorial.
  (`MetaProfile.load_from`: a missing `tutorial` key loads as all four parts done.)

## 9. Story panels for Astra [Sir, 2026-11-30: a short backstory from RE-COMPILE_Story.pdf]
Six panels, narrator only; casting and the Grimoire speaking are left to the tutorial.
Full art brief: `docs/story-panels-for-astra.md`.
| # | Scene | Mood |
|---|---|---|
| 1 | The Arcane Sorcerer dies; an era of peace ends | loss |
| 2 | In that hour a new Demon King awakens; his curse spreads | dread |
| 3 | The Sorcerer's grimoire breaks; its pages scatter across the realm | wonder, loss |
| 4 | The player becomes a newly registered Rank E adventurer | hope |
| 5 | On the road, the player finds a ragged grimoire with two pages left (COUT, CIN) | discovery |
| 6 | The player arrives at the foot of the stairs to Stillmoon Heights | the journey begins |

## 10. Build order (each: verify.ps1 suite + retained evidence)
| # | Phase | Proof |
|---|---|---|
| 1 | Dialogue box + tutorial step runner + data format + input gating | Simulation |
| 2 | Story panel player (placeholder art until Astra's arrives) | Render |
| 3 | ~~Magical preview system~~ Removed [Sir, 2026-12-01] | — |
| 4 | Parts 1-3 (pages, stat chant, Breakthrough), no-damage tutorial chant | Simulation + Playthrough |
| 5 | Training Field redesign + Part 4 + invulnerable practice mode | Simulation + Render |
| 6 | Stairs-top portal, skip, save, replay menu | Simulation + Playthrough |
