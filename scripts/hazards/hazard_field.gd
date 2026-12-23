class_name HazardField
extends RefCounted

signal changed
signal acid_expired
signal blade_moved
signal phase_entered(phase: Hazard.Phase)

var hazards: Array[Hazard] = []
## Set to the hazard currently dealing damage inside a hit_player callback, else null.
var active_hazard: Hazard = null
var _step_hit_cells: Dictionary[Hazard, Vector2i] = {}


func add(hazard: Hazard) -> void:
	if hazard != null and not hazards.has(hazard):
		hazards.append(hazard)
		changed.emit()


func clear() -> void:
	hazards.clear()
	_step_hit_cells.clear()
	changed.emit()


func is_dangerous(cell: Vector2i) -> bool:
	for hazard in hazards:
		if hazard.phase() == Hazard.Phase.ON and hazard.cells.has(cell):
			return true
	return false


## True when a hazard that hurts enemies is live on `cell` now or will be on the next turn.
## Spikes are always ON, while enemy-safe hazards (such as acid) never block enemies.
## Enemies do not avoid the moving sawblade, so it never blocks them either.
func blocks_enemy(cell: Vector2i) -> bool:
	for hazard in hazards:
		if hazard is MovingHazard or not hazard.affects_enemies or not hazard.cells.has(cell):
			continue
		if hazard.phase() == Hazard.Phase.ON or hazard.next_phase() == Hazard.Phase.ON:
			return true
	return false


## True when an ordinary (non-boss, non-sawblade) floor hazard that hurts enemies is live now
## or next turn. Enemies wait rather than step onto these, whereas boss hazards are crossed when
## no other route exists and moving sawblades are never avoided.
func hard_blocks_enemy(cell: Vector2i) -> bool:
	for hazard in hazards:
		if (
			hazard is BossHazard
			or hazard is MovingHazard
			or not hazard.affects_enemies
			or not hazard.cells.has(cell)
		):
			continue
		if hazard.phase() == Hazard.Phase.ON or hazard.next_phase() == Hazard.Phase.ON:
			return true
	return false


func was_step_hit(hazard: Hazard, cell: Vector2i) -> bool:
	return _step_hit_cells.has(hazard) and _step_hit_cells[hazard] == cell


func step_hit_cell(hazard: Hazard) -> Variant:
	return _step_hit_cells[hazard] if _step_hit_cells.has(hazard) else null


func mark_step_hit(hazard: Hazard, cell: Vector2i) -> void:
	if hazard != null and hazards.has(hazard):
		_step_hit_cells[hazard] = cell


## Resolves active hazards as the knight enters a tile during a move or dash,
## without advancing any hazard phase timers.
func resolve_player_step(
	player: PlayerState,
	enemies: Array[DamageableEntity],
	hit_player: Callable,
	is_alive: Callable = Callable()
) -> void:
	if hazards.is_empty():
		return
	for hazard: Hazard in hazards.duplicate():
		if is_alive.is_valid() and not bool(is_alive.call()):
			break
		if hazard is SpikeTrap:
			if hazard.update_player_step(player):
				_hit_player_with(hazard, hit_player, player.cell)
			continue
		if hazard is MovingHazard:
			if hazard.claim_hit(player):
				_hit_player_with(hazard, hit_player, player.cell)
			continue
		if hazard.phase() != Hazard.Phase.ON:
			continue
		if hazard is VacuumBreach:
			hazard.pull_player(player, enemies)
		if hazard.cells.has(player.cell):
			_hit_player_with(hazard, hit_player, player.cell)
			_step_hit_cells[hazard] = player.cell


## Resolve each plate independently against final positions. Death removes enemies
## synchronously, so iterate a copy whenever a plate is live.
func advance(player: PlayerState, enemies: Array[DamageableEntity], hit_player: Callable) -> void:
	var stepped_hits := _step_hit_cells.duplicate()
	_step_hit_cells.clear()
	if hazards.is_empty():
		return
	var entered_warn := false
	var expired_acid := false
	var entered_on := false
	# A carrier killed by a plate can add acid during this pass.
	for hazard: Hazard in hazards.duplicate():
		if hazard is MovingHazard:
			_advance_blade(hazard, player, enemies, hit_player)
			continue
		if hazard is BossHazard and hazard.consume_fresh():
			continue
		var before := hazard.phase()
		hazard.advance()
		var after := hazard.phase()
		if after != before:
			if after == Hazard.Phase.WARN:
				entered_warn = true
			elif after == Hazard.Phase.ON:
				entered_on = true
		if after != Hazard.Phase.ON:
			continue
		if hazard is VacuumBreach:
			hazard.pull(player, enemies)
		if hazard is SpikeTrap and not hazard.update_occupant(player, enemies):
			continue
		if hazard.cells.has(player.cell):
			if not (stepped_hits.has(hazard) and stepped_hits[hazard] == player.cell):
				_hit_player_with(hazard, hit_player, player.cell)
		if (hazard is AcidPool or hazard is BossHazard) and hazard.remaining <= 0:
			hazards.erase(hazard)
			if hazard is AcidPool:
				expired_acid = true
		if not hazard.affects_enemies:
			continue
		for enemy: DamageableEntity in enemies.duplicate():
			if hazard is BossHazard and hazard.is_immune(enemy):
				continue
			if hazard.cells.has(enemy.cell):
				enemy.take_damage(CombatConfig.HAZARD_ENEMY_DAMAGE)
	if expired_acid:
		acid_expired.emit()
	if entered_warn:
		phase_entered.emit(Hazard.Phase.WARN)
	if entered_on:
		phase_entered.emit(Hazard.Phase.ON)
	changed.emit()


## Units that walked or were pushed onto the blade this turn are cut before it moves on,
## then the blade steps and cuts whoever stands on its new cell.
func _advance_blade(
	blade: MovingHazard, player: PlayerState, enemies: Array[DamageableEntity], hit_player: Callable
) -> void:
	_cut_with_blade(blade, player, enemies, hit_player)
	blade.advance()
	blade_moved.emit()
	_cut_with_blade(blade, player, enemies, hit_player)


func _cut_with_blade(
	blade: MovingHazard, player: PlayerState, enemies: Array[DamageableEntity], hit_player: Callable
) -> void:
	if blade.claim_hit(player):
		_hit_player_with(blade, hit_player, player.cell)
	for enemy: DamageableEntity in enemies.duplicate():
		if enemy.is_alive() and blade.claim_hit(enemy):
			enemy.take_damage(CombatConfig.HAZARD_ENEMY_DAMAGE)


func _hit_player_with(hazard: Hazard, hit_player: Callable, cell: Vector2i) -> void:
	active_hazard = hazard
	hit_player.call(CombatConfig.HAZARD_DAMAGE_HALF_HEARTS, cell)
	active_hazard = null
