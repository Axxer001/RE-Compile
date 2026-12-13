@tool
class_name DarkForestFallenLog
extends StaticBody3D

## ENV_LOG_01 - Dark Forest Fallen Log (Arcadea: The Lost Grimoire, Godot 4)
## Standalone 360° 3D figurine (no base island):
## - Supports single-log placement OR randomized multi-log scatter across an area.
## - Randomly mixes NORMAL_LOG, MOSSY_LOG, and MOSS_AND_MUSHROOMS variants.

enum LogVariant {
	NORMAL_LOG,
	MOSSY_LOG,
	MOSS_AND_MUSHROOMS,
}

enum PlacementMode {
	SINGLE_LOG,
	RANDOM_SCATTER,
}

const DARK_BARK := Color("#3e291f")
const TREE_RINGS := Color("#a3805b")
const MOSS_GREEN := Color("#4b6e2e")
const FUNGAL_OCHRE := Color("#c28e35")

const BARK_RAMP: Array[Color] = [
	Color("#241711"),
	Color("#36231a"),
	Color("#3e291f"),
	Color("#573b2d"),
	Color("#704e3c"),
]
const RING_RAMP: Array[Color] = [
	Color("#6e5238"),
	Color("#8a6a4b"),
	Color("#a3805b"),
	Color("#bd9971"),
]
const MOSS_RAMP: Array[Color] = [
	Color("#2c421d"),
	Color("#3b5726"),
	Color("#4b6e2e"),
	Color("#628c3e"),
]
const FUNGI_RAMP: Array[Color] = [
	Color("#94671e"),
	Color("#c28e35"),
	Color("#e0ab4b"),
	Color("#f7c86d"),
]
const STEM_RAMP: Array[Color] = [
	Color("#b39562"),
	Color("#ebd6ab"),
]

const LOG_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;

uniform float pixel_density = 20.0;
uniform float brightness = 1.20;
uniform float texture_contrast = 0.34;
uniform vec3 fungi_glow : source_color = vec3(0.88, 0.62, 0.20);
uniform float fungi_glow_strength = 0.65;

varying vec3 v_pos;
varying vec2 v_uv;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.13, 0.27, 0.41));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float smooth_noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash3(i + vec3(0,0,0)), hash3(i + vec3(1,0,0)), f.x),
			mix(hash3(i + vec3(0,1,0)), hash3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0,0,1)), hash3(i + vec3(1,0,1)), f.x),
			mix(hash3(i + vec3(0,1,1)), hash3(i + vec3(1,1,1)), f.x), f.y),
		f.z
	);
}

void vertex() {
	v_pos = VERTEX;
	v_uv = UV;
}

