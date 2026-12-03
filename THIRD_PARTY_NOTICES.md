# 上游、授权与数据归属

本项目是 MyCHU 的原生 SwiftUI iOS 移植，并非原作者官方发布。

- 上游：https://github.com/RinnMoe/my_chu
- 核对快照：`fbb9c1ce2b9e99d305eeacae5329bd1712e17f7e`
- 获取日期：2026-11-30
- 上游及本项目代码：Mozilla Public License 2.0，完整正文见 `LICENSE`。
- 原项目名称与图标保留用于辨识来源，不代表商标授权或官方背书。
- 使用图标：上游 `logo.png`，为满足 AppIcon 不带透明通道的要求移除透明通道。

## 改编代码

`MyCHU/Resources/EAMSSnapshot.js` 改编自上游
`lib/apps/academic_web/shuwei_schedule_parser.dart` 的 `table0Script`。

`MyCHU/Services/ScheduleParser.swift` 将上游相同文件的课表格子分组、周次位图（第 0 位保留）与不连续节次拆分规则移植到 Swift。

教务查询地址、学校作息来自上游 `service_endpoints.dart` 与 `teaching_schedule_service.dart`。未复制第三方密码加密、验证码 OCR 或 Flutter 依赖。

## 地图数据库

`MyCHU/Resources/Campuses.json` 由上游以下文件整理而来：

- `assets/maps/campuses.json`
- `assets/maps/{weishui,beiyuan,yanta,xiaozhai}/places.json`
- 相应目录中的 `attribution.json`

保留校区、建筑名、别名、教室编码及中心坐标；多边形使用顶点均值作为标注点，不是测绘级建筑中心。全体 390 个地点：渭水 147、校本部 210、雁塔 9、小寨 24。地点与入口可能变化。

© OpenStreetMap contributors。上游署明来源 OpenStreetMap / Geofabrik，OSM 数据快照 `2026-08-06`，适用 ODbL 1.0：
https://opendatacommons.org/licenses/odbl/1-0/
https://www.openstreetmap.org/copyright

整理后的数据库随本项目提供，数据库部分沿用 ODbL 1.0；该授权与代码 MPL-2.0 分开适用。Apple Maps 在线底图由 Apple 提供，保留其系统内置归属信息。本项目不打包上游 Mapbox 图块、字体或地图 SDK。

学校网站、邮箱、第三方服务的商标、内容与隐私条款属于其运营方。

本轮新增 EAMSOpen.js、EAMSGuard.js、EAMSReady.js、EAMSSemesters.js，来自同一上游 `lib/apps/academic_web/shuwei_schedule_parser.dart` 的对应脚本，按 MPL-2.0 保留来源。
