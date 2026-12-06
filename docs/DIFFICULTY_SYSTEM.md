# Difficulty System

Difficulty is a shared modifier resource. Each stage defines its own prerequisite map. A fresh save can start Whispering Grove Normal. Clearing it unlocks Whispering Grove Hard and Crystal Caverns Normal. Clearing Caverns Normal unlocks Caverns Hard. The stage menu and direct run setup both use the progression service's gates.

| Setting | Normal | Hard |
| --- | ---: | ---: |
| Enemy HP | 1× | 1.25× |
| Enemy damage | 1× | 1.15× |
| Enemy speed | 1× | 1.05× |
| Ordinary spawn interval | 1× | 0.90× |
| Boss HP | 1× | 1.25× |
| Boss damage | 1× | 1.20× |
| Base run Essence | 1× | 1.50× |

Damage and health round to integers through the existing combat setup. Hard preserves wave caps, elite timestamps, Boss tells, and the fixed eight-point Resonance Crystal pulse. An earned chest cache is credited at the amount displayed on its card, within the profile balance cap. Stage and difficulty are bound to the run ID along with the hero, so results and restarts use the same selection.

[Normal](../data/progression/normal.tres) · [Hard](../data/progression/hard.tres) · [Save system](SAVE_SYSTEM.md)
