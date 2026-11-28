# Map 1 bamboo grove handoff for Opus

Use the existing physical culms for the front one or two rows. The two rows behind them use stationary, vertical cards that follow the pathway. Give each card a QuadMesh measuring **8 m across × 24 m high**. Place its centre **12 m above local ground** so the bottom texture edge sits at the baseline. Face the printed side towards the path. The art fills UV 0–1 even though the source PNG is landscape. Stalks continue through the upper crop.

All files are in `res://assets/map1_bamboo/`. Assign one of the ready-made materials below. Each material references its same-name colour PNG and the listed shared tangent-space normal PNG.

| Grove | Near material (7–8 m from path centre) | Far material (10–11 m) | OpenGL normal (+Y, green up) |
|---|---|---|---|
| 01 | grove_01_near.tres | grove_01_far.tres | grove_01_normal.png |
| 02 | grove_02_near.tres | grove_02_far.tres | grove_02_normal.png |
| 03 | grove_03_near.tres | grove_03_far.tres | grove_03_normal.png |
| 04 | grove_04_near.tres | grove_04_far.tres | grove_04_normal.png |

- Use alpha scissor **0.5**. The 2048 × 1024 colour sources use only alpha 0 and 255. Mipmaps are enabled. The materials are rough and use their normal maps directly, with green inversion off.
- Join cards edge to edge. Pick a variant absent from the previous three positions, e.g. 01–03–04–02. Offset the far row along the path by 4 m and start on a different variant so transparent gaps reveal different stalks. Match adjacent endpoints in world space on bends.
- Use the darker far grade with the same environment fog as the near row. Both grades incorporate the forest fog colour #1a1f1c. Keep card shadows and collision off on the instances. The pathway owns collision.
- Import verification used a temporary Godot 4.7.2 project with the same resource paths. All twelve textures imported and a scene referencing all eight materials loaded headlessly. Placement and frame cost in the live map remain for integration.
