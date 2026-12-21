extends GutTest


class RecordingActor:
	extends RefCounted

	var actor_name: String
	var log: Array[String]
	var turns_taken: Array[int] = []
	var on_turn: Callable

	func _init(p_name: String, p_log: Array[String] = [], p_on_turn: Callable = Callable()) -> void:
		actor_name = p_name
		log = p_log
		on_turn = p_on_turn

	func take_turn(turn: int) -> void:
		turns_taken.append(turn)
		log.append("actor:%s:%d" % [actor_name, turn])
		if on_turn.is_valid():
			on_turn.call(turn)


class NodeActor:
	extends Node

	var turns_taken: Array[int] = []

	func take_turn(turn: int) -> void:
		turns_taken.append(turn)


class InvalidActor:
	extends RefCounted
	pass


func test_initial_state_is_idle_and_has_no_process_hooks() -> void:
	var manager := TurnManager.new()
	var actor := RecordingActor.new("guard")
	assert_true(manager.register_actor(actor))

	assert_eq(manager.get_turn(), 0)
	assert_true(manager.is_waiting_for_player())
	assert_eq(manager.get_actors().size(), 1)
	assert_false(manager.has_method(&"_process"))
	assert_false(manager.has_method(&"_physics_process"))
	assert_eq(actor.turns_taken, [] as Array[int], "no actor should act while waiting for player input")


func test_each_action_type_default_turn_cost() -> void:
	var manager := TurnManager.new()
	var actor := RecordingActor.new("enemy")
	manager.register_actor(actor)
	watch_signals(manager)

	var turn_consuming_actions: Array[TurnAction] = [
		TurnAction.move({"dir": Vector2i.UP}),
		TurnAction.turn({"dir": Vector2i.RIGHT}),
		TurnAction.wait(),
		TurnAction.melee(),
		TurnAction.ranged(),
		TurnAction.utility(),
	]

	var expected_turn := 0
	for action in turn_consuming_actions:
		assert_true(action.consumes_turn)
		assert_true(manager.submit_action(action))
		if action.type != TurnAction.Type.MOVE:
			expected_turn += 1
		assert_eq(manager.action_points, 1 if action.type == TurnAction.Type.MOVE else 2)
		assert_eq(manager.get_turn(), expected_turn)
		assert_eq(actor.turns_taken.size(), expected_turn)

	assert_signal_emit_count(manager, "turn_started", expected_turn)
	assert_signal_emit_count(manager, "player_acted", turn_consuming_actions.size())
	assert_signal_emit_count(manager, "turn_ended", expected_turn)

	# INTERACT (e.g. door open/close) defaults to free: does not consume a turn.
	var interact_action := TurnAction.interact({"target": "door"})
	assert_false(interact_action.consumes_turn)
	assert_true(manager.submit_action(interact_action))
	assert_eq(manager.get_turn(), expected_turn)
	assert_eq(actor.turns_taken.size(), expected_turn)
	assert_signal_emit_count(manager, "turn_started", expected_turn)
	assert_signal_emit_count(manager, "player_acted", turn_consuming_actions.size() + 1)
	assert_signal_emit_count(manager, "turn_ended", expected_turn)


func test_free_actions_and_explicit_turn_cost_overrides() -> void:
	var manager := TurnManager.new()
	var actor := RecordingActor.new("enemy")
	manager.register_actor(actor)
	watch_signals(manager)

	var free_move := TurnAction.free_action(TurnAction.Type.MOVE, {"reason": "free_step"})
	assert_false(free_move.consumes_turn)
	assert_true(manager.submit_action(free_move))
	assert_eq(manager.get_turn(), 0)
	assert_eq(actor.turns_taken, [] as Array[int])
	assert_signal_emit_count(manager, "turn_started", 0)
	assert_signal_emit_count(manager, "player_acted", 1)
	assert_signal_emit_count(manager, "turn_ended", 0)

	var costly_interact := TurnAction.interact({"target": "altar"}, true)
	assert_true(costly_interact.consumes_turn)
	assert_true(manager.submit_action(costly_interact))
	assert_eq(manager.get_turn(), 1)
	assert_eq(actor.turns_taken, [1] as Array[int])
	assert_signal_emit_count(manager, "turn_started", 1)
	assert_signal_emit_count(manager, "player_acted", 2)
	assert_signal_emit_count(manager, "turn_ended", 1)


