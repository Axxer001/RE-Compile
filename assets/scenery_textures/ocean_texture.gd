@tool
class_name OceanTexture
extends Node3D

## ENV_GROUND_OCEAN - Depth-Colored Low-Poly Ocean Texture (Arcadea: The Lost Grimoire, Godot 4)
## Faceted low-poly ocean with depth-based colors, pixel-snapped texel shading,
## and animated wave swells (glistening/sparkle removed).

const SHALLOW_AQUA := Color("#46b5b5")
const MID_TEAL := Color("#257887")
const DEEP_BLUE := Color("#102942")

const OCEAN_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;

uniform float pixel_density = 22.0;
uniform float brightness = 1.18;
uniform float texture_contrast = 0.34;
uniform float wave_speed = 1.25;
uniform float wave_height = 0.14;
uniform float wave_frequency = 0.55;
uniform float shallow_threshold = 0.35;
uniform float deep_threshold = 1.65;
uniform vec3 shallow_tint : source_color = vec3(0.28, 0.76, 0.78);
uniform vec3 deep_tint : source_color = vec3(0.06, 0.16, 0.28);

varying vec3 v_pos;
varying float v_depth;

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
	float base_depth = UV.x;
	float depth_wave_scale = clamp(base_depth / max(shallow_threshold, 0.05), 0.25, 1.15);
	float phase1 = TIME * wave_speed + VERTEX.x * wave_frequency + VERTEX.z * (wave_frequency * 0.8);
	float phase2 = TIME * (wave_speed * 0.78) - VERTEX.x * (wave_frequency * 0.45) + VERTEX.z * (wave_frequency * 1.15);
	float swell = (sin(phase1) * 0.6 + cos(phase2) * 0.4) * 0.5 + 0.5;

	float y_disp = (swell - 0.5) * wave_height * 2.0 * depth_wave_scale;
	VERTEX.y += y_disp;

	v_pos = VERTEX;
	v_depth = max(base_depth - y_disp, 0.0);
}

