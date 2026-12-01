extends RefCounted
## The tutorial, phase 1 [Sir, 2026-11-30; docs/plan-tutorial.md §1, §8, §10]: the data format, the step runner
## (talk lines, point steps that wait on an action), the gating with its reasons, the saved progress (a part
## resumes at its start; one tutorial per save), and the dialogue in the arena: talking pauses the world, [Space]
## finishes a line then advances it and never jumps, Esc pauses mid-dialogue, a callout points without blurring.

const Tutorial = preload("res://scripts/core/tutorial.gd")
const MetaProfile = preload("res://scripts/core/meta_profile.gd")
const CodeAssemblyBank = preload("res://scripts/core/code_assembly.gd")
const DamagePacket = preload("res://scripts/combat/damage_packet.gd")
const CombatController = preload("res://scripts/combat/combat_controller.gd")
const DT := 1.0 / 60.0

static func _space() -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_SPACE
	e.keycode = KEY_SPACE
	e.pressed = true
	return e

static func run(check: Callable, c: Node3D) -> void:
	# ---- the data: every part file that exists is valid and well formed ----
	var bad := []
	var found := 0
	for p in Tutorial.PARTS:
		var d := Tutorial.load_part(p)
		if d.is_empty(): continue
		found += 1
		for s in d.get("steps", []):
			var st := String(s.get("style", ""))
			var ok := st in ["talk", "show", "point", "scene"] and String(s.get("id", "")) != ""
			if st == "talk" and not String(s.get("id", "")) in ["hello", "points_intro", "loadout_intro", "recap", "summon"]: ok = false # [Sir, 2026-12-01] big talk only with nothing to look at
			if st in ["talk", "show"]: ok = ok and not (s.get("lines", []) as Array).is_empty() and (s.lines as Array).all(func(l): return String(l.get("text", "")).length() in range(1, 121) and String(l.get("mood", "calm")) in ["calm", "excited", "warning"])
			if st == "point": ok = ok and String(s.get("wait", "")) != "" and String(s.get("title", "")) != "" and String(s.get("text", "")) != ""
			if st == "scene": ok = ok and String(s.get("wait", "")) != ""
			if not ok: bad.append("%s/%s" % [p, s.get("id", "?")])
	check.call(found >= 1 and bad.is_empty(), "the tutorial data: %d part file(s), every step a talk (short lines, a mood), a point (wait, title, text) or a scene (wait); no magical preview [removed, Sir 2026-12-01] %s" % [found, str(bad)])
	var unlocks: Array = (Tutorial.load_part("pages").steps as Array).filter(func(st): return String(st.get("wait", "")) == "page_unlocked").map(func(st): return String(st.arg))
	var cin_v: Array = CodeAssemblyBank.variants("scorch_and_burn")
	check.call(cin_v.size() == 1 and cin_v.all(func(v): return (v.lines as Array).any(func(l): return String(l).strip_edges().begins_with("cin >>")) and (v.lines as Array).any(func(l): return String(l).strip_edges().begins_with("int ")) and String(v.get("input", "")) != "" and String(v.output).contains(String(v.input))), "CIN's Code Assembly teaches cin: every variant declares an int box, reads into it with cin >>, and shows it (its typed input recorded)")
	# [Sir, 2026-12-01] a run that reads input shows what a real terminal does: the typed line echoed where cin reads
	# it, then Enter's new line. Rebuilt here from each line's own result (a cout's output; at cin, the typed line).
	var term_bad := []
	var n_cin := 0
	for bank_id in CodeAssemblyBank.bank():
		for v in CodeAssemblyBank.variants(bank_id):
			if not (v.lines as Array).any(func(l): return String(l).contains("cin >>")): continue
			n_cin += 1
			var want := ""
			for li in (v.lines as Array).size():
				var ln := String(v.lines[li]).strip_edges()
				if ln.contains("cin >>"): want += String(v.input) + "