func test_wait_consumes_turn_and_does_nothing_else() -> void:
	var manager := TurnManager.new()
	var actor := RecordingActor.new("sentinel")
	manager.register_actor(actor)
	var seen_actions: Array[TurnAction] = []
	manager.player_acted.connect(func(action: TurnAction) -> void:
		seen_actions.append(action)
	)

	var wait_action := TurnAction.wait()
	assert_eq(wait_action.type, TurnAction.Type.WAIT)
	assert_true(wait_action.consumes_turn)
	assert_true(wait_action.payload.is_empty())

	assert_true(manager.submit_action(wait_action))
	assert_eq(manager.get_turn(), 1)
	assert_eq(seen_actions, [wait_action] as Array[TurnAction])
	assert_eq(actor.turns_taken, [1] as Array[int])
	assert_true(manager.is_waiting_for_player())


func test_signal_and_actor_execution_order_within_turn() -> void:
	var manager := TurnManager.new()
	var log: Array[String] = []
	var waiting_during_callbacks: Array[bool] = []

	var on_start := func(turn: int) -> void:
		waiting_during_callbacks.append(manager.is_waiting_for_player())
		log.append("turn_started:%d" % turn)
	var on_acted := func(action: TurnAction) -> void:
		waiting_during_callbacks.append(manager.is_waiting_for_player())
		log.append("player_acted:%d" % action.type)
	var on_end := func(turn: int) -> void:
		waiting_during_callbacks.append(manager.is_waiting_for_player())
		log.append("turn_ended:%d" % turn)
	manager.turn_started.connect(on_start)
	manager.player_acted.connect(on_acted)
	manager.turn_ended.connect(on_end)

	manager.register_actor(RecordingActor.new("A", log, func(_t: int) -> void:
		waiting_during_callbacks.append(manager.is_waiting_for_player())
	))
	manager.register_actor(RecordingActor.new("B", log))
	manager.register_actor(RecordingActor.new("C", log))

	assert_true(manager.is_waiting_for_player())
	assert_true(manager.submit_action(TurnAction.move()))
	assert_true(manager.submit_action(TurnAction.move()))
	assert_true(manager.is_waiting_for_player())

	manager.turn_started.disconnect(on_start)
	manager.player_acted.disconnect(on_acted)
	manager.turn_ended.disconnect(on_end)
	manager.reset()

	assert_eq(log, [
		"player_acted:%d" % TurnAction.Type.MOVE,
		"turn_started:1",
		"player_acted:%d" % TurnAction.Type.MOVE,
		"actor:A:1",
		"actor:B:1",
		"actor:C:1",
		"turn_ended:1",
	] as Array[String])
	assert_eq(waiting_during_callbacks, [false, false, false, false, false] as Array[bool])


func test_reentrant_submit_and_null_action_are_rejected() -> void:
	var manager := TurnManager.new()
	assert_false(manager.submit_action(null))
	assert_eq(manager.get_turn(), 0)

	var nested_results: Array[bool] = []
	var on_acted := func(_action: TurnAction) -> void:
		nested_results.append(manager.submit_action(TurnAction.wait()))
	manager.player_acted.connect(on_acted)
	var actor := RecordingActor.new("reentrant", [], func(_turn: int) -> void:
		nested_results.append(manager.submit_action(TurnAction.turn()))
	)
	manager.register_actor(actor)

	assert_true(manager.submit_action(TurnAction.move()))
	assert_true(manager.submit_action(TurnAction.move()))
	assert_eq(nested_results, [false, false, false] as Array[bool])
	assert_eq(manager.get_turn(), 1)
	assert_eq(actor.turns_taken, [1] as Array[int])
	assert_true(manager.is_waiting_for_player())

	manager.player_acted.disconnect(on_acted)
	manager.reset()


func test_actor_registration_validation_and_unregistration() -> void:
	var manager := TurnManager.new()
	assert_false(manager.register_actor(null))
	assert_false(manager.register_actor(InvalidActor.new()))

	var log: Array[String] = []
	var a := RecordingActor.new("A", log)
	var b := RecordingActor.new("B", log)
	var c := RecordingActor.new("C", log)

	assert_true(manager.register_actor(a))
	assert_false(manager.register_actor(a), "duplicate registration must be rejected")
	assert_true(manager.register_actor(b))
	assert_true(manager.register_actor(c))

	# Mutating the array returned by get_actors() must not affect TurnManager.
	var copy := manager.get_actors()
	copy.clear()
	assert_eq(manager.get_actors().size(), 3)

	assert_true(manager.unregister_actor(b))
	assert_false(manager.unregister_actor(b))

	manager.submit_action(TurnAction.wait())
	assert_eq(log, ["actor:A:1", "actor:C:1"] as Array[String])


