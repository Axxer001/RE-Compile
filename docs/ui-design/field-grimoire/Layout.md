# Field Grimoire layout proposal

Approval previews for Sir. Built from the project’s fp-grimoire and fp-held-right captures with the supplied Field Grimoire spread as the visual reference.

| Element | View Mode | Held Mode |
|---|---|---|
| Composition | Centre the spread at roughly 73% of viewport width. Keep the left loadout fixed. TAB lands on Contents. The mock shows the right page after choosing a skill. | Keep the current right-hand pose and lower-right footprint. Preserve the wand, crosshair and unobstructed centre. |
| Reading order | Four spell slots in a 2×2 grid, then the passive seal. Right page starts with the skill name and category, followed by description, effect details and C++ example. Use the existing scroll area for full stats, special, lesson and unlock interactions. Keep navigation pinned below it. | Active seal, name, mana and readiness on the left. Slot index, highlighted selection and cast inputs on the right. On cooldown, use the seal perimeter for the existing timer. Slot 5 keeps the passive and status/effects layout. |
| Type and ink | Existing EB Garamond headings, upright body text, JetBrains Mono code. Warm parchment, charcoal ink, oxblood categories, olive ribbon headings and thin gold rules. Concentrate botanical decoration in outer corners. | Use heavier type and a single corner sprig. Highlight the selected row with a band plus slot number. Keep Ready or remaining time readable at the default pose. |
| Motion and data | Retain the current book, navigation and flip timings. Bind full content to existing page data. | Retain current equip, Q cover lock, page flips, casting and damage motions. Use live mana and cooldown values. |

**UI handoff after approval.** Recreate these as page layouts on the existing meshes and viewports. Mock text, icon art and abbreviated stats illustrate placement. The full-screen PNGs are review images. Target zero additional 3D meshes, lights or viewports. The UI worker owns runtime implementation.

**QA capture requested after implementation.** From the existing fp-held-right camera, capture Ready and a mid-cooldown frame at 1280×720 and 1920×1080. From the same position open TAB, capture Contents, select Scorch and Burn, and capture the spread. Check that no footer overlaps the lesson, long names wrap, and the held book stays clear of the crosshair.
