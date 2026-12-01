extends CanvasLayer
## The Grimoire's two dialogue styles [Sir, 2026-11-30; docs/plan-tutorial.md §1]. Our own art: parchment and
## bronze, EB Garamond.
##   talk (A): the world blurred and dimmed, the Grimoire's live 3D model floating above a parchment box along the
##     bottom ~25% with a "Grimoire" name tab, a typewriter reveal and a ▶ marker. [Space] finishes the line, then
##     asks for the next (`advance_requested`). The model and the blur run only while talking.
##   point (B): a callout bubble with an arrow beside the target (a HUD control or a world object), the target
##     outlined with a soft glow and the rest dimmed a little, no blur. Off screen, it points to the screen edge
##     toward the target. [Sir, 2026-12-01] It freezes the player until [Space] dismisses it (`dismissed`); its
##     instruction then stays up as the objective (top left) until the player does the action (the runner's `notify`).
##   show (C) [Sir, 2026-12-01]: the Grimoire talks while the player looks at what it explains (the open book, the
##     Player ID, the Breakthrough window, the HUD). A compact parchment box (~30% wide, a few lines) with the same
##     bronze edge, name tab, typewriter, voice and ▶, a small live closed Grimoire at its left edge, no blur and no
##     dim. It docks to the screen corner (or the side) farthest from its `target` and never overlaps it; bottom
##     left without one. [Space] advances as for talk; input stays frozen.
## The world supplies `resolver`: target string -> {"rect": Rect2 (screen), "on": bool}, or {} when unknown.

signal advance_requested
signal closed_tip
signal dismissed                  # [Space] on a coach mark: its instruction moves to the objective

const BOOK := preload("res://assets/held_grimoire/rose_compass_grimoire.glb")
const VoiceBlip := preload("res://scripts/ui/voice_blip.gd")
const SERIF := preload("res://assets/fonts/EBGaramond-Variable.ttf")
const PARCH := Color("#eadaaf")
const PARCH_DEEP := Color("#c9b78e")
const BRONZE := Color("#997243")
const BRONZE_DARK := Color("#5c3f26")
const INK := Color("#33291e")
const GLOW := Color("#f4bf75")
const CPS := 45.0                 # typewriter: characters a second
const POSE_FIT := 0.30            # the closed book's longest side in the portrait (metres; the camera sees ~0.38 tall)
const BOX_H := 0.25               # the talk box: this much of the screen's height
const DIM_POINT := 0.28           # how much a callout dims what isn't its target
const BLUR_SHADER := """
shader_type canvas_item;
uniform sampler2D screen: hint_screen_texture, filter_linear_mipmap;
void fragment() {
	vec3 c = textureLod(screen, SCREEN_UV, 3.2).rgb;
	COLOR = vec4(c * 0.72, 1.0);
}
"""

var resolver: Callable
var style := ""                   # "talk", "point" or "" (hidden)
var mood := "calm"
var shown := 0.0                  # characters revealed of the current line
var step := {}

var blur: ColorRect
var talk_root: Control
var portrait: SubViewportContainer
var viewport: SubViewport
var book: Node3D
var box: PanelContainer
var name_tab: PanelContainer
var text_label: Label
var marker: Label
var point_root: Control
var shade: Array[ColorRect] = []
var halo: Control
var bubble: PanelContainer
var bubble_title: Label
var bubble_text: Label
var bubble_key: Label
var bubble_close: Button
var bubble_space: Label           # "[Space] Got it" under a coach mark
var objective: PanelContainer     # the instruction kept up after [Space], until the action is done
var objective_title: Label
var objective_text: Label
var frozen := false               # a coach mark is up, waiting on [Space]
var show_rect := Rect2()          # the show box's place this frame (tests read it)
var show_target := Rect2()        # what it docked away from (tests read it; empty without a target)
var _sb_talk: StyleBoxFlat
var _sb_show: StyleBoxFlat
const SHOW_W := 0.30              # the show box: this much of the screen's width (narrower only to clear its target)
const SHOW_FONT := 24.0           # its text (px at 1080p)
const SHOW_PORTRAIT := 108.0      # its small Grimoire (px at 1080p), at its left edge
var arrow: Control
var target_rect := Rect2()
var target_on := false
var _t := 0.0
var voice: Node                   # the Grimoire's voice blips as a talk line types (voice_blip.gd)

func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	voice = VoiceBlip.new()
	voice.name = "Voice"
	add_child(voice)
	_build_talk()
	_build_point()
	hide_all()

