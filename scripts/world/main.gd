extends Node2D
## The main scene: runs the game from the first floor to death and restart, connects
## input to the rules, and redraws after each player action. The rules themselves
## live in scripts/core/.

## Emitted once when the Warden guarding this floor's upgrade table dies.
signal miniboss_defeated
## Emitted once when the final boss on the last floor dies.
signal boss_defeated
## Emitted when the floor 10 boss room doors slam shut and seal after rejecting the offer.
signal boss_doors_sealed
signal run_won(kind: EndingRules.Kind, sanctified_count: int)
## Emitted when a run started from the slot screen ends and the player asks to go back.
signal exit_requested
## Emitted when the player exports a debrief share card PNG from victory or game over.
signal share_card_exported(filename: String, png: PackedByteArray, record: Dictionary)

const LAST_FLOOR := CombatConfig.BOSS_FLOOR
## How long a committed Charged Shot keeps its blue line on screen after enemies move
## before firing the shot visual and unlocking input.
const CHARGED_LINE_HOLD_SECONDS := 0.14

## The first run of every launch uses this seed. Restarting picks a new one.
@export var run_seed: int = 42
@export_range(1, LAST_FLOOR) var floor_index: int = 1
## Room size mix (#229) for newly generated floors. Off only to rebuild pre-#229 saves in tests.
var room_mix := true
## Capped streak difficulty (0..7) active for this run.
@export_range(0, CombatConfig.MAX_STREAK_DIFFICULTY) var streak_difficulty: int = 0

var floor_data: FloorData
var player: PlayerState
var health: PlayerHealth
var upgrades: RunUpgrades
var upgrade_table: UpgradeTable
var turns: TurnManager
var movement: PlayerMovement
var attacks: PlayerAttacks
var utility: PlayerUtility
## Owned utilities in purchase order and which one is equipped. Outlives each floor's PlayerUtility.
var utility_cycle := UtilityCycle.new()
var currency := RunCurrency.new()
var sanctification: Sanctification
var demonstration: DemonstrationDemon
var telegraph_board := TelegraphBoard.new()
var hazard_field := HazardField.new()
var noise_bus := NoiseBus.new()
## Phone vibration for hits, charged shots and boss door sealing.
var haptics := Haptics.new()
var enemies: Array[DamageableEntity] = []
var chests: Array[TreasureChest] = []
var potions: Array[HealingPotion] = []
var has_potion := false
## Floor-start cells the hazard placers avoided, reused when the switch hazard is placed.
var _hazard_start_occupied: Array[Vector2i] = []
## True once this floor's Warden is dead, or if the floor has none.
var is_miniboss_defeated := false
var currency_reward_granted := false
## Pending, telegraphing, locked or defeated non-final miniboss encounters on this floor.
var miniboss_encounters: Array[MinibossEncounter] = []
## When true, miniboss spawn telegraphs finish deterministically without waiting on tweens.
var instant_miniboss_telegraph: bool = DisplayServer.get_name() == "headless"
var floor_currency_chance: float = RewardConfig.CURRENCY_MINIBOSS_BASE_CHANCE
var _secret_marker := Sprite2D.new()
var _currency_marker := Sprite2D.new()
## True once the final boss is dead. False on every floor before the boss floor.
var is_boss_defeated := false
var offer_accepted := false
var offer_resolved := false
var _offer_popup: ConfirmPopup
var _offering_boss: FinalBoss
## True once the knight has activated the floor-10 beacon to end the run.
var is_run_won := false
## Half-hearts lost to damage during this run.
var damage_taken := 0
## Enemies defeated (via `died`, excluding sanctification dusting) during this run.
var enemies_killed := 0
## Active play time in seconds during this run (excludes pauses, menus and unfocused time).
var play_time_seconds: float = 0.0
## Optional override for exporting a share card PNG in tests: func(png, filename, record).
var share_exporter: Callable
## The save slot (1..3) this session plays in, or 0 when Main runs on its own (no saving).
var active_slot := 0
## Slot storage, set together with active_slot by the slot screen.
var save_slots: SaveSlots
## Where player preferences are saved. Tests override this to a temp file before _ready.
var settings_path: String = Settings.DEFAULT_PATH
var settings: Settings
## True when playtest tuning (`?tune=1`) is enabled for this session.
var tune_enabled := false:
	set(value):
		tune_enabled = value
		if _pause_menu != null:
			_pause_menu.tune_enabled = value
@onready var _elevator_popup := ElevatorConfirmPopup.new()
var _restoring := false
var _run_tuned := false
var _app_paused := false
var _window_unfocused := false
var _wake_sound_played_this_turn := false
var _charged_shot_pending := false
var _charged_shot_tween: Tween
var _telegraphing_encounter: MinibossEncounter = null
var _telegraph_spawn_cell := Vector2i(-1, -1)
var _telegraph_tween: Tween
var _telegraph_waiting_for_turn_end := false
var _last_autosave_ok := false
var _player_cell_before_enemies := Vector2i(-1, -1)
var _pending_resume: Dictionary = {}
var _enemy_tiers: Dictionary[DamageableEntity, RewardConfig.Tier] = {}
var _enemy_views: Dictionary[DamageableEntity, Sprite2D] = {}
var _enemy_pips: Dictionary[DamageableEntity, HealthPips] = {}
var _enemy_wake_markers: Dictionary[DamageableEntity, WakeMarker] = {}

@onready var _world: Node2D = $World
@onready var _floor_view: FloorView = $World/FloorView
@onready var _corruption_view: CorruptionView = $World/CorruptionView
@onready var _elevator: Sprite2D = $World/Elevator
@onready var _altar: AltarView = $World/Altar
@onready var _upgrade_table_view: UpgradeTableView = $World/UpgradeTable
@onready var _chest_view: ChestView = $World/Chests
@onready var _potion_view: PotionView = $World/Potions
@onready var _demo_view: DemonstrationDemonView = $World/DemonstrationDemon
@onready var _movement_range_view: MovementRangeView = $World/MovementRangeView
@onready var _floor_number: Label = $Hud/FloorCounter/Number
@onready var _sector_icon: TextureRect = $Hud/FloorCounter/Number/SectorIcon
@onready var _enemies_node: Node2D = $World/Enemies
@onready var _knight: KnightView = $World/Knight
## Hit and big-kill camera shake. Turn off with _camera.reduce_motion = true.
@onready var _camera: ScreenShake = $World/Knight/Camera
@onready var _attack_effects: AttackEffects = $World/AttackEffects
@onready var _noise_effects: Node2D = $World/NoiseEffects
@onready var _player_input: PlayerInput = $PlayerInput
@onready var _gestures: TouchGestures = $TouchGestures
var music := MusicPlayer.new()
@onready var sound: SoundService = $SoundService
@onready var _action_buttons: ActionButtons = $Hud/ActionButtons
@onready var _potion_button: PotionButton = $Hud/PotionButton
@onready var _control_hints: ControlHints = $Hud/ControlHints
@onready var _points: HBoxContainer = $Hud/ActionPoints/Row
@onready var _hearts: HeartsHud = $Hud/Hearts
@onready var _currency_counter: CurrencyCounter = $Hud/CurrencyCounter
@onready var _tuned_badge: TunedBadge = $Hud/TunedBadge
@onready var _debug_overlay: DebugOverlay = $Hud/DebugOverlay
@onready var _pause_menu: PauseMenu = $Hud/PauseMenu
@onready var _tunables_panel: TunablesPanel = $Hud/TunablesPanel
@onready var _upgrade_screen: UpgradeScreen = $Hud/UpgradeScreen
@onready var _game_over: GameOverScreen = $Hud/GameOver
@onready var _ending: EndingScreen = $Hud/Ending


func _ready() -> void:
	boss_doors_sealed.connect(haptics.pulse.bind(FeedbackConfig.BOSS_SEAL_PULSE_MS))
	$World/TelegraphView.setup(telegraph_board)
	_secret_marker.name = "SecretDoor"
	_secret_marker.texture = preload("res://assets/placeholder/secret_door_placeholder.svg")
	_floor_view.add_child(_secret_marker)
	_currency_marker.name = "CurrencyDoor"
	_currency_marker.texture = load(WorldConfig.CURRENCY_ICON_TEXTURE)
	_currency_marker.scale = Vector2.ONE * 0.625
	_floor_view.add_child(_currency_marker)
	$World/HazardView.setup(hazard_field)
	hazard_field.phase_entered.connect(_on_hazard_phase_entered)
	hazard_field.acid_expired.connect(_play_hazard_cue.bind(&"acid_expire"))
	hazard_field.blade_moved.connect(_play_hazard_cue.bind(&"sawblade_move"))
	telegraph_board.warning_added.connect(_on_warning_added)
	noise_bus.noise.connect(_on_noise_emitted)
	_world.scale = Vector2.ONE * WorldConfig.PIXEL_SCALE
	_gestures.player_node = _knight
	_gestures.world_node = _world
	_gestures.tile_tapped.connect(_player_input.try_tap_cell)
	$Hud.add_child(_elevator_popup)
	_elevator_popup.confirmed.connect(_confirm_elevator)
	_elevator_popup.cancelled.connect(_cancel_elevator)
	var emblem := TextureRect.new()
	emblem.texture = load(WorldConfig.BOSS_TEXTURE)
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.custom_minimum_size = Vector2.ONE * InputConfig.BUTTON_SIZE
	_offer_popup = ConfirmPopup.new("Surrender", emblem)
	$Hud.add_child(_offer_popup)
	_offer_popup.confirmed.connect(_resolve_offer.bind(true))
	_offer_popup.cancelled.connect(_resolve_offer.bind(false))
	_player_input.own_tile_handler = _try_open_elevator
	currency.total_changed.connect(_currency_counter.show_total)
	_control_hints.set_melee_button(_action_buttons.get_button(GameActions.MELEE))
	_control_hints.set_ranged_button(_action_buttons.get_button(GameActions.RANGED))
	_control_hints.set_ap_indicator($Hud/ActionPoints)
	_control_hints.watch_input(_player_input)
	_player_input.set_interaction_handler(_try_interact)
	_player_input.set_potion_handler(_try_drink_potion)
	_player_input.pause_requested.connect(_open_pause)
	_player_input.ranged_aiming_changed.connect(_on_ranged_aiming_changed)
	_player_input.ranged_aiming_toggled.connect(_on_ranged_aiming_toggled)
	_player_input.charged_mode_changed.connect(_on_charged_mode_changed)
	_player_input.utility_cycle_requested.connect(_on_utility_cycle_requested)
	_pause_menu.resume_requested.connect(_resume_play)
	_pause_menu.restart_requested.connect(restart)
	_pause_menu.tune_requested.connect(_tunables_panel.open)
	_pause_menu.setting_toggled.connect(_on_setting_toggled)
	if Tunables.is_url_requested():
		tune_enabled = true
	_pause_menu.tune_enabled = tune_enabled
	_tunables_panel.tuned_changed.connect(_on_tuned_changed)
	_refresh_tuned_badge()
	add_child(music)
	sound.playback_unlocked.connect(_apply_settings)
	settings = Settings.new(settings_path)
	settings.load()
	_apply_settings()
	_pause_menu.sync_settings(settings)
	_upgrade_screen.closed.connect(_on_upgrade_screen_closed)
	_game_over.restart_requested.connect(_on_restart_requested)
	_game_over.share_requested.connect(_on_share_requested)
	_ending.restart_requested.connect(_on_restart_requested)
	_ending.share_requested.connect(_on_share_requested)
	if not _pending_resume.is_empty():
		var pending := _pending_resume
		_pending_resume = {}
		apply_run_snapshot(pending)
	else:
		if _is_saving():
			run_seed = _new_seed()
			if save_slots.is_challenge:
				run_seed = save_slots.challenge_seed(active_slot, run_seed)
		_start_run()
		autosave()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_EXIT_TREE:
			_cancel_charged_shot_tween()
		NOTIFICATION_APPLICATION_PAUSED:
			_app_paused = true
			autosave()
		NOTIFICATION_APPLICATION_RESUMED:
			_app_paused = false
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			_window_unfocused = true
			autosave()
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN:
			_window_unfocused = false


