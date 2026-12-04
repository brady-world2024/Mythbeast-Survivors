# iOS Beta Preparation

| Item | Current state |
| --- | --- |
| macOS and Xcode | Apple Silicon Mac, Xcode 26.4 (17E192), iOS 26.4 SDK, first-launch check succeeded. |
| Godot tooling | Godot 4.7.2 and matching iOS templates are installed. The checked-in preset enables project-only export. |
| Product identity | Mythbeast Survivors, `io.github.bradyworld2024.mythbeastsurvivors`, marketing version 0.2.0, build 2, iOS 15.0 minimum, iPhone portrait. |
| Team and account | No authorized Team ID, zero local valid code-signing identities, and no connected/paired device reported. Membership and App Store Connect access are unverified. |
| Candidate artifact | The current wrapper refuses an empty Team ID. Xcode project export, game compilation, signing, archive, on-device tests and TestFlight remain blocked or unverified. |

The App Store Connect SDK rule in force for this audit requires Xcode 26 or later and iOS 26 SDK or later. The installed toolchain satisfies that part of the prerequisite. [Apple current SDK requirements](https://developer.apple.com/news/upcoming-requirements/) · [Godot iOS export](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_ios.html)

## Authorized device build

Use the real Team ID selected in Xcode. Xcode Personal Team provisioning may support the developer's own device, while TestFlight requires an active Apple Developer Program team and App Store Connect permissions. Personal Team has provisioning limitations. [Apple membership options](https://developer.apple.com/support/compare-memberships/) · [Xcode device development](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices)

```sh
xcodebuild -checkFirstLaunchStatus
xcrun --sdk iphoneos --show-sdk-version
GODOT_IOS_TEAM_ID='<approved-team-id>' bash scripts/export-ios.sh build/m8/ios-dev
xcodebuild -list -project build/m8/ios-dev/MythbeastSurvivors.xcodeproj
```

Use Xcode to select the actual team and an authorized connected iPhone. Confirm device trust and Developer Mode on the iPhone when requested. Build, install, and launch in Xcode. For a compilation-only check, use the discovered scheme with `-destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build`. An unsigned build cannot establish on-device launch or TestFlight readiness.

## TestFlight archive workflow

1. Use a private isolated project copy. Configure the existing iOS preset with the approved team, existing bundle ID, release signing and project-only export. Keep export credentials private. In the Godot Export dialog disable **Export With Debug** and export the Xcode project with the release template. The tracked wrapper's default Debug export is for development.
2. Inspect the exported Xcode scheme, target, deployment minimum, marketing version, build and appropriate distribution team. Archive the release project with Xcode **Product > Archive** for a generic iOS device, or use the commands below after configuring the signer.

```sh
xcodebuild -list -project '<exported-project.xcodeproj>'
xcodebuild -project '<exported-project.xcodeproj>' -scheme '<app-scheme>' \
  -configuration Release -destination 'generic/platform=iOS' \
  -archivePath build/m8/MythbeastSurvivors.xcarchive archive
archive=build/m8/MythbeastSurvivors.xcarchive
plutil -p "$archive/Info.plist"
find "$archive/Products/Applications" -name PrivacyInfo.xcprivacy -print
codesign --verify --deep --strict --verbose=2 '<app-path-in-archive>'
codesign -d --entitlements :- '<app-path-in-archive>'
otool -L '<app-executable-in-archive>'
```

3. Review the built app Info.plist, provisioning, privacy manifests, linked dependencies and entitlements. Inspect the app's actual encryption use and OS/SDK dependencies and answer the App Store Connect export-compliance questions accurately. Any submission using Xcode Organizer requires the developer's approval. [Apple export compliance](https://developer.apple.com/help/app-store-connect/manage-app-information/overview-of-export-compliance/) · [Apple upload builds](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/)
4. After explicit approval, validate in Organizer, distribute to the authorized App Store Connect record, and confirm build processing. Add the English Beta notes and approved contact. Start with authorized internal team testers if available. Create the external group only on approval. The first build for external testing goes through TestFlight App Review before delivery. [Apple TestFlight overview](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview/) · [Apple external testers](https://developer.apple.com/help/app-store-connect/test-a-beta-version/invite-external-testers/)

**What to Test**

Play Whispering Grove on Normal, try different upgrades, and watch for the Ancient Grove Beast's attack warnings. Try airplane mode and resume after leaving the game in the background. Tell us if a restart or compatible update changes your progress or settings. Use [approved feedback channel].