# ---------------------------------------------------------------- build
func _build_talk() -> void:
	talk_root = Control.new()
	talk_root.name = "Talk"
	talk_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	talk_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(talk_root)
	blur = ColorRect.new()
	blur.name = "TalkBlur"
	blur.set_anchors_preset(Control.PRESET_FULL_RECT)
	blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = BLUR_SHADER
	blur.material = sm
	talk_root.add_child(blur)
	# The Grimoire's portrait: its own 3D model, rendered live in its own world.
	portrait = SubViewportContainer.new()
	portrait.name = "Portrait"
	portrait.stretch = true
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	talk_root.add_child(portrait)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	portrait.add_child(viewport)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.02, 0.62)
	cam.fov = 34.0
	viewport.add_child(cam)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 30, 0)
	key.light_energy = 1.6
	key.light_color = Color("#ffe2b0")
	viewport.add_child(key)
	var fill := OmniLight3D.new()
	fill.position = Vector3(-0.35, 0.1, 0.4)
	fill.light_color = Color("#8fa6ff")
	fill.light_energy = 0.5
	viewport.add_child(fill)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#c9b78e")
	env.environment.ambient_light_energy = 0.55
	viewport.add_child(env)
	book = BOOK.instantiate()
	book.name = "GrimoireModel"
	viewport.add_child(book)
	# Closed, cover out [Sir, 2026-12-01: the open book was cut off]: its own player seeks the "Equip" clip's start
	# (shut) and stops. The clip is the held book's too (one imported resource), so it is only seeked here, never
	# changed (a looping clip wraps the held book shut).
	for n in book.find_children("*", "AnimationPlayer", true, false):
		var ap := n as AnimationPlayer
		if ap.has_animation("Equip"):
			ap.play("Equip")
			ap.seek(0.0, true) # shut
			ap.pause()
		break
	_fit_book()
	# The box along the bottom, with its name tab.
	box = PanelContainer.new()
	box.name = "TalkBox"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = PARCH
	sb.border_color = BRONZE
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(10)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 14
	sb.content_margin_left = 40
	sb.content_margin_right = 40
	sb.content_margin_top = 30
	sb.content_margin_bottom = 22
	box.add_theme_stylebox_override("panel", sb)
	_sb_talk = sb
	_sb_show = sb.duplicate()
	_sb_show.content_margin_top = 22
	_sb_show.content_margin_bottom = 16
	_sb_show.content_margin_right = 26
	talk_root.add_child(box)
	text_label = Label.new()
	text_label.name = "TalkText"
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	text_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	text_label.add_theme_font_override("font", SERIF)
	text_label.add_theme_color_override("font_color", INK)
	box.add_child(text_label)
	name_tab = PanelContainer.new()
	name_tab.name = "NameTab"
	name_tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tb := StyleBoxFlat.new()
	tb.bg_color = BRONZE_DARK
	tb.border_color = BRONZE
	tb.set_border_width_all(3)
	tb.set_corner_radius_all(6)
	tb.content_margin_left = 18
	tb.content_margin_right = 18
	tb.content_margin_top = 4
	tb.content_margin_bottom = 4
	name_tab.add_theme_stylebox_override("panel", tb)
	var nl := Label.new()
	nl.text = "Grimoire"
	nl.add_theme_font_override("font", SERIF)
	nl.add_theme_color_override("font_color", Color("#f5e6cb"))
	name_tab.add_child(nl)
	talk_root.add_child(name_tab)
	marker = Label.new()
	marker.name = "NextMarker"
	marker.text = "▶"
	marker.add_theme_color_override("font_color", BRONZE)
	talk_root.add_child(marker)

## The model framed in the portrait: centred and scaled to a fixed size, whatever its import units.
func _fit_book() -> void:
	var aabb := AABB()
	var first := true
	for mi in book.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var bb: AABB = (book.global_transform.affine_inverse() * m.global_transform) * m.get_aabb() if m.is_inside_tree() else m.transform * m.get_aabb()
		aabb = bb if first else aabb.merge(bb)
		first = false
	var big := maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
	if big <= 0.0: return
	var k := POSE_FIT / big
	book.scale = Vector3.ONE * k
	book.set_meta("centre", aabb.get_center())
	book.set_meta("fit_scale", k)

