# Map 1 town — A-04

| Item | Handoff |
|---|---|
| Scene | `res://assets/map1_town/town.tscn`. The identity-transform Node3D root is named `Town`. Place it at `TOWN_AT = Vector3(75, -7, 240)`, at unit scale and zero rotation. Terrain heights are baked relative to this anchor. |
| Town layout | Twelve one- and two-storey houses, a four-storey watchtower at local X/Z (4, 34), tiled gables, balconies, chimneys, earthen lanes, gate fences, a wagon, crates and three lantern posts. The approach meets the existing trail at local Z −24 m. |
| Geometry bounds | Local XYZ minimum (−45.79, −2.34, −24.29), maximum (44.07, 55.18, 39.56) m. World minimum (29.21, −9.34, 215.71), maximum (119.07, 48.18, 279.56) m. Footprint 89.86 × 63.85 m. Bounds include foundations and tower finial, and exclude light influence. |
| Windows | Relative to the scene root, `Windows/Panes` holds all 24 warm panes out of 95 framed windows (25.3%). Its single ShaderMaterial lives on `material_override`. Set float `glow` on that material from 0 (dark glass) to 1 (full candlelight). Shader at `res://assets/shaders/map1/town_windows.gdshader`, warm colour (1.0, 0.74, 0.42). |
| Lamps | `Lamps/Gate`, `Lamps/Market` and `Lamps/WestLane` are OmniLight3D nodes. Each has a 7 m range, full energy 0.85 and shadows off. |
| Runtime meshes | `res://assets/map1_town/batches/*.obj` contains ten newly assembled, single-surface material batches derived from glTF. All mesh nodes have shadow casting off. |
| Source | `res://assets/quaternius/village/glTF/` contains 20 selected glTF/bin pairs. Image URIs point to the 20 shared pack textures in `res://assets/quaternius/village/Textures/`. Licence at `res://assets/quaternius/village/License_Standard.txt`, provenance in `res://docs/asset-licenses.md`. |
| Budget | 143,986 source triangles in the assembled meshes. Estimate 10 town geometry draws per opaque colour pass with all batches visible, before renderer-specific passes. QA owns import, runtime counters and the night-fog screenshot. |
| Omissions | Unused modules, interiors, alternate roofs, duplicate texture variants and the archive’s FBX/OBJ copies were omitted to limit import cost. The distant exteriors use opaque, night-tinted albedo with shared materials. |

## Opus integration

Keep the current world-space town container. In `_build_town()`, replace the Kenney house loop and `_keep()` call with an instance of `res://assets/map1_town/town.tscn`. Add it as a child of the container and set its local position to `TOWN_AT`. Do not apply `TOWN_CELL`. Leave the valley terrain, approach trail, grass, hills, vista and `ValleySky` on the existing container.

Remove the old `TownGlow` creation and update its lookup and the old `_window_mat` fade together. Cache the instance’s `Windows/Panes.material_override` and three lamp references when building the town. Initialise them from the current visibility. In the existing sky/fog update, pass `town_visibility` to `set_shader_parameter("glow", town_visibility)`. Set each lamp’s energy to `0.85 * town_visibility` and its visibility to `town_visibility > 0.001`. Keep the sky’s existing `amount` fade. Update QA expectations that explicitly address the retired light.

Offline verification checked mesh indices, triangle counts, bounds, scene resource links and selected glTF dependencies. Godot import and visual sign-off are pending QA.
