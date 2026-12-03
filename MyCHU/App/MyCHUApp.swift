import SwiftUI

@main
struct MyCHUApp: App {
    @State private var store = AcademicStore()
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("privacyAccepted") private var privacyAccepted = false
    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .preferredColorScheme(appearance == "dark" ? .dark : appearance == "light" ? .light : nil)
                .tint(.blue)
                .sheet(isPresented: Binding(get: { !privacyAccepted },set: { _ in })) {
                    WelcomeView { privacyAccepted = true }
                        .interactiveDismissDisabled()
                }
        }
    }
}

struct RootView: View {
    @Environment(AcademicStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab = 0
    @State private var sync = AcademicSync.shared
    @AppStorage("remindersEnabled") private var remindersEnabled = false
    @AppStorage("reminderLead") private var reminderLead = 20
    @State private var notificationError: String?
    var body: some View {
        TabView(selection: $tab) {
            Tab("今日",systemImage: "house",value: 0) { NavigationStack { TodayView() } }
            Tab("课表",systemImage: "calendar",value: 1) { NavigationStack { ScheduleView() } }
            Tab("服务",systemImage: "square.grid.2x2",value: 2) { NavigationStack { ServicesView() } }
            Tab("校园",systemImage: "map",value: 3) { NavigationStack { CampusMapView() } }
            Tab("我的",systemImage: "person.crop.circle",value: 4) { NavigationStack { SettingsView() } }
        }
        .tabViewStyle(.sidebarAdaptable)
        // Keep the synchronization client mounted independently of lazy list rows
        // and tab changes. WebKit needs a view host to execute the EAMS AJAX flow.
        .background(alignment: .topLeading) {
            if let browser = sync.browser, !sync.needsLogin {
                CampusWebView(browser: browser)
                    .frame(width: 1024, height: 768)
                    .opacity(0.01).frame(width: 1, height: 1).clipped()
                    .allowsHitTesting(false).accessibilityHidden(true)
            }
        }
        .task(id: reminderIdentity) {
            do {
                _ = try await NotificationService.shared.refresh(data: store.data,enabled: remindersEnabled,leadMinutes: reminderLead,isDemo: store.isDemo)
            } catch { notificationError = error.localizedDescription }
        }
        .alert("提醒排程失败",isPresented: Binding(get: { notificationError != nil },set: { if !$0 { notificationError = nil } })) {
            Button("好") { notificationError = nil }
        } message: { Text(notificationError ?? "") }
    }
    private var reminderIdentity: String {
        let data = (try? JSONEncoder().encode(store.data)) ?? Data()
        return "\(scenePhase == .active)-\(remindersEnabled)-\(reminderLead)-\(store.isDemo)-\(data.hashValue)"
    }
}

struct WelcomeView: View {
    let accept: () -> Void
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading,spacing: 28) {
                    Image(systemName: "building.2.crop.circle.fill").font(.system(size: 72)).foregroundStyle(.blue).accessibilityHidden(true)
                    VStack(alignment: .leading,spacing: 12) {
                        Text("校园生活，\n轻松一点。").font(.largeTitle.bold())
                        Text("MyCHU 原生 iOS 版").font(.title3).foregroundStyle(.secondary)
                    }
                    Label("课表、成绩与考试，在原生界面中查看。",systemImage: "calendar")
                    Label("在学校官方登录页输入凭据，App 不采集或保存密码。",systemImage: "lock.shield")
                    Label("课程数据保存在本机；学校网站使用 WebKit 持久化登录会话。",systemImage: "iphone")
                    Label("校园地图使用 Apple 地图；使用在线服务时会连接对应服务商。",systemImage: "map")
                    Text("这是第三方开源客户端，与学校官方无隶属关系。部分服务需校园网或学校 VPN。尚未移植的专用协议会在服务页明确说明。").font(.footnote).foregroundStyle(.secondary)
                    NavigationLink("阅读隐私说明") { PrivacyView() }
                    GlassButton(title: "同意并开始",symbol: "arrow.right",action: accept)
                        .frame(maxWidth: .infinity)
                }
                .padding(28)
            }
        }
    }
}
