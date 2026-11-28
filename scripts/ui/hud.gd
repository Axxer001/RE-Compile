extends CanvasLayer
# The in-game HUD (Grimoire MVP P7, handoff §7). Presentation only: main
# builds a view model each tick and calls refresh(); nothing here changes the
# simulation.
#   top-left      Lvl N | Rank X, HP bar cur/max, MP bar cur/max, and under
#                 them the player's buffs and debuffs, each icon with a
#                 remaining-time sweep [R12]
#   top-right     mission and progress, IN COMBAT
#   (no action bar since 2026-11-20: the held grimoire's pages show the
#   loadout, cooldowns and ready state)
#   top-centre    notifications (newest at the bottom), the interaction prompt
#   bottom-centre the code trace (S-02): the line of code each cast ran, fading

const StatusIcons = preload("res://scripts/ui/status_icons.gd")
const TraceLine = preload("res://scripts/ui/trace_line.gd")
const SLOT_PX := 58
const STATUS_PX := 26
const BAR_W := 260
const HP_COLOR := Color(0.78, 0.2, 0.2)
const MP_COLOR := Color(0.25, 0.45, 0.9)
const MAX_NOTICES := 4

var status: Label
var hp_bar: Dictionary        # {back, fill, label}
var mp_bar: Dictionary
var mission: Label
var prompt: Label
var notice_box: VBoxContainer
var status_row: HBoxContainer # the player's buffs and debuffs [R12]
var cross: Label
var pause_label: Label
var cast_bar: Dictionary      # {back, fill, label}: Dragon's Breath / Explosion progress [2026-11-14]
const CAST_W := 320.0
const EXTRA_COLOR := Color(1.0, 0.82, 0.35, 0.95)  # MAIN FUNCTION's extra HP / MP band [S-06]
const BARRIER_COLOR := Color(0.45, 0.85, 1.0)
const BARRIER_W := 200
const SPELL_W := 380.0
const PIP_PX := 26.0
const SPELL_ABOVE := 150.0        # the readout's top above screen centre: its ~110 px end clear of the crosshair
const CIN_FULL_S := 5.0           # Burn's full charge (ui_state gives 0..1)
const INIT_S := 3.0               # INT / DOUBLE Initialize (the meter's full width)
const PREP_S := 1.0               # INT / DOUBLE preparation after Initialize [S-08 playtest]
var barrier_bar: Dictionary       # BOOL's Barrier HP: {back, fill, label} [S-06]
var spell_box: PanelContainer     # the active spell's phase readout: INT / DOUBLE / CIN [S-06]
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
	cross.add_theme_font_size_override("font_size", 22)
	add_child(cross)
	status = Label.new()
	status.position = Vector2(24, 16)
	status.add_theme_font_size_override("font_size", 18)
	add_child(status)
	hp_bar = _bar(Vector2(24, 44), HP_COLOR, "HP")
	mp_bar = _bar(Vector2(24, 72), MP_COLOR, "MP")
	status_row = HBoxContainer.new()
	status_row.name = "StatusRow"
	status_row.position = Vector2(24, 100)
	status_row.add_theme_constant_override("separation", 4)
	status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(status_row)
	mission = Label.new()
	mission.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mission.position += Vector2(-340, 20)
	mission.custom_minimum_size = Vector2(316, 0)
	mission.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mission.add_theme_font_size_override("font_size", 18)
	add_child(mission)
	notice_box = VBoxContainer.new()
	notice_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	notice_box.position += Vector2(-300, 180) # below the level/rank banner [R15]
	notice_box.custom_minimum_size = Vector2(600, 0)
	notice_box.add_theme_constant_override("separation", 4)
	add_child(notice_box)
	prompt = Label.new()
	prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.position += Vector2(-260, -130)
	prompt.custom_minimum_size = Vector2(520, 30)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(prompt)
	# No loadout bar [Sir, 2026-11-20]: the held grimoire's live page ink shows the
	# open page, its cooldowns and ready state.
	var cb := ColorRect.new()
	cb.name = "CastBar"
	cb.color = Color(0.05, 0.05, 0.07, 0.8)
	cb.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	cb.position += Vector2(-CAST_W * 0.5, -SLOT_PX - 64)
	cb.size = Vector2(CAST_W, 16)
	cb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cb.visible = false
	add_child(cb)
	var cf := ColorRect.new()
	cf.color = Color(1.0, 0.55, 0.15)
	cf.position = Vector2(2, 2)
	cf.size = Vector2(CAST_W - 4, 12)
	cf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cb.add_child(cf)
	var cl := Label.new()
	cl.position = Vector2(0, -24)
	cl.size = Vector2(CAST_W, 22)
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cl.add_theme_font_size_override("font_size", 15)
	cl.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	cl.add_theme_constant_override("outline_size", 4)
	cb.add_child(cl)
	cast_bar = {"back": cb, "fill": cf, "label": cl}
	_build_barrier()
	_build_spell()
	pause_label = Label.new()
	pause_label.text = "PAUSED  -  ESC to resume"
	pause_label.set_anchors_preset(Control.PRESET_CENTER)
	pause_label.position += Vector2(-120, -60)
	pause_label.visible = false
	add_child(pause_label)
	trace = TraceLine.new()
	trace.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	trace.position += Vector2(-TRACE_W * 0.5, -SLOT_PX - 112 - TraceLine.MAX_LINES * 38) # above the cast bar and prompt
	trace.size = Vector2(TRACE_W, TraceLine.MAX_LINES * 38)
	add_child(trace)
	_bind_trace.call_deferred()

