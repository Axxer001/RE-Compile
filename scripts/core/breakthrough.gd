extends RefCounted
## Breakthrough Chanting [Sir, 2026-11-30; docs/plan-breakthrough-chanting.md]: written-code locks on portals.
## Pure data and rules (no nodes): which portals are locked this life, the problem each one shows, and the check
## of a typed program. main.gd holds one per life and wires the HUD, the [F] key, the damage and the pulse.
##
## §1 Locks: chunk 5's portal to the Boss Node always; the other main-line portals by depth (out of main chunk 1
##    0%, 2->3 15%, 3->4 25%, 4->5 35%), never two in a row before the Boss Node. Side and way-back portals never.
##    The field's Training Field portal is locked on every respawn (Sir's test hook), owned pages only.
## §2 A life's seed rolls the locks and every problem; within a life a portal's problem is fixed.
## §3 Topics: a problem covers 2-5 pages; at least one owned; the rest owned, or unowned but on this map, at the
##    depth's odds (the table below).
## §5 The check: the interpreter runs the program; the problem's variables (names, types, values), then the exact
##    output; then the hidden value sets, so a hardcoded output fails.

const Interp = preload("res://scripts/core/cpp_interpreter.gd")
const BANK_PATH := "res://data/puzzles/breakthrough.json"
const LOCK_CHANCE := {2: 0.15, 3: 0.25, 4: 0.35} # by the main-line index the portal leaves (1 -> 2 never locks)
const TOPICS := { # depth band: [P(2 topics), P(3), P(4), P(5)], P(each topic is an unowned page on this map)
	"2-3": {"k": [0.7, 0.3, 0.0, 0.0], "unowned": 0.0},
	"4": {"k": [0.4, 0.4, 0.2, 0.0], "unowned": 0.1},
	"5": {"k": [0.2, 0.4, 0.3, 0.1], "unowned": 0.2},
	"boss": {"k": [0.0, 0.3, 0.4, 0.3], "unowned": 0.35},
	"training": {"k": [0.7, 0.3, 0.0, 0.0], "unowned": 0.0},
}
const TRAINING := "training"
const DAMAGE_PCT := 0.2           # §6 a wrong answer: 20% of max HP
const COUNTDOWN_S := 10.0         # §7 the HUD's countdown starts this long before the cooldown ends
const PULSE_AT_S := 1.0           # §7 ... and at this long the player is forced out

static var _bank := {}

static func bank() -> Dictionary:
	if _bank.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(BANK_PATH))
		if parsed is Dictionary: _bank = parsed
		else: push_error("%s: not valid JSON" % BANK_PATH)
	return _bank

static func problem_by_id(id: String) -> Dictionary:
	for p in bank().get("problems", []):
		if String(p.id) == id: return p
	return {}

var seed_value := 0
var owned: Array = []             # page ids the player has (unlocked)
var on_map: Array = []            # page ids still to find that lie on this life's map
var locks := {}                   # key -> {band, problem (id), open}
var failures := 0                 # wrong answers this life (tests)

## A new life: the locks on this route's main line (and the Training Field), each with its problem.
func reset(seed_in: int, main_line_ids: Array, owned_in: Array, on_map_in: Array) -> void:
	seed_value = seed_in
	owned = owned_in.duplicate()
	on_map = on_map_in.filter(func(p): return not p in owned_in)
	locks.clear()
	failures = 0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "locks"])
	var prev_locked := false
	for k in range(1, main_line_ids.size() - 1): # the portal from line[k] to line[k + 1]
		var to_boss: bool = k + 1 == main_line_ids.size() - 1
		var chance: float = 1.0 if to_boss else float(LOCK_CHANCE.get(k, 0.0))
		var roll := rng.randf()
		var locked: bool = to_boss or (not prev_locked and roll < chance)
		if locked: _lock(key(int(main_line_ids[k]), int(main_line_ids[k + 1])), "boss" if to_boss else band_of(k + 1))
		prev_locked = locked and not to_boss
	# The Training Field's portal is sealed only in the tutorial's Part 3 [Sir, 2026-12-01]: main calls lock_training.

