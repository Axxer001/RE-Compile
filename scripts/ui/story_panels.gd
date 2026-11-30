extends CanvasLayer
## The introduction's story panels [Sir, 2026-11-30; docs/plan-tutorial.md §2, §9]. Full screen, one scene at a
## time from data/tutorial/tutorial_story.json, its 1-3 lines in a parchment box underneath. Astra's art drops in by
## path: while a scene's image file is missing, a title card with its caption stands in.
## [F] shows the next line, then the next panel. [Esc] asks once, "Skip the story?" (Yes/No in the page, no system
## dialog). `finished(skipped)` when the last panel is done or the story is skipped.

signal finished(skipped: bool)

const VoiceBlip := preload("res://scripts/ui/voice_blip.gd")
const CPS := 45.0        # each line types out at this rate, with its speaker's voice blips [Sir, 2026-11-30]
var shown := 0.0
var voice: Node

const DATA := "res://data/tutorial/tutorial_story.json"
const SERIF := preload("res://assets/fonts/EBGaramond-Variable.ttf")
const PARCH := Color("#eadaaf")
const BRONZE := Color("#997243")
const BRONZE_DARK := Color("#5c3f26")
const INK := Color("#33291e")
const NIGHT := Color("#14110d")
const NUMERALS := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII"]

var scenes: Array = []
var scene_i := 0
var line_i := 0
var asking := false

var art: TextureRect
var card: PanelContainer
var card_num: Label
var card_caption: Label
var card_mood: Label
var box: PanelContainer
var speaker_tab: PanelContainer
var speaker_label: Label
var line_label: Label
var hint: Label
var ask: PanelContainer
var ask_yes: Button
var ask_no: Button

static func load_scenes() -> Array:
	if not FileAccess.file_exists(DATA): return []
	var d = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return (d.get("scenes", []) as Array) if d is Dictionary else []

func _ready() -> void:
	layer = 70
	process_mode = Node.PROCESS_MODE_ALWAYS
	voice = VoiceBlip.new()
	voice.name = "Voice"
	add_child(voice)
	var bg := ColorRect.new()
	bg.name = "StoryBack"
	bg.color = NIGHT
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	art = TextureRect.new()
	art.name = "StoryArt"
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE # sized by _layout: whole, aspect kept [Sir, 2026-11-30]
	add_child(art)
	# The stand-in title card: the scene's numeral, its caption and mood, until the art arrives.
	card = PanelContainer.new()
	card.name = "PlaceholderCard"
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color("#221a13")
	cs.border_color = BRONZE
	cs.set_border_width_all(3)
	cs.set_content_margin_all(60)
	card.add_theme_stylebox_override("panel", cs)
	add_child(card)
	var cc := VBoxContainer.new()
	cc.alignment = BoxContainer.ALIGNMENT_CENTER
	cc.add_theme_constant_override("separation", 18)
	card.add_child(cc)
	card_num = _label(cc, 64, Color("#f4bf75"))
	card_caption = _label(cc, 38, Color("#f5e6cb"))
	card_mood = _label(cc, 26, Color("#c7b9a6"))
	for l in [card_num, card_caption, card_mood]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# The line box.
	box = PanelContainer.new()
	box.name = "StoryBox"
	var sb := StyleBoxFlat.new()
	sb.bg_color = PARCH
	sb.border_color = BRONZE
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 40
	sb.content_margin_right = 40
	sb.content_margin_top = 26
	sb.content_margin_bottom = 22
	box.add_theme_stylebox_override("panel", sb)
	add_child(box)
	line_label = _label(box, 32, INK)
	line_label.name = "StoryLine"
	line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	speaker_tab = PanelContainer.new()
	speaker_tab.name = "SpeakerTab"
	var tb := StyleBoxFlat.new()
	tb.bg_color = BRONZE_DARK
	tb.border_color = BRONZE
	tb.set_border_width_all(3)
	tb.set_corner_radius_all(6)
	tb.content_margin_left = 18
	tb.content_margin_right = 18
	tb.content_margin_top = 4
	tb.content_margin_bottom = 4
	speaker_tab.add_theme_stylebox_override("panel", tb)
	add_child(speaker_tab)
	speaker_label = _label(speaker_tab, 24, Color("#f5e6cb"))
	speaker_label.text = "Grimoire"
	hint = _label(self, 20, Color("#c7b9a6"))
	hint.name = "StoryHint"
	hint.text = "[F] Next     [Esc] Skip the story"
	# Skip the story? Asked once, in the page.
	ask = PanelContainer.new()
	ask.name = "SkipAsk"
	var asb := StyleBoxFlat.new()
	asb.bg_color = PARCH
	asb.border_color = BRONZE
	asb.set_border_width_all(4)
	asb.set_corner_radius_all(12)
	asb.set_content_margin_all(28)
	asb.shadow_color = Color(0, 0, 0, 0.6)
	asb.shadow_size = 24
	ask.add_theme_stylebox_override("panel", asb)
	add_child(ask)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 18)
	ask.add_child(av)
	var q := _label(av, 34, INK)
	q.text = "Skip the story?"
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	av.add_child(row)
	ask_yes = _button(row, "Yes, skip  [Enter]")
	ask_yes.name = "SkipYes"
	ask_yes.pressed.connect(skip)
	ask_no = _button(row, "No, keep watching  [Esc]")
	ask_no.name = "SkipNo"
	ask_no.pressed.connect(func() -> void: set_asking(false))
	visible = false

func _label(parent: Node, size: int, ink: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", SERIF)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", ink)
	parent.add_child(l)
	return l

