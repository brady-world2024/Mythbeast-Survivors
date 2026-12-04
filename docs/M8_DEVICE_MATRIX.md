# M8 Device Matrix

| Target or required category | Actual configuration | Coverage and pending acceptance |
| --- | --- | --- |
| Android current / tall | Android 16 API 36 ARM64 emulator, `sdk_gphone64_arm64`, 1080 × 2400, SwiftShader ANGLE, Compatibility, audio output disabled | Fresh M7 install, build 1→2 update, portrait menu, touch combat, Level Up, defeat, background pause, save and offline purchase passed. Real audio, full native Boss clear and physical frame pacing remain unverified. |
| Android alternate aspect and safe area | Godot rendered portrait preview and synthetic safe-area tests | Layout and interaction support evidence only. Check a physical short or narrow phone and a cutout or gesture-inset phone. |
| Android mid-range and lower-performance hardware | No authorized physical device detected | Check the build on ARM64 hardware, a different GPU driver, and the oldest available supported Android version. Android 7.0/API 24 is the manifest minimum. |
| iPhone modern inset and alternate size | No authorized physical device detected | Test small and large portrait sizes, modern safe-area insets, system interruptions, audio, offline operation, restart and update on authorized devices. The configured minimum is iOS 15.0. |
| iOS simulator | Installed simulator engine slices were previously reported x86_64-only. Current build and startup are unverified. | Treat any future simulator result as supplemental. |
| Desktop QA | This Apple Silicon Mac, Godot 4.7.2 Compatibility | Automated navigation, keyboard and synthesized touch, safe-area edge cases, both Boss phases and audio bus/lifecycle logic. Native mobile evidence is the first row only. |

## Physical acceptance run

1. Record build, Android/iOS version, device class, display configuration and graphics path. Use an authorized test device and compatible in-place update. Keep existing data.
2. Start on airplane mode with Wi-Fi and cellular data off. Check tall and compact layouts, readable tap targets, one-finger drag and release, and all Level Up cards.
3. Complete a Normal run, observe both Boss phases and warnings, and replay. Verify Hard, a purchase, best records and settings after cold restart.
4. Background mid-drag and during an upgrade choice. Return, verify the timer and joystick state, check audio recovery by listening, and resume deliberately.
5. Measure sustained frame pacing, app memory, launch latency, and thermals on the physical device. Repeat multiple runs. Record failures with the [bug report template](BUG_REPORT_TEMPLATE.md).
