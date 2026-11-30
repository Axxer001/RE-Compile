extends Node3D
## A node portal [Sir, 2026-11-29; docs/plan-map1-hills.md §5]: built original and low-poly from Sir's
## reference (never the image itself): a tall stone Gothic arch on a short flight of steps, red roses
## climbing both pillars, a cyan nebula fog filling the arch with three interlocking rings of light
## turning slowly, sparkles, and low mist rolling over the steps.
##   kind "node"  a way on (cyan)        "boss"  the way to the Boss node (violet)
##   kind "back"  the way back: dimmer and pale
## Solid [Sir, 2026-11-30]: a box over the arch and its steps stops the player; the only way in is [F]
## (portal_entry.gd), which turns the box off for its walk in. A portal that appears round the player
## stays open until the player is clear of it (arm), so it never traps or shoves them.

const FILL_SHADER := preload("res://assets/shaders/map1/spatial_portal_fill.gdshader")
const MIST_SHADER := "res://assets/shaders/map1/mist.gdshader"
const OPEN_W := 2.6              # the opening between the pillars
const PILLAR_H := 3.4            # to the springing of the arch
const STEP_H := 0.22
const STEPS := 3
const SOLID := Vector3(2.55, 7.2, 1.35) # the collider: half width, height, half depth (vesper_gate.obj: 2.51 x 7.16 x 1.31)
const CLEAR := 0.45                     # the player (0.3 m round) this far outside the box: clear of it
const LOOK := {
	"node": {"tint": Color(0.3, 0.88, 1.0), "deep": Color(0.04, 0.16, 0.38), "rose": Color(0.62, 0.06, 0.08), "ring": Color(0.55, 0.95, 1.0), "energy": 1.0},
	"boss": {"tint": Color(0.7, 0.45, 1.0), "deep": Color(0.14, 0.04, 0.3), "rose": Color(0.55, 0.04, 0.1), "ring": Color(0.85, 0.7, 1.0), "energy": 1.1},
	"back": {"tint": Color(0.72, 0.8, 0.86), "deep": Color(0.14, 0.16, 0.2), "rose": Color(0.78, 0.62, 0.64), "ring": Color(0.85, 0.88, 0.92), "energy": 0.55},
}

const MASONRY_END := 5.50
const IGNITION_END := MASONRY_END + 0.90
const SEAL_SECONDS := 2.20
var build_time := 0.0
var seal_time := 0.0
static var _soil_mesh: MultiMesh
var _soil: MultiMeshInstance3D
var _assembly: ShaderMaterial

var kind := "node"
var rings: Array[Node3D] = []
var body: StaticBody3D
var _shape: CollisionShape3D
var entering := false            # [F] pressed: the entry walks the player through, the box stays off
var sealed := false              # Breakthrough Chanting [2026-11-30]: a written-code lock (the rings turn chant-blue)
var _ring_mat: StandardMaterial3D
var barrier: Node3D              # the sealed portal's 5 m dome (seal_barrier.gd)
var _ring_color := Color.WHITE

## A portal of `kind` standing at `at` (its steps on the ground), facing `yaw` (the way it is walked into).
static func make(parent: Node3D, at: Vector3, yaw: float, kind_in := "node") -> Node3D:
	var p: Node3D = (load("res://scripts/world/node_portal.gd") as GDScript).new()
	p.kind = kind_in if LOOK.has(kind_in) else "node"
	p.name = "Portal_" + p.kind
	parent.add_child(p)
	p.global_position = at
	p.rotation.y = yaw
	p._build()
	return p

static var _leaf: StandardMaterial3D

static func arch_mesh() -> Mesh:
	return preload("res://assets/stillmoon_retro/vesper_ruin.obj")

## The apex of the arch (local), for the fill and the rings.
static func apex_y() -> float:
	var px := OPEN_W * 0.5 + 0.3
	return STEP_H * STEPS + PILLAR_H + 2.0 * px * sin(PI / 3.0) # an equilateral arch's rise: span x sin 60 degrees

## The solid box's world bounds (axis-aligned round the turned box): for the walkers' grid.
static func solid_aabb(portal: Node3D) -> AABB:
	return portal.global_transform * AABB(Vector3(-SOLID.x, 0, -SOLID.z), Vector3(SOLID.x * 2.0, SOLID.y, SOLID.z * 2.0))

