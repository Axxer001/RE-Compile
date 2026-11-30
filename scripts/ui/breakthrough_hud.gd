extends CanvasLayer
## Portal chant console. The caller owns puzzle selection, validation and cooldowns.

signal submitted(text: String)
signal left

const LINE := Color("#ab8654")
const TITLE := Color("#f5e6cb")
const DIM_INK := Color("#c7b9a6")
const ERROR_INK := Color("#ff9d88")
const GOLD := Color("#f4bf75")
const MONO := preload("res://assets/fonts/JetBrainsMono-Regular.ttf")
const UI_FONT := preload("res://assets/fonts/EBGaramond-Variable.ttf")
const CPP_TYPES := ["int", "double", "char", "string", "bool", "void", "auto", "float"]
const CPP_KEYWORDS := ["const", "return", "using", "namespace", "std", "include", "main", "true", "false", "if", "else", "while", "for", "cout", "endl", "cin"]

var dim: ColorRect
var window: Control
var puzzle_title: Label
var depth_label: Label
var chips: HFlowContainer
var task_label: Label
var vars_label: Label
var expect_label: Label
var editor: TextEdit
var result_label: Label
var countdown_label: Label
var chant_button: Button
var leave_button: Button
var problem := {}
# [Sir, 2026-11-30] teaching patterns: the kid-level task scrolls; a "Remember:" page with its example code (folded);
# a "Don't forget" warning; after a wrong chant, its output beside the expected one and a hint; the skeleton prefilled.
var task_scroll: ScrollContainer
var remember_label: Label
var example_toggle: Button
var example_label: Label
var warn_label: Label
var last_box: PanelContainer
var last_label: Label
const SKEL_HEAD := ["#include <iostream>", "#include <string>", "using namespace std;", "", "int main() {"]
const SKEL_TAIL := ["  return 0;", "}"]
const SKELETON := "#include <iostream>\n#include <string>\nusing namespace std;\n\nint main() {\n  \n  return 0;\n}"
var _guard_on := false
var _last_ok := ""
var _last_caret := Vector2i(2, 5)
var _restoring := false

func _ready() -> void:
	layer = 20
	visible = false
	dim = ColorRect.new()
	dim.color = Color(0.015, 0.012, 0.01, 0.52)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	window = _Window.new()
	window.anchor_left = 0.075
	window.anchor_top = 0.075
	window.anchor_right = 0.925
	window.anchor_bottom = 0.925
	window.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(window)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]: margin.add_theme_constant_override("margin_" + side, 26)
	window.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	margin.add_child(col)
	col.add_child(_header())
	col.add_child(_rule())
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 22)
	col.add_child(body)
	body.add_child(_problem_column())
	body.add_child(_editor_column())
	col.add_child(_rule())
	col.add_child(_bottom_bar())

# ---- the parts ------------------------------------------------------------------------------------

