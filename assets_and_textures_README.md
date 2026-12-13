# Arcadea: The Lost Grimoire — Added Environment & Scenery Assets

This README documents the low-poly, retro-inspired 3D environment and scenery assets built for **Godot 4.7.2** using `SurfaceTool`, toon/pixel-snapped `ShaderMaterial`s, `MultiMeshInstance3D` instancing, and trimesh (`ConcavePolygonShape3D`) collision where applicable, committed to the `bagnaan-ui` branch of `Axxer001/RE-Compile`.

---

## Directory Layout

* `assets/environment/` — Environment props, trees, flora, rocks, spires, and coastal/forest assets (including `assets/environment/seas_assets/`).
* `assets/scenery_textures/` — Ground, path, water, shoreline, and underwater terrain assets. *(Note: `mountain_texture.*` is held out for now until assigned.)*

---

## Scenery & Ground Assets (`assets/scenery_textures/`)

### `dirt_road_path` (`dirt_road_path.gd`, `.uid`, `.tscn`)
* **Overview:** A winding, low-poly packed-earth trail with stepped pixel-snapped retro texel shading (`pixel_density`), subtle lane ruts, feathered grass/turf shoulder blending, optional 3D shoulder grass blades via `MultiMeshInstance3D`, and `ConcavePolygonShape3D` trimesh collision.
* **Key Controls & Helpers:** Adjustable length, width, S-curve winding (`curve_amplitude`, `curve_frequency`), slope (`elevation_rise`), crown camber, and shoulder grass density, plus `get_path_center_x(wz)` and `sample_path_height(wx, wz)` for aligning nearby props.

### `grainy_sand` (`grainy_sand.gd`, `.uid`, `.tscn`)
* **Overview:** A low-poly sandy ground terrain patch using faceted triangles, pixel-snapped sand grain shading, and trimesh collision for coastal and beach areas.

### `seashore` (`seashore.gd`, `.uid`, `.tscn`)
* **Overview:** A low-poly shoreline asset modeling the transition between sandy/coastal ground and water with retro texel shading and collision support.

### `ocean_texture` (`ocean_texture.gd`, `.uid`, `.tscn`)
* **Overview:** A low-poly ocean surface asset with stylized retro shading suited to open water and coastal vistas in the game's twilight world.

### `lake_texture` (`lake_texture.gd`, `.uid`, `.tscn`)
* **Overview:** A low-poly lake surface asset designed to sit cleanly over water basins and pair with `under_lake_bed`.

### `under_lake_bed` (`under_lake_bed.gd`, `.uid`, `.tscn`)
* **Overview:** A low-poly underwater basin and lakebed asset featuring pixel-snapped silt/mud/pebble shading, trimesh collision, submerged stones, swaying multi-blade seaweed clumps (`MultiMeshInstance3D`), and swimming low-poly fish cruising between the lakebed and `water_surface_y`.
* **Key Controls & Helpers:** Configurable `basin_depth`, `bed_undulation`, `water_surface_y`, stone/seaweed/fish counts and scales, and swim speed/radius, plus `sample_bed_height(wx, wz)` and `sample_depth_at(wx, wz, water_level)`.

### `dark_forest_grass_ground` (`dark_forest_grass_ground.gd`, `.uid`, `.tscn`)
* **Overview:** A dark-forest ground surface asset tailored to moody low-poly forest terrain.

---

## Environment & Prop Assets (`assets/environment/`)

### Dark Forest & Twilight Flora / Props
* **`dark_forest_bush` (`.gd`, `.uid`, `.tscn`):** Low-poly dark-forest bush foliage for forest undergrowth and edge detailing.
* **`dark_forest_fallen_log` (`.gd`, `.uid`, `.tscn`):** Fallen timber/log prop for adding natural obstacles and forest floor detail.
* **`dark_forest_fireflies` (`.gd`, `.uid`, `.tscn`):** Ambient firefly/light accent asset for dark-forest atmosphere.
* **`glowing_spore_caps` (`.gd`, `.uid`, `.tscn`):** Glowing mushroom/spore-cap flora for dark, arcane forest pockets.
* **`arcane_night_bloom` (`.gd`, `.uid`, `.tscn`):** Stylized night-blooming plant asset fitting the arcane twilight aesthetic.

### Trees & Wooded Assets
* **`ancient_oak` (`.gd`, `.uid`, `.tscn`):** Low-poly ancient oak tree asset for established woods and landmarks.
* **`arcane_willow` (`.gd`, `.uid`, `.tscn`):** Stylized willow tree asset with an arcane/twilight silhouette.
* **`duskwood_pine` (`.gd`, `.uid`, `.tscn`):** Conifer/pine tree variant tuned for dusk/dark-forest scenery.
* **`twisted_elder` (`.gd`, `.uid`, `.tscn`):** Gnarled, twisted tree asset for eerie or ancient forest areas.
* **`coastal_palm_tree` (`assets/environment/seas_assets/coastal_palm_tree.gd`, `.uid`, `.tscn`):** Low-poly coastal palm/coconut tree asset placed under `seas_assets/` for beaches and shorelines.

### Rocks, Stones & Landmarks
* **`mossy_boulder` (`.gd`, `.uid`, `mossy_builder.tscn`):** Moss-accented low-poly boulder asset *(note: scene file is currently named `mossy_builder.tscn` alongside `mossy_boulder.gd` and `mossy_boulder.gd.uid`)*.
* **`rune_rocks` (`.gd`, `.uid`, `.tscn`):** Carved/rune-marked rock formations reinforcing the arcane setting.
* **`stones_and_pebbles` (`.gd`, `.uid`, `.tscn`):** Scatterable low-poly stones and pebbles for ground and shoreline dressing.
* **`twilight_spire` (`.gd`, `.uid`, `.tscn`):** Tall rock/stone spire landmark asset for horizon and environmental framing.

---

## Viewing in Godot 4.7.2

1. Open the project in **Godot 4.7.2** and inspect any `.tscn` scene in the 3D viewport (the `@tool` scripts rebuild meshes and instanced props automatically).
2. Enable **Update Continuously** in the 3D viewport options menu if you want to preview live shader animation such as seaweed sway and swimming fish in `under_lake_bed.tscn`.
3. Pair `lake_texture.tscn` over `under_lake_bed.tscn` (aligning vertical placement with `water_surface_y`) to preview surface water and underwater life together.