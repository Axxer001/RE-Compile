# Map 1 ground mist

Opus should place a box FogVolume in the hollow, with unit scale, level axes and Size set to 18 × 4 × 12 m. Set its centre about 1.9 m above the hollow floor so its base sits 0.1 m below grade. Assign a ShaderMaterial using ground_mist.gdshader. Enable volumetric fog in the active Forward+ environment.

| Uniform | Type | Default | Range | Effect |
|---|---|---|---|---|
| density | float | 0.025 | 0–0.08 | Peak density inside the band |
| band_height | float | 1.5 m | 0–4 m | Height above the box base where thinning starts |
| fade_height | float | 3 m | 0–8 m | Height where density reaches zero. Keep above band_height and below the box top |
| edge_fade | float | 3 m | 0.1–12 m | Inward fade distance from each horizontal boundary |
| drift_speed | float | 0.2 m/s | 0–1 m/s | Ripple translation along world +X |
| tint | vec4 (source_color) | #1a1f1c, opaque | 0–1 per channel | Mist albedo uses RGB |

The ripple uses world coordinates and requires no texture sampler. Keep the box base under the visible floor across the hollow. For visual acceptance, capture the hollow from a still camera, then walk through a side of the box and check the floor band, drift and boundary fade.
