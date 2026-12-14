class_name UpgradeConfig
extends RefCounted

const COST_STEP_PER_PURCHASE := 3

const EXTRA_HEART_ICON := "res://assets/placeholder/heart_full_placeholder.svg"
const KEEN_EDGE_ICON := "res://assets/placeholder/upgrade_keen_edge_placeholder.svg"
const TRUE_AIM_ICON := "res://assets/placeholder/upgrade_true_aim_placeholder.svg"

static var definitions: Dictionary[StringName, UpgradeDef] = {
	&"extra_heart": UpgradeDef.new(
		&"extra_heart", "Extra Heart", UpgradeDef.Effect.HALF_HEARTS, 2, 3, 6, EXTRA_HEART_ICON
	),
	&"keen_edge": UpgradeDef.new(
		&"keen_edge", "Keen Edge", UpgradeDef.Effect.MELEE, 1, 2, 4, KEEN_EDGE_ICON
	),
	&"true_aim": UpgradeDef.new(
		&"true_aim", "True Aim", UpgradeDef.Effect.RANGED, 1, 2, 4, TRUE_AIM_ICON
	),
}
