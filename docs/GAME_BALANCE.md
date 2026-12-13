# Game Balance

Each stage has its own three waves and two optional elite encounters. In the Grove, Emerald Slime is a slower health check with a cancellable contact tell. Royal Fangling pressures positioning with a committed direction warning. In the Caverns, the early wave introduces Mites and hazards, then Bats and Sentinel shards add different dodge decisions. Elite deaths award extra XP and one reward choice. An active elite cap and bounded spawn window preserve Survival pacing. [Caverns wave tuning](CRYSTAL_CAVERNS.md)

Aster begins with Arcane Bolt, Bram with Spirit Blades, and Lumi with Thorn Volley and Healing Sprite. A build holds up to six base abilities. Owned skills can still improve at six slots. Evolutions have two separate slots and each recipe needs six invested ranks across its two prerequisites. An eligible recipe competes with other eligible level-up cards. [Ability expansion](M9_ABILITY_EXPANSION.md) · [Skill evolution](M9_SKILL_EVOLUTION.md)

| Build | Reliable strength | Trade-off |
| --- | --- | --- |
| Storm Mage | Groups give Chain Lightning targets, and Frozen Storm slows each surviving jump target. | A lone guardian needs direct bolt hits to receive Frost Touch. The build gains little from chain reach without a second target. |
| Flame Guardian | Iron Guard smooths damage, Healing Sprite helps recover, and Inferno Barrier rewards fighting near enemies. | The aura and retaliation need proximity. Retaliation has its own four-second cooldown and requires a surviving hit. |
| Blade Dancer | Spirit Blades cover the orbit, Thorn Volley covers the approach, and Swift Steps helps position both. | Spacing controls how many blades or thorns connect. A single target at range may catch only one thorn. |

In Caverns, Aster can build Arcane Bolt with Frost Touch and Chain Lightning for pursuit control. Bram can build Flame Aura and Iron Guard with Spirit Blades for nearby targets and use Shardfall recovery to close. Lumi can keep Thorn Volley and Healing Sprite while adding Meteor Bloom for stationary Sentinels. Lumi must respect lanes when Healing Sprite is on cooldown. Burst gaps and safe Shardfall openings support the entire roster without requiring a particular evolution. [Controlled character and Boss checks](M11_TEST_REPORT.md)

Treasure choice compares an eligible skill rank, an immediate heal, persistent currency paid on the result screen, and a run-only magic bonus. The healing card only appears when it can heal. The cache respects available profile capacity. Arcane Surge tops out at two additive 12% stacks before the permanent magic multiplier. Normal and Hard use the same card rules. Difficulty scales the existing base reward and combat stats through the profile and stage setup.

Tune ranks in ability resources, elite ratios and timing in level and variant resources, and treasure values in the [reward rules](../data/progression/treasure_reward_rules.tres). These tuning values have deterministic behavior coverage. Unassisted clear rates, difficulty curves across physical phones and build popularity still need player observation.

M12 limits discoveries to two short opportunities per run. Aster can reinforce magic through Astral Might. Swift Winds gives Bram a temporary positioning boost. Spirit's Gift lets Lumi collect XP from farther away while Healing Sprite keeps its existing job. Low health can make Vital Bloom more valuable than a long-term bonus. The trial adds one capped elite and offers one existing treasure choice, while failure leaves permanent currency intact. [Event rewards](EVENT_REWARDS.md)

M13 keeps the existing ability ranks and difficulty values. Actual contact now depends on the size and placement of occupied art. A single foe may catch several thorns when the visible fan overlaps its body. A hero's feet can leave a warning while part of the body is still in range. Player and boss HP loss remains bounded by damage, mitigation, and the existing hit gates. [M13 collision rules](COLLISION_ARCHITECTURE.md)
