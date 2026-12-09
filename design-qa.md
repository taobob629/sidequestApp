# 徽章页 UI 验证

final result: passed

范围为本次 Android 手机界面扩展；不表示真实生产获奖数据、iOS 或手机安装状态均已验证。

用户选定方案 1 并要求三列，随后根据实际截图指出「太暗、太单调」。当前采用深灰与暖金色方向，保持三列、既有徽章图、获得优先和筛选功能。产品范围记录于 [PRODUCT.md](PRODUCT.md)，数据及实现见 [App 徽章](docs/app-badges.md)。

实际 Flutter 页面在独立的 Android API 34 模拟器中运行，使用合成会员数据；ADB 捕获 390×900 手机截图，包含原生系统栏。已比较最新参考图与实际英文页面；中文系统字体 1.3 仍保持三列、标签完整，无溢出，验证后已恢复 1.0。系统返回可从详情返回列表、从列表返回个人页。

证据：[新版个人页入口](docs/screenshots/app-profile-badges.png)、[英文收藏页](docs/screenshots/app-badges-android.png)、[详情](docs/screenshots/app-badge-detail-android.png)、[中文大字体](docs/screenshots/app-badges-zh-android.png)、[设置中的通知](docs/screenshots/app-settings-android.png)。

收尾检查发现的白字红底按钮对比度问题已改为金底深字，当前颜色对比度为 8.73:1。产品上下文文档已补齐。独立完整视觉检查未发现其他实质 P1/P2；文档修正的后续评分为 resolved。

全量 26 项 Flutter 测试通过，覆盖实际 V2 入口跳转、三列、筛选、详情、空状态、失败重试、小屏中文大字体、完整快照、会员切换及去重。新增徽章文件静态分析无错误或警告，V2 保留原有 6 条 `withOpacity` 弃用提示。

正式 APK 已确认包名 `uk.co.sidequest.wy`、版本 `2.2.09` / `2060`、签名正确、三种 ABI 均有 Flutter/AOT 运行库、含 17 枚徽章资源及徽章接口代码，且不包含预览会员数据。真实获奖数据和 iOS 仍需单独联调；三星手机最终安装回执以本地发布记录为准。本次不生成 AAB。

后续动态目录改动保留上述视觉结构，另经 31 项 Flutter 测试及静态分析验证；新增徽章数量、图片与文案取自接口。此改动尚未打包或部署，以上 APK 与模拟器截图不是动态目录版本的实机联调证明。
