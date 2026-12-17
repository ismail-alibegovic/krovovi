# KROVOVI: native iPhone playtest

The repository already contains the iOS export preset, existing Team ID and
`com.ismailalibegovic.krovovi` bundle ID. The export target is an **unsigned
Xcode project**, not an IPA. Keep all exported files together; the
`.xcodeproj` depends on the accompanying framework, data and asset folders.

## Install on your own iPhone

1. On a Mac, install and open full Xcode, then install Godot 4.8 stable and
   matching export templates. Add your Apple Account in **Xcode → Settings →
   Accounts**. A free account can use **Personal Team** for device testing.
2. Export with Godot's existing **iOS** preset (Debug), or open the supplied
   Xcode project package. If exporting from a freshly cloned project:
   ```sh
   mkdir -p builds/ios
   godot --headless --path . --editor --import
   godot --headless --path . --export-debug iOS builds/ios/Krovovi.xcodeproj
   open builds/ios/Krovovi.xcodeproj
   ```
3. Connect and unlock the iPhone. Tap **Trust** if prompted. In Xcode select the
   Krovovi target, **Signing & Capabilities → Automatically manage signing**,
   and your **Personal Team**. Keep the existing bundle ID for the owner's team;
   if Xcode reports it's unavailable on your team, use a unique reverse-DNS ID.
4. Select the physical iPhone in the run destination and press **Run**. Enable
   **Settings → Privacy & Security → Developer Mode** if prompted; restart
   and confirm on the phone. Launch Krovovi from its Home Screen icon.
5. Apple's free Personal Team provisioning expires after 7 days. Rebuild and
   reinstall from Xcode to continue testing; do not delete the app merely to
   renew it. Paid membership is not needed for this local test, but TestFlight
   and App Store distribution are outside this workflow.

[Apple: device testing](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices) ·
[Apple: Personal Team limits](https://developer.apple.com/help/account/basics/about-your-developer-account/) ·
[Godot: iOS export](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_ios.html)

## Device acceptance checklist

Run against the signed native app, not the web build or an emulated viewport.
Record model, iOS version, build SHA, and whether the phone was in Low Power Mode.

- Start cold five times; record tap-to-menu times. Hold and release with one
  finger; test delayed release, two fingers and a system gesture interrupt.
- Verify top pause button, bottom hints, and result screens clear the notch,
  Dynamic Island and home indicator on a small and a tall device.
- Confirm sound/effects controls by ear and test haptics on a supported phone.
- Background during charge and during flight; return to an explicitly paused
  state. Resume without a phantom jump or double count.
- Finish main, open bonus and score on each. Force quit then reopen; both
  records and the unlock must persist. Retry must reset in-run counters only.
- Play repeatedly for 10 minutes. Use Xcode's performance/memory gauges or
  Instruments to record sustained FPS and working memory, and check for
  growth between restarts. None of these device numbers are inferred from
  Chromium or measured by the Godot headless simulation.
