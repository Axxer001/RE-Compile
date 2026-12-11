extends Control
# Live page ink for the held grimoire (held_rig.gd).
# One Control per page texture (440 x 608): left page = open folio, right page = index.
#   pages 0-3  spell slot: title, icon medallion + circular glow, MP, cooldown, timer ring, Ready / time left
#   page 4     status page (key 5): passive medallion + effects, buffs, and debuffs with time left

const SERIF = preload("res://assets/fonts/EBGaramond-Variable.ttf")
const PIXEL = preload("res://assets/fonts/VT323-Regular.ttf")

const INK = Color("#231b2e")
const FAINT = Color("#5d4d42")
const GOLD = Color("#997243")
const VIOLET = Color("#5b3782")
const RED = Color("#923d2c")
const ROMAN = ["I", "II", "III", "IV", "V"]
const COLORS = [Color("#923d2c"), Color("#ae5526"), Color("#36685e"), Color("#5f547b"), Color("#6b5a2e")]
const BUFF := Color("#36685e")
const DEBUFF := Color("#923d2c")

const ICON_DIR := "res://assets/akami/buff_debuff_vol1/"
const SKILL_ICON_DIR := "res://assets/ui/skill_icons/"
const PAGE_ICONS := {
	"cout_revelation": "debuff_sleep.png",
	"variable_medical_reserve": "buff_regen_potion.png",
	"double_initialized_strike": "buff_energy_burst.png",
	"bool_barrier": "buff_nature_shield.png",
	"char_rune_amplification": "buff_magic_orb.png",
	"string_curse_of_ra": "debuff_curse.png",
	"const_life_drain": "debuff_bleed.png",
}
const E_FRAMED := {"main_function": 1, "scorch_and_burn": 3, "int_initialized_blast": 5}

const AGED_PARCHMENT_SHADER := """
shader_type canvas_item;
uniform sampler2D folio_tex : filter_linear_mipmap;
uniform float wear : hint_range(0.0, 1.0) = 0.82;
uniform float glow : hint_range(0.0, 1.0) = 0.0;
uniform vec4 glow_color : source_color = vec4(1.0, 0.90, 0.58, 1.0);
uniform float is_left_page = 0.0;
uniform float page_seed = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p + page_seed * 19.1, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i + vec2(0.0, 0.0)), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.04;
		a *= 0.5;
	}
	return v;
}

float hairline(vec2 uv, vec2 a, vec2 b, float w) {
	vec2 pa = uv - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	float d = length(pa - ba * h);
	return 1.0 - smoothstep(0.0, w, d);
}

void fragment() {
	vec2 uv = UV;
	vec4 base = texture(folio_tex, uv);

	vec2 weave_uv = uv * vec2(150.0, 210.0);
	float warp = sin(weave_uv.x * 6.28318) * 0.5 + 0.5;
	float weft = sin(weave_uv.y * 6.28318) * 0.5 + 0.5;
	float weave = (warp * 0.5 + weft * 0.5) - 0.5;
	float micro_grain = (noise(uv * vec2(240.0, 330.0)) - 0.5);

	float cloud = fbm(uv * vec2(4.5, 6.2));
	float patch_mottle = fbm(uv * vec2(11.0, 15.0));
	float speck = smoothstep(0.80, 0.95, noise(uv * vec2(42.0, 58.0)));

	vec2 d = abs(uv - 0.5) * 2.0;
	float edge_warp = (cloud - 0.5) * 0.32 + (patch_mottle - 0.5) * 0.20;
	float radial = length(d * vec2(0.88, 0.94)) + edge_warp;
	float border_dist = max(d.x * 0.94, d.y * 0.96) + edge_warp;

	float soft_age = smoothstep(0.28, 0.98, radial) * wear;
	float rim_stain = smoothstep(0.64, 1.12, max(border_dist, radial * 0.90)) * wear;
	float corner_tint = smoothstep(0.92, 1.38, length(d) + (cloud - 0.5) * 0.24) * wear;

	float crease1 = hairline(uv, vec2(0.18, 0.04), vec2(0.27, 0.14), 0.0040) * 0.22;
	float crease2 = hairline(uv, vec2(0.56, 0.95), vec2(0.62, 0.87), 0.0038) * 0.26;
	float crease3 = hairline(uv, vec2(0.38, 0.97), vec2(0.45, 0.91), 0.0035) * 0.20;
	float fibers = (crease1 + crease2 + crease3) * wear;

	vec3 ivory_center  = vec3(0.975, 0.945, 0.895);
	vec3 warm_oatmeal  = vec3(0.875, 0.790, 0.675);
	vec3 toasted_tan   = vec3(0.745, 0.615, 0.465);
	vec3 soft_umber    = vec3(0.585, 0.445, 0.305);

	float mottle_mix = clamp(soft_age * 0.78 + (1.0 - patch_mottle) * 0.22 * wear + speck * 0.18 * wear, 0.0, 1.0);
	vec3 col = mix(ivory_center, warm_oatmeal, mottle_mix);
	col = mix(col, toasted_tan, clamp(rim_stain * 0.82, 0.0, 1.0));
	col = mix(col, soft_umber, clamp(corner_tint * 0.62 + fibers, 0.0, 1.0));

	float weave_strength = mix(0.028, 0.068, clamp(soft_age + rim_stain * 0.6, 0.0, 1.0));
	col += vec3(weave * weave_strength + micro_grain * 0.032);

	float base_lum = clamp(dot(base.rgb, vec3(0.333)) / 0.88, 0.78, 1.05);
	col *= mix(1.0, base_lum, 0.25);

	float gutter_x = mix(uv.x, 1.0 - uv.x, is_left_page);
	float gutter = smoothstep(0.12, 0.0, gutter_x) * (0.14 + 0.10 * wear);
	col *= (1.0 - gutter);

	float center_bloom = 1.0 - smoothstep(0.0, 0.95, length(uv - 0.5) * 1.35);
	col += glow_color.rgb * glow * (0.22 + 0.18 * center_bloom);

	COLOR = vec4(col, base.a);
}
"""

