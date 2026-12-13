@tool
class_name ArcaneNightBloom
extends StaticBody3D

## ENV_FLORA_02 - Arcane Night-Bloom (Arcadea: The Lost Grimoire, Godot 4)
## Full 360° 3D figurine: Deep Leaf rosette, curved stems, and glowing Mystic Violet & Arcane Cyan blossoms.

const ARCANE_CYAN := Color("#24757c")
const MYSTIC_VIOLET := Color("#523068")
const DEEP_LEAF := Color("#1b2923")

const LEAF_RAMP: Array[Color] = [
	Color("#14211c"),
	Color("#1b2923"),
	Color("#253b31"),
	Color("#325243"),
	Color("#426956"),
]
const VIOLET_RAMP: Array[Color] = [
	Color("#3a204d"),
	Color("#523068"),
	Color("#6f448c"),
	Color("#9260b5"),
	Color("#b884de"),
]
const CYAN_RAMP: Array[Color] = [
	Color("#185157"),
	Color("#24757c"),
	Color("#3499a3"),
	Color("#4ec2cc"),
	Color("#75e3ed"),
]

const FLORA_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;

uniform float pixel_density = 22.0;
uniform float brightness = 1.22;
uniform float sway_speed = 1.3;
uniform float sway_amount = 0.035;
uniform vec3 violet_glow : source_color = vec3(0.75, 0.48, 0.98);
uniform vec3 cyan_glow : source_color = vec3(0.28, 0.90, 0.96);
uniform float glow_strength = 1.85;
uniform float pulse_speed = 1.9;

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
	// UV.x encodes height/sway weight on stems/leaves, or radial tip weight on petals
	float h_weight = step(0.25, UV.y) > 0.5 ? clamp(VERTEX.y, 0.0, 1.2) : UV.x;
	float w = h_weight * h_weight;
	VERTEX.x += sin(TIME * sway_speed + VERTEX.z * 3.0) * w * sway_amount;
	VERTEX.z += cos(TIME * sway_speed * 0.85 + VERTEX.x * 3.0) * w * sway_amount * 0.7;
	v_pos = VERTEX;
}

