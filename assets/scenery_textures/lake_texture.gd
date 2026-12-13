@tool
class_name LakeTexture
extends Node3D

## ENV_GROUND_LAKE - Low-Poly Lake Texture with Depth Color Distinction & 3D Water Lilies
## (Arcadea: The Lost Grimoire, Godot 4)

enum DepthMode {
	EDGE_SHALLOW,
	CENTER_SHALLOW,
	NOISE_BASINS,
}

const SHALLOW_WATER := Color("#439c9e")
const MID_LAKE := Color("#236175")
const DEEP_LAKE := Color("#112c42")

const PAD_DARK := Color("#264f2a")
const PAD_GREEN := Color("#386e38")
const PAD_LIGHT := Color("#4f8f47")

const FLOWER_PINK := Color("#f2d2e2")
const FLOWER_CREAM := Color("#fff2cc")
const FLOWER_CENTER := Color("#e8a825")

const LAKE_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;

uniform float pixel_density = 22.0;
uniform float brightness = 1.18;
uniform float texture_contrast = 0.34;
uniform float ripple_speed = 1.05;
uniform float ripple_height = 0.045;
uniform float ripple_frequency = 0.75;
uniform float shallow_band = 0.32;
uniform float deep_start = 0.62;
uniform float depth_banding = 0.45;
uniform vec3 shallow_tint : source_color = vec3(0.26, 0.61, 0.62);
uniform vec3 mid_tint : source_color = vec3(0.14, 0.38, 0.46);
uniform vec3 deep_tint : source_color = vec3(0.07, 0.17, 0.26);

varying vec3 v_pos;
varying float v_depth_norm;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.13, 0.29, 0.47));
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
	// UV.x stores normalized depth (0.0 = shallowest, 1.0 = deepest)
	v_depth_norm = UV.x;

	float r1 = sin(TIME * ripple_speed + VERTEX.x * ripple_frequency + VERTEX.z * (ripple_frequency * 0.85));
	float r2 = cos(TIME * (ripple_speed * 0.82) - VERTEX.x * (ripple_frequency * 0.65) + VERTEX.z * (ripple_frequency * 1.1));
	float wave = (r1 * 0.55 + r2 * 0.45);
	float depth_wave = mix(0.45, 1.0, clamp(v_depth_norm, 0.0, 1.0));
	VERTEX.y += wave * ripple_height * depth_wave;
	v_pos = VERTEX;
}

void fragment() {
	vec3 q_pos = floor(v_pos * pixel_density) / pixel_density;
	float n1 = value_noise(q_pos * 1.8 + vec3(TIME * 0.14, 0.0, TIME * 0.11));
	float n2 = value_noise(q_pos * 4.8 - vec3(TIME * 0.18, 0.0, -TIME * 0.15));
	float tex = n1 * 0.62 + n2 * 0.38;
	float stepped = mix(tex, floor(tex * 5.0) / 5.0, 0.60);
	float shade = mix(1.0 - texture_contrast, 1.0 + texture_contrast * 0.85, stepped);

	// Clear depth color zones: shallow -> mid -> deep
	float d = clamp(v_depth_norm + (stepped - 0.5) * 0.06, 0.0, 1.0);
	float banded = mix(d, floor(d * 4.0) / 4.0, depth_banding);

	float mid_w = smoothstep(max(shallow_band - 0.08, 0.0), min(shallow_band + 0.16, 0.85), banded);
	float deep_w = smoothstep(max(deep_start - 0.10, 0.15), min(deep_start + 0.22, 1.0), banded);

	vec3 depth_col = mix(shallow_tint, mid_tint, mid_w);
	depth_col = mix(depth_col, deep_tint, deep_w);

	ALBEDO = clamp(depth_col * shade * brightness, 0.0, 1.0);
	EMISSION = vec3(0.0);
	ROUGHNESS = 0.88;
	METALLIC = 0.0;
}
"""

const LILY_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;

uniform float pixel_density = 28.0;
uniform float brightness = 1.20;
uniform float ripple_speed = 1.05;
uniform float ripple_height = 0.045;
uniform float ripple_frequency = 0.75;

varying vec3 v_world_pos;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.17, 0.31, 0.43));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void vertex() {
	vec3 base_xz = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float r1 = sin(TIME * ripple_speed + base_xz.x * ripple_frequency + base_xz.z * (ripple_frequency * 0.85));
	float r2 = cos(TIME * (ripple_speed * 0.82) - base_xz.x * (ripple_frequency * 0.65) + base_xz.z * (ripple_frequency * 1.1));
	float wave = (r1 * 0.55 + r2 * 0.45);

	VERTEX.y += wave * ripple_height;
	VERTEX.y += VERTEX.x * wave * 0.08;

	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 q_pos = floor(v_world_pos * pixel_density) / pixel_density;
	float speck = mix(0.90, 1.14, hash3(q_pos * 12.0));
	ALBEDO = clamp(COLOR.rgb * speck * brightness, 0.0, 1.0);
	EMISSION = vec3(0.0);
	ROUGHNESS = 0.82;
	METALLIC = 0.0;
}
"""

