# Plan: the Grimoire spell system [draft for Ar, 2026-12-10]

**Status:** plan only. Nothing is built until Ar approves it.
**Settled with Ar (2026-12-10):** first-person only, Bodycam-style grounded movement (third-person dropped). The Grimoire is an old leather tome you flip through live, mid-fight. No table of contents: loadout on the left page, the selected spell's write-up on the right; clicking a slot opens a wheel to equip. Nine slots (keys 1 to 9), all active spells, no passives. Spells drop during a run. Effects are flat Doom-style sprites in the 3D world. Spells change both terrain and enemies, and they interact. Four starting elements: Fire, Water, Wind, Earth. C++ themes come later, so every spell keeps an empty slot for them.

**Reference used:** Small Magic (web game) for the *mechanics* only: a book-as-menu with a loadout wheel, and a world that reacts to every cast. Arcadea's book art, page layout details and writing voice below are its own; no Small Magic art, text or joke style is reused.

---

## 1. The Grimoire as an object

### 1.1 What it is
A heavy, water-stained leather tome that the player carries in their left hand for the whole run (the existing held-grimoire rig, `scripts/player/held_rig.gd`). It is **lost** in the fiction: it has outlived many readers, and each one wrote in it. That gives Arcadea its own book voice (see 1.4) and ties the book to the roguelite loop.

### 1.2 Art direction (Arcadea's own)
- **PSX-era object, not a painted overlay.** The open book is a low-poly 3D model held in front of the camera, with page textures at 256 x 256 per page, nearest-neighbour filtering, light ordered dithering and vertex wobble matching the rest of the game. The camera tilts down to it; the world stays visible above the top edge.
- **Materials:** cracked oxblood leather, brass corner caps gone green, a stitched spine with a frayed red ribbon (the ribbon marks the selected slot). Pages are grey-yellow vellum, darker toward the gutter, with water rings.
- **Ink tells you the element.** Each element writes in its own ink: Fire in rust-orange iron-gall, Water in blue-black that bleeds at the edges, Wind in faint silver-grey pencil, Earth in brown sepia with grit in the strokes. Untouched or plain text is soot black.
- **Illustrations are the spell's own sprite**, drawn larger on the right page as a woodcut-style print (two-tone, hatched), so what you see in the book is the same silhouette you see in the world.
- **Light:** the pages catch the scene's light. When a fire spell goes off, the book glows orange too. Reading by your own fireball is a feature.
- **Sound:** a leather creak on open, a paper riffle on each page turn, a scratch of nib on equip, a wax "thock" when a slot is sealed.

### 1.3 Opening it mid-fight
The book is always in hand; "opening" means raising it to read.
- **Raise / lower:** `Tab` (rebindable). 0.3 s raise, 0.2 s lower. The world does **not** pause or slow down.
- **While raised:** you walk at walk speed only (no sprint), you can look around with the mouse held on the right mouse button, and the cursor works the pages. Number keys 1 to 9 still cast instantly, which lowers the book first (0.15 s). Taking a hit jostles the book (camera shake, pages flutter) but does not close it.
- **Why no pause:** Ar asked for "live mid-fight". The cost of reading is that you are slower and half-blind for a moment, which fits the Bodycam feel. If playtests show it is too punishing, the fallback is a 50% world slow while raised, behind a setting.

### 1.4 Writing voice (Arcadea's own)
Small Magic's margins are playful jokes. Arcadea's are a **ledger of past readers**, dry and practical, like a field notebook passed between soldiers:
- **The printed text** on each spell page is short, plain and in the second person: what it does, how to hold it, what it meets. Two to four lines.
- **Margin notes from earlier readers** are terse field advice, crossed-out corrections, tallies and warnings, each in a different hand. Example tone: *"Not uphill. It rolls back."* / *"Works on the big ones if they're wet first."* / *"7 runs. Still don't trust the ice."*
- **Your own runs write in the book.** When you die, a one-line note in your hand is added to the page of the spell you cast last, with the run number ("Run 14: the wall held for two seconds"). Notes persist between runs, capped at a few per page, oldest fading. This is the one thing that carries over between runs, and it is cosmetic.
- **No pop-culture jokes, no named pets or recurring gag characters.** Humour, where there is any, is dry and comes from use.

