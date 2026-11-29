"""Every kind start_workflow forwards to push-test.yml is one of its options.

GitHub refuses a dispatch whose choice input isn't in the workflow's list,
and start_workflow records (and so rate-limits) only the starts GitHub
accepts: a kind the function takes but the workflow lacks could be asked
for again and again, each time a request with the Vault's GitHub token.
"""

from pathlib import Path
import re
import unittest


ROOT = Path(__file__).resolve().parents[1]


def workflow_kinds():
    text = (ROOT / ".github/workflows/push-test.yml").read_text()
    kind = text.split("\n      kind:\n", 1)[1].split("\npermissions:", 1)[0]
    options = kind.split("\n        options:\n", 1)[1]
    return set(re.findall(r"(?m)^ {10}- ([a-z_]+)$", options))


def start_workflow_kinds():
    schema = (ROOT / "supabase/schema.sql").read_text()
    body = schema.split("CREATE FUNCTION public.start_workflow(", 1)[1]
    body = body.split("\n$$;", 1)[0]
    kinds = body.split("p_kind not in (", 1)[1].split(")", 1)[0]
    return set(re.findall(r"'([a-z_]+)'", kinds))


class PushTestKindsTest(unittest.TestCase):
    def test_workflow_takes_every_kind_start_workflow_sends(self):
        sent = start_workflow_kinds()
        self.assertIn("test", sent)
        self.assertEqual(workflow_kinds(), sent)


if __name__ == "__main__":
    unittest.main()
