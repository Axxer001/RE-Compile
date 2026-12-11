extends RefCounted
## The Grimoire's View-mode pages [Sir, 2026-11-20], rendered into SubViewports
## on the 3D book (view_mode.gd). Uses the verified AST-06 SIL OFL 1.1 font kit
## (VT323 for Grimoire titles/tags, EB Garamond for body/lessons, JetBrains Mono
## for C++ code, Archivo for UI labels), fine woven-linen aged parchment +
## brightening shader effects, circular color-matched skill glow on unlocked/equipped
## skills, and a "TUTORIAL" upper-left page header during tutorial mode.

const CodeAssembly = preload("res://scripts/core/code_assembly.gd")
const W := 860
const H := 1248
const PAPER_DEEP := Color("#d9c597")
const INK := Color("#231b2e")
const FAINT := Color("#5d4d42")
const GOLD := Color("#997243")
const VIOLET := Color("#5b3782")
const RED := Color("#923d2c")
const COLORS := [Color("#923d2c"), Color("#ae5526"), Color("#36685e"), Color("#5f547b"), Color("#6b5a2e")]
const ROMAN := ["I", "II", "III", "IV", "V"]
const KIND_WORD := ["ATTACK", "SKILL", "SPELL", "PASSIVE"]
const KIND_COLOR := [Color("#923d2c"), Color("#36685e"), Color("#5f547b"), Color("#6b5a2e")]
const SLOTS := ["spell_1", "spell_2", "spell_3", "spell_4", "passive"]
const SIDE := 74
const TOP := 168
const BOTTOM := 118
const ASSEMBLY_HEAD_H := 150.0
const ROW_H := 46.0
const RULE_H := 22.0
const RUN_LINE_H := 29.0
const ASSEMBLY_BUTTONS_H := 84.0

const PAGE_EFFECT_SHADER := """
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

	// 1. Fine woven linen / cotton crosshatch texture
	vec2 weave_uv = uv * vec2(210.0, 295.0);
	float warp = sin(weave_uv.x * 6.28318) * 0.5 + 0.5;
	float weft = sin(weave_uv.y * 6.28318) * 0.5 + 0.5;
	float weave = (warp * 0.5 + weft * 0.5) - 0.5;
	float micro_grain = (noise(uv * vec2(320.0, 440.0)) - 0.5);

	// 2. Soft cloudy mottling & patchy light-sepia age blotches
	float cloud = fbm(uv * vec2(4.5, 6.2));
	float patch_mottle = fbm(uv * vec2(11.0, 15.0));
	float speck = smoothstep(0.80, 0.95, noise(uv * vec2(42.0, 58.0)));

	// 3. Bright ivory center -> warm oatmeal/tan edges -> toasted umber corners
	vec2 d = abs(uv - 0.5) * 2.0;
	float edge_warp = (cloud - 0.5) * 0.32 + (patch_mottle - 0.5) * 0.20;
	float radial = length(d * vec2(0.88, 0.94)) + edge_warp;
	float border_dist = max(d.x * 0.94, d.y * 0.96) + edge_warp;

	float soft_age = smoothstep(0.28, 0.98, radial) * wear;
	float rim_stain = smoothstep(0.64, 1.12, max(border_dist, radial * 0.90)) * wear;
	float corner_tint = smoothstep(0.92, 1.38, length(d) + (cloud - 0.5) * 0.24) * wear;

	// 4. Subtle hairline fiber creases near top & bottom margins
	float crease1 = hairline(uv, vec2(0.18, 0.04), vec2(0.27, 0.14), 0.0035) * 0.22;
	float crease2 = hairline(uv, vec2(0.56, 0.95), vec2(0.62, 0.87), 0.0032) * 0.26;
	float crease3 = hairline(uv, vec2(0.38, 0.97), vec2(0.45, 0.91), 0.0030) * 0.20;
	float fibers = (crease1 + crease2 + crease3) * wear;

	// 5. Light, airy vintage linen color ramp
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

	// 6. Soft book-spine gutter crease shadow
	float gutter_x = mix(uv.x, 1.0 - uv.x, is_left_page);
	float gutter = smoothstep(0.12, 0.0, gutter_x) * (0.14 + 0.10 * wear);
	col *= (1.0 - gutter);

	// 7. Arcane brightening bloom on open / turn / unlock
	float center_bloom = 1.0 - smoothstep(0.0, 0.95, length(uv - 0.5) * 1.35);
	col += glow_color.rgb * glow * (0.22 + 0.18 * center_bloom);

	COLOR = vec4(col, base.a);
}
"""

static var serif: Font
static var serif_bold: Font
static var serif_italic: Font
static var sans: Font
static var sans_bold: Font
static var mono: Font
static var pixel: Font
static var _effect_shader: Shader

static func fonts() -> void:
	if serif != null: return
	var garamond: Font = load("res://assets/fonts/EBGaramond-Variable.ttf")
	var archivo: Font = load("res://assets/fonts/Archivo-Variable.ttf")
	serif = _weight(garamond, 420)
	serif_bold = _weight(garamond, 700)
	serif_italic = _weight(garamond, 420, 0.18)
	sans = _weight(archivo, 500)
	sans_bold = _weight(archivo, 700)
	mono = load("res://assets/fonts/JetBrainsMono-Regular.ttf")
	pixel = load("res://assets/fonts/VT323-Regular.ttf")
	_effect_shader = Shader.new()
	_effect_shader.code = PAGE_EFFECT_SHADER

static func _weight(f: Font, w: int, slant := 0.0) -> FontVariation:
	var v := FontVariation.new()
	v.base_font = f
	v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
	if slant != 0.0: v.variation_transform = Transform2D(Vector2(1, 0), Vector2(slant, 1), Vector2.ZERO)
	return v

static func _as_bool(v: Variant) -> bool:
	if v == null: return false
	if v is bool: return v
	if v is int or v is float: return v != 0
	if v is String or v is StringName:
		var s := String(v).strip_edges().to_lower()
		return s == "true" or s == "1" or s == "yes"
	return false

static func _host_panel(host: Node) -> Variant:
	if host == null: return null
	var p = host.get("panel")
	return p if p != null else host.get("gp")

static func _is_tutorial(host: Node) -> bool:
	if host == null: return false
	var p = _host_panel(host)
	if p != null and p.has_method("is_tutorial_mode"):
		return _as_bool(p.is_tutorial_mode())
	var w = p.get("world") if p != null else host.get("world")
	if w != null and w is Object:
		if w.has_method("is_tutorial"):
			return _as_bool(w.is_tutorial())
		var tut = w.get("tutorial")
		if tut != null:
			if tut is bool or tut is int or tut is float or tut is String or tut is StringName:
				return _as_bool(tut)
			if tut is Object:
				if tut.has_method("is_active"): return _as_bool(tut.is_active())
				if tut.has_method("is_done"): return not _as_bool(tut.is_done())
				if tut is RefCounted: return true
	return false

static func _is_wizardess(host: Node) -> bool:
	if host == null: return false
	var p = _host_panel(host)
	if p != null and p.has_method("is_wizardess"):
		return _as_bool(p.is_wizardess())
	return false

static func _accent(host: Node) -> Color:
	return VIOLET if _is_wizardess(host) else GOLD

# ---------------------------------------------------------------- the paper