@export var lake_seed: int = 806:
	set(v):
		lake_seed = v
		_rebuild()
@export var patch_size: Vector2 = Vector2(18.0, 18.0):
	set(v):
		patch_size = v
		_rebuild()
@export_range(10, 64, 2) var grid_subdivisions: int = 36:
	set(v):
		grid_subdivisions = v
		_rebuild()
@export_range(-0.5, 1.0, 0.05) var water_level: float = 0.0:
	set(v):
		water_level = v
		_rebuild()

@export_group("Depth Distinction")
@export var depth_mode: DepthMode = DepthMode.EDGE_SHALLOW:
	set(v):
		depth_mode = v
		_rebuild()
@export_range(0.05, 0.75, 0.02) var shallow_band_width: float = 0.30:
	set(v):
		shallow_band_width = v
		_rebuild()
@export_range(0.25, 0.95, 0.02) var deep_band_start: float = 0.62:
	set(v):
		deep_band_start = v
		_rebuild()
@export_range(0.0, 1.0, 0.05) var depth_banding: float = 0.45:
	set(v):
		depth_banding = v
		_rebuild()
@export var shallow_color: Color = Color("#439c9e"):
	set(v):
		shallow_color = v
		_rebuild()
@export var mid_color: Color = Color("#236175"):
	set(v):
		mid_color = v
		_rebuild()
@export var deep_color: Color = Color("#112c42"):
	set(v):
		deep_color = v
		_rebuild()

@export_group("Ripples")
@export_range(0.2, 4.0, 0.05) var ripple_speed: float = 1.05:
	set(v):
		ripple_speed = v
		_rebuild()
@export_range(0.0, 0.25, 0.005) var ripple_height: float = 0.045:
	set(v):
		ripple_height = v
		_rebuild()
@export_range(0.2, 2.0, 0.05) var ripple_frequency: float = 0.75:
	set(v):
		ripple_frequency = v
		_rebuild()

@export_group("Water Lilies")
@export_range(0, 140, 1) var lily_count: int = 36:
	set(v):
		lily_count = v
		_rebuild()
@export_range(0.4, 1.0, 0.02) var lily_spread: float = 0.82:
	set(v):
		lily_spread = v
		_rebuild()
@export_range(0.4, 2.5, 0.05) var lily_scale: float = 1.0:
	set(v):
		lily_scale = v
		_rebuild()
@export_range(0.0, 1.0, 0.05) var blossom_chance: float = 0.35:
	set(v):
		blossom_chance = v
		_rebuild()
@export var blossom_color: Color = Color("#f2d2e2"):
	set(v):
		blossom_color = v
		_rebuild()

@export_group("Retro Texel Shading")
@export_range(8.0, 40.0, 1.0) var pixel_density: float = 22.0:
	set(v):
		pixel_density = v
		_rebuild()
@export_range(0.1, 0.7, 0.02) var texture_contrast: float = 0.34:
	set(v):
		texture_contrast = v
		_rebuild()
@export_range(0.6, 2.0, 0.05) var brightness: float = 1.18:
	set(v):
		brightness = v
		_rebuild()

