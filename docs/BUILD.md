# Android release build (Ubuntu 22.04)

1. Install JDK 17 and the download tools:

   ```bash
   sudo apt update
   sudo apt install -y openjdk-17-jdk curl unzip
   ```

2. Install the [Android SDK command-line tools](https://developer.android.com/studio/) under `~/Android/Sdk`, then install the SDK packages:

   ```bash
   SDK_ROOT="$HOME/Android/Sdk"
   mkdir -p "$SDK_ROOT/cmdline-tools"
   curl -L --fail -o /tmp/android-commandline-tools.zip https://dl.google.com/android/repository/commandlinetools-linux-15859902_latest.zip
   unzip -q /tmp/android-commandline-tools.zip -d "$SDK_ROOT/cmdline-tools"
   mv "$SDK_ROOT/cmdline-tools/cmdline-tools" "$SDK_ROOT/cmdline-tools/latest"
   "$SDK_ROOT/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$SDK_ROOT" "platform-tools" "build-tools;35.0.0" "platforms;android-34" "platforms;android-35" "platforms;android-36" "cmdline-tools;latest" "cmake;3.10.2.4988404" "ndk;28.1.13356709"
   "$SDK_ROOT/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$SDK_ROOT" --licenses
   ```

   Accept the license prompts. API 34 is included for reference; this preset targets API 36 because [Google Play requires API 36 for new phone apps](https://support.google.com/googleplay/android-developer/answer/11926878).

3. In Godot 4.5, open **Editor → Editor Settings → Export → Android**. Set **Java SDK Path** to `/usr/lib/jvm/java-17-openjdk-amd64` and **Android SDK Path** to `/home/YOUR_USER/Android/Sdk` (replace `YOUR_USER`).

4. Install matching Godot 4.5 export templates, then select **Project → Install Android Build Template...**. Confirm that `android/build/` appears. The `Android` export preset already has Gradle Build and AAB selected. See the [Godot 4.5 Gradle guide](https://docs.godotengine.org/en/4.5/tutorials/export/android_gradle_build.html).

5. Create the release keystore once and keep it safe. Replace `YOUR_ALIAS`; enter `YOUR_PASSWORD` when prompted, using the same password for the keystore and key:

   ```bash
   keytool -genkeypair -v -keystore "$HOME/tiny-factory-release.jks" -alias YOUR_ALIAS -keyalg RSA -keysize 4096 -validity 10000
   ```

6. Open **Project → Export → Android → Options → Keystore**. Fill **Release** with the keystore path, **Release User** with `YOUR_ALIAS`, and **Release Password** with the password. Keep these fields blank in committed `export_presets.cfg`.

7. In **Project → Export**, select **Android**, choose **Export Project**, turn off **Export With Debug**, and save `build/tiny-factory.aab`. Check the package name `com.tinyfactory`, version code `1`, version name `1.0.0`, and target SDK `36` before upload.

8. For device testing, enable Developer Options and USB debugging on the phone, connect and authorize USB, and check `"$HOME/Android/Sdk/platform-tools/adb" devices`. Temporarily select APK format for a debug build, keep the Android preset **Runnable**, then click the Android device icon at the editor's top right. Godot installs the debug build and connects its remote debugger. Restore AAB format before the release export. See [Godot one-click deploy](https://docs.godotengine.org/en/4.5/tutorials/export/one-click_deploy.html).

9. Before production release, replace the Google test AdMob App ID in `project.godot:14`, the banner unit ID in `scripts/admob.gd:8`, and the rewarded unit ID in `scripts/admob.gd:9`. Godot may reorder `project.godot` after editing; the setting key is `admob/general/android/app_id`. Test with test IDs first, then confirm the real IDs are configured for this app in AdMob.