const STATUS_ROWS := 3
const STATUS_NAME_PX := 30
const STATUS_NAME_MIN_PX := 24
const EXPIRED_S := 0.05
const STATUS_TIME_PX := 24
const PERMANENT_S := 1e6
const STATUS_X := Vector2(72, 366)
const STATUS_TOP := 210.0
const STATUS_PITCH := 72.0

@export var force_tutorial_mode := false

var rig: Node
var index_page: bool
var _pulse_t := 0.0
var _last_slot := -1
var _last_tutorial := false
var _last_ready := [false, false, false, false]
var _bg_rect: ColorRect
var _bg_mat: ShaderMaterial
var _ink_canvas: Control

static var SERIF_BOLD: FontVariation = _bold()
static var _icon_cache := {}
static var _roster_cache := {}
static var _glow_cache := {}
static var _parchment_shader: Shader

static func _bold() -> FontVariation:
	var v := FontVariation.new()
	v.base_font = SERIF
	v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	return v

func _ready() -> void:
	if _parchment_shader == null:
		_parchment_shader = Shader.new()
		_parchment_shader.code = AGED_PARCHMENT_SHADER

	var folio: Texture2D = preload("res://assets/held_grimoire/worn_folio_right.png") if index_page else preload("res://assets/held_grimoire/worn_folio_left.png")
	_bg_rect = ColorRect.new()
	_bg_rect.name = "AgedParchmentBG"
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_mat = ShaderMaterial.new()
	_bg_mat.shader = _parchment_shader
	_bg_mat.set_shader_parameter("folio_tex", folio)
	_bg_mat.set_shader_parameter("wear", 0.82)
	_bg_mat.set_shader_parameter("glow", 0.0)
	_bg_mat.set_shader_parameter("is_left_page", 0.0 if index_page else 1.0)
	_bg_mat.set_shader_parameter("page_seed", 2.4 if index_page else 1.1)
	_bg_rect.material = _bg_mat
	add_child(_bg_rect)

	_ink_canvas = Control.new()
	_ink_canvas.name = "InkLayer"
	_ink_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ink_canvas.draw.connect(_draw_ink)
	add_child(_ink_canvas)

	_last_tutorial = _is_tutorial()

	draw.connect(func() -> void:
		if is_instance_valid(_ink_canvas):
			_ink_canvas.queue_redraw())