var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for child in get_children():
		if child.name.begins_with("_Gen_"):
			remove_child(child)
			child.queue_free()

	_rng.seed = lake_seed
	_noise.seed = lake_seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.09

	var lake_mesh := _build_lake_mesh()
	var lake_inst := MeshInstance3D.new()
	lake_inst.name = "_Gen_LakeMesh"
	lake_inst.mesh = lake_mesh
	lake_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lake_inst)

	if lily_count > 0:
		_build_water_lilies_multimesh()


func _sample_depth_norm(wx: float, wz: float) -> float:
	var nx: float = absf(wx) / maxf(patch_size.x * 0.5, 0.1)
	var nz: float = absf(wz) / maxf(patch_size.y * 0.5, 0.1)
	var edge_d: float = clampf(maxf(nx, nz), 0.0, 1.0)
	var radial_d: float = clampf(Vector2(wx / maxf(patch_size.x * 0.5, 0.1), wz / maxf(patch_size.y * 0.5, 0.1)).length(), 0.0, 1.0)
	var n_val: float = _noise.get_noise_2d(wx, wz) * 0.5 + 0.5

	match depth_mode:
		DepthMode.EDGE_SHALLOW:
			# 0.0 at edges (shallow), 1.0 toward interior (deep)
			return clampf((1.0 - smoothstep(0.05, 0.85, edge_d)) * 0.82 + n_val * 0.18, 0.0, 1.0)
		DepthMode.CENTER_SHALLOW:
			# 0.0 in center (shallow shoal), 1.0 toward outer ring (deep)
			return clampf(smoothstep(0.15, 0.88, radial_d) * 0.82 + n_val * 0.18, 0.0, 1.0)
		_:
			return clampf(n_val, 0.0, 1.0)


func _build_lake_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var cols: int = grid_subdivisions
	var rows: int = grid_subdivisions
	var step_x: float = patch_size.x / float(cols)
	var step_z: float = patch_size.y / float(rows)
	var start_x: float = -patch_size.x * 0.5
	var start_z: float = -patch_size.y * 0.5

	var grid: Array = []
	for r: int in range(rows + 1):
		var row_pts: Array[Vector3] = []
		var row_depths: Array[float] = []
		for c: int in range(cols + 1):
			var base_x: float = start_x + float(c) * step_x
			var base_z: float = start_z + float(r) * step_z
			var is_border: bool = (r == 0 or r == rows or c == 0 or c == cols)
			var jx: float = 0.0 if is_border else _rng.randf_range(-step_x * 0.20, step_x * 0.20)
			var jz: float = 0.0 if is_border else _rng.randf_range(-step_z * 0.20, step_z * 0.20)
			var wx: float = base_x + jx
			var wz: float = base_z + jz
			row_pts.append(Vector3(wx, water_level, wz))
			row_depths.append(_sample_depth_norm(wx, wz))
		grid.append({"pts": row_pts, "depths": row_depths})

	for r: int in rows:
		for c: int in cols:
			var p00: Vector3 = grid[r]["pts"][c]
			var p10: Vector3 = grid[r]["pts"][c + 1]
			var p11: Vector3 = grid[r + 1]["pts"][c + 1]
			var p01: Vector3 = grid[r + 1]["pts"][c]

			var d00: float = grid[r]["depths"][c]
			var d10: float = grid[r]["depths"][c + 1]
			var d11: float = grid[r + 1]["depths"][c + 1]
			var d01: float = grid[r + 1]["depths"][c]

			var tris: Array
			if (r + c) % 2 == 0:
				tris = [
					[p00, p10, p11, d00, d10, d11],
					[p00, p11, p01, d00, d11, d01],
				]
			else:
				tris = [
					[p00, p10, p01, d00, d10, d01],
					[p10, p11, p01, d10, d11, d01],
				]

			for tri: Array in tris:
				var a: Vector3 = tri[0]
				var b: Vector3 = tri[1]
				var d_pt: Vector3 = tri[2]
				var da: float = tri[3]
				var db: float = tri[4]
				var dd: float = tri[5]

				var n: Vector3 = (d_pt - a).cross(b - a).normalized()
				if n.y < 0.0:
					var tmp := b
					b = d_pt
					d_pt = tmp
					var tmp_d := db
					db = dd
					dd = tmp_d
					n = -n

				var avg_d: float = (da + db + dd) / 3.0
				var col: Color = shallow_color.lerp(mid_color, smoothstep(0.10, 0.55, avg_d)).lerp(deep_color, smoothstep(0.50, 0.90, avg_d))

				var verts: Array[Vector3] = [a, b, d_pt]
				var v_depths: Array[float] = [da, db, dd]
				for k: int in 3:
					st.set_normal(n)
					st.set_color(col)
					st.set_uv(Vector2(v_depths[k], 0.0))
					st.add_vertex(verts[k])

	var mesh := st.commit()
	var shader := Shader.new()
	shader.code = LAKE_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("pixel_density", pixel_density)
	mat.set_shader_parameter("texture_contrast", texture_contrast)
	mat.set_shader_parameter("brightness", brightness)
	mat.set_shader_parameter("ripple_speed", ripple_speed)
	mat.set_shader_parameter("ripple_height", ripple_height)
	mat.set_shader_parameter("ripple_frequency", ripple_frequency)
	mat.set_shader_parameter("shallow_band", shallow_band_width)
	mat.set_shader_parameter("deep_start", deep_band_start)
	mat.set_shader_parameter("depth_banding", depth_banding)
	mat.set_shader_parameter("shallow_tint", shallow_color)
	mat.set_shader_parameter("mid_tint", mid_color)
	mat.set_shader_parameter("deep_tint", deep_color)
	mesh.surface_set_material(0, mat)
	return mesh


