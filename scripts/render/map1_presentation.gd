extends RefCounted
## Map 1, the Dark Forest: the resolved presentation state [2026-11-25].
## One object per run owns begin/end/curve/far/grass and moves them together, so
## the fog's start never outruns its end, the camera's far plane never falls short,
## and the grass never draws past what the fog lets you see. Replaces the ternary
## block in main._map1_step and the per-tile grass reach walk.
##
## The approved looks are preserved as zone targets: camp 3.0/0.8, the forest's
## haze 0.0/0.9, a closed field 8.0/2.2. The rate limiter only smooths the
## transition between them; it never changes the settled value.

const ArtDirection = preload("res://scripts/render/art_direction.gd")
const Map1Fog = preload("res://scripts/world/map1_fog.gd")

const MARGIN_M := 1.0          # the fog's start stays this far inside its end
const FAR_MARGIN := 8.0        # the camera draws this far past the fog's opaque edge
const RATE := 2.5              # 1/s: the near-field haze and curve follow their target this fast
const EPS_BEGIN := 0.002
const EPS_CURVE := 0.002
const EPS_GRASS := 0.01

var begin := 0.0
var end := 30.0
var curve := 0.9
var far := ArtDirection.FAR_CLIP
var grass := 25.0
var ready := false

static func target_begin(zone: String) -> float:
	if zone == "camp": return ArtDirection.FOG_BEGIN
	if zone == "peace": return Map1Fog.PEACE_BEGIN
	return Map1Fog.HAZE_BEGIN

static func target_curve(zone: String) -> float:
	if zone == "camp": return 0.8
	if zone == "peace": return Map1Fog.PEACE_CURVE
	return Map1Fog.HAZE_CURVE

func reset() -> void:
	begin = 0.0
	end = 30.0
	curve = 0.9
	far = ArtDirection.FAR_CLIP
	grass = 25.0
	ready = false

## One frame. end_now is the world's visibility with the fog's breathing already
## in it; zone is the area the player is in; grass_want the reach that area asks
## for (the preset's grass distance, or the closed field's budget).
func resolve(dt: float, end_now: float, zone: String, grass_want: float) -> void:
	end = maxf(end_now, 1.0)
	var want_b := target_begin(zone)
	var want_c := target_curve(zone)
	if not ready:
		begin = want_b
		curve = want_c
		grass = grass_want
		ready = true
	else:
		var k := 1.0 - exp(-maxf(dt, 0.0) * RATE)
		begin = lerpf(begin, want_b, k)
		curve = lerpf(curve, want_c, k)
		grass = lerpf(grass, grass_want, k)
		if absf(begin - want_b) < EPS_BEGIN: begin = want_b
		if absf(curve - want_c) < EPS_CURVE: curve = want_c
		if absf(grass - grass_want) < EPS_GRASS: grass = grass_want
	# After every input, and always: 0 <= begin <= end - MARGIN.
	begin = clampf(begin, 0.0, maxf(0.0, end - MARGIN_M))
	curve = clampf(curve, 0.5, 3.5)
	far = maxf(ArtDirection.FAR_CLIP, end + FAR_MARGIN)
	grass = clampf(grass, 20.0, 120.0)