func test_unregistering_actor_mid_turn_skips_its_turn() -> void:
	var manager := TurnManager.new()
	var log: Array[String] = []
	var b := RecordingActor.new("B", log)
	var c := RecordingActor.new("C", log)
	var a := RecordingActor.new("A", log, func(_turn: int) -> void:
		manager.unregister_actor(b)
	)
	var d := RecordingActor.new("D", log)

	manager.register_actor(a)
	manager.register_actor(b)
	manager.register_actor(c)
	manager.register_actor(d)

	# Player kills D during player_acted; A unregisters B during A's turn.
	var on_acted := func(_action: TurnAction) -> void:
		manager.unregister_actor(d)
	manager.player_acted.connect(on_acted)

	manager.submit_action(TurnAction.melee())
	assert_eq(log, ["actor:A:1", "actor:C:1"] as Array[String])

	manager.player_acted.disconnect(on_acted)
	manager.reset()


func test_registering_actor_during_actor_phase_waits_for_next_turn() -> void:
	var manager := TurnManager.new()
	var log: Array[String] = []
	var spawned := RecordingActor.new("spawned", log)
	var spawner := RecordingActor.new("spawner", log, func(turn: int) -> void:
		if turn == 1:
			manager.register_actor(spawned)
	)
	manager.register_actor(spawner)

	manager.submit_action(TurnAction.wait())
	assert_eq(log, ["actor:spawner:1"] as Array[String])

	manager.submit_action(TurnAction.wait())
	assert_eq(log, [
		"actor:spawner:1",
		"actor:spawner:2",
		"actor:spawned:2",
	] as Array[String])
	manager.reset()


func test_freed_node_actor_is_skipped_and_pruned() -> void:
	var manager := TurnManager.new()
	var doomed_before := NodeActor.new()
	var doomed_mid_turn := NodeActor.new()
	var survivor: NodeActor = autofree(NodeActor.new())
	var killer := RecordingActor.new("killer", [], func(_turn: int) -> void:
		if is_instance_valid(doomed_mid_turn):
			doomed_mid_turn.free()
	)

	manager.register_actor(doomed_before)
	manager.register_actor(killer)
	manager.register_actor(doomed_mid_turn)
	manager.register_actor(survivor)

	doomed_before.free()

	assert_true(manager.submit_action(TurnAction.wait()))
	assert_eq(survivor.turns_taken, [1] as Array[int])
	assert_eq(manager.get_actors(), [killer, survivor] as Array[Object])


func _run_sequence(actions: Array[TurnAction]) -> Dictionary:
	var manager := TurnManager.new()
	var trace: Array[String] = []
	manager.turn_started.connect(func(turn: int) -> void:
		trace.append("start:%d" % turn)
	)
	manager.player_acted.connect(func(action: TurnAction) -> void:
		trace.append("player:%d:%s" % [action.type, str(action.consumes_turn)])
	)
	manager.turn_ended.connect(func(turn: int) -> void:
		trace.append("end:%d" % turn)
	)

	var a := RecordingActor.new("alpha", trace)
	var b := RecordingActor.new("beta", trace)
	var c := RecordingActor.new("gamma", trace)
	manager.register_actor(a)
	manager.register_actor(b)
	manager.register_actor(c)

	for action in actions:
		manager.submit_action(action)

	return {
		"turn": manager.get_turn(),
		"trace": trace,
		"actor_turns": [a.turns_taken, b.turns_taken, c.turns_taken],
	}


func test_same_action_sequence_is_deterministic() -> void:
	var sequence: Array[TurnAction] = [
		TurnAction.move({"dir": Vector2i.UP}),
		TurnAction.interact({"door": "north"}),
		TurnAction.turn({"dir": Vector2i.RIGHT}),
		TurnAction.wait(),
		TurnAction.melee(),
		TurnAction.free_action(TurnAction.Type.INTERACT, {"door": "close"}),
		TurnAction.ranged(),
		TurnAction.utility(),
	]

	var first := _run_sequence(sequence)
	var second := _run_sequence(sequence)

	assert_eq(first["turn"], 5)
	assert_eq(first["turn"], second["turn"])
	assert_eq(first["trace"], second["trace"])
	assert_eq(first["actor_turns"], second["actor_turns"])


