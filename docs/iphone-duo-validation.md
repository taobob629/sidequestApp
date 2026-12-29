# iPhone Duo 首轮验证

对应[实施计划](iphone-duo-plan.md)的 01～05 和 06 样板。回滚基线为 `pre-iphone-duo-20261229`（`71caf78c`），验证分支为 `feature/iphone-duo-validation`。保留常规入口的 Flutter 竖屏设置，先在样板验证旋转和折叠。

## 在 Mac 上运行

准备好仓库读取权限、Xcode 27.1+、iOS 27.1+ 的 iPhone Duo 和普通 iPhone 模拟器运行时、CocoaPods、Git、Python 3。先打开过 Xcode 并完成首次安装。请在终端执行以下一行。

```bash
d=$(mktemp -d) && git clone --depth 1 --single-branch -b feature/iphone-duo-validation https://github.com/taobob629/sidequestApp.git "$d/app" && bash "$d/app/tool/verify_duo.sh"
```

- 验证在临时目录进行，首次下载 Flutter、Dart 依赖和 Pods 需要联网。若现有 Flutter 不匹配，脚本会将 3.50.4 放入 `~/Library/Caches/SideQuest`，不切换其他项目的 SDK。
- 先编译常规 Debug 入口但不启动，再构建并安装离线样板。脚本核对入口、原生通道、UIScene、最低系统版本、启动画面和通知扩展。请使用脚本启动样板，直接运行 Dart 文件无法启用原生插件白名单。
- 每种机型使用新建模拟器，冷启动与后台恢复各三轮。每轮核对进程号和恢复计数。若出现系统权限弹窗，先处理提示。脚本仅删除自己创建的临时模拟器。
- 按终端提示在 Simulator 切换姿态，每次停留两秒，再回车截图。第二个图标打开预订，修改示例电话后半折，检查内容保留。关闭弹窗，第四个图标打开会员码。手动切换横竖屏、系统分屏、外屏。无法完成的步骤输入 `s` 后回车。
- 只用演示信息。检查桌面 `SideQuest-Duo-*.zip` 中的截图、版本、启动记录和尺寸数据后回传。若提前失败，提供终端末尾错误并隐去账号、密钥和个人路径。脚本不会自动发送文件。

## 本轮边界

| 步骤 | 已落实 | 待验收 |
|---|---|---|
| 01～02 | 旧版 Flutter 3.38.10 的 31 项测试通过。离线检查新安装、旧环境和 `dev137` 映射，只有指定的测试选项指向 `http://146.56.192.175:8081` | 默认及未知配置仍可能连接生产。还未用测试会员或门店联网，支付与推送需各自确认沙箱 |
| 03～04 | 固定 Flutter 3.50.4，Dart 3.14.4。保留 CocoaPods，移除 Runner 重复链接的 Stripe 23.x Swift Package。改为单场景，在隐式引擎初始化时注册插件与通道 | Mac 上编译 Runner 和扩展，核对启动、前后台和实际 Pods。离线模拟器仅注册二维码插件，正式登录、通知和支付回跳另测 |
| 05 | 离线样板同时记录 Flutter 窗口、安全区、键盘、折叠特征与 UIKit 分隔及遮挡区域 | 根据回传数据判定实际折叠信号、方向、遮挡和分屏行为。仅截屏无法证明相机或二维码识读成功 |
| 06 | 首页、预订、会员码六种测试窗口。展开时保留底部四入口，预订限宽 520、会员卡限宽 400。仅有贯穿窗口的有效折叠区时暂用左侧或上方 | 评审内容宽度、导航和半折摆放后，再决定是否把样板根布局用于常规入口、推广到其余页面 |

## 本地复测

在仓库根目录使用固定版本，执行 `flutter pub get` 和 `flutter test --no-pub --dart-define=DUO_SCREENSHOTS=true --reporter expanded`。共 37 项，截图在 `build/duo-preview/`。演示图使用测试尺寸、模拟折叠区和演示码。测试覆盖预订两个入口、表单与请求次数、键盘、状态栏避让、窄屏长店名、扫码按钮和页面返回。

本分支没有归档、上传 TestFlight 或送审操作。
