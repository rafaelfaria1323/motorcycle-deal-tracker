import json
import os
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(__file__))

import claude_guard  # noqa: E402

ROOT = "/repo"
OLD = "20261128230000_database_growth_notice.sql"
ON_MAIN = {"20261128220000_recalls_read_by_collector.sql", OLD}
MIGRATION = f"{ROOT}/supabase/migrations/{OLD}"


def event(tool, cwd=ROOT, **params):
    return {"tool_name": tool, "tool_input": params, "cwd": cwd}


def reasons(e, root=ROOT):
    return claude_guard.check(e, root, ON_MAIN)


class MigrationEdits(unittest.TestCase):
    def test_a_migration_on_main_is_never_edited(self):
        for tool in ("Edit", "MultiEdit", "Write"):
            with self.subTest(tool=tool):
                found = reasons(event(tool, file_path=MIGRATION))
                self.assertEqual(len(found), 1)
                self.assertIn("already on main", found[0])

    def test_a_migration_of_this_branch_is_edited(self):
        path = f"{ROOT}/supabase/migrations/20261129100000_new_thing.sql"
        self.assertEqual(reasons(event("Edit", file_path=path)), [])

    def test_a_relative_path_is_read_from_cwd(self):
        e = event("Edit", cwd=f"{ROOT}/supabase", file_path=f"migrations/{OLD}")
        self.assertEqual(len(reasons(e)), 1)

    def test_a_new_migration_sorts_after_mains_latest(self):
        early = f"{ROOT}/supabase/migrations/20261128225959_too_early.sql"
        self.assertIn("must sort after", reasons(event("Write", file_path=early))[0])
        later = f"{ROOT}/supabase/migrations/20261129000000_later.sql"
        self.assertEqual(reasons(event("Write", file_path=later)), [])

    def test_a_new_migration_is_named_by_the_rule(self):
        for name in ("2026112900_short.sql", "20261129000000-Dash.sql", "20261129000000_Upper.sql"):
            with self.subTest(name=name):
                path = f"{ROOT}/supabase/migrations/{name}"
                self.assertIn("name a migration", reasons(event("Write", file_path=path))[0])

    def test_other_files_pass(self):
        for path in (f"{ROOT}/supabase/tests/x_test.sql", f"{ROOT}/supabase/schema.sql",
                     f"{ROOT}/app/lib/main.dart", "/tmp/elsewhere/.env"):
            with self.subTest(path=path):
                self.assertEqual(reasons(event("Write", file_path=path)), [])


class SecretFiles(unittest.TestCase):
    def test_secrets_and_sellers_data_are_never_written(self):
        for rel in ("collector/.env", ".env", "collector/.env.local",
                    "collector/.fetch_state.json", "collector/.fetch_state.olx.json",
                    "collector/.fetch_state.json.tmp",
                    "collector/samples/olx/page-1.html",
                    "collector/samples/standvirtual/x/listing.html"):
            with self.subTest(rel=rel):
                self.assertEqual(len(reasons(event("Edit", file_path=f"{ROOT}/{rel}"))), 1)

    def test_examples_pass(self):
        for rel in ("collector/.env.example", "app/env/dev.example.json",
                    "collector/samples/manual/example.json"):
            with self.subTest(rel=rel):
                self.assertEqual(reasons(event("Write", file_path=f"{ROOT}/{rel}")), [])