"
				elif ln.begins_with("cout") and (v.get("results", {}) as Dictionary).has(str(li)): want += String(v.results[str(li)].get("prints", ""))
			if CodeAssemblyBank.screen(v) != want: term_bad.append("%s: %s vs %s" % [bank_id, CodeAssemblyBank.screen(v).c_escape(), want.c_escape()])
	check.call(n_cin >= 2 and term_bad.is_empty(), "every Code Assembly run that reads input (%d) shows a real terminal: the typed line echoed at cin, then a new line %s" % [n_cin, str(term_bad)])
	var lv: Dictionary = CodeAssemblyBank.variants("scorch_and_burn")[0]
	check.call(CodeAssemblyBank.screen(lv) == "7
7", "CIN's fixed puzzle reads a value: the typed 7 on its own line, then the 7 it shows (got %s)" % CodeAssemblyBank.screen(lv).c_escape())
	# [Sir, 2026-12-01] a bool shown to the player reads true / false, and its program says so (cout << boolalpha;).
	var bool_bad := []
	for bank_id in CodeAssemblyBank.bank():
		for v in CodeAssemblyBank.variants(bank_id):
			var src := "
".join(v.lines)
			var shows_bool: bool = src.contains("bool ") or src.contains("(a == b)") # every such variant prints its bool
			if shows_bool and (not src.contains("cout << boolalpha;") or not (String(v.output).contains("true") or String(v.output).contains("false"))): bool_bad.append(bank_id)
			for li in (v.get("results", {}) as Dictionary):
				var r: Dictionary = v.results[li]
				if String(r.get("type", "")) == "bool" and not String(r.get("value", "")) in ["true", "false"]: bool_bad.append("%s box %s" % [bank_id, li])
	var Interp = preload("res://scripts/core/cpp_interpreter.gd")
	var ir: Dictionary = Interp.run("#include <iostream>
using namespace std;
int main() {
  bool on = true;
  cout << on;
  cout << boolalpha;
  cout << on << !on;
  return 0;
}
")
	var lib := preload("res://scripts/core/page_library.gd")
	check.call(bool_bad.is_empty() and String(ir.get("output", "")) == "1truefalse" and String(lib.KID.bool_barrier.screen) == "true" and String(lib.KID.char_rune_amplification.screen) == "Ktrue", "bools on screen read true / false: every program that shows one starts it with cout << boolalpha; (the interpreter agrees: %s); the BOOL and CHAR lessons show true %s" % [String(ir.get("output", "")), str(bool_bad)])
	# [Sir, 2026-12-01] one fixed puzzle per page; the chant keeps its whole sets; a failed Submit reshuffles at once.
	var multi := []
	for bank_id in CodeAssemblyBank.bank():
		var n_v: int = CodeAssemblyBank.variants(bank_id).size()
		if String(bank_id).begins_with("chant:") or bank_id == "first_program":
			if n_v < 8: multi.append("%s has %d" % [bank_id, n_v])
		elif n_v != 1: multi.append("%s has %d" % [bank_id, n_v])
	check.call(multi.is_empty() and CodeAssemblyBank.variants("main_function").size() == 1, "one fixed puzzle per page (the chant's sources keep their 8) %s" % str(multi))
	var frng := RandomNumberGenerator.new()
	frng.seed = 3
	var a1: Dictionary = CodeAssemblyBank.draw("scorch_and_burn", frng)
	var a2: Dictionary = CodeAssemblyBank.draw("scorch_and_burn", frng, int(a1.index), a1.order)
	check.call(a1.variant == a2.variant and a2.order != a1.order, "the same puzzle every time; a new deal is never the order shown before")
	const ChantEngineT = preload("res://scripts/core/chant_engine.gd")
	var crng := RandomNumberGenerator.new()
	crng.seed = 5
	var t1: Dictionary = ChantEngineT.draw(0, ["scorch_and_burn"], crng)
	check.call(String(t1.get("page", "")) == "scorch_and_burn" and int(t1.get("tier", 0)) == 1 and not ChantEngineT.source_variants("scorch_and_burn").is_empty() and ChantEngineT.source_variants("scorch_and_burn") == CodeAssemblyBank.variants("first_program"), "the stat chant's tier 1 still comes from the C++ Intro (its own bank), drawn for CIN")
	check.call(unlocks == ["main_function", "cout_revelation", "scorch_and_burn"] and ["main_function", "cout_revelation", "scorch_and_burn"].all(func(id): return CodeAssemblyBank.variants(id).size() == 1), "Part 1 unlocks MAIN, then COUT, then CIN, each with its Code Assembly bank (%s)" % str(unlocks))

	# ---- the runner on a fresh profile ----
	var meta := MetaProfile.new()
	var t := Tutorial.new(meta)
	check.call(t.next_part() == "pages" and not t.complete() and t.blocked("grimoire") == "", "a fresh save: the tutorial starts at Part 1; nothing is gated before it runs")
	t.start("pages")
	var l0 := String(t.line().get("text", ""))
	check.call(t.running() and t.talking() and l0 != "" and t.blocked("grimoire") != "" and t.blocked("interact") == "" and meta.tutorial.at == "pages", "Part 1 runs: the Grimoire talks; a gated action is refused with a reason (%s), an ungated one isn't" % t.blocked("grimoire"))
	var n_lines: int = (t.step().lines as Array).size()
	for i in n_lines: t.advance()
	check.call(t.scene() and String(t.step().id) == "walk_in" and not t.advance() and t.blocked("interact") == "" and t.blocked("grimoire") != "", "after the hello: the walk-in scene (Space doesn't skip it)")
	t.notify("walk_done")
	check.call(t.pointing() and t.frozen() and String(t.step().id) == "pick_main" and t.blocked("interact") == "" and t.blocked("grimoire") == "Press [Space] first.", "then the coach mark: the player frozen until [Space]")
	check.call(t.acknowledge() and not t.frozen() and t.pointing() and not t.acknowledge(), "[Space] dismisses it once; the step waits on as the objective")
	check.call(t.blocked("grimoire") == "First pick up the glowing page on the path." and t.blocked("interact") == "", "while it waits: the Grimoire stays shut, with the step's reason")
	var wrong := t.notify("page_found", "cout_revelation") or t.notify("grimoire_opened")
	check.call(not wrong and String(t.step().id) == "pick_main" and not t.advance(), "the wrong action (or Space) doesn't move it on")
	t.notify("page_found", "main_function")
	check.call(String(t.step().id) == "open_book" and t.frozen() and t.acknowledge() and t.blocked("grimoire") == "" and t.blocked("toggle_book") != "", "the right action does; the next coach mark (frozen again) allows [Tab] (and still refuses the rest)")

	# ---- saved progress: a quit mid-part resumes at its start; one tutorial per save ----
	var path := "user://test_tutorial_profile.cfg"
	meta.path = path
	meta.save()
	var meta2 := MetaProfile.new()
	meta2.load_from(path)
	var t2 := Tutorial.new(meta2)
	check.call(t2.next_part() == "pages" and not t2.running(), "a quit mid-part is saved as under way: the next launch resumes Part 1")
	t2.start(t2.next_part())
	check.call(int(t2.step_i) == 0 and int(t2.line_i) == 0, "...from the start of the part")
	t.finish()
	check.call(t.done("pages") and meta.tutorial.at == "" and t.next_part() == "stat_chant", "a finished part is kept done; the next one is Part 2")
	t.start("pages", true)
	t.finish()
	check.call((meta.tutorial.done as Array).count("pages") == 1, "a replayed part never counts (or rewards) twice")
	var old := ConfigFile.new() # a profile saved before the tutorial existed
	old.set_value("meta", "unlocked", ["main_function"])
	old.save(path)
	var meta3 := MetaProfile.new()
	meta3.load_from(path)
	check.call(Tutorial.new(meta3).complete(), "a profile from before the tutorial counts it as done (it has played on without it)")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path + ".bak"))

	# ---- in the world: the dialogue ----
	var s: RefCounted = c.session
	var ui: CanvasLayer = c.tutorial_ui
	# Regression [2026-11-30]: the portrait shares the book's imported clips; a looping "Equip" wrapped the held book shut.
	var held_anim: AnimationPlayer = c.grimoire_panel.view.anim
	check.call(held_anim.get_animation("Equip").loop_mode == Animation.LOOP_NONE, "the dialogue's portrait leaves the held book's Equip clip as it was (not looping)")
	var keep: Dictionary = s.meta.tutorial.duplicate(true)
	s.meta.tutorial = {"done": [], "at": ""}
	var keep_rf: bool = s.meta.roster_free # a tutorial's own start: MAIN not yet in the book
	var keep_un: Array = s.meta.unlocked.duplicate()
	s.meta.roster_free = false
	s.meta.unlocked = []
	s.grimoire.found.erase("main_function")
	var cam: Camera3D = c.get_viewport().get_camera_3d()
	var page_mark := Node3D.new() # the page on the path, in view (the callout's world target)
	c.add_child(page_mark)
	page_mark.global_position = cam.global_position - cam.global_basis.z * 5.0 + cam.global_basis.x * 1.5
	page_mark.add_to_group("world:page:main_function")
	var pos0: Vector3 = c.player.global_position
	c.tutorial.start("pages")
	c.session.step(DT)
	var t0: float = s.run.time
	for i in 30: s.step(DT)
	check.call(ui.talking() and ui.talk_root.visible and ui.blur.visible and ui.viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS and s.run.time == t0 and s.input.overlay == "tutorial", "the Grimoire talks: the world blurred and waiting (time stays %.2f), its model live, an overlay over the input" % s.run.time)
	for i in 6: await c.get_tree().process_frame # the typewriter runs on the UI's frames
	check.call(ui.typing() and ui.text_label.visible_characters > 0 and ui.text_label.visible_characters < ui.text_label.text.length(), "the line types itself out (%d of %d)" % [ui.text_label.visible_characters, ui.text_label.text.length()])
	var vy0: float = c.player.velocity.y
	ui._input(_space())
	check.call(not ui.typing() and ui.text_label.visible_characters == -1 and c.tutorial.line_i == 0, "[Space] mid-line finishes the line (still the same line)")
	ui._input(_space())
	check.call(c.tutorial.line_i == 1 and ui.typing() and is_equal_approx(c.player.velocity.y, vy0), "[Space] on a finished line: the next line; the player never jumps")
	s.handle_action("grimoire")
	check.call(s.input.overlay == "tutorial" and not c.grimoire_panel.visible, "the Grimoire's Tab does nothing while it talks")
	s.handle_action("pause")
	check.call(s.paused(), "Esc mid-dialogue pauses the game")
	s.handle_action("pause")
	s.step(DT)
	check.call(not s.paused() and s.input.overlay == "tutorial" and ui.talking(), "...and resuming returns to the dialogue")
	while c.tutorial.talking():
		ui.space()
		ui.space()
	s.step(DT)
	check.call(c.tutorial.scene() and c.tutorial_paused() and s.run.time == t0 and not c.hud.visible, "the walk-in: the world waits, the HUD hidden")
	var guard := 0
	while c.tutorial.scene() and guard < 20: # its clock (main._process) in big steps
		c._walk_step(0.5)
		guard += 1
	check.call(String(c.tutorial.step().id) == "pick_main" and guard == 9 and c.hud.visible, "...it ends on its own after %.1f s, then the HUD is back" % (guard * 0.5))
	c.player.global_position = pos0
	s.step(DT)
	await c.get_tree().process_frame
	# [Sir, 2026-12-01] a coach mark freezes the player until [Space]; its instruction then moves to the objective.
	check.call(ui.style == "point" and ui.frozen and not ui.talk_root.visible and ui.point_root.visible and not ui.objective.visible and ui.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED and s.input.overlay == "tutorial" and s.run.time == t0, "a coach mark: no blur, the model off, the player frozen (the world waits)")
	check.call(ui.bubble_title.text == "Pick up the page" and ui.bubble_key.text == "Press [F]" and ui.bubble_space.visible and not ui.bubble_close.visible and ui.arrow.from.distance_to(ui.arrow.to) > 4.0, "the coach mark: a title, what to do, the key, [Space] Got it, an arrow (no ×: not optional)")
	check.call(ui.target_on and ui.halo.visible and ui.shade[0].visible and ui.target_rect.has_point(cam.unproject_position(page_mark.global_position)), "the target in view: outlined and lit, the rest dimmed a little")
	s.handle_action("pause")
	check.call(s.paused() and not ui.visible, "Esc: the pause menu, the coach mark hidden under it")
	ui._input(_space())
	check.call(ui.frozen and c.tutorial.frozen(), "...where [Space] is the menu's, not the coach mark's")
	s.handle_action("pause")
	check.call(not s.paused() and ui.visible and ui.frozen, "resumed: the coach mark is back")
	ui._input(_space())
	s.step(DT)
	await c.get_tree().process_frame
	check.call(not ui.frozen and not ui.point_root.visible and ui.objective.visible and ui.objective_title.text == "Pick up the page" and s.input.context == s.input.Context.GAMEPLAY and s.run.time > t0, "[Space]: the coach mark goes, its instruction stays up as the objective, the world runs again")
	var nt0: String = c.notice
	s.handle_action("grimoire")
	check.call(not c.grimoire_panel.visible and c.notice == "First pick up the glowing page on the path.", "a gated action shows the reason: %s (was %s)" % [c.notice, nt0])
	s.grimoire.found["main_function"] = true # picked up (its goal, checked in the game [Sir, 2026-12-01])
	c.tutorial_event("page_found", "main_function")
	check.call(String(c.tutorial.step().id) == "open_book" and not ui.objective.visible and ui.frozen, "doing the step's action moves the tutorial on (the next coach mark)")
	c.tutorial.stop()
	c.player.global_position = pos0
	s.step(DT)
	check.call(ui.style == "" and not ui.point_root.visible and s.input.context == s.input.Context.GAMEPLAY, "stopped: the dialogue is gone, the game as it was")
	page_mark.queue_free()
	s.meta.tutorial = keep
	s.meta.roster_free = keep_rf
	s.meta.unlocked = keep_un
	s.grimoire.found.clear()
	for id in keep_un: s.grimoire.found[id] = true

