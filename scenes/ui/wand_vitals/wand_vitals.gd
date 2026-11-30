extends Control
## Full-rect, mouse-transparent HUD control. Feed the same dictionary as Hud.refresh.
## RE:Compile integration [2026-11-29]: copied from the approved "Animated Wand Vitals" source
## (GAME ASSETS). Additions: reset_silent() for a new run or respawn, shield_broken() latched
## from ESpells' barrier_broken event (one fracture and one break per lethal hit, never
## re-detected from snapshots), and cue counters for the tests.
const ProgressionStrip = preload("res://scripts/ui/progression_strip.gd")
var progression := ProgressionStrip.new()
var _mount := Node2D.new()

var hp := Vector4(100,100,0,0)
var mp := Vector4(100,100,0,0)
var bonus_capacity := Vector2.ZERO
var shield := Vector2.ZERO
var wand_left := false
var initialized := false
var display_hp := Vector4.ZERO
var display_mp := Vector4.ZERO
var guard_display := 0.0
var old_guard_max := 0.0
var movement := 0.0
var sway := 0.0
var stride := 0.0
var motion_offset := Vector2.ZERO
var active := {}
var death_age := -1.0
var break_age := -1.0
var counts := {} # tests: cue -> times started ("fracture", "death" and every LIFE key)
const LIFE := {"hurt":0.45,"heal":0.75,"spent":0.34,"empty":0.9,"regen":0.75,"bonus_hp":0.8,"bonus_mp":0.8,"guard_up":0.65,"guard_hit":0.46}

func cue(key:String, continuous:=false)->void:
	if not continuous or not active.has(key):
		active[key]=0.0
		counts[key]=int(counts.get(key,0))+1

## A new run or a respawn: the next refresh initialises silently from the snapshot.
func reset_silent()->void:
	initialized=false
	active.clear()
	counts.clear()
	death_age=-1
	break_age=-1
	sway=0
	stride=0
	movement=0
	motion_offset=Vector2.ZERO
	shield=Vector2.ZERO
	old_guard_max=0
	queue_redraw()

## The Barrier broke (ESpells' barrier_broken, emitted in the same call as the lethal
## barrier_hit): snap its count to zero, flash the fractured lane, then let the pieces fall.
func shield_broken()->void:
	if not initialized or break_age>=0:return
	old_guard_max=shield.y if shield.y>0 else old_guard_max
	shield=Vector2.ZERO
	guard_display=0
	active.erase("guard_hit")
	active.erase("guard_up")
	break_age=0
	counts["fracture"]=int(counts.get("fracture",0))+1
	queue_redraw()

func weight(key:String)->float:
	return 1.0-float(active[key])/float(LIFE[key]) if active.has(key) else 0.0

func set_movement(speed_fraction:float)->void:
	movement=clampf(speed_fraction,0,1)

func _process(delta:float)->void:
	var animating:=not active.is_empty() or death_age>=0 or break_age>=0 or sway>.001 or movement>0
	for key in active.keys():
		active[key]+=delta
		if active[key]>=LIFE[key]:active.erase(key)
	if break_age>=0:
		break_age+=delta
		if break_age>.82:
			break_age=-1
			counts["break"]=int(counts.get("break",0))+1
	if death_age>=0:
		death_age+=delta
		if death_age>.85:death_age=-1
	sway=move_toward(sway,movement,delta*4)
	stride=fmod(stride+delta*(6+3*sway),TAU)
	motion_offset=Vector2(sin(stride)*2.8,cos(2*stride)*1.6)*sway
	var kick:=weight("hurt")+weight("guard_hit")*.6
	motion_offset.x+=sin(kick*25)*kick*4
	if death_age>=0:motion_offset.y+=8*sin(PI*minf(1,death_age/.85))
	var blend:=1-exp(-delta*10)
	var settling:=display_hp!=hp or display_mp!=mp or guard_display!=shield.x
	display_hp=display_hp.lerp(hp,blend) if display_hp.distance_to(hp)>.08 else hp
	display_mp=display_mp.lerp(mp,blend) if display_mp.distance_to(mp)>.08 else mp
	guard_display=lerpf(guard_display,shield.x,blend) if absf(guard_display-shield.x)>.08 else shield.x
	if animating or settling:queue_redraw()