func _build() -> void:
	var look: Dictionary = LOOK[kind]
	barrier = (load("res://scripts/world/seal_barrier.gd") as GDScript).new()
	add_child(barrier)
	barrier.fit_portal(arch_mesh().get_aabb().end.y + 1.1)
	body = StaticBody3D.new()
	body.name = "Solid"
	body.collision_layer = 1
	body.collision_mask = 0
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(SOLID.x * 2.0, SOLID.y, SOLID.z * 2.0)
	_shape.shape = box
	_shape.position = Vector3(0, SOLID.y * 0.5, 0)
	_shape.disabled = true # until arm() finds the player clear of it
	body.add_child(_shape)
	add_child(body)
	var arch := MeshInstance3D.new()
	arch.name = "Arch"
	arch.mesh = arch_mesh()
	arch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(arch)
	var base := STEP_H * STEPS
	var top := apex_y()
	# The fill: a nebula quad the shape of the opening.
	var fill := MeshInstance3D.new()
	fill.name = "Fill"
	var q := QuadMesh.new()
	q.size = Vector2(OPEN_W + 0.1, top - base - 0.15)
	fill.mesh = q
	var fm := ShaderMaterial.new()
	fm.shader = FILL_SHADER
	fm.set_shader_parameter("tint", look.tint)
	fm.set_shader_parameter("deep", look.deep)
	fm.set_shader_parameter("strength", float(look.energy))
	fill.material_override = fm
	fill.position = Vector3(0, base + (top - base) * 0.5 - 0.05, 0)
	fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fill)
	# Three interlocking rings of light, each turning slowly about its own axis.
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rm.albedo_color = Color(look.ring, 0.75 * float(look.energy))
	_ring_mat = rm
	_ring_color = rm.albedo_color
	rm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var centre := Vector3(0, base + (PILLAR_H + 0.3) * 0.62, 0)
	for i in 3:
		var holder := Node3D.new()
		holder.name = "Ring%d" % i
		holder.position = centre
		holder.rotation = Vector3(deg_to_rad(90.0), deg_to_rad(60.0 * i), 0) if i > 0 else Vector3.ZERO
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.92 + 0.05 * i
		tm.outer_radius = 0.98 + 0.05 * i
		tm.rings = 32
		tm.ring_segments = 4
		ring.mesh = tm
		ring.material_override = rm
		ring.rotation.x = deg_to_rad(90.0) # the torus lies in its holder's XY plane: facing out of the arch
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(ring)
		add_child(holder)
		rings.append(holder)
	# Roses climbing both pillars: red blooms and dark leaves on a loose spiral.
	var rose_mat := StandardMaterial3D.new()
	rose_mat.albedo_color = look.rose
	rose_mat.roughness = 0.8
	rose_mat.emission_enabled = true
	rose_mat.emission = look.rose
	rose_mat.emission_energy_multiplier = 0.5
	var bloom := SphereMesh.new()
	bloom.radius = 0.1
	bloom.height = 0.16
	bloom.radial_segments = 6
	bloom.rings = 3
	bloom.material = rose_mat
	if _leaf == null:
		_leaf = StandardMaterial3D.new()
		_leaf.albedo_color = Color(0.12, 0.24, 0.12)
		_leaf.roughness = 1.0
	var leaf := BoxMesh.new()
	leaf.size = Vector3(0.16, 0.03, 0.09)
	leaf.material = _leaf
	var blooms := []
	var leaves := []
	var r := RandomNumberGenerator.new()
	r.seed = 2611
	var px := OPEN_W * 0.5 + 0.3
	for s in [-1.0, 1.0]:
		for k in 16:
			var h := base + 0.2 + (PILLAR_H + 0.6) * k / 16.0
			var a := k * 1.9 + (0.0 if s > 0 else 1.3)
			var off := Vector3(cos(a) * 0.36, 0, sin(a) * 0.36)
			var at := Vector3(s * px, h, 0) + off
			if r.randf() < 0.65: blooms.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.8, 1.3)), at))
			leaves.append(Transform3D(Basis(Vector3.UP, a).rotated(Vector3.RIGHT, r.randf_range(-0.5, 0.5)), at + Vector3(0, -0.08, 0)))
	_multi(bloom, blooms, "Roses")
	_multi(leaf, leaves, "Leaves")
	# Sparkles drifting up through the arch.
	var sp := CPUParticles3D.new()
	sp.name = "Sparkles"
	sp.amount = 18
	sp.lifetime = 2.4
	sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sp.emission_box_extents = Vector3(OPEN_W * 0.45, (top - base) * 0.4, 0.2)
	sp.position = Vector3(0, base + (top - base) * 0.5, 0)
	sp.direction = Vector3.UP
	sp.spread = 25.0
	sp.gravity = Vector3.ZERO
	sp.initial_velocity_min = 0.15
	sp.initial_velocity_max = 0.45
	sp.scale_amount_min = 0.5
	sp.scale_amount_max = 1.0
	var dot := QuadMesh.new()
	dot.size = Vector2(0.05, 0.05)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	dm.albedo_color = Color(look.ring, 0.9 * float(look.energy))
	dot.material = dm
	sp.mesh = dot
	add_child(sp)
	# Low mist over the steps.
	if ResourceLoader.exists(MIST_SHADER):
		var mist_mat := ShaderMaterial.new()
		mist_mat.shader = load(MIST_SHADER)
		for k in 2:
			var mi := MeshInstance3D.new()
			mi.name = "Mist"
			var mq := QuadMesh.new()
			mq.size = Vector2(OPEN_W + 3.6, 1.1)
			mq.center_offset = Vector3(0, 0.45, 0)
			mi.mesh = mq
			mi.material_override = mist_mat
			mi.position = Vector3(0, 0.05, 1.0 - 1.4 * k)
			mi.rotation.y = 0.25 * (k * 2 - 1)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_entry_mist.append(mi)
	var light := OmniLight3D.new()
	light.name = "Glow"
	light.light_color = look.tint
	light.light_energy = 2.4 * float(look.energy)
	light.omni_range = 9.0
	light.shadow_enabled = false
	light.position = centre + Vector3(0, 0, 0.6)
	add_child(light)
	arch.mesh = preload("res://assets/stillmoon_retro/vesper_gate_assembly.res")
	_assembly = ShaderMaterial.new()
	_assembly.shader = preload("res://assets/shaders/map1/spatial_portal_assembly.gdshader")
	_assembly.set_shader_parameter("palette", preload("res://assets/stillmoon_retro/vesper_ruin_ink.png"))
	arch.material_override = _assembly
	_soil = MultiMeshInstance3D.new()
	_soil.multimesh = _soil_clumps(arch.mesh)
	var mud := ShaderMaterial.new()
	mud.shader = preload("res://assets/shaders/map1/spatial_portal_soil.gdshader")
	_soil.material_override = mud
	_soil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_soil.custom_aabb = AABB(Vector3(-4,-2,-3), Vector3(8,11,6))
	add_child(_soil)
	_draw_build()

