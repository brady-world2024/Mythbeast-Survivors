# World Expansion Guide

1. Choose a stable stage ID and a thematic world ID. Create a `LevelDefinition` with environment, wave, optional elite and hazard resources, a guardian scene and a music mood. Build environment coverage using the centered logical world rectangle. Keep solid footprints on layer 1 and verify paths around each obstruction.
2. Instance the shared arena in a thin stage scene and override its level resource, as `crystal_caverns.tscn` does. Use existing player, progression, reward, modal and timeline systems. A guardian extends `BossActor` and implements only encounter-specific movement, attacks and visual feedback.
3. Add a `StageDefinition` with the same stage ID, scene path, preview texture, description and stage-level prerequisite. Author a difficulty prerequisite map where needed. Add the resource to the progression catalog. That catalog feeds the stage screen and the save validator's known stage IDs. New stages use existing global and character record shapes.
4. Reference or author enemy resources. Start with valid spawn clearance and existing common actor behavior. Schedule optional elites through level encounters. A combat defeat uses the existing XP and treasure ledger. Add world assets and any distinct loop through the existing music/SFX buses.
5. Verify the stage with valid and locked profiles, difficulty scaling, all heroes, cleanup and retry. Use a level fixture for warning geometry. Re-run the existing stages and check at least one compact and one tall viewport before measuring native-phone performance.

The level resource can host future optional environmental mechanics. Future exploration or random events should use their own run-only state and enter shared modal arbitration. Reward mutations belong in the existing settlement transaction. M11 ships the two survival stages.

[Level schema](../data/definitions/level_definition.gd) · [Stage schema](../data/definitions/stage_definition.gd) · [Stage catalog](../core/persistence/progression_service.gd) · [Validation workflow](M11_TEST_REPORT.md)
