extends RefCounted
# The Grimoire's pages, built in code. Since S-05 [Sir, 2026-11-28;
# production/skills/e_rank_spells.md] the Grimoire holds exactly the ten E-rank
# spells; they replace every earlier page (the 20 roster skills, the Gambler set,
# the Phoenix and the first MVP pages). All ten are rank E. The start loadout's five
# are unlocked from the start; the other five are found in the world and unlocked
# by solving their Code Assembly, which teaches the page's own concept [Sir, 2026-11-28].
# Their runtime is scripts/combat/e_spells.gd (numbers there); a page carries the
# display and teaching data: title, kind, type, concept, description, the RMB part,
# the lesson (the sheet's "Lesson descriptions" text, verbatim), cost and cooldown.

const AbilityPage = preload("res://scripts/core/ability_page.gd")
const CodeAssembly = preload("res://scripts/core/code_assembly.gd")

## The pages in the sheet's order. CIN keeps the id scorch_and_burn (its fireball, Burn and effects).
const E_IDS := ["main_function", "cout_revelation", "scorch_and_burn", "variable_medical_reserve", "int_initialized_blast",
	"double_initialized_strike", "bool_barrier", "char_rune_amplification", "string_curse_of_ra", "const_life_drain"]
## Pages found in the world and unlocked by Code Assembly (data/puzzles/code_assembly.json).
const IDS := ["variable_medical_reserve", "double_initialized_strike", "char_rune_amplification", "string_curse_of_ra", "const_life_drain"]
## Unlocked from the start: the start loadout (CIN, COUT, INT, BOOL, MAIN FUNCTION).
const START_IDS := ["main_function", "cout_revelation", "scorch_and_burn", "int_initialized_blast", "bool_barrier"]
## The always-unlocked pages, under the roster's old name (the UI reads it).
const ROSTER_IDS := START_IDS

