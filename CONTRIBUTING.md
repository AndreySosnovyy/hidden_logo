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
python3 tool/check_readme_example.py
flutter analyze
flutter test
flutter pub publish --dry-run
```

The repository checker compares documentation with device and native manifests,
validates local documentation links and checks resource references. The README
checker compiles and runs its usage example with stand-ins for the two brand widgets.

Use Flutter 3.24.0's Dart formatter to match CI:

```sh
dart format --output=none --set-exit-if-changed .
```

## Check logo pixels against a cutout mask

From a repository checkout, install Pillow in a Python virtual environment and
run the optional PNG check with that environment's Python:

```sh
python -m pip install 'Pillow>=9.1'
python tool/pixel_check/test_compare.py
python tool/pixel_check/compare.py logo-on.png logo-off.png visibility.png
```

Capture two opaque 8-bit RGB or RGBA frames **before** applying the cutout.
Keep the background, rendering and color space identical and change only the
logo. Supply an independently measured 1-bit or 8-bit grayscale PNG on the
same physical pixel grid, with the same crop origin and orientation. Black is
fully hidden. The mask must include at least one exposed pixel. Any nonzero
value is at least partly exposed, including an antialiased edge. The command
checks the dimensions. Verify alignment against the capture source. The check
counts each exposed pixel where any RGB channel changed by at least one level.

Exit 0 means the logo changed pixels only inside the cutout. On a leak (exit 1),
the command prints the count, the first pixel in top-to-bottom, left-to-right
order (origin at top left), and a temporary PNG path. Open it to see the logo
frame at 8× on the left and the escaping pixels in white on the right. Unreadable
images, unsupported inputs and identical frames give exit 2. The self-test
above generates its own frames and checks a deliberate two-pixel shift.

## Example builds and CI

From `example/`, build the relevant target with `flutter build apk --debug`,
`flutter build web --release`, `flutter build ios --release --no-codesign`, or
`flutter build <macos|linux|windows> --release` on the matching host with its
Flutter toolchain installed. See the [example guide](example/README.md) for running it.

CI checks the minimum and current stable Flutter versions on Android, Web,
Linux, Windows and macOS. iOS uses CocoaPods from Flutter 3.24.0 and Swift Package
Manager from Flutter 3.27.0 on stable. The minimum Apple builds use Xcode 16.4;
the minimum Windows build uses Visual Studio 2022.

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
