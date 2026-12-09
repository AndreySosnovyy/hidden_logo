# hidden_logo example

A Cupertino app with separate notch and Dynamic Island logos.

## Run

From this directory, with Flutter 3.24.0 or later:

```sh
flutter pub get
flutter devices
flutter run -d <device-id>
```

For iOS, complete Xcode setup and install a simulator runtime. Use CocoaPods with
Flutter 3.24 or Swift Package Manager with Flutter 3.27 or later on stable.
A physical iPhone also needs a development team and signing configured in Xcode.

For Android on Flutter 3.24–3.47, apply the
[legacy Android toolchain instructions](../CONTRIBUTING.md#example-builds-and-ci)
before running the example.

## Preview the logo

On a supported iPhone simulator in portrait, take a screenshot using
Device → Trigger Screenshot. Compare it with the masked simulator view to check
that the logo fits behind the cutout. Rotate to landscape to check that it hides.

The example uses `LogoVisibilityMode.always`. Other platforms display only the
app body.

### Check the iOS app-switcher preview

Give each launch a visible timestamp. In [main.dart](lib/main.dart), add
`final launchId = DateTime.now().toIso8601String();` at file scope, remove
`const` before `CupertinoPageScaffold` and replace `child: SizedBox.shrink()`
with `child: Center(child: Text(launchId))`. Use a supported iPhone in
portrait. After changing the mode, visibility flag or logo, stop the app and
start a new run with those changes. Hot reload keeps the previous timestamp.
For settled runs, note the new timestamp before going Home. Save each switcher
card with the app name in view and record the model, iOS version and logo.

1. Start with `always` and `isVisible: true`. Let the screen settle, go Home,
   then swipe up from the bottom and pause to open the switcher. Use this
   card as the reference only if it shows the current timestamp and logo.
2. Set `visibilityMode: LogoVisibilityMode.onlyInBackground`. Check that the
   logo is hidden in a foreground screenshot. After the same transition, look
   for the logo in the current card and record whether iOS captured it.
   Repeat with `isVisible: false` and check that the current timestamp is
   present and the logo is absent. A stale or missing card is inconclusive.
3. With `onlyInBackground` and the logo enabled, terminate the app and launch
   it from its icon (use a profile or release build on a physical iPhone).
   Go Home immediately, then inspect the card. Resume the app to read that
   launch's timestamp. Terminate and launch again, this time going Home just
   after the timestamp appears. Record whether each card shows the launch
   screen, the current timestamp or an older screen, and whether it shows the logo.
4. With the logo enabled in `onlyInBackground`, change its color and dismiss
   an iOS permission prompt. Confirm in a foreground screenshot that the
   prompt and logo have disappeared. Go Home and check whether the card
   shows the current timestamp and new logo color with the prompt dismissed.

For step 4, the stock example can request notification permission in a local
test build. Use an install that has never requested it. Import
`UserNotifications` in [AppDelegate.swift](ios/Runner/AppDelegate.swift) and
insert this before `return super.application(...)`, then rebuild and launch:

```swift
DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
  UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) { _, _ in }
}
```

iOS chooses when to capture the app. Repeat timing-sensitive cases on a
physical iPhone before drawing conclusions about that device.

[Package usage and supported models](../README.md) ·
[Development and build checks](../CONTRIBUTING.md)