static func _key(code: int) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	return e

## Phase 2 [plan-tutorial §2; docs/story-panels-for-astra.md]: the story panels. Sir's 6-scene backstory from data, a title card standing in until the art
## file exists (and the art when it does), [F] through the lines then the panels, [Esc] asking once to skip, the
## world waiting underneath.
static func run_story(check: Callable, c: Node3D) -> void:
	const StoryPanels = preload("res://scripts/ui/story_panels.gd")
	var scenes: Array = StoryPanels.load_scenes()
	var bad := scenes.filter(func(sc): return String(sc.get("caption", "")) == "" or not String(sc.get("image", "")) in ["res://assets/story/story_%02d_%s.png" % [scenes.find(sc) + 1, sc.id], "res://assets/story/story_%02d_%s_ingame.png" % [scenes.find(sc) + 1, sc.id]] or not (sc.get("lines", []) as Array).size() in [1, 2] or (sc.lines as Array).any(func(l): return String(l.get("speaker", "")) != "narrator" or String(l.get("text", "")).length() > 120))
	var ids: Array = scenes.map(func(sc): return String(sc.id))
	check.call(ids == ["sorcerer", "demon_king", "scattered", "adventurer", "the_find", "stillmoon"] and bad.is_empty(), "the story: Sir's 6-scene backstory, each with its art's path (story_NN_<id>.png), a caption and 1-2 short narrator lines %s" % str(bad.map(func(sc): return sc.id)))
	var s: RefCounted = c.session
	var st: CanvasLayer = c.story_ui
	check.call(c.play_story() and st.playing() and st.scene_i == 0 and st.line_i == 0, "the story plays from its first panel")
	s.step(1.0 / 60.0)
	var t0: float = s.run.time
	for i in 20: s.step(1.0 / 60.0)
	check.call(s.run.time == t0 and s.input.overlay == "tutorial", "the world waits under the story")
	# Astra's art drops in as it arrives: a scene shows its file when there is one, a title card when not.
	var has_art: bool = st.art_for(scenes[0]) != null
	check.call((st.art.visible and not st.card.visible) if has_art else (st.card.visible and not st.art.visible and st.card_num.text == "I" and st.card_caption.text == String(scenes[0].caption)), "the first panel: %s" % ("its art, full screen" if has_art else "no art yet: a title card with its numeral and caption"))
	check.call(st.line_label.text == String(scenes[0].lines[0].text) and not st.speaker_tab.visible, "the narrator's first line, no name tab")
	st.scenes[0].image = "res://assets/story/missing_on_purpose.png"
	st._show()
	check.call(st.card.visible and not st.art.visible and st.card_caption.text == String(scenes[0].caption), "a scene whose art file is missing shows its title card")
	st.scenes[0].image = "res://assets/held_grimoire/rose_compass_grimoire_Folio 1.png" # any image: the art drops in by path
	st._show()
	check.call(st.art.visible and st.art.texture != null and not st.card.visible, "when the scene's image file exists, it shows full screen in place of the card")
	check.call(st.typing() and st.line_label.visible_characters < st.line_label.text.length(), "a line types itself out")
	st._input(_key(KEY_F))
	check.call(not st.typing() and st.scene_i == 0 and st.line_i == 0, "[F] mid-line: the whole line at once, still on it")
	st._input(_key(KEY_F))
	check.call(st.scene_i == 0 and st.line_i == 1, "[F] on a finished line: the next line on the same panel")
	st.finish_line()
	st._input(_key(KEY_F))
	check.call(st.scene_i == 1 and st.line_i == 0, "[F] after its last line: the next panel")
	while st.scene_i < 5: st.next()
	check.call(not st.speaker_tab.visible and String(st.scene().id) == "stillmoon", "narrator lines only: no name tab (the Grimoire first speaks in the tutorial)")
	st._input(_key(KEY_ESCAPE))
	check.call(st.asking and st.ask.visible and st.playing(), "[Esc] asks: Skip the story?")
	st._input(_key(KEY_F))
	check.call(st.scene_i == 5 and st.line_i == 0, "while asking, [F] doesn't move the story")
	st._input(_key(KEY_ESCAPE))
	check.call(not st.asking and st.playing() and st.scene_i == 5, "[Esc] again (No): back to the same panel")
	var ended := []
	st.finished.connect(func(sk: bool) -> void: ended.append(sk), CONNECT_ONE_SHOT)
	st._input(_key(KEY_ESCAPE))
	st._input(_key(KEY_ENTER))
	s.step(1.0 / 60.0)
	check.call(ended == [true] and not st.playing() and s.input.context == s.input.Context.GAMEPLAY and s.run.time > t0, "Yes: the story is skipped; the game runs again")
	c.play_story()
	var ended2 := []
	st.finished.connect(func(sk: bool) -> void: ended2.append(sk), CONNECT_ONE_SHOT)
	var guard := 0
	while st.playing() and guard < 40:
		st.next()
		guard += 1
	s.step(1.0 / 60.0)
	check.call(ended2 == [false] and guard == 22 and not st.playing(), "watched to the end: every line of the 6 panels, each finished then moved on (%d presses), then the game" % guard)

## The dialogue voice [Sir, 2026-11-30]: one blip every Nth revealed letter (spaces and punctuation skipped), from
## data; finishing a line early stops it; callouts are silent; the story's narrator ticks the same way.
static func run_voice(check: Callable, c: Node3D) -> void:
	const VoiceBlip = preload("res://scripts/ui/voice_blip.gd")
	var vd = JSON.parse_string(FileAccess.get_file_as_string(VoiceBlip.DATA))
	var gv: Dictionary = vd.voices.grimoire
	var nv: Dictionary = vd.voices.narrator
	check.call(ResourceLoader.exists(String(gv.sound)) and ResourceLoader.exists(String(nv.sound)) and int(gv.every_nth) == 2 and is_equal_approx(float(gv.pitch_jitter), 0.05), "the voices come from data: the Grimoire's blip and the narrator's tick, every 2nd letter, +-5%% pitch")
	check.call(VoiceBlip.counts("a") and VoiceBlip.counts("Z") and VoiceBlip.counts("7") and not VoiceBlip.counts(" ") and not VoiceBlip.counts(",") and not VoiceBlip.counts("!") and not VoiceBlip.counts("'") and VoiceBlip.blips_for("Hi, you!", 2) == 2, "letters and digits count; spaces and punctuation don't (\"Hi, you!\" = 5 letters = 2 blips)")
	var s: RefCounted = c.session
	var ui: CanvasLayer = c.tutorial_ui
	var keep: Dictionary = s.meta.tutorial.duplicate(true)
	s.meta.tutorial = {"done": [], "at": ""}
	var keep_rf: bool = s.meta.roster_free # a tutorial's own start: MAIN not yet in the book
	var keep_un: Array = s.meta.unlocked.duplicate()
	s.meta.roster_free = false
	s.meta.unlocked = []
	s.grimoire.found.erase("main_function")
	c.tutorial.start("pages")
	var text: String = ui.text_label.text
	var guard := 0
	while ui.typing() and guard < 2000:
		ui._process(1.0 / 60.0)
		guard += 1
	var want := VoiceBlip.blips_for(text, int(gv.every_nth))
	check.call(ui.voice.played == want and want > 0, "a whole talk line: %d blips for its %d letters (one every 2nd)" % [ui.voice.played, want * 2])
	ui.space() # the next line
	for i in 12: ui._process(1.0 / 60.0) # part of it typed, some blips
	var mid: int = ui.voice.played
	ui.space() # Space mid-line: the rest at once
	for i in 30: ui._process(1.0 / 60.0)
	check.call(mid > 0 and ui.voice.played == mid and ui.voice.voice.is_empty(), "Space mid-line stops the blips: %d before, none after (no burst)" % mid)
	while c.tutorial.talking():
		ui.space()
		ui.space()
	c.tutorial.notify("walk_done")
	for i in 30: ui._process(1.0 / 60.0)
	check.call(ui.style == "point" and ui.voice.voice.is_empty(), "callouts are silent")
	c.tutorial.stop()
	s.meta.tutorial = keep
	s.meta.roster_free = keep_rf
	s.meta.unlocked = keep_un
	s.grimoire.found.clear()
	for id in keep_un: s.grimoire.found[id] = true
	var st: CanvasLayer = c.story_ui
	c.play_story()
	var line: String = st.line_label.text
	guard = 0
	while st.typing() and guard < 2000:
		st._process(1.0 / 60.0)
		guard += 1
	check.call(st.voice.played == VoiceBlip.blips_for(line, int(nv.every_nth)) and st.voice.voice.is_empty() == false, "the story's narrator ticks as its line types (%d)" % st.voice.played)
	st.skip()
	s.step(1.0 / 60.0)

