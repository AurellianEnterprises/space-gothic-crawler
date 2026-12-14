extends Node2D
## The main scene: builds one floor, connects input to the rules, and redraws
## after each player action. The rules themselves live in scripts/core/.

## Fixed until there is a way to start a run, so every launch shows the same floor.
@export var run_seed: int = 42
@export_range(1, 10) var floor_index: int = 1

var floor_data: FloorData
var player: PlayerState
var turns: TurnManager
var enemies: Array[BasicDemon] = []
var _enemy_views: Dictionary[BasicDemon, DemonView] = {}

@onready var _world: Node2D = $World
@onready var _floor_view: FloorView = $World/FloorView
@onready var _enemies_node: Node2D = $World/Enemies
@onready var _knight: KnightView = $World/Knight
@onready var _player_input: PlayerInput = $PlayerInput
@onready var _gestures: TouchGestures = $TouchGestures
@onready var _debug_overlay: DebugOverlay = $Hud/DebugOverlay


func _ready() -> void:
	RngService.start_run(run_seed)
	floor_data = FloorGenerator.generate(run_seed, floor_index)
	player = PlayerState.new(floor_data.start_cell)
	turns = TurnManager.new()

	_world.scale = Vector2.ONE * WorldConfig.PIXEL_SCALE
	_floor_view.show_grid(floor_data.grid)
	_spawn_enemies()
	_player_input.setup(player, PlayerMovement.new(floor_data.grid, player, turns), turns)
	_gestures.player_node = _knight

	turns.player_acted.connect(_on_player_acted)
	turns.turn_ended.connect(_on_turn_ended)
	_refresh()


func _spawn_enemies() -> void:
	enemies = EnemySpawner.spawn_basic_demons(floor_data, run_seed, floor_index, player, turns)
	for demon in enemies:
		demon.register_with(turns)
		var view := DemonView.new()
		_enemies_node.add_child(view)
		_enemy_views[demon] = view
		demon.died.connect(_remove_dead_demons)


func _on_player_acted(_action: TurnAction) -> void:
	_refresh()


func _on_turn_ended(_turn: int) -> void:
	_refresh()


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
