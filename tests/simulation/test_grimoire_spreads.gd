extends RefCounted
## The Grimoire's spreads for kids [Sir, 2026-11-30]: every page's left ("the spell") and right ("the code inside")
## content is complete and kid-sized (1-3 sentences with one bold idea, at most 3 chips, an example); its code is
## taught-only (one value per cout, no << chaining, no endl, no arithmetic: the Breakthrough whitelist, plus the CIN
## page's own cin); what the "Screen shows" box says is what the program prints; and neither page, nor the "More"
## view, overflows (nothing scrolls).

const PageLibrary = preload("res://scripts/core/page_library.gd")
const Interp = preload("res://scripts/core/cpp_interpreter.gd")
const DT := 1.0 / 60.0
const NAME := "[A-Za-z_]\\w*"
const LIT := "(?:-?\\d+(?:\\.\\d+)?|\"[^\"\\\\]*\"|'[^'\\\\]'|true|false)"

## The taught constructs, as the bank's gate (tools/make_breakthrough_bank.py untaught()), plus cin and an empty
## declaration (the CIN page teaches both).
static func taught_patterns() -> Array:
	var value := "(?:%s|%s\\.length\\(\\)|%s)" % [LIT, NAME, NAME]
	var expr := "(?:%s|!%s|%s\\s*==\\s*%s)" % [value, NAME, value, value]
	var out: Array = []
	for p in ["#include <(iostream|string)>", "using namespace std;", "int main\\(\\) \\{", "return 0;", "\\}",
			"(const )?(int|double|char|string|bool) %s = %s;" % [NAME, expr], "%s = %s;" % [NAME, expr], "cout << %s;" % value,
			"(int|double|char|string|bool) %s;" % NAME, "cin >> %s;" % NAME]:
		var re := RegEx.new()
		re.compile("^" + p + "$")
		out.append(re)
	return out

static func taught(line: String, pats: Array) -> bool:
	var code := line.split("//")[0].strip_edges()
	if code == "": return true
	for re in pats:
		if (re as RegEx).search(code) != null: return true
	return false

static func run(check: Callable, c: Node3D) -> void:
	var s = c.session
	var tree: SceneTree = c.get_tree()
	# ---- the content: complete, kid-sized, taught-only, and the screen box is right ----
	var pats := taught_patterns()
	var bad := []
	var untaught := []
	var wrong_screen := []
	for id in PageLibrary.E_IDS:
		var k: Dictionary = PageLibrary.KID.get(id, {})
		var say := String(k.get("say", ""))
		var sentences := say.count(". ") + say.count("! ") + 1
		if k.is_empty() or say.count("**") != 2 or sentences > 3 or (k.get("chips", []) as Array).size() > 3 or (k.get("chips", []) as Array).is_empty() or String(k.get("example", "")) == "" or String(k.get("heading", "")) == "" or String(k.get("sentence", "")) == "" or (k.get("lines", []) as Array).is_empty() or String(k.get("screen", "")) == "":
			bad.append(id)
		var lines: Array = k.get("lines", [])
		for l in lines:
			if not taught(String(l[0]), pats): untaught.append("%s: %s" % [id, l[0]])
		if id == "scorch_and_burn": continue # cin needs the player's typing: its box says so in words
		var body := "\n".join(PackedStringArray(lines.map(func(l): return String(l[0]))))
		var src := body if bool(k.get("full", false)) else "#include <iostream>\n#include <string>\nusing namespace std;\nint main() {\n" + body + "\nreturn 0;\n}"
		if bool(k.get("full", false)): src = "#include <iostream>\nusing namespace std;\n" + body
		var r: Dictionary = Interp.run(src)
		if not r.ok or String(r.output) != String(k.screen): wrong_screen.append("%s: %s" % [id, str(r.error) if not r.ok else r.output])
	check.call(bad.is_empty(), "every page's spread is written for kids: 1-3 sentences with one bold idea, 1-3 chips, an example, a heading, a sentence, the lines, the screen (%s)" % str(bad))
	check.call(untaught.is_empty(), "every page's code is taught-only: one value per cout, no << chaining, no endl, no arithmetic (%s)" % str(untaught))
	check.call(wrong_screen.is_empty(), "each page's \"Screen shows\" is what its code prints (%s)" % str(wrong_screen))
	var old_bad := []
	for id in PageLibrary.E_IDS:
		var code: Array = PageLibrary.E[id].code
		for l in code: if String(l).contains("endl") or String(l).count("<<") > 1: old_bad.append(id)
	check.call(old_bad.is_empty(), "no page example uses endl or << chaining (%s)" % str(old_bad))
	# ---- the spreads in the book: both pages and "More" fit, nothing scrolls ----
	s.meta.reset()
	s.restart()
	await tree.physics_frame
	for id in PageLibrary.IDS:
		s.grimoire.find(id)
		s.meta.unlock(id)
	var gp: CanvasLayer = c.grimoire_panel
	if gp.view != null:
		for i in int(gp.view.CLOSE_TOTAL_S / DT) + 2: gp.view.step(DT) # an earlier test's close finishes
	var opened_here: bool = not gp.visible
	if opened_here: s.handle_action("grimoire")
	for i in 240:
		gp.view.step(DT)
		if gp.view.mode == "view": break
	var v: Node = gp.view
	var over := []
	var scrolls := 0
	var seen := 0
	for id in PageLibrary.E_IDS:
		gp.select_page(id)
		v.flip = {}
		v.rebuild()
		for more in [false, true]:
			if more: v.toggle_more()
			await tree.process_frame
			await tree.process_frame
			for side in [v.left_vp, v.right_vp]:
				var root: Control = (side as SubViewport).get_child(0)
				var body: Control = root.get_child(0) if root.get_child_count() > 0 else null
				if body == null: continue
				seen += 1
				scrolls += root.find_children("*", "ScrollContainer", true, false).size()
				var need := body.get_combined_minimum_size().y
				if need > body.size.y + 1.0: over.append("%s%s %s: %.0f > %.0f" % [id, " (More)" if more else "", "left" if side == v.left_vp else "right", need, body.size.y])
			if more: v.toggle_more()
	check.call(seen == PageLibrary.E_IDS.size() * 4 and over.is_empty() and scrolls == 0, "all %d spreads and their More views fit their pages, none scrolls (%s)" % [PageLibrary.E_IDS.size(), str(over)])
	gp.select_page("string_curse_of_ra")
	v.flip = {}
	v.rebuild()
	await tree.process_frame
	var lp: Node = v.left_vp
	var rp: Node = v.right_vp
	var chips: Node = lp.find_child("Chips", true, false)
	check.call(lp.find_child("Title", true, false) != null and lp.find_child("Picture", true, false) != null and chips != null and chips.get_child_count() == 3 and rp.find_child("HiddenMain", true, false) != null and rp.find_child("Callouts", true, false).get_child_count() == 2 and String((rp.find_child("ScreenText", true, false) as Label).text) == "12" and rp.find_child("MoreToggle", true, false) == null and rp.find_child("FullRules", true, false) != null and lp.find_child("ToContents", true, false) != null and lp.find_child("PrevPage", true, false) != null and rp.find_child("NextPage", true, false) != null, "STRING's spread: the spell (title, picture, 3 chips) and the code inside (the hidden main, 2 callouts, \"Screen shows: 12\", More)")
	gp.show_contents()
	if opened_here: s.handle_action("grimoire") # closing, as test_book_card left it (the next test opens from there)
