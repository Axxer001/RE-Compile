extends Node3D
## All anchors are world positions. The instance may be parented to any Node3D.
## Call show_phase on a gameplay event, update the anchors while it is active, and stop on exit.
@export var page: StringName = &"int_initialized_blast"
@export var rune_letter := "F"
var source := Vector3.ZERO
var world_stop_distance := -1.0 # Optional distance to opaque scenery along the shoulder ray.
var aim_point := Vector3.INF # Optional world point the beam runs through (RE:Compile: the crosshair point) [S-10]; INF = parallel to the crosshair ray.
var caster := Vector3.ZERO
var floor_height: Callable
var phase := ""
var age := 0.0
var playing := false
var auto_tick := true
var aim_camera: Camera3D
var reticle: Control
var column: MeshInstance3D
var plasma: ShaderMaterial
var letter: MeshInstance3D
var pool: Array[MultiMesh] = []
var used := [0,0]
const GOLD := Color("#ffc46c")
const ICE := Color("#64e8ff")
const MINT := Color("#75ffc2")
const FIRE := Color("#ff6a29")
const LILAC := Color("#bd77ff")
const ROSE := Color("#f95870")
const IVORY := Color("#fff3cf")
const LIM := 384

func _ready() -> void:
	var shader := Shader.new()
	shader.code = """shader_type spatial;
	render_mode unshaded,cull_disabled;
	varying vec4 tint;
	varying vec3 facet;
	void vertex(){ tint=vec4(pow(COLOR.rgb,vec3(2.2)),COLOR.a); facet=MODEL_NORMAL_MATRIX*NORMAL; }
	void fragment(){float lit=.46+.54*max(dot(normalize(facet),normalize(vec3(-.4,.8,.55))),0.); ALBEDO=tint.rgb*lit; EMISSION=tint.rgb*.34;}"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var rod := CylinderMesh.new()
	rod.radial_segments = 6
	rod.rings = 0
	rod.top_radius = .5
	rod.bottom_radius = .5
	rod.height = 1
	
	# An eight-face crystal, point to point on local Y, with hard surface normals.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 4:
		var a := Vector3(cos(j*PI/2),0,sin(j*PI/2))*.5
		var b := Vector3(cos((j+1)*PI/2),0,sin((j+1)*PI/2))*.5
		for pt in [Vector3.UP*.5,b,a,Vector3.DOWN*.5,a,b]:st.add_vertex(pt)
	st.generate_normals()
	for mesh in [rod,st.commit()]:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh=mesh
		batch.instance_count=LIM
		batch.visible_instance_count=0
		var node := MultiMeshInstance3D.new()
		node.multimesh=batch
		node.material_override=mat
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		pool.append(batch)
	column=MeshInstance3D.new()
	var tube:=CylinderMesh.new()
	tube.radial_segments=72
	tube.rings=0
	tube.height=1
	tube.bottom_radius=.5
	tube.top_radius=.5
	tube.cap_bottom=false
	tube.cap_top=false
	column.mesh=tube
	column.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var beam_shader:=Shader.new()
	beam_shader.code="""shader_type spatial;
	render_mode unshaded,blend_add,cull_disabled,depth_draw_never;
	uniform vec4 hue:source_color;
	uniform float clock;
	uniform float strength;
	void fragment(){
		float bands=pow(.5+.5*cos(UV.x*75.398+1.6*sin(UV.y*9.-clock*9.)),5.);
		float pulse=pow(.5+.5*cos(UV.y*35.-clock*18.),8.);
		float edge=pow(1.-abs(dot(normalize(NORMAL),normalize(VIEW))),2.);
		ALBEDO=mix(hue.rgb,vec3(.77,.93,1.),.70*bands+.19*pulse);
		ALPHA=strength*(.26+.4*bands+.16*pulse+.14*edge);
	}"""
	plasma=ShaderMaterial.new()
	plasma.shader=beam_shader
	column.material_override=plasma
	column.visible=false
	add_child(column)
	letter=MeshInstance3D.new()
	var text_mesh:=TextMesh.new()
	text_mesh.depth=.075
	text_mesh.font_size=64
	text_mesh.pixel_size=.011
	letter.mesh=text_mesh
	var ink:=StandardMaterial3D.new()
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color=IVORY
	letter.material_override=ink
	letter.visible=false
	add_child(letter)
	glyph=MeshInstance3D.new()
	glyph.name="GlyphPlate"
	glyph.mesh=QuadMesh.new()
	var gm:=StandardMaterial3D.new()
	gm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	gm.alpha_scissor_threshold=.5
	gm.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
	gm.cull_mode=BaseMaterial3D.CULL_DISABLED
	gm.disable_fog=true
	glyph.material_override=gm
	glyph.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glyph.visible=false
	add_child(glyph)

func show_phase(next: String) -> void:
	phase=next
	last_shot=-100.0
	shot_end=-100.0
	closing_at=-100.0
	_last_t=-1.0
	_lag=Vector3.ZERO
	_sway=0.0
	age=0
	playing=true
	render_at(0)

func stop() -> void:
	playing=false
	column.visible=false
	for batch in pool:batch.visible_instance_count=0
	letter.visible=false
	if glyph: glyph.visible=false

func _process(delta: float) -> void:
	if playing and auto_tick:
		age+=delta
		render_at(age)

func put(kind:int, at:Vector3, basis:Basis, size:Vector3, color:Color) -> void:
	if used[kind]>=LIM:return
	var id:int=used[kind]
	used[kind]+=1
	pool[kind].set_instance_transform(id,Transform3D(global_basis.inverse()*basis.scaled_local(size),to_local(at)))
	pool[kind].set_instance_color(id,color)

func shape_basis(direction:Vector3) -> Basis:
	var y:=direction.normalized()
	var x:=y.cross(Vector3.RIGHT if abs(y.x)<.85 else Vector3.FORWARD).normalized()
	return Basis(x,y,x.cross(y))

func rod(a:Vector3,b:Vector3,r:float,c:Color) -> void:
	if a.distance_squared_to(b)<.000001 or r<.001:return
	put(0,(a+b)*.5,shape_basis(b-a),Vector3(2*r,a.distance_to(b),2*r),c)

func jewel(at:Vector3,axis:Vector3,length:float,width:float,c:Color) -> void:
	if length>.001:put(1,at,shape_basis(axis),Vector3(width,length,width),c)

func land(at:Vector3, height:float) -> Vector3:
	if floor_height.is_valid():at.y=float(floor_height.call(Vector2(at.x,at.z)))+height
	return at

func plane(d:Vector3) -> Basis:
	return shape_basis(d)

func ring(c:Vector3,normal:Vector3,r:float,w:float,col:Color,segments:int=16,spin:float=0,portion:float=1) -> void:
	var basis:=plane(normal)
	for i in segments:
		var a:=spin+TAU*portion*i/segments
		var b:=spin+TAU*portion*(i+1)/segments
		rod(c+r*(basis.x*cos(a)+basis.z*sin(a)),c+r*(basis.x*cos(b)+basis.z*sin(b)),w,col)

func spray(center:Vector3,t:float,radius:float,col:Color) -> void:
	if t<0 or t>=1:return
	for i in 18:
		var h:=1.0-2.0*(i+.5)/18
		var n:=Vector3(cos(i*2.4)*sqrt(1-h*h),h,sin(i*2.4)*sqrt(1-h*h))
		jewel(center+n*radius*(1-pow(1-t,2)),n,(1-t)*.38,.11*(1-t),IVORY if i%5==0 else col)

# Both seals use the same plane, distance, and growth curve.
# RE:Compile beam polish [Sir, 2026-11-29; reference: the "Zoltraak 2.0" short]:
# - bigger seals and beams: the beam flares from the seal to the gameplay hit width
#   (hit_half_width) downrange, so what it hits is what it shows;
# - the circles spin (outer rings, inner ring and the spokes, each at its own rate);
# - intro: the rings draw round while streaks whip in and settle; outro: the rings swell,
#   thin out and the streaks fly off (close_circle());
# - the beam fades in (a thin bright streak widening over fade_in s) and out (thinning to
#   white over fade_out s, end_beam()); release_beam() starts it for INT and DOUBLE alike;
# - sway: the seal lags behind the camera's movement and bobs with sway_speed (0..1),
#   while the beam keeps running through the aim point.
const INT_RADIUS := 0.34
const FORM := 0.55
const OUTRO := 0.5
const SPIN := 1.1
var last_shot := -100.0
var shot_end := -100.0
var closing_at := -100.0
var fade_in := 0.35          # s: the beam widening from a streak (gameplay: the wind-up)
var fade_out := 0.45         # s: the beam thinning out (gameplay: the beam's fade)
var hit_half_width := -1.0   # m at full range (gameplay's beam half-width); -1 = the seal's radius
var sway_speed := 0.0        # 0..1: the player's speed fraction while the beam is up
var move_velocity := Vector3.ZERO # the player's world velocity (gameplay sets it): the seal trails it
var _lag := Vector3.ZERO
var _sway := 0.0
var _last_t := -1.0
# Retro circles [Sir, 2026-11-29: A-06, the circles in the retro style, each UNIQUE]. Driven by
# RetroCodeFx: `lit` segments (one per INT click / DOUBLE level), `flash` (1 for the 60 ms lock-in),
# `level_scale` (DOUBLE's inner ring, 1.0 -> 1.35 by level). Hard-edged low-poly rods, stepped spin.
#   INT     precise and square: 5 separate square segments round a square glyph plate, thin lines,
#           20 tick marks, original pixel digit and bracket glyphs ("[n]"), spin stepped at 12 fps.
#   DOUBLE  heavy and layered: two counter-rotating thick rings, 5 thick wedges on the outer one,
#           an inner ring that grows by level, a "x2" glyph plate, slower heavier spin (8 fps steps).
const INT_PAL := {"core": Color("#F2FFFF"), "body": Color("#2FD9FF"), "edge": Color("#0B3A8C")}
const DBL_PAL := {"core": Color("#F4EEFF"), "body": Color("#7A5CFF"), "edge": Color("#24145E")}
var lit := 0
var last_center := Vector3.INF # this frame's seal centre and radius (tests: the crosshair stays clear)
var last_radius := 0.0
var flash := 0.0
var level_scale := 1.0
var glyph: MeshInstance3D
var _glyph_text := ""
## Original 3x5 pixel glyphs (rows top to bottom, # = ink).
const GLYPHS := {
	"0": ["###", "#.#", "#.#", "#.#", "###"], "1": [".#.", "##.", ".#.", ".#.", "###"], "2": ["###", "..#", "###", "#..", "###"],
	"3": ["###", "..#", ".##", "..#", "###"], "4": ["#.#", "#.#", "###", "..#", "..#"], "5": ["###", "#..", "###", "..#", "###"],
	"[": ["##.", "#..", "#..", "#..", "##."], "]": [".##", "..#", "..#", "..#", ".##"], "x": ["...", "#.#", ".#.", "#.#", "..."],
}
static var _glyph_tex := {}

## A nearest-filtered pixel texture of `text` (cached), ink white on clear: tinted by the material.
static func glyph_texture(text: String) -> ImageTexture:
	if _glyph_tex.has(text): return _glyph_tex[text]
	var w := text.length() * 4 + 1
	var img := Image.create(w, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for c in text.length():
		var g: Array = GLYPHS.get(text[c], GLYPHS["0"])
		for y in 5:
			for x in 3:
				if String(g[y])[x] == "#": img.set_pixel(1 + c * 4 + x, 1 + y, Color.WHITE)
	var tex := ImageTexture.create_from_image(img)
	_glyph_tex[text] = tex
	return tex

func release_beam() -> void:
	if playing and age >= FORM:
		last_shot = age
		shot_end = -100.0

func end_beam() -> void:
	if last_shot >= 0 and shot_end < 0:
		shot_end = age

func close_circle() -> void:
	if closing_at < 0: closing_at = age

func seal_point(center: Vector3, frame: Basis, radius: float, angle: float) -> Vector3:
	return center + radius * (frame.x * cos(angle) + frame.z * sin(angle))

func draw_seal(center: Vector3, direction: Vector3, r: float, ink: Color, t: float, growth: float, wide: bool, thin: float) -> void:
	if wide: draw_double(center, direction, r, t, growth, thin)
	else: draw_int(center, direction, r, t, growth, thin)

## A colour from the palette, or white while the lock-in flash is on.
func _tone(pal: Dictionary, key: String) -> Color:
	return Color(2.2, 2.2, 2.2) if flash > 0.5 else pal[key]

## A square of side `side` centred at `at` in the seal's plane, turned by `angle` (rods `w` thick).
func square(at: Vector3, frame: Basis, side: float, angle: float, w: float, c: Color) -> void:
	var pts := []
	for k in 4:
		var a := angle + PI * 0.25 + PI * 0.5 * k
		pts.append(at + side * 0.7071 * (frame.x * cos(a) + frame.z * sin(a)))
	for k in 4: rod(pts[k], pts[(k + 1) % 4], w, c)

## INT: precise and square.
func draw_int(center: Vector3, direction: Vector3, r: float, t: float, growth: float, thin: float) -> void:
	var frame := plane(direction)
	var st := floorf(t * 12.0) / 12.0 # 12 fps steps
	var spin := -st * 0.9
	var w := r * .012 * thin
	ring(center, direction, r, w, _tone(INT_PAL, "body"), 40, spin * .3, growth)
	for k in 20: # tick marks: every 5th long and bright
		if float(k) / 20.0 > growth: continue
		var a := spin * .3 + TAU * k / 20.0
		var long := k % 4 == 0
		rod(seal_point(center, frame, r * (.9 if long else .94), a), seal_point(center, frame, r * .985, a), w * (1.3 if long else .8), _tone(INT_PAL, "core" if long else "edge"))
	for i in 5: # the five separate square segments, one per beam
		if float(i) / 5.0 > growth: continue
		var a := -PI * .5 + TAU * i / 5.0 + spin * .3
		var at := seal_point(center, frame, r * .72, a)
		var on := i < lit
		square(at, frame, r * (.2 if on else .17), a, w * (2.4 if on else 1.0), _tone(INT_PAL, "core" if on else "edge"))
		if on: square(at, frame, r * .1, a, w * 1.6, _tone(INT_PAL, "body"))
		rod(seal_point(center, frame, r * .52, a), seal_point(center, frame, r * .6, a), w, _tone(INT_PAL, "body"))
	# The square glyph plate, counter-turning in steps.
	square(center, frame, r * .62 * growth, -spin * .5, w * 1.4, _tone(INT_PAL, "body"))
	square(center, frame, r * .5 * growth, -spin * .5 + PI * .25, w, _tone(INT_PAL, "edge"))
	_plate(center, direction, r * .34 * growth * thin * thin, "[%d]" % clampi(lit, 0, 5), _tone(INT_PAL, "core"))

## DOUBLE: heavy and layered.
func draw_double(center: Vector3, direction: Vector3, r: float, t: float, growth: float, thin: float) -> void:
	var frame := plane(direction)
	var st := floorf(t * 8.0) / 8.0 # slower, heavier 8 fps steps
	var w := r * .03 * thin
	ring(center, direction, r, w, _tone(DBL_PAL, "body"), 24, st * .35, growth) # RingOuter
	ring(center, direction, r * .9, w * .45, _tone(DBL_PAL, "edge"), 24, -st * .35, growth)
	for i in 5: # five thick wedges on the outer ring, one per level
		if float(i) / 5.0 > growth: continue
		var a := -PI * .5 + TAU * i / 5.0 + st * .35 - .42
		var on := i < lit
		ring(center, direction, r * .8, w * (2.2 if on else 1.4), _tone(DBL_PAL, "core" if on else "edge"), 5, a, .13)
	var ri := r * .52 * level_scale # RingInner grows by level (1.0 -> 1.35)
	ring(center, direction, ri, w * 1.2, _tone(DBL_PAL, "body"), 18, -st * .6, growth)
	ring(center, direction, ri * .84, w * .6, _tone(DBL_PAL, "core"), 18, st * .6, growth)
	for k in 5: # heavy spokes between the two rings
		var a := TAU * k / 5.0 - st * .6
		rod(seal_point(center, frame, ri, a), seal_point(center, frame, r * .72, a), w * .7, _tone(DBL_PAL, "edge"))
	_plate(center, direction, r * .22 * growth * thin * thin, "x2", _tone(DBL_PAL, "core"))

## The glyph plate: pixel glyphs on a quad facing back along the beam, readable (kept upright).
func _plate(center: Vector3, direction: Vector3, size: float, text: String, c: Color) -> void:
	if glyph == null or size < .005:
		if glyph: glyph.visible = false
		return
	if text != _glyph_text:
		_glyph_text = text
		(glyph.material_override as StandardMaterial3D).albedo_texture = glyph_texture(text)
	var tex: ImageTexture = glyph_texture(text)
	(glyph.mesh as QuadMesh).size = Vector2(size * tex.get_width() / 7.0, size)
	(glyph.material_override as StandardMaterial3D).albedo_color = c
	var up := Vector3.UP if absf(direction.y) < .95 else Vector3.RIGHT
	glyph.global_transform = Transform3D(Basis.looking_at(direction, up), center - direction * .01)
	glyph.visible = true

## Streak arcs round the seal: whipping in during the intro, flying off in the outro.
func streaks(center: Vector3, direction: Vector3, r: float, u: float, outward: bool, ink: Color, t: float) -> void:
	for k in 6:
		var reach := (1.9 - .85*u) if not outward else (1.05 + 1.1*u)
		var w := r*.03*(1.0 - u) if outward else r*.03*(.4 + .6*(1.0 - u))
		if w < .0008: continue
		ring(center,direction,r*reach*(1.0 + .07*k),w,IVORY if k%2==0 else ink,20,t*(5.0 + k)+k*1.1,.18+.05*k)

func render_at(t:float) -> void:
	if pool.is_empty():return
	used=[0,0]
	var wide := page==&"double_initialized_strike"
	var ink: Color = DBL_PAL.body if wide else INT_PAL.body
	column.visible=false
	var cam:=aim_camera if is_instance_valid(aim_camera) else get_viewport().get_camera_3d()
	if cam==null:return
	var px:=cam.get_viewport().get_visible_rect().get_center()
	if is_instance_valid(reticle):
		px=reticle.get_global_transform_with_canvas()* (reticle.size*.5)
	var v:=cam.project_ray_normal(px).normalized()
	var center:=cam.to_global(Vector3(.76,.045,-.98))
	# Sway [fix 2026-11-29: it jittered]: driven by the player's velocity, not by how far the
	# camera moved since the last drawn frame (it moves on physics ticks, frames come between),
	# and eased over time so a step never jumps it.
	var dt:=clampf(t-_last_t,0.0,.1) if _last_t>=0 else 0.0
	_last_t=t
	var k_ease:=1.0-exp(-dt*5.0)
	_lag=_lag.lerp((-move_velocity*.012).limit_length(.12),k_ease)
	_sway=lerpf(_sway,sway_speed,k_ease)
	center+=_lag+cam.global_basis*Vector3(sin(t*5.0)*.03,sin(t*10.0)*.018,0)*_sway
	if aim_point!=Vector3.INF and center.distance_to(aim_point)>.5:v=(aim_point-center).normalized()
	var length_limit:=40.0 if wide else 30.0
	if world_stop_distance>=0.0:length_limit=minf(length_limit,world_stop_distance)
	if length_limit<.03:
		stop()
		return
	var end:=center+v*length_limit
	var b:=plane(v)
	var growth:=smoothstep(0,FORM,t)
	var out:=0.0 if closing_at<0 else smoothstep(closing_at,closing_at+OUTRO,t)
	var base:=INT_RADIUS*(1.15 if wide else 1.0) # DOUBLE about INT's size on screen [Sir, 2026-11-29]: off to the side, the crosshair clear; its weight is in the beam
	var radius:=base*(.75+.25*growth)*(1.0+.35*out)
	var thin:=1.0-out
	last_center=center
	last_radius=radius
	if thin>.02:draw_seal(center,v,radius,ink,t,growth,wide,thin)
	if t<FORM+.25:streaks(center,v,radius,clampf(t/(FORM+.25),0,1),false,ink,t)
	if out>0:streaks(center,v,radius,out,true,ink,t)
	if t>0 and t<FORM:
		for i in 6:
			var a:=i*TAU/6+t*7
			var q:=growth
			var offset:=(b.x*cos(a)+b.z*sin(a))*radius*(1-q*.5)
			jewel(source.lerp(center,.2+.75*q)+offset,v,.045*sin(PI*q),.026,ink)
	# The beam: fades in as a widening streak, holds, fades out thinning to white.
	if last_shot>=0 and t>=last_shot:
		var shot_time:=t-last_shot
		var e_in:=smoothstep(0.0,maxf(fade_in,.05),shot_time)
		var e_out:=1.0 if shot_end<0 else 1.0-smoothstep(shot_end,shot_end+maxf(fade_out,.05),t)
		e_out*=1.0-out
		var energy:=e_in*e_out
		if energy>.004:
			var head:=center.lerp(end,clampf((shot_time+.016)/(.14 if wide else .09),0,1))
			var length:=center.distance_to(head)
			var r0:=radius*(.22+.78*e_in)*(.35+.65*e_out)
			var far_w:=hit_half_width if hit_half_width>0 else radius
			var flare:=clampf(far_w/maxf(radius,.01),1.0,4.0)
			if not wide: # INT is thin and precise [Sir, 2026-11-29: each skill unique]: a hair column; its square brackets show the hit width
				r0*=.16
				flare=1.0
			if length>.001:
				var tube:=column.mesh as CylinderMesh
				if not is_equal_approx(tube.top_radius,.5*flare):tube.top_radius=.5*flare
				column.global_transform=Transform3D(shape_basis(v).scaled_local(Vector3(2*r0,length,2*r0)),(center+head)*.5)
				plasma.set_shader_parameter("hue",ink.lerp(Color.WHITE,(1.0-e_out)*.7))
				plasma.set_shader_parameter("clock",shot_time)
				plasma.set_shader_parameter("strength",(.35+.65*energy)*(.55 if wide else 1.0)) # DOUBLE's column lighter: the target shows through
				column.visible=true
				rod(head,head+v*.018,r0*flare*.98,IVORY.lerp(ink,.32))
				rod(center,head,r0*.16,IVORY)
				ring(center,v,r0*.97,.03*r0,IVORY,36,t*3.0)
				for k in 3:
					var q:=fmod(shot_time*1.6+k/3.0,1.0)
					ring(center.lerp(head,q),v,r0*(1.0+(flare-1.0)*q)*.96,r0*.025,ink,32,t*2.0)
				spray(end,fmod(shot_time*1.4,1.0),r0*flare*1.6,ink)
	if out>=1.0:
		stop()
		return
	for i in 2:pool[i].visible_instance_count=used[i]
