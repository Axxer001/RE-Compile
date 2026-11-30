extends "res://scripts/actors/blighted_sprite.gd"
## Mortis the Necromancer [Boss] [Sir, 2026-11-30; docs/plan-mortis-boss.md]: the Boss node's boss.
##   Soul Staff (melee): a 1.5 s cycle, 3 m reach, the hit at 0.45 s, 1.5 x a Kostas Mortus hit; a hit
##     Siphons (the player loses 2% max HP a second for 4 s, Mortis heals as much).
##   Soul Snatch: at 10 m or more, every 4 s, a homing orb (5 s).
##   Call of the Undead: a 2 s charge (released at 1.85 s, CC-immune), raises 3 (60/30/10 Sprite/Ghoul/
##     Mortus) outside the spawn budget, 6 raised alive at most; 20 s cooldown.
##   Soul Steal: a 3 s charge, then 5 orbs a second apart, each at where the player is as it fires.
##   Soul Shackle: once, at 50% HP: a 1.5 s cast, the burst at 1.1 s lays a 15 m Soul Field for 15 s.
##   Hit_React: a flinch over idle and walking; never interrupts an action.
## Every number is data: data/bosses/boss_mortis.json (HP and damage as multiples of Kostas Mortus).
## Actions run on the session clock (an `act` with its own timer) while the base state stays CHASE, so
## aggro, calm(), the soul flame and the pooled-enemy plumbing are the Sprite's. The world wires the
## hooks (orbs, raise_fn, raised_alive_fn, siphon_fn, field_fn).

const KostasMortusR = preload("res://scripts/actors/kostas_mortus.gd")
const DATA_PATH := "res://data/bosses/boss_mortis.json"
const MODEL_PATH := "res://assets/hostiles/mortis_the_necromancer.glb"
const NAME := "MORTIS THE NECROMANCER"
const ROLES := ["idle", "walk", "snatch", "death", "swing", "summon", "steal_charge", "steal_release", "hit", "shackle"]
const WALK_CLIP_SPEED := 1.4    # [design] the walk clip's ground speed at 1x

static var _cfg := {}

## The boss's data, read once.
static func cfg() -> Dictionary:
	if _cfg.is_empty():
		var txt := FileAccess.get_file_as_string(DATA_PATH)
		var parsed: Variant = JSON.parse_string(txt)
		if parsed is Dictionary: _cfg = parsed
		else: push_error("%s: not valid JSON" % DATA_PATH)
	return _cfg

static func c(section: String, key: String) -> float:
	return float((cfg().get(section, {}) as Dictionary).get(key, 0.0))

var act := ""                   # the running action: "", swing, snatch, summon, steal_charge, steal_release, shackle
var act_t := 0.0
var act_done := false           # its hit / release / burst has happened
var steal_fired := 0
var fight_t0 := -1.0            # sim time the fight began (first casts count from it)
var swing_ready := 0.0
var snatch_ready := 0.0
var summon_ready := 0.0
var steal_ready := 0.0
var shackled := false
var _now := 0.0
var _hit_until := -INF
var _hit_at := -INF
var clip_of := {}               # role -> the clip played (data, with stand-ins)
# The world's hooks.
var orbs: RefCounted            # SoulOrbs
var raise_fn: Callable          # (kind, at) -> the raised hostile
var raised_alive_fn: Callable   # () -> raised hostiles alive
var siphon_fn: Callable         # (now) the Siphon on the player
var field_fn: Callable          # (centre, now) the Soul Field
# Tests.
var swings := 0
var swing_hits := 0
var snatches := 0
var summons := 0
var raised := 0
var steals := 0
var steal_orbs := 0
var shackles := 0
var events: Array = []          # [time, what]
var last_orb := {}              # the last orb he loosed (tests)

func _init() -> void:
	kind = "mortis"
	hp_max = float(KostasMortusR.MORTUS.hp) * float(cfg().get("hp_x_mortus", 10.0))
	damage = float(KostasMortusR.MORTUS.damage) * c("staff", "damage_x_mortus")
	move_speed = float(cfg().get("move_speed", 2.6))
	windup_r = c("staff", "reach")
	strike_reach = c("staff", "reach")
	can_climb = false
	kill_exp = 0 # the world gives what the player's level still needs

