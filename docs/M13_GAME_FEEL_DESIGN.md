# M13 Game Feel Design

The player should be able to read the threat, see the point of contact, and tell whether the attack changed HP. Shapes come from the same body or weapon artwork the player sees. Glows, shadows, afterimages, and impact bursts stay decorative. A damaging area draws its boundary in world space. Its warning and impact use the same authored geometry. [Collision rules](COLLISION_ARCHITECTURE.md) · [Boss attacks](BOSS_SYSTEM.md)

The joystick claims one touch, keeps a 7 logical pixel center dead zone and reaches full input at 60 logical pixels. Release or cancellation clears the movement vector. Hero movement stays immediate and retains existing hero speed differences. Blocking follows the outline contact and projects remaining movement along the contact tangent. [Floating stick](../ui/components/floating_stick.gd) · [Player](../features/player/player.gd)

An accepted hit shows the actual applied amount, with a short localized accent. Player health updates immediately, followed by the trailing bar. Low health uses a quiet persistent edge until HP recovers beyond its exit threshold. A heavy hit or a Boss hit may request a stronger response. The player can reduce camera motion and choose which responses they want. [Feedback, haptics and accessibility](M13_COMBAT_FEEDBACK.md)

The two worlds keep their palette, encounter design, and existing gameplay roles. The art changes focus on readable weapon cores, exact attack telegraphs, and short reactions. All game labels and settings remain English.
