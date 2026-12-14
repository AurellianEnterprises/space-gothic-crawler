extends Node2D
## The main scene: runs the game from the first floor to death and restart, connects
## input to the rules, and redraws after each player action. The rules themselves
## live in scripts/core/.

## The first run of every launch uses this seed. Restarting picks a new one.
@export var run_seed: int = 42
@export_range(1, 10) var floor_index: int = 1

var floor_data: FloorData
var player: PlayerState
var health: PlayerHealth
var turns: TurnManager
var enemies: Array[BasicDemon] = []
var _enemy_views: Dictionary[BasicDemon, DemonView] = {}

@onready var _world: Node2D = $World
@onready var _floor_view: FloorView = $World/FloorView
@onready var _enemies_node: Node2D = $World/Enemies
@onready var _knight: KnightView = $World/Knight
@onready var _player_input: PlayerInput = $PlayerInput
@onready var _gestures: TouchGestures = $TouchGestures
@onready var _hearts: HeartsHud = $Hud/Hearts
@onready var _debug_overlay: DebugOverlay = $Hud/DebugOverlay
@onready var _game_over: GameOverScreen = $Hud/GameOver


func _ready() -> void:
	_world.scale = Vector2.ONE * WorldConfig.PIXEL_SCALE
	_gestures.player_node = _knight
	_game_over.restart_requested.connect(restart)
	_start_run()


## Begins a new run on floor 1 with full health and a new seed.
func restart() -> void:
	run_seed = _new_seed()
	floor_index = 1
	_start_run()


## The one entry point for enemies hurting the knight. from_cell is the attacker's cell.
func apply_hit_to_player(amount_half_hearts: int, from_cell: Vector2i) -> void:
	if health.take_hit(amount_half_hearts, from_cell, player) > 0:
		_knight.flash_hit()


func _start_run() -> void:
	RngService.start_run(run_seed)
	floor_data = FloorGenerator.generate(run_seed, floor_index)
	player = PlayerState.new(floor_data.start_cell)
	turns = TurnManager.new()
	health = PlayerHealth.new()

	_floor_view.show_grid(floor_data.grid)
	_spawn_enemies()
	_player_input.setup(player, PlayerMovement.new(floor_data.grid, player, turns), turns)
	_player_input.set_process_unhandled_input(true)
	_game_over.hide()

	turns.player_acted.connect(_on_player_acted)
	turns.turn_ended.connect(_on_turn_ended)
	health.health_changed.connect(_hearts.show_health)
	health.died.connect(_on_player_died)
	_hearts.show_health(health.half_hearts, health.max_half_hearts)
	_refresh()


## The clock only chooses which run comes next, so every run still replays from its seed.
func _new_seed() -> int:
	var new_seed := int(Time.get_unix_time_from_system() * 1000.0)
	return new_seed if new_seed != run_seed else new_seed + 1


func _spawn_enemies() -> void:
	for view: DemonView in _enemy_views.values():
		view.free()
	_enemy_views.clear()
	enemies = EnemySpawner.spawn_basic_demons(floor_data, run_seed, floor_index, player, turns)
	for demon in enemies:
		demon.register_with(turns)
		var view := DemonView.new()
		_enemies_node.add_child(view)
		_enemy_views[demon] = view
		demon.died.connect(_remove_dead_demons)
		demon.attacked_player.connect(_on_demon_attacked_player)


func _on_player_acted(_action: TurnAction) -> void:
	_refresh()


func _on_turn_ended(_turn: int) -> void:
	_refresh()


func _on_demon_attacked_player(
	_demon: BasicDemon,
	damage_half_hearts: int,
	from_cell: Vector2i,
	_from_direction: Facing.Dir
) -> void:
	apply_hit_to_player(damage_half_hearts, from_cell)


func _on_player_died() -> void:
	# The knight usually dies mid-turn. Leaving the turn order also stops the demons
	# that haven't acted yet this turn.
	for demon in enemies:
		turns.unregister_actor(demon)
	_player_input.set_process_unhandled_input(false)
	_game_over.show()


func _remove_dead_demons() -> void:
	for i in range(enemies.size() - 1, -1, -1):
		var demon := enemies[i]
		if not demon.is_alive():
			enemies.remove_at(i)
			var view: DemonView = _enemy_views.get(demon)
			if view != null:
				_enemy_views.erase(demon)
				view.free()


func _refresh() -> void:
	_knight.show_player(player)
	for demon: BasicDemon in _enemy_views:
		_enemy_views[demon].show_demon(demon)
	_debug_overlay.show_state(run_seed, turns.get_turn(), player.facing)
