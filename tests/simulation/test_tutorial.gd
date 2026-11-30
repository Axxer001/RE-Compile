extends RefCounted
## The tutorial, phase 1 [Sir, 2026-11-30; docs/plan-tutorial.md §1, §8, §10]: the data format, the step runner
## (talk lines, point steps that wait on an action), the gating with its reasons, the saved progress (a part
## resumes at its start; one tutorial per save), and the dialogue in the arena: talking pauses the world, [Space]
## finishes a line then advances it and never jumps, Esc pauses mid-dialogue, a callout points without blurring.

const Tutorial = preload("res://scripts/core/tutorial.gd")
const MetaProfile = preload("res://scripts/core/meta_profile.gd")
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
			var ok := st in ["talk", "point"] and String(s.get("id", "")) != ""
			if st == "talk": ok = ok and not (s.get("lines", []) as Array).is_empty() and (s.lines as Array).all(func(l): return String(l.get("text", "")).length() in range(1, 121) and String(l.get("mood", "calm")) in ["calm", "excited", "warning"])
			if st == "point": ok = ok and String(s.get("target", "")) != "" and String(s.get("wait", "")) != "" and String(s.get("title", "")) != "" and String(s.get("text", "")) != ""
			if not ok: bad.append("%s/%s" % [p, s.get("id", "?")])
	check.call(found >= 1 and bad.is_empty(), "the tutorial data: %d part file(s), every step a talk (short lines, a mood) or a point (target, wait, title, text) %s" % [found, str(bad)])

	# ---- the runner on a fresh profile ----
	var meta := MetaProfile.new()
	var t := Tutorial.new(meta)
	check.call(t.next_part() == "pages" and not t.complete() and t.blocked("grimoire") == "", "a fresh save: the tutorial starts at Part 1; nothing is gated before it runs")
	t.start("pages")
	var l0 := String(t.line().get("text", ""))
	check.call(t.running() and t.talking() and l0 != "" and t.blocked("grimoire") != "" and t.blocked("interact") == "" and meta.tutorial.at == "pages", "Part 1 runs: the Grimoire talks; a gated action is refused with a reason (%s), an ungated one isn't" % t.blocked("grimoire"))
	var n_lines: int = (t.step().lines as Array).size()
	for i in n_lines: t.advance()
	check.call(t.pointing() and String(t.step().id) == "pick_main" and t.blocked("grimoire") == "First pick up the glowing page on the path." and t.blocked("interact") == "", "after the last line, a callout step: it waits for the page; the Grimoire stays shut, with the step's reason")
	var wrong := t.notify("page_found", "cout_revelation") or t.notify("book_opened")
	check.call(not wrong and String(t.step().id) == "pick_main" and not t.advance(), "the wrong action (or Space) doesn't move a callout step on")
	t.notify("page_found", "main_function")
	check.call(String(t.step().id) == "open_book" and t.blocked("toggle_book") == "" and t.blocked("grimoire") != "", "the right action does; the next step allows [Q] (and still refuses the rest)")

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
	var cam: Camera3D = c.get_viewport().get_camera_3d()
	var page_mark := Node3D.new() # the page on the path, in view (the callout's world target)
	c.add_child(page_mark)
	page_mark.global_position = cam.global_position - cam.global_basis.z * 5.0 + cam.global_basis.x * 1.5
	page_mark.add_to_group("world:page:main_function")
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
	await c.get_tree().process_frame
	check.call(ui.style == "point" and not ui.talk_root.visible and ui.point_root.visible and ui.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED and s.input.context == s.input.Context.GAMEPLAY and s.run.time > t0, "a callout: no blur, the model off, the world runs again")
	check.call(ui.bubble_title.text == "Pick up the page" and ui.bubble_key.text == "Press [F]" and not ui.bubble_close.visible and ui.arrow.from.distance_to(ui.arrow.to) > 4.0, "the callout: a title, what to do, the key, an arrow (no ×: not optional)")
	check.call(ui.target_on and ui.halo.visible and ui.shade[0].visible and ui.target_rect.has_point(cam.unproject_position(page_mark.global_position)), "the target in view: outlined and lit, the rest dimmed a little")
	var nt0: String = c.notice
	s.handle_action("grimoire")
	check.call(not c.grimoire_panel.visible and c.notice == "First pick up the glowing page on the path.", "a gated action shows the reason: %s (was %s)" % [c.notice, nt0])
	c.tutorial_event("page_found", "main_function")
	check.call(String(c.tutorial.step().id) == "open_book", "doing the step's action moves the tutorial on")
	c.tutorial.stop()
	s.step(DT)
	check.call(ui.style == "" and not ui.point_root.visible and s.input.context == s.input.Context.GAMEPLAY, "stopped: the dialogue is gone, the game as it was")
	page_mark.queue_free()
	s.meta.tutorial = keep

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
	var bad := scenes.filter(func(sc): return String(sc.get("caption", "")) == "" or String(sc.get("image", "")) != "res://assets/story/story_%02d_%s.png" % [scenes.find(sc) + 1, sc.id] or not (sc.get("lines", []) as Array).size() in [1, 2] or (sc.lines as Array).any(func(l): return String(l.get("speaker", "")) != "narrator" or String(l.get("text", "")).length() > 120))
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

