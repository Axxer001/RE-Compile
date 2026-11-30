extends Control
## Flat companion to the wand vitals. The gameplay snapshot owns every number.
## [Sir, 2026-11-30: the vitals block turned in 3D] When `external` is set, the strip draws nothing itself:
## the wand vitals paint it (paint()) through their 3D projection, and redraw when it says so
## (redraw_needed), so the strip, the band and the bars share one plane.

signal redraw_needed

var external := false
const AbilityPage = preload("res://scripts/core/ability_page.gd")
const Lettering = preload("res://scripts/ui/vitals_lettering.gd")
const CAPTION_UNIT := 2.35 # [2026-11-30: 2.0 fell to 1.3 screen px at 1280x720 on the turned panel's far edge]
const VALUE_UNIT := 3.0
const STEEL := Color("#344050")
const PLATE := Color("#080b13")
const TRACK := Color("#191d2a")
const CYAN := Color("#20dfef")
const GOLD := Color("#ffab25")
const MUTED := Color("#b6c5d0")
const RED := Color("#ff2631")
const XP_UNIT := 1.95            # the XP line's lettering [2026-11-30: 1.5 fell under 1.5 screen px at 1280x720 on the turned panel]
const COMBAT_H := 34.0           # the In-Combat band on top of the strip [Sir, 2026-11-29]

var rank := ""
var level := 0
var xp := 0
var required := 1
var fill := 0.0
var target := 0.0
# Normalised countdowns; the old glyph leaves before the new glyph lands.
const PROMOTION_S := 0.92
const SWAP_PHASE := 0.32
var _previous_rank := ""
var _previous_level := ""
var _rank_flash := 0.0
var _level_flash := 0.0
var _xp_flash := 0.0
var _rollover := false
var combat := false
var combat_s := ""                # the encounter countdown, "" when none

func _ready() -> void:
	custom_minimum_size = Vector2(320, 68)
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)

## In combat: the strip grows a red band above the rank and level (the header's bottom stays on the
## wand bars, so it grows upward). Replaces the floating ENCOUNTER plaque.
## Returns true when the band changed (the vitals then re-project the header).
func set_combat(on: bool, seconds: String) -> bool:
	if on == combat and seconds == combat_s: return false
	combat = on
	combat_s = seconds
	custom_minimum_size = Vector2(320, 68 + (COMBAT_H if on else 0.0))
	size = custom_minimum_size
	_redraw()
	return true

func reset_silent() -> void:
	level = 0
	_rollover = false
	_rank_flash = 0.0
	_level_flash = 0.0
	_xp_flash = 0.0
	set_process(false)
	_redraw()

func refresh(next_rank: String, next_level: int, current: int, threshold: int) -> void:
	threshold = maxi(1, threshold)
	if level == next_level and rank == next_rank and current == xp and threshold == required:
		return
	target = clampf(float(current) / threshold, 0.0, 1.0)
	if level == 0 or next_level < level or AbilityPage.rank_index(next_rank) < AbilityPage.rank_index(rank):
		reset_silent()
		fill = target
	else:
		if rank != next_rank and AbilityPage.rank_index(next_rank) > AbilityPage.rank_index(rank):
			_previous_rank = _visible_value(_previous_rank, rank, _rank_flash)
			_rank_flash = 1.0
		if next_level > level:
			_previous_level = _visible_value(_previous_level, str(level), _level_flash)
			_level_flash = 1.0
			_rollover = true
		elif current > xp:
			_xp_flash = 1.0
	rank = next_rank
	level = next_level
	xp = current
	required = threshold
	_redraw()
	set_process(_rollover or fill != target or maxf(_rank_flash, maxf(_level_flash, _xp_flash)) > 0.0)

func _process(delta: float) -> void:
	fill = move_toward(fill, 1.0 if _rollover else target, delta * (4.0 if _rollover else 2.5))
	if _rollover and fill >= 1.0:
		_rollover = false
		fill = 0.0
	_rank_flash = move_toward(_rank_flash, 0.0, delta / PROMOTION_S)
	_level_flash = move_toward(_level_flash, 0.0, delta / PROMOTION_S)
	_xp_flash = move_toward(_xp_flash, 0.0, delta * 2.8)
	_redraw()
	if not _rollover and fill == target and maxf(_rank_flash, maxf(_level_flash, _xp_flash)) == 0.0:
		set_process(false)

func _redraw() -> void:
	queue_redraw()
	if external: redraw_needed.emit()

func _draw() -> void:
	if external: return
	paint(self, func(p: Vector2) -> Vector2: return p)

var _ci: CanvasItem
var _map: Callable

