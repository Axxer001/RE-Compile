extends CanvasLayer
# The in-game HUD (Grimoire MVP P7, handoff §7). Presentation only: main
# builds a view model each tick and calls refresh(); nothing here changes the
# simulation.
#   top-left      Lvl N | Rank X and, under it, the player's buffs and debuffs,
#                 each icon with a remaining-time sweep [R12]
#   wand side     the animated wand vitals (scenes/ui/wand_vitals/): HP, MP, their
#                 bonus and reserve segments and the Barrier's shield lane, beside
#                 the wand's hand [2026-11-29; replaces the HP/MP bars and Barrier meter]
#   bottom-centre spell phases below cast refusals and code traces; top-right encounter state
#   (no action bar since 2026-11-20: the held grimoire's pages show the
#   loadout, cooldowns and ready state)
#   top-centre    notifications (newest at the bottom), the interaction prompt
#   bottom-centre the code trace (S-02): the line of code each cast ran, fading

const SkillCard = preload("res://scenes/ui/notice_card/notice_card.tscn")
const StatusIcons = preload("res://scripts/ui/status_icons.gd")
const WandVitals = preload("res://scenes/ui/wand_vitals/wand_vitals.tscn")
const TraceLine = preload("res://scripts/ui/trace_line.gd")
const SLOT_PX := 58
const STATUS_PX := 20
const MAX_NOTICES := 4

const ProgressionStrip = preload("res://scripts/ui/progression_strip.gd")
var progress_card: ProgressionStrip
var objective_card: PanelContainer # gone [Sir, 2026-11-30]: no Objectives panel; stays null
var combat_card: PanelContainer
var combat_text: Label
var spell_column: VBoxContainer
var _spell_notices: Dictionary = {}
var vitals: Control           # the animated wand vitals (WandVitals scene) [2026-11-29]
var _spells: Object           # the ESpells whose barrier_broken latches the shield's break
var mission: Label               # the mission's text, kept for the logic that reads it; never shown [Sir, 2026-11-30]
var prompt: Label
var notice_box: VBoxContainer
var status_row: HBoxContainer # the player's buffs and debuffs [R12]
var cross: Label
var pause_label: Label
var cast_bar: Dictionary      # {back, fill, label}: Dragon's Breath / Explosion progress [2026-11-14]
const CAST_W := 250.0
const SPELL_W := 310.0
const PIP_PX := 19.0
const CIN_FULL_S := 5.0           # Burn's full charge (ui_state gives 0..1)
const INIT_S := 3.0               # INT / DOUBLE Initialize (the meter's full width)
const PREP_S := 1.0               # INT / DOUBLE preparation after Initialize [S-08 playtest]
var spell_box: PanelContainer     # the active spell's phase readout: INT / DOUBLE / CIN [S-06]
var _phase_key: String = ""
var _skill_tag: Label
var _seal: TextureRect
var _motion: AnimationPlayer
var spell_title: Label
var spell_pips: HBoxContainer
var spell_meter: ColorRect
var spell_meter_fill: ColorRect
var spell_hint: Label
const TRACE_W := 960.0
var trace: TraceLine              # the code trace line (S-02), fed by main's code_traced signal
var _now := 0.0                # the game time of the last refresh: trace events are stamped with it

