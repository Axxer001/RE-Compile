extends RefCounted
## Soul Shackle's Soul Field [Sir, 2026-11-30; docs/plan-mortis-boss.md]: a 15 m disc on the ground
## round where Mortis stood, for 15 s. Inside it the player is slowed (Mov Spd x mov_mult) [default:
## the spec's "MP regen halves" has nothing to act on, the game has no passive MP regen; flagged].
## The world asks inside() each tick and applies the slow; the disc moves with the arena's wrap.

const FADE_S := 0.6
const COLOR := Color(0.32, 0.95, 0.72)

var root: Node3D                 # visuals parent (null = headless)
var centre := Vector3.INF
var radius := 15.0
var until := -INF
var born := -INF
var mov_mult := 0.7
var node: MeshInstance3D
var _mat: StandardMaterial3D
var fields := 0                  # laid (tests)

func start(at: Vector3, r: float, duration: float, mult: float, now: float) -> void:
	centre = at
	radius = r
	born = now
	until = now + duration
	mov_mult = mult
	fields += 1
	if root != null:
		if node == null: _build()
		node.visible = true
		node.global_position = at + Vector3(0, 0.08, 0)
		node.scale = Vector3(r, 1.0, r)

func active(now: float) -> bool:
	return now < until

func inside(p: Vector3, now: float) -> bool:
	return active(now) and Vector2(p.x - centre.x, p.z - centre.z).length() <= radius

func end() -> void:
	until = -INF
	if node: node.visible = false

## Each frame: the fade in and out; hidden once over.
func tick(now: float) -> void:
	if node == null: return
	if not active(now):
		node.visible = false
		return
	var a := minf(clampf((now - born) / FADE_S, 0.0, 1.0), clampf((until - now) / FADE_S, 0.0, 1.0))
	_mat.albedo_color = Color(COLOR, 0.32 * a)

## The looping arena's wrap: the disc moves with the field round `p`.
func recentre(p: Vector3, period: float, half: float) -> void:
	if centre == Vector3.INF: return
	var d: Vector3 = centre - p
	var sh := Vector3(-period * signf(d.x) if absf(d.x) > half else 0.0, 0, -period * signf(d.z) if absf(d.z) > half else 0.0)
	if sh == Vector3.ZERO: return
	centre += sh
	if node: node.global_position += sh

func _build() -> void:
	node = MeshInstance3D.new()
	node.name = "SoulField"
	var cyl := CylinderMesh.new() # a unit disc, scaled to the radius
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 0.06
	cyl.radial_segments = 48
	cyl.rings = 1
	node.mesh = cyl
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.albedo_color = Color(COLOR, 0.0)
	_mat.emission_enabled = true
	_mat.emission = COLOR
	_mat.emission_energy_multiplier = 0.6
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = _mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring := MeshInstance3D.new() # the brighter edge
	ring.name = "Edge"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.97
	tm.outer_radius = 1.0
	tm.rings = 48
	tm.ring_segments = 4
	ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = COLOR
	rm.emission_enabled = true
	rm.emission = COLOR
	rm.emission_energy_multiplier = 2.0
	ring.material_override = rm
	ring.scale = Vector3(1.0, 0.05, 1.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(ring)
	root.add_child(node)
