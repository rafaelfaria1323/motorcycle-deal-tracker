#!/usr/bin/env python3
"""Claude Code PreToolUse hook (.claude/settings.json): refuses changes the
project's rules forbid, before they happen.

  - A migration already on main may be live: never changed, renamed or
    deleted (CLAUDE.md, "Migrations"; tool/check_migrations.sh checks the
    same in CI, this stops it at the edit).
  - A new migration is named <14-digit version>_<name>.sql and sorts after
    main's latest.
  - Secrets and sellers' data are never written: `.env` files (but
    `*.example*`), the fetch state, the saved pages.

Reads the hook's JSON on stdin. Exit 2 with the reason on stderr refuses
the call (Claude sees the reason); exit 0 lets it through. Any error of the
guard itself lets the call through with a warning (exit 1), so a broken
guard never blocks work.

"Main" is origin/main, else main; with neither, every migration committed
on HEAD counts as on main (the cautious side).
"""

from __future__ import annotations

import json
import os
import re
import shlex
import subprocess
import sys
from typing import Iterable, Optional

MIGRATIONS = "supabase/migrations"
_MIGRATION_NAME = re.compile(r"^(\d{14})_[a-z0-9_]+\.sql$")
# A migration as Bash may name it: with its folder, or bare after a cd.
_MIGRATION_IN_COMMAND = re.compile(r"(?:supabase/migrations/)?(\d{14}_[A-Za-z0-9_]+\.sql)")
# Commands that change or remove the files they name.
_WRITING_PROGRAMS = {"rm", "mv", "truncate", "tee", "shred", "unlink"}
_PREFIXES = {"sudo", "env", "command", "xargs", "nohup", "time"}
# Commands that write to their last argument (the sources are only read).
_COPYING_PROGRAMS = {"cp", "install", "ln", "rsync"}
_FILE_TOOLS = {"Edit", "Write", "MultiEdit", "NotebookEdit"}


def secret_reason(rel: str) -> Optional[str]:
    """Why Claude must not write this repository path, or None."""
    name = os.path.basename(rel)
    if (name == ".env" or name.startswith(".env.")) and ".example" not in name:
        return f"{rel} holds secrets (CLAUDE.md: local secrets); edit it yourself."
    if rel.startswith("collector/") and name.startswith(".fetch_state") and ".json" in name:
        return f"{rel} is the fetch state: written only by the fetcher, never by hand."
    if rel.startswith(("collector/samples/standvirtual/", "collector/samples/olx/")):
        return f"{rel} is a saved page: it holds sellers' contact details."
    return None


def migration_reason(rel: str, on_main: set[str], creating: bool) -> Optional[str]:
    """Why this change to a repository path breaks the migration rules, or None."""
    if os.path.dirname(rel) != MIGRATIONS or not rel.endswith(".sql"):
        return None
    name = os.path.basename(rel)
    if name in on_main:
        return (
            f"{rel} is already on main and may be live: never change, rename or "
            "delete it. Add a new migration instead (/new-migration)."
        )
    if not creating:
        return None
    match = _MIGRATION_NAME.match(name)
    if not match:
        return f"{rel}: name a migration <14-digit version>_<lowercase_name>.sql."
    latest = latest_version(on_main)
    if latest and match.group(1) <= latest:
        return (
            f"{rel}: version {match.group(1)} must sort after main's latest "
            f"migration ({latest}); `supabase db push` refuses older versions."
        )
    return None


def latest_version(names: Iterable[str]) -> Optional[str]:
    versions = [m.group(1) for m in map(_MIGRATION_NAME.match, names) if m]
    return max(versions) if versions else None


def bash_reasons(command: str, on_main: set[str], root: str, cwd: str) -> list[str]:
    """Why this shell command breaks the rules: a writing command, or a
    redirection, that names a protected file; a copy, `dd` or redirection
    onto one; a new migration created by the shell, named or ordered wrong."""
    reasons = []
    for target in write_targets(command):
        rel = _relative(target, root, cwd)
        if rel is None:
            continue
        creating = not os.path.exists(os.path.join(root, rel))
        reasons += [secret_reason(rel), migration_reason(rel, on_main, creating)]
    writes = writes_files(command)
    for name in sorted({m.group(1) for m in _MIGRATION_IN_COMMAND.finditer(command)}):
        if name in on_main and (writes or _redirects_to(command, name)):
            reasons.append(migration_reason(f"{MIGRATIONS}/{name}", on_main, False))
    for word in _words(command):
        rel = _relative(word, root, cwd)
        if rel is None:
            continue
        reason = secret_reason(rel)
        if reason and (writes or _redirects_to(command, os.path.basename(rel))):
            reasons.append(reason)
    return [r for r in dict.fromkeys(reasons) if r]


