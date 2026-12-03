# MyCHU · 原生 iOS 移植版

使用 **SwiftUI + UIKit + WebKit + MapKit** 实现的长安大学第三方校园助手。
基于 [RinnMoe/my_chu](https://github.com/RinnMoe/my_chu) 的功能、学校服务地址、课表提取规则与校园地点数据移植。

**直接用 Xcode 打开 `MyCHU.xcodeproj`。无需 Flutter SDK、Dart、CocoaPods、Homebrew、Mapbox Token 或外部 Swift 包。**

## 快速开始

1. 使用 Xcode 26 或更新版本；目标系统 iOS / iPadOS 18.0 及以上。
2. 打开 `MyCHU.xcodeproj`，选择 `MyCHU` Scheme。
3. 选择 iPhone 模拟器，按 `⌘R`。
4. 安装到自己的 iPhone：在 Signing & Capabilities 中选自己的 Team，把 Bundle Identifier 改为唯一值，连接并信任手机，打开开发者模式，选择该手机后按 `⌘R`。

签名、真机安装、TestFlight 和常见错误见下列文档。

- [Xcode 编译、运行与安装到 iPhone](docs/Xcode编译与真机安装.md)
- [架构、移植范围与后续工作](docs/原生移植说明.md)
- [本次实际验证记录](docs/验证记录.md)
- [上游授权及地图数据来源](THIRD_PARTY_NOTICES.md)

## 已实现

- 原生今日课程、日程 / 周课表、课程详情及增删改。
- 本科 EAMS 课表自动查询、成绩和考试自动同步；支持本机 JSON 导入 / 导出和 ICS 日历导出。
- 学期起始日期与渭水 / 南校区作息。
- 学校官方登录、后台教务查询与原生数据页面；同步失败可打开教务网页，未原生化的服务保留官方网页入口。
- 内置 30 余项校园服务目录：课表、成绩、考试为原生查询，图书馆、畅课、校历、班车、校园网、学信网等保留学校官方网页入口。
- 空闲充电桩原生查询：站点目录 + 全校快照 + 逐批实时状态，支持分区/校区筛选、搜索、只看空闲、排序与 Apple 地图定位。
- 4 个校区、390 个校园地点、教室编码 / 名称搜索与 Apple 地图导航。
- UserNotifications 本地提醒、隐私说明、演示模式、深浅色、动态字体及 iPad 自适应导航。
- iOS 26+ 使用系统 Liquid Glass 标签栏、导航栏和按钮；iOS 18 使用原生兼容样式。

## 界面预览和项目结构

| 今日课程                                                                     | 周课表                                                                  | 校园服务                                                                  |
| ---------------------------------------------------------------------------- | ----------------------------------------------------------------------- | ------------------------------------------------------------------------- |
| <img src="docs/screenshots/iPhone-今日-浅色.png" alt="今日课程" width="240"> | <img src="docs/screenshots/iPhone-周课表.png" alt="周课表" width="240"> | <img src="docs/screenshots/本轮-校园服务.png" alt="校园服务" width="240"> |

- `MyCHU/` 存放应用入口、界面、数据模型、服务和随包资源。
- `MyCHUTests/` 和 `MyCHUUITests/` 分别存放单元测试和界面测试。
- `docs/` 存放安装说明、移植说明、验证记录和界面截图。
- `scripts/` 存放 Xcode 工程生成脚本及教务数据提取测试。

## 当前边界

这是原生 iOS 工程，**尚未与上游全部数十项功能达到完整对等**。

本科课表、成绩和考试已有自动查询实现，研究生成绩和考试加入对应地址及表头别名。同步结果在原生页面显示，学校认证在登录页完成；图书馆、班车等未原生化服务保留官方网页入口。没有可用网页的专用服务说明当前限制。

模拟器、真机架构构建与自动化测试的历史结果见[验证记录](docs/验证记录.md)。

上游的体测计算器、畅课签到、AI 助手“问Yui”没有公开网页入口，本版未提供对应入口；宿舍电费专用协议、蓝牙插座控制、IMAP/SMTP 邮箱、自动静默换票/重登、验证码 OCR、WidgetKit、Live Activities 与室内楼层图等专用能力也未移植。
应用内“我的 → 功能移植状态”同步说明这些边界。

未使用真实学校账号、校园 VPN 或实体 iPhone 验证在线服务。构建和自动化测试不代表学校所有页面已联调完成。

## 命令行（可选）

```sh
xcodebuild -project MyCHU.xcodeproj -scheme MyCHU \
  -configuration Debug -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath build/DerivedData CODE_SIGNING_ALLOWED=NO build
```

也可以直接使用仓库根目录的 `Makefile`：

```sh
make build   # 构建 MyCHU（iOS Simulator，无需签名）
make test    # 在模拟器上只运行 MyCHUTests 单元测试
```

`make test` 默认使用 `iPhone 18 Pro` 模拟器；如本机没有该模拟器，可覆盖目标：

```sh
make test SIMULATOR_DESTINATION='platform=iOS Simulator,name=iPhone 16'
```

工程已经生成，无需运行工程生成脚本。若新增 Swift 文件需将它加入 Xcode Target，或运行 `python3 scripts/generate_project.py` 重新生成；**生成脚本会覆盖工程中的 Team / Bundle ID 等人工修改，先备份工程。**

在 Xcode 中运行 **Product → Test** 可执行单元和界面测试。已安装 Node.js 时，可用 `node --test scripts/test_academic_extractors.cjs` 单独验证教务数据提取脚本。

## 授权与来源

代码采用 [MPL-2.0](LICENSE)，地图数据库采用 ODbL 1.0。上游代码、图标与数据来源见[第三方声明](THIRD_PARTY_NOTICES.md)。