void fragment() {
	vec3 q_pos = floor(v_pos * pixel_density) / pixel_density;
	float n_coarse = value_noise(q_pos * 1.6 + vec3(TIME * 0.16, 0.0, TIME * 0.12));
	float n_fine = value_noise(q_pos * 4.5 - vec3(TIME * 0.20, 0.0, -TIME * 0.16));
	float tex = n_coarse * 0.62 + n_fine * 0.38;
	float stepped = mix(tex, floor(tex * 5.0) / 5.0, 0.60);
	float tex_shade = mix(1.0 - texture_contrast, 1.0 + texture_contrast * 0.85, stepped);

	float denom = max(deep_threshold - shallow_threshold, 0.05);
	float depth_t = clamp((v_depth - shallow_threshold) / denom, 0.0, 1.0);
	float banded_depth = mix(depth_t, floor(depth_t * 5.0 + 0.25) / 5.0, 0.42);

	vec3 depth_col = mix(shallow_tint, COLOR.rgb, smoothstep(0.0, 0.55, banded_depth));
	depth_col = mix(depth_col, deep_tint, smoothstep(0.45, 1.0, banded_depth));

	ALBEDO = clamp(depth_col * tex_shade * brightness, 0.0, 1.0);
	EMISSION = vec3(0.0);
	ROUGHNESS = 0.90;
	METALLIC = 0.0;
}
"""

@export var ocean_seed: int = 805:
	set(v):
		ocean_seed = v
		_rebuild()
@export var patch_size: Vector2 = Vector2(24.0, 24.0):
	set(v):
		patch_size = v
		_rebuild()
@export_range(12, 64, 2) var grid_subdivisions: int = 36:
	set(v):
		grid_subdivisions = v
		_rebuild()
@export_range(-0.5, 1.0, 0.05) var water_level: float = 0.0:
	set(v):
		water_level = v
		_rebuild()

@export_group("Depth Profile")
@export_range(0.1, 3.0, 0.05) var max_depth: float = 2.2:
	set(v):
		max_depth = v
		_rebuild()
@export_range(0.05, 1.2, 0.05) var shallow_threshold: float = 0.42:
	set(v):
		shallow_threshold = v
		_rebuild()
@export_range(0.4, 3.0, 0.05) var deep_threshold: float = 1.75:
	set(v):
		deep_threshold = v
		_rebuild()
@export_range(0.0, 1.5, 0.05) var seabed_relief: float = 0.65:
	set(v):
		seabed_relief = v
		_rebuild()

@export_group("Depth Colors")
@export var shallow_color: Color = Color("#46b5b5"):
	set(v):
		shallow_color = v
		_rebuild()
@export var mid_color: Color = Color("#257887"):
	set(v):
		mid_color = v
		_rebuild()
@export var deep_color: Color = Color("#102942"):
	set(v):
		deep_color = v
		_rebuild()

@export_group("Waves & Retro Shading")
@export_range(0.2, 4.0, 0.05) var wave_speed: float = 1.25:
	set(v):
		wave_speed = v
		_rebuild()
@export_range(0.01, 0.40, 0.01) var wave_height: float = 0.14:
	set(v):
		wave_height = v
		_rebuild()
@export_range(0.15, 1.5, 0.05) var wave_frequency: float = 0.55:
	set(v):
		wave_frequency = v
		_rebuild()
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

	_rng.seed = ocean_seed
	_noise.seed = ocean_seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.08

	var mesh := _build_ocean_mesh()
	var inst := MeshInstance3D.new()
	inst.name = "_Gen_OceanMesh"
	inst.mesh = mesh
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)


func _build_ocean_mesh() -> ArrayMesh:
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
			var d: float = sample_depth_at(wx, wz)
			row_pts.append(Vector3(wx, water_level, wz))
			row_depths.append(d)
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
				var t_d: float = clampf(avg_d / max(max_depth, 0.1), 0.0, 1.0)
				var base_col: Color = shallow_color.lerp(mid_color, smoothstep(0.05, 0.55, t_d)).lerp(deep_color, smoothstep(0.50, 1.0, t_d))

				var verts: Array[Vector3] = [a, b, d_pt]
				var v_depths: Array[float] = [da, db, dd]
				for k: int in 3:
					st.set_normal(n)
					st.set_color(base_col)
					st.set_uv(Vector2(v_depths[k], 0.0))
					st.add_vertex(verts[k])

	var mesh := st.commit()
	var shader := Shader.new()
	shader.code = OCEAN_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("pixel_density", pixel_density)
	mat.set_shader_parameter("texture_contrast", texture_contrast)
	mat.set_shader_parameter("brightness", brightness)
	mat.set_shader_parameter("wave_speed", wave_speed)
	mat.set_shader_parameter("wave_height", wave_height)
	mat.set_shader_parameter("wave_frequency", wave_frequency)
	mat.set_shader_parameter("shallow_threshold", shallow_threshold)
	mat.set_shader_parameter("deep_threshold", deep_threshold)
	mat.set_shader_parameter("shallow_tint", shallow_color)
	mat.set_shader_parameter("deep_tint", deep_color)
	mesh.surface_set_material(0, mat)
	return mesh


func sample_depth_at(wx: float, wz: float) -> float:
	var norm_z: float = clampf((wz + patch_size.y * 0.5) / patch_size.y, 0.0, 1.0)
	var wave_edge: float = sin(wx * 0.25) * 0.10
	var base_d: float = lerpf(max_depth, shallow_threshold * 0.35, clampf(norm_z + wave_edge, 0.0, 1.0))
	var n_relief: float = _noise.get_noise_2d(wx, wz) * seabed_relief
	return clampf(base_d + n_relief, 0.02, max_depth * 1.35)


func sample_water_height(wx: float, wz: float, t: float = 0.0) -> float:
	var d: float = sample_depth_at(wx, wz)
	var depth_wave_scale: float = clampf(d / max(shallow_threshold, 0.05), 0.25, 1.15)
	var p1: float = t * wave_speed + wx * wave_frequency + wz * (wave_frequency * 0.8)
	var p2: float = t * (wave_speed * 0.78) - wx * (wave_frequency * 0.45) + wz * (wave_frequency * 1.15)
	var swell: float = (sin(p1) * 0.6 + cos(p2) * 0.4) * 0.5 + 0.5
	return water_level + (swell - 0.5) * wave_height * 2.0 * depth_wave_scale
