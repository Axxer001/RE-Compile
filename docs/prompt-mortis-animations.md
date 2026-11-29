# Prompt: missing animations for Mortis the Necromancer [Sir, 2026-11-29]

Paste the block below into the animation tool (or brief an animator with it). Source rig:
`C:\Users\Axxer\Desktop\GAME ASSETS\Mortis the Necromancer\Mortis Animated.glb`.

---

Create 6 new animation clips for the attached rigged character "Mortis the Necromancer"
(humanoid, 21 joints, about 1.7 m tall, holds a staff in the right hand). Keep the existing
rig, skeleton, proportions, mesh and the 4 existing clips (Idle_loop, Walk_loop, Cast_Plasma,
Death) untouched. Add the new clips to the same file and export as a single GLB.

Style: a slow, heavy, menacing necromancer. Low-poly retro game, 30 fps, readable
silhouettes from a first-person view at 3-20 m. Keep root motion OFF (in place), and
the staff in the right hand in every clip. Every clip starts and ends close to Idle_loop's pose
so it blends cleanly.

| # | Clip name | Length | Loop | Description |
|---|---|---|---|---|
| 1 | `Staff_Swing` | 0.9 s | no | Melee attack, reach about 3 m. 0.0-0.35 s: wind-up, the staff drawn back over the right shoulder. 0.35-0.5 s: fast diagonal swing, right to left, down across the body (the hit frame is 0.45 s). 0.5-0.9 s: follow-through and recover to idle. |
| 2 | `Summon_Charge` | 2.0 s | no | Call of the Undead. Plants the staff butt-down in front of him with both hands; head bows. Over 2 s he slowly raises his free hand palm-up while the staff trembles; the last 0.3 s he lifts the staff and slams it into the ground (the release frame is 1.85 s). He does not move his feet (he can't be knocked back during this). |
| 3 | `SoulSteal_Charge` | 3.0 s | no | Gathering power. Staff held horizontally above his head in both hands, arms spread, body leaning back slightly, a slow breathing sway. Ends holding the pose so it can chain into the release. |
| 4 | `SoulSteal_Release` | 1.0 s | yes | Firing one orb per second, 5 times in a row. A sharp forward thrust of the staff toward the target (the release frame is 0.3 s), then a quick return to the overhead pose of clip 3, ready to loop. |
| 5 | `Hit_React` | 0.4 s | no | A short flinch: shoulders recoil, head snaps back slightly, staff grip tightens; feet stay planted. Subtle, so it can play over attacks without breaking them. |
| 6 | `Shackle_Cast` | 1.5 s | no | Soul Shackle, his one-time phase change at 50% HP. He stabs the staff vertically into the ground, both hands on it, throws his head back and spreads his free arm wide as if a field bursts out from him (the burst frame is 1.1 s). Hold the last 0.3 s. |

Deliverables:
- One GLB with all 10 clips (4 existing + 6 new), names exactly as above.
- Mark the hit, release and burst frames in the clip names' notes or as animation markers
  if the tool supports them: `Staff_Swing` hit 0.45 s, `Summon_Charge` release 1.85 s,
  `SoulSteal_Release` release 0.3 s, `Shackle_Cast` burst 1.1 s.
- No changes to materials, textures or bone names.

---

## Where each clip is used (for review)
| Clip | Skill | Spec timing |
|---|---|---|
| `Staff_Swing` | Soul Staff melee | every 1.5 s, 3 m reach, applies Siphon |
| `Summon_Charge` | Call of the Undead | 2 s charge, crowd-control immune, 20 s cooldown |
| `SoulSteal_Charge` + `SoulSteal_Release` | Soul Steal | 3 s charge, then 5 orbs, 1 per second |
| `Hit_React` | taking damage | - |
| `Shackle_Cast` | Soul Shackle | once at 50% HP; a 15 m Soul Field for 15 s |
| existing `Cast_Plasma` | Soul Snatch (homing orb) | every 4 s at 10 m or more |
