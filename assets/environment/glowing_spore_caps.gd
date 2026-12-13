@tool
class_name GlowingSporeCaps
extends StaticBody3D

## ENV_FLORA_04 - Glowing Spore-Caps (Arcadea: The Lost Grimoire, Godot 4)
## Standalone 360° randomized scatter: Glowing Amber (#D68322) & Shadow Purple (#3F234A) mushrooms.

const GLOWING_AMBER := Color("#d68322")
const SHADOW_PURPLE := Color("#3f234a")
const MOSSY_BASE := Color("#3b4d22")

const AMBER_RAMP: Array[Color] = [
	Color("#9c5811"),
	Color("#c27219"),
	Color("#d68322"),
	Color("#eb9b38"),
	Color("#f7b85e"),
]
const PURPLE_RAMP: Array[Color] = [
	Color("#291530"),
	Color("#3f234a"),
	Color("#583366"),
	Color("#754887"),
	Color("#9462a8"),
]
const STEM_RAMP: Array[Color] = [
	Color("#9e8356"),
	Color("#bfa373"),
	Color("#dec392"),
	Color("#f5e1b8"),
]
const GRASS_RAMP: Array[Color] = [
	Color("#2b3818"),
	Color("#3b4d22"),
	Color("#4f662e"),
	Color("#66823c"),
]

const SPORE_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;

uniform float pixel_density = 22.0;
uniform float brightness = 1.22;
uniform vec3 amber_glow : source_color = vec3(0.95, 0.58, 0.16);
uniform vec3 purple_glow : source_color = vec3(0.66, 0.36, 0.88);
uniform float glow_strength = 1.75;
uniform float pulse_speed = 1.85;

varying vec3 v_pos;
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
	v_pos = VERTEX;
	v_uv = UV;
}

