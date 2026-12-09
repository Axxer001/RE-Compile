extends Node
# Art direction: Stillmoon Heights twilight night (deep midnight-violet fog, crisp
# moonlight, soft purple volumetric mist, and clean contrast for neon cyan/violet
# crystals, runes, and portals).
# One call from main after the world is built:  ArtDirection.new().apply(self)
# Presentation only: never touches simulation state.

const POST := """
shader_type canvas_item;
uniform sampler2D screen: hint_screen_texture, filter_linear;
uniform float bt = 0.0; // bullet time: desaturate harder
uniform float grain = 0.03; // 0 for deterministic captures (render tests)
uniform float saturation = 0.96; // keep violet sky & cyan/violet crystals vivid
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, mix(saturation, 0.25, bt));
	c += (hash(SCREEN_UV * 931.0 + TIME) - 0.5) * grain; // light film grain
	vec2 d = SCREEN_UV - 0.5;
	c *= 1.0 - dot(d, d) * 0.55; // soft vignette
	COLOR = vec4(c, 1.0);
}
"""

const MAX_LAMP_SHADOWS := 3 # §11 budget: ≤ 4 shadowed lights incl. the flashlight

var post: ShaderMaterial

func apply(world: Node) -> void:
	world.add_child(self)
	var we: WorldEnvironment = _find(world, "WorldEnvironment")
	if we and we.environment:
		_grade(we.environment)
	var sun: DirectionalLight3D = _find(world, "DirectionalLight3D")
	if sun:
		# Crisp cool moonlight over the rolling hills and stone stairs.
		sun.light_color = Color(0.76, 0.82, 1.0)
		sun.light_energy = 0.42
	var shadows := 0
	for n in world.find_children("lamp_*", "OmniLight3D", true, false):
		var lamp := n as OmniLight3D
		lamp.light_color = Color(0.40, 0.82, 1.0) if lamp.get_index() % 2 == 0 else Color(0.68, 0.42, 1.0)
		lamp.light_energy = 3.0
		lamp.set_meta("base_energy", 3.0) # main's flicker and reset scale from this
		lamp.omni_range = 15.0
		lamp.shadow_enabled = shadows < MAX_LAMP_SHADOWS
		shadows += 1
	_add_post()

const FOG := Color(0.075, 0.038, 0.145)  # #130a25 dark midnight-violet horizon
const FOG_BEGIN := 4.0                   # m: clear air round the player
const FOG_END := 32.0                    # m: fully opaque here
const FAR_CLIP := 42.0                   # m: the camera draws no further (the fog hides the edge)
const AMBIENT := Color(0.48, 0.42, 0.68) # cool moonlit lavender-indigo fill
const AMBIENT_ENERGY := 0.32
const EXPOSURE := 1.12

func _grade(e: Environment) -> void:
	e.background_mode = Environment.BG_COLOR
	e.background_color = FOG
	e.sky = null
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = AMBIENT
	e.ambient_light_energy = AMBIENT_ENERGY
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.tonemap_exposure = EXPOSURE
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = FOG
	e.fog_light_energy = 1.0
	e.fog_sun_scatter = 0.0
	e.fog_density = 1.0
	e.fog_depth_begin = FOG_BEGIN
	e.fog_depth_end = FOG_END
	e.fog_depth_curve = 0.85
	e.fog_sky_affect = 1.0
	e.fog_aerial_perspective = 0.0
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		e.volumetric_fog_enabled = true
		e.volumetric_fog_density = 0.012
		e.volumetric_fog_albedo = Color(0.32, 0.18, 0.52) # darker purple ground mist halo
		e.volumetric_fog_length = 26.0
		e.volumetric_fog_detail_spread = 2.0
		e.volumetric_fog_gi_inject = 0.0
		e.volumetric_fog_ambient_inject = 0.22
		e.volumetric_fog_sky_affect = 0.05 # keep volumetric mist on the ground, off the upper sky
	e.glow_enabled = true # cyan/violet crystals, runes, and portal ring bloom softly
	e.glow_bloom = 0.12
	e.glow_hdr_threshold = 0.85
	e.adjustment_enabled = false

const NIGHT_SKY := "res://assets/shaders/map1/sky/sky_env_stillmoon.gdshader"
const SKY_CLOUDS := "res://assets/BinbunSky/textures/clouds/clouds_01.tres"
const SKY_STARS := "res://assets/BinbunSky/textures/clouds/clouds_07.tres"
const SKY_FOG_OPEN := 0.0    # 0.0 = stars, clouds & moon stay crisp when fog is open
const SKY_HIDDEN_AT := 6.0   # m: only extreme close-in dips hide the sky
const SKY_OPEN_AT := 15.0    # m: stair landing (~16.5 m) & fields keep the starry sky visible

## Puts the night sky into `e`, its moon where `moon` shines from.
func set_night_sky(e: Environment, moon: DirectionalLight3D) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load(NIGHT_SKY)
	mat.set_shader_parameter("cloud_tex", load(SKY_CLOUDS))
	mat.set_shader_parameter("star_tex", load(SKY_STARS))
	mat.set_shader_parameter("horizon", FOG)
	if moon:
		var m_basis: Basis = moon.global_transform.basis if moon.is_inside_tree() else moon.transform.basis
		mat.set_shader_parameter("moon_dir", m_basis.z)
	var sky := Sky.new()
	sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	e.sky = sky
	e.background_mode = Environment.BG_SKY
	e.fog_sky_affect = SKY_FOG_OPEN

## How much the fog hides the sky when it is opaque at `fog_end` metres.
static func sky_fog(fog_end: float) -> float:
	return lerpf(1.0, SKY_FOG_OPEN, clampf((fog_end - SKY_HIDDEN_AT) / (SKY_OPEN_AT - SKY_HIDDEN_AT), 0.0, 1.0))

func _add_post() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = POST
	post = ShaderMaterial.new()
	post.shader = sh
	rect.material = post
	layer.add_child(rect)

func set_grain(amount: float) -> void:
	if post: post.set_shader_parameter("grain", maxf(amount, 0.0))

func _find(root: Node, type: String) -> Node:
	var found := root.find_children("*", type, true, false)
	return found[0] if found.size() else null
