# M13 Combat Feedback

`Health.damage()` returns and emits one resolution with requested and calculated damage, before and after HP, actual damage, result reason, lethal state, target identity, and context including source identity and contact when supplied. Collision and active attack state authorize the request. The player then checks run state, invulnerability, and Iron Guard. The arena displays only applied HP changes. A repeat request against a depleted actor cannot grant another reward. The healing signal reports restored HP after the max-health cap. [Health](../features/combat/health.gd) · [Player damage entry](../features/player/player.gd)

The HUD applies current HP immediately. Its damage trail pauses for 100 ms and settles over 270 ms. Low health enters at 25% and clears at 32%. A short edge accent and localized impact accompany confirmed damage. Damage and healing values reflect actual HP change. Nearby hits of the same style aggregate over 130 ms. Up to 14 temporary enemy bars and 24 transient accents keep clutter bounded. [HUD](../ui/hud/grove_hud.gd) · [Combat feedback](../features/presentation/combat_feedback.gd)

Camera motion is an independent offset with a bounded pulse, up to five logical pixels at High. It returns to its origin when finished, on pause, or when backgrounded. Its offset leaves touch coordinate interpretation and world bounds intact. The audio mixer reserves four prioritized effects voices. Priority and per-cue time limits let heavy player damage, elite defeat, and result sounds take precedence. The new melee, heavy magic, heavy player damage, elite defeat, and healing samples are synthesized in the repository. [Audio mixer](../core/audio/audio_feedback.gd)

| Vibration profile | Requested duration | Priority |
| --- | ---: | ---: |
| Player damage | 30 ms | 1 |
| Heavy player damage | 60 ms | 2 |
| Boss impact | 70 ms | 3 |
| Elite defeat | 40 ms | 2 |
| Boss defeat | 100 ms | 4 |

The native adapter calls `Input.vibrate_handheld()` only on Android or iOS when Vibration is enabled and gameplay feedback is active. A standard pulse requires 170 ms since the previous request. Only a higher priority can shorten the interval to 75 ms. Inactive or backgrounded feedback drops requests without queuing them. Android requests `VIBRATE` as its sole manifest permission. Device firmware and system settings govern the physical response. [Haptics](../features/presentation/combat_haptics.gd) · [Android export validation](../scripts/build-android-debug.sh)

Settings includes Music, Sound Effects, Vibration, Screen Shake (Off, Low, Medium, High), Damage Numbers, Hit Flash, and Reduced Effects. The feedback defaults are Vibration On, Low shake, Damage Numbers On, and Hit Flash On. Reduced Effects turns off shake and extra hit accents, reduces flashes and decorative motion, and keeps essential warnings and health visible. Presentation options share collision and combat rules. [Settings](../ui/screens/settings_screen.gd) · [Save compatibility](SAVE_SYSTEM.md)
