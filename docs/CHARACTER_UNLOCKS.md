# Character Unlocks

Choose Play to open [Character Selection](../ui/screens/character_select.tscn). Aster is free and initially selected. Bram costs 75 Star Essence and Lumi costs 100. Pricing comes from each character's authored resource. The screen shows the same balance used by the existing permanent-upgrade shop.

1. Tap a hero card to preview stats, starter ranks, talent and availability. Browsing does not write the profile.
2. A locked hero offers Unlock at the displayed price. A successful purchase updates the balance and unlock together.
3. Choose Select Hero to persist the new preference. Continue opens the existing stage and difficulty screen for the confirmed hero.
4. Start a run. Try Again and Play Again keep its hero, stage and difficulty. Returning to the roster restores the saved preference.

The screen sends a hero ID and displayed price to [ProgressionService](../core/persistence/progression_service.gd). The service rejects unknown IDs, stale prices, already-unlocked heroes, and insufficient funds. It stages a deep copy with the correct deduction and one new unlock, then publishes state only after the validated save succeeds. If saving fails, the prior balance and unlock remain active. The button also waits for an authoritative refresh before another action.

An explicit, valid selection commits separately. Choosing an already-selected hero does not write again. The service checks that an unlock exists before issuing a run ID, including requests that bypass the screen. A bad persisted preference recovers to Aster. [Save migration and records](SAVE_SYSTEM.md)
