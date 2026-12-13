@tool
class_name MossyBoulder
extends StaticBody3D

## ENV_ROCK_03 - Mossy Boulder (Arcadea: The Lost Grimoire, Godot 4)
## Standalone 360° 3D figurine: Faceted Slate Gray boulder with Lichen Green moss.

const SLATE_GRAY := Color("#414a52")
const LICHEN_GREEN := Color("#657d49")
const EARTH_DIRT := Color("#352b24")

const SLATE_RAMP: Array[Color] = [
	Color("#293036"),
	Color("#363e45"),
	Color("#414a52"),
	Color("#535e69"),
	Color("#687582"),
]
const DIRT_RAMP: Array[Color] = [
	Color("#261f1a"),
	Color("#352b24"),
	Color("#473a30"),
	Color("#5c4b3f"),
]
const LICHEN_RAMP: Array[Color] = [
	Color("#445730"),
	Color("#53642b"),
	Color("#657d49"),
	Color("#7d995c"),
]

const BOULDER_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;

uniform float pixel_density = 18.0;
uniform float brightness = 1.22;

varying vec3 v_pos;
varying vec3 v_norm;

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
	v_norm = normalize(NORMAL);
}

void fragment() {
	vec3 q_pos = floor(v_pos * pixel_density) / pixel_density;
	float tex = smooth_noise(q_pos * 2.8) * 0.65 + smooth_noise(q_pos * 5.8) * 0.35;
	float q_tex = mix(tex, floor(tex * 5.0) / 5.0, 0.50);
	float tex_shade = mix(0.84, 1.22, q_tex);

	ALBEDO = clamp(COLOR.rgb * tex_shade * brightness, 0.0, 1.0);
	ROUGHNESS = 0.94;
	METALLIC = 0.0;
}
"""

@export var rock_seed: int = 603:
	set(v):
		rock_seed = v
		_rebuild()
@export_range(0.4, 3.0, 0.05) var rock_scale: float = 1.0:
	set(v):
		rock_scale = v
		_rebuild()
@export_range(0.0, 1.0, 0.05) var moss_coverage: float = 0.72:
	set(v):
		moss_coverage = v
		_rebuild()
@export_range(8.0, 32.0, 1.0) var pixel_density: float = 18.0:
	set(v):
		pixel_density = v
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
	_model.name = "_Gen_MossyBoulder"
	_model.scale = Vector3.ONE * rock_scale
	add_child(_model)
	_build_model()

	var col := CollisionShape3D.new()
	col.name = "_Gen_BoulderCollider"
	var shape := SphereShape3D.new()
	shape.radius = 0.74 * rock_scale
	col.shape = shape
	col.position.y = 0.56 * rock_scale
	add_child(col)


func _build_model() -> void:
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_line = SurfaceTool.new()
	_line.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Tall central craggy slate boulder + 3 flanking base stones
	_add_stone(Vector3(0.0, 0.58, 0.0), Vector3(0.76, 0.92, 0.68), SLATE_RAMP, 0.44, true, 0.50)
	_add_stone(Vector3(-0.56, 0.24, 0.28), Vector3(0.36, 0.34, 0.34), SLATE_RAMP, 0.38, true, 0.42)
	_add_stone(Vector3(0.58, 0.22, -0.22), Vector3(0.38, 0.30, 0.36), SLATE_RAMP, 0.40, true, 0.38)
	_add_stone(Vector3(0.24, 0.16, 0.54), Vector3(0.26, 0.22, 0.24), DIRT_RAMP, 0.48, false, 0.0)

	var mesh := _st.commit()
	var shader := Shader.new()
	shader.code = BOULDER_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("pixel_density", pixel_density)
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
	inst.name = "_Gen_BoulderMesh"
	inst.mesh = mesh
	_model.add_child(inst)


func _add_stone(center: Vector3, extents: Vector3, ramp: Array[Color], base_tone: float, allow_moss: bool, moss_thresh: float) -> void:
	var phi: float = (1.0 + sqrt(5.0)) / 2.0
	var raw: Array[Vector3] = [
		Vector3(-1,  phi,  0), Vector3( 1,  phi,  0), Vector3(-1, -phi,  0), Vector3( 1, -phi,  0),
		Vector3( 0, -1,  phi), Vector3( 0,  1,  phi), Vector3( 0, -1, -phi), Vector3( 0,  1, -phi),
		Vector3( phi,  0, -1), Vector3( phi,  0,  1), Vector3(-phi,  0, -1), Vector3(-phi,  0,  1),
	]
	var verts: Array[Vector3] = []
	for v: Vector3 in raw:
		var u := v.normalized()
		var y_scale: float = 0.52 if u.y < -0.2 else 1.0
		var p := Vector3(u.x * extents.x, u.y * extents.y * y_scale, u.z * extents.z) * _rng.randf_range(0.84, 1.16)
		verts.append(center + p)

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
		var col: Color = _ramp(ramp, base_tone + n.y * 0.25 + _rng.randf_range(-0.08, 0.08))
		if allow_moss and n.y > moss_thresh and _rng.randf() < moss_coverage:
			col = col.lerp(_ramp(LICHEN_RAMP, _rng.randf_range(0.35, 0.85)), 0.80)
		elif n.y < -0.15 and _rng.randf() < 0.45:
			col = col.lerp(_ramp(DIRT_RAMP, 0.45), 0.55)
		faces.append(f)
		colors.append(col)

	_emit(faces, colors, 0.65)


func _face(a: Vector3, b: Vector3, c: Vector3, centre: Vector3) -> Array:
	var n := (c - a).cross(b - a).normalized()
	if n.dot((a + b + c) / 3.0 - centre) < 0.0:
		return [a, c, b, -n]
	return [a, b, c, n]


func _ramp(ramp: Array[Color], t: float) -> Color:
	var f := clampf(t, 0.0, 1.0) * (ramp.size() - 1)
	var i := mini(int(f), ramp.size() - 2)
	return ramp[i].lerp(ramp[i + 1], f - i)


func _emit(faces: Array, colors: Array, ink: float = 0.6) -> void:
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