const E := {
	"main_function": {"cost": "No MP", "title": "MAIN FUNCTION: Entry Point", "kind": "PASSIVE", "type": "Buff", "concept": "main function",
		"description": "When you enter combat: +20% Magic Pow, +30% of your max HP as extra health and +50% of your max MP as extra MP. The extras are used up first. All three go when you leave combat.",
		"lesson": "`main()` is the one function every C++ program must have. The computer starts running the program there, and when `main` ends with `return 0`, the program ends and reports that it succeeded.",
		"code": ["int main() {", "  // combat starts here", "  return 0;", "}"]},
	"cout_revelation": {"cost": "70 MP", "title": "COUT: Revelation", "kind": "SPELL", "type": "Debuff", "concept": "cout", "mp": 70, "cd": 10,
		"description": "LMB: a pulse flies 40 m and bursts in a 4 m blast that deals no damage. Every enemy it catches is Revealed for 5 s: it deals 30% less damage, moves 30% slower and takes 30% more damage.",
		"effect": "Reveal", "effect_s": 5.0,
		"lesson": "`cout` (\"character output\") sends text or values to the screen, e.g. `cout << \"Revealed\";` prints the word Revealed. It's how a program shows information to the user.",
		"code": ["cout << \"Revealed\";"]},
	"scorch_and_burn": {"cost": "Scorch: no MP; Burn: 50 MP on release", "title": "CIN: Scorch and Burn", "kind": "SPELL", "type": "Attack", "concept": "cin", "mp": 0, "cd": 0, "damage": 0.20,
		"description": "Scorch (LMB): a fireball every 0.5 s while held, no MP. 20% Pow in a 1.5 m blast, then Burn: 3% Pow per second for 5 s.",
		"special": "Burn (RMB): hold up to 5 s to charge (you move at half speed), release to fire; it fires on its own when full. From 60% Pow, a 3 m blast and a 5%/s Burn at a tap, up to 180% Pow, 6 m and 15%/s at full. 50 MP on release, 10 s cooldown. The stronger Burn wins and its timer refreshes.",
		"special_dmg": 1.80, "special_cd": 10, "effect": "Burn", "effect_s": 5.0,
		"lesson": "`cin` (\"character input\") pauses the program until the user types something, then stores it in a variable: `cin >> charge;` waits for a number and puts it in `charge`.",
		"code": ["double charge;", "cin >> charge;"]},
	"variable_medical_reserve": {"cost": "No MP", "hint": "A variable is declared once with its type; after that, assign to it with = and no type.", "title": "VARIABLE: Medical Reserve", "kind": "PASSIVE", "type": "Heal", "concept": "variable",
		"description": "Each kill stores 5% of your max HP and max MP, shown as see-through HP and MP. It fills in 5 s after your last kill; each kill stacks another 5% and restarts the timer, up to 50%.",
		"lesson": "A variable is a named storage box in memory. It holds one value of its type, and that value can be read or changed later: `int reserve = 5; reserve = 10;`.",
		"code": ["int reserve = 5;", "reserve = 10;"]},
	"int_initialized_blast": {"cost": "60 MP", "title": "INT: Initialized Blast", "kind": "SPELL", "type": "Attack", "concept": "int", "mp": 60, "cd": 10, "damage": 1.50,
		"description": "LMB to cast (60 MP), then 3 s to initialize: each click adds a beam, up to 5, and pages can't turn. After the fifth click or the 3 s, the beams take 1 s to get ready; then LMB fires them one at a time at the crosshair: 150% Pow in all, split evenly. Each beam is 30 m by 1 m and pierces; while it fires your view is locked and you move 70% slower. Kept beams have no time limit: they fire only on this page and stay until they're used up or you cast another spell, then the cooldown starts.",
		"lesson": "`int` stores whole numbers only (…, −1, 0, 1, 2, …). If you put a decimal into an `int`, the fraction is cut off, not rounded: `int beams = 4.7;` gives 4 beams.",
		"code": ["int beams = 4.7; // 4"]},
	"double_initialized_strike": {"cost": "50 MP + 10 per level", "hint": "Use double for anything with a fraction: 1.25 in an int would lose the .25.", "title": "DOUBLE: Initialized Strike", "kind": "SPELL", "type": "Attack", "concept": "double", "mp": 50, "cd": 15, "damage": 2.50,
		"description": "LMB to cast, then 3 s to initialize: the first click is level 1 (50 MP), each further click a level more (+10 MP), up to 5. Level 5, RMB or the end of the 3 s readies the Strike in 1 s; then LMB fires it. The Strike: 250% Pow x 1.00-2.00 to every enemy in a 40 m by 2.5 m beam aimed at the crosshair, over 3 s; your view is locked while it fires.",
		"special": "RMB readies the Strike early, at the level reached.",
		"lesson": "`double` stores numbers with decimals (1.00, 1.25, 1.75). It's used whenever a value needs fractions, unlike `int`.",
		"code": ["double power = 1.25;"]},
	"bool_barrier": {"cost": "5 MP per second", "title": "BOOL: Barrier", "kind": "SPELL", "type": "Defense", "concept": "bool", "mp": 5, "cd": 0,
		"description": "LMB turns a 3 m Barrier on or off: it follows you, blocks enemy bodies and projectiles, and lets your spells out. It has 200% of your max HP and costs 5 MP per second. It drops when it breaks or your MP is below 5; it comes back with the HP it had left and regains 10% per second while down. While it's up it is the target: enemies attack the Barrier instead of you, and arrows hit it and stop.",
		"lesson": "`bool` holds only `true` or `false`. It's used for yes/no states, and `!` flips it: `barrierOn = !barrierOn;`.",
		"code": ["bool barrierOn = false;", "barrierOn = !barrierOn;"]},
	"char_rune_amplification": {"cost": "30 MP", "hint": "A char takes single quotes and one character: 'K', never \"K\" (that is a string).", "title": "CHAR: Rune Amplification", "kind": "SPELL", "type": "Buff", "concept": "char", "mp": 30, "cd": 15,
		"description": "LMB locks onto an enemy within 40 m; 0.5 s later a beam flies to it. You gain Amplify for 5 s, by the first letter of its name, from A (+30% Pow, +20% Max MP, +15% Mov Spd, +15% Mastery) to Z (+150%, +80%, +60%, +50%).",
		"effect": "Amplify", "effect_s": 5.0,
		"lesson": "`char` stores exactly one character, written in single quotes: `'A'`, `'K'`, `'Z'`. Characters can be compared with `==`: `letter == 'K'`.",
		"code": ["char letter = 'K';", "bool isK = letter == 'K';"]}, # [2026-11-30: taught-only, no if]
	"string_curse_of_ra": {"cost": "60 MP", "hint": "length() counts every character, spaces too: \"Forest Ghoul\" is 12 long.", "title": "STRING: Curse of Ra", "kind": "SPELL", "type": "Debuff", "concept": "string", "mp": 60, "cd": 20,
		"description": "LMB: a 6 m field centred on you that moves with you for 6 s. Each enemy that touches it is cursed once for 5 s: 2% per character of its name (spaces count), up to 40%, off its damage and speed and onto its skill cooldowns.",
		"effect": "Curse of Ra", "effect_s": 5.0,
		"lesson": "`string` stores text: a sequence of characters in order, written in double quotes: `\"Forest Ghoul\"`. The order matters: `\"Ghoul\"` isn't `\"Ghuol\"`.",
		"code": ["string name = \"Forest Ghoul\";", "cout << name.length(); // 12"]},
	"const_life_drain": {"cost": "No MP", "hint": "Give a const its value when you declare it; the compiler refuses any later change.", "title": "CONST: Life Drain", "kind": "SPELL", "type": "Attack", "concept": "const", "mp": 0, "cd": 0,
		"description": "Hold LMB to latch onto an enemy in front of you within 12 m: 4% of its max HP per second, half of it healing you. The latch breaks out of sight. Life Drain ignores every buff and debuff.",
		"special": "Consume (hold RMB): restore 2% of your max HP and max MP per second, slowed by 80%.",
		"lesson": "`const` makes a variable read-only: `const double DRAIN = 0.04;`. Any later attempt to change it is a compile error. It protects values that must never change.",
		"code": ["const double DRAIN = 0.04;"]},
}

