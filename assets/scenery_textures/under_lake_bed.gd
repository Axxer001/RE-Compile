@tool
class_name UnderLakeBed
extends StaticBody3D

## ENV_GROUND_UNDER_LAKE - Low-Poly Lakebed with Seaweed, Stones & Fish
## (Arcadea: The Lost Grimoire, Godot 4)
## Faceted low-poly underwater terrain with pixel-snapped silt/pebble texel shading,
## trimesh collision, submerged stones, swaying seaweed, and swimming low-poly fish.

const SILT_DARK := Color("#1f2b2e")
const SILT_MID := Color("#2e3d3b")
const SILT_SAND := Color("#464d42")
const STONE_DARK := Color("#252c30")
const STONE_LIGHT := Color("#3d484a")
const SEAWEED_DARK := Color("#1c3b28")
const SEAWEED_MID := Color("#2b5938")
const SEAWEED_TIP := Color("#3f7546")

const FISH_SILVER := Color("#8ca3ad")
const FISH_WARM := Color("#b87c4c")
const FISH_SLATE := Color("#4f6a78")

const BED_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform float pixel_density = 24.0;
uniform float brightness = 1.15;
uniform float texture_contrast = 0.36;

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
	float coarse = value_noise(q_pos * 1.6);
	float fine = value_noise(q_pos * 5.2);
	float grain = hash3(q_pos * 16.0);

	float tex = coarse * 0.45 + fine * 0.35 + grain * 0.20;
	float stepped = mix(tex, floor(tex * 5.0) / 5.0, 0.58);
	float shade = mix(1.0 - texture_contrast, 1.0 + texture_contrast * 0.85, stepped);

	ALBEDO = clamp(COLOR.rgb * shade * brightness, 0.0, 1.0);
	EMISSION = vec3(0.0);
	ROUGHNESS = 0.96;
	METALLIC = 0.0;
}
"""

const PROP_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;

uniform float pixel_density = 24.0;
uniform float brightness = 1.15;
uniform float sway_speed = 1.15;
uniform float sway_amount = 0.032;

varying vec3 v_world_pos;

void vertex() {
	float w = step(0.5, UV.x) * UV.y * UV.y;
	vec3 orig = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float wave = sin(TIME * sway_speed + orig.x * 1.5 + orig.z * 1.2 + UV.y * 2.4);
	VERTEX.x += wave * w * sway_amount;
	VERTEX.z += cos(TIME * sway_speed * 0.85 + orig.z * 1.4 + UV.y * 1.9) * w * sway_amount * 0.75;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 q_pos = floor(v_world_pos * pixel_density) / pixel_density;
	float band = mix(0.88, 1.12, fract(sin(dot(q_pos.xz, vec2(12.9898, 78.233))) * 43758.5453));
	ALBEDO = clamp(COLOR.rgb * band * brightness, 0.0, 1.0);
	EMISSION = vec3(0.0);
	ROUGHNESS = 0.92;
	METALLIC = 0.0;
}
"""

const FISH_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;

uniform float pixel_density = 26.0;
uniform float brightness = 1.18;
uniform float swim_speed = 1.10;
uniform float swim_radius = 0.55;
uniform float tail_wag_speed = 9.0;