# Sample exposed vertices on each stone once, then reuse one instanced draw per active gate.
static func _soil_clumps(masonry: ArrayMesh) -> MultiMesh:
	if _soil_mesh: return _soil_mesh
	var arrays := masonry.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var centers: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var anchors := {}
	for i in vertices.size():
		var code := centers[i]
		if vertices[i].z < (code.b - 0.5) * 4.0: continue
		if not anchors.has(code): anchors[code] = []
		if not anchors[code].has(vertices[i]): anchors[code].append(vertices[i])
	var clod := SphereMesh.new()
	clod.radius = 1.0
	clod.height = 2.0
	clod.radial_segments = 5
	clod.rings = 1
	_soil_mesh = MultiMesh.new()
	_soil_mesh.transform_format = MultiMesh.TRANSFORM_3D
	_soil_mesh.use_custom_data = true
	_soil_mesh.mesh = clod
	_soil_mesh.instance_count = anchors.size() * 6
	var rng := RandomNumberGenerator.new()
	rng.seed = 7931
	var index := 0
	for code: Color in anchors:
		var points: Array = anchors[code]
		for j in 6:
			var point: Vector3 = points[rng.randi_range(0, points.size()-1)]
			var next: Vector3 = points[rng.randi_range(0, points.size()-1)]
			point = point.lerp(next, rng.randf_range(0.1, 0.8))
			point.z = maxf(point.z, (code.b - 0.5) * 4.0) + 0.075
			_soil_mesh.set_instance_transform(index, Transform3D(Basis.IDENTITY, point))
			_soil_mesh.set_instance_custom_data(index, Color(code.r, code.g, point.y / 8.0, rng.randf()))
			index += 1
	return _soil_mesh

func can_interact() -> bool:
	return build_time >= IGNITION_END and (not sealed or seal_time >= SEAL_SECONDS)

func _draw_build() -> void:
	if _soil:
		if build_time >= IGNITION_END:
			_soil.queue_free()
			_soil = null
		else:
			_soil.material_override.set_shader_parameter("seconds", build_time)
	if _assembly:
		if build_time < MASONRY_END:
			_assembly.set_shader_parameter("seconds", build_time)
		else:
			$Arch.mesh = arch_mesh()
			$Arch.material_override = null
			_assembly = null
	var power := smoothstep(MASONRY_END, IGNITION_END, build_time)
	$Fill.visible = power > 0.0
	$Fill.material_override.set_shader_parameter("ignition", power)
	$Glow.light_energy = 2.4 * float(LOOK[kind].energy) * power
	for ring in rings:
		ring.visible = power > 0.0
		ring.scale = Vector3.ONE * maxf(0.001, power)
	$Sparkles.emitting = power > 0.25
	var vines := smoothstep(3.05, MASONRY_END, build_time)
	for plant in [$Roses, $Leaves]:
		plant.visible = vines > 0.0
		plant.scale.y = maxf(0.001, vines)
	for mist in _entry_mist:
		mist.visible = build_time > 0.05
		mist.scale.y = maxf(0.001, smoothstep(0.05, 1.1, build_time))