func _ready() -> void:
	layer = 1
	cross = Label.new()
	cross.text = "+"
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.add_theme_font_size_override("font_size", 17)
	add_child(cross)
	var left := VBoxContainer.new()
	left.position = Vector2(24, 20)
	left.custom_minimum_size.x = 258
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_theme_constant_override("separation", 8)
	add_child(left)
	# The Objectives panel is removed on every map [Sir, 2026-11-30]; the mission's progress still runs
	# (Progression.mission, the rank-up), its text kept on a label that is never drawn.
	mission = Label.new()
	mission.name = "MissionText"
	mission.visible = false
	add_child(mission)
	status_row = HBoxContainer.new()
	status_row.name = "StatusRow"
	status_row.add_theme_constant_override("separation", 4)
	status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(status_row)
	combat_card = _plaque(self, "ENCOUNTER", Color("#ff7666"))
	combat_card.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	combat_card.offset_left = -214
	combat_card.offset_right = -24
	combat_card.offset_top = 20
	combat_card.offset_bottom = 20
	combat_text = combat_card.get_node("%Message")
	combat_card.hide()
	vitals = WandVitals.instantiate()
	add_child(vitals)
	progress_card = vitals.progression
	notice_box = VBoxContainer.new()
	notice_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	notice_box.position += Vector2(-300, 180) # below the level/rank banner [R15]
	notice_box.custom_minimum_size = Vector2(600, 0)
	notice_box.add_theme_constant_override("separation", 4)
	add_child(notice_box)
	var feedback := VBoxContainer.new()
	feedback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(feedback)
	feedback.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	feedback.offset_left = -TRACE_W * 0.5
	feedback.offset_right = TRACE_W * 0.5
	feedback.offset_top = -20
	feedback.offset_bottom = -20
	feedback.grow_vertical = Control.GROW_DIRECTION_BEGIN
	feedback.alignment = BoxContainer.ALIGNMENT_END
	feedback.add_theme_constant_override("separation", 5)
	prompt = Label.new()
	prompt.add_theme_font_size_override("font_size", 14)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback.add_child(prompt)
	trace = TraceLine.new()
	feedback.add_child(trace)
	# No loadout bar [Sir, 2026-11-20]: the held grimoire's live page ink shows the
	# open page, its cooldowns and ready state.
	var cb := ColorRect.new()
	cb.name = "CastBar"
	cb.color = Color(0.05, 0.05, 0.07, 0.8)
	cb.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	cb.position += Vector2(-CAST_W * 0.5, -SLOT_PX - 64)
	cb.size = Vector2(CAST_W, 12)
	cb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cb.visible = false
	add_child(cb)
	var cf := ColorRect.new()
	cf.color = Color(1.0, 0.55, 0.15)
	cf.position = Vector2(2, 2)
	cf.size = Vector2(CAST_W - 4, 8)
	cf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cb.add_child(cf)
	var cl := Label.new()
	cl.position = Vector2(0, -24)
	cl.size = Vector2(CAST_W, 22)
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cl.add_theme_font_size_override("font_size", 12)
	cl.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	cl.add_theme_constant_override("outline_size", 4)
	cb.add_child(cl)
	cast_bar = {"back": cb, "fill": cf, "label": cl}
	_build_spell(feedback)
	pause_label = Label.new()
	pause_label.add_theme_font_size_override("font_size", 14)
	pause_label.text = "PAUSED  -  ESC to resume"
	pause_label.set_anchors_preset(Control.PRESET_CENTER)
	pause_label.position += Vector2(-120, -60)
	pause_label.visible = false
	add_child(pause_label)
	_bind_trace.call_deferred()

# Listens to the host's code_traced(cast_id, text, tone) when it has one; until
# Gameplay & World adds it, the trace stays empty (no error).
func _bind_trace() -> void:
	var host := get_parent()
	if host and host.has_signal("code_traced") and not host.is_connected("code_traced", on_code_traced):
		host.connect("code_traced", on_code_traced)

func on_code_traced(cast_id: int, text: String, tone: StringName = &"step") -> void:
	trace.push(cast_id, text, tone, _now)

func _compact_card(card: PanelContainer) -> void:
	var frame: StyleBox = card.get_theme_stylebox("panel").duplicate()
	frame.content_margin_top = 6
	frame.content_margin_bottom = 6
	frame.content_margin_left = 10
	frame.content_margin_right = 10
	card.add_theme_stylebox_override("panel", frame)
	card.get_node("%Title").add_theme_font_size_override("font_size", 12)
	card.get_node("%Message").add_theme_font_size_override("font_size", 20)
	card.get_node("%Detail").add_theme_font_size_override("font_size", 13)

func _plaque(parent: Node, caption: String, accent: Color) -> PanelContainer:
	var card: PanelContainer = SkillCard.instantiate()
	parent.add_child(card)
	_compact_card(card)
	var title: Label = card.get_node("%Title")
	title.text = caption
	title.add_theme_color_override("font_color", accent)
	card.get_node("%Accent").self_modulate = accent
	return card

