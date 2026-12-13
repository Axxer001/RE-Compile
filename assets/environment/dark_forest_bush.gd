@tool
class_name ArcadeaDarkForestBush
extends StaticBody3D

## ENV_FLORA_03 - Dark Forest Bush (Arcadea: The Lost Grimoire, Godot 4)
## Standalone 360° 3D figurine replacing the berry briar:
## Layered Dark Foliage & Forest Green leaf mounds over gnarled bramble stems.

const DARK_FOLIAGE := Color("#1f3323")
const FOREST_GREEN := Color("#224225")
const MOSS_GREEN := Color("#486b33")
const BRAMBLE_WOOD := Color("#3e241a")

const FOLIAGE_RAMP: Array[Color] = [
	Color("#142417"),
	Color("#1f3323"),
	Color("#224225"),
	Color("#325733"),
	Color("#486b33"),
	Color("#5e8544"),
]
const WOOD_RAMP: Array[Color] = [
	Color("#24140e"),
	Color("#3e241a"),
	Color("#543326"),
	Color("#6b4333"),
]

const BUSH_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;

uniform float pixel_density = 20.0;
uniform float brightness = 1.22;
uniform float sway_speed = 1.15;
uniform float sway_amount = 0.022;

varying vec3 v_pos;
varying vec3 v_norm;
varying vec2 v_uv;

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
	v_uv = UV;
	v_norm = normalize(NORMAL);
	// UV.x encodes height-based wind sway weight (0 at root base, 1 at outer tips)
	float w = UV.x * UV.x;
	VERTEX.x += sin(TIME * sway_speed + VERTEX.z * 2.5) * w * sway_amount;
	VERTEX.z += cos(TIME * sway_speed * 0.85 + VERTEX.x * 2.5) * w * sway_amount * 0.7;
	v_pos = VERTEX;
}

