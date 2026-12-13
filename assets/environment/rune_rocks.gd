@tool
class_name RuneRocks
extends StaticBody3D

## ENV_ROCK_04 - Rune Rocks (Arcadea: The Lost Grimoire, Godot 4)
## Textured Dark Stone monoliths & randomized scattered rune shards with glowing code-runes.

enum SpawnMode {
	MONOLITH_CLUSTER,
	SCATTERED_SHARDS,
}

const DARK_STONE := Color("#2c3238")
const ARCANE_CYAN := Color("#239ca1")
const MYSTIC_VIOLET := Color("#683e82")

const STONE_RAMP: Array[Color] = [
	Color("#181c20"),
	Color("#24292e"),
	Color("#2c3238"),
	Color("#3d454f"),
	Color("#505a66"),
	Color("#667280"),
]

const RUNE_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;

uniform float pixel_density = 24.0;
uniform float brightness = 1.24;
uniform float texture_contrast = 0.42;
uniform vec3 cyan_glow : source_color = vec3(0.22, 0.90, 0.96);
uniform vec3 violet_glow : source_color = vec3(0.74, 0.42, 0.98);
uniform float rune_glow_strength = 2.05;
uniform float pulse_speed = 2.0;

varying vec3 v_pos;
varying vec3 v_norm;
varying vec2 v_uv;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.13, 0.27, 0.41));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float value_noise(vec3 x) {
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
	v_norm = normalize(NORMAL);
	v_uv = UV;
}