func _sync_spell_notices(entries: Array) -> void:
	if entries.is_empty() and _spell_notices.is_empty(): return
	for key in _spell_notices.keys():
		if key not in entries:
			var old: Control = _spell_notices[key]
			spell_column.remove_child(old)
			old.queue_free()
			_spell_notices.erase(key)
	for key in entries:
		if _spell_notices.has(key): continue
		var card := _plaque(spell_column, "CAST UNAVAILABLE", Color("#ff9d76"))
		spell_column.move_child(card, spell_box.get_index())
		var label: Label = card.get_node("%Message")
		label.text = key
		label.add_theme_font_size_override("font_size", 17)
		card.get_node("Motion").play(&"rejected")
		_spell_notices[key] = card

func _build_spell(feedback: VBoxContainer) -> void:
	spell_column = VBoxContainer.new()
	spell_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spell_column.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	spell_column.custom_minimum_size.x = SPELL_W + 47
	feedback.add_child(spell_column)
	spell_column.add_theme_constant_override("separation", 6)
	spell_box = SkillCard.instantiate()
	spell_box.name = "SpellHud"
	spell_column.add_child(spell_box)
	_compact_card(spell_box)
	spell_box.hide()
	_skill_tag = spell_box.get_node("%Title")
	_seal = spell_box.get_node("%Accent")
	_motion = spell_box.get_node("Motion")
	spell_title = spell_box.get_node("%Message")
	spell_hint = spell_box.get_node("%Detail")
	spell_hint.show()
	var col: VBoxContainer = spell_box.get_node("%Accessory")
	col.show()
	col.get_parent().move_child(col, spell_hint.get_index())
	spell_pips = HBoxContainer.new()
	spell_pips.name = "SpellPips"
	spell_pips.alignment = BoxContainer.ALIGNMENT_BEGIN
	spell_pips.add_theme_constant_override("separation", 6)
	spell_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(spell_pips)
	for i in 5:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(PIP_PX, PIP_PX * 0.5)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spell_pips.add_child(pip)
	spell_meter = ColorRect.new()
	spell_meter.name = "SpellMeter"
	spell_meter.color = Color(0.15, 0.15, 0.18)
	spell_meter.custom_minimum_size = Vector2(SPELL_W - 20, 10)
	spell_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(spell_meter)
	spell_meter_fill = ColorRect.new()
	spell_meter_fill.size = Vector2(0, 10)
	spell_meter_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spell_meter.add_child(spell_meter_fill)

## What the phase readout shows, from ui_state [S-06]; {} when no spell is mid-phase.
## {title, lit (pips lit of 5, -1: no pips), meter (0..1, -1: none), color, hint}
static func spell_readout(u: Dictionary) -> Dictionary:
	var it: Dictionary = u.get("int", {})
	var db: Dictionary = u.get("double", {})
	var cin := float(u.get("cin_charge", -1.0))
	match String(it.get("phase", "")):
		"init":
			var n := int(it.get("beams", 0))
			return {"skill": "INT", "phase": "init", "title": "INITIALIZE  ·  %.1f s  ·  beams %d/5" % [maxf(float(it.get("t_left", 0.0)), 0.0), n], "lit": n,
				"meter": float(it.get("t_left", 0.0)) / INIT_S, "color": Color(0.55, 0.75, 1.0), "hint": "LMB: add a beam"}
		"prep": # the beams' 1 s preparation [S-08 playtest]
			var n := int(it.get("beams", 0))
			return {"skill": "INT", "phase": "prep", "title": "PREPARING…  ·  %d beam%s" % [n, "" if n == 1 else "s"], "lit": n,
				"meter": 1.0 - clampf(float(it.get("prep_left", 0.0)) / PREP_S, 0.0, 1.0), "color": Color(0.55, 0.75, 1.0), "hint": "Beams ready in %.1f s" % maxf(float(it.get("prep_left", 0.0)), 0.0)}
		"blast":
			var left := int(it.get("beams_left", 0))
			return {"skill": "INT", "phase": "blast", "title": "BLAST  ·  %d beam%s left" % [left, "" if left == 1 else "s"], "lit": left, "meter": -1.0,
				"color": Color(0.55, 0.75, 1.0), "hint": "LMB: fire a beam"}
	var lv := int(db.get("level", 0))
	var lv_text := "LEVEL %d  ·  %.2f×" % [lv, float(db.get("mult", 1.0))]
	match String(db.get("phase", "")):
		"init":
			var next := int(db.get("mp_next", 0))
			return {"skill": "DOUBLE", "phase": "init", "title": lv_text + ("  ·  next click %d MP" % next if lv < 5 else ""),
				"lit": lv, "meter": float(db.get("t_left", 0.0)) / INIT_S, "color": Color(1.0, 0.8, 0.3),
				"hint": "LMB: raise the level    RMB: ready the Strike"}
		"prep": # readying the Strike, 1 s [S-08 playtest]
			return {"skill": "DOUBLE", "phase": "prep", "title": "PREPARING…  ·  " + lv_text, "lit": lv,
				"meter": 1.0 - clampf(float(db.get("prep_left", 0.0)) / PREP_S, 0.0, 1.0), "color": Color(1.0, 0.8, 0.3), "hint": "Strike ready in %.1f s" % maxf(float(db.get("prep_left", 0.0)), 0.0)}
		"ready":
			return {"skill": "DOUBLE", "phase": "ready", "title": "STRIKE READY  ·  " + lv_text, "lit": lv, "meter": 1.0, "color": Color(1.0, 0.8, 0.3), "hint": "LMB: Strike"}
	if cin >= 0.0:
		var s := clampf(cin, 0.0, 1.0) * CIN_FULL_S
		return {"skill": "CIN", "phase": "charge", "title": "BURN CHARGE  ·  %.1f / %d s" % [s, int(CIN_FULL_S)], "lit": -1, "meter": clampf(cin, 0.0, 1.0),
			"color": Color(1.0, 0.45, 0.15), "hint": "Release RMB to fire"}
	return {}

