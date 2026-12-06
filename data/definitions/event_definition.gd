extends Resource
## Immutable catalog entry for a discovery. The director owns the spawned instance.

const SHRINE := &"mystic_shrine"
const ALTAR := &"risk_altar"
const CACHE := &"hidden_cache"
const SPIRIT := &"wandering_spirit"
const KINDS := [SHRINE, ALTAR, CACHE, SPIRIT]

@export var id: StringName
@export var kind: StringName
@export var display_name: String
@export var world_scene: PackedScene
@export var allowed_stages: Array[StringName] = []
@export_range(1.0, 120.0) var lifetime := 25.0
@export_range(20.0, 160.0) var interaction_radius := 60.0
@export_range(20.0, 360.0) var discovery_radius := 160.0
@export_range(1, 4) var per_run_limit := 1
@export_range(0.0, 150.0) var minimum_time_left := 0.0


func is_eligible(stage: StringName) -> bool:
	return not id.is_empty() and kind in KINDS and not display_name.is_empty() \
		and world_scene != null and world_scene.can_instantiate() \
		and (allowed_stages.is_empty() or stage in allowed_stages) \
		and is_finite(lifetime) and lifetime > 0.0 and is_finite(interaction_radius) and interaction_radius > 0.0 \
		and is_finite(discovery_radius) and discovery_radius >= interaction_radius \
		and is_finite(minimum_time_left) and minimum_time_left >= 0.0 and per_run_limit > 0
