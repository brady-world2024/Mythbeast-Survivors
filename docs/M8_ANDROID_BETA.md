# Android Beta Preparation

## Direct controlled testing

The candidate file is `build/m8/MythbeastSurvivors-0.2.0-beta.1-debug.apk`. It uses a local debug signer, stable package ID `io.github.bradyworld2024.mythbeastsurvivors`, version 0.2.0, build 2, and ARM64 Android 7.0 or later with OpenGL ES 3.0. It targets Android API 36. The local debug path is suitable for the developer's emulator and can be considered for a small trusted group after the release gates and explicit distribution approval. Use a private delivery channel and include the notices and SHA-256 checksum.

For the developer:

1. 使用已授权的 ARM64 测试设备，先确认现有版本、签名和包名。已有安装请原地更新，以保留存档。
2. 通过 USB 调试运行以下命令，或在设备上从获准的私有渠道打开 APK。若系统要求，临时允许该来源安装，完成后关闭该选项。
3. 签名不一致时，停止安装并确认应使用的签名身份。卸载或清除应用数据可能删除进度。
4. 首次启动后核对 Star Essence、永久强化、Hard 解锁和战绩。在飞行模式下再玩一局并重启，检查新进度和旧设置。

```sh
adb devices -l
adb -s '<authorized-serial>' install -r build/m8/MythbeastSurvivors-0.2.0-beta.1-debug.apk
adb -s '<authorized-serial>' shell am start -W \
  -n io.github.bradyworld2024.mythbeastsurvivors/com.godot.game.GodotAppLauncher
```

Build into a separate path to preserve the tested candidate and its checksum.

```sh
apk=build/m8/rebuild/MythbeastSurvivors-0.2.0-beta.1-debug.apk
tools="${ANDROID_BUILD_TOOLS_DIR:-$ANDROID_HOME/build-tools/36.1.0}"
bash scripts/build-android-debug.sh "$apk"
unzip -tq "$apk"
"$tools/apksigner" verify --verbose --print-certs "$apk"
"$tools/zipalign" -c -P 16 4 "$apk"
"$tools/aapt2" dump badging "$apk"
"$tools/aapt2" dump permissions "$apk"
"$tools/aapt2" dump xmltree "$apk" --file AndroidManifest.xml
shasum -a 256 "$apk"
```

This path was tested with a clean M7 APK followed by a same-signer build 2 update. Debug builds are debuggable and intended for local or explicitly approved trusted QA. Signatures from a different Android channel generally cannot update the current APK.

## Release APK and Play AAB

The matching Godot base release and Gradle source templates are installed locally. The project uses its prebuilt debug APK path. No established owner-controlled release/upload key or authorized Play Console session was supplied. A release APK and signed Play AAB remain blocked.

1. Confirm the developer account, app identity, stable signing path, and intended track. If a managed Play signing key already exists, use the approved upload key. Never place signing passwords or keystores in Git.
2. For a direct release APK, duplicate the Android preset as **Android Closed Beta APK** in an isolated project copy. Keep package, version code, minimum SDK, ARM64 and offline configuration. Select APK and supply an authorized release keystore in Godot's local export credentials. Export without **Export With Debug**.
3. For Play, install Godot's matching Android build template into the isolated copy from **Project > Install Android Build Template**. Duplicate the preset as **Android Play AAB**, enable the Gradle build, select AAB, retain the same identity and permissions, and use the approved upload signer. Build locally using `godot --headless --path . --export-release "Android Play AAB" build/MythbeastSurvivors.aab`, or use Godot's Export dialog.
4. Inspect the release APK with `apksigner`, `zipalign` and AAPT2. Inspect the AAB with `bundletool validate --bundle=<file>`, `bundletool dump manifest --bundle=<file> --module=base`, `jarsigner -verify -verbose -certs <file>`, and `shasum -a 256 <file>`. Confirm the expected upload signer and test Play-delivered updates with the actual Play signing identity when an approved track is available.
5. After explicit approval, open the existing app or create its app record in Play Console. Under **Test and release**, select the intended track, prepare the release, upload the signed AAB, enter the English Beta notes, resolve console validation, configure the approved group and feedback route, and release only to that approved track. Confirm the tester opt-in and delivery state from Play Console.

Internal testing is a limited QA track. Closed testing limits eligibility to selected testers. Open testing can be publicly discoverable. Production is public release. Google currently applies the 12 continuously opted-in testers for 14 days closed-test requirement to personal accounts created after November 13, 2023 seeking production access. The local session does not establish this account's type, date or eligibility. Current submissions require Android API 36 for standard phone apps, and the local APK targets API 36. Its metadata is evidence for the APK only. [Godot Android export](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_android.html) · [Google Play testing requirements](https://support.google.com/googleplay/android-developer/answer/14151465) · [Google Play target API](https://support.google.com/googleplay/android-developer/answer/11926878)
