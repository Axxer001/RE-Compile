extends RefCounted
# Timed status effects (GDD §3.3). Rules: different effects coexist; re-applying
# the same effect to the same target refreshes its duration, the stronger potency kept;
# every effect keeps its own timer. Damage-over-time ticks are returned as
# events for the world to turn into DamagePackets (so health dedup still works).

const DEFS := {
	# id: {name, kind (buff/debuff), text (describe() fills {placeholders}),
	#      dps_pct (of the pow given at apply time), tick_s}
	# The E-rank spells' effects [S-05, production/skills/e_rank_spells.md]. A Burn's
	# strength is the pow it was applied with (CIN passes the pow that makes its rate).
	"Burn": {"name": "Burn", "kind": "debuff", "dps_pct": 0.02, "tick_s": 1.0,
		"text": "Takes {dps} fire damage every second. A stronger Burn replaces a weaker one."},
	"Concuss": {"name": "Concussed", "kind": "debuff",
		"text": "Mov Spd -{pct}% (a Blighted Sprite's pounce)."},
	"Reveal": {"name": "Revealed", "kind": "debuff",
		"text": "Deals 30% less damage, moves 30% slower and takes 30% more damage."},
	"Curse of Ra": {"name": "Curse of Ra", "kind": "debuff",
		"text": "Deals less damage, moves slower and waits longer for its skills: 2% per letter of its name, up to 40%."},
	"Entry Point": {"name": "Entry Point", "kind": "buff",
		"text": "In combat: +{pow}% Magic Pow, {hp} extra HP and {mp} extra MP, used first."},
	"Amplify": {"name": "Amplify", "kind": "buff",
		"text": "Rune '{letter}': +{pow}% Magic Pow, +{mp}% Max MP, +{mov}% Mov Spd, +{mastery}% Spell Mastery."},
	"Medical Reserve": {"name": "Medical Reserve", "kind": "buff",
		"text": "{pct}% of your max HP and MP stored; it fills in 5 s after your last kill."},
	# Mortis the Necromancer [2026-11-30; docs/plan-mortis-boss.md]: his staff drains (pow = the player's max HP).
	"Siphon": {"name": "Siphon", "kind": "debuff", "dps_pct": 0.02, "tick_s": 0.5,
		"text": "Loses 2% of max HP every second; Mortis heals as much."},
	"Soul Field": {"name": "Soul Field", "kind": "debuff",
		"text": "Inside Mortis's Soul Field: Mov Spd -30%."},
	"Barrier": {"name": "Barrier", "kind": "buff",
		"text": "Blocks enemy bodies and projectiles: {hp} / {max} HP. 5 MP per second."},
}

# Plain-words description with live numbers [R14]: `vals` fills the
# {placeholders} (e.g. {"dps": 2.0}); unknown effects describe themselves by name.
static func describe(effect_id: String, vals := {}) -> String:
	var d: Dictionary = DEFS.get(effect_id, {})
	var t: String = d.get("text", effect_id)
	for k in vals: t = t.replace("{%s}" % k, str(vals[k]))
	return t

static func display_name(effect_id: String) -> String:
	return String(DEFS.get(effect_id, {}).get("name", effect_id))

static func kind_of(effect_id: String) -> String:
	return String(DEFS.get(effect_id, {}).get("kind", "debuff"))

var active := {}   # target_id -> {effect_id -> {until, next_tick, source, pow, serial}}
var buff_blocked := {} # target_id -> true: buffs are refused (Gambling Addiction on "player")
# (target_id) -> float: how much of an effect a target takes [2026-11-15]. Kostas
# Mortus: 0.5, every effect's duration and damage halved. Unset: x1.
var resist_fn: Callable
var _serial := 0

# Returns "applied" (new), "refreshed" or "blocked" (a buff on a target that refuses buffs).
func apply(target_id: String, effect_id: String, duration_s: float, now: float, source := "", magic_pow := 100.0) -> String:
	if buff_blocked.has(target_id) and kind_of(effect_id) == "buff": return "blocked"
	var f: float = float(resist_fn.call(target_id)) if resist_fn.is_valid() else 1.0
	duration_s *= f
	magic_pow *= f
	var per: Dictionary = active.get(target_id, {})
	active[target_id] = per
	if per.has(effect_id):
		var e: Dictionary = per[effect_id]
		# Refresh: never shorten; the stronger one wins (CIN's Burns) and the tick phase is kept [S-05].
		e.until = maxf(e.until, now + duration_s)
		e.pow = maxf(float(e.pow), magic_pow)
		return "refreshed"
	_serial += 1
	var tick: float = DEFS.get(effect_id, {}).get("tick_s", 1.0)
	per[effect_id] = {"until": now + duration_s, "next_tick": now + tick, "source": source, "pow": magic_pow, "serial": _serial}
	return "applied"

func has(target_id: String, effect_id: String, now: float) -> bool:
	var per: Dictionary = active.get(target_id, {})
	return per.has(effect_id) and now < per[effect_id].until

func remaining(target_id: String, effect_id: String, now: float) -> float:
	return maxf(0.0, active.get(target_id, {}).get(effect_id, {}).get("until", 0.0) - now) if has(target_id, effect_id, now) else 0.0

func clear_target(target_id: String) -> void:
	active.erase(target_id)

# Advances to `now`; returns damage events
#   {target, effect, amount, source, action_id}
# action_id is unique per tick, so HealthComponent applies each tick once.
func tick(now: float) -> Array:
	var out := []
	for target in active.keys():
		var per: Dictionary = active[target]
		for eid in per.keys():
			var e: Dictionary = per[eid]
			var d: Dictionary = DEFS.get(eid, {})
			if d.has("dps_pct"):
				while e.next_tick <= now and e.next_tick <= e.until + 0.0001:
					var amount: float = e.pow * d.dps_pct * d.tick_s
					out.append({"target": target, "effect": eid, "amount": amount, "source": e.source,
						"action_id": "%s#%d@%.3f" % [eid, e.serial, e.next_tick]})
					e.next_tick += d.tick_s
			if now >= e.until: per.erase(eid)
		if per.is_empty(): active.erase(target)
	return out
