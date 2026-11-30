extends Control
## Map 1's compass [Sir, 2026-11-29; docs/plan-map1-branching-route.md §5], drawn in the wand vitals'
## pixel style (whole logical pixels at UNIT screen px, the vitals' palette and five-row lettering): a
## heading strip top middle; the Boss node's marker at its real position from the start (a guide);
## aggroed hostiles as icons that grow with closeness and recolour at the start of their skill wind-up
## (a Sprite's pounce charge, Mortus's charge). The minimap and full map were removed [Sir, 2026-11-29].
## Presentation only: main's route state is read, never changed.

const Lettering = preload("res://scripts/ui/vitals_lettering.gd")
const UNIT := 3.0                       # screen px per logical pixel
const FRAME := Color("#344050")
const INSET := Color("#080b13")
const INK := Color("#fff3f3")
const DIM := Color("#5d6b7d")
const HOSTILE := Color("#ff2631")
const WINDUP := Color("#ffab25")        # the vitals' bonus amber: a skill winding up
const BOSS := Color("#ae80ff")
const GOLD := Color("#f2c230")
const COMPASS_W := 128.0                # logical px: 180 degrees across
const COMPASS_H := 13.0
const COMPASS_FOV := PI

var main: Node3D
var suppressed := false                 # tests reading the world's own pixels (the render suite) hide it
var compass_marks: Array = []           # tests: [kind, x (logical px), size, colour] last drawn
var _origin := Vector2.ZERO
var _unit := UNIT

## Icons, 5 x 5 pixel grids.
const ICON := {
	"boss": "0010001110111110111000100",
}

func setup(m: Node3D) -> void:
	main = m
	name = "RouteHud"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func active() -> bool:
	return main != null and main.map1 != null and main.route != null and not suppressed

func refresh() -> void:
	visible = active()
	queue_redraw()

# ---- pixel drawing --------------------------------------------------------------------------------

func q(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(_origin + Vector2(floorf(x), floorf(y)) * _unit, Vector2(maxf(1.0, roundf(w)), maxf(1.0, roundf(h))) * _unit), c)

func icon(kind: String, x: float, y: float, c: Color) -> void:
	var g: String = ICON[kind]
	var cols := 5
	for row in 5:
		for col in cols:
			if g[row * cols + col] == "1": q(x + col, y + row, 1, 1, c)

func text(t: String, x: float, y: float, c: Color) -> void:
	Lettering.paint(t, x, y, 1.0, c, q)

func panel(x: float, y: float, w: float, h: float) -> void:
	q(x - 2, y - 2, w + 4, h + 4, FRAME)
	q(x - 1, y - 1, w + 2, h + 2, INSET)

# ---- the view ---------------------------------------------------------------------------------------

## The heading's bearing (0 north, +east): the player faces (-sin yaw, -cos yaw).
func heading() -> float:
	return -float(main.player.yaw)

static func bearing(d: Vector2) -> float:
	return atan2(d.x, -d.y)

func aggroed() -> Array:
	var out: Array = []
	for e in main.enemies.values():
		if e.reserve or not e.visible or e.health.dead or not bool(e.aggroed): continue
		out.append(e)
	return out

## What the compass's gem marks now [Sir, 2026-11-30]: {kind: "boss", node} the portal to the Boss node once
## it is out; else {kind: "portal", node} the portal that continues the main line; else {} (nothing yet,
## and nothing inside the Boss node).
func marker_target() -> Dictionary:
	var m1: Node = main.map1
	if m1 == null or not m1.has_method("boss_portal"): return {}
	var bp: Node3D = m1.boss_portal()
	if is_instance_valid(bp): return {"kind": "boss", "node": bp}
	var mp: Node3D = m1.main_portal()
	if is_instance_valid(mp): return {"kind": "portal", "node": mp}
	return {}

static func winding_up(e: Node) -> bool:
	if e.has_method("winding_up"): return e.winding_up() # Mortis: the swing's wind-up and every cast's charge [2026-11-30]
	return "state" in e and e.state == e.State.CHARGE # the Sprite's pounce charge and Mortus's charge (Mortus is a Sprite)

func _draw() -> void:
	if not active(): return
	var vp := get_viewport_rect().size
	compass_marks = []
	_draw_compass(vp)

## A flat-shaded polygon in logical px (low-poly faces, not whole pixels).
func poly(pts: Array, c: Color) -> void:
	var out := PackedVector2Array()
	for p in pts: out.append(_origin + p * _unit)
	draw_colored_polygon(out, c)

## A faceted triangle marker: lit half and shaded half, pointing down; s = half-width.
func facet_tri(x: float, y: float, s: float, c: Color) -> void:
	poly([Vector2(x - s, y), Vector2(x + s, y), Vector2(x, y + s * 1.6)], c.darkened(0.35))
	poly([Vector2(x - s, y), Vector2(x, y), Vector2(x, y + s * 1.6)], c)

## An unsnapped quad: the scaled lettering keeps its proportions.
func qf(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(_origin + Vector2(x, y) * _unit, Vector2(w, h) * _unit), c)