# Listens to the host's code_traced(cast_id, text, tone) when it has one; until
# Gameplay & World adds it, the trace stays empty (no error).
func _bind_trace() -> void:
	var host := get_parent()
	if host and host.has_signal("code_traced") and not host.is_connected("code_traced", on_code_traced):
		host.connect("code_traced", on_code_traced)

func on_code_traced(cast_id: int, text: String, tone: StringName = &"step") -> void:
	trace.push(cast_id, text, tone, _now)

func _build_barrier() -> void:
	var back := ColorRect.new()
	back.name = "BarrierBar"
	back.color = Color(0.05, 0.05, 0.07, 0.75)
	back.position = Vector2(24 + BAR_W + 14, 44)
	back.size = Vector2(BARRIER_W, 22)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.visible = false
	add_child(back)
	var fill := ColorRect.new()
	fill.color = BARRIER_COLOR
	fill.position = Vector2(2, 2)
	fill.size = Vector2(BARRIER_W - 4, 18)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(fill)
	var label := Label.new()
	label.position = Vector2(8, 0)
	label.size = Vector2(BARRIER_W - 16, 22)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 3)
	back.add_child(label)
	barrier_bar = {"back": back, "fill": fill, "label": label}

## BOOL's Barrier [S-06], from ui_state's {on, hp, max}: shown while it is up or
## still recharging (hp below max); a down Barrier is drawn dimmed.
func _set_barrier(b: Dictionary) -> void:
	var mx := maxf(float(b.get("max", 0.0)), 0.0)
	var hp := float(b.get("hp", 0.0))
	var on := bool(b.get("on", false))
	barrier_bar.back.visible = mx > 0.0 and (on or hp < mx)
	if not barrier_bar.back.visible: return
	barrier_bar.fill.size.x = (BARRIER_W - 4) * clampf(hp / mx, 0.0, 1.0)
	barrier_bar.fill.color = BARRIER_COLOR if on else Color(BARRIER_COLOR, 0.35)
	barrier_bar.label.text = "Barrier %d/%d%s" % [roundi(hp), roundi(mx), "" if on else "  (down)"]

