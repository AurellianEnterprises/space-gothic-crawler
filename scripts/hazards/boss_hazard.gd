class_name BossHazard
extends Hazard
## Short-lived boss-created floor hazard (Final Boss lane strip or Warden vent).
##
## Hurts both the knight and allied enemies, while keeping the boss or Warden that
## created it immune. Allied enemies detour around it when another safe route exists,
## and cross it when it blocks the only route toward the knight.

enum Kind { BOSS_LANE, WARDEN_VENT }

const _KIND_NAMES := {
	Kind.BOSS_LANE: "boss_lane",
	Kind.WARDEN_VENT: "warden_vent",
}

var kind: Kind
var remaining: int
## True only between mid-turn spawn (during enemy turns) and the same turn's turn_ended
## advance, so a freshly spawned hazard skips that end-of-turn pass (both timer decrement
## and damage) and then ticks for its exact remaining floor turns.
var _fresh := false


func _init(
	tiles: Array[Vector2i],
	hazard_kind: Kind,
	turns: int = -1,
	fresh: bool = false
) -> void:
	super(tiles, 0, 0, 1)
	affects_enemies = true
	kind = hazard_kind
	remaining = turns if turns > 0 else default_turns(hazard_kind)
	_fresh = fresh


func consume_fresh() -> bool:
	if not _fresh:
		return false
	_fresh = false
	return true


func advance() -> void:
	remaining -= 1


func is_immune(enemy: DamageableEntity) -> bool:
	if kind == Kind.BOSS_LANE:
		return enemy is FinalBoss
	return enemy is Miniboss and not enemy.guards_currency


static func kind_name(hazard_kind: Kind) -> String:
	return _KIND_NAMES.get(hazard_kind, "boss_lane")


static func kind_from_name(raw: String) -> int:
	for key: Kind in _KIND_NAMES:
		if _KIND_NAMES[key] == raw:
			return key
	return -1


static func default_turns(hazard_kind: Kind) -> int:
	if hazard_kind == Kind.BOSS_LANE:
		return CombatConfig.BOSS_LANE_HAZARD_TURNS
	return CombatConfig.WARDEN_VENT_HAZARD_TURNS