func setup(id: String, at: Vector3, yaw_deg: float) -> void:
	super.setup(id, at, yaw_deg)
	var col: CollisionShape3D = $Shape
	var cap := CapsuleShape3D.new()
	cap.radius = float(cfg().get("radius", 0.5))
	cap.height = float(cfg().get("height", 2.6))
	col.shape = cap
	col.position.y = cap.height * 0.5
	health.damaged.connect(func(_p, applied: float) -> void: _flinch(applied))

func _build_model() -> void:
	var built: Dictionary = HostileModels.build(MODEL_PATH, [], self)
	model = built.model
	anim = built.anim
	_trim_parts()
	_use_skins(built.skins)
	_alias_clips()

## [perf, 2026-11-30] The GLB carries 50 shatter fragments for its own Death clip and 25 spirit embers: 77 mesh
## nodes, 162 surfaces, each drawn and shadowed every frame (Mortis alone cost ~4 ms). His death is the soul
## flame [spec], so the fragments are hidden; the embers and the orb keep their look but cast no shadow.
func _trim_parts() -> void:
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var nm := String(mi.name)
		if nm.begins_with("Fragment"): mi.visible = false
		elif nm.begins_with("SpiritEmber") or nm.begins_with("PlasmaOrb"): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## The roles' clips under their role names (the first of each list the file has): the base class asks
## for "idle" and "death"; a later GLB with the missing clips drops in without code changes.
func _alias_clips() -> void:
	if anim == null: return
	var lib: AnimationLibrary = anim.get_animation_library(&"")
	var clips: Dictionary = cfg().get("clips", {})
	for role in ROLES:
		for nm in clips.get(role, []):
			if anim.has_animation(String(nm)):
				clip_of[role] = String(nm)
				if not anim.has_animation(role) and lib: lib.add_animation(role, anim.get_animation(String(nm)))
				break
		if not clip_of.has(role): push_error("%s: no clip for %s" % [MODEL_PATH, role])

## The billboard bar never shows: the HUD's boss bar carries his HP.
func _sync_bar() -> void:
	super._sync_bar()
	if hp_bar: hp_bar.visible = false

func reset_to(at: Vector3, yaw_deg: float, heard := -1) -> void:
	act = ""
	act_t = 0.0
	act_done = false
	steal_fired = 0
	fight_t0 = -1.0
	shackled = false
	displace_immune = false
	_hit_until = -INF
	_hit_at = -INF
	swings = 0; swing_hits = 0; snatches = 0; summons = 0; raised = 0; steals = 0; steal_orbs = 0; shackles = 0
	events.clear()
	super.reset_to(at, yaw_deg, heard)

func can_pounce(_d: float, _now: float) -> bool:
	return false

## The compass's amber: the swing's wind-up and every cast's charge (to its release).
func winding_up() -> bool:
	match act:
		"swing": return act_t < c("staff", "hit_at")
		"snatch": return act_t < c("snatch", "release_at")
		"summon": return act_t < c("summon", "release_at")
		"steal_charge": return true
		"shackle": return act_t < c("shackle", "burst_at")
	return false

func calm() -> void:
	act = ""
	displace_immune = false
	super.calm()

func _die() -> void:
	act = ""
	displace_immune = false
	super._die()

func tick(delta: float, now: float, ctx: Dictionary) -> void:
	_now = now
	super.tick(delta, now, ctx)