func test_free_door_preserves_last_point_and_attacks_or_wait_end_turn() -> void:
	for finish in [TurnAction.wait(), TurnAction.melee(), TurnAction.ranged()]:
		var manager := TurnManager.new()
		var enemy := RecordingActor.new("enemy")
		manager.register_actor(enemy)
		assert_eq(manager.action_points, 2)
		manager.submit_action(TurnAction.move())
		manager.submit_action(TurnAction.interact({"door": true}))
		assert_eq(manager.action_points, 1)
		assert_eq(manager.get_turn(), 0)
		assert_true(enemy.turns_taken.is_empty())
		manager.submit_action(finish)
		assert_eq(manager.action_points, 2)
		assert_eq(manager.get_turn(), 1)
		assert_eq(enemy.turns_taken, [1] as Array[int])


func test_reset_clears_state_and_rejects_during_resolution() -> void:
	var manager := TurnManager.new()
	var reset_results: Array[bool] = []
	var actor := RecordingActor.new("enemy", [], func(_turn: int) -> void:
		reset_results.append(manager.reset())
	)
	manager.register_actor(actor)

	manager.submit_action(TurnAction.wait())
	assert_eq(reset_results, [false] as Array[bool], "reset() must be rejected while a turn is resolving")
	assert_eq(manager.get_turn(), 1)
	assert_eq(manager.get_actors().size(), 1)

	assert_true(manager.reset())
	assert_eq(manager.get_turn(), 0)
	assert_true(manager.get_actors().is_empty())
	assert_true(manager.is_waiting_for_player())


func test_action_payload_is_defensively_copied() -> void:
	var data := {"dir": Vector2i.LEFT}
	var action := TurnAction.move(data)
	data["dir"] = Vector2i.RIGHT
	assert_eq(action.payload["dir"], Vector2i.LEFT)


func test_multiple_swarm_hits_renew_but_never_stack_even_without_damage() -> void:
	var manager := TurnManager.new()
	var grid := GridMapData.new(Vector2i(5, 5), GridMapData.Cell.FLOOR)
	var player := PlayerState.new(Vector2i(2, 2))
	var original := CombatConfig.SWARM_UNIT_DAMAGE_HALF_HEARTS
	CombatConfig.SWARM_UNIT_DAMAGE_HALF_HEARTS = 0
	for side in [Vector2i.LEFT, Vector2i.RIGHT]:
		SwarmUnit.new(player.cell + side, grid, player).register_with(manager)
	for action in [TurnAction.wait(), TurnAction.turn(), TurnAction.melee(), TurnAction.utility({&"ability": &"shove"})]:
		assert_true(manager.submit_action(action))
		assert_true(manager.pinned)
		assert_eq(manager.action_points, 1)
	CombatConfig.SWARM_UNIT_DAMAGE_HALF_HEARTS = original
	for actor in manager.get_actors():
		manager.unregister_actor(actor)
	assert_true(manager.submit_action(TurnAction.move()))
	assert_false(manager.pinned)
	assert_eq(manager.action_points, 2)


func test_pin_limits_normal_range_but_allows_discounted_dash() -> void:
	var manager := TurnManager.new()
	manager.upgrades = RunUpgrades.new(PlayerHealth.new())
	var grid := GridMapData.new(Vector2i(10, 1), GridMapData.Cell.FLOOR)
	var player := PlayerState.new(Vector2i.ZERO)
	var moves := PlayerMovement.new(grid, player, manager)
	manager.action_points = 1
	manager.pinned = true
	var far := Vector2i(CombatConfig.PLAYER_DASH_RANGE, 0)
	assert_true(moves.can_move_to(Vector2i.RIGHT))
	assert_false(moves.reachable_cells().has(far))
	manager.upgrades.apply_purchase([&"dash"])
	assert_true(moves.try_move_to(far))
	assert_eq(manager.get_turn(), 1)
	assert_false(manager.pinned)
	assert_eq(manager.action_points, 2)
