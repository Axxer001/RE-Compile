extends VBoxContainer
## The HUD's code trace (S-02) [roster 2026-11-27]: the line of code each cast
## "ran", e.g. `i = 3 → castFireball()` or `50 > 50 → false`. Presentation only.
## Gameplay & World formats the text and emits it; this node shows at most
## MAX_LINES, newest at the bottom, and fades each one HOLD_S after its last
## update. Lines with the same cast_id update in place, so a 10-shot loop is one
## line counting up, not ten.
##   push(cast_id, text, tone, now)  one trace event (tone: step|true|false|error)
##   tick(now)                       fades and drops old lines; call every frame

const TRACE_FONT = preload("res://assets/fonts/EBGaramond-Variable.ttf")
const MAX_LINES := 3
const FONT_PX := 19            # canvas px at the 1920 x 1080 base size
const HOLD_S := 2.5            # fully visible for this long after the last update
const FADE_S := 0.6            # then fades out over this
const TONES := {
	&"step": Color("#f1e6c8"),
	&"true": Color("#9fd89a"),
	&"false": Color("#f0a35e"),
	&"error": Color("#ff7a6b"),
}

## One shown line: {cast_id: int, text: String, tone: StringName, at: float}.
var lines: Array[Dictionary] = []

func _init() -> void:
	name = "TraceLine"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override("separation", 2)

## Records one trace event. A cast_id already shown replaces its text and
## restarts its fade; otherwise it's a new line and the oldest drops past MAX_LINES.
func push(cast_id: int, text: String, tone: StringName, now: float) -> void:
	var tone_ok: StringName = tone if TONES.has(tone) else &"step"
	for l in lines:
		if l.cast_id == cast_id:
			l.text = text
			l.tone = tone_ok
			l.at = now
			_sync(now)
			return
	lines.append({"cast_id": cast_id, "text": text, "tone": tone_ok, "at": now})
	while lines.size() > MAX_LINES: lines.pop_front()
	_sync(now)

## Drops lines that have fully faded and updates the others' opacity.
func tick(now: float) -> void:
	lines = lines.filter(func(l: Dictionary) -> bool: return alpha_at(l, now) > 0.0)
	_sync(now)

## A line's opacity at `now`: 1 while held, then a linear fade to 0.
static func alpha_at(l: Dictionary, now: float) -> float:
	var t: float = now - float(l.at)
	if t <= HOLD_S: return 1.0
	return clampf(1.0 - (t - HOLD_S) / FADE_S, 0.0, 1.0)

func shown_texts() -> PackedStringArray:
	var out := PackedStringArray()
	for l in lines: out.append(String(l.text))
	return out

func _sync(now: float) -> void:
	while get_child_count() > lines.size():
		var ch := get_child(get_child_count() - 1)
		remove_child(ch)
		ch.queue_free()
	while get_child_count() < lines.size():
		var lb := Label.new()
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lb.add_theme_font_override("font", TRACE_FONT)
		lb.add_theme_font_size_override("font_size", FONT_PX)
		lb.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		lb.add_theme_constant_override("outline_size", 3)
		var back := StyleBoxTexture.new()
		back.texture = preload("res://scenes/ui/notice_card/chassis.png")
		back.texture_margin_left = 24
		back.texture_margin_right = 24
		back.texture_margin_top = 19
		back.texture_margin_bottom = 19
		back.content_margin_left = 24
		back.content_margin_right = 24
		back.content_margin_top = 3
		back.content_margin_bottom = 3
		lb.texture_filter = Control.TEXTURE_FILTER_NEAREST
		lb.add_theme_stylebox_override("normal", back)
		lb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		add_child(lb)
	for i in lines.size():
		var lb := get_child(i) as Label
		lb.text = String(lines[i].text)
		lb.add_theme_color_override("font_color", TONES[lines[i].tone])
		lb.modulate.a = alpha_at(lines[i], now)
