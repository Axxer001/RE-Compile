extends RefCounted
# Code Assembly question bank (Sir R2, handoff §10): every attempt draws a
# fresh variant on the page's topic, never the previous attempt's, shuffled so
# it never starts out solved. Banks: data/puzzles/code_assembly.json (made by
# tools/make_code_assembly_bank.py, which compiles every variant as C++ with
# g++ -fsyntax-only). One beginner C++ lesson per page [Sir, 2026-11-14].

const Validator = preload("res://scripts/core/code_order_validator.gd")
const BANK_PATH := "res://data/puzzles/code_assembly.json"

static var _bank: Dictionary = {}

static func bank() -> Dictionary:
	if _bank.is_empty():
		var f := FileAccess.open(BANK_PATH, FileAccess.READ)
		if f != null:
			var j = JSON.parse_string(f.get_as_text())
			if j is Dictionary: _bank = j
	return _bank

## What a variant's run shows on screen [Sir, 2026-12-01]: as a real terminal, with what the player types echoed where
## cin reads it and the Enter's new line ("terminal", made by the bank tool), else its plain output.
static func screen(variant: Dictionary) -> String:
	return String(variant.get("terminal", variant.get("output", "")))

static func variants(page_id: String) -> Array:
	return bank().get(page_id, {}).get("variants", [])

static func topic(page_id: String) -> String:
	return String(bank().get(page_id, {}).get("topic", ""))

# [Sir, 2026-11-30] Each piece carries a short rule above it, in kid words: what that kind of line does. Read
# from the line itself (the first rule that fits), so every bank variant gets them without new data.
static func rule(line: String) -> String:
	var t := line.strip_edges()
	if t == "": return ""
	if t.begins_with("//") or t.begins_with("/*"): return "a comment: a note for people; the computer skips it"
	if t == "#include <iostream>": return "brings in iostream, so cout can show text"
	if t == "#include <string>": return "brings in string, for boxes that hold text"
	if t.begins_with("#include"): return "brings in a library of ready-made tools"
	if t == "using namespace std;": return "lets you write cout instead of std::cout"
	if t.begins_with("int main()"): return "the program starts running here"
	if t.begins_with("return 0;"): return "main is done: everything went well"
	if t == "}": return "closes the block that { opened"
	if t.begins_with("if ("): return "if: runs the part inside { } only when the check is true"
	if t.contains("cin >>"): return "cin waits for the player to type, then fills the box"
	if t.begins_with("const "): return "const: a box that can never change"
	var decl := RegEx.create_from_string("^(int|double|char|string|bool)\\s+[A-Za-z_]\\w*\\s*(=|;)")
	var m := decl.search(t)
	if m != null:
		match m.get_string(1):
			"int": return "makes a box for a whole number"
			"double": return "makes a box for a number with a dot"
			"char": return "makes a box for one letter, in single quotes"
			"string": return "makes a box for text, in double quotes"
			"bool": return "makes a box for true or false"
	if t == "cout << boolalpha;": return "boolalpha makes cout write true or false, not 1 or 0" # [Sir, 2026-12-01]
	if t.begins_with("cout"): return "cout sends text to the screen" + ("; endl starts a new line" if t.contains("endl") else "")
	if RegEx.create_from_string("^[A-Za-z_]\\w*\\s*=").search(t) != null: return "puts a new value in the box"
	return ""

# The variant shown on the unlocked page: the Tech Spec block (variant 0).
static func shown(page_id: String) -> Dictionary:
	var v := variants(page_id)
	return v[0] if not v.is_empty() else {}

# A new attempt: {page, index, variant, order} with an order that is not already solved. [Sir, 2026-12-01] a page has
# one fixed puzzle (index 0); `avoid` is the order shown before, never dealt again when another exists.
static func draw(page_id: String, rng: RandomNumberGenerator, last_index := -1, avoid: Array = []) -> Dictionary:
	var vs := variants(page_id)
	if vs.is_empty(): return {}
	var idx := rng.randi_range(0, vs.size() - 1)
	if vs.size() > 1:
		while idx == last_index: idx = rng.randi_range(0, vs.size() - 1)
	var v: Dictionary = vs[idx]
	return {"page": page_id, "index": idx, "variant": v, "order": shuffled(v, rng, avoid)}

static func shuffled(v: Dictionary, rng: RandomNumberGenerator, avoid: Array = []) -> Array:
	var n: int = (v.lines as Array).size()
	var order := range(n)
	for attempt in 64:
		for i in range(n - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var t = order[i]; order[i] = order[j]; order[j] = t
		if not Validator.check(v, order).ok and order != avoid: return order
	# Fallback (never needed for n >= 2): reverse is never solved unless all swappable.
	order = range(n)
	order.reverse()
	return order
