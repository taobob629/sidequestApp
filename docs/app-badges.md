# App 徽章

采用方案 1 的三列结构，并按「太暗、太单调」的后续反馈提亮：深灰背景、暖金收藏头区和已获得描边，未解锁保留少量金色，配冷灰边框与锁标识。已获得徽章优先，保留「全部 / 已获得」筛选。点击查看条件、完整获得日期和月榜获奖记录；网格内日期简写月日，减少换行。月榜重复获得显示 ×N，收藏数量只统计不同徽章。

主导航使用 `MyProfilePageV2`。个人页 Quick actions 第二行依次为 Bookings、Your Games、Badges。Notifications 移到 Settings，未读提示随之移动；原推送开关入口命名为 Notification settings。设置列表支持滚动。

## 数据与资源

- 复用 `POST /web/client/honours`，请求只携带当前已登录会员的 `memberId`，门店范围由服务器决定。请求前检查登录状态，响应后检查会员及 token 是否变化；不缓存其他账号的记录。
- 接口沿用既有荣誉墙查询约定，`definitions` 是当前徽章目录，数量、顺序、类型和图片均来自后台。必须收到 `complete: true` 的完整 awards 列表。加载失败、服务不可用与真实零徽章分别显示，支持重试和下拉刷新。
- 只展示服务端颁发记录，不根据客户端时长推算进度或发奖。永久成就去重；月榜按徽章与月份去重，重复记录取较优排名。未知或无效获奖记录不参与展示。
- 17 枚 PNG 沿用 `C:/SideQuestProject/sidequest-hub/src/assets/images/honours/` 的同名素材（来源仓库 HEAD `7950368`）。只复制独立徽章图，没有复制原始拼图；总素材约 2.61 MiB，无新增依赖。PNG 内嵌原素材出处，图像内容保持不变。
- 后台新增定义后，进入徽章页或下拉刷新即可显示，包括未获得的新种类。新徽章的获奖记录参与收藏数量和历史记录；月榜仍按徽章与月份去重。
- 名称、条件优先使用服务端对应语言文案。`imageUrl` 使用后台上传的公开图片；`artworkKey` 指向原有素材时使用本地图片。图片缺失或加载失败仍保留徽章，并显示原有图片或通用徽章图标。
- 旧接口未返回 `definitions` 时回退到原 17 种；显式空目录显示空状态，不补出虚假的 17 种。未知的新代码不再被过滤。

## 后台目录契约与上线

`definitions` 包含 `code`、`nameEn`、`nameZh`、`descriptionEn`、`descriptionZh`、`kind`、`artworkKey`、`imageUrl`、`countingStartDate` 和 `sortOrder`，按 `sortOrder,id` 排序。`MONTHLY_GAME` 用于月榜；其他类型作为一般成就展示。是否发奖仍由后台业务规则决定，App 不推算发奖。

后台管理页的规则编辑新增 App 图片上传。沿用现有 `artwork_key VARCHAR(128)`，支持原素材标识、公开 HTTPS PNG/JPG/WebP/GIF 地址及 `/profile/` 图片路径，无需数据库结构迁移。旧管理端未提交该字段时保留原图片。

先部署后台和管理端更新，再发布支持动态目录的 App 一次。此后增加徽章定义和配置图片，无需再发 App。当前管理页仍为编辑现有定义，本次未新增创建定义或发奖算法；后台创建新定义的路径不影响 App 的动态显示能力。

## 本地验证

`flutter test --no-pub`：31 项通过，包含刷新后由 17 增至 18 种、未获新徽章详情、图片地址校验、新月榜代码与空目录，以及原有三列布局、失败重试、小屏中文、会员切换和去重验证。新增徽章代码静态分析无错误或警告。

可选 `--dart-define=BADGE_SCREENSHOTS=true` 输出 Widget 测试渲染截图至 `build/badge-preview/`，使用合成会员数据。它们用于布局检查，不替代 Android / iOS 真机联调。

动态目录改动尚未发布；本轮不打包、不部署、不修改生产数据，也不继续操作手机。
