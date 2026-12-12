import os
import unittest
from unittest.mock import patch

from select_checks import ALL, checks_for, readme_inputs, selected_for_event, workflow_outputs


class RoutingTests(unittest.TestCase):
    def test_docs_only(self):
        for path in ("example/README.md", "CONTRIBUTING.md", "docs/readme-art/logo.svg"):
            self.assertEqual(checks_for([path]), set())

    def test_readme_code_and_packaging(self):
        self.assertEqual(checks_for(["README.md"], readme_changed=False), set())
        self.assertEqual(checks_for(["README.md", ".pubignore"]), {"readme", "package"})
        self.assertEqual(checks_for(["CHANGELOG.md"]), {"package"})
        self.assertEqual(readme_inputs("Heading\n```dart\ncode\n```"), ([], ["code\n"], []))

    def test_dart_and_native_changes_combine(self):
        self.assertEqual(checks_for(["lib/src/base.dart", "ios/hidden_logo.podspec"]),
                         {"test", "readme", "package", "ios"})
        self.assertEqual(checks_for(["test/fixtures/mask.json"]), {"test"})

    def test_pixel_tool_uses_only_the_plan_job(self):
        for path in ("tool/pixel_check/compare.py", "tool/pixel_check/test_compare.py"):
            self.assertEqual(checks_for([path]), {"pixel"})
            self.assertEqual(workflow_outputs(checks_for([path]))["jobs"], [])
        self.assertEqual(checks_for(["tool/pixel_check/compare.py", ".pubignore"]),
                         {"pixel", "package"})
        self.assertIn("pixel", ALL)

    def test_readme_import_and_model_rows_are_ci_inputs(self):
        for before, after in [
            ("Use `package:hidden_logo/hidden_logo.dart`.", "Use `package:hidden_logo/missing.dart`."),
            ("| X | 14 Pro |", "| XX | 14 Pro |"),
            ("```dart  \na\n```", "```dart  \nb\n```"),
        ]:
            with self.subTest(before=before):
                self.assertNotEqual(readme_inputs(before), readme_inputs(after))
        self.assertEqual(readme_inputs("Old caption"), readme_inputs("New caption"))

    def test_platforms(self):
        for platform in ("android", "ios", "web", "linux", "windows", "macos"):
            self.assertEqual(checks_for([f"example/{platform}/file"]), {platform})
        self.assertEqual(checks_for(["tool/use_legacy_android_toolchain.py"]), {"android"})
        self.assertEqual(checks_for(["lib/hidden_logo_stub.dart"]),
                         {"test", "readme", "package", "android", "web", "linux", "macos", "windows"})

    def test_unknown_and_shared_inputs_run_everything(self):
        for path in ("pubspec.yaml", "example/pubspec.lock", "example/lib/main.dart",
                     ".github/workflows/main.yml", "tool/check_repository.py",
                     "new-project-file", "lib/native/bridge.swift"):
            self.assertEqual(checks_for([path]), ALL)

    def test_all_platforms_and_dart_still_select_the_full_matrix(self):
        checks = checks_for(["lib/hidden_logo_stub.dart", "ios/hidden_logo.podspec"])
        self.assertIn("pixel", checks)
        self.assertTrue(workflow_outputs(checks)["full"])

    def test_rename_checks_both_old_and_new_paths(self):
        self.assertEqual(checks_for(["example/linux/a", "example/windows/a"]),
                         {"windows", "linux"})


class EventTests(unittest.TestCase):
    def test_tag_and_manual_runs(self):
        with patch.dict(os.environ, GITHUB_REF_TYPE="tag"):
            self.assertEqual(selected_for_event("push"), ALL)
        self.assertEqual(selected_for_event("workflow_dispatch"), ALL)

    @patch.dict(os.environ, GITHUB_REF_TYPE="branch", DIFF_BASE="base")
    def test_pull_request_and_main_checks(self):
        for paths, pr_checks, main_checks in [
            (["lib/src/base.dart"], {"test", "readme", "package"}, ALL),
            (["example/windows/runner/main.cpp"], {"windows"}, ALL),
            (["CONTRIBUTING.md"], set(), set()),
            (["README.md", "CHANGELOG.md"], {"readme", "package"}, {"readme", "package"}),
            (["tool/check_readme_example.py"], {"readme"}, ALL),
            (["README.md", "ios/Classes/Plugin.swift"], {"readme", "ios"}, ALL),
        ]:
            with self.subTest(paths=paths), patch("select_checks.changed_inputs", return_value=(paths, True)):
                self.assertEqual(selected_for_event("pull_request"), pr_checks)
                self.assertEqual(selected_for_event("push"), main_checks)

    def test_jobs_for_empty_and_single_platform_selections(self):
        self.assertEqual(workflow_outputs(set())["jobs"], [])
        output = workflow_outputs({"windows", "readme"})
        self.assertEqual(set(output["jobs"]), {"desktop-build", "analyze-and-test"})
        self.assertEqual(output["desktop"], ["windows"])
        self.assertTrue(workflow_outputs(ALL)["full"])