## Phase 3 [plan-tutorial §3-5]: the magical preview. The three step builders (a page unlock, a stat chant, a
## Breakthrough) end on the whole solution with a reason for every step; the panel plays by itself, [Space] skips
## a step, the end offers Replay and Got it.
static func run_preview(check: Callable, c: Node3D) -> void:
	const MagicPreview = preload("res://scripts/ui/magic_preview.gd")
	const CodeAssembly = preload("res://scripts/core/code_assembly.gd")
	const ChantEngine = preload("res://scripts/core/chant_engine.gd")
	const Breakthrough = preload("res://scripts/core/breakthrough.gd")
	var v: Dictionary = CodeAssembly.variants("variable_medical_reserve")[0]
	var a := MagicPreview.for_assembly(v)
	check.call(a.size() == (v.lines as Array).size() + 1 and a[-2].lines == v.lines and a.all(func(st): return String(st.reason) != "") and String(a[-1].reason).contains(String(v.output).strip_edges()), "page unlock: one step a line, each with its reason, then the run (%d steps)" % a.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var pr: Dictionary = ChantEngine.draw(1, ["scorch_and_burn", "variable_medical_reserve"], rng)
	var ch := MagicPreview.for_chant(pr)
	var last: String = "\n".join(PackedStringArray(ch[-1].lines))
	check.call(ch.size() == (pr.answers as Array).size() + 1 and not last.contains("[?") and String(ch[1].reason).begins_with("Line %d needs " % (int(pr.at[0]) + 1)), "stat chant: the blanks, then each filled with why (%s)" % String(ch[1].reason))
	var bp: Dictionary = Breakthrough.problem_by_id(String((Breakthrough.bank().problems as Array)[0].id))
	var bt := MagicPreview.for_breakthrough(bp, c.chant_hud.SKELETON)
	var typed: String = "\n".join(PackedStringArray(bt[-1].lines))
	check.call(Breakthrough.check(bp, typed).ok and String(bt[0].reason).contains("inside main") and bt.size() >= 3, "Breakthrough: the frame, then the chant typed line by line; the last step is a program the seal accepts")
	var pv: CanvasLayer = c.preview
	pv.auto = false
	var ended := []
	pv.finished.connect(func() -> void: ended.append(true), CONNECT_ONE_SHOT)
	check.call(pv.play("Unlocking MEDICAL RESERVE", a) and pv.playing() and pv.step_i == 0 and not pv.replay_btn.visible, "the preview opens on its first step")
	pv.advance(0.2)
	check.call(pv.typed() > 0 and pv.typed() < String(a[0].lines[0]).length() and pv.code_label.text.contains("▌"), "the step's line types in (%d characters)" % pv.typed())
	pv.advance(MagicPreview.STEP_S)
	check.call(pv.step_i == 1, "after a step's time, the next step by itself")
	var sp := InputEventKey.new()
	sp.physical_keycode = KEY_SPACE
	sp.pressed = true
	pv._input(sp)
	check.call(pv.step_i == 2 and pv.counter.text == "Step 3 of %d" % a.size() and pv.reason_label.text == String(a[2].reason), "[Space] skips to the next step; the reason and the count follow")
	for i in a.size() + 2: pv.next_step()
	check.call(pv.done and pv.replay_btn.visible and pv.ok_btn.visible, "at the end: Replay and Got it")
	pv.replay_btn.pressed.emit()
	check.call(pv.step_i == 0 and not pv.done, "Replay plays it again from the start")
	pv.ok_btn.pressed.emit()
	check.call(not pv.playing() and ended == [true], "Got it closes it")
	pv.auto = true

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
	for i in 30: ui._process(1.0 / 60.0)
	check.call(ui.style == "point" and ui.voice.voice.is_empty(), "callouts are silent")
	c.tutorial.stop()
	s.meta.tutorial = keep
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

## "Restart Tutorial" [Sir, 2026-12-01; plan-tutorial §8], in the built world (forest suite): the pause menu asks first
## (and says why when it can't), then the save's tutorial is back to not done, the intro plays from panel 1 and Part 1
## starts after it, at the foot of the stairs. Nothing is taken away (pages, level, XP, the Training Field) and no
## reward is paid twice; switching is locked again until the tutorial is done.
static func run_restart(check: Callable, c: Node3D) -> void:
	const Breakthrough = preload("res://scripts/core/breakthrough.gd")
	var s: RefCounted = c.session
	var pm: CanvasLayer = c.pause_menu
	var st: CanvasLayer = c.story_ui
	# Arrange: a save that finished the tutorial and was paid its rewards, mid-run, up the path with the field open.
	var keep: Dictionary = s.meta.tutorial.duplicate(true)
	var keep_unlocked: Array = s.meta.unlocked.duplicate()
	s.meta.tutorial = {"done": ["pages", "stat_chant", "breakthrough", "combat"], "at": "", "granted": ["level2", "page:main_function"]}
	s.meta.unlock("bool_barrier")
	var unlocked: Array = s.meta.unlocked.duplicate()
	s.progression.level = 3
	s.progression.exp = 40
	if c.chant.locked(Breakthrough.TRAINING): c.chant_unlock(Breakthrough.TRAINING)
	c.player.global_position = c.spawn.at + Vector3(0, 0, -6)
	check.call(c.switch_block_reason() == "", "before: a finished tutorial leaves switching free")
	# The menu: the button, then the in-menu confirm.
	s.handle_action("pause")
	check.call(pm.visible and pm.buttons.has("tutorial") and pm.buttons.tutorial.text == "Restart Tutorial" and not pm.confirm.visible, "the pause menu has a \"Restart Tutorial\" button")
	pm._on("tutorial")
	check.call(pm.confirm.visible and pm.confirm_label.text == pm.TUTORIAL_ASK and pm.confirm_yes.visible and pm.visible and (s.meta.tutorial.done as Array).size() == 4, "pressed: it asks \"%s\" in the menu; nothing has changed yet" % pm.confirm_label.text)
	pm._on("tutorial_no")
	pm._on("resume")
	check.call(not pm.visible and pm.confirm.visible == false and (s.meta.tutorial.done as Array).size() == 4, "Cancel (then Resume): nothing restarted")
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
	check.call((tu.done as Array).is_empty() and String(tu.at) == "pages" and not c.tutorial.complete(), "confirmed: all 4 parts not done again, Part 1 under way (%s)" % str(tu))
	check.call(st.playing() and st.scene_i == 0 and st.line_i == 0 and not pm.visible and not s.paused(), "the intro plays from panel 1")
	check.call(c.player.global_position.distance_to(c.spawn.at) < 1.0, "back at the field before Stillmoon Heights (the foot of the stairs)")
	check.call(s.meta.unlocked == unlocked and s.progression.level == 3 and s.progression.exp == 40 and not c.chant.locked(Breakthrough.TRAINING), "nothing taken away: the unlocked pages, level 3, 40 XP, the Training Field open")
	check.call(not c.tutorial.grant("level2") and not c.tutorial.grant("page:main_function") and (tu.granted as Array).size() == 2, "rewards already paid stay paid: the level-2 XP and the page are never granted twice")
	check.call(c.switch_block_reason() == "Finish the tutorial first", "character switching is locked again until it's done")
	st.skip()
	s.step(1.0 / 60.0)
	check.call(not st.playing() and c.tutorial.running() and c.tutorial.part == "pages" and c.tutorial.step_i == 0, "after the intro: Part 1 starts")
	var m2 := preload("res://scripts/core/meta_profile.gd").new() # the ledger survives a save and load
	var path := "user://test_tutorial_restart.cfg"
	s.meta.save(path)
	m2.path = path
	m2.load_from(path)
	check.call((m2.tutorial.get("granted", []) as Array).has("level2") and String(m2.tutorial.at) == "pages", "saved and loaded: Part 1 under way, the paid rewards remembered")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	# Clean up for the suites after.
	c.tutorial.stop()
	s.meta.tutorial = keep
	s.meta.unlocked = keep_unlocked
	s.restart()