const HEALTH := Color("#ff2631")
const MANA := Color("#20dfef")
const Lettering = preload("res://scripts/ui/vitals_lettering.gd")

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_mount)
	_mount.add_child(progression)
	progression.reset_size()
	progression.external = true # painted here, on the panel's plane [Sir, 2026-11-30]
	progression.redraw_needed.connect(queue_redraw)

func refresh(model:Dictionary, left:bool) -> void:
	var effects:Dictionary=model.get("espells",{})
	var bank:Dictionary=effects.get("reserve",{})
	var h:=Vector4(model.hp,model.max_hp,bank.get("hp",0),effects.get("extra_hp",0))
	var m:=Vector4(model.mp,model.max_mp,bank.get("mp",0),effects.get("extra_mp",0))
	var cap:=Vector2(maxf(h.w,effects.get("extra_hp_max",0)),maxf(m.w,effects.get("extra_mp_max",0)))
	var barrier:Dictionary=effects.get("barrier",{})
	var guard:=Vector2.ZERO
	if barrier.get("on",false):
		guard=Vector2(barrier.get("hp",0),barrier.get("max",0))
	if initialized:
		if hp==h and mp==m and bonus_capacity==cap and shield==guard and wand_left==left:return
		if h.x<=0 and hp.x>0:
			death_age=0
			counts["death"]=int(counts.get("death",0))+1
			active.erase("heal")
		elif h.x>hp.x:cue("heal",true)
		elif h.x<hp.x or (cap.x==bonus_capacity.x and h.w<hp.w):cue("hurt")
		if m.x+m.w<=0 and mp.x+mp.w>0 and cap.y==bonus_capacity.y:cue("empty")
		elif m.x<mp.x or (cap.y==bonus_capacity.y and m.w<mp.w):cue("spent")
		elif m.x>mp.x:cue("regen",true)
		if h.w>hp.w:cue("bonus_hp")
		if m.w>mp.w:cue("bonus_mp")
		if guard.y>0 and shield.y<=0:
			break_age=-1
			cue("guard_up")
		elif guard.y>0 and guard.x<shield.x:cue("guard_hit")
		# A break is latched by shield_broken() from the gameplay event, not read from the snapshot;
		# a shield switched off (or out of MP) just leaves quietly.
	else:
		display_hp=h
		display_mp=m
		guard_display=guard.x
		initialized=true
	bonus_capacity=cap
	shield=guard
	hp=h
	mp=m
	wand_left=left
	queue_redraw()

## Tests and layout checks: the numbers as drawn (usable totals: base + active bonus).
func shown_numbers()->Dictionary:
	return {"hp":maxi(0,roundi(hp.x+hp.w)),"mp":maxi(0,roundi(mp.x+mp.w)),"shield":maxi(0,roundi(shield.x)),"shield_on":shield.y>0}

## The progression header sits on the same plane as the wand bars, above them (above the shield's lane
## when it shows): strip space (its own px) to reference space, then the panel's projection.
func header_point(p: Vector2) -> Vector2:
	var unit: float = 177.0 / progression.size.x
	var seam: float = -16.0 if shield.y > 0 or break_age >= 0 else -2.0
	return point(-2 + unit * p.x, seam - progression.size.y * unit + unit * p.y)

## The block on screen: the projected corners of the header and the bars.
func panel_rect() -> Rect2:
	var r := Rect2(header_point(Vector2.ZERO), Vector2.ZERO)
	for q in [header_point(Vector2(progression.size.x, 0)), header_point(Vector2(0, progression.size.y)), header_point(progression.size), point(-2, 34), point(175, 34), point(175, -2), point(-2, -2)]:
		r = r.expand(q)
	return r

