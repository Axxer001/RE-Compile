# E-rank spells: final sheet (draft for Sir's approval, 2026-11-28)

Sir's 10 spells **replace every existing spell**: the 20 built roster skills, the Gambler set and the Phoenix. The on-hold S-01b work is dropped.

- **Rules from Sir.** All spells are cast with LMB/RMB on the active page. Keys 1–5 only select pages. A spell's buttons work only while its page is active.
- **Damage units.** Damage is given as a percentage of Magic Pow (base 1000).
- **Enemy HP, for reference:** Blighted Sprite 500, Forest Ghoul 250, Kostas Mortus 3000 (takes 50% less from the front).
- **Loadout:** 4 spell slots + 1 passive slot, so MAIN FUNCTION and VARIABLE compete for the passive slot.
- **Spell Mastery:** keeps its current job of reducing cooldowns.
- **In combat** means you've dealt or taken damage in the last 5 s.

## MAIN FUNCTION: Entry Point [Passive | Buff]
When you enter combat:
- **+20% Magic Pow.**
- **+30% Max HP as extra health.** It's an overlay that takes damage first, so your normal HP is untouched until it's gone. Example: 100 HP gets +30 extra. You take 40 damage, which uses all 30 extra and 10 normal HP. When the buff ends, you're left with 90 HP.
- **+50% Max MP as extra MP.** It works the same way as the extra health: spells spend it first.

All three are removed when you leave combat.

## COUT: Revelation [Spell | Debuff]
- **Cast:** LMB.
- **Cost:** 70 MP, 10 s cooldown.
- **The pulse:** a sphere that flies 25 m/s with a 40 m range and explodes on contact.
- **Blast:** a 4 m radius that deals no damage.
- **Reveal, 5 s:** the enemy deals 30% less damage, moves 30% slower and takes 30% more damage. Recasting refreshes it rather than stacking.

## CIN: Scorch and Burn [Spell | Attack]

**Scorch (LMB)**
- **Rate:** a fireball every 0.5 s, and holding LMB keeps firing.
- **Cost:** no MP.
- **Hit:** 20% Pow, 1.5 m blast.
- **Burn:** 3% Pow per second for 5 s.

**Burn (RMB)**
- **Cost:** a flat 50 MP, taken on release; 10 s cooldown.
- **Charging:** hold RMB for up to 5 s. Release to fire, or it fires on its own when full. You move at 50% speed while charging.
- **Scaling:** values rise evenly from a tap to full charge.
  - Tap: 60% Pow, 3 m blast, Burn 5% Pow per second for 5 s.
  - Full charge: 180% Pow, 6 m blast, Burn 15% Pow per second for 5 s.
- **Overlapping Burns:** the stronger one wins and the timer refreshes.

## VARIABLE: Medical Reserve [Passive | Heal]
- **On each kill:** 5% of max HP and max MP is stored.
- **The bars:** the stored amount shows as see-through HP and MP and fills in after 5 s.
- **Further kills** stack another 5% each and restart the 5 s timer, up to 50% (10 kills).
- **Cooldown:** none (Q8: the 10 s cooldown was dropped because it conflicts with the 10-kill stack).

## INT: Initialized Blast [Spell | Attack]
- **Cost:** 60 MP, taken on cast; 10 s cooldown.

**Phase 1, Initialize (3 s)**
- **Lock:** you can't switch pages.
- **Choosing the beam count:** each LMB click adds a beam, up to 5. The fifth click moves straight to Phase 2.
- **When the 3 s ends:** Phase 2 starts with the beams clicked so far. With 0 clicks, the full cooldown starts and the MP is not refunded.

**Preparation (1 s) [playtest, 2026-11-28]:** after the fifth click or when the 3 s ends, the beams take 1 s to get ready before the first one can fire.

**Phase 2, Blast**
- **Firing:** LMB fires a beam. The beam comes out of the player along the aim line.
- **While a beam is active** (wind-up, sustain and fade): you move 70% slower and the camera is locked.
- **Damage:** 150% Pow in total, split evenly between the beams. 1 beam deals 150%; 5 beams deal 30% each.
- **Each beam:**
  - a 0.5 s wind-up, then 1 s sustained and 0.5 s fading;
  - 30 m long and 1 m wide;
  - pierces and hits each enemy once.
- **Between beams:** they can't overlap. The next beam is ready 0.5 s after the previous one fades.
- **Switching pages:** the remaining beams stay. They fire only while INT is the active page.
- **When the beams end [playtest S-09, 2026-11-28]:** no timer. The beams stay until they're all used or you cast a different spell; then the cooldown starts. (The 8 s limit is removed.)
- **Aim [playtest S-09]:** the magic circle sits beside the right shoulder so it doesn't block the view, but each beam goes from the circle to the crosshair point, the same way fireballs do, so it lands dead centre. The same applies to DOUBLE.

## DOUBLE: Initialized Strike [Spell | Attack]
- **Cooldown:** 15 s.

**Phase 1, Initialize (3 s)**
- **The first LMB click** chooses level 1 and takes 50 MP. Each further click raises the level and takes 10 MP more.

| Level | Damage multiplier | Total MP |
|---|---|---|
| 1 | 1.00× | 50 |
| 2 | 1.25× | 60 |
| 3 | 1.50× | 70 |
| 4 | 1.75× | 80 |
| 5 | 2.00× | 90 |