func _box(border: Color, fill: Color, width := 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_content_margin_all(6)
	return sb

func _label(text: String, size: int, ink: Color, font: Font = UI_FONT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", ink)
	return l

func _caption(text: String) -> Label:
	var fv := FontVariation.new()
	fv.base_font = UI_FONT
	fv.spacing_glyph = 3
	return _label(text, 17, GOLD, fv)

func _header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var emblem := _Seal.new()
	emblem.custom_minimum_size = Vector2(78, 78)
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(emblem)
	var title := _label("Breakthrough Chant", 54, TITLE)
	row.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	depth_label = _label("", 24, GOLD)
	depth_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	depth_label.size_flags_vertical = Control.SIZE_FILL
	row.add_child(depth_label)
	return row

func _problem_column() -> Control:
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 38.0
	left_col.add_theme_constant_override("separation", 10)
	puzzle_title = _label("", 42, TITLE)
	puzzle_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left_col.add_child(puzzle_title)
	# [2026-11-30] everything under the title scrolls together (a long task, the example code, the last try), so the
	# column never runs past the window at 1280x720.
	task_scroll = ScrollContainer.new()
	task_scroll.name = "TaskScroll"
	task_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	task_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_child(task_scroll)
	var col2 := VBoxContainer.new()
	col2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col2.add_theme_constant_override("separation", 10)
	task_scroll.add_child(col2)
	col2.add_child(_caption("PAGES COVERED"))
	chips = HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 8)
	chips.add_theme_constant_override("v_separation", 8)
	col2.add_child(chips)
	col2.add_child(_rule())
	task_label = _label("", 23, TITLE)
	task_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	task_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col2.add_child(task_label)
	var rem_row := HBoxContainer.new()
	rem_row.add_theme_constant_override("separation", 10)
	col2.add_child(rem_row)
	remember_label = _label("", 19, GOLD)
	remember_label.name = "Remember"
	remember_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	remember_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rem_row.add_child(remember_label)
	example_toggle = _button("Example code ▸", false)
	example_toggle.name = "ExampleToggle"
	example_toggle.add_theme_font_size_override("font_size", 17)
	example_toggle.pressed.connect(toggle_example)
	rem_row.add_child(example_toggle)
	var exbox := PanelContainer.new()
	exbox.name = "ExampleCode"
	exbox.add_theme_stylebox_override("panel", _box(Color(LINE, 0.5), Color("#201e1c")))
	exbox.visible = false # folded until asked for
	example_label = _label("", 17, Color("#b9d6a3"), MONO)
	example_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	exbox.add_child(example_label)
	col2.add_child(exbox)
	warn_label = _label("", 19, Color("#ffb38a"))
	warn_label.name = "DontForget"
	warn_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col2.add_child(warn_label)
	col2.add_child(_caption("VARIABLES"))
	var vbox := PanelContainer.new()
	vbox.add_theme_stylebox_override("panel", _box(Color(LINE, 0.5), Color("#201e1c")))
	vars_label = _label("", 18, TITLE, MONO)
	vars_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	vbox.add_child(vars_label)
	col2.add_child(vbox)
	col2.add_child(_caption("EXPECTED OUTPUT"))
	var ebox := PanelContainer.new()
	ebox.add_theme_stylebox_override("panel", _box(Color(LINE, 0.5), Color("#201e1c")))
	expect_label = _label("", 18, GOLD, MONO)
	expect_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	ebox.add_child(expect_label)
	col2.add_child(ebox)
	last_box = PanelContainer.new() # after a wrong chant: what it printed, beside what the seal wanted, and a hint
	last_box.name = "LastTry"
	last_box.add_theme_stylebox_override("panel", _box(Color(ERROR_INK, 0.6), Color("#2a1a17")))
	last_label = _label("", 18, ERROR_INK, MONO)
	last_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	last_box.add_child(last_label)
	last_box.visible = false
	col2.add_child(last_box)
	col2.move_child(last_box, 0) # a returning player sees last time's output first
	var engraving := _GateEtching.new()
	engraving.mouse_filter = Control.MOUSE_FILTER_IGNORE
	engraving.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col2.add_child(engraving)
	return left_col

func _editor_column() -> Control:
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 62.0
	right_col.add_theme_constant_override("separation", 8)
	var heading := HBoxContainer.new()
	var label := _label("Chant inscription", 34, TITLE)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(label)
	heading.add_child(_label("C++", 18, GOLD, MONO))
	right_col.add_child(heading)
	editor = CodeEdit.new() # a TextEdit with the gutter for line numbers
	editor.name = "ChantEditor"
	editor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	editor.gutters_draw_line_numbers = true
	editor.wrap_mode = TextEdit.LINE_WRAPPING_NONE
	editor.scroll_smooth = false
	editor.add_theme_font_override("font", MONO)
	editor.add_theme_font_size_override("font_size", 19)
	editor.add_theme_color_override("caret_color", LINE)
	editor.add_theme_color_override("font_color", TITLE)
	editor.add_theme_color_override("line_number_color", Color(LINE, 0.55))
	editor.add_theme_color_override("current_line_color", Color("#302620"))
	editor.add_theme_color_override("selection_color", Color(LINE, 0.3))
	editor.add_theme_stylebox_override("normal", _box(Color(LINE, 0.7), Color("#141316")))
	editor.add_theme_stylebox_override("focus", _box(LINE, Color("#141316")))
	editor.syntax_highlighter = _ChantHighlighter.new() # C++ colours; the prefilled skeleton dimmed
	(editor.syntax_highlighter as _ChantHighlighter).hud = self
	editor.text_changed.connect(_guard)
	editor.caret_changed.connect(_note_caret)
	editor.focus_entered.connect(func() -> void:
		if OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"):
			DisplayServer.virtual_keyboard_show(editor.text)) # the phone keyboard [plan §4]
	right_col.add_child(editor)
	return right_col

func _highlighter() -> CodeHighlighter:
	var h := CodeHighlighter.new()
	h.number_color = Color("#ffcf6a")
	h.symbol_color = Color("#c4b8a1")
	h.function_color = Color("#e8cc93")
	h.member_variable_color = TITLE
	for t in CPP_TYPES: h.add_keyword_color(t, Color("#ffc284"))
	for k in CPP_KEYWORDS: h.add_keyword_color(k, Color("#d8a8c6"))
	h.add_color_region("\"", "\"", Color("#b9d6a3"))
	h.add_color_region("'", "'", Color("#b9d6a3"))
	h.add_color_region("//", "", Color("#6f8aa3"), true)
	h.add_color_region("/*", "*/", Color("#6f8aa3"))
	h.add_color_region("#", "", Color("#efa483"), true)
	return h

func _bottom_bar() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	chant_button = _button("[Ctrl+Enter]  CHANT", true)
	chant_button.pressed.connect(func() -> void: submitted.emit(editor.text))
	row.add_child(chant_button)
	leave_button = _button("[Esc]  LEAVE", false)
	leave_button.pressed.connect(func() -> void: left.emit())
	row.add_child(leave_button)
	result_label = _label("", 17, ERROR_INK, MONO)
	result_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(result_label)
	countdown_label = _label("", 20, GOLD)
	countdown_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	countdown_label.visible = false
	row.add_child(countdown_label)
	return row

func _button(text: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE # the editor keeps the keyboard
	b.add_theme_font_override("font", UI_FONT)
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", TITLE if primary else DIM_INK)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	var normal := _box(LINE if primary else Color(LINE, 0.5), Color("#71331f") if primary else Color("#211f20"), 2 if primary else 1)
	normal.set_content_margin_all(10)
	b.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#85462c")
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	return b

# ---- use ----------------------------------------------------------------------------------------------

## Shows `p` (a bank problem) for a portal labelled `depth`; `owned` decides each chip's look; `draft`: the
## text typed at this portal before (the editor starts empty the first time).
func open(p: Dictionary, depth: String, owned: Array, titles: Dictionary, draft := "", last := {}) -> void:
	problem = p
	depth_label.text = depth
	for ch in chips.get_children(): # out now (a freed chip's name would rename the new one)
		chips.remove_child(ch)
		ch.queue_free()
	for pg in p.get("pages", []):
		chips.add_child(_chip(String(titles.get(pg, pg)), pg in owned))
	puzzle_title.text = String(p.get("title", ""))
	var task := PackedStringArray(p.get("task", []))
	task.append("Your chant goes between { and return 0;")
	task.append("Check: the screen should show %s" % String(p.get("expected", "")).trim_suffix("\n"))
	task_label.text = "\n".join(task)
	task_scroll.scroll_vertical = 0
	var rem: Dictionary = p.get("remember", {})
	remember_label.text = String(rem.get("text", ""))
	var kid: Dictionary = load("res://scripts/core/page_library.gd").KID.get(String(rem.get("page", "")), {})
	var ex_lines: Array = (kid.get("lines", []) as Array).map(func(l): return String(l[0]).strip_edges())
	example_label.text = ("// inside main()\n" + "\n".join(PackedStringArray(ex_lines))) if not ex_lines.is_empty() else ""
	example_toggle.visible = example_label.text != ""
	example_label.get_parent().visible = false
	example_toggle.text = "Example code ▸"
	warn_label.text = String(p.get("warn", ""))
	last_box.visible = not last.is_empty()
	if not last.is_empty(): last_label.text = "Last time\nYour output:     %s\nExpected output: %s\n%s" % [String(last.get("got", "")), String(last.get("expected", "")), String(last.get("hint", ""))]
	var lines: Array = []
	for v in p.get("vars", []): lines.append("%s%s %s = %s;" % ["const " if bool(v.get("const", false)) else "", v.type, v.name, _value(v.value, String(v.type))])
	vars_label.text = "\n".join(PackedStringArray(lines)) if not lines.is_empty() else "(none: the program prints fixed text)"
	expect_label.text = String(p.get("expected", "")).trim_suffix("\n")
	_restoring = true
	editor.text = draft if draft != "" else SKELETON # the skeleton is written for you: the chant goes inside main
	_restoring = false
	_guard_on = _skeleton_ok(editor.text)
	editor.syntax_highlighter.clear_highlighting_cache() # the dimming follows the guard set just now
	_last_ok = editor.text
	if draft == "":
		editor.set_caret_line(5)
		editor.set_caret_column(2)
	_last_caret = Vector2i(editor.get_caret_column(), editor.get_caret_line())
	result_label.text = ""
	set_countdown(-1.0)
	visible = true
	editor.grab_focus()

func _chip(title: String, owned: bool) -> Control:
	var pc := PanelContainer.new()
	pc.name = "Chip_owned" if owned else "Chip_unowned"
	pc.add_theme_stylebox_override("panel", _box(LINE if owned else Color(LINE, 0.3), Color("#383024") if owned else Color("#1e1c20"), 1))
	var l := _label(title if owned else "%s  ·  Not yet found: on this map" % title, 21, TITLE if owned else DIM_INK)
	pc.add_child(l)
	return pc

static func _value(v: Variant, type: String) -> String:
	return load("res://scripts/core/breakthrough.gd").show_value(v, type)

func close() -> void:
	visible = false
	problem = {}
	if editor.has_focus(): editor.release_focus()
	if OS.has_feature("mobile"): DisplayServer.virtual_keyboard_hide()

func is_open() -> bool:
	return visible

## The interpreter's error under the editor ("" clears it).
func set_result(text: String) -> void:
	result_label.text = text

## The cooldown's countdown: shown from 10 s ("Hostiles return in 7"); below 0: hidden.
func set_countdown(seconds: float) -> void:
	var on := seconds >= 0.0
	countdown_label.visible = on
	if on: countdown_label.text = "Hostiles return in %d" % ceili(seconds)

func _input(event: InputEvent) -> void:
	if not visible: return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if (k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER) and (k.ctrl_pressed or k.meta_pressed):
			get_viewport().set_input_as_handled()
			submitted.emit(editor.text)
		elif k.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			left.emit()

## The left column's example code (the Remember page's taught lines), folded by default.
func toggle_example() -> void:
	var box: Control = example_label.get_parent()
	box.visible = not box.visible
	example_toggle.text = "Example code ▾" if box.visible else "Example code ▸"

## The skeleton stays: its 5 head lines and 2 tail lines, word for word, with any number of lines between.
static func _skeleton_ok(text: String) -> bool:
	var lines := text.split("\n")
	if lines.size() < SKEL_HEAD.size() + SKEL_TAIL.size(): return false
	for i in SKEL_HEAD.size():
		if lines[i] != SKEL_HEAD[i]: return false
	for i in SKEL_TAIL.size():
		if lines[lines.size() - SKEL_TAIL.size() + i] != SKEL_TAIL[i]: return false
	return true

func _note_caret() -> void:
	if not _restoring and _skeleton_ok(editor.text): _last_caret = Vector2i(editor.get_caret_column(), editor.get_caret_line())

## The guard: an edit that breaks the skeleton is undone (the caret goes back where it was).
func _guard() -> void:
	if _restoring or not _guard_on: return
	if _skeleton_ok(editor.text):
		_last_ok = editor.text
		return
	_restoring = true
	editor.text = _last_ok
	editor.set_caret_line(_last_caret.y)
	editor.set_caret_column(_last_caret.x)
	_restoring = false

## Whether `line` is one of the skeleton's (read-only, dimmed). Dimmed by its shape too [2026-11-30]: the head
## (only skeleton lines, up to int main() {) and the tail (return 0; }), so a typed or retried program that
## leaves out the blank line still shows its frame dim.
func skeleton_line(line: int) -> bool:
	var n := editor.get_line_count()
	if _guard_on: return line < SKEL_HEAD.size() or line >= n - SKEL_TAIL.size()
	if line >= n - SKEL_TAIL.size():
		for i in SKEL_TAIL.size():
			if editor.get_line(n - SKEL_TAIL.size() + i) != SKEL_TAIL[i]: return false
		return true
	for k in range(0, mini(n, SKEL_HEAD.size())):
		var t := editor.get_line(k)
		if not t in SKEL_HEAD: return false
		if t == "int main() {": return line <= k
	return false

func _rule() -> ColorRect:
	var rule := ColorRect.new()
	rule.custom_minimum_size.y = 1
	rule.color = Color("#6e5638")
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule

## Engraved quill and broken seal. All coordinates are local to the medallion.
class _Seal extends Control:
	func _draw() -> void:
		draw_set_transform(size * 0.5, 0.0, Vector2.ONE * minf(size.x, size.y) / 80.0)
		draw_circle(Vector2.ZERO, 36, Color("#352821"))
		for radius in [36, 31, 24]:
			draw_arc(Vector2.ZERO, radius, 0, TAU, 48, LINE, 1, true)
		for i in 12:
			var direction: Vector2 = Vector2.UP.rotated(i * TAU / 12)
			draw_line(direction * 28, direction * 31, GOLD)
		draw_colored_polygon(PackedVector2Array([Vector2(-15,21),Vector2(-4,-4),Vector2(18,-23),Vector2(13,-5),Vector2(7,-4),Vector2(8,0),Vector2(-2,6)]), GOLD)
		draw_line(Vector2(-17,24), Vector2(13,-16), Color("#9a542e"), 2, true)

## C++ colours for the chant (types, keywords, strings, chars, numbers, comments, #include); the prefilled
## skeleton's lines are drawn dim, so it reads as the frame the chant goes into.
class _ChantHighlighter extends SyntaxHighlighter:
	const TYPES := ["int", "double", "char", "string", "bool", "void", "auto", "float"]
	const KEYWORDS := ["const", "return", "using", "namespace", "std", "include", "main", "true", "false", "if", "else", "while", "for", "cout", "endl", "cin"]
	const SKEL_INK := Color(0.71, 0.65, 0.55, 0.42) # the written frame: muted parchment at ~40%, the chant in full colour
	var hud: Node
	func _get_line_syntax_highlighting(line: int) -> Dictionary:
		var te := get_text_edit()
		if te == null: return {}
		if hud != null and hud.skeleton_line(line): return {0: {"color": SKEL_INK}}
		var text := te.get_line(line)
		if text.strip_edges().begins_with("#"): return {0: {"color": Color("#efa483")}}
		var out := {}
		var i := 0
		var n := text.length()
		while i < n:
			var c := text[i]
			if c == "/" and i + 1 < n and text[i + 1] == "/":
				out[i] = {"color": Color("#6f8aa3")}
				return out
			if c == "\"" or c == "'":
				var e := i + 1
				while e < n and text[e] != c: e += 2 if text[e] == "\\" else 1
				out[i] = {"color": Color("#b9d6a3")}
				i = mini(e + 1, n)
				continue
			if _word(c):
				var e2 := i
				while e2 < n and (_word(text[e2]) or (text[e2] >= "0" and text[e2] <= "9")): e2 += 1
				var w := text.substr(i, e2 - i)
				out[i] = {"color": Color("#ffc284") if w in TYPES else (Color("#d8a8c6") if w in KEYWORDS else Color("#f5e6cb"))}
				i = e2
				continue
			if c >= "0" and c <= "9":
				out[i] = {"color": Color("#ffcf6a")}
				while i < n and ((text[i] >= "0" and text[i] <= "9") or text[i] == "."): i += 1
				continue
			out[i] = {"color": Color("#c4b8a1")}
			i += 1
		return out
	static func _word(c: String) -> bool:
		return (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or c == "_"

class _Window extends Control:
	func _draw() -> void:
		var bounds := Rect2(Vector2.ZERO, size)
		draw_rect(bounds.grow(4), Color("#131114"))
		draw_rect(bounds, Color("#232123"))
		var rng := RandomNumberGenerator.new()
		rng.seed = 1892
		for i in 1650:
			var pos := Vector2(rng.randf() * size.x, rng.randf() * size.y)
			draw_line(pos, pos + Vector2(rng.randf_range(1, 11), -1), Color(0.8, 0.65, 0.45, rng.randf_range(0.012, 0.065)))
		draw_rect(Rect2(0, 0, size.x, 108), Color("#1c191a"))
		draw_rect(bounds, LINE, false, 1)
		draw_rect(bounds.grow(-6), Color("#544537"), false, 1)
		for side_x in [0, 1]:
			for side_y in [0, 1]:
				var edge := Vector2(side_x * size.x, side_y * size.y)
				var inward := Vector2(1 - side_x * 2, 1 - side_y * 2)
				draw_set_transform(edge, 0.0, inward)
				draw_colored_polygon(PackedVector2Array([Vector2(1,1),Vector2(54,1),Vector2(37,5),Vector2(11,6),Vector2(6,11),Vector2(5,37),Vector2(1,54)]), LINE)
				draw_line(Vector2(8,23), Vector2(23,8), GOLD, 1, true)
				draw_circle(Vector2(7,7), 2, Color("#272022"))

## A drypoint-style engraving of the portal seal. It yields its space to longer puzzles.
class _GateEtching extends Control:
	func _draw() -> void:
		if size.y < 100:
			return
		var unit: float = minf(size.x / 385.0, size.y / 230.0)
		draw_set_transform(size * 0.5, 0, Vector2.ONE * unit)
		var ink := Color("#766348")
		var faint := Color("#484039")
		var ember := Color("#ba8253")
		var origin := Vector2(0,-12)
		for radius in [68, 75, 91]:
			draw_arc(origin, radius, PI * 0.86, TAU + PI * 0.14, 96, faint, 1, true)
		for i in 49:
			var direction := Vector2.from_angle(PI + i * PI / 48.0)
			draw_line(origin + direction * 76, origin + direction * (85 if i % 4 == 0 else 79), ink, 1, true)
		for side in [-1,1]:
			for offset in [0,5,11]:
				var x: float = side * (57.0 - offset)
				draw_polyline(PackedVector2Array([Vector2(x,58),Vector2(x,-11),Vector2(x*0.86,-38),Vector2(x*0.54,-60),Vector2(0,-82+offset)]), ink, 1, true)
			for i in 8:
				var h: float = i * 8 - 8
				draw_line(Vector2(side*56,h),Vector2(side*47,h-3),faint)
			draw_line(Vector2(side*65,64),Vector2(side*147,75),faint)
		for i in 3:
			var width: float = 63 + 12*i
			draw_line(Vector2(-width,58+5*i),Vector2(width,58+5*i),ink)
		var seal := Vector2(0,-12)
		for radius in [18,22]:
			draw_arc(seal,radius,0,TAU,32,ember,1,true)
		draw_polyline(PackedVector2Array([Vector2(0,-41),Vector2(10,-12),Vector2(0,16),Vector2(-10,-12),Vector2(0,-41)]),ember,2,true)
		draw_line(Vector2(-29,-12),Vector2(29,-12),ink)
