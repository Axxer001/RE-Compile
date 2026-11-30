extends RefCounted
## Mortis's orbs [Sir, 2026-11-30; docs/plan-mortis-boss.md]: Soul Snatch's homing orb and Soul Steal's
## straight orbs. World-owned like the Ghouls' arrows (an orb outlives its cast); the same rules: the
## player's capsule first (the Barrier's surface while it is up), then trees, rocks and the ground stop
## it. One damage id per orb; it ends after its life (s) or range (m). Timing runs on the sim clock.

const DamagePacket = preload("res://scripts/combat/damage_packet.gd")

const HIT_R := 0.3               # orb radius against the player's capsule
const COLOR := Color(0.42, 1.0, 0.78) # viridian soulglass (his staff's)

var root: Node3D                 # visuals parent (null = headless)
var orbs: Array = []             # {id, serial, pos, dir, speed, homing, turn, life, range, damage, shooter, travelled, born, big, target, node}
var log: Array = []              # {id, homing, result, time} (tests)
var _next := 0
static var _serial := 970000

func reset() -> void:
	for o in orbs: _free(o)
	orbs.clear()
	log.clear()

## One orb from `from`. `aim` is a point (straight) or the player's body (homing on it).
func fire(from: Vector3, aim: Variant, damage: float, speed: float, homing: bool, turn: float, life: float, max_range: float, shooter: String, now: float, big: bool) -> Dictionary:
	_next += 1
	_serial += 1
	var at: Vector3 = (aim as Node3D).global_position + Vector3(0, 1.1, 0) if aim is Node3D else aim
	var dir := (at - from).normalized() if from.distance_to(at) > 0.01 else Vector3.FORWARD
	var o := {"id": _next, "serial": _serial, "pos": from, "dir": dir, "speed": speed, "homing": homing, "turn": turn, "life": life,
		"range": max_range, "damage": damage, "shooter": shooter, "travelled": 0.0, "born": now, "big": big, "node": null}
	if root != null: o.node = _visual(big, from)
	orbs.append(o)
	return o

## ctx: {player, player_health, ray: Callable(from, to) -> Dictionary, shield_r}
func tick(delta: float, now: float, ctx: Dictionary) -> void:
	if orbs.is_empty(): return
	var p: CharacterBody3D = ctx.player
	var ax: Array = _capsule(p)
	var chest: Vector3 = (ax[0] + ax[1]) * 0.5
	for o in orbs.duplicate():
		if now - float(o.born) > float(o.life) or float(o.travelled) > float(o.range):
			log.append({"id": o.id, "homing": o.homing, "result": "expired", "time": now})
			_remove(o)
			continue
		if o.homing:
			var want: Vector3 = (chest - o.pos).normalized()
			var ang: float = (o.dir as Vector3).angle_to(want)
			if ang > 1e-4:
				var axis: Vector3 = (o.dir as Vector3).cross(want)
				if axis.length() > 1e-6: o.dir = (o.dir as Vector3).rotated(axis.normalized(), minf(ang, float(o.turn) * delta)).normalized()
		var step: float = float(o.speed) * delta
		var from: Vector3 = o.pos
		var to: Vector3 = from + (o.dir as Vector3) * step
		if not ctx.player_health.dead and _seg_axis(from, to, ax[0], ax[1]) <= HIT_R + float(p.RADIUS if "RADIUS" in p else 0.3) + float(ctx.get("shield_r", 0.0)):
			var r: String = ctx.player_health.apply(DamagePacket.new(int(o.serial), String(o.shooter), "infected", float(o.damage), "spell"), now)
			log.append({"id": o.id, "homing": o.homing, "result": r, "time": now})
			_remove(o)
			continue
		var w: Dictionary = ctx.ray.call(from, to) if ctx.has("ray") else {}
		if not w.is_empty():
			log.append({"id": o.id, "homing": o.homing, "result": "blocked", "time": now})
			_remove(o)
			continue
		o.pos = to
		o.travelled = float(o.travelled) + step
		if o.node != null and is_instance_valid(o.node): o.node.global_position = to

## The looping arena's wrap: each orb moves with the field round `p` (a whole field, never in view).
func recentre(p: Vector3, period: float, half: float) -> void:
	for o in orbs:
		var d: Vector3 = o.pos - p
		var sh := Vector3(-period * signf(d.x) if absf(d.x) > half else 0.0, 0, -period * signf(d.z) if absf(d.z) > half else 0.0)
		if sh == Vector3.ZERO: continue
		o.pos = (o.pos as Vector3) + sh
		if o.node != null and is_instance_valid(o.node): o.node.global_position = o.pos

func _visual(big: bool, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = "SoulOrb"
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.32 if big else 0.2
	sm.height = sm.radius * 2.0
	sm.radial_segments = 10
	sm.rings = 5
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = COLOR
	m.emission_enabled = true
	m.emission = COLOR
	m.emission_energy_multiplier = 3.0
	sm.material = m
	mi.mesh = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	if big: # Soul Snatch's orb lights the ground under it
		var l := OmniLight3D.new()
		l.light_color = COLOR
		l.light_energy = 1.6
		l.omni_range = 4.0
		l.shadow_enabled = false
		n.add_child(l)
	root.add_child(n)
	n.global_position = at
	return n

func _remove(o: Dictionary) -> void:
	_free(o)
	orbs.erase(o)

func _free(o: Dictionary) -> void:
	if o.get("node") != null and is_instance_valid(o.node): o.node.queue_free()
	o.node = null

static func _capsule(p: Node3D) -> Array:
	var h: float = p.height() if p.has_method("height") else 1.8
	var r: float = p.RADIUS if "RADIUS" in p else 0.3
	return [p.global_position + Vector3(0, r, 0), p.global_position + Vector3(0, maxf(r, h - r), 0)]

static func _seg_axis(from: Vector3, to: Vector3, a: Vector3, b: Vector3) -> float:
	var best := INF
	var n := maxi(1, ceili(from.distance_to(to) / 0.1))
	for i in range(n + 1):
		var pt := from.lerp(to, float(i) / float(n))
		var ab := b - a
		var u := clampf((pt - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
		best = minf(best, pt.distance_to(a + ab * u))
	return best
