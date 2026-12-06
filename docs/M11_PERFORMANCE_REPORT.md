# M11 Performance Report

The [render-load fixture](../tests/support/performance_probe.gd) ran on an Apple M4 Mac, Godot 4.7.2 Standard and OpenGL 4.1 Metal Compatibility. All samples used a 432 × 960 window, a 60 FPS limit, and VSync disabled. Each category used 180 measured render intervals after warm-up. The Boss used 540 intervals to include all attack types. Measurements characterize this desktop environment.

| Case | Scene load | Active targets | Mean FPS | P95 frame ms | Peak nodes | Peak all / hostile shots | Static MiB | Texture MiB |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | Empty Caverns | 0–0 | 60.41 | 17.56 | 216 | 0 / 0 | 39.71 | 23.37 |
| B | 10 Mites | 10–10 | 60.36 | 17.36 | 280 | 2 / 0 | 40.26 | 23.62 |
| C | Mites and Bats | 18–18 | 60.20 | 18.00 | 328 | 2 / 0 | 40.76 | 23.62 |
| D | Three species, ranged pressure | 28–28 | 60.40 | 17.71 | 405 | 9 / 8 | 41.20 | 23.62 |
| E | Prismatic Sentinel and chest | 16–16 | 60.40 | 18.02 | 323 | 4 / 4 | 41.07 | 23.87 |
| F | Mixed combat with crystal pulses | 18–18 | 60.37 | 17.61 | 334 | 5 / 5 | 40.80 | 23.62 |
| G | Prismheart Phase 2 | 1–1 | 60.23 | 17.57 | 221 | 2 / 1 | 40.09 | 23.62 |
| H | Stage and hero switching | 1–1 | 60.37 | 17.50 | 232 | 3 / 0 | 45.60 | 36.07 |

The 28-target sample reached eight simultaneous hostile shots. The environmental sample saw two simultaneous pulse slots and 289 draw calls at peak. Phase 2 stayed active and recorded all three warning states plus the flying Lance and expanding ring. The switching sample performed six real app-run replacements, covering each hero in both stages, and its largest sampled frame was 26.53 ms. Peak node count across these cases was 405.

Static MiB is Godot's static allocator reading. Texture MiB is Godot's renderer texture counter. Neither measures process RSS or platform GPU residency. The setup holds enemies in the load scenarios with boosted health, stages a chest and elite together, advances the Boss entrance clock, and shortens initial hazard waits to make representative effects observable. Logs and separate engine logs are in `build/m11/performance/`. Physical Android and iPhone frame pacing, thermal behavior and sustained memory require device traces.

```sh
probe() {
  "${GODOT_BIN:-godot}" --path . --resolution 432x960 --disable-vsync --max-fps 60 \
    --script res://tests/support/performance_probe.gd -- "$@"
}
probe -1 caverns basic
probe 10 caverns mites basic
probe 18 caverns mixed
probe 28 caverns advanced
probe 16 caverns elite
probe 18 caverns pulses
probe 0 caverns basic
probe switch
```

The stage uses two static terrain bodies plus the shared boundary, existing enemy caps, a two-pulse field budget, one active elite, finite-lifetime hostile shots, and one active guardian attack. The app frees the previous run on navigation. [World expansion guide](WORLD_EXPANSION_GUIDE.md)
