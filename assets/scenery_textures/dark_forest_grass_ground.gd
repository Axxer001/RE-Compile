@tool
class_name DarkForestGrassGround
extends StaticBody3D

## ENV_GROUND_02 - Crisp Low-Poly Green Ground with 3D Grass (Arcadea: The Lost Grimoire, Godot 4)
## Faceted Forest Green & Moss turf with pixel-snapped texel shading, trimesh collision,
## and wind-swaying 3D low-poly grass tufts via MultiMeshInstance3D.

const FOREST_GREEN := Color("#224225")
const DEEP_TURF := Color("#1a331d")
const MOSS_GREEN := Color("#486b33")
const SUNLIT_MOSS := Color("#5d8743")
const SOIL_UNDERTONE := Color("#2a241b")

const GROUND_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform float pixel_density = 18.0;
uniform float brightness = 1.20;
uniform float texture_contrast = 0.36;

varying vec3 v_pos;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.11, 0.23, 0.37));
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
	// Crisp pixel-snapped 3D ground texel grain
	vec3 q_pos = floor(v_pos * pixel_density) / pixel_density;
	float coarse = value_noise(q_pos * 1.8);
	float mid = value_noise(q_pos * 4.6);
	float grit = hash3(q_pos * 13.0);

	float grain = coarse * 0.48 + mid * 0.36 + grit * 0.16;
	float stepped = mix(grain, floor(grain * 6.0) / 6.0, 0.65);
	float tex_shade = mix(1.0 - texture_contrast, 1.0 + texture_contrast * 0.85, stepped);

	ALBEDO = clamp(COLOR.rgb * tex_shade * brightness, 0.0, 1.0);
	ROUGHNESS = 0.96;
	METALLIC = 0.0;
}
"""

const GRASS_BLADE_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;

uniform float pixel_density = 24.0;
uniform float brightness = 1.24;
uniform float sway_speed = 1.5;
uniform float sway_strength = 0.045;

varying vec3 v_world_pos;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.17, 0.31, 0.43));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void vertex() {
	// UV.y = 0 at root (anchored to ground), 1 at blade tip
	float w = UV.y * UV.y;
	vec3 world_origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	VERTEX.x += sin(TIME * sway_speed + world_origin.x * 1.4 + world_origin.z * 1.1) * w * sway_strength;
	VERTEX.z += cos(TIME * sway_speed * 0.85 + world_origin.z * 1.4) * w * sway_strength * 0.75;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 q_pos = floor(v_world_pos * pixel_density) / pixel_density;
	float speck = mix(0.88, 1.16, hash3(q_pos * 9.0));
	ALBEDO = clamp(COLOR.rgb * speck * brightness, 0.0, 1.0);
	ROUGHNESS = 0.90;
	METALLIC = 0.0;
}
"""

@export var ground_seed: int = 802:
	set(v):
		ground_seed = v
		_rebuild()
@export var patch_size: Vector2 = Vector2(16.0, 16.0):
	set(v):
		patch_size = v
		_rebuild()
@export_range(8, 48, 2) var grid_subdivisions: int = 24:
	set(v):
		grid_subdivisions = v
		_rebuild()
@export_range(0.0, 2.0, 0.05) var undulation_height: float = 0.32:
	set(v):
		undulation_height = v
		_rebuild()
@export var seamless_edges: bool = true:
	set(v):
		seamless_edges = v
		_rebuild()

@export_group("3D Grass Tufts")
@export_range(0, 1200, 10) var grass_tuft_count: int = 340:
	set(v):
		grass_tuft_count = v
		_rebuild()
@export_range(0.5, 2.2, 0.05) var grass_scale: float = 1.0:
	set(v):
		grass_scale = v
		_rebuild()
@export_range(0.0, 3.0, 0.1) var sway_speed: float = 1.5:
	set(v):
		sway_speed = v
		_rebuild()
@export_range(0.0, 0.12, 0.005) var sway_strength: float = 0.045:
	set(v):
		sway_strength = v
		_rebuild()

@export_group("Crisp Texel Shading")
@export_range(8.0, 36.0, 1.0) var pixel_density: float = 18.0:
	set(v):
		pixel_density = v
		_rebuild()
@export_range(0.1, 0.6, 0.02) var texture_contrast: float = 0.36:
	set(v):
		texture_contrast = v
		_rebuild()