func _build_water_lilies_multimesh() -> void:
	var pad_mesh := _create_lily_pad_mesh()
	var mm_pads := MultiMesh.new()
	mm_pads.transform_format = MultiMesh.TRANSFORM_3D
	mm_pads.use_colors = true
	mm_pads.mesh = pad_mesh
	mm_pads.instance_count = lily_count

	var flower_mesh := _create_lily_blossom_mesh()
	var blossom_transforms: Array[Transform3D] = []
	var blossom_colors: Array[Color] = []

	var half_x: float = patch_size.x * 0.5 * lily_spread
	var half_z: float = patch_size.y * 0.5 * lily_spread
	var placed: Array[Vector2] = []

	for i: int in lily_count:
		var pos2 := Vector2.ZERO
		for _attempt: int in 14:
			var cand := Vector2(
				_rng.randf_range(-half_x, half_x),
				_rng.randf_range(-half_z, half_z)
			)
			var clear: bool = true
			for prev: Vector2 in placed:
				if cand.distance_to(prev) < 0.42 * lily_scale:
					clear = false
					break
			if clear or _attempt == 13:
				pos2 = cand
				break
		placed.append(pos2)

		var sc: float = lily_scale * _rng.randf_range(0.75, 1.35)
		var yaw: float = _rng.randf_range(0.0, TAU)
		var basis := Basis.IDENTITY.rotated(Vector3.UP, yaw).scaled(Vector3.ONE * sc)
		var xf := Transform3D(basis, Vector3(pos2.x, water_level + 0.004, pos2.y))
		mm_pads.set_instance_transform(i, xf)

		var pad_col: Color = PAD_DARK.lerp(PAD_GREEN, _rng.randf_range(0.25, 0.85)).lerp(PAD_LIGHT, _rng.randf_range(0.0, 0.35))
		mm_pads.set_instance_color(i, pad_col)

		if _rng.randf() < blossom_chance:
			blossom_transforms.append(xf)
			blossom_colors.append(blossom_color.lerp(FLOWER_CREAM, _rng.randf_range(0.0, 0.45)))

	var mmi_pads := MultiMeshInstance3D.new()
	mmi_pads.name = "_Gen_LilyPads"
	mmi_pads.multimesh = mm_pads
	mmi_pads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi_pads)

	if blossom_transforms.size() > 0:
		var mm_flowers := MultiMesh.new()
		mm_flowers.transform_format = MultiMesh.TRANSFORM_3D
		mm_flowers.use_colors = true
		mm_flowers.mesh = flower_mesh
		mm_flowers.instance_count = blossom_transforms.size()
		for b_i: int in blossom_transforms.size():
			mm_flowers.set_instance_transform(b_i, blossom_transforms[b_i])
			mm_flowers.set_instance_color(b_i, blossom_colors[b_i])

		var mmi_flowers := MultiMeshInstance3D.new()
		mmi_flowers.name = "_Gen_LilyBlossoms"
		mmi_flowers.multimesh = mm_flowers
		mmi_flowers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi_flowers)


