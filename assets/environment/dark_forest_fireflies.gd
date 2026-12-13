@tool
class_name DarkForestFireflies
extends Node3D

## ENV_FX_01 - Dark Forest Fireflies (Arcadea: The Lost Grimoire, Godot 4)
## Low-poly 3D fireflies with warm golden-amber lantern abdomens, subtle wings,
## and smooth 3D drifting flight via MultiMeshInstance3D.

const WARM_GOLD := Color("#ffcf48")
const AMBER_LANTERN := Color("#ff9f24")
const WARM_EMISSIVE := Color("#ffbe3b")
const BODY_DARK := Color("#241b16")
const WING_COLOR := Color("#a89f82")

const FIREFLY_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;

uniform float pixel_density = 28.0;
uniform float brightness = 1.25;
uniform float drift_speed = 1.05;
uniform float drift_radius = 0.42;
uniform float wing_speed = 14.0;
uniform float pulse_speed = 2.2;
uniform float lantern_glow = 2.20;

varying vec3 v_world_pos;
varying vec2 v_uv;

void vertex() {
	// UV.x encodes part type: 0.0 = dark thorax/head, 0.5 = wings, 1.0 = glowing lantern abdomen
	// UV.y encodes wing side (-1.0 left wing, +1.0 right wing, 0.0 body)
	vec3 phase = INSTANCE_CUSTOM.xyz;
	float sc = max(INSTANCE_CUSTOM.w, 0.35);

	// Flap left/right wings around the body axis
	float wing_flap = sin(TIME * wing_speed + phase.x * 3.0) * 0.45 * abs(UV.y);
	if (abs(UV.y) > 0.1) {
		VERTEX.y += wing_flap * 0.025;
	}

	VERTEX *= sc;

	// Compute smooth 3D drift path and face flight direction
	float t = TIME * drift_speed;
	vec3 pos_now = vec3(
		sin(t + phase.x) * drift_radius,
		sin(t * 1.3 + phase.y) * drift_radius * 0.55,
		cos(t * 0.88 + phase.z) * drift_radius
	);
	vec3 pos_next = vec3(
		sin(t + 0.05 + phase.x) * drift_radius,
		sin((t + 0.05) * 1.3 + phase.y) * drift_radius * 0.55,
		cos((t + 0.05) * 0.88 + phase.z) * drift_radius
	);

	vec3 vel = pos_next - pos_now;
	if (length(vel.xz) > 0.0001) {
		float yaw = atan(vel.x, vel.z);
		float cs = cos(yaw);
		float sn = sin(yaw);
		VERTEX.xz = mat2(vec2(cs, -sn), vec2(sn, cs)) * VERTEX.xz;
	}

	VERTEX += pos_now;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_uv = UV;
}

