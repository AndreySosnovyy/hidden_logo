# Contributing

Open an [issue](https://github.com/AndreySosnovyy/hidden_logo/issues/new) or a pull
request describing the change. For new devices, follow the
[device support guide](adding_new_iphones_support.md).

## Local checks

Use Flutter 3.24.0 or later and Python 3.9 or later (standard library only).
From the repository root:

```sh
flutter pub get
python3 tool/check_repository.py
python3 tool/generate_cutout_profiles.py --check
python3 tool/check_readme_example.py
flutter analyze
flutter test
flutter pub publish --dry-run
```

The repository checker compares package versions, SDK constraints and iOS targets
and checks local file references. The README example test uses the documented import
and runs both logo builders. `flutter test` also compares the README device table
with the models supported by the plugin.

Use Flutter 3.24.0's Dart formatter to match CI:

```sh
dart format --output=none --set-exit-if-changed .
```

## Example builds and CI

From `example/`, build the relevant target with `flutter build apk --debug`,
`flutter build web --release`, `flutter build ios --release --no-codesign`, or
`flutter build <macos|linux|windows> --release` on the matching host with its
Flutter toolchain installed. See the [example guide](example/README.md) for running it.

For PRs and pushes to `main`, CI verifies repository metadata and selects checks
from the changed paths. A newer commit cancels the previous run of the same PR.
Use **CI result** as the required status check in branch protection.

| Change | Additional checks |
| --- | --- |
| Documentation and artwork | Changes to Dart snippets in the README run its usage example on both SDKs |
| `.pubignore`, changelog or license | Package dry run on both SDKs |
| Library Dart code | Format on minimum, analyze, tests, README example and package dry run on both SDKs |
| Tests or analysis options | Format on minimum, analyze and test on both SDKs |
| Native plugin or platform-specific example files | Builds for the affected platform |
| Shared platform stub | Dart checks and builds for all five stub platforms |
| Dependencies, shared example source, CI itself or an unclassified change | Full matrix |

For shared Dart changes, the full matrix covers platform-specific compilation
on the next nightly run. Run it manually to check a candidate earlier.

The full matrix also runs on version tags (`v*`), on **Run workflow**, and
at 02:37 UTC until a nightly run succeeds for the current `main` commit.
Before tagging a release, run **Flutter CI** manually on the candidate and
verify the successful run's SHA matches the commit to be tagged.

Linux jobs cache Flutter and pub dependencies. Android jobs also cache Gradle.
The Linux desktop builds reuse an Ubuntu 24.04 image layer with GTK and the C++
toolchain. BuildKit installs the packages on a cold cache.

The full matrix checks the minimum and current stable Flutter versions on Android, Web,
Linux, Windows and macOS. iOS uses CocoaPods from Flutter 3.24.0 and Swift Package
Manager from Flutter 3.27.0 on stable. The minimum Apple builds use Xcode 16.4;
the minimum Windows build uses Visual Studio 2022.

To verify the checked-in iOS example lockfile, use Flutter 3.24.0 and CocoaPods
1.16.2 on macOS. Run these commands from `example/` in a clean, disposable
checkout because `flutter pub get` can also rewrite `example/pubspec.lock`.

```sh
flutter precache --ios
flutter pub get
cd ios
pod install --deployment
```

After changing `ios/hidden_logo.podspec`, run `pod install` in `example/ios/`
with the same tools to refresh the lockfile. The `hidden_logo` checksum comes
from the plugin's podspec. Flutter generates its own podspec, so another SDK
version can produce a different `Flutter` checksum.

The checked-in Android example uses the Flutter 3.50+ toolchain. To build it
with Flutter 3.24–3.47, run `python3 tool/use_legacy_android_toolchain.py`
from the repository root in an isolated checkout before building the APK.
CI applies the same command in the minimum-SDK Android job.

Newer native toolchains may require higher example deployment targets than those declared by the plugin.
The workflow also validates GitHub Actions expressions with actionlint.

## Documentation and releases

Keep README focused on installation, usage and compatibility. Put contributor
instructions here, example instructions in `example/README.md`, and release
history in `CHANGELOG.md`. Keep package and podspec versions synchronized when
preparing a release. Publish only after the changes and checks are approved.