---

## 2. Page layout

```
 ┌──────────────── LEFT: THE BINDING ────────────────┬──────────────── RIGHT: THE SPELL ────────────────┐
 │  Bound                              run 03 · ink 41│  CINDER SHOT                         [fire sigil]│
 │                                                   │  ─────────────                                   │
 │      (1)        (2)        (3)                    │  A coal the size of a fist, thrown hard.         │
 │                                                   │  It sticks, and whatever it sticks to burns.     │
 │      (4)        (5)        (6)                    │                                                  │
 │                                                   │  — Tap to throw.                                 │
 │      (7)        (8)        (9)                    │  — Hold to throw three, fanned.                  │
 │                                                   │                                                  │
 │  Loose pages: ▯ ▯ ▯ ▯ ▯ (5 of 8)                  │  Meets Water: steam. Meets Wind: spreads.        │
 │                                                   │  Meets Earth: slag.                              │
 │  margin notes ...                                 │     [woodcut of the sprite]      margin notes... │
 │                                                   │  12 MP · 2 s                     [ C++ strip ]   │
 └───────────────────────────────────────────────────┴──────────────────────────────────────────────────┘
```

### 2.1 Left page: the Binding (loadout)
- **Nine wax seals in a 3 x 3 grid**, laid out like a number pad so slot position matches key number (1 top-left, 9 bottom-right). Each seal is stamped with the bound spell's sigil in its element's colour; an empty slot is a bare circle drawn in pencil.
- **The red ribbon** lies across the selected seal; its spell shows on the right page.
- **Hover** a seal: the right page shows that spell. **Click** a seal: the equip wheel opens on top of it (2.3).
- **Loose pages:** a strip under the grid shows spells you have picked up this run but not bound, as torn page corners tucked into the book. Capacity 8 (tuning knob). Hovering one shows it on the right page.
- **Header:** run number and ink count (or whatever the run currency becomes) in the top corner, handwritten.
- **Cooldowns while raised:** a seal on cooldown is shown with its wax still soft and glossy; it hardens as the cooldown finishes. No numbers on the left page.

