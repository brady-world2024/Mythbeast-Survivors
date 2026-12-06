extends Resource
## Immutable modifiers for a special encounter using an existing enemy scene.

@export var id: StringName
@export var display_name: String
@export var enemy_scene: PackedScene
@export var body_texture: Texture2D
@export var marker_color := Color("#ffcf78")
@export_range(1.0, 3.0) var visual_scale := 1.25
@export_range(1.0, 120.0) var clearance_radius := 26.0
@export_range(0.01, 10.0) var health_multiplier := 1.0
@export_range(0.01, 10.0) var speed_multiplier := 1.0
@export_range(0.0, 10.0) var damage_multiplier := 1.0
@export_range(0.0, 10.0) var xp_multiplier := 1.0
@export_range(0.1, 10.0) var attack_interval_multiplier := 1.0
@export_range(0.0, 2.0) var warning_seconds := 0.0
@export var drops_treasure := true
