class_name UpgradeDef
extends RefCounted

enum Effect { HALF_HEARTS, MELEE, RANGED }

var id: StringName
var name: String
var effect: Effect
var amount: int
var max_level: int
var base_cost: int
var requires: Array[StringName] = []
var implemented := true


func _init(key: StringName, title: String, kind: Effect, value: int, cap: int, price: int) -> void:
	id = key
	name = title
	effect = kind
	amount = value
	max_level = cap
	base_cost = price
