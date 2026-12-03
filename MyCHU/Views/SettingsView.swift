import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(AcademicStore.self) private var store
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("remindersEnabled") private var remindersEnabled = false
    @AppStorage("reminderLead") private var reminderLead = 20
    @State private var login = false
    @State private var confirmClear = false
    @State private var confirmLogout = false
    @State private var message: Message?
    @State private var exporting = false
    @State private var document = JSONDocument(data: Data())
    @State private var calendarFile: URL?
    @State private var openingDate = Date()
    @State private var south = false
    @State private var saving = false
    var body: some View {
        Form {
            Section {
                HStack(spacing: 16) {
                    Image(systemName: "person.crop.circle.fill").font(.system(size: 52)).foregroundStyle(.blue.gradient)
                    VStack(alignment: .leading,spacing: 5) {
                        Text("你的校园空间").font(.headline)
                        Text("登录凭据由学校网页管理").font(.caption).foregroundStyle(.secondary)
                    }
                }.padding(.vertical,8)
                Button("打开统一身份认证",systemImage: "person.badge.key") { login = true }
                Button("退出网页登录",systemImage: "rectangle.portrait.and.arrow.right") { confirmLogout = true }
            } footer: { Text("登录后，在课表、成绩或考试页面自动查询。教务会话失效时会要求重新认证；尚未原生化的服务可打开学校网页。") }
            Section("外观") {
                Picker("显示模式",selection: $appearance) { Text("跟随系统").tag("system"); Text("浅色").tag("light"); Text("深色").tag("dark") }
                LabeledContent("界面",value: "SwiftUI / iOS 系统材质")
                Text("iOS 26 及以上采用系统 Liquid Glass 导航栏、标签栏和按钮。较早系统使用对应原生样式；透明度和动态效果遵循辅助功能设置。").font(.caption).foregroundStyle(.secondary)
            }
            Section {
                DatePicker("第一周周一",selection: $openingDate,displayedComponents: .date)
                    .environment(\.timeZone,AcademicClock.calendar.timeZone)
                Toggle("使用南校区作息",isOn: $south)
                Button("保存学期设置") {
                    do {
                        try store.configure(start: openingDate,south: south)
                        openingDate = store.data.semesterStart
                        message = Message(title: "已保存",text: "第一周日期已对齐到所在周的周一。")
                    } catch { message = Message(title: "保存失败",text: error.localizedDescription) }
                }
            } header: { Text("学期与作息") } footer: { Text("默认开学日期为首次启动所在周的周一。导入真实课表后必须修改为学校实际开学第一周周一；当前使用北京时间。") }
            Section {
                Toggle("课程和考试提醒",isOn: Binding(get: { remindersEnabled },set: { enabled in
                    if enabled { Task { await enableReminders() } }
                    else { remindersEnabled = false; NotificationService.shared.cancel() }
                })).disabled(saving || store.isDemo)
                Stepper("课前 \(reminderLead) 分钟",value: $reminderLead,in: 5...120,step: 5)
                Button("重新安排提醒") { Task { await reschedule() } }.disabled(!remindersEnabled || store.isDemo)
                Button("打开系统通知设置") { UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!) }
            } header: { Text("提醒") } footer: { Text("仅基于本机已导入数据，课程安排未来 14 天，考试提前 24 小时，合计保留最近 60 条。重新打开 App 会补充排程；系统专注模式与通知设置可能影响送达。") }
            Section {
                Toggle("演示模式",isOn: Binding(get: { store.isDemo },set: { enabled in
                    AcademicSync.shared.cancel()
                    store.toggleDemo(enabled)
                    openingDate = store.data.semesterStart; south = store.data.southCampus
                    if enabled { NotificationService.shared.cancel() }
                })).accessibilityIdentifier("demoMode")
                if store.isDemo { Text("演示模式已开启").foregroundStyle(.orange) }
            } footer: { Text("演示数据始终标为示例，仅在内存中使用，退出后恢复个人数据；演示数据不会创建通知。") }
            Section("数据与导出") {
                Button("导出本机数据（JSON）",systemImage: "square.and.arrow.up") {
                    do {
                        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted,.sortedKeys]
                        document = JSONDocument(data: try encoder.encode(store.data)); exporting = true
                    } catch { message = Message(title: "导出失败",text: error.localizedDescription) }
                }
                Button("生成课表日历（ICS）",systemImage: "calendar.badge.plus") {
                    do { calendarFile = try CalendarExporter.write(store.data) }
                    catch { message = Message(title: "导出失败",text: error.localizedDescription) }
                }
                if let calendarFile { ShareLink(item: calendarFile) { Label("分享课表日历",systemImage: "square.and.arrow.up") } }
                NavigationLink { DownloadsView() } label: { Label("下载的文件",systemImage: "folder") }
                Button("清除学业数据",role: .destructive) { confirmClear = true }.disabled(store.isDemo)
            }
            Section("关于") {
                LabeledContent("版本",value: "1.0.0 · 原生移植版")
                NavigationLink("隐私说明") { PrivacyView() }
                NavigationLink("功能移植状态") { FeatureStatusView() }
                NavigationLink("开源与数据来源") { LicensesView() }
                Link("原项目 GitHub",destination: URL(string: "https://github.com/RinnMoe/my_chu")!)
            }
        }
        .navigationTitle("我的")
        .onAppear { openingDate = store.data.semesterStart; south = store.data.southCampus }
        .sheet(isPresented: $login) { BrowserScreen(service: .login) }
        .fileExporter(isPresented: $exporting,document: document,contentType: .json,defaultFilename: "MyCHU-学业数据") { result in
            if case .failure(let error) = result { message = Message(title: "导出失败",text: error.localizedDescription) }
        }
        .confirmationDialog("清除本机课表、成绩与考试？",isPresented: $confirmClear,titleVisibility: .visible) {
            Button("清除",role: .destructive) {
                do { AcademicSync.shared.cancel(); try store.clear(); AcademicSync.shared.reset(); NotificationService.shared.cancel(); openingDate = store.data.semesterStart }
                catch { message = Message(title: "清除失败",text: error.localizedDescription) }
            }
        } message: { Text("会同时取消提醒。此操作不能恢复，建议先导出 JSON。下载的文件和网页登录会话单独保留。") }
        .confirmationDialog("清除所有学校网页登录会话？",isPresented: $confirmLogout,titleVisibility: .visible) {
            Button("退出登录",role: .destructive) { Task { AcademicSync.shared.reset(); await CampusBrowser.clearSession(); NotificationService.shared.cancel(); remindersEnabled = false; message = Message(title: "已清除会话",text: "本机学业数据仍保留；共用此手机时，可另外清除学业数据及下载文件。") } }
        }
        .alert(Text(message?.title ?? ""), isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) { Button("好") { message = nil } } message: { Text(message?.text ?? "") }
    }
    private func enableReminders() async {
        saving = true; defer { saving = false }
        do {
            let allowed = try await NotificationService.shared.request()
            remindersEnabled = allowed
            if allowed { await reschedule() }
            else { message = Message(title: "通知未开启",text: "请在系统设置中允许通知，再开启提醒。") }
        } catch { message = Message(title: "无法开启提醒",text: error.localizedDescription) }
    }
    private func reschedule() async {
        do {
            let count = try await NotificationService.shared.refresh(data: store.data,enabled: remindersEnabled,leadMinutes: reminderLead,isDemo: store.isDemo)
            message = Message(title: "提醒已更新",text: "当前已安排 \(count) 条本地提醒。")
        } catch { message = Message(title: "排程失败",text: error.localizedDescription) }
    }
}

