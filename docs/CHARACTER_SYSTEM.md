# Character System

The game uses one [Player scene](../features/player/player.tscn) and one [Character roster](../data/character_roster.gd). Each [CharacterDefinition](../data/definitions/character_definition.gd) contains a stable ID, English profile, portrait and visual scene, base stats, starter ranks, talent script and tuning, and Essence cost. The registry accepts valid resources in authored order, rejects duplicate IDs, and reports invalid definitions.

| Character | Base HP | Speed | Starting abilities | Talent |
| --- | --- | --- | --- | --- |
| Aster, Starweaver | 100 | 190 | Arcane Bolt 1 | Starlit Echo |
| Bram, Grove Guardian | 120 | 174.8 | Spirit Blades 1 | Rooted Courage |
| Lumi, Spirit Keeper | 90 | 199.5 | Thorn Volley 1 and Healing Sprite 1 | Companion Bond |

Player configuration happens before tree entry. Readiness applies the hero's position-independent stats, initializes the starter loadout once, and instantiates one visual and one talent. Combat, health, collision, input, progression, death and results stay in the shared scenes. Starting ranks use the [base ability catalog](../data/ability_catalog.gd) and consume slots from the same six-slot cap. A starter profile must contain one authored offensive ability. Each hero can learn Arcane Bolt through normal upgrades and use the same weapon resource from that point onward. Chain Lightning and Frost Touch become eligible once the run owns Arcane Bolt. Talents use no ability slots.

## Stat calculation

- Maximum HP adds the permanent Heartwood Vitality bonus to the character's authored health. Healing clamps to that effective maximum.
- Speed starts from the character's base speed, applies permanent Windstep Boots, then applies the Swift Steps percentage. Movement normalizes the input vector.
- Magic damage multiplies authored ability damage by the permanent Arcane Focus factor and the run magic factor before rounding. Character talents use the same effective result or the same calculation as ordinary skills.
- Iron Guard and temporary guard sources add percentage points and share the 40% damage reduction cap. A positive accepted hit still deals at least one HP. The existing hit invulnerability applies first.

## Talent lifetime

A talent derives from [CharacterTalent](../features/player/talents/character_talent.gd) and receives run-local health, abilities, attack node and a copy of its tuning. The pausable world freezes its timers. Death and terminal results stop talents, effects and automatic attacks. Restart creates new instances.

- [Starlit Echo](../features/player/talents/starlit_echo.gd) counts five successful normal Arcane Bolt casts. A bonus shot uses 45% of effective bolt damage, with a minimum of one. It prefers an alternate in-range target, then the original valid target. The bonus does not emit another cast or trigger Chain Lightning or Frost Touch.
- [Rooted Courage](../features/player/talents/rooted_courage.gd) triggers after accepted nonlethal HP loss. It adds 15 percentage points for two active seconds, with an eight-second cooldown from activation. The triggering hit has already settled.
- [Companion Bond](../features/player/talents/companion_bond.gd) uses the existing Healing Sprite. Every four active seconds it finds the nearest living target within 180 units of the companion and deals 6 base magic damage. It uses one bounded visual pulse. Healing and offense keep separate clocks.

## Visual contract

[Aster's original scene](../assets/characters/grove_hero_visual.tscn), [Bram](../assets/characters/bram_visual.tscn), and [Lumi](../assets/characters/lumi_visual.tscn) use the same feet origin, shadow, gait, directional facing, damage tint, cast pose and end-of-run reactions. The two new heroes use original authored SVGs. Direction textures are 244 × 300 at the scene's half scale, and the outcome art uses a two-frame expression strip. A portrait can use the front texture directly. The selector never instantiates a Player just to preview a hero.

See the [extension guide](CONTENT_EXTENSION_GUIDE.md) for the steps to add a character.