func _process(delta: float) -> void:
	if not is_visible_in_tree() or rig == null:
		return
	var tut_now := _is_tutorial()
	if tut_now != _last_tutorial:
		_last_tutorial = tut_now
		queue_redraw()
	var slot: int = rig.shown
	if slot != _last_slot:
		_last_slot = slot
		_pulse_t = 1.0
		if _bg_mat != null:
			_bg_mat.set_shader_parameter("wear", 0.82)
			_bg_mat.set_shader_parameter("page_seed", float(slot) * 3.7 + (2.4 if index_page else 1.1))
		queue_redraw()
	if slot < 4:
		var info: Dictionary = rig.page_info(slot)
		var now_ready: bool = not info.get("empty", false) and float(info.get("left", 0.0)) <= 0.0 and String(info.get("state", "")) == ""
		if now_ready and not _last_ready[slot]:
			_pulse_t = 1.0
		_last_ready[slot] = now_ready
	if _pulse_t > 0.0:
		_pulse_t = maxf(0.0, _pulse_t - delta * 2.2)
		if _bg_mat != null:
			_bg_mat.set_shader_parameter("glow", _pulse_t * 0.35)
		queue_redraw()

# ---- Tutorial vs. Actual Grimoire Distinction ----------------------------------

static func _as_bool(v: Variant) -> bool:
	if v == null:
		return false
	if v is bool:
		return v
	if v is int or v is float:
		return v != 0
	if v is String or v is StringName:
		var s := String(v).strip_edges().to_lower()
		return s == "true" or s == "1" or s == "yes"
	return false

static func _get_prop(obj: Variant, key: String, fallback: Variant = null) -> Variant:
	if obj == null:
		return fallback
	if obj is Dictionary:
		return obj.get(key, fallback)
	if obj is Object:
		var val = obj.get(key)
		return val if val != null else fallback
	return fallback

static func _check_tutorial_object(tut: Object) -> Variant:
	if tut == null:
		return null
	if tut.has_method("is_active"):
		return _as_bool(tut.is_active())
	if tut.has_method("is_tutorial"):
		return _as_bool(tut.is_tutorial())
	if tut.has_method("is_running"):
		return _as_bool(tut.is_running())
	if tut.has_method("is_done"):
		return not _as_bool(tut.is_done())
	if tut.has_method("is_finished"):
		return not _as_bool(tut.is_finished())
	if tut.has_method("is_completed"):
		return not _as_bool(tut.is_completed())
	for info in tut.get_property_list():
		var pname := String(info.get("name", ""))
		var p_low := pname.to_lower()
		var val = tut.get(pname)
		if val == null:
			continue
		if p_low.contains("done") or p_low.contains("finish") or p_low.contains("complet"):
			if val is bool:
				return not val
		if p_low.contains("active") or p_low.contains("tutorial"):
			if val is bool:
				return val
		if p_low in ["step", "stage", "phase", "index", "step_index"]:
			if val is int:
				return val >= 0
			if val is String or val is StringName:
				var s := String(val).to_lower()
				return s != "" and s != "done" and s != "finished" and s != "none"
	if tut is CanvasItem:
		return (tut as CanvasItem).visible
	if tut is Node:
		return (tut as Node).is_inside_tree() and (tut as Node).can_process()
	if tut is RefCounted:
		return true
	return null
	