struct DownloadsView: View {
    @State private var files: [URL] = []
    @State private var error: String?
    var body: some View {
        List {
            if files.isEmpty { ContentUnavailableView("暂无下载文件",systemImage: "folder",description: Text("学校网页中下载的课件和文档会保存在这里，也可在“文件 → 我的 iPhone → MyCHU”中找到。")) }
            ForEach(files,id: \.self) { file in
                ShareLink(item: file) { Label(file.lastPathComponent,systemImage: "doc") }
            }
            .onDelete { indices in
                do {
                    for index in indices { try FileManager.default.removeItem(at: files[index]) }
                    load()
                } catch { self.error = error.localizedDescription; load() }
            }
        }
        .navigationTitle("下载文件")
        .toolbar { EditButton() }
        .onAppear(perform: load)
        .alert("文件操作失败",isPresented: Binding(get: { error != nil },set: { if !$0 { error = nil } })) { Button("好") { error = nil } } message: { Text(error ?? "") }
    }
    private func load() {
        let folder = URL.documentsDirectory.appending(path: "Downloads")
        if !FileManager.default.fileExists(atPath: folder.path) { files = []; return }
        do { files = try FileManager.default.contentsOfDirectory(at: folder,includingPropertiesForKeys: nil).sorted { $0.lastPathComponent < $1.lastPathComponent } }
        catch { self.error = error.localizedDescription }
    }
}

