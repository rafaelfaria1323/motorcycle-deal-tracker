#!/usr/bin/env python3
"""Claude Code PostToolUse hook (.claude/settings.json): `dart format` on
each Dart file Claude edits or writes, so `make collector-lint` (format
check) never fails on a file Claude left.

Formats only files of a package whose dependencies are resolved
(`.dart_tool/package_config.json` beside its pubspec.yaml): the formatter
reads the package's language version and `analysis_options.yaml` from
there, and without them it formats differently from the committed code.
So the collector in a cloud session (the session hook runs `dart pub get`),
the app where Flutter has run `flutter pub get`, never the app in the sandbox.

Reads the hook's JSON on stdin. Exit 0: formatted, or nothing to do (no
Dart file, no resolved package, no `dart` on PATH). Exit 2 with the
formatter's error on stderr when the file doesn't parse, so Claude sees it.
"""

from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
from typing import Optional

_FILE_TOOLS = {"Edit", "Write", "MultiEdit"}


def package_of(path: str, root: str) -> Optional[str]:
    """The folder of the nearest pubspec.yaml above path, within root."""
    folder = os.path.dirname(path)
    while True:
        if os.path.isfile(os.path.join(folder, "pubspec.yaml")):
            return folder
        if folder == root or os.path.dirname(folder) == folder:
            return None
        folder = os.path.dirname(folder)


def file_to_format(event: dict, root: str) -> Optional[str]:
    """The Dart file this tool call changed, when it should be formatted."""
    if event.get("tool_name") not in _FILE_TOOLS:
        return None
    path = (event.get("tool_input") or {}).get("file_path")
    if not path or not path.endswith(".dart"):
        return None
    path = os.path.realpath(os.path.join(event.get("cwd") or root, path))
    if os.path.commonpath([path, root]) != root or not os.path.isfile(path):
        return None
    package = package_of(path, root)
    if package is None:
        return None
    if not os.path.isfile(os.path.join(package, ".dart_tool", "package_config.json")):
        return None
    return path


def main() -> int:
    try:
        event = json.load(sys.stdin)
        root = os.path.realpath(
            os.environ.get("CLAUDE_PROJECT_DIR") or event.get("cwd") or os.getcwd())
        path = file_to_format(event, root)
    except Exception as error:  # noqa: BLE001 - a broken hook must not get in the way
        print(f"claude_format.py failed: {error}", file=sys.stderr)
        return 1
    dart = shutil.which("dart")
    if path is None or dart is None:
        return 0
    done = subprocess.run(
        [dart, "format", "--output=write", path],
        cwd=os.path.dirname(path), capture_output=True, text=True, check=False,
    )
    if done.returncode != 0:
        print(f"dart format {path} failed:\n{done.stderr or done.stdout}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