func _button(parent: Node, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", SERIF)
	b.add_theme_font_size_override("font_size", 24)
	for st in ["normal", "hover", "pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = BRONZE_DARK if st != "hover" else Color("#7a5534")
		s.set_corner_radius_all(6)
		s.set_content_margin_all(12)
		b.add_theme_stylebox_override(st, s)
	b.add_theme_color_override("font_color", Color("#f5e6cb"))
	b.add_theme_color_override("font_hover_color", Color("#ffffff"))
	parent.add_child(b)
	return b

## Start at the first scene (data read now, so edited lines show without a restart).
func play() -> bool:
	scenes = load_scenes()
	if scenes.is_empty(): return false
	scene_i = 0
	line_i = 0
	shown = 0.0
	asking = false
	visible = true
	_show()
	return true

func playing() -> bool:
	return visible

func scene() -> Dictionary:
	return scenes[scene_i] if playing() and scene_i < scenes.size() else {}

## The scene's art, or null when its file isn't there yet (the title card stands in).
func art_for(s: Dictionary) -> Texture2D:
	var path := String(s.get("image", ""))
	return load(path) as Texture2D if path != "" and ResourceLoader.exists(path) else null

## The line is still typing out.
func typing() -> bool:
	return playing() and shown < float(line_label.text.length())

## The rest of the line at once (no blips for the skipped letters).
func finish_line() -> void:
	voice.stop()
	shown = float(line_label.text.length())
	line_label.visible_characters = -1

## [F]: mid-line it finishes the line; then the next line, else the next panel, else the end.
func next() -> void:
	if not playing() or asking: return
	if typing():
		finish_line()
		return
	var lines: Array = scene().get("lines", [])
	if line_i + 1 < lines.size():
		line_i += 1
	elif scene_i + 1 < scenes.size():
		scene_i += 1
		line_i = 0
	else:
		_end(false)
		return
	_show()

func set_asking(on: bool) -> void:
	asking = on and playing()
	ask.visible = asking

func skip() -> void:
	if playing(): _end(true)

func _end(skipped: bool) -> void:
	voice.stop()
	visible = false
	asking = false
	finished.emit(skipped)

func _input(event: InputEvent) -> void:
	if not playing() or not (event is InputEventKey) or not event.pressed or event.echo: return
	var k: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	get_viewport().set_input_as_handled() # the story owns the keys while it plays
	if asking:
		if k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_Y: skip()
		elif k == KEY_ESCAPE or k == KEY_N: set_asking(false)
		return
	if k == KEY_ESCAPE: set_asking(true)
	elif k == KEY_F or k == KEY_SPACE or k == KEY_ENTER: next()

func _show() -> void:
	var s := scene()
	var tex := art_for(s)
	art.texture = tex
	art.visible = tex != null
	card.visible = tex == null
	card_num.text = NUMERALS[scene_i] if scene_i < NUMERALS.size() else str(scene_i + 1)
	card_caption.text = String(s.get("caption", ""))
	card_mood.text = String(s.get("mood", ""))
	var line: Dictionary = (s.get("lines", []) as Array)[line_i] if line_i < (s.get("lines", []) as Array).size() else {}
	if line_label.text != String(line.get("text", "")) or shown == 0.0: # a new line types out, with its voice
		line_label.text = String(line.get("text", ""))
		shown = 0.0
		line_label.visible_characters = 0
		voice.begin(String(line.get("speaker", "narrator")))
	var g := String(line.get("speaker", "narrator")) == "grimoire"
	speaker_tab.visible = g # the Grimoire's lines carry its name; the narrator's don't
	ask.visible = asking
	_layout()

func _process(d: float) -> void:
	if not playing(): return
	_layout()
	if typing() and not asking:
		var was := int(shown)
		shown = minf(shown + CPS * d, float(line_label.text.length()))
		voice.reveal(line_label.text, was, int(shown))
		line_label.visible_characters = int(shown) if typing() else -1

## The art's shown size inside `room` [Sir, 2026-11-30: whole, fitted, dark bars at the sides]: its aspect kept, at the
## largest whole-number scale that fits (every art pixel a clean square block), else the largest fit.
static func art_size(tex: Vector2, room: Vector2) -> Vector2:
	if tex.x <= 0.0 or tex.y <= 0.0: return Vector2.ZERO
	var fit := minf(room.x / tex.x, room.y / tex.y)
	return tex * (floorf(fit) if fit >= 1.0 else fit)

func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1920, 1080)
	var k := vs.y / 1080.0
	var bh := 190.0 * k
	box.position = Vector2(120 * k, vs.y - bh - 70 * k)
	box.size = Vector2(vs.x - 240 * k, bh)
	line_label.add_theme_font_size_override("font_size", int(round(34 * k)))
	speaker_tab.position = box.position + Vector2(28 * k, -22 * k)
	speaker_label.add_theme_font_size_override("font_size", int(round(24 * k)))
	hint.add_theme_font_size_override("font_size", int(round(20 * k)))
	hint.position = Vector2(vs.x - hint.get_combined_minimum_size().x - 40 * k, vs.y - 50 * k)
	card.offset_bottom = -(bh + 90 * k) # the card above the box
	# The art in the room above the line box, so the box never covers it (panel 5's hands and book sit at its bottom).
	var room := Rect2(Vector2(40, 24) * k, Vector2(vs.x - 80 * k, box.position.y - 24 * k - 24 * k))
	if art.texture != null:
		art.size = art_size(art.texture.get_size(), room.size)
		art.position = (room.position + (room.size - art.size) * 0.5).round()
	card_num.add_theme_font_size_override("font_size", int(round(72 * k)))
	card_caption.add_theme_font_size_override("font_size", int(round(40 * k)))
	card_mood.add_theme_font_size_override("font_size", int(round(26 * k)))
	var asz := ask.get_combined_minimum_size()
	ask.size = asz
	ask.position = (vs - asz) * 0.5
