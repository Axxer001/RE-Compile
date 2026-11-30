extends CanvasLayer
## The magical preview [Sir, 2026-11-30; docs/plan-tutorial.md §3-5]: a panel that fades in above the book and
## plays a solution being built, one step at a time, each step with a one-line reason. Reusable: the page unlock
## (Code Assembly), the stat chant (blanks filled) and the Breakthrough (a program typed inside the skeleton).
## A step is {lines: the code after it, focus: the line it changed, reason}. It plays by itself (STEP_S a step,
## the changed line typing in); [Space] skips to the next step; at the end, Replay or Got it (`finished`).

signal finished

const MONO := preload("res://assets/fonts/JetBrainsMono-Regular.ttf")
const SERIF := preload("res://assets/fonts/EBGaramond-Variable.ttf")
const CodeAssembly = preload("res://scripts/core/code_assembly.gd")
const ChantEngine = preload("res://scripts/core/chant_engine.gd")
const STEP_S := 1.8               # seconds a step stays (the typing included)
const TYPE_CPS := 40.0            # the changed line types in at this rate
const FADE_S := 0.35
const GOLD := Color("#f4bf75")
const VIOLET := Color("#b99cff")
const INK := Color("#f5e6cb")
const DIM := Color(0.96, 0.9, 0.8, 0.45)

var title := ""
var steps: Array = []
var step_i := 0
var t := 0.0                      # time on the current step
var done := false
var auto := true                  # its own clock runs on frames (tests turn it off and call advance)

var panel: PanelContainer
var title_label: Label
var code_label: RichTextLabel
var reason_label: Label
var counter: Label
var replay_btn: Button
var ok_btn: Button
var sparkle: Control

# ---------------------------------------------------------------- step builders
## Code Assembly: the lines go in, in order, each with its rule.
static func for_assembly(variant: Dictionary) -> Array:
	var out := []
	var lines: Array = variant.get("lines", [])
	for i in lines.size():
		var why := CodeAssembly.rule(String(lines[i]))
		out.append({"lines": lines.slice(0, i + 1), "focus": i, "reason": _sentence(why) if why != "" else "This line goes here."})
	if variant.has("output"):
		var typed := ("You type %s. " % variant.input) if String(variant.get("input", "")) != "" else ""
		out.append({"lines": lines, "focus": -1, "reason": "It runs! %sThe screen shows: %s" % [typed, CodeAssembly.screen(variant).strip_edges()]})
	return out

## A rule as a sentence: a capital first letter, unless it starts with code (cout, cin, const... stay as written).
static func _sentence(why: String) -> String:
	var first := why.split(" ")[0].trim_suffix(":").trim_suffix(",")
	var code := first in ["cout", "cin", "const", "if", "main", "endl", "int", "double", "char", "string", "bool", "return"]
	return (why if code else why[0].to_upper() + why.substr(1)) + "."

## Stat chant: its blanks shown, then filled one by one (what goes there and why), each line then working.
static func for_chant(problem: Dictionary) -> Array:
	var lines: Array = (problem.get("lines", []) as Array).duplicate()
	var out := [{"lines": lines.duplicate(), "focus": -1, "reason": "A chant hides pieces of a page's code. Each blank needs one piece back."}]
	var at: Array = problem.get("at", [])
	for n in (problem.get("answers", []) as Array).size():
		var li := int(at[n]) if n < at.size() else -1
		for k in lines.size(): lines[k] = String(lines[k]).replace("[?%d]" % (n + 1), String(problem.answers[n]))
		var works := ChantEngine.line_result(problem, n)
		out.append({"lines": lines.duplicate(), "focus": li, "reason": ChantEngine.guide(problem, n) + ("  " + works if works != "" else "")})
	return out

## Breakthrough: the written skeleton, then the chant typed inside main, line by line.
static func for_breakthrough(problem: Dictionary, skeleton: String) -> Array:
	var sk := skeleton.split("\n")
	var head: Array = []
	var tail: Array = []
	var at_body := false
	for l in sk:
		if l.strip_edges() == "" and head.size() >= 1 and String(head[-1]) == "int main() {":
			at_body = true # the empty line inside main is where the chant goes
			continue
		if at_body: tail.append(l)
		else: head.append(l)
	var body: Array = []
	var inside := false
	for l in String(problem.get("solution", "")).split("\n"):
		if l == "  return 0;": inside = false
		if inside: body.append(l)
		if l == "int main() {": inside = true
	var out := [{"lines": head + tail, "focus": -1, "reason": "The frame is written for you. Your chant goes inside main, between { and return 0;."}]
	for i in body.size():
		var why := CodeAssembly.rule(String(body[i]))
		out.append({"lines": head + body.slice(0, i + 1) + tail, "focus": head.size() + i, "reason": _sentence(why) if why != "" else "The next line of the chant."})
	out.append({"lines": head + body + tail, "focus": -1, "reason": "Done! The seal wants to see: " + String(problem.get("expected", "")).strip_edges()})
	return out