@export_range(0.6, 2.0, 0.05) var brightness: float = 1.20:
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

	_rng.seed = ground_seed
	_noise.seed = ground_seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.12

	# 1. Build crisp low-poly green ground mesh
	var ground_mesh := _build_ground_mesh()
	var ground_inst := MeshInstance3D.new()
	ground_inst.name = "_Gen_GreenGroundMesh"
	ground_inst.mesh = ground_mesh
	ground_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground_inst)

	# 2. Trimesh collision for clean character & prop grounding
	var faces := ground_mesh.get_faces()
	if faces.size() > 0:
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		var col := CollisionShape3D.new()
		col.name = "_Gen_GreenGroundCollider"
		col.shape = shape
		add_child(col)

	# 3. Populate surface-anchored 3D low-poly grass tufts
	if grass_tuft_count > 0:
		_build_grass_multimesh()


func _build_ground_mesh() -> ArrayMesh:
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
			var jx: float = 0.0 if is_border else _rng.randf_range(-step_x * 0.24, step_x * 0.24)
			var jz: float = 0.0 if is_border else _rng.randf_range(-step_z * 0.24, step_z * 0.24)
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
				var col: Color = _sample_turf_color(cent, n)
				for v: Vector3 in [a, b, d]:
					st.set_normal(n)
					st.set_color(col)
					st.add_vertex(v)

	var mesh := st.commit()
	var shader := Shader.new()
	shader.code = GROUND_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("pixel_density", pixel_density)
	mat.set_shader_parameter("texture_contrast", texture_contrast)
	mat.set_shader_parameter("brightness", brightness)
	mesh.surface_set_material(0, mat)
	return mesh


func _build_grass_multimesh() -> void:
	var tuft_mesh := _create_grass_tuft_mesh()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = tuft_mesh
	mm.instance_count = grass_tuft_count

	var half_x: float = patch_size.x * 0.485
	var half_z: float = patch_size.y * 0.485

	for i: int in grass_tuft_count:
		var wx: float = _rng.randf_range(-half_x, half_x)
		var wz: float = _rng.randf_range(-half_z, half_z)
		var wy: float = sample_height_at(wx, wz)
		var n: Vector3 = _sample_normal_at(wx, wz)

		var up_v: Vector3 = Vector3.UP.lerp(n, 0.55).normalized()
		var ref_x: Vector3 = Vector3.RIGHT if absf(up_v.dot(Vector3.RIGHT)) < 0.92 else Vector3.FORWARD
		var side_v: Vector3 = up_v.cross(ref_x).normalized()
		var fwd_v: Vector3 = side_v.cross(up_v).normalized()

		var basis := Basis(side_v, up_v, fwd_v).rotated(up_v, _rng.randf_range(0.0, TAU))
		var sc_xz: float = grass_scale * _rng.randf_range(0.78, 1.32)
		var sc_y: float = grass_scale * _rng.randf_range(0.75, 1.38)
		basis = basis.scaled(Vector3(sc_xz, sc_y, sc_xz))

		# Sink root 0.015 units into turf so blades never float on sloped facets
		mm.set_instance_transform(i, Transform3D(basis, Vector3(wx, wy - 0.015, wz)))

		var tone: float = _rng.randf()
		var tint: Color = Color(0.85, 0.95, 0.85).lerp(Color(1.12, 1.15, 0.95), tone)
		mm.set_instance_color(i, tint)

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "_Gen_3DGrassTufts"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## Builds a single 5-blade V-ridged 3D low-poly grass tuft mesh.
func _create_grass_tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var blades: Array[Dictionary] = [
		{"ang": 0.15, "h": 0.24, "w": 0.026, "lean": 0.08, "tone": 0.85},
		{"ang": 1.40, "h": 0.19, "w": 0.024, "lean": 0.10, "tone": 0.65},
		{"ang": 2.65, "h": 0.22, "w": 0.025, "lean": 0.09, "tone": 0.78},
		{"ang": 3.95, "h": 0.17, "w": 0.022, "lean": 0.11, "tone": 0.55},
		{"ang": 5.10, "h": 0.20, "w": 0.024, "lean": 0.08, "tone": 0.72},
	]

	for b: Dictionary in blades:
		var ang: float = b["ang"]
		var h: float = b["h"]
		var hw: float = b["w"]
		var lean: float = b["lean"]
		var tone: float = b["tone"]

		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var side := Vector3(-sin(ang), 0.0, cos(ang)) * hw

		var p_root := dir * 0.015
		var p_mid := dir * (lean * 0.45) + Vector3(0.0, h * 0.54, 0.0)
		var p_tip := dir * lean + Vector3(0.0, h, 0.0)
		var ridge := p_mid - dir * 0.012
		var n_front := (dir + Vector3(0.0, 0.35, 0.0)).normalized()

		var col_base := DEEP_TURF.lerp(FOREST_GREEN, 0.65)
		var col_mid := FOREST_GREEN.lerp(MOSS_GREEN, tone)
		var col_tip := MOSS_GREEN.lerp(SUNLIT_MOSS, tone)

		var tris: Array = [
			[p_root, p_mid - side, ridge, col_base, col_mid, col_mid],
			[p_root, ridge, p_mid + side, col_base, col_mid, col_mid.darkened(0.08)],
			[p_mid - side, p_tip, ridge, col_mid, col_tip, col_mid],
			[ridge, p_tip, p_mid + side, col_mid, col_tip.darkened(0.06), col_mid.darkened(0.08)],
		]
		var uvs: Array = [
			[Vector2(0.0, 0.0), Vector2(0.0, 0.55), Vector2(0.5, 0.55)],
			[Vector2(0.0, 0.0), Vector2(0.5, 0.55), Vector2(1.0, 0.55)],
			[Vector2(0.0, 0.55), Vector2(0.5, 1.0), Vector2(0.5, 0.55)],
			[Vector2(0.5, 0.55), Vector2(0.5, 1.0), Vector2(1.0, 0.55)],
		]

		for t_i: int in tris.size():
			var tri: Array = tris[t_i]
			var uv_tri: Array = uvs[t_i]
			for k: int in 3:
				st.set_normal(n_front)
				st.set_color(tri[3 + k])
				st.set_uv(uv_tri[k])
				st.add_vertex(tri[k])

	var mesh := st.commit()
	var shader := Shader.new()
	shader.code = GRASS_BLADE_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("pixel_density", pixel_density * 1.3)
	mat.set_shader_parameter("brightness", brightness)
	mat.set_shader_parameter("sway_speed", sway_speed)
	mat.set_shader_parameter("sway_strength", sway_strength)
	mesh.surface_set_material(0, mat)
	return mesh