## Draws the strip onto `ci`, every vertex in strip space mapped by `map` (Vector2 -> Vector2).
func paint(ci: CanvasItem, map: Callable) -> void:
	if level == 0: return
	_ci = ci
	_map = map
	var o := 0.0
	if combat:
		o = COMBAT_H
		_rect(Rect2(0, 0, 320, COMBAT_H + 1), STEEL)
		_rect(Rect2(1, 1, 318, COMBAT_H - 1), PLATE)
		_rect(Rect2(1, 1, 318, 3), RED)
		_rect(Rect2(1, COMBAT_H - 3, 318, 2), RED.darkened(0.4))
		_poly([Vector2(9, 10), Vector2(19, 10), Vector2(24, 17), Vector2(19, 25), Vector2(9, 25)], RED)
		_poly([Vector2(9, 10), Vector2(19, 10), Vector2(24, 17), Vector2(9, 17)], RED.lightened(0.3))
		Lettering.paint("IN COMBAT", 33 + 1, 10 + 1, VALUE_UNIT, Color("#362632"), _pixel)
		Lettering.paint("IN COMBAT", 33, 10, VALUE_UNIT, Color.WHITE, _pixel)
		if combat_s != "":
			_rect(Rect2(244, 7, 70, 21), Color("#2a1219"))
			Lettering.paint(combat_s, 252, 12, CAPTION_UNIT, GOLD, _pixel)
	_rect(Rect2(0, o, 320, 68), STEEL)
	_rect(Rect2(1, o + 1, 318, 66), PLATE)
	_rect(Rect2(3, o + 3, 82, 62), TRACK.lerp(GOLD, _rank_flash * 0.55))
	_rect(Rect2(87, o + 3, 230, 62), TRACK.lerp(CYAN, _level_flash * 0.35))
	Lettering.paint("ADV. RANK", 9, o + 13, CAPTION_UNIT, MUTED, _pixel)
	Lettering.paint("PLAYER LV", 96, o + 13, CAPTION_UNIT, MUTED, _pixel)
	_draw_value(_previous_rank, rank, _rank_flash, 9, o + 33, GOLD, GOLD)
	_draw_value(_previous_level, str(level), _level_flash, 96, o + 33, Color.WHITE, CYAN)
	var digits := str(level).length()
	if _level_flash > 0.0: digits = maxi(digits, _previous_level.length())
	Lettering.paint("%d/%d XP" % [xp, required], 96 + digits * 4 * VALUE_UNIT + 12, o + 37, XP_UNIT, MUTED, _pixel)
	_rect(Rect2(96, o + 55, 211, 6), STEEL)
	_rect(Rect2(96, o + 55, roundf(fill * 211), 6), CYAN.lerp(Color.WHITE, maxf(_xp_flash, _level_flash)))

func _visible_value(previous: String, current: String, countdown: float) -> String:
	return previous if countdown > 1.0 - SWAP_PHASE else current

func _draw_value(previous: String, current: String, countdown: float, x: float, y: float, ink: Color, accent: Color) -> void:
	if countdown <= 0.0:
		Lettering.paint(current, x, y, VALUE_UNIT, ink, _pixel)
		return
	var phase := 1.0 - countdown
	var value := _visible_value(previous, current, countdown)
	var offset := 0.0
	var unit := VALUE_UNIT
	var color := ink
	if phase < SWAP_PHASE:
		var leave := phase / SWAP_PHASE
		offset = -roundf(4.0 * leave)
		color = ink.lerp(accent, sin(PI * leave)).lerp(Color.WHITE, leave)
		color.a = 1.0 - 0.68 * smoothstep(0.55, 1.0, leave)
	else:
		var arrive := (phase - SWAP_PHASE) / (1.0 - SWAP_PHASE)
		var settle := 1.0 - smoothstep(0.0, 0.65, arrive)
		offset = roundf(4.0 * settle)
		unit += 0.72 * settle
		color = ink.lerp(accent, sin(PI * arrive)).lerp(Color.WHITE, settle)
		var streak := 1.0 - smoothstep(0.12, 0.85, arrive)
		if streak > 0.0:
			_rect(Rect2(x, y + 19.0, (current.length() * 4.0 * VALUE_UNIT + 3.0) * streak, 2.0), Color(accent, streak))
	Lettering.paint(value, x, y + offset, unit, color, _pixel)

func _pixel(x: float, y: float, w: float, h: float, ink: Color) -> void:
	_rect(Rect2(x, y, w, h), ink)

## A rect as its four mapped corners; one under a quarter pixel across is skipped (the triangulator
## rejects slivers, e.g. the XP fill at 0).
func _rect(r: Rect2, c: Color) -> void:
	if r.size.x <= 0.0 or r.size.y <= 0.0: return
	var a: Vector2 = _map.call(r.position)
	var b: Vector2 = _map.call(Vector2(r.end.x, r.position.y))
	var cc: Vector2 = _map.call(r.end)
	var d: Vector2 = _map.call(Vector2(r.position.x, r.end.y))
	if a.distance_to(b) < 0.25 or a.distance_to(d) < 0.25: return
	_ci.draw_colored_polygon(PackedVector2Array([a, b, cc, d]), c)

func _poly(pts: Array, c: Color) -> void:
	var out := PackedVector2Array()
	for q in pts: out.append(_map.call(q))
	_ci.draw_colored_polygon(out, c)