class PaperChrome extends Control:
	var left_leaf := false
	var header := "FIELD GRIMOIRE"
	var footer := ""
	var accent := Color("#997243")
	var tutorial := false

	func _draw() -> void:
		var frame_col := Color(accent, 0.52)
		draw_rect(Rect2(Vector2(42, 42), size - Vector2(84, 84)), frame_col, false, 1.8)
		draw_rect(Rect2(Vector2(48, 48), size - Vector2(96, 96)), Color(accent, 0.22), false, 1.0)
		var vp = load("res://scripts/ui/view_pages.gd")
		var hf: Font = vp.pixel
		if tutorial:
			draw_string(hf, Vector2(SIDE, 114), "TUTORIAL", HORIZONTAL_ALIGNMENT_LEFT, 220.0, 28, RED)
		draw_string(hf, Vector2(0, 114), header, HORIZONTAL_ALIGNMENT_CENTER, size.x, 36, FAINT)
		_rule(140)
		_rule(size.y - 104)
		var s: Font = vp.serif_italic
		draw_string(s, Vector2(0, size.y - 60), footer, HORIZONTAL_ALIGNMENT_CENTER, size.x, 34, FAINT)

	func _rule(y: float) -> void:
		var faded := Color(accent.r, accent.g, accent.b, 0.78)
		var p := Vector2(size.x / 2, y)
		draw_line(Vector2(74, y), Vector2(215, y), faded, 2.4, true)
		draw_line(Vector2(226, y), Vector2(p.x - 16, y), accent, 2.6, true)
		draw_line(Vector2(p.x + 16, y), Vector2(size.x - 226, y), accent, 2.6, true)
		draw_line(Vector2(size.x - 215, y), Vector2(size.x - 74, y), faded, 2.4, true)
		draw_colored_polygon(PackedVector2Array([p + Vector2(-11, 0), p + Vector2(0, -7), p + Vector2(11, 0), p + Vector2(0, 7)]), accent)

class Paper extends Control:
	var left_leaf := false
	var header := "FIELD GRIMOIRE"
	var footer := ""
	var accent := Color("#997243")
	var tutorial := false
	var wizardess := false
	var seed_val := 1.0
	var _fx_mat: ShaderMaterial

	func _ready() -> void:
		var parchment: Texture2D = preload("res://assets/held_grimoire/worn_folio_left.png") if left_leaf else preload("res://assets/held_grimoire/worn_folio_right.png")
		var bg := ColorRect.new()
		bg.name = "PageEffectOverlay"
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.position = Vector2.ZERO
		bg.size = Vector2(W, H)
		_fx_mat = ShaderMaterial.new()
		_fx_mat.shader = load("res://scripts/ui/view_pages.gd")._effect_shader
		_fx_mat.set_shader_parameter("folio_tex", parchment)
		_fx_mat.set_shader_parameter("wear", 0.82)
		_fx_mat.set_shader_parameter("glow", 0.0)
		_fx_mat.set_shader_parameter("glow_color", Color(0.84, 0.64, 1.0, 1.0) if wizardess else Color(1.0, 0.90, 0.58, 1.0))
		_fx_mat.set_shader_parameter("is_left_page", 1.0 if left_leaf else 0.0)
		_fx_mat.set_shader_parameter("page_seed", seed_val)
		bg.material = _fx_mat
		add_child(bg)
		move_child(bg, 0)

		var chrome := PaperChrome.new()
		chrome.name = "PageChrome"
		chrome.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chrome.position = Vector2.ZERO
		chrome.size = Vector2(W, H)
		chrome.left_leaf = left_leaf
		chrome.header = header
		chrome.footer = footer
		chrome.accent = accent
		chrome.tutorial = tutorial
		add_child(chrome)
		move_child(chrome, 1)

		pulse_glow(0.42, 0.42)
		var body_node := get_node_or_null("PageContent") as Control
		if body_node != null:
			body_node.modulate.a = 0.0
			var tw := create_tween()
			tw.tween_property(body_node, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	func pulse_glow(peak := 0.45, dur := 0.42) -> void:
		if _fx_mat == null: return
		var tw := create_tween()
		tw.tween_method(func(v: float) -> void: _fx_mat.set_shader_parameter("glow", v), 0.0, peak, dur * 0.30).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(v: float) -> void: _fx_mat.set_shader_parameter("glow", v), peak, 0.0, dur * 0.70).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

class Rule extends Control:
	var width := 600.0
	var color := Color("#997243")
	func _init(w := 600.0, c := Color("#997243")) -> void:
		width = w
		color = c
		custom_minimum_size = Vector2(w, 18)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var y := size.y / 2
		var x0 := (size.x - width) / 2
		var p := Vector2(size.x / 2, y)
		var faded := Color(color.r, color.g, color.b, 0.76)
		draw_line(Vector2(x0, y), Vector2(x0 + width * 0.24, y), faded, 2.0, true)
		draw_line(Vector2(x0 + width * 0.255, y), Vector2(p.x - 12, y), color, 2.0, true)
		draw_line(Vector2(p.x + 12, y), Vector2(x0 + width * 0.745, y), color, 2.0, true)
		draw_line(Vector2(x0 + width * 0.76, y), Vector2(x0 + width, y), faded, 2.0, true)
		draw_colored_polygon(PackedVector2Array([p + Vector2(-8, 0), p + Vector2(0, -5), p + Vector2(8, 0), p + Vector2(0, 5)]), color)

