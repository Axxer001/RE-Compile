extends Node3D
## A sealed portal's magic barrier [Sir, 2026-11-30; docs/plan-breakthrough-chanting.md]: while a portal is sealed for
## Breakthrough Chanting, a chant-blue dome 5 m round it keeps the player off the portal (solid), and [F] reaches
## from its edge (REACH). When the seal breaks it goes at once (its dissolve comes later). Used by node portals and
## the Training Field's portal.
## Spawn safety (the portal's arm() rule): sealed with the player inside, the dome shows but its collider waits
## until the player is clear, so it never traps or shoves them; [F] works from inside too.

const R := 5.0                   # the dome's radius, from the portal's centre
const HEIGHT := 5.0
const REACH := R + 0.8           # [F] reaches a sealed portal this far (a player stopped against the dome)
const CLEAR := 0.5               # the player (0.3 m round) this far outside: clear of it
const SHADER := preload("res://assets/shaders/map1/spatial_seal_barrier.gdshader")

var deployment := 1.0
var on := false
var body: StaticBody3D
var _shape: CollisionShape3D
var _mesh: MeshInstance3D

func _ready() -> void:
	name = "SealBarrier"
	body = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	_shape = CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = R
	cyl.height = HEIGHT + 2.0
	_shape.shape = cyl
	_shape.position = Vector3(0, HEIGHT * 0.5, 0)
	_shape.disabled = true
	body.add_child(_shape)
	add_child(body)
	_mesh = MeshInstance3D.new()
	var dome := SphereMesh.new()
	dome.radius = R
	dome.height = HEIGHT * 2.0
	dome.is_hemisphere = true
	dome.radial_segments = 40
	dome.rings = 12
	_mesh.mesh = dome
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	_mesh.material_override = mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	visible = false

## Sealed or not: the dome shows (its collider waits for arm()), or goes with its collider.
func set_on(sealed: bool) -> void:
	if sealed == on: return
	on = sealed
	visible = sealed
	if not sealed and _shape: _shape.disabled = true

func fit_portal(height: float) -> void:
	var local_height := _mesh.mesh.get_aabb().size.y
	_mesh.scale.y = height / local_height
	(_mesh.material_override as ShaderMaterial).set_shader_parameter("local_height", local_height)
	var cylinder := _shape.shape as CylinderShape3D
	cylinder.height = height + 1.0
	_shape.position.y = (height - 1.0) * 0.5

func set_deployment(value: float) -> void:
	deployment = clampf(value, 0.0, 1.0)
	_mesh.visible = deployment > 0.0
	var material := _mesh.material_override as ShaderMaterial
	material.set_shader_parameter("deployment", deployment)

## Each frame: solid once the player is clear of it (never while they stand inside).
func arm(p: Vector3) -> void:
	if on and deployment >= 1.0 and _shape and _shape.disabled and clear_of(p): _shape.disabled = false

func clear_of(p: Vector3) -> bool:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length() > R + CLEAR

func solid() -> bool:
	return _shape != null and not _shape.disabled