void fragment() {
	vec3 q_pos = floor(v_pos * pixel_density) / pixel_density;
	float coarse = smooth_noise(q_pos * 2.8);
	float fine = smooth_noise(q_pos * 6.2);
	float tex = coarse * 0.60 + fine * 0.40;
	float q_tex = mix(tex, floor(tex * 5.0) / 5.0, 0.50);
	float tex_shade = mix(1.0 - texture_contrast, 1.0 + texture_contrast * 0.85, q_tex);

	vec3 base = clamp(COLOR.rgb * tex_shade * brightness, 0.0, 1.0);

	// UV.x > 0.5 marks Fungal Ochre caps for subtle warm forest-floor bioluminescence
	float is_fungi = step(0.5, v_uv.x);
	ALBEDO = base;
	EMISSION = fungi_glow * (is_fungi * fungi_glow_strength);
	ROUGHNESS = 0.92;
	METALLIC = 0.0;
}
"""

@export var placement_mode: PlacementMode = PlacementMode.RANDOM_SCATTER:
	set(v):
		placement_mode = v
		_rebuild()
@export var variant: LogVariant = LogVariant.MOSS_AND_MUSHROOMS:
	set(v):
		variant = v
		_rebuild()
@export var log_seed: int = 701:
	set(v):
		log_seed = v
		_rebuild()
@export var randomize_on_ready: bool = true
@export_range(0.4, 3.0, 0.05) var log_scale: float = 1.0:
	set(v):
		log_scale = v
		_rebuild()
@export_range(1.0, 2.8, 0.05) var log_length: float = 1.75:
	set(v):
		log_length = v
		_rebuild()
@export var hollow_core: bool = true:
	set(v):
		hollow_core = v
		_rebuild()
@export var include_branch_stub: bool = true:
	set(v):
		include_branch_stub = v
		_rebuild()

@export_group("Random Scatter Settings")
@export_range(1, 10, 1) var min_logs: int = 2:
	set(v):
		min_logs = mini(v, max_logs)
		_rebuild()
@export_range(1, 14, 1) var max_logs: int = 5:
	set(v):
		max_logs = maxi(v, min_logs)
		_rebuild()
@export_range(1.2, 8.0, 0.2) var spread_radius: float = 3.2:
	set(v):
		spread_radius = v
		_rebuild()
@export_range(0.8, 3.0, 0.1) var min_spacing: float = 1.45:
	set(v):
		min_spacing = v
		_rebuild()

@export_group("Fungi & Shading")
@export_range(0.0, 2.0, 0.05) var fungi_glow_strength: float = 0.65:
	set(v):
		fungi_glow_strength = v
		_rebuild()
@export_range(8.0, 32.0, 1.0) var pixel_density: float = 20.0:
	set(v):
		pixel_density = v
		_rebuild()
@export_range(0.1, 0.6, 0.02) var texture_contrast: float = 0.34:
	set(v):
		texture_contrast = v
		_rebuild()
@export_range(0.6, 2.0, 0.05) var brightness: float = 1.20:
	set(v):
		brightness = v
		_rebuild()
@export_range(0.0, 0.04, 0.002) var outline_width: float = 0.0:
	set(v):
		outline_width = v
		_rebuild()

var _rng := RandomNumberGenerator.new()
var _st: SurfaceTool
var _line: SurfaceTool
var _model: Node3D


func _ready() -> void:
	if not Engine.is_editor_hint() and randomize_on_ready:
		log_seed = randi()
	else:
		_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for child in get_children():
		if child.name.begins_with("_Gen_"):
			remove_child(child)
			child.queue_free()
	_rng.seed = log_seed

	_model = Node3D.new()
	_model.name = "_Gen_FallenLog"
	_model.scale = Vector3.ONE * log_scale
	add_child(_model)
	_build_model()


func _build_model() -> void:
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_line = SurfaceTool.new()
	_line.begin(Mesh.PRIMITIVE_TRIANGLES)

	if placement_mode == PlacementMode.SINGLE_LOG:
		_build_single_log(Vector3.ZERO, 0.0, log_length, variant)
		_add_log_collider(Vector3.ZERO, 0.0, log_length)
	else:
		var count: int = _rng.randi_range(min_logs, max_logs)
		var placed: Array[Vector3] = []

		for i: int in count:
			var len_i: float = log_length * _rng.randf_range(0.78, 1.22)
			var pos := Vector3.ZERO
			for _attempt: int in 18:
				var ang: float = _rng.randf_range(0.0, TAU)
				var dist: float = sqrt(_rng.randf()) * spread_radius
				var cand := Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
				var clear: bool = true
				for prev: Vector3 in placed:
					if cand.distance_to(prev) < min_spacing:
						clear = false
						break
				if clear or _attempt == 17:
					pos = cand
					break

			placed.append(pos)
			var yaw: float = _rng.randf_range(0.0, TAU)
			var rand_var: LogVariant = _rng.randi_range(0, 2) as LogVariant
			_build_single_log(pos, yaw, len_i, rand_var)
			_add_log_collider(pos, yaw, len_i)

	var mesh := _st.commit()
	var shader := Shader.new()
	shader.code = LOG_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("pixel_density", pixel_density)
	mat.set_shader_parameter("texture_contrast", texture_contrast)
	mat.set_shader_parameter("brightness", brightness)
	mat.set_shader_parameter("fungi_glow_strength", fungi_glow_strength)
	mesh.surface_set_material(0, mat)

	if outline_width > 0.0:
		_line.commit(mesh)
		var ink := StandardMaterial3D.new()
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color = Color("#17110d")
		ink.cull_mode = BaseMaterial3D.CULL_FRONT
		mesh.surface_set_material(1, ink)

	var inst := MeshInstance3D.new()
	inst.name = "_Gen_FallenLogMesh"
	inst.mesh = mesh
	_model.add_child(inst)


func _add_log_collider(offset: Vector3, yaw: float, length_val: float) -> void:
	var col := CollisionShape3D.new()
	col.name = "_Gen_LogCollider_%d" % get_child_count()
	var box := BoxShape3D.new()
	box.size = Vector3(length_val, 0.56, 0.58) * log_scale
	col.shape = box
	col.position = (offset + Vector3(0.0, 0.28, 0.0)) * log_scale
	col.rotation.y = yaw
	add_child(col)


func _xform(local_p: Vector3, offset: Vector3, yaw: float) -> Vector3:
	return offset + local_p.rotated(Vector3.UP, yaw)


func _build_single_log(offset: Vector3, yaw: float, length_val: float, log_var: LogVariant) -> void:
	var has_moss: bool = (log_var == LogVariant.MOSSY_LOG or log_var == LogVariant.MOSS_AND_MUSHROOMS)
	var has_mushrooms: bool = (log_var == LogVariant.MOSS_AND_MUSHROOMS)

	var segs: int = 8
	var sides: int = 10
	var outer_r: float = _rng.randf_range(0.26, 0.33)
	var inner_r: float = outer_r * 0.62

	var outer_rings: Array = []
	var inner_rings: Array = []
	var centers: Array[Vector3] = []

	for i: int in segs:
		var t: float = float(i) / float(segs - 1)
		var x: float = lerpf(-length_val * 0.5, length_val * 0.5, t)
		var y: float = outer_r * 0.90 + sin(t * PI) * 0.025
		var z: float = sin(t * PI * 1.15) * 0.06
		var c := _xform(Vector3(x, y, z), offset, yaw)
		centers.append(c)

		var o_ring: Array[Vector3] = []
		var i_ring: Array[Vector3] = []
		for s: int in sides:
			var a: float = (TAU / float(sides)) * float(s) + float(i) * 0.08
			var flute: float = (1.12 if (s % 2 == 0) else 0.90) * _rng.randf_range(0.95, 1.05)
			var radial := Vector3(0.0, sin(a), cos(a)).rotated(Vector3.UP, yaw)
			o_ring.append(c + radial * (outer_r * flute))
			i_ring.append(c + radial * inner_r)
		outer_rings.append(o_ring)
		inner_rings.append(i_ring)

	var faces: Array = []
	var colors: Array = []
	var uvs: Array = []
	var zero_uv := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]

	# 1. Outer Bark Cylinder + Optional Moss Green Carpet
	for i: int in range(segs - 1):
		var c: Vector3 = (centers[i] + centers[i + 1]) * 0.5
		for s: int in sides:
			var t: int = (s + 1) % sides
			var o00: Vector3 = outer_rings[i][s]
			var o01: Vector3 = outer_rings[i][t]
			var o11: Vector3 = outer_rings[i + 1][t]
			var o10: Vector3 = outer_rings[i + 1][s]

			var f1 := _face(o00, o01, o11, c)
			var f2 := _face(o00, o11, o10, c)
			var n: Vector3 = f1[3]

			var bark_shade: float = 0.36 + (0.22 if s % 2 == 0 else -0.08) + _rng.randf_range(-0.06, 0.06)
			var col := _ramp(BARK_RAMP, bark_shade)

			if has_moss and n.y > 0.32 and i >= 1 and i <= segs - 2:
				var moss_mix: float = clampf((n.y - 0.32) * 1.65, 0.45, 0.92)
				col = col.lerp(_ramp(MOSS_RAMP, _rng.randf_range(0.35, 0.88)), moss_mix)

			faces.append_array([f1, f2])
			colors.append_array([col, col.darkened(0.04)])
			uvs.append_array([zero_uv, zero_uv])

			if hollow_core:
				var i00: Vector3 = inner_rings[i][s]
				var i01: Vector3 = inner_rings[i][t]
				var i11: Vector3 = inner_rings[i + 1][t]
				var i10: Vector3 = inner_rings[i + 1][s]
				var in_col := _ramp(BARK_RAMP, 0.12)
				faces.append(_face(i00, i11, i01, i00 + (i00 - c)))
				colors.append(in_col)
				uvs.append(zero_uv)
				faces.append(_face(i00, i10, i11, i00 + (i00 - c)))
				colors.append(in_col)
				uvs.append(zero_uv)

	# 2. End-Caps (Hollow Annular Tree Rings or Solid Wood Core)
	for end_i: int in [0, segs - 1]:
		var c: Vector3 = centers[end_i]
		var out_dir := Vector3(-1.0 if end_i == 0 else 1.0, 0.0, 0.0).rotated(Vector3.UP, yaw)
		for s: int in sides:
			var t: int = (s + 1) % sides
			var ring_col := _ramp(RING_RAMP, 0.48 + _rng.randf_range(-0.10, 0.10))
			if hollow_core:
				faces.append(_face(outer_rings[end_i][s], outer_rings[end_i][t], inner_rings[end_i][t], c - out_dir))
				colors.append(ring_col)
				uvs.append(zero_uv)
				faces.append(_face(outer_rings[end_i][s], inner_rings[end_i][t], inner_rings[end_i][s], c - out_dir))
				colors.append(ring_col)
				uvs.append(zero_uv)
			else:
				var mid_a := c.lerp(outer_rings[end_i][s], 0.52)
				var mid_b := c.lerp(outer_rings[end_i][t], 0.52)
				faces.append(_face(outer_rings[end_i][s], outer_rings[end_i][t], mid_b, c - out_dir))
				colors.append(ring_col)
				uvs.append(zero_uv)
				faces.append(_face(outer_rings[end_i][s], mid_b, mid_a, c - out_dir))
				colors.append(ring_col)
				uvs.append(zero_uv)
				faces.append(_face(mid_a, mid_b, c, c - out_dir))
				colors.append(_ramp(RING_RAMP, 0.78))
				uvs.append(zero_uv)

	_emit(faces, colors, uvs, 0.70)

	# 3. Optional Broken Branch Stub
	if include_branch_stub and _rng.randf() < 0.75:
		var stub_idx: int = segs / 2
		var stub_base := centers[stub_idx] + Vector3(0.0, 0.14, -0.14).rotated(Vector3.UP, yaw)
		var stub_tip := stub_base + Vector3(0.18, 0.34, -0.26).rotated(Vector3.UP, yaw)
		_add_branch_stub(stub_base, stub_tip, 0.11, 0.06)

	# 4. Hanging Moss Tufts along Upper Flanks
	if has_moss:
		for m_i: int in range(1, segs - 1):
			for side_sign: float in [-1.0, 1.0]:
				if _rng.randf() < 0.65:
					var local_off := Vector3(_rng.randf_range(-0.06, 0.06), 0.14, side_sign * (outer_r * 0.94)).rotated(Vector3.UP, yaw)
					var out_n := Vector3(0.0, 0.0, side_sign).rotated(Vector3.UP, yaw)
					_add_moss_tuft(centers[m_i] + local_off, out_n, _rng.randf_range(0.08, 0.14))

	# 5. Surface-Anchored Fungal Ochre Shelf Mushrooms
	if has_mushrooms:
		var m_spots: Array[Array] = [
			[centers[3] + Vector3(0.04, 0.04, outer_r * 0.88).rotated(Vector3.UP, yaw), Vector3(0.10, 0.22, 1.0).normalized().rotated(Vector3.UP, yaw), 0.115],
			[centers[4] + Vector3(-0.04, -0.02, outer_r * 0.90).rotated(Vector3.UP, yaw), Vector3(0.0, 0.16, 1.0).normalized().rotated(Vector3.UP, yaw), 0.085],
			[centers[3] + Vector3(0.12, 0.09, outer_r * 0.84).rotated(Vector3.UP, yaw), Vector3(0.15, 0.28, 1.0).normalized().rotated(Vector3.UP, yaw), 0.070],
			[centers[2] + Vector3(0.02, 0.05, -outer_r * 0.88).rotated(Vector3.UP, yaw), Vector3(0.0, 0.22, -1.0).normalized().rotated(Vector3.UP, yaw), 0.105],
			[centers[5] + Vector3(-0.03, 0.01, -outer_r * 0.88).rotated(Vector3.UP, yaw), Vector3(-0.10, 0.18, -1.0).normalized().rotated(Vector3.UP, yaw), 0.080],
		]
		for m_info: Array in m_spots:
			if _rng.randf() < 0.85:
				_add_shelf_mushroom(m_info[0], m_info[1], m_info[2])


# --- DETAIL BUILDERS -----------------------------------------------------

func _add_branch_stub(base_p: Vector3, tip_p: Vector3, r0: float, r1: float) -> void:
	var sides: int = 6
	var fwd := (tip_p - base_p).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var up := right.cross(fwd).normalized()
	var rb: Array[Vector3] = []
	var rt: Array[Vector3] = []
	for s: int in sides:
		var a: float = (TAU / float(sides)) * float(s)
		rb.append(base_p + (right * cos(a) + up * sin(a)) * r0)
		rt.append(tip_p + (right * cos(a) + up * sin(a)) * r1)
	var faces: Array = []
	var colors: Array = []
	var uvs: Array = []
	var zero_uv := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	var c := (base_p + tip_p) * 0.5
	for s: int in sides:
		var t: int = (s + 1) % sides
		var col := _ramp(BARK_RAMP, 0.42 + _rng.randf_range(-0.06, 0.06))
		faces.append(_face(rb[s], rb[t], rt[t], c))
		colors.append(col)
		uvs.append(zero_uv)
		faces.append(_face(rb[s], rt[t], rt[s], c))
		colors.append(col)
		uvs.append(zero_uv)
		faces.append(_face(rt[s], rt[t], tip_p, base_p))
		colors.append(_ramp(RING_RAMP, 0.65))
		uvs.append(zero_uv)
	_emit(faces, colors, uvs, 0.55)


func _add_moss_tuft(anchor: Vector3, out_n: Vector3, drop_len: float) -> void:
	var faces: Array = []
	var colors: Array = []
	var uvs: Array = []
	var zero_uv := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	var back_ref := anchor - out_n * 0.4
	var tang := out_n.cross(Vector3.UP).normalized()

	for k: int in range(-1, 2):
		var off_t: Vector3 = tang * (float(k) * 0.032)
		var len_k: float = drop_len * (1.0 - absf(float(k)) * 0.25)
		var p0 := anchor + off_t + Vector3(0.0, 0.02, 0.0)
		var p1 := anchor + off_t * 1.15 - Vector3(0.0, len_k, 0.0) + out_n * 0.02
		var side := tang * 0.022
		var ridge := p0.lerp(p1, 0.45) + out_n * 0.018
		var col := _ramp(MOSS_RAMP, _rng.randf_range(0.35, 0.85))
		faces.append_array([
			_face(p0, p0 - side, ridge, back_ref),
			_face(p0, ridge, p0 + side, back_ref),
			_face(p0 - side, p1, ridge, back_ref),
			_face(ridge, p1, p0 + side, back_ref),
		])
		colors.append_array([col, col.darkened(0.06), col.lightened(0.08), col.darkened(0.04)])
		uvs.append_array([zero_uv, zero_uv, zero_uv, zero_uv])

	_emit(faces, colors, uvs, 0.35)


func _add_shelf_mushroom(anchor: Vector3, out_dir: Vector3, cap_r: float) -> void:
	var side := out_dir.cross(Vector3.UP).normalized()
	if side.length_squared() < 0.01:
		side = Vector3.RIGHT

	var s_base := anchor - out_dir * (cap_r * 0.40)
	var cap_c := anchor + out_dir * (cap_r * 0.65) + Vector3(0.0, cap_r * 0.38, 0.0)
	var apex := cap_c + Vector3(0.0, cap_r * 0.54, 0.0)

	var faces: Array = []
	var colors: Array = []
	var uvs: Array = []
	var stem_uv := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	var cap_uv := [Vector2(1.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 0.0)]

	var sr: float = cap_r * 0.22
	faces.append(_face(s_base - side * sr, s_base + side * sr, cap_c + side * sr, anchor))
	colors.append(_ramp(STEM_RAMP, 0.55))
	uvs.append(stem_uv)
	faces.append(_face(s_base - side * sr, cap_c + side * sr, cap_c - side * sr, anchor))
	colors.append(_ramp(STEM_RAMP, 0.55))
	uvs.append(stem_uv)

	var sides: int = 7
	for i: int in sides:
		var a0: float = (TAU / float(sides)) * float(i)
		var a1: float = (TAU / float(sides)) * float(i + 1)
		var p0 := cap_c + (side * cos(a0) + out_dir * sin(a0)) * cap_r
		var p1 := cap_c + (side * cos(a1) + out_dir * sin(a1)) * cap_r
		faces.append(_face(p0, p1, apex, cap_c - Vector3.UP * 0.2))
		colors.append(_ramp(FUNGI_RAMP, 0.58 + _rng.randf_range(-0.08, 0.14)))
		uvs.append(cap_uv)
		faces.append(_face(p1, p0, cap_c, cap_c + Vector3.UP * 0.2))
		colors.append(_ramp(STEM_RAMP, 0.82))
		uvs.append(stem_uv)

	_emit(faces, colors, uvs, 0.50)


func _face(a: Vector3, b: Vector3, c: Vector3, centre: Vector3) -> Array:
	var n := (c - a).cross(b - a).normalized()
	if n.dot((a + b + c) / 3.0 - centre) < 0.0:
		return [a, c, b, -n]
	return [a, b, c, n]


func _ramp(ramp: Array[Color], t: float) -> Color:
	var f := clampf(t, 0.0, 1.0) * (ramp.size() - 1)
	var i := mini(int(f), ramp.size() - 2)
	return ramp[i].lerp(ramp[i + 1], f - i)


func _emit(faces: Array, colors: Array, uvs: Array, ink: float = 0.6) -> void:
	var smooth := {}
	for f: Array in faces:
		for k: int in 3:
			var key: Vector3 = (f[k] as Vector3).snapped(Vector3.ONE * 0.001)
			smooth[key] = smooth.get(key, Vector3.ZERO) + f[3]
	for i: int in faces.size():
		var f: Array = faces[i]
		var uv_tri: Array = uvs[i]
		for k: int in 3:
			_st.set_normal(f[3])
			_st.set_color(colors[i])
			_st.set_uv(uv_tri[k])
			_st.add_vertex(f[k])
		if outline_width > 0.0:
			for k: int in 3:
				var n: Vector3 = smooth[(f[k] as Vector3).snapped(Vector3.ONE * 0.001)]
				_line.set_uv(uv_tri[k])
				_line.add_vertex((f[k] as Vector3) + n.normalized() * outline_width * ink)