func _node_is_tutorial(n: Node) -> Variant:
	if n == null:
		return null
	if _as_bool(_get_prop(n, "force_tutorial_mode", false)):
		return true
	if n.has_method("is_tutorial") and n != self:
		return _as_bool(n.is_tutorial())
	if n.has_method("is_tutorial_mode"):
		return _as_bool(n.is_tutorial_mode())
	var tut = _get_prop(n, "tutorial", null)
	if tut != null:
		if tut is bool or tut is int or tut is float or tut is String or tut is StringName:
			return _as_bool(tut)
		if tut is Object:
			var state = _check_tutorial_object(tut)
			if state != null:
				return _as_bool(state)
	var gp = _get_prop(n, "grimoire_panel", null)
	if gp == null:
		gp = n.find_child("GrimoirePanel", true, false)
	if gp != null and gp is Object and gp.has_method("is_tutorial_mode"):
		return _as_bool(gp.is_tutorial_mode())
	var sess = _get_prop(n, "session", null)
	var meta = _get_prop(sess, "meta", null)
	if meta != null:
		if _as_bool(_get_prop(meta, "tutorial", false)) or _as_bool(_get_prop(meta, "is_tutorial", false)):
			return true
		if str(_get_prop(meta, "mode", "")).to_lower() == "tutorial":
			return true
	if n.has_method("location_name"):
		var loc := str(n.location_name()).to_lower()
		if loc.contains("tutorial") or loc.contains("washed ashore"):
			return true
	return null

func _is_tutorial() -> bool:
	if force_tutorial_mode:
		return true
	if rig != null:
		var r_res = _node_is_tutorial(rig)
		if r_res != null:
			return _as_bool(r_res)
	var p: Node = rig.get_parent() if rig != null else get_parent()
	while p != null:
		var p_res = _node_is_tutorial(p)
		if p_res != null:
			return _as_bool(p_res)
		p = p.get_parent()
	var scene := get_tree().current_scene if is_inside_tree() else null
	if scene != null:
		if scene.name.to_lower().contains("tutorial"):
			return true
		var s_res = _node_is_tutorial(scene)
		if s_res != null:
			return _as_bool(s_res)
	return false

func _is_wizardess() -> bool:
	if rig == null:
		return false
	var p := rig.get_parent()
	while p != null:
		if p.get("session") != null and p.session.get("meta") != null:
			var m = p.session.meta
			var raw = m.get("character")
			if raw == null:
				raw = m.get("role")
			if raw != null:
				var role := str(raw).to_lower()
				return role == "wizardess" or role == "female"
			break
		p = p.get_parent()
	return false

func _accent() -> Color:
	return VIOLET if _is_wizardess() else GOLD

# ---- Icon & Circular Color Glow Resolution -------------------------------------

static func _roster_icon(no: int) -> Texture2D:
	if not _roster_cache.has(no):
		var path := ""
		var dir := DirAccess.open(SKILL_ICON_DIR)
		if dir != null:
			for f in dir.get_files():
				var fname := f.trim_suffix(".import").trim_suffix(".remap")
				if fname.begins_with("%02d_" % no) and fname.ends_with("_framed.png"):
					path = SKILL_ICON_DIR + fname
					break
		_roster_cache[no] = load(path) if (path != "" and ResourceLoader.exists(path)) else null
	return _roster_cache[no]

static func _resolve_icon(data: Dictionary, slot_idx := -1, rig_node: Node = null) -> Dictionary:
	var direct = data.get("icon")
	if direct is Texture2D:
		var is_fr := int(data.get("roster_no", data.get("number", 0))) > 0
		return {"tex": direct, "framed": is_fr}
	var id := str(data.get("id", ""))
	if id == "" and rig_node != null and slot_idx >= 0:
		var slot_names := ["spell_1", "spell_2", "spell_3", "spell_4", "passive"]
		var p: Node = rig_node.get_parent()
		while p != null:
			if p.get("pcombat") != null and p.pcombat.get("loadout") != null:
				var res: Resource = p.pcombat.loadout.get(slot_names[slot_idx])
				if res != null:
					id = str(res.get("id"))
					var rno := int(res.get("roster_no")) if res.get("roster_no") != null else 0
					if rno > 0:
						return {"tex": _roster_icon(rno), "framed": true}
				break
			p = p.get_parent()
	if id == "":
		var title := str(data.get("title", "")).to_lower()
		for k in PAGE_ICONS.keys():
			if title.contains(String(k).split("_")[-1]):
				id = k
				break
		if id == "":
			if title.contains("main") or title.contains("entry"): id = "main_function"
			elif title.contains("scorch") or title.contains("cin"): id = "scorch_and_burn"
			elif title.contains("blast") or title.contains("int"): id = "int_initialized_blast"
	var num := int(data.get("roster_no", data.get("number", 0)))
	if num > 0:
		return {"tex": _roster_icon(num), "framed": true}
	if E_FRAMED.has(id):
		return {"tex": _roster_icon(int(E_FRAMED[id])), "framed": true}
	var fname := str(PAGE_ICONS.get(id, ""))
	if fname == "":
		return {"tex": null, "framed": false}
	if not _icon_cache.has(fname):
		var full := ICON_DIR + fname
		_icon_cache[fname] = load(full) if ResourceLoader.exists(full) else null
	return {"tex": _icon_cache[fname], "framed": false}

