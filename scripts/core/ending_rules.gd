class_name EndingRules
extends RefCounted

enum Kind { CALL_OF_AID, SHEPHERD, ANTICHRIST }


static func kind_for(sanctified_count: int, offer_accepted: bool = false) -> Kind:
	if offer_accepted:
		return Kind.ANTICHRIST
	return Kind.SHEPHERD if sanctified_count == CombatConfig.BOSS_FLOOR else Kind.CALL_OF_AID
