extends RefCounted
# Spell Chanting (GDD §3.4.4, Tech Spec §3.3, handoff §6 and §10 R2/R3).
# A chant blanks tokens out of code from the Grimoire's own pages; the player
# types them back. Pure and headless: the panel shows a problem and calls check().
# C++ since 2026-11-14 [Sir]; the E-rank pages since 2026-11-28 [S-05]. One tier per lesson, in course order
# (tiers 8-14 named spells that were removed, and are retired [Sir, 2026-11-30]):
#   Tier (what is blanked)                   code drawn from                      needs unlocked
#   1 program structure (#include iostream main return)  Scorch and Burn          Scorch and Burn
#   2 syntax (; { } using namespace std)     Variable: Medical Reserve           + Medical Reserve
#   3 output (cout << endl)                  Double: Initialized Strike          + Initialized Strike
#   4 comments (// /* */)                    Const: Life Drain                   + Life Drain
#   5 variables (const int double string =)  Medical Reserve, Life Drain         + Char: Rune Amplification
#   6 user input (cin >>)                    String: Curse of Ra                 + Curse of Ra
#   7 data types (int float double bool char string auto)
#                                            Initialized Strike, Rune Amp., Curse of Ra
# Tier 1 draws only from its pages that are unlocked (Cultivate's code once Cultivate is).
# Difficulty per stat [handoff §6]: level = successful chants on that stat
# (kept in the profile); tier = min(1 + level / 2, the highest tier the
# unlocked pages allow) and blanks = 1 + level % 2. Every blank in a chant is
# of that tier [R2]. Guardrail: never a tier whose pages are not unlocked; past
# it the difficulty plateaus. Each attempt is fresh and never the last one [R2].
# Blanks are always syntax, never a number (Sir, 2026-11-12), and never text
# inside a string literal.

const CodeAssembly = preload("res://scripts/core/code_assembly.gd")
# The tiers on the E-rank pages [S-05, Sir 2026-11-28]: each needs the pages unlocked
# so far; its code comes from those pages' Code Assembly banks (CIN's is the C++ Intro).
const TIER_PAGES := {1: ["scorch_and_burn"], 2: ["scorch_and_burn", "variable_medical_reserve"],
	3: ["scorch_and_burn", "variable_medical_reserve", "double_initialized_strike"],
	4: ["scorch_and_burn", "variable_medical_reserve", "double_initialized_strike", "const_life_drain"],
	5: ["scorch_and_burn", "variable_medical_reserve", "double_initialized_strike", "const_life_drain", "char_rune_amplification"],
	6: ["scorch_and_burn", "variable_medical_reserve", "double_initialized_strike", "const_life_drain", "char_rune_amplification", "string_curse_of_ra"],
	7: ["scorch_and_burn", "variable_medical_reserve", "double_initialized_strike", "const_life_drain", "char_rune_amplification", "string_curse_of_ra"]}
## A page whose chant code comes from another bank [Sir, 2026-12-01]: CIN's Code Assembly now teaches cin, and the
## tier-1 chants keep the C++ Intro (#include, main, return 0) from its own bank. The problem still names the page.
const SOURCE_BANK := {"scorch_and_burn": "first_program", # [Sir, 2026-12-01] a page's Code Assembly is one fixed puzzle now;
	"variable_medical_reserve": "chant:variable_medical_reserve", "double_initialized_strike": "chant:double_initialized_strike", # the chant keeps
	"char_rune_amplification": "chant:char_rune_amplification", "string_curse_of_ra": "chant:string_curse_of_ra", # cutting its blanks
	"const_life_drain": "chant:const_life_drain"} # from each page's whole set (the bank tool writes them)
const TIER_SOURCE := {1: ["scorch_and_burn"], 2: ["variable_medical_reserve"], 3: ["double_initialized_strike"], 4: ["const_life_drain"],
	5: ["variable_medical_reserve", "const_life_drain"], 6: ["string_curse_of_ra"], 7: ["double_initialized_strike", "char_rune_amplification", "string_curse_of_ra"]}
