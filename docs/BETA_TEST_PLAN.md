# Closed Beta Testing Plan

Start with a small approved group of trusted players who have not seen the game. Seek a mix of recent and lower-performance ARM64 Android phones and a mix of iPhone screen sizes if signed TestFlight delivery is enabled. Record testing coverage and issues by build. The owner chooses the approved feedback channel, tester group, and distribution method before delivery.

## Quick guide for testers

1. On Android, use the APK from the approved private channel and check the supplied checksum. If you already have a test build, install the update over it. If the system refuses the update, keep your installed game and contact the test coordinator. On iPhone, follow the approved TestFlight invitation when available.
2. Open **Mythbeast Survivors**, tap **Play**, select **Whispering Grove**, and tap **Start Adventure**. Start on **Normal**.
3. Drag anywhere in the play area below the HUD to move. Your hero attacks automatically. Release to stop. Pick up XP crystals and choose one of the three cards when you level up.
4. Survive three minutes, then dodge the Ancient Grove Beast's warnings and defeat it. Use **Try Again** or **Play Again** after the run. Winning on Normal unlocks Hard.
5. Visit **Permanent Upgrades** to spend earned Star Essence and improve health, magic damage, or movement. Change a setting, close the game, and reopen it to check that progress and settings persist.
6. Try switching apps during a run. On return, check that the timer stayed paused and movement only starts after a new drag. Try another run in airplane mode with Wi-Fi and mobile data off.
7. Share feedback through **[approved feedback channel]**. The most helpful report gives the build, what you did, what you expected, and what happened. A screenshot or recording is optional. Leave personal details out of attachments.

## Feedback prompts

- **First impressions** — How clear was the Main Menu and the goal of a run? What stood out about the art?
- **Controls** — How comfortable were one-finger movement, the floating stick, and the tap targets?
- **Combat** — How did the automatic attacks feel? Could you tell the creatures apart and read the Boss warnings?
- **Progression** — Did XP collection and the upgrade choices make sense? Did permanent upgrades feel rewarding?
- **Difficulty** — How did the first minute and final wave feel? Did the Boss feel fair? If you unlocked Hard, how did it differ?
- **Technical quality** — Did you see slowdowns, freezes, crashes, lost progress, stuck touch, or audio problems?
- **Optional comments** — What would make you want to play another run? What was confusing?

## Test coordinator checklist

Use the [device matrix](M8_DEVICE_MATRIX.md) for physical coverage and the [regression matrix](M8_REGRESSION_MATRIX.md) for baseline checks. Collect reproducible defects via the [bug report template](BUG_REPORT_TEMPLATE.md). Recheck P0/P1 fixes on the affected build and device. Retest compatible updates with a populated save. Stop and escalate if an update requires data deletion. Ship each approved follow-up with a higher build number and concise change notes.
