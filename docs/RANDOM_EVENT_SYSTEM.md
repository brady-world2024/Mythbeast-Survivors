# Random Event System

The shared post-M11 arena starts one EventDirector per run when its LevelDefinition has an EventPool. The director advances on the existing active survival clock and owns discovery, placement retries, a single interaction reservation, and optional trial lifecycle. The scene tree's existing pause freezes scheduling, expiry, timed trial pressure, player buffs, enemies, and hazards together.

## Timing and selection

- A normal run generates a local random seed. Tests can configure the arena's `event_seed` before tree entry. Scheduling, placement, event treasure offers, and trial positioning use distinct random streams derived from that seed. The M9 chest and upgrade rolls keep their existing stream.
- Opportunities are independently scheduled within 35–65 and 95–145 active seconds. Weights apply to eligible entries, after stage restrictions, duplicate-type policy and late-trial checks. There is a maximum of two spawned discoveries, one unclaimed object, and one active trial. Types do not repeat by default.
- Markers live for 25 active seconds. A reserved choice cannot expire while a blocking modal is open. At Boss introduction the director removes unclaimed discoveries and cancels any optional trial. Already-earned reward choices remain queued. Success and failure never delay the 180-second transition.
- Placement tries up to 12 seeded positions 140–350 units from the hero. An eight-direction radial fallback tests a 112-unit distance. A blocked opportunity is retried every 1.25 active seconds for at most six attempts within its window. Exhaustion records a diagnostic and leaves combat running.

## World pools

| Discovery | Whispering Grove | Crystal Caverns |
| --- | ---: | ---: |
| Mystic Shrine | 35 | 25 |
| Risk Altar | 20 | 30 |
| Hidden Cache | 20 | 30 |
| Wandering Spirit | 25 | 15 |

The Grove trial uses Emerald Slime and its decorations use warm wood and moss. The Caverns trial uses Prismatic Mite and its markers use a crystalline palette. Both use the existing elite difficulty scaling and respect the current wave cap.

[EventDirector](../features/events/event_director.gd) · [EventSchedule](../features/events/event_schedule.gd) · [Definitions](EVENT_DEFINITIONS.md) · [Rewards](EVENT_REWARDS.md)