## True only while the floor is actively being played (not paused, backgrounded, unfocused,
## dead, won, or showing a modal menu or popup).
func is_counting_play_time() -> bool:
	if not is_node_ready() or health == null or turns == null:
		return false
	if not health.is_alive() or is_run_won:
		return false
	if turns.paused or _app_paused or _window_unfocused:
		return false
	if (
		_pause_menu.visible
		or _upgrade_screen.visible
		or _ending.visible
		or _game_over.visible
		or _elevator_popup.visible
		or _offer_popup.visible
	):
		return false
	return true


func _process(delta: float) -> void:
	if delta > 0.0 and is_counting_play_time():
		play_time_seconds += delta


## Writes a suspend save of the current turn to the active slot. Called after every finished
## turn, on each new floor and run, and on app pause / focus loss. Does nothing (returns false)
## without a slot, while or after playtest tuning has touched this run, before the run is set up,
## or once the knight is dead or the run is won.
func autosave() -> bool:
	if not _is_saving() or _is_run_tuned() or not is_node_ready() or health == null:
		return false
	if not health.is_alive() or is_run_won:
		return false
	if turns != null and turns.has_pending_turn_end():
		_last_autosave_ok = false
		_flush_deferred_charged_shot()
		return _last_autosave_ok
	_last_autosave_ok = save_slots.write(active_slot, RunSnapshot.capture(self))
	return _last_autosave_ok


func _is_saving() -> bool:
	return active_slot > 0 and save_slots != null


func _is_run_tuned() -> bool:
	return _run_tuned or Tunables.is_tuned()


func _mark_tuned_if_active() -> void:
	if Tunables.is_tuned():
		_run_tuned = true


## A finished run can't be resumed, so dying or winning empties the active slot.
## Tuned playtest runs leave any pre-tuning save slot intact.
func _clear_active_slot() -> void:
	if _is_saving() and not _is_run_tuned():
		if not save_slots.is_challenge:
			save_slots.remember_seed(active_slot, run_seed)
		save_slots.delete(active_slot)


func _on_restart_requested() -> void:
	if _is_saving():
		exit_requested.emit()
	else:
		restart()


func _on_share_requested() -> void:
	var record := ShareCard.record_from_main(self)
	var png := ShareCard.render_png(record)
	var filename := ShareCard.filename_for(record)
	if share_exporter.is_valid():
		share_exporter.call(png, filename, record)
	else:
		ShareCard.export_png(png, filename)
	share_card_exported.emit(filename, png, record)


## Begins on floor 1 with full health. Challenges replay their seed. With an active slot (the
## pause menu's restart), the new run's floor-1 start replaces the slot's old save.
func restart() -> void:
	_pending_resume = {}
	if not _is_saving() or not save_slots.is_challenge:
		run_seed = _new_seed()
	floor_index = 1
	_start_run()
	autosave()


## Restores a run snapshot at the saved turn. Safe to call before or after _ready.
func resume_from(data: Variant) -> Error:
	return RunSnapshot.restore(self, data)


## Applies validated snapshot state from RunSnapshot.restore.
func apply_run_snapshot(state: Dictionary) -> void:
	if not is_node_ready():
		_pending_resume = state
		return
	Tunables.with_defaults(_apply_run_snapshot_with_defaults.bind(state))
	_run_tuned = Tunables.is_tuned()
	_refresh()
	if not health.is_alive():
		_on_player_died()


func _apply_run_snapshot_with_defaults(state: Dictionary) -> void:
	run_seed = state["run_seed"]
	floor_index = state["floor_index"]
	streak_difficulty = state["difficulty"]
	RngService.start_run(run_seed)
	# Saves from before the shuffle have no layout and keep the default one.
	var skill_layout: Dictionary[StringName, Vector2i] = {}
	if state.has("skill_layout"):
		skill_layout = state["skill_layout"]
	SkillLayout.apply(skill_layout)
	turns = TurnManager.new()
	turns.set_turn(state["turn"], state.action_points)
	turns.pinned = state.pinned
	turns.attacked_this_turn = state.attacked_this_turn
	turns.dash.cooldown = state.dash_cooldown
	turns.dash.used_this_turn = state.dash_used
	health = PlayerHealth.new()
	health.restore(state["health_current"], state["health_max"], state["directional_defense"])
	upgrades = RunUpgrades.new(health)
	upgrades.restore_levels(state["upgrades"])
	utility_cycle.restore(state["utility_order"], state["utility_id"])
	currency.reset()
	currency.set_total(state["currency"])
	sanctification = Sanctification.new()
	for depth: int in state["sanctified_floors"]:
		sanctification.plant(depth)
	is_run_won = false
	has_potion = state["has_potion"]
	damage_taken = state["damage_taken"]
	enemies_killed = state["enemies_killed"]
	play_time_seconds = state["play_time_seconds"]
	_reset_offer(state)
	_elevator_popup.hide()

	_connect_run_systems()
	_restoring = true
	_enter_floor(state if state.has("floor") else {})
	if state.offer_pending:
		for enemy in enemies:
			if enemy is FinalBoss:
				_open_offer(enemy)
	_restoring = false
	if state.run_won:
		is_run_won = true
		_player_input.set_ranged_aiming(false, true)
		_player_input.set_process_unhandled_input(false)
		_movement_range_view.clear()
		_ending.open(
			EndingRules.kind_for(sanctification.sanctified_count(), offer_accepted),
			sanctification
		)
		_action_buttons.set_interact_available(can_interact())
		_potion_button.set_available(_can_drink_potion())

	_sync_utility(state["utility_id"])
	utility.set_cooldown(state["utility_cooldown"], state.utility_used)


## The one entry point for enemies hurting the knight. from_cell is the attacker's cell.
func apply_hit_to_player(amount_half_hearts: int, from_cell: Vector2i) -> void:
	_mark_tuned_if_active()
	var lost := health.take_hit(amount_half_hearts, from_cell, player)
	if lost > 0:
		_knight.flash_hit()
		_hit_feedback(lost)


## Shake and vibration for a hit that removed `lost` half-hearts. A killing hit still
## vibrates but doesn't shake on top of the game-over screen.
func _hit_feedback(lost: int) -> void:
	var heavy := lost >= FeedbackConfig.HEAVY_HIT_HALF_HEARTS
	haptics.pulse(FeedbackConfig.HEAVY_HIT_PULSE_MS if heavy else FeedbackConfig.HIT_PULSE_MS)
	if not health.is_alive():
		return
	if heavy:
		_camera.shake(FeedbackConfig.HEAVY_HIT_SHAKE_STRENGTH, FeedbackConfig.HEAVY_HIT_SHAKE_SECONDS)
	else:
		_camera.shake(FeedbackConfig.HIT_SHAKE_STRENGTH, FeedbackConfig.HIT_SHAKE_SECONDS)


func _big_kill_shake() -> void:
	if health != null and health.is_alive():
		_camera.shake(FeedbackConfig.BIG_KILL_SHAKE_STRENGTH, FeedbackConfig.BIG_KILL_SHAKE_SECONDS)


func _start_run() -> void:
	_run_tuned = Tunables.is_tuned()
	if _is_saving():
		streak_difficulty = CombatConfig.difficulty_for_streak(save_slots.win_streak(active_slot))
	else:
		streak_difficulty = CombatConfig.difficulty_for_streak(streak_difficulty)
	RngService.start_run(run_seed)
	SkillLayout.apply(SkillLayout.shuffled(RngService.stream(SkillLayout.STREAM)))
	turns = TurnManager.new()
	health = PlayerHealth.new()
	upgrades = RunUpgrades.new(health)
	utility_cycle.reset()
	currency.reset()
	sanctification = Sanctification.new()
	is_run_won = false
	has_potion = false
	damage_taken = 0
	enemies_killed = 0
	play_time_seconds = 0.0
	_reset_offer({})
	_elevator_popup.hide()

	_connect_run_systems()
	_enter_floor()


func _open_pause() -> void:
	if _game_over.visible or _ending.visible or _upgrade_screen.visible or _telegraphing_encounter != null:
		return
	if not turns.is_waiting_for_player():
		return
	turns.paused = true
	_player_input.set_process_unhandled_input(false)
	_pause_menu.sync_settings(settings)
	_pause_menu.open(upgrades, _discovered_upgrades(), run_seed)


func _apply_settings() -> void:
	if settings == null:
		return
	settings.apply_to(sound, haptics, _camera)
	music.set_enabled(settings.music_on and sound.is_unlocked())


func _on_setting_toggled(key: StringName, enabled: bool) -> void:
	if settings == null:
		return
	match key:
		&"sound_on":
			settings.sound_on = enabled
		&"music_on":
			settings.music_on = enabled
		&"vibration_on":
			settings.vibration_on = enabled
		&"shake_on":
			settings.shake_on = enabled
		_:
			return
	_apply_settings()
	settings.save()
	_pause_menu.sync_settings(settings)


func _resume_play() -> void:
	_tunables_panel.close()
	_pause_menu.hide()
	turns.paused = false
	_player_input.set_process_unhandled_input(true)
	_mark_tuned_if_active()
	_refresh()


func _on_tuned_changed(is_tuned: bool) -> void:
	if _tuned_badge != null:
		_tuned_badge.set_tuned(is_tuned)
	if turns != null:
		_refresh_action_points()
		_refresh_movement_ranges()


func _refresh_tuned_badge() -> void:
	if _tuned_badge != null:
		_tuned_badge.set_tuned(Tunables.is_tuned())


func _connect_run_systems() -> void:
	_tunables_panel.close()
	_pause_menu.hide()
	_refresh_tuned_badge()
	_player_input.set_process_unhandled_input(true)
	_upgrade_screen.hide()
	_game_over.hide()
	_ending.hide()
	_camera.stop()

	_cancel_charged_shot_tween()
	_cancel_miniboss_telegraph()
	turns.defer_turn_end = _should_defer_turn_end
	turns.turn_started.connect(_on_turn_started)
	turns.player_acted.connect(_on_player_acted)
	turns.turn_end_deferred.connect(_on_turn_end_deferred)
	turns.turn_ended.connect(_on_turn_ended)
	health.health_changed.connect(_hearts.show_health)
	health.damaged.connect(_on_player_damaged)
	health.died.connect(_on_player_died)
	health.died.connect(_on_player_died_sound)
	upgrades.purchased.connect(_on_upgrade_bought)
	upgrades.purchased.connect(_on_upgrades_purchased)
	_knight.show_equipment(upgrades)
	_control_hints.watch(turns)
	_hearts.show_health(health.half_hearts, health.max_half_hearts)
	_currency_counter.show_total(currency.total)


func add_hazard(hazard: Hazard) -> void:
	hazard_field.add(hazard)


func _currency_room_chance() -> float:
	var cheapest := MinibossSpawner.cheapest_upgrade_cost(upgrades)
	var estimated := MinibossSpawner.estimated_floor_currency(floor_index, run_seed, streak_difficulty)
	return MinibossSpawner.currency_room_chance(cheapest, currency.total, estimated)


