# RE:Compile skill roster: approved 2026-11-27

Full design, numbers and lesson mapping: `C:\Users\Axxer\Documents\Codex\RECompile-Skills-Review-2026-11-27.md` §3.
**In-game descriptions** are the short ones below; use them verbatim as each page's description.
**★ = the first 20 going into the game now** (Sir, 2026-11-27).

| # | ★ | Skill | Rank | Type | In-game description |
|---:|:-:|---|:-:|---|---|
| 01 | ★ | **MAIN FUNCTION: Entry Point** | E | Passive | The first spell you cast in each fight is your program's start: it hits 50% harder and costs no MP. |
| 02 | | **COUT: Reveal** | E | Utility | Shows a target's HP above its head. Marked enemies take 15% more damage. |
| 03 | ★ | **CIN: Read Charge** | E | Attack | Hold to charge, release to fire. The longer you hold, the bigger the number stored, and the harder it hits. |
| 04 | | **VARIABLE: Mana Register** | E | Passive | Kills save spare MP in a second box that refills your mana when it runs out. |
| 05 | ★ | **INT: Stone Count** | E | Attack | Fires exactly the number of stones you set. Whole stones only, never 3.5. |
| 06 | | **DOUBLE: Precision Beam** | E | Attack | A beam whose power climbs in decimal steps (1.00, 1.25, 1.50…) the longer you hold it. |
| 07 | | **BOOL: Toggle Shield** | E | Defense | Press to switch a shield on or off. On: take less damage, but you can't attack. |
| 08 | | **CHAR: Rune Letter** | E | Attack | Set one letter: S, G or M. The bolt deals double damage to the matching enemy type. |
| 09 | | **STRING: Spell Word** | E | Attack | Fires one rune per letter of your word, in order. Each letter adds its own effect. |
| 10 | | **CONST: Fixed Barrier** | E | Defense | A wall whose strength can never change. Nothing can heal, boost or weaken it. |
| 11 | | **ASSIGNMENT: Set Power** | D | Buff | Sets your power to ×1.5. It replaces your other power buffs instead of adding to them. |
| 12 | ★ | **ADDITION: Sum Blast** | D | Attack | Two orbs fly out and merge: 300 + 500 = one 800 blast. |
| 13 | | **SUBTRACTION: Weaken** | D | Debuff | Takes 150 away from an enemy's attack damage for 8 seconds. |
| 14 | | **MULTIPLICATION: Storm Factor** | D | Attack | Lightning damage times the number of enemies crowded around your target. |
| 15 | ★ | **DIVISION: Split Gale** | D | Attack | Splits one big blast evenly between the enemies in front of you. Leftovers are lost. No targets? It fizzles. |
| 16 | ★ | **MODULO: Every Third** | D | Passive | Every third hit you land calls down lightning. |
| 17 | ★ | **INCREMENT: Stoke** | D | Buff | Each press adds +1 charge (up to 5). Your next fireball gets stronger for every charge. |
| 18 | | **DECREMENT: Frost Countdown** | D | Attack | Marks an enemy with 5. Each of your hits counts it down. At 0 it freezes and shatters. |
| 19 | | **EQUALITY: Matching Chain** | D | Attack | A bolt that jumps only to enemies of the same type as the first one it hits. |
| 20 | ★ | **GREATER THAN: Overcharge** | D | Attack | A huge blast you can only cast with more than 50 MP. Exactly 50 isn't enough. |
| 21 | | **LESS THAN: Last Ward** | D | Passive | Below 30% HP, a shield appears around you. |
| 22 | | **LOGICAL AND: Combo Breaker** | D | Attack | Massive damage, but only to enemies that are Burning and Slowed. |
| 23 | | **LOGICAL OR: Panic Gust** | D | Passive | When you're low on HP or surrounded, a gust blows enemies away. |
| 24 | | **LOGICAL NOT: Invert** | D | Utility | Flips your debuffs into buffs for 5 seconds. Slowed becomes Swift. |
| 25 | ★ | **IF: Conditional Fireball** | C | Attack | A fireball that also explodes if the target is already Burning. |
| 26 | | **ELSE: Strike or Shield** | C | Defense | Enemy close? A shockwave. Otherwise, a shield. Always one or the other. |
| 27 | ★ | **ELSE IF: Triage** | C | Healing | Heals more the lower your HP is: a big, medium or small heal. Only the first match counts. |
| 28 | | **NESTED IF: Two-Gate Thunder** | C | Attack | In range? Then, enough MP? Both checks pass for a big bolt; only the first gives a spark. |
| 29 | | **SWITCH: Element Dial** | C | Attack | The spell changes with how many enemies are near: fire, ice or lightning. |
| 30 | ★ | **TERNARY: Verdict Bolt** | C | Attack | One quick choice: a heavy hit on enemies below half HP, a light hit otherwise. |
| 31 | ★ | **FOR LOOP: Repeating Fireball** | B | Attack | Fires the number of fireballs you set, counting each one, then stops. |
| 32 | ★ | **WHILE LOOP: Vortex** | B | Attack | A vortex that keeps hitting while you hold the key and have MP. It checks before every hit. |
| 33 | ★ | **DO-WHILE: Guaranteed Bolt** | B | Attack | The first bolt always fires, even with no MP. More follow while you can pay. |
| 34 | ★ | **BREAK: Clean Exit** | B | Passive | If a loop spell's target dies early, the loop stops and refunds the MP for unfired shots. |
| 35 | | **CONTINUE: Spread Fire** | B | Attack | A volley that skips enemies already Burning and moves on to the next one. |
| 36 | | **NESTED FOR: Grid Barrage** | B | Attack | Rains fire in rows and columns. Set how many of each. |
| 37 | ★ | **LOOP COUNTER: Rising Pulse** | B | Attack | Four pulses, each stronger than the last: 1×, 2×, 3×, 4×. |
| 38 | | **FUNCTION DEFINITION: Record Routine** | A | Utility | Records your next three spells as a routine. It doesn't cast them again yet. |
| 39 | | **FUNCTION CALL: Call Routine** | A | Attack | Replays your recorded routine, or your last spell, ignoring cooldowns. |
| 40 | | **PARAMETER: Range Shot** | A | Attack | An ice shot that hits harder the farther away its target is. |
| 41 | ★ | **RETURN VALUE: Siphon** | A | Healing | A bolt that sends part of its damage back to you as healing. |
| 42 | ★ | **VOID FUNCTION: Gust** | A | Utility | Blows nearby enemies away. No damage, just the push. |
| 43 | | **LOCAL VARIABLE: Scoped Shield** | A | Defense | A shield that exists only for 4 seconds. Anything left over disappears. |
| 44 | | **ARRAY: Crystal Ring** | S | Utility | Summons three numbered crystals (0, 1, 2) that orbit you and fire on their own. |
| 45 | | **ARRAY INDEX: Pick Shot** | S | Attack | Choose a slot, 0, 1 or 2, and fire that slot's power. Slot 3 doesn't exist. |
| 46 | | **ARRAY UPDATE: Reset Slot** | S | Utility | Instantly readies one chosen spell slot. The others are unchanged. |
| 47 | ★ | **ARRAY TRAVERSAL: Volley** | S | Attack | One shot at every nearby enemy, nearest first, until the list is done. |
| 48 | | **ARRAY SUM: Reckoning** | S | Attack | Adds up every hit you land for 6 seconds, then detonates the total. |
| 49 | ★ | **STRING LENGTH: Letter Pulse** | S | Attack | Fires one pulse per letter in your word. Spaces count too. |
| 50 | | **STRING COMPARISON: True Name** | S | Attack | Type an enemy's exact name. A perfect match (capitals included) hits hard and stuns. |

## The first 20 (★)
**Coverage:**

| Section | Skills |
|---|---|
| Program Structure | 01, 03, 05 |
| Operators | 12, 15, 16, 17, 20 |
| Conditionals | 25, 27, 30 |
| Loops | 31, 32, 33, 34, 37 |
| Functions | 41, 42 |
| Arrays and Strings | 47, 49 |

**Roles:** 3 passives (01, 16, 34), 2 heals (27, 41), 1 crowd-control skill (42), and 14 attacks.

**Why these 20:** none needs shields, cast recording, summons or status queries beyond Burn. They need:
- **code values** (05, 31, 49)
- **the trace line**
- a **volley scheduler** (05, 31, 33, 37, 47, 49)
- hit, kill and MP hooks (01, 16, 34)
- the existing knockback (42) and channel (32)