func lettering_w(t: String, u: float) -> float:
	var w := 0.0
	for ch in t: w += (Lettering.GLYPHS[ch].length() / 5 + 1) * u
	return w - u

func text_c(t: String, x: float, y: float, u: float, c: Color, shadow := Color(0, 0, 0, 0)) -> void:
	var x0 := x - lettering_w(t, u) * 0.5
	if shadow.a > 0.0: Lettering.paint(t, x0 + u * 0.5, y + u * 0.5, u, shadow, qf)
	Lettering.paint(t, x0, y, u, c, qf)

# Low-poly bearing strip [Sir, 2026-11-29]: a slanted gunmetal band, degree numbers every 30, the
# cardinals in gold/ink, a centre needle over a slanted heading readout; lettering is the vitals' own.
func _draw_compass(vp: Vector2) -> void:
	_unit = UNIT
	_origin = Vector2(roundf(vp.x * 0.5 - COMPASS_W * UNIT * 0.5), 22.0)
	var W := COMPASS_W
	var H := COMPASS_H
	poly([Vector2(-6, 0), Vector2(W + 6, 0), Vector2(W, H), Vector2(0, H)], Color(INSET, 0.82))
	poly([Vector2(-6, 0), Vector2(W + 6, 0), Vector2(W + 4.5, 2), Vector2(-4.5, 2)], FRAME.lightened(0.15))
	poly([Vector2(0, H), Vector2(W, H), Vector2(W - 1, H + 1), Vector2(1, H + 1)], FRAME)
	var h := heading()
	var to_x := func(b: float) -> float: return W * 0.5 + wrapf(b - h, -PI, PI) / COMPASS_FOV * W
	for k in 24: # a tick every 15 degrees, numbers every 30, letters at the cardinals
		var b := k * PI / 12.0
		if absf(wrapf(b - h, -PI, PI)) > COMPASS_FOV * 0.5 - 0.02: continue
		var x: float = to_x.call(b)
		if k % 6 == 0:
			text_c(["N", "E", "S", "W"][k / 6], x, 3.5, 1.0, GOLD if k == 0 else INK, Color("#362632"))
		elif k % 2 == 0:
			text_c(str(k * 15), x, 3.5, 0.8, DIM.lightened(0.3))
			q(x, H - 2, 0.5, 2, DIM)
		else: q(x, H - 1.5, 0.5, 1.5, DIM)
	facet_tri(W * 0.5, H + 1.5, 2.5, GOLD) # the needle
	var cx := W * 0.5
	poly([Vector2(cx - 11, H + 6), Vector2(cx + 11, H + 6), Vector2(cx + 9, H + 15), Vector2(cx - 9, H + 15)], FRAME.darkened(0.3))
	poly([Vector2(cx - 11, H + 6), Vector2(cx + 11, H + 6), Vector2(cx + 10.5, H + 7.5), Vector2(cx - 10.5, H + 7.5)], Color("#a31d1d"))
	text_c("%03d" % (int(round(rad_to_deg(wrapf(h, 0.0, TAU)))) % 360), cx, H + 8.5, 1.0, Color.WHITE, Color("#362632"))
	var w: Dictionary = main.route_where()
	var here: Vector2 = w.pos
	var boss_d: Vector2 = main.route.map_pos(main.route.boss_id) - here
	# [Sir, 2026-11-30] The Boss node's (violet) gem shows only once the portal to it is out, at that portal;
	# otherwise a gold gem marks the portal that continues the main line; none in the Boss node itself.
	var marker := marker_target()
	var gem_col: Color = BOSS if String(marker.get("kind", "")) == "boss" else GOLD
	if not marker.is_empty():
		var pp: Vector3 = main.player.global_position
		var mn: Node3D = marker.node
		boss_d = Vector2(mn.global_position.x - pp.x, mn.global_position.z - pp.z)
	var bx: float = clampf(to_x.call(bearing(boss_d)), 3.0, W - 3.0)
	if not marker.is_empty():
		poly([Vector2(bx, -8), Vector2(bx + 3, -5), Vector2(bx, -2), Vector2(bx - 3, -5)], gem_col.darkened(0.3)) # a faceted gem
		poly([Vector2(bx, -8), Vector2(bx + 3, -5), Vector2(bx, -5)], gem_col.lightened(0.3))
		poly([Vector2(bx, -8), Vector2(bx - 3, -5), Vector2(bx, -5)], gem_col)
		compass_marks.append([String(marker.kind), bx, 5, gem_col])
	var p: Vector3 = main.player.global_position
	for e in aggroed():
		var d := Vector2(e.global_position.x - p.x, e.global_position.z - p.z)
		var rel := wrapf(bearing(d) - h, -PI, PI)
		var x: float = clampf(to_x.call(bearing(d)), 2.0, W - 2.0)
		var size := int(round(lerpf(5.0, 2.0, clampf(d.length() / 40.0, 0.0, 1.0)))) # closer: bigger
		var c := WINDUP if winding_up(e) else HOSTILE
		facet_tri(x, -2.0 - size * 1.6, size * 0.6, c)
		compass_marks.append(["hostile", x, size, c, absf(rel) > COMPASS_FOV * 0.5])