func _enter_floor(state: Dictionary = {}) -> void:
	if not _restoring:
		_mark_tuned_if_active()
	music.reset_swell()
	_wake_sound_played_this_turn = false
	hazard_field.clear()
	telegraph_board.clear()
	noise_bus.clear()
	if state.is_empty():
		floor_currency_chance = _currency_room_chance()
		var chance := MinibossSpawner.secret_room_chance(
			health.half_hearts, health.max_half_hearts, has_potion
		)
		floor_data = FloorGenerator.generate(
			run_seed, floor_index, true, floor_currency_chance, room_mix, chance
		)
	else:
		floor_currency_chance = float(
			state.get("currency_chance", RewardConfig.CURRENCY_MINIBOSS_BASE_CHANCE)
		)
		floor_data = state.floor
	noise_bus.grid = floor_data.grid
	floor_data.grid.hazard_blocks_enemy = hazard_field.blocks_enemy
	floor_data.grid.hard_hazard_blocks_enemy = hazard_field.hard_blocks_enemy
	player = PlayerState.new(floor_data.start_cell)
	if not state.is_empty():
		player.cell = state.cell
		player.facing = state.facing
	var sector := SectorConfig.for_floor(floor_index)
	floor_data.grid.door_broken.connect(_on_door_broken)
	floor_data.grid.crate_hit.connect(_on_crate_hit)
	floor_data.grid.crate_broken.connect(_on_crate_broken)
	_floor_view.show_grid(floor_data.grid, sector)
	_corruption_view.show_corruption(floor_data.grid, streak_difficulty)
	_sector_icon.texture = load(sector["icon"])
	_elevator.position = WorldConfig.cell_center(floor_data.elevator_cell)
	_altar.show_altar(_altar_cell(), sanctification.is_sanctified(floor_index))
	_floor_number.text = str(floor_index)
	_control_hints.set_floor(floor_index)
	_cancel_charged_shot_tween()
	_cancel_miniboss_telegraph()
	miniboss_encounters.clear()
	_attack_effects.clear()
	_clear_noise_effects()
	_charged_shot_pending = false
	attacks = PlayerAttacks.new(floor_data.grid, player, turns)
	attacks.set_upgrades(upgrades)
	attacks.melee_resolved.connect(_on_melee_resolved)
	attacks.ranged_hit.connect(_flash_hit_target)
	attacks.ranged_resolved.connect(_on_ranged_resolved)
	attacks.charged_shot_committed.connect(_on_charged_shot_committed)
	attacks.charged_shot_released.connect(_on_charged_shot_released)
	attacks.noise_emitted.connect(noise_bus.emit_noise)
	demonstration = null
	_currency_marker.hide()
	currency_reward_granted = state.get("currency_reward_granted", false)
	_secret_marker.hide()
	_spawn_enemies(state)
	_show_exit()
	upgrade_table = UpgradeTable.new(upgrades)
	upgrade_table.respecced.connect(_on_respecced)
	if not state.is_empty():
		upgrade_table.state = state.table_state
		upgrade_table.respec_used = state.respec_used
	elif is_miniboss_defeated:
		upgrade_table.unlock()
	_upgrade_table_view.show_table(_upgrade_table_cell(), upgrade_table.state)
	_upgrade_screen.hide()
	if state.is_empty():
		demonstration = DemonstrationDemon.place(
			floor_data, run_seed, floor_index, _enemies_for_placement()
		)
		_update_fear()
	else:
		demonstration = state.demo
		_update_fear()
	if demonstration != null and sanctification.is_sanctified(floor_index):
		demonstration.sanctify(floor_data.grid)
	_demo_view.refresh(demonstration)
	_place_floor_hazards(state)
	if state.is_empty():
		var guard := MinibossSpawner.currency_guard(
			floor_data, player, telegraph_board, _enemies_for_placement(), hazard_field.hazards
		)
		if guard != null:
			var c_room := floor_data.currency_room
			miniboss_encounters.append(MinibossEncounter.new(
				MinibossEncounter.Kind.CURRENCY,
				c_room,
				MinibossEncounter.room_doors(floor_data.grid, c_room),
				guard.cell,
				MinibossEncounter.State.PENDING,
				enemies.size() + miniboss_encounters.size()
			))
		chests = ChestPlacer.place(
			floor_data, run_seed, floor_index, _enemies_for_placement(), demonstration, hazard_field.hazards
		)
		potions = PotionPlacer.place(
			floor_data, run_seed, floor_index, _enemies_for_placement(), demonstration, hazard_field.hazards, chests
		)
		_spawn_diagonal_shooter()
		_place_switch_hazard()
		_place_sawblade()
		if floor_data.secret_room.has_area():
			var taken := DiagonalShooter.floor_start_taken(
				player.cell, _enemies_for_placement(), demonstration, hazard_field.hazards, chests, potions
			)
			if sawblade() != null:
				taken.append_array(sawblade().track)
			if switch_hazard() != null:
				taken.append(switch_hazard().console)
			var secret := MinibossSpawner.secret_guard(floor_data, player, telegraph_board, taken)
			if secret != null:
				var s_room := floor_data.secret_room
				miniboss_encounters.append(MinibossEncounter.new(
					MinibossEncounter.Kind.SECRET,
					s_room,
					MinibossEncounter.room_doors(floor_data.grid, s_room),
					secret.cell,
					MinibossEncounter.State.PENDING,
					enemies.size() + miniboss_encounters.size()
				))
	else:
		chests = []
		for row: Dictionary in state.get("chests", []):
			chests.append(TreasureChest.new(Vector2i(row.cell[0], row.cell[1]), row.opened))
		potions = []
		for pair: Array in state.get("potions", []):
			potions.append(HealingPotion.new(Vector2i(pair[0], pair[1])))
		_restore_miniboss_encounters(state)
	_refresh_miniboss_markers()
	_refresh_lock_skulls()
	_floor_view.refresh_cover()
	_chest_view.show_chests(chests)
	_potion_view.show_potions(potions)
	utility = PlayerUtility.new(floor_data.grid, player, turns, attacks)
	_connect_turn_autosave()
	_sync_utility()
	_player_input.set_utility(utility)
	_action_buttons.set_utility(utility)
	movement = PlayerMovement.new(floor_data.grid, player, turns, _on_move_step)
	movement.discounted_dash.connect(_attack_effects.show_dash)
	_player_input.setup(player, movement, turns, attacks)
	_refresh()


## A fresh floor places cycling hazards from the seed; a restored one reuses saved phases.
func _place_floor_hazards(state: Dictionary) -> void:
	var strips: Array[ElectricFloor] = []
	var vents: Array[FireVent] = []
	var breaches: Array[VacuumBreach] = []
	var spikes: Array[SpikeTrap] = []
	if state.is_empty():
		var occupied := HazardPlacer.floor_start_occupied(_enemies_for_placement(), demonstration)
		_hazard_start_occupied = occupied
		strips = HazardPlacer.place(floor_data, run_seed, floor_index, occupied)
		vents = HazardPlacer.place_fire_vents(floor_data, run_seed, floor_index, occupied, strips)
		breaches = HazardPlacer.place_breaches(floor_data, run_seed, floor_index, occupied, strips, vents)
		spikes = HazardPlacer.place_spikes(
			floor_data, run_seed, floor_index, occupied, strips, vents, breaches
		)
	else:
		strips.assign(state.get("electric_floors", []))
		vents.assign(state.get("fire_vents", []))
		breaches.assign(state.get("breaches", []))
		spikes.assign(state.get("spikes", []))
		var saved_switch: SwitchHazard = state.get("switch_hazard")
		if saved_switch != null:
			add_hazard(saved_switch)
		var saved_blade: MovingHazard = state.get("sawblade")
		if saved_blade != null:
			saved_blade.remember_occupants(player, enemies)
			add_hazard(saved_blade)
	for strip in strips:
		add_hazard(strip)
	for vent in vents:
		add_hazard(vent)
	for breach in breaches:
		add_hazard(breach)
	for spike in spikes:
		spike.update_occupant(player, enemies)
		add_hazard(spike)


## Placed last on a fresh floor so chests, potions and every earlier layout stay the same.
func _place_switch_hazard() -> void:
	var occupied := _hazard_start_occupied.duplicate()
	for chest in chests:
		occupied.append(chest.cell)
	var placed := HazardPlacer.place_switch(
		floor_data, run_seed, floor_index, occupied, hazard_field.hazards
	)
	if placed != null:
		add_hazard(placed)


## Placed after the switch hazard so every earlier layout stays the same for a seed.
func _place_sawblade() -> void:
	var occupied := _hazard_start_occupied.duplicate()
	for chest in chests:
		occupied.append(chest.cell)
	var placed := HazardPlacer.place_sawblade(
		floor_data, run_seed, floor_index, occupied, hazard_field.hazards
	)
	if placed != null:
		placed.remember_occupants(player, enemies)
		add_hazard(placed)


func sawblade() -> MovingHazard:
	for hazard in hazard_field.hazards:
		if hazard is MovingHazard:
			return hazard
	return null


func switch_hazard() -> SwitchHazard:
	for hazard in hazard_field.hazards:
		if hazard is SwitchHazard:
			return hazard
	return null


## Number of electric strips on this floor, for the debug overlay.
func electric_floor_count() -> int:
	return hazard_field.hazards.filter(func(h: Hazard) -> bool: return h is ElectricFloor).size()


## Number of fire vents on this floor.
func fire_vent_count() -> int:
	return hazard_field.hazards.filter(func(h: Hazard) -> bool: return h is FireVent).size()


## The clock only chooses which run comes next, so every run still replays from its seed.
func _new_seed() -> int:
	var new_seed := int(Time.get_unix_time_from_system() * 1000.0)
	return new_seed if new_seed != run_seed else new_seed + 1


func _spawn_enemies(state: Dictionary) -> void:
	for enemy in enemies:
		currency.unwatch(enemy)
	for view: Sprite2D in _enemy_views.values():
		view.free()
	_enemy_views.clear()
	_enemy_pips.clear()
	_enemy_wake_markers.clear()
	_enemy_tiers.clear()
	enemies.clear()
	if state.is_empty():
		is_miniboss_defeated = true
		is_boss_defeated = floor_index == LAST_FLOOR
		var roster := EnemySpawner.initial_roster(
			floor_data, run_seed, floor_index, player, telegraph_board, streak_difficulty
		)
		for i in roster.size():
			var enemy := roster[i]
			if enemy is Miniboss:
				is_miniboss_defeated = false
				var room := floor_data.upgrade_table_room
				miniboss_encounters.append(MinibossEncounter.new(
					MinibossEncounter.Kind.WARDEN,
					room,
					MinibossEncounter.room_doors(floor_data.grid, room),
					enemy.cell,
					MinibossEncounter.State.PENDING,
					i
				))
				continue
			var tier := RewardConfig.Tier.NORMAL
			if enemy is FinalBoss:
				is_boss_defeated = false
				tier = RewardConfig.Tier.BOSS
			elif enemy is Elite:
				tier = RewardConfig.Tier.ELITE
			_register_floor_enemy(enemy, tier)
		return

	for pool: Dictionary in state.acid_pools:
		var tile := Vector2i(pool.cell[0], pool.cell[1])
		var acid := AcidPool.new(tile, int(pool.remaining))
		add_hazard(acid)
		if pool.get("step_hit", false):
			hazard_field.mark_step_hit(acid, tile)
	for row: Dictionary in state.get("boss_hazards", []):
		var cells: Array[Vector2i] = []
		for pair: Array in row.cells:
			cells.append(Vector2i(pair[0], pair[1]))
		var kind := BossHazard.kind_from_name(String(row.kind))
		var boss_hazard := BossHazard.new(cells, kind as BossHazard.Kind, int(row.remaining))
		add_hazard(boss_hazard)
		if row.has("step_hit"):
			hazard_field.mark_step_hit(boss_hazard, Vector2i(row.step_hit[0], row.step_hit[1]))
	is_miniboss_defeated = state.miniboss_defeated
	is_boss_defeated = state.boss_defeated
	var groups := {}
	for row: Dictionary in state.enemies:
		var enemy := EnemySpawner.from_dict(
			row, floor_data, player, telegraph_board, turns.get_turn(), run_seed, floor_index
		)
		_register_floor_enemy(enemy, int(row.tier) as RewardConfig.Tier)
		if enemy is SwarmUnit:
			var group: Array[SwarmUnit] = []
			if not groups.has(row.group):
				groups[row.group] = group
			groups[row.group].append(enemy)
	for group: Array[SwarmUnit] in groups.values():
		for unit in group:
			unit.set_group(group)


## Placed last on a fresh floor so every earlier spawn, hazard and pickup keeps its cell.
func _spawn_diagonal_shooter() -> void:
	if sanctification.is_sanctified(floor_index):
		return
	var taken := DiagonalShooter.floor_start_taken(
		player.cell, _enemies_for_placement(), demonstration, hazard_field.hazards, chests, potions
	)
	var shooter := DiagonalShooter.spawn(
		floor_data, run_seed, floor_index, player, telegraph_board, taken
	)
	if shooter != null:
		_register_floor_enemy(shooter, RewardConfig.Tier.NORMAL)


