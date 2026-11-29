extends Node3D
## A hostile's death [Sir, 2026-11-29; docs/plan-death-animations.md §1]: the body warps into a column
## of blue flame that rises, thins and burns out, as if it became a soul and died out.
## Presentation only. at(t) is pure so tests can sample it; play(t) poses the nodes.

const IN_S := 0.35        # body -> flame
const RISE_S := 1.2       # the flame rises and thins
const END_S := 1.6        # burnt out
const BLUE := Color(0.35, 0.65, 1.0)
const CORE := Color(0.85, 0.95, 1.0)
const HEIGHT := 1.7

var _outer: MeshInstance3D
var _core: MeshInstance3D
var _sparks: Array[MeshInstance3D] = []
var _light: OmniLight3D

func _ready() -> void:
	_outer = _flame_quad(BLUE, 0.9)
	_core = _flame_quad(CORE, 0.45)
	for i in 6:
		var s := _flame_quad(BLUE.lightened(0.3), 0.08)
		_sparks.append(s)
	_light = OmniLight3D.new()
	_light.light_color = BLUE
	_light.omni_range = 4.0
	_light.shadow_enabled = false
	add_child(_light)
	play(0.0)

func _flame_quad(c: Color, w: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(w, HEIGHT)
	q.center_offset = Vector3(0, HEIGHT * 0.5, 0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.albedo_color = c
	m.albedo_texture = _flame_texture()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	q.material = m
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

static var _tex: ImageTexture
## A pixel flame tongue: wide at the base, a ragged point at the top (16 x 32).
static func _flame_texture() -> ImageTexture:
	if _tex: return _tex
	var img := Image.create(16, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		var up := 1.0 - y / 31.0           # 0 bottom .. 1 top
		var half := 7.5 * pow(1.0 - up, 0.6) * (0.85 + 0.15 * sin(y * 1.7))
		for x in 16:
			var d := absf(x - 7.5)
			if d <= half:
				var a := clampf(1.0 - d / maxf(half, 0.01), 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, snappedf(clampf(0.35 + a, 0.0, 1.0), 0.25)))
	_tex = ImageTexture.create_from_image(img)
	return _tex

## The beat at t seconds: {body: 1..0 (the body's scale), flame: height scale, width, alpha, rise}.
static func at(t: float) -> Dictionary:
	var body := 1.0 - smoothstep(0.0, IN_S, t)
	var grow := smoothstep(0.0, IN_S, t)
	var thin := smoothstep(IN_S, RISE_S, t)
	var out := smoothstep(RISE_S, END_S, t)
	return {"body": body, "height": grow * (1.0 + 0.3 * thin) * (1.0 - out), "width": grow * (1.0 - 0.55 * thin) * (1.0 - out),
		"alpha": grow * (1.0 - out), "rise": 0.6 * thin + 0.4 * out, "done": t >= END_S}

func play(t: float) -> void:
	var b := at(t)
	visible = not b.done and b.alpha > 0.0
	var flicker := 1.0 + 0.08 * sin(t * 31.0)
	for pair in [[_outer, 1.0], [_core, 0.8]]:
		var mi: MeshInstance3D = pair[0]
		mi.scale = Vector3(maxf(0.001, b.width * flicker), maxf(0.001, b.height * float(pair[1])), 1)
		mi.position.y = b.rise
		(mi.mesh.material as StandardMaterial3D).albedo_color.a = b.alpha
	for i in _sparks.size():
		var s := _sparks[i]
		var k := fmod(t * 0.9 + i / 6.0, 1.0)
		s.position = Vector3(sin(i * 2.3) * 0.35, b.rise + k * HEIGHT * 1.4, cos(i * 1.9) * 0.2)
		var sz := maxf(0.001, (1.0 - k) * b.alpha)
		s.scale = Vector3(sz, sz * 0.06, sz) # a mote, not a streak (the quad is flame-tall)
	_light.light_energy = 2.5 * b.alpha * flicker
	_light.position.y = 1.0 + b.rise
