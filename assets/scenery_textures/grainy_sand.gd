@tool
class_name GrainySand
extends StaticBody3D

## ENV_GROUND_SAND - Low-Poly Grainy Sand Texture (Arcadea: The Lost Grimoire, Godot 4)
## Faceted low-poly sandy terrain with natural regular sand colors, pixel-snapped grain,
## wind ripples, trimesh collision, and optional 3D sand-grain flecks.

const SAND_OCHRE := Color("#a88749")
const SAND_TAN := Color("#c4a260")
const SAND_GOLDEN := Color("#d9ba78")
const SAND_CREAM := Color("#ebd39c")
const SAND_DAMP := Color("#8c6d37")

const SAND_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform float pixel_density = 28.0;
uniform float brightness = 1.18;
uniform float grain_contrast = 0.42;
uniform float ripple_strength = 0.28;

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

	float warp = value_noise(q_pos * 1.35) * 3.8;
	float ripples = sin((q_pos.x * 2.6 + q_pos.z * 1.2) + warp) * 0.5 + 0.5;
	float coarse = value_noise(q_pos * 3.4);
	float fine_grain = hash3(q_pos * 18.0);
	float grit_grain = hash3(q_pos * 33.0);

	float combined = mix(coarse, ripples, ripple_strength) * 0.45
		+ fine_grain * 0.35
		+ grit_grain * 0.20;

	float stepped = mix(combined, floor(combined * 6.0) / 6.0, 0.58);
	float shade = mix(1.0 - grain_contrast, 1.0 + grain_contrast * 0.90, stepped);

	ALBEDO = clamp(COLOR.rgb * shade * brightness, 0.0, 1.0);
	ROUGHNESS = 0.96;
	METALLIC = 0.0;
}
"""

@export var sand_seed: int = 803:
	set(v):
		sand_seed = v
		_rebuild()
@export var patch_size: Vector2 = Vector2(16.0, 16.0):
	set(v):
		patch_size = v
		_rebuild()
@export_range(8, 56, 2) var grid_subdivisions: int = 30:
	set(v):
		grid_subdivisions = v
		_rebuild()
@export_range(0.0, 2.0, 0.05) var dune_height: float = 0.26:
	set(v):
		dune_height = v
		_rebuild()
@export var seamless_edges: bool = true:
	set(v):
		seamless_edges = v
		_rebuild()

@export_group("3D Sand Grains")
@export_range(0, 1500, 10) var grain_count: int = 480:
	set(v):
		grain_count = v
		_rebuild()
@export_range(0.4, 2.5, 0.05) var grain_scale: float = 1.0:
	set(v):
		grain_scale = v
		_rebuild()

@export_group("Grainy Texel Shading")
@export_range(10.0, 48.0, 1.0) var pixel_density: float = 28.0:
	set(v):
		pixel_density = v
		_rebuild()
@export_range(0.1, 0.8, 0.02) var grain_contrast: float = 0.42:
	set(v):
		grain_contrast = v
		_rebuild()
@export_range(0.0, 1.0, 0.02) var ripple_strength: float = 0.28:
	set(v):
		ripple_strength = v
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

	_rng.seed = sand_seed
	_noise.seed = sand_seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.14

	var sand_mesh := _build_sand_mesh()
	var sand_inst := MeshInstance3D.new()
	sand_inst.name = "_Gen_GrainySandMesh"
	sand_inst.mesh = sand_mesh
	sand_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sand_inst)

	var faces := sand_mesh.get_faces()
	if faces.size() > 0:
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		var col := CollisionShape3D.new()
		col.name = "_Gen_SandCollider"
		col.shape = shape
		add_child(col)

	if grain_count > 0:
		_build_sand_grains_multimesh()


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
			var wy: float = sample_height_at(wx, wz)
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
	mat.set_shader_parameter("ripple_strength", ripple_strength)
	mat.set_shader_parameter("brightness", brightness)
	mesh.surface_set_material(0, mat)
	return mesh


func _build_sand_grains_multimesh() -> void:
	var grain_mesh := _create_grain_mesh()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = grain_mesh
	mm.instance_count = grain_count

	var half_x: float = patch_size.x * 0.485
	var half_z: float = patch_size.y * 0.485

	for i: int in grain_count:
		var wx: float = _rng.randf_range(-half_x, half_x)
		var wz: float = _rng.randf_range(-half_z, half_z)
		var wy: float = sample_height_at(wx, wz)

		var sc_x: float = grain_scale * _rng.randf_range(0.65, 1.45)
		var sc_y: float = grain_scale * _rng.randf_range(0.45, 0.95)
		var sc_z: float = grain_scale * _rng.randf_range(0.65, 1.45)
		var basis := Basis.IDENTITY.rotated(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(sc_x, sc_y, sc_z))

		mm.set_instance_transform(i, Transform3D(basis, Vector3(wx, wy - 0.004 * sc_y, wz)))

		var tone: float = _rng.randf()
		var g_col: Color = SAND_OCHRE.lerp(SAND_CREAM, tone)
		mm.set_instance_color(i, g_col)

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "_Gen_SandGrains"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _create_grain_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var r: float = 0.018
	var top := Vector3(0.0, r * 0.75, 0.0)
	var bot := Vector3(0.0, -r * 0.50, 0.0)
	var ring: Array[Vector3] = [
		Vector3( r * 1.15, 0.0,  0.0),
		Vector3( 0.0,       0.0,  r * 0.90),
		Vector3(-r * 1.05, 0.0,  0.0),
		Vector3( 0.0,       0.0, -r * 0.95),
	]

	for i: int in 4:
		var j: int = (i + 1) % 4
		var n_top := (ring[i] - top).cross(ring[j] - top).normalized()
		if n_top.dot((top + ring[i] + ring[j]) / 3.0) < 0.0:
			n_top = -n_top
		for v: Vector3 in [top, ring[i], ring[j]]:
			st.set_normal(n_top)
			st.set_color(Color.WHITE)
			st.add_vertex(v)

		var n_bot := (ring[j] - bot).cross(ring[i] - bot).normalized()
		if n_bot.dot((bot + ring[j] + ring[i]) / 3.0) < 0.0:
			n_bot = -n_bot
		for v: Vector3 in [bot, ring[j], ring[i]]:
			st.set_normal(n_bot)
			st.set_color(Color.WHITE)
			st.add_vertex(v)

	var mesh := st.commit()
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode diffuse_toon, specular_disabled;
uniform float brightness = 1.20;
void fragment() {
	ALBEDO = clamp(COLOR.rgb * brightness, 0.0, 1.0);
	ROUGHNESS = 0.95;
	METALLIC = 0.0;
}
"""
	mat.shader = sh
	mat.set_shader_parameter("brightness", brightness)
	mesh.surface_set_material(0, mat)
	return mesh


