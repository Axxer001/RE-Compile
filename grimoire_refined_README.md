# RE-Compile — Field Grimoire UI & Parchment System (`bagnaan-ui`)

Documentation for the Field Grimoire UI overhaul, procedural aged-parchment shaders, tutorial-mode distinction, and Wizard/Wizardess cover assets developed on branch `bagnaan-ui` (Godot 4.7.2).

- **Maintainer:** Thiesha Gwyneth Bagnaan (`@Ate-Gwenzie`)
- **Task Scope:** Grimoire UI/UX Layout, Procedural Parchment Styling, Tutorial Distinction & Cover Assets (`A-03` / `UI-08`)
- **Working Branch:** `bagnaan-ui` (isolated from `main`)

---

## 1. Refined Scripts & Scene Updates

### `scripts/ui/page_ink.gd` (Held First-Person Grimoire — `440 × 608`)
- **Layered Rendering Architecture:** Separates `AgedParchmentBG` (`ColorRect` running `AGED_PARCHMENT_SHADER`) from `InkLayer` (`Control`) so procedural paper wear never blurs crisp text or vector rules.
- **Proportional Grimoire Typography:** Paired `VT323` (headers, folio labels, spell titles, stats, and action prompts) with `EB Garamond` (spell index list and status effect names) scaled to fit inside the curved book margins (`36 px` auto-scaling titles, `32 px` MP/cooldown values, `22 px` index rows with ellipsis trimming).
- **Circular Color-Matched Medallion Glow:** Resolves the equipped spell or passive texture from `page.icon`, `id`, `roster_no`, or the player's `pcombat.loadout`, samples its dominant saturated color (`_dominant_glow`), and renders a soft multi-ring circular aura around active medallions. Empty slots (`Empty page` / `None equipped`) render as unlit parchment discs with zero glow.
- **Tutorial Mode Header:** Detects tutorial state (`rig.tutorial` or `"tutorial"` / `"washed ashore"` location) and renders a `TUTORIAL` label in the upper-left header (`Vector2(38, 60)`) on both the left folio and right index pages while keeping the core Grimoire palette intact.
- **Interactive Bloom Feedback:** Pulses a subtle light bloom (`_pulse_t`) when flipping between folios `I–V` or when a spell finishes its cooldown and enters the `Ready` state.

### `scripts/ui/view_pages.gd` (3D Tab Grimoire SubViewports — `860 × 1248`)
- **Procedural Woven-Linen Shader (`PAGE_EFFECT_SHADER`):** Renders a bright ivory reading center (`vec3(0.975, 0.945, 0.895)`) transitioning into warm oatmeal, toasted tan, and soft umber edges with a fine warp/weft linen weave, hairline fiber creases, and spine-gutter shading.
- **Vector Page Chrome (`PaperChrome`):** Draws double gilt borders, distressed diamond-centered rules, `FIELD GRIMOIRE` headers, page footers, and an upper-left `TUTORIAL` header (`Vector2(74, 114)`) when `tutorial` mode is active.
- **Role-Aware Accent Palette:** Uses metallic gold (`#997243`) for the Wizard grimoire and royal violet (`#5b3782`) for the Wizardess grimoire across borders, rules, and unlock blooms.
- **Verified Font Hierarchy:** Applies `VT323` for display headings and section tags, `EB Garamond` (regular, bold, italic) for lore glosses and lessons, `JetBrains Mono` for C++ code blocks and Code Assembly lines, and `Archivo` for category badges and action plates.
- **Medallion Unlock Animation:** Unlocked spells and passives display a circular color-matched aura (`Medallion`) and play a scale/glow pulse when newly solved in Code Assembly.

### Supporting Scripts & Scenes
- **`scripts/ui/view_mode.gd` & `scripts/ui/grimoire_panel.gd`:** Propagate tutorial-mode and character-role (`wizard` vs. `wizardess`) state into `view_pages.gd` and handle page-turn glow transitions.
- **`scripts/player/grimoire_binding.gd`:** Binds the held Grimoire rig (`held_rig.gd`) and character-specific Grimoire mesh/material selection to the player controller.
- **`scenes/main.tscn` & `scenes/player/player.tscn`:** Updated node references and resource bindings for the held Grimoire rig and SubViewport page rendering.

---

## 2. Added Assets

All new assets are stored under `res://assets/held_grimoire/` and tracked with their Godot `.import` metadata (`.png` binaries tracked via Git LFS):

| File Path | Type | Description |
| :--- | :--- | :--- |
| `assets/held_grimoire/cover_wizard_red.png` | Texture (`PNG`, LFS) | Crimson leather & gold-embossed cover texture for the Wizard Grimoire (`rose_compass_grimoire.glb`). |
| `assets/held_grimoire/cover_wizard_red.png.import` | Godot Import | Preserves texture compression, mipmaps, and resource UID across machines. |
| `assets/held_grimoire/cover_wizardess_purple.png` | Texture (`PNG`, LFS) | Royal purple & silver/violet-embossed cover texture for the Wizardess Grimoire (`wizardess_moonbloom_grimoire.glb`). |
| `assets/held_grimoire/cover_wizardess_purple.png.import` | Godot Import | Preserves texture compression, mipmaps, and resource UID across machines. |
| `assets/held_grimoire/mat_cover_wizard.tres` | `StandardMaterial3D` | 3D surface material mapping `cover_wizard_red.png` onto the Wizard book cover mesh. |
| `assets/held_grimoire/mat_cover_wizardess.tres` | `StandardMaterial3D` | 3D surface material mapping `cover_wizardess_purple.png` onto the Wizardess book cover mesh. |

---

