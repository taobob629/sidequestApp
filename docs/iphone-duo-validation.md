# iPhone Duo 首轮验证

对应[实施计划](iphone-duo-plan.md)的 01～05 和 06 样板。回滚基线为 `pre-iphone-duo-20261229`（`71caf78c`），验证分支为 `feature/iphone-duo-validation`。当前先做离线布局测试和 Mac 真机目标编译，折叠及运行表现通过 TestFlight 在真实 iPhone Duo 上验收。

## 在 Mac 上检查真机 Release 构建

准备好仓库读取权限、Xcode 27.1+ 与对应的 iOS 平台支持、CocoaPods、Git、Python 3。先打开 Xcode 并完成首次安装。无需连接 iPhone、启动模拟器或提供签名证书。请在终端执行以下一行。

```bash
d=$(mktemp -d) && git clone --depth 1 --single-branch -b feature/iphone-duo-validation https://github.com/taobob629/sidequestApp.git "$d/app" && bash "$d/app/tool/verify_duo.sh"
```

- 脚本先检查当前 Xcode，再检查 `/Applications` 和 `~/Applications` 中的 `Xcode*.app`。找到兼容版本后仅为本次进程设置 `DEVELOPER_DIR`，不修改全局设置。桌面报告中的 `preflight.txt` 记录版本和检查结果。
- 脚本检查 `iphoneos` SDK，不要求列出模拟器、创建虚拟设备或打开 Device Hub。若 Xcode 提示缺少 iOS 平台支持，在 Any iOS Device 旁点击 Get，或通过 Settings → Components 补装。Xcode 显示的 iOS 组件可包含平台支持和模拟器运行时，下载大小以实际提示为准。[Apple 平台支持说明](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices)
- 验证在临时目录进行，首次下载 Flutter、Dart 依赖和 Pods 需要联网。若现有 Flutter 不匹配，脚本会将 3.50.4 放入 `~/Library/Caches/SideQuest`，不切换其他项目的 SDK。
- 使用 `lib/main.dart` 执行 `flutter build ios --release --no-codesign --no-pub --target lib/main.dart`，检查真机平台、入口、启动画面、单场景配置、最低 iOS 版本、旧推送组件残留和版本号。仅生成本地未签名的 Runner.app，不启动业务、不连接测试机、不上传。成功后请回传桌面的 `SideQuest-Duo-*.zip`，仅含环境与构建记录。如失败，回传终端末尾的错误并隐去账号、路径和密钥。

## TestFlight 真机验收顺序

1. 三页样板评审后将布局接到常规入口，协调竖屏限制并验证原生折叠区处理。当前 `lib/main.dart` 仍保留竖屏限制，离线样板的 UIKit 测量通道仅编入专用模拟器构建。未签名编译通过只能证明可以构建。
2. 首次分发前核对 App Store Connect 中最近的版本与构建号、签名、测试组、测试服务和支付沙箱。Runner 读取 Flutter 的构建版本，归档后核对最终 Info.plist 和 App Store Connect 记录。内测使用常规业务入口，确认测试包不会使用默认生产配置后再联调。
3. 确认后另行签名、归档、上传并通过 TestFlight 分发。使用真实 Duo 测试冷启动、后台恢复、展开、书本与桌面姿态、旋转、分屏和合上。预订页面输入示例电话并保持键盘打开，检查输入、焦点和人数。验证会员码完整且可扫、登录和支付返回后无重复操作。
4. 回传构建号、设备系统版本、操作顺序和脱敏录屏。在普通 iPhone 做对照回归。未覆盖的姿态单独记录，修复后用新构建复测。

## 可选离线排查

仅当需要定位模拟器专属问题时，在干净副本中使用 `bash tool/verify_duo.sh --simulator`。该模式仍需 iOS 27.1+ 模拟器运行时和可用机型，不影响上面的默认流程。

- 先编译常规 Debug 入口但不启动，再构建并安装离线样板。脚本核对入口、原生通道、UIScene、最低系统版本、启动画面，并检查两次构建的 Pods 与 App 中都没有旧推送组件。安装前还会核对打包后的 Dart 离线标记。请使用脚本启动样板，直接运行 Dart 文件无法启用原生插件白名单。
- 每种机型使用新建模拟器，冷启动与后台恢复各三轮。每轮核对进程号和恢复计数。若出现系统权限弹窗，先处理提示。脚本仅删除自己创建的临时模拟器。
- 按终端提示在 Device Hub 或 Simulator 中切换姿态，若窗口未自动切换，选择脚本新建的 `SideQuest duo` 设备。每次停留两秒，再回车截图。第二个图标打开预订，修改示例电话后分别切到书本和桌面姿态，检查内容保留。关闭弹窗，第四个图标打开会员码。手动切换横竖屏、左右系统分屏、外屏。无法完成的步骤输入 `s` 后回车。
- 只用演示信息。检查桌面 `SideQuest-Duo-*.zip` 中的截图、版本、启动记录和尺寸数据后回传。`poses.txt` 按截图列出当时的前台进程、窗口和折叠区，也会标明跳过的项目。若提前失败，提供终端末尾错误并隐去账号、密钥和个人路径。脚本不会自动发送文件。

