extends "res://data/definitions/enemy_definition.gd"
## Configures the shared stationary cast and straight enemy projectile.

@export var projectile_scene: PackedScene
@export_range(0.1, 20.0, 0.05) var projectile_interval := 3.2
@export_range(1.0, 1000.0, 1.0) var projectile_speed := 240.0
@export_range(0.1, 5.0, 0.05) var projectile_lifetime := 1.3
@export_range(1.0, 500.0, 1.0) var preferred_range := 170.0
@export_range(1.0, 500.0, 1.0) var retreat_range := 94.0