void fragment() {
	vec3 q_pos = floor(v_world_pos * pixel_density) / pixel_density;
	float is_lantern = step(0.75, v_uv.x);
	float pulse = 0.82 + 0.18 * sin(TIME * pulse_speed + q_pos.x * 6.0 + q_pos.z * 6.0 + q_pos.y * 4.0);

	ALBEDO = clamp(COLOR.rgb * brightness, 0.0, 1.0);
	EMISSION = COLOR.rgb * is_lantern * lantern_glow * pulse;
	ROUGHNESS = 0.65;
	METALLIC = 0.0;
}
"""

@export var firefly_seed: int = 901:
	set(v):
		firefly_seed = v
		_rebuild()
@export var randomize_on_ready: bool = false
@export_range(4, 100, 1) var firefly_count: int = 22:
	set(v):
		firefly_count = v
		_rebuild()
@export_range(0.4, 8.0, 0.1) var swarm_radius: float = 2.2:
	set(v):
		swarm_radius = v
		_rebuild()
@export_range(0.2, 3.5, 0.1) var min_height: float = 0.45:
	set(v):
		min_height = v
		_rebuild()
@export_range(0.5, 5.0, 0.1) var max_height: float = 2.0:
	set(v):
		max_height = maxi(v, min_height)
		_rebuild()
@export_range(0.5, 3.0, 0.05) var firefly_scale: float = 1.25:
	set(v):
		firefly_scale = v
		_rebuild()

@export_group("Warm Firefly Glow")
@export var lantern_color_primary: Color = Color("#ffcf48"):
	set(v):
		lantern_color_primary = v
		_rebuild()
@export var lantern_color_secondary: Color = Color("#ff9624"):
	set(v):
		lantern_color_secondary = v
		_rebuild()
@export_range(0.2, 4.5, 0.05) var lantern_glow: float = 2.20:
	set(v):
		lantern_glow = v
		_rebuild()

@export_group("Flight & Retro Shading")
@export_range(0.0, 4.0, 0.1) var drift_speed: float = 1.05:
	set(v):
		drift_speed = v
		_rebuild()
@export_range(0.0, 2.0, 0.05) var drift_radius: float = 0.42:
	set(v):
		drift_radius = v
		_rebuild()
@export_range(0.0, 30.0, 0.5) var wing_speed: float = 14.0:
	set(v):
		wing_speed = v
		_rebuild()
@export_range(0.2, 6.0, 0.1) var pulse_speed: float = 2.2:
	set(v):
		pulse_speed = v
		_rebuild()
@export_range(8.0, 48.0, 1.0) var pixel_density: float = 28.0:
	set(v):
		pixel_density = v
		_rebuild()

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	if not Engine.is_editor_hint() and randomize_on_ready:
		firefly_seed = randi()
	else:
		_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for child in get_children():
		if child.name.begins_with("_Gen_"):
			remove_child(child)
			child.queue_free()

	_rng.seed = firefly_seed

	var bug_mesh := _create_firefly_bug_mesh()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = bug_mesh
	mm.instance_count = firefly_count

	for i: int in firefly_count:
		var ang: float = _rng.randf_range(0.0, TAU)
		var dist: float = sqrt(_rng.randf()) * swarm_radius
		var pos := Vector3(
			cos(ang) * dist,
			_rng.randf_range(min_height, max_height),
			sin(ang) * dist
		)
		var sc: float = firefly_scale * _rng.randf_range(0.80, 1.30)
		var basis := Basis.IDENTITY.scaled(Vector3.ONE * sc)
		mm.set_instance_transform(i, Transform3D(basis, pos))

		var col: Color = lantern_color_primary.lerp(lantern_color_secondary, _rng.randf())
		mm.set_instance_color(i, col)

		mm.set_instance_custom_data(i, Color(
			_rng.randf_range(0.0, TAU),
			_rng.randf_range(0.0, TAU),
			_rng.randf_range(0.0, TAU),
			sc
		))

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "_Gen_FireflySwarm"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## Builds a tiny low-poly 3D firefly (dark head/thorax, glowing warm lantern tail, and 2 wings).
func _create_firefly_bug_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Dark head & thorax (+Z is forward)
	var head_tip := Vector3(0.0, -0.004, 0.036)
	var thorax_mid := Vector3(0.0, 0.002, 0.008)
	var waist := Vector3(0.0, 0.0, -0.004)
	var h_r: float = 0.014
	var h_u: float = 0.012
	var body_uv := Vector2(0.0, 0.0)

	var h_pts: Array[Vector3] = [
		thorax_mid + Vector3( h_r,  0.0,  0.0),
		thorax_mid + Vector3( 0.0,  h_u,  0.0),
		thorax_mid + Vector3(-h_r,  0.0,  0.0),
		thorax_mid + Vector3( 0.0, -h_u,  0.0),
	]
	for k: int in 4:
		var nk: int = (k + 1) % 4
		var fn := (h_pts[k] - head_tip).cross(h_pts[nk] - head_tip).normalized()
		for v: Vector3 in [head_tip, h_pts[k], h_pts[nk]]:
			st.set_normal(fn)
			st.set_color(BODY_DARK)
			st.set_uv(body_uv)
			st.add_vertex(v)

		var bn := (h_pts[nk] - waist).cross(h_pts[k] - waist).normalized()
		for v: Vector3 in [waist, h_pts[nk], h_pts[k]]:
			st.set_normal(bn)
			st.set_color(BODY_DARK)
			st.set_uv(body_uv)
			st.add_vertex(v)

	# 2. Glowing warm lantern abdomen (-Z rear)
	var tail_tip := Vector3(0.0, -0.006, -0.056)
	var ab_r: float = 0.022
	var ab_u: float = 0.018
	var ab_uv := Vector2(1.0, 0.0)
	var ab_c := Vector3(0.0, -0.002, -0.024)

	var a_pts: Array[Vector3] = [
		ab_c + Vector3( ab_r,  0.0,  0.0),
		ab_c + Vector3( 0.0,  ab_u,  0.0),
		ab_c + Vector3(-ab_r,  0.0,  0.0),
		ab_c + Vector3( 0.0, -ab_u,  0.0),
	]
	for k: int in 4:
		var nk: int = (k + 1) % 4
		var fn := (a_pts[nk] - waist).cross(a_pts[k] - waist).normalized()
		for v: Vector3 in [waist, a_pts[nk], a_pts[k]]:
			st.set_normal(fn)
			st.set_color(Color.WHITE) # multiplied by per-instance warm amber/gold color in shader
			st.set_uv(ab_uv)
			st.add_vertex(v)

		var tn := (a_pts[k] - tail_tip).cross(a_pts[nk] - tail_tip).normalized()
		for v: Vector3 in [tail_tip, a_pts[k], a_pts[nk]]:
			st.set_normal(tn)
			st.set_color(Color.WHITE)
			st.set_uv(ab_uv)
			st.add_vertex(v)

	# 3. Left & right angled low-poly wings
	for side_sign: float in [-1.0, 1.0]:
		var w_root := Vector3(side_sign * 0.008, 0.008, 0.006)
		var w_tip := Vector3(side_sign * 0.044, 0.016, -0.024)
		var w_back := Vector3(side_sign * 0.024, 0.012, -0.032)
		var w_uv := Vector2(0.5, side_sign)
		var w_n := Vector3(0.0, 1.0, 0.0)
		for v: Vector3 in [w_root, w_tip, w_back]:
			st.set_normal(w_n)
			st.set_color(WING_COLOR)
			st.set_uv(w_uv)
			st.add_vertex(v)

	var mesh := st.commit()
	var shader := Shader.new()
	shader.code = FIREFLY_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("pixel_density", pixel_density)
	mat.set_shader_parameter("drift_speed", drift_speed)
	mat.set_shader_parameter("drift_radius", drift_radius)
	mat.set_shader_parameter("wing_speed", wing_speed)
	mat.set_shader_parameter("pulse_speed", pulse_speed)
	mat.set_shader_parameter("lantern_glow", lantern_glow)
	mesh.surface_set_material(0, mat)
	return mesh
