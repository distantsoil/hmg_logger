import os
import re
import subprocess
import tempfile
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
SCRIPT_PATH = ROOT / "svc" / "logger.sh"
SCRIPT = SCRIPT_PATH.read_text()
ROTATE = re.search(r"(?ms)^rotate_cleanup\(\) \{\n.*?^\}", SCRIPT)
assert ROTATE, "rotate_cleanup() must remain extractable for its test"
HARNESS = "LOG_ROOT=$1\nKEEP_SEGMENTS=$2\n" + ROTATE.group(0) + '\nrotate_cleanup "$3"\n'


class LoggerTest(unittest.TestCase):
    def test_script_syntax(self):
        result = subprocess.run(["sh", "-n", SCRIPT_PATH.as_posix()], capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_metadata_declares_restarting_root_service(self):
        metadata = (ROOT / "NEMESIS.data").read_text()
        for expected in (
            "id=hmg.logger",
            "type=service",
            "[service.0]",
            "path=svc/logger.sh",
            "uid=root",
            "mode=restart",
        ):
            self.assertIn(expected, metadata)

    def test_rotate_cleanup_keeps_newest_segments(self):
        with tempfile.TemporaryDirectory() as directory:
            log_root = Path(directory)
            for name in (
                "main-20260101-000001.log",
                "main-20260101-000002.log",
                "main-20260101-000003.log",
                "main-20260101-000004.log",
                "main-20260101-000005.log",
            ):
                (log_root / name).write_bytes(b"x")
            harness = log_root / "harness.sh"
            harness.write_bytes(HARNESS.encode())

            result = subprocess.run(
                ["sh", harness.as_posix(), log_root.as_posix(), "2", "main"],
                check=False,
                capture_output=True,
                text=True,
                timeout=15,
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertEqual(
                sorted(p.name for p in log_root.glob("main-*.log")),
                ["main-20260101-000004.log", "main-20260101-000005.log"],
            )

    def test_rotate_cleanup_handles_no_segments(self):
        with tempfile.TemporaryDirectory() as directory:
            log_root = Path(directory)
            harness = log_root / "harness.sh"
            harness.write_bytes(HARNESS.encode())
            result = subprocess.run(
                ["sh", harness.as_posix(), log_root.as_posix(), "2", "kernel"],
                check=False,
                capture_output=True,
                text=True,
                timeout=15,
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertEqual(list(log_root.glob("kernel-*.log")), [])


if __name__ == "__main__":
    unittest.main()