func _on_secret_guard_died() -> void:
	_complete_miniboss_encounter(MinibossEncounter.Kind.SECRET)
	_refresh_miniboss_markers()
	chests.append(TreasureChest.new(floor_data.secret_chest))
	potions.append(HealingPotion.new(floor_data.secret_potion))
	_chest_view.show_chests(chests)
	_potion_view.show_potions(potions)
	_big_kill_shake()


func _on_currency_guard_died() -> void:
	currency_reward_granted = true
	_complete_miniboss_encounter(MinibossEncounter.Kind.CURRENCY)
	_refresh_miniboss_markers()
	_big_kill_shake()


func _register_floor_enemy(enemy: DamageableEntity, tier: RewardConfig.Tier) -> void:
	if enemy is Miniboss:
		register_enemy(enemy, MinibossView.new(), tier)
		if enemy.guards_secret:
			_secret_marker.position = WorldConfig.cell_center(floor_data.secret_door)
			_secret_marker.show()
			enemy.died.connect(_on_secret_guard_died)
		elif enemy.guards_currency:
			_currency_marker.position = WorldConfig.cell_center(floor_data.currency_door)
			_currency_marker.show()
			enemy.died.connect(_on_currency_guard_died)
		else:
			enemy.died.connect(_on_miniboss_died)
	elif enemy is FinalBoss:
		enemy.passive = offer_accepted
		enemy.offer_on_sight = not offer_resolved and not enemy.awake
		enemy.surrender_offered.connect(_open_offer)
		register_enemy(enemy, BossView.new(), tier)
		enemy.died.connect(_on_boss_died)
	elif enemy is DiagonalShooter:
		register_enemy(enemy, DiagonalShooterView.new(), tier)
	elif enemy is RangedUnit:
		register_enemy(enemy, RangedView.new(), tier)
	elif enemy is Grenadier:
		register_enemy(enemy, GrenadierView.new(), tier)
	elif enemy is SwarmUnit:
		register_enemy(enemy, SwarmView.new(), tier)
	elif enemy is RushCrawler:
		register_enemy(enemy, RushView.new(), tier)
	else:
		register_enemy(enemy, DemonView.new(), tier)


## Single registration entry point for floor enemies: turn order, player attack
## targeting, run kill currency, view and death cleanup.
func register_enemy(
	enemy: DamageableEntity,
	view: Sprite2D,
	tier: RewardConfig.Tier = RewardConfig.Tier.NORMAL
) -> void:
	enemies.append(enemy)
	_enemy_tiers[enemy] = tier
	_update_fear()
	enemy.call(&"register_with", turns)
	attacks.add_target(enemy)
	noise_bus.register_listener(enemy)
	currency.watch(enemy, tier)
	_enemies_node.add_child(view)
	_enemy_views[enemy] = view
	var has_pips := tier == RewardConfig.Tier.MINIBOSS or tier == RewardConfig.Tier.BOSS
	if has_pips:
		var pips := HealthPips.new()
		pips.name = &"HealthPips"
		var melee_damage := upgrades.melee_damage() if upgrades != null else CombatConfig.MELEE_DAMAGE
		pips.bind(enemy, melee_damage)
		view.add_child(pips)
		_enemy_pips[enemy] = pips
	var wake_marker := WakeMarker.new()
	wake_marker.name = &"WakeMarker"
	var pip_clearance := HealthPips.OUTLINE_PX * 2 + HealthPips.PIP_HEIGHT + 1 if has_pips else 0
	wake_marker.bind(enemy, turns, pip_clearance)
	view.add_child(wake_marker)
	_enemy_wake_markers[enemy] = wake_marker
	enemy.damaged.connect(_on_enemy_damaged)
	enemy.died.connect(_on_enemy_died)
	enemy.died.connect(_remove_dead_enemies)
	if enemy.has_signal(&"woke_up"):
		enemy.connect(&"woke_up", _on_enemy_woke_up)
	if enemy is Carrier:
		enemy.died.connect(_leave_acid.bind(weakref(enemy)))
	elif enemy is Grenadier:
		enemy.acid_spawned.connect(_add_acid_pools)
		enemy.grenade_landed.connect(_on_grenade_landed)
	elif enemy is FinalBoss:
		enemy.lane_hazard_spawned.connect(_on_boss_lane_hazard)
	elif enemy is Miniboss and not enemy.is_optional():
		enemy.vent_triggered.connect(_on_warden_vent)
	if (
		enemy is Elite
		or enemy is Carrier
		or enemy is RangedUnit
		or enemy is Grenadier
		or enemy is Miniboss
		or enemy is FinalBoss
	):
		enemy.attack.hit_player.connect(apply_hit_to_player)
	else:
		enemy.connect(&"attacked_player", _on_enemy_attacked_player)
	if (
		enemy is Carrier
		or enemy is Miniboss
		or enemy is RangedUnit
		or enemy is FinalBoss
	):
		enemy.attack.resolved.connect(_on_enemy_telegraph_resolved.bind(weakref(enemy)))


func _leave_acid(source: WeakRef) -> void:
	var carrier := source.get_ref() as Carrier
	if carrier != null:
		_add_acid_pools([carrier.cell])


func _add_acid_pools(cells: Array[Vector2i]) -> void:
	for tile in cells:
		_place_or_refresh_acid(tile)
	if not cells.is_empty():
		_play_hazard_cue(&"acid_place")


func _place_or_refresh_acid(tile: Vector2i) -> void:
	for hazard: Hazard in hazard_field.hazards:
		if hazard is AcidPool and hazard.cells[0] == tile:
			hazard.remaining = maxi(hazard.remaining, CombatConfig.ACID_TURNS)
			return
	add_hazard(AcidPool.new(tile))


func _on_boss_lane_hazard(cells: Array[Vector2i]) -> void:
	_add_boss_hazard(cells, BossHazard.Kind.BOSS_LANE)


func _on_warden_vent(cells: Array[Vector2i]) -> void:
	_add_boss_hazard(cells, BossHazard.Kind.WARDEN_VENT)


func _add_boss_hazard(cells: Array[Vector2i], kind: BossHazard.Kind) -> void:
	if cells.is_empty():
		return
	for existing: Hazard in hazard_field.hazards.duplicate():
		if existing is BossHazard and existing.kind == kind:
			for tile in cells:
				existing.cells.erase(tile)
			if existing.cells.is_empty():
				hazard_field.hazards.erase(existing)
	var hazard := BossHazard.new(cells, kind, -1, true)
	add_hazard(hazard)


func _update_fear() -> void:
	if demonstration != null and not sanctification.is_sanctified(floor_index):
		demonstration.update_fear(not enemies.any(_is_normal))
		_demo_view.refresh(demonstration)


func _is_normal(enemy: DamageableEntity) -> bool:
	return _enemy_tiers[enemy] in [RewardConfig.Tier.NORMAL, RewardConfig.Tier.ELITE]


func _altar_cell() -> Vector2i:
	return floor_data.altar_room.get_center()


func _upgrade_table_cell() -> Vector2i:
	return floor_data.upgrade_table_room.get_center()


func _show_exit() -> void:
	var beacon := floor_index == LAST_FLOOR
	_elevator.texture = load(WorldConfig.BEACON_TEXTURE if beacon else WorldConfig.ELEVATOR_TEXTURE)
	var locked := beacon and not (is_boss_defeated or offer_accepted)
	_elevator.modulate = Color(0.45, 0.45, 0.55) if locked else Color.WHITE


## Returns true when pressing wait/interact right now would perform an interaction
## (plant the cross, open the upgrade table, light the beacon, open a chest, or toggle a door) rather than waiting.
func can_interact() -> bool:
	if turns.attacked_this_turn:
		return false
	return (
		_can_plant_cross()
		or _can_open_upgrade_table()
		or _can_light_beacon()
		or _can_open_chest()
		or _can_use_console()
		or _can_toggle_door()
	)


func _try_interact() -> bool:
	if turns.attacked_this_turn:
		return false
	return (
		_try_plant_cross()
		or _try_open_upgrade_table()
		or _try_light_beacon()
		or _try_open_chest()
		or _try_use_console()
		or _try_toggle_door()
	)


func _usable_console() -> SwitchHazard:
	if player == null or is_run_won or (health != null and not health.is_alive()):
		return null
	var machinery := switch_hazard()
	if machinery != null and machinery.can_use(player.cell, player.facing):
		return machinery
	return null


func _can_use_console() -> bool:
	return _usable_console() != null


## Switching the machinery on is a free action, like a door toggle, and makes a small noise.
func _try_use_console() -> bool:
	if not turns.is_waiting_for_player():
		return false
	var machinery := _usable_console()
	if machinery == null or not machinery.activate():
		return false
	hazard_field.changed.emit()
	noise_bus.emit_noise(machinery.console, CombatConfig.DOOR_TOGGLE_NOISE)
	var ok := turns.submit_action(TurnAction.interact({"console": machinery.console}))
	autosave()
	return ok


func _interactable_chest() -> TreasureChest:
	if player == null or is_run_won:
		return null
	if health != null and not health.is_alive():
		return null
	for chest in chests:
		if chest.can_open(player.cell, player.facing):
			return chest
	return null


func _can_open_chest() -> bool:
	return _interactable_chest() != null


func _try_open_chest() -> bool:
	if not turns.is_waiting_for_player():
		return false
	var chest := _interactable_chest()
	if chest == null or not chest.open():
		return false
	var amount := RewardConfig.CHEST_KILL_CURRENCY
	var gained := currency.add(amount)
	_chest_view.show_chests(chests)
	if gained:
		_attack_effects.show_currency_gain(chest.cell, amount)
	sound.play(&"chest_open")
	var ok := turns.submit_action(TurnAction.interact({"chest": chest.cell}))
	autosave()
	return ok


func _try_pickup_potion() -> bool:
	if has_potion or player == null or health == null or not health.is_alive():
		return false
	for index in potions.size():
		if potions[index].cell == player.cell:
			potions.remove_at(index)
			has_potion = true
			_potion_view.show_potions(potions)
			_potion_button.set_available(_can_drink_potion())
			return true
	return false


func _can_drink_potion() -> bool:
	if turns.attacked_this_turn:
		return false
	return (
		has_potion
		and player != null
		and health != null
		and health.is_alive()
		and not is_run_won
	)


func _try_drink_potion() -> bool:
	if not turns.is_waiting_for_player() or not _can_drink_potion():
		return false
	has_potion = false
	health.heal(CombatConfig.POTION_HEAL_HALF_HEARTS)
	_potion_button.set_available(false)
	sound.play(&"potion")
	var ok := turns.submit_action(TurnAction.interact({"potion": true}))
	autosave()
	return ok


func _can_toggle_door() -> bool:
	if floor_data == null or player == null or is_run_won:
		return false
	if health != null and not health.is_alive():
		return false
	var target := Facing.cell_front(player.cell, player.facing)
	var cell_type := floor_data.grid.get_cell(target)
	if cell_type != GridMapData.Cell.DOOR_OPEN and cell_type != GridMapData.Cell.DOOR_CLOSED:
		return false
	if floor_data.grid.is_door_sealed(target):
		return false
	return not _is_door_occupied(target)


func _is_door_occupied(cell: Vector2i) -> bool:
	if player != null and player.cell == cell:
		return true
	if floor_data != null and floor_data.grid.movement_blocker == cell:
		return true
	for enemy: DamageableEntity in enemies:
		if enemy.is_alive() and enemy.cell == cell:
			return true
	return false


func _on_door_broken(target: Vector2i) -> void:
	_floor_view.update_cell(target, GridMapData.Cell.DOOR_BROKEN)
	if not _restoring:
		sound.play(&"door_break")
	noise_bus.emit_noise(target, CombatConfig.DOOR_BREAK_NOISE)


func _on_crate_hit(_cell: Vector2i, remaining_half_points: int) -> void:
	_floor_view.refresh_cover()
	if remaining_half_points > 0 and not _restoring:
		sound.play(&"crate_hit")