static func _dominant_glow(tex: Texture2D, fallback: Color) -> Color:
	if tex == null:
		return fallback
	var key := tex.get_instance_id()
	if _glow_cache.has(key):
		return _glow_cache[key]
	var img := tex.get_image()
	if img == null or img.is_empty():
		return fallback
	var best := fallback
	var best_score := 0.0
	var sx := maxi(1, img.get_width() / 20)
	var sy := maxi(1, img.get_height() / 20)
	for y in range(0, img.get_height(), sy):
		for x in range(0, img.get_width(), sx):
			var c := img.get_pixel(x, y)
			if c.a < 0.7:
				continue
			var score := c.s * c.v
			if score > best_score:
				best_score = score
				best = c
	var result := best if best_score > 0.22 else fallback
	_glow_cache[key] = result
	return result

# ---- Drawing Primitives (drawn on _ink_canvas above the aged shader) -----------

func text(s: String, y: float, font: Font, px: int, c: Color = INK, x: float = 0, width: float = 440, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> void:
	_ink_canvas.draw_string(font, Vector2(x, y), s, align, width, px, c)

func rule(y: float) -> void:
	var acc := _accent()
	var faded := Color(acc.r, acc.g, acc.b, 0.78)
	_ink_canvas.draw_line(Vector2(38, y), Vector2(118, y), faded, 1.6, true)
	_ink_canvas.draw_line(Vector2(124, y), Vector2(211, y), acc, 1.6, true)
	_ink_canvas.draw_line(Vector2(229, y), Vector2(316, y), acc, 1.6, true)
	_ink_canvas.draw_line(Vector2(322, y), Vector2(402, y), faded, 1.6, true)
	var p := Vector2(220, y)
	_ink_canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-6, 0), p + Vector2(0, -4), p + Vector2(6, 0), p + Vector2(0, 4)]), acc)

func _medallion(center: Vector2, radius: float, tex: Texture2D, base_color: Color, active: bool, framed := false) -> void:
	if active:
		var glow_col := _dominant_glow(tex, base_color).lightened(0.22)
		var boost := 1.0 + _pulse_t * 0.45
		for k in 7:
			var spread := radius + 13.0 - k * 1.9
			var alpha := clampf((0.04 + k * 0.015) * boost, 0.0, 0.85)
			_ink_canvas.draw_arc(center, spread, 0, TAU, 64, Color(glow_col.r, glow_col.g, glow_col.b, alpha), 3.4, true)
		if framed and tex != null:
			var fs := radius * 1.96
			_ink_canvas.draw_texture_rect(tex, Rect2(center - Vector2(fs, fs) * 0.5, Vector2(fs, fs)), false)
			_ink_canvas.draw_arc(center, radius + 1.0, 0, TAU, 64, glow_col, 2.5, true)
		else:
			_ink_canvas.draw_circle(center, radius, Color("#1e1610"))
			_ink_canvas.draw_arc(center, radius + 1.2, 0, TAU, 64, glow_col, 2.8, true)
			if tex != null:
				var s := radius * 1.48
				_ink_canvas.draw_texture_rect(tex, Rect2(center - Vector2(s, s) * 0.5, Vector2(s, s)), false)
	else:
		_ink_canvas.draw_circle(center, radius, Color("#dfd0a6"))
		_ink_canvas.draw_arc(center, radius, 0, TAU, 64, Color("#8f7e62"), 2.0, true)
		_ink_canvas.draw_arc(center, radius - 6, 0, TAU, 64, Color("#a89470"), 1.0, true)
		_ink_canvas.draw_line(center + Vector2(-9, 0), center + Vector2(9, 0), Color("#8f7e62"), 2.0, true)
		_ink_canvas.draw_line(center + Vector2(0, -9), center + Vector2(0, 9), Color("#8f7e62"), 2.0, true)

