@tool
class_name StonesAndPebbles
extends StaticBody3D

## ENV_ROCK_05 - Stones & Pebbles (Arcadea: The Lost Grimoire, Godot 4)
## Standalone 360° randomized scatter: Low-poly Slate & Earth stones with Moss Flecks.

const SLATE_PEBBLE := Color("#414a52")
const EARTH_STONE := Color("#56483a")
const MOSS_FLECK := Color("#53642b")

const SLATE_RAMP: Array[Color] = [
	Color("#2b3238"),
	Color("#373f47"),
	Color("#414a52"),
	Color("#535e69"),
	Color("#687582"),
]
const EARTH_RAMP: Array[Color] = [
	Color("#3b3127"),
	Color("#4a3e32"),
	Color("#56483a"),
	Color("#6b5a49"),
]
const MOSS_RAMP: Array[Color] = [
	Color("#3f4d21"),
	Color("#53642b"),
	Color("#6b8038"),
]

const PEBBLE_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;

uniform float pixel_density = 22.0;
uniform float brightness = 1.22;
uniform float texture_contrast = 0.36;

varying vec3 v_pos;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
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
}

void fragment() {
	vec3 q_pos = floor(v_pos * pixel_density) / pixel_density;
	float coarse = smooth_noise(q_pos * 3.0);
	float fine = smooth_noise(q_pos * 7.5);
	float tex = coarse * 0.60 + fine * 0.40;
	float q_tex = mix(tex, floor(tex * 5.0) / 5.0, 0.55);
	float tex_shade = mix(1.0 - texture_contrast, 1.0 + texture_contrast * 0.85, q_tex);

	ALBEDO = clamp(COLOR.rgb * tex_shade * brightness, 0.0, 1.0);
	ROUGHNESS = 0.94;
	METALLIC = 0.0;
}
"""

@export var scatter_seed: int = 605:
	set(v):
		scatter_seed = v
		_rebuild()
@export var randomize_on_ready: bool = false
@export_range(0.4, 3.0, 0.05) var scatter_scale: float = 1.0:
	set(v):
		scatter_scale = v
		_rebuild()

@export_group("Randomized Scatter")
@export_range(3, 30, 1) var min_stones: int = 8:
	set(v):
		min_stones = mini(v, max_stones)
		_rebuild()
@export_range(4, 40, 1) var max_stones: int = 20:
	set(v):
		max_stones = maxi(v, min_stones)
		_rebuild()
@export_range(0.4, 5.0, 0.1) var spread_radius: float = 1.65:
	set(v):
		spread_radius = v
		_rebuild()
@export_range(0.05, 0.8, 0.05) var min_spacing: float = 0.22:
	set(v):
		min_spacing = v
		_rebuild()

@export_group("Shading")
@export_range(8.0, 36.0, 1.0) var pixel_density: float = 22.0:
	set(v):
		pixel_density = v
		_rebuild()
@export_range(0.1, 0.7, 0.02) var texture_contrast: float = 0.36:
	set(v):
		texture_contrast = v
		_rebuild()
@export_range(0.6, 2.0, 0.05) var brightness: float = 1.22:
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
		scatter_seed = randi()
	else:
		_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for child in get_children():
		if child.name.begins_with("_Gen_"):
			remove_child(child)
			child.queue_free()
	_rng.seed = scatter_seed

	_model = Node3D.new()
	_model.name = "_Gen_StonesAndPebbles"
	_model.scale = Vector3.ONE * scatter_scale
	add_child(_model)
	_build_model()

	var col := CollisionShape3D.new()
	col.name = "_Gen_PebbleCollider"
	var shape := CylinderShape3D.new()
	shape.radius = spread_radius * scatter_scale
	shape.height = 0.22 * scatter_scale
	col.shape = shape
	col.position.y = 0.11 * scatter_scale
	add_child(col)


func _build_model() -> void:
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_line = SurfaceTool.new()
	_line.begin(Mesh.PRIMITIVE_TRIANGLES)

	var count: int = _rng.randi_range(min_stones, max_stones)
	var placed: Array[Vector3] = []

	for i: int in count:
		var roll: float = _rng.randf()
		var tier: int = 0 if roll < 0.22 else (1 if roll < 0.58 else 2) # 0=medium rock, 1=small stone, 2=tiny pebble
		var rx: float
		match tier:
			0:
				rx = _rng.randf_range(0.20, 0.30)
			1:
				rx = _rng.randf_range(0.11, 0.18)
			_:
				rx = _rng.randf_range(0.05, 0.10)

		var ry: float = rx * _rng.randf_range(0.45, 0.76)
		var rz: float = rx * _rng.randf_range(0.75, 1.25)

		# Rejection-sampled random position anywhere within spread_radius so stones scatter naturally
		var pos := Vector3.ZERO
		for _attempt: int in 14:
			var ang: float = _rng.randf_range(0.0, TAU)
			var dist: float = sqrt(_rng.randf()) * spread_radius
			var cand := Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
			var clear: bool = true
			for prev: Vector3 in placed:
				if cand.distance_to(prev) < (min_spacing + rx * 0.65):
					clear = false
					break
			if clear or _attempt == 13:
				pos = cand
				break

		placed.append(pos)
		pos.y = ry * 0.62

		var yaw: float = _rng.randf_range(0.0, TAU)
		var ramp: Array[Color] = SLATE_RAMP if _rng.randf() < 0.55 else EARTH_RAMP
		_add_pebble(pos, Vector3(rx, ry, rz), yaw, ramp, tier <= 1)

	var mesh := _st.commit()
	var shader := Shader.new()
	shader.code = PEBBLE_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("pixel_density", pixel_density)
	mat.set_shader_parameter("texture_contrast", texture_contrast)
	mat.set_shader_parameter("brightness", brightness)
	mesh.surface_set_material(0, mat)

	if outline_width > 0.0:
		_line.commit(mesh)
		var ink := StandardMaterial3D.new()
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color = Color("#121518")
		ink.cull_mode = BaseMaterial3D.CULL_FRONT
		mesh.surface_set_material(1, ink)

	var inst := MeshInstance3D.new()
	inst.name = "_Gen_PebblesMesh"
	inst.mesh = mesh
	_model.add_child(inst)


func _add_pebble(center: Vector3, extents: Vector3, yaw: float, ramp: Array[Color], allow_moss: bool) -> void:
	var phi: float = (1.0 + sqrt(5.0)) / 2.0
	var raw: Array[Vector3] = [
		Vector3(-1,  phi,  0), Vector3( 1,  phi,  0), Vector3(-1, -phi,  0), Vector3( 1, -phi,  0),
		Vector3( 0, -1,  phi), Vector3( 0,  1,  phi), Vector3( 0, -1, -phi), Vector3( 0,  1, -phi),
		Vector3( phi,  0, -1), Vector3( phi,  0,  1), Vector3(-phi,  0, -1), Vector3(-phi,  0,  1),
	]
	var verts: Array[Vector3] = []
	for v: Vector3 in raw:
		var u := v.normalized()
		var y_scale: float = 0.45 if u.y < -0.2 else 1.0
		var local_p := Vector3(u.x * extents.x, u.y * extents.y * y_scale, u.z * extents.z) * _rng.randf_range(0.84, 1.16)
		verts.append(center + local_p.rotated(Vector3.UP, yaw))

	var tris: Array = [
		[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
		[1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1],
	]

	var faces: Array = []
	var colors: Array = []
	for tri: Array in tris:
		var f := _face(verts[tri[0]], verts[tri[1]], verts[tri[2]], center)
		var n: Vector3 = f[3]
		var col: Color = _ramp(ramp, 0.46 + n.y * 0.24 + _rng.randf_range(-0.08, 0.08))
		if allow_moss and n.y > 0.42 and _rng.randf() < 0.55:
			col = col.lerp(_ramp(MOSS_RAMP, _rng.randf_range(0.35, 0.85)), 0.72)
		faces.append(f)
		colors.append(col)

	_emit(faces, colors, 0.5)


func _face(a: Vector3, b: Vector3, c: Vector3, centre: Vector3) -> Array:
	var n := (c - a).cross(b - a).normalized()
	if n.dot((a + b + c) / 3.0 - centre) < 0.0:
		return [a, c, b, -n]
	return [a, b, c, n]


func _ramp(ramp: Array[Color], t: float) -> Color:
	var f := clampf(t, 0.0, 1.0) * (ramp.size() - 1)
	var i := mini(int(f), ramp.size() - 2)
	return ramp[i].lerp(ramp[i + 1], f - i)


func _emit(faces: Array, colors: Array, ink: float = 0.5) -> void:
	var smooth := {}
	for f: Array in faces:
		for k: int in 3:
			var key: Vector3 = (f[k] as Vector3).snapped(Vector3.ONE * 0.001)
			smooth[key] = smooth.get(key, Vector3.ZERO) + f[3]
	for i: int in faces.size():
		var f: Array = faces[i]
		for k: int in 3:
			_st.set_normal(f[3])
			_st.set_color(colors[i])
			_st.add_vertex(f[k])
		if outline_width > 0.0:
			for k: int in 3:
				var n: Vector3 = smooth[(f[k] as Vector3).snapped(Vector3.ONE * 0.001)]
				_line.add_vertex((f[k] as Vector3) + n.normalized() * outline_width * ink)
