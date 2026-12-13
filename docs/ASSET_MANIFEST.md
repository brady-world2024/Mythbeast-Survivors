# Asset Manifest

| Use | Shipped sources and rights evidence |
| --- | --- |
| Chibi hero | Project SVG paths and expressions in `assets/characters/` plus a custom scene and GDScript visual. Repository history and the M6 manifest identify the work as original. |
| Creatures and guardian | Project SVG files in `assets/creatures/`. Animation, attack rings, charge lanes and phase feedback are project code. |
| Meadow and interface | Project SVG meadow, procedural environment, theme, dialog scenes, upgrade and ability SVGs. No remote textures or fonts found. |
| Store, launcher and splash icon | Project SVG icon and six locally derived PNG variants. M7 added the Android adaptive layers, iOS icon and boot mark. |
| Music and SFX | The menu music and tap were added in the original project foundation. The historical asset manifest identifies them as original. The grove and boss loops and SFX are synthesized by `scripts/synthesize_m6_audio.py`. Commit `e8eff18` contains the current boss tune and its generator changes. No external audio samples were found in the generator. |
| Type | No project font file. The Godot fallback/default fonts and other engine dependencies are covered by the matching upstream notices. |
| Engine | Godot 4.7.2 Standard (MIT) and its bundled dependencies. Version-matched upstream notices are in `licenses/GODOT_LICENSE.txt` and `licenses/GODOT_COPYRIGHT.txt`. The Android template's Java dependency notices are recorded alongside them. |

This review used the actual tracked asset inventory, source history, generator, and historical M6/M7 provenance. No new external game artwork, audio library, paid assets, or fonts were added during M8. The ownership evidence for foundational binary art/audio is the project history and asset manifest. Preserve any separate owner records and confirm permission before delivery if any asset provenance differs from that record. A disputed or unproven external asset blocks distribution until confirmed or replaced.

The presets include the local notices in exported resources. Keep the notice files with direct-test downloads and preserve them when packaging from a new Godot version. Game branding is unchanged. A public exact-title spot search returned no obvious identical game listing. Trademark and target-market name clearance remain open. [Godot license guidance](https://docs.godotengine.org/en/stable/about/complying_with_licenses.html) · [Godot 4.7.2 upstream notices](https://github.com/godotengine/godot/blob/4.7.2-stable/COPYRIGHT.txt)

M9 adds original SVG ability and evolution icons, original elite variants derived from the project creatures, and procedural combat, elite, and treasure effects in GDScript. The release uses the existing synthesized sound library and audio buses for M9 cues.

M10 reuses the original Aster illustration and adds original Bram and Lumi direction and outcome SVGs in `assets/characters/`. The new characters inherit the existing scene animation, shadow and display scale. Their front sprites also provide the two portraits. M10 talent accents are runtime drawings using the existing effect sounds.

M11 adds original cave floor, crystal formation, stage preview, enemy, elite and Prismheart SVGs, plus code-drawn hazard and attack warnings. The 24-second Caverns Echo loop and two crystal cues come from the repository's synthesis script. The assets require no external images, audio samples, or fonts.

M13 adds original SVG cores for Arcane Bolt, Thorn, Crystal Shard, and Spirit Blade under `assets/combat/`. The core is shared by rendering and collision. Shadows, expression overlays, glow, trails, warning fades, and impact sparks are cosmetic. Five short combat cues are synthesized by `scripts/synthesize_m6_audio.py` without external samples. [Collision art inventory](COLLISION_ARCHITECTURE.md)

M12 draws the original shrine, altar, cache and spirit silhouettes in Godot and reuses approved project icons, interface styles and sound cues in the event cards. The spirit companion is drawn by the active player effect.
