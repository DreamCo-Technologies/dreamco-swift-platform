import json
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SUBMISSION = ROOT / "arena" / "submissions" / "vc-log-001"
BINARY = sys.argv[1]


class VCLogSubmissionTests(unittest.TestCase):
    def run_payload(self, payload):
        return subprocess.run([BINARY], input=payload, text=True, capture_output=True, check=True)

    def test_over_limit_line_fails_closed_without_output(self):
        payload = "x" * 65_537
        result = subprocess.run([BINARY], input=payload, text=True, capture_output=True)
        self.assertEqual(result.returncode, 2)
        self.assertEqual(result.stdout, "")

    def test_over_limit_total_input_fails_closed_without_output(self):
        payload = ("x" * 60_000 + "\n") * 280
        result = subprocess.run([BINARY], input=payload, text=True, capture_output=True)
        self.assertEqual(result.returncode, 2)
        self.assertEqual(result.stdout, "")


    def test_over_limit_line_count_fails_closed_without_output(self):
        payload = "{}\\n" * 100_001
        result = subprocess.run([BINARY], input=payload, text=True, capture_output=True)
        self.assertEqual(result.returncode, 2)
        self.assertEqual(result.stdout, "")

    def test_canonical_timestamp_contract_matches_shared_fixture(self):
        source = (SUBMISSION / "fixture.jsonl").read_text(encoding="utf-8")
        expected = json.loads((SUBMISSION / "expected.json").read_text(encoding="utf-8"))
        result = json.loads(self.run_payload(source).stdout)
        self.assertEqual(result, expected)

    def test_mixed_fixture_matches_canonical_output(self):
        source = (SUBMISSION / "fixture.jsonl").read_text(encoding="utf-8")
        expected = json.loads((SUBMISSION / "expected.json").read_text(encoding="utf-8"))
        self.assertEqual(json.loads(self.run_payload(source).stdout), expected)

    def test_nested_optional_values_fail_with_stable_error(self):
        result = self.run_payload('{"event_id":"x","timestamp":"t","event_type":"create","nested":{"x":1}}')
        self.assertEqual(json.loads(result.stdout)["malformed"], [
            {"line": 1, "error": "optional_fields_must_be_scalar_or_keys_unique_after_trim"}
        ])

    def test_duplicate_normalized_keys_fail_closed(self):
        result = self.run_payload('{"event_id":"x"," event_id ":"y","timestamp":"t","event_type":"create"}')
        self.assertEqual(json.loads(result.stdout)["malformed"], [
            {"line": 1, "error": "optional_fields_must_be_scalar_or_keys_unique_after_trim"}
        ])

    def test_non_ascii_required_fields_and_unsafe_numbers_are_rejected(self):
        result = self.run_payload(
            '{"event_id":"x\\u0001","timestamp":"t","event_type":"create"}\n'
            '{"event_id":"x","timestamp":"t","event_type":"create","count":9007199254740992}'
        )
        self.assertEqual([row["error"] for row in json.loads(result.stdout)["malformed"]], [
            "required_fields_must_be_nonempty_ascii_strings",
            "optional_fields_must_be_scalar_or_keys_unique_after_trim",
        ])


if __name__ == "__main__":
    unittest.main(argv=[sys.argv[0]])
