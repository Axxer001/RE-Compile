# CH-01 Character switch: Wizard and Wizardess — build plan (Claude main)

Spec: `Documents/Codex/RECompile-Character-Switch-Spec.md` (Sir, 2026-11-29). Art: `assets/ui/character_switch/` (Astra A-07).

## Stage 1: wands in the held rig — DONE 2026-11-29
- `assets/wands/{wizard,wizardess}_wand.glb` ride the Ember rig's Gesture node in place of the Ember meshes, so every clip still moves them. They are mounted at 0.657 scale, rotated −90° about X; pommel and tip land where the Ember Wand's did.
- `CastTip` becomes `tip_local`, which drives `tip_rest_global()`, and through it `hand_origin()`, the beams and the retro VFX tip. The tip lights move with it.
- `Settings.character` (default `wizard`; shared settings file); `main.apply_settings` mounts the wand.
- Tests: `tests/simulation/test_character.gd`, plus Render's `fp-wand-{wizard,wizardess}.png`.

## Stage 2: per-character save slots and the snapshot — DONE 2026-11-29 (the profile part lives in `<id>_profile.cfg`; the run in `<id>.json`)
- **Slots:**
  - `user://characters/<id>.json`, of the form `{version: 1, profile: {...}, snapshot: {...}}`. Write through `.tmp`, then rename, keeping a `.bak` copy (the MetaProfile pattern).
  - The active id lives in Settings. Each slot's profile is MetaProfile's fields.
  - The run part (level, EXP, stats, found pages, loadout, code values, chant state) is serialized as well.
  - A new `CharacterSlots` (scripts/core/character_slots.gd) owns load, save and migrate.
- **Snapshot (`WorldSnapshot`, scripts/core/world_snapshot.gd), captured by `main.capture_snapshot()` and applied by `main.apply_snapshot()`:**
  - `map`: map_seed and the Map1World route state (chunk index, depth, the pathway taken, exits with positions and candidates, sealed pathways, camp loaded).
  - `rules`: the Map1Rules phase, objective counters, timers and cooldown remaining.
  - `player`: position, yaw, pitch, velocity and health.
  - `combat`: MP, cooldowns per slot, the open slot, the ESpells state (bonuses, reserve, the Barrier HP and state).
  - `effects`: the EffectSystem rows with time remaining, relative to the run clock.
  - `enemies`: per id, the type, position, yaw, HP, state, effects and `dead_at`.
  - `projectiles`: none. A switch is refused until the pool is empty (calm rule).
  - `audio`: the music position and the watched-layer clock.
  - `run`: run.time (paused while inactive: restored, not advanced).
- **Restore:** rebuild from the seed (new_map with the seed), replay the route state, then apply the rest on top. If anything throws or the version is unknown, fall back to the camp and keep the progression.

## Stage 3: rules and UI — DONE 2026-11-29
- `main.switch_block_reason()` returns "" when calm. Otherwise it gives the reason for: combat (director.in_combat or rules phase starting/combat/ending), a seal or curtain running, the view mode, chanting, casting or a beam (ESpells phases, CIN charge), shots in flight, death, or the boss.
- Settings has a new "Character" section, and the pause menu a "Switch" button; each is greyed out with the reason.
- Death resets only the active slot. No switch from the death screen.

## Stage 4: the 5 s sequence (`scripts/ui/character_switch.gd`) — DONE 2026-11-29 (the map fades out at 3.45–3.8 s, under the descent begun at 3.3 s, so the 3D view opens at ~21 m)
- **Camera:**
  - an overhead rig: from first person up to 12 m (1.4 s), then 30 m with a hold (1.0 s);
  - a cross-fade to the map (1.8–2.4 s), the map travel with the world loading behind it (2.4–2.9 s; it holds while loading);
  - down to 30 m, then 12 m (2.9–4.6 s), and a snap into first person (4.6–5.0 s).
- **Look:**
  - a desaturate/cool grade, vignette and grain on the way out, warming on the way in;
  - a chromatic shift at the cross-fades;
  - a thump and shake at each stage.
- **Map:** `map_base.png` (1920×1080), with the node chain drawn live in the corridor (x 640–1279, camp (960, 945) to boss (960, 111)), both character icons, and the "you are here" ring from `node_icons.png`.
- **No void:** above 30 m only the map shows. A Render check proves that no frame shows the void.
- Input is blocked and the sequence can't be skipped.
