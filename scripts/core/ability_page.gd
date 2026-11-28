extends Resource
# One Grimoire page (GDD §3.1, Tech Spec §3.2). Immutable data; unlock state and
# loadout live in the player's Grimoire, not here.

enum Kind { ATTACK, SKILL, SPELL, PASSIVE }
const RANKS := ["E", "D", "C", "B", "A", "S"]

@export var id := &""
@export var title := ""
@export var kind: Kind = Kind.ATTACK
@export_multiline var description := ""
@export var rank_req := "E"            # minimum Adventurer Rank to equip/use
@export var mp_cost := 0.0
@export var cost_text := ""             # the cost as the page shows it ("70 MP", "5 MP per second") [S-05]; "" = mp_cost
@export var cooldown_s := 0.0          # 0 = none (the basic attack fires at a fixed 5/s)
@export var mastery_applies := false   # spells and cooldown-based specials
@export var damage_pct := 0.0          # of Magic Pow, per hit
@export var effect_id := ""
@export var effect_s := 0.0
@export var duration_s := 0.0          # buffs, orbitals
# Special attack (ATTACK pages only): the powered-up half of the same page.
@export_multiline var special_description := ""
@export var special_damage_pct := 0.0
@export var special_cooldown_s := 0.0
@export var special_effect_s := 0.0
# Teaching content.
@export var code_lines: PackedStringArray = []   # correct order
@export_multiline var lesson := ""
@export_multiline var hints := ""
@export var concepts: PackedStringArray = []     # chant concept tags this page teaches
# The skill roster's page [S-01a, roster 2026-11-27: production/skills/roster.md].
@export var roster_no := 0                       # 1-50: the course order, shown as "Page N of 50" (0 = not a roster page)
@export var skill_type := ""                     # the roster's type, for display: Attack, Passive, Buff, Healing, Utility
@export var element := ""                        # Fire, Water, Earth, Wind, Lightning, Nature, Arcane, Light
@export var concept := ""                        # the C++ concept it teaches, e.g. "for loop"
@export var how_it_works: PackedStringArray = [] # 3-4 numbered steps
@export var behavior: PackedStringArray = []     # 2-4 in-game behavior bullets
## Values the player sets in view mode between fights, saved per run (RunState):
## each {key, type: "int"|"string", min, max, default, label, decl}. For a string,
## min and max bound its length (spaces count).
@export var code_values: Array[Dictionary] = []
## A per-unit MP cost on top of mp_cost [S-01b, Sir's page review 2026-11-27]: `mp_per`
## more for each unit of the code value `mp_per_key` (its number, or a string's length).
## FOR LOOP: 15 + 5 × n. INT: 4 × stones. STRING LENGTH: 2 × word.length().
@export var mp_per := 0.0
@export var mp_per_key := ""

## The MP a cast costs with this code value (`value`: the page's current code value for
## mp_per_key, or null).
func mp_for(value: Variant) -> float:
	if mp_per_key == "" or value == null: return mp_cost
	var units: float = float(String(value).length()) if value is String else float(value)
	return mp_cost + mp_per * units

## The cost as the page shows it: "15 + 5 × n (35 at n = 4)", "4 × stones (12 at stones = 3)", or "15".
func mp_text(value: Variant) -> String:
	if mp_per_key == "": return "%d" % int(mp_cost)
	var unit := mp_per_key + ".length()" if value is String else mp_per_key
	var head := ("%d + %d × %s" % [int(mp_cost), int(mp_per), unit]) if mp_cost > 0.0 else ("%d × %s" % [int(mp_per), unit])
	if value == null: return head
	return "%s (%d at %s = %s)" % [head, int(mp_for(value)), mp_per_key, ("\"%s\"" % value) if value is String else str(value)]

static func rank_index(rank: String) -> int:
	return RANKS.find(rank)

func rank_ok(player_rank: String) -> bool:
	if roster_no > 0: return true # the 50-skill roster: all unlocked, the rank shown only [Sir, 2026-11-27; docs/decisions.md]
	return rank_index(player_rank) >= rank_index(rank_req)

func kind_name() -> String:
	return ["Basic & Special Attack", "Skill", "Spell", "Passive"][kind]
