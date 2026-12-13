# M13 Collision Test Report

The production mask is an exact union of occupied source texel cells. The independent reference enumerates individual cells and uses convex polygon clipping for overlap. For linear swept overlap, the reference independently computes the Minkowski hull and intersects the relative-motion segment with it. The reference and production spatial tree do not share their intersection code. Fixed-seed comparisons cover contact-producing overlap, boolean overlap, and linear sweeps. The complete geometry suite has 334 checks. This result applies to the documented fixed-pose model and tolerance.

| Production check | Observed result |
| --- | --- |
| Runtime bodies and projectiles | 17 checks passed. Covers source art height, high-speed hits, visual near misses, exact blocking and retreat, changed frames, both flips, a trimmed atlas, projectile lifetime clipping, and a thin terrain barrier ahead of the projectile footprint. |
| Boss and weapon areas | 23 checks passed. Covers blade and moving-target sweeps, transparent misses, transition areas, area contact witnesses, preservation of a chased body's sweep witness, and prevention of false contact on the shortcut between slide endpoints. |
| Initial body overlap repro | The first implementation advanced from x=10.2 to x=18.2 through a disconnected occupied cell. It now exits the initial connected interval and stops at x=14.0 with an occupied contact at x=15.0. |
| Developer laboratory | The live renderer captured a transparent hole, a hero/enemy near miss within their bounding rectangles, a real contact, and a fast sweep with clear endpoints. |

Run the geometry, runtime, and attack sections together through the required gate. The developer scene can also be run with the Compatibility renderer.

```sh
bash scripts/test-godot.sh --gate
godot --path . --script res://tests/support/silhouette_laboratory.gd
godot --path . --script res://tests/support/silhouette_overlay.gd
```

In the standalone laboratory, Space changes the example, the arrow keys move the bat, and F3 toggles geometry. The live overlay runs the normal app with a disposable profile. F3 shows or hides body bounds, occupied regions, active projectile cores, and recent damage resolutions during combat. It is hidden at startup and excluded from native exports. Its standalone check passed three assertions.

The rotating blade uses exact occupancy at inspected poses, backed by conservative shortlist bounds. A narrow contact falling wholly between inspected poses can be missed. [Model and limits](COLLISION_ARCHITECTURE.md)