func _build_point() -> void:
	point_root = Control.new()
	point_root.name = "Point"
	point_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	point_root.mouse_filter = Control.MOUSE_FILTER_IGNORE # the target stays clickable
	add_child(point_root)
	for i in 4:
		var r := ColorRect.new()
		r.name = "Shade%d" % i
		r.color = Color(0.02, 0.015, 0.01, DIM_POINT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		point_root.add_child(r)
		shade.append(r)
	halo = _Halo.new()
	halo.name = "TargetGlow"
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	point_root.add_child(halo)
	arrow = _Arrow.new()
	arrow.name = "CalloutArrow"
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.set_anchors_preset(Control.PRESET_FULL_RECT)
	point_root.add_child(arrow)
	bubble = PanelContainer.new()
	bubble.name = "Callout"
	bubble.mouse_filter = Control.MOUSE_FILTER_PASS
	var sb := StyleBoxFlat.new()
	sb.bg_color = PARCH
	sb.border_color = BRONZE
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 10
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	bubble.add_theme_stylebox_override("panel", sb)
	point_root.add_child(bubble)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	bubble.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	bubble_title = _label(head, 26, BRONZE_DARK)
	bubble_title.name = "CalloutTitle"
	bubble_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bubble_close = Button.new()
	bubble_close.name = "CalloutClose"
	bubble_close.text = "×"
	bubble_close.flat = true
	bubble_close.focus_mode = Control.FOCUS_NONE
	bubble_close.add_theme_color_override("font_color", BRONZE_DARK)
	bubble_close.pressed.connect(func() -> void: closed_tip.emit())
	head.add_child(bubble_close)
	bubble_text = _label(col, 21, INK)
	bubble_text.name = "CalloutText"
	bubble_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble_key = _label(col, 21, BRONZE)
	bubble_key.name = "CalloutKey"
	bubble_space = _label(col, 18, BRONZE_DARK)
	bubble_space.name = "CalloutSpace"
	bubble_space.text = "[Space]  Got it"
	bubble_space.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# The objective: the coach mark's instruction, small, top left, while the step waits on the player.
	objective = PanelContainer.new()
	objective.name = "Objective"
	objective.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ob := StyleBoxFlat.new()
	ob.bg_color = Color(PARCH, 0.92)
	ob.border_color = BRONZE
	ob.set_border_width_all(2)
	ob.border_width_left = 6
	ob.set_corner_radius_all(8)
	ob.content_margin_left = 16
	ob.content_margin_right = 16
	ob.content_margin_top = 8
	ob.content_margin_bottom = 10
	objective.add_theme_stylebox_override("panel", ob)
	add_child(objective)
	var oc := VBoxContainer.new()
	oc.add_theme_constant_override("separation", 2)
	objective.add_child(oc)
	var head2 := _label(oc, 16, BRONZE)
	head2.name = "ObjectiveHead"
	head2.text = "OBJECTIVE"
	objective_title = _label(oc, 24, BRONZE_DARK)
	objective_title.name = "ObjectiveTitle"
	objective_text = _label(oc, 19, INK)
	objective_text.name = "ObjectiveText"
	objective_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _label(parent: Control, size: int, ink: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", SERIF)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", ink)
	parent.add_child(l)
	return l

# ---------------------------------------------------------------- show
## Show a runner step: a talk step with its current `line`, or a point step (its coach mark, or once `acked` its
## objective). {} hides everything.
func show_step(s: Dictionary, line := {}, acked := false) -> void:
	step = s
	frozen = false
	objective.visible = false
	match String(s.get("style", "")):
		"talk", "show":
			var st := String(s.get("style", ""))
			var new_line := style != st or text_label.text != String(line.get("text", ""))
			style = st
			talk_root.visible = true
			blur.visible = st == "talk" # show: what it explains stays sharp and undimmed
			box.add_theme_stylebox_override("panel", _sb_talk if st == "talk" else _sb_show)
			point_root.visible = false
			viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			mood = String(line.get("mood", "calm"))
			if new_line:
				text_label.text = String(line.get("text", ""))
				shown = 0.0
				text_label.visible_characters = 0
				voice.begin(String(line.get("speaker", "grimoire")))
		"point":
			style = "point"
			voice.stop() # callouts are silent
			talk_root.visible = false
			viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
			frozen = not acked
			point_root.visible = frozen
			objective.visible = not frozen
			objective_title.text = String(s.get("title", ""))
			objective_text.text = String(s.get("text", ""))
			bubble_title.text = String(s.get("title", ""))
			bubble_text.text = String(s.get("text", ""))
			bubble_key.text = ("Press [%s]" % s.key) if s.has("key") else ""
			bubble_key.visible = s.has("key")
			bubble_close.visible = bool(s.get("optional", false)) # a close × only on optional tips
			_place()
		_:
			hide_all()
	_layout()

func hide_all() -> void:
	style = ""
	step = {}
	if voice: voice.stop()
	frozen = false
	if talk_root: talk_root.visible = false
	if point_root: point_root.visible = false
	if objective: objective.visible = false
	if viewport: viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

func talking() -> bool:
	return style == "talk" or style == "show"

## The talk line is still typing out.
func typing() -> bool:
	return talking() and shown < float(text_label.text.length())

## [Space]: mid-line it finishes the line; on a finished line it asks for the next; on a coach mark it dismisses
## it. Returns what it did.
func space() -> String:
	if frozen:
		dismissed.emit()
		return "dismissed"
	if not talking(): return ""
	if typing():
		voice.stop() # the rest of the line shows at once, silently
		shown = float(text_label.text.length())
		text_label.visible_characters = -1
		return "finished"
	advance_requested.emit()
	return "next"

func _input(event: InputEvent) -> void:
	if not visible or (not talking() and not frozen): return # hidden under the pause menu: Space is the menu's
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_SPACE or event.is_action_pressed("jump")):
		get_viewport().set_input_as_handled() # Space speaks to the Grimoire only: no jump, nothing else
		space()