void fragment() {
	vec3 q_pos = floor(v_pos * pixel_density) / pixel_density;
	float tex = smooth_noise(q_pos * 2.8) * 0.65 + smooth_noise(q_pos * 5.8) * 0.35;
	float q_tex = mix(tex, floor(tex * 5.0) / 5.0, 0.50);
	float tex_shade = mix(0.84, 1.24, q_tex);

	ALBEDO = clamp(COLOR.rgb * tex_shade * brightness, 0.0, 1.0);
	ROUGHNESS = 0.94;
	METALLIC = 0.0;
}
"""

@export var bush_seed: int = 503:
	set(v):
		bush_seed = v
		_rebuild()
@export var randomize_on_ready: bool = false
@export_range(0.4, 3.0, 0.05) var bush_scale: float = 1.0:
	set(v):
		bush_scale = v
		_rebuild()
@export_range(4, 9, 1) var lobe_count: int = 6:
	set(v):
		lobe_count = v
		_rebuild()
@export_range(0.0, 3.0, 0.1) var sway_speed: float = 1.15:
	set(v):
		sway_speed = v
		_rebuild()
@export_range(0.0, 0.08, 0.005) var sway_amount: float = 0.022:
	set(v):
		sway_amount = v
		_rebuild()
@export_range(8.0, 32.0, 1.0) var pixel_density: float = 20.0:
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
	if not Engine.is_editor_hint() and randomize_on_ready:
		bush_seed = randi()
	else:
		_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for child in get_children():
		if child.name.begins_with("_Gen_"):
			remove_child(child)
			child.queue_free()
	_rng.seed = bush_seed

	_model = Node3D.new()
	_model.name = "_Gen_DarkForestBush"
	_model.scale = Vector3.ONE * bush_scale
	add_child(_model)
	_build_model()

	var col := CollisionShape3D.new()
	col.name = "_Gen_BushCollider"
	var shape := SphereShape3D.new()
	shape.radius = 0.68 * bush_scale
	col.shape = shape
	col.position.y = 0.44 * bush_scale
	add_child(col)


func _build_model() -> void:
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_line = SurfaceTool.new()
	_line.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Gnarled woody bramble stems radiating inside the bush base
	var stem_count: int = 5
	for i: int in stem_count:
		var ang: float = (TAU / float(stem_count)) * float(i) + _rng.randf_range(-0.22, 0.22)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var perp := Vector3(-sin(ang), 0.0, cos(ang)) * _rng.randf_range(-0.10, 0.10)
		var p0 := Vector3(0.0, -0.02, 0.0)
		var p1 := dir * 0.20 + perp * 0.5 + Vector3(0.0, 0.24, 0.0)
		var p2 := dir * 0.42 + perp + Vector3(0.0, 0.46, 0.0)
		_add_wood_branch([p0, p1, p2], [0.055, 0.038, 0.020])

	# 2. Overlapping 360° faceted foliage mounds (tall center dome + surrounding cushions)
	var mounds: Array[Dictionary] = [
		{"pos": Vector3(0.0, 0.52, 0.0), "ext": Vector3(0.58, 0.48, 0.56), "tone": 0.58},
	]
	for i: int in lobe_count:
		var ang: float = (TAU / float(lobe_count)) * float(i) + _rng.randf_range(-0.24, 0.24)
		var dist: float = _rng.randf_range(0.32, 0.46)
		var rx: float = _rng.randf_range(0.36, 0.48)
		var ry: float = _rng.randf_range(0.28, 0.38)
		var rz: float = _rng.randf_range(0.36, 0.48)
		mounds.append({
			"pos": Vector3(cos(ang) * dist, ry * 0.85, sin(ang) * dist),
			"ext": Vector3(rx, ry, rz),
			"tone": lerpf(0.36, 0.56, float(i % 3) / 2.0),
		})

	for m: Dictionary in mounds:
		var m_pos: Vector3 = m["pos"]
		var m_ext: Vector3 = m["ext"]
		var m_tone: float = m["tone"]
		_add_foliage_mound(m_pos, m_ext, m_tone)

		# Broad V-ridged leaf sprays nestled around the outer & upper facets of each mound
		var spray_count: int = 3
		for s: int in spray_count:
			var s_ang: float = (TAU / float(spray_count)) * float(s) + _rng.randf_range(-0.4, 0.4)
			var elev: float = _rng.randf_range(0.15, 0.65)
			var out_n := Vector3(cos(s_ang) * cos(elev), sin(elev), sin(s_ang) * cos(elev)).normalized()
			var anchor := m_pos + Vector3(out_n.x * m_ext.x, out_n.y * m_ext.y, out_n.z * m_ext.z) * 0.86
			_add_leaf_spray(anchor, out_n, m_tone + 0.14)

	var mesh := _st.commit()
	var shader := Shader.new()
	shader.code = BUSH_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("pixel_density", pixel_density)
	mat.set_shader_parameter("brightness", brightness)
	mat.set_shader_parameter("sway_speed", sway_speed)
	mat.set_shader_parameter("sway_amount", sway_amount)
	mesh.surface_set_material(0, mat)

	if outline_width > 0.0:
		_line.commit(mesh)
		var ink := StandardMaterial3D.new()
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color = Color("#0f1a11")
		ink.cull_mode = BaseMaterial3D.CULL_FRONT
		mesh.surface_set_material(1, ink)

	var inst := MeshInstance3D.new()
	inst.name = "_Gen_BushMesh"
	inst.mesh = mesh
	_model.add_child(inst)


# --- GEOMETRY HELPERS ----------------------------------------------------

func _add_foliage_mound(center: Vector3, extents: Vector3, base_tone: float) -> void:
	var phi: float = (1.0 + sqrt(5.0)) / 2.0
	var raw: Array[Vector3] = [
		Vector3(-1,  phi,  0), Vector3( 1,  phi,  0), Vector3(-1, -phi,  0), Vector3( 1, -phi,  0),
		Vector3( 0, -1,  phi), Vector3( 0,  1,  phi), Vector3( 0, -1, -phi), Vector3( 0,  1, -phi),
		Vector3( phi,  0, -1), Vector3( phi,  0,  1), Vector3(-phi,  0, -1), Vector3(-phi,  0,  1),
	]
	var verts: Array[Vector3] = []
	for v: Vector3 in raw:
		var u := v.normalized()
		var y_scale: float = 0.55 if u.y < -0.15 else 1.0
		var p := Vector3(u.x * extents.x, u.y * extents.y * y_scale, u.z * extents.z) * _rng.randf_range(0.88, 1.12)
		verts.append(center + p)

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
		var a: Vector3 = verts[tri[0]]
		var b: Vector3 = verts[tri[1]]
		var c: Vector3 = verts[tri[2]]
		var f := _face(a, b, c, center)
		var n: Vector3 = f[3]
		var col := _ramp(FOLIAGE_RAMP, base_tone + n.y * 0.26 + _rng.randf_range(-0.07, 0.08))
		faces.append(f)
		colors.append(col)
		uvs.append([
			Vector2(clampf(a.y / 1.05, 0.0, 1.0), 0.0),
			Vector2(clampf(b.y / 1.05, 0.0, 1.0), 0.0),
			Vector2(clampf(c.y / 1.05, 0.0, 1.0), 0.0),
		])

	_emit(faces, colors, uvs, 0.55)


## Broad V-ridged 3-leaf spray tucked onto the bush contour (no spiky cones).
func _add_leaf_spray(anchor: Vector3, out_n: Vector3, tone: float) -> void:
	var up_ref := Vector3.UP if absf(out_n.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
	var side := out_n.cross(up_ref).normalized()
	var up := side.cross(out_n).normalized()
	var col := _ramp(FOLIAGE_RAMP, tone)

	var faces: Array = []
	var colors: Array = []
	var uvs: Array = []

	for k: int in range(-1, 2):
		var spread: float = float(k) * 0.52
		var leaf_dir := (out_n * 0.72 + side * spread + up * (0.35 - absf(spread) * 0.15)).normalized()
		var leaf_side := leaf_dir.cross(up).normalized()
		if leaf_side.length_squared() < 0.01:
			leaf_side = side

		var length: float = _rng.randf_range(0.18, 0.25)
		var half_w: float = length * 0.34
		var p_base := anchor - out_n * 0.02
		var p_mid := p_base + leaf_dir * (length * 0.48)
		var p_tip := p_base + leaf_dir * length - Vector3(0.0, 0.025, 0.0)
		var ridge := p_mid + up * 0.022
		var under := p_mid - out_n * 0.08

		var w0: float = clampf(p_base.y / 1.05, 0.0, 1.0)
		var w1: float = clampf(p_mid.y / 1.05, 0.0, 1.0)
		var w2: float = clampf(p_tip.y / 1.05, 0.0, 1.0)

		faces.append_array([
			_face(p_base, p_mid - leaf_side * half_w, ridge, under),
			_face(p_base, ridge, p_mid + leaf_side * half_w, under),
			_face(p_mid - leaf_side * half_w, p_tip, ridge, under),
			_face(ridge, p_tip, p_mid + leaf_side * half_w, under),
		])
		colors.append_array([col, col.darkened(0.06), col.lightened(0.08), col.darkened(0.04)])
		uvs.append_array([
			[Vector2(w0, 0.0), Vector2(w1, 0.0), Vector2(w1, 0.0)],
			[Vector2(w0, 0.0), Vector2(w1, 0.0), Vector2(w1, 0.0)],
			[Vector2(w1, 0.0), Vector2(w2, 0.0), Vector2(w1, 0.0)],
			[Vector2(w1, 0.0), Vector2(w2, 0.0), Vector2(w1, 0.0)],
		])

	_emit(faces, colors, uvs, 0.35)


func _add_wood_branch(pts: Array[Vector3], radii: Array[float]) -> void:
	var sides: int = 5
	var rings: Array = []
	for i: int in pts.size():
		var pos: Vector3 = pts[i]
		var rad: float = radii[i]
		var fwd: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var up_ref := Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.94 else Vector3.RIGHT
		var right := fwd.cross(up_ref).normalized()
		var up := right.cross(fwd).normalized()
		var ring: Array[Vector3] = []
		for s: int in sides:
			var a: float = (TAU / float(sides)) * float(s)
			ring.append(pos + (right * cos(a) + up * sin(a)) * rad)
		rings.append(ring)

	var faces: Array = []
	var colors: Array = []
	var uvs: Array = []
	for i: int in range(rings.size() - 1):
		var c: Vector3 = (pts[i] + pts[i + 1]) * 0.5
		for s: int in sides:
			var t: int = (s + 1) % sides
			var col := _ramp(WOOD_RAMP, 0.38 + (0.18 if s % 2 == 0 else -0.06))
			faces.append(_face(rings[i][s], rings[i][t], rings[i + 1][t], c))
			colors.append(col)
			uvs.append([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
			faces.append(_face(rings[i][s], rings[i + 1][t], rings[i + 1][s], c))
			colors.append(col)
			uvs.append([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])

	_emit(faces, colors, uvs, 0.45)


func _face(a: Vector3, b: Vector3, c: Vector3, centre: Vector3) -> Array:
	var n := (c - a).cross(b - a).normalized()
	if n.dot((a + b + c) / 3.0 - centre) < 0.0:
		return [a, c, b, -n]
	return [a, b, c, n]


func _ramp(ramp: Array[Color], t: float) -> Color:
	var f := clampf(t, 0.0, 1.0) * (ramp.size() - 1)
	var i := mini(int(f), ramp.size() - 2)
	return ramp[i].lerp(ramp[i + 1], f - i)


func _emit(faces: Array, colors: Array, uvs: Array, ink: float = 0.5) -> void:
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