### 2.2 Right page: the Spell
Top to bottom: name (hand-lettered capitals in the element's ink), element sigil, two to four lines of printed text, the controls as dash lines, one "Meets" line per other element (only the interactions you have *seen happen* are filled in; the rest show as "Meets Earth: ?" until you trigger it, so the book fills in as you experiment), a woodcut of the spell's sprite, MP cost and cooldown, margin notes, and a reserved **C++ strip** at the bottom right (empty for now; see section 7).

### 2.3 The equip wheel
Clicking a seal opens a round paper disc pinned over the book (a "volvelle", the rotating paper wheels old manuscripts used for calendars). Arcadea's twist on the wheel:
- **The centre** shows the slot number being filled and the spell currently there.
- **The ring** holds the spells you can bind there: your loose pages, plus spells bound to other slots (shown greyed with their slot number, picking one swaps the two). Up to 10 wedges per ring; a second ring appears if you carry more.
- **Pick** by moving the mouse toward a wedge and clicking, or pressing that wedge's number. The disc turns to it with a paper scrape, the seal stamps, the wheel lifts away. Right-click or `Tab` cancels.
- **Unbind:** a "blank" wedge at the bottom returns the spell to loose pages.
- **Swap from the right page too:** when the right page shows a loose page, its corner reads "bind to…"; clicking it opens the same wheel showing the nine slots. This is the reverse of the main flow (the way Small Magic does it) and costs nothing to support.

**My reading of Ar's brief:** "the loadout on the left, clicking opens a wheel to equip" is read as *click a slot, choose a spell*. If Ar meant Small Magic's direction (click a spell, choose its key), the "bind to…" path in the last bullet already covers it and either one can be made the main path.

---

## 3. Casting and the look of spells

### 3.1 Casting
- **Keys 1 to 9 cast** the spell in that slot directly. No "selected spell then left-click" step; the keyboard is the spellbook's index.
- **Cast types** (each spell uses one): *tap* (instant), *hold-to-charge* (release to fire, stronger with charge), *channel* (keeps going while held, costs MP per second), *place* (shows a ground marker while held, cast on release).
- **The free hand does the casting.** The right hand gestures (existing wand/hand rig); the book stays in the left hand and its open page flips to the cast spell for a moment, so a glance down always shows what you just threw.
- **Movement while casting** follows the movement plan in progress (cast breaks sprint, heavy spells root you).

### 3.2 Doom-style sprite effects
- **Every effect is a camera-facing billboard sprite** (`Sprite3D` / particle quads with billboard), drawn at low resolution (32 to 128 px per frame), 8 to 12 frames per second, hard pixel edges, no soft particles. Big spells are several big sprites, not thousands of small ones.
- **Palette per element**, 6 to 8 colours each, so the screen reads by colour at a glance even in a crowd.
- **Rule of three per cast:** each cast has (1) a *charge* sprite at the hand or on the ground (a rune circle drawn as a flat decal that fills while charging), (2) the *effect* itself, and (3) a *mark* left on the world (2.4).

### 3.3 The world reacts (the lesson from Small Magic)
Every cast changes more than its target, scaled to the spell's size:
- **Light:** a short coloured light flash at the effect (Fire warm, Water cold blue, Wind pale, Earth dusty amber); big spells tint the sky and fog for a second or two.
- **Sound:** each spell has a cast stinger and an impact sound; each *interaction* has its own sound too (steam hiss, ice crack), so you hear a combo land before you see it.
- **Camera:** small shake for impacts near you; heavy Earth spells thump the camera's vertical.
- **Marks:** scorch decals, puddles, frost sheets, cracks, rubble, flattened grass. Marks are what other spells interact with (section 5), so they last long enough to be used: 8 to 20 seconds, then fade.

### 3.4 Performance budget (Ar's PC: RTX 2050 4 GB, Ryzen 5 6600H)
Live effect sprites at most 200; dynamic lights at most 8 at once (oldest fade early); surface cells at most 2,000 live; decals pooled. Measured with the Performance suite before each phase closes.

---

## 4. The four elements

Each element has a **role**, a **status** it puts on creatures, a **surface** it leaves on terrain, and a **verb** it does to other elements.

| | Fire | Water | Wind | Earth |
|---|---|---|---|---|
| **Role** | damage over time, area denial | control, setup | movement, displacement | defence, terrain shaping |
| **Status on creatures** | **Burning**: damage every second (the existing Burn) | **Soaked**: 20% slower, can't Burn, takes more from Wind's freeze and Earth's mud | **Buffeted**: pushed; if pushed into a wall, Staggered (0.5 s stun) | **Pinned**: rooted in place; heavy hits Stagger |
| **Surface on terrain** | **Flames** on grass/wood (spreads), **Scorch** on stone (harmless mark) | **Puddle** (spreads downhill a little) | none of its own; **moves** surfaces and clouds | **Rubble** (cover, blocks walking), **Raised stone** (walls, pillars, ramps) |
| **Verb on other elements** | heats | wets / cools | carries | holds / shapes |
| **Ink / palette** | rust, orange, yellow-white | blue-black, teal, white foam | silver-grey, pale green | sepia, ochre, slate |
| **Sound family** | roar, crackle | slosh, hiss | whoosh, whistle | thud, grind |

Notes:
- **Wind has no surface of its own on purpose.** It is the element that moves the others: it spreads fire, blows steam and dust, pushes puddles into frost. This keeps it from being a weaker damage element.
- **Earth is the only element that makes solid, walkable geometry.** That matters for the terrain plans (Stillmoon Heights).
- **Statuses follow the existing effect rules** (`scripts/core/effect_system.gd`): different effects coexist, re-applying refreshes, each has its own timer. New entries: Soaked, Buffeted, Pinned, Frozen, Muddied, Blinded (from clouds), Molten.

---

## 5. Interactions

### 5.1 The model
Three layers hold element state, all data-driven from one table (`data/spells/interactions.json`):
1. **Creatures** carry statuses.
2. **Surfaces** live on a sparse 1 m grid over the terrain (only cells with something on them exist).
3. **Clouds** are volumes in the air (steam, mist, dust, smoke) that drift with wind.

A reaction fires when an element arrives at something that already holds another element, on any layer. Rules:
- **One reaction per meeting.** The arriving element and what was there are looked up as a pair; the result replaces both.
- **Fixed order** when several meet in one frame: Earth, then Water, then Fire, then Wind (shape first, then wet, then heat, then carry). This makes results predictable.
- **Chains are capped:** at most 3 reaction steps from one cast and at most 64 cell reactions per frame, so a forest fire can't freeze the game. Fire spreading on grass is a slow tick (one cell every 0.4 s), not a chain.
- **The player is affected by surfaces** (mud slows you, ice slides you, steam blinds you) but takes **no damage from their own spells** at first. Whether self-damage comes in later is an open question for Ar.

### 5.2 The six pairs

| Pair | On a creature | On terrain | In the air | The combo it enables |
|---|---|---|---|---|
| **Fire + Water** | Soaked target hit by Fire: no Burn, but a **Scald** burst (extra hit, once). Burning target hit by Water: Burn ends. | Fire on a Puddle: the puddle **boils into steam** and is gone. Water on Flames: flames out, leaves Scorch. | **Steam cloud**: blinds enemies inside (they lose track of you), small heat damage per second, rises and drifts. | Douse a pack, then fire into the puddle: a steam wall you can slip past. |
| **Fire + Wind** | Buffeted while Burning: the Burn **jumps** to the nearest enemy within 3 m. | Wind across Flames: fire **spreads along the wind's path**, fast, for its length. | Wind through fire makes a short **Fire whirl** that wanders for 3 s. | Lay a line of fire, then push it into a crowd. |
| **Fire + Earth** | Pinned target hit by Fire: **Molten** (Burn that also slows). | Fire on Raised stone: the stone glows as **Slag** for 5 s: touching it burns, and it cools to dark glass (slippery, stays). Fire on Rubble: hot rubble. | none | An Earth wall heated into a burning barricade; a thrown boulder through flames becomes a **molten shot** with splash. |
| **Water + Wind** | Soaked target hit by Wind: **Frozen** for 2 s (can't move or act; the next heavy hit shatters it for bonus damage). | Wind across a Puddle: it **freezes into an Ice sheet**: walkable, slippery, bridges water and gaps up to the puddle's size, melts in 15 s or instantly with Fire. | Water spray carried by wind becomes **Mist**: lowers enemy sight range, hides you. | Ar's dream combo: pour water across a gap, gust it, walk over the **ice bridge**. Also: soak, freeze, shatter. |
| **Water + Earth** | Water on a Pinned target, or Earth on a Soaked one: **Muddied** (50% slower, can't jump) for 4 s. | Water on Rubble or bare ground: **Mud** field (slows everyone, enemies sink and can't dodge). Water on Raised stone: the stone **softens** and collapses into Mud in 2 s. | none | Bog a doorway, then fight in a lane only you can move through. Collapse your own wall into mud behind you to stop a chase. |
| **Wind + Earth** | Earth launch (a pillar under an enemy) plus Wind: **Juggle**, the enemy stays airborne 1.5 s longer. | Wind across Rubble: picks it up as a **Dust cloud**. | **Dust storm**: blinds, small damage per second, drifts with wind; it also strips Mist and Steam. | Throw them up, keep them up. Or kick dust into a sniper's line of sight. |

### 5.3 Same-element meetings
- **Fire + Fire:** Burn stacks its strength (strongest kept, plus 25%), flames grow a cell.
- **Water + Water:** puddles merge and grow (that's how you make a bigger ice bridge).
- **Wind + Wind:** gusts add: a second push in the same direction launches.
- **Earth + Earth:** stone joins: two walls touching make one longer wall; a pillar on a wall raises it.

### 5.4 Three-way combos (later, not phase 1)
Left for after the four pairs feel right. Candidates: Mud + Fire = **Fired brick** (Mud hardens into a solid, walkable platform); Ice + Earth = shatter shrapnel; Steam + Wind + Water = rain. The table format already supports them as "result + element" pairs.

---

## 6. Starting spell roster (12 spells, 3 per element)

Names are placeholders in Arcadea's voice; Ar may rename them for C++ later. Each element has one **thrown**, one **placed** and one **shaped** spell, so every pair of elements can meet in at least two ways.

| Element | Spell | Type | What it does | Leaves |
|---|---|---|---|---|
| Fire | **Cinder Shot** | tap / hold for 3 | sticky coal, Burns | small Flames where it lands |
| Fire | **Kindle Line** | place | draws a 10 m line of fire along the ground | Flames line, 8 s |
| Fire | **Pyre** | hold-to-charge, roots you | rune circle fills, then a pillar of fire at range | big Scorch, Flames ring |
| Water | **Tide Lash** | tap | a wave that shoves and Soaks a cone | Puddle strip |
| Water | **Wellspring** | place | a spring bursts at a point and floods a pool, 6 m wide | big Puddle, 20 s |
| Water | **Rain Bell** | place | a cloud that rains on an area for 6 s: Soaks, puts out fires | Puddles under it |
| Wind | **Gale Palm** | tap | short cone gust, strong push | none (carries surfaces) |
| Wind | **Updraft** | place / self | a rising column: lifts enemies, or you if you stand in it (the one vertical-movement spell) | none |
| Wind | **Shear** | tap | a thin crescent that passes through enemies and **carries the element of whatever it passes through** (fire, water, dust) | none |
| Earth | **Stonefist** | hold-to-charge | thrown boulder, Staggers, breaks into Rubble | Rubble |
| Earth | **Rampart** | place | raises a 6 m stone wall (cover, blocks paths) | Raised stone, 20 s |
| Earth | **Fault Line** | tap | a crack runs along the ground; spikes Pin and launch what they hit | Rubble line |

How the dream combos fall out of the roster: **ice bridge** = Wellspring + Gale Palm; **firewall into a crowd** = Kindle Line + Gale Palm; **molten wall** = Rampart + Pyre; **bog** = Rain Bell + Fault Line; **juggle** = Fault Line + Updraft; **fire crescent** = Shear through Kindle Line.

All numbers (damage, MP, cooldown, sizes, durations) go in `data/spells/spells.json`, not in code (coding standard: data-driven values), and get their first pass in a balance sheet before build.

---

## 7. Room for C++ (Ar fills this in later)

Every spell record has a `cpp` block that is empty for now:

```json
"cinder_shot": {
  "element": "fire", "cast": "tap", "...": "...",
  "cpp": { "concept": null, "page_title": null, "snippet": null, "puzzle_bank": null }
}
```

- The right page's **C++ strip** shows `cpp.snippet` when it is set, written in the element's ink, as if a reader had scribbled code in the margin.
- The existing systems stay usable: the Code Assembly puzzle bank (`data/puzzles/code_assembly.json`), the Spell Chant blanks (`scripts/core/chant_engine.gd`) and the page lessons (`scripts/core/page_library.gd`) can attach to a spell by id through `cpp.puzzle_bank`.
- A **suggestion only**, for when Ar gets there: elements map loosely onto programming ideas (Water = data flowing through variables, Earth = structure and `const`, Wind = loops and control flow, Fire = output and side effects), and interactions are a natural fit for operators and functions (one element passed into another). Nothing in this plan depends on that mapping.
- The 10 current E-rank C++ spells (`scripts/combat/e_spells.gd`: main, cout, cin, variable, int, double, bool, char, string, const) are **not deleted** by this plan. Whether they get elements and join the drop pool is a question for Ar.

---

## 8. Spells in a run

- **Start of a run:** one random spell from each of two different elements, bound to slots 1 and 2. (So the first room already shows an interaction.)
- **Drops:** loose pages from elites, chests and shrines; a normal enemy drops one rarely. A page flutters out as a sprite with its element's glow and is picked up by walking over it.
- **Duplicates** of a spell you already carry **re-ink** it instead: +1 rank (up to 3), each rank a small numeric step plus one visible change (bigger sprite, longer mark).
- **Rarity** shows as the page's state: torn scrap (common), full page (uncommon), gilded page (rare). Rare pages roll a small twist (for example "Cinder Shot leaves Flames twice as big").
- **Nothing carries between runs** except the margin notes (1.4). Unlocks between runs are out of scope here, per Ar's answer.

---

## 9. Changes to the current code (when building starts)

| Area | File | Change |
|---|---|---|
| Loadout | `scripts/combat/player_combat.gd` | slots `spell_1`..`spell_9`; remove `passive` |
| Book UI | `scripts/ui/grimoire_panel.gd` | replace the "I Spells / II Passive" rows with the 3 x 3 Binding, loose-page strip, equip wheel, right-page layout; keys 1 to 9 |
| Held book | `scripts/player/held_rig.gd`, `plan-held-grimoire.md` | raise/lower states, page textures rendered from the UI via a SubViewport |
| Statuses | `scripts/core/effect_system.gd` | add Soaked, Buffeted, Pinned, Frozen, Muddied, Blinded, Molten |
| New | `scripts/spells/element_grid.gd` | the sparse 1 m surface grid and clouds, with the chain caps |
| New | `scripts/spells/reactions.gd` + `data/spells/interactions.json` | pair lookup and resolution order |
| New | `scripts/spells/spell_runner.gd` + `data/spells/spells.json` | the 12 spells, data-driven |
| FX | `scripts/render/vfx.gd` | billboard sprite pool, element palettes, decal pool, light-flash pool |
| Audio | `scripts/audio/sfx.gd` | cast, impact and reaction stingers |
| Tests | `tests/simulation/` | one test per pair reaction, resolution order, chain caps, slot equip/swap/unbind, run drops |

---

## 10. Build order (each phase ends with a run-and-observe screenshot)

1. **Interaction sandbox (greybox).** Element grid, statuses and the six pair reactions with placeholder coloured quads, in the training field. Goal: prove the combos are fun before any art. Simulation tests for every pair.
2. **Nine-slot loadout and casting.** Slots 1 to 9, the 12 spells with placeholder sprites, no book UI yet (keys only).
3. **The Grimoire UI.** Binding page, equip wheel, right page, raise/lower while moving, "Meets" lines that fill in as you discover them.
4. **Sprite and world-reaction pass.** Real sprite sheets per element, rune-circle charge decals, light flashes, sky tint for big spells, stingers.
5. **Run drops.** Loose pages, rarity, re-inking, starting pair.
6. **Margin notes.** Death notes written into the book, persisted.
7. **C++ hook.** Fill `cpp` blocks once Ar decides the mapping.

---

## 11. Open questions for Ar

1. **Self-damage:** should your own fire and steam hurt you? Plan default: no damage, but surfaces still affect your movement.
2. **The current 10 C++ E-rank spells:** keep them as a separate set, give them elements and add them to the drop pool, or retire them?
3. **Reading speed:** world at full speed while the book is raised (plan default), or slowed?
4. **Ice bridge reach:** should ice bridges be a real traversal tool in level design (gaps built for them), or only a bonus shortcut?
5. **Spell names:** keep the plain placeholder names for now, or name them after C++ terms from the start?
