# Tiny Factory playtest

## Opening session

1. Start a fresh version 2 factory. Confirm the Workshop visibly runs within five seconds.
2. Choose the short delivery, tap the Workshop, and press STOP in the green zone. Verify a bonus batch, sound, and haptic feedback where supported. A miss must not remove Coins.
3. Complete and dispatch the delivery. Verify the reward and departing delivery animation occur once. Target: first delivery within two minutes.
4. Open a machine upgrade sheet. Try Buy 1, Buy 10 without sufficient Coins, and Buy Max. Look for machine detail changes at levels 5, 10, and 25.
5. Hire a manager; verify it buys single levels every three seconds while preserving the reserve. Complete 3 and 10 deliveries to unlock the remaining lines.
6. Play for 20 minutes. Record when you first feel confused or bored, whether timing helps feel worthwhile, and whether your next goal is clear.
7. Use an accelerated test save to reach prestige. Confirm research remains and run progression resets. Automated tests cover this cycle too.

## Android device checks (not verified by headless tests)

- Test a low-end and midrange physical phone. Target 60 FPS on midrange, usable 30 FPS on low-end. Measure node counts and memory during sustained play.
- Check portrait layout, cutouts, navigation bars, large text, upgrade sheets, timing controls, and the native banner. Buttons must remain reachable above it.
- Test background/resume, force-close, no network, future clock, pending offline claim, 8-hour cap, 24-hour research cap, and a boost expiring while away.
- Test rewarded ad completion, early dismissal, failure to load, and return from video. Reward only once. No video is necessary for delivery progress.
- Verify all audio, haptic, and reduced-motion settings. Verify settings persist across restart and reset correctly.
- Present an old save: close without accepting and verify no overwrite; accept and verify the legacy archive exists. Corrupt a copied test save and verify backup recovery.

## Five new testers

Use at least five people who have not seen development. Do not explain controls first. Ask what they think the goal is, what felt satisfying, what was confusing, and when they wanted to stop. Record first-delivery time, second-line unlock time, and whether they choose to continue. Initial balance is a starting point; revise pacing using these observations.

A simulated session checks logic, not enjoyment or retention. Device performance, real ad behavior, and this human playtest remain release gates.