## 3. How & Where to Integrate New Assets

### A. Adding New Spell or Passive Skill Icons
1. **Framed Pixel Roster Icons (`50-spell` kit):**
   - Place the PNG inside `res://assets/ui/skill_icons/` using the naming pattern `NN_skill_name_framed.png` (for example, `06_pointer_lance_framed.png`).
   - In the skill's `.tres` resource or page dictionary, set `number` / `roster_no` to `NN` (e.g., `6`) and `framed = true`. Both `page_ink.gd` (`_roster_icon`) and `view_pages.gd` (`Medallion`) will automatically load the texture with `TEXTURE_FILTER_NEAREST` and extract its dominant glow color.
2. **Buff / Debuff & Unframed Icons:**
   - Place the PNG inside `res://assets/akami/buff_debuff_vol1/`.
   - Register its `"spell_id": "filename.png"` entry in `PAGE_ICONS` at the top of `scripts/ui/page_ink.gd` (lines 25–33), and assign `icon = preload("res://assets/akami/buff_debuff_vol1/filename.png")` in `scripts/core/page_library.gd`.

### B. Integrating New 3D Grimoire Covers & Materials
1. **Textures & Materials (`res://assets/held_grimoire/`):**
   - Import the cover PNG into `res://assets/held_grimoire/` and create or duplicate a `StandardMaterial3D` (`.tres`) assigning the texture to `Albedo -> Texture`.
2. **3D Book Mesh Assignment:**
   - Open `res://assets/held_grimoire/rose_compass_grimoire.glb` (Wizard) or `res://assets/held_grimoire/wizardess_moonbloom_grimoire.glb` (Wizardess) in Godot's **Advanced Import Settings**, select the cover mesh surface, and assign `mat_cover_wizard.tres` or `mat_cover_wizardess.tres` under **External Material** (or override the surface material on the `MeshInstance3D` inside `scenes/player/player.tscn` and the 3D `view_mode.gd` book scene).
3. **Runtime Role Switching:**
   - In `scripts/player/grimoire_binding.gd`, swap the active cover `MeshInstance3D` material (or visible book node) based on `session.meta` role (`"wizard"` vs. `"wizardess"`).

### C. Adding or Replacing Fonts
1. Place `.ttf` font files inside `res://assets/fonts/`.
2. Update the `preload(...)` / `load(...)` constants in both `scripts/ui/page_ink.gd` (`SERIF`, `PIXEL`) and `scripts/ui/view_pages.gd` (`fonts()`) so the held book and 3D Tab Grimoire remain visually synchronized.

### D. Git LFS & Godot `.import` Workflow
- Always commit newly generated `.import` files alongside their source `.png` / `.glb` assets so resource UIDs remain valid for all collaborators.
- Before committing new `.png` or `.glb` assets, verify Git LFS tracking is active (`git lfs status`) and push strictly to `bagnaan-ui`.

---

## 4. Asset References & Licenses

| Asset / Resource | Location | Source / Attribution | License |
| :--- | :--- | :--- | :--- |
| **VT323** (`VT323-Regular.ttf`) | `res://assets/fonts/` | Peter Hull (Google Fonts / AST-06 Font Kit) | **SIL Open Font License 1.1 (OFL-1.1)** |
| **EB Garamond** (`EBGaramond-Variable.ttf`) | `res://assets/fonts/` | Georg Duffner & Octavio Pardo (Google Fonts / AST-06 Font Kit) | **SIL Open Font License 1.1 (OFL-1.1)** |
| **JetBrains Mono** (`JetBrainsMono-Regular.ttf`) | `res://assets/fonts/` | JetBrains s.r.o. (AST-06 Font Kit) | **SIL Open Font License 1.1 (OFL-1.1)** |
| **Archivo** (`Archivo-Variable.ttf`) | `res://assets/fonts/` | Omnibus-Type (Google Fonts / AST-06 Font Kit) | **SIL Open Font License 1.1 (OFL-1.1)** |
| **Held Grimoire Base Models & Folios** (`rose_compass_grimoire.glb`, `wizardess_moonbloom_grimoire.glb`, `worn_folio_left.png`, `worn_folio_right.png`) | `res://assets/held_grimoire/` | Project `RE-Compile` / GAME ASSETS "Held Grimoire" Pack | Internal Project Asset License (authorized for `RE-Compile`) |
| **Wizard & Wizardess Cover Textures & Materials** (`cover_wizard_red.png`, `cover_wizardess_purple.png`, `mat_cover_*.tres`) | `res://assets/held_grimoire/` | Custom textures & materials created by Thiesha Gwyneth Bagnaan (`@Ate-Gwenzie`) for `RE-Compile` | Project Repository License (`Axxer001/RE-Compile`) |
| **Framed Pixel Skill Icons** (`*_framed.png`) | `res://assets/ui/skill_icons/` | Custom 50-spell pixel-art icon roster created for `RE-Compile` | Project Repository License (`Axxer001/RE-Compile`) |
| **Buff & Debuff Icons Vol. 1** (`buff_*.png`, `debuff_*.png`) | `res://assets/akami/buff_debuff_vol1/` | Akami Buff & Debuff Icon Pack Vol. 1 (project repository asset pack) | Project Repository Asset License (authorized for `RE-Compile`) |
| **Procedural Woven-Linen Parchment Shaders** (`AGED_PARCHMENT_SHADER`, `PAGE_EFFECT_SHADER`) | `scripts/ui/page_ink.gd`, `scripts/ui/view_pages.gd` | Custom Godot CanvasItem GLSL shaders authored for `RE-Compile` | Project Repository License (`Axxer001/RE-Compile`) |