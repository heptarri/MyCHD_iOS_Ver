# 用 Xcode 编译、运行与安装到 iPhone

适用本仓库的 **SwiftUI 原生工程**，不是原上游 Flutter 工程。本文核对日期：2026-11-30。

## 1. 需要准备什么

| 项目 | 要求 |
| --- | --- |
| 电脑 | 能运行对应 Xcode 的 Mac |
| Xcode | **Xcode 26 或更新版本**，需包含 iOS SDK。系统 Liquid Glass API 需要 iOS 26 SDK |
| 手机系统 | 本工程最低 **iOS 18.0 / iPadOS 18.0**；Liquid Glass 在 iOS 26+ 生效 |
| 开发账号 | 模拟器无需 Apple Account；自己的 iPhone 可用免费 Personal Team |
| 手机连接 | 首次建议使用 USB 数据线 |
| 在线校园功能 | 部分需要校园网或学校提供的 VPN、本人学校账号 |

不需要安装 Flutter、Dart、CocoaPods、Homebrew、XcodeGen 或其他 Swift 包。也不需要配置 Mapbox Token。

本次构建机实际安装的是 Xcode 27.2 / iOS 27.2 SDK；最低 iOS 18 的兼容分支已参与编译，但未在 iOS 18 实机上运行测试。

## 2. 打开工程

1. 打开 Finder，进入本项目目录 `MyCHD_iOS_Ver`。
2. 双击 **`MyCHU.xcodeproj`**。
3. 等待 Xcode 完成索引。
4. 左侧 Project Navigator 中能看到 `MyCHU`、`MyCHUTests`、`MyCHUUITests`。
5. 窗口顶部，运行目标（Scheme）选择 **`MyCHU`**，不要选测试 Runner。

也可以打开终端执行：

```sh
cd /Users/heptari/Workspace/MyCHD_iOS_Ver
open MyCHU.xcodeproj
```

工程已生成；日常使用无需运行 `scripts/generate_project.py`。重新生成会覆盖你在工程内修改的 Team、Bundle ID 等配置。

## 3. 先在模拟器运行

1. 顶部 `MyCHU` 右侧选择一台 iPhone 模拟器。
2. 若没有模拟器，进入 **Xcode → Settings → Components**（部分版本叫 Platforms），下载 iOS Simulator Runtime；也可点运行目标中的 **Download & Install**。
3. 菜单 **Product → Run**，或按 **`⌘R`**。
4. 首次构建时会编译 Swift、图标与资源，随后启动模拟器。
5. 首次进入 App 阅读隐私说明，点“同意并开始”。
6. 想先看有课程的界面：**我的 → 演示模式**。示例会清楚标注，不会写入个人数据文件或创建提醒。

模拟器无需设置签名 Team。若按 `⌘R` 打开的是测试 Runner，重新选择 `MyCHU` Scheme。

## 4. 安装到自己的 iPhone：推荐步骤

### 4.1 在 Xcode 登录 Apple Account

1. **Xcode → Settings → Accounts**。
2. 点击 `+`，添加自己的 Apple Account。
3. 免费账号通常显示为 **Your Name (Personal Team)**；已付费开发者账号可显示组织或个人 Team。

Apple Account 的登录在 Xcode 系统界面完成，不需要把密码填到项目文件或发给其他人。

### 4.2 设置签名与 Bundle Identifier

1. 点击左侧最上方蓝色项目图标 **MyCHU**。
2. 中间选择 **TARGETS → MyCHU**，不要停留在 PROJECT 层。
3. 进入 **Signing & Capabilities**。
4. 勾选 **Automatically manage signing**。
5. 在 **Team** 中选择自己的 Personal Team 或付费 Team。
6. 将 **Bundle Identifier** 从示例值：

   ```text
   com.example.mychu.native
   ```

   改成你自己的唯一值，例如：

   ```text
   cn.yourname.mychu.native
   ```

7. 保持 `iOS Deployment Target` 为 18.0，或在明确不需要兼容旧系统时调高。手机系统必须大于等于它。
8. 等待 Xcode 创建开发证书和 Provisioning Profile。出现绿色或无错误的 Signing 状态后继续。

这个工程没有 App Groups、Push Notifications、iCloud 等额外 Capabilities；普通本地通知也不需要 APNs 证书。

如果要在手机上运行 **`⌘U` 测试**，需要给 `MyCHUTests` 和 `MyCHUUITests` 也配置相同 Team 以及各自唯一的 Bundle ID。仅运行主 App 通常不需要先配置测试 Target。

### 4.3 连接、信任与配对

1. 用数据线连接 iPhone 和 Mac。
2. 解锁 iPhone，出现“要信任此电脑吗？”时点 **信任**，输入锁屏密码。
3. Xcode 中打开 **Window → Devices and Simulators**。
4. 选择自己的 iPhone，等待配对、Preparing for Development、符号文件准备等完成。
5. 若提示下载设备支持，按 Xcode 的说明操作；手机系统较新时可能需要更新 Xcode。