def writes_files(command: str) -> bool:
    """Whether any simple command in this line changes or removes files."""
    for segment in re.split(r"[;&|()\n`]+", command):
        try:
            words = shlex.split(segment)
        except ValueError:
            words = segment.split()
        while words and (words[0] in _PREFIXES or re.match(r"^[A-Za-z_]\w*=", words[0])):
            words = words[1:]
        if not words:
            continue
        program, args = os.path.basename(words[0]), words[1:]
        if program in _WRITING_PROGRAMS:
            return True
        if program == "git":
            sub = _git_subcommand(args)
            if sub in {"rm", "mv"}:
                return True
        if program in {"sed", "perl"} and any(
            a == "--in-place" or a.startswith("--in-place=")
            or re.match(r"^-[A-Za-z]*i", a) for a in args
        ):
            return True
        if program == "find" and ("-delete" in args or "-exec" in args):
            return True
    return False


def write_targets(command: str) -> list[str]:
    """The paths this line writes to: redirections, the destination of a
    copy (a folder ending in / takes each source's name), `dd of=`."""
    targets = [m.group(1) for m in re.finditer(r"(?<![0-9&])>>?\|?\s*['\"]?([^\s'\";&|)]+)", command)]
    for segment in re.split(r"[;&|()\n`]+", command):
        try:
            words = shlex.split(segment)
        except ValueError:
            words = segment.split()
        while words and (words[0] in _PREFIXES or re.match(r"^[A-Za-z_]\w*=", words[0])):
            words = words[1:]
        if not words:
            continue
        program, args = os.path.basename(words[0]), words[1:]
        if program == "dd":
            targets += [a[3:] for a in args if a.startswith("of=")]
        elif program in _COPYING_PROGRAMS:
            paths = [a for a in args if not a.startswith("-") and ">" not in a]
            if len(paths) >= 2:
                destination = paths[-1]
                if destination.endswith("/"):
                    targets += [destination + os.path.basename(src) for src in paths[:-1]]
                else:
                    targets.append(destination)
    return targets


def _git_subcommand(args: list[str]) -> Optional[str]:
    i = 0
    while i < len(args):
        if args[i] in {"-C", "-c", "--git-dir", "--work-tree"}:
            i += 2
        elif args[i].startswith("-"):
            i += 1
        else:
            return args[i]
    return None


def _redirects_to(command: str, name: str) -> bool:
    return re.search(r">>?\|?\s*['\"]?[^\s'\"]*" + re.escape(name), command) is not None


def _words(command: str) -> list[str]:
    try:
        words = shlex.split(command, comments=False)
    except ValueError:
        words = command.split()
    out = []
    for word in words:
        out.extend(part for part in re.split(r"[<>|;&]+", word) if part)
    return out


def _relative(path: str, root: str, cwd: str) -> Optional[str]:
    full = os.path.normpath(os.path.join(cwd, path))
    rel = os.path.relpath(full, root)
    if rel == "." or rel.startswith(".."):
        return None
    return rel.replace(os.sep, "/")


def migrations_on_main(root: str) -> set[str]:
    for ref in ("origin/main", "main", "HEAD"):
        verified = subprocess.run(
            ["git", "-C", root, "rev-parse", "--verify", "-q", f"{ref}^{{commit}}"],
            capture_output=True, text=True, check=False,
            env={**os.environ, "GIT_TERMINAL_PROMPT": "0"},
        )
        if verified.returncode != 0:
            continue
        listed = subprocess.run(
            ["git", "-C", root, "ls-tree", "--name-only", ref, f"{MIGRATIONS}/"],
            capture_output=True, text=True, check=True,
            env={**os.environ, "GIT_TERMINAL_PROMPT": "0"},
        )
        return {os.path.basename(line) for line in listed.stdout.splitlines() if line}
    return set()


def check(event: dict, root: str, on_main: set[str]) -> list[str]:
    """The reasons to refuse this tool call (empty: allow)."""
    tool = event.get("tool_name", "")
    params = event.get("tool_input") or {}
    cwd = event.get("cwd") or root
    if tool in _FILE_TOOLS:
        path = params.get("file_path") or params.get("notebook_path")
        if not path:
            return []
        rel = _relative(path, root, cwd)
        if rel is None:
            return []
        creating = tool == "Write" and not os.path.exists(os.path.join(root, rel))
        reasons = [secret_reason(rel), migration_reason(rel, on_main, creating)]
        return [r for r in reasons if r]
    if tool == "Bash":
        return bash_reasons(params.get("command", ""), on_main, root, cwd)
    return []


def main() -> int:
    try:
        event = json.load(sys.stdin)
        root = os.environ.get("CLAUDE_PROJECT_DIR") or event.get("cwd") or os.getcwd()
        root = os.path.realpath(root)
        reasons = check(event, root, migrations_on_main(root))
    except Exception as error:  # noqa: BLE001 - a broken guard must not block work
        print(f"claude_guard.py failed, call allowed: {error}", file=sys.stderr)
        return 1
    if reasons:
        print("\n".join(reasons), file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
