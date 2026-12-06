# Character Balance

M10 changes how each character opens the same stage. Aster rewards keeping a target in range, Bram exchanges movement speed for health and close-range pressure, and Lumi exchanges starting health and a build slot for mobility and sustained companion support.

| Character | Base HP | Speed | Open slots | Main trade-off |
| --- | --- | --- | --- | --- |
| Aster | 100 | 190 (baseline) | 5 | Strongest ranged throughput in the controlled fixture. Starlit Echo depends on successive valid Arcane Bolt casts and nearby targets. |
| Bram | 120 | 174.8 (92% of baseline) | 5 | Highest health and an additional guard window after damage. Spirit Blades needs sustained proximity, and the lower speed makes repositioning harder. |
| Lumi | 90 | 199.5 (105% of baseline) | 4 | Thorns and a companion provide sustained pressure and periodic healing. Low health leaves less room for clustered hits. |

## Controlled Normal and Hard comparison

[Character matchups](../tests/smoke/character_matchups.gd) places the player and one target 70 world units apart, holds target movement, and runs at 60 physics steps per second. The first two timing columns use only the starters. Boss damage uses a 12-second window and exactly five authored rank-up choices per hero. Aster invests in Bolt and Meteor Bloom. Bram invests in Spirit Blades and Flame Aura. Lumi invests in Thorn Volley, Meteor Bloom and Healing Sprite. Those builds are representative and use different skills by design.

| Hero | Difficulty | Forest Slime kill | Emerald Slime kill | Boss damage in 12 s | HP lost from two hits | HP healed by 12.25 s |
| --- | --- | --- | --- | --- | --- | --- |
| Aster | Normal | 1.63 s | 6.12 s | 446 | 24 | 0 |
| Aster | Hard | 2.37 s | 7.62 s | 446 | 28 | 0 |
| Bram | Normal | 2.87 s | 10.87 s | 236 | 22 | 0 |
| Bram | Hard | 3.87 s | 13.87 s | 236 | 26 | 0 |
| Lumi | Normal | 3.18 s | 9.22 s | 270 | 24 | 5 |
| Lumi | Hard | 3.20 s | 12.05 s | 270 | 28 | 5 |

Two accepted incoming hits use 12 base damage each and the configured Boss damage multiplier. Bram's first hit establishes the protection window and his second benefits from it. Lumi's rank-two healing adds five health during the measured interval. The fixed distance favors some weapon shapes. The numbers describe these repeatable cases, with full-run clear rates and unconstrained mobile balance still open.

The [character resources](../data/characters) own starting stats, starter ranks and talent parameters. The shared [ability data](../data/abilities) owns ordinary damage, skill intervals and rank tuning. All characters can learn either M9 evolution. A hero who starts without Arcane Bolt must learn it before its Chain Lightning and Frost Touch modifiers appear, so both skills can always trigger once learned.