class Medallion extends Control:
	var tex: Texture2D
	var ring := Color("#997243")
	var lit := false
	var dim := false
	var radius := 70.0
	var framed := false
	var glow_strength := 1.0
	var animate_unlock := false

	func _ready() -> void:
		pivot_offset = size * 0.5
		if lit and animate_unlock:
			glow_strength = 0.0
			scale = Vector2(0.92, 0.92)
			var tw := create_tween().set_parallel(true)
			tw.tween_method(func(v: float) -> void:
				glow_strength = v
				queue_redraw(), 0.0, 1.45, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.tween_method(func(v: float) -> void:
				glow_strength = v
				queue_redraw(), 1.45, 1.0, 0.45).set_delay(0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
			tw.tween_property(self, "scale", Vector2(1.06, 1.06), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(self, "scale", Vector2.ONE, 0.35).set_delay(0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		else:
			glow_strength = 1.0 if lit else 0.0

	func _draw() -> void:
		var c := size / 2
		if lit and glow_strength > 0.01:
			var g := ring.lightened(0.20)
			for k in 8:
				var spread := radius + 18.0 - k * 2.2
				var alpha := (0.045 + k * 0.014) * glow_strength
				draw_arc(c, spread, 0, TAU, 72, Color(g.r, g.g, g.b, clampf(alpha, 0.0, 0.9)), 4.5, true)
			draw_arc(c, radius + 2.0, 0, TAU, 72, Color(g.r, g.g, g.b, clampf(0.95 * glow_strength, 0.0, 1.0)), 3.2, true)

		if framed and tex:
			var s := radius * 2.0
			draw_texture_rect(tex, Rect2(c - Vector2(s, s) / 2, Vector2(s, s)), false, Color(1, 1, 1, 0.45 if dim else 1.0))
			if ring.is_equal_approx(Color("#923d2c")):
				draw_arc(c, radius, 0, TAU, 72, ring, 3.0, true)
			return

		draw_circle(c, radius, Color("#1e1610") if tex else Color("#dfd0a6"))
		draw_arc(c, radius, 0, TAU, 72, ring if lit else Color("#8a7b63"), 5.0, true)
		draw_arc(c, radius - 9, 0, TAU, 72, Color("#997243"), 1.4, true)
		if tex:
			var s := radius * 1.32
			draw_texture_rect(tex, Rect2(c - Vector2(s, s) / 2, Vector2(s, s)), false, Color(1, 1, 1, 0.45 if dim else 1.0))
		else:
			draw_line(c + Vector2(-14, 0), c + Vector2(14, 0), Color("#b5a17c"), 3.0, true)
			draw_line(c + Vector2(0, -14), c + Vector2(0, 14), Color("#b5a17c"), 3.0, true)

class Lock extends Control:
	func _draw() -> void:
		var c := size / 2 + Vector2(0, 6)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.12, 0.09, 0.06, 0.55))
		draw_arc(c + Vector2(0, -12), 11, PI, TAU, 14, Color("#e6dbbb"), 4.0, true)
		draw_rect(Rect2(c + Vector2(-15, -10), Vector2(30, 23)), Color("#e6dbbb"))
		draw_circle(c + Vector2(0, 1), 3.5, Color("#33291e"))

# ---------------------------------------------------------------- helpers

static func _box(bg: Color, border: Color, bw := 1, radius := 4, pad := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.anti_aliasing = true
	return s

static func label(parent: Control, text: String, font: Font, px: int, color := INK, align := HORIZONTAL_ALIGNMENT_LEFT, wrap := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

static func gap(parent: Control, px: float) -> void:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(0, px)
	parent.add_child(c)

static func link(parent: Control, text: String, px := 30, color := INK) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.add_theme_color_override("font_disabled_color", FAINT)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", serif_bold)
	b.add_theme_font_size_override("font_size", px)
	b.add_theme_color_override("font_color", color)
	b.add_theme_color_override("font_hover_color", RED)
	b.add_theme_color_override("font_pressed_color", RED)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(b)
	return b

static func plate(parent: Control, text: String, px := 26) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", sans_bold)
	b.add_theme_font_size_override("font_size", px)
	b.add_theme_color_override("font_color", Color("#f1e6c8"))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _box(Color("#5a2f26"), GOLD, 2, 6, 14))
	b.add_theme_stylebox_override("hover", _box(Color("#7a3a2c"), Color("#d2a55c"), 2, 6, 14))
	b.add_theme_stylebox_override("pressed", _box(Color("#4a2620"), GOLD, 2, 6, 14))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(b)
	return b

static func section(parent: Control, roman: String, text: String, color: Color) -> void:
	var l := label(parent, "%s   ·   %s" % [roman, text], pixel, 34, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_constant_override("line_spacing", 0)

static func icon(src) -> Texture2D:
	if src is Texture2D: return src
	return null

static func paper(header: String, footer: String, left_leaf := false, host: Node = null, seed_v := 1.0) -> Array:
	fonts()
	var root := Paper.new()
	root.left_leaf = left_leaf
	root.header = header
	root.footer = footer
	root.tutorial = _is_tutorial(host)
	root.wizardess = _is_wizardess(host)
	root.accent = _accent(host)
	root.seed_val = seed_v
	root.size = Vector2(W, H)
	root.custom_minimum_size = Vector2(W, H)
	var body := VBoxContainer.new()
	body.name = "PageContent"
	body.position = Vector2(SIDE, TOP)
	body.size = Vector2(W - SIDE * 2, H - TOP - BOTTOM)
	body.add_theme_constant_override("separation", 8)
	root.add_child(body)
	return [root, body]

# ---------------------------------------------------------------- left page: loadout

static func loadout(host: Node) -> Control:
	var pr := paper("FIELD GRIMOIRE", "Loadout", true, host, 1.3)
	var root: Control = pr[0]
	var col: VBoxContainer = pr[1]
	label(col, "Loadout", pixel, 82, INK, HORIZONTAL_ALIGNMENT_CENTER)
	var sel: Dictionary = host.selected_page()
	var hint := "Open an ability's page, then click a slot to equip it."
	if not sel.is_empty():
		hint = ("Click a slot to equip " + _title(sel) + ".") if host.is_unlocked(sel.id) else (_title(sel) + " is sealed: solve it to equip it.")
	var note: String = host.notice
	label(col, note if note != "" else hint, serif_italic, 27, RED if note != "" else FAINT, HORIZONTAL_ALIGNMENT_CENTER)
	gap(col, 6)
	col.add_child(Rule.new(560, _accent(host)))
	section(col, "I", "SPELLS", COLORS[0])
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 46)
	grid.add_theme_constant_override("v_separation", 0)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(grid)
	for i in 4: _slot(grid, host, SLOTS[i], i)
	gap(col, 4)
	col.add_child(Rule.new(560, _accent(host)))
	section(col, "II", "PASSIVE", COLORS[4])
	var c := CenterContainer.new()
	col.add_child(c)
	_slot(c, host, "passive", 4)
	var fill := Control.new()
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(fill)
	return root

const SLOT_TITLE_W := 290.0
const SLOT_BUTTON_H := 120.0

static func _slot(parent: Control, host: Node, slot: String, i: int) -> void:
	var pg: Dictionary = host.page_by_id(host.loadout.get(slot, ""))
	var has_skill := not pg.is_empty()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.custom_minimum_size = Vector2(290, 0)
	parent.add_child(box)
	var b := Button.new()
	b.name = "slot_" + slot
	b.flat = true
	b.add_theme_color_override("font_disabled_color", FAINT)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(150, SLOT_BUTTON_H)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	b.pressed.connect(host.on_slot.bind(slot))
	box.add_child(b)
	var m := Medallion.new()
	m.tex = icon(pg.get("icon", "")) if has_skill else null
	m.framed = int(pg.get("number", 0)) > 0
	if m.framed: m.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var base_ring: Color = _dominant_glow(m.tex, COLORS[i]) if has_skill else COLORS[i]
	m.ring = base_ring
	m.lit = has_skill
	m.size = Vector2(150, SLOT_BUTTON_H)
	m.radius = 52.0
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(m)
	b.mouse_entered.connect(func() -> void: m.ring = RED; m.queue_redraw())
	b.mouse_exited.connect(func() -> void: m.ring = base_ring; m.queue_redraw())
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 10)
	box.add_child(foot)
	label(foot, "[%d]" % (i + 1), pixel, 28, COLORS[i], HORIZONTAL_ALIGNMENT_CENTER, false)
	if has_skill:
		var x := link(foot, "×", 30, RED)
		x.name = "unequip_" + slot
		x.tooltip_text = "Unequip"
		x.pressed.connect(host.on_unequip.bind(slot))
	var title: String = _title(pg)
	var tf: Font = serif if has_skill else serif_italic
	var px := 28
	while px > 20 and tf.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > SLOT_TITLE_W: px -= 1
	var tl := label(box, title, tf, px, INK if has_skill else FAINT, HORIZONTAL_ALIGNMENT_CENTER, false)
	tl.name = "title_" + slot
	tl.custom_minimum_size.x = SLOT_TITLE_W
	tl.clip_text = true
	tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tl.tooltip_text = title

# ---------------------------------------------------------------- right page: contents

const GLOSSES := {
	"main_function": "Cross into battle and strength stirs in your blood.",
	"cout_revelation": "A silent pulse reveals foes and leaves them vulnerable.",
	"scorch_and_burn": "Scatter sparks, or gather them into one fierce burst.",
	"variable_medical_reserve": "Every fallen foe leaves a little vitality in reserve.",
	"int_initialized_blast": "Count out piercing beams, then loose them one by one.",
	"double_initialized_strike": "Gather power by degrees and release a single piercing ray.",
	"bool_barrier": "Raise the ward or dismiss it with the same gesture.",
	"char_rune_amplification": "Borrow strength from the first letter of a foe’s name.",
	"string_curse_of_ra": "Each letter in a foe’s name adds weight to the curse.",
	"const_life_drain": "Draw a steady thread of life from a foe within reach.",
}

static func _title(pg: Dictionary) -> String:
	var text: String = pg.get("title", "Empty page")
	return text.get_slice(": ", 1) if GLOSSES.has(pg.get("id", "")) and text.contains(": ") else text

static func _turns(parent: Control, scroll: ScrollContainer) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	parent.add_child(row)
	var back := link(row, "‹  Earlier lines", 23, FAINT)
	var more := link(row, "Read on  ›", 23, RED)
	var bar := scroll.get_v_scroll_bar()
	var update := func() -> void:
		row.visible = bar.max_value > bar.page + 1
		back.disabled = scroll.scroll_vertical <= 0
		more.disabled = scroll.scroll_vertical >= bar.max_value - bar.page - 1
	back.pressed.connect(func() -> void: scroll.scroll_vertical -= maxi(1, int(scroll.size.y) - 45))
	more.pressed.connect(func() -> void: scroll.scroll_vertical += maxi(1, int(scroll.size.y) - 45))
	bar.changed.connect(update, CONNECT_DEFERRED)
	bar.value_changed.connect(func(_v: float) -> void: update.call())

static func _edge(root: Control, caption: String, nm: String, action: Callable, right := false, upper := false) -> Button:
	var b := link(root, caption, 26)
	b.name = nm
	b.size = Vector2(272, 48)
	b.alignment = HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	b.position = Vector2(W - SIDE - b.size.x if right else SIDE, 48 if upper else H - 93)
	b.pressed.connect(action)
	return b

static func _next_edge(root: Control, host: Node, idx: int) -> void:
	var next := _edge(root, "Next Page  ›", "NextPage", host.manual_flip.bind(1), true)
	next.disabled = idx >= host.pages.size()

static func contents(host: Node) -> Control:
	var pr := paper("FIELD GRIMOIRE", "Contents", false, host, 2.7)
	var root: Control = pr[0]
	var col: VBoxContainer = pr[1]
	label(col, "Table of Contents", pixel, 80, INK, HORIZONTAL_ALIGNMENT_CENTER)
	label(col, "%d of %d pages unlocked" % [host.unlocked_count(), host.pages.size()], serif_italic, 26, FAINT, HORIZONTAL_ALIGNMENT_CENTER)
	gap(col, 4)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	col.add_child(bar)
	var search := LineEdit.new()
	search.name = "Search"
	search.placeholder_text = "Trace a name…"
	search.text = host.toc_query
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.add_theme_font_override("font", serif)
	search.add_theme_font_size_override("font_size", 28)
	search.add_theme_color_override("font_color", INK)
	search.add_theme_color_override("font_placeholder_color", Color(FAINT, 0.75))
	search.add_theme_color_override("caret_color", INK)
	var underline := _box(Color.TRANSPARENT, _accent(host), 0, 0, 4)
	underline.border_width_bottom = 1
	search.add_theme_stylebox_override("normal", underline)
	search.add_theme_stylebox_override("focus", underline)
	search.text_changed.connect(host.on_search)
	bar.add_child(search)
	gap(col, 4)
	var scroll := ScrollContainer.new()
	scroll.name = "ContentsScroll"
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	var list := VBoxContainer.new()
	list.name = "Contents"
	list.add_theme_constant_override("separation", 6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	host.toc_list = list
	fill_toc(host, list)
	_turns(col, scroll)
	_next_edge(root, host, 0)
	return root

static func fill_toc(host: Node, list: VBoxContainer) -> void:
	for ch in list.get_children():
		list.remove_child(ch)
		ch.queue_free()
	if _is_tutorial(host) and list.get_parent() != null:
		var old_tag := list.get_parent().get_node_or_null("TutorialTag")
		if old_tag != null:
			old_tag.queue_free()
		var tag := label(list.get_parent(), "TUTORIAL", pixel, 26, RED, HORIZONTAL_ALIGNMENT_LEFT, false)
		tag.name = "TutorialTag"
	var ids: Array = host.toc_ids()
	var acc := _accent(host)
	if ids.is_empty():
		label(list, "No pages found.", serif_italic, 28, FAINT, HORIZONTAL_ALIGNMENT_CENTER)
		return
	for id in ids:
		var pg: Dictionary = host.page_by_id(id)
		var open: bool = host.is_unlocked(id)
		var b := Button.new()
		b.name = "toc_" + id
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 88)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_stylebox_override("normal", _box(Color(1, 1, 1, 0.14), Color(PAPER_DEEP, 0.9), 1, 4, 0))
		b.add_theme_stylebox_override("hover", _box(Color(1, 1, 1, 0.32), acc, 2, 4, 0))
		b.add_theme_stylebox_override("pressed", _box(Color(1, 1, 1, 0.40), acc, 2, 4, 0))
		b.pressed.connect(host.jump_to.bind(host.index_of(id)))
		list.add_child(b)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 18)
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 12
		row.offset_right = -16
		row.offset_top = 10
		row.offset_bottom = -10
		b.add_child(row)
		var tile := TextureRect.new()
		tile.texture = icon(pg.icon)
		tile.custom_minimum_size = Vector2(68, 68)
		tile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tile.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tile.modulate = Color(1, 1, 1, 1.0 if open else 0.55)
		if int(pg.get("number", 0)) > 0: tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(tile)
		if not open:
			var lock := Lock.new()
			lock.name = "Lock"
			lock.set_anchors_preset(Control.PRESET_FULL_RECT)
			lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile.add_child(lock)
		var mid := VBoxContainer.new()
		mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mid.add_theme_constant_override("separation", -2)
		mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mid.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(mid)
		var top := HBoxContainer.new()
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_theme_constant_override("separation", 12)
		mid.add_child(top)
		label(top, _title(pg), pixel, 38, INK if open else FAINT, HORIZONTAL_ALIGNMENT_LEFT, false)
		label(top, KIND_WORD[int(pg.kind_i)], sans_bold, 17, KIND_COLOR[int(pg.kind_i)], HORIZONTAL_ALIGNMENT_LEFT, false).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var info := label(mid, String(GLOSSES.get(id, pg.kind)) if open else "Sealed - solve its Code Assembly", serif if open else serif_italic, 23, FAINT)
		if open: info.name = "Info"
		var pn := label(row, "p. %d" % host.index_of(id), pixel, 34, INK, HORIZONTAL_ALIGNMENT_RIGHT, false)
		pn.name = "PageNo"
		pn.custom_minimum_size.x = 76
		pn.size_flags_vertical = Control.SIZE_SHRINK_CENTER

# ---------------------------------------------------------------- right page: one ability

const ROSTER_SIZE := 50
const RIBBON := Color("#4f5f30")

static func ability(host: Node, idx: int) -> Control:
	var pg: Dictionary = host.page_at(idx)
	var open: bool = host.is_unlocked(pg.id)
	var kind := int(pg.kind_i)
	var num := int(pg.get("number", 0))
	var pr := paper("FIELD GRIMOIRE", "", false, host, float(idx) * 3.1 + 4.0)
	var root: Control = pr[0]
	(root as Paper).accent = KIND_COLOR[kind]
	var col: VBoxContainer = pr[1]
	col.add_theme_constant_override("separation", 4)
	var top := HBoxContainer.new()
	col.add_child(top)
	var concept := String(pg.get("concept", ""))
	var kind_word: String = String(pg.get("type", "")).to_upper() if num > 0 else KIND_WORD[kind]
	label(top, kind_word, sans_bold, 22, KIND_COLOR[kind], HORIZONTAL_ALIGNMENT_LEFT).name = "KindLine"
	var pn := label(top, ("Page %d of %d" % [num, ROSTER_SIZE]) if num > 0 else ("Page %d of %d" % [idx, host.pages.size()]), pixel, 28, FAINT, HORIZONTAL_ALIGNMENT_RIGHT)
	pn.name = "PageNumber"
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	col.add_child(head)
	var med := Medallion.new()
	med.tex = icon(pg.icon)
	med.dim = not open
	med.lit = open
	med.framed = num > 0 or bool(pg.get("framed", false))
	if med.framed: med.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	med.radius = 46
	med.ring = _dominant_glow(med.tex, KIND_COLOR[kind]) if open else KIND_COLOR[kind]
	med.custom_minimum_size = Vector2(108, 108)
	med.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(med)
	var meta := VBoxContainer.new()
	meta.alignment = BoxContainer.ALIGNMENT_CENTER
	meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta.add_theme_constant_override("separation", -4)
	head.add_child(meta)
	var tl := label(meta, _title(pg), pixel, 54 if String(pg.title).length() <= 22 else 44, INK)
	tl.name = "Title"
	var sub_text: String = ("Rune of %s   ·   Rank %s" % [concept, pg.rank]) if concept != "" else ("%s   |   Rank %s" % [pg.kind, pg.rank])
	var sub := label(meta, sub_text, serif_italic, 25, FAINT)
	sub.name = "Rank"
	if open:
		var eq: String = host.equipped_on(pg.id)
		label(meta, ("Equipped on " + eq) if eq != "" else "Click a slot on the left to equip it.", serif_italic, 22, COLORS[2])
	if not open or host.assembly.get("id", "") == pg.id:
		col.add_child(Rule.new(620, _accent(host)))
		_sealed(host, col, pg)
	else:
		_strip(col, pg)
		_body(host, col, pg)
	_next_edge(root, host, idx)
	return root

static func _strip(col: VBoxContainer, pg: Dictionary) -> void:
	var box := PanelContainer.new()
	box.name = "InfoStrip"
	box.add_theme_stylebox_override("panel", _box(Color(1, 1, 1, 0.16), INK, 2, 3, 8))
	col.add_child(box)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 2)
	box.add_child(lines)
	var cells: Array = []
	if String(pg.get("element", "")) != "": cells.append(["Element", String(pg.element)])
	cells.append(["Type", String(pg.get("type", pg.kind))])
	var cd := float(pg.get("cooldown", 0.0))
	var rmb_cd := float(pg.get("special_cooldown", 0.0))
	var cd_text: String = ("%.1f s" % cd) if cd > 0.0 else "none"
	if rmb_cd > 0.0: cd_text = ("RMB %.1f s" % rmb_cd) if cd <= 0.0 else "%s, RMB %.1f s" % [cd_text, rmb_cd]
	cells.append(["Cooldown", cd_text])
	var cost := String(pg.get("cost", ""))
	var own_line := false
	if cost != "":
		var with_cost: Array = cells.duplicate()
		with_cost.insert(with_cost.size() - 1, ["Cost", cost])
		if _strip_w(with_cost) <= W - 2 * SIDE - 24: cells = with_cost
		else: own_line = true
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	lines.add_child(row)
	for i in cells.size():
		if i > 0: label(row, "|", serif, STRIP_PX, FAINT, HORIZONTAL_ALIGNMENT_CENTER, false)
		row.add_child(_strip_cell(cells[i][0], cells[i][1], false))
	if own_line:
		var c := _strip_cell("Cost", cost, true)
		c.name = "StripCost"
		lines.add_child(c)

