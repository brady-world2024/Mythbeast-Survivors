# M13 Performance Report

The paired comparison ran merged M12 `85a1184` and the optimized M13 on Apple M4 with Godot 4.7.2 Standard, Compatibility/OpenGL, a 432 × 960 portrait window, a 60 FPS cap, and VSync disabled. Runs were sequential with the same scenario definitions. The profile captures 180 frames after warm-up, 540 for the second Boss phase, and 150 for Trial of Echoes. Real health, attack, AI, and rendering paths run in the harness. Attack and survival setup uses staged scenarios.

| Scenario | FPS M12 → M13 | Frame P95 ms | Frame P99 ms | Draw calls peak |
| --- | ---: | ---: | ---: | ---: |
| Grove, 10 enemies, Aster | 60.35 → 60.29 | 17.07 → 17.93 | 17.49 → 21.91 | 104 → 88 |
| Grove, 20 enemies, Aster | 60.35 → 60.24 | 17.28 → 18.77 | 17.58 → 28.50 | 131 → 120 |
| Grove, 28 enemies, Aster | 60.35 → 60.13 | 17.08 → 17.52 | 17.49 → 27.19 | 155 → 159 |
| Grove, Bram, elite, advanced attacks | 60.34 → 60.27 | 17.01 → 17.86 | 17.55 → 18.84 | 301 → 276 |
| Caverns, 28 enemies, advanced attacks | 60.35 → 60.20 | 16.93 → 17.54 | 17.27 → 18.01 | 276 → 232 |
| Grove, 20 close enemies, Bram | 60.34 → 60.25 | 16.92 → 17.81 | 17.35 → 18.97 | 196 → 135 |
| Caverns, Lumi, hostile shots and hazard pulses | 60.32 → 60.24 | 17.23 → 17.54 | 17.43 → 18.41 | 319 → 283 |
| Caverns, Prismheart phase two | 60.14 → 60.14 | 17.04 → 17.20 | 17.78 → 17.64 | 131 → 145 |
| Caverns, Trial of Echoes | 60.43 → 60.40 | 17.14 → 16.89 | — | 67 → 89 |
| Six hero and stage switches | 60.37 → 60.34 | 17.62 → 16.87 | 17.77 → 17.61 | 109 → 92 |

Before optimization, the 20- and 28-enemy Grove scenarios measured 3.40 and 2.50 FPS at 387.55 and 499.45 ms P95. The high-cost paths were repeated prospective art checks and collecting intervals for actors spawned in deep overlap. The optimized implementation caches unchanged body poses, splits the immutable rectangle tree by occupied rectangle center spread, tests boolean pose overlap without building contact witnesses, stops recovery searches when genuine overlap covers the whole remaining interval, prunes beyond the earliest body contact, and staggers ordinary actor pose proposals. The same exact source occupancy remains authoritative for every displayed art pose.

The crowded Grove P99 still rises from 17.49 to 27.19 ms. The 28-enemy Caverns engine monitor's sampled physics peak was 52.37 ms compared with 13.74 ms for M12. The profile does not attribute that peak to a single collision query. Static memory grew from 41.95 to 44.20 MiB in the 28-enemy Grove scenario. Per-scenario samples and scene metrics are available locally under `build/m13/performance/baseline-clean/` and `build/m13/performance/final/`. Device thermal behavior and physical-phone frame timing remain open.
