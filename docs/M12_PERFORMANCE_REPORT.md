# M12 Performance Report

The [event profile](../tests/support/event_performance.gd) ran on an Apple M4 Mac in Godot 4.7.2 Standard, OpenGL 4.1 Metal Compatibility. Each case used a 432 × 960 window, a 60 FPS limiter, disabled VSync, and 150 measured render intervals. No fixed-FPS flag was used for the measured run. The harness stages time, pool entries and initial HP for comparable cases.

| Case | Workload | Mean FPS | P95 frame ms | Peak physics ms | Peak nodes | Peak combat targets | Peak markers | Peak draw calls | Static MiB |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| A | Grove before a discovery | 60.16 | 17.55 | 38.17 | 272 | 2 | 0 | 64 | 40.94 |
| B | Grove with a discovery | 60.42 | 17.53 | 2.14 | 279 | 3 | 1 | 78 | 41.13 |
| C | Shrine choice and resume | 60.42 | 17.48 | 6.29 | 272 | 2 | 1 | 86 | 42.32 |
| D | Active trial and ordinary enemies | 60.43 | 17.46 | 4.70 | 280 | 3 | 0 | 86 | 42.91 |
| E | Cache reward and removal | 60.44 | 17.46 | 7.33 | 278 | 2 | 0 | 79 | 42.38 |
| F | Wandering Spirit support | 60.43 | 17.40 | 2.59 | 278 | 3 | 0 | 101 | 41.46 |
| G | Caverns discovery and two hazard pulses | 60.44 | 17.61 | 2.53 | 290 | 3 | 1 | 180 | 41.28 |
| H | Six switches across both stages and all heroes | 60.43 | 17.52 | 13.72 | 275 | 1 | 1 | 130 | 41.35 |

Shrine and cache each held a picker for 38 sampled frames before the harness pressed a real card. The switch case observed three claims and three expiries. The largest frame was 43.64 ms in case A. The switch case max was 19.06 ms. Static MiB is Godot's allocator monitor, which excludes process-wide and GPU memory. Physics is the engine monitor's sampled peak, so isolated peaks can exceed the run's steady frame interval.

The scenario measurements preceded the final hazard-layout revalidation fix. That fix runs at hazard layout changes, with a bounded relocation attempt for an affected marker. It does not add a continuous search. Event marker drawing is limited to one active marker and caches the rounded panel styles. Expired and completed objects and trial-owned shots are removed. Gem attraction changes send a signal only when the effective radius changes.

```sh
for scenario in A B C D E F G H; do
  "${GODOT_BIN:-godot}" --path . --resolution 432x960 --disable-vsync --max-fps 60 \
    --script res://tests/support/event_performance.gd -- "$scenario"
done
```

Raw results are in `build/m12/performance/`. Short Android emulator memory snapshots and actual mobile layouts are recorded separately in the [test report](M12_TEST_REPORT.md). Sustained physical-phone FPS, thermal behavior and memory remain unmeasured.
