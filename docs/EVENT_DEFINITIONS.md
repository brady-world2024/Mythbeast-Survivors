# Event Definitions

`EventDefinition` provides a stable ID, a behavior kind, English title, marker scene, optional stage restrictions, lifetime, discovery and interaction radii, minimum time left, and per-run limit. `EventPool` references the entries and supplies positive stage weights, sorted non-overlapping opportunity windows, a trial elite, and the run cap. Invalid resources, unknown kinds, non-positive weights, duplicate IDs and invalid windows are skipped. The altar also needs a configured elite scene.

A stage variant may reuse a kind under another ID to supply different authored tuning. Marker scenes use the EventMarker interface and receive the world ID to style their drawing. LevelDefinition keeps only the pool reference. The mutable schedule, reservation tokens, outcomes, reward sources and effect durations belong to the active run.

To introduce a fifth kind, add its identifier and bounded behavior, author an EventDefinition and marker, then reference it in a world pool. Use the existing geometry checks and the shared picker or treasure queue for rewards. A new trial variant uses the ordinary elite tuning resource. Test permission checks, replay, expiry and modal sequencing before exposing the type in both stages.

[Definition](../data/definitions/event_definition.gd) · [Pool](../data/definitions/event_pool.gd) · [Grove data](../data/events/whispering_grove.tres) · [Caverns data](../data/events/crystal_caverns.tres)
