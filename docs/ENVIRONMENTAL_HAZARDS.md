# Environmental Hazards

A stage can supply a list of `HazardDefinition` resources. Each contains a scene, normalized placement candidates, a warning and recovery duration, radius, damage and interval. `HazardField` owns the active clock and shared pulse budget. `TimedHazard` owns the idle, warning and recovery states. The visual child renders the associated warning and plays presentation cues.

Crystal Caverns tries three candidate placements in the clear play area between the HUD and movement guide. The field tests the full warning disk against world collision, the hero's starting point, the viewport edge and other accepted disks. A tight viewport can use fewer locations. A resize cancels old warnings and places new crystals within the updated area. Crystals do not occupy the world's collision layer.

A Resonance Crystal waits 18–24 active seconds between casts, warns for 0.90 seconds at radius 85, deals eight base damage once at the warning boundary, and recovers over 1.2 seconds. At most two crystals can occupy warning or recovery slots. The player receives damage through the ordinary guarded hit interface. Leaving the shown circle before the pulse avoids it. The field pauses with the world and removes all crystals at Boss introduction, game over, or run exit.

[Definition](../data/hazards/resonance_crystals.tres) · [Placement and cleanup](../features/levels/hazards/hazard_field.gd) · [Geometry tests](../tests/smoke/hazards.gd)