func timer_ring(center: Vector2, radius: float, slot: int, fraction: float, ring_color: Color = Color.TRANSPARENT) -> void:
	_ink_canvas.draw_arc(center, radius, 0, TAU, 72, Color("#a89470"), 2.2, true)
	if fraction <= 0:
		return
	var end: float = -PI / 2 + TAU * fraction
	var color: Color = ring_color if ring_color.a > 0.0 else COLORS[slot]
	_ink_canvas.draw_arc(center, radius, -PI / 2, end, 64, color, 4.5, true)
	match slot:
		0: _ink_canvas.draw_circle(center + Vector2.from_angle(end) * radius, 3.5, color)
		1: _ink_canvas.draw_arc(center, radius - 5, -PI / 2, end, 48, color, 2, true)
		2:
			for i in 3:
				_ink_canvas.draw_circle(center + Vector2.from_angle(end - i * 0.16) * radius, 2.8 - i * 0.5, color)
		3:
			for i in 8:
				var angle: float = -PI / 2 + i * TAU / 8
				if angle < end:
					_ink_canvas.draw_circle(center + Vector2.from_angle(angle) * (radius - 5), 2.2, color)

func _paper_chrome() -> void:
	var acc := _accent()
	_ink_canvas.draw_rect(Rect2(Vector2(20, 20), size - Vector2(40, 40)), Color(acc, 0.44), false, 1.4)
	_ink_canvas.draw_rect(Rect2(Vector2(25, 25), size - Vector2(50, 50)), Color(acc, 0.20), false, 1.0)
	if _is_tutorial():
		text("TUTORIAL", 60, PIXEL, 19, RED, 38, 120, HORIZONTAL_ALIGNMENT_LEFT)
	text("FIELD GRIMOIRE", 60, PIXEL, 20, FAINT)
	rule(82)

func _draw_ink() -> void:
	if not rig:
		return
	var slot: int = rig.shown
	_paper_chrome()
	if slot >= 4:
		_status(rig.status_info())
	elif not index_page:
		_folio(slot, rig.page_info(slot))
	else:
		_index(slot)
	text(ROMAN[slot] if not index_page else "1  –  5", 574, PIXEL, 18, FAINT)

# ---- Left Page: Active Spell Folio (Slots 1-4) ---------------------------------

func _folio(slot: int, page: Dictionary) -> void:
	var slot_col: Color = COLORS[slot]
	text("FOLIO  " + ROMAN[slot], 128, PIXEL, 22, slot_col)
	var c := Vector2(220, 218)
	if page.get("empty", false):
		_medallion(c, 44.0, null, slot_col, false)
		text("Empty page", 336, PIXEL, 34, FAINT)
		rule(364)
		text("Equip a page from the Grimoire (Tab)", 432, SERIF, 18, FAINT)
		return

	var icon_data := _resolve_icon(page, slot, rig)
	var tex: Texture2D = icon_data.tex
	var glow_col: Color = _dominant_glow(tex, slot_col)
	_medallion(c, 44.0, tex, glow_col, true, bool(icon_data.framed))
	timer_ring(c, 55.0, slot, float(page.frac), glow_col)

	var title_str := String(page.title)
	var title_px := 36
	while title_px > 24 and PIXEL.get_string_size(title_str, HORIZONTAL_ALIGNMENT_LEFT, -1, title_px).x > 348.0:
		title_px -= 2
	text(title_str, 336, PIXEL, title_px, INK, 42, 356)
	rule(364)
	text("MANA", 412, PIXEL, 19, FAINT, 43, 155)
	text("SPECIAL" if page.attack else "COOLDOWN", 412, PIXEL, 19, FAINT, 236, 161)
	text("%d MP" % roundi(page.mp), 452, PIXEL, 32, INK, 43, 155)
	text("%d s" % roundi(page.cd), 452, PIXEL, 32, INK, 236, 161)
	var st: String = page.state
	if float(page.left) > 0.0:
		text("%s  ·  %.1f s" % ["Special" if page.attack else "Cast", float(page.left)], 522, PIXEL, 23, slot_col)
	elif st == "mp":
		text("Not enough mana", 522, PIXEL, 24, FAINT)
	elif st == "locked":
		text("Needs a higher rank", 522, PIXEL, 24, FAINT)
	elif st == "addicted":
		text("Sealed by Addiction", 522, PIXEL, 24, RED)
	else:
		if _pulse_t > 0.01:
			_ink_canvas.draw_rect(Rect2(145, 500, 150, 28), Color(glow_col.r, glow_col.g, glow_col.b, 0.16 * _pulse_t))
		text("Ready", 522, PIXEL, 27, slot_col)

