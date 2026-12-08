#!/usr/bin/env python3
"""Check package metadata and local file references. Accepts an optional repo path."""

import json
import re
import sys
from pathlib import Path
from urllib.parse import urlsplit


def value(path, pattern):
    matches = re.findall(pattern, path.read_text(encoding="utf-8"), re.MULTILINE)
    if len(matches) != 1:
        raise ValueError(f"{path}: expected one value matching {pattern}")
    return matches[0]


def check_manifests(root):
    package = root / "pubspec.yaml"
    example = root / "example/pubspec.yaml"
    podspec = root / "ios/hidden_logo.podspec"
    lockfile = root / "example/ios/Podfile.lock"
    swift = root / "ios/hidden_logo/Package.swift"

    package_version = value(package, r"^version:\s*(\S+)")
    pod_version = value(podspec, r"""s\.version\s*=\s*['"]([^'"]+)['"]""")
    locked_version = value(lockfile, r"^  - hidden_logo \(([^()\s]+)\):?$")
    if not package_version == pod_version == locked_version:
        raise ValueError(f"hidden_logo versions differ: pubspec.yaml {package_version}, "
                         f"podspec {pod_version}, Podfile.lock {locked_version}")

    for key in ("sdk", "flutter"):
        constraint = rf"""^  {key}:[ \t]*['"]([^'"\n]+)['"]"""
        if value(package, constraint) != value(example, constraint):
            raise ValueError(f"example/pubspec.yaml: {key} constraint differs from pubspec.yaml")

    pod_ios = value(podspec, r"""s\.platform\s*=\s*:ios,\s*['"]([\d.]+)['"]""")
    swift_ios = value(swift, r'\.iOS\("([\d.]+)"\)')
    if pod_ios != swift_ios:
        raise ValueError(f"iOS minimum differs: podspec {pod_ios}, Package.swift {swift_ios}")

    license_path = podspec.parent / value(podspec, r""":file\s*=>\s*['"]([^'"]+)['"]""")
    license_type = value(podspec, r""":type\s*=>\s*['"]([^'"]+)['"]""")
    license_text = license_path.read_text(encoding="utf-8")
    if license_type != "BSD-3-Clause" or not license_text.startswith("BSD 3-Clause License"):
        raise ValueError(f"{podspec}: license must match the BSD 3-Clause license in {license_path}")


def require_file(owner, target):
    if not (owner.parent / target).is_file():
        raise ValueError(f"{owner}: missing file {target}")


def check_references(root):
    for name in ("README.md", "CONTRIBUTING.md", "CHANGELOG.md",
                 "adding_new_iphones_support.md", "example/README.md"):
        doc = root / name
        for target in re.findall(r"\]\(([^)]+)\)", doc.read_text(encoding="utf-8")):
            link = urlsplit(target)
            if link.path and not link.scheme and not link.netloc:
                require_file(doc, link.path)

    manifest = root / "example/web/manifest.json"
    for icon in json.loads(manifest.read_text(encoding="utf-8"))["icons"]:
        require_file(manifest, icon["src"])
    for catalog in root.glob("example/*/Runner/Assets.xcassets/*/Contents.json"):
        for image in json.loads(catalog.read_text(encoding="utf-8")).get("images", []):
            if "filename" in image:
                require_file(catalog, image["filename"])


if __name__ == "__main__":
    if len(sys.argv) > 2:
        sys.exit("Usage: python3 tool/check_repository.py [repository-path]")
    root = Path(sys.argv[1]).resolve() if len(sys.argv) == 2 else Path(__file__).resolve().parents[1]
    try:
        check_manifests(root)
        check_references(root)
    except (OSError, ValueError, KeyError) as error:
        sys.exit(str(error))
    print("Package metadata and local file references match.")
