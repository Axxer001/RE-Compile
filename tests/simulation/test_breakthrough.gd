extends RefCounted
## Breakthrough Chanting [Sir, 2026-11-30; docs/plan-breakthrough-chanting.md]:
##   the g++ gate (every bank solution, hidden set and wrong program: the interpreter agrees with g++), the beginner
##   messages, the check (variables, output, hidden values), the lock odds (never two in a row), the topic rules,
##   the per-life re-roll, a main-line portal's seal (the Training Field's is the tutorial's Part 3 only [Sir,
##   2026-12-01]), a wrong chant's 20%, a death from it, and
##   the cooldown's countdown and pulse into the 3 m fog.

const PortalWait = preload("res://tests/simulation/portal_wait.gd") # portals build before [F] works [Sir, 2026-12-01]
const Interp = preload("res://scripts/core/cpp_interpreter.gd")
const Breakthrough = preload("res://scripts/core/breakthrough.gd")
const DT := 1.0 / 60.0
const START := ["main_function", "cout_revelation", "scorch_and_burn", "int_initialized_blast", "bool_barrier"]
const MAP := ["variable_medical_reserve", "double_initialized_strike", "char_rune_amplification", "string_curse_of_ra", "const_life_drain"]

static func steps(c: Node3D, seconds: float) -> void:
	for i in int(round(seconds / DT)): c.session.step(DT)

static func put(c: Node3D, at: Vector3) -> void:
	at.y = c.map1.height_at(Vector2(at.x, at.z))
	c.player.global_position = at + Vector3(0, 0.05, 0)
	c.player.velocity = Vector3.ZERO
	c.fall_speed = 0.0

