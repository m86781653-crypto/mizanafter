"""Exercise gate decisions with a fake local daemon and real filesystem counters."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().with_name("resource-preflight.sh")


class ResourcePreflightTests(unittest.TestCase):
    def run_gate(self, root, driver_status="null", **overrides):
        with tempfile.TemporaryDirectory() as directory:
            binary = Path(directory) / "docker"
            binary.write_text(
                "#!/bin/bash\n"
                "case \"$*\" in\n"
                "  'context show') echo default;;\n"
                "  'context inspect '*) echo unix:///var/run/docker.sock;;\n"
                "  *DriverStatus}}) echo \"$FAKE_DRIVER_STATUS\";;\n"
                "  *DockerRootDir}}) echo \"$FAKE_DOCKER_ROOT\";;\n"
                "  info*) echo 'fake diagnostic';;\n"
                "  'system df') echo 'fake accounting';;\n"
                "  *) exit 99;;\n"
                "esac\n", encoding="utf-8",
            )
            binary.chmod(0o755)
            env = dict(os.environ)
            env.pop("DOCKER_HOST", None)
            env.pop("DOCKER_CONTEXT", None)
            env.update({
                "PATH": directory + os.pathsep + os.environ["PATH"],
                "FAKE_DOCKER_ROOT": root,
                "FAKE_DRIVER_STATUS": driver_status,
                "MIZAN_DOCKER_FILESYSTEM_CONFIRMED": "yes",
                "MIZAN_MIN_DOCKER_FREE_BYTES": "1",
                "MIZAN_MIN_DOCKER_FREE_INODES": "1",
                "MIZAN_MIN_AVAILABLE_MEMORY_BYTES": "1",
                "MIZAN_MIN_LOGICAL_CPUS": "1",
                **overrides,
            })
            return subprocess.run(["bash", SCRIPT, "--check-budget"], env=env,
                                  capture_output=True, text=True, check=False)

    def test_hidden_daemon_filesystem(self):
        result = self.run_gate("/nonexistent-mizan-test-storage")
        self.assertEqual(result.returncode, 1)
        self.assertIn("not visible", result.stderr)

    def test_missing_budget_and_snapshotter(self):
        result = self.run_gate("/tmp", MIZAN_MIN_DOCKER_FREE_BYTES="")
        self.assertEqual(result.returncode, 1)
        self.assertIn("measured positive budget", result.stderr)
        result = self.run_gate("/tmp", '[["driver-type","io.containerd.snapshotter.v1"]]')
        self.assertEqual(result.returncode, 1)
        self.assertIn("snapshotter", result.stderr)

    def test_reported_threshold_failure(self):
        result = self.run_gate("/tmp", MIZAN_MIN_DOCKER_FREE_BYTES="999999999999999")
        self.assertEqual(result.returncode, 1)
        self.assertRegex(result.stdout, r"docker_free_bytes observed=[0-9]+ required=999999999999999")


if __name__ == "__main__":
    unittest.main()
