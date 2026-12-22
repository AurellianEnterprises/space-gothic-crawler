class_name WorldConfig
extends RefCounted
## The one place for how big the dungeon is drawn, and with which art.

## Side of a tile, and of the knight sprite, in art pixels.
const TILE_SIZE := 24

## Viewport units per art pixel. Keep it whole so the pixels stay even.
## 24 x 5 = 120 units per tile, so 9 tiles fit across the 1080-unit portrait width.
const PIXEL_SCALE := 5

## One row of tiles, in the order of GridMapData.Cell.
const TILES_TEXTURE := "res://assets/placeholder/tiles_placeholder.svg"
## One row of biomechanical wall-corruption overlay tiles (light, medium, heavy).
const CORRUPTION_TEXTURE := "res://assets/placeholder/tile_corruption_placeholder.svg"
const ELEVATOR_TEXTURE := "res://assets/placeholder/elevator_placeholder.svg"
const BEACON_TEXTURE := "res://assets/placeholder/beacon_placeholder.svg"
const AID_TEXTURE := "res://assets/placeholder/ending_aid_placeholder.svg"
const SHEPHERD_TEXTURE := "res://assets/placeholder/ending_shepherd_placeholder.svg"
## Three frames (false all-clear, corrupting hull, biomechanical hellscape), each TILE_SIZE wide.
const ANTICHRIST_TEXTURE := "res://assets/placeholder/ending_antichrist_placeholder.svg"
const ALTAR_TEXTURE := "res://assets/placeholder/altar_placeholder.svg"
const ALTAR_SANCTIFIED_TEXTURE := "res://assets/placeholder/altar_sanctified_placeholder.svg"
const UPGRADE_TABLE_LOCKED_TEXTURE := "res://assets/placeholder/upgrade_table_placeholder.svg"
const UPGRADE_TABLE_OPEN_TEXTURE := "res://assets/placeholder/upgrade_table_open_placeholder.svg"
const UPGRADE_TABLE_USED_TEXTURE := "res://assets/placeholder/upgrade_table_used_placeholder.svg"
const CHEST_CLOSED_TEXTURE := "res://assets/placeholder/chest_closed_placeholder.svg"
const CHEST_OPEN_TEXTURE := "res://assets/placeholder/chest_open_placeholder.svg"
const POTION_TEXTURE := "res://assets/placeholder/potion_placeholder.svg"
const DUST_TEXTURE := "res://assets/placeholder/fx_dust_placeholder.svg"
const DANGER_TEXTURE := "res://assets/placeholder/telegraph_danger_placeholder.svg"

## Drawn facing north.
const KNIGHT_TEXTURE := "res://assets/placeholder/knight_placeholder.svg"

## Drawn facing north.
const BASIC_DEMON_TEXTURE := "res://assets/placeholder/basic_demon_placeholder.svg"
const RANGED_UNIT_TEXTURE := "res://assets/placeholder/enemy_ranged_placeholder.svg"
const DIAGONAL_SHOOTER_TEXTURE := "res://assets/placeholder/enemy_diagonal_placeholder.svg"
const DIAGONAL_DANGER_TEXTURE := "res://assets/placeholder/telegraph_diagonal_placeholder.svg"
const GRENADIER_ELECTRIC_TEXTURE := "res://assets/placeholder/enemy_grenadier_electric_placeholder.svg"
const GRENADIER_FIRE_TEXTURE := "res://assets/placeholder/enemy_grenadier_fire_placeholder.svg"
const GRENADIER_VACUUM_TEXTURE := "res://assets/placeholder/enemy_grenadier_vacuum_placeholder.svg"
const GRENADIER_ACID_TEXTURE := "res://assets/placeholder/enemy_grenadier_acid_placeholder.svg"
const SWARM_UNIT_TEXTURE := "res://assets/placeholder/enemy_swarm_placeholder.svg"
const RUSH_CRAWLER_TEXTURE := "res://assets/placeholder/enemy_rush_placeholder.svg"
const RUSH_CRAWLER_CROUCH_TEXTURE := "res://assets/placeholder/enemy_rush_crouch_placeholder.svg"
const MINIBOSS_TEXTURE := "res://assets/placeholder/enemy_miniboss_placeholder.svg"
const BOSS_TEXTURE := "res://assets/placeholder/enemy_boss_placeholder.svg"

const HEART_FULL_TEXTURE := "res://assets/placeholder/heart_full_placeholder.svg"
const HEART_HALF_TEXTURE := "res://assets/placeholder/heart_half_placeholder.svg"
const HEART_EMPTY_TEXTURE := "res://assets/placeholder/heart_empty_placeholder.svg"
const CURRENCY_ICON_TEXTURE := "res://assets/placeholder/hud_currency_placeholder.svg"
const GAME_OVER_TEXTURE := "res://assets/placeholder/game_over_placeholder.svg"
## Three frames (hull breach, burst, wreckage), each TILE_SIZE wide, for a streak break.
const STATION_EXPLOSION_TEXTURE := "res://assets/placeholder/station_explosion_placeholder.svg"
const RESTART_TEXTURE := "res://assets/placeholder/button_restart_placeholder.svg"
const BUTTON_SHARE_TEXTURE := "res://assets/placeholder/button_share_placeholder.svg"
const BUTTON_PLUS_TEXTURE := "res://assets/placeholder/button_plus_placeholder.svg"
const BUTTON_MINUS_TEXTURE := "res://assets/placeholder/button_minus_placeholder.svg"
const BUTTON_CONFIRM_TEXTURE := "res://assets/placeholder/button_confirm_placeholder.svg"
const BUTTON_CLOSE_TEXTURE := "res://assets/placeholder/button_close_placeholder.svg"
const BUTTON_TREE_TEXTURE := "res://assets/placeholder/button_tree_placeholder.svg"
const BUTTON_LIST_TEXTURE := "res://assets/placeholder/button_list_placeholder.svg"
const BUTTON_MUSIC_ON_TEXTURE := "res://assets/placeholder/button_music_on_placeholder.svg"
const BUTTON_MUSIC_OFF_TEXTURE := "res://assets/placeholder/button_music_off_placeholder.svg"
const BUTTON_SOUND_ON_TEXTURE := "res://assets/placeholder/button_sound_on_placeholder.svg"
const BUTTON_SOUND_OFF_TEXTURE := "res://assets/placeholder/button_sound_off_placeholder.svg"
const BUTTON_VIBRATION_ON_TEXTURE := "res://assets/placeholder/button_vibration_on_placeholder.svg"
const BUTTON_VIBRATION_OFF_TEXTURE := "res://assets/placeholder/button_vibration_off_placeholder.svg"
const BUTTON_SHAKE_ON_TEXTURE := "res://assets/placeholder/button_shake_on_placeholder.svg"
const BUTTON_SHAKE_OFF_TEXTURE := "res://assets/placeholder/button_shake_off_placeholder.svg"
const BUTTON_POTION_TEXTURE := "res://assets/placeholder/button_potion_placeholder.svg"


## Center of a grid cell in art pixels, relative to the floor's top-left corner.
static func cell_center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * TILE_SIZE
