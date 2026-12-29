import io
import json
import os
from contextlib import redirect_stdout
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

from duo_xcode import device_pair, select_xcode


def inventory(version):
    return {
        "runtimes": [{"identifier": "test.iOS-" + version, "version": version, "isAvailable": True}],
        "devicetypes": [{"name": "iPhone 17", "identifier": "phone"},
                        {"name": "iPhone Duo", "identifier": "duo"}],
    }


class DuoXcodeTest(unittest.TestCase):
    def test_shell_delimits_variables_next_to_non_ascii_punctuation(self):
        # macOS Bash 3.2 may include a UTF-8 byte in an unbraced variable name.
        script = Path(__file__).with_name("verify_duo.sh").read_text(encoding="utf-8")
        self.assertNotRegex(script, r"\$[A-Za-z_][A-Za-z_0-9]*[^\x00-\x7f]")

    def test_default_checks_only_device_sdk_without_runtime_or_device_hub(self):
        with TemporaryDirectory() as root:
            dev = Path(root) / "Xcode.app/Contents/Developer"
            (dev / "usr/bin").mkdir(parents=True)
            (dev / "usr/bin/xcodebuild").touch()
            with patch("subprocess.check_output", side_effect=["Xcode 27.3", "27.3"]) as run:
                with redirect_stdout(io.StringIO()):
                    self.assertEqual(select_xcode([dev]), (dev, None, ()))
            self.assertEqual(run.call_args.args[0], ("xcrun", "--sdk", "iphoneos", "--show-sdk-version"))
            self.assertEqual(run.call_count, 2)

    def test_old_default_and_side_by_side_install(self):
        with TemporaryDirectory() as root:
            old, new = [Path(root) / name / "Contents/Developer"
                        for name in ("Xcode.app", "Xcode 27.3.app")]
            for dev in (old, new):
                (dev / "usr/bin").mkdir(parents=True)
                (dev / "usr/bin/xcodebuild").touch()
            hub = new.parent / "Applications/DeviceHub.app"
            hub.mkdir(parents=True)

            def output(args, env, text):
                legacy = env["DEVELOPER_DIR"] == str(old)
                if args[0] == "xcodebuild":
                    return "Xcode 26.3" if legacy else "Xcode 27.3"
                if args[1] == "--sdk":
                    return "26.2" if legacy else "27.3"
                self.assertFalse(legacy)
                return json.dumps(inventory("27.3"))

            log = io.StringIO()
            original = os.environ.get("DEVELOPER_DIR")
            with patch("subprocess.check_output", output), redirect_stdout(log):
                with self.assertRaises(SystemExit):
                    select_xcode([old])
                self.assertEqual(select_xcode([old, new], "iphonesimulator"),
                                 (new, hub, ("test.iOS-27.3", "phone", "duo")))
            self.assertIn("Xcode 26.3，iOS 模拟器 SDK 26.2", log.getvalue())
            self.assertEqual(os.environ.get("DEVELOPER_DIR"), original)

    def test_runtime_and_device_failures_are_distinct(self):
        with self.assertRaisesRegex(ValueError, "Components"):
            device_pair(inventory("26.3.1"))
        data = inventory("27.1")
        data["runtimes"][0]["supportedDeviceTypes"] = data["devicetypes"][:1]
        with self.assertRaisesRegex(ValueError, "Device Hub"):
            device_pair(data)


if __name__ == "__main__":
    unittest.main()