func think(delta: float, now: float, ctx: Dictionary) -> void:
	var p: CharacterBody3D = ctx.player
	var alive: bool = not ctx.player_health.dead
	var d := distance_to_player(p)
	if act != "":
		_act_step(p, alive, delta, now, ctx)
		return
	match state:
		State.IDLE_ROAM:
			velocity.x = 0; velocity.z = 0
			if alive and d <= aggro_r: _go(State.CHASE)
		State.CHASE:
			if not alive:
				calm()
				return
			if fight_t0 < 0.0: _begin_fight(now)
			if not shackled and health.hp <= health.max_hp * c("shackle", "at_hp"): _start("shackle", now)
			elif now + 1e-6 >= summon_ready and _raised_alive() < int(c("summon", "max_alive")): _start("summon", now)
			elif now + 1e-6 >= steal_ready: _start("steal_charge", now)
			elif in_reach(p, c("staff", "reach")):
				velocity.x = 0; velocity.z = 0
				_turn_toward(p.global_position, delta)
				if now + 1e-6 >= swing_ready: _start("swing", now)
			elif d >= c("snatch", "min_range") and now + 1e-6 >= snatch_ready and ctx.los.call(eye(), p.eye_position()): _start("snatch", now)
			else: _walk_to(p.global_position, move_speed, delta, ctx.nav)
		_:
			velocity.x = 0; velocity.z = 0
			_go(State.CHASE)

func _begin_fight(now: float) -> void:
	fight_t0 = now
	swing_ready = now
	snatch_ready = now
	summon_ready = now + c("summon", "first_at")
	steal_ready = now + c("steal", "first_at")

func _raised_alive() -> int:
	return int(raised_alive_fn.call()) if raised_alive_fn.is_valid() else 0

func _start(a: String, now: float) -> void:
	act = a
	act_t = 0.0
	act_done = false
	velocity.x = 0; velocity.z = 0
	events.append([now, a])
	match a:
		"swing":
			swings += 1
			swing_ready = now + c("staff", "every")
		"snatch":
			snatches += 1
			snatch_ready = now + c("snatch", "every")
		"summon":
			summons += 1
			summon_ready = now + c("summon", "cooldown")
			displace_immune = true # Call of the Undead's charge: no pulls, knockback or launches
		"steal_charge":
			steals += 1
			steal_ready = now + c("steal", "cooldown")
		"shackle":
			shackles += 1
			shackled = true # once

func _end_act() -> void:
	act = ""
	act_t = 0.0
	displace_immune = false

func _act_step(p: CharacterBody3D, alive: bool, delta: float, now: float, ctx: Dictionary) -> void:
	act_t += delta
	velocity.x = 0; velocity.z = 0
	if act != "summon" and act != "shackle": _turn_toward(p.global_position, delta)
	match act:
		"swing":
			if not act_done and act_t + 1e-6 >= c("staff", "hit_at"):
				act_done = true
				_staff_hit(p, ctx, now)
			if act_t + 1e-6 >= c("staff", "every"): _end_act()
		"snatch":
			if not act_done and act_t + 1e-6 >= c("snatch", "release_at"):
				act_done = true
				if alive and orbs: orbs.fire(_hand(), p, c("snatch", "damage"), c("snatch", "speed"), true, c("snatch", "turn"), c("snatch", "life"), 1000.0, enemy_id, now, true)
				events.append([now, "snatch_orb"])
			if act_t + 1e-6 >= c("snatch", "cast_s"): _end_act()
		"summon":
			if not act_done and act_t + 1e-6 >= c("summon", "release_at"):
				act_done = true
				_raise(now)
			if act_t + 1e-6 >= c("summon", "charge"): _end_act()
		"steal_charge":
			if act_t + 1e-6 >= c("steal", "charge"):
				act = "steal_release"
				act_t = 0.0
				steal_fired = 0
				events.append([now, "steal_release"])
		"steal_release":
			var n := int(c("steal", "orbs"))
			var every := c("steal", "every")
			if steal_fired < n and act_t + 1e-6 >= c("steal", "release_at") + steal_fired * every: # each loop's thrust (0.3 s in), one a second
				steal_fired += 1
				steal_orbs += 1
				if alive and orbs: last_orb = orbs.fire(_hand(), p.global_position + Vector3(0, 1.1, 0), c("steal", "damage"), c("steal", "speed"), false, 0.0, c("steal", "life"), c("steal", "range"), enemy_id, now, false)
				events.append([now, "steal_orb"])
			if steal_fired >= n and act_t + 1e-6 >= n * every: _end_act()
		"shackle":
			if not act_done and act_t + 1e-6 >= c("shackle", "burst_at"):
				act_done = true
				if field_fn.is_valid(): field_fn.call(global_position, now)
				events.append([now, "soul_field"])
			if act_t + 1e-6 >= c("shackle", "cast"): _end_act()
		_:
			_end_act()

