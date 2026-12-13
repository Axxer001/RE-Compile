@tool
class_name DirtRoadPath
extends StaticBody3D

## ENV_GROUND_PATH - Low-Poly Winding Dirt Road Path (Arcadea: The Lost Grimoire, Godot 4)
## Faceted low-poly packed-earth path with pixel-snapped retro texel shading,
## trimesh collision, and optional 3D shoulder grass tufts.

const DIRT_DARK := Color("#423326")
const DIRT_MID := Color("#5e4a38")
const DIRT_LIGHT := Color("#785f48")
const SHOULDER_TURF := Color("#394d2c")

const ROAD_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform float pixel_density = 22.0;
uniform float brightness = 1.18;
uniform float texture_contrast = 0.36;
uniform float rut_strength = 0.25;

varying vec3 v_pos;
varying float v_edge_t;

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
	// UV.x encodes normalized distance from path center (0 = center, 1 = outer edge)
	v_edge_t = UV.x;
}

void fragment() {
	vec3 q_pos = floor(v_pos * pixel_density) / pixel_density;
	float coarse = value_noise(q_pos * 2.2);
	float fine = value_noise(q_pos * 6.5);
	float grit = hash3(q_pos * 15.0);

	// Subtle worn ruts along the left/right lanes of the road
	float lane = abs(abs(v_edge_t) - 0.38);
	float rut = (1.0 - smoothstep(0.04, 0.18, lane)) * rut_strength;

	float tex = coarse * 0.45 + fine * 0.35 + grit * 0.20 - rut;
	float stepped = mix(tex, floor(tex * 6.0) / 6.0, 0.58);
	float shade = mix(1.0 - texture_contrast, 1.0 + texture_contrast * 0.88, stepped);

	ALBEDO = clamp(COLOR.rgb * shade * brightness, 0.0, 1.0);
	EMISSION = vec3(0.0);
	ROUGHNESS = 0.96;
	METALLIC = 0.0;
}
"""

const BLADE_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;

uniform float pixel_density = 24.0;
uniform float brightness = 1.20;
uniform float sway_speed = 1.3;
uniform float sway_strength = 0.035;

varying vec3 v_world_pos;

void vertex() {
	float w = UV.y * UV.y;
	vec3 orig = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	VERTEX.x += sin(TIME * sway_speed + orig.x * 1.5 + orig.z * 1.2) * w * sway_strength;
	VERTEX.z += cos(TIME * sway_speed * 0.85 + orig.z * 1.5) * w * sway_strength * 0.7;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 q_pos = floor(v_world_pos * pixel_density) / pixel_density;
	float band = mix(0.90, 1.12, fract(sin(dot(q_pos.xz, vec2(12.9898, 78.233))) * 43758.5453));
	ALBEDO = clamp(COLOR.rgb * band * brightness, 0.0, 1.0);
	EMISSION = vec3(0.0);
	ROUGHNESS = 0.92;
	METALLIC = 0.0;
}
"""

@export var road_seed: int = 807:
	set(v):
		road_seed = v
		_rebuild()
@export_range(4.0, 60.0, 1.0) var road_length: float = 24.0:
	set(v):
		road_length = v
		_rebuild()
@export_range(1.0, 6.0, 0.1) var road_width: float = 2.6:
	set(v):
		road_width = v
		_rebuild()
@export_range(8, 80, 2) var length_segments: int = 36:
	set(v):
		length_segments = v
		_rebuild()
@export_range(2, 12, 1) var width_subdivisions: int = 5:
	set(v):
		width_subdivisions = v
		_rebuild()

@export_group("Winding & Slope")
@export_range(0.0, 8.0, 0.2) var curve_amplitude: float = 3.2:
	set(v):
		curve_amplitude = v
		_rebuild()
@export_range(0.05, 0.8, 0.02) var curve_frequency: float = 0.22:
	set(v):
		curve_frequency = v
		_rebuild()
@export_range(0.0, 3.0, 0.05) var elevation_rise: float = 0.45:
	set(v):
		elevation_rise = v
		_rebuild()
@export_range(0.0, 0.4, 0.01) var crown_camber: float = 0.04:
	set(v):
		crown_camber = v
		_rebuild()

