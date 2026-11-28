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

func _hud(c: Node3D, u: Dictionary) -> void:
	var m := {"level": 3, "rank": "E", "hp": 700.0, "max_hp": 1000.0, "mp": 40.0, "max_mp": 100.0, "mission": "", "espells": u}
	c.hud.refresh(m)

func run(c: Node3D) -> void:
	c.park_enemies()
	place(c, c.spawn.at, 0.0, 0.0)
	var hud = c.hud
	c.set_process(false) # the HUD shows only what this test feeds it
	# ---- HUD -------------------------------------------------------------------------------
	_hud(c, {"int": {"phase": "init", "t_left": 1.8, "beams": 3}, "extra_hp": 300.0, "extra_hp_max": 300.0, "extra_mp": 50.0, "extra_mp_max": 50.0})
	await frame()
	shot("hud-int-initialize.png")
	check(hud.spell_box.visible and hud.spell_title.text.contains("beams 3/5") and hud.spell_title.text.contains("1.8 s"), "INT Phase 1: the 3 s timer and the clicks (%s)" % hud.spell_title.text)
	check(hud.hp_bar.extra.visible and is_equal_approx(hud.hp_bar.extra.size.x, (hud.BAR_W - 4) * 0.3) and hud.hp_bar.label.text.contains("+300"), "MAIN FUNCTION: the extra HP band on top of the bar (%s)" % hud.hp_bar.label.text)
	_hud(c, {"int": {"phase": "blast", "beams_left": 2}})
	await frame()
	check(hud.spell_title.text.contains("2 beams left") and not hud.hp_bar.extra.visible, "INT Phase 2: the beams left (%s)" % hud.spell_title.text)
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
	await frame()
	check(hud.spell_title.text.contains("2.3 / 5 s") and is_equal_approx(hud.spell_meter_fill.size.x, (hud.SPELL_W - 20) * 0.46), "CIN: the Burn charge meter, 0-5 s (%s)" % hud.spell_title.text)
	check(hud.barrier_bar.back.visible and hud.barrier_bar.label.text == "Barrier 1500/2000", "BOOL: the Barrier's HP (%s)" % hud.barrier_bar.label.text)
	shot("hud-cin-barrier.png")
	_hud(c, {"reserve": {"hp": 150.0, "mp": 20.0, "pct": 0.15, "fills_in": 3.0}, "barrier": {"on": false, "hp": 2000.0, "max": 2000.0}})
	await frame()
	check(hud.hp_bar.ghost.visible and is_equal_approx(hud.hp_bar.ghost.size.x, (hud.BAR_W - 4) * 0.15) and hud.mp_bar.ghost.visible and not hud.spell_box.visible, "VARIABLE: the see-through reserve on both bars; no phase: no readout")
	check(not hud.barrier_bar.back.visible, "a full Barrier that is down is not shown")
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