## The Grimoire's spreads for kids and beginner coders [Sir, 2026-11-30]: per page, the left page ("the spell":
## words for a 10-12-year-old, one key idea in **bold**, at most 3 chips, a worked example) and the right page
## ("the code inside": a heading, one sentence, only the taught lines, one plain callout per line, what the
## screen shows). `art`: a picture for the picture box (empty: the page's icon, large). The precise text above
## (description, special, lesson, the page's stats) stays for the right page's "More" view.
## The code is taught-only: one value per cout, no << chaining, no endl, no arithmetic (the same whitelist as
## tools/make_breakthrough_bank.py); `screen` is what g++ prints for it (test_grimoire_spreads checks both).
const KID := {
	"main_function": {"art": "",
		"say": "This page wakes up the moment a fight begins. **You start every fight stronger.** The extra health and MP get used up first, and they fade when the fight ends.",
		"chips": ["Free", "Fights only", "+20% Pow"],
		"example": "With 1000 HP, a fight gives you 300 extra HP.",
		"heading": "main() is where it all starts",
		"sentence": "Every C++ program begins inside main, and return 0 says it finished well.",
		"lines": [["int main() {", "The computer starts running your program here."],
			["  cout << \"Fight!\";", "Shows the word Fight! on the screen."],
			["  return 0;", "return 0 means: all done, no problems."],
			["}", ""]],
		"screen": "Fight!", "full": true},
	"cout_revelation": {"art": "",
		"say": "Shoot a glowing pulse. Every enemy it touches is **Revealed: weaker, slower, and easier to hurt.**",
		"chips": ["70 MP", "Wait 10 s", "Lasts 5 s"],
		"example": "A Revealed Ghoul hits you 30% softer and takes 30% more damage.",
		"heading": "cout shows things on the screen",
		"sentence": "Whatever you send to cout with << appears for the player to read.",
		"lines": [["cout << \"Revealed\";", "Text in double quotes is shown exactly as written."],
			["cout << 5;", "Numbers are shown without quotes."]],
		"screen": "Revealed5"},
	"scorch_and_burn": {"art": "",
		"say": "Click to throw little fireballs, as many as you like. **Hold the other button to charge a big Burn,** then let go to throw it.",
		"chips": ["Fireballs: free", "Burn: 50 MP", "Wait 10 s"],
		"example": "A full 5-second charge hits 3 times harder than a quick tap.",
		"heading": "cin reads what the player types",
		"sentence": "The program waits for the player, then keeps their answer in a box.",
		"lines": [["double charge;", "Makes an empty box called charge, for a number."],
			["cin >> charge;", "Waits for the player to type a number, then puts it in the box."],
			["cout << charge;", "Shows what the player typed."]],
		"screen": "You type 3.5, the screen shows 3.5"},
	"variable_medical_reserve": {"art": "",
		"say": "Every enemy you beat drops a little health and MP into a savings box. **5 seconds after your last kill, the box pays you back.**",
		"chips": ["Free", "5% per kill", "Up to 50%"],
		"example": "Beat 4 enemies in a row and you get 20% of your HP and MP back.",
		"heading": "A variable is a box with a name",
		"sentence": "You can look inside it any time, or put something new in it.",
		"lines": [["int reserve = 5;", "Makes a box called reserve with 5 inside."],
			["reserve = 10;", "Puts 10 in the box instead. No type the second time!"],
			["cout << reserve;", "Shows what is in the box now."]],
		"screen": "10"},
	"int_initialized_blast": {"art": "",
		"say": "Click to load beams, one per click, up to 5. **Then fire them one at a time.** Each beam flies straight through enemies.",
		"chips": ["60 MP", "Wait 10 s", "Up to 5 beams"],
		"example": "5 beams share 150% Pow, so each one hits for 30%.",
		"heading": "An int holds whole numbers",
		"sentence": "Numbers like 4 or 12, never 4.7: the part after the dot is cut off.",
		"lines": [["int beams = 4.7;", "An int can't keep the .7, so beams is 4."],
			["cout << beams;", "Shows the whole number that was kept."]],
		"screen": "4"},
	"double_initialized_strike": {"art": "",
		"say": "Click to power up one giant beam, from level 1 to 5. **More levels make it stronger, and cost more MP.**",
		"chips": ["50 to 90 MP", "Wait 15 s", "3 s beam"],
		"example": "A level 5 beam hits twice as hard as a level 1 beam.",
		"heading": "A double holds numbers with a dot",
		"sentence": "Use a double when the part after the dot matters, like 1.25.",
		"lines": [["double power = 1.25;", "A double keeps the .25, so nothing is lost."],
			["cout << power;", "Shows the number with its decimals."]],
		"screen": "1.25"},
	"bool_barrier": {"art": "",
		"say": "Click to switch a bubble shield on, and click again to switch it off. **While it's on, enemies must break the bubble before they can hit you.**",
		"chips": ["5 MP each second", "No wait", "3 m bubble"],
		"example": "With 1000 max HP, your bubble has 2000 HP.",
		"heading": "A bool is a yes or a no",
		"sentence": "It can only be true or false, and ! flips it to the other one.",
		"lines": [["bool barrierOn = false;", "The barrier starts off: false."],
			["barrierOn = !barrierOn;", "! flips it, so false becomes true."],
			["cout << boolalpha;", "Now cout writes true or false, not 1 or 0."],
			["cout << barrierOn;", "Shows true."]],
		"screen": "true"},
	"char_rune_amplification": {"art": "",
		"say": "Point at an enemy and grab the first letter of its name. **Letters near Z make you stronger than letters near A.**",
		"chips": ["30 MP", "Wait 15 s", "Lasts 5 s"],
		"example": "A gives you +30% Pow, and Z gives you +150% Pow.",
		"heading": "A char holds one letter",
		"sentence": "It goes in single quotes, and == checks whether two letters match.",
		"lines": [["char letter = 'K';", "A box that holds just one letter: K."],
			["cout << letter;", "Shows the letter K."],
			["bool isK = letter == 'K';", "== asks: are these the same? Yes, so isK is true."],
			["cout << boolalpha;", "Now cout writes true or false, not 1 or 0."],
			["cout << isK;", "Shows true."]],
		"screen": "Ktrue"},
	"string_curse_of_ra": {"art": "",
		"say": "Make a cursed circle around you. Every enemy that touches it is cursed. **The longer its name, the weaker it gets.**",
		"chips": ["60 MP", "Wait 20 s", "Lasts 6 s"],
		"example": "Forest Ghoul has 12 characters (the space counts), so it's 24% weaker.",
		"heading": "A string holds text",
		"sentence": "Text goes in double quotes, and .length() counts its characters.",
		"lines": [["string name = \"Forest Ghoul\";", "A box that holds the words Forest Ghoul."],
			["cout << name.length();", ".length() counts every character, the space too."]],
		"screen": "12"},
	"const_life_drain": {"art": "",
		"say": "Hold to tie a magic thread to an enemy close by. **It drains the enemy's health and heals you with half of it.**",
		"chips": ["Free", "12 m reach", "4% each second"],
		"example": "Draining 100 HP from an enemy heals you 50 HP.",
		"heading": "const means it never changes",
		"sentence": "Give it a value once. Changing it later is an error.",
		"lines": [["const double DRAIN = 0.04;", "DRAIN is locked at 0.04 forever."],
			["cout << DRAIN;", "Shows the locked value. DRAIN = 0.05; would be an error!"]],
		"screen": "0.04"},
}