## A broken crate shows the floor, puffs debris, plays its cue and rolls its fixed drop once.
func _on_crate_broken(cell: Vector2i) -> void:
	_floor_view.update_cell(cell, GridMapData.Cell.FLOOR)
	_floor_view.refresh_cover()
	if _restoring:
		return
	_attack_effects.add_child(DustEffect.new(cell))
	sound.play(&"crate_break")
	match CrateDrops.roll(run_seed, floor_index, cell):
		CrateDrops.Drop.POTION:
			potions.append(HealingPotion.new(cell))
			_potion_view.show_potions(potions)
		CrateDrops.Drop.CURRENCY:
			var amount := RewardConfig.CRATE_KILL_CURRENCY
			if currency.add(amount):
				_attack_effects.show_currency_gain(cell, amount)


func _try_toggle_door() -> bool:
	if not turns.is_waiting_for_player() or not _can_toggle_door():
		return false
	var target := Facing.cell_front(player.cell, player.facing)
	var next_type := (
		GridMapData.Cell.DOOR_CLOSED
		if floor_data.grid.get_cell(target) == GridMapData.Cell.DOOR_OPEN
		else GridMapData.Cell.DOOR_OPEN
	)
	floor_data.grid.set_cell(target, next_type)
	_floor_view.update_cell(target, next_type)
	sound.play(&"door_open" if next_type == GridMapData.Cell.DOOR_OPEN else &"door_close")
	noise_bus.emit_noise(target, CombatConfig.DOOR_TOGGLE_NOISE)
	var ok := turns.submit_action(
		TurnAction.interact({"door": target, "open": next_type == GridMapData.Cell.DOOR_OPEN})
	)
	autosave()
	return ok


func _reset_offer(state: Dictionary) -> void:
	offer_accepted = state.get("offer_accepted", false)
	offer_resolved = state.get("offer_resolved", false)
	_offering_boss = null
	_offer_popup.hide()


func _open_offer(boss: FinalBoss) -> void:
	_offering_boss = boss
	turns.paused = true
	_player_input.set_process_unhandled_input(false)
	_offer_popup.show()


func _resolve_offer(accepted: bool) -> void:
	offer_resolved = true
	offer_accepted = accepted
	var boss := _offering_boss
	_offering_boss = null
	boss.offer_on_sight = false
	boss.passive = accepted
	if not accepted:
		_seal_boss_doors()
		# Finish the interrupted wake turn without charging another player action.
		boss.take_turn(turns.get_turn())
	turns.paused = false
	_player_input.set_process_unhandled_input(true)
	_show_exit()
	_refresh()
	autosave()


func _seal_boss_doors() -> void:
	if floor_index != LAST_FLOOR or floor_data == null:
		return
	var room := BossSpawner.beacon_room(floor_data)
	var doors := BossSpawner.beacon_room_doors(floor_data)
	var sealed_any := false
	for door in doors:
		_vacate_boss_door(door, room, doors)
		if _is_door_occupied(door):
			continue
		if floor_data.grid.seal_door(door):
			_floor_view.update_cell(door, GridMapData.Cell.DOOR_CLOSED)
			sealed_any = true
	if sealed_any:
		_floor_view.refresh_cover()
		if not _restoring:
			sound.play(&"boss_door_seal")
		boss_doors_sealed.emit()


## Pushes any living enemy standing on a sealing boss doorway to the nearest free walkable
## tile (preferring outside the beacon room) and clears position-bound telegraphs so the
## door can seal immediately without leaving an enemy on a non-walkable tile.
func _vacate_boss_door(door: Vector2i, room: Rect2i, doors: Array[Vector2i]) -> void:
	for enemy: DamageableEntity in enemies:
		if not enemy.is_alive() or enemy.cell != door:
			continue
		var dest := _find_door_eviction_cell(door, room, doors, true)
		if dest == Vector2i(-1, -1):
			dest = _find_door_eviction_cell(door, room, doors, false)
		if dest == Vector2i(-1, -1):
			continue
		_clear_displaced_telegraph(enemy)
		enemy.cell = dest


func _find_door_eviction_cell(
	door: Vector2i, room: Rect2i, doors: Array[Vector2i], outside_only: bool
) -> Vector2i:
	var grid := floor_data.grid
	var queue: Array[Vector2i] = [door]
	var visited: Dictionary[Vector2i, bool] = {door: true}
	var head := 0
	while head < queue.size():
		var current := queue[head]
		head += 1
		for tile in grid.get_neighbors(current):
			if visited.has(tile) or not grid.is_walkable(tile):
				continue
			if outside_only and room.has_point(tile):
				continue
			visited[tile] = true
			if not doors.has(tile) and not _is_door_occupied(tile):
				return tile
			queue.append(tile)
	return Vector2i(-1, -1)


func _clear_displaced_telegraph(enemy: DamageableEntity) -> void:
	if enemy is RushCrawler:
		enemy.cancel_pause()
	elif enemy is Grenadier:
		enemy.cancel_grenade()
	elif enemy.get("attack") is TelegraphedAttack:
		(enemy.get("attack") as TelegraphedAttack).cancel()


func _unseal_boss_doors() -> void:
	if floor_data == null or floor_data.grid.sealed_doors.is_empty():
		return
	var unsealed_any := false
	for door: Vector2i in floor_data.grid.sealed_doors.keys():
		if not floor_data.grid.is_boss_door_sealed(door):
			continue
		if floor_data.grid.unseal_door(door):
			_floor_view.update_cell(door, GridMapData.Cell.DOOR_OPEN)
			unsealed_any = true
	if unsealed_any:
		_floor_view.refresh_cover()


## Live enemies plus placeholders at pending miniboss spawn cells so floor-start placement
## (demonstration demon, hazards, chests, potions, diagonal shooter) never shifts for a seed.
func _enemies_for_placement() -> Array[DamageableEntity]:
	var list: Array[DamageableEntity] = enemies.duplicate()
	for enc: MinibossEncounter in miniboss_encounters:
		if enc.state == MinibossEncounter.State.PENDING:
			list.append(DamageableEntity.new(enc.planned_cell, 1))
	return list


## Returns the active encounter of `kind`, or null if this floor has none.
func get_miniboss_encounter(kind: MinibossEncounter.Kind) -> MinibossEncounter:
	for enc: MinibossEncounter in miniboss_encounters:
		if enc.kind == kind:
			return enc
	return null


## True while a miniboss room's spawn fire telegraph is playing and waiting to finish.
func is_miniboss_telegraph_active() -> bool:
	return _telegraphing_encounter != null


## The cell where the currently telegraphing miniboss will appear, or (-1, -1).
func telegraphing_miniboss_cell() -> Vector2i:
	return _telegraph_spawn_cell


func _find_living_miniboss(kind: MinibossEncounter.Kind) -> Miniboss:
	for enemy in enemies:
		if not enemy is Miniboss or not enemy.is_alive():
			continue
		var mb := enemy as Miniboss
		if kind == MinibossEncounter.Kind.CURRENCY and mb.guards_currency:
			return mb
		if kind == MinibossEncounter.Kind.SECRET and mb.guards_secret:
			return mb
		if kind == MinibossEncounter.Kind.WARDEN and not mb.is_optional():
			return mb
	return null


func _restore_miniboss_encounters(state: Dictionary) -> void:
	for row: Dictionary in state.get("pending_minibosses", []):
		var kind_int := MinibossEncounter.kind_from_name(String(row.kind))
		if kind_int < 0:
			continue
		var kind := kind_int as MinibossEncounter.Kind
		var room := MinibossEncounter.room_for(kind, floor_data)
		miniboss_encounters.append(MinibossEncounter.new(
			kind,
			room,
			MinibossEncounter.room_doors(floor_data.grid, room),
			Vector2i(row.cell[0], row.cell[1]),
			MinibossEncounter.State.PENDING
		))
	for row: Dictionary in state.get("locked_minibosses", []):
		var kind_int := MinibossEncounter.kind_from_name(String(row.kind))
		if kind_int < 0:
			continue
		var kind := kind_int as MinibossEncounter.Kind
		var room := MinibossEncounter.room_for(kind, floor_data)
		var entrances: Array[Vector2i] = []
		for pair: Array in row.entrances:
			entrances.append(Vector2i(pair[0], pair[1]))
		var planned := (
			Vector2i(row.cell[0], row.cell[1]) if row.has("cell") else Vector2i(-1, -1)
		)
		var enc := MinibossEncounter.new(
			kind, room, entrances, planned, MinibossEncounter.State.LOCKED
		)
		miniboss_encounters.append(enc)
		if row.has("cell"):
			# Saved mid-telegraph: keep the room locked and finish spawning on load.
			var spawn_cell := _resolve_miniboss_spawn_cell(enc, planned)
			var guard := enc.make_miniboss(spawn_cell, floor_data.grid, player, telegraph_board)
			enc.enemy = guard
			_register_floor_enemy(guard, RewardConfig.Tier.MINIBOSS)
		else:
			enc.enemy = _find_living_miniboss(kind)


func _refresh_miniboss_markers() -> void:
	if floor_data == null:
		return
	var currency_enc := get_miniboss_encounter(MinibossEncounter.Kind.CURRENCY)
	var show_currency := (
		floor_data.currency_room.has_area()
		and not currency_reward_granted
		and (
			(currency_enc != null and currency_enc.state != MinibossEncounter.State.DEFEATED)
			or _find_living_miniboss(MinibossEncounter.Kind.CURRENCY) != null
		)
	)
	if show_currency:
		_currency_marker.position = WorldConfig.cell_center(floor_data.currency_door)
		_currency_marker.show()
	else:
		_currency_marker.hide()

	var secret_enc := get_miniboss_encounter(MinibossEncounter.Kind.SECRET)
	var show_secret := (
		floor_data.secret_room.has_area()
		and (
			(secret_enc != null and secret_enc.state != MinibossEncounter.State.DEFEATED)
			or _find_living_miniboss(MinibossEncounter.Kind.SECRET) != null
		)
	)
	if show_secret:
		_secret_marker.position = WorldConfig.cell_center(floor_data.secret_door)
		_secret_marker.show()
	else:
		_secret_marker.hide()


func _refresh_lock_skulls() -> void:
	if _floor_view == null or floor_data == null:
		return
	var skulls: Array[Vector2i] = []
	for enc: MinibossEncounter in miniboss_encounters:
		if enc.state in [MinibossEncounter.State.TELEGRAPHING, MinibossEncounter.State.LOCKED]:
			for tile: Vector2i in enc.hallway_skull_cells(floor_data.grid):
				if not skulls.has(tile):
					skulls.append(tile)
	_floor_view.set_lock_skulls(skulls)


func _check_miniboss_triggers(turn_finishing: bool) -> bool:
	if floor_data == null or player == null or health == null or not health.is_alive() or is_run_won:
		return false
	if _telegraphing_encounter != null:
		return false
	for enc: MinibossEncounter in miniboss_encounters:
		if enc.state == MinibossEncounter.State.PENDING and enc.room.has_point(player.cell):
			_begin_miniboss_encounter(enc, turn_finishing)
			return true
	return false


func _begin_miniboss_encounter(enc: MinibossEncounter, turn_finishing: bool) -> void:
	var doors := MinibossEncounter.room_doors(floor_data.grid, enc.room)
	var sealed: Array[Vector2i] = []
	for door: Vector2i in doors:
		_vacate_boss_door(door, enc.room, doors)
		if _is_door_occupied(door):
			continue
		if floor_data.grid.seal_door(door, GridMapData.SealKind.MINIBOSS):
			_floor_view.update_cell(door, GridMapData.Cell.DOOR_CLOSED)
			sealed.append(door)
	enc.entrances = sealed
	enc.state = MinibossEncounter.State.TELEGRAPHING
	_telegraphing_encounter = enc
	_telegraph_spawn_cell = Vector2i(-1, -1)
	_refresh_lock_skulls()
	_floor_view.refresh_cover()
	turns.paused = true
	_player_input.set_process_unhandled_input(false)
	if turn_finishing:
		_telegraph_waiting_for_turn_end = true
	else:
		_telegraph_waiting_for_turn_end = false
		_start_miniboss_telegraph()