void fragment() {
	// Crisp PS1/retro pixel-snapped stone grain + micro-cracks
	vec3 q_pos = floor(v_pos * pixel_density) / pixel_density;
	float coarse = value_noise(q_pos * 3.2);
	float fine = value_noise(q_pos * 9.5);
	float grit = hash3(q_pos * 19.0);

	// Stepped retro texel mottling + dark stone grain speckles
	float grain = coarse * 0.50 + fine * 0.35 + grit * 0.15;
	float stepped = mix(grain, floor(grain * 6.0) / 6.0, 0.65);
	float crevice = smoothstep(0.18, 0.32, abs(coarse - fine));
	float tex_shade = mix(1.0 - texture_contrast, 1.0 + texture_contrast * 0.85, stepped) * mix(0.72, 1.04, crevice);

	vec3 base = clamp(COLOR.rgb * tex_shade * brightness, 0.0, 1.0);

	// UV.x > 0.25 marks emissive code-rune strokes & fracture seams (0.5 = cyan, 1.0 = violet)
	float is_rune = step(0.25, v_uv.x);
	vec3 r_col = v_uv.x > 0.75 ? violet_glow : cyan_glow;
	float pulse = 0.88 + 0.12 * sin(TIME * pulse_speed + v_pos.y * 4.5 + v_pos.x * 2.5);
	float g_amt = is_rune * rune_glow_strength * pulse;

	ALBEDO = mix(base, r_col, is_rune * 0.72);
	EMISSION = r_col * g_amt;
	ROUGHNESS = 0.90;
	METALLIC = 0.0;
}
"""

@export var spawn_mode: SpawnMode = SpawnMode.MONOLITH_CLUSTER:
	set(v):
		spawn_mode = v
		_rebuild()
@export var rock_seed: int = 604:
	set(v):
		rock_seed = v
		_rebuild()
@export_range(0.4, 3.0, 0.05) var rock_scale: float = 1.0:
	set(v):
		rock_scale = v
		_rebuild()

@export_group("Scattered Shards Mode")
@export_range(3, 18, 1) var scatter_count: int = 8:
	set(v):
		scatter_count = v
		_rebuild()
@export_range(0.5, 4.0, 0.1) var scatter_radius: float = 1.65:
	set(v):
		scatter_radius = v
		_rebuild()

@export_group("Code Runes & Texture")
@export var cyan_glow_color: Color = Color("#3de8f5"):
	set(v):
		cyan_glow_color = v
		_rebuild()
@export var violet_glow_color: Color = Color("#bd70fa"):
	set(v):
		violet_glow_color = v
		_rebuild()
@export_range(0.0, 3.5, 0.05) var rune_glow_strength: float = 2.05:
	set(v):
		rune_glow_strength = v
		_rebuild()
@export_range(10.0, 40.0, 1.0) var pixel_density: float = 24.0:
	set(v):
		pixel_density = v
		_rebuild()
@export_range(0.1, 0.8, 0.02) var texture_contrast: float = 0.42:
	set(v):
		texture_contrast = v
		_rebuild()
@export_range(0.6, 2.0, 0.05) var brightness: float = 1.24:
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
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for child in get_children():
		if child.name.begins_with("_Gen_"):
			remove_child(child)
			child.queue_free()
	_rng.seed = rock_seed

	_model = Node3D.new()
	_model.name = "_Gen_RuneRocks"
	_model.scale = Vector3.ONE * rock_scale
	add_child(_model)
	_build_model()

	var col := CollisionShape3D.new()
	col.name = "_Gen_RuneCollider"
	var shape := CylinderShape3D.new()
	if spawn_mode == SpawnMode.MONOLITH_CLUSTER:
		shape.radius = 0.72 * rock_scale
		shape.height = 1.72 * rock_scale
		col.position.y = 0.86 * rock_scale
	else:
		shape.radius = scatter_radius * rock_scale
		shape.height = 0.55 * rock_scale
		col.position.y = 0.275 * rock_scale
	col.shape = shape
	add_child(col)


func _build_model() -> void:
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_line = SurfaceTool.new()
	_line.begin(Mesh.PRIMITIVE_TRIANGLES)

	if spawn_mode == SpawnMode.MONOLITH_CLUSTER:
		_build_monolith_cluster()
	else:
		_build_scattered_shards()

	var mesh := _st.commit()
	var shader := Shader.new()
	shader.code = RUNE_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("pixel_density", pixel_density)
	mat.set_shader_parameter("brightness", brightness)
	mat.set_shader_parameter("texture_contrast", texture_contrast)
	mat.set_shader_parameter("cyan_glow", cyan_glow_color)
	mat.set_shader_parameter("violet_glow", violet_glow_color)
	mat.set_shader_parameter("rune_glow_strength", rune_glow_strength)
	mesh.surface_set_material(0, mat)

	if outline_width > 0.0:
		_line.commit(mesh)
		var ink := StandardMaterial3D.new()
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color = Color("#121518")
		ink.cull_mode = BaseMaterial3D.CULL_FRONT
		mesh.surface_set_material(1, ink)

	var inst := MeshInstance3D.new()
	inst.name = "_Gen_RuneRocksMesh"
	inst.mesh = mesh
	_model.add_child(inst)


# --- MODE 1: FULL MONOLITH CLUSTER (WITH SEED RANDOMIZATION) ---------------

func _build_monolith_cluster() -> void:
	var h_main: float = _rng.randf_range(1.62, 1.88)
	var glyph_main: int = _rng.randi_range(0, 3)

	# 1. Tall central monolith
	_add_monolith(
		Vector3(0.0, 0.0, -0.04),
		_rng.randf_range(0.42, 0.48),
		_rng.randf_range(0.34, 0.40),
		h_main,
		Vector3(_rng.randf_range(-0.04, 0.04), _rng.randf_range(-0.18, 0.18), _rng.randf_range(-0.04, 0.04)),
		0.5,
		1.0,
		glyph_main,
		true
	)

	# 2. Left angled rune pillar
	_add_monolith(
		Vector3(_rng.randf_range(-0.54, -0.46), 0.0, _rng.randf_range(0.10, 0.20)),
		_rng.randf_range(0.25, 0.30),
		_rng.randf_range(0.22, 0.27),
		_rng.randf_range(0.98, 1.18),
		Vector3(-0.09, _rng.randf_range(0.12, 0.35), 0.04),
		0.5,
		1.0,
		(glyph_main + 1) % 4,
		false
	)

	# 3. Right angled rune pillar
	_add_monolith(
		Vector3(_rng.randf_range(0.46, 0.54), 0.0, _rng.randf_range(0.08, 0.18)),
		_rng.randf_range(0.24, 0.29),
		_rng.randf_range(0.21, 0.26),
		_rng.randf_range(0.90, 1.12),
		Vector3(0.09, _rng.randf_range(-0.35, -0.12), 0.04),
		1.0,
		0.5,
		(glyph_main + 2) % 4,
		false
	)

	# 4. Rear flanking pillar for full 360° silhouette
	_add_monolith(
		Vector3(_rng.randf_range(-0.24, 0.24), 0.0, _rng.randf_range(-0.48, -0.40)),
		_rng.randf_range(0.26, 0.32),
		_rng.randf_range(0.22, 0.28),
		_rng.randf_range(1.02, 1.24),
		Vector3(0.0, _rng.randf_range(0.25, 0.65), -0.09),
		1.0 if _rng.randf() > 0.5 else 0.5,
		0.5,
		(glyph_main + 3) % 4,
		false
	)

	# 5. Front-left squat rune stone with code glyph on its flat top cap
	_add_squat_rune_stone(
		Vector3(_rng.randf_range(-0.30, -0.20), 0.0, _rng.randf_range(0.42, 0.50)),
		_rng.randf_range(0.24, 0.29),
		_rng.randf_range(0.30, 0.38),
		0.5,
		1.0,
		_rng.randi_range(0, 3)
	)

	# 6. Front-right squat rune stone + randomized corner rubble pieces
	_add_squat_rune_stone(
		Vector3(_rng.randf_range(0.26, 0.36), 0.0, _rng.randf_range(0.40, 0.48)),
		_rng.randf_range(0.20, 0.25),
		_rng.randf_range(0.28, 0.35),
		1.0,
		0.5,
		_rng.randi_range(0, 3)
	)

	var rubble_count: int = _rng.randi_range(3, 5)
	for r_i: int in rubble_count:
		var ang: float = (TAU / float(rubble_count)) * float(r_i) + _rng.randf_range(-0.35, 0.35)
		var dist: float = _rng.randf_range(0.58, 0.82)
		var sz: float = _rng.randf_range(0.11, 0.18)
		_add_rubble_shard(
			Vector3(cos(ang) * dist, sz * 0.55, sin(ang) * dist),
			Vector3(sz * 1.2, sz * 0.85, sz * 1.1),
			_rng.randf() < 0.45,
			1.0 if _rng.randf() > 0.5 else 0.5
		)


# --- MODE 2: RANDOMIZED SCATTERED RUNE SHARDS FOR LEVEL INTEGRATION --------

func _build_scattered_shards() -> void:
	for i: int in scatter_count:
		var t: float = float(i) / float(maxi(scatter_count, 1))
		var ang: float = float(i) * 2.39996 + _rng.randf_range(-0.35, 0.35)
		var dist: float = sqrt(t) * scatter_radius * _rng.randf_range(0.75, 1.12)
		var pos := Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
		var rune_uv: float = 0.5 if (i % 2 == 0) else 1.0
		var alt_uv: float = 1.0 if rune_uv < 0.75 else 0.5
		var glyph_id: int = _rng.randi_range(0, 3)

		var roll: float = _rng.randf()
		if roll < 0.35:
			# Medium tilted rune shard spire
			_add_monolith(
				pos,
				_rng.randf_range(0.16, 0.24),
				_rng.randf_range(0.14, 0.21),
				_rng.randf_range(0.52, 0.88),
				Vector3(_rng.randf_range(-0.18, 0.18), _rng.randf_range(0.0, TAU), _rng.randf_range(-0.18, 0.18)),
				rune_uv,
				alt_uv,
				glyph_id,
				false
			)
		elif roll < 0.72:
			# Squat carved rune tablet stone
			_add_squat_rune_stone(
				pos,
				_rng.randf_range(0.16, 0.25),
				_rng.randf_range(0.18, 0.30),
				rune_uv,
				alt_uv,
				glyph_id
			)
		else:
			# Cracked rune pebble / crystal fragment
			var sz: float = _rng.randf_range(0.10, 0.17)
			_add_rubble_shard(
				pos + Vector3(0.0, sz * 0.52, 0.0),
				Vector3(sz * 1.25, sz * 0.80, sz * 1.05),
				true,
				rune_uv
			)


# --- MONOLITH & SHARD BUILDERS -------------------------------------------

func _add_monolith(base_pos: Vector3, rx: float, rz: float, height: float, tilt: Vector3, main_rune_uv: float, crack_uv: float, glyph_id: int, is_center: bool) -> void:
	# 8-sided chiseled cross-section for extra rocky facet breaks
	var profile: Array[Vector2] = [
		Vector2(-0.52,  0.88), # front-left
		Vector2( 0.52,  0.88), # front-right
		Vector2( 0.94,  0.42), # front-right bevel
		Vector2( 1.02, -0.18), # right
		Vector2( 0.52, -0.88), # back-right
		Vector2(-0.52, -0.88), # back-left
		Vector2(-0.96, -0.35), # back-left bevel
		Vector2(-0.98,  0.32), # front-left bevel
	]

	var yaw := tilt.y
	var rot_p := func(v2: Vector2, sx: float, sz: float) -> Vector3:
		var p := Vector3(v2.x * rx * sx, 0.0, v2.y * rz * sz)
		return p.rotated(Vector3.UP, yaw)

	var c_base := base_pos - Vector3(0.0, 0.03, 0.0)
	var c_low := base_pos + Vector3(tilt.x * height * 0.28, height * 0.28, tilt.z * height * 0.28)
	var c_belt := base_pos + Vector3(tilt.x * height * 0.54, height * 0.54, tilt.z * height * 0.54)
	var c_shld := base_pos + Vector3(tilt.x * height * 0.80, height * 0.80, tilt.z * height * 0.80)
	var apex := base_pos + Vector3(tilt.x * height, height, tilt.z * height)

	var r_base: Array[Vector3] = []
	var r_low: Array[Vector3] = []
	var r_belt: Array[Vector3] = []
	var r_shld: Array[Vector3] = []

	for i: int in profile.size():
		var jx: float = _rng.randf_range(0.86, 1.14)
		var jz: float = _rng.randf_range(0.86, 1.14)
		r_base.append(c_base + rot_p.call(profile[i], 1.06 * jx, 1.06 * jz))
		r_low.append(c_low + rot_p.call(profile[i], 1.01 * _rng.randf_range(0.90, 1.10), 1.01 * _rng.randf_range(0.90, 1.10)))
		r_belt.append(c_belt + rot_p.call(profile[i], 0.92 * jx, 0.92 * jz))
		r_shld.append(c_shld + rot_p.call(profile[i], 0.64 * _rng.randf_range(0.88, 1.12), 0.64 * _rng.randf_range(0.88, 1.12)))

	var center := base_pos + Vector3(0.0, height * 0.45, 0.0)
	var faces: Array = []
	var colors: Array = []
	var uvs: Array = []
	var sides: int = profile.size()

	for s: int in sides:
		var t: int = (s + 1) % sides
		var is_main_face: bool = (s == 0 or s == 4)
		var base_tone: float = 0.34 if is_main_face else (0.20 if s % 2 == 1 else 0.44)

		var c0 := _ramp(STONE_RAMP, base_tone + _rng.randf_range(-0.08, 0.08))
		var c1 := _ramp(STONE_RAMP, base_tone + 0.12 + _rng.randf_range(-0.08, 0.08))
		var c2 := _ramp(STONE_RAMP, base_tone + 0.24 + _rng.randf_range(-0.08, 0.08))
		var c3 := _ramp(STONE_RAMP, base_tone + 0.34)

		# Alternating diagonal triangulation creates craggy low-poly stone facets
		if s % 2 == 0:
			faces.append_array([
				_face(r_base[s], r_base[t], r_low[t], center),
				_face(r_base[s], r_low[t], r_low[s], center),
				_face(r_low[s], r_low[t], r_belt[s], center),
				_face(r_low[t], r_belt[t], r_belt[s], center),
				_face(r_belt[s], r_belt[t], r_shld[t], center),
				_face(r_belt[s], r_shld[t], r_shld[s], center),
				_face(r_shld[s], r_shld[t], apex, center),
			])
		else:
			faces.append_array([
				_face(r_base[s], r_base[t], r_low[s], center),
				_face(r_base[t], r_low[t], r_low[s], center),
				_face(r_low[s], r_low[t], r_belt[t], center),
				_face(r_low[s], r_belt[t], r_belt[s], center),
				_face(r_belt[s], r_belt[t], r_shld[s], center),
				_face(r_belt[t], r_shld[t], r_shld[s], center),
				_face(r_shld[s], r_shld[t], apex, center),
			])
		colors.append_array([c0, c0.darkened(0.06), c1, c1.lightened(0.06), c2, c2.darkened(0.05), c3])
		for _k: int in 7:
			uvs.append([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])

	_emit(faces, colors, uvs, 0.65)

	# Carve glowing code-rune glyphs & edge cracks on front (s=0) and back (s=4) faces
	for face_s: int in [0, 4]:
		var face_t: int = (face_s + 1) % sides
		var low_mid := r_low[face_s].lerp(r_low[face_t], 0.5)
		var belt_mid := r_belt[face_s].lerp(r_belt[face_t], 0.5)
		var shld_mid := r_shld[face_s].lerp(r_shld[face_t], 0.5)

		var face_w: float = r_belt[face_s].distance_to(r_belt[face_t])
		var right_v := (r_belt[face_t] - r_belt[face_s]).normalized()
		var out_n: Vector3 = (r_shld[face_t] - r_belt[face_s]).cross(r_belt[face_t] - r_belt[face_s]).normalized()
		if out_n.dot(belt_mid - center) < 0.0:
			out_n = -out_n
		var up_v := out_n.cross(right_v).normalized()

		# Code-rune glyph centered on the upper-middle stone panel
		var glyph_c := belt_mid.lerp(shld_mid, 0.42) + out_n * 0.014
		var g_w: float = face_w * 0.30
		var g_h: float = height * 0.13
		_add_code_glyph(glyph_c, right_v, up_v, out_n, g_w, g_h, main_rune_uv, (glyph_id + (1 if face_s == 4 else 0)) % 4)

		# Subtle angled corner fracture cracks along the stone bevel edges (no stick-figure cross!)
		var seam_w: float = 0.012 if is_center else 0.009
		var l_edge := r_low[face_s].lerp(r_belt[face_s], 0.6) + out_n * 0.012
		var r_edge := r_low[face_t].lerp(r_belt[face_t], 0.6) + out_n * 0.012
		_add_glow_stroke(l_edge, l_edge + right_v * (face_w * 0.24) - up_v * (height * 0.07), out_n, seam_w, main_rune_uv)
		_add_glow_stroke(r_edge, r_edge - right_v * (face_w * 0.24) - up_v * (height * 0.07), out_n, seam_w, main_rune_uv)

		if is_center:
			var peak_start := shld_mid + right_v * (face_w * 0.08) + out_n * 0.012
			var peak_end := shld_mid.lerp(apex, 0.72) - right_v * (face_w * 0.10) + out_n * 0.012
			_add_glow_stroke(peak_start, peak_end, out_n, 0.012, crack_uv)
			_add_glow_stroke(r_edge, r_edge + up_v * (height * 0.16) - right_v * 0.03, out_n, 0.011, crack_uv)


func _add_squat_rune_stone(base_pos: Vector3, rad: float, height: float, top_rune_uv: float, side_crack_uv: float, glyph_id: int) -> void:
	var sides: int = 6
	var bot_ring: Array[Vector3] = []
	var mid_ring: Array[Vector3] = []
	var top_ring: Array[Vector3] = []
	var top_c := base_pos + Vector3(0.0, height, 0.0)

	for s: int in sides:
		var a: float = (TAU / float(sides)) * float(s) + 0.32
		var jitter: float = _rng.randf_range(0.88, 1.12)
		var d := Vector3(cos(a), 0.0, sin(a))
		bot_ring.append(base_pos + d * (rad * 1.14 * jitter) - Vector3(0.0, 0.02, 0.0))
		mid_ring.append(base_pos + Vector3(0.0, height * 0.55, 0.0) + d * (rad * 1.02 * jitter))
		top_ring.append(top_c + d * (rad * 0.80 * jitter))

	var center := base_pos + Vector3(0.0, height * 0.45, 0.0)
	var faces: Array = []
	var colors: Array = []
	var uvs: Array = []

	for s: int in sides:
		var t: int = (s + 1) % sides
		var low_col := _ramp(STONE_RAMP, 0.28 + _rng.randf_range(-0.06, 0.08))
		var hi_col := _ramp(STONE_RAMP, 0.44 + _rng.randf_range(-0.06, 0.08))
		var top_col := _ramp(STONE_RAMP, 0.62 + _rng.randf_range(-0.05, 0.05))

		faces.append_array([
			_face(bot_ring[s], bot_ring[t], mid_ring[t], center),
			_face(bot_ring[s], mid_ring[t], mid_ring[s], center),
			_face(mid_ring[s], mid_ring[t], top_ring[t], center),
			_face(mid_ring[s], top_ring[t], top_ring[s], center),
			_face(top_ring[s], top_ring[t], top_c, center),
		])
		colors.append_array([low_col, low_col.darkened(0.06), hi_col, hi_col.lightened(0.05), top_col])
		for _k: int in 5:
			uvs.append([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])

	_emit(faces, colors, uvs, 0.55)

	# Glowing code-rune glyph carved onto the flat top table
	var top_g := top_c + Vector3(0.0, 0.011, 0.0)
	_add_code_glyph(top_g, Vector3.RIGHT, Vector3.FORWARD, Vector3.UP, rad * 0.44, rad * 0.40, top_rune_uv, glyph_id)

	# Glowing fracture cracks on two front bevel faces
	for s: int in [0, 2]:
		var t: int = (s + 1) % sides
		var p_top := top_ring[s].lerp(top_ring[t], 0.5)
		var p_bot := bot_ring[s].lerp(bot_ring[t], 0.5)
		var fn := (top_ring[t] - bot_ring[s]).cross(bot_ring[t] - bot_ring[s]).normalized()
		if fn.dot(p_top - center) < 0.0:
			fn = -fn
		_add_glow_stroke(p_top + fn * 0.010, p_top.lerp(p_bot, 0.72) + fn * 0.010, fn, 0.010, side_crack_uv)


func _add_rubble_shard(center: Vector3, ext: Vector3, has_rune_crack: bool, rune_uv: float) -> void:
	var phi: float = (1.0 + sqrt(5.0)) / 2.0
	var raw: Array[Vector3] = [
		Vector3(-1,  phi,  0), Vector3( 1,  phi,  0), Vector3(-1, -phi,  0), Vector3( 1, -phi,  0),
		Vector3( 0, -1,  phi), Vector3( 0,  1,  phi), Vector3( 0, -1, -phi), Vector3( 0,  1, -phi),
		Vector3( phi,  0, -1), Vector3( phi,  0,  1), Vector3(-phi,  0, -1), Vector3(-phi,  0,  1),
	]
	var verts: Array[Vector3] = []
	for v: Vector3 in raw:
		var u := v.normalized()
		verts.append(center + Vector3(u.x * ext.x, u.y * ext.y * (0.5 if u.y < 0.0 else 1.0), u.z * ext.z) * _rng.randf_range(0.84, 1.16))
	var tris: Array = [
		[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
		[1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1],
	]
	var faces: Array = []
	var colors: Array = []
	var uvs: Array = []
	for tri: Array in tris:
		var f := _face(verts[tri[0]], verts[tri[1]], verts[tri[2]], center)
		var n: Vector3 = f[3]
		faces.append(f)
		colors.append(_ramp(STONE_RAMP, 0.36 + n.y * 0.24 + _rng.randf_range(-0.08, 0.08)))
		uvs.append([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	_emit(faces, colors, uvs, 0.45)

	if has_rune_crack:
		var top_p := center + Vector3(0.0, ext.y * 0.85, 0.0)
		_add_glow_stroke(top_p - Vector3(ext.x * 0.35, 0.0, 0.0), top_p + Vector3(ext.x * 0.35, 0.0, ext.z * 0.2), Vector3.UP, 0.009, rune_uv)


## Draws crisp, blocky Arcane code-rune symbols:
## 0: </> (closing tag)   1: { } (curly braces)   2: != (not-equal)   3: <0> (bit node)
func _add_code_glyph(center: Vector3, right_v: Vector3, up_v: Vector3, normal_v: Vector3, hw: float, hh: float, rune_uv: float, glyph_id: int) -> void:
	var sw: float = clampf(hw * 0.16, 0.011, 0.022)
	var segments: Array = []

	match glyph_id % 4:
		0: # </> code tag rune
			segments = [
				[Vector2(-0.45,  0.42), Vector2(-0.92,  0.00)],
				[Vector2(-0.92,  0.00), Vector2(-0.45, -0.42)],
				[Vector2(-0.18, -0.58), Vector2( 0.18,  0.58)],
				[Vector2( 0.45,  0.42), Vector2( 0.92,  0.00)],
				[Vector2( 0.92,  0.00), Vector2( 0.45, -0.42)],
			]
		1: # { } curly brace rune
			segments = [
				[Vector2(-0.32,  0.65), Vector2(-0.55,  0.50)],
				[Vector2(-0.55,  0.50), Vector2(-0.55,  0.12)],
				[Vector2(-0.55,  0.12), Vector2(-0.82,  0.00)],
				[Vector2(-0.82,  0.00), Vector2(-0.55, -0.12)],
				[Vector2(-0.55, -0.12), Vector2(-0.55, -0.50)],
				[Vector2(-0.55, -0.50), Vector2(-0.32, -0.65)],
				[Vector2( 0.32,  0.65), Vector2( 0.55,  0.50)],
				[Vector2( 0.55,  0.50), Vector2( 0.55,  0.12)],
				[Vector2( 0.55,  0.12), Vector2( 0.82,  0.00)],
				[Vector2( 0.82,  0.00), Vector2( 0.55, -0.12)],
				[Vector2( 0.55, -0.12), Vector2( 0.55, -0.50)],
				[Vector2( 0.55, -0.50), Vector2( 0.32, -0.65)],
			]
		2: # != operator rune
			segments = [
				[Vector2(-0.58,  0.62), Vector2(-0.58, -0.18)],
				[Vector2(-0.58, -0.42), Vector2(-0.58, -0.62)],
				[Vector2(-0.15,  0.22), Vector2( 0.78,  0.22)],
				[Vector2(-0.15, -0.22), Vector2( 0.78, -0.22)],
				[Vector2( 0.55,  0.55), Vector2( 0.08, -0.55)],
			]
		_: # <0> diamond-bit rune
			segments = [
				[Vector2(-0.48,  0.40), Vector2(-0.88,  0.00)],
				[Vector2(-0.88,  0.00), Vector2(-0.48, -0.40)],
				[Vector2( 0.00,  0.48), Vector2( 0.28,  0.00)],
				[Vector2( 0.28,  0.00), Vector2( 0.00, -0.48)],
				[Vector2( 0.00, -0.48), Vector2(-0.28,  0.00)],
				[Vector2(-0.28,  0.00), Vector2( 0.00,  0.48)],
				[Vector2( 0.48,  0.40), Vector2( 0.88,  0.00)],
				[Vector2( 0.88,  0.00), Vector2( 0.48, -0.40)],
			]

	for seg: Array in segments:
		var p0: Vector2 = seg[0]
		var p1: Vector2 = seg[1]
		var a := center + right_v * (p0.x * hw) + up_v * (p0.y * hh)
		var b := center + right_v * (p1.x * hw) + up_v * (p1.y * hh)
		_add_glow_stroke(a, b, normal_v, sw, rune_uv)


func _add_glow_stroke(a: Vector3, b: Vector3, normal_v: Vector3, half_w: float, rune_uv: float) -> void:
	var dir := b - a
	if dir.length_squared() < 0.00001:
		return
	var side := dir.normalized().cross(normal_v).normalized() * half_w
	var col := MYSTIC_VIOLET if rune_uv > 0.75 else ARCANE_CYAN
	var uv := Vector2(rune_uv, 0.0)
	var back_ref := (a + b) * 0.5 - normal_v * 0.5

	_emit(
		[_face(a - side, a + side, b + side, back_ref), _face(a - side, b + side, b - side, back_ref)],
		[col, col],
		[[uv, uv, uv], [uv, uv, uv]],
		0.0
	)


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
