@tool
class_name Seashore
extends StaticBody3D

## ENV_GROUND_SEASHORE - Low-Poly Seashore & Animated Washing Seawater (Arcadea: The Lost Grimoire, Godot 4)
## Faceted sandy shoreline transitioning into wet sand with an animated low-poly seawater mesh
## that washes up and recedes onto the shore with stepped retro foam.

const SAND_DRY_LIGHT := Color("#ebd39c")
const SAND_DRY_MID := Color("#d4b475")
const SAND_DRY_TAN := Color("#bd9b5b")
const SAND_WET := Color("#785b2e")
const SAND_DEEP_WET := Color("#57401e")

const WATER_DEEP := Color("#1c5863")
const WATER_MID := Color("#2a7c87")
const WATER_SHALLOW := Color("#46a8ad")
const FOAM_COLOR := Color("#d9f7f5")

const SAND_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform float pixel_density = 26.0;
uniform float brightness = 1.18;
uniform float grain_contrast = 0.40;
uniform float water_level = 0.0;
uniform float wet_band = 0.14;
uniform float tide_surge = 0.05;
uniform float tide_speed = 1.15;

varying vec3 v_pos;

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
	v_pos = VERTEX;
}

void fragment() {
	vec3 q_pos = floor(v_pos * pixel_density) / pixel_density;

	float ripple = sin((q_pos.x * 2.2 + q_pos.z * 1.4) + value_noise(q_pos * 1.5) * 3.0) * 0.5 + 0.5;
	float coarse = value_noise(q_pos * 3.2);
	float fine_grain = hash3(q_pos * 17.0);
	float micro_grain = hash3(q_pos * 31.0);

	float grain = ripple * 0.22 + coarse * 0.28 + fine_grain * 0.30 + micro_grain * 0.20;
	float stepped = mix(grain, floor(grain * 6.0) / 6.0, 0.55);
	float shade = mix(1.0 - grain_contrast, 1.0 + grain_contrast * 0.88, stepped);

	// Dynamic high-water wash line that moves slightly with the incoming/receding tide
	float wash_line = water_level + sin(TIME * tide_speed + q_pos.x * 0.45) * tide_surge;
	float above_wet = smoothstep(wash_line, wash_line + wet_band, v_pos.y);

	vec3 wet_col = COLOR.rgb * 0.56;
	vec3 col = mix(wet_col, COLOR.rgb, above_wet) * shade * brightness;

	ALBEDO = clamp(col, 0.0, 1.0);
	ROUGHNESS = mix(0.28, 0.96, above_wet);
	METALLIC = 0.0;
}
"""

const WATER_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;

uniform float pixel_density = 22.0;
uniform float brightness = 1.20;
uniform float wave_speed = 1.35;
uniform float wave_height = 0.065;
uniform float wash_reach = 0.22;
uniform float foam_thickness = 0.045;
uniform vec3 shallow_col : source_color = vec3(0.28, 0.68, 0.70);
uniform vec3 foam_col : source_color = vec3(0.85, 0.97, 0.96);
uniform float foam_emission = 0.55;

varying vec3 v_pos;
varying float v_crest;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.17, 0.31, 0.43));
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
	// Swell and wash-up motion along Z toward the shore
	float phase = TIME * wave_speed - VERTEX.z * 1.15 + sin(VERTEX.x * 0.65) * 0.8;
	float swell = sin(phase) * 0.5 + 0.5;

	// Push water slightly up the beach slope as each wave crests
	float wash_z = (swell - 0.35) * wash_reach;
	VERTEX.z += wash_z;
	VERTEX.y += (swell - 0.5) * wave_height * 2.0;

	v_pos = VERTEX;
	v_crest = swell;
}

void fragment() {
	vec3 q_pos = floor(v_pos * pixel_density) / pixel_density;
	float n = value_noise(q_pos * 2.4 + vec3(TIME * 0.25, 0.0, -TIME * 0.45));
	float q_n = mix(n, floor(n * 5.0) / 5.0, 0.60);
	float tex_shade = mix(0.84, 1.22, q_n);

	// Blend toward shallow teal near the shore edge (higher Z)
	float shore_t = clamp((v_pos.z + 2.0) / 8.0, 0.0, 1.0);
	vec3 base_water = mix(COLOR.rgb, shallow_col, shore_t * 0.65) * tex_shade * brightness;

	// Stepped foam band where wave crest surges onto the shore
	float foam_wave = smoothstep(0.62, 0.88, v_crest + (q_n - 0.5) * 0.25);
	float foam_edge = smoothstep(1.0 - foam_thickness, 1.0, shore_t) * 0.65;
	float foam_mask = clamp(max(foam_wave * 0.85, foam_edge), 0.0, 1.0);
	float foam_step = floor(foam_mask * 3.0 + 0.35) / 3.0;

	vec3 final_col = mix(base_water, foam_col * brightness, clamp(foam_step, 0.0, 1.0));
	ALBEDO = clamp(final_col, 0.0, 1.0);
	EMISSION = foam_col * clamp(foam_step, 0.0, 1.0) * foam_emission;
	ROUGHNESS = 0.22;
	METALLIC = 0.05;
}
"""