## The Training Field portal's seal: the tutorial's Part 3 lesson only [plan-tutorial §5].
func lock_training() -> void:
	_lock(TRAINING, TRAINING)

## The depth band of a main-line portal into line index `depth`.
static func band_of(depth: int) -> String:
	if depth <= 3: return "2-3"
	return "4" if depth == 4 else "5"

static func key(from_id: int, to_id: int) -> String:
	return "m:%d>%d" % [from_id, to_id]

func _lock(k: String, band: String) -> void:
	locks[k] = {"band": band, "problem": pick(band, hash([seed_value, k])), "open": false}

func locked(k: String) -> bool:
	return locks.has(k) and not bool(locks[k].open)

func problem(k: String) -> Dictionary:
	return problem_by_id(String(locks[k].problem)) if locks.has(k) else {}

func unlock(k: String) -> void:
	if locks.has(k): locks[k].open = true

## A problem for `band`, seeded: weighted by the band's topic count and unowned odds; every page owned or on the
## map, at least one owned (the Training Field: owned only).
func pick(band: String, seed_in: int) -> String:
	var rule: Dictionary = TOPICS.get(band, TOPICS["2-3"])
	var pu: float = float(rule.unowned)
	var weights: Array = []
	var ids: Array = []
	for p in bank().get("problems", []):
		var pages: Array = p.pages
		var n: int = pages.size()
		if n < 2 or n > 5: continue
		var w: float = float(rule.k[n - 2])
		var owned_n := 0
		for pg in pages:
			if pg in owned:
				owned_n += 1
				w *= 1.0 - pu if pu > 0.0 else 1.0
			elif pg in on_map and band != TRAINING and pu > 0.0: w *= pu
			else: w = 0.0
		if owned_n == 0: w = 0.0
		if w > 0.0 and band != TRAINING and String(p.band) != band: w *= 0.15 # the band's own problems first
		if w > 0.0:
			weights.append(w)
			ids.append(String(p.id))
	if ids.is_empty(): # nothing fits the odds (an unusual collection): any problem whose pages are all owned
		for p in bank().get("problems", []):
			if (p.pages as Array).all(func(pg): return pg in owned):
				weights.append(1.0)
				ids.append(String(p.id))
	if ids.is_empty(): return ""
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_in
	var total := 0.0
	for w in weights: total += w
	var r := rng.randf() * total
	for i in ids.size():
		r -= float(weights[i])
		if r <= 0.0: return ids[i]
	return ids.back()

