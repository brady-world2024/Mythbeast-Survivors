extends Resource
## An authored group of timed environmental hazards.

@export var hazard_scene: PackedScene
## Positions within the usable rectangle after accounting for the warning radius.
@export var placements: Array[Vector2] = []
@export_range(0.1, 180.0, 0.1) var minimum_interval := 18.0
@export_range(0.1, 180.0, 0.1) var maximum_interval := 24.0
@export_range(0.05, 10.0, 0.05) var warning_duration := 0.9
@export_range(0.05, 10.0, 0.05) var recovery_duration := 1.2
@export_range(16.0, 320.0, 1.0) var radius := 85.0
@export_range(1, 100) var damage := 8


func is_usable() -> bool:
	return hazard_scene != null and hazard_scene.can_instantiate() and not placements.is_empty() \
		and is_finite(minimum_interval) and is_finite(maximum_interval) \
		and is_finite(warning_duration) and is_finite(recovery_duration) \
		and is_finite(radius) and radius > 0.0 and damage > 0 \
		and warning_duration > 0.0 and recovery_duration > 0.0 \
		and minimum_interval >= warning_duration + recovery_duration and maximum_interval >= minimum_interval
