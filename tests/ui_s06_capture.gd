extends "res://tests/render/run_render.gd"
## S-06 [Sir, 2026-11-28]: the E-rank spells' UI at 1920 x 1080. The HUD's phase
## readouts (INT, DOUBLE, CIN), the Barrier, VARIABLE's reserve and MAIN
## FUNCTION's extra layer, fed with ui_state-shaped data; then each of the ten
## pages in view mode (description, cost, cooldown, lesson word for word).
##   godot --path . --resolution 1920x1080 res://tests/ui_s06_capture.tscn -- --out=<dir>

const E_PAGES := ["main_function", "cout_revelation", "scorch_and_burn", "variable_medical_reserve", "int_initialized_blast",
	"double_initialized_strike", "bool_barrier", "char_rune_amplification", "string_curse_of_ra", "const_life_drain"]
const SPEC := "res://production/skills/e_rank_spells.md"

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=").replace("\\", "/").trim_suffix("/") + "/"
	get_window().size = Vector2i(1920, 1080)
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.external_driver = true
	main.fixed_map_seed = 7
	add_child(main)
	run.call_deferred(main)

## The sheet's "Lesson descriptions (in-game)" table: concept word -> text.
func _lessons() -> Dictionary:
	var out := {}
	var f := FileAccess.open(SPEC, FileAccess.READ)
	if f == null: return out
	var on := false
	for line in f.get_as_text().split("\n"):
		if line.begins_with("## Lesson descriptions"): on = true
		elif line.begins_with("## "): on = false
		elif on and line.begins_with("| ") and not line.begins_with("| Spell") and not line.begins_with("|---"):
			var cells := line.split("|")
			if cells.size() >= 3: out[cells[1].strip_edges()] = cells[2].strip_edges()
	return out

func _hud(c: Node3D, u: Dictionary, left := false) -> void:
	var m := {"wand_left": left, "xp": 75, "xp_required": c.session.progression.exp_required(3), "level": 3, "rank": "E", "hp": 700.0, "max_hp": 1000.0, "mp": 40.0, "max_mp": 100.0, "mission": "Defeat 20 enemies (8/20)", "in_combat": true, "espells": u}
	if u.has("barrier"):
		m.spell_notices = ["The Barrier is still mending"]
	var phase: Dictionary = c.hud.spell_readout(u)
	if not phase.is_empty():
		m.channel = {"label": "Legacy channel readout", "frac": 0.5}
	c.hud.refresh(m)
	for panel in [c.hud.objective_card, c.hud.combat_card]:
		panel.get_node("Motion").advance(0.3)
	for panel in c.hud._spell_notices.values():
		panel.get_node("Motion").advance(0.3)
	if not phase.is_empty():
		check(not c.hud.cast_bar.back.visible, "phase card owns the channel readout")
		c.hud.spell_box.get_node("Motion").advance(0.22) # capture the settled, readable card

