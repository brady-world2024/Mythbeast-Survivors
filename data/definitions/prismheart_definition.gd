extends "res://data/definitions/boss_definition.gd"
## Authored attack tuning for the caverns guardian.

@export_group("Crystal Lance")
@export var lance_projectile: PackedScene
@export_range(1, 100) var lance_damage := 14
@export_range(0.2, 4.0, 0.01) var lance_windup := 0.75
@export_range(40.0, 850.0, 1.0) var lance_range := 400.0
@export_range(80.0, 1000.0, 1.0) var lance_speed := 405.0
@export_range(6.0, 28.0, 1.0) var lance_radius := 12.0

@export_group("Shardfall")
@export_range(1, 100) var shard_damage := 12
@export_range(0.2, 4.0, 0.01) var shard_windup := 0.9
@export_range(20.0, 85.0, 1.0) var shard_radius := 55.0
@export_range(1, 3) var shard_count := 3

@export_group("Resonance Burst")
@export_range(1, 100) var burst_damage := 16
@export_range(0.2, 4.0, 0.01) var burst_windup := 1.0
@export_range(100.0, 550.0, 1.0) var burst_radius := 350.0
@export_range(80.0, 500.0, 1.0) var burst_speed := 245.0
@export_range(35.0, 110.0, 1.0) var burst_gap_degrees := 74.0
@export_range(6.0, 32.0, 1.0) var burst_width := 16.0
