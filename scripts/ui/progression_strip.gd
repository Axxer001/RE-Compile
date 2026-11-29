extends Control
## Flat companion to the wand vitals. The gameplay snapshot owns every number.
const AbilityPage = preload("res://scripts/core/ability_page.gd")
const Lettering = preload("res://scripts/ui/vitals_lettering.gd")
const CAPTION_UNIT := 2.0
const VALUE_UNIT := 3.0
const STEEL := Color("#344050")
const PLATE := Color("#080b13")
const TRACK := Color("#191d2a")
const CYAN := Color("#20dfef")
const GOLD := Color("#ffab25")
const MUTED := Color("#b6c5d0")
const RED := Color("#ff2631")
const COMBAT_H := 34.0           # the In-Combat band on top of the strip [Sir, 2026-11-29]

var rank := ""
var level := 0
var xp := 0
var required := 1
var fill := 0.0
var target := 0.0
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
	queue_redraw()
	return true

func reset_silent() -> void:
	level = 0
	_rollover = false
	_rank_flash = 0.0
	_level_flash = 0.0
	_xp_flash = 0.0
	set_process(false)
	queue_redraw()

func refresh(next_rank: String, next_level: int, current: int, threshold: int) -> void:
	threshold = maxi(1, threshold)
	if level == next_level and rank == next_rank and current == xp and threshold == required:
		return
	target = clampf(float(current) / threshold, 0.0, 1.0)
	if level == 0 or next_level < level:
		reset_silent()
		fill = target
	else:
		if rank != next_rank and AbilityPage.rank_index(next_rank) > AbilityPage.rank_index(rank):
			_rank_flash = 1.0
		if next_level > level:
			_level_flash = 1.0
			_rollover = true
		elif current > xp:
			_xp_flash = 1.0
	rank = next_rank
	level = next_level
	xp = current
	required = threshold
	queue_redraw()
	set_process(_rollover or fill != target or maxf(_rank_flash, maxf(_level_flash, _xp_flash)) > 0.0)

func _process(delta: float) -> void:
	fill = move_toward(fill, 1.0 if _rollover else target, delta * (4.0 if _rollover else 2.5))
	if _rollover and fill >= 1.0:
		_rollover = false
		fill = 0.0
	_rank_flash = move_toward(_rank_flash, 0.0, delta * 1.5)
	_level_flash = move_toward(_level_flash, 0.0, delta * 1.7)
	_xp_flash = move_toward(_xp_flash, 0.0, delta * 2.8)
	queue_redraw()
	if not _rollover and fill == target and maxf(_rank_flash, maxf(_level_flash, _xp_flash)) == 0.0:
		set_process(false)

func _draw() -> void:
	if level == 0: return
	var o := 0.0
	if combat:
		o = COMBAT_H
		draw_rect(Rect2(0, 0, 320, COMBAT_H + 1), STEEL)
		draw_rect(Rect2(1, 1, 318, COMBAT_H - 1), PLATE)
		draw_rect(Rect2(1, 1, 318, 3), RED)
		draw_rect(Rect2(1, COMBAT_H - 3, 318, 2), RED.darkened(0.4))
		draw_colored_polygon(PackedVector2Array([Vector2(9, 10), Vector2(19, 10), Vector2(24, 17), Vector2(19, 25), Vector2(9, 25)]), RED)
		draw_colored_polygon(PackedVector2Array([Vector2(9, 10), Vector2(19, 10), Vector2(24, 17), Vector2(9, 17)]), RED.lightened(0.3))
		Lettering.paint("IN COMBAT", 33 + 1, 10 + 1, VALUE_UNIT, Color("#362632"), _pixel)
		Lettering.paint("IN COMBAT", 33, 10, VALUE_UNIT, Color.WHITE, _pixel)
		if combat_s != "":
			draw_rect(Rect2(244, 7, 70, 21), Color("#2a1219"))
			Lettering.paint(combat_s, 252, 12, CAPTION_UNIT, GOLD, _pixel)
	draw_rect(Rect2(0, o, 320, 68), STEEL)
	draw_rect(Rect2(1, o + 1, 318, 66), PLATE)
	draw_rect(Rect2(3, o + 3, 82, 62), TRACK.lerp(GOLD, _rank_flash * 0.55))
	draw_rect(Rect2(87, o + 3, 230, 62), TRACK.lerp(CYAN, _level_flash * 0.35))
	Lettering.paint("ADV. RANK", 9, o + 13, CAPTION_UNIT, MUTED, _pixel)
	Lettering.paint("PLAYER LV", 96, o + 13, CAPTION_UNIT, MUTED, _pixel)
	Lettering.paint(rank, 9, o + 33, VALUE_UNIT, GOLD.lerp(Color.WHITE, _rank_flash), _pixel)
	Lettering.paint(str(level), 96, o + 33, VALUE_UNIT, Color.WHITE, _pixel)
	Lettering.paint("%d/%d XP" % [xp, required], 96 + str(level).length() * 4 * VALUE_UNIT + 10, o + 38, 1.5, MUTED, _pixel)
	draw_rect(Rect2(96, o + 55, 211, 6), STEEL)
	draw_rect(Rect2(96, o + 55, roundf(fill * 211), 6), CYAN.lerp(Color.WHITE, maxf(_xp_flash, _level_flash)))

func _pixel(x: float, y: float, w: float, h: float, ink: Color) -> void:
	draw_rect(Rect2(x, y, w, h), ink)
