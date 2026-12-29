#!/bin/bash
# Default: compile the device Release without signing, installing or uploading.
set -euo pipefail
cd "$(dirname "$0")/.."
fail() { echo "SideQuest: $*" >&2; exit 1; }
platform=iphoneos
if (( $# > 0 )); then
  [[ $# == 1 && "$1" == --simulator ]] || fail "用法：bash tool/verify_duo.sh [--simulator]"
  platform=iphonesimulator
fi
[[ "$(uname)" == Darwin ]] || fail "需要 macOS 和 Xcode 27.1+。"
for command in git xcodebuild xcrun pod python3; do
  command -v "$command" >/dev/null || fail "请先安装 ${command}。"
done

report=$(mktemp -d "$HOME/Desktop/SideQuest-Duo-XXXXXX")
scratch=$(mktemp -d)
device=
cleanup() {
  status=$?
  if [[ -n "$device" ]]; then xcrun simctl delete "$device" || true; fi
  if [[ -f "$scratch/Debug.xcconfig" ]]; then cp "$scratch/Debug.xcconfig" ios/Flutter/Debug.xcconfig; fi
  if [[ -f "$scratch/pubspec.lock" ]]; then cp "$scratch/pubspec.lock" pubspec.lock; fi
  if [[ $status != 0 ]]; then
    echo "验证未完成。请回传终端末尾的错误，隐去账号、路径和密钥。已有记录保存在 $report" >&2
  fi
}
trap cleanup EXIT
python3 -u tool/duo_xcode.py "$scratch/selection" "$platform" | tee "$report/preflight.txt"
{
  IFS= read -r DEVELOPER_DIR
  if [[ "$platform" == iphonesimulator ]]; then
    IFS= read -r simulator
    read -r runtime phone duo
  fi
} < "$scratch/selection"
export DEVELOPER_DIR

export FLUTTER_SUPPRESS_ANALYTICS=true COCOAPODS_DISABLE_STATS=true
unset FLUTTER_DEVICE_ID
version=$(tr -d '[:space:]' < .flutter-version)
revision=fd84ba6db81a704a5cc59ea539c3ecc244c930b3
if ! command -v flutter >/dev/null || ! flutter --version --machine | grep -q "$revision"; then
  sdk="$HOME/Library/Caches/SideQuest/flutter-$version"
  if [[ ! -d "$sdk/.git" ]]; then
    git clone --depth 1 --branch "$version" https://github.com/flutter/flutter.git "$sdk"
  fi
  [[ "$(git -C "$sdk" rev-parse HEAD)" == "$revision" ]] || fail "Flutter 版本与验证分支不一致。"
  export PATH="$sdk/bin:$PATH"
fi
{
  git rev-parse HEAD
  xcodebuild -version
  echo "CocoaPods $(pod --version)"
  echo "Flutter $version ($revision)"
  echo "$platform"
  if [[ "$platform" == iphonesimulator ]]; then echo "$runtime $phone $duo"; fi
} | tee "$report/versions.txt"

flutter precache --ios
cp pubspec.lock "$scratch/pubspec.lock"
# Keep the pinned versions and checksums when using the public registry.
case "${PUB_HOSTED_URL:-https://pub.dev}" in
  https://pub.dev) sed -i '' 's|https://pub.flutter-io.cn|https://pub.dev|g' pubspec.lock ;;
  https://pub.flutter-io.cn) ;;
  *) fail "仅支持 pub.dev 或 pub.flutter-io.cn，请核对 PUB_HOSTED_URL。" ;;
esac
flutter pub get --enforce-lockfile
app="build/ios/$platform/Runner.app"
check_push_removed() {
  [[ -s ios/Podfile.lock && -d "$app" ]] || fail "未找到 Pods 锁文件或 Runner.app，无法核对依赖。"
  if grep -qi 'onesignal' ios/Podfile.lock || [[ -n "$(find "$app" -iname '*onesignal*' -print -quit)" ]]; then
    fail "检测到旧推送组件残留，验证失败。"
  fi
}
if [[ "$platform" == iphoneos ]]; then
  echo "仅编译未签名的 iOS 真机包，不安装、不上传。若 Xcode 提示缺少 iOS 平台，请在 Settings → Components 补装。"
  flutter build ios --release --no-codesign --no-pub --target lib/main.dart
else
  # Compile the regular plugin registry as well. Only install the offline build.
  flutter build ios --simulator --debug --no-pub --target lib/main.dart
  check_push_removed
  echo "Runner (normal Debug entry) compiled only" >> "$report/versions.txt"
  cp ios/Flutter/Debug.xcconfig "$scratch/Debug.xcconfig"
  printf '\nSWIFT_ACTIVE_COMPILATION_CONDITIONS = $(inherited) SQ_DUO_PREVIEW\n' >> ios/Flutter/Debug.xcconfig
  flutter build ios --simulator --debug --no-pub --target tool/duo_preview.dart
fi
check_push_removed
plist() { /usr/libexec/PlistBuddy -c "Print :$1" "$app/Info.plist"; }
bundle=$(plist CFBundleIdentifier)
[[ "$(plist MinimumOSVersion)" == 15.0 ]] || fail "Runner 最低 iOS 版本与 15.0 不一致。"
[[ -n "$(find "$app" -name LaunchScreen.storyboardc -print -quit)" ]] || fail "启动画面缺失。"
[[ "$(plist UIApplicationSceneManifest:UISceneConfigurations:UIWindowSceneSessionRoleApplication:0:UISceneDelegateClassName)" == FlutterSceneDelegate ]] || fail "场景代理配置不匹配。"
echo "Runner minimum iOS $(plist MinimumOSVersion), scene + launch screen present, legacy push components absent" >> "$report/versions.txt"
grep -E '^  - (Stripe |StripePaymentSheet |PhoneNumberKit |ai_barcode |local_notifications_for_us )' ios/Podfile.lock >> "$report/versions.txt" || true
if [[ "$platform" == iphoneos ]]; then
  [[ "$(plist DTPlatformName)" == iphoneos ]] || fail "构建产物不是真机包。"
  grep -Eq '^FLUTTER_TARGET=(.*/)?lib/main\.dart$' ios/Flutter/Generated.xcconfig || fail "真机包入口不匹配。"
  short_version=$(plist CFBundleShortVersionString) || fail "无法读取 Runner 版本号。"
  build_number=$(plist CFBundleVersion) || fail "无法读取 Runner 构建号。"
  declared=$(awk '/^version:/ {print $2; exit}' pubspec.yaml)
  [[ -n "$bundle" && -n "$short_version" && -n "$build_number" && -n "$declared" ]] ||
    fail "Runner 标识、版本号、构建号或 Flutter 版本为空。"
  built="${short_version}+${build_number}"
  # Expand in the parent shell so a formatting error cannot be masked by tee on macOS.
  version_line="Runner ${bundle} ${built}，Flutter ${declared}"
  printf '%s\n' "$version_line" >> "$report/versions.txt"
  printf '%s\n' "$version_line"
  result="真机 Release 编译检查通过。"
  if [[ "$built" != "$declared" ]]; then
    result="真机 Release 编译成功，版本号不同，请在签名归档前核对。"
    printf '%s\n' "$result" >> "$report/versions.txt"
  fi
  ditto -c -k --keepParent "$report" "$report.zip"
  echo "${result}未签名、未上传。请回传报告 $report.zip"
  exit 0
fi
grep -Eq '^FLUTTER_TARGET=(.*/)?tool/duo_preview\.dart$' ios/Flutter/Generated.xcconfig || fail "不是离线入口，停止安装。"
LC_ALL=C grep -aFq 'SIDEQUEST-OFFLINE-DEMO' "$app/Frameworks/App.framework/flutter_assets/kernel_blob.bin" ||
  fail "Dart 构建产物中缺少离线样板标记，停止安装。"
# This channel method only exists in the simulator's plugin allowlist build.
if ! LC_ALL=C grep -aq 'duoDisplayRegions' "$app/Runner" &&
   ! LC_ALL=C grep -aq 'duoDisplayRegions' "$app/Runner.debug.dylib"; then
  fail "未找到离线原生通道，停止安装。"
fi

# Require a fresh measurement from the Flutter view and a foreground UIKit scene.
wait_for_frame() {
  local previous=$1 current i
  for ((i=0; i<60; i++)); do
    if [[ -f "$metrics" ]]; then
      current=$(tail -n 1 "$metrics" | awk '{print $3, $4}')
      if [[ "$current" == "pid=$pid resume="* && "$current" != "$previous" ]]; then return; fi
    fi
    sleep 1
  done
  fail "$label 未检测到新前台记录，请检查模拟器是否有系统提示或启动异常。"
}

# Acknowledge each capture from the foreground preview, even if its size is unchanged.
capture() {
  local name=$1 request="$container/tmp/duo-capture" i line
  touch "$request"
  for ((i=0; i<10; i++)); do
    sleep 1
    if [[ ! -e "$request" ]]; then
      line=$(tail -n 1 "$metrics")
      [[ "$line" == *" DUO pid=$pid resume="* ]] || fail "样板进程已变化，请检查启动记录。"
      xcrun simctl io "$device" screenshot "$report/$name.png"
      printf '%s.png\t%s\n' "$name" "$line" >> "$report/poses.txt"
      return
    fi
  done
  fail "$name 未收到前台样板的尺寸记录，已停止截图。"
}

for label in phone duo; do
  type=$phone
  if [[ "$label" == duo ]]; then type=$duo; fi
  device=$(xcrun simctl create "SideQuest $label $$" "$type" "$runtime")
  xcrun simctl bootstatus "$device" -b
  open -a "$simulator" --args -CurrentDeviceUDID "$device"
  xcrun simctl install "$device" "$app"
  container=$(xcrun simctl get_app_container "$device" "$bundle" data)
  metrics="$container/tmp/duo-metrics.txt"
  for round in 1 2 3; do
    echo "$label $round/3"
    launch=$(xcrun simctl launch --terminate-running-process "$device" "$bundle")
    pid=${launch##* }
    wait_for_frame ""
    xcrun simctl launch "$device" com.apple.Preferences >/dev/null
    sleep 2
    previous=$(tail -n 1 "$metrics" | awk '{print $3, $4}')
    xcrun simctl launch "$device" "$bundle" >/dev/null
    wait_for_frame "$previous"
    echo "$label $round cold + foreground, pid=$pid" >> "$report/launch.txt"
  done
  capture "$label"
  if [[ "$label" == duo ]]; then
    echo "请在模拟器切换姿态，每次停留两秒。第二个图标打开预订，第四个打开演示会员码。"
    echo "仅使用示例信息。每次回车会截取当前模拟器画面，请勿打开个人应用。"
    for step in "外屏首页" "展开首页" "预订输入框弹出键盘" "书本姿态保留预订内容" "桌面姿态保留预订内容" \
                "关闭弹窗并旋转查看会员码" "左侧系统分屏" "右侧系统分屏" "收回外屏"; do
      read -r -p "$step 完成后回车，无法操作输入 s 跳过。 " answer
      if [[ "$answer" == s ]]; then
        echo "$step 跳过" >> "$report/poses.txt"
      else
        capture "$step"
      fi
    done
  fi
  cp "$metrics" "$report/$label.txt"
  xcrun simctl delete "$device"
  device=
done
ditto -c -k --keepParent "$report" "$report.zip"
echo "采集完成，请检查并回传 $report.zip"
