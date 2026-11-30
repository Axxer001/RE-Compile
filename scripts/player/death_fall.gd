extends Node
## The player's death [Sir, 2026-11-29; docs/plan-death-animations.md §2], 6.4 s: the view falls and
## lies on the ground; the wand and grimoire drop beside it; the grimoire opens, a beam of light
## erupts from its pages and whites out the screen; under the white the run returns to the camp
## (restart_fn), then the white fades. Presentation only: no panel, no input.

signal returned

const FALL_S := 0.8
const DROP_FROM := 0.4
const DROP_S := 0.8          # 0.4 .. 1.2 s
const FADE_S := 3.2
const RISE_AT := FADE_S * 0.5
const OPEN_AT := 3.35
const FLOAT_H := 0.18
const BEAM_AT := 4.15
const WHITE_AT := 5.45
const END_S := 6.4
const LIE_EYE := 0.22        # the eye's height above the ground, lying
const ROLL := 1.45           # the lying view's roll (rad)
const ITEMS_AHEAD := 0.9     # the book and wand land this far in front of the face

var player: Node3D
var rig: Node3D              # the HeldRig (book + wand), a child of the camera
var pc: Node3D               # player_combat: its book_closed drives the book's opening
var restart_fn: Callable
var manual := false          # an external driver (tests) steps it; real time does not

var t := -1.0
var _returned := false
var _cam_pos0: Vector3
var _cam_rot0: Vector3
var _rig_parent: Node
var _rig_xf0: Transform3D
var _wand_rest: Transform3D
var _rig_from: Transform3D
var _rig_to: Transform3D
var _vision := ShaderMaterial.new()
var _dark: ColorRect
var _white: ColorRect
var _layer: CanvasLayer
var _beam: MeshInstance3D
var _beam_light: OmniLight3D

func active() -> bool:
	return t >= 0.0

func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 90
	add_child(_layer)
	_dark = ColorRect.new()
	_vision.shader = preload("res://assets/shaders/map1/death_vision.gdshader")
	_dark.material = _vision
	_dark.color = Color(0.008, 0.012, 0.025, 0.0)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_dark)
	_white = ColorRect.new()
	_white.color = Color(1.0, 0.98, 0.9, 0.0)
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_white)
	_layer.visible = false

func start() -> void:
	if active(): return
	t = 0.0
	_returned = false
	var cam: Camera3D = player.camera
	_cam_pos0 = cam.position
	_cam_rot0 = cam.rotation
	# The book and wand leave the hands: the rig goes to the world, kept where it is.
	_rig_parent = rig.get_parent()
	_rig_xf0 = rig.transform
	var g := rig.global_transform
	_rig_parent.remove_child(rig)
	player.get_parent().add_child(rig)
	rig.global_transform = g
	_wand_rest = rig.wand.transform
	_rig_from = g
	_rig_to = _items_on_ground()
	if pc: pc.book_closed = true # shut while it falls; it opens on the ground
	rig.set("on_ground", true)
	_layer.visible = true
	_white.color.a = 0.0
	step(0.0)

## Where the rig lies: a virtual camera looking straight down from just above the ground, in front of
## the fallen face, so the book and wand lie flat side by side as they were held.
func _items_on_ground() -> Transform3D:
	var fwd: Vector3 = -player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var feet: Vector3 = player.global_position
	var right := fwd.cross(Vector3.UP)
	# centred on the face: the held book sits 0.31 m left and the wand 0.17 m right of the rig
	var at := feet + fwd * ITEMS_AHEAD + right * 0.07 + Vector3(0, 0.6, 0) # the book rests on the ground, not in it
	var down := Vector3.DOWN
	var b := Basis.looking_at(down, fwd) # -z looks down; up (+y) points away from the face
	return Transform3D(b, at)

## The beat at time s: {fall, drop, open, beam, white} 0..1, pure for tests.
static func at(s: float) -> Dictionary:
	var fall := smoothstep(0.0, FALL_S, s)
	var drop := clampf((s - DROP_FROM) / DROP_S, 0.0, 1.0)
	var open := s >= OPEN_AT
	var beam := smoothstep(BEAM_AT, WHITE_AT, s)
	var white := 0.0
	if s < WHITE_AT: white = smoothstep(BEAM_AT + 0.4, WHITE_AT, s)
	else: white = 1.0 - smoothstep(WHITE_AT + 0.1, END_S, s)
	return {"fall": fall, "drop": drop, "open": open, "beam": beam, "white": white, "returned": s >= WHITE_AT, "done": s >= END_S}

func _process(delta: float) -> void:
	if not active() or manual: return
	step(delta)

## Tests: play the rest of the sequence now (the return to the camp included).
func finish() -> void:
	while active(): step(0.05)

