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

## Preview the logo

On a supported iPhone simulator in portrait, take a screenshot using
Device → Trigger Screenshot. Compare it with the masked simulator view to check
that the logo fits behind the cutout. Rotate to landscape to check that it hides.

The example uses `LogoVisibilityMode.always`. Other platforms display only the
app body.

### Check the iOS app-switcher preview

On a supported iPhone in portrait, use the example's `App Bar` title as a
marker. Give each run a distinct title in [main.dart](lib/main.dart) and apply
the change before leaving the app so you can spot a stale card. Save a
screenshot of the switcher with the card and its app name in view. Record the
model, iOS version, title and visible logo.

1. Start with `always` and `isVisible: true`. Let the screen settle, go Home,
   then swipe up from the bottom and pause to open the switcher. Use this
   card as the reference for the logo.
2. Set `visibilityMode: LogoVisibilityMode.onlyInBackground`. Check that the
   logo is hidden in a foreground screenshot and inspect the card after the
   same transition. Repeat with `isVisible: false` and check that the new
   title is present and the logo is absent.
3. With `onlyInBackground` and the logo enabled, terminate the app and launch
   it from its icon (use a profile or release build on a physical iPhone).
   Go Home immediately, then inspect the card. Repeat just after the title
   first appears. Record whether each card shows the launch screen, the
   current title or an older screen, and whether it shows the logo.
4. With the logo enabled in `onlyInBackground`, change its color and dismiss
   an iOS permission prompt. After the app regains focus, go Home and inspect
   the card for the current screen and color.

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