## 本轮边界

| 步骤 | 已落实 | 待验收 |
|---|---|---|
| 01～02 | 旧版 Flutter 3.38.10 的 31 项测试通过。离线检查新安装、旧环境和 `dev137` 映射，只有指定的测试选项指向 `http://146.56.192.175:8081` | 默认及未知配置仍可能连接生产。还未用测试会员或门店联网，支付需确认沙箱 |
| 03～04 | 固定 Flutter 3.50.4，Dart 3.14.4。保留 CocoaPods，移除 Runner 重复链接的 Stripe 23.x Swift Package。改为单场景，在隐式引擎初始化时注册插件与通道 | Mac 首次未签名编译通过，待复验版本号；启动、前后台、登录、本地通知和支付回跳留到 TestFlight 真机验证 |
| 05 | 离线样板同时记录 Flutter 窗口、安全区、键盘、折叠特征与 UIKit 分隔及遮挡区域。优先采用 Flutter 有效折叠区，仅在窗口尺寸匹配时采用 UIKit 贯穿窗口的分隔区 | 将真机所需的折叠处理接入常规入口后，根据 TestFlight 实测判定方向、遮挡和分屏行为。仅截屏无法证明相机或二维码识读成功 |
| 06 | 首页、预订、会员码六种测试窗口。展开时保留底部四入口，预订限宽 520、会员卡限宽 400。仅有贯穿窗口的有效折叠区时暂用左侧或上方 | 评审内容宽度、导航和半折摆放后，再决定是否把样板根布局用于常规入口、推广到其余页面 |

## 推送调整

本次按要求从 SideQuest App 移除 OneSignal、iOS 通知扩展及专属权限和 Android 专用资源。新版本不再注册或处理该服务的远程推送，保留本地通知与站内消息。升级时只清理本机旧订阅标识，登录、会员资料和聊天接口不再携带该字段。旧版客户端、服务端发送逻辑、历史设备记录和服务账号均未修改。

## 本地复测

在仓库根目录执行 `python3 -B tool/test_duo_xcode.py` 可离线复测真机路径不依赖模拟器、旧 SDK、多版本选择和可选模拟器的诊断。

在仓库根目录使用固定版本，执行 `flutter pub get` 和 `flutter test --no-pub --dart-define=DUO_SCREENSHOTS=true --reporter expanded`。当前 44 项通过，截图在 `build/duo-preview/`。演示图使用测试尺寸、模拟折叠区和演示码。测试覆盖预订两个入口、表单与请求次数、键盘、状态栏避让、窄屏长店名、扫码按钮和页面返回。另测了保留登录态和购物车的订阅清理、请求字段、旋转后旧尺寸与多个分隔区域。

Windows 已运行 `flutter build apk --debug --target-platform android-arm64 --no-pub` 并检查产物，未安装到设备。Mac 首次真机构建使用验证分支 `b8952b12`、Xcode 27.3 和 iPhoneOS 27.3 SDK。CocoaPods 安装用时 12.0 秒，Xcode 编译用时 170.5 秒，生成 68.6 MB 的未签名 Runner.app。已通过入口、场景、启动画面、最低版本和旧推送组件检查。

首轮 Mac 报告 `versions.txt` 记录 Xcode 构建号 `27C47`、CocoaPods 1.16.2 和 Flutter 3.50.4。该次 Podfile.lock 中 Stripe 与 StripePaymentSheet 均为 24.7.0，PhoneNumberKit 为 3.8.0，ai_barcode 与 local_notifications_for_us 的原生 Pod 均为 0.0.1。Swift Package Manager 迁移提示和本地通知插件的 Linux 声明警告没有阻止本次 iOS 编译。

首次脚本在输出版本行时出现 `unbound variable`。直接查看该产物的 Info.plist，确认最低 iOS 15.0、短版本 `2.2.01`、构建号 `2042`。修订后将 Runner 的 Debug、Profile 和 Release 版本设置统一指向 `FLUTTER_BUILD_NAME` 和 `FLUTTER_BUILD_NUMBER`，并单独检查各字段。再次运行默认命令，核对版本报告与当前 Flutter 配置 `2.2.09+2060` 一致。

本分支没有归档、上传 TestFlight 或送审操作。
