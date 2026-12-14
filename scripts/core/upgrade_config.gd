class_name UpgradeConfig
extends RefCounted

const COST_STEP_PER_PURCHASE := 3

static var definitions: Dictionary[StringName, UpgradeDef] = {
	&"extra_heart": UpgradeDef.new(&"extra_heart", "Extra Heart", UpgradeDef.Effect.HALF_HEARTS, 2, 3, 6),
	&"keen_edge": UpgradeDef.new(&"keen_edge", "Keen Edge", UpgradeDef.Effect.MELEE, 1, 2, 4),
	&"true_aim": UpgradeDef.new(&"true_aim", "True Aim", UpgradeDef.Effect.RANGED, 1, 2, 4),
}