func step(delta: float) -> void:
	t += delta
	var b := at(t)
	_dark.color.a = minf(0.78, smoothstep(0.0, FADE_S, t)) * (1.0 - smoothstep(BEAM_AT, BEAM_AT + 0.65, t))
	_white.color.a = b.white
	if not _returned:
		var cam: Camera3D = player.camera
		var head_y: float = cam.get_parent().position.y if cam.get_parent() else 1.6
		var impact := sin(PI * clampf((t - 0.58) / 0.23, 0, 1))
		cam.position = _cam_pos0 + Vector3(0, -(head_y - LIE_EYE) * b.fall + 0.065 * impact, 0)
		cam.rotation = _cam_rot0 + Vector3(-0.12 * b.fall - 0.16 * sin(PI * b.fall), 0, ROLL * b.fall + 0.075 * impact)
		# The cover hits first, followed by the lighter wand with a short lateral roll.
		var book_drop := clampf((t - 0.24) / 0.72, 0, 1)
		var wand_drop := clampf((t - 0.35) / 0.82, 0, 1)
		rig.global_transform = _fall_pose(book_drop)
		rig.death_time = t
		rig.death_tremor = smoothstep(RISE_AT, OPEN_AT, t) * (1.0 - smoothstep(OPEN_AT, OPEN_AT + 0.32, t))
		rig.death_lift = sin(PI * smoothstep(RISE_AT, OPEN_AT, t))
		rig.death_leaf = (t - OPEN_AT - 0.24) / 0.55
		var wand_pose := _fall_pose(wand_drop) * _wand_rest
		var side := -1.0 if rig.book_right else 1.0
		var settle := smoothstep(1.17, 1.44, t)
		wand_pose.origin += _rig_to.basis.x * side * (0.085 * settle + 0.04 * sin(PI * wand_drop))
		wand_pose.origin.y += 0.045 * sin(PI * clampf((t - 1.17) / 0.22, 0, 1))
		wand_pose.basis = wand_pose.basis * Basis(Vector3.RIGHT, -0.44 * sin(PI * clampf(t / 0.73, 0, 1))) * Basis(Vector3.BACK, side * 1.4 * settle)
		rig.wand.global_transform = wand_pose
		var up := FLOAT_H * smoothstep(RISE_AT, OPEN_AT, t)
		if t > OPEN_AT: up += 0.025 * sin((t - OPEN_AT) * 5.0) # hovering
		rig.set("float_up", up)
		if not cam.is_position_behind(rig.book.global_position):
			var uv := cam.unproject_position(rig.book.global_position) / cam.get_viewport().get_visible_rect().size
			_vision.set_shader_parameter("book_uv", uv)
		_vision.set_shader_parameter("lift_light", smoothstep(RISE_AT, OPEN_AT, t))
		if pc and b.open: pc.book_closed = false
		_beam_step(b.beam)
	if b.returned and not _returned:
		_returned = true
		_restore()
		if restart_fn.is_valid(): restart_fn.call()
		returned.emit()
	if b.done:
		t = -1.0
		_layer.visible = false

func _fall_pose(progress: float) -> Transform3D:
	var pose := _rig_from.interpolate_with(_rig_to, smoothstep(0, 1, progress))
	pose.origin.y = lerpf(_rig_from.origin.y, _rig_to.origin.y, progress * progress)
	return pose

func _beam_step(k: float) -> void:
	if k <= 0.0:
		if _beam: _beam.visible = false
		if _beam_light: _beam_light.visible = false
		return
	if _beam == null:
		_beam = MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 1.0
		cyl.bottom_radius = 0.6
		cyl.height = 1.0
		cyl.radial_segments = 12
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(1.0, 0.95, 0.75, 0.8)
		cyl.material = m
		_beam.mesh = cyl
		_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		player.get_parent().add_child(_beam)
		_beam_light = OmniLight3D.new()
		_beam_light.light_color = Color(1.0, 0.95, 0.8)
		_beam_light.omni_range = 8.0
		player.get_parent().add_child(_beam_light)
	var book: Node3D = rig.get("book") if rig else null
	var base: Vector3 = book.global_position if book else _rig_to.origin
	var h := lerpf(0.2, 12.0, k)
	var r := lerpf(0.05, 1.6, k * k)
	_beam.visible = true
	_beam.global_transform = Transform3D(Basis.from_scale(Vector3(r * lerpf(0.16, 1.0, k), h, r)), base + Vector3(0, h * 0.5, 0))
	_beam_light.visible = true
	_beam_light.global_position = base + Vector3(0, 0.6, 0)
	_beam_light.light_energy = 6.0 * k

## Back in the hands and on the feet, under the white, before the camp loads.
func _restore() -> void:
	var cam: Camera3D = player.camera
	cam.position = _cam_pos0
	cam.rotation = _cam_rot0
	if rig.get_parent() != _rig_parent:
		rig.get_parent().remove_child(rig)
		_rig_parent.add_child(rig)
	rig.transform = _rig_xf0
	rig.wand.transform = _wand_rest
	rig.death_time = -1.0
	rig.death_tremor = 0.0
	rig.death_lift = 0.0
	rig.death_leaf = -1.0
	rig.set("float_up", 0.0)
	rig.set("on_ground", false)
	if _beam: _beam.visible = false
	if _beam_light: _beam_light.visible = false
