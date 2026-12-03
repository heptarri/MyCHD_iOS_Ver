import SwiftUI

struct AcademicSyncControls: View {
    @Environment(AcademicStore.self) private var store
    @State private var sync = AcademicSync.shared
    let service: CampusService
    private var isCurrent: Bool { sync.activeServiceID == service.id }
    private var isSyncing: Bool { sync.busy && isCurrent }
    var body: some View {
        Section {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { statusLabel; Spacer(minLength: 12); refreshButton }
                VStack(alignment: .leading, spacing: 12) { statusLabel; refreshButton }
            }
            if sync.busy && !isCurrent {
                Label("正在同步其他教务数据，请稍候", systemImage: "clock")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if let error = sync.error, !sync.busy, sync.resultServiceID == service.id {
                Label {
                    Text(error).textSelection(.enabled)
                } icon: { Image(systemName: "exclamationmark.triangle") }
                .font(.footnote).foregroundStyle(.secondary)
                .accessibilityIdentifier("sync-error-\(service.id)")
            }
            if (service.capture == .schedule || service.id == "exams") && sync.semesterOwner == service.id && !sync.semesters.isEmpty && !sync.busy {
                Picker("查询学期", selection: $sync.semesterID) {
                    ForEach(sync.semesters) { Text($0.label).tag($0.id) }
                }
            }
            Button("打开教务网页", systemImage: "globe") {
                sync.cancel()
                sync.websiteService = service
            }.accessibilityIdentifier("website-\(service.id)")
            if isSyncing { Button("取消同步", role: .cancel) { sync.cancel() }.accessibilityIdentifier("cancel-sync-\(service.id)") }
        } footer: {
            Text(store.isDemo ? "演示模式不会请求个人数据。" : "同步成功后可离线查看。查询失败时保留本机记录，也可打开学校网页继续使用。")
        }

    }
    private var statusLabel: some View {
        HStack(alignment: .top, spacing: 12) {
            if isSyncing { ProgressView().accessibilityLabel("正在同步") }
            else { Image(systemName: "arrow.triangle.2.circlepath").foregroundStyle(.tint).accessibilityHidden(true) }
            VStack(alignment: .leading, spacing: 5) {
                Text(isSyncing ? sync.status : "学校数据同步").font(.subheadline.weight(.medium))
                if let date = sync.lastSuccess[service.id] {
                    Text("更新于 \(date.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("登录学校账号后查询").font(.caption).foregroundStyle(.secondary)
                }
            }.fixedSize(horizontal: false, vertical: true)
        }
    }
    private var refreshButton: some View {
        Button("刷新", systemImage: "arrow.clockwise") { Task { await sync.sync(service, store: store) } }
            .buttonStyle(.bordered).controlSize(.large)
            .disabled(sync.busy || store.isDemo).accessibilityIdentifier("sync-\(service.id)")
    }
}

// Section is a structural container in List. Present sheets and start the task
// from the enclosing list, whose lifetime does not depend on visible cells.
private enum AcademicPresentation: Identifiable, Equatable {
    case authentication
    case website(CampusService)
    var id: String {
        switch self {
        case .authentication: "authentication"
        case .website(let service): "website-" + service.id
        }
    }
}
private struct AcademicSyncPresenter: ViewModifier {
    @Environment(AcademicStore.self) private var store
    @State private var sync = AcademicSync.shared
    let service: CampusService
    private var presentation: Binding<AcademicPresentation?> {
        Binding(get: {
            if sync.needsLogin && sync.activeServiceID == service.id { return .authentication }
            if let website = sync.websiteService, website.id == service.id { return .website(website) }
            return nil
        }, set: { value in
            if value == nil {
                if sync.needsLogin && sync.activeServiceID == service.id { sync.cancel() }
                if sync.websiteService?.id == service.id { sync.websiteService = nil }
            }
        })
    }
    func body(content: Content) -> some View {
        content
            .task { await sync.sync(service, store: store, force: false) }
            .sheet(item: presentation) { destination in
                switch destination {
                case .authentication: AuthenticationSheet().interactiveDismissDisabled(sync.busy)
                case .website(let website): ServiceWebScreen(service: website)
                }
            }
    }
}
extension View {
    func academicSync(_ service: CampusService) -> some View { modifier(AcademicSyncPresenter(service: service)) }
}

struct AuthenticationSheet: View {
    @State private var sync = AcademicSync.shared
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Text("请在学校官方认证页登录，验证完成后自动返回。").font(.caption).foregroundStyle(.secondary).padding()
                if sync.needsLogin, let browser = sync.browser {
                    CampusWebView(browser: browser)
                } else { ProgressView("正在完成学校认证…").frame(maxWidth: .infinity,maxHeight: .infinity) }
            }
            .navigationTitle("学校身份认证").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("取消") { sync.cancel() } } }
        }
    }
}

struct NativeServiceScreen: View {
    @Environment(\.dismiss) private var dismiss
    let service: CampusService
    var body: some View {
        NavigationStack {
            Group {
                if service.capture == .grades { GradesView(service: service) }
                else if service.capture == .exams { ExamsView(service: service) }
                else if service.capture == .schedule {
                    List {
                        AcademicSyncControls(service: service)
                        Section {
                            Text("同步完成后，在“课表”标签中查看日程与周历。").foregroundStyle(.secondary)
                            Text("首次同步后，请在“我的”中核对第一周周一，以便正确计算教学周。").font(.caption).foregroundStyle(.secondary)
                        }
                    }.navigationTitle("同步课表").academicSync(service)
                } else {
                    ContentUnavailableView(service.name,systemImage: service.symbol,description: Text(service.limitation ?? "该服务的原生接口尚未接入，可从校园服务打开学校网页。"))
                        .navigationTitle(service.name)
                }
            }
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { if AcademicSync.shared.busy { AcademicSync.shared.cancel() }; dismiss() } } }
        }
    }
}
