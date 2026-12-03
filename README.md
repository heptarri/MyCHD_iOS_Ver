# MyCHU · 原生 iOS 移植版

使用 **SwiftUI + UIKit + WebKit + MapKit** 实现的长安大学第三方校园助手。
基于 [RinnMoe/my_chu](https://github.com/RinnMoe/my_chu) 的功能、学校服务地址、课表提取规则与校园地点数据移植。

<p>
  <img alt="Platform" src="https://img.shields.io/badge/Platform-iOS%20%7C%20iPadOS%2018%2B-blue">
  <img alt="Xcode" src="https://img.shields.io/badge/Xcode-26%2B-blue">
  <img alt="SwiftUI" src="https://img.shields.io/badge/UI-SwiftUI-orange">
  <img alt="License" src="https://img.shields.io/badge/License-MPL%202.0-brightgreen">
</p>

**直接用 Xcode 打开 `MyCHU.xcodeproj`。无需 Flutter SDK、Dart、CocoaPods、Homebrew、Mapbox Token 或外部 Swift 包。**

## 目录

- [系统要求](#系统要求)
- [功能特性](#功能特性)
- [界面预览](#界面预览)
- [快速开始](#快速开始)
- [构建与测试](#构建与测试)
- [项目结构](#项目结构)
- [当前边界与路线图](#当前边界与路线图)
- [参与贡献](#参与贡献)
- [许可证](#许可证)
- [致谢与第三方](#致谢与第三方)

## 系统要求

| 项目       | 要求                                                                   |
| ---------- | ---------------------------------------------------------------------- |
| 系统版本   | iOS / iPadOS **18.0** 及以上；iOS 26+ 使用 Liquid Glass 系统样式       |
| 构建工具   | **Xcode 26 或更新版本**，需包含 iOS SDK                                |
| 开发语言   | Swift，界面使用 SwiftUI；无 Dart / Flutter 运行时                      |
| 第三方依赖 | 无：不需要 CocoaPods、Homebrew、XcodeGen、外部 Swift 包或 Mapbox Token |
| 运行设备   | iPhone 或 iPad；模拟器可直接运行，真机需自备 Apple Account 签名        |
| 在线功能   | 部分服务需要校园网 / 学校 VPN 与本人学校账号                           |

## 功能特性

### 课程与教务

- 原生今日课程、日程 / 周课表、课程详情及增删改。
- 本科 EAMS 课表自动查询、成绩和考试自动同步；支持本机 JSON 导入 / 导出和 ICS 日历导出。
- 学期起始日期与渭水 / 南校区作息。

### 校园与地图

- 4 个校区、390 个校园地点、教室编码 / 名称搜索与 Apple 地图导航。
- 内置 30 余项校园服务目录：课表、成绩、考试为原生查询，图书馆、畅课、校历、班车、校园网、学信网等保留学校官方网页入口。

### 空闲充电桩

- 站点目录 + 全校快照 + 逐批实时状态，支持分区 / 校区筛选、搜索、只看空闲、排序与 Apple 地图定位。

### 通用能力

- 学校官方登录、后台教务查询与原生数据页面；同步失败可打开教务网页，未原生化的服务保留官方网页入口。
- UserNotifications 本地提醒、隐私说明、演示模式、深浅色、动态字体及 iPad 自适应导航。
- iOS 26+ 使用系统 Liquid Glass 标签栏、导航栏和按钮；iOS 18 使用原生兼容样式。

## 界面预览

| 今日课程                                                                     | 周课表                                                                  | 校园服务                                                                  |
| ---------------------------------------------------------------------------- | ----------------------------------------------------------------------- | ------------------------------------------------------------------------- |
| <img src="docs/screenshots/iPhone-今日-浅色.png" alt="今日课程" width="240"> | <img src="docs/screenshots/iPhone-周课表.png" alt="周课表" width="240"> | <img src="docs/screenshots/本轮-校园服务.png" alt="校园服务" width="240"> |

| 原生成绩                                                                  | 充电桩                                                                    | iPad                                                              |
| ------------------------------------------------------------------------- | ------------------------------------------------------------------------- | ----------------------------------------------------------------- |
| <img src="docs/screenshots/本轮-原生成绩.png" alt="原生成绩" width="240"> | <img src="docs/screenshots/本轮-充电桩原生.png" alt="充电桩" width="240"> | <img src="docs/screenshots/iPad-今日.png" alt="iPad" width="240"> |

更多截图见 `docs/screenshots/`。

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

## 构建与测试

仓库根目录的 `Makefile` 是构建与测试命令的单一事实来源：

```sh
make build   # 构建 MyCHU（iOS Simulator，无需签名）
make test    # 在模拟器上只运行 MyCHUTests 单元测试
```

`make test` 默认使用 `iPhone 18 Pro` 模拟器；如本机没有该模拟器，可覆盖目标：

```sh
make test SIMULATOR_DESTINATION='platform=iOS Simulator,name=iPhone 16'
```

`MyCHUUITests` 中的界面测试不在 `make test` 范围内，可在 Xcode 中运行 **Product → Test** 执行单元与界面测试。

工程已经生成，日常开发无需运行工程生成脚本。若新增 Swift 文件需将它加入 Xcode Target，或运行 `python3 scripts/generate_project.py` 重新生成；**生成脚本会覆盖工程中的 Team / Bundle ID 等人工修改，先备份工程。**

已安装 Node.js 时，可用 `node --test scripts/test_academic_extractors.cjs` 单独验证教务数据提取脚本。

## 项目结构

- `MyCHU/` 存放应用入口、界面、数据模型、服务和随包资源。
- `MyCHUTests/` 和 `MyCHUUITests/` 分别存放单元测试和界面测试。
- `docs/` 存放安装说明、移植说明、验证记录和界面截图。
- `scripts/` 存放 Xcode 工程生成脚本及教务数据提取测试。

## 当前边界与路线图

这是原生 iOS 工程，**尚未与上游全部数十项功能达到完整对等**。

本科课表、成绩和考试已有自动查询实现，研究生成绩和考试加入对应地址及表头别名。同步结果在原生页面显示，学校认证在登录页完成；图书馆、班车等未原生化服务保留官方网页入口。没有可用网页的专用服务说明当前限制。

模拟器、真机架构构建与自动化测试的历史结果见[验证记录](docs/验证记录.md)。

上游的体测计算器、畅课签到、AI 助手“问Yui”没有公开网页入口，本版未提供对应入口；宿舍电费专用协议、蓝牙插座控制、IMAP/SMTP 邮箱、自动静默换票/重登、验证码 OCR、WidgetKit、Live Activities 与室内楼层图等专用能力也未移植。
应用内“我的 → 功能移植状态”同步说明这些边界。

未使用真实学校账号、校园 VPN 或实体 iPhone 验证在线服务。构建和自动化测试不代表学校所有页面已联调完成。

### 路线图

后续工作以补齐全功能对等为目标，优先级大致为：

- 需要真实学校账号与校园网 / VPN 的联调验证（CAS 跨站认证、研究生业务、全部线上表格）。
- 实体 iPhone 签名安装、TestFlight 与 App Store 审核流程验证。
- 补齐上游仍缺失的能力：体测计算器、畅课签到、AI 助手“问Yui”等。
- 视需要评估专用协议的移植与室内楼层图、WidgetKit、Live Activities 等系统集成。

路线图仅说明当前计划，不代表承诺的发布时间。

## 参与贡献

欢迎提交 Issue 与 Pull Request。

1. Fork 本仓库并从 `main` 创建功能分支。
2. 按 [系统要求](#系统要求) 准备 Xcode 环境，用 `MyCHU.xcodeproj` 开发。
3. 修改后确保 `make build` 与 `make test` 通过；涉及教务解析脚本时同时运行 `node --test scripts/test_academic_extractors.cjs`。
4. 提交 PR，并说明改动动机、影响范围与验证方式。

涉及安装、签名或移植范围的细节，请先阅读：

- [Xcode 编译、运行与安装到 iPhone](docs/Xcode编译与真机安装.md)
- [架构、移植范围与后续工作](docs/原生移植说明.md)
- [验证记录](docs/验证记录.md)

请勿提交个人签名 Team、Bundle Identifier 或其他本地配置改动。上游项目本身的改动应提交到 [RinnMoe/my_chu](https://github.com/RinnMoe/my_chu)。

## 许可证

- 代码采用 [Mozilla Public License 2.0](LICENSE)（MPL-2.0）。
- 地图数据库采用 [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/)。
- 上游代码、图标与数据来源见[第三方声明](THIRD_PARTY_NOTICES.md)。

本项目是 MyCHU 的第三方原生移植，并非原作者官方发布；原项目名称与图标保留用于辨识来源，不代表商标授权或官方背书。

## 致谢与第三方

- 功能、学校服务地址、课表提取规则与校园地点数据来自上游 [RinnMoe/my_chu](https://github.com/RinnMoe/my_chu)，按 MPL-2.0 使用。
- 地图数据来自 OpenStreetMap contributors，适用 ODbL 1.0；Apple Maps 在线底图由 Apple 提供。
- 完整的来源、改编代码与数据归属说明见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
