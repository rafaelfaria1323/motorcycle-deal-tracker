import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(__file__))

import claude_format  # noqa: E402

SCRIPT = os.path.join(os.path.dirname(__file__), "claude_format.py")


class Repo(unittest.TestCase):
    """A repository with a resolved package (pkg) and one not resolved (app)."""

    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.root = os.path.realpath(self.dir.name)
        for package, resolved in (("pkg", True), ("app", False)):
            os.makedirs(f"{self.root}/{package}/lib/src")
            with open(f"{self.root}/{package}/pubspec.yaml", "w") as f:
                f.write(f"name: {package}\nenvironment:\n  sdk: ^3.0.0\n")
            if resolved:
                os.makedirs(f"{self.root}/{package}/.dart_tool")
                with open(f"{self.root}/{package}/.dart_tool/package_config.json", "w") as f:
                    json.dump({"configVersion": 2, "packages": [{
                        "name": package, "rootUri": "../", "packageUri": "lib/",
                        "languageVersion": "3.0"}]}, f)

    def tearDown(self):
        self.dir.cleanup()

    def write(self, rel, text="void main(){print( 1 );}\n"):
        path = f"{self.root}/{rel}"
        with open(path, "w") as f:
            f.write(text)
        return path

    def event(self, path, tool="Edit"):
        return {"tool_name": tool, "tool_input": {"file_path": path}, "cwd": self.root}


class FileToFormat(Repo):
    def test_a_dart_file_of_a_resolved_package(self):
        path = self.write("pkg/lib/src/a.dart")
        for tool in ("Edit", "Write", "MultiEdit"):
            with self.subTest(tool=tool):
                self.assertEqual(claude_format.file_to_format(self.event(path, tool), self.root), path)

    def test_a_relative_path(self):
        path = self.write("pkg/lib/src/a.dart")
        self.assertEqual(claude_format.file_to_format(self.event("pkg/lib/src/a.dart"), self.root), path)

    def test_nothing_else(self):
        cases = {
            "unresolved package": self.event(self.write("app/lib/a.dart")),
            "not dart": self.event(self.write("pkg/lib/a.txt")),
            "other tool": self.event(self.write("pkg/lib/b.dart"), "Read"),
            "missing file": self.event(f"{self.root}/pkg/lib/gone.dart"),
            "outside the repository": self.event("/tmp/elsewhere/x.dart"),
            "no package": self.event(self.write("loose.dart")),
            "no path": {"tool_name": "Edit", "tool_input": {}},
        }
        for name, event in cases.items():
            with self.subTest(name):
                self.assertIsNone(claude_format.file_to_format(event, self.root))


@unittest.skipUnless(shutil.which("dart"), "needs dart on PATH")
class Hook(Repo):
    """The script as Claude Code runs it."""

    def run_hook(self, event):
        return subprocess.run(
            [sys.executable, SCRIPT], input=json.dumps(event), capture_output=True,
            text=True, check=False, env={**os.environ, "CLAUDE_PROJECT_DIR": self.root},
        )

    def test_formats_a_resolved_packages_file(self):
        path = self.write("pkg/lib/src/a.dart")
        done = self.run_hook(self.event(path))
        self.assertEqual(done.returncode, 0, done.stderr)
        with open(path) as f:
            self.assertEqual(f.read(), "void main() {\n  print(1);\n}\n")

    def test_leaves_an_unresolved_packages_file(self):
        path = self.write("app/lib/a.dart")
        self.assertEqual(self.run_hook(self.event(path)).returncode, 0)
        with open(path) as f:
            self.assertEqual(f.read(), "void main(){print( 1 );}\n")

    def test_a_file_that_does_not_parse_is_reported(self):
        path = self.write("pkg/lib/src/a.dart", "void main( {\n")
        done = self.run_hook(self.event(path))
        self.assertEqual(done.returncode, 2)
        self.assertIn("dart format", done.stderr)

    def test_broken_input_warns(self):
        done = subprocess.run([sys.executable, SCRIPT], input="x", capture_output=True,
                              text=True, check=False)
        self.assertEqual(done.returncode, 1)


if __name__ == "__main__":
    unittest.main()
