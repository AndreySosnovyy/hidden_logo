"""Select Flutter CI checks for the tree that Actions actually checks out."""

import json
import os
import re
import subprocess
from pathlib import Path

DESKTOP = {"linux", "macos", "windows"}
PLATFORMS = DESKTOP | {"android", "ios", "web"}
DART = {"test", "readme", "package"}
FLUTTER_CHECKS = PLATFORMS | DART
ALL = FLUTTER_CHECKS | {"pixel"}


def checks_for(paths, readme_changed=True):
    checks = set()
    for path in paths:
        parts = path.split("/")
        if path == "README.md":
            if readme_changed:
                checks.add("readme")
        elif path in {".pubignore", "CHANGELOG.md", "LICENSE"}:
            checks.add("package")
        elif path in {"AGENTS.md", "CONTRIBUTING.md", "example/README.md",
                      "adding_new_iphones_support.md", "readme_welcome_image.png"} or parts[0] == "docs":
            continue
        elif path == "lib/hidden_logo_stub.dart":
            checks.update(DART | (PLATFORMS - {"ios"}))
        elif parts[0] == "lib" and path.endswith(".dart"):
            checks.update(DART)
        elif parts[0] == "test" or path in {"analysis_options.yaml", "example/analysis_options.yaml"}:
            checks.add("test")
        elif parts[0] == "ios":
            checks.add("ios")
        elif len(parts) > 2 and parts[0] == "example" and parts[1] in PLATFORMS:
            checks.add(parts[1])
        elif path == "tool/use_legacy_android_toolchain.py":
            checks.add("android")
        elif path == "tool/check_readme_example.py":
            checks.add("readme")
        elif path.startswith("tool/pixel_check/"):
            checks.add("pixel")
        else:
            return ALL
    return ALL if FLUTTER_CHECKS <= checks else checks


def readme_inputs(text):
    imports = re.findall(r"`package:hidden_logo/[\w./-]+\.dart`", text)
    snippets = re.findall(r"^```dart[ \t]*\n(.*?)^```[ \t]*$", text, re.MULTILINE | re.DOTALL)
    # Keep whole table paragraphs: a blank line can end the device table early.
    tables = [block for block in re.split(r"\n[ \t]*\n", text) if "|" in block]
    return imports, snippets, tables


def changed_checks(base):
    if not base or base == "0" * 40:
        return ALL
    try:
        # A multi-commit push can start before the shallow checkout's parents.
        if subprocess.run(["git", "cat-file", "-e", f"{base}^{{commit}}"],
                          stderr=subprocess.DEVNULL).returncode:
            subprocess.run(["git", "fetch", "--no-tags", "--depth=1", "origin", base], check=True)
        names = subprocess.check_output(["git", "diff", "--no-renames", "--name-only",
                                         "-z", base, "HEAD", "--"])
        paths = os.fsdecode(names).split("\0")[:-1]
        readme_changed = False
        if "README.md" in paths:
            previous = subprocess.check_output(["git", "show", f"{base}:README.md"], text=True)
            readme_changed = readme_inputs(previous) != readme_inputs(Path("README.md").read_text())
        return checks_for(paths, readme_changed)
    except (OSError, UnicodeError, subprocess.CalledProcessError) as error:
        print(f"Cannot determine the complete diff ({error}). Selecting all checks.")
        return ALL


def selected_for_event(event):
    if event == "schedule":
        # A missed or failed night must be retried even when main has not moved.
        try:
            runs = subprocess.check_output([
                "gh", "run", "list", "--workflow", "main.yml", "--event", "schedule",
                "--branch", os.environ["GITHUB_REF_NAME"], "--commit", os.environ["GITHUB_SHA"],
                "--status", "success", "--limit", "1", "--json", "databaseId",
            ], text=True)
            if json.loads(runs):
                print("A nightly run has already passed on this commit.")
                return set()
        except (OSError, ValueError, subprocess.CalledProcessError) as error:
            print(f"Cannot confirm the previous nightly run ({error}). Selecting all checks.")
    elif event == "pull_request" or (event == "push" and os.environ["GITHUB_REF_TYPE"] == "branch"):
        return changed_checks(os.environ["DIFF_BASE"])
    return ALL


def workflow_outputs(checks):
    desktop = sorted(checks & DESKTOP)
    jobs = [f"{platform}-build" for platform in sorted(checks & {"android", "ios", "web"})]
    if desktop:
        jobs.append("desktop-build")
    if checks & DART:
        jobs.append("analyze-and-test")
    return {"jobs": jobs, "desktop": desktop, "checks": sorted(checks), "full": checks == ALL}


if __name__ == "__main__":
    outputs = workflow_outputs(selected_for_event(os.environ["GITHUB_EVENT_NAME"]))
    print(json.dumps(outputs))
    with open(os.environ["GITHUB_OUTPUT"], "a") as out:
        for name, value in outputs.items():
            print(f"{name}={json.dumps(value)}", file=out)