class Commands(unittest.TestCase):
    def bash(self, command, cwd=ROOT):
        return reasons(event("Bash", cwd=cwd, command=command))

    def test_writing_a_migration_on_main_is_refused(self):
        for command in (
            f"rm supabase/migrations/{OLD}",
            f"git mv supabase/migrations/{OLD} supabase/migrations/20261129000000_x.sql",
            f"GIT_TERMINAL_PROMPT=0 git -C /repo rm supabase/migrations/{OLD}",
            f"sed -i 's/a/b/' supabase/migrations/{OLD}",
            f"perl -pi -e 's/a/b/' {MIGRATION}",
            f"echo '-- x' >> supabase/migrations/{OLD}",
            f"cd supabase/migrations && rm {OLD}",
            f"find supabase/migrations -name '{OLD}' -delete",
        ):
            with self.subTest(command=command):
                self.assertEqual(len(self.bash(command)), 1)

    def test_reading_a_migration_passes(self):
        for command in (
            f"cat supabase/migrations/{OLD}",
            f"sed -n 1,40p supabase/migrations/{OLD}",
            f"grep -n 'rm ' supabase/migrations/{OLD}",
            f"git log --oneline -- supabase/migrations/{OLD}",
            f"cp supabase/migrations/{OLD} /tmp/x.sql",
            f"grep -c cron supabase/migrations/{OLD} > /tmp/count",
            "rm -rf collector/build",
        ):
            with self.subTest(command=command):
                self.assertEqual(self.bash(command), [])

    def test_writing_a_branch_migration_passes(self):
        self.assertEqual(self.bash("sed -i 's/a/b/' supabase/migrations/20261129000000_x.sql"), [])

    def test_writing_secrets_is_refused(self):
        for command in (
            "echo SUPABASE_URL=x >> collector/.env",
            "rm collector/.fetch_state.olx.json",
            "cd collector && sed -i 's/x/y/' .env",
        ):
            with self.subTest(command=command):
                cwd = ROOT
                if command.startswith("cd collector"):
                    command, cwd = "sed -i 's/x/y/' .env", f"{ROOT}/collector"
                self.assertEqual(len(self.bash(command, cwd)), 1)

    def test_copies_onto_protected_files_are_refused(self):
        for command in (
            f"cp /tmp/x.sql supabase/migrations/{OLD}",
            "cp /tmp/env collector/.env",
            "install -m 600 /tmp/env collector/.env",
            f"dd if=/tmp/x of=supabase/migrations/{OLD}",
            "cp /tmp/.fetch_state.json collector/",
            f"rsync -a /tmp/{OLD} supabase/migrations/",
        ):
            with self.subTest(command=command):
                self.assertEqual(len(self.bash(command)), 1)

    def test_a_new_migration_from_the_shell_is_checked(self):
        early = "supabase/migrations/20261128225959_too_early.sql"
        for command in (f"cat > {early} <<'EOF'", f"cp /tmp/x.sql {early}",
                        "echo x > supabase/migrations/badname.sql"):
            with self.subTest(command=command):
                found = self.bash(command)
                self.assertEqual(len(found), 1)
                self.assertRegex(found[0], "must sort after|name a migration")
        self.assertEqual(
            self.bash("cat > supabase/migrations/20261129000000_later.sql <<'EOF'"), [])

    def test_copies_from_protected_files_pass(self):
        for command in (f"cp supabase/migrations/{OLD} /tmp/", "cp collector/.env.example /tmp/x",
                        f"git show HEAD:supabase/migrations/{OLD} > /tmp/old.sql",
                        "make db-test 2>/dev/null"):
            with self.subTest(command=command):
                self.assertEqual(self.bash(command), [])

    def test_reading_secrets_passes(self):
        self.assertEqual(self.bash("test -f collector/.env"), [])

    def test_other_tools_pass(self):
        self.assertEqual(reasons(event("Read", file_path=MIGRATION)), [])


class Hook(unittest.TestCase):
    """The script as Claude Code runs it, on a real repository."""

    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.root = os.path.realpath(self.dir.name)
        git = ["git", "-C", self.root, "-c", "user.name=t", "-c", "user.email=t@t"]
        subprocess.run(["git", "init", "-q", "-b", "main", self.root], check=True)
        os.makedirs(f"{self.root}/supabase/migrations")
        with open(f"{self.root}/supabase/migrations/{OLD}", "w") as f:
            f.write("select 1;\n")
        subprocess.run([*git, "add", "."], check=True)
        subprocess.run([*git, "commit", "-q", "-m", "x"], check=True)

    def tearDown(self):
        self.dir.cleanup()

    def run_hook(self, e):
        return subprocess.run(
            [sys.executable, os.path.join(os.path.dirname(__file__), "claude_guard.py")],
            input=json.dumps(e), capture_output=True, text=True, check=False,
            env={**os.environ, "CLAUDE_PROJECT_DIR": self.root},
        )

    def test_refuses_with_exit_2_and_the_reason(self):
        done = self.run_hook(event("Edit", cwd=self.root,
                                   file_path=f"{self.root}/supabase/migrations/{OLD}"))
        self.assertEqual(done.returncode, 2)
        self.assertIn("already on main", done.stderr)

    def test_allows_with_exit_0(self):
        done = self.run_hook(event("Write", cwd=self.root,
                                   file_path=f"{self.root}/supabase/migrations/20261129000000_x.sql"))
        self.assertEqual((done.returncode, done.stderr), (0, ""))

    def test_a_broken_input_allows_with_a_warning(self):
        done = subprocess.run(
            [sys.executable, os.path.join(os.path.dirname(__file__), "claude_guard.py")],
            input="not json", capture_output=True, text=True, check=False,
        )
        self.assertEqual(done.returncode, 1)
        self.assertIn("call allowed", done.stderr)


if __name__ == "__main__":
    unittest.main()
