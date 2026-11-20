# Tiny Factory

A portrait, offline toy factory for Godot 4.5. Import `project.godot`, allow the SVG import to finish, and run the main scene.

Choose a delivery, tap a machine for an optional timing challenge, dispatch the completed batch, and improve your machines. Products sell automatically. The Assembler opens after 3 deliveries and the Reactor after 10. Managers become available after the first delivery; research opens after 3. Prestige requires 250K Coins earned in the current run. Research survives prestige.

Economy tuning is in `resources/balance.gd`. Moving conveyor products are decorative; the central simulation awards production independently of frame animation. Hidden pages stop drawing their machines. Settings include sound, ambience, haptics, and reduced motion.

## Saves

Version 2 saves use `user://save_data.json`, atomic replacement, and a `.bak` recovery file. Older saves require an explicit restart confirmation and are archived before replacement. Closing the game at that prompt preserves the old save. Offline Coins remain a saved pending claim until collected. Offline production also fills an accepted order; dispatch is manual.

## Android and ads

Follow [docs/BUILD.md](docs/BUILD.md) for Android toolchain and signing setup. The package remains `com.tinyfactory`; the preset selects Gradle and AAB. This project uses the existing Poing Studios AdMob adapter in `scripts/admob.gd` with only banners and optional rewarded ads. The game is playable without the native plugin or a network connection.

Before production, configure the real App ID in Project Settings → Admob → General → Android. Replace `BANNER_UNIT_ID` and `REWARDED_UNIT_ID` in `scripts/admob.gd` with your own IDs. Keep Google test IDs during development. Verify reward callbacks, early dismissal, no fill, and pause/resume on a physical Android device. No export or ad delivery is verified by the desktop tests.

## Checks

Run `godot4 --headless --path . --script tests/factory_smoke.gd` for economy, contracts, a simulated 20-minute session, prestige, save recovery, and offline caps. Run `godot4 --headless --path . --script tests/portrait_ui.gd` for portrait layouts and UI interactions. Tests use separate save files and leave player progress untouched.

See [docs/PLAYTEST.md](docs/PLAYTEST.md) for the device and enjoyment checks required before release. No accounts, backend, cloud saves, analytics, IAP, or leaderboards are included.
