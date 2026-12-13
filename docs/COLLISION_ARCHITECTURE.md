# Source-Alpha Combat Collision

## Source artwork

The occupied set is the union of source texel cells whose imported alpha is strictly greater than 0.5. The Godot import supplies full-resolution raster pixels from the repository SVGs. Shadows, expression overlays, particles, cast glows, and trails are decorative. Region clipping preserves every occupied texel, concavity, thin feature, and transparent hole. Contiguous horizontal runs with identical endpoints on consecutive rows compress to exact rectangles. The union is unchanged by compression.

The checked-in catalog stores dimensions, source SHA-256, and occupied rectangles per texture. It builds immutable masks and a rectangle tree once per art resource. The texture-frame cache extends this to source regions, atlas regions and trim offsets, and generated textures. The current authored set has 25 textures. [Catalog](../data/collision/source_occupancy.gd) · [Generator](../scripts/generate-silhouette-masks.gd)

| Body or weapon | Participating art |
| --- | --- |
| Heroes | Aster, Bram and Lumi body art for every available live direction. |
| Grove | Forest Slime, Swift Fangling, Moss Golem, Emerald Slime, Royal Fangling, and Ancient Grove Beast. |
| Caverns | Crystal Mite, Glimmer Bat, Geode Sentinel, Prismatic Mite, Prismatic Sentinel, and Prismheart Guardian. |
| Attacks | Arcane Bolt, Thorn and Crystal Shard cores, and the orbiting Spirit Blade. |

`CombatSilhouette.pose()` reads the currently displayed frame, destination rectangle, art node transform, pivot and offset, scale, and both flip axes. Ordinary and elite enemy art proposals are staggered across two physics steps. Movement and attacks run at 60 Hz against the currently displayed art. A pose that would newly penetrate a neighbor is withheld. The spawner rejects initially penetrating live art before announcing an enemy. Presentation-only overlays have no authority. [Sprite adapter](../features/combat/silhouette/combat_silhouette.gd) · [Spawner](../features/enemies/wave_spawner.gd)

## Query contract

| Query | Authority |
| --- | --- |
| Hero, enemy and active Boss movement against each other | Earliest occupied silhouette collision along each requested translational segment. Bodies slide along the contact tangent for up to three segments. |
| World bounds and terrain | Existing native ground footprint against the map's World collision layer. Its width is the ground clearance of the actor. |
| Enemy contact and melee | Exact occupied body touch at the attack's active time, with the actor's existing wind-up and cooldown. Boundary touch qualifies for contact attacks. |
| Arcane Bolt, Thorn and Crystal Shard | Earliest positive-area overlap of the core and target silhouettes during linear translation. Native World contact can stop flight, and a wall between the core center and a proposed hit intercepts the projectile tip. |
| Spirit Blades | Conservative swept chord shortlist, followed by exact overlap at inspected poses along the rotating orbit. Accepted contact comes from the unpadded blade silhouette. |
| Stomp, aura, meteor, retaliation, Shardfall and Resonance Crystal | Analytic disk against the target's occupied cells. The cast location and authored radius also draw the warning or active area. |
| Resonance Burst | Analytic annular sweep excluding the safe angular sector. The growing displayed ring and safe gap share the attack parameters. |
| Chain Lightning, Companion Bond, Frost Touch and healing | Selected-target or inherited-hit behavior. These effects use the existing targeting, buff, and status rules. |

Swept world bounding boxes and rectangle trees only reject impossible candidates. The narrow phase uses separating axes of the transformed occupied rectangles. It intersects per-axis swept intervals for fixed linear bases, including rotated, scaled, and flipped art. The default contact tolerance is 0.00001 world units. A visual damaging contact requires positive overlap beyond that separation tolerance. Linear projectiles inspect all active targets, use a stable instance order at equal times, and carry a contact witness into damage resolution. Flight time clips to the remaining projectile lifetime. The blade sweep and projectile queries use recorded translational segments through actual slides.

When an actor starts already intersecting another body, an outward move can leave the initial connected interval of overlap. The search still stops at a later disconnected interval. World queries use the existing small native margin. Projectile terrain uses the native footprint and tests occlusion at candidate hit points. Art-frame replacement is discrete at physics boundaries. Rotating blade geometry is tested through bounded temporal subdivision (up to 2 degrees per coarse interval with four refinement levels), so very short contacts between inspected poses can escape. A moving actor whose physics step has yet to execute uses its current available pose. Terrain supports the original ground-based gameplay. [Geometry](../features/combat/silhouette/silhouette_geometry.gd) · [Projectile](../features/combat/projectile.gd) · [Blade](../features/abilities/spirit_blades.gd)

## Adding an attack or character

Bind the sprite carrying the character's body art when combat starts, and unregister on death or dismissal. Create a visible, shared core texture for sprite-based projectiles. Keep decorative artwork separate. Update or extend the generator when introducing a new art directory or format. Import, regenerate the catalog, then run the following gate.

```sh
godot --headless --import
godot --headless --script res://scripts/generate-silhouette-masks.gd
bash scripts/test-godot.sh --gate
```

For analytic areas, reuse the center and area parameters in rendering and narrow-phase queries. Supply position, direction and category to the authorized damage call. The health result owns downstream HP and feedback effects. [Combat architecture](COMBAT_ARCHITECTURE.md) · [Collision tests](M13_COLLISION_TEST_REPORT.md)