func _process(delta: float) -> void:
	_t += delta
	if style != "": _layout() # follows a window resize
	if talking():
		if typing():
			var was := int(shown)
			shown = minf(shown + CPS * delta, float(text_label.text.length()))
			voice.reveal(text_label.text, was, int(shown))
			text_label.visible_characters = int(shown) if typing() else -1
		marker.visible = not typing()
		marker.modulate.a = 0.55 + 0.45 * sin(_t * 5.0)
		_animate_book()
	elif style == "point" and frozen:
		_place()
		(halo as _Halo).t = _t
		halo.queue_redraw()

## Idle float with a per-mood bob and tilt: calm drifts, excited bounces, warning leans back.
func _animate_book() -> void:
	if book == null: return
	var amp := {"calm": 0.008, "excited": 0.02, "warning": 0.005}.get(mood, 0.008) as float
	var speed := {"calm": 1.6, "excited": 4.2, "warning": 1.0}.get(mood, 1.6) as float
	var tilt := {"calm": 0.0, "excited": 6.0, "warning": -9.0}.get(mood, 0.0) as float
	# Standing closed, cover to the reader (the model's cover faces +z; a quarter turn about the view stands it
	# upright, spine left), floating, swaying and tipping a little per mood.
	var sway := deg_to_rad(sin(_t * 0.6) * 10.0)
	var roll := deg_to_rad(sin(_t * speed * 0.5) * (4.0 if mood == "excited" else 1.5))
	var k: float = book.get_meta("fit_scale", 1.0)
	book.basis = (Basis(Vector3.UP, sway) * Basis(Vector3.RIGHT, deg_to_rad(tilt + sin(_t * 0.9) * 2.0)) * Basis(Vector3.FORWARD, roll + PI * 0.5)).scaled(Vector3.ONE * k)
	book.position = -(book.basis * (book.get_meta("centre", Vector3.ZERO) as Vector3)) + Vector3(0, sin(_t * speed) * amp, 0) # turned about its own middle

func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1920, 1080)
	var k := vs.y / 1080.0
	var bh := vs.y * BOX_H
	var margin := 48.0 * k
	box.position = Vector2(margin, vs.y - bh - 24.0 * k)
	box.size = Vector2(vs.x - margin * 2.0, bh)
	text_label.add_theme_font_size_override("font_size", int(round(34 * k)))
	name_tab.position = box.position + Vector2(28 * k, -22 * k)
	(name_tab.get_child(0) as Label).add_theme_font_size_override("font_size", int(round(26 * k)))
	marker.add_theme_font_size_override("font_size", int(round(28 * k)))
	marker.position = box.position + box.size - Vector2(56, 52) * k
	var side := minf(vs.y * 0.42, vs.x * 0.4)
	portrait.size = Vector2(side, side)
	portrait.position = Vector2((vs.x - side) * 0.5, box.position.y - side + 18.0 * k)
	bubble_title.add_theme_font_size_override("font_size", int(round(28 * k)))
	bubble_text.add_theme_font_size_override("font_size", int(round(22 * k)))
	bubble_key.add_theme_font_size_override("font_size", int(round(22 * k)))
	bubble.custom_minimum_size.x = 420.0 * k
	bubble_space.add_theme_font_size_override("font_size", int(round(19 * k)))
	objective.position = Vector2(32, 32) * k
	objective.custom_minimum_size.x = 380.0 * k
	objective.size = objective.get_combined_minimum_size()
	objective_title.add_theme_font_size_override("font_size", int(round(24 * k)))
	objective_text.add_theme_font_size_override("font_size", int(round(19 * k)))
	if style == "show": _layout_show(vs, k)

