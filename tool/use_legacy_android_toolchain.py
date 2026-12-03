"""Use the Android example toolchain for Flutter versions before 3.50."""

from pathlib import Path
import re


def select_version(text: str, pattern: str, version: str) -> str:
    updated, count = re.subn(
        pattern, lambda match: match[1] + version + match[2], text
    )
    if count != 1:
        raise ValueError(f"Expected one Android version declaration: {pattern}")
    return updated


def main() -> None:
    android = Path(__file__).resolve().parents[1] / "example" / "android"
    settings = android / "settings.gradle"
    wrapper = android / "gradle" / "wrapper" / "gradle-wrapper.properties"

    # Validate all declarations before writing either of the two files.
    plugins = settings.read_text()
    plugins = select_version(
        plugins, r'(id "com\.android\.application" version ")[\d.]+(")', "8.11.1"
    )
    plugins = select_version(
        plugins, r'(id "org\.jetbrains\.kotlin\.android" version ")[\d.]+(")', "2.2.20"
    )
    distribution = select_version(
        wrapper.read_text(), r"(/distributions/gradle-)[\d.]+(-all\.zip)", "8.14.3"
    )
    settings.write_text(plugins)
    wrapper.write_text(distribution)


if __name__ == "__main__":
    main()