varying vec3 v_world_pos;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.17, 0.31, 0.43));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void vertex() {
	// INSTANCE_CUSTOM stores (phase_x, phase_y, phase_z, scale)
	vec3 ph = INSTANCE_CUSTOM.xyz;
	float sc = max(INSTANCE_CUSTOM.w, 0.4);

	// Tail fin wag (-Z is rear of fish, +Z is snout)
	float tail_mask = step(0.5, UV.x);
	float wag = sin(TIME * tail_wag_speed + ph.x * 4.0) * 0.022 * tail_mask;
	VERTEX.x += wag;
	VERTEX *= sc;

	float t = TIME * swim_speed;
	vec3 p_now = vec3(
		sin(t + ph.x) * swim_radius,
		sin(t * 1.25 + ph.y) * 0.04,
		cos(t * 0.85 + ph.z) * swim_radius
	);
	vec3 p_next = vec3(
		sin(t + 0.06 + ph.x) * swim_radius,
		sin((t + 0.06) * 1.25 + ph.y) * 0.04,
		cos((t + 0.06) * 0.85 + ph.z) * swim_radius
	);

	vec3 vel = p_next - p_now;
	if (length(vel.xz) > 0.0001) {
		float yaw = atan(vel.x, vel.z);
		float cs = cos(yaw);
		float sn = sin(yaw);
		VERTEX.xz = mat2(vec2(cs, -sn), vec2(sn, cs)) * VERTEX.xz;
	}

	VERTEX += p_now;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 q_pos = floor(v_world_pos * pixel_density) / pixel_density;
	float speck = mix(0.90, 1.12, hash3(q_pos * 14.0));
	ALBEDO = clamp(COLOR.rgb * speck * brightness, 0.0, 1.0);
	EMISSION = vec3(0.0);
	ROUGHNESS = 0.78;
	METALLIC = 0.0;
}
"""

@export var bed_seed: int = 809:
	set(v):
		bed_seed = v
		_rebuild()
@export var patch_size: Vector2 = Vector2(18.0, 18.0):
	set(v):
		patch_size = v
		_rebuild()
@export_range(10, 64, 2) var grid_subdivisions: int = 32:
	set(v):
		grid_subdivisions = v
		_rebuild()
@export_range(0.1, 3.0, 0.05) var basin_depth: float = 0.95:
	set(v):
		basin_depth = v
		_rebuild()
@export_range(0.0, 0.8, 0.02) var bed_undulation: float = 0.22:
	set(v):
		bed_undulation = v
		_rebuild()
@export_range(-0.5, 1.0, 0.05) var water_surface_y: float = 0.0:
	set(v):
		water_surface_y = v
		_rebuild()

@export_group("Seaweed & Lakebed Props")
@export_range(0, 160, 2) var seaweed_count: int = 56:
	set(v):
		seaweed_count = v
		_rebuild()
@export_range(0.4, 2.4, 0.05) var seaweed_scale: float = 1.05:
	set(v):
		seaweed_scale = v
		_rebuild()
@export_range(0.2, 3.5, 0.05) var seaweed_sway_speed: float = 1.15:
	set(v):
		seaweed_sway_speed = v
		_rebuild()
@export_range(0.0, 0.10, 0.004) var seaweed_sway_amount: float = 0.032:
	set(v):
		seaweed_sway_amount = v
		_rebuild()
@export_range(0, 120, 1) var stone_count: int = 28:
	set(v):
		stone_count = v
		_rebuild()
@export_range(0.4, 2.5, 0.05) var stone_scale: float = 1.0:
	set(v):
		stone_scale = v
		_rebuild()

@export_group("Swimming Fish")
@export_range(0, 60, 1) var fish_count: int = 14:
	set(v):
		fish_count = v
		_rebuild()
@export_range(0.4, 2.5, 0.05) var fish_scale: float = 1.0:
	set(v):
		fish_scale = v
		_rebuild()
@export_range(0.2, 3.5, 0.05) var fish_swim_speed: float = 1.10:
	set(v):
		fish_swim_speed = v
		_rebuild()
@export_range(0.05, 1.8, 0.05) var fish_swim_radius: float = 0.55:
	set(v):
		fish_swim_radius = v
		_rebuild()

@export_group("Retro Texel Shading")
@export_range(8.0, 40.0, 1.0) var pixel_density: float = 24.0:
	set(v):
		pixel_density = v
		_rebuild()
@export_range(0.1, 0.7, 0.02) var texture_contrast: float = 0.36:
	set(v):
		texture_contrast = v
		_rebuild()
@export_range(0.5, 2.0, 0.05) var brightness: float = 1.15:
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

	_rng.seed = bed_seed
	_noise.seed = bed_seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.12

	var bed_mesh := _build_bed_mesh()
	var bed_inst := MeshInstance3D.new()
	bed_inst.name = "_Gen_UnderLakeBedMesh"
	bed_inst.mesh = bed_mesh
	bed_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bed_inst)

	var shape := _build_safe_trimesh(bed_mesh)
	if shape != null:
		var col := CollisionShape3D.new()
		col.name = "_Gen_LakeBedCollider"
		col.shape = shape
		add_child(col)

	if stone_count > 0:
		_build_stones_multimesh()
	if seaweed_count > 0:
		_build_seaweed_multimesh()
	if fish_count > 0:
		_build_fish_multimesh()


func sample_bed_height(wx: float, wz: float) -> float:
	var nx: float = absf(wx) / maxf(patch_size.x * 0.5, 0.1)
	var nz: float = absf(wz) / maxf(patch_size.y * 0.5, 0.1)
	var edge_d: float = clampf(maxf(nx, nz), 0.0, 1.0)
	var basin_profile: float = -(1.0 - smoothstep(0.10, 0.92, edge_d)) * basin_depth
	var n_h: float = (_noise.get_noise_2d(wx, wz) + _noise.get_noise_2d(wx * 2.4 - 13.0, wz * 2.4 + 19.0) * 0.35) * bed_undulation
	return basin_profile + n_h


func sample_depth_at(wx: float, wz: float, water_level: float = 0.0) -> float:
	return maxf(water_level - sample_bed_height(wx, wz), 0.0)


func _build_safe_trimesh(mesh: ArrayMesh) -> ConcavePolygonShape3D:
	var raw_faces := mesh.get_faces()
	var clean_faces := PackedVector3Array()

	for i: int in range(0, raw_faces.size() - 2, 3):
		var a: Vector3 = raw_faces[i]
		var b: Vector3 = raw_faces[i + 1]
		var c: Vector3 = raw_faces[i + 2]
		if not (a.is_finite() and b.is_finite() and c.is_finite()):
			continue
		if (b - a).cross(c - a).length_squared() > 0.00001:
			clean_faces.append(a)
			clean_faces.append(b)
			clean_faces.append(c)

	if clean_faces.size() < 3:
		return null

	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(clean_faces)
	return shape


func _build_bed_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var cols: int = maxi(grid_subdivisions, 4)
	var rows: int = maxi(grid_subdivisions, 4)
	var step_x: float = maxf(patch_size.x / float(cols), 0.1)
	var step_z: float = maxf(patch_size.y / float(rows), 0.1)
	var start_x: float = -patch_size.x * 0.5
	var start_z: float = -patch_size.y * 0.5

	var grid: Array = []
	for r: int in range(rows + 1):
		var row_pts: Array[Vector3] = []
		for c: int in range(cols + 1):
			var base_x: float = start_x + float(c) * step_x
			var base_z: float = start_z + float(r) * step_z
			var is_border: bool = (r == 0 or r == rows or c == 0 or c == cols)
			var jx: float = 0.0 if is_border else _rng.randf_range(-step_x * 0.18, step_x * 0.18)
			var jz: float = 0.0 if is_border else _rng.randf_range(-step_z * 0.18, step_z * 0.18)
			var wx: float = base_x + jx
			var wz: float = base_z + jz
			var wy: float = sample_bed_height(wx, wz)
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
				if (b - a).cross(d - a).length_squared() <= 0.00001:
					continue

				var n: Vector3 = (d - a).cross(b - a).normalized()
				if n.y < 0.0:
					var tmp := b
					b = d
					d = tmp
					n = -n

				var cent: Vector3 = (a + b + d) / 3.0
				var col: Color = _sample_bed_color(cent)
				for v: Vector3 in [a, b, d]:
					st.set_normal(n)
					st.set_color(col)
					st.add_vertex(v)

	var mesh := st.commit()
	var shader := Shader.new()
	shader.code = BED_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("pixel_density", pixel_density)
	mat.set_shader_parameter("texture_contrast", texture_contrast)
	mat.set_shader_parameter("brightness", brightness)
	mesh.surface_set_material(0, mat)
	return mesh


func _build_stones_multimesh() -> void:
	var st_mesh := _create_stone_mesh()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = st_mesh
	mm.instance_count = stone_count

	var half_x: float = patch_size.x * 0.45
	var half_z: float = patch_size.y * 0.45

	for i: int in stone_count:
		var wx: float = _rng.randf_range(-half_x, half_x)
		var wz: float = _rng.randf_range(-half_z, half_z)
		var wy: float = sample_bed_height(wx, wz)

		var sc_x: float = stone_scale * _rng.randf_range(0.65, 1.55)
		var sc_y: float = stone_scale * _rng.randf_range(0.45, 0.95)
		var sc_z: float = stone_scale * _rng.randf_range(0.65, 1.45)
		var basis := Basis.IDENTITY.rotated(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(sc_x, sc_y, sc_z))

		mm.set_instance_transform(i, Transform3D(basis, Vector3(wx, wy - 0.01 * sc_y, wz)))
		mm.set_instance_color(i, STONE_DARK.lerp(STONE_LIGHT, _rng.randf()))

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "_Gen_LakeStones"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _build_seaweed_multimesh() -> void:
	var w_mesh := _create_seaweed_clump_mesh()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = w_mesh
	mm.instance_count = seaweed_count

	var half_x: float = patch_size.x * 0.44
	var half_z: float = patch_size.y * 0.44

	for i: int in seaweed_count:
		var wx: float = _rng.randf_range(-half_x, half_x)
		var wz: float = _rng.randf_range(-half_z, half_z)
		var wy: float = sample_bed_height(wx, wz)

		var sc: float = seaweed_scale * _rng.randf_range(0.72, 1.38)
		var basis := Basis.IDENTITY.rotated(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc)
		mm.set_instance_transform(i, Transform3D(basis, Vector3(wx, wy - 0.012 * sc, wz)))

		var col: Color = SEAWEED_DARK.lerp(SEAWEED_MID, _rng.randf_range(0.25, 0.85)).lerp(SEAWEED_TIP, _rng.randf_range(0.0, 0.35))
		mm.set_instance_color(i, col)

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "_Gen_SeaweedClumps"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _build_fish_multimesh() -> void:
	var f_mesh := _create_fish_mesh()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = f_mesh
	mm.instance_count = fish_count

	var half_x: float = maxf(patch_size.x * 0.42 - fish_swim_radius, 0.5)
	var half_z: float = maxf(patch_size.y * 0.42 - fish_swim_radius, 0.5)
	var palette: Array[Color] = [FISH_SILVER, FISH_WARM, FISH_SLATE]

	for i: int in fish_count:
		var wx: float = _rng.randf_range(-half_x, half_x)
		var wz: float = _rng.randf_range(-half_z, half_z)
		var bed_y: float = sample_bed_height(wx, wz)
		var min_y: float = bed_y + 0.14
		var max_y: float = maxf(water_surface_y - 0.08, min_y + 0.05)
		var wy: float = _rng.randf_range(min_y, max_y)

		var sc: float = fish_scale * _rng.randf_range(0.75, 1.35)
		var basis := Basis.IDENTITY.scaled(Vector3.ONE * sc)
		mm.set_instance_transform(i, Transform3D(basis, Vector3(wx, wy, wz)))

		var base_c: Color = palette[i % palette.size()]
		mm.set_instance_color(i, base_c.lerp(Color("#d4cfc4"), _rng.randf_range(0.0, 0.25)))

		mm.set_instance_custom_data(i, Color(
			_rng.randf_range(0.0, TAU),
			_rng.randf_range(0.0, TAU),
			_rng.randf_range(0.0, TAU),
			sc
		))

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "_Gen_LakeFish"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _create_stone_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var r: float = 0.14
	var top := Vector3(0.0, r * 0.72, 0.0)
	var bot := Vector3(0.0, -r * 0.45, 0.0)
	var ring: Array[Vector3] = [
		Vector3( r * 1.10, 0.0,  0.04),
		Vector3( 0.02,      0.0,  r * 0.95),
		Vector3(-r * 1.05, 0.0, -0.03),
		Vector3(-0.02,      0.0, -r * 0.90),
	]

	for i: int in 4:
		var j: int = (i + 1) % 4
		var n_top := (ring[i] - top).cross(ring[j] - top).normalized()
		if n_top.dot((top + ring[i] + ring[j]) / 3.0) < 0.0:
			n_top = -n_top
		for v: Vector3 in [top, ring[i], ring[j]]:
			st.set_normal(n_top)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(0.0, 0.0))
			st.add_vertex(v)

		var n_bot := (ring[j] - bot).cross(ring[i] - bot).normalized()
		if n_bot.dot((bot + ring[j] + ring[i]) / 3.0) < 0.0:
			n_bot = -n_bot
		for v: Vector3 in [bot, ring[j], ring[i]]:
			st.set_normal(n_bot)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(0.0, 0.0))
			st.add_vertex(v)

	var mesh := st.commit()
	var sh := Shader.new()
	sh.code = PROP_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("pixel_density", pixel_density)
	mat.set_shader_parameter("brightness", brightness)
	mat.set_shader_parameter("sway_amount", 0.0)
	mesh.surface_set_material(0, mat)
	return mesh


func _create_seaweed_clump_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var blade_configs: Array = [
		{"yaw": 0.0,  "h": 0.42, "w": 0.055, "lean": 0.09, "col_t": 0.35},
		{"yaw": 1.35, "h": 0.34, "w": 0.048, "lean": 0.07, "col_t": 0.55},
		{"yaw": 2.65, "h": 0.48, "w": 0.062, "lean": 0.11, "col_t": 0.70},
		{"yaw": 4.10, "h": 0.29, "w": 0.042, "lean": 0.06, "col_t": 0.25},
	]

	for cfg: Dictionary in blade_configs:
		var yaw: float = cfg["yaw"]
		var h: float = cfg["h"]
		var hw: float = cfg["w"] * 0.5
		var lean: float = cfg["lean"]
		var col_t: float = cfg["col_t"]

		var dir := Vector3(cos(yaw), 0.0, sin(yaw))
		var side := Vector3(-sin(yaw), 0.0, cos(yaw))

		var segs: int = 4
		var prev_l := Vector3.ZERO
		var prev_r := Vector3.ZERO
		var prev_v := 0.0

		for s: int in range(segs + 1):
			var t: float = float(s) / float(segs)
			var taper: float = lerpf(1.0, 0.22, pow(t, 1.3))
			var wave_x: float = sin(t * PI * 1.35) * lean
			var center_pt := dir * wave_x + Vector3(0.0, t * h, 0.0)
			var l_pt := center_pt - side * (hw * taper)
			var r_pt := center_pt + side * (hw * taper)

			if s > 0:
				var n := (r_pt - prev_l).cross(l_pt - prev_l).normalized()
				if n.length_squared() < 0.0001:
					n = Vector3.FORWARD
				var c_bot: Color = SEAWEED_DARK.lerp(SEAWEED_MID, col_t)
				var c_top: Color = SEAWEED_MID.lerp(SEAWEED_TIP, clampf(col_t + t * 0.35, 0.0, 1.0))

				for v_pair: Array in [
					[prev_l, prev_v, c_bot],
					[prev_r, prev_v, c_bot],
					[r_pt, t, c_top],
					[prev_l, prev_v, c_bot],
					[r_pt, t, c_top],
					[l_pt, t, c_top],
				]:
					st.set_normal(n)
					st.set_color(v_pair[2])
					st.set_uv(Vector2(1.0, v_pair[1]))
					st.add_vertex(v_pair[0])

			prev_l = l_pt
			prev_r = r_pt
			prev_v = t

	var mesh := st.commit()
	var sh := Shader.new()
	sh.code = PROP_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("pixel_density", pixel_density)
	mat.set_shader_parameter("brightness", brightness)
	mat.set_shader_parameter("sway_speed", seaweed_sway_speed)
	mat.set_shader_parameter("sway_amount", seaweed_sway_amount)
	mesh.surface_set_material(0, mat)
	return mesh


## Builds a low-poly 3D fish (+Z snout, -Z tail fin, dorsal fin) with UV.x > 0.5 on the tail.
func _create_fish_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var snout := Vector3(0.0, 0.0, 0.095)
	var mid_z: float = 0.015
	var rear_z: float = -0.055
	var w: float = 0.024
	var h: float = 0.034

	var ring: Array[Vector3] = [
		Vector3( w, 0.0, mid_z),
		Vector3( 0.0, h,  mid_z),
		Vector3(-w, 0.0, mid_z),
		Vector3( 0.0, -h * 0.85, mid_z),
	]
	var rear_ring: Array[Vector3] = [
		Vector3( w * 0.45, 0.0, rear_z),
		Vector3( 0.0, h * 0.45, rear_z),
		Vector3(-w * 0.45, 0.0, rear_z),
		Vector3( 0.0, -h * 0.40, rear_z),
	]

	# Front nose cone
	for k: int in 4:
		var nk: int = (k + 1) % 4
		var fn := (ring[k] - snout).cross(ring[nk] - snout).normalized()
		if fn.dot((snout + ring[k] + ring[nk]) / 3.0) < 0.0:
			fn = -fn
		for v: Vector3 in [snout, ring[k], ring[nk]]:
			st.set_normal(fn)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(0.0, 0.0))
			st.add_vertex(v)

	# Mid-to-rear body segments
	for k: int in 4:
		var nk: int = (k + 1) % 4
		var p00: Vector3 = ring[k]
		var p01: Vector3 = ring[nk]
		var p11: Vector3 = rear_ring[nk]
		var p10: Vector3 = rear_ring[k]
		var bn := (p01 - p00).cross(p10 - p00).normalized()
		for v: Vector3 in [p00, p01, p11, p00, p11, p10]:
			st.set_normal(bn)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(0.0, 0.0))
			st.add_vertex(v)

	# Dorsal fin
	var d_front := Vector3(0.0, h * 0.85, 0.025)
	var d_tip := Vector3(0.0, h * 1.65, -0.015)
	var d_back := Vector3(0.0, h * 0.40, -0.035)
	for v: Vector3 in [d_front, d_tip, d_back]:
		st.set_normal(Vector3(1.0, 0.4, 0.0).normalized())
		st.set_color(Color.WHITE.darkened(0.12))
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(v)

	# Tail fin (UV.x = 1.0 so the vertex shader wags it)
	var t_root := Vector3(0.0, 0.0, rear_z)
	var t_top := Vector3(0.0, h * 1.15, -0.105)
	var t_bot := Vector3(0.0, -h * 1.05, -0.105)
	for v: Vector3 in [t_root, t_top, t_bot]:
		st.set_normal(Vector3(1.0, 0.0, 0.2).normalized())
		st.set_color(Color.WHITE.darkened(0.08))
		st.set_uv(Vector2(1.0, 0.0))
		st.add_vertex(v)

	var mesh := st.commit()
	var sh := Shader.new()
	sh.code = FISH_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("pixel_density", pixel_density * 1.1)
	mat.set_shader_parameter("brightness", brightness)
	mat.set_shader_parameter("swim_speed", fish_swim_speed)
	mat.set_shader_parameter("swim_radius", fish_swim_radius)
	mesh.surface_set_material(0, mat)
	return mesh


func _sample_bed_color(pos: Vector3) -> Color:
	var n_val: float = _noise.get_noise_2d(pos.x * 2.4 + 11.0, pos.z * 2.4 - 17.0) * 0.5 + 0.5
	var col: Color = SILT_DARK.lerp(SILT_MID, smoothstep(0.15, 0.58, n_val))
	return col.lerp(SILT_SAND, smoothstep(0.55, 0.92, n_val) * 0.65)
