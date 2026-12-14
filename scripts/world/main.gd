extends Node2D
## The main scene: builds one floor, connects input to the rules, and redraws
## after each player action. The rules themselves live in scripts/core/.

## Fixed until there is a way to start a run, so every launch shows the same floor.
@export var run_seed: int = 42
@export_range(1, 10) var floor_index: int = 1

var floor_data: FloorData
var player: PlayerState
var turns: TurnManager

@onready var _world: Node2D = $World
@onready var _floor_view: FloorView = $World/FloorView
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
	_player_input.setup(player, PlayerMovement.new(floor_data.grid, player, turns), turns)
	_gestures.player_node = _knight

	turns.player_acted.connect(_on_player_acted)
	_refresh()


func _on_player_acted(_action: TurnAction) -> void:
	_refresh()


func _refresh() -> void:
	_knight.show_player(player)
	_debug_overlay.show_state(run_seed, turns.get_turn(), player.facing)