struct PrivacyView: View {
    var body: some View {
        List {
            Section("本机数据") { Text("课表、成绩、考试以 JSON 保存在 App 的 Documents 中，并使用 iOS 文件保护。文件可通过“文件”App 和系统备份访问；导出的数据可能包含个人信息，请自行保管。App 不上传这些数据，也不集成统计或广告 SDK。") }
            Section("学校登录") { Text("使用 WKWebView 打开学校官方服务，凭据直接提交至相应网站。本客户端不读取密码字段、不保存密码、不自动识别验证码。WebKit 在本机保存网站 Cookie 与网页存储。设置中的“退出网页登录”可清除这些会话。") }
            Section("数据提取") { Text("打开成绩或考试页面、进入课表同步页时，App 会自动请求 bkjw.chd.edu.cn 或 yjs.chd.edu.cn，并在后台解析教务对象与表格，成功后更新本机缓存。学校登录和网页服务使用内置浏览器，也可手动读取教务查询结果。刷新失败保留已有数据；识别到有效空成绩或考试表时会清空对应缓存。数据准确性请以教务系统为准。") }
            Section("外部服务") { Text("在线校园服务连接其对应运营方，遵循该网站的隐私条款。Apple 地图按 Apple 的条款提供底图与导航。部分学校网站使用 HTTP，因此信息可能未加密；请优先在可信校园网络中使用。") }
            Section("权限") { Text("定位仅在点击地图定位后请求；通知仅在主动开启提醒时请求。当前版本不申请相机、麦克风、蓝牙、通讯录或相册权限。") }
            Section("清除数据") { Text("清除学业数据会删除本地课表、成绩和考试并取消提醒；网页登录与下载文件需要分别清除。卸载 App 会移除沙盒数据，但系统备份和已导出的文件不由 App 删除。") }
        }.navigationTitle("隐私说明")
    }
}

struct FeatureStatusView: View {
    var body: some View {
        List {
            Section("原生实现") {
                Text("今日课程、日程/周课表、课程增删改、JSON 导入导出、ICS 导出、成绩与考试列表、空闲充电桩实时查询、当地作息、通知、深浅色、iPad 导航、校园地点搜索和 MapKit 地图。")
            }
            Section("原生自动查询") {
                Text("本科 EAMS 课表自动进入查询页并读取 table0，可选择学期；成绩自动解析历史成绩表；考试自动选择当前学期与全部批次明细。研究生成绩与考试使用独立接口与表头别名，尚待真实账号验证。研究生课表尚未实现。")
            }
            Section("尚未接入的原生服务") {
                Text("图书馆、畅课、直录播、第二课堂、全校排课、体育、评教、校历、校园门户、班车、校园网、学信网、可信文档、资料站、校园邮箱等。有官方网页的服务保留内置浏览器入口；没有可用网页地址的专用服务会说明当前限制。")
            }
            Section("尚未移植") {
                Text("体测计算器、畅课签到、AI 助手「问Yui」等原项目内置应用暂无公开网页入口，本版未提供对应入口。宿舍电费协议、云达人插座/BLE 控制、IMAP/SMTP 邮箱、自动会话换票与静默重登、验证码 OCR、Live Activities、WidgetKit 桌面组件、室内楼层图等专用能力也未移植。")
            }
            Section("验证范围") {
                Text("本地代码检查与构建结果见项目中的 docs/验证记录.md。没有真实学校账号和设备时，不能据此认定所有在线服务可用。")
            }
        }.navigationTitle("移植状态")
    }
}

struct LicensesView: View {
    var body: some View {
        List {
            Section("MyCHU") {
                Text("基于 RinnMoe/my_chu 的功能、服务地址、课表提取算法和校园地点数据进行原生 iOS 移植。上游快照：fbb9c1ce2b9e99d305eeacae5329bd1712e17f7e。遵循 Mozilla Public License 2.0；完整授权见随附 LICENSE。")
                Link("查看上游源码",destination: URL(string: "https://github.com/RinnMoe/my_chu")!)
            }
            Section("校园地图数据") {
                Text("校园地点数据派生自 MyCHU assets/maps，部分基于 OpenStreetMap。© OpenStreetMap 贡献者；OSM 数据适用 ODbL。Apple Maps 提供在线底图；内建数据仅供校园地点参考，不保证建筑轮廓或入口完全准确。")
                Link("OpenStreetMap 授权",destination: URL(string: "https://www.openstreetmap.org/copyright")!)
            }
            Section("Apple 框架") { Text("SwiftUI、UIKit、WebKit、MapKit、CoreLocation、UserNotifications。无 Flutter、CocoaPods、外部 Swift 包依赖。") }
        }.navigationTitle("开源与来源")
    }
}
