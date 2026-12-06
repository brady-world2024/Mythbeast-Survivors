extends Resource
## Content and timing for one survival level. Run state stays in the arena.

const EliteEncounterDefinition = preload("res://data/definitions/elite_encounter_definition.gd")
const EventPool = preload("res://data/definitions/event_pool.gd")
const HazardDefinition = preload("res://data/definitions/hazard_definition.gd")
const WaveDefinition = preload("res://data/definitions/wave_definition.gd")

@export var id: StringName
@export var world_id: StringName
@export var display_name: String
@export var environment_scene: PackedScene
@export var music_mood: StringName = &"grove"
@export var arena_bounds := Rect2(-205, -145, 410, 507)
@export var player_start := Vector2(0, 25)
@export_range(1.0, 900.0, 0.1) var survival_duration: float = 180.0
@export var waves: Array[WaveDefinition] = []
@export var elite_encounters: Array[EliteEncounterDefinition] = []
@export_range(0, 5) var max_active_elites := 1
@export var hazards: Array[HazardDefinition] = []
@export var event_pool: EventPool
@export var boss_scene: PackedScene
@export_range(0.0, 10.0, 0.1) var boss_intro_duration: float = 2.4
@export_range(40.0, 400.0, 1.0) var minimum_spawn_distance: float = 135.0


func is_playable() -> bool:
	return not id.is_empty() and not world_id.is_empty() and not display_name.is_empty() \
		and environment_scene != null and environment_scene.can_instantiate() \
		and boss_scene != null and boss_scene.can_instantiate() \
		and is_finite(survival_duration) and survival_duration > 0.0 and wave_index_at(0.0) >= 0


func wave_index_at(elapsed: float) -> int:
	if elapsed < 0.0 or elapsed >= survival_duration:
		return -1
	for index in waves.size():
		var wave := waves[index]
		if wave != null and elapsed >= wave.start_time and elapsed < wave.end_time:
			return index
	return -1


func wave_at(elapsed: float) -> WaveDefinition:
	var index := wave_index_at(elapsed)
	return waves[index] if index >= 0 else null
