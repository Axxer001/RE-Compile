# A-07 · Character switch art

| Texture path | Pixels | Artwork |
|---|---:|---|
| `res://assets/ui/character_switch/map_base.png` | 1920 × 1080 | Dark Forest map |
| `res://assets/ui/character_switch/icon_wizard.png` | 64 × 64 | Pointed hat and sapphire band |
| `res://assets/ui/character_switch/icon_wizardess.png` | 64 × 64 | Amethyst hood and trailing mantle |
| `res://assets/ui/character_switch/node_icons.png` | 224 × 32 | Seven adjacent 32 × 32 cells |
| `res://assets/ui/character_switch/cover_wizard.png` | 512 × 512 | Sapphire compass rose in a gilt cage |
| `res://assets/ui/character_switch/cover_wizardess.png` | 512 × 512 | Amethyst petals framed by ivory vines |

## Route placement

Map coordinates use the top-left pixel as the origin. Y increases towards town. Apply the same map-to-screen transform to the painting and marker centres throughout the zoom.

| Landmark | Source pixels |
|---|---|
| Camp | (960, 945), fire between the tents |
| Corridor start | (960, 894), clearing above camp |
| Corridor end / boss | (960, 111), Heartwood trunk |
| Corridor bounds | x = 640 through 1279 inclusive (640 px clear for the live route) |

## Node atlas

Read a single horizontal row from left to right. Each region begins at (x, 0) and measures 32 × 32 px. Centre the location ring on the active marker.

| Camp | Pathway | Field | Cleared field | Last Fire | Boss | You are here |
|---:|---:|---:|---:|---:|---:|---:|
| 0 | 32 | 64 | 96 | 128 | 160 | 192 |

## Import and display

Import all six PNGs as Texture2D with Lossless compression and Generate Mipmaps disabled. Use Nearest filtering on the drawing CanvasItem. For a 3D cover material select Nearest on the material sampler. Each cover is an upright square front panel with the spine on the left.

## Licence

Original art by Astra for RE:Compile. The covers echo the rose-compass ornament of the held grimoire. All pixels were drawn for this pack.