func _start_miniboss_telegraph() -> void:
	if (
		_telegraphing_encounter == null
		or floor_data == null
		or health == null
		or not health.is_alive()
		or is_run_won
	):
		return
	var enc := _telegraphing_encounter
	_telegraph_spawn_cell = _resolve_miniboss_spawn_cell(enc, enc.planned_cell)
	_attack_effects.add_child(MinibossFireEffect.new(_telegraph_spawn_cell))
	if instant_miniboss_telegraph:
		finish_miniboss_telegraph()
	else:
		_start_miniboss_telegraph_tween()


func _start_miniboss_telegraph_tween() -> void:
	if _telegraph_tween != null and _telegraph_tween.is_valid():
		_telegraph_tween.kill()
	if not is_inside_tree() or _telegraphing_encounter == null:
		finish_miniboss_telegraph()
		return
	_telegraph_tween = create_tween()
	_telegraph_tween.tween_interval(MinibossFireEffect.DURATION)
	_telegraph_tween.tween_callback(finish_miniboss_telegraph)


## Finishes the active miniboss spawn telegraph: plays the burning cue, registers the miniboss,
## unlocks input and refreshes the scene. Safe to call directly in tests.
func finish_miniboss_telegraph() -> bool:
	if _telegraphing_encounter == null:
		return false
	if _telegraph_tween != null and _telegraph_tween.is_valid():
		_telegraph_tween.kill()
	_telegraph_tween = null
	var enc := _telegraphing_encounter
	var preferred := _telegraph_spawn_cell
	_telegraphing_encounter = null
	_telegraph_spawn_cell = Vector2i(-1, -1)
	_telegraph_waiting_for_turn_end = false
	if floor_data == null or health == null or not health.is_alive() or is_run_won:
		return false
	if not enc.room.has_point(preferred):
		preferred = enc.planned_cell
	var spawn_cell := _resolve_miniboss_spawn_cell(enc, preferred)
	if not _restoring:
		sound.play(&"miniboss_spawn")
	var guard := enc.make_miniboss(spawn_cell, floor_data.grid, player, telegraph_board)
	enc.enemy = guard
	enc.state = MinibossEncounter.State.LOCKED
	_register_floor_enemy(guard, RewardConfig.Tier.MINIBOSS)
	if (
		not _pause_menu.visible
		and not _offer_popup.visible
		and not _elevator_popup.visible
	):
		turns.paused = false
		if not _upgrade_screen.visible:
			_player_input.set_process_unhandled_input(true)
	_refresh_miniboss_markers()
	_refresh_lock_skulls()
	_refresh()
	if not _restoring and turns.is_waiting_for_player():
		autosave()
	return true


func _cancel_miniboss_telegraph() -> void:
	if _telegraph_tween != null and _telegraph_tween.is_valid():
		_telegraph_tween.kill()
	_telegraph_tween = null
	_telegraphing_encounter = null
	_telegraph_spawn_cell = Vector2i(-1, -1)
	_telegraph_waiting_for_turn_end = false


func _resolve_miniboss_spawn_cell(enc: MinibossEncounter, preferred: Vector2i) -> Vector2i:
	var occupied: Dictionary[Vector2i, bool] = {}
	if player != null:
		occupied[player.cell] = true
	for enemy: DamageableEntity in enemies:
		if enemy.is_alive():
			occupied[enemy.cell] = true
	return MinibossEncounter.choose_spawn_cell_or_fallback(
		enc.kind, enc.room, floor_data.grid, preferred, occupied
	)


func _complete_miniboss_encounter(kind: MinibossEncounter.Kind) -> void:
	var enc := get_miniboss_encounter(kind)
	if enc == null or enc.state == MinibossEncounter.State.DEFEATED:
		return
	enc.state = MinibossEncounter.State.DEFEATED
	enc.enemy = null
	var unsealed_any := false
	for door: Vector2i in enc.entrances:
		if not floor_data.grid.is_miniboss_door_sealed(door):
			continue
		if _is_door_locked_by_other_miniboss(door, enc):
			continue
		if floor_data.grid.unseal_door(door):
			_floor_view.update_cell(door, GridMapData.Cell.DOOR_OPEN)
			unsealed_any = true
	_refresh_lock_skulls()
	if unsealed_any:
		_floor_view.refresh_cover()


func _is_door_locked_by_other_miniboss(door: Vector2i, excluding: MinibossEncounter) -> bool:
	for other: MinibossEncounter in miniboss_encounters:
		if other == excluding:
			continue
		if other.state in [MinibossEncounter.State.TELEGRAPHING, MinibossEncounter.State.LOCKED]:
			if other.entrances.has(door):
				return true
	return false


func _can_light_beacon() -> bool:
	if floor_index != LAST_FLOOR or not (is_boss_defeated or offer_accepted) or is_run_won:
		return false
	var beacon := floor_data.elevator_cell
	return player.cell == beacon or Facing.cell_front(player.cell, player.facing) == beacon


func _try_light_beacon() -> bool:
	if not turns.is_waiting_for_player() or not _can_light_beacon():
		return false
	if not turns.submit_action(TurnAction.interact()):
		return false
	if not health.is_alive():
		return false
	is_run_won = true
	_player_input.set_ranged_aiming(false, true)
	_player_input.set_process_unhandled_input(false)
	_movement_range_view.clear()
	_clear_active_slot()
	var count := sanctification.sanctified_count()
	var kind := EndingRules.kind_for(count, offer_accepted)
	if _is_saving() and not _is_run_tuned():
		if kind == EndingRules.Kind.ANTICHRIST:
			save_slots.record_loss(active_slot)
		else:
			save_slots.record_win(active_slot, kind)
	_ending.open(kind, sanctification)
	sound.play(&"victory")
	run_won.emit(kind, count)
	_action_buttons.set_interact_available(can_interact())
	_potion_button.set_available(_can_drink_potion())
	return true


func _can_open_upgrade_table() -> bool:
	return (
		upgrade_table != null
		and upgrade_table.can_open(player.cell, player.facing, _upgrade_table_cell())
	)


func _try_open_upgrade_table() -> bool:
	if not turns.is_waiting_for_player() or not _can_open_upgrade_table():
		return false
	_player_input.set_process_unhandled_input(false)
	_upgrade_screen.open(upgrade_table, currency, _discovered_upgrades())
	return turns.submit_action(TurnAction.interact())


## Equips the cycle's front utility (or `preferred`, if owned), dropping any utility no longer owned.
func _sync_utility(preferred: StringName = &"") -> void:
	var kept: Array[StringName] = []
	for id: StringName in utility_cycle.order:
		if id == UtilityCycle.SHOVE or upgrades.level(id) > 0:
			kept.append(id)
	if kept.size() != utility_cycle.size():
		utility_cycle.restore(kept, utility_cycle.equipped())
	if preferred != &"":
		utility_cycle.select(preferred)
	_equip_utility(utility_cycle.equipped(), false)


## Equips `id`. A cycle keeps the shared slot cooldown; a purchase or new floor starts it fresh.
func _equip_utility(id: StringName, keep_cooldown: bool) -> void:
	if utility.ability == null or utility.ability.id != id:
		var ability := _make_utility(id)
		if keep_cooldown:
			utility.swap(ability)
		else:
			utility.equip(ability)
	_refresh_utility_next()


func _make_utility(id: StringName) -> UtilityAbility:
	match id:
		&"lunge":
			var lunge := LungeAbility.new(upgrades, turns, _on_move_step)
			lunge.lunged.connect(_on_lunged)
			return lunge
		&"freeze":
			return FreezeAbility.new()
	var shove := ShoveAbility.new(upgrades)
	shove.shoved.connect(_attack_effects.show_shove)
	shove.shoved.connect(_on_shoved)
	return shove


func _refresh_utility_next() -> void:
	if _action_buttons == null:
		return
	_action_buttons.set_utility_next(
		UtilityCycle.icon_path(utility_cycle.next()) if utility_cycle.size() > 1 else ""
	)


## The utility back button: equips the next owned utility. Free; never uses one or ends the turn.
func _on_utility_cycle_requested() -> void:
	if utility == null or utility_cycle.size() < 2 or not turns.is_waiting_for_player():
		return
	_equip_utility(utility_cycle.cycle(), true)
	autosave()


func _on_respecced() -> void:
	_sync_utility()
	# Saves cannot carry a Dash cooldown without the corresponding skill.
	turns.dash.cooldown = 0
	turns.dash.used_this_turn = false
	_refresh_upgrade_visuals()
	autosave()


func _on_upgrade_screen_closed() -> void:
	_mark_tuned_if_active()
	_refresh()
	_upgrade_table_view.show_table(_upgrade_table_cell(), upgrade_table.state)
	if health.is_alive():
		_player_input.set_process_unhandled_input(true)
	_action_buttons.set_interact_available(can_interact())
	# Purchases happen after the interact turn already saved, so save them now.
	autosave()


func _discovered_upgrades() -> Array:
	return save_slots.discovered_upgrades(active_slot) if _is_saving() else []


func _on_upgrades_purchased(basket: Array[StringName]) -> void:
	# Newly bought utilities join the purchase order; the last one bought is equipped.
	for id: StringName in basket:
		if UtilityCycle.PURCHASABLE.has(id):
			utility_cycle.add(id)
	_sync_utility()
	_mark_tuned_if_active()
	_refresh_upgrade_visuals()
	if _is_saving() and not _is_run_tuned() and not save_slots.record_purchase(active_slot, basket):
		push_warning("Could not persist upgrade discovery for slot %d" % active_slot)


func _refresh_upgrade_visuals() -> void:
	_knight.show_equipment(upgrades)
	_refresh_ranged_buttons()
	var melee_damage := upgrades.melee_damage()
	for pips: HealthPips in _enemy_pips.values():
		pips.set_melee_damage(melee_damage)


func _can_plant_cross() -> bool:
	return (
		sanctification != null
		and sanctification.can_plant(player.cell, player.facing, _altar_cell(), floor_index)
	)


## Returns false when the cross can't be planted, so wait/interact can try other targets or wait.
func _try_plant_cross() -> bool:
	if not turns.is_waiting_for_player() or not _can_plant_cross():
		return false
	sanctification.plant(floor_index)
	health.heal(Sanctification.heal_amount_half_hearts(health.max_half_hearts))
	_dust_normal_enemies()
	if demonstration != null:
		demonstration.sanctify(floor_data.grid)
		_demo_view.refresh(demonstration)
		_attack_effects.add_child(DustEffect.new(demonstration.cell))
	_altar.show_altar(_altar_cell(), true)
	sound.play(&"sanctify")
	music.sanctify()
	return turns.submit_action(TurnAction.interact())


## Removes normal enemies without killing them, so `died` never fires and no currency is
## paid. Higher tiers stay: the upgrade table needs its miniboss defeated.
func _dust_normal_enemies() -> void:
	for enemy: DamageableEntity in enemies.filter(_is_normal):
		turns.unregister_actor(enemy)
		currency.unwatch(enemy)
		if enemy is RangedUnit or enemy is Grenadier or enemy is Carrier or enemy is Elite:
			enemy.attack.cancel()
		elif enemy is RushCrawler:
			enemy.cancel_pause()
		_attack_effects.add_child(DustEffect.new(enemy.cell))
		_remove_enemy(enemy)


func _on_turn_started(_turn: int) -> void:
	_mark_tuned_if_active()
	if attacks != null and attacks.has_pending_charged_shot():
		_movement_range_view.show_charge_line(attacks.get_pending_charged_line_cells())
	else:
		_movement_range_view.clear()


func _on_move_step(entered_cell: Vector2i) -> bool:
	_try_pickup_potion()
	if floor_index < LAST_FLOOR and player.cell == floor_data.elevator_cell:
		return false
	hazard_field.resolve_player_step(player, enemies, apply_hit_to_player, health.is_alive)
	if not health.is_alive():
		return false
	if player.cell != entered_cell:
		_try_pickup_potion()
		return false
	return true