@export_group("Shoulder Grass")
@export_range(0, 600, 10) var edge_grass_count: int = 160:
	set(v):
		edge_grass_count = v
		_rebuild()
@export_range(0.4, 2.0, 0.05) var edge_grass_scale: float = 0.95:
	set(v):
		edge_grass_scale = v
		_rebuild()

@export_group("Retro Texel Shading")
@export_range(10.0, 40.0, 1.0) var pixel_density: float = 22.0:
	set(v):
		pixel_density = v
		_rebuild()
@export_range(0.1, 0.7, 0.02) var texture_contrast: float = 0.36:
	set(v):
		texture_contrast = v
		_rebuild()
@export_range(0.0, 0.6, 0.02) var rut_strength: float = 0.25:
	set(v):
		rut_strength = v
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

	_rng.seed = road_seed
	_noise.seed = road_seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.15

	var road_mesh := _build_road_mesh()
	var road_inst := MeshInstance3D.new()
	road_inst.name = "_Gen_DirtRoadMesh"
	road_inst.mesh = road_mesh
	road_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(road_inst)

	var faces := road_mesh.get_faces()
	if faces.size() > 0:
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		var col := CollisionShape3D.new()
		col.name = "_Gen_RoadCollider"
		col.shape = shape
		add_child(col)

	if edge_grass_count > 0:
		_build_shoulder_grass()


func get_path_center_x(wz: float) -> float:
	return sin(wz * curve_frequency) * curve_amplitude + cos(wz * curve_frequency * 0.5) * (curve_amplitude * 0.35)


func sample_path_height(wx: float, wz: float) -> float:
	var norm_z: float = clampf((wz + road_length * 0.5) / maxf(road_length, 0.1), 0.0, 1.0)
	var base_y: float = norm_z * elevation_rise
	var cx: float = get_path_center_x(wz)
	var lat_dist: float = absf(wx - cx) / maxf(road_width * 0.5, 0.1)
	var camber: float = (1.0 - clampf(lat_dist, 0.0, 1.5)) * crown_camber
	var n_h: float = _noise.get_noise_2d(wx, wz) * 0.04
	return base_y + camber + n_h


func _build_road_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half_w: float = road_width * 0.5
	var start_z: float = -road_length * 0.5
	var step_z: float = road_length / float(length_segments)

	# Build rows along Z and across width (-1.0 to +1.0)
	var rows_data: Array = []
	for i: int in range(length_segments + 1):
		var wz: float = start_z + float(i) * step_z
		var cx: float = get_path_center_x(wz)
		# Tangent along Z to orient width perpendicular to the winding path
		var z_next: float = wz + 0.25
		var cx_next: float = get_path_center_x(z_next)
		var tangent := Vector3(cx_next - cx, 0.0, 0.25).normalized()
		var right := Vector3(-tangent.z, 0.0, tangent.x).normalized()

		var pts: Array[Vector3] = []
		var edge_ratios: Array[float] = []
		for j: int in range(width_subdivisions + 1):
			var u: float = lerpf(-1.0, 1.0, float(j) / float(width_subdivisions))
			var jx: float = 0.0 if (i == 0 or i == length_segments or j == 0 or j == width_subdivisions) else _rng.randf_range(-0.08, 0.08)
			var jz: float = 0.0 if (i == 0 or i == length_segments) else _rng.randf_range(-0.08, 0.08)
			var wx: float = cx + right.x * (u * half_w) + jx
			var wz_pt: float = wz + right.z * (u * half_w) + jz
			var wy: float = sample_path_height(wx, wz_pt)
			pts.append(Vector3(wx, wy, wz_pt))
			edge_ratios.append(u)

		rows_data.append({"pts": pts, "edges": edge_ratios})

	for i: int in length_segments:
		for j: int in width_subdivisions:
			var p00: Vector3 = rows_data[i]["pts"][j]
			var p10: Vector3 = rows_data[i + 1]["pts"][j]
			var p11: Vector3 = rows_data[i + 1]["pts"][j + 1]
			var p01: Vector3 = rows_data[i]["pts"][j + 1]

			var e00: float = rows_data[i]["edges"][j]
			var e10: float = rows_data[i + 1]["edges"][j]
			var e11: float = rows_data[i + 1]["edges"][j + 1]
			var e01: float = rows_data[i]["edges"][j + 1]

			var tris: Array = [
				[p00, p10, p11, e00, e10, e11],
				[p00, p11, p01, e00, e11, e01],
			]

			for tri: Array in tris:
				var a: Vector3 = tri[0]
				var b: Vector3 = tri[1]
				var d: Vector3 = tri[2]
				var ea: float = tri[3]
				var eb: float = tri[4]
				var ed: float = tri[5]

				var n: Vector3 = (d - a).cross(b - a).normalized()
				if n.y < 0.0:
					var tmp := b
					b = d
					d = tmp
					var tmp_e := eb
					eb = ed
					ed = tmp_e
					n = -n

				var cent: Vector3 = (a + b + d) / 3.0
				var avg_edge: float = (absf(ea) + absf(eb) + absf(ed)) / 3.0
				var col: Color = _sample_road_color(cent, avg_edge)

				var verts: Array[Vector3] = [a, b, d]
				var e_vals: Array[float] = [ea, eb, ed]
				for k: int in 3:
					st.set_normal(n)
					st.set_color(col)
					st.set_uv(Vector2(e_vals[k], 0.0))
					st.add_vertex(verts[k])

	var mesh := st.commit()
	var shader := Shader.new()
	shader.code = ROAD_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("pixel_density", pixel_density)
	mat.set_shader_parameter("texture_contrast", texture_contrast)
	mat.set_shader_parameter("rut_strength", rut_strength)
	mat.set_shader_parameter("brightness", brightness)
	mesh.surface_set_material(0, mat)
	return mesh


