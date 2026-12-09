class_name StillmoonRunePole
extends Node3D
## Tall wooden rune pole with a gently swinging sign for Stillmoon Heights.

const WOOD_COLOR := Color("#3a281a")
const TRIM_COLOR := Color("#5a4028")
const RUNE_ALBEDO := Color("#7ad4ff")
const RUNE_EMISSION := Color("#4bb8ff")

var _pivot: Node3D
var _rune_mat: StandardMaterial3D
var _t := 0.0
var _swing_phase := 0.0


static func spawn(
	parent: Node3D,
	at: Vector3,
	yaw_deg := 12.0,
	title_text := "STILLMOON HEIGHTS",
	body_text := "Beyond these steps the hills turn on themselves.\nMany climb; few find the way back.",
	seed_val := 808
) -> Node3D:
	var root := StillmoonRunePole.new()
	root.name = "StillmoonRunePole"
	root.position = at
	root.rotation.y = deg_to_rad(yaw_deg)
	parent.add_child(root)
	root._build(title_text, body_text, seed_val)
	return root


func _build(title_text: String, body_text: String, seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	_swing_phase = rng.randf() * TAU

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = WOOD_COLOR
	wood_mat.roughness = 0.85

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = TRIM_COLOR
	trim_mat.roughness = 0.75

	_rune_mat = StandardMaterial3D.new()
	_rune_mat.albedo_color = RUNE_ALBEDO
	_rune_mat.emission_enabled = true
	_rune_mat.emission = RUNE_EMISSION
	_rune_mat.emission_energy_multiplier = 2.2

	# Tall, slim main post: full height, slightly wider at the base
	var pole_h := 3.6
	var pole_r_top := 0.15
	var pole_r_bot := 0.19
	var pole := MeshInstance3D.new()
	pole.name = "Pole"
	var cm := CylinderMesh.new()
	cm.top_radius = pole_r_top
	cm.bottom_radius = pole_r_bot
	cm.height = pole_h
	cm.radial_segments = 8
	cm.material = wood_mat
	pole.mesh = cm
	pole.position = Vector3(0.0, pole_h * 0.5, 0.0)
	add_child(pole)

	# Small cap on top of the pole
	var cap := MeshInstance3D.new()
	cap.name = "PoleCap"
	var cap_m := CylinderMesh.new()
	cap_m.top_radius = 0.02
	cap_m.bottom_radius = 0.17
	cap_m.height = 0.3
	cap_m.radial_segments = 8
	cap_m.material = trim_mat
	cap.mesh = cap_m
	cap.position = Vector3(0.0, pole_h + 0.12, 0.0)
	add_child(cap)

	# Cross-arm right at the top of the pole: pokes a little past the pole on
	# the left and runs far out to the right to carry the sign
	var arm_y := pole_h - 0.22
	var arm_left := -0.28
	var arm_right := 1.9
	var arm_len := arm_right - arm_left
	var arm := MeshInstance3D.new()
	arm.name = "CrossArm"
	var am := BoxMesh.new()
	am.size = Vector3(arm_len, 0.16, 0.14)
	am.material = wood_mat
	arm.mesh = am
	arm.position = Vector3((arm_left + arm_right) * 0.5, arm_y, 0.0)
	add_child(arm)

	# Diagonal brace between the pole and the underside of the arm
	var brace := MeshInstance3D.new()
	brace.name = "ArmBrace"
	var brm := BoxMesh.new()
	brm.size = Vector3(0.76, 0.09, 0.09)
	brm.material = trim_mat
	brace.mesh = brm
	brace.position = Vector3(0.4, arm_y - 0.31, 0.0)
	brace.rotation.z = deg_to_rad(38.0)
	add_child(brace)

	# Glowing runes in three vertical columns down the front of the pole
	var rune_groups := [[3.18, 2.74], [2.45, 1.85], [1.6, 1.0]]
	for g in rune_groups.size():
		var col := Node3D.new()
		col.name = "RuneColumn_%d" % g
		add_child(col)
		var h: float = rune_groups[g][0]
		var h_end: float = rune_groups[g][1]
		while h >= h_end:
			var pr := lerpf(pole_r_bot, pole_r_top, h / pole_h)
			_add_rune_mark(col, Vector3(0.0, h, pr + 0.004), rng)
			h -= 0.09

	# A short row of runes on the front of the arm
	var arm_runes := Node3D.new()
	arm_runes.name = "ArmRunes"
	add_child(arm_runes)
	for i in 3:
		_add_rune_mark(arm_runes, Vector3(1.05 + i * 0.1, arm_y, 0.074), rng)

	# Swinging pivot hanging from the arm, near its right end
	var hang_x := 1.2
	_pivot = Node3D.new()
	_pivot.name = "SwingPivot"
	_pivot.position = Vector3(hang_x, arm_y - 0.08, 0.0)
	add_child(_pivot)

	# Two chains / straps from the arm down to the top of the sign board
	for side in [-0.445, 0.445]:
		var hanger := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(0.03, 0.5, 0.03)
		hm.material = trim_mat
		hanger.mesh = hm
		hanger.position = Vector3(side, -0.25, 0.0)
		_pivot.add_child(hanger)

	# Wide sign board hanging below the chains
	var board_w := 1.4
	var board_h := 0.72
	var board_y := -0.5 - board_h * 0.5
	var board := MeshInstance3D.new()
	board.name = "SignBoard"
	var bbm := BoxMesh.new()
	bbm.size = Vector3(board_w, board_h, 0.07)
	bbm.material = wood_mat
	board.mesh = bbm
	board.position = Vector3(0.0, board_y, 0.0)
	_pivot.add_child(board)

	var border := MeshInstance3D.new()
	border.name = "SignTrim"
	var trm := BoxMesh.new()
	trm.size = Vector3(board_w + 0.06, board_h + 0.06, 0.05)
	trm.material = trim_mat
	border.mesh = trm
	border.position = Vector3(0.0, board_y, 0.0)
	_pivot.add_child(border)

	# Sign text on the front face (+Z)
	var title := Label3D.new()
	title.name = "Title"
	title.text = title_text
	title.font_size = 56
	title.pixel_size = 0.0024
	title.modulate = Color(0.95, 0.88, 0.72)
	title.outline_size = 0
	title.position = Vector3(0.0, board_y + 0.14, 0.045)
	_pivot.add_child(title)

	var warn := Label3D.new()
	warn.name = "Warning"
	warn.text = body_text
	warn.font_size = 28
	warn.pixel_size = 0.0026
	warn.modulate = Color(0.86, 0.79, 0.65)
	warn.outline_size = 0
	warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warn.position = Vector3(0.0, board_y - 0.11, 0.045)
	_pivot.add_child(warn)



func _add_rune_mark(parent: Node3D, pos: Vector3, rng: RandomNumberGenerator) -> void:
	# One tiny glowing glyph: a short stem plus one or two random strokes.
	var stem := _glow_box(Vector3(0.016, 0.06, 0.02))
	stem.position = pos
	parent.add_child(stem)
	for i in rng.randi_range(1, 2):
		var stroke := _glow_box(Vector3(rng.randf_range(0.035, 0.06), 0.014, 0.02))
		stroke.position = pos + Vector3(rng.randf_range(-0.01, 0.01), rng.randf_range(-0.02, 0.02), 0.0)
		stroke.rotation.z = rng.randf_range(-0.7, 0.7)
		parent.add_child(stroke)


func _glow_box(size: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = _rune_mat
	mi.mesh = bm
	return mi

func _process(delta: float) -> void:
	_t += delta
	if _pivot != null and is_instance_valid(_pivot):
		# Gentle pendulum sway along Z + subtle twist
		_pivot.rotation.z = sin(_t * 1.45 + _swing_phase) * 0.065
		_pivot.rotation.y = cos(_t * 0.9 + _swing_phase) * 0.03
	if _rune_mat != null:
		_rune_mat.emission_energy_multiplier = lerpf(1.8, 2.8, 0.5 + 0.5 * sin(_t * 2.0 + _swing_phase))