void fragment() {
	vec3 q_pos = floor(v_pos * pixel_density) / pixel_density;
	float tex = smooth_noise(q_pos * 3.0) * 0.65 + smooth_noise(q_pos * 6.0) * 0.35;
	float q_tex = mix(tex, floor(tex * 5.0) / 5.0, 0.50);
	float tex_shade = mix(0.84, 1.22, q_tex);

	vec3 base = clamp(COLOR.rgb * tex_shade * brightness, 0.0, 1.0);

	// UV.x encodes glow mode: 0.0 = stem/grass, 0.5 = amber cap, 1.0 = purple cap
	float is_cap = step(0.25, v_uv.x);
	vec3 g_col = v_uv.x > 0.75 ? purple_glow : amber_glow;
	float rim_boost = mix(0.65, 1.15, v_uv.y);
	float pulse = 0.88 + 0.12 * sin(TIME * pulse_speed + v_pos.x * 4.5 + v_pos.z * 3.5);
	float g_amt = is_cap * rim_boost * glow_strength * pulse;

	ALBEDO = mix(base, g_col, clamp(g_amt * 0.42, 0.0, 0.80));
	EMISSION = g_col * g_amt;
	ROUGHNESS = 0.82;
	METALLIC = 0.0;
}
"""

@export var scatter_seed: int = 504:
	set(v):
		scatter_seed = v
		_rebuild()
@export var randomize_on_ready: bool = false
@export_range(0.4, 3.0, 0.05) var scatter_scale: float = 1.0:
	set(v):
		scatter_scale = v
		_rebuild()

@export_group("Randomized Scatter")
@export_range(3, 24, 1) var min_mushrooms: int = 5:
	set(v):
		min_mushrooms = mini(v, max_mushrooms)
		_rebuild()
@export_range(4, 32, 1) var max_mushrooms: int = 13:
	set(v):
		max_mushrooms = maxi(v, min_mushrooms)
		_rebuild()
@export_range(0.35, 4.5, 0.1) var spread_radius: float = 1.35:
	set(v):
		spread_radius = v
		_rebuild()
@export_range(0.05, 0.8, 0.05) var min_spacing: float = 0.24:
	set(v):
		min_spacing = v
		_rebuild()
@export_range(0.0, 1.0, 0.05) var purple_ratio: float = 0.42:
	set(v):
		purple_ratio = v
		_rebuild()

@export_group("Glow & Shading")
@export var amber_glow_color: Color = Color("#f29629"):
	set(v):
		amber_glow_color = v
		_rebuild()
@export var purple_glow_color: Color = Color("#a85ce0"):
	set(v):
		purple_glow_color = v
		_rebuild()
@export_range(0.0, 3.5, 0.05) var glow_strength: float = 1.75:
	set(v):
		glow_strength = v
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
	_model.name = "_Gen_GlowingSporeCaps"
	_model.scale = Vector3.ONE * scatter_scale
	add_child(_model)
	_build_model()

	var col := CollisionShape3D.new()
	col.name = "_Gen_MushroomCollider"
	var shape := CylinderShape3D.new()
	shape.radius = spread_radius * scatter_scale
	shape.height = 1.15 * scatter_scale
	col.shape = shape
	col.position.y = 0.58 * scatter_scale
	add_child(col)


func _build_model() -> void:
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_line = SurfaceTool.new()
	_line.begin(Mesh.PRIMITIVE_TRIANGLES)

	var count: int = _rng.randi_range(min_mushrooms, max_mushrooms)
	var placed: Array[Vector3] = []

	for i: int in count:
		# Size tier: 0 = tall hero cap, 1 = medium cap, 2 = small sprout cap
		var roll: float = _rng.randf()
		var tier: int = 0 if (i == 0 or roll < 0.22) else (1 if roll < 0.62 else 2)
		var h: float
		var cap_r: float
		match tier:
			0:
				h = _rng.randf_range(0.88, 1.22)
				cap_r = _rng.randf_range(0.28, 0.36)
			1:
				h = _rng.randf_range(0.50, 0.80)
				cap_r = _rng.randf_range(0.17, 0.24)
			_:
				h = _rng.randf_range(0.24, 0.44)
				cap_r = _rng.randf_range(0.09, 0.15)

		# Rejection-sampled random spot within spread_radius (allows natural tight sub-clusters)
		var base_p := Vector3.ZERO
		for _attempt: int in 14:
			var ang: float = _rng.randf_range(0.0, TAU)
			var dist: float = sqrt(_rng.randf()) * spread_radius
			var cand := Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
			var clear: bool = true
			for prev: Vector3 in placed:
				if cand.distance_to(prev) < (min_spacing + cap_r * 0.45):
					clear = false
					break
			if clear or _attempt == 13:
				base_p = cand
				break

		placed.append(base_p)

		var lean_ang: float = _rng.randf_range(0.0, TAU)
		var lean_dist: float = h * _rng.randf_range(0.14, 0.32)
		var lean_v := Vector3(cos(lean_ang) * lean_dist, 0.0, sin(lean_ang) * lean_dist)
		var kind: int = 2 if _rng.randf() < purple_ratio else 1

		_add_mushroom(base_p, lean_v, h, cap_r, kind)

		# Tuck 2–3 Mossy Base grass blades directly around each mushroom's root base
		var blades: int = _rng.randi_range(2, 4)
		for b: int in blades:
			var b_ang: float = (TAU / float(blades)) * float(b) + _rng.randf_range(-0.35, 0.35)
			var root_off := Vector3(cos(b_ang), 0.0, sin(b_ang)) * (cap_r * 0.28)
			_add_grass_blade(
				base_p + root_off - Vector3(0.0, 0.01, 0.0),
				b_ang,
				_rng.randf_range(0.14, 0.26),
				_rng.randf_range(0.020, 0.032),
				_rng.randf_range(0.05, 0.12)
			)

	var mesh := _st.commit()
	var shader := Shader.new()
	shader.code = SPORE_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("pixel_density", pixel_density)
	mat.set_shader_parameter("brightness", brightness)
	mat.set_shader_parameter("amber_glow", amber_glow_color)
	mat.set_shader_parameter("purple_glow", purple_glow_color)
	mat.set_shader_parameter("glow_strength", glow_strength)
	mesh.surface_set_material(0, mat)

	if outline_width > 0.0:
		_line.commit(mesh)
		var ink := StandardMaterial3D.new()
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color = Color("#17111c")
		ink.cull_mode = BaseMaterial3D.CULL_FRONT
		mesh.surface_set_material(1, ink)

	var inst := MeshInstance3D.new()
	inst.name = "_Gen_SporeCapsMesh"
	inst.mesh = mesh
	_model.add_child(inst)


# --- MUSHROOM & GRASS BUILDERS -------------------------------------------

func _add_mushroom(base_p: Vector3, lean_v: Vector3, height: float, cap_r: float, kind: int) -> void:
	var p0 := base_p - Vector3(0.0, 0.03, 0.0)
	var p1 := base_p + lean_v * 0.35 + Vector3(0.0, height * 0.36, 0.0)
	var p2 := base_p + lean_v * 0.78 + Vector3(0.0, height * 0.72, 0.0)
	var p3 := base_p + lean_v + Vector3(0.0, height, 0.0)

	var r_base: float = cap_r * 0.28
	var r_mid: float = cap_r * 0.21
	var r_neck: float = cap_r * 0.18
	_add_stem([p0, p1, p2, p3], [r_base, r_mid, r_neck, r_neck * 1.15])

	var stem_dir := (p3 - p2).normalized()
	var cap_up := Vector3.UP.lerp(stem_dir, 0.35).normalized()
	var ref_x := Vector3.RIGHT if absf(cap_up.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var cap_side := cap_up.cross(ref_x).normalized()
	var cap_fwd := cap_side.cross(cap_up).normalized()

	var ramp: Array[Color] = PURPLE_RAMP if kind == 2 else AMBER_RAMP
	var glow_uv_x: float = 1.0 if kind == 2 else 0.5
	var spot_col: Color = Color("#d8b8f5") if kind == 2 else Color("#fae8b6")

	var sides: int = 9
	var cap_h: float = cap_r * 0.62
	var apex := p3 + cap_up * cap_h
	var under_c := p3 - cap_up * (cap_r * 0.06)

	var rim_pts: Array[Vector3] = []
	var mid_pts: Array[Vector3] = []
	for s: int in sides:
		var a: float = (TAU / float(sides)) * float(s)
		var wav: float = _rng.randf_range(0.92, 1.08)
		var radial := (cap_side * cos(a) + cap_fwd * sin(a))
		rim_pts.append(p3 + radial * (cap_r * wav))
		mid_pts.append(p3 + radial * (cap_r * 0.56 * wav) + cap_up * (cap_h * 0.55))

	var faces: Array = []
	var colors: Array = []
	var uvs: Array = []

	for s: int in sides:
		var t: int = (s + 1) % sides
		var col_top := _ramp(ramp, 0.72 + _rng.randf_range(-0.08, 0.10))
		var col_rim := _ramp(ramp, 0.45 + _rng.randf_range(-0.08, 0.10))
		var col_gill := _ramp(STEM_RAMP, 0.75 if s % 2 == 0 else 0.45)

		faces.append(_face(apex, mid_pts[s], mid_pts[t], under_c))
		colors.append(col_top)
		uvs.append([Vector2(glow_uv_x, 0.35), Vector2(glow_uv_x, 0.65), Vector2(glow_uv_x, 0.65)])

		faces.append(_face(mid_pts[s], rim_pts[s], rim_pts[t], under_c))
		colors.append(col_rim)
		uvs.append([Vector2(glow_uv_x, 0.65), Vector2(glow_uv_x, 1.0), Vector2(glow_uv_x, 1.0)])

		faces.append(_face(mid_pts[s], rim_pts[t], mid_pts[t], under_c))
		colors.append(col_rim.lightened(0.06))
		uvs.append([Vector2(glow_uv_x, 0.65), Vector2(glow_uv_x, 1.0), Vector2(glow_uv_x, 0.65)])

		faces.append(_face(rim_pts[t], rim_pts[s], under_c, apex))
		colors.append(col_gill)
		uvs.append([Vector2(glow_uv_x, 0.45), Vector2(glow_uv_x, 0.45), Vector2(glow_uv_x, 0.25)])

		if s % 2 == 0:
			var spot_c: Vector3 = (mid_pts[s] + mid_pts[t] + rim_pts[s] + rim_pts[t]) * 0.25
			var f_n: Vector3 = (rim_pts[s] - mid_pts[s]).cross(mid_pts[t] - mid_pts[s]).normalized()
			if f_n.dot(spot_c - under_c) < 0.0:
				f_n = -f_n
			var sp_r: float = cap_r * _rng.randf_range(0.09, 0.14)
			var t1 := f_n.cross(cap_up).normalized() * sp_r
			var t2 := f_n.cross(t1).normalized() * sp_r
			var sp_pos := spot_c + f_n * 0.008
			var sp_uv := Vector2(glow_uv_x, 1.0)
			faces.append(_face(sp_pos + t1, sp_pos + t2, sp_pos - t1, under_c))
			colors.append(spot_col)
			uvs.append([sp_uv, sp_uv, sp_uv])
			faces.append(_face(sp_pos + t1, sp_pos - t1, sp_pos - t2, under_c))
			colors.append(spot_col)
			uvs.append([sp_uv, sp_uv, sp_uv])

	_emit(faces, colors, uvs, 0.55)


func _add_stem(pts: Array[Vector3], radii: Array[float]) -> void:
	var sides: int = 6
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
		var t_h: float = float(i) / float(rings.size() - 1)
		for s: int in sides:
			var t: int = (s + 1) % sides
			var col := _ramp(STEM_RAMP, lerpf(0.35, 0.85, t_h) + _rng.randf_range(-0.06, 0.06))
			faces.append(_face(rings[i][s], rings[i][t], rings[i + 1][t], c))
			colors.append(col)
			uvs.append([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
			faces.append(_face(rings[i][s], rings[i + 1][t], rings[i + 1][s], c))
			colors.append(col)
			uvs.append([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])

	_emit(faces, colors, uvs, 0.45)


func _add_grass_blade(root_p: Vector3, ang: float, height: float, half_w: float, tilt_out: float) -> void:
	var dir := Vector3(cos(ang), 0.0, sin(ang))
	var side := Vector3(-sin(ang), 0.0, cos(ang)) * half_w
	var mid := root_p + dir * (tilt_out * 0.45) + Vector3(0.0, height * 0.55, 0.0)
	var tip := root_p + dir * tilt_out + Vector3(0.0, height, 0.0)
	var ridge := mid - dir * 0.015
	var back_ref := root_p + dir * 0.5

	var col_b := _ramp(GRASS_RAMP, 0.32)
	var col_t := _ramp(GRASS_RAMP, 0.82)

	_emit(
		[_face(root_p, mid - side, ridge, back_ref), _face(root_p, ridge, mid + side, back_ref),
		 _face(mid - side, tip, ridge, back_ref), _face(ridge, tip, mid + side, back_ref)],
		[col_b, col_b.darkened(0.08), col_t, col_t.darkened(0.08)],
		[[Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO],
		 [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]],
		0.35
	)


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