### 4.4 在手机开启开发者模式

iOS 16 及之后的开发安装一般需要 Developer Mode：

1. iPhone **设置 → 隐私与安全性 → 开发者模式**。
2. 开启开关，按系统提示重新启动。
3. 重启后解锁手机，再次确认开启开发者模式。
4. 返回 Xcode 等待设备重新连接。

如果找不到这个选项，先用 Xcode 与设备完成配对，再查看；受单位管理的设备可能限制开发者模式。

### 4.5 编译并安装

1. Xcode 顶部运行设备选择 **你的 iPhone**，不要选择 `Any iOS Device` 或 Simulator。
2. 保持手机解锁。
3. 按 **`⌘R`**。
4. Xcode 编译、签名、安装并启动 App，桌面出现 **MyCHU** 图标。
5. 首次若出现“未受信任的开发者”，按 iOS 提示前往 **设置 → 通用 → VPN 与设备管理**，找到你的开发者条目并信任。某些系统版本流程会直接由开发者模式 / Xcode 完成，不一定显示独立条目。

这一步就是“下载到手机中”：由 Xcode 将你本机编译并签名的 App 安装到手机。没有提供可直接点链接安装的公开下载包。

## 5. 拔掉数据线后还能用吗？

Release 构建可按普通 App 从桌面启动；**Debug 构建在部分 iOS 版本受调试启动限制**，不要用“脱离 Xcode 后 Debug 启动失败”判断所有安装都失败。

需要长期从桌面独立使用时：

1. **Product → Scheme → Edit Scheme…**。
2. 左侧 **Run → Info**。
3. 将 **Build Configuration** 改为 **Release**。
4. 关闭窗口，仍选择自己的 iPhone，按 `⌘R` 重新编译安装。
5. 安装完成后，在 Xcode 点 Stop，再从手机桌面打开。

修改后首次会重新编译。想调试代码时可改回 Debug。

## 6. 免费账号有效期与付费分发

Apple 当前官方文档写明：Personal Team 的 Provisioning Profile 自签发起 **7 天到期**。到期后需要重新连接 Xcode，重新编译并安装。免费账号也存在 App ID / 设备和同时安装 App 数量限制，具体以 Xcode 当前提示和 Apple 文档为准。

- 自己临时体验或开发：免费 Personal Team 足够开始。
- 给他人安装或减少反复签名：通常需要 Apple Developer Program，并选择适当分发方式。
- 不要把免费开发签名当作永久安装或任意公开分发方式。

### TestFlight

需要付费开发者计划与 App Store Connect 权限：

1. 为 App 注册正式且唯一的 Bundle ID，并在 App Store Connect 创建 App。
2. Xcode 选择 **Any iOS Device (arm64)** 或相应通用真机目标。
3. **Product → Archive**。
4. 成功后打开 Organizer，选择 Archive → **Distribute App → App Store Connect**，按当前界面上传。
5. 在 App Store Connect 的 TestFlight 页面等待处理；填写必要的加密、测试与隐私信息。
6. 添加内部测试员，或按流程提交外部测试审核。
7. 测试者在 iPhone 安装 Apple 的 TestFlight，通过邀请安装。

TestFlight 与 App Store 分发前，需要实际验证学校服务，并填写完整隐私、版权和用途说明。本项目没有替你创建开发者账号、上传构建或发布。

### Ad Hoc / Development 导出 IPA

由有权限的开发者在 Organizer → Distribute App 选择对应方式，配置注册设备和签名，导出 IPA。**IPA 必须带有匹配设备/分发方式的有效签名**，不能简单通过微信、浏览器或 AirDrop 点开任意 IPA 就安装。

`.app` 模拟器产物也不能安装到实体 iPhone。

## 7. 首次使用学校数据

1. 关闭“我的 → 演示模式”，连接校园网或学校 VPN。
2. 进入 **课表 → 右上角 `+` → 同步学校课表**。首次进入会自动连接教务。
3. 如学校要求认证，App 显示官方登录页，输入账号、密码及验证码。登录成功后认证页自动关闭，后台继续查询；无需进入网页点“我的课表”。
4. App 自动请求个人课表并更新本机缓存。可在原生“查询学期”选项中选择学期，再点刷新。
5. 关闭同步页，回到课表查看日程或周历。在 **我的 → 学期与作息** 核对第一周周一和校区作息。
6. **服务 → 我的成绩 / 考试安排**：进入即自动查询，支持刷新按钮和下拉刷新。成绩可以点入课程详情；考试显示时间、地点、座位及备注。
7. 考试按选定学期查询 `examBatch.id=0`，即全部批次。页面提供学期时可在原生选择器切换。

学校查询失败、格式变化或登录取消时，保留本机数据。识别到有效空成绩或考试表时，会清空对应列表，避免继续显示已撤销的安排。课表暂不自动用空结果覆盖缓存。