const STRIP_PX := 24

static func _strip_cell(k: String, v: String, wrap: bool) -> RichTextLabel:
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	rt.scroll_active = false
	rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap: rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rt.add_theme_font_override("normal_font", serif)
	rt.add_theme_font_override("bold_font", serif_bold)
	rt.add_theme_font_size_override("normal_font_size", STRIP_PX)
	rt.add_theme_font_size_override("bold_font_size", STRIP_PX)
	rt.add_theme_color_override("default_color", INK)
	rt.text = ("[center]%s[/center]" if wrap else "%s") % ("[b]%s:[/b] %s" % [k, v.replace("[", "[lb]")])
	return rt

static func _strip_w(cells: Array) -> float:
	var w := 0.0
	for i in cells.size():
		if i > 0: w += serif.get_string_size("|", HORIZONTAL_ALIGNMENT_LEFT, -1, STRIP_PX).x + 32.0
		w += serif_bold.get_string_size(String(cells[i][0]) + ": ", HORIZONTAL_ALIGNMENT_LEFT, -1, STRIP_PX).x
		w += serif.get_string_size(String(cells[i][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, STRIP_PX).x
	return w

static func _body(host: Node, col: VBoxContainer, pg: Dictionary) -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "PageBody"
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	var b := VBoxContainer.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_constant_override("separation", 6)
	scroll.add_child(b)
	label(b, String(GLOSSES.get(pg.id, pg.title)), serif_italic, 31, INK)
	var examples: Dictionary = preload("res://scripts/core/page_library.gd").E
	if examples.has(pg.id):
		_ribbon(b, "Incantation")
		var formula := label(b, "\n".join(PackedStringArray(examples[pg.id].code)), mono, 22, RED)
		formula.name = "Formula"
	if pg.id == "string_curse_of_ra":
		label(b, "Speak “Forest Ghoul”. Its twelve characters, space included, weave a 24% curse. No name can weave more than 40%.", serif, 26, INK)
	if String(pg.lesson) != "":
		_ribbon(b, "Reading the rune")
		var rt := RichTextLabel.new()
		rt.bbcode_enabled = true
		rt.fit_content = true
		rt.scroll_active = false
		rt.mouse_filter = Control.MOUSE_FILTER_PASS
		rt.add_theme_font_override("normal_font", serif)
		rt.add_theme_font_override("bold_font", serif_bold)
		rt.add_theme_font_override("mono_font", mono)
		rt.add_theme_font_size_override("normal_font_size", 25)
		rt.add_theme_font_size_override("bold_font_size", 25)
		rt.add_theme_font_size_override("mono_font_size", 20)
		rt.add_theme_color_override("default_color", INK)
		rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rt.text = _lesson_bbcode(String(pg.lesson))
		b.add_child(rt)
	var notes := VBoxContainer.new()
	var fold := link(b, "▸  Unfold field notes", 27, RED)
	b.add_child(notes)
	notes.visible = false
	fold.pressed.connect(func() -> void:
		notes.visible = not notes.visible
		fold.text = "▾  Fold field notes" if notes.visible else "▸  Unfold field notes")
	b = notes
	_ribbon(b, "Casting & controls")
	label(b, pg.description, serif, 26, INK).name = "Description"
	var how: Array = pg.get("how", [])
	if not how.is_empty():
		_ribbon(b, "How It Works")
		for i in how.size(): _step(b, i + 1, String(how[i]))
	_ribbon(b, "Measures")
	var ledger := PanelContainer.new()
	ledger.name = "PageStats"
	ledger.add_theme_stylebox_override("panel", _box(Color(1, 1, 1, 0.18), INK, 2, 2, 10))
	b.add_child(ledger)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 4)
	ledger.add_child(grid)
	for row in pg.stats:
		var k := label(grid, String(row[0]), serif_bold, 23, INK, HORIZONTAL_ALIGNMENT_LEFT, false)
		k.custom_minimum_size.x = 280
		k.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		k.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		label(grid, String(row[1]), serif, 23, INK)
	if String(pg.special) != "":
		_ribbon(b, "Special")
		label(b, pg.special, serif, 25, INK)
	var behavior: Array = pg.get("behavior", [])
	if not (pg.code as Array).is_empty() or not behavior.is_empty():
		var code_px := 18 if not behavior.is_empty() else 20
		var side := not behavior.is_empty() and _widest(pg.code, code_px) <= CODE_HALF_W
		var pair: BoxContainer = HBoxContainer.new() if side else VBoxContainer.new()
		pair.name = "CodePair"
		pair.add_theme_constant_override("separation", 14)
		b.add_child(pair)
		var ex := _boxed(pair, "Full transcription")
		ex.get_parent().name = "CppExample"
		var cl := label(ex, "\n".join(PackedStringArray(pg.code)), mono, code_px, Color("#2c2418"))
		cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if not behavior.is_empty():
			var bx := _boxed(pair, "In-Game Behavior")
			bx.get_parent().name = "Behavior"
			for line in behavior: _rich(bx, "–  " + String(line), 22)
	if String(pg.tip) != "":
		var tip := PanelContainer.new()
		tip.add_theme_stylebox_override("panel", _box(Color(0.6, 0.45, 0.26, 0.12), GOLD, 2, 5, 12))
		b.add_child(tip)
		label(tip, "Tip  ·  " + String(pg.tip), serif_italic, 24, FAINT)
	_turns(col, scroll)

static func _ribbon(parent: Control, text: String) -> void:
	gap(parent, 6)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := _box(RIBBON, GOLD, 1, 3, 4)
	st.content_margin_left = 16
	st.content_margin_right = 22
	p.add_theme_stylebox_override("panel", st)
	row.add_child(p)
	label(p, text, pixel, 30, Color("#f4ead0"), HORIZONTAL_ALIGNMENT_LEFT, false)
	var line := ColorRect.new()
	line.color = GOLD
	line.custom_minimum_size = Vector2(0, 2)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)