func _on_player_acted(action: TurnAction) -> void:
	_mark_tuned_if_active()
	var moved_onto_elevator := (
		action.type == TurnAction.Type.MOVE
		or (action.type == TurnAction.Type.UTILITY and bool(action.payload.get(&"moved", false)))
	)
	if (moved_onto_elevator and floor_index < LAST_FLOOR
			and player.cell == floor_data.elevator_cell):
		# The last AP still finishes the turn and refills before the choice.
		_unregister_enemies()
		if turns.action_points > 0:
			_open_elevator()
			autosave()
		else:
			turns.turn_ended.connect(_finish_elevator_step, CONNECT_ONE_SHOT)
		return
	if action.type == TurnAction.Type.MOVE or action.type == TurnAction.Type.UTILITY:
		_try_pickup_potion()
	_check_miniboss_triggers(turns.action_points == 0)
	# After the knight acts and before enemies do: spotters alert allies that see them.
	_player_cell_before_enemies = player.cell
	if turns.action_points == 0:
		AggroSpread.spread(enemies, floor_data.grid, player.cell)
	_control_hints.set_action_points(turns.action_points)
	_refresh()
	if action.consumes_turn and turns.action_points > 0:
		autosave()


func _finish_elevator_step(_turn: int) -> void:
	if health.is_alive() and player.cell == floor_data.elevator_cell:
		_open_elevator()
	elif health.is_alive():
		_restore_elevator_enemies()


func _try_open_elevator() -> bool:
	if floor_index >= LAST_FLOOR or player.cell != floor_data.elevator_cell:
		return false
	_unregister_enemies()
	_open_elevator()
	return true


func _open_elevator() -> void:
	turns.paused = true
	_player_input.set_process_unhandled_input(false)
	_elevator_popup.open(floor_index)
	_refresh()


func _restore_elevator_enemies() -> void:
	for enemy in enemies:
		if enemy.is_alive():
			turns.register_actor(enemy)


func _cancel_elevator() -> void:
	_restore_elevator_enemies()
	turns.paused = false
	_player_input.set_process_unhandled_input(true)
	_refresh()
	autosave()


func _confirm_elevator() -> void:
	turns.paused = false
	_player_input.set_process_unhandled_input(true)
	_descend()


func _descend() -> void:
	_mark_tuned_if_active()
	# Reopening the elevator on the knight's tile costs no AP to clear a pin.
	if turns.pinned:
		turns.pinned = false
		turns.action_points = CombatConfig.PLAYER_ACTION_POINTS
	floor_index += 1
	_enter_floor()
	sound.play(&"elevator")
	autosave()


func _on_turn_ended(_turn: int) -> void:
	_mark_tuned_if_active()
	var before_hazards := player.cell
	hazard_field.advance(player, enemies, apply_hit_to_player)
	if health.is_alive() and (player.cell != before_hazards or player.cell != _player_cell_before_enemies):
		_try_pickup_potion()
	if _telegraphing_encounter != null and _telegraph_waiting_for_turn_end:
		_telegraph_waiting_for_turn_end = false
		_start_miniboss_telegraph()
	elif health.is_alive():
		_check_miniboss_triggers(false)
	_wake_sound_played_this_turn = false
	_refresh()


## Saves every finished turn while the game is still running. On web, user:// writes reach
## IndexedDB only on a later frame, and a hidden tab stops running frames, so a save made only
## on focus loss can be lost on reload. Connected after every other turn_ended listener (see
## _connect_turn_autosave), so the save sees the utility cooldown already ticked down.
func _autosave_after_turn(_turn: int) -> void:
	autosave()


## Signals call listeners in connection order. Each floor's PlayerUtility connects to
## turn_ended when it is created, so the autosave reconnects after it to stay last.
func _connect_turn_autosave() -> void:
	if turns.turn_ended.is_connected(_autosave_after_turn):
		turns.turn_ended.disconnect(_autosave_after_turn)
	turns.turn_ended.connect(_autosave_after_turn)


func _on_enemy_attacked_player(
	_enemy: DamageableEntity,
	damage_half_hearts: int,
	from_cell: Vector2i,
	_from_direction: Facing.Dir
) -> void:
	apply_hit_to_player(damage_half_hearts, from_cell)


func _on_player_died() -> void:
	_cancel_miniboss_telegraph()
	_offer_popup.hide()
	_offering_boss = null
	# The knight usually dies mid-turn. Leaving the turn order also stops the enemies
	# that haven't acted yet this turn.
	_unregister_enemies()
	_player_input.set_ranged_aiming(false, true)
	_player_input.set_process_unhandled_input(false)
	_movement_range_view.clear()
	_knight.set_charge_muzzle(false)
	_potion_button.set_available(false)
	# A shake from an earlier hit this turn must not keep moving the camera behind game over.
	_camera.stop()
	_clear_active_slot()
	var streak_broken := _death_breaks_streak()
	if _is_saving() and not _is_run_tuned():
		# Only show the explosion when the reset actually reached disk; a failed write
		# leaves the saved streak intact, so the station hasn't been lost.
		var loss_saved := save_slots.record_loss(active_slot)
		streak_broken = streak_broken and loss_saved
	_game_over.show_game_over(streak_broken)


## True when this death resets a win streak above 0: a saving, non-challenge run
## with no Shepherd shield to absorb the loss. Read before record_loss changes it.
func _death_breaks_streak() -> bool:
	if not _is_saving() or save_slots.is_challenge or _is_run_tuned():
		return false
	return save_slots.win_streak(active_slot) > 0 and not save_slots.has_shield(active_slot)


func _unregister_enemies() -> void:
	for enemy in enemies:
		turns.unregister_actor(enemy)


func _on_melee_resolved(
	cells: Array[Vector2i],
	hit_targets: Array[DamageableEntity],
	_damage: int
) -> void:
	_attack_effects.show_melee(cells)
	sound.play(&"melee")
	for target in hit_targets:
		_flash_hit_target(target)


func _on_charged_shot_committed(line: Array[Vector2i]) -> void:
	_movement_range_view.show_charge_line(line)
	_control_hints.clear_tap_target()
	_refresh_charge_muzzle()


func _should_defer_turn_end() -> bool:
	return (
		is_inside_tree()
		and attacks != null
		and attacks.has_pending_charged_shot()
		and health != null
		and health.is_alive()
		and not _offer_popup.visible
		and not _elevator_popup.visible
	)


func _on_turn_end_deferred(_turn: int) -> void:
	_refresh()
	_cancel_charged_shot_tween()
	var tree := get_tree()
	if tree != null:
		tree.process_frame.connect(_start_charged_shot_hold_tween, CONNECT_ONE_SHOT)
	else:
		_flush_deferred_charged_shot()


func _start_charged_shot_hold_tween() -> void:
	if not is_inside_tree() or turns == null or not turns.has_pending_turn_end():
		return
	_charged_shot_tween = create_tween()
	_charged_shot_tween.tween_interval(CHARGED_LINE_HOLD_SECONDS)
	_charged_shot_tween.tween_callback(_flush_deferred_charged_shot)


func _flush_deferred_charged_shot() -> void:
	_cancel_charged_shot_tween()
	if turns != null and turns.has_pending_turn_end():
		turns.finish_turn()


func _cancel_charged_shot_tween() -> void:
	var tree := get_tree()
	if tree != null and tree.process_frame.is_connected(_start_charged_shot_hold_tween):
		tree.process_frame.disconnect(_start_charged_shot_hold_tween)
	if _charged_shot_tween != null and _charged_shot_tween.is_valid():
		_charged_shot_tween.kill()
	_charged_shot_tween = null


func _on_charged_shot_released() -> void:
	_charged_shot_pending = true
	haptics.pulse(FeedbackConfig.CHARGED_RELEASE_PULSE_MS)


func _on_ranged_resolved(
	path: Array[Vector2i],
	stop_cell: Vector2i,
	stop_reason: PlayerAttacks.RangedStop,
	hit_target: DamageableEntity,
	_damage: int
) -> void:
	_attack_effects.show_ranged(
		attacks.last_ranged_origin, attacks.last_ranged_facing, path, stop_cell, stop_reason, hit_target
	)
	var cue := &"charge_release" if _charged_shot_pending else &"shot"
	_charged_shot_pending = false
	sound.play(cue)
	_refresh_charge_muzzle()


func _on_shoved(_origin: Vector2i, _destination: Vector2i) -> void:
	sound.play(&"shove")


func _on_lunged(
	origin: Vector2i,
	destination: Vector2i,
	hit_target: DamageableEntity,
	hit_cell: Vector2i,
	_damage: int
) -> void:
	if destination != origin:
		_attack_effects.show_dash(origin, destination)
	if hit_target != null:
		_attack_effects.show_melee([hit_cell])
		_flash_hit_target(hit_target)
		sound.play(&"melee")


func _on_player_damaged(amount: int) -> void:
	damage_taken += amount
	sound.play(&"hazard_hit" if hazard_field.active_hazard != null else &"player_hit")


func _on_player_died_sound() -> void:
	sound.play(&"game_over")


func _on_enemy_damaged(_amount: int, _remaining_hp: int) -> void:
	_mark_tuned_if_active()
	sound.play(&"enemy_hit")


func _on_enemy_died() -> void:
	_mark_tuned_if_active()
	enemies_killed += 1
	sound.play(&"enemy_death")


func _on_warning_added(_id: int, _cells: Array[Vector2i]) -> void:
	if not _restoring:
		sound.play(&"warning")


func _on_enemy_woke_up(_enemy: Variant = null) -> void:
	if _restoring or _wake_sound_played_this_turn:
		return
	_wake_sound_played_this_turn = true
	sound.play(&"enemy_wake")


func _play_hazard_cue(cue: StringName) -> void:
	if not _restoring:
		sound.play(cue)


func _on_hazard_phase_entered(phase: Hazard.Phase) -> void:
	if _restoring:
		return
	if phase == Hazard.Phase.WARN:
		sound.play(&"hazard_warn")
	elif phase == Hazard.Phase.ON:
		sound.play(&"hazard_on")


func _on_grenade_landed(grenade_type: Grenadier.Type, cells: Array[Vector2i]) -> void:
	_attack_effects.show_grenade(grenade_type, cells)
	sound.play(&"grenade_blast")
	if grenade_type != Grenadier.Type.ACID:
		_damage_crates_from_grenade(cells)


func _on_enemy_telegraph_resolved(_hit: bool, source: WeakRef) -> void:
	var enemy := source.get_ref() as DamageableEntity
	if enemy == null or floor_data == null:
		return
	var attack: TelegraphedAttack = enemy.get(&"attack")
	if attack == null:
		return
	var cells := attack.last_cells()
	var half_points := CombatConfig.enemy_crate_damage_half_points(attack.last_damage())
	if cells.is_empty() or half_points <= 0:
		return
	if enemy is Carrier or enemy is Miniboss:
		_damage_crates_in_cells(cells, half_points)
	elif enemy is FinalBoss:
		if (enemy as FinalBoss).is_lane_warning():
			_damage_crate_along_shot(
				enemy, attack.last_origin(), cells, CombatConfig.BOSS_LANE_RANGE, half_points
			)
		else:
			_damage_crates_in_cells(cells, half_points)
	elif enemy is DiagonalShooter:
		_damage_crate_along_shot(
			enemy, attack.last_origin(), cells, CombatConfig.DIAGONAL_SHOOTER_RANGE, half_points
		)
	elif enemy is RangedUnit:
		_damage_crate_along_shot(
			enemy, attack.last_origin(), cells, CombatConfig.RANGED_UNIT_RANGE, half_points
		)


func _damage_crates_in_cells(cells: Array[Vector2i], half_points: int) -> void:
	var seen: Dictionary[Vector2i, bool] = {}
	for cell in cells:
		if seen.has(cell):
			continue
		seen[cell] = true
		floor_data.grid.damage_crate(cell, half_points)


func _damage_crate_along_shot(
	shooter: DamageableEntity,
	origin: Vector2i,
	cells: Array[Vector2i],
	max_range: int,
	half_points: int
) -> void:
	var grid := floor_data.grid
	var step := (cells[0] - origin).sign()
	if step == Vector2i.ZERO:
		return
	var diagonal := step.x != 0 and step.y != 0
	var at := origin
	for next in cells:
		if diagonal and _is_diagonal_squeeze(grid, at, next):
			return
		if grid.cover.get(next) == GridMapData.Cover.CRATE:
			grid.damage_crate(next, half_points)
			return
		if not grid.is_open(next):
			return
		if shooter is DiagonalShooter and _other_enemy_at(next, shooter):
			return
		at = next
	var beyond := at + step
	var distance := maxi(absi(beyond.x - origin.x), absi(beyond.y - origin.y))
	if distance > max_range:
		return
	if diagonal and _is_diagonal_squeeze(grid, at, beyond):
		return
	grid.damage_crate(beyond, half_points)


