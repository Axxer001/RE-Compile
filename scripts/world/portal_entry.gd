extends Node
## Enter from either face: turn toward the opening, ease onto its centreline, walk
## through under the veil, then reveal the destination. Timed by the gameplay clock.

signal arrived

const ALIGN_S := 0.78
const WALK_S := 2.65
const LIGHT_FROM := 1.88
const SWAP_AT := 2.72
const END_S := 3.65
const GLOW_BOOST := 6.0          # the portal's own light swells to this many times its energy
const TINT := {"node": Color(0.55, 0.95, 1.0), "back": Color(0.9, 0.93, 0.96), "boss": Color(0.78, 0.6, 1.0)}

var player: Node3D
var held_rig: Node3D
var _held_rest: Transform3D
var _veil := ShaderMaterial.new()
var arrive_fn: Callable          # (to: int, kind: String) -> void: the world swap (main._m1_arrive)
var t := -1.0
var to := -1
var kind := "node"
var portal: Node3D               # the portal walked into (freed by the swap)
var _swapped := false
var _glow: OmniLight3D
var _from := Vector3.ZERO
var _approach := Vector3.ZERO
var _inward := Vector3.FORWARD
var _yaw0 := 0.0
var _pitch0 := 0.0
var _camera_offset := Vector2.ZERO
var _glow0 := 0.0
var _layer: CanvasLayer
var _light: ColorRect

func active() -> bool:
	return t >= 0.0

func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 89 # under the death sequence's 90
	add_child(_layer)
	_light = ColorRect.new()
	_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_light.set_anchors_preset(Control.PRESET_FULL_RECT)
	_light.color = Color(1, 1, 1, 0)
	_veil.shader = preload("res://assets/shaders/map1/portal_crossing.gdshader")
	_light.material = _veil
	_layer.add_child(_light)
	_layer.visible = false

## Starts the entry into `portal_node` (leading to tree node `to_id`, of `kind_in`).
func start(portal_node: Node3D, to_id: int, kind_in: String) -> void:
	if active(): return
	t = 0.0
	portal = portal_node
	if player and is_instance_valid(portal):
		_from = player.global_position
		var outward := portal.global_transform.basis.z.slide(Vector3.UP).normalized()
		var side := (_from - portal.global_position).dot(outward)
		if absf(side) < 0.01: side = player.global_transform.basis.z.dot(outward)
		if side < 0.0: outward = -outward
		_inward = -outward
		_approach = portal.global_position + outward * 1.55
		_yaw0 = player.yaw
		_pitch0 = player.pitch
		_camera_offset = Vector2(player.camera.h_offset, player.camera.v_offset)
	if held_rig: _held_rest = held_rig.transform
	_veil.set_shader_parameter("seconds", 0.0)
	to = to_id
	kind = kind_in if TINT.has(kind_in) else "node"
	_swapped = false
	_glow = portal.get_node_or_null("Glow") as OmniLight3D if is_instance_valid(portal) else null
	if is_instance_valid(portal) and portal.has_method("set_solid"): # the walk in passes through its box
		portal.entering = true
		portal.set_solid(false)
	_glow0 = _glow.light_energy if _glow else 0.0
	var c: Color = TINT[kind]
	_light.color = Color(c.r, c.g, c.b, 0.0)
	_layer.visible = true

## The beat at time s: {walk, light} 0..1 and whether the swap is due, pure for tests.
static func at(s: float) -> Dictionary:
	var light := 0.0
	if s < SWAP_AT: light = smoothstep(LIGHT_FROM, SWAP_AT, s)
	else: light = 1.0 - smoothstep(SWAP_AT + 0.15, END_S, s)
	return {"walk": smoothstep(ALIGN_S * 0.7, WALK_S, s), "light": light, "swap": s >= SWAP_AT, "done": s >= END_S}

## One step on the game clock (main.simulate calls it while active; the player's input is locked).
func step(delta: float) -> void:
	if not active(): return
	t += delta
	var b := at(t)
	_light.color.a = b.light
	var fx_time := lerpf(0.0, 0.95, smoothstep(0.0, SWAP_AT, t)) if t < SWAP_AT else lerpf(0.95, 1.7, smoothstep(SWAP_AT, END_S, t))
	_veil.set_shader_parameter("seconds", fx_time)
	if held_rig and not held_rig.on_ground:
		var lag := sin(PI * smoothstep(0.0, SWAP_AT, t))
		var catch_up := sin(PI * smoothstep(SWAP_AT, END_S, t))
		held_rig.transform = _held_rest.translated_local(Vector3(0, -0.035 * lag, 0.072 * lag - 0.043 * catch_up))
		held_rig.rotate_object_local(Vector3.RIGHT, -0.09 * lag + 0.055 * catch_up)
	if not _swapped:
		if is_instance_valid(portal) and player != null: # walk on into it
			_walk_through(float(b.walk))
			if portal.has_method("draw_entry"): portal.draw_entry(fx_time, player.camera.global_position)
		if _glow and is_instance_valid(_glow): _glow.light_energy = _glow0 * (1.0 + (GLOW_BOOST - 1.0) * smoothstep(0.0, SWAP_AT, t))
	if b.swap and not _swapped:
		_swapped = true
		if player:
			player.camera.h_offset = _camera_offset.x
			player.camera.v_offset = _camera_offset.y
		portal = null
		_glow = null
		if arrive_fn.is_valid(): arrive_fn.call(to, kind)
		arrived.emit()
	if b.done:
		if held_rig and not held_rig.on_ground: held_rig.transform = _held_rest
		t = -1.0
		_layer.visible = false

func _walk_through(u: float) -> void:
	# A quadratic curve meets the doorway along its normal, even from beside a pillar.
	var centre := portal.global_position
	var point := _from.lerp(_approach, u).lerp(_approach.lerp(centre, u), u)
	var flat := player.global_position
	player.global_position = Vector3(point.x, flat.y, point.z)
	player.velocity = Vector3.ZERO
	var sight := (centre - player.global_position).slide(Vector3.UP)
	var facing := _inward if sight.length_squared() < 0.0001 else sight.normalized().lerp(_inward, smoothstep(0.2, 0.94, u)).normalized()
	var turn := smoothstep(0.0, ALIGN_S, t)
	var envelope := sin(PI * u)
	var stride := u * TAU * 1.65
	player._look_queue = Vector2.ZERO
	player.yaw = lerp_angle(_yaw0, atan2(-facing.x, -facing.z), turn)
	player.pitch = lerp_angle(_pitch0, 0.06 * (1.0-u), turn)
	player.apply_look()
	player.camera.h_offset = _camera_offset.x + 0.041 * envelope * sin(stride)
	player.camera.v_offset = _camera_offset.y + 0.025 * envelope * sin(2.0 * stride)

## Tests: play the rest now (the swap included).
func finish() -> void:
	while active(): step(1.0 / 60.0)

## How much of the screen the light covers now (0..1), for tests and evidence.
func light() -> float:
	return _light.color.a if _layer.visible else 0.0
