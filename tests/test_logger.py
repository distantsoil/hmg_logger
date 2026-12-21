import os
import shutil
import subprocess
import tempfile
import time
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / "NEMESIS.sh"


class LoggerTest(unittest.TestCase):
    def test_script_syntax(self):
        result = subprocess.run(["sh", "-n", SCRIPT.as_posix()], capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_metadata_runs_script_from_stick(self):
        metadata = (ROOT / "NEMESIS.data").read_text().splitlines()
        self.assertIn("type=execute", metadata)
        self.assertIn("path=NEMESIS.sh", metadata)
        self.assertTrue((ROOT / "NEMESIS.emergency").exists())

    def test_stub_capture_writes_only_to_stick_until_unplug(self):
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory)
            stick = base / "stick"
            stubs = base / "stubs"
            stick.mkdir()
            stubs.mkdir()
            shutil.copyfile(SCRIPT, stick / "NEMESIS.sh")
            (stick / "NEMESIS.data").write_bytes(b"[nemesis]\nversion=1.0\ntype=execute\npath=NEMESIS.sh\n")
            (stick / "kmsg").write_text("")
            mounts = base / "mounts"
            mounts.write_text(
                "/dev/fuse /mnt/runtime/default/usb0 fuse rw 0 0\n"
                "/dev/fuse /storage/usb0 fuse rw 0 0\n"
            )

            commands = {
                "logcat": 'echo "LOGCAT $*"\n',
                "dmesg": 'echo "DMESG"\n',
                "cat": 'echo "KMSG $*"\nwhile :; do sleep 1; done\n',
                "sync": "exit 0\n",
            }
            for name, body in commands.items():
                path = stubs / name
                path.write_bytes(("#!/bin/sh\n" + body).encode())
                path.chmod(0o755)

            env = os.environ.copy()
            env["PATH"] = os.pathsep.join([stubs.as_posix(), "/usr/bin", "/bin", env.get("PATH", os.defpath)])
            env["HMG_KMSG"] = "kmsg"
            env["HMG_MOUNTS"] = mounts.as_posix()
            process = subprocess.Popen(
                ["sh", "NEMESIS.sh"],
                cwd=stick,
                env=env,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                text=True,
            )
            try:
                deadline = time.time() + 10
                started = []
                while time.time() < deadline:
                    started = list(stick.glob("NEMESIS-logs-*"))
                    if started:
                        kernel = started[0] / "kernel.log"
                        main = started[0] / "main.log"
                        if (kernel.is_file() and "KMSG" in kernel.read_text()
                                and main.is_file() and "LOGCAT -b main" in main.read_text()):
                            break
                    time.sleep(0.2)
                else:
                    self.fail("logger did not start writing logs to the stick")
                time.sleep(2.5)
                self.assertIsNone(process.poll(), "logger stopped while the stick was still plugged in")
                (stick / "NEMESIS.data").unlink()
                stdout, stderr = process.communicate(timeout=20)
            except subprocess.TimeoutExpired:
                process.kill()
                process.communicate()
                self.fail("logger did not stop after the stick marker disappeared")
            self.assertEqual(process.returncode, 0, stdout + stderr)

            logs = list(stick.glob("NEMESIS-logs-*"))
            self.assertEqual(len(logs), 1)
            capture = logs[0]
            for name in ("main.log", "system.log", "radio.log", "events.log", "crash.log",
                         "kernel.log", "00-started.txt", "00-README.txt", "09-errors.log"):
                self.assertTrue((capture / name).is_file(), f"missing {name}")
            self.assertIn("LOGCAT -b main -v threadtime", (capture / "main.log").read_text())
            self.assertIn("LOGCAT -b system -v threadtime", (capture / "system.log").read_text())
            self.assertIn("LOGCAT -b radio -v threadtime", (capture / "radio.log").read_text())
            self.assertIn("LOGCAT -b events -v time", (capture / "events.log").read_text())
            self.assertIn("LOGCAT -b crash -v threadtime", (capture / "crash.log").read_text())
            kernel = (capture / "kernel.log").read_text()
            self.assertIn("DMESG", kernel)
            self.assertIn("KMSG kmsg", kernel)


if __name__ == "__main__":
    unittest.main()