## Public height query so trees, boulders, logs, and flowers snap cleanly onto this ground.
func sample_height_at(wx: float, wz: float) -> float:
	if undulation_height <= 0.001:
		return 0.0
	var h: float = (_noise.get_noise_2d(wx, wz) + _noise.get_noise_2d(wx * 2.5 + 31.0, wz * 2.5 - 19.0) * 0.35) * undulation_height
	if seamless_edges:
		var edge_x: float = 1.0 - smoothstep(patch_size.x * 0.36, patch_size.x * 0.50, absf(wx))
		var edge_z: float = 1.0 - smoothstep(patch_size.y * 0.36, patch_size.y * 0.50, absf(wz))
		h *= edge_x * edge_z
	return h


func _sample_normal_at(wx: float, wz: float) -> Vector3:
	var eps: float = 0.15
	var h_l: float = sample_height_at(wx - eps, wz)
	var h_r: float = sample_height_at(wx + eps, wz)
	var h_d: float = sample_height_at(wx, wz - eps)
	var h_u: float = sample_height_at(wx, wz + eps)
	return Vector3(h_l - h_r, 2.0 * eps, h_d - h_u).normalized()


func _sample_turf_color(pos: Vector3, normal: Vector3) -> Color:
	var n1: float = _noise.get_noise_2d(pos.x * 2.8 + 14.0, pos.z * 2.8 - 22.0) * 0.5 + 0.5
	var n2: float = _noise.get_noise_2d(pos.x * 7.5 - 9.0, pos.z * 7.5 + 17.0) * 0.5 + 0.5
	var blend: float = clampf(n1 * 0.72 + n2 * 0.28, 0.0, 1.0)

	var col: Color = DEEP_TURF.lerp(FOREST_GREEN, smoothstep(0.15, 0.52, blend))
	col = col.lerp(MOSS_GREEN, smoothstep(0.50, 0.82, blend))
	col = col.lerp(SUNLIT_MOSS, smoothstep(0.80, 0.98, blend) * 0.65)

	# Subtle earthy forest soil undertone in small dips
	if pos.y < -undulation_height * 0.35:
		col = col.lerp(SOIL_UNDERTONE, 0.35)

	# Crisp facet shading boost from triangle slope
	var slope_shade: float = clampf(normal.y, 0.75, 1.08)
	return col * slope_shade