func _create_lily_pad_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var radius: float = 0.24
	var segments: int = 8
	var notch_half_angle: float = 0.34
	var center := Vector3(0.0, 0.004, 0.0)

	var start_a: float = notch_half_angle
	var end_a: float = TAU - notch_half_angle

	for s: int in segments:
		var t0: float = float(s) / float(segments)
		var t1: float = float(s + 1) / float(segments)
		var a0: float = lerpf(start_a, end_a, t0)
		var a1: float = lerpf(start_a, end_a, t1)

		var p0 := Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var p1 := Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		var n := Vector3.UP

		for v: Vector3 in [center, p1, p0]:
			st.set_normal(n)
			st.set_color(Color.WHITE)
			st.add_vertex(v)

	var mesh := st.commit()
	var shader := Shader.new()
	shader.code = LILY_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("pixel_density", pixel_density * 1.25)
	mat.set_shader_parameter("brightness", brightness)
	mat.set_shader_parameter("ripple_speed", ripple_speed)
	mat.set_shader_parameter("ripple_height", ripple_height)
	mat.set_shader_parameter("ripple_frequency", ripple_frequency)
	mesh.surface_set_material(0, mat)
	return mesh


func _create_lily_blossom_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var petals: int = 6
	var petal_len: float = 0.095
	var petal_w: float = 0.032
	var petal_h: float = 0.052
	var base_y: float = 0.008

	for p: int in petals:
		var ang: float = (TAU / float(petals)) * float(p)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var side := Vector3(-sin(ang), 0.0, cos(ang)) * petal_w

		var p_root := dir * 0.015 + Vector3(0.0, base_y, 0.0)
		var p_mid := dir * (petal_len * 0.55) + Vector3(0.0, base_y + petal_h * 0.65, 0.0)
		var p_tip := dir * petal_len + Vector3(0.0, base_y + petal_h, 0.0)
		var n := (dir + Vector3(0.0, 0.8, 0.0)).normalized()

		var t_col: Color = Color.WHITE if p % 2 == 0 else Color(0.92, 0.90, 0.98)
		for v: Vector3 in [p_root, p_mid + side, p_mid - side]:
			st.set_normal(n)
			st.set_color(t_col)
			st.add_vertex(v)
		for v: Vector3 in [p_mid - side, p_mid + side, p_tip]:
			st.set_normal(n)
			st.set_color(t_col)
			st.add_vertex(v)

	var c_top := Vector3(0.0, base_y + 0.034, 0.0)
	var c_r: float = 0.022
	for k: int in 4:
		var a0: float = (TAU / 4.0) * float(k)
		var a1: float = (TAU / 4.0) * float(k + 1)
		var v0 := Vector3(cos(a0) * c_r, base_y + 0.008, sin(a0) * c_r)
		var v1 := Vector3(cos(a1) * c_r, base_y + 0.008, sin(a1) * c_r)
		var cn := Vector3(0.0, 1.0, 0.0)
		for v: Vector3 in [c_top, v1, v0]:
			st.set_normal(cn)
			st.set_color(FLOWER_CENTER)
			st.add_vertex(v)

	var mesh := st.commit()
	var shader := Shader.new()
	shader.code = LILY_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("pixel_density", pixel_density * 1.4)
	mat.set_shader_parameter("brightness", brightness)
	mat.set_shader_parameter("ripple_speed", ripple_speed)
	mat.set_shader_parameter("ripple_height", ripple_height)
	mat.set_shader_parameter("ripple_frequency", ripple_frequency)
	mesh.surface_set_material(0, mat)
	return mesh
