# Tiny Factory

## Open in Godot

In Godot 4.x, choose **Import**, select `project.godot`, and wait for the import to finish. Press **Run Project** to start `scenes/main/main.tscn`.

## AdMob

The `Admob` node in `scenes/main/main.tscn` uses `scripts/admob.gd` and the bundled [Poing Studios AdMob v5.1.0 addon](https://github.com/poingstudios/godot-admob-plugin/releases/tag/v5.1.0). Its Godot 4.5 Android binaries are in `addons/admob/android/bin/ads/`. The editor plugin is enabled in `project.godot`; it registers the Android export plugin automatically. Only banner and rewarded ads are used. Desktop play and Android builds without the native plugin keep the game playable without ads.

## Export an AAB

The `Android` preset in `export_presets.cfg` selects Gradle Build, AAB, and `com.tinyfactory`. Follow [docs/BUILD.md](docs/BUILD.md) to install the local Android tools and Gradle template, fill the release keystore fields, and export with debug disabled. Do not commit keystore passwords.

## Replacing test ads with real ads before production release

- In **Project Settings → Admob → General → Android**, set the App ID (`admob/general/android/app_id` in `project.godot`) to your real AdMob app ID. The current Google test app ID is `ca-app-pub-3940256099942544~3347511713`; the plugin writes it into the Android manifest.
- In `scripts/admob.gd`, replace `BANNER_UNIT_ID` (`ca-app-pub-3940256099942544/6300978111`) and `REWARDED_UNIT_ID` (`ca-app-pub-3940256099942544/5224354917`) with this app's real ad unit IDs.

## Testing rewarded video on a real device

Keep all three Google test IDs above. Export a debug APK with Gradle Build and install it on an Android device with internet access. Launch the game and wait for a rewarded ad to load; the Boost button becomes enabled. Tap it, complete the test video, and verify production doubles for four hours. To test offline doubling, close the game, change `last_saved_unix` in the save file to an earlier value, relaunch, tap **Watch Video → Double**, complete the test ad, and verify the credited amount is twice the popup amount. Dismiss a test ad early to verify that no reward is granted. A no-fill or offline device should show the fallback message and keep normal Collect available.

## Test offline earnings

Run the game, close it, and open `user://save_data.json`. On Linux, the file is at `~/.local/share/godot/app_userdata/Tiny Factory/save_data.json`. Change `last_saved_unix` to a past UNIX timestamp and relaunch. Verify the popup uses at most eight hours of `saved_production_per_sec`; an active boost ends at `boost_until_unix`. Set `last_saved_unix` to a future value and relaunch to verify offline earnings are 0.

## Known limitations

No mediation, analytics, interstitial ads, achievements, cloud save, or in-app purchases are included. AAB export still needs local Android tools, the Gradle template, and a release keystore.