研究生成绩、考试使用上游独立地址与表头别名，尚未用真实账号联调；研究生课表尚未接入。图书馆、班车、门户等尚未移植原生协议的服务保留官方网页入口。没有可用网页地址的专用服务显示当前限制。

自动同步失败时，点击“打开教务网页”，完成学校查询后可点击“读取结果”并确认保存。该入口也可直接使用学校原有功能。

本轮已通过模拟器 Debug 与真机架构 Release 编译；自动化回归证据见验证记录。未使用真实学校账号完成个人数据同步，仍需在校园网或学校 VPN 下验证。

## 8. 数据导入、导出和文件位置

- **我的 → 导出本机数据（JSON）**：系统文件保存面板。包含个人学业数据，请保管好。
- **课表 → `+` → 导入 JSON 文件**：支持本 App 导出的完整 JSON，也支持 EAMS `table0` JSON；不支持任意第三方课程文件。
- **我的 → 生成课表日历（ICS） → 分享课表日历**：分享给 Files / AirDrop / 其他支持日历文件的应用。macOS“日历 → 文件 → 导入”可导入。iOS 是否直接提供导入入口取决于目标应用，不保证所有分享入口都能一键导入。
- 旧版下载文件保留在 **文件 → 我的 iPhone → MyCHU → Downloads**；App 内“我的 → 下载的文件”可分享或删除。
- `academic-data.json` 是应用持久化数据，直接删除/修改可能造成数据读取失败。操作前先备份。

## 9. 常见问题

| 提示或现象 | 处理 |
| --- | --- |
| Signing requires a development team | 进入主 Target 的 Signing & Capabilities，勾自动签名并选 Team |
| Bundle identifier is not available | 换成自己的唯一 Bundle ID，别用示例值 |
| No profiles for… were found | 确认账号已登录、自动签名已勾选、Mac 能连接 Apple 签名服务，手机已注册且解锁 |
| Developer Mode disabled | 在手机隐私与安全性中开启，重启并再次确认 |
| iPhone is not available / Preparing… | 解锁、信任、等待配对；检查数据线，必要时更新 Xcode |
| 手机 iOS 版本不受支持 | 更新 Xcode / 下载匹配设备支持，不要只改 Deployment Target |
| glass / Tab API 编译错误 | 确保实际使用 Xcode 26+，并在 Xcode Settings → Locations 选择正确 Command Line Tools |
| 模拟器没有安装运行时 | 在 Xcode Settings → Components / Platforms 下载 iOS Runtime |
| 学校网页超时 | 检查校园网或学校 VPN；用 Safari 比较同一地址，不要直接关闭证书校验 |
| 网页未找到课表 | 在原生同步页重试；学校脚本或页面结构变化时需要更新提取器，原课表会保留 |
| 导入后周次不对 / 今天无课 | 核对第一周周一、周次、星期、单双周与校区作息 |
| 没有玻璃效果 | 需 iOS 26+；系统“降低透明度”、显示设置及界面所在层级会影响表现，不是所有内容卡片都应使用玻璃 |
| 提醒不准或没有通知 | 核对通知授权、专注模式、系统通知摘要与课程时间；重新打开 App，执行“重新安排提醒” |
| 一周后 App 无法打开 | 免费 Personal Team 签名可能到期；用同一 Bundle ID 重新构建安装，避免先卸载造成数据丢失 |
| Archive 不能运行模拟器产物 | Archive 使用真机通用目标；模拟器 `.app` 不能装入 iPhone |

## 10. 测试与命令行（可选）

Xcode 菜单 **Product → Test** 或 `⌘U`：运行模型与原生界面测试。UI 测试会启动测试 Runner 并操作界面，请在模拟器执行，以免混淆个人数据。

```sh
# 不签名的模拟器编译
xcodebuild -project MyCHU.xcodeproj -scheme MyCHU \
  -configuration Debug -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath build/DerivedData CODE_SIGNING_ALLOWED=NO build

# 先列出本机模拟器，再选名称或 UUID
xcrun simctl list devices available

# 以自己的模拟器 UUID 替换 SIMULATOR_UUID
xcodebuild -project MyCHU.xcodeproj -scheme MyCHU \
  -destination 'platform=iOS Simulator,id=SIMULATOR_UUID' \
  -derivedDataPath build/DerivedData CODE_SIGNING_ALLOWED=NO test
```

如果同时安装多个 Xcode，可在 Xcode Settings → Locations 更换 Command Line Tools；也可以显式设置 `DEVELOPER_DIR` 指向目标 Xcode 的 Contents/Developer。

## 官方参考（2026-11-30 核对）

- Apple：在模拟器或设备运行 App：
  https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices
- Apple：开启开发者模式：
  https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device
- Apple：Personal Team 与 7 天开发签名限制：
  https://developer.apple.com/help/account/basics/about-your-developer-account
- Apple：采用 Liquid Glass：
  https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass
- Apple：TestFlight：
  https://developer.apple.com/testflight/