@export var shore_seed: int = 804:
	set(v):
		shore_seed = v
		_rebuild()
@export var patch_size: Vector2 = Vector2(18.0, 16.0):
	set(v):
		patch_size = v
		_rebuild()
@export_range(10, 64, 2) var grid_subdivisions: int = 34:
	set(v):
		grid_subdivisions = v
		_rebuild()

@export_group("Shore Slope & Tide")
@export_range(0.05, 1.5, 0.05) var shore_slope_rise: float = 0.72:
	set(v):
		shore_slope_rise = v
		_rebuild()
@export_range(0.0, 0.8, 0.02) var dune_undulation: float = 0.16:
	set(v):
		dune_undulation = v
		_rebuild()
@export_range(-0.3, 0.5, 0.02) var water_level: float = 0.04:
	set(v):
		water_level = v
		_rebuild()
@export_range(0.02, 0.4, 0.02) var wet_band_width: float = 0.14:
	set(v):
		wet_band_width = v
		_rebuild()

@export_group("Animated Seawater")
@export_range(0.2, 4.0, 0.05) var wave_speed: float = 1.35:
	set(v):
		wave_speed = v
		_rebuild()
@export_range(0.01, 0.25, 0.005) var wave_height: float = 0.065:
	set(v):
		wave_height = v
		_rebuild()
@export_range(0.0, 0.6, 0.02) var wash_reach: float = 0.22:
	set(v):
		wash_reach = v
		_rebuild()
@export_range(0.0, 2.0, 0.05) var foam_emission: float = 0.55:
	set(v):
		foam_emission = v
		_rebuild()

@export_group("Retro Texel Shading")
@export_range(10.0, 44.0, 1.0) var pixel_density: float = 26.0:
	set(v):
		pixel_density = v
		_rebuild()
@export_range(0.1, 0.75, 0.02) var grain_contrast: float = 0.40:
	set(v):
		grain_contrast = v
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

	_rng.seed = shore_seed
	_noise.seed = shore_seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.12

	# 1. Sandy beach & submerged seabed mesh
	var sand_mesh := _build_sand_mesh()
	var sand_inst := MeshInstance3D.new()
	sand_inst.name = "_Gen_ShoreSandMesh"
	sand_inst.mesh = sand_mesh
	sand_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sand_inst)

	# 2. Trimesh collision on the sand/seabed surface
	var faces := sand_mesh.get_faces()
	if faces.size() > 0:
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		var col := CollisionShape3D.new()
		col.name = "_Gen_ShoreCollider"
		col.shape = shape
		add_child(col)

	# 3. Animated low-poly seawater surface washing onto the shore
	var water_mesh := _build_water_mesh()
	var water_inst := MeshInstance3D.new()
	water_inst.name = "_Gen_SeawaterMesh"
	water_inst.mesh = water_mesh
	water_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water_inst)


func _build_sand_mesh() -> ArrayMesh:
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
		for c: int in range(cols + 1):
			var base_x: float = start_x + float(c) * step_x
			var base_z: float = start_z + float(r) * step_z
			var is_border: bool = (r == 0 or r == rows or c == 0 or c == cols)
			var jx: float = 0.0 if is_border else _rng.randf_range(-step_x * 0.22, step_x * 0.22)
			var jz: float = 0.0 if is_border else _rng.randf_range(-step_z * 0.22, step_z * 0.22)
			var wx: float = base_x + jx
			var wz: float = base_z + jz
			var wy: float = sample_shore_height(wx, wz)
			row_pts.append(Vector3(wx, wy, wz))
		grid.append(row_pts)

	for r: int in rows:
		for c: int in cols:
			var p00: Vector3 = grid[r][c]
			var p10: Vector3 = grid[r][c + 1]
			var p11: Vector3 = grid[r + 1][c + 1]
			var p01: Vector3 = grid[r + 1][c]

			var tris: Array = [[p00, p10, p11], [p00, p11, p01]] if (r + c) % 2 == 0 else [[p00, p10, p01], [p10, p11, p01]]

			for tri: Array in tris:
				var a: Vector3 = tri[0]
				var b: Vector3 = tri[1]
				var d: Vector3 = tri[2]
				var n: Vector3 = (d - a).cross(b - a).normalized()
				if n.y < 0.0:
					var tmp := b
					b = d
					d = tmp
					n = -n

				var cent: Vector3 = (a + b + d) / 3.0
				var col: Color = _sample_sand_color(cent, n)
				for v: Vector3 in [a, b, d]:
					st.set_normal(n)
					st.set_color(col)
					st.add_vertex(v)

	var mesh := st.commit()
	var shader := Shader.new()
	shader.code = SAND_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("pixel_density", pixel_density)
	mat.set_shader_parameter("grain_contrast", grain_contrast)
	mat.set_shader_parameter("brightness", brightness)
	mat.set_shader_parameter("water_level", water_level)
	mat.set_shader_parameter("wet_band", wet_band_width)
	mat.set_shader_parameter("tide_speed", wave_speed * 0.85)
	mesh.surface_set_material(0, mat)
	return mesh