## The show box [Sir, 2026-12-01]: sized to its line, docked where it clears its target, the small Grimoire at its left.
func _layout_show(vs: Vector2, k: float) -> void:
	var fs := int(round(SHOW_FONT * k))
	text_label.add_theme_font_size_override("font_size", fs)
	var ps := SHOW_PORTRAIT * k
	_sb_show.content_margin_left = ps * 0.72 + 14.0 * k
	var m := 24.0 * k
	var r: Dictionary = resolver.call(String(step.get("target", ""))) if resolver.is_valid() and step.has("target") else {}
	var tr: Rect2 = (r.get("rect", Rect2()) as Rect2).grow(8.0 * k) if bool(r.get("on", false)) else Rect2()
	show_target = tr
	var cands := []
	var w := maxf(vs.x * SHOW_W, 360.0 * k)
	var h := _show_h(w, fs, k)
	var top := m + 26.0 * k # room for the name tab
	cands.append(Rect2(Vector2(m, vs.y - h - m), Vector2(w, h)))            # bottom left (the default)
	cands.append(Rect2(Vector2(vs.x - w - m, vs.y - h - m), Vector2(w, h)))  # bottom right
	cands.append(Rect2(Vector2(m, top), Vector2(w, h)))                      # top left
	cands.append(Rect2(Vector2(vs.x - w - m, top), Vector2(w, h)))           # top right
	if tr.has_area(): # the side columns beside the target, as wide as the gap allows
		for gap in [[m, tr.position.x - m], [tr.end.x + m * 0.5, vs.x - m]]:
			var gw: float = float(gap[1]) - float(gap[0])
			if gw >= 380.0 * k: # room for a few words a line beside its small Grimoire
				var gh := _show_h(gw, fs, k)
				cands.append(Rect2(Vector2(float(gap[0]), vs.y - gh - m), Vector2(gw, gh)))
				cands.append(Rect2(Vector2(float(gap[0]), top), Vector2(gw, gh)))
		# below or above it, across the screen's middle
		if vs.y - tr.end.y - m >= h + m: cands.append(Rect2(Vector2((vs.x - w) * 0.5, vs.y - h - m), Vector2(w, h)))
		if tr.position.y - top >= h + m * 0.5: cands.append(Rect2(Vector2((vs.x - w) * 0.5, top), Vector2(w, h)))
		# a wide strip under (or over) a target that fills the screen's middle (the open book): one or two lines
		var sw := vs.x * 0.62
		var sh := _show_h(sw, fs, k, 1.3)
		var sm := 4.0 * k
		cands.append(Rect2(Vector2((vs.x - sw) * 0.5 + ps * 0.28, vs.y - sh - sm), Vector2(sw, sh)))
		cands.append(Rect2(Vector2((vs.x - sw) * 0.5 + ps * 0.28, sm + 26.0 * k), Vector2(sw, sh)))
	var pick: Rect2 = cands[0]
	if tr.has_area():
		var best := -1.0
		for c in cands:
			var cr: Rect2 = c
			var whole := Rect2(cr.position - Vector2(ps * 0.28, 20.0 * k), cr.size + Vector2(ps * 0.28, 20.0 * k)) # with its portrait and tab
			if whole.intersects(tr) or not Rect2(Vector2.ZERO, vs).encloses(cr): continue
			var d := cr.get_center().distance_to(tr.get_center())
			if d > best:
				best = d
				pick = cr
	show_rect = pick
	box.position = pick.position
	box.size = pick.size
	name_tab.position = box.position + Vector2(ps * 0.72 + 8.0 * k, -18.0 * k)
	(name_tab.get_child(0) as Label).add_theme_font_size_override("font_size", int(round(22 * k)))
	marker.add_theme_font_size_override("font_size", int(round(22 * k)))
	marker.position = box.position + box.size - Vector2(34, 34) * k
	portrait.size = Vector2(ps, ps)
	portrait.position = Vector2(box.position.x - ps * 0.28, box.position.y + (box.size.y - ps) * 0.5)
	if portrait.get_index() < box.get_index(): talk_root.move_child(portrait, box.get_index()) # drawn over the box's edge

