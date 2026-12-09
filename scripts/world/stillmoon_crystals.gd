class_name StillmoonCrystals
extends Node3D
## Procedural low-poly glowing crystal clusters flanking the Stillmoon Heights stairs.

const BLUE_ALBEDO := Color("#5ec8ff")
const BLUE_EMISSION := Color("#3fa9ff")
const VIOLET_ALBEDO := Color("#a678ff")
const VIOLET_EMISSION := Color("#8a52ff")

var _mats: Array[StandardMaterial3D] = []
var _lights: Array[OmniLight3D] = []
var _t := 0.0


## Spawns crystal clusters along both sides of the stairs and returns the container node.
static func spawn(
	parent: Node3D,
	stairs_foot: Vector3,
	stairs_len: float,
	stairs_rise: float,
	stairs_half_w: float,
	seed_val := 404
) -> Node3D:
	var root := StillmoonCrystals.new()
	root.name = "StillmoonCrystals"
	parent.add_child(root)
	root._build(stairs_foot, stairs_len, stairs_rise, stairs_half_w, seed_val)
	return root


func _build(
	stairs_foot: Vector3,
	stairs_len: float,
	stairs_rise: float,
	stairs_half_w: float,
	seed_val: int
) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	var spire_mesh := _crystal_spire_mesh()
	var mat_blue := _crystal_material(BLUE_ALBEDO, BLUE_EMISSION)
	var mat_violet := _crystal_material(VIOLET_ALBEDO, VIOLET_EMISSION)
	_mats = [mat_blue, mat_violet]

	# Place clusters along both edges of the stairs every ~9 m
	var step_m := 9.0
	var along := 3.0
	var idx := 0
	while along <= stairs_len - 2.0:
		var y := stairs_rise * clampf(along / stairs_len, 0.0, 1.0)
		for side in [-1.0, 1.0]:
			var offset_x :float = side * (stairs_half_w + rng.randf_range(0.65, 1.15))
			var base_pos := stairs_foot + Vector3(offset_x, y - 0.15, -along + rng.randf_range(-0.8, 0.8))
			var use_violet := (idx + (0 if side < 0.0 else 1)) % 2 == 1
			var mat := mat_violet if use_violet else mat_blue
			var light_col := VIOLET_EMISSION if use_violet else BLUE_EMISSION
			_add_cluster(spire_mesh, mat, light_col, base_pos, rng)
		along += step_m
		idx += 1


func _add_cluster(
	spire_mesh: ArrayMesh,
	mat: StandardMaterial3D,
	light_col: Color,
	at: Vector3,
	rng: RandomNumberGenerator
) -> void:
	var cluster := Node3D.new()
	cluster.position = at
	add_child(cluster)

	var count := rng.randi_range(3, 5)
	for i in count:
		var mi := MeshInstance3D.new()
		mi.mesh = spire_mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		var is_main := i == 0
		var h := rng.randf_range(1.1, 1.65) if is_main else rng.randf_range(0.45, 0.95)
		var r := rng.randf_range(0.16, 0.24) if is_main else rng.randf_range(0.10, 0.16)
		var tilt := rng.randf_range(0.05, 0.18) if is_main else rng.randf_range(0.22, 0.52)
		var yaw := rng.randf() * TAU

		var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt) * Basis.from_scale(Vector3(r, h, r))
		var spread := Vector3.ZERO if is_main else Vector3(cos(yaw) * 0.24, -0.05, sin(yaw) * 0.24)
		mi.transform = Transform3D(b, spread)
		cluster.add_child(mi)

	var l := OmniLight3D.new()
	l.position = Vector3(0.0, 0.9, 0.0)
	l.light_color = light_col
	l.light_energy = 2.4
	l.omni_range = 6.5
	l.light_volumetric_fog_energy = 1.6
	l.shadow_enabled = false
	l.set_meta("phase", rng.randf() * TAU)
	cluster.add_child(l)
	_lights.append(l)


func _process(delta: float) -> void:
	_t += delta
	for i in _mats.size():
		var wave := 0.5 + 0.5 * sin(_t * 1.6 + float(i) * 1.4)
		_mats[i].emission_energy_multiplier = lerpf(2.2, 3.2, wave)
	for l in _lights:
		if is_instance_valid(l):
			var p := float(l.get_meta("phase", 0.0))
			l.light_energy = lerpf(1.9, 2.8, 0.5 + 0.5 * sin(_t * 1.6 + p))


static func _crystal_material(albedo: Color, emission: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = 0.22
	m.metallic = 0.15
	m.emission_enabled = true
	m.emission = emission
	m.emission_energy_multiplier = 2.6
	return m


## Low-poly 6-sided faceted crystal spire (height = 1.0, base radius = 1.0).
static func _crystal_spire_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 6
	var shoulder_y := 0.72
	var tip := Vector3(0.0, 1.0, 0.0)
	var base_r := 1.0
	var top_r := 0.72

	for i in sides:
		var a0 := TAU * float(i) / float(sides)
		var a1 := TAU * float((i + 1) % sides) / float(sides)
		var b0 := Vector3(cos(a0) * base_r, 0.0, sin(a0) * base_r)
		var b1 := Vector3(cos(a1) * base_r, 0.0, sin(a1) * base_r)
		var t0 := Vector3(cos(a0) * top_r, shoulder_y, sin(a0) * top_r)
		var t1 := Vector3(cos(a1) * top_r, shoulder_y, sin(a1) * top_r)

		# Side shaft quad (2 flat-shaded triangles)
		var n_side := (t0 - b0).cross(b1 - b0).normalized()
		st.set_normal(n_side)
		st.add_vertex(b0)
		st.add_vertex(b1)
		st.add_vertex(t0)

		st.set_normal(n_side)
		st.add_vertex(b1)
		st.add_vertex(t1)
		st.add_vertex(t0)

		# Pointed tip facet
		var n_tip := (tip - t0).cross(t1 - t0).normalized()
		st.set_normal(n_tip)
		st.add_vertex(t0)
		st.add_vertex(t1)
		st.add_vertex(tip)

	return st.commit()