static func make(id: String) -> Resource:
	if not E.has(id): return null
	var r: Dictionary = E[id]
	var p: Resource = AbilityPage.new()
	p.id = StringName(id)
	p.title = String(r.title)
	p.kind = AbilityPage.Kind.PASSIVE if r.kind == "PASSIVE" else AbilityPage.Kind.SPELL
	p.skill_type = String(r.type)
	p.concept = String(r.concept)
	p.rank_req = "E"
	p.description = String(r.description)
	p.special_description = String(r.get("special", ""))
	p.lesson = String(r.lesson)
	p.mp_cost = float(r.get("mp", 0.0))
	p.cost_text = String(r.get("cost", ""))
	p.cooldown_s = float(r.get("cd", 0.0))
	p.mastery_applies = p.cooldown_s > 0.0 # Spell Mastery keeps its job: shorter cooldowns
	p.damage_pct = float(r.get("damage", 0.0))
	p.special_damage_pct = float(r.get("special_dmg", 0.0))
	p.special_cooldown_s = float(r.get("special_cd", 0.0))
	p.effect_id = String(r.get("effect", ""))
	p.effect_s = float(r.get("effect_s", 0.0))
	p.code_lines = PackedStringArray(r.code)
	if KID.has(id): p.code_lines = PackedStringArray((KID[id].lines as Array).map(func(l): return String(l[0]))) # the page's taught lines [Sir, 2026-11-30]: never the Code Assembly's endl or << chaining
	p.hints = String(r.get("hint", ""))
	p.concepts = PackedStringArray([String(r.concept)])
	return p
