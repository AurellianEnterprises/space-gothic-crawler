extends GutTest

var health: PlayerHealth
var upgrades: RunUpgrades
var table: UpgradeTable
var currency: RunCurrency


func before_each() -> void:
	SkillLayout.reset()
	health = PlayerHealth.new()
	upgrades = RunUpgrades.new(health)
	table = UpgradeTable.new(upgrades)
	currency = RunCurrency.new()
	currency.total = 100


func test_prices_across_visits_and_caps() -> void:
	var costs := {&"extra_heart": [6, 9, 12], &"keen_edge": [4, 7], &"true_aim": [4, 7]}
	for id: StringName in costs:
		for price: int in costs[id]:
			table = UpgradeTable.new(upgrades)
			assert_true(table.unlock())
			assert_eq(upgrades.cost_of_next(id), price)
			assert_true(table.add(id))
			assert_eq(table.total_cost(), price)
			assert_true(table.confirm(currency))
		assert_true(upgrades.is_maxed(id))
		table = UpgradeTable.new(upgrades)
		table.unlock()
		assert_false(table.add(id))
	assert_eq(currency.total, 51)
	assert_eq(upgrades.bonus_half_hearts(), 6)
	assert_eq(upgrades.ranged_damage(), 3)
	assert_eq(upgrades.melee_damage(), 6)


func test_locked_empty_cancel_and_used() -> void:
	assert_false(table.add(&"extra_heart"))
	assert_false(table.remove(&"extra_heart"))
	assert_false(table.confirm(currency))
	assert_true(table.unlock())
	assert_false(table.add(&"unknown"))
	assert_true(table.add(&"extra_heart"))
	table.cancel()
	assert_eq(table.total_cost(), 0)
	assert_false(table.confirm(currency))
	assert_eq(table.state, UpgradeTable.State.OPEN)
	assert_eq(currency.total, 100)
	assert_eq(health.max_half_hearts, 6)
	assert_true(table.add(&"keen_edge"))
	assert_true(table.confirm(currency))
	assert_eq(table.state, UpgradeTable.State.USED)
	assert_false(table.unlock())
	assert_false(table.add(&"keen_edge"))
	assert_false(table.remove(&"keen_edge"))
	assert_false(table.confirm(currency))
	assert_eq(currency.total, 96)
	assert_eq(upgrades.level(&"keen_edge"), 1)


func test_mixed_basket_charges_once_and_preserves_missing_health() -> void:
	health.half_hearts = 3
	currency.total = 29
	watch_signals(currency)
	watch_signals(health)
	assert_false(currency.spend(-1))
	table.unlock()
	for id: StringName in [&"extra_heart", &"keen_edge", &"extra_heart", &"true_aim", &"keen_edge"]:
		assert_true(table.add(id))
	assert_false(table.add(&"keen_edge"))
	assert_eq(table.total_cost(), 30)
	assert_false(table.can_confirm(29))
	assert_false(table.confirm(currency))
	assert_eq(currency.total, 29)
	assert_eq(health.half_hearts, 3)
	assert_eq(upgrades.melee_damage(), 4)
	assert_signal_not_emitted(currency, "total_changed")
	assert_signal_not_emitted(health, "health_changed")
	assert_true(table.remove(&"keen_edge"))
	assert_eq(table.total_cost(), 23)
	assert_true(table.can_confirm(23))
	assert_true(table.confirm(currency))
	assert_eq(currency.total, 6)
	assert_signal_emit_count(currency, "total_changed", 1)
	assert_signal_emitted_with_parameters(currency, "total_changed", [6])
	assert_signal_emitted_with_parameters(health, "health_changed", [7, 10])
	assert_eq(health.max_half_hearts, 10)
	assert_eq(health.half_hearts, 7)
	assert_eq(upgrades.melee_damage(), 5)
	assert_eq(upgrades.ranged_damage(), 2)


func test_same_purchases_and_attacks_repeat() -> void:
	assert_eq(_fight(), _fight())


func _fight() -> Array:
	var run := RunUpgrades.new(PlayerHealth.new())
	var visit := UpgradeTable.new(run)
	var money := RunCurrency.new()
	money.total = 15
	visit.unlock()
	visit.add(&"keen_edge")
	visit.add(&"keen_edge")
	visit.add(&"true_aim")
	assert_true(visit.confirm(money))
	assert_eq(money.total, 0)
	var grid := GridMapData.new(Vector2i(5, 5), GridMapData.Cell.FLOOR)
	var player := PlayerState.new(Vector2i(2, 2))
	player.facing = Facing.Dir.NORTH
	var warden := Miniboss.new(Vector2i(2, 1), grid, player, TelegraphBoard.new(), Rect2i(0, 0, 5, 5))
	var demon := BasicDemon.new(Vector2i(1, 1), grid, player)
	var attacks := PlayerAttacks.new(grid, player, TurnManager.new(), [warden, demon])
	attacks.set_upgrades(run)
	watch_signals(attacks)
	attacks.try_melee()
	assert_false(demon.is_alive())
	assert_eq(warden.hp, 6)
	assert_eq(get_signal_parameters(attacks, "melee_resolved")[2], 6)
	attacks.try_melee()
	assert_false(warden.is_alive())
	var target := DamageableEntity.new(Vector2i(2, 0), 4)
	attacks.add_target(target)
	attacks.try_ranged()
	assert_eq(target.hp, 2)
	assert_eq(get_signal_parameters(attacks, "ranged_resolved")[4], 2)
	return [money.total, demon.hp, warden.hp, target.hp]