# The block is one panel turned in 3D [Sir, 2026-11-30]: yawed toward the screen's centre (its outer edge
# nearer the viewer, taller; the inner edge farther, shorter) and pitched back a little (its top farther).
# Every quad, glyph and polygon vertex goes through it: rotate, then a perspective divide. Reference space:
# the bars span x -2..175, y -2..34 (the header and the shield's lane above, y < 0).
const YAW_DEG := 30.0        # [Sir, 2026-11-30: "stronger"; 22/6/420 read flat; variants rendered, this one chosen]
const PITCH_DEG := 8.0
const VIEW_D := 300.0        # the eye's distance from the panel, in reference units: nearer = stronger perspective
const PIVOT := Vector2(87.0, 0.0) # the panel turns about this point (the bars' top edge, mid-width)
var yaw_deg := YAW_DEG
var pitch_deg := PITCH_DEG
var view_d := VIEW_D

## A reference-space point on the turned panel, in reference units round PIVOT (before placement).
func project(v: Vector2, sign_x: float) -> Vector2:
	var lx := v.x - PIVOT.x
	var ly := v.y - PIVOT.y
	var a := deg_to_rad(yaw_deg) * sign_x
	var b := deg_to_rad(pitch_deg)
	var x1 := lx * cos(a)
	var z1 := -lx * sin(a)           # the outer edge comes nearer (z < 0)
	var y2 := ly * cos(b)
	var z2 := z1 - ly * sin(b)       # the top (y < 0) leans away (z > 0)
	var k := view_d / maxf(view_d + z2, 1.0)
	var kx := view_d / maxf(view_d + z1, 1.0) # [Sir, 2026-11-30: "straight"] x takes the yaw's depth only, so the
	return PIVOT + Vector2(x1 * kx, y2 * k)    # panel's vertical edges stay plumb under the pitch (the top still recedes)

# Text stays readable in either hand: the left-hand block is the mirror turn.
func point(x:float,y:float)->Vector2:
	var s:=minf(size.x/720.0,size.y/405.0)
	var sign_x:float=-1.0 if wand_left else 1.0
	var start:=20.0*s if wand_left else size.x-194*s
	return motion_offset*s+Vector2(start,size.y-59*s)+project(Vector2(x,y),sign_x)*s

## A quad with a side under a quarter of a screen pixel (the break pieces' last frames, the
## shield fill growing from 0, a zero-size control) is not drawn: the triangulator rejects such
## slivers [Render regression, 2026-11-29].
func quad_drawable(x:float,y:float,w:float,h:float)->bool:
	if w<=0 or h<=0:return false
	var a:=point(x,y)
	return a.distance_to(point(x+w,y))>=.25 and a.distance_to(point(x,y+h))>=.25

func quad(x:float,y:float,w:float,h:float,c:Color)->void:
	if not quad_drawable(x,y,w,h):return
	draw_colored_polygon(PackedVector2Array([point(x,y),point(x+w,y),point(x+w,y+h),point(x,y+h)]),c)

func text_pixels(text: String, x: float, y: float, unit: float, ink: Color) -> void:
	Lettering.paint(text, x, y, unit, ink, quad)

