# Page text for the first 20 skills (S-02, UI draft, 2026-11-27)

Source: `RECompile-Skills-Review-2026-11-27.md` §3. Same plain tone as `roster.md`.
Keyed by roster number. Gameplay & World copies these into each page's
`how_it_works` (3–4 steps) and `behavior` (2–4 bullets).
**Code values** are the ones a player sets in view mode (Tab), between fights.

## 01 MAIN FUNCTION: Entry Point (Passive)
How it works:
1. Every fight is a new run of your program.
2. The first spell you cast in the fight is `main()`, where the program starts.
3. That spell hits 50% harder.
4. It ends with `return 0`, which gives back all of its MP.

Behavior:
- Works once per fight, on the first spell only.
- Later spells in the same fight are normal.

## 03 CIN: Read Charge (Attack)
How it works:
1. Hold the key: the spell waits for input, like `cin`.
2. The longer you hold, the bigger the number it reads (1 to 8).
3. Release to store it: `power = k`.
4. The shot fires with that stored power.

Behavior:
- Hold 0.25 s for k = 1, up to 2 s for k = 8.
- Each point of k adds 75% Magic Pow.
- Costs 5 MP plus 2 MP per point of k.

## 05 INT: Stone Count (Attack)
How it works:
1. Set `int stones` in view mode (1 to 6).
2. Cast: exactly that many stones fly out.
3. An `int` has no fractions, so bonuses are cut down to a whole number.

Behavior:
- A bonus that would give 3.7 stones fires 3, shown as `3.7 → 3`.
- Each stone deals 60% Magic Pow.
- Costs 4 MP per stone.

## 12 ADDITION: Sum Blast (Attack)
How it works:
1. Two orbs fly toward the crosshair: one worth 300, one worth 500.
2. They meet and merge: `300 + 500 = 800`.
3. The merged orb explodes for the sum.

Behavior:
- If a wall blocks one orb, only that part is lost.
- The sum is shown above the blast.

## 15 DIVISION: Split Gale (Attack)
How it works:
1. A 1200% gale is divided among the enemies in front of you.
2. Each one gets an equal, whole share: `1200 / 7 = 171`.
3. The remainder is thrown away, as in integer division.
4. With no targets, it's dividing by zero: the spell fizzles.

Behavior:
- The lost remainder is shown, e.g. "remainder 3 lost".
- A fizzle refunds its MP.

## 16 MODULO: Every Third (Passive)
How it works:
1. Your hits are counted: `hits`.
2. Each hit checks `hits % 3`.
3. When the remainder is 0, lightning strikes the target.

Behavior:
- The trace shows `7 % 3 = 1` and `9 % 3 = 0 ⚡`.
- The lightning deals 150% Magic Pow.

## 17 INCREMENT: Stoke (Buff)
How it works:
1. Each press does `charge++`: exactly +1.
2. Your next fireball gets +40% for every charge.
3. After that fireball, charge goes back to 0.

Behavior:
- Up to 5 charges.
- Costs 3 MP per press, with a 0.3 s gap between presses.

## 20 GREATER THAN: Overcharge (Attack)
How it works:
1. Before casting, it checks `mana > 50`.
2. If true, a huge blast fires and costs 50 MP.
3. If false, nothing is cast.

Behavior:
- At exactly 50 MP it refuses: `50 > 50 → false`.
- Deals 800% Magic Pow.

## 25 IF: Conditional Fireball (Attack)
How it works:
1. A fireball hits the target.
2. Then it checks `if (target.burning)`.
3. If true, the fireball also explodes around the target.
4. If false, nothing extra happens: there's no `else`.

Behavior:
- 300% on hit, plus a 300% explosion (4 m) on Burning targets.

## 27 ELSE IF: Triage (Healing)
How it works:
1. `if (hp < 20%)`: a big heal (40%).
2. `else if (hp < 50%)`: a medium heal (25%).
3. `else`: a small heal (10%).
4. Only the first check that's true runs.

Behavior:
- The trace shows which branch ran.
- Costs 15 MP.

## 30 TERNARY: Verdict Bolt (Attack)
How it works:
1. The bolt asks one question: `target.hp < 50%`?
2. True: it hits for 500%. False: 150%.
3. Written in one line: `cond ? 500 : 150`.

Behavior:
- The chosen value is shown on hit.

## 31 FOR LOOP: Repeating Fireball (Attack)
How it works:
1. Set `n` in view mode (1 to 10).
2. The loop starts with a counter at 0: `i = 0`.
3. A fireball fires, then the counter goes up by 1: `i++`.
4. It repeats until `i == n`, then stops.

Behavior:
- Fires exactly `n` fireballs, 0.2 s apart.
- Each one deals 100% and applies Burn.
- Costs 15 + 5 × n MP.
- The trace counts each `i`.

## 32 WHILE LOOP: Vortex (Attack)
How it works:
1. Hold the key to start the vortex.
2. Before every pulse it checks `holding && mana > 0`.
3. True: one pulse. False: the loop ends.

Behavior:
- With 0 MP at the start, it never pulses.
- Each pulse deals 60% and costs 1 MP, 4 per second.

## 33 DO-WHILE: Guaranteed Bolt (Attack)
How it works:
1. The body runs first: one bolt fires, even at 0 MP.
2. Then it checks `target alive && mana >= 10`.
3. True: another bolt, and check again.

Behavior:
- The first bolt is free.
- Each bolt deals 300%; the ones after the first cost 10 MP.

## 34 BREAK: Clean Exit (Passive)
How it works:
1. Watches your loop spells: For Loop, While Loop, Nested For, Volley.
2. If the loop's target dies, it calls `break`.
3. The loop stops early.

Behavior:
- The shots that never fired refund their MP.

## 37 LOOP COUNTER: Rising Pulse (Attack)
How it works:
1. The loop counts `i = 1` to `4`.
2. Each pulse uses the counter: `i × 80%`.
3. So the pulses grow: 80, 160, 240, 320%.

Behavior:
- Four pulses, each stronger than the last.
- Costs 12 MP.

## 41 RETURN VALUE: Siphon (Healing)
How it works:
1. A bolt deals 300% to the target.
2. The damage function `return`s a value to you, the caller.
3. That value, 20% of the damage, heals you.

Behavior:
- The heal is shown as the returned value.
- Costs 12 MP.

## 42 VOID FUNCTION: Gust (Utility)
How it works:
1. `void` means the function returns nothing.
2. It pushes enemies within 7 m back 8 m.
3. No damage, so no damage number.

Behavior:
- Pure crowd control: use it to make space.
- The opposite of Siphon, which returns a value.

## 47 ARRAY TRAVERSAL: Volley (Attack)
How it works:
1. It builds a list `targets[]`: up to 6 nearby enemies, nearest first.
2. It visits each one in index order: 0, 1, 2…
3. One shot per element, until the list ends.

Behavior:
- Each shot deals 140%.
- Costs 16 MP.

## 49 STRING LENGTH: Letter Pulse (Attack)
How it works:
1. Set `word` in view mode (1 to 8 characters).
2. Cast: it counts `word.length()`.
3. It fires one pulse per character.

Behavior:
- Spaces count: `"a b"` is 3.
- Each pulse deals 70% and costs 2 MP.