static func run_rules(check: Callable) -> void:
	# ---- the build gate: the interpreter against g++ on the whole bank ----
	var b: Dictionary = Breakthrough.bank()
	var problems: Array = b.get("problems", [])
	var bands := {}
	for p in problems: bands[p.band] = int(bands.get(p.band, 0)) + 1
	check.call(problems.size() >= 36 and bands.size() == 4 and (bands.values() as Array).all(func(n): return int(n) >= 8), "the bank: %d problems, about 10 per depth band (%s), generated with %s" % [problems.size(), str(bands), String(b.get("gpp", "?"))])
	var bad: Array = []
	for p in problems:
		var r: Dictionary = Interp.run(String(p.solution))
		if not r.ok or String(r.output) != String(p.expected): bad.append("%s: %s" % [p.id, str(r.get("error", {})) if not r.ok else "printed %s, g++ %s" % [r.output, p.expected]])
		for k in (p.hidden as Array).size():
			var rh: Dictionary = Interp.run(String(p.solution), p.hidden[k])
			if not rh.ok or String(rh.output) != String(p.hidden_expected[k]): bad.append("%s hidden %d: %s vs g++ %s" % [p.id, k, rh.output, p.hidden_expected[k]])
		var ck: Dictionary = Breakthrough.check(p, String(p.solution))
		if not ck.ok: bad.append("%s: its own solution fails the check: %s" % [p.id, ck.message])
	check.call(bad.is_empty(), "gate: every reference solution and hidden set prints exactly what g++ printed, and passes the check (%s)" % str(bad.slice(0, 3)))
	var wrong_bad: Array = []
	var compiled := 0
	for w in b.get("wrong", []):
		var r: Dictionary = Interp.run(String(w.source))
		if bool(w.gpp_ok): compiled += 1
		if r.ok != bool(w.gpp_ok) or (r.ok and String(r.output) != String(w.gpp_output)):
			wrong_bad.append("%s -> interpreter %s / g++ %s" % [String(w.source).split("\n").slice(3, 5), (r.output if r.ok else r.error.message), ("ok " + String(w.gpp_output)) if w.gpp_ok else "error"])
	check.call(wrong_bad.is_empty() and (b.get("wrong", []) as Array).size() >= 25, "gate: on %d wrong and edge programs (%d compile) the interpreter's verdict and output match g++ -Wall -Werror (%s)" % [(b.get("wrong", []) as Array).size(), compiled, str(wrong_bad.slice(0, 2))])
	# ---- beginner messages: the line and plain words ----
	var H := "#include <iostream>\nusing namespace std;\nint main() {\n"
	var semi: Dictionary = Interp.run(H + "  int beams = 4\n  cout << beams;\n  return 0;\n}")
	var typo: Dictionary = Interp.run(H + "  int beams = 4;\n  cout << beam;\n  return 0;\n}")
	var quote: Dictionary = Interp.run(H + "  char rune = \"K\";\n  cout << rune;\n  return 0;\n}")
	check.call(not semi.ok and int(semi.error.line) == 4 and String(semi.error.message).contains(";") and not typo.ok and int(typo.error.line) == 5 and String(typo.error.message).contains("Did you mean 'beams'") and not quote.ok and String(quote.error.message).contains("single quotes"), "errors point at the line in beginner words (%s | %s | %s)" % [semi.error.message, typo.error.message, quote.error.message])
	# ---- the check: the sample problem (§9) ----
	var p: Dictionary = Breakthrough.problem_by_id("second_seal")
	var sol := String(p.solution)
	check.call(String(p.expected) == "12 4 K" and (p.hidden_expected as Array).has("13 2 M"), "the plan's sample: Forest Ghoul, 4.7, 'K' prints 12 4 K; the hidden Kostas Mortus, 2.9, 'M' prints 13 2 M")
	var hard := sol.replace("cout << foe.length();\n  cout << \" \";\n  cout << beams;\n  cout << \" \";\n  cout << rune;", "cout << foe.length() << \" \" << beams << \" \" << rune;")
	var chained: Dictionary = Breakthrough.check(p, hard)
	var cheat := "#include <iostream>\n#include <string>\nusing namespace std;\nint main() {\n  string foe = \"Forest Ghoul\";\n  int beams = 4.7;\n  char rune = 'K';\n  cout << \"12 4 K\";\n  cout << foe << beams << rune;\n  return 0;\n}"
	var cheat_r: Dictionary = Breakthrough.check(p, cheat)
	var fixed := "#include <iostream>\nusing namespace std;\nint main() {\n  cout << \"12 4 K\";\n  return 0;\n}"
	var fixed_r: Dictionary = Breakthrough.check(p, fixed)
	var other := sol.replace("int beams = 4.7;", "int beams = 4;")
	var other_r: Dictionary = Breakthrough.check(p, other)
	var empty_r: Dictionary = Breakthrough.check(p, "  ")
	check.call(chained.ok, "a right program written another way (one chained cout) passes")
	check.call(not fixed_r.ok and fixed_r.kind == "wrong" and String(fixed_r.message).contains("foe") and not other_r.ok and other_r.kind == "wrong" and String(other_r.message).contains("4.7") and not cheat_r.ok and cheat_r.kind == "wrong", "wrong: a missing variable, another starting value (%s), a hardcoded output" % other_r.message)
	var hard_print := sol.replace("cout << foe.length();", "cout << foe.length() * 0 + 12;")
	var hp_r: Dictionary = Breakthrough.check(p, hard_print)
	check.call(not hp_r.ok and String(hp_r.message).contains("only works") and empty_r.kind == "error", "the hidden values catch a printed number in place of the variable (%s); an empty chant is an error, not a wrong answer" % hp_r.message)
	# ---- kid hints [Sir, 2026-11-30]: a wrong chant names its FIRST failing check only ----
	var short := sol.replace("cout << rune;", "rune = rune;") # rune is used, but never printed
	var short_r: Dictionary = Breakthrough.check(p, short)
	var low := sol.replace("int beams = 4.7;", "int beams = 4.2;")
	var low_r: Dictionary = Breakthrough.check(p, low)
	check.call(not short_r.ok and String(short_r.hint).contains("Did you print rune?") and String(short_r.got) == "12 4 " and String(short_r.expected) == "12 4 K", "a missing value: \"%s\"" % short_r.get("hint", ""))
	check.call(not low_r.ok and String(low_r.hint) == "beams should start as 4.7, but yours is 4.2.", "a different starting value: \"%s\"" % low_r.get("hint", ""))
	var semi_r: Dictionary = Breakthrough.check(p, sol.replace("cout << beams;", "cout << beams"))
	check.call(semi_r.kind == "error" and String(semi_r.message).begins_with("Almost! Line") and String(semi_r.message).contains("Every C++ instruction ends with one"), "an interpreter error, in kind words: \"%s\"" % semi_r.message)
	# ---- the kid-level text: a story, numbered steps, a Remember page, a Don't forget, for all 39 ----
	var text_bad := []
	for q in problems:
		var task: Array = q.get("task", [])
		var steps: int = task.filter(func(l): return String(l).substr(0, 3).contains(".") and String(l)[0].is_valid_int()).size()
		var rem: Dictionary = q.get("remember", {})
		if task.size() < 3 or steps < 1 or not String(rem.get("text", "")).begins_with("Remember: your ") or not String(q.get("warn", "")).begins_with("Don't forget") or (q.pages as Array).has("scorch_and_burn"): text_bad.append(q.id)
	check.call(text_bad.is_empty(), "every problem's text is written for kids: a story, numbered steps, a Remember page, a Don't forget (%s)" % str(text_bad))
	# ---- locks: odds by depth, never two in a row, the Boss Node always ----
	var line := [0, 1, 2, 3, 4, 5, 6]
	var n := 3000
	var count := {}
	var streaks := 0
	var total := 0
	for sd in n:
		var ch := Breakthrough.new()
		ch.reset(sd * 7919 + 13, line, START, MAP)
		var prev := false
		for k in range(1, 6):
			var key := Breakthrough.key(k, k + 1)
			var on: bool = ch.locks.has(key)
			if on:
				count[k] = int(count.get(k, 0)) + 1
				total += 1
				if prev and k + 1 < 6: streaks += 1
			prev = on
	var f := func(k: int) -> float: return float(count.get(k, 0)) / n
	check.call(f.call(1) == 0.0 and absf(f.call(2) - 0.15) < 0.025 and f.call(5) == 1.0 and streaks == 0, "locks: out of chunk 1 never, 2->3 %.0f%% (15%%), the Boss Node's always, never two main-line locks in a row" % (f.call(2) * 100.0))
	check.call(f.call(3) < 0.25 and f.call(3) > 0.15 and f.call(4) < 0.35 and f.call(4) > 0.22, "3->4 %.0f%% and 4->5 %.0f%%: 25%% and 35%%, less the rolls a lock just before forbids" % [f.call(3) * 100.0, f.call(4) * 100.0])
	check.call(absf(float(total) / n - 1.6) < 0.25, "a life holds %.2f chants on average (about 1.6)" % (float(total) / n))
	# ---- topics: every page owned or on the map, at least one owned; depth 2-3 and the Training Field owned only ----
	var topic_bad := []
	var unowned_seen := 0
	for sd in 400:
		var ch2 := Breakthrough.new()
		ch2.reset(sd * 31 + 5, line, START, MAP)
		for key in ch2.locks:
			var pr: Dictionary = ch2.problem(key)
			var pages: Array = pr.pages
			var owned_n: int = pages.filter(func(pg): return pg in START).size()
			if owned_n == 0 or not pages.all(func(pg): return pg in START or pg in MAP): topic_bad.append(pr.id)
			if String(ch2.locks[key].band) in ["2-3", "training"] and owned_n != pages.size(): topic_bad.append("%s in %s" % [pr.id, ch2.locks[key].band])
			if owned_n < pages.size(): unowned_seen += 1
	check.call(topic_bad.is_empty() and unowned_seen > 0, "topics: every page owned or on this map, at least one owned; depth 2-3 and the Training Field only owned pages; deeper locks bring unowned ones (%d seen) (%s)" % [unowned_seen, str(topic_bad.slice(0, 3))])
	# ---- a life's seed: the same life, the same problems; a new life re-rolls ----
	var a1 := Breakthrough.new()
	a1.reset(4242, line, START, MAP)
	var a2 := Breakthrough.new()
	a2.reset(4242, line, START, MAP)
	var differs := false
	for sd in range(1, 6):
		var b1 := Breakthrough.new()
		b1.reset(4242 + sd, line, START, MAP)
		if str(b1.locks) != str(a1.locks): differs = true
	check.call(str(a1.locks) == str(a2.locks) and differs, "one life's seed gives the same locks and problems (retries show the same problem); another life's re-rolls them")