# ---- Right Page: Spell Index (1-5) ---------------------------------------------

func _index(slot: int) -> void:
	text("Spell index", 150, PIXEL, 38, INK)
	var status_data: Dictionary = rig.status_info() if rig.has_method("status_info") else {}
	for i in 5:
		var y: float = 192 + i * 50
		var is_passive := i == 4
		var info: Dictionary = rig.page_info(i) if not is_passive else {
			"title": str(status_data.get("passive", "")) if str(status_data.get("passive", "")) != "" else "Active passive",
			"empty": str(status_data.get("passive", "")) == "",
		}
		var is_empty: bool = bool(info.get("empty", false))
		var icon_data := _resolve_icon(info, i, rig) if not is_empty else {"tex": null, "framed": false}
		var tex: Texture2D = icon_data.tex
		var item_col: Color = _dominant_glow(tex, COLORS[i]) if not is_empty else COLORS[i]

		if i == slot:
			var hi := Color("#cbb68c")
			if _pulse_t > 0.01:
				hi = hi.lightened(0.08 * _pulse_t)
			_ink_canvas.draw_rect(Rect2(36, y - 22, 344, 44), Color(hi.r, hi.g, hi.b, 0.65))
			_ink_canvas.draw_line(Vector2(36, y - 22), Vector2(36, y + 22), item_col, 3.0)

		if not is_empty:
			var g := item_col.lightened(0.2)
			_ink_canvas.draw_circle(Vector2(62, y), 17, Color(g.r, g.g, g.b, 0.22))
		timer_ring(Vector2(62, y), 14.5, i, float(info.get("frac", 0.0)), item_col)
		text(str(i + 1), y + 6, PIXEL, 20, INK, 44, 36)

		var row_font: Font = SERIF if is_empty else SERIF_BOLD
		var raw_title := String(info.get("title", ""))
		var row_px := 22
		while row_px > 18 and row_font.get_string_size(raw_title, HORIZONTAL_ALIGNMENT_LEFT, -1, row_px).x > 268.0:
			row_px -= 1
		var fitted_title := _fit_with(raw_title, row_font, row_px, 268.0)
		text(fitted_title, y + 7, row_font, row_px, FAINT if is_empty else INK, 90, 268, HORIZONTAL_ALIGNMENT_LEFT)
	rule(446)
	var page: Dictionary = rig.page_info(slot)
	text("LMB   Cast", 490, PIXEL, 23, INK)
	if page.get("attack", false):
		text("RMB   Special  ·  %d s" % roundi(page.cd), 524, PIXEL, 21, COLORS[slot])

# ---- Page 5: Passive (Left) & Active Effects (Right) ---------------------------

