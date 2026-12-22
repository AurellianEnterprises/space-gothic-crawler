class_name UpgradeDef
extends RefCounted
## One pick in the skill tree. The picks themselves are listed in UpgradeConfig.

enum Effect {
	HALF_HEARTS, MELEE, RANGED, SHOVE_COOLDOWN, DIRECTIONAL_DEFENSE, WIDE_SWEEP, PIERCING_SHOT, DASH, RUN_AND_GUN,
	FREEZE, CHARGED_SHOT, MOBILE_CHARGE, LUNGE
}
enum Branch { BLADE, GUN, SPIRIT }

var id: StringName
var name: String
var branch: Branch
## Column and row in the tree drawing. Row 0 holds the picks without prerequisites.
var tree_position: Vector2i
var effect: Effect
var amount: int
var max_level: int
var base_cost: int
var icon_path: String
## Needs level 1 or more of every pick listed here.
var requires: Array[StringName]
## False hides the pick and stops it being bought.
var implemented: bool


func _init(
	key: StringName,
	title: String,
	family: Branch,
	at: Vector2i,
	kind: Effect,
	value: int,
	cap: int,
	price: int,
	icon := "",
	needs: Array[StringName] = [],
	is_implemented := true
) -> void:
	id = key
	name = title
	branch = family
	tree_position = at
	effect = kind
	amount = value
	max_level = cap
	base_cost = price
	icon_path = icon
	requires = needs
	implemented = is_implemented