## The show box's height for width `w`: the whole line wrapped, plus its margins.
func _show_h(w: float, fs: int, k: float, min_lines := 2.6) -> float:
	var inner := w - _sb_show.content_margin_left - _sb_show.content_margin_right
	var th: float = SERIF.get_multiline_string_size(text_label.text, HORIZONTAL_ALIGNMENT_LEFT, maxf(inner, 40.0), fs).y
	return maxf(th, float(fs) * min_lines) + _sb_show.content_margin_top + _sb_show.content_margin_bottom + 4.0 * k

## The callout beside its target (above if there's room, else below), the dim around it, the arrow to it.
func _place() -> void:
	var vs := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1920, 1080)
	var r: Dictionary = resolver.call(String(step.get("target", ""))) if resolver.is_valid() else {}
	target_on = bool(r.get("on", false))
	arrow.visible = not r.is_empty() # an unknown target: the callout alone, centred
	var want: Rect2 = r.get("rect", Rect2(vs * 0.5, Vector2.ZERO))
	target_rect = want.grow(8.0) if target_on else Rect2(want.position.clamp(Vector2(24, 24), vs - Vector2(24, 24)), Vector2.ZERO)
	var tr := target_rect
	# The dim: four panels around the target (none off screen: nothing to keep lit).
	var parts := [Rect2(0, 0, vs.x, tr.position.y), Rect2(0, tr.end.y, vs.x, vs.y - tr.end.y),
		Rect2(0, tr.position.y, tr.position.x, tr.size.y), Rect2(tr.end.x, tr.position.y, vs.x - tr.end.x, tr.size.y)]
	for i in 4:
		shade[i].visible = target_on
		shade[i].position = parts[i].position
		shade[i].size = parts[i].size.max(Vector2.ZERO)
	halo.visible = target_on
	halo.position = tr.position
	halo.size = tr.size
	var bs := bubble.get_combined_minimum_size()
	bubble.size = bs
	var gap := 46.0
	var c := tr.get_center()
	var pos := Vector2(c.x - bs.x * 0.5, tr.position.y - gap - bs.y)
	if pos.y < 16.0: pos.y = tr.end.y + gap
	if not target_on: pos = c - bs * 0.5 + (vs * 0.5 - c).normalized() * (bs.length() * 0.5 + gap) # in from the edge
	pos = pos.clamp(Vector2(16, 16), (vs - bs - Vector2(16, 16)).max(Vector2(16, 16)))
	bubble.position = pos
	var a := arrow as _Arrow
	var bc := Rect2(pos, bs).get_center()
	a.from = _edge_point(Rect2(pos, bs), c)
	a.to = tr.get_center() if not target_on else _edge_point(tr, bc)
	a.queue_redraw()

## Where the segment from a rect's centre toward `toward` leaves the rect.
static func _edge_point(r: Rect2, toward: Vector2) -> Vector2:
	var c := r.get_center()
	var d := toward - c
	if d.length() < 0.001: return c
	var sx := (r.size.x * 0.5) / absf(d.x) if absf(d.x) > 0.001 else INF
	var sy := (r.size.y * 0.5) / absf(d.y) if absf(d.y) > 0.001 else INF
	return c + d * minf(minf(sx, sy), 1.0)

## The soft glowing outline around a target, gently pulsing.
class _Halo extends Control:
	var t := 0.0
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var pulse := 0.6 + 0.4 * sin(t * 4.0)
		for i in 4:
			draw_rect(r.grow(2.0 + i * 3.0), Color(GLOW, (0.5 - i * 0.11) * pulse), false, 3.0)
		draw_rect(r, Color(GLOW, 0.9), false, 2.0)

## The callout's arrow: a bronze line with a head at the target.
class _Arrow extends Control:
	var from := Vector2.ZERO
	var to := Vector2.ZERO
	func _draw() -> void:
		if from.distance_to(to) < 4.0: return
		var d := (to - from).normalized()
		draw_line(from, to - d * 10.0, BRONZE_DARK, 7.0, true)
		draw_line(from, to - d * 10.0, GLOW, 3.0, true)
		var n := Vector2(-d.y, d.x)
		draw_colored_polygon(PackedVector2Array([to, to - d * 22.0 + n * 12.0, to - d * 22.0 - n * 12.0]), GLOW)