func _build_spell() -> void:
	spell_box = PanelContainer.new()
	spell_box.name = "SpellHud"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.04, 0.06, 0.78)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	spell_box.add_theme_stylebox_override("panel", sb)
	spell_box.set_anchors_preset(Control.PRESET_CENTER) # just above the crosshair: clear of the held book, even raised [S-06, S-08]
	spell_box.position += Vector2(-SPELL_W * 0.5, -SPELL_ABOVE)
	spell_box.custom_minimum_size = Vector2(SPELL_W, 0)
	spell_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spell_box.visible = false
	add_child(spell_box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spell_box.add_child(col)
	spell_title = Label.new()
	spell_title.name = "SpellTitle"
	spell_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	spell_title.add_theme_font_size_override("font_size", 18)
	col.add_child(spell_title)
	spell_pips = HBoxContainer.new()
	spell_pips.name = "SpellPips"
	spell_pips.alignment = BoxContainer.ALIGNMENT_CENTER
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
	spell_hint = Label.new()
	spell_hint.name = "SpellHint"
	spell_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	spell_hint.add_theme_font_size_override("font_size", 15)
	spell_hint.add_theme_color_override("font_color", Color(0.8, 0.8, 0.85))
	col.add_child(spell_hint)

## What the phase readout shows, from ui_state [S-06]; {} when no spell is mid-phase.
## {title, lit (pips lit of 5, -1: no pips), meter (0..1, -1: none), color, hint}
static func spell_readout(u: Dictionary) -> Dictionary:
	var it: Dictionary = u.get("int", {})
	var db: Dictionary = u.get("double", {})
	var cin := float(u.get("cin_charge", -1.0))
	match String(it.get("phase", "")):
		"init":
			var n := int(it.get("beams", 0))
			return {"title": "INITIALIZE  ·  %.1f s  ·  beams %d/5" % [maxf(float(it.get("t_left", 0.0)), 0.0), n], "lit": n,
				"meter": float(it.get("t_left", 0.0)) / INIT_S, "color": Color(0.55, 0.75, 1.0), "hint": "LMB: add a beam"}
		"prep": # the beams' 1 s preparation [S-08 playtest]
			var n := int(it.get("beams", 0))
			return {"title": "PREPARING…  ·  %d beam%s" % [n, "" if n == 1 else "s"], "lit": n,
				"meter": 1.0 - clampf(float(it.get("prep_left", 0.0)) / PREP_S, 0.0, 1.0), "color": Color(0.55, 0.75, 1.0), "hint": "Beams ready in %.1f s" % maxf(float(it.get("prep_left", 0.0)), 0.0)}
		"blast":
			var left := int(it.get("beams_left", 0))
			return {"title": "BLAST  ·  %d beam%s left" % [left, "" if left == 1 else "s"], "lit": left, "meter": -1.0,
				"color": Color(0.55, 0.75, 1.0), "hint": "LMB: fire a beam"}
	var lv := int(db.get("level", 0))
	var lv_text := "LEVEL %d  ·  %.2f×" % [lv, float(db.get("mult", 1.0))]
	match String(db.get("phase", "")):
		"init":
			var next := int(db.get("mp_next", 0))
			return {"title": lv_text + ("  ·  next click %d MP" % next if lv < 5 else ""),
				"lit": lv, "meter": float(db.get("t_left", 0.0)) / INIT_S, "color": Color(1.0, 0.8, 0.3),
				"hint": "LMB: raise the level    RMB: ready the Strike"}
		"prep": # readying the Strike, 1 s [S-08 playtest]
			return {"title": "PREPARING…  ·  " + lv_text, "lit": lv,
				"meter": 1.0 - clampf(float(db.get("prep_left", 0.0)) / PREP_S, 0.0, 1.0), "color": Color(1.0, 0.8, 0.3), "hint": "Strike ready in %.1f s" % maxf(float(db.get("prep_left", 0.0)), 0.0)}
		"ready":
			return {"title": "STRIKE READY  ·  " + lv_text, "lit": lv, "meter": 1.0, "color": Color(1.0, 0.8, 0.3), "hint": "LMB: Strike"}
	if cin >= 0.0:
		var s := clampf(cin, 0.0, 1.0) * CIN_FULL_S
		return {"title": "BURN CHARGE  ·  %.1f / %d s" % [s, int(CIN_FULL_S)], "lit": -1, "meter": clampf(cin, 0.0, 1.0),
			"color": Color(1.0, 0.45, 0.15), "hint": "Release RMB to fire"}
	return {}

func _set_spell(r: Dictionary) -> void:
	spell_box.visible = not r.is_empty()
	if r.is_empty(): return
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

func _bar(at: Vector2, color: Color, nm: String) -> Dictionary:
	var back := ColorRect.new()
	back.name = nm + "Bar"
	back.color = Color(0.05, 0.05, 0.07, 0.75)
	back.position = at
	back.size = Vector2(BAR_W, 22)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	var fill := ColorRect.new()
	fill.color = color
	fill.position = Vector2(2, 2)
	fill.size = Vector2(BAR_W - 4, 18)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(fill)
	var ghost := ColorRect.new() # VARIABLE's stored amount, see-through, just past the fill [S-06]
	ghost.name = "Reserve"
	ghost.color = Color(color, 0.38)
	ghost.position = Vector2(2, 2)
	ghost.size = Vector2(0, 18)
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(ghost)
	var extra := ColorRect.new() # MAIN FUNCTION's extra layer, a band on top of the bar [S-06]
	extra.name = "Extra"
	extra.color = EXTRA_COLOR
	extra.position = Vector2(2, 2)
	extra.size = Vector2(0, 7)
	extra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(extra)
	var label := Label.new()
	label.position = Vector2(8, 0)
	label.size = Vector2(BAR_W - 16, 22)
	label.add_theme_font_size_override("font_size", 14)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	back.add_child(label)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 3)
	return {"back": back, "fill": fill, "ghost": ghost, "extra": extra, "label": label, "name": nm, "frac": 1.0}

