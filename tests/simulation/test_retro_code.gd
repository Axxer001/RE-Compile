extends RefCounted
# Retro VFX Phase 2 [Sir, 2026-11-29]: the escalating INT / DOUBLE click feedback, each skill's own
# feel (INT crisp and rising, DOUBLE heavy and deeper), the seals' lit segments and lock-in flash,
# DOUBLE's inner ring by level, the ready-up rumble, and the screen shake (Settings > Screen shake
# scales it; it never moves the aim). Driven through ESpells' own spell_event, as the spells emit it.

static func run(check: Callable, c: Node3D) -> void:
	var es: RefCounted = c.espells
	var rfx: Node3D = c.retro
	var code: Node = rfx.code
	var lofi: CanvasLayer = c.lofi
	var wand: Node3D = c.pcombat.wand
	rfx.reset()
	rfx.counts.clear()
	c.sfx.played.clear()
	lofi._shakes.clear()
	lofi.shake_scale = 1.0
	var rising := func(a: Array) -> bool:
		for i in range(1, a.size()):
			if float(a[i]) <= float(a[i - 1]): return false
		return true

	# INT: five clicks, each stronger than the last; the shoulder seal lights a segment per click.
	es.spell_event.emit(&"int_initialized_blast", &"phase", {"phase": "init"})
	var seal: Node3D = es.fx._one.get("int_initialized_blast")
	var traumas := []
	var squeezes := []
	var glows := []
	var lit := []
	for n in range(1, 6):
		es.spell_event.emit(&"int_initialized_blast", &"beam_added", {"beams": n})
		traumas.append(float(lofi._shakes[-1][0]) if n < 5 else float(lofi._shakes[-2][0])) # at 5 the lock-in's shake follows
		squeezes.append(code.squeeze)
		glows.append(wand.charge_glow)
		code._tick_seals()
		lit.append(int(seal.lit) if seal != null else -1)
	var int_pitch: Array = c.sfx.played.filter(func(p): return p.recipe == "click").map(func(p): return float(p.pitch))
	check.call(seal != null and bool(seal.playing) and lit == [1, 2, 3, 4, 5], "INT: the seal forms on the first click and lights one more square segment per click %s" % str(lit))
	check.call(absf(float(traumas[0]) - 0.03) < 1e-4 and absf(float(traumas[4]) - 0.16) < 1e-4 and rising.call(traumas) and float(lofi._shakes[0][2]) <= 0.08, "INT clicks: crisp short shakes rising 0.03 -> 0.16 %s" % str(traumas))
	check.call(is_equal_approx(float(squeezes[4]), -2.5) and rising.call(squeezes.map(func(v): return -v)) and is_equal_approx(float(glows[4]), 1.0) and rising.call(glows), "each click squeezes the FOV 0.5 deg more (%.1f at 5) and brightens the wand (%.1f)" % [squeezes[4], glows[4]])
	check.call(int_pitch.size() == 5 and rising.call(int_pitch), "INT's click pitch rises a step each time %s" % str(int_pitch))
	var thump: Array = c.sfx.played.filter(func(p): return p.recipe == "blast" and float(p.pitch) < 0.6)
	code._tick_seals()
	check.call(int(rfx.counts.get("lock_in", 0)) == 1 and thump.size() == 1 and Engine.time_scale < 0.5 and float(lofi._shakes[-1][0]) >= 0.3 and is_equal_approx(float(seal.flash), 1.0), "the 5th click locks in: the seal flashes white, 60 ms hitstop, a heavy shake and a low thump")
	# The ready-up: a rumble that rises until the first beam fires.
	var now: float = c.session.run.time
	es.int_state = {"phase": "prep", "prep_until": now + 0.5, "beams": 5, "left": 5, "beam": {}, "start": now}
	code.tick(0.016)
	var half: float = lofi.rumble
	es.int_state.prep_until = now
	code.tick(0.016)
	var full: float = lofi.rumble
	check.call(half > 0.0 and full > half and c.sfx.loop_playing("ready_rumble"), "the 1 s ready-up builds a rumble (%.3f -> %.3f) with its rising sound" % [half, full])
	es.spell_event.emit(&"int_initialized_blast", &"beam", {"left": 4})
	check.call(code.squeeze == 0.0 and wand.charge_glow == 0.0 and lofi.rumble == 0.0 and not c.sfx.loop_playing("ready_rumble") and int(rfx.counts.get("beam_int", 0)) == 1, "firing releases the squeeze, the glow and the rumble; the beam's hitstop and shake play")
	es.int_state = {}
	es.spell_event.emit(&"int_initialized_blast", &"phase", {"phase": ""})
	es.fx.seal_close("int_initialized_blast")
	code.tick(0.016)
	rfx.reset()

	# DOUBLE: heavier thuds, deeper pitch steps, the inner ring growing by level; level 5 locks in.
	rfx.counts.clear()
	c.sfx.played.clear()
	lofi._shakes.clear()
	es.spell_event.emit(&"double_initialized_strike", &"phase", {"phase": "init"})
	var dseal: Node3D = es.fx._one.get("double_initialized_strike")
	var scales := []
	var dshake := []
	for n in range(1, 6):
		es.spell_event.emit(&"double_initialized_strike", &"level", {"level": n})
		dshake.append(float(lofi._shakes[0 if n == 1 else (lofi._shakes.size() - (2 if n == 5 else 1))][0]))
		code._tick_seals()
		scales.append(snappedf(float(dseal.level_scale), 0.01) if dseal != null else -1.0)
	var dpitch: Array = c.sfx.played.filter(func(p): return p.recipe == "click").map(func(p): return float(p.pitch))
	var thuds: Array = c.sfx.played.filter(func(p): return p.recipe == "blast" and float(p.pitch) > 0.45)
	check.call(rising.call(dshake) and float(dshake[0]) > 0.04 and float(lofi._shakes[0][2]) >= 0.18 and thuds.size() == 5, "DOUBLE clicks are heavier: longer, stronger shakes %s and a thud each" % str(dshake))
	check.call(dpitch.size() == 5 and rising.call(dpitch.map(func(v): return -v)) and float(dpitch[0]) < float(int_pitch[0]), "DOUBLE's pitch steps go DEEPER %s (INT's rise)" % str(dpitch))
	check.call(scales == [1.0, 1.09, 1.18, 1.26, 1.35] and int(rfx.counts.get("lock_in", 0)) == 1, "the DOUBLE seal's inner ring grows 1.0 -> 1.35 by level %s; level 5 locks in" % str(scales))
	es.spell_event.emit(&"double_initialized_strike", &"phase", {"phase": ""})
	check.call(code.squeeze == 0.0 and code.click_kind == "", "a DOUBLE that ends unfired lets go of the squeeze")
	es.fx.seal_close("double_initialized_strike")
	rfx.reset()

	# The screen shake: the setting scales it; it moves the render camera only, never the aim.
	var aim0: Vector3 = c.pcombat.aim_dir()
	var cam0: Transform3D = c.player.camera.global_transform
	lofi._shakes.clear()
	lofi.add_shake(0.3, 1.0)
	lofi._shake_t = 0.05
	lofi.shake_scale = 1.0
	lofi.sync()
	var full_ang: float = lofi.camera.global_basis.get_rotation_quaternion().angle_to(c.player.camera.global_basis.get_rotation_quaternion())
	lofi.shake_scale = 0.5
	lofi.sync()
	var half_ang: float = lofi.camera.global_basis.get_rotation_quaternion().angle_to(c.player.camera.global_basis.get_rotation_quaternion())
	lofi.shake_scale = 0.0
	lofi.sync()
	var off_ang: float = lofi.camera.global_basis.get_rotation_quaternion().angle_to(c.player.camera.global_basis.get_rotation_quaternion())
	check.call(full_ang > 0.005 and absf(half_ang - full_ang * 0.5) < full_ang * 0.15 and off_ang < 1e-5, "Screen shake 100%% / 50%% / 0%%: %.4f / %.4f / %.5f rad on the view" % [full_ang, half_ang, off_ang])
	check.call(c.pcombat.aim_dir().is_equal_approx(aim0) and c.player.camera.global_transform.is_equal_approx(cam0), "the shake never moves the aim (the player camera and the aim direction are untouched)")
	lofi._shakes.clear()
	lofi.shake_scale = 1.0
	lofi.sync()