func _damage_crates_from_grenade(cells: Array[Vector2i]) -> void:
	if floor_data == null:
		return
	var targets: Dictionary[Vector2i, bool] = {}
	for cell in cells:
		targets[cell] = true
		for neighbor in floor_data.grid.get_neighbors(cell):
			targets[neighbor] = true
	var half_points := CombatConfig.enemy_crate_damage_half_points(
		CombatConfig.GRENADIER_DAMAGE_HALF_HEARTS
	)
	for cell: Vector2i in targets:
		floor_data.grid.damage_crate(cell, half_points)


static func _is_diagonal_squeeze(grid: GridMapData, from: Vector2i, to: Vector2i) -> bool:
	return not grid.is_open(Vector2i(to.x, from.y)) and not grid.is_open(Vector2i(from.x, to.y))


func _other_enemy_at(cell: Vector2i, shooter: DamageableEntity) -> bool:
	if player != null and cell == player.cell:
		return false
	for other in enemies:
		if other != shooter and other.is_alive() and other.cell == cell:
			return true
	return false


func _on_upgrade_bought(_basket: Array[StringName]) -> void:
	sound.play(&"upgrade_bought")


func _on_noise_emitted(cell: Vector2i, loudness: int) -> void:
	_noise_effects.add_child(NoiseBubble.new(cell, loudness))


func _clear_noise_effects() -> void:
	for i in range(_noise_effects.get_child_count() - 1, -1, -1):
		_noise_effects.get_child(i).free()


func _flash_hit_target(target: DamageableEntity) -> void:
	if target == null or not target.is_alive():
		return
	var view: Sprite2D = _enemy_views.get(target)
	if view != null and view.has_method(&"flash_hit"):
		view.call(&"flash_hit")


func _remove_dead_enemies() -> void:
	for enemy: DamageableEntity in enemies.duplicate():
		if not enemy.is_alive():
			_remove_enemy(enemy)


func _on_miniboss_died() -> void:
	is_miniboss_defeated = true
	_complete_miniboss_encounter(MinibossEncounter.Kind.WARDEN)
	if upgrade_table != null:
		upgrade_table.unlock()
		_upgrade_table_view.show_table(_upgrade_table_cell(), upgrade_table.state)
	_action_buttons.set_interact_available(can_interact())
	_big_kill_shake()
	miniboss_defeated.emit()


func _on_boss_died() -> void:
	is_boss_defeated = true
	if _offering_boss != null:
		_offering_boss = null
		_offer_popup.hide()
		turns.paused = false
		_player_input.set_process_unhandled_input(true)
	_unseal_boss_doors()
	_show_exit()
	_action_buttons.set_interact_available(can_interact())
	_big_kill_shake()
	sound.play(&"boss_defeated")
	boss_defeated.emit()


## Drops an enemy from the floor's list, the knight's targets and the screen.
func _remove_enemy(enemy: DamageableEntity) -> void:
	if enemy.has_signal(&"woke_up") and enemy.is_connected(&"woke_up", _on_enemy_woke_up):
		enemy.disconnect(&"woke_up", _on_enemy_woke_up)
	enemies.erase(enemy)
	_enemy_tiers.erase(enemy)
	_enemy_pips.erase(enemy)
	_enemy_wake_markers.erase(enemy)
	_update_fear()
	attacks.remove_target(enemy)
	noise_bus.unregister_listener(enemy)
	var view: Sprite2D = _enemy_views.get(enemy)
	if view != null:
		_enemy_views.erase(enemy)
		view.free()


func _refresh_music() -> void:
	var combat := false
	var choir := false
	if not is_miniboss_defeated and floor_data != null and floor_data.upgrade_table_room.has_point(player.cell):
		choir = true
	for enemy in enemies:
		if not enemy.is_alive():
			continue
		if enemy.get(&"awake") == true:
			combat = true
		if enemy is Miniboss and not enemy.is_optional():
			choir = choir or floor_data.upgrade_table_room.has_point(player.cell)
		elif enemy is FinalBoss:
			choir = choir or BossSpawner.beacon_room(floor_data).has_point(player.cell)
	music.update_layers(combat, choir, streak_difficulty)


func _refresh_action_points() -> void:
	var pip_count := maxi(CombatConfig.PLAYER_ACTION_POINTS, turns.action_points)
	while _points.get_child_count() < pip_count:
		var pip := TextureRect.new()
		pip.texture = load("res://assets/placeholder/action_point_placeholder.svg")
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_points.add_child(pip)
		if _points.get_child_count() == 2:
			var slash := ColorRect.new()
			slash.name = "Slash"
			slash.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slash.color = Color.WHITE
			pip.add_child(slash)
			slash.set_anchor(SIDE_LEFT, 0.45)
			slash.set_anchor(SIDE_RIGHT, 0.55)
			slash.set_anchor(SIDE_BOTTOM, 1.0)
			slash.pivot_offset_ratio = Vector2(0.5, 0.5)
			slash.rotation_degrees = 40
	for i in _points.get_child_count():
		var pip := _points.get_child(i) as Control
		pip.visible = i < pip_count
		pip.modulate = Color.WHITE if i < turns.action_points else Color(1, 1, 1, 0.3)
		if i == 1:
			var snared := turns.pinned and turns.action_points == 1
			pip.get_node("Slash").visible = snared
			if snared:
				pip.modulate = KnightView.SNARE_COLOR
	_knight.snare.visible = turns.pinned


func _refresh() -> void:
	_refresh_tap_own_tile()
	_refresh_music()
	_refresh_tuned_badge()
	_refresh_action_points()
	_knight.show_player(player)
	for enemy: DamageableEntity in _enemy_views:
		var view := _enemy_views[enemy]
		var frost := view.get_node_or_null("Frost") as Sprite2D
		if enemy.frozen_turns > 0 and frost == null:
			frost = Sprite2D.new()
			frost.name = &"Frost"
			frost.texture = preload(FreezeAbility.ICON)
			frost.scale = Vector2.ONE * WorldConfig.TILE_SIZE / frost.texture.get_width()
			frost.modulate = Color(1.4, 2.5, 3.0, 0.65)
			view.add_child(frost)
		if frost != null:
			frost.visible = enemy.frozen_turns > 0
		if view is DemonView:
			(view as DemonView).show_demon(enemy as BasicDemon)
		elif view is RangedView:
			view.show_unit(enemy as RangedUnit)
		elif view is GrenadierView:
			(view as GrenadierView).show_unit(enemy as Grenadier)
		elif view is SwarmView:
			(view as SwarmView).show_unit(enemy as SwarmUnit)
		elif view is RushView:
			(view as RushView).show_crawler(enemy as RushCrawler)
		elif view is MinibossView:
			(view as MinibossView).show_miniboss(enemy as Miniboss)
		elif view is BossView:
			(view as BossView).show_boss(enemy as FinalBoss)
	for enemy: DamageableEntity in _enemy_pips:
		var pips := _enemy_pips[enemy]
		if not pips.is_seen() and _is_enemy_seen(enemy):
			pips.mark_seen()
	for marker: WakeMarker in _enemy_wake_markers.values():
		marker.sync_orientation()
	_action_buttons.set_interact_available(can_interact())
	_refresh_ranged_buttons()
	_potion_button.set_available(_can_drink_potion())
	_control_hints.set_enemy_adjacent(_awake_enemy_adjacent())
	_control_hints.set_enemy_in_cone(_enemy_in_ranged_cone())
	_debug_overlay.show_state(run_seed, turns.get_turn(), player.facing, electric_floor_count())
	_refresh_movement_ranges()
	_refresh_charge_muzzle()


func _on_ranged_aiming_changed(active: bool) -> void:
	_action_buttons.set_ranged_aiming(active)
	_refresh_movement_ranges()
	_refresh_charge_muzzle()


## Tapping the knight's own tile opens the elevator when standing on it; otherwise turns the knight.
func _refresh_tap_own_tile() -> void:
	_gestures.tap_own_tile = (
		floor_index < LAST_FLOOR
		and player.cell == floor_data.elevator_cell
	)


func _on_charged_mode_changed(_active: bool) -> void:
	_refresh_ranged_buttons()
	_refresh_movement_ranges()
	_refresh_charge_muzzle()


func _refresh_ranged_buttons() -> void:
	if _action_buttons == null:
		return
	var owned := upgrades != null and upgrades.level(&"charged_shot") > 0
	if not owned and _player_input.charged_mode:
		_player_input.set_charged_mode(false)
	_action_buttons.set_charged_shot_owned(owned)
	_action_buttons.set_charged_mode(_player_input.charged_mode)


func _refresh_charge_muzzle() -> void:
	if _knight == null:
		return
	var active := (
		health != null
		and health.is_alive()
		and not is_run_won
		and (
			_player_input.is_charged_aiming()
			or (attacks != null and attacks.has_pending_charged_shot())
		)
	)
	_knight.set_charge_muzzle(active)


func _on_ranged_aiming_toggled(_active: bool) -> void:
	if not _restoring and not _player_input.charged_mode:
		sound.play(&"aim_toggle")


func _refresh_movement_ranges() -> void:
	var can_show := (
		movement != null
		and health != null
		and health.is_alive()
		and not is_run_won
		and not _elevator_popup.visible
		and not _offer_popup.visible
		and _telegraphing_encounter == null
	)
	if can_show and attacks != null and attacks.has_pending_charged_shot():
		_movement_range_view.show_charge_line(attacks.get_pending_charged_line_cells())
		_control_hints.clear_tap_target()
	elif can_show and turns.action_points > 0:
		if _player_input.ranged_aiming and attacks != null:
			if _player_input.is_charged_aiming():
				_movement_range_view.show_charge_line(attacks.get_charged_cone_cells())
			else:
				_movement_range_view.show_aim_cone(attacks.get_ranged_cone_cells())
			_control_hints.clear_tap_target()
		else:
			var ranges := movement.reachable_cells()
			_movement_range_view.show_ranges(ranges["short_move"], ranges["dash"])
			_point_tap_hint(ranges["short_move"])
	else:
		_movement_range_view.clear()
		_control_hints.clear_tap_target()


## Aims the tap-move hint at a highlighted short-move tile: the one in front if it is
## highlighted, else the first. Hides it when there is none.
func _point_tap_hint(short_move: Array[Vector2i]) -> void:
	if short_move.is_empty():
		_control_hints.clear_tap_target()
		return
	var target := Facing.cell_front(player.cell, player.facing)
	if not short_move.has(target):
		target = short_move[0]
	_control_hints.show_tap_target(tap_hint_offset(target))


## Screen offset of a cell's center from the knight's, which the camera keeps centered.
func tap_hint_offset(cell: Vector2i) -> Vector2:
	return Vector2(cell - player.cell) * WorldConfig.TILE_SIZE * _world.scale * _camera.zoom


func _is_enemy_seen(enemy: DamageableEntity) -> bool:
	return (
		enemy.get(&"awake") == true
		or BasicDemon.has_line_of_sight(floor_data.grid, enemy.cell, player.cell)
	)


## Whether an awake enemy stands on a cell next to the knight (not diagonal).
func _awake_enemy_adjacent() -> bool:
	for enemy: DamageableEntity in enemies:
		var gap: Vector2i = (enemy.cell - player.cell).abs()
		if gap.x + gap.y == 1 and enemy.get(&"awake") == true and enemy.is_alive():
			return true
	return false


func _enemy_in_ranged_cone() -> bool:
	if attacks == null:
		return false
	var cone := attacks.get_ranged_cone_cells()
	for enemy: DamageableEntity in enemies:
		if enemy.is_alive() and cone.has(enemy.cell):
			return true
	return false