const TIER_NAMES := {1: "program structure", 2: "syntax: ; { } and namespace", 3: "output: cout << endl", 4: "comments",
	5: "variables: types and =", 6: "user input: cin >>", 7: "data types"}
# The tier whose blanks are variable names (they must be readable from the rest
# of the snippet). None yet: C++ variables arrive with a later page's lesson.
const VAR_TIER := -1
# Regex per tier; the first non-empty group is the masked part.
const PATTERNS := {
	1: "(#include)|<(iostream)>|\\b(main|return)\\b",
	2: "\\b(using|namespace)\\b|\\b(std)(?=::)|(;)\\s*(?://.*)?$|([{}])",
	3: "\\b(cout|endl)\\b|(<<)",
	4: "(//)|(/\\*)|(\\*/)",
	5: "\\b(const)\\b(?=\\s+\\w+\\s+\\w+\\s*=)|\\b(int|double|string)\\b(?=\\s+[A-Za-z_]\\w*\\s*=)|\\s(=)\\s",
	6: "\\b(cin)\\b|(>>)",
	7: "\\b(int|float|double|bool|char|string|auto)\\b(?=\\s+[A-Za-z_]\\w*\\s*=)",
}
const PLATEAU_HINT := "Unlock more pages to deepen your chants."

## The code a page's chants are cut from (its own Code Assembly bank, or its SOURCE_BANK).
static func source_variants(page: String) -> Array:
	return CodeAssembly.variants(String(SOURCE_BANK.get(page, page)))

static func max_tier(unlocked: Array) -> int:
	var best := 0
	for t in TIER_PAGES:
		if TIER_PAGES[t].all(func(p): return p in unlocked): best = maxi(best, t)
	return best

# {tier, blanks, plateau} for a stat that has `level` successful chants.
static func difficulty(level: int, unlocked: Array) -> Dictionary:
	var want := 1 + int(level / 2)
	var cap := max_tier(unlocked)
	return {"tier": mini(want, cap), "blanks": 1 + level % 2, "plateau": want > cap}

# Every maskable token in a line for a tier: [{start, end, text}], skipping
# anything inside string literals.
static func tokens(line: String, tier: int) -> Array:
	var quoted := []
	var q := -1
	for i in line.length():
		if line[i] == "\"":
			if q < 0: q = i
			else:
				quoted.append([q, i])
				q = -1
	var re := RegEx.create_from_string(PATTERNS[tier])
	var out := []
	for m in re.search_all(line):
		var g := 0
		for k in range(1, m.get_group_count() + 1):
			if m.get_string(k) != "":
				g = k
				break
		var start := m.get_start(g)
		var inside := quoted.any(func(r): return start > r[0] and start < r[1])
		if inside: continue
		out.append({"start": start, "end": m.get_end(g), "text": m.get_string(g), "var": tier == VAR_TIER})
	return out

# All single-token candidates for a tier: [{page, variant, line, token}], from
# the tier's pages that are unlocked (all of them when `unlocked` is empty).
static func candidates(tier: int, unlocked: Array = []) -> Array:
	var out := []
	for page in TIER_SOURCE[tier]:
		if not unlocked.is_empty() and not page in unlocked: continue
		var vs := source_variants(page)
		for vi in vs.size():
			var lines: Array = vs[vi].lines
			for li in lines.size():
				for t in tokens(lines[li], tier):
					# A blanked variable must be readable from the rest of the snippet: used again elsewhere.
					if t.get("var", false) and not _used_elsewhere(lines, li, String(t.text)): continue
					out.append({"page": page, "variant": vi, "line": li, "token": t})
	return out

static func _used_elsewhere(lines: Array, li: int, name: String) -> bool:
	var re := RegEx.create_from_string("\\b%s\\b" % name)
	for k in lines.size():
		if k != li and re.search(String(lines[k])) != null: return true
	return false

