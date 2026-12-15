class_name EndingRules
extends RefCounted

enum Kind { CALL_OF_AID, SHEPHERD, ANTICHRIST }


static func kind_for(sanctified_count: int) -> Kind:
	return Kind.SHEPHERD if sanctified_count == CombatConfig.BOSS_FLOOR else Kind.CALL_OF_AID
