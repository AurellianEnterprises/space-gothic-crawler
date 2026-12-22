class_name UpgradeConfig
extends RefCounted
## The one place for skill tree data: picks, prices, levels and prerequisites (v0, tune later).

static var COST_STEP_PER_PURCHASE: int = 3
static var RESPEC_COST: int = 3

const EXTRA_HEART_ICON := "res://assets/placeholder/heart_full_placeholder.svg"
const KEEN_EDGE_ICON := "res://assets/placeholder/upgrade_keen_edge_placeholder.svg"
const TRUE_AIM_ICON := "res://assets/placeholder/upgrade_true_aim_placeholder.svg"
const STEADFAST_ICON := "res://assets/placeholder/upgrade_steadfast_placeholder.svg"
const QUICK_SHOVE_ICON := "res://assets/placeholder/upgrade_quick_shove_placeholder.svg"

## Listed in the order the upgrade screen shows them, each pick after its prerequisites.
## Arguments: id, name, branch, tree position, effect, amount per level, max level,
## base cost, icon, prerequisites, implemented.
static var definitions: Dictionary[StringName, UpgradeDef] = {
	# Blade
	&"keen_edge": UpgradeDef.new(
		&"keen_edge", "Keen Edge", UpgradeDef.Branch.BLADE, Vector2i(0, 0),
		UpgradeDef.Effect.MELEE, 1, 2, 4, KEEN_EDGE_ICON
	),
	&"wide_sweep": UpgradeDef.new(
		&"wide_sweep", "Wide Sweep", UpgradeDef.Branch.BLADE, Vector2i(0, 1),
		UpgradeDef.Effect.WIDE_SWEEP, 1, 1, 10,
		"res://assets/placeholder/upgrade_wide_sweep_placeholder.svg", [&"keen_edge"]
	),
	&"lunge": UpgradeDef.new(
		&"lunge", "Lunge", UpgradeDef.Branch.BLADE, Vector2i(0, 2),
		UpgradeDef.Effect.LUNGE, 1, 1, 12, LungeAbility.ICON, [&"wide_sweep"]
	),
	# Gun
	&"true_aim": UpgradeDef.new(
		&"true_aim", "True Aim", UpgradeDef.Branch.GUN, Vector2i(1, 0),
		UpgradeDef.Effect.RANGED, 1, 2, 4, TRUE_AIM_ICON
	),
	&"piercing_shot": UpgradeDef.new(
		&"piercing_shot", "Piercing Shot", UpgradeDef.Branch.GUN, Vector2i(1, 1),
		UpgradeDef.Effect.PIERCING_SHOT, 1, 1, 10,
		"res://assets/placeholder/upgrade_piercing_shot_placeholder.svg", [&"true_aim"]
	),
	&"charged_shot": UpgradeDef.new(
		&"charged_shot", "Charged Shot", UpgradeDef.Branch.GUN, Vector2i(1, 2),
		UpgradeDef.Effect.CHARGED_SHOT, 1, 1, 12,
		"res://assets/placeholder/upgrade_charged_shot_placeholder.svg", [&"piercing_shot"]
	),
	&"mobile_charge": UpgradeDef.new(
		&"mobile_charge", "Mobile Charge", UpgradeDef.Branch.GUN, Vector2i(1, 3),
		UpgradeDef.Effect.MOBILE_CHARGE, 1, 1, 14,
		"res://assets/placeholder/upgrade_mobile_charge_placeholder.svg", [&"charged_shot"]
	),
	# Spirit
	&"extra_heart": UpgradeDef.new(
		&"extra_heart", "Extra Heart", UpgradeDef.Branch.SPIRIT, Vector2i(2, 0),
		UpgradeDef.Effect.HALF_HEARTS, 2, 3, 6, EXTRA_HEART_ICON
	),
	&"steadfast": UpgradeDef.new(
		&"steadfast", "Steadfast", UpgradeDef.Branch.SPIRIT, Vector2i(2, 1),
		UpgradeDef.Effect.DIRECTIONAL_DEFENSE, 1, 1, 10, STEADFAST_ICON, [&"extra_heart"]
	),
	&"quick_shove": UpgradeDef.new(
		&"quick_shove", "Quick Shove", UpgradeDef.Branch.SPIRIT, Vector2i(3, 0),
		UpgradeDef.Effect.SHOVE_COOLDOWN, 1, 2, 5, QUICK_SHOVE_ICON
	),
	&"dash": UpgradeDef.new(
		&"dash", "Dash", UpgradeDef.Branch.SPIRIT, Vector2i(3, 1),
		UpgradeDef.Effect.DASH, 1, 1, 10,
		"res://assets/placeholder/upgrade_dash_placeholder.svg", [&"quick_shove"]
	),
	&"run_and_gun": UpgradeDef.new(
		&"run_and_gun", "Run and Gun", UpgradeDef.Branch.SPIRIT, Vector2i(4, 0),
		UpgradeDef.Effect.RUN_AND_GUN, 1, 1, 10,
		"res://assets/placeholder/upgrade_run_and_gun_placeholder.svg"
	),
	&"freeze": UpgradeDef.new(
		&"freeze", "Freeze", UpgradeDef.Branch.SPIRIT, Vector2i(3, 2),
		UpgradeDef.Effect.FREEZE, 1, 1, 12, FreezeAbility.ICON, [&"dash"]
	),
}