## "Restart Tutorial" [Sir, 2026-12-01; plan-tutorial §3, §8], in the built world (forest suite): a pages reset. The
## pause menu asks first (and says why when it can't); then the profile's pages go back to the tutorial's start (COUT
## and CIN owned and sealed, MAIN on the path, everything else to find again), level 1 with 0 XP, an empty loadout,
## the rewards ledger cleared, no Training Field portal; the intro plays from panel 1, the Grimoire's hello, the
## walk-in, Part 1. Then Parts 1-3 played through: no EXP for the unlocks, level 2 paid once, the stat chant, the
## lesson's fixed seal (a wrong chant costs no HP), and the loadout given at the end.
static func run_restart(check: Callable, c: Node3D) -> void:
	const Breakthrough = preload("res://scripts/core/breakthrough.gd")
	var s: RefCounted = c.session
	var pm: CanvasLayer = c.pause_menu
	var st: CanvasLayer = c.story_ui
	# Arrange: a profile from before the tutorial (the old start pages free), mid-run, with more found and unlocked.
	var keep := {"tutorial": s.meta.tutorial.duplicate(true), "unlocked": s.meta.unlocked.duplicate(), "roster_free": s.meta.roster_free, "owned": s.meta.owned.duplicate()}
	s.meta.tutorial = {"done": ["pages", "stat_chant", "breakthrough", "combat"], "at": "", "granted": ["level2"]}
	s.meta.unlock("double_initialized_strike")
	s.grimoire.found["double_initialized_strike"] = true
	s.progression.level = 3
	s.progression.exp = 40
	if c.chant.locked(Breakthrough.TRAINING): c.chant_unlock(Breakthrough.TRAINING)
	check.call(c.switch_block_reason() == "" and c.training.forest_open and c.pcombat.loadout.spell_1 != null, "before: a finished tutorial, switching free, the Training Field portal up, spells equipped")
	# The menu: the button, then the in-menu confirm.
	s.handle_action("pause")
	check.call(pm.visible and pm.buttons.has("tutorial") and pm.buttons.tutorial.text == "Restart Tutorial" and not pm.confirm.visible, "the pause menu has a \"Restart Tutorial\" button")
	pm._on("tutorial")
	check.call(pm.confirm.visible and pm.confirm_label.text == "Restart the tutorial? This resets your pages, level and spells to the tutorial start." and pm.confirm_yes.visible and pm.visible and (s.meta.tutorial.done as Array).size() == 4, "pressed: it asks \"%s\" in the menu; nothing has changed yet" % pm.confirm_label.text)
	pm._on("tutorial_no")
	pm._on("resume")
	check.call(not pm.visible and not pm.confirm.visible and (s.meta.tutorial.done as Array).size() == 4 and s.progression.level == 3, "Cancel (then Resume): nothing reset")
	c.died_at = 1.0
	s.handle_action("pause")
	pm._on("tutorial")
	check.call(pm.confirm.visible and not pm.confirm_yes.visible and pm.confirm_label.text == c.calm_block_reason() and c.calm_block_reason() != "", "not calm (dead): it says why (%s), no Restart offered" % pm.confirm_label.text)
	c.died_at = -1.0
	pm._on("resume")
	# Act: ask and confirm.
	s.handle_action("pause")
	pm._on("tutorial")
	pm._on("tutorial_yes")
	var tu: Dictionary = s.meta.tutorial
	var g: RefCounted = s.grimoire
	check.call((tu.done as Array).is_empty() and String(tu.at) == "pages" and (tu.granted as Array).is_empty() and not c.tutorial.complete(), "confirmed: all 4 parts not done, Part 1 under way, the rewards ledger cleared (%s)" % str(tu))
	check.call(not s.meta.roster_free and s.meta.unlocked.is_empty() and s.meta.owned == ["cout_revelation", "scorch_and_burn"], "pages reset: nothing unlocked; COUT and CIN owned (%s)" % str(s.meta.owned))
	check.call(g.is_found("cout_revelation") and g.is_found("scorch_and_burn") and not g.is_unlocked("cout_revelation") and not g.is_unlocked("scorch_and_burn"), "COUT and CIN in the Grimoire, both sealed")
	check.call(not g.is_found("main_function") and not g.is_found("int_initialized_blast") and not g.is_found("bool_barrier") and not g.is_found("double_initialized_strike") and not g.is_unlocked("double_initialized_strike"), "MAIN, INT, BOOL and the page found before: gone, to find again")
	check.call(c.page_pool().has("int_initialized_blast") and c.page_pool().has("bool_barrier") and not c.page_pool().has("main_function") and not c.page_pool().has("cout_revelation"), "INT and BOOL now lie on the map like any page (MAIN only on the path)")
	var mp: Node3D = c.page_pickups.get("main_function")
	check.call(mp != null and mp.visible and bool(mp.get_meta("dropped", false)) and Vector2(mp.global_position.x, mp.global_position.z).distance_to(Vector2(c.MAIN_AT.x, c.MAIN_AT.z)) < 0.1 and c.MAIN_AT.z > c.map1.STAIRS_FOOT.z and c.MAIN_AT.z < c.WALK_TO.z, "MAIN lies on the path, between the walk-in's end and the stairs")
	check.call(c.pcombat.loadout.values().all(func(pg): return pg == null), "the loadout is empty, not given back")
	check.call(s.progression.level == 1 and s.progression.exp == 0, "level 1, 0 XP: a new save's")
	check.call(not c.training.forest_open and not c.training.forest_portal.visible, "no Training Field portal (sealed or not)")
	check.call(c.switch_block_reason() == "Finish the tutorial first", "character switching locked until it's done")
	check.call(st.playing() and st.scene_i == 0 and st.line_i == 0 and not pm.visible and not s.paused() and not c.hud.visible, "the intro plays from panel 1 (no HUD)")
	check.call(c.player.global_position.distance_to(c.WALK_FROM) < 0.5 and c.WALK_FROM.distance_to(c.map1.STAIRS_FOOT) > 50.0, "the player waits down the road, well away from the stairs")
	st.skip()
	s.step(DT)
	check.call(c.tutorial.running() and c.tutorial.part == "pages" and String(c.tutorial.step().id) == "hello" and c.tutorial.talking() and c.tutorial_ui.blur.visible and not c.hud.visible, "after the intro: the Grimoire's hello, the world blurred, still no HUD")
	while c.tutorial.talking(): c._tutorial_advance()
	check.call(c.tutorial.scene() and c.tutorial_paused() and not c.hud.visible, "then the walk-in (the world waits, no HUD, no controls)")
	_fake(check, c, "walk_done", "", "the walk-in (still down the road)")
	var t0: float = s.run.time
	c._walk_step(2.25)
	var mid: Vector3 = c.player.global_position
	check.call(mid.z < c.WALK_FROM.z - 4.0 and mid.z > c.WALK_TO.z + 4.0 and c.tutorial.scene() and c.pcombat.rig.book.visible, "halfway: carried up the road (z %.1f), the Grimoire held" % mid.z)
	c._walk_step(2.25)
	check.call(String(c.tutorial.step().id) == "pick_main" and c.player.global_position.distance_to(c.WALK_TO) < 0.2 and is_equal_approx(c.WALK_TO.distance_to(c.MAIN_AT), 8.0) and c.hud.visible and c.tutorial.frozen(), "after 4.5 s: ~8 m short of MAIN, the HUD and \"Pick up the page\" appear (the player frozen until [Space])")
	check.call(not c.tutorial_ui.objective.visible and c.tutorial_ui.frozen, "the coach mark is up, its objective not yet")
	c.tutorial_ui.space()
	s.step(DT)
	check.call(c.tutorial_ui.objective.visible and c.tutorial_ui.objective_title.text == "Pick up the page" and s.run.time > t0, "[Space]: \"Pick up the page\" is the objective; the world runs")
	# ---- Part 1: MAIN, then COUT, then CIN ----
	_fake(check, c, "page_found", "main_function", "Pick up the page (not picked up)")
	c.player.global_position = c.MAIN_AT + Vector3(0, 0, 1.0)
	var how: String = c.pick_up_page("main_function")
	check.call(how == "page" and g.is_found("main_function") and not mp.visible and String(c.tutorial.step().id) == "open_book", "picked up: MAIN in the book; the next coach mark")
	c.tutorial_ui.space()
	_fake(check, c, "grimoire_opened", "", "Open your Grimoire (still shut)")
	s.handle_action("grimoire")
	s.step(DT)
	check.call(c.grimoire_panel.visible and String(c.tutorial.step().id) == "sealed", "[Tab]: the Grimoire opens; it explains the seals")
	# [Sir, 2026-12-01] style C, "show": the small box over the open book: no blur, the book clear of it, input frozen.
	var vw0: Node = c.grimoire_panel.view
	for i in int((vw0.TUCK_WAIT_S + vw0.RISE_S + vw0.OPEN_TOTAL_S) * 60.0) + 20:
		c.pcombat.rig.step(1.0 / 60.0)
		vw0.step(1.0 / 60.0)
	var ui: CanvasLayer = c.tutorial_ui
	ui._layout()
	var vsz: Vector2 = c.get_viewport().get_visible_rect().size
	check.call(ui.style == "show" and ui.talk_root.visible and not ui.blur.visible and ui.portrait.size.y < vsz.y * 0.2 and (ui.show_rect.size.x <= vsz.x * 0.32 or (ui.show_rect.size.y <= vsz.y * 0.12 and ui.show_rect.size.x <= vsz.x * 0.63)) and c.tutorial_paused(), "\"sealed\" in the show style: the small box (~30%%, or a low strip when the book fills the middle: %s), a small Grimoire, no blur; input frozen" % ui.show_rect)
	check.call(ui.show_target.has_area() and not ui.show_rect.intersects(ui.show_target) and Rect2(Vector2.ZERO, vsz).encloses(ui.show_rect), "the show box docks clear of the open book (%s, the book %s)" % [ui.show_rect, ui.show_target])
	var l0: int = c.tutorial.line_i
	ui.space()
	ui.space()
	check.call(c.tutorial.line_i == l0 + 1 and String(c.tutorial.step().id) == "sealed", "[Space] finishes the line, then the next")
	var xp_before: int = s.progression.exp
	var pts_before: int = s.stats.unspent
	for id in ["main_function", "cout_revelation", "scorch_and_burn"]:
		var guard := 0
		while String(c.tutorial.step().get("wait", "")) != "page_unlocked" and guard < 40:
			if c.tutorial.talking(): c._tutorial_advance()
			elif c.tutorial.frozen(): c.tutorial_ui.space()
			guard += 1
		c.tutorial_ui.space()
		_fake(check, c, "page_unlocked", id, "Unlock %s (still sealed)" % id)
		var gp: Node = c.grimoire_panel
		gp.select_page(id)
		gp.start_assembly(id)
		if id == "cout_revelation": # [Sir, 2026-12-01] a wrong Submit: the same puzzle at once, reshuffled
			var v0: Dictionary = gp.attempt.variant
			var tried: Array = (gp.attempt.order as Array).duplicate()
			var rs: Dictionary = gp.submit()
			check.call(not rs.ok and bool(rs.get("reshuffled", false)) and gp.mode == "assembly" and gp.attempt.variant == v0 and gp.attempt.order != tried and not preload("res://scripts/core/code_order_validator.gd").check(v0, gp.attempt.order).ok and not bool(gp.attempt.get("ran", false)), "a wrong Submit: the same COUT puzzle, reshuffled at once (not the order tried, not already right)")
		gp.attempt.order = range(gp.attempt.order.size())
		gp.submit()
		gp.finish_assembly()
		check.call(g.is_unlocked(id) and String(c.tutorial.step().get("arg", "")) != id, "%s unlocked (its own Code Assembly)" % id)
	check.call(s.progression.exp == xp_before and s.stats.unspent >= pts_before + 9, "the three unlocks pay no EXP in the lesson (their stat points, yes)")
	while c.tutorial.talking() and c.tutorial.part == "pages": c._tutorial_advance()
	check.call(s.progression.level == 2 and s.progression.exp == 0 and (tu.granted as Array).count("level2") == 1, "after the third unlock: exactly level 2, paid once")
	c._tutorial_grant("level2")
	check.call(s.progression.level == 2 and (tu.granted as Array).count("level2") == 1, "a second level-2 grant in the same pass is refused")
	await c.get_tree().process_frame
	check.call(c.tutorial.done("pages") and c.tutorial.part == "stat_chant", "Part 1 done; Part 2 runs on")
	# ---- Part 2: spend the points, then one chant ----
	var gp2: Node = c.grimoire_panel
	var guard2 := 0
	while c.tutorial.part == "stat_chant" and guard2 < 80:
		var w := String(c.tutorial.step().get("wait", ""))
		if c.tutorial.talking(): c._tutorial_advance()
		elif c.tutorial.frozen(): c.tutorial_ui.space()
		elif w == "player_id_opened":
			_fake(check, c, w, "", "Your Player ID (still on the Grimoire)")
			gp2.show_tab("player_id")
		elif w == "points_spent":
			_fake(check, c, w, "", "Spend your points (%d left)" % s.stats.unspent)
			for stat in ["max_hp", "magic_pow", "max_mp", "mov_spd", "spell_mastery"]:
				while s.stats.unspent > 0 and gp2.allocate(stat): pass
		elif w == "chant_done":
			_fake(check, c, w, "", "Chant a stat (no chant yet)")
			var pr: Dictionary = gp2.start_chant("magic_pow")
			if not pr.is_empty(): gp2.submit_chant(pr.answers)
		await c.get_tree().process_frame
		guard2 += 1
	check.call(c.tutorial.done("stat_chant") and s.stats.unspent == 0, "Part 2: points spent, one stat chanted (%d steps)" % guard2)
	gp2.close()
	c.hide_overlays()
	s.input.close_overlay()
	await c.get_tree().process_frame
	# ---- Part 3: the summoned portal, its seal, the lesson's chant ----
	check.call(c.tutorial.part == "breakthrough" and c.training.forest_open and c.training.forest_portal.visible and c.chant.locked(Breakthrough.TRAINING), "Part 3: the Training Field portal appears, sealed")
	while c.tutorial.talking(): c._tutorial_advance()
	c.tutorial_ui.space()
	_fake(check, c, "chant_opened", "training", "Open the seal (its window shut)")
	c.open_chant({"key": Breakthrough.TRAINING, "node": c.training.forest_portal, "depth": "Training Field"})
	check.call(String(c.chant_problem(Breakthrough.TRAINING).id) == "first_words" and String(c.tutorial.step().id) == "explain", "[F] at the dome: the lesson's fixed seal (first_words)")
	while c.tutorial.talking(): c._tutorial_advance()
	c.tutorial_ui.space()
	var hp0: float = c.player.health.hp
	c._chant_submit("#include <iostream>\nusing namespace std;\nint main() {\n  cout << \"wrong\";\n  return 0;\n}\n")
	check.call(is_equal_approx(c.player.health.hp, hp0) and c.chant.locked(Breakthrough.TRAINING), "a wrong chant in the lesson costs no HP")
	_fake(check, c, "seal_broken", "training", "Write the chant (still sealed)")
	c.open_chant({"key": Breakthrough.TRAINING, "node": c.training.forest_portal, "depth": "Training Field"})
	c._chant_submit(String(Breakthrough.problem_by_id("first_words").solution))
	check.call(not c.chant.locked(Breakthrough.TRAINING) and String(c.tutorial.step().id) == "broken", "the right one: the dome drops, the Training Field is open")
	while c.tutorial.talking(): c._tutorial_advance()
	await c.get_tree().process_frame
	check.call(c.tutorial.done("breakthrough") and c.tutorial.part == "combat" and not c.tutorial.complete() and c.switch_block_reason() == "Finish the tutorial first", "Part 3 done; Part 4 runs on (switching still locked)")
	# ---- Part 4 [plan-tutorial §6]: the Training Field, the loadout, the lesson's fight, the exit to the stairs ----
	var tf: Node3D = c.training
	check.call(tf.forest_open and tf.forest_portal.visible and not c.chant_sealed("training") and c.tutorial.frozen(), "Part 4: the Training Field's portal, open; a coach mark to go in")
	c.tutorial_ui.space()
	_fake(check, c, "training_entered", "", "Into the Training Field (still out)")
	c.player.global_position = tf.FOREST_PORTAL
	c.player.velocity = Vector3.ZERO
	s.step(DT)
	s.step(DT)
	check.call(tf.active and tf.lesson and not tf.exit_open and not tf.return_portal.visible and String(c.tutorial.step().id) == "loadout_intro" and c._equipped("main_function"), "in the Training Field: the lesson (its exit hidden for now); MAIN in the passive slot")
	while c.tutorial.talking(): c._tutorial_advance()
	c.tutorial_ui.space()
	s.handle_action("grimoire")
	s.step(DT)
	await c.get_tree().process_frame
	c.tutorial_ui.space()
	var gp4: Node = c.grimoire_panel
	gp4.select_page("cout_revelation")
	gp4.equip_selected("spell_2")
	check.call(String(c.tutorial.step().id) == "equip", "one equipped: the step waits for both")
	_fake(check, c, "loadout_ready", "", "Equip COUT and CIN (only COUT in)")
	gp4.select_page("scorch_and_burn")
	gp4.equip_selected("spell_1")
	await c.get_tree().process_frame
	check.call(String(c.tutorial.step().id) == "walk" and c._equipped("cout_revelation") and c._equipped("scorch_and_burn"), "COUT and CIN equipped: on to the walk")
	gp4.close()
	c.hide_overlays()
	if s.input.context == s.input.Context.OVERLAY: s.input.close_overlay()
	c.tutorial_ui.space()
	_fake(check, c, "sprites_spawned", "", "Walk forward (no Sprites yet)")
	c.player.global_position = tf.ORIGIN + Vector3(0, 0, tf.TRIGGER_Z - 2.0)
	s.step(DT)
	s.step(DT)
	var sp: Array = tf.alive()
	var pw: float = float(s.stats.value("magic_pow", s.run.time))
	check.call(sp.size() == 3 and String(c.tutorial.step().id) == "spells" and sp.all(func(e): return e.inert and e.health.death_guard.is_null() and is_equal_approx(e.health.max_hp, pw * tf.LESSON_HP_POW)), "up the path: 3 Sprites, standing still, killable in the lesson (HP %.0f = 1.5 x Pow %.0f)" % [sp[0].health.max_hp if not sp.is_empty() else 0.0, pw])
	while c.tutorial.talking(): c._tutorial_advance()
	c.tutorial_ui.space() # the Reveal coach mark (the world waited under it)
	s.step(DT)
	s.step(DT)
	check.call(c.director.in_combat and c.espells.was_in_combat, "In-Combat: MAIN's passive is on")
	_fake(check, c, "revealed", "", "Reveal them (none revealed)")
	for e in sp: c.effects.apply(e.enemy_id, "Reveal", 6.0, s.run.time, "player", pw) # COUT's Reveal on each
	s.step(DT)
	check.call(String(c.tutorial.step().id) == "revealed", "all 3 revealed: the Grimoire ties it to cout")
	while c.tutorial.talking(): c._tutorial_advance()
	c.tutorial_ui.space()
	# The tuning [§6]: one tapped fireball (20% Pow, its Burn 3%/s for 5 s) can't kill a revealed Sprite; one full Burn
	# (180% Pow up front) kills all 3.
	var e0: CharacterBody3D = sp[0]
	var mult: float = c.espells.enemy_taken_mult(e0.enemy_id, DamagePacket.new(1, "player", "player", 1.0, "spell"), s.run.time)
	var tap: float = pw * (0.20 + 0.03 * 5.0) * mult
	var full: float = pw * 1.80 * mult
	var r_tap: String = e0.health.apply(DamagePacket.new(CombatController.next_id(), "player", "player", tap, "spell"), s.run.time)
	check.call(mult > 1.0 and r_tap == "applied" and not e0.health.dead, "a tapped fireball and its whole Burn (%.0f, revealed x%.2f) leave a Sprite standing" % [tap, mult])
	_fake(check, c, "sprites_defeated", "", "Charge a Burn (all 3 standing)")
	for e in sp: e.health.apply(DamagePacket.new(CombatController.next_id(), "player", "player", full, "spell"), s.run.time)
	s.step(DT)
	check.call(sp.all(func(e): return e.health.dead) and String(c.tutorial.step().id) == "burned", "one full Burn (%.0f each) defeats all 3" % full)
	while c.tutorial.talking(): c._tutorial_advance()
	check.call(String(c.tutorial.step().id) == "exit" and tf.exit_open and tf.return_portal.visible, "then the exit portal appears")
	c.tutorial_ui.space()
	_fake(check, c, "training_left", "", "Back to the stairs (still in the field)")
	for i in 70: s.step(DT) # (the portals' 1 s cooldown since coming in: the talk lines held the clock)
	c.player.global_position = tf.ORIGIN + tf.RETURN_PORTAL
	c.player.velocity = Vector3.ZERO
	s.step(DT)
	s.step(DT)
	check.call(not tf.active and c.player.global_position.distance_to(c.map1.SPAWN.at) < 1.0 and String(c.tutorial.step().id) == "recap", "through it: the foot of the stairs, and the Grimoire's recap")
	while c.tutorial.talking(): c._tutorial_advance()
	await c.get_tree().process_frame
	for i in 240: s.step(DT) # the fight's out-of-combat grace runs out
	check.call(c.tutorial.complete() and c.switch_block_reason() == "" and not tf.lesson, "all 4 parts done: the tutorial is over; switching is free")
	var lo: Dictionary = c.pcombat.loadout
	var ids: Array = lo.values().filter(func(pg): return pg != null).map(func(pg): return String(pg.id))
	ids.sort()
	check.call(ids == ["cout_revelation", "main_function", "scorch_and_burn"], "the only spells now: MAIN, CIN and COUT (%s)" % str(ids))
	var spells: Array = ["spell_1", "spell_2", "spell_3", "spell_4"].filter(func(sl): return lo.get(sl) != null).map(func(sl): return String(lo[sl].id))
	spells.sort()
	check.call(lo.get("passive") != null and String(lo.passive.id) == "main_function" and spells == ["cout_revelation", "scorch_and_burn"], "the end of Part 4: exactly COUT and CIN as spells, MAIN as the passive (%s)" % str(spells))
	# Clean up for the suites after.
	c.tutorial.stop()
	s.meta.tutorial = keep.tutorial
	s.meta.unlocked = keep.unlocked
	s.meta.roster_free = keep.roster_free
	s.meta.owned = keep.owned
	s.grimoire.found.clear()
	s.restart()