# A fresh problem for a stat: {key, tier, blanks, plateau, page, variant, lines (with [?n]), answers}.
static func draw(level: int, unlocked: Array, rng: RandomNumberGenerator, last_key := "") -> Dictionary:
	var d := difficulty(level, unlocked)
	if d.tier < 1: return {}
	var pool := candidates(d.tier, unlocked)
	# Group by snippet (page + variant): a chant's blanks share one snippet.
	var by_snip := {}
	for cnd in pool:
		var k := "%s:%d" % [cnd.page, cnd.variant]
		if not by_snip.has(k): by_snip[k] = []
		by_snip[k].append(cnd)
	var snips: Array = by_snip.keys().filter(func(k): return by_snip[k].size() >= d.blanks)
	if snips.is_empty(): return {}
	for attempt in 32:
		var sk: String = snips[rng.randi_range(0, snips.size() - 1)]
		var picks: Array = by_snip[sk].duplicate()
		for i in range(picks.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var t = picks[i]; picks[i] = picks[j]; picks[j] = t
		picks = picks.slice(0, d.blanks)
		picks.sort_custom(func(a, b): return a.line < b.line or (a.line == b.line and a.token.start < b.token.start))
		var key := sk + "|" + ",".join(picks.map(func(p): return "%d.%d" % [p.line, p.token.start]))
		if key == last_key and attempt < 31: continue
		return _problem(key, d, picks)
	return {}

static func _problem(key: String, d: Dictionary, picks: Array) -> Dictionary:
	var page: String = picks[0].page
	var vi: int = picks[0].variant
	var lines: Array = (source_variants(page)[vi].lines as Array).duplicate()
	var answers := []
	# Replace right to left within a line so earlier offsets stay valid.
	var order := range(picks.size())
	order.sort_custom(func(a, b): return picks[a].line > picks[b].line or (picks[a].line == picks[b].line and picks[a].token.start > picks[b].token.start))
	answers.resize(picks.size())
	for idx in order:
		var p: Dictionary = picks[idx]
		var l: String = lines[p.line]
		lines[p.line] = l.substr(0, p.token.start) + "[?%d]" % (idx + 1) + l.substr(p.token.end)
		answers[idx] = String(p.token.text)
	var at := []
	at.resize(picks.size())
	for idx in picks.size(): at[idx] = int(picks[idx].line)
	return {"key": key, "tier": d.tier, "blanks": d.blanks, "plateau": d.plateau, "page": page, "variant": vi, "lines": lines, "answers": answers,
		"at": at} # the line each blank is on

# ---------------------------------------------------------------- one blank at a time [Sir, 2026-11-30]
# For each blank, the chant says which line it is on, what is missing and why; after a right pick it shows that
# line working (what it prints, or what its box now holds: the bank's g++ run, tools/make_code_assembly_bank.py).
const WHY := {"#include": "#include, which brings a library into the program",
	"iostream": "iostream, the library that has cout in it",
	"main": "main, the place where the program starts", "return": "return, which ends main",
	"using": "using, so you can write cout instead of std::cout", "namespace": "namespace, as in using namespace std;",
	"std": "std, the name cout lives under",
	";": "a ; at the end, because every instruction ends with one",
	"{": "a { to open main's block", "}": "a } to close the block",
	"cout": "cout, which sends text to the screen", "endl": "endl, which starts a new line",
	"<<": "<<, the arrow that sends text into cout",
	"//": "//, which starts a note the computer skips", "/*": "/*, which opens a long note", "*/": "*/, which closes the long note",
	"const": "const, so the box can never change", "=": "=, which puts a value into the box",
	"int": "int, the box type for whole numbers", "double": "double, the box type for numbers with a dot",
	"float": "float, a box type for numbers with a dot", "char": "char, the box type for one letter",
	"string": "string, the box type for text", "bool": "bool, the box type for true or false",
	"auto": "auto, which lets C++ pick the box type",
	"cin": "cin, which waits for the player to type", ">>": ">>, the arrow that carries what was typed into the box"}
const DONE := {"#include": "The library is in: the program can use its tools now.",
	"iostream": "iostream is in: now cout can show text.", "main": "The computer knows where to start.",
	"return": "main ends here: the program is done.", "using": "Now cout works without std::.",
	"namespace": "Now cout works without std::.", "std": "cout is found under std.",
	";": "That instruction is finished.", "{": "main's block is open.", "}": "The block is closed: the program is whole.",
	"//": "The note is hidden from the computer.", "/*": "The long note is open.", "*/": "The long note is closed."}

## "Line 4 needs cout, which sends text to the screen." for blank n (0-based).
static func guide(problem: Dictionary, n: int) -> String:
	var ans := String(problem.answers[n])
	return "Line %d needs %s." % [int(problem.get("at", [])[n]) + 1 if n < problem.get("at", []).size() else 0, WHY.get(ans, ans)]

## The line of blank n working, once it is right: what it prints or what its box holds, in kid words.
static func line_result(problem: Dictionary, n: int) -> String:
	var at: Array = problem.get("at", [])
	if n >= at.size(): return ""
	var li := int(at[n])
	var vs := source_variants(String(problem.page))
	var res: Dictionary = (vs[int(problem.variant)] as Dictionary).get("results", {}).get(str(li), {}) if int(problem.variant) < vs.size() else {}
	if res.has("prints"): return "Line %d runs. The screen shows: %s" % [li + 1, String(res.prints).strip_edges(false, true)]
	if res.has("box"):
		var v := String(res.value)
		match String(res.get("type", "")):
			"string": v = "\"%s\"" % v if v != "" else "nothing yet (it's empty)"
			"char": v = "'%s'" % v
		return "Line %d runs. The box %s now holds %s." % [li + 1, String(res.box), v]
	return "Line %d is whole. %s" % [li + 1, DONE.get(String(problem.answers[n]), "")]

# Whitespace and surrounding quotes don't matter; code tokens are case-sensitive;
# a number may be written in any equal form (0.10 = 0.1).
static func normalise(s: String) -> String:
	var t := " ".join(s.strip_edges().split(" ", false))
	if t.length() >= 2 and ((t.begins_with("\"") and t.ends_with("\"")) or (t.begins_with("'") and t.ends_with("'"))):
		t = t.substr(1, t.length() - 2).strip_edges()
	return t

static func matches(given: String, want: String) -> bool:
	var g := normalise(given)
	if g == normalise(want): return true
	if want.is_valid_float() and g.is_valid_float(): return is_equal_approx(g.to_float(), want.to_float())
	return false

# {ok, wrong: [blank indices]}
static func check(problem: Dictionary, given: Array) -> Dictionary:
	var wrong := []
	for i in problem.answers.size():
		if i >= given.size() or not matches(String(given[i]), problem.answers[i]): wrong.append(i)
	return {"ok": wrong.is_empty(), "wrong": wrong}

# Wordle-style answering [Sir, 2026-11-14]: the player taps ready-typed tokens
# into the blanks instead of typing. The choices are the answers plus decoys:
# other tokens of the same tier (from the unlocked pages), then earlier tiers',
# then a few common pieces of syntax; CHOICES_MAX in all, each once, shuffled.
const CHOICES_MAX := 6
const CHOICE_FILLERS := [";", "{", "}", "cout", "<<", "int", "return", "endl", "=", "main"]
static func choices(problem: Dictionary, unlocked: Array, rng: RandomNumberGenerator) -> Array:
	var want: Array = []
	for a in problem.get("answers", []):
		if not String(a) in want: want.append(String(a))
	var decoys: Array = []
	for t in range(int(problem.get("tier", 1)), 0, -1):
		if not PATTERNS.has(t): continue
		var pool: Array = []
		for cnd in candidates(t, unlocked):
			var tx := String(cnd.token.text)
			if not tx in want and not tx in decoys and not tx in pool: pool.append(tx)
		_shuffle(pool, rng)
		for tx in pool:
			if want.size() + decoys.size() >= CHOICES_MAX: break
			decoys.append(tx)
		if want.size() + decoys.size() >= CHOICES_MAX: break
	for tx in CHOICE_FILLERS:
		if want.size() + decoys.size() >= CHOICES_MAX: break
		if not tx in want and not tx in decoys: decoys.append(tx)
	var out: Array = want + decoys
	_shuffle(out, rng)
	return out

static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