static func run(check: Callable, c: Node3D) -> void:
	run_rules(check)
	var s = c.session
	var tree: SceneTree = c.get_tree()
	s.meta.reset()
	c.fixed_map_seed = 8181
	s.restart()
	await tree.physics_frame
	var p: CharacterBody3D = c.player
	# [Sir, 2026-12-01] the Training Field's portal is sealed in the tutorial's Part 3 only: never on a respawn.
	check.call(not c.chant_sealed("training") and c.chant_target().is_empty(), "a respawn: the Training Field's portal is never sealed (only the tutorial's Part 3 seals it)")
	# ---- the fixture: a sealed main-line portal (main chunk 2's, its fight cleared), owned pages only ----
	var t0: RefCounted = c.route
	var line0: Array = t0.main_line()
	var a2: int = int(line0[2].id)
	var a3: int = int(line0[3].id)
	var mkey := Breakthrough.key(a2, a3)
	t0.clear_chunk(a2)
	c._m1_arrive(a2)
	await tree.physics_frame
	steps(c, 0.1)
	t0.node(a2).cooldown_left = 600.0 # a long calm: the window stays open while it is checked
	c.chant._lock(mkey, "2-3")
	var prob: Dictionary = c.chant.problem(mkey)
	var mp0: Node3D = c.map1.main_portal()
	var front0: Vector3 = mp0.global_transform.basis.z
	front0.y = 0.0
	front0 = front0.normalized()
	check.call(c.chant_sealed(mkey) and not prob.is_empty() and (prob.pages as Array).all(func(pg): return pg in s.meta.unlocked), "a sealed main-line portal: its chant uses owned pages only (%s)" % prob.get("id", "?"))
	put(c, mp0.global_position + front0 * 2.2)
	await PortalWait.ready_all(c)
	c.try_interact(false)
	var r_sealed: String = c.try_interact(true)
	c.try_interact(false)
	check.call(not c.portal_entry.active() and r_sealed == "chant", "sealed, [F] at it doesn't go through: it opens the chant")
	c.chant_hud.close()
	c._chant_close()
	put(c, mp0.global_position + front0 * 5.4) # at its barrier's edge (5 m)
	await PortalWait.ready_all(c)
	c.session.step(DT)
	c.publish(0.0)
	check.call(c.target_in_view().kind == "chant" and c.hud.prompt.text == "F  Break the seal", "near it, the HUD offers \"F  Break the seal\"")
	c.try_interact(false)
	var opened: String = c.try_interact(true)
	c.try_interact(false)
	var hud: CanvasLayer = c.chant_hud
	var before_pos: Vector3 = p.global_position
	steps(c, 0.3)
	check.call(opened == "chant" and hud.is_open() and hud.editor.text == hud.SKELETON and hud.editor.get_caret_line() == 5 and s.input.overlay == "breakthrough" and not s.paused() and s.run.time > 0.0, "[F]: the chant's window, the skeleton written for you, the caret inside main; the world runs on (not paused)")
	hud.editor.select_all()
	hud.editor.delete_selection()
	await tree.process_frame # (text_changed comes deferred: the guard runs then)
	await tree.process_frame
	var kept: bool = hud.editor.text == hud.SKELETON
	hud.editor.set_caret_line(4)
	hud.editor.set_caret_column(3)
	hud.editor.insert_text_at_caret("x")
	await tree.process_frame
	await tree.process_frame
	var kept2: bool = hud.editor.text == hud.SKELETON
	hud.editor.set_caret_line(5)
	hud.editor.set_caret_column(2)
	hud.editor.insert_text_at_caret("cout << 5;\n  cout << 6;")
	await tree.process_frame
	await tree.process_frame
	check.call(kept and kept2 and hud.editor.text.contains("int main() {\n  cout << 5;\n  cout << 6;\n  return 0;\n}") and hud.skeleton_line(0) and not hud.skeleton_line(5), "the skeleton can't be deleted or typed into; any number of lines go between { and return 0; (%s %s | %s)" % [kept, kept2, hud.editor.text.c_escape()])
	var body_lines: PackedStringArray = []
	var inside := false
	for ln in String(prob.solution).split("\n"):
		if ln == "  return 0;": inside = false
		if inside: body_lines.append(ln)
		if ln == "int main() {": inside = true
	var body_only: String = hud.SKELETON.replace("int main() {\n  \n", "int main() {\n" + "\n".join(body_lines) + "\n")
	check.call(Breakthrough.check(prob, body_only).ok, "an answer typed only between { and return 0; passes")
	check.call(String(hud.remember_label.text).begins_with("Remember: your ") and String(hud.warn_label.text).begins_with("Don't forget") and not hud.example_label.get_parent().visible, "the left column: a Remember page and a Don't forget line; the example code folded")
	hud.toggle_example()
	check.call(hud.example_label.get_parent().visible and hud.example_label.text.begins_with("// inside main()"), "Example code opens to that page's taught lines")
	hud.toggle_example()
	hud.editor.text = hud.SKELETON
	var intent: Dictionary = s.input.sample()
	check.call(intent.move == Vector2.ZERO and not bool(intent.get("interact", false)) and not s.input.look_enabled() and p.global_position.distance_to(before_pos) < 0.05, "while it's open: no movement, F or spells, the camera still")
	# an interpreter error stays in the window, no harm
	var hp0: float = p.health.hp
	hud.submitted.emit("int main() {\n  cout << 5\n}")
	check.call(hud.is_open() and String(hud.result_label.text).contains("Line") and is_equal_approx(p.health.hp, hp0), "an error: the window stays, the line and a beginner message under the editor (%s)" % hud.result_label.text)
	# a wrong chant: closed, 20% of max HP
	var wrong := "#include <iostream>\nusing namespace std;\nint main() {\n  cout << \"no\";\n  return 0;\n}"
	hud.submitted.emit(wrong)
	c.session.step(DT)
	check.call(not hud.is_open() and absf((hp0 - p.health.hp) - 0.2 * p.health.max_hp) < 1.0 and c.chant_sealed(mkey) and s.input.look_enabled(), "a wrong chant: the window closes, the player loses 20%% of max HP (%.0f), still sealed" % (hp0 - p.health.hp))
	# the right one: the seal breaks; walking in enters the Training Field as usual
	c.try_interact(false)
	c.try_interact(true)
	c.try_interact(false)
	check.call(hud.is_open() and hud.editor.text == wrong and hud.last_box.visible and String(hud.last_label.text).contains("Your output:") and String(hud.last_label.text).contains("Expected output:"), "a retry shows the same problem, with what was typed, and last time's output beside the expected one")
	hud.submitted.emit(String(prob.solution))
	c.session.step(DT)
	check.call(not hud.is_open() and not c.chant_sealed(mkey), "the right chant: the seal breaks")
	put(c, mp0.global_position + front0 * 2.2)
	await PortalWait.ready_all(c)
	c.try_interact(false)
	var r_in: String = c.try_interact(true)
	c.try_interact(false)
	check.call(r_in == "portal" and c.portal_entry.active(), "then [F] at it goes through as usual")
	var g0 := 0
	while c.portal_entry.active() and g0 < 240:
		c.session.step(DT)
		g0 += 1
	# ---- a wrong chant at 20% HP or less: the normal death fall ----
	t0.clear_chunk(a2)
	c._m1_arrive(a2)
	await tree.physics_frame
	steps(c, 0.1)
	t0.node(a2).cooldown_left = 600.0
	c.chant._lock(mkey, "2-3")
	mp0 = c.map1.main_portal()
	put(c, mp0.global_position + front0 * 5.4)
	c.session.step(DT)
	await PortalWait.ready_all(c) # built, and its seal deployed (it began on that step)
	c.try_interact(false)
	c.try_interact(true)
	c.try_interact(false)
	p.health.hp = p.health.max_hp * 0.15
	c.espells.extra_hp = 0.0
	hud.submitted.emit(wrong)
	c.session.step(DT)
	check.call(p.health.dead and c.death_fall.active(), "a wrong chant at 15% HP: the player dies, the death fall plays")
	c.death_fall.finish()
	if p.health.dead: s.restart()
	await tree.physics_frame
	# ---- the cooldown: the countdown from 10 s, the pulse at 1 s, the 3 m fog, the fight ----
	var t: RefCounted = c.route
	var line: Array = t.main_line()
	var c2: int = int(line[2].id)
	var c3: int = int(line[3].id)
	t.clear_chunk(c2)
	c._m1_arrive(c2)
	await tree.physics_frame
	steps(c, 0.1)
	var mp: Node3D = c.map1.main_portal()
	var key := Breakthrough.key(c2, c3)
	c.chant._lock(key, "2-3")
	steps(c, 0.05)
	var sealed_look: bool = mp != null and mp.sealed and mp.barrier.visible
	# The barrier [Sir, 2026-11-30]: walking straight at a sealed portal stops about 5 m out; [F] reaches from there.
	var front: Vector3 = mp.global_transform.basis.z
	front.y = 0.0
	front = front.normalized()
	put(c, mp.global_position + front * 12.0)
	await PortalWait.ready_all(c)
	p.yaw = mp.rotation.y
	c.session.step(DT)
	await tree.physics_frame
	for i in 240: c.simulate({"move": Vector2(0, 1)}, DT)
	var stop: float = Vector2(p.global_position.x - mp.global_position.x, p.global_position.z - mp.global_position.z).length()
	c.session.step(DT)
	c.publish(0.0)
	check.call(mp.barrier.solid() and stop > 5.0 and stop < 5.7 and c.hud.prompt.text == "F  Break the seal", "walking at a sealed portal: its barrier stops the player %.2f m out; [F] reaches from there (\"%s\")" % [stop, c.hud.prompt.text])
	var ct: Dictionary = c.target_in_view()
	check.call(sealed_look and ct.kind == "chant" and String(ct.target.key) == key and String(ct.target.depth) == "Depth 3", "a sealed main-line portal: chant-blue rings, [F] opens its chant (%s)" % str(ct.get("target", {}).get("depth", "?")))
	c.try_interact(false)
	c.try_interact(true)
	c.try_interact(false)
	t.node(c2).cooldown_left = 10.6
	steps(c, 0.3)
	var no_count: bool = not hud.countdown_label.visible
	steps(c, 0.5)
	var counting: bool = hud.countdown_label.visible and hud.countdown_label.text == "Hostiles return in 10"
	var mp_at: Vector3 = mp.global_position
	var near: float = Vector2(p.global_position.x - mp_at.x, p.global_position.z - mp_at.z).length()
	var guard := 0
	while hud.is_open() and guard < 900:
		c.session.step(DT)
		guard += 1
	var left_at: float = float(t.node(c2).cooldown_left)
	var fog_at: float = c.rules.timed_visibility()
	var phase_at: String = c.rules.phase
	for i in 12: c.session.step(DT) # the pulse's push (30 m/s)
	var far: float = Vector2(p.global_position.x - mp_at.x, p.global_position.z - mp_at.z).length()
	check.call(no_count and counting, "10 s before the cooldown ends the window counts down (\"Hostiles return in 10\")")
	check.call(not hud.is_open() and absf(left_at - 1.0) < 0.05 and far > near + 4.0 and phase_at == "starting" and fog_at <= 3.01, "at 1 s: out of the window, thrown back by the pulse (%.1f -> %.1f m), the fog at the combat entry's 3 m (%.1f)" % [near, far, fog_at])
	steps(c, 0.5)
	check.call(c.rules.phase == "combat" and (c.map1.chunk.get("portals", []) as Array).is_empty(), "under that fog the portals unload and combat starts (%s)" % c.rules.phase)
	# ---- the seal broken: the barrier goes; the arch box and [F] as usual. And a seal laid on the player ----
	c.park_enemies()
	c.chant_unlock(key) # open for now: the seal comes down on the player below
	t.clear_chunk(c2)
	c._m1_arrive(c2)
	await tree.physics_frame
	steps(c, 0.1)
	mp = c.map1.main_portal()
	front = mp.global_transform.basis.z
	front.y = 0.0
	front = front.normalized()
	put(c, mp.global_position + front * 3.0) # inside where its barrier will stand, clear of the arch box
	await PortalWait.ready_all(c)
	steps(c, 0.2)
	var at_before: Vector3 = p.global_position
	c.chant.locks[key] = {"band": "2-3", "problem": c.chant.locks[key].problem, "open": false}
	steps(c, 0.5)
	await PortalWait.ready_all(c) # the seal deployed over the player
	var not_shoved: bool = p.global_position.distance_to(at_before) < 0.05 and mp.barrier.visible and not mp.barrier.solid()
	c.publish(0.0)
	var f_inside: bool = c.target_in_view().kind == "chant"
	p.yaw = mp.rotation.y + PI # walk out, away from it
	for i in 150: c.simulate({"move": Vector2(0, 1)}, DT)
	c.session.step(DT)
	check.call(not_shoved and f_inside and mp.barrier.solid(), "sealed with the player inside 5 m: the barrier shows but doesn't push (F still works); solid once they're out (%s %s %s; moved %.2f m, out at %.1f m)" % [not_shoved, f_inside, mp.barrier.solid(), p.global_position.distance_to(at_before), Vector2(p.global_position.x - mp.global_position.x, p.global_position.z - mp.global_position.z).length()])
	p.yaw = mp.rotation.y
	await tree.physics_frame
	for i in 360: c.simulate({"move": Vector2(0, 1)}, DT) # back in, to the barrier
	c.session.step(DT)
	var at_edge: float = Vector2(p.global_position.x - mp.global_position.x, p.global_position.z - mp.global_position.z).length()
	c.try_interact(false)
	c.try_interact(true)
	c.try_interact(false)
	hud.submitted.emit(String(c.chant.problem(key).solution))
	var gone: bool = not mp.barrier.visible and not mp.barrier.solid() and not mp.sealed
	await tree.physics_frame # (the physics space takes the switched-off collider on its next step)
	for i in 240: c.simulate({"move": Vector2(0, 1)}, DT)
	var at_box: float = (mp.to_local(p.global_position)).z
	c.session.step(DT)
	c.publish(0.0)
	var prompt_box: String = c.hud.prompt.text
	c.try_interact(false)
	var went: String = c.try_interact(true)
	c.try_interact(false)
	check.call(at_edge > 5.0 and at_edge < 5.7 and gone and at_box > 1.5 and at_box < 2.0 and prompt_box == "F  Enter" and went == "portal", "chanted from the barrier (%.1f m), the seal broken: the barrier is gone at once; the player walks up to the arch box (%.2f m) and [F] enters as usual" % [at_edge, at_box])
	c.portal_entry.finish()
	c.fixed_map_seed = -1