func run(c: Node3D) -> void:
	c.park_enemies()
	place(c, c.spawn.at, 0.0, 0.0)
	var hud = c.hud
	c.set_process(false) # the HUD shows only what this test feeds it
	# ---- HUD -------------------------------------------------------------------------------
	_hud(c, {"int": {"phase": "init", "t_left": 1.8, "beams": 3}, "extra_hp": 300.0, "extra_hp_max": 300.0, "extra_mp": 50.0, "extra_mp_max": 50.0})
	await frame()
	shot("hud-int-initialize.png")
	if "--progress-motion" in OS.get_cmdline_user_args():
		await _capture_progression(hud)
	check(hud.vitals.is_ancestor_of(hud.progress_card) and hud.objective_card.global_position.y < 30, "progression lives on the wand; objectives occupy the upper-left slot")
	check(hud.progress_card.size.x > hud.objective_card.size.x and hud.progress_card.size.y > hud.objective_card.size.y, "progression is larger than the single-objective card")
	check(hud.combat_card.visible and is_equal_approx(hud.combat_card.global_position.y, 20.0) and is_equal_approx(hud.combat_card.get_global_rect().end.x, 1896.0), "combat appears at top right")
	var phase_rect: Rect2 = hud.spell_box.get_global_rect()
	check(absf(phase_rect.get_center().x - 960.0) < 2.0 and absf(phase_rect.end.y - 1060.0) < 2.0, "spell card centred at the bottom margin")
	check(hud.spell_box.visible and hud.spell_title.text.contains("beams 3/5") and hud.spell_title.text.contains("1.8 s"), "INT Phase 1: the 3 s timer and the clicks (%s)" % hud.spell_title.text)
	check(is_equal_approx(hud.vitals.hp.w, 300.0) and hud.vitals.shown_numbers().hp == 1000, "MAIN FUNCTION: the amber extra-HP segment on the wand vitals (700 + 300 = %d)" % hud.vitals.shown_numbers().hp)
	_hud(c, {"int": {"phase": "blast", "beams_left": 2}})
	c.hud.on_code_traced(1, "int beams = 2;", &"step")
	await frame()
	check(hud.spell_title.text.contains("2 beams left") and is_equal_approx(hud.vitals.hp.w, 0.0), "INT Phase 2: the beams left (%s)" % hud.spell_title.text)
	shot("hud-int-blast.png")
	_hud(c, {"double": {"phase": "init", "t_left": 2.2, "level": 3, "mult": 1.5, "mp_next": 80}})
	await frame()
	check(hud.spell_title.text.contains("LEVEL 3") and hud.spell_title.text.contains("1.50×") and hud.spell_title.text.contains("80 MP") and hud.spell_hint.text.contains("RMB: ready the Strike"), "DOUBLE: level, multiplier, the next click's MP, RMB prompt (%s | %s)" % [hud.spell_title.text, hud.spell_hint.text])
	shot("hud-double.png")
	# [S-08 playtest] the 1 s preparation, then the Strike waits for LMB; INT's beams prepare too
	_hud(c, {"double": {"phase": "prep", "prep_left": 0.4, "level": 3, "mult": 1.5}})
	await frame()
	check(hud.spell_title.text.begins_with("PREPARING") and is_equal_approx(hud.spell_meter_fill.size.x, (hud.SPELL_W - 20) * 0.6), "DOUBLE preparing: a 1 s bar (%s)" % hud.spell_title.text)
	shot("hud-double-prep.png")
	_hud(c, {"double": {"phase": "ready", "level": 3, "mult": 1.5}})
	await frame()
	check(hud.spell_title.text.begins_with("STRIKE READY") and hud.spell_hint.text == "LMB: Strike", "DOUBLE ready: LMB fires (%s | %s)" % [hud.spell_title.text, hud.spell_hint.text])
	shot("hud-double-ready.png")
	_hud(c, {"int": {"phase": "prep", "prep_left": 0.75, "beams": 4}})
	await frame()
	check(hud.spell_title.text.begins_with("PREPARING") and hud.spell_title.text.contains("4 beams") and is_equal_approx(hud.spell_meter_fill.size.x, (hud.SPELL_W - 20) * 0.25), "INT preparing: a 1 s bar (%s)" % hud.spell_title.text)
	shot("hud-int-prep.png")
	_hud(c, {"cin_charge": 0.46, "barrier": {"on": true, "hp": 1500.0, "max": 2000.0}})
	c.hud.on_code_traced(1, "return 0;", &"step")
	await frame()
	check(hud.spell_title.text.contains("2.3 / 5 s") and is_equal_approx(hud.spell_meter_fill.size.x, (hud.SPELL_W - 20) * 0.46), "CIN: the Burn charge meter, 0-5 s (%s)" % hud.spell_title.text)
	check(hud.vitals.shown_numbers().shield_on and hud.vitals.shown_numbers().shield == 1500, "BOOL: the shield lane over HP with the Barrier's 1500")
	shot("hud-cin-barrier.png")
	var refusal: Control = hud._spell_notices["The Barrier is still mending"]
	check(refusal.get_global_rect().end.y <= hud.spell_box.global_position.y and hud.trace.get_global_rect().end.y <= refusal.global_position.y, "trace and refusal toast are above the Burn Charge card")
	for left in [false, true]:
		for shield_on in [false, true]:
			_hud(c, {"barrier": {"on": shield_on, "hp": 1500, "max": 2000}}, left)
			hud._sync_spell_notices([])
			c.pcombat.rig.book_right = left
			await frame()
			var strip: Control = hud.progress_card
			var seam: Vector2 = hud.vitals.point(-2, -16 if shield_on else -2)
			var edge: Vector2 = strip.get_global_transform() * Vector2(0, strip.size.y)
			check(edge.distance_to(seam) < 0.1 and (edge.x < 960) == left, "header touches the active vitals lane on the selected side")
			if shield_on and not left: shot("combined-shield-hud.png")
	_hud(c, {"reserve": {"hp": 150.0, "mp": 20.0, "pct": 0.15, "fills_in": 3.0}, "barrier": {"on": false, "hp": 2000.0, "max": 2000.0}})
	await frame()
	check(is_equal_approx(hud.vitals.hp.z, 150.0) and is_equal_approx(hud.vitals.mp.z, 20.0) and not hud.spell_box.visible, "VARIABLE: the see-through reserve on both lanes; no phase: no readout")
	check(not hud.vitals.shown_numbers().shield_on, "a Barrier that is down is not shown")
	shot("hud-variable-reserve.png")
	_hud(c, {})
	c.set_process(true)
	# ---- the ten pages ----------------------------------------------------------------------
	var lessons := _lessons()
	check(lessons.size() == 10, "the sheet has ten lesson descriptions (%d)" % lessons.size())
	var ids: Array = E_PAGES.filter(func(id): return c.session.grimoire.page(id) != null)
	check(ids.size() == 10, "all ten E-rank pages exist (%s)" % str(ids))
	if ids.is_empty():
		finish()
		return
	for id in ids: # the five Code Assembly pages start unfound: open them all, as after solving each
		c.session.grimoire.find(id)
		c.session.grimoire.unlock(id)
	c.session.handle_action("grimoire")
	var vw: Node = c.grimoire_panel.view
	var rig = c.pcombat.rig
	for i in int((vw.TUCK_WAIT_S + vw.RISE_S * 0.3) * 60.0):
		if rig: rig.step(1.0 / 60.0)
		vw.step(1.0 / 60.0)
	for i in int(vw.OPEN_TOTAL_S * 60.0): vw.step(1.0 / 60.0)
	for id in ids:
		c.grimoire_panel.select_page(id)
		for i in 4: await frame()
		var rp: Node = vw.right_vp
		var pg: Resource = c.session.grimoire.page(id)
		var strip := ""
		var s: Node = rp.find_child("InfoStrip", true, false)
		if s: for rt in s.find_children("*", "RichTextLabel", true, false): strip += (rt as RichTextLabel).get_parsed_text() + " | "
		var lesson_ok := false
		var want := String(lessons.get(String(pg.title).get_slice(":", 0).strip_edges(), "")).replace("`", "")
		for rt in rp.find_children("*", "RichTextLabel", true, false):
			if want != "" and (rt as RichTextLabel).get_parsed_text().strip_edges() == want: lesson_ok = true
		var desc: Label = rp.find_child("Description", true, false)
		check(desc != null and desc.text == pg.description and strip.contains("Cooldown"), "%s: description and cooldown (%s)" % [id, strip])
		check(lesson_ok, "%s: the lesson description, word for word" % id)
		check(rp.find_child("cv_value_n", true, false) == null and rp.find_child("CodePair", true, false) == null or not (pg.code_lines as Array).is_empty(), "%s: no code-values editor, no empty example box" % id)
		shot("page-%s.png" % id)
		var body: ScrollContainer = c.grimoire_panel.page_control("PageBody")
		if body and body.get_v_scroll_bar().max_value > body.size.y + 4:
			body.scroll_vertical = int(body.get_v_scroll_bar().max_value)
			for i in 3: await frame()
			shot("page-%s-end.png" % id)
	finish()


## Deterministic close-ups of the widget on the live first-person canvas.
func _capture_progression(hud: CanvasLayer) -> void:
	var strip = hud.progress_card
	strip.reset_silent()
	strip.refresh("E", 1, 12, 50)
	for i in 88:
		match i:
			12: strip.refresh("E", 1, 37, 50)
			37: strip.refresh("E", 2, 12, 123)
			63: strip.refresh("D", 2, 12, 123)
		strip.set_process(false)
		strip._process(0.05)
		await RenderingServer.frame_post_draw
		var crop := Rect2i((strip.get_global_transform() * Rect2(Vector2.ZERO, strip.size)).grow(8))
		var image := get_viewport().get_texture().get_image().get_region(crop)
		check(image.save_png(out_dir + "motion-%03d.png" % i) == OK, "progress frame %d" % i)
		if i == 12: check(strip.fill > 0.24 and strip.fill < strip.target and strip._rank_flash == 0.0, "XP animates only the player lane")
		if i == 37: check(strip._level_flash > 0.0 and strip._rank_flash == 0.0, "player level cue")
		if i == 63: check(strip._rank_flash > 0.0 and strip._level_flash == 0.0, "adventurer promotion cue")
