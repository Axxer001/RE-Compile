extends RefCounted
## Headless tests for Map 1's resolved presentation state [2026-11-25].
## Never awaits rendering.

const Presentation = preload("res://scripts/render/map1_presentation.gd")
const Rules = preload("res://scripts/core/map1_rules.gd")

static func run(check: Callable) -> void:
	# 1. Range validity: at every end and in every zone, begin stays inside end.
	var bad := 0
	for end_now in [1.0, 4.1, 5.0, 8.0, 12.0, 20.0, 30.0, 45.0, 60.0]:
		for zone in ["camp", "pathway", "peace", "chunk"]:
			var p := Presentation.new()
			p.resolve(1.0 / 60.0, end_now, zone, 25.0)
			p.resolve(1.0 / 60.0, end_now, zone, 25.0)
			if not (p.begin >= 0.0 and p.begin <= end_now - Presentation.MARGIN_M + 1e-4 and p.end >= p.begin and p.far >= p.end and p.far >= p.grass):
				bad += 1
	check.call(bad == 0, "fog range is valid in every zone (bad=%d)" % bad)

	# 2. Reset adopts its targets on the next resolve (no stale state across runs).
	var p2 := Presentation.new()
	p2.begin = 7.5
	p2.ready = true
	p2.reset()
	p2.resolve(1.0 / 60.0, 30.0, "camp", 40.0)
	check.call(absf(p2.begin - Presentation.target_begin("camp")) < 1e-4 and absf(p2.curve - Presentation.target_curve("camp")) < 1e-4 and absf(p2.grass - 40.0) < 1e-4 and p2.ready, "reset adopts the zone's targets on the next resolve")

	# 3. Large frame delta stays valid and makes progress (no overshoot past the target).
	var p3 := Presentation.new()
	p3.resolve(1.0 / 60.0, 60.0, "camp", 40.0)
	p3.resolve(0.5, 5.0, "peace", 25.0)
	check.call(p3.begin >= 0.0 and p3.begin <= 5.0 - Presentation.MARGIN_M + 1e-4 and p3.begin <= 40.0 and p3.curve >= 0.5 and p3.curve <= 3.5, "a 0.5 s frame stays valid (begin=%.2f end=%.2f)" % [p3.begin, p3.end])

	# 4. The combat-end swap: drive the rules through a full fight and check that the
	#    resolved near-field stays continuous and that the rules fire one of each event.
	var r := Rules.new()
	r.reset(7)
	r.enter_pathway()
	r.enter_chunk()
	var q := Presentation.new()
	var worst_begin := 0.0
	var worst_curve := 0.0
	var last_begin := 0.0
	var first := true
	var invalid := 0
	var starts := 0
	var ends := 0
	var opens := 0
	var cancels := 0
	var zone := "chunk"
	for i in 60 * 18:
		if r.phase == "combat": r.queue.clear() # nothing more to come: the fight ends at once
		var alive := 0
		var evs: Array = r.step(1.0 / 60.0, true, alive, true)
		for ev in evs:
			var e := String(ev.event)
			if e == "combat_start": starts += 1
			elif e == "combat_end": ends += 1
			elif e == "exits_open": opens += 1
			elif e == "start_cancelled": cancels += 1
		if r.phase in ["starting", "combat", "ending"]:
			zone = "chunk"
		else:
			zone = "peace"
		var breath := 0.9
		var end_now := r.timed_visibility() * breath
		if end_now < 1.0: end_now = 1.0
		q.resolve(1.0 / 60.0, end_now, zone, 25.0)
		if not (q.begin >= 0.0 and q.begin <= q.end - Presentation.MARGIN_M + 1e-4): invalid += 1
		if not first:
			worst_begin = maxf(worst_begin, absf(q.begin - last_begin))
		last_begin = q.begin
		first = false
	check.call(invalid == 0, "fog range stays valid through a fight (invalid=%d)" % invalid)
	check.call(worst_begin <= 0.5, "fog begin moves at most 0.5 m/frame through the swap (%.2f)" % worst_begin)
	check.call(starts == 1 and ends == 1 and opens == 1, "one combat_start, one combat_end, one exits_open (%d/%d/%d)" % [starts, ends, opens])

	# 5. Cancellation: 3 m in starts the blackout, stepping back out cancels it before
	#    the swap -- exactly one start_cancelled and no combat_start.
	var r3 := Rules.new()
	r3.reset(7)
	r3.enter_pathway()
	r3.enter_chunk()
	var announced := 0
	for i in 31: # 0.5 s inside [plan-map1-branching-route §2]
		for ev in r3.step(1.0 / 60.0, true, 0, true):
			if String(ev.event) == "combat_starting": announced += 1
	var cancelled := 0
	var starts3 := 0
	for i in 60 * 2:
		var evs: Array = r3.step(1.0 / 60.0, false, 0, true) # stepped back out: the fog lifts again
		for ev in evs:
			if String(ev.event) == "start_cancelled": cancelled += 1
			if String(ev.event) == "combat_start": starts3 += 1
	check.call(announced == 1 and cancelled == 1 and starts3 == 0, "0.5 s inside announces the blackout once; stepping back out cancels it once, no fight (announced=%d cancelled=%d starts=%d)" % [announced, cancelled, starts3])

	# 6. Far plane and curve stay sane at the extremes.
	var p4 := Presentation.new()
	p4.resolve(1.0 / 60.0, 4.1, "chunk", 25.0)
	check.call(p4.begin <= p4.end - Presentation.MARGIN_M + 1e-4 and p4.far >= Presentation.FAR_MARGIN and p4.curve >= 0.5, "at the 5 m blackout: begin=%.2f end=%.2f far=%.1f" % [p4.begin, p4.end, p4.far])