static func _step(parent: Control, n: int, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var disc := PanelContainer.new()
	disc.custom_minimum_size = Vector2(34, 34)
	disc.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	disc.add_theme_stylebox_override("panel", _box(Color("#3a2a1a"), GOLD, 2, 17, 0))
	row.add_child(disc)
	label(disc, str(n), sans_bold, 20, Color("#f1e6c8"), HORIZONTAL_ALIGNMENT_CENTER, false).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_rich(row, text, 24)

const CODE_HALF_W := 318.0

static func _widest(lines: Array, px: int) -> float:
	var w := 0.0
	for l in lines: w = maxf(w, mono.get_string_size(String(l), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	return w

static func _rich(parent: Control, text: String, px: int) -> RichTextLabel:
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.scroll_active = false
	rt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rt.add_theme_font_override("normal_font", serif)
	rt.add_theme_font_override("mono_font", mono)
	rt.add_theme_font_size_override("normal_font_size", px)
	rt.add_theme_font_size_override("mono_font_size", px - 3)
	rt.add_theme_color_override("default_color", INK)
	var parts := text.replace("[", "[lb]").split("`")
	var out := ""
	for i in parts.size(): out += ("[code]" + parts[i] + "[/code]") if i % 2 == 1 else parts[i]
	rt.text = out
	parent.add_child(rt)
	return rt

static func _boxed(parent: Control, title: String) -> VBoxContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", _box(Color(1, 1, 1, 0.16), GOLD, 2, 4, 12))
	parent.add_child(p)
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 4)
	p.add_child(c)
	label(c, title, pixel, 30, RIBBON)
	return c

static func _heading(parent: Control, text: String) -> void:
	gap(parent, 4)
	label(parent, text.to_upper(), sans_bold, 22, GOLD)

static func _lesson_bbcode(s: String) -> String:
	s = s.replace("[", "[lb]")
	var out := ""
	var parts := s.split("`")
	for i in parts.size():
		out += ("[code]" + parts[i] + "[/code]") if i % 2 == 1 else parts[i]
	var lines := out.split("\n")
	var c := lines[0].find(":") if lines.size() > 0 else -1
	if c > 0 and c <= 40 and not lines[0].left(c).contains("."):
		lines[0] = "[b]" + lines[0].substr(0, c + 1) + "[/b]" + lines[0].substr(c + 1)
	return "\n".join(lines)

static func _sealed(host: Node, col: VBoxContainer, pg: Dictionary) -> void:
	var a: Dictionary = host.assembly
	if not a.is_empty() and a.id == pg.id:
		var ran: Dictionary = a.get("ran", {})
		label(col, "Code Assembly" if ran.is_empty() else "Page Unlocked!", pixel, 54, INK, HORIZONTAL_ALIGNMENT_CENTER).name = "AssemblyHeading"
		label(col, "Topic: " + String(pg.topic), serif_italic, 24, FAINT, HORIZONTAL_ALIGNMENT_CENTER)
		label(col, "Your incantation is complete." if not ran.is_empty() else "Click a line, then the line to swap it with.", sans, 21, FAINT, HORIZONTAL_ALIGNMENT_CENTER)
		var lines: Array = a.lines
		var cf := _code_font()
		var run_text: String = ("You type: %s\n" % ran.input if not ran.is_empty() and String(ran.input) != "" else "") + ("Screen shows:\n" + String(ran.output).strip_edges() if not ran.is_empty() else "")
		var run_h: float = 0.0 if ran.is_empty() else float(run_text.count("\n") + 1) * RUN_LINE_H + 34.0
		var note_h: float = 40.0 if String(a.note) != "" else 0.0
		var room: float = float(H - TOP - BOTTOM) - ASSEMBLY_HEAD_H - run_h - ASSEMBLY_BUTTONS_H - note_h
		var want := 0.0
		for k in lines.size(): want += ROW_H + (RULE_H if CodeAssembly.rule(String(lines[k])) != "" else 0.0)
		var scroll := ScrollContainer.new()
		scroll.name = "CodeRows"
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.custom_minimum_size.y = minf(want, maxf(minf(room, ROW_H * 3.0), ROW_H * 3.0))
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.size_flags_stretch_ratio = 100.0
		col.add_child(scroll)
		var rows := VBoxContainer.new()
		rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rows.add_theme_constant_override("separation", int(col.get_theme_constant("separation")))
		scroll.add_child(rows)
		for k in lines.size():
			var rl: String = CodeAssembly.rule(String(lines[k]))
			if rl != "":
				var rlab := label(rows, "// " + rl, cf, 15, Color("#6f6250"))
				rlab.name = "rule_%d" % k
			var b := Button.new()
			b.name = "line_%d" % k
			b.text = "%02d   %s" % [k + 1, lines[k]]
			b.focus_mode = Control.FOCUS_NONE
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.clip_text = true
			b.add_theme_font_override("font", mono)
			b.add_theme_font_size_override("font_size", 20)
			b.disabled = not ran.is_empty()
			b.add_theme_color_override("font_disabled_color", INK)
			b.add_theme_color_override("font_color", INK)
			b.add_theme_color_override("font_hover_color", RED)
			var st := _box(Color("#efe4c4"), PAPER_DEEP, 1, 4, 9)
			if k == int(a.picked): st = _box(Color("#f3e3a0"), GOLD, 3, 4, 9)
			elif k in a.wrong: st = _box(Color("#efc2b4"), RED, 2, 4, 9)
			b.add_theme_stylebox_override("normal", st)
			b.add_theme_stylebox_override("hover", _box(Color("#f6ecd0"), GOLD, 2, 4, 9))
			b.add_theme_stylebox_override("pressed", st)
			b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			b.pressed.connect(host.on_pick.bind(k))
			rows.add_child(b)
		gap(col, 6)
		var act := HBoxContainer.new()
		act.alignment = BoxContainer.ALIGNMENT_CENTER
		act.add_theme_constant_override("separation", 18)
		col.add_child(act)
		if not ran.is_empty():
			var scr := PanelContainer.new()
			scr.name = "AssemblyRun"
			scr.add_theme_stylebox_override("panel", _box(Color("#13110d"), GOLD, 2, 6, 10))
			col.add_child(scr)
			col.move_child(scr, act.get_index())
			label(scr, run_text, cf, 21, Color("#a6f0b0"))
			var un := plate(act, "Continue")
			un.name = "Continue"
			un.pressed.connect(host.on_finish_assembly)
		else:
			var sub := plate(act, "Submit")
			sub.name = "Submit"
			sub.pressed.connect(host.on_submit)
			var can := plate(act, "Cancel")
			can.name = "Cancel"
			can.pressed.connect(host.on_cancel_assembly)
		if String(a.note) != "": label(col, a.note, serif_italic, 25, RED, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		gap(col, 40)
		label(col, "This page is sealed.", pixel, 58, INK, HORIZONTAL_ALIGNMENT_CENTER)
		gap(col, 6)
		label(col, "Topic: " + String(pg.topic), serif_italic, 27, FAINT, HORIZONTAL_ALIGNMENT_CENTER)
		gap(col, 10)
		label(col, "Put its incantation back in order to unlock it.", serif, 28, INK, HORIZONTAL_ALIGNMENT_CENTER)
		gap(col, 24)
		var c := CenterContainer.new()
		col.add_child(c)
		var solve := plate(c, "Solve to unlock", 28)
		solve.name = "Solve"
		solve.pressed.connect(host.on_start_assembly.bind(pg.id))
	var fill := Control.new()
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(fill)

static func page(host: Node, idx: int) -> Control:
	if idx == 0: return contents(host)
	var pg: Dictionary = host.page_at(idx)
	if pg.is_empty() or not host.is_unlocked(pg.id) or host.assembly.get("id", "") == pg.id: return ability(host, idx)
	return code_page(host, idx)

# ---------------------------------------------------------------- the spreads for kids [Sir, 2026-11-30]

const BADGE_COLORS := [Color("#923d2c"), Color("#36685e"), Color("#5f547b"), Color("#ae5526"), Color("#6b5a2e")]
const CODE_BG := Color("#1a1526")
const CODE_INK := Color("#f3e9d2")
const CODE_DIM := Color("#9c8f78")
const SCREEN_INK := Color("#a6f0b0")
static var code_font: Font
static var _icon_glow_cache := {}
static var _seen_locked := {}

static func _code_font() -> Font:
	if code_font == null: code_font = load("res://assets/fonts/JetBrainsMono-Regular.ttf")
	return code_font

static func _dominant_glow(tex: Texture2D, fallback: Color) -> Color:
	if tex == null: return fallback
	var key := tex.get_instance_id()
	if _icon_glow_cache.has(key): return _icon_glow_cache[key]
	var img := tex.get_image()
	if img == null or img.is_empty(): return fallback
	var best := fallback
	var best_score := 0.0
	var step_x := maxi(1, img.get_width() / 24)
	var step_y := maxi(1, img.get_height() / 24)
	for y in range(0, img.get_height(), step_y):
		for x in range(0, img.get_width(), step_x):
			var c := img.get_pixel(x, y)
			if c.a < 0.7: continue
			var score := c.s * c.v
			if score > best_score:
				best_score = score
				best = c
	var result := best if best_score > 0.22 else fallback
	_icon_glow_cache[key] = result
	return result

static func _kid_rich(parent: Control, text: String, px: int, nm := "", color := INK) -> RichTextLabel:
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.scroll_active = false
	rt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rt.add_theme_font_override("normal_font", serif)
	rt.add_theme_font_override("bold_font", serif_bold)
	rt.add_theme_font_size_override("normal_font_size", px)
	rt.add_theme_font_size_override("bold_font_size", px)
	rt.add_theme_color_override("default_color", color)
	var parts := text.replace("[", "[lb]").split("**")
	var out := ""
	for i in parts.size(): out += ("[b]" + parts[i] + "[/b]") if i % 2 == 1 else parts[i]
	rt.text = out
	if nm != "": rt.name = nm
	parent.add_child(rt)
	return rt

static func _badge(parent: Control, n: int, color: Color, px := 22) -> void:
	var disc := PanelContainer.new()
	disc.custom_minimum_size = Vector2(px + 14, px + 14)
	disc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc.add_theme_stylebox_override("panel", _box(color, Color("#f1e6c8"), 2, int((px + 14) / 2), 0))
	parent.add_child(disc)
	var l := label(disc, str(n), sans_bold, px, Color("#f8f0dc"), HORIZONTAL_ALIGNMENT_CENTER, false)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

static func spell(host: Node, idx: int) -> Control:
	var pg: Dictionary = host.page_at(idx)
	var kid: Dictionary = pg.get("kid", {})
	var kind := int(pg.kind_i)
	var open: bool = host.is_unlocked(pg.id)
	var acc := _accent(host)
	var pr := paper("FIELD GRIMOIRE", "The spell", true, host, float(idx) * 2.3 + 7.0)
	var root: Control = pr[0]
	(root as Paper).accent = KIND_COLOR[kind]
	var col: VBoxContainer = pr[1]
	col.name = "SpellBody"
	col.add_theme_constant_override("separation", 10)
	label(col, "Page %d  ·  %s" % [idx, "passive" if kind == 3 else "spell"], pixel, 30, KIND_COLOR[kind], HORIZONTAL_ALIGNMENT_CENTER).name = "PageLabel"
	var tl := label(col, _title(pg), pixel, 66, INK, HORIZONTAL_ALIGNMENT_CENTER)
	tl.name = "Title"

	var art := String(kid.get("art", ""))
	var art_tex: Texture2D = load(art) if (art != "" and ResourceLoader.exists(art)) else null
	var icon_tex: Texture2D = icon(pg.icon)
	var glow_c := _dominant_glow(art_tex if art_tex != null else icon_tex, KIND_COLOR[kind])

	var just_unlocked := false
	if not open:
		_seen_locked[pg.id] = true
	elif _seen_locked.has(pg.id):
		_seen_locked.erase(pg.id)
		just_unlocked = true

	var pic := PanelContainer.new()
	pic.name = "Picture"
	pic.custom_minimum_size = Vector2(0, 184)
	pic.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	col.add_child(pic)
	if art_tex != null:
		var tr := TextureRect.new()
		tr.texture = art_tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.add_child(tr)
	else:
		var med := Medallion.new()
		med.tex = icon_tex
		med.dim = not open
		med.lit = open
		med.animate_unlock = just_unlocked
		med.framed = bool(pg.get("framed", false))
		if med.framed: med.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		med.radius = 74
		med.ring = glow_c
		med.custom_minimum_size = Vector2(184, 184)
		med.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cc := CenterContainer.new()
		cc.add_child(med)
		pic.add_child(cc)

	_kid_rich(col, String(kid.get("say", pg.description)), 31, "Say", INK)
	var chips := HFlowContainer.new()
	chips.name = "Chips"
	chips.alignment = FlowContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("h_separation", 12)
	chips.add_theme_constant_override("v_separation", 8)
	col.add_child(chips)
	for c in (kid.get("chips", []) as Array).slice(0, 3):
		var chip := PanelContainer.new()
		var st := _box(Color("#f3e7c6"), KIND_COLOR[kind], 2, 16, 8)
		st.content_margin_left = 16
		st.content_margin_right = 16
		chip.add_theme_stylebox_override("panel", st)
		label(chip, String(c), serif_bold, 27, INK, HORIZONTAL_ALIGNMENT_CENTER, false)
		chips.add_child(chip)
	var ex := PanelContainer.new()
	ex.name = "Example"
	ex.add_theme_stylebox_override("panel", _box(Color(0.6, 0.45, 0.26, 0.12), acc, 2, 6, 12))
	col.add_child(ex)
	var exl := label(ex, "For example: " + String(kid.get("example", "")), serif_italic, 27, INK)
	exl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label(col, "Loadout", pixel, 38, INK, HORIZONTAL_ALIGNMENT_CENTER)
	var hint := "Choose an active slot [1–4]." if kind != 3 else "Choose the passive slot [5]."
	if not open: hint = "Solve the Code Assembly to equip this page."
	elif not host.rank_ok(pg.rank): hint = "Requires adventure rank %s." % pg.rank
	label(col, host.notice if host.notice != "" else hint, serif_italic, 24, FAINT, HORIZONTAL_ALIGNMENT_CENTER)
	var slots := GridContainer.new()
	slots.name = "EquipRow"
	slots.columns = SLOTS.size()
	slots.add_theme_constant_override("h_separation", 8)
	col.add_child(slots)
	for i in SLOTS.size():
		var slot: String = SLOTS[i]
		var equipped: String = host.loadout.get(slot, "")
		var occupant: Dictionary = host.page_by_id(equipped)
		var title := _title(occupant) if not occupant.is_empty() else "Empty slot"
		var selected: bool = equipped == pg.id
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slots.add_child(cell)
		var b := link(cell, "+" if occupant.is_empty() else "", 32, FAINT)
		b.name = "slot_" + slot
		b.flat = false
		b.icon = icon(occupant.get("icon", null))
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(76, 76)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.tooltip_text = title
		b.disabled = not host.can_equip_selected(slot)
		var face := Color("#e4d4aa") if occupant.is_empty() else Color("#30251e")
		b.add_theme_stylebox_override("normal", _box(face, RED if selected else COLORS[i], 5 if selected else 3, 38, 14))
		b.add_theme_stylebox_override("hover", _box(face.lightened(0.13), RED, 5, 38, 14))
		b.add_theme_stylebox_override("pressed", _box(face.darkened(0.12), GOLD, 5, 38, 14))
		b.add_theme_stylebox_override("disabled", _box(face, FAINT, 2, 38, 14))
		b.pressed.connect(host.on_slot.bind(slot))
		var caption := HBoxContainer.new()
		caption.alignment = BoxContainer.ALIGNMENT_CENTER
		cell.add_child(caption)
		label(caption, "[5] Passive" if i == 4 else "[%d]" % (i + 1), pixel, 26, COLORS[i], HORIZONTAL_ALIGNMENT_CENTER, false)
		if selected:
			var remove := link(caption, "×", 22, RED)
			remove.name = "unequip_" + slot
			remove.tooltip_text = "Unequip"
			remove.pressed.connect(host.on_unequip.bind(slot))
		var name_label := label(cell, title, serif, 23, RED if selected else INK, HORIZONTAL_ALIGNMENT_CENTER)
		name_label.name = "title_" + slot
	_edge(root, "‹  Previous Page", "PrevPage", host.manual_flip.bind(-1))
	return root

static func code_page(host: Node, idx: int) -> Control:
	var pg: Dictionary = host.page_at(idx)
	var kid: Dictionary = pg.get("kid", {})
	var kind := int(pg.kind_i)
	var acc := _accent(host)
	var pr := paper("FIELD GRIMOIRE", "The code inside", false, host, float(idx) * 2.9 + 11.0)
	var root: Control = pr[0]
	(root as Paper).accent = KIND_COLOR[kind]
	var col: VBoxContainer = pr[1]
	col.name = "CodeBody"
	col.add_theme_constant_override("separation", 10)
	label(col, "The code inside  ·  %s" % String(pg.get("concept", "")), pixel, 30, KIND_COLOR[kind], HORIZONTAL_ALIGNMENT_CENTER).name = "CodeLabel"
	var more: bool = bool(host.get("more"))
	_edge(root, "Code lesson" if more else "Full rules", "FullRules", host.toggle_more, true, true)
	if more: _more(col, pg)
	else:
		label(col, String(kid.get("heading", pg.title)), pixel, 54, INK, HORIZONTAL_ALIGNMENT_CENTER).name = "CodeHeading"
		label(col, String(kid.get("sentence", "")), serif, 29, INK, HORIZONTAL_ALIGNMENT_CENTER).name = "CodeSentence"
		var block := PanelContainer.new()
		block.name = "CodeBlock"
		var bst := _box(CODE_BG, acc, 2, 6, 14)
		block.add_theme_stylebox_override("panel", bst)
		col.add_child(block)
		var lines_col := VBoxContainer.new()
		lines_col.add_theme_constant_override("separation", 6)
		block.add_child(lines_col)
		var mono_f := _code_font()
		if not bool(kid.get("full", false)):
			var hid := label(lines_col, "// inside main()", mono_f, 24, CODE_DIM)
			hid.name = "HiddenMain"
		var n := 0
		var lines: Array = kid.get("lines", [])
		for i in lines.size():
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			lines_col.add_child(row)
			var note := String(lines[i][1])
			if note != "":
				n += 1
				_badge(row, n, BADGE_COLORS[(n - 1) % BADGE_COLORS.size()], 20)
			else:
				var pad := Control.new()
				pad.custom_minimum_size = Vector2(34, 0)
				row.add_child(pad)
			var hl := PanelContainer.new()
			hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var c: Color = BADGE_COLORS[(n - 1) % BADGE_COLORS.size()] if note != "" else CODE_BG
			hl.add_theme_stylebox_override("panel", _box(Color(c, 0.45) if note != "" else Color(0, 0, 0, 0), Color(c, 0.9) if note != "" else Color(0, 0, 0, 0), 1, 4, 4))
			row.add_child(hl)
			var cl := label(hl, String(lines[i][0]), mono_f, 24, CODE_INK, HORIZONTAL_ALIGNMENT_LEFT, false)
			cl.name = "CodeLine%d" % i
		var calls := VBoxContainer.new()
		calls.name = "Callouts"
		calls.add_theme_constant_override("separation", 8)
		col.add_child(calls)
		n = 0
		for i in lines.size():
			var note := String(lines[i][1])
			if note == "": continue
			n += 1
			var r := HBoxContainer.new()
			r.add_theme_constant_override("separation", 12)
			calls.add_child(r)
			_badge(r, n, BADGE_COLORS[(n - 1) % BADGE_COLORS.size()], 20)
			_kid_rich(r, note, 27, "", INK)
		var scr := PanelContainer.new()
		scr.name = "Screen"
		scr.add_theme_stylebox_override("panel", _box(Color("#13110d"), acc, 2, 6, 12))
		col.add_child(scr)
		var srow := HBoxContainer.new()
		srow.add_theme_constant_override("separation", 14)
		scr.add_child(srow)
		label(srow, "Screen shows:", pixel, 32, Color("#e9dcb8"), HORIZONTAL_ALIGNMENT_LEFT, false)
		var sl := label(srow, String(kid.get("screen", "")), mono_f, 26, SCREEN_INK)
		sl.name = "ScreenText"
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill := Control.new()
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(fill)
	_next_edge(root, host, idx)
	return root

static func _more(col: VBoxContainer, pg: Dictionary) -> void:
	var box := VBoxContainer.new()
	box.name = "More"
	box.add_theme_constant_override("separation", 6)
	col.add_child(box)
	label(box, "The full rules", pixel, 44, INK, HORIZONTAL_ALIGNMENT_CENTER)
	label(box, String(pg.description), serif, 26, INK).name = "Description"
	if String(pg.get("special", "")) != "": label(box, "Special: " + String(pg.special), serif, 25, INK).name = "Special"
	var ledger := PanelContainer.new()
	ledger.name = "PageStats"
	ledger.add_theme_stylebox_override("panel", _box(Color(1, 1, 1, 0.18), INK, 2, 2, 8))
	box.add_child(ledger)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 2)
	ledger.add_child(grid)
	for row in pg.get("stats", []):
		var k := label(grid, String(row[0]), serif_bold, 24, INK, HORIZONTAL_ALIGNMENT_LEFT, false)
		k.custom_minimum_size.x = 260
		k.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		k.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		label(grid, String(row[1]), serif, 24, INK)
