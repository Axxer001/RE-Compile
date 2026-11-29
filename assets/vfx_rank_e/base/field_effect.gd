extends Node3D
## All anchors are world positions. The instance may be parented to any Node3D.
## Call show_phase on a gameplay event, update the anchors while it is active, and stop on exit.
@export var page: StringName = &"main_function"
@export var rune_letter := "F"
var source := Vector3.ZERO
var target := Vector3(0,0,-5)
var caster := Vector3.ZERO
var floor_height: Callable
var phase := ""
var age := 0.0
var playing := false
var auto_tick := true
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

func show_phase(next: String) -> void:
	phase=next
	age=0
	playing=true
	render_at(0)

func stop() -> void:
	playing=false
	for batch in pool:batch.visible_instance_count=0
	letter.visible=false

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

func render_at(t:float) -> void:
	if pool.is_empty():return
	used=[0,0]
	letter.visible=false
	var v:=(target-source).normalized()
	if v.length_squared()<.5:v=Vector3.FORWARD
	var b:=plane(v)
	var side:=v.cross(Vector3.UP).normalized()
	match page:
		&"main_function":
			if t<1.4:
				var f:=sin(PI*t/1.4)
				var r:=.3+2.0*(1-pow(1-t/1.4,2))
				for k in 3:
					for i in 22:
						var a:=i*TAU/24+t+k
						var e:=a+TAU/24
						var radius:=r*(1-k*.11)
						rod(land(caster+Vector3(cos(a),0,sin(a))*radius,.23+k*.13*f),land(caster+Vector3(cos(e),0,sin(e))*radius,.23+k*.13*f),.026*f,GOLD if k!=1 else IVORY)
				for i in 12:
					var at:=caster+Vector3(cos(i*TAU/12)*r,.15,sin(i*TAU/12)*r)
					jewel(land(at,.36)+Vector3.UP*.42*f,Vector3.UP,.94*f,.13,GOLD)
		&"cout_revelation":
			if t<.38:
				var at:=source.lerp(target,t/.38)
				jewel(at,v,.55,.18,ICE)
				ring(at,v,.23,.022,IVORY,8)
			elif t<1.65:
				var q:=(t-.38)/1.27
				ring(target,Vector3.UP,.15+q*1.5,.026*(1-q),ICE,24)
				var top:=target+Vector3.UP*.67
				for s in [-1,1]:
					for i in 12:
						var a:=PI*i/12
						var e:=PI*(i+1)/12
						rod(top+side*cos(a)*.4+Vector3.UP*sin(a)*.16*s,top+side*cos(e)*.4+Vector3.UP*sin(e)*.16*s,.018,ICE)
				jewel(top,Vector3.UP,.20,.12,IVORY)
		&"scorch_and_burn":
			var large:=phase=="charged"
			var k:=1.8 if large else 1.0
			if t<.55:
				var at:=source.lerp(target,t/.55)
				jewel(at,v,.43*k,.27*k,FIRE)
				jewel(at+v*.11*k,v,.27*k,.17*k,IVORY)
				for i in 9:
					var a:=i*2.4+t*10
					var off:=(b.x*cos(a)+b.z*sin(a))*.10*k
					jewel(at+off-v*k*(.10+.055*i),v,.28*k,.09*k,GOLD if i%3==0 else FIRE)
			else:spray(target,(t-.55)/.6,.9*k,FIRE)
		&"variable_medical_reserve":
			if t<1.3:
				for i in 10:
					var q:=clampf((t-i*.04)/.86,0,1)
					var at:=target.lerp(source,q)+Vector3.UP*sin(PI*q)*(.4+.12*(i%4))+b.x*sin(TAU*q+i)*.22*sin(PI*q)
					jewel(at,v,.14,.11,MINT if i%2==0 else ICE)
				if t>.65:
					var at:=source+v*.45
					var k:=sin(PI*clampf((t-.65)/.65,0,1))
					rod(at-side*.13*k,at+side*.13*k,.026,MINT)
					rod(at-Vector3.UP*.13*k,at+Vector3.UP*.13*k,.026,MINT)
		&"int_initialized_blast":
			if t<.3:
				var f:=1-t/.3
				rod(source,target,.029*f,IVORY)
				for i in 6:
					var q:=fmod(i/6.0+t*2.7,1)
					ring(source.lerp(target,q),v,.09*f,.014*f,ICE,4,PI/4)
				spray(target,t/.3,.42,ICE)
		&"double_initialized_strike":
			rod(source,target,.018,IVORY)
			for k in 3:
				for i in 22:
					var q:=i/22.0
					var e:=(i+1)/22.0
					var a:=q*TAU*2.5-t*8+k*TAU/3
					var h:=e*TAU*2.5-t*8+k*TAU/3
					rod(source.lerp(target,q)+(b.x*cos(a)+b.z*sin(a))*(.025+.11*q),source.lerp(target,e)+(b.x*cos(h)+b.z*sin(h))*(.025+.11*e),.012,LILAC)
			for i in 4:ring(source.lerp(target,fmod(t*.65+i*.25,1)),v,.11,.012,LILAC,8,t)
		&"bool_barrier":
			var r:=3.0*minf(1,.35+t*3)
			for j in range(1,5):
				var lat:=j*PI/10
				ring(caster+Vector3.UP*(.06+cos(lat)*r),Vector3.UP,sin(lat)*r,.014,ICE,16)
			for j in 16:
				var a:=j*TAU/16
				var n:=Vector3(cos(a),0,sin(a))
				for i in 5:
					var l:=i*PI/10
					var e:=(i+1)*PI/10
					rod(caster+r*(Vector3.UP*cos(l)+n*sin(l)),caster+r*(Vector3.UP*cos(e)+n*sin(e)),.013,ICE)
			var a:=t*1.7
			jewel(caster+Vector3(cos(a)*r*.81,.588*r,sin(a)*r*.81),Vector3.UP,.18,.12,IVORY)
		&"char_rune_amplification":
			if t<.45:jewel(source.lerp(target,t/.45),v,.35,.10,GOLD)
			elif t<1.8:
				var at:=target+Vector3.UP*.58
				var normal:=Vector3(sin(t*.6)*.4,.18,1).normalized()
				ring(at,normal,.42,.025,GOLD,6,t*.8)
				ring(at,Vector3(.4,.85,.3),.48,.018,GOLD,12,-t,.8)
				letter.visible=true
				if letter.mesh.text!=rune_letter:letter.mesh.text=rune_letter
				letter.global_position=at-Vector3.UP*.015
				letter.rotation.y=sin(t*4)*.15
		&"string_curse_of_ra":
			var r:=6.0*minf(1,.12+t*1.55)
			for i in 44:
				var a:=i*TAU/44+t*.17
				var n:=Vector3(cos(a),0,sin(a))
				var at:=caster+n*r+Vector3.UP*(.30+.08*sin(a*5+t))
				at=land(at,.55+.08*sin(a*5+t))
				var normal:=(n+Vector3.UP*(.85 if i%2==0 else -.85)).normalized()
				ring(at,normal,r*.079,.035,ROSE if i%4!=0 else GOLD,6)
		&"const_life_drain":
			if phase=="consume":
				for i in 16:
					var q:=fmod(t+i/16.0,1)
					var a:=i*2.4+q*2.4
					var offset:=Vector3(cos(a),sin(a),sin(a*.7))*.52*(1-q)
					jewel(source+offset,-offset.normalized() if offset.length()>.001 else v,.095,.055,ROSE if i%2 else ICE)
			else:
				for k in 2:
					var prev:=source
					for i in range(1,21):
						var q:=i/20.0
						var a:=q*TAU*2+t*5+k*PI
						var at:=source.lerp(target,q)+(b.x*cos(a)+b.z*sin(a))*.10*sin(PI*q)
						rod(prev,at,.017,ROSE if k==0 else LILAC)
						prev=at
				for i in 7:
					var q:=fmod(t*.85+i/7.0,1)
					jewel(target.lerp(source,q),v,.22,.10,IVORY if i%3==0 else ROSE)
	for i in 2:pool[i].visible_instance_count=used[i]

