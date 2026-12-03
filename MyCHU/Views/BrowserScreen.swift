import SwiftUI

/// Native academic services and official websites share the same persistent
/// WebKit cookie store, so each service can complete its own school login.
struct BrowserScreen: View {
    let service: CampusService
    var body: some View {
        if service.nativePage == .chargingPile { ChargingPileScreen() }
        else if service.capture != nil { NativeServiceScreen(service: service) }
        else { ServiceWebScreen(service: service) }
    }
}

struct ServiceWebScreen: View {
    @Environment(AcademicStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @StateObject private var browser: CampusBrowser
    @State private var message: Message?
    @State private var pending: CampusBrowser.CaptureResult?
    @State private var confirmCapture = false
    @State private var capturing = false
    let service: CampusService

    init(service: CampusService) {
        self.service = service
        _browser = StateObject(wrappedValue: CampusBrowser(service: service))
    }
    var body: some View {
        NavigationStack {
            if service.url == nil {
                ContentUnavailableView(service.name,systemImage: service.symbol,description: Text(service.limitation ?? "上游未提供可直接打开的网页入口。"))
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
            } else {
                VStack(spacing: 0) {
                    if browser.isLoading { ProgressView(value: browser.progress).accessibilityLabel("学校网页加载进度") }
                    if let error = browser.error {
                        VStack(alignment: .leading,spacing: 8) {
                            Label("学校页面未能正常加载",systemImage: "wifi.exclamationmark").font(.headline)
                            Text(error).font(.caption).textSelection(.enabled)
                            Text("请检查校园网或学校 VPN；登录一个服务后，其他服务仍可能需要单独完成认证。").font(.caption).foregroundStyle(.secondary)
                            Button("重试") { if let url = browser.webView.url ?? service.url { browser.load(url) } }
                        }.padding().frame(maxWidth: .infinity,alignment: .leading).background(.thinMaterial)
                    }
                    CampusWebView(browser: browser)
                    if service.capture != nil {
                        HStack {
                            Text("自动同步失败时，可在学校页面完成查询后读取结果。").font(.caption).foregroundStyle(.secondary)
                            Button(capturing ? "读取中…" : "读取结果") { Task { await capture() } }
                                .disabled(capturing || store.isDemo || browser.isLoading)
                        }.padding().background(.bar)
                    }
                }
                .navigationTitle(service.name).navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("完成") { browser.stop(); dismiss() } }
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Button("后退",systemImage: "chevron.left") { browser.webView.goBack() }.disabled(!browser.canGoBack)
                        Menu {
                            Button("前进",systemImage: "chevron.right") { browser.webView.goForward() }.disabled(!browser.canGoForward)
                            Button("重新加载",systemImage: "arrow.clockwise") { if let url = browser.webView.url ?? service.url { browser.load(url) } }
                            if let url = browser.currentURL ?? service.url { Link("在 Safari 中打开",destination: url) }
                            if let file = browser.downloadedFile { ShareLink(item: file) { Label("分享下载文件",systemImage: "square.and.arrow.up") } }
                        } label: { Image(systemName: "ellipsis.circle") }
                        .accessibilityLabel("网页操作")
                    }
                }
                .safeAreaInset(edge: .top,spacing: 0) {
                    if let url = browser.currentURL ?? service.url {
                        Label(url.host ?? "学校服务",systemImage: url.scheme == "https" ? "lock" : "network")
                            .font(.caption2).foregroundStyle(.secondary).padding(5).frame(maxWidth: .infinity).background(.bar)
                    }
                }
                .confirmationDialog("将查询结果替换本机对应数据？",isPresented: $confirmCapture,titleVisibility: .visible) {
                    Button("保存到原生页面") { commit() }
                    Button("取消",role: .cancel) { pending = nil }
                } message: { Text("仅替换当前课表、成绩或考试列表。请先在学校页面选择正确学期并完成查询。") }
                .alert(Text(message?.title ?? ""), isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) { Button("好") { message = nil } } message: { Text(message?.text ?? "") }
            }
        }
    }
    private func capture() async {
        capturing = true; defer { capturing = false }
        do { pending = try await browser.capture(); confirmCapture = true }
        catch { message = Message(title: "未能读取",text: error.localizedDescription) }
    }
    private func commit() {
        defer { pending = nil }
        do {
            switch pending {
            case .courses(let courses): try store.importCourses(courses)
            case .tables(let tables):
                guard let kind = service.capture else { return }
                _ = try store.importTables(tables,kind: kind)
            case nil: return
            }
            message = Message(title: "已保存",text: "返回对应原生页面即可查看。")
        } catch { message = Message(title: "保存失败",text: error.localizedDescription) }
    }
}