## The orb's start: his staff hand, in front of him.
func _hand() -> Vector3:
	return global_position + Vector3(0, 2.0, 0) + facing * 0.8

## The Soul Staff's hit: the player in reach (3D), in front and in sight; Siphon on a landed hit.
func _staff_hit(p: CharacterBody3D, ctx: Dictionary, now: float) -> void:
	var to := p.global_position - global_position
	to.y = 0.0
	if not in_reach(p, c("staff", "reach")): return
	if to.length() > 0.05 and rad_to_deg(facing.angle_to(to.normalized())) > c("staff", "arc_deg"): return
	if not ctx.los.call(eye(), p.eye_position()): return
	_strike_serial += 1
	var r: String = ctx.player_health.apply(DamagePacket.new(_strike_serial, enemy_id, "infected", damage, "melee"), now)
	if r == "applied" or r == "lethal":
		swing_hits += 1
		hits += 1
		if siphon_fn.is_valid(): siphon_fn.call(now)
		if hit_fx.is_valid(): hit_fx.call(p.global_position + Vector3(0, 1.0, 0))
	events.append([now, "staff_hit" if r == "applied" or r == "lethal" else "staff_miss"])

## Call of the Undead: up to `count` raised round him, never more than `max_alive` alive.
func _raise(now: float) -> void:
	if not raise_fn.is_valid(): return
	var room := int(c("summon", "max_alive")) - _raised_alive()
	var ring: Array = cfg().get("summon", {}).get("ring", [4.0, 6.0])
	for i in mini(int(c("summon", "count")), room):
		var pick := roll_kind()
		var a := TAU * i / maxf(c("summon", "count"), 1.0) + rng.randf_range(-0.4, 0.4)
		var r := rng.randf_range(float(ring[0]), float(ring[1]))
		var e: Node = raise_fn.call(pick, global_position + Vector3(cos(a) * r, 0, sin(a) * r))
		if e != null: raised += 1
	events.append([now, "raised"])

## One raised hostile's kind at the data's odds (60/30/10 Sprite/Ghoul/Mortus).
func roll_kind() -> String:
	var odds: Dictionary = cfg().get("summon", {}).get("odds", {"sprite": 60, "ghoul": 30, "mortus": 10})
	var total := 0
	for k in odds: total += int(odds[k])
	var roll := rng.randi_range(1, maxi(total, 1))
	for k in odds:
		roll -= int(odds[k])
		if roll <= 0: return String(k)
	return "sprite"

## Hit_React: over idle and walking only, never more often than its gap; actions never break.
func _flinch(applied: float) -> void:
	if applied <= 0.0 or health.dead or act != "": return
	if _now - _hit_at < c("hit_react", "min_gap"): return
	_hit_at = _now
	_hit_until = _now + c("hit_react", "length")

func flinching() -> bool:
	return _now < _hit_until and act == ""

## Each role's clip runs at the length its action takes (a stand-in is stretched to fit).
func _role_len(role: String) -> float:
	match role:
		"swing": return 0.9
		"snatch": return c("snatch", "cast_s")
		"summon": return c("summon", "charge")
		"steal_charge": return c("steal", "charge")
		"steal_release": return c("steal", "every")
		"shackle": return c("shackle", "cast")
		"hit": return c("hit_react", "length")
	return 0.0

func _animate() -> void:
	if anim == null: return
	var want := "idle"
	var sc := 1.0
	var speed := Vector2(velocity.x, velocity.z).length()
	if state == State.DEAD: want = "death"
	elif act != "": want = act
	elif flinching(): want = "hit"
	elif speed > 0.1:
		want = "walk"
		sc = speed / WALK_CLIP_SPEED
	if not anim.has_animation(want): want = "idle"
	if anim.current_animation != want:
		anim.play(want, 0.15)
	var want_len := _role_len(want)
	if want_len > 0.0 and anim.current_animation_length > 0.0: sc = anim.current_animation_length / want_len
	anim.speed_scale = clampf(sc, 0.2, 4.0)