# m: {level, rank, hp, max_hp, mp, max_mp, mission, slots (unused since the loadout bar went)
#     (basic and special included), statuses: [{id, frac, s}], prompt, notices: [String]}
func refresh(m: Dictionary) -> void:
	status.text = "Lvl %d | Rank %s" % [m.level, m.rank]
	var u: Dictionary = m.get("espells", {}) # world.espells.ui_state(now) [S-05 / S-06]
	var rsv: Dictionary = u.get("reserve", {})
	_set_bar(hp_bar, m.hp, m.max_hp, float(rsv.get("hp", 0.0)), float(u.get("extra_hp", 0.0)))
	_set_bar(mp_bar, m.mp, m.max_mp, float(rsv.get("mp", 0.0)), float(u.get("extra_mp", 0.0)))
	_set_barrier(u.get("barrier", {}))
	_set_spell(spell_readout(u))
	mission.text = m.mission
	prompt.text = m.get("prompt", "")
	_set_cast(m.get("channel", {}))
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
		l.add_theme_font_size_override("font_size", 18)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		l.add_theme_constant_override("outline_size", 4)
		notice_box.add_child(l)
	for i in lines.size(): (notice_box.get_child(i) as Label).text = lines[i]

## `reserve`: VARIABLE's stored amount, drawn see-through past the fill until it
## fills in; `extra`: MAIN FUNCTION's layer, a gold band across the top of the
## bar, sized against the same max (+30% Max HP is 30% of the bar) [S-06].
func _set_bar(b: Dictionary, cur: float, mx: float, reserve := 0.0, extra := 0.0) -> void:
	var w := float(BAR_W - 4)
	var f := clampf(cur / maxf(mx, 1.0), 0.0, 1.0)
	b.frac = f
	b.fill.size.x = w * f
	var g := clampf(reserve / maxf(mx, 1.0), 0.0, 1.0 - f)
	b.ghost.position.x = 2 + w * f
	b.ghost.size.x = w * g
	b.ghost.visible = g > 0.0
	b.extra.size.x = w * clampf(extra / maxf(mx, 1.0), 0.0, 1.0)
	b.extra.visible = extra > 0.0
	b.label.text = "%s %d/%d" % [b.name, roundi(cur), roundi(mx)] + ("  +%d" % roundi(extra) if extra > 0.0 else "") + ("  (+%d)" % roundi(reserve) if reserve > 0.0 else "")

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
		g.add_theme_font_size_override("font_size", 15)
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

