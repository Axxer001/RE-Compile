extends Control
## The boss HP bar [Sir, 2026-11-30; docs/plan-mortis-boss.md §4]: top centre under the compass, in the
## vitals' plate style (steel frame, dark plate, the five-row pixel lettering): the boss's band name over
## a red fill with a lagging pale trail. Shows while a boss is alive and fighting. Presentation only.

const Lettering = preload("res://scripts/ui/vitals_lettering.gd")
const STEEL := Color("#344050")
const PLATE := Color("#080b13")
const TRACK := Color("#191d2a")
const RED := Color("#ff2631")
const TRAIL := Color("#fff3f3")
const INK := Color("#fff3f3")
const SHADOW := Color("#362632")
const W := 480.0
const H := 46.0
const TOP := 118.0               # px: under the compass's heading readout
const UNIT := 2.0                # the band name's lettering

var band := ""
var frac := 1.0
var trail := 1.0                 # the lost HP shows a moment longer, then drains
var shown := false

func _ready() -> void:
	name = "BossBar"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false

## `name_in` "" hides it.
func show_boss(name_in: String, fraction: float, delta: float) -> void:
	var on := name_in != ""
	if on and not shown: trail = fraction
	shown = on
	visible = on
	if not on: return
	band = name_in
	frac = clampf(fraction, 0.0, 1.0)
	trail = maxf(frac, move_toward(trail, frac, delta * 0.35))
	queue_redraw()

func _draw() -> void:
	if not shown: return
	var x0 := roundf(get_viewport_rect().size.x * 0.5 - W * 0.5)
	var y0 := TOP
	draw_rect(Rect2(x0, y0, W, H), STEEL)
	draw_rect(Rect2(x0 + 1, y0 + 1, W - 2, H - 2), PLATE)
	draw_rect(Rect2(x0 + 1, y0 + 1, W - 2, 2), RED.darkened(0.3))
	var tw := _width(band, UNIT)
	Lettering.paint(band, x0 + (W - tw) * 0.5 + 1, y0 + 8 + 1, UNIT, SHADOW, _pixel)
	Lettering.paint(band, x0 + (W - tw) * 0.5, y0 + 8, UNIT, INK, _pixel)
	var bx := x0 + 8
	var by := y0 + 26
	var bw := W - 16
	draw_rect(Rect2(bx - 1, by - 1, bw + 2, 14), STEEL)
	draw_rect(Rect2(bx, by, bw, 12), TRACK)
	draw_rect(Rect2(bx, by, roundf(bw * trail), 12), TRAIL.darkened(0.25))
	draw_rect(Rect2(bx, by, roundf(bw * frac), 12), RED)
	draw_rect(Rect2(bx, by, roundf(bw * frac), 3), RED.lightened(0.35))

func _width(t: String, u: float) -> float:
	var w := 0.0
	for ch in t: w += (Lettering.GLYPHS[ch].length() / 5 + 1) * u
	return w - u

func _pixel(x: float, y: float, w: float, h: float, ink: Color) -> void:
	draw_rect(Rect2(x, y, w, h), ink)