## Breakthrough Chanting's lock [plan-breakthrough-chanting §1]: sealed, the rings burn chant-blue and the [F]
## prompt offers the chant; open again, they take back the portal's own colour.
func set_sealed(on: bool) -> void:
	if on == sealed: return
	sealed = on
	if _ring_mat: _ring_mat.albedo_color = Color(0.25, 0.72, 1.0, 0.95) if on else _ring_color
	seal_time = 0.0
	if barrier:
		barrier.set_on(on)
		barrier.set_deployment(0.0)

## Whether the box stops the player now.
func solid() -> bool:
	return _shape != null and not _shape.disabled

func set_solid(on: bool) -> void:
	if _shape: _shape.disabled = not on

## Whether a player standing at `p` (world) is clear of the box.
func clear_of(p: Vector3) -> bool:
	var l := to_local(p)
	return absf(l.x) > SOLID.x + CLEAR or absf(l.z) > SOLID.z + CLEAR

## Each frame (map1.update): the box comes on once the player is clear of it, never while entering.
func arm(p: Vector3) -> void:
	if build_time >= MASONRY_END and not entering and not solid() and clear_of(p): set_solid(true)
	if barrier: barrier.arm(p)

## The farthest a player stopped against the box can stand from the portal's middle (a corner), so
## [F]'s reach covers anywhere round it.
static func reach() -> float:
	return Vector2(SOLID.x + CLEAR, SOLID.z + CLEAR).length() + 0.3

func _multi(mesh: Mesh, xforms: Array, nm: String) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size(): mm.set_instance_transform(i, xforms[i])
	var inst := MultiMeshInstance3D.new()
	inst.name = nm
	inst.multimesh = mm
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)

var _entry_start: Array[Basis] = []
var _entry_centre: Vector3
var _entry_mist: Array[MeshInstance3D] = []

func draw_entry(time: float, eye: Vector3) -> void:
	if _entry_start.is_empty():
		_entry_centre = rings[0].position
		for ring in rings: _entry_start.append(ring.basis.orthonormalized())
	var draw_in := smoothstep(0.10, 0.85, time)
	for i in _entry_mist.size():
		var mist := _entry_mist[i]
		mist.position.z = lerpf(1.0 - 1.4 * i, 0.0, draw_in)
		mist.position.y = 0.05 + 0.48 * draw_in
		mist.scale = Vector3(1.0 - 0.64 * draw_in, 1.0 + 0.75 * draw_in, 1.0)
	var target := to_local(eye)
	var direction := target - _entry_centre
	direction.y = 0
	if direction.length_squared() < 0.001: direction = Vector3.BACK
	var aligned := Basis.looking_at(direction.normalized())
	for i in rings.size():
		var pulse := sin(PI * clampf((time - 0.055 * i) / 0.23, 0, 1))
		var gather := smoothstep(0.10 + i * 0.04, 0.63, time)
		var rush := smoothstep(0.54 + 0.04 * i, 0.94, time)
		rings[i].position = _entry_centre.lerp(Vector3(0, target.y, 0), gather) + direction.normalized() * rush * (0.6 - 0.15*i)
		rings[i].basis = _entry_start[i].slerp(aligned, gather).scaled(Vector3.ONE * (1.0 + 0.20 * pulse + rush * (1.9 - 0.44 * i)))

func _process(delta: float) -> void:
	if entering: return
	var remaining := delta
	if build_time < IGNITION_END:
		var dt := minf(remaining, IGNITION_END - build_time)
		build_time = minf(IGNITION_END, build_time + dt)
		remaining -= dt
		_draw_build()
	if sealed and build_time >= IGNITION_END and seal_time < SEAL_SECONDS:
		seal_time = minf(SEAL_SECONDS, seal_time + remaining)
		barrier.set_deployment(smoothstep(0.0, SEAL_SECONDS, seal_time))
	for i in rings.size(): # slowly, each its own way
		rings[i].rotate_object_local(Vector3.FORWARD if i == 0 else Vector3.UP, delta * (0.35 + 0.12 * i) * (1.0 if i % 2 == 0 else -1.0))