## Phase 6 [Sir, 2026-12-01; plan-tutorial §7, §8] (forest suite): skip per part (its results, once), progress saved per
## part (a quit mid-part resumes at that part's start), the pause menu's Skip and Tutorials (replay any part alone,
## no rewards twice; the Training Field's seal never left behind). The stairs' top portal: test_map1.
static func run_phase6(check: Callable, c: Node3D) -> void:
	const Breakthrough = preload("res://scripts/core/breakthrough.gd")
	var s: RefCounted = c.session
	var pm: CanvasLayer = c.pause_menu
	var keep := {"tutorial": s.meta.tutorial.duplicate(true), "unlocked": s.meta.unlocked.duplicate(), "roster_free": s.meta.roster_free, "owned": s.meta.owned.duplicate()}
	var path := "user://test_tutorial_phase6.cfg"
	var keep_path: String = s.meta.path
	s.meta.path = path # saved per part, as the real game does
	c.begin_tutorial()
	c.story_ui.skip()
	s.step(DT)
	check.call(c.tutorial.part == "pages" and c.tutorial.talking(), "a new tutorial: Part 1, the Grimoire's hello")
	# The pause menu: Skip shows while a part runs, with what it gives; asks first.
	s.handle_action("pause")
	check.call(pm.buttons.skip.visible and pm.buttons.tutorials.visible, "paused mid-part: \"Skip this part\" and \"Tutorials\" in the menu")
	pm._on("skip")
	check.call(pm.skip_confirm.visible and pm.skip_label.text.begins_with("Skip Part 1:") and pm.skip_label.text.contains("MAIN, COUT and CIN unlocked, and level 2"), "Skip asks first, saying what it gives (%s)" % pm.skip_label.text)
	pm._on("skip_no")
	check.call(c.tutorial.part == "pages" and not s.meta.unlocked.has("main_function"), "Cancel: nothing skipped")
	pm._on("skip")
	pm._on("skip_yes")
	await c.get_tree().process_frame
	var g: RefCounted = s.grimoire
	check.call(c.tutorial.done("pages") and ["main_function", "cout_revelation", "scorch_and_burn"].all(func(id): return g.is_unlocked(id)) and s.progression.level == 2 and s.progression.exp == 0 and not s.paused(), "Part 1 skipped: MAIN, COUT and CIN unlocked, level 2")
	check.call(c.tutorial.part == "stat_chant" and (s.meta.tutorial.granted as Array).has("level2") and (s.meta.tutorial.granted as Array).has("page:main_function"), "...paid through the ledger; Part 2 runs on")
	var lv_pts: int = s.stats.unspent
	c._tutorial_grant("level2")
	check.call(s.progression.level == 2 and s.stats.unspent == lv_pts, "the level-2 grant can't be paid twice")
	# Saved per part: a quit mid-Part 2 resumes at its start.
	c.tutorial._next_step()
	check.call(c.tutorial.step_i == 1 and String(s.meta.tutorial.at) == "stat_chant", "mid-Part 2 (step 2): saved as under way")
	var m2 := preload("res://scripts/core/meta_profile.gd").new()
	m2.load_from(path)
	var t2 = Tutorial.new(m2)
	check.call(String(m2.tutorial.at) == "stat_chant" and m2.tutorial.done == ["pages"] and t2.next_part() == "stat_chant" and not m2.roster_free and m2.unlocked.has("scorch_and_burn"), "the saved profile: Part 1 done, Part 2 under way, the pages kept")
	c.tutorial.stop() # quit
	c._tutorial_on_launch() # the next launch
	check.call(c.tutorial.part == "stat_chant" and c.tutorial.step_i == 0, "the next launch resumes Part 2 at its start")
	c.skip_tutorial_part()
	await c.get_tree().process_frame
	check.call(c.tutorial.done("stat_chant") and c.tutorial.part == "breakthrough", "Part 2 skipped (nothing to collect): Part 3 runs on")
	check.call(c.chant.locked(Breakthrough.TRAINING) and c.training.forest_open, "Part 3: the Training Field's portal, sealed")
	c.skip_tutorial_part()
	await c.get_tree().process_frame
	check.call(c.tutorial.done("breakthrough") and not c.chant.locked(Breakthrough.TRAINING) and c.training.forest_open and c.tutorial.part == "combat", "Part 3 skipped: the Training Field opened (the seal gone); Part 4 runs on")
	for sl in ["spell_1", "spell_2", "spell_3", "spell_4", "passive"]: c.pcombat.equip(sl, null)
	c.skip_tutorial_part()
	await c.get_tree().process_frame
	var lo: Dictionary = c.pcombat.loadout
	check.call(c.tutorial.complete() and lo.spell_1 != null and String(lo.spell_1.id) == "scorch_and_burn" and lo.spell_2 != null and String(lo.spell_2.id) == "cout_revelation" and lo.passive != null and String(lo.passive.id) == "main_function", "Part 4 skipped: COUT and CIN equipped, MAIN the passive; the tutorial is over")
	check.call(c.skip_tutorial_part() == "none", "nothing left to skip")
	# The Tutorials menu: every part replayable from the field, when calm.
	for i in 240: s.step(DT)
	s.handle_action("pause")
	check.call(not pm.buttons.skip.visible, "no part running: no Skip in the menu")
	pm._on("tutorials")
	var rows: Array = pm.tutorial_rows.get_children()
	check.call(pm.tutorials.visible and not pm.box.visible and rows.size() == 4 and rows.all(func(r): return not (r.get_node("Replay") as Button).disabled), "Tutorials: the 4 parts, each with Replay")
	pm._on("tutorials_back")
	pm._on("resume")
	c.training.enter()
	check.call(c.replay_block_reason("pages") == "Replay from the field before Stillmoon Heights", "away from the field (in the Training Field) it can't replay: %s" % c.replay_block_reason("pages"))
	c.training.leave()
	s.restart()
	await c.get_tree().physics_frame
	# Replay Part 1: alone, its done steps moving on by themselves; nothing paid again; no next part after it.
	var lv0: int = s.progression.level
	var xp0: int = s.progression.exp
	var pts0: int = s.stats.unspent
	var granted0: Array = (s.meta.tutorial.granted as Array).duplicate()
	check.call(c.replay_tutorial_part("pages") == "" and c.tutorial.replaying and c.tutorial.part == "pages", "Replay Part 1: it runs again, as a replay")
	var guard := 0
	while c.tutorial.running() and guard < 200:
		if c.tutorial.talking(): c._tutorial_advance()
		elif c.tutorial.scene(): c._walk_step(1.0)
		elif c.tutorial.frozen(): c.tutorial_ui.space()
		elif String(c.tutorial.step().get("wait", "")) == "grimoire_opened": s.handle_action("grimoire")
		await c.get_tree().process_frame
		guard += 1
	if c.grimoire_panel.visible: c.hide_overlays()
	if s.input.context == s.input.Context.OVERLAY: s.input.close_overlay()
	check.call(not c.tutorial.running() and not c.tutorial.replaying and c.tutorial.complete() and s.progression.level == lv0 and s.progression.exp == xp0 and s.stats.unspent == pts0 and s.meta.tutorial.granted == granted0, "replayed to its end (%d steps): its done steps moved on; no level, XP, points or grants twice; no next part %s" % [guard, str([c.tutorial.part, c.tutorial.step().get("id", ""), c.tutorial.frozen(), c.grimoire_panel.visible, s.input.context, s.input.overlay])])
	# Replay Part 3, stopped early: its seal never stays behind.
	c.replay_tutorial_part("breakthrough")
	while c.tutorial.talking(): c._tutorial_advance()
	check.call(c.tutorial.replaying and c.chant.locked(Breakthrough.TRAINING), "Replay Part 3: the seal again, to practise on")
	s.handle_action("pause")
	pm._on("skip")
	check.call(pm.skip_label.text.begins_with("Stop replaying Part 3"), "Skip during a replay: \"%s\"" % pm.skip_label.text)
	pm._on("skip_yes")
	await c.get_tree().process_frame
	check.call(not c.tutorial.running() and not c.chant.locked(Breakthrough.TRAINING) and c.tutorial.complete(), "stopped: no seal left behind, the tutorial still done")
	# Clean up.
	c.tutorial.stop()
	s.meta.path = keep_path
	s.meta.tutorial = keep.tutorial
	s.meta.unlocked = keep.unlocked
	s.meta.roster_free = keep.roster_free
	s.meta.owned = keep.owned
	s.grimoire.found.clear()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path + ".bak"))
	s.restart()