func meter(y:float,h:float,value:Vector4,tint:Color,tag:String)->void:
	var capacity:=maxf(1,value.y+(bonus_capacity.x if tag=="HP" else bonus_capacity.y))
	var fill:=169*clampf(value.x/capacity,0,1)
	var bonus:=clampf(169*value.w/capacity,0,169-fill)
	quad(2,y,169,h,Color("#191d2a"))
	var health_row:=tag=="HP"
	var loss:=weight("hurt" if health_row else "spent")
	var gain:=weight("heal" if health_row else "regen")
	quad(2,y,fill,h,tint.lerp(Color.WHITE,loss*.48))
	if gain>0:
		var edge:=fill*(1-gain)
		quad(2+edge,y,minf(8,fill-edge),h,Color("#a4ffbc") if health_row else Color("#dbffff"))
	if not health_row and weight("empty")>0:
		var e:=weight("empty")
		quad(2,y,169,h,Color("#267d98").lerp(Color("#191d2a"),1-e*absf(cos(e*TAU))))
	if health_row and death_age>=0:
		quad(2,y,169*(1-smoothstep(.08,.63,death_age)),h,Color("#a82232").lerp(Color("#fbeaeb"),1-smoothstep(0,.15,death_age)))
	var bonus_color:=Color("#ffab25") if tag=="HP" else Color("#ae80ff")
	var gain_bonus:=weight("bonus_hp" if health_row else "bonus_mp")
	quad(2+fill,y,bonus,h,bonus_color.lerp(Color.WHITE,.65*gain_bonus))
	if bonus>=2 and fill>=1:quad(2+fill,y,1,h,bonus_color.darkened(.55))
	quad(2+fill+bonus,y,clampf(169*value.z/capacity,0,169-fill-bonus),h,tint.darkened(.58))
	var actual:=hp if health_row else mp
	var number:=str(maxi(0,roundi(actual.x+actual.w)))
	var unit:=1.9 if tag=="HP" else 1.45
	var baseline:=y+(h-5*unit)*.5
	text_pixels(number,9,baseline+1,unit,Color("#362632"))
	text_pixels(number,8,baseline,unit,Color.WHITE)
	text_pixels(tag,149,y+(h-6.25)*.5,1.25,Color("#102434"))
	text_pixels(tag,148,y+(h-6.25)*.5-.6,1.25,Color("#fff3f3"))

func _draw()->void:
	if size.x <= 0 or size.y <= 0 or progression.size.x <= 0: return
	progression.paint(self, header_point) # the Adv. Rank / Player Lv strip and its In-Combat band, on the same plane
	quad(-2,-2,177,36,Color("#344050"))
	quad(-1,-1,175,34,Color("#080b13"))
	meter(1,16,display_hp,HEALTH,"HP")
	meter(20,10,display_mp,MANA,"MP")

	# Barrier health is separate from spendable HP; hide the lane when inactive.
	if break_age>=.18:
		var u:=clampf((break_age-.18)/.64,0,1)
		for i in 5:
			var x:=2+i*34+(i-2)*8*u
			var y:=-13-13*sin(u*PI)+25*u*u
			quad(x,y,32*(1-u),7*(1-u),Color("#a8daff").lerp(Color("#384150"),u))
		return
	if shield.y>0 or break_age>=0:
		quad(-2,-16,177,15,Color("#344050"))
		quad(-1,-15,175,13,Color("#080b13"))
		quad(2,-13,169,10,Color("#24303b"))
		var guard_max:=shield.y if shield.y>0 else old_guard_max
		var grow:=1-pow(weight("guard_up"),2)
		var tone:=Color("#8cbce0").lerp(Color.WHITE,weight("guard_hit"))
		quad(2,-13,169*clampf(guard_display/maxf(guard_max,1),0,1)*grow,10,tone)
		if break_age>=0:
			quad(2,-13,169,10,Color("#f2fbff").lerp(Color("#818da4"),break_age/.18))
			for i in 4:
				draw_polyline(PackedVector2Array([point(28+i*35,-13),point(32+i*35,-10),point(27+i*35,-7),point(30+i*35,-3)]),Color("#152030"),1.5)
		for i in range(1,5):quad(2+169*i/5.0,-13,1,10,Color("#222e3f"))
		var rim:=PackedVector2Array([point(6,-12),point(14,-12),point(14,-8),point(10,-4),point(6,-8)])
		draw_colored_polygon(rim,Color("#101e31"))
		draw_colored_polygon(PackedVector2Array([point(8,-11),point(12,-11),point(12,-8),point(10,-6),point(8,-8)]),Color.WHITE)
		var amount:=str(maxi(0,roundi(shield.x)))
		text_pixels(amount,19,-11,1.25,Color("#233046"))
		text_pixels(amount,18,-12,1.25,Color.WHITE)

