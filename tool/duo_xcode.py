"""Select a Duo-capable Xcode for this run without changing xcode-select."""
import json
import os
from pathlib import Path
import re
import subprocess
import sys


def version(value):
    match = re.match(r"(\d+)\.(\d+)", value)
    return tuple(map(int, match.groups())) if match else ()


def device_pair(inventory):
    runtimes = sorted(
        (r for r in inventory["runtimes"] if r.get("isAvailable")
         and ".iOS-" in r["identifier"] and version(r["version"]) >= (27, 1)),
        key=lambda r: version(r["version"]), reverse=True)
    if not runtimes:
        raise ValueError("请在 Xcode → Settings → Components 安装 iOS 27.1 或更高版本的模拟器运行时。")
    for runtime in runtimes:
        types = runtime.get("supportedDeviceTypes") or inventory["devicetypes"]
        phones = {t["name"]: t["identifier"] for t in types if t["name"].startswith("iPhone")}
        duo = next((phones[n] for n in phones if "duo" in n.lower()), None)
        regular = next((phones[n] for n in ("iPhone 17", "iPhone 17 Pro", "iPhone 16 Pro", "iPhone 16")
                        if n in phones), None)
        if not regular:
            regular = next((phones[n] for n in phones if re.fullmatch(r"iPhone \d+( Pro)?", n)), None)
        if duo and regular:
            return runtime["identifier"], regular, duo
    raise ValueError("已有运行时，但缺少可同时使用的 iPhone Duo 和普通 iPhone。请在 Device Hub 中检查机型。")


def candidates():
    current = os.environ.get("DEVELOPER_DIR") or subprocess.run(
        ["xcode-select", "-p"], stdout=subprocess.PIPE, text=True).stdout.strip()
    if current:
        path = Path(current)
        yield path / "Contents/Developer" if path.suffix == ".app" else path
    for folder in (Path("/Applications"), Path.home() / "Applications"):
        yield from sorted(folder.glob("Xcode*.app/Contents/Developer"), reverse=True)


def select_xcode(paths):
    for dev in dict.fromkeys(paths):
        if not (dev / "usr/bin/xcodebuild").is_file():
            continue
        env = dict(os.environ, DEVELOPER_DIR=str(dev))

        def run(*args):
            return subprocess.check_output(args, env=env, text=True).strip()

        print(f"检查 {dev.parent.parent.name}", flush=True)
        try:
            name = run("xcodebuild", "-version").partition("\n")[0]
            sdk = run("xcrun", "--sdk", "iphonesimulator", "--show-sdk-version")
            print(f"{name}，iOS 模拟器 SDK {sdk}")
            if version(sdk) < (27, 1):
                print("需要完整 Xcode 27.1 或更高版本。仅更新 Command Line Tools 无法升级 iOS SDK。")
                continue
            devices = device_pair(json.loads(run("xcrun", "simctl", "list", "-j")))
            simulator = dev.parent / "Applications/DeviceHub.app"
            if not simulator.is_dir():
                simulator = dev / "Applications/Simulator.app"
            if not simulator.is_dir():
                raise ValueError("未找到 Device Hub 或 Simulator，请打开此 Xcode 完成组件安装。")
            print(f"本次使用 {name}，运行时 {devices[0]}，不修改系统默认设置。")
            return dev, simulator, devices
        except subprocess.CalledProcessError:
            print("无法读取开发工具或模拟器，请先打开此 Xcode 完成首次安装并检查上方错误。")
        except ValueError as error:
            print(error)
    raise SystemExit("未找到可用的 Duo 环境。请检查完整 Xcode 27.1+ 和 iOS 27.1+ 模拟器，安装后重新运行。")


if __name__ == "__main__":
    print("macOS", subprocess.check_output(["sw_vers", "-productVersion"], text=True).strip())
    dev, simulator, devices = select_xcode(candidates())
    with open(sys.argv[1], "w", encoding="utf-8", newline="\n") as selection:
        print(dev, simulator, " ".join(devices), sep="\n", file=selection)