func _build_shoulder_grass() -> void:
	var blade_mesh := _create_blade_mesh()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = blade_mesh
	mm.instance_count = edge_grass_count

	var half_w: float = road_width * 0.5
	var start_z: float = -road_length * 0.48
	var end_z: float = road_length * 0.48

	for i: int in edge_grass_count:
		var wz: float = _rng.randf_range(start_z, end_z)
		var cx: float = get_path_center_x(wz)
		var side_sign: float = -1.0 if _rng.randf() < 0.5 else 1.0
		# Cluster mostly along the outer shoulders of the road
		var lat_offset: float = side_sign * half_w * _rng.randf_range(0.68, 1.12)
		var wx: float = cx + lat_offset
		var wy: float = sample_path_height(wx, wz)

		var sc: float = edge_grass_scale * _rng.randf_range(0.65, 1.35)
		var basis := Basis.IDENTITY.rotated(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc)
		mm.set_instance_transform(i, Transform3D(basis, Vector3(wx, wy - 0.01, wz)))

		var col: Color = SHOULDER_TURF.lerp(Color("#4c6937"), _rng.randf())
		mm.set_instance_color(i, col)

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "_Gen_ShoulderGrass"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _create_blade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var h: float = 0.14
	var hw: float = 0.02
	var p0 := Vector3(0.0, 0.0, 0.0)
	var p1 := Vector3(0.02, h * 0.55, 0.0)
	var p2 := Vector3(0.04, h, 0.0)
	var uvs: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.0, 0.55), Vector2(0.5, 1.0)]
	var pts: Array[Vector3] = [p0 - Vector3(0.0, 0.0, hw), p1 - Vector3(0.0, 0.0, hw), p2]

	for k: int in 3:
		st.set_normal(Vector3(0.0, 0.8, 0.6).normalized())
		st.set_color(Color.WHITE)
		st.set_uv(uvs[k])
		st.add_vertex(pts[k])

	return st.commit()


func _sample_road_color(pos: Vector3, edge_ratio: float) -> Color:
	var n_val: float = _noise.get_noise_2d(pos.x * 3.0 + 9.0, pos.z * 3.0 - 15.0) * 0.5 + 0.5
	var col: Color = DIRT_DARK.lerp(DIRT_MID, smoothstep(0.15, 0.55, n_val)).lerp(DIRT_LIGHT, smoothstep(0.55, 0.92, n_val) * 0.65)
	# Subtle mossy shoulder blend near outer edges
	var edge_blend: float = smoothstep(0.72, 1.0, edge_ratio)
	return col.lerp(SHOULDER_TURF, edge_blend * 0.55)