func _build_water_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var cols: int = grid_subdivisions
	var rows: int = maxi(grid_subdivisions / 2, 12)
	var step_x: float = patch_size.x / float(cols)
	# Water covers the sea side (-Z) and washes up past water_level toward +Z
	var sea_start_z: float = -patch_size.y * 0.5
	var sea_end_z: float = patch_size.y * 0.14
	var step_z: float = (sea_end_z - sea_start_z) / float(rows)
	var start_x: float = -patch_size.x * 0.5

	var grid: Array = []
	for r: int in range(rows + 1):
		var row_pts: Array[Vector3] = []
		for c: int in range(cols + 1):
			var wx: float = start_x + float(c) * step_x
			var wz: float = sea_start_z + float(r) * step_z
			row_pts.append(Vector3(wx, water_level, wz))
		grid.append(row_pts)

	for r: int in rows:
		for c: int in cols:
			var p00: Vector3 = grid[r][c]
			var p10: Vector3 = grid[r][c + 1]
			var p11: Vector3 = grid[r + 1][c + 1]
			var p01: Vector3 = grid[r + 1][c]

			var tris: Array = [[p00, p10, p11], [p00, p11, p01]] if (r + c) % 2 == 0 else [[p00, p10, p01], [p10, p11, p01]]

			for tri: Array in tris:
				var a: Vector3 = tri[0]
				var b: Vector3 = tri[1]
				var d: Vector3 = tri[2]
				var n: Vector3 = (d - a).cross(b - a).normalized()
				if n.y < 0.0:
					var tmp := b
					b = d
					d = tmp
					n = -n

				var depth_t: float = clampf(inverse_lerp(sea_start_z, sea_end_z, (a.z + b.z + d.z) / 3.0), 0.0, 1.0)
				var w_col: Color = WATER_DEEP.lerp(WATER_MID, smoothstep(0.0, 0.7, depth_t)).lerp(WATER_SHALLOW, smoothstep(0.65, 1.0, depth_t))

				for v: Vector3 in [a, b, d]:
					st.set_normal(n)
					st.set_color(w_col)
					st.add_vertex(v)

	var mesh := st.commit()
	var shader := Shader.new()
	shader.code = WATER_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("pixel_density", pixel_density * 0.85)
	mat.set_shader_parameter("brightness", brightness)
	mat.set_shader_parameter("wave_speed", wave_speed)
	mat.set_shader_parameter("wave_height", wave_height)
	mat.set_shader_parameter("wash_reach", wash_reach)
	mat.set_shader_parameter("foam_emission", foam_emission)
	mesh.surface_set_material(0, mat)
	return mesh


## Returns the sandy beach / seabed height at world-local (wx, wz).
## Sea is toward -Z and the sandy shore rises toward +Z.
func sample_shore_height(wx: float, wz: float) -> float:
	var norm_z: float = clampf((wz + patch_size.y * 0.5) / patch_size.y, 0.0, 1.0)
	var curve_z: float = sin(wx * 0.22) * 0.85
	var slope_t: float = clampf(norm_z + curve_z / maxf(patch_size.y, 1.0), 0.0, 1.0)
	var base_slope: float = lerpf(-shore_slope_rise * 0.45, shore_slope_rise, pow(slope_t, 1.15)) + water_level
	var n_h: float = (_noise.get_noise_2d(wx, wz) + _noise.get_noise_2d(wx * 2.5 + 19.0, wz * 2.5 - 11.0) * 0.30) * dune_undulation
	return base_slope + n_h


func _sample_sand_color(pos: Vector3, normal: Vector3) -> Color:
	var n1: float = _noise.get_noise_2d(pos.x * 2.5 + 11.0, pos.z * 2.5 - 17.0) * 0.5 + 0.5
	var n2: float = _noise.get_noise_2d(pos.x * 8.0 - 7.0, pos.z * 8.0 + 13.0) * 0.5 + 0.5
	var blend: float = clampf(n1 * 0.68 + n2 * 0.32, 0.0, 1.0)

	var col: Color = SAND_DRY_TAN.lerp(SAND_DRY_MID, smoothstep(0.18, 0.55, blend))
	col = col.lerp(SAND_DRY_LIGHT, smoothstep(0.55, 0.92, blend) * 0.80)

	var slope_shade: float = clampf(normal.y, 0.80, 1.08)
	return col * slope_shade
