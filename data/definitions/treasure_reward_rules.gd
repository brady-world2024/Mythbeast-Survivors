extends Resource
## Values shared by the treasure cards and their in-run effects.

@export_range(0.0, 1.0, 0.01) var healing_fraction := 0.25
@export_range(0, 1000) var cache_essence := 10
@export_range(0.0, 1.0, 0.01) var surge_damage_bonus := 0.12
@export_range(0, 12) var surge_stack_limit := 2