func _set_spell(r: Dictionary) -> void:
	spell_box.visible = not r.is_empty()
	if r.is_empty():
		_phase_key = ""
		return
	var key: String = r.skill + "/" + r.phase
	if _phase_key != key:
		_phase_key = key
		_skill_tag.text = r.skill
		_skill_tag.add_theme_color_override("font_color", r.color)
		_seal.self_modulate = r.color
		_motion.stop()
		_motion.play(&"spell_ready")
	spell_title.text = r.title
	var lit: int = r.lit
	spell_pips.visible = lit >= 0
	for i in spell_pips.get_child_count():
		(spell_pips.get_child(i) as ColorRect).color = r.color if i < lit else Color(0.2, 0.2, 0.24)
	var meter: float = r.meter
	spell_meter.visible = meter >= 0.0
	spell_meter_fill.color = r.color
	spell_meter_fill.size.x = (SPELL_W - 20) * clampf(meter, 0.0, 1.0)
	spell_hint.text = r.hint

# A channelled spell's bar: hidden when nothing channels.
func _set_cast(c: Dictionary) -> void:
	if cast_bar.is_empty(): return
	cast_bar.back.visible = not c.is_empty()
	if c.is_empty(): return
	cast_bar.fill.size.x = (CAST_W - 4) * clampf(float(c.get("frac", 0.0)), 0.0, 1.0)
	cast_bar.label.text = String(c.get("label", ""))

# m: {level, rank, hp, max_hp, mp, max_mp, mission, slots (unused since the loadout bar went)
#     (basic and special included), statuses: [{id, frac, s}], prompt, notices: [String]}
func refresh(m: Dictionary) -> void:
	progress_card.refresh(m.rank, m.level, m.get("xp", 0), m.get("xp_required", 1))
	var u: Dictionary = m.get("espells", {}) # world.espells.ui_state(now) [S-05 / S-06]
	# The wand vitals: the same snapshot; the wand's hand mirrors them (book right = wand left).
	vitals.set_movement(float(m.get("move", 0.0)))
	vitals.refresh(m, bool(m.get("wand_left", false)))
	_set_spell(spell_readout(u))
	mission.text = m.mission
	var in_combat: bool = m.get("in_combat", false)
	# In combat: a band on the vitals' header, not the floating plaque [Sir, 2026-11-29].
	combat_card.visible = false
	var secs := ""
	if in_combat:
		combat_text.text = m.get("combat_text", "In combat")
		var parts := combat_text.text.strip_edges().split(" ", false) # "In combat   12 s"
		if parts.size() >= 2 and parts[-1] == "s" and parts[-2].is_valid_int(): secs = parts[-2] + " S"
	if progress_card.set_combat(in_combat, secs) and vitals: vitals.queue_redraw() # only on a change, not every frame
	_sync_spell_notices(m.get("spell_notices", []))
	prompt.text = m.get("prompt", "")
	prompt.visible = not prompt.text.is_empty()
	_set_cast({} if spell_box.visible else m.get("channel", {}))
	_set_statuses(m.get("statuses", []))
	var now: float = float(m.get("now", 0.0))
	_now = now
	trace.tick(now)
	var lines: Array = m.get("notices", [])
	while notice_box.get_child_count() > lines.size():
		var ch := notice_box.get_child(notice_box.get_child_count() - 1)
		notice_box.remove_child(ch)
		ch.queue_free()
	while notice_box.get_child_count() < lines.size():
		var l := Label.new()
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		l.add_theme_constant_override("outline_size", 4)
		notice_box.add_child(l)
	for i in lines.size(): (notice_box.get_child(i) as Label).text = lines[i]