## [Sir, 2026-12-01] a step's event alone never moves it on: `ev` fired while its goal isn't met leaves the step as it was.
static func _fake(check: Callable, c: Node3D, ev: String, arg: String, label: String) -> void:
	var id0 := String(c.tutorial.step().get("id", ""))
	var wait := String(c.tutorial.step().get("wait", ""))
	c.tutorial_event(ev, arg)
	check.call(wait == ev and String(c.tutorial.step().get("id", "")) == id0, "%s: a fake \"%s\" (its goal not met) leaves the step as it was" % [label, ev])

## "Start Sandbox" [Sir, 2026-12-01] (forest suite): from mid-tutorial, the pause menu's confirm, then every tutorial
## ended (both profiles), a fresh run at the camp, the Wizard with every page, the Wizardess with MAIN, CIN and COUT,
## the Training Field open, switching free, loadouts from the pages; the Boss Node shortcut behind the spawn (Sandbox
## only, open, to the boss) leaves the route as it was.
static func run_sandbox(check: Callable, c: Node3D) -> void:
	const PortalWait = preload("res://tests/simulation/portal_wait.gd")
	const PageLibrary = preload("res://scripts/core/page_library.gd")
	var s: RefCounted = c.session
	var pm: CanvasLayer = c.pause_menu
	var me: String = s.settings.character
	var other: String = "wizardess" if me == "wizard" else "wizard"
	var mo: RefCounted = c.meta_for(other)
	var keep := {"tutorial": s.meta.tutorial.duplicate(true), "unlocked": s.meta.unlocked.duplicate(), "roster_free": s.meta.roster_free, "owned": s.meta.owned.duplicate()}
	var keep_o := {"tutorial": mo.tutorial.duplicate(true), "unlocked": mo.unlocked.duplicate(), "roster_free": mo.roster_free, "owned": mo.owned.duplicate()}
	check.call(c.map1.sandbox_portal == null or not is_instance_valid(c.map1.sandbox_portal), "no Sandbox: no shortcut portal behind the spawn")
	c.begin_tutorial() # a tutorial under way, to be cancelled
	c.story_ui.skip()
	s.step(DT)
	s.progression.level = 3
	s.progression.exp = 12
	check.call(me == "wizard" and c.tutorial.running(), "the Wizard, mid-tutorial (Part 1 running)")
	s.handle_action("pause")
	pm._on("sandbox")
	check.call(pm.buttons.sandbox.text == "Start Sandbox" and pm.sandbox_confirm.visible and pm.sandbox_label.text == pm.SANDBOX_ASK and pm.sandbox_yes.visible, "the pause menu: \"Start Sandbox\", asked first (\"%s\")" % pm.sandbox_label.text)
	pm._on("sandbox_yes")
	await c.get_tree().process_frame
	# 1. every tutorial ends, done in both saves' profiles
	check.call(not c.tutorial.running() and not c.tutorial_ui.talk_root.visible and not c.tutorial_ui.point_root.visible and not c.tutorial_ui.objective.visible and not c.story_ui.playing(), "1. the tutorial in progress is cancelled: no part, coach mark, objective or dialogue")
	check.call(c.tutorial.complete() and (s.meta.tutorial.done as Array).size() == 4 and (mo.tutorial.done as Array).size() == 4 and s.meta.sandbox and mo.sandbox, "1. both characters' tutorials marked done (it never starts again)")
	# 2. a fresh run at the camp
	check.call(c.map1.camp_loaded and c.rules.phase == "camp" and Vector2(c.player.global_position.x - c.spawn.at.x, c.player.global_position.z - c.spawn.at.z).length() < 0.5 and c.walk_t < 0.0 and c.hud.visible, "2. a fresh run at the foot of the stairs: no intro, no walk-in")
	check.call(s.progression.level == 3 and s.progression.exp == 12, "level and XP kept (3, 12 XP)")
	# 3. the Wizard: every page
	var g: RefCounted = s.grimoire
	check.call((PageLibrary.E_IDS as Array).all(func(id): return g.is_found(id) and g.is_unlocked(id)), "3. the Wizard owns and has unlocked every page (%d)" % (PageLibrary.E_IDS as Array).size())
	var lo: Dictionary = c.pcombat.loadout
	var spells: Array = ["spell_1", "spell_2", "spell_3", "spell_4"].map(func(sl): return String(lo[sl].id) if lo.get(sl) != null else "")
	check.call(lo.passive != null and String(lo.passive.id) == "main_function" and spells == ["scorch_and_burn", "cout_revelation", "int_initialized_blast", "bool_barrier"], "the Wizard's loadout from his pages, MAIN the passive (%s)" % str(spells))
	# 4. the Training Field open
	check.call(c.training.forest_open and c.training.forest_portal.visible and not c.chant_sealed("training"), "4. the Training Field: its portal up, unsealed")
	# 5. switching free
	for i in 240: s.step(DT)
	check.call(c.switch_block_reason() == "", "5. character switching allowed")
	# The shortcut: behind the spawn, open, to the Boss node; the route as it was.
	var sp: Node3D = c.map1.sandbox_portal
	var behind: Vector3 = sp.global_position - c.spawn.at if is_instance_valid(sp) else Vector3.ZERO
	check.call(is_instance_valid(sp) and behind.z > 3.0 and absf(behind.x) < 1.0 and not sp.sealed and String(sp.kind) == "boss", "the Sandbox's Boss Node portal stands 5 m behind the spawn, open")
	var route_before: Dictionary = c.route.state()
	await PortalWait.ready(c.get_tree(), sp)
	c.player.global_position = sp.global_position + sp.global_transform.basis.z.normalized() * 2.2
	c.player.velocity = Vector3.ZERO
	s.step(DT)
	c.publish(0.0)
	check.call(c.target_in_view().kind == "portal" and c.hud.prompt.text == "F  Enter", "near it: [F] Enter")
	c.try_interact(false)
	c.try_interact(true)
	c.try_interact(false)
	var guard := 0
	while c.portal_entry.active() and guard < 300:
		s.step(DT)
		await c.get_tree().physics_frame # the new chunk's ground is in the physics space as it would be in play
		guard += 1
	check.call(int(c.map1.chunk.get("node", -1)) == int(c.route.boss_id) and c.rules.phase == "boss" and c.boss() != null, "through it: straight to the Boss node, Mortis there")
	var after: Dictionary = c.route.state()
	var changed := []
	for k in (route_before.nodes as Array).size():
		if k == int(c.route.boss_id): continue
		if str(route_before.nodes[k]) != str(after.nodes[k]): changed.append(k)
	check.call(changed.is_empty(), "the route as it was: no chunk cleared or explored by the shortcut (%s)" % str(changed))
	var line: Array = c.route.main_line()
	var bkey: String = preload("res://scripts/core/breakthrough.gd").key(int(line[line.size() - 2].id), int(c.route.boss_id))
	check.call(c.chant.locked(bkey), "the route's own Boss Node portal is still sealed, to unlock the normal way")
	c.park_enemies()
	s.restart() # out of the fight (a death): back at the camp, the shortcut there again
	await c.get_tree().physics_frame
	check.call(c.map1.camp_loaded and is_instance_valid(c.map1.sandbox_portal), "a new run: the shortcut behind the spawn again")
	# 6. the Wizardess: MAIN, CIN and COUT only
	c.switch_character_now("wizardess")
	var g2: RefCounted = s.grimoire
	var unl: Array = (PageLibrary.E_IDS as Array).filter(func(id): return g2.is_unlocked(id))
	unl.sort()
	var lo2: Dictionary = c.pcombat.loadout
	var spells2: Array = ["spell_1", "spell_2", "spell_3", "spell_4"].filter(func(sl): return lo2.get(sl) != null).map(func(sl): return String(lo2[sl].id))
	spells2.sort()
	check.call(unl == ["cout_revelation", "main_function", "scorch_and_burn"] and s.meta.sandbox, "6. switched to the Wizardess: exactly MAIN, CIN and COUT unlocked (%s)" % str(unl))
	check.call(spells2 == ["cout_revelation", "scorch_and_burn"] and lo2.passive != null and String(lo2.passive.id) == "main_function", "her loadout from her pages: CIN and COUT, MAIN the passive")
	c.switch_character_now("wizard")
	# Clean up: both profiles as they were, no Sandbox.
	s.meta.tutorial = keep.tutorial
	s.meta.unlocked = keep.unlocked
	s.meta.roster_free = keep.roster_free
	s.meta.owned = keep.owned
	s.meta.sandbox = false
	mo.tutorial = keep_o.tutorial
	mo.unlocked = keep_o.unlocked
	mo.roster_free = keep_o.roster_free
	mo.owned = keep_o.owned
	mo.sandbox = false
	s.grimoire.found.clear()
	s.restart()
	await c.get_tree().physics_frame