func _status(info: Dictionary) -> void:
	var effects: Array = (info.get("effects", []) as Array).filter(_live)
	if not index_page:
		text("FOLIO  V", 128, PIXEL, 22, COLORS[4])
		text("Active passive", 176, PIXEL, 38, INK)
		rule(198)
		var passive: String = str(info.get("passive", ""))
		var has_passive := passive != ""
		var p_data := _resolve_icon(info, 4, rig) if has_passive else {"tex": null, "framed": false}
		var p_tex: Texture2D = p_data.tex
		var p_glow: Color = _dominant_glow(p_tex, COLORS[4])
		_medallion(Vector2(220, 258), 38.0, p_tex, p_glow, has_passive, bool(p_data.framed))
		text("EQUIPPED IN LOADOUT", 326, PIXEL, 18, FAINT)
		var p_px := 30 if has_passive else 24
		while p_px > 20 and PIXEL.get_string_size(passive, HORIZONTAL_ALIGNMENT_LEFT, -1, p_px).x > 348.0:
			p_px -= 2
		text(passive if has_passive else "None equipped", 362, PIXEL, p_px, INK if has_passive else FAINT, 42, 356)
		rule(392)
		text("ACTIVE EFFECTS", 436, PIXEL, 19, FAINT)
		text("%d" % effects.size(), 482, PIXEL, 36, INK)
		text("Not castable: turn to 1 – 4", 526, SERIF, 17, FAINT)
		return

	text("Effects", 150, PIXEL, 38, INK)
	if effects.is_empty():
		text("No buffs or debuffs", 252, SERIF, 24, FAINT)
		return
	effects.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _sort_key(a) < _sort_key(b))
	var w: float = STATUS_X.y - STATUS_X.x
	var shown: int = effects.size() if effects.size() <= STATUS_ROWS else STATUS_ROWS - 1
	for i in shown:
		var e: Dictionary = effects[i]
		var y: float = STATUS_TOP + i * STATUS_PITCH
		var col: Color = DEBUFF if String(e.get("kind", "")) == "debuff" else BUFF
		_ink_canvas.draw_circle(Vector2(STATUS_X.x - 18, y - 10), 7.5, col)
		var nm := String(e.get("name", e.get("id", "")))
		var stacks: int = int(e.get("stacks", 1))
		var badge: String = " ×%d" % stacks if stacks > 1 else ""
		var badge_w: float = SERIF_BOLD.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, STATUS_TIME_PX).x if badge != "" else 0.0
		var nw: float = w - badge_w
		var px := STATUS_NAME_PX
		while px > STATUS_NAME_MIN_PX and SERIF.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > nw:
			px -= 2
		nm = _fit(nm, px, nw)
		text(nm, y, SERIF, px, INK, STATUS_X.x, nw, HORIZONTAL_ALIGNMENT_LEFT)
		if badge != "":
			var nx: float = STATUS_X.x + SERIF.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			text(badge, y, SERIF_BOLD, STATUS_TIME_PX, col, nx, badge_w, HORIZONTAL_ALIGNMENT_LEFT)
		var until_text := String(e.get("until_text", ""))
		var left: String = until_text if until_text != "" else time_left(float(e.get("s", 0.0)))
		var detail := String(e.get("detail", ""))
		if detail != "":
			left = "%s  ·  %s" % [detail, left]
		text(left, y + 28, PIXEL, STATUS_TIME_PX + 2, col, STATUS_X.x, w, HORIZONTAL_ALIGNMENT_LEFT)
	if effects.size() > shown:
		text("+%d more" % (effects.size() - shown), STATUS_TOP + shown * STATUS_PITCH + 6, PIXEL, STATUS_TIME_PX + 2, FAINT, STATUS_X.x, w, HORIZONTAL_ALIGNMENT_LEFT)

static func time_left(s: float) -> String:
	if s >= PERMANENT_S: return "∞"
	s = maxf(s, 0.0)
	if s < 60.0: return "%.1f s" % s
	var whole := int(s)
	return "%d:%02d" % [whole / 60, whole % 60]

static func _sort_key(e: Dictionary) -> float:
	var s := float(e.get("s", 0.0))
	return INF if s >= PERMANENT_S else maxf(s, 0.0)

static func _fit_with(nm: String, font: Font, px: int, width: float) -> String:
	if font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= width:
		return nm
	while nm.length() > 1 and font.get_string_size(nm + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		nm = nm.substr(0, nm.length() - 1)
	return nm.strip_edges() + "…"

static func _fit(nm: String, px: int, width: float) -> String:
	return _fit_with(nm, SERIF, px, width)

static func _live(e: Dictionary) -> bool:
	return String(e.get("until_text", "")) != "" or float(e.get("s", 0.0)) > EXPIRED_S
