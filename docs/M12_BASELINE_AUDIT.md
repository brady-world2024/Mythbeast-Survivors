# M12 Baseline Audit

The feature branch starts from `9e23bd1`, the M11 merge on GitHub main. The M11 feature commit is in its ancestry. The working tree was clean before M12 work began.

| Existing system | M12 integration |
| --- | --- |
| LevelDefinition and shared arena | Author a pool per stage. A per-run director reads the arena's active survival clock and stops at the existing Boss introduction. |
| World placement and hazards | Use the centered viewport, world collision, visible area between HUD panels, and active hazard positions. |
| WaveSpawner and elite encounters | Use the common cap, difficulty, placement geometry, actor life and XP controls for trial opponents. |
| Upgrade and treasure overlays | Reuse picker cards and the shared deferred selection queue. |
| M5/M9/M10 progression | Keep the existing effective stats, chest ledger and save schema. Temporary bonuses stay in the run. |

Godot 4.7.2 Standard imported and ran an untouched `git archive origin/main` in an isolated directory. Both startup checks and the listed tests exited zero.

| Command | Suites | Checks | Failures |
| --- | ---: | ---: | ---: |
| `bash scripts/test-godot.sh` | 34 | 1256 | 0 |
| `bash scripts/test-godot.sh --gate` | 27 | 930 | 0 |

Logs from the local run are in `build/m12/logs/baseline-full.log` and `build/m12/logs/baseline-gate.log`.