func sample_height_at(wx: float, wz: float) -> float:
	if dune_height <= 0.001:
		return 0.0
	var h: float = (_noise.get_noise_2d(wx, wz) + _noise.get_noise_2d(wx * 2.6 + 27.0, wz * 2.6 - 14.0) * 0.30) * dune_height
	if seamless_edges:
		var edge_x: float = 1.0 - smoothstep(patch_size.x * 0.36, patch_size.x * 0.50, absf(wx))
		var edge_z: float = 1.0 - smoothstep(patch_size.y * 0.36, patch_size.y * 0.50, absf(wz))
		h *= edge_x * edge_z
	return h


func _sample_sand_color(pos: Vector3, normal: Vector3) -> Color:
	var n1: float = _noise.get_noise_2d(pos.x * 2.5 + 11.0, pos.z * 2.5 - 17.0) * 0.5 + 0.5
	var n2: float = _noise.get_noise_2d(pos.x * 8.0 - 7.0, pos.z * 8.0 + 13.0) * 0.5 + 0.5
	var blend: float = clampf(n1 * 0.68 + n2 * 0.32, 0.0, 1.0)

	var col: Color = SAND_OCHRE.lerp(SAND_TAN, smoothstep(0.15, 0.48, blend))
	col = col.lerp(SAND_GOLDEN, smoothstep(0.45, 0.78, blend))
	col = col.lerp(SAND_CREAM, smoothstep(0.75, 0.98, blend) * 0.75)

	if pos.y < -dune_height * 0.40:
		col = col.lerp(SAND_DAMP, 0.35)

	var slope_shade: float = clampf(normal.y, 0.80, 1.08)
	return col * slope_shade