void fragment() {
	vec3 q_pos = floor(v_pos * pixel_density) / pixel_density;
	float tex = smooth_noise(q_pos * 3.2) * 0.65 + smooth_noise(q_pos * 6.4) * 0.35;
	float q_tex = mix(tex, floor(tex * 5.0) / 5.0, 0.50);
	float tex_shade = mix(0.84, 1.22, q_tex);

	vec3 base = COLOR.rgb * tex_shade * brightness;

	// UV.y > 0.25 marks glowing petals & stamens (0.5 = violet, 1.0 = cyan)
	float is_glow = step(0.25, v_uv.y);
	vec3 g_col = v_uv.y > 0.75 ? cyan_glow : violet_glow;
	float petal_grad = smoothstep(0.10, 0.95, v_uv.x);
	float pulse = 0.88 + 0.12 * sin(TIME * pulse_speed + v_pos.x * 4.0);
	float g_amt = is_glow * petal_grad * glow_strength * pulse;

	ALBEDO = mix(base, g_col, clamp(g_amt * 0.45, 0.0, 0.85));
	EMISSION = g_col * g_amt;
	ROUGHNESS = 0.85;
	METALLIC = 0.0;
}
"""

@export var plant_seed: int = 502:
	set(v):
		plant_seed = v
		_rebuild()
@export_range(0.4, 2.5, 0.05) var plant_scale: float = 1.0:
	set(v):
		plant_scale = v
		_rebuild()
@export var violet_glow_color: Color = Color("#bf7af5"):
	set(v):
		violet_glow_color = v
		_rebuild()
@export var cyan_glow_color: Color = Color("#48e5f5"):
	set(v):
		cyan_glow_color = v
		_rebuild()
@export_range(0.0, 3.5, 0.05) var glow_strength: float = 1.85:
	set(v):
		glow_strength = v
		_rebuild()
@export_range(0.0, 3.0, 0.1) var sway_speed: float = 1.3:
	set(v):
		sway_speed = v
		_rebuild()
@export_range(0.0, 0.12, 0.005) var sway_amount: float = 0.035:
	set(v):
		sway_amount = v
		_rebuild()
@export_range(8.0, 36.0, 1.0) var pixel_density: float = 22.0:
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
	_rng.seed = plant_seed

	_model = Node3D.new()
	_model.name = "_Gen_NightBloom"
	_model.scale = Vector3.ONE * plant_scale
	add_child(_model)
	_build_model()

	var col := CollisionShape3D.new()
	col.name = "_Gen_PlantCollider"
	var shape := CylinderShape3D.new()
	shape.radius = 0.35 * plant_scale
	shape.height = 0.95 * plant_scale
	col.shape = shape
	col.position.y = 0.48 * plant_scale
	add_child(col)


func _build_model() -> void:
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_line = SurfaceTool.new()
	_line.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. 360° Deep Leaf basal rosette
	var leaf_count: int = 11
	for i: int in leaf_count:
		var is_inner: bool = (i % 2 == 1)
		var ang: float = (TAU / float(leaf_count)) * float(i) + _rng.randf_range(-0.14, 0.14)
		var length: float = _rng.randf_range(0.44, 0.58) if is_inner else _rng.randf_range(0.58, 0.78)
		var width: float = _rng.randf_range(0.09, 0.13)
		var pitch: float = _rng.randf_range(0.68, 0.92) if is_inner else _rng.randf_range(0.32, 0.52)
		var droop: float = _rng.randf_range(0.14, 0.24)
		var tone: float = lerpf(0.35, 0.85, float(i % 4) / 3.0)
		_add_rosette_leaf(ang, length, width, pitch, droop, tone)

	# 2. 5 curved stems with glowing Mystic Violet (kind=1) & Arcane Cyan (kind=2) bell blossoms
	var blooms: Array[Dictionary] = [
		{"ang": 0.35, "lean": 0.24, "h": 1.12, "scale": 0.24, "kind": 1},
		{"ang": 2.45, "lean": 0.32, "h": 0.94, "scale": 0.22, "kind": 1},
		{"ang": 4.25, "lean": 0.28, "h": 0.98, "scale": 0.22, "kind": 2},
		{"ang": 5.55, "lean": 0.36, "h": 0.78, "scale": 0.21, "kind": 2},
		{"ang": 1.35, "lean": 0.30, "h": 0.74, "scale": 0.19, "kind": 1},
	]

	for b: Dictionary in blooms:
		var ang: float = b["ang"]
		var lean: float = b["lean"]
		var h: float = b["h"]
		var sc: float = b["scale"]
		var kind: int = b["kind"]
		var dir := Vector3(cos(ang), 0.0, sin(ang))

		var p0 := Vector3(0.0, -0.02, 0.0)
		var p1 := dir * (lean * 0.35) + Vector3(0.0, h * 0.45, 0.0)
		var p2 := dir * (lean * 0.78) + Vector3(0.0, h * 0.82, 0.0)
		var p3 := dir * lean + Vector3(0.0, h, 0.0)

		_add_stem_tube([p0, p1, p2, p3], 0.022, 0.013)

		var bract_ang: float = ang + 1.2
		_add_small_bract(p1, bract_ang, 0.18, 0.04, p1.y / 1.15)

		var aim_dir := (p3 - p2 + Vector3(0.0, 0.08, 0.0)).normalized()
		_add_blossom(p3, aim_dir, sc, kind, h / 1.15)

	var mesh := _st.commit()
	var shader := Shader.new()
	shader.code = FLORA_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("pixel_density", pixel_density)
	mat.set_shader_parameter("brightness", brightness)
	mat.set_shader_parameter("sway_speed", sway_speed)
	mat.set_shader_parameter("sway_amount", sway_amount)
	mat.set_shader_parameter("violet_glow", violet_glow_color)
	mat.set_shader_parameter("cyan_glow", cyan_glow_color)
	mat.set_shader_parameter("glow_strength", glow_strength)
	mesh.surface_set_material(0, mat)

	if outline_width > 0.0:
		_line.commit(mesh)
		var ink := StandardMaterial3D.new()
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color = Color("#101715")
		ink.cull_mode = BaseMaterial3D.CULL_FRONT
		mesh.surface_set_material(1, ink)

	var inst := MeshInstance3D.new()
	inst.name = "_Gen_NightBloomMesh"
	inst.mesh = mesh
	_model.add_child(inst)


# --- GEOMETRY HELPERS ----------------------------------------------------

func _ramp(ramp: Array[Color], t: float) -> Color:
	var f := clampf(t, 0.0, 1.0) * (ramp.size() - 1)
	var i := mini(int(f), ramp.size() - 2)
	return ramp[i].lerp(ramp[i + 1], f - i)


func _face(a: Vector3, b: Vector3, c: Vector3, centre: Vector3) -> Array:
	var n := (c - a).cross(b - a).normalized()
	if n.dot((a + b + c) / 3.0 - centre) < 0.0:
		return [a, c, b, -n]
	return [a, b, c, n]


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


func _add_rosette_leaf(ang: float, length: float, half_w: float, pitch: float, droop: float, tone: float) -> void:
	var dir := Vector3(cos(ang), 0.0, sin(ang))
	var side := Vector3(-sin(ang), 0.0, cos(ang))

	var p0 := dir * 0.03 + Vector3(0.0, 0.01, 0.0)
	var p1 := dir * (length * 0.46) + Vector3(0.0, sin(pitch) * length * 0.55, 0.0)
	var p2 := dir * length + Vector3(0.0, maxf(0.02, sin(pitch) * length * 0.72 - droop), 0.0)

	var ridge1 := p1 + Vector3(0.0, 0.028, 0.0)
	var l1 := p1 - side * half_w
	var r1 := p1 + side * half_w
	var under := p1 - Vector3(0.0, 0.06, 0.0)

	var col_base: Color = _ramp(LEAF_RAMP, tone)
	var col_tip: Color = _ramp(LEAF_RAMP, tone + 0.16)

	var faces: Array = [
		_face(p0, l1, ridge1, under),
		_face(p0, ridge1, r1, under),
		_face(l1, p2, ridge1, under),
		_face(ridge1, p2, r1, under),
	]
	var colors: Array = [
		col_base.lightened(0.06),
		col_base.darkened(0.05),
		col_tip.lightened(0.08),
		col_tip.darkened(0.06),
	]
	var uv0 := Vector2(0.04, 0.0)
	var uv1 := Vector2(0.28, 0.0)
	var uv2 := Vector2(0.55, 0.0)
	var uvs: Array = [
		[uv0, uv1, uv1],
		[uv0, uv1, uv1],
		[uv1, uv2, uv1],
		[uv1, uv2, uv1],
	]
	_emit(faces, colors, uvs, 0.45)


func _add_small_bract(origin: Vector3, ang: float, length: float, half_w: float, sway_w: float) -> void:
	var dir := Vector3(cos(ang), 0.25, sin(ang)).normalized()
	var side := Vector3(-sin(ang), 0.0, cos(ang))
	var p1 := origin + dir * (length * 0.5)
	var p2 := origin + dir * length - Vector3(0.0, 0.03, 0.0)
	var ridge := p1 + Vector3(0.0, 0.015, 0.0)
	var under := p1 - Vector3(0.0, 0.05, 0.0)
	var col := _ramp(LEAF_RAMP, 0.65)

	var uv_a := Vector2(sway_w, 0.0)
	var uv_b := Vector2(sway_w + 0.12, 0.0)
	_emit(
		[_face(origin, p1 - side * half_w, ridge, under), _face(origin, ridge, p1 + side * half_w, under),
		 _face(p1 - side * half_w, p2, ridge, under), _face(ridge, p2, p1 + side * half_w, under)],
		[col, col.darkened(0.06), col.lightened(0.08), col],
		[[uv_a, uv_b, uv_b], [uv_a, uv_b, uv_b], [uv_b, uv_b, uv_b], [uv_b, uv_b, uv_b]],
		0.35
	)


func _add_stem_tube(pts: Array[Vector3], r_base: float, r_tip: float) -> void:
	var sides: int = 5
	var rings: Array = []
	var sway_vals: Array[float] = []

	for i: int in pts.size():
		var t: float = float(i) / float(pts.size() - 1)
		var pos: Vector3 = pts[i]
		var rad: float = lerpf(r_base, r_tip, t)
		var fwd: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var up_ref := Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.94 else Vector3.RIGHT
		var right := fwd.cross(up_ref).normalized()
		var up := right.cross(fwd).normalized()

		var ring: Array[Vector3] = []
		for s: int in sides:
			var a: float = (TAU / float(sides)) * float(s)
			ring.append(pos + (right * cos(a) + up * sin(a)) * rad)
		rings.append(ring)
		sway_vals.append(clampf(pos.y / 1.15, 0.0, 1.0))

	var faces: Array = []
	var colors: Array = []
	var uvs: Array = []
	for i: int in range(rings.size() - 1):
		var c: Vector3 = (pts[i] + pts[i + 1]) * 0.5
		var w0: float = sway_vals[i]
		var w1: float = sway_vals[i + 1]
		for s: int in sides:
			var t: int = (s + 1) % sides
			var col := _ramp(LEAF_RAMP, 0.45 + (0.15 if s % 2 == 0 else -0.05))
			faces.append(_face(rings[i][s], rings[i][t], rings[i + 1][t], c))
			colors.append(col)
			uvs.append([Vector2(w0, 0.0), Vector2(w0, 0.0), Vector2(w1, 0.0)])

			faces.append(_face(rings[i][s], rings[i + 1][t], rings[i + 1][s], c))
			colors.append(col)
			uvs.append([Vector2(w0, 0.0), Vector2(w1, 0.0), Vector2(w1, 0.0)])
	_emit(faces, colors, uvs, 0.45)


## Builds a 6-petal glowing bell/star flower with inner stamens.
func _add_blossom(center: Vector3, axis: Vector3, scale_r: float, kind: int, base_sway: float) -> void:
	var up_ref := Vector3.UP if absf(axis.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
	var side := axis.cross(up_ref).normalized()
	var up := side.cross(axis).normalized()

	var ramp: Array[Color] = CYAN_RAMP if kind == 2 else VIOLET_RAMP
	var glow_flag: float = 1.0 if kind == 2 else 0.5

	var calyx_base := center - axis * (scale_r * 0.22)
	for c_i: int in 4:
		var a0: float = (TAU / 4.0) * float(c_i)
		var a1: float = a0 + (TAU / 4.0)
		var p0 := center + (side * cos(a0) + up * sin(a0)) * (scale_r * 0.24)
		var p1 := center + (side * cos(a1) + up * sin(a1)) * (scale_r * 0.24)
		_emit(
			[_face(calyx_base, p0, p1, center)],
			[_ramp(LEAF_RAMP, 0.4)],
			[[Vector2(base_sway, 0.0), Vector2(base_sway, 0.0), Vector2(base_sway, 0.0)]],
			0.35
		)

	var petals: int = 6
	for i: int in petals:
		var a: float = (TAU / float(petals)) * float(i) + (0.25 if i % 2 == 1 else 0.0)
		var radial := (side * cos(a) + up * sin(a)).normalized()
		var tang := (-side * sin(a) + up * cos(a)).normalized()

		var p_base := center + radial * (scale_r * 0.14)
		var p_mid := center + axis * (scale_r * 0.46) + radial * (scale_r * 0.58)
		var p_tip := center + axis * (scale_r * 0.72) + radial * (scale_r * 1.05)
		var half_w: float = scale_r * 0.34
		var p_l := p_mid - tang * half_w
		var p_r := p_mid + tang * half_w
		var ridge := p_mid + radial * (scale_r * 0.06) - axis * (scale_r * 0.04)
		var back_ref := center - axis * 0.5

		var col_inner: Color = _ramp(ramp, 0.40)
		var col_outer: Color = _ramp(ramp, 0.90)

		var uv_b := Vector2(0.30, glow_flag)
		var uv_m := Vector2(0.72, glow_flag)
		var uv_t := Vector2(1.00, glow_flag)

		_emit(
			[_face(p_base, p_l, ridge, back_ref), _face(p_base, ridge, p_r, back_ref),
			 _face(p_l, p_tip, ridge, back_ref), _face(ridge, p_tip, p_r, back_ref)],
			[col_inner.lightened(0.06), col_inner, col_outer.lightened(0.10), col_outer],
			[[uv_b, uv_m, uv_m], [uv_b, uv_m, uv_m], [uv_m, uv_t, uv_m], [uv_m, uv_t, uv_m]],
			0.4
		)

	# 3 bright glowing stamen tips inside the blossom cup
	for s_i: int in 3:
		var sa: float = (TAU / 3.0) * float(s_i) + 0.5
		var s_rad := (side * cos(sa) + up * sin(sa)).normalized()
		var s_tip := center + axis * (scale_r * 0.65) + s_rad * (scale_r * 0.22)
		var s_base := center + axis * (scale_r * 0.15)
		var w_off := side * (scale_r * 0.03)
		var uv_s := Vector2(1.0, glow_flag)
		_emit(
			[_face(s_base - w_off, s_base + w_off, s_tip, center)],
			[Color.WHITE],
			[[uv_s, uv_s, uv_s]],
			0.0
		)