func test_main_keeps_upgrades_across_floors_and_resets_on_restart() -> void:
	var main: Node2D = load("res://scenes/main.tscn").instantiate()
	add_child_autofree(main)
	var visit := UpgradeTable.new(main.upgrades)
	main.currency.total = 10
	visit.unlock()
	visit.add(&"extra_heart")
	visit.add(&"keen_edge")
	assert_true(visit.confirm(main.currency))
	main.floor_index = 2
	main._enter_floor()
	assert_eq(main.health.max_half_hearts, 8)
	watch_signals(main.attacks)
	main.attacks.try_melee()
	assert_eq(get_signal_parameters(main.attacks, "melee_resolved")[2], 5)
	main.restart()
	assert_eq(main.health.max_half_hearts, 6)
	assert_eq(main.upgrades.level(&"extra_heart"), 0)
	assert_eq(main.upgrades.melee_damage(), 4)


func test_can_open_rows_and_pending_counts() -> void:
	var cell := Vector2i(4, 4)
	assert_false(table.can_open(cell, Facing.Dir.NORTH, cell), "locked table cannot open")
	assert_true(table.unlock())
	assert_true(table.can_open(cell, Facing.Dir.SOUTH, cell), "standing on open table opens")
	assert_true(table.can_open(cell + Vector2i.DOWN, Facing.Dir.NORTH, cell), "facing open table opens")
	assert_false(table.can_open(cell + Vector2i.DOWN, Facing.Dir.SOUTH, cell), "facing away cannot open")
	assert_false(table.can_open(cell + Vector2i(1, 1), Facing.Dir.NORTH, cell), "diagonal cannot open")

	var before_rows := table.rows()
	assert_eq(before_rows.size(), 5, "the five picks without prerequisites")
	assert_true(table.add(&"extra_heart"))
	assert_eq(table.pending_count(&"extra_heart"), 1)
	var after_rows := table.rows()
	var heart_row: Dictionary = after_rows.filter(
		func(r: Dictionary) -> bool: return r["id"] == &"extra_heart"
	)[0]
	assert_eq(heart_row["owned"], 0)
	assert_eq(heart_row["pending"], 1)
	assert_eq(heart_row["max_level"], 3)
	assert_eq(heart_row["next_cost"], 9)
	assert_true(heart_row["can_add"])
	assert_true(heart_row["can_remove"])

	assert_true(table.confirm(currency))
	assert_true(table.can_open(cell, Facing.Dir.NORTH, cell), "used table offers respec")
	assert_true(table.respec(currency))
	assert_true(table.add(&"extra_heart"))
	assert_true(table.confirm(currency))
	assert_false(table.can_open(cell, Facing.Dir.NORTH, cell), "second purchase closes table")


func test_respec_requires_payment_and_removes_all_bonuses_without_refund() -> void:
	assert_false(table.respec(currency))
	table.unlock()
	assert_false(table.respec(currency))
	for id in [&"extra_heart", &"steadfast", &"quick_shove", &"dash"]:
		assert_true(table.add(id))
	assert_true(table.confirm(currency))
	assert_true(health.directional_defense)
	assert_true(DashAbility.new().ready(upgrades))
	assert_lt(upgrades.shove_cooldown_turns(), CombatConfig.SHOVE_COOLDOWN_TURNS)
	var owned := upgrades.owned_levels()
	currency.set_total(2)
	assert_false(table.respec(currency))
	assert_eq(currency.total, 2)
	assert_eq(upgrades.owned_levels(), owned)
	assert_eq(health.half_hearts, 8)
	assert_true(health.directional_defense)
	assert_true(table.offers_respec())
	currency.set_total(10)
	assert_true(table.respec(currency))
	assert_eq(currency.total, 7)
	assert_eq(table.state, UpgradeTable.State.OPEN)
	assert_true(upgrades.owned_levels().is_empty())
	assert_eq(health.max_half_hearts, 6)
	assert_eq(health.half_hearts, 6)
	assert_false(health.directional_defense)
	assert_false(DashAbility.new().ready(upgrades))
	assert_eq(upgrades.shove_cooldown_turns(), CombatConfig.SHOVE_COOLDOWN_TURNS)
	assert_true(table.add(&"extra_heart"))
	assert_true(table.confirm(currency))
	currency.set_total(10)
	assert_false(table.respec(currency))
	assert_eq(currency.total, 10)
	assert_eq(upgrades.level(&"extra_heart"), 1)


func test_respec_preserves_injuries_and_cannot_interrupt_payment() -> void:
	table.unlock()
	assert_true(table.add(&"extra_heart"))
	currency.total_changed.connect(func(_total: int): assert_false(table.respec(currency)))
	assert_true(table.confirm(currency))
	health.restore(3, 8, false)
	assert_true(table.respec(currency))
	assert_eq(health.half_hearts, 3)
	assert_eq(health.max_half_hearts, 6)
	assert_eq(currency.total, 91)