## Checks a typed program against a problem: {ok, kind, message, line} (line 0: not about one line). kind "error":
## the interpreter refused it (shown in the HUD, no harm); "wrong": it runs but isn't the chant (§6: 20% HP).
static func check(p: Dictionary, source: String) -> Dictionary:
	if source.strip_edges() == "": return {"ok": false, "kind": "error", "message": "Your chant is empty. Write it between { and return 0;", "line": 0}
	var r: Dictionary = Interp.run(source)
	if not r.ok: return {"ok": false, "kind": "error", "message": "Almost! Line %d: %s" % [int(r.error.line), String(r.error.message)], "line": int(r.error.line)}
	var expected := String(p.expected).trim_suffix("\n")
	var got := String(r.output).trim_suffix("\n")
	# [Sir, 2026-11-30] a wrong chant names its FIRST failing check only, as a hint for kids; `got` and `expected`
	# go beside each other in the window when it opens again.
	for v in p.get("vars", []):
		var d: Dictionary = {}
		for x in r.decls:
			if String(x.name) == String(v.name): d = x
		var want := "%s%s %s = %s;" % ["const " if bool(v.get("const", false)) else "", v.type, v.name, show_value(v.value, String(v.type))]
		if d.is_empty(): return _wrong("The seal needs a box called %s. Make it exactly as shown in Variables: %s" % [v.name, want], got, expected)
		if String(d.type) != String(v.type):
			return _wrong("%s should be a%s %s, but yours is a%s %s. Copy it as: %s" % [v.name, "n" if String(v.type) == "int" else "", v.type, "n" if String(d.type) == "int" else "", d.type, want], got, expected, int(d.line))
		if bool(d.const) != bool(v.get("const", false)):
			return _wrong("%s %s const. Copy it as: %s" % [v.name, "should be" if bool(v.get("const", false)) else "shouldn't be", want], got, expected, int(d.line))
		if d.raw == null or not _same(d.raw, v.value, String(v.type)):
			var yours: String = "nothing" if d.raw == null else show_value(d.raw.v, "string" if String(d.raw.t) in ["string", "strlit"] else String(d.raw.t))
			return _wrong("%s should start as %s, but yours is %s." % [v.name, show_value(v.value, String(v.type)), yours], got, expected, int(d.line))
	if got != expected:
		var hint := "You printed %s, but the seal wanted %s." % [_quoted(got), _quoted(expected)]
		if expected.begins_with(got):
			var rest := expected.substr(got.length()).strip_edges()
			var named := ""
			for v in p.get("vars", []):
				var shown := _printed(v)
				if shown != "" and rest.begins_with(shown):
					named = String(v.name)
					break
			hint += (" Did you print %s?" % named) if named != "" else " Something is missing at the end."
		elif got.begins_with(expected): hint += " There's something extra at the end."
		else: hint += " Check each cout, one at a time."
		return _wrong(hint, got, expected)
	var hidden: Array = p.get("hidden", [])
	for k in hidden.size():
		var h: Dictionary = hidden[k]
		var rh: Dictionary = Interp.run(source, h)
		var want_h := String(p.hidden_expected[k]).trim_suffix("\n")
		if not rh.ok or String(rh.output).trim_suffix("\n") != want_h:
			return _wrong("Your chant only works for these exact values. Use your variables instead of typing the answer.", got, expected)
	return {"ok": true, "kind": "ok", "message": "The seal breaks.", "line": 0}

static func _wrong(hint: String, got: String, expected: String, line := 0) -> Dictionary:
	return {"ok": false, "kind": "wrong", "message": hint, "hint": hint, "got": got, "expected": expected, "line": line}

## What cout prints for a problem variable's starting value ("" when it can't be said simply).
static func _printed(v: Dictionary) -> String:
	match String(v.type):
		"string", "char": return String(v.value)
		"bool": return "1" if bool(v.value) else "0"
		"int": return str(int(float(v.value)))
		"double": return Interp.fmt_double(float(v.value))
	return ""

static func _quoted(s: String) -> String:
	return "nothing" if s == "" else "\"%s\"" % _shown(s)

static func _same(raw: Dictionary, want: Variant, type: String) -> bool:
	match type:
		"char", "string": return String(raw.v) == String(want) and raw.t in (["char"] if type == "char" else ["string", "strlit"])
		"bool": return raw.t == "bool" and bool(raw.v) == bool(want)
	if not raw.t in ["int", "double"]: return false
	return is_equal_approx(float(raw.v), float(want))

## A value as C++ source: "Ghoul", 'K', true, 4.7.
static func show_value(v: Variant, type: String) -> String:
	match type:
		"string": return "\"%s\"" % String(v)
		"char": return "'%s'" % String(v)
		"bool": return "true" if bool(v) else "false"
		"double":
			var s := Interp.fmt_double(float(v))
			return s if s.contains(".") or s.contains("e") else s + ".0"
	var f := float(v)
	return str(int(f)) if f == roundf(f) else Interp.fmt_double(f)

static func _values(h: Dictionary, p: Dictionary) -> String:
	var parts: Array = []
	for v in p.get("vars", []):
		if h.has(v.name): parts.append("%s = %s" % [v.name, show_value(h[v.name], String(v.type))])
	return ", ".join(parts)

static func _shown(s: String) -> String:
	return s.replace("\n", "\\n")