- **Readying the Strike [playtest, 2026-11-28]:** reaching level 5, pressing RMB (to stop early at the current level) or the 3 s running out starts a 1 s preparation. After it, LMB fires the Strike.
- **Not enough MP for level 1:** Phase 1 runs out and the full cooldown starts.

**Phase 2, Strike**
- **Timing:** a 1.5 s wind-up, then 3 s sustained and 1.5 s fading. The cooldown starts after the fade.
- **Damage:** 250% Pow × the multiplier per enemy, dealt across the 3 s. That's 250% at level 1 and 500% at level 5.
- **Size:** 40 m long and 2.5 m wide; pierces. It comes out of the player along the aim line.
- **Lock [playtest, 2026-11-28]:** while the beam is active, the camera is locked and you move 70% slower (this replaces "can't move").

## BOOL: Barrier [Spell | Defense]
- **Cast:** LMB toggles it on and off.
- **Cost:** 5 MP per second, no cooldown.
- **Health:** 200% of your max HP.
- **Size and movement:** a 3 m radius that follows you.
- **What it blocks:** enemy bodies and enemy projectiles. Your spells pass out through it.
- **Targeted [playtest, 2026-11-28]:** the Barrier is a visible target. While it's up, hostiles attack the Barrier instead of you: melee enemies strike it, and arrows hit it and stop.
- **Turns off** when it breaks or when your MP is below 5.
- **Recasting** brings it back with the HP it had left. While it's down, it regains 10% of its HP per second.

## CHAR: Rune Amplification [Spell | Buff]
- **Cast:** press or hold LMB to lock onto a target, range 40 m.
- **Cost:** 30 MP, 15 s cooldown.
- **The beam:** 0.5 s later, a homing beam flies to the target. It deals no damage. If the target dies first, Amplify still applies.
- **Amplify (5 s, on you):** the buff depends on the first letter of the target's name and rises evenly from A to Z.

| Letter | Magic Pow | Max MP | Mov Spd | Spell Mastery |
|---|---|---|---|---|
| A | +30% | +20% | +15% | +15% |
| B (Blighted Sprite) | +35% | +22% | +17% | +16% |
| F (Forest Ghoul) | +54% | +32% | +24% | +22% |
| K (Kostas Mortus) | +78% | +44% | +33% | +29% |
| Z | +150% | +80% | +60% | +50% |

## STRING: Curse of Ra [Spell | Debuff]
- **Cast:** LMB.
- **Cost:** 60 MP, 20 s cooldown.
- **The field [playtest S-09, 2026-11-28]:** a 6 m radius centred on you that moves with you for 6 s. (It no longer stays where it was cast.)
- **Who it catches:** any enemy that touches it, flyers included. Each enemy is cursed once per cast.
- **Curse of Ra, 5 s:** the enemy deals less damage, moves slower and has longer skill cooldowns.
  - The amount is 2% × the number of characters in its name, spaces included, capped at 40%.
  - It applies equally to damage dealt (−), movement speed (−) and skill cooldowns (+).

| Enemy | Characters | Amount |
|---|---|---|
| Blighted Sprite | 15 | 30% |
| Forest Ghoul | 12 | 24% |
| Kostas Mortus | 13 | 26% |

## CONST: Life Drain [Spell | Attack]
Life Drain ignores every buff and debuff, including MAIN FUNCTION, Amplify and Reveal.

**Drain (hold LMB)**
- **Target:** latches onto one enemy in front of you, range 12 m. The latch breaks if you lose line of sight.
- **Damage:** 4% of the enemy's max HP per second.
- **Healing:** you're healed for half the damage dealt.

**Consume (hold RMB)**
- **Effect:** restores 2% of your max HP and max MP per second.
- **Drawback:** you're slowed by 80% while channelling.

## Lesson descriptions (in-game)
Each one uses the concept text from `skills_reference.md` ("What the C++ code does"), with its example changed to fit the spell.

| Spell | Lesson description |
|---|---|
| MAIN FUNCTION | `main()` is the one function every C++ program must have. The computer starts running the program there, and when `main` ends with `return 0`, the program ends and reports that it succeeded. |
| COUT | `cout` ("character output") sends text or values to the screen, e.g. `cout << "Revealed";` prints the word Revealed. It's how a program shows information to the user. |
| CIN | `cin` ("character input") pauses the program until the user types something, then stores it in a variable: `cin >> charge;` waits for a number and puts it in `charge`. |
| VARIABLE | A variable is a named storage box in memory. It holds one value of its type, and that value can be read or changed later: `int reserve = 5; reserve = 10;`. |
| INT | `int` stores whole numbers only (…, −1, 0, 1, 2, …). If you put a decimal into an `int`, the fraction is cut off, not rounded: `int beams = 4.7;` gives 4 beams. |
| DOUBLE | `double` stores numbers with decimals (1.00, 1.25, 1.75). It's used whenever a value needs fractions, unlike `int`. |
| BOOL | `bool` holds only `true` or `false`. It's used for yes/no states, and `!` flips it: `barrierOn = !barrierOn;`. |
| CHAR | `char` stores exactly one character, written in single quotes: `'A'`, `'K'`, `'Z'`. Characters can be compared with `==`: `letter == 'K'`. |
| STRING | `string` stores text: a sequence of characters in order, written in double quotes: `"Forest Ghoul"`. The order matters: `"Ghoul"` isn't `"Ghuol"`. |
| CONST | `const` makes a variable read-only: `const double DRAIN = 0.04;`. Any later attempt to change it is a compile error. It protects values that must never change. |