# ---------------------------------------------------------------- the panel
func _ready() -> void:
	layer = 65
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel = PanelContainer.new()
	panel.name = "MagicPreview"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.05, 0.1, 0.93)
	sb.border_color = GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.shadow_color = Color(VIOLET, 0.45)
	sb.shadow_size = 22
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	title_label = _label(head, SERIF, 26, GOLD)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	counter = _label(head, SERIF, 20, DIM)
	code_label = RichTextLabel.new()
	code_label.name = "PreviewCode"
	code_label.bbcode_enabled = true
	code_label.fit_content = true
	code_label.scroll_active = false
	code_label.autowrap_mode = TextServer.AUTOWRAP_OFF # code keeps its lines (wrapping would stack it a letter a row)
	code_label.add_theme_font_override("normal_font", MONO)
	code_label.add_theme_color_override("default_color", DIM)
	col.add_child(code_label)
	reason_label = _label(col, SERIF, 22, INK)
	reason_label.name = "PreviewReason"
	reason_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 14)
	col.add_child(row)
	var hint := _label(row, SERIF, 18, DIM)
	hint.text = "[Space] next step"
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	replay_btn = _button(row, "Replay")
	replay_btn.name = "PreviewReplay"
	replay_btn.pressed.connect(replay)
	ok_btn = _button(row, "Got it")
	ok_btn.name = "PreviewOk"
	ok_btn.pressed.connect(close)
	sparkle = _Sparkle.new()
	sparkle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sparkle)
	visible = false

func _label(parent: Node, font: Font, size: int, ink: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", ink)
	parent.add_child(l)
	return l

func _button(parent: Node, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", SERIF)
	b.add_theme_font_size_override("font_size", 20)
	for st in ["normal", "hover", "pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color("#3a2a52") if st != "hover" else Color("#4d3870")
		s.border_color = GOLD
		s.set_border_width_all(1)
		s.set_corner_radius_all(6)
		s.content_margin_left = 16
		s.content_margin_right = 16
		s.content_margin_top = 6
		s.content_margin_bottom = 6
		b.add_theme_stylebox_override(st, s)
	b.add_theme_color_override("font_color", INK)
	parent.add_child(b)
	return b

## Play `steps_in` under `title_in` from the first step.
func play(title_in: String, steps_in: Array) -> bool:
	if steps_in.is_empty(): return false
	title = title_in
	steps = steps_in
	visible = true
	panel.modulate.a = 0.0
	replay()
	return true

func replay() -> void:
	step_i = 0
	t = 0.0
	done = false
	_show()

func playing() -> bool:
	return visible

func close() -> void:
	if not visible: return
	visible = false
	finished.emit()

## [Space]: the next step now (the end: nothing more).
func next_step() -> void:
	if done: return
	if step_i + 1 < steps.size():
		step_i += 1
		t = 0.0
	else:
		done = true
	_show()

## Time passes (the panel's own clock: tests drive it directly).
func advance(delta: float) -> void:
	if not visible: return
	panel.modulate.a = minf(1.0, panel.modulate.a + delta / FADE_S)
	if done: return
	t += delta
	if t >= STEP_S: next_step()
	else: _show()

func _process(delta: float) -> void:
	if auto: advance(delta)
	if visible:
		(sparkle as _Sparkle).t += delta
		sparkle.queue_redraw()

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SPACE:
		get_viewport().set_input_as_handled()
		next_step()

## How many characters of the focus line have typed in.
func typed() -> int:
	var s: Dictionary = steps[step_i] if step_i < steps.size() else {}
	var f := int(s.get("focus", -1))
	if f < 0 or done: return -1
	return int(t * TYPE_CPS)

func _show() -> void:
	var s: Dictionary = steps[step_i]
	var lines: Array = s.get("lines", [])
	var f := int(s.get("focus", -1))
	var n := typed()
	var bb := ""
	for i in lines.size():
		var text := String(lines[i])
		if i == f and n >= 0 and n < text.length(): text = text.substr(0, n) + "▌"
		text = text.replace("[", "[lb]")
		if i == f: bb += "[color=#%s]%s[/color]" % [GOLD.to_html(false), text]
		else: bb += text
		if i < lines.size() - 1: bb += "\n"
	code_label.text = bb
	reason_label.text = String(s.get("reason", ""))
	title_label.text = title
	counter.text = "Step %d of %d" % [step_i + 1, steps.size()]
	replay_btn.visible = done
	ok_btn.visible = done
	_layout()

func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1920, 1080)
	var k := vs.y / 1080.0
	panel.custom_minimum_size.x = minf(vs.x - 80.0, 900.0 * k)
	code_label.add_theme_font_size_override("normal_font_size", int(round(20 * k)))
	panel.reset_size() # shrink to this step's content (a shorter step after a longer one)
	var sz := panel.size
	panel.position = Vector2((vs.x - sz.x) * 0.5, 40.0 * k) # above the book
	sparkle.position = panel.position
	sparkle.size = panel.size

## Motes of light drifting along the panel's edge: the magic.
class _Sparkle extends Control:
	var t := 0.0
	func _draw() -> void:
		var per := 2.0 * (size.x + size.y)
		if per <= 0.0: return
		for i in 14:
			var d := fposmod(t * 70.0 + i * per / 14.0, per)
			var p: Vector2
			if d < size.x: p = Vector2(d, 0)
			elif d < size.x + size.y: p = Vector2(size.x, d - size.x)
			elif d < 2.0 * size.x + size.y: p = Vector2(size.x - (d - size.x - size.y), size.y)
			else: p = Vector2(0, size.y - (d - 2.0 * size.x - size.y))
			var a := 0.5 + 0.5 * sin(t * 3.0 + i)
			draw_circle(p, 5.0, Color(VIOLET, 0.25 * a))
			draw_circle(p, 2.2, Color(GOLD, 0.9 * a))