## The vitals start over silently: a new run or a respawn (no gain, damage or break cue from
## the jump in values, and no break or death cue left from the last life).
func reset_vitals() -> void:
	if vitals: vitals.reset_silent()
	if progress_card:
		progress_card.reset_silent()

## Listens to ESpells for the Barrier's break (one fracture and one break per lethal hit),
## once: a second bind for the same ESpells is ignored, a new one replaces the old.
func bind_spells(es: Object) -> void:
	if _spells == es: return
	if _spells != null and is_instance_valid(_spells) and _spells.is_connected("spell_event", _on_spell_event): _spells.disconnect("spell_event", _on_spell_event)
	_spells = es
	if es != null and not es.is_connected("spell_event", _on_spell_event): es.connect("spell_event", _on_spell_event)

func _on_spell_event(_page: StringName, ev: StringName, _data: Dictionary) -> void:
	if ev == &"barrier_broken" and vitals: vitals.shield_broken()

# One tile per active effect: its colour and glyph, a dark sweep for the time
# already gone, the seconds left. frac = time left / full time (1 = fresh).
func _set_statuses(list: Array) -> void:
	while status_row.get_child_count() > list.size():
		var ch := status_row.get_child(status_row.get_child_count() - 1)
		status_row.remove_child(ch)
		ch.queue_free()
	while status_row.get_child_count() < list.size():
		var tile := ColorRect.new()
		tile.custom_minimum_size = Vector2(STATUS_PX, STATUS_PX)
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var g := Label.new()
		g.name = "Glyph"
		g.size = Vector2(STATUS_PX, STATUS_PX)
		g.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		g.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		g.add_theme_font_size_override("font_size", 12)
		tile.add_child(g)
		var tex := TextureRect.new()
		tex.name = "Icon"
		tex.size = Vector2(STATUS_PX, STATUS_PX)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(tex)
		var sw := ColorRect.new()
		sw.name = "Sweep"
		sw.color = Color(0, 0, 0, 0.55)
		sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(sw)
		status_row.add_child(tile)
	for i in list.size():
		var st: Dictionary = list[i]
		var def := StatusIcons.icon(st.id)
		var tile := status_row.get_child(i) as ColorRect
		var tx := StatusIcons.texture(st.id)
		tile.color = Color(0.06, 0.06, 0.08, 0.75) if tx else def.color
		tile.tooltip_text = def.label
		tile.set_meta("status", st.id)
		(tile.get_node("Icon") as TextureRect).texture = tx
		(tile.get_node("Glyph") as Label).text = "" if tx else def.glyph
		var sw := tile.get_node("Sweep") as ColorRect
		var frac := float(st.get("frac", 1.0))
		if not is_finite(frac): frac = 1.0 # an effect with no length (frac 0/0): drawn full, never a NaN size
		var gone := 1.0 - clampf(frac, 0.0, 1.0)
		sw.position = Vector2.ZERO
		sw.size = Vector2(STATUS_PX, STATUS_PX * gone)
		tile.set_meta("gone", gone)

func status_ids() -> Array:
	var out := []
	for ch in status_row.get_children(): out.append(ch.get_meta("status", ""))
	return out

