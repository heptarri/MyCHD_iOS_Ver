import Foundation
import Observation
import WebKit

struct AcademicSemester: Decodable, Identifiable {
    let id: String
    let label: String
}
private struct SemesterContext: Decodable {
    let semesterId: String
    let semesterLabel: String
    let semesters: [AcademicSemester]
}

/// EAMS executes its own AJAX requests in the shared, root-hosted WebKit client.
/// Authentication is presented in a sheet; official websites remain available.
@MainActor @Observable
final class AcademicSync {
    static let shared = AcademicSync()
    private(set) var busy = false
    private(set) var status = "登录后即可同步学校数据"
    private(set) var error: String?
    private(set) var needsLogin = false
    private(set) var browser: CampusBrowser?
    var websiteService: CampusService?
    private(set) var activeServiceID: String?
    private(set) var diagnostic = ""
    private var pageReportsEmpty = false
    private(set) var semesters: [AcademicSemester] = []
    var semesterID = ""
    private var revision = UUID()
    private var completed: Set<String> = []
    private var cacheOwners: [String: String] = [:]
    private(set) var lastSuccess: [String: Date] = [:]
    private(set) var semesterOwner = ""
    private(set) var resultServiceID: String?

    func reset() {
        revision = UUID()
        browser?.stop()
        browser = nil; busy = false; needsLogin = false
        completed = []; cacheOwners = [:]; lastSuccess = [:]; semesters = []; semesterID = ""; semesterOwner = ""
        websiteService = nil; activeServiceID = nil; resultServiceID = nil; diagnostic = ""; pageReportsEmpty = false
        error = nil; status = "已退出学校会话"
    }
    func cancel() {
        revision = UUID(); browser?.stop(); browser = nil
        busy = false; needsLogin = false; activeServiceID = nil; error = nil
        status = "已取消同步，保留本机数据"
    }
    func sync(_ service: CampusService, store: AcademicStore, force: Bool = true) async {
        guard !store.isDemo, !busy, let kind = service.capture else { return }
        guard force || !completed.contains(service.id) || cacheOwners[kind.rawValue] != service.id else { return }
        if semesterOwner != service.id { semesters = []; semesterID = ""; semesterOwner = service.id }
        let token = UUID(); revision = token
        busy = true; error = nil; needsLogin = false
        activeServiceID = service.id; resultServiceID = service.id; diagnostic = "建立教务会话"
        status = "正在连接学校教务系统…"
        let seed = service.url?.host == "bkjw.chd.edu.cn" ? CampusService.named("schedule").url : service.url
        let client = CampusBrowser(service: service, startURL: seed)
        browser = client
        defer {
            if revision == token { busy = false; needsLogin = false; browser?.stop(); browser = nil; activeServiceID = nil }
        }
        do {
            try await wait(client, token: token) { view in
                let host = view.url?.host ?? ""
                return host == "bkjw.chd.edu.cn" || host == "yjs.chd.edu.cn"
            }
            if kind != .schedule, let target = service.url, target != seed {
                status = "正在请求教务查询接口…"
                client.load(target)
                do {
                    try await wait(client, token: token) { view in view.url?.path == target.path }
                } catch {
                    // Upstream EAMS occasionally returns 500 on the overview while
                    // its exam detail endpoint remains available.
                    guard service.id == "exams", client.httpStatus.map({ $0 >= 500 }) == true else { throw error }
                }
            }
            if kind == .schedule {
                status = "正在查询个人课表…"
                try await wait(client, token: token) { view in
                    _ = try? await view.evaluateJavaScript(Self.script("EAMSOpen"))
                    return (try? await view.evaluateJavaScript(Self.script("EAMSReady"))) as? Bool == true
                }
                // The calendar initializes through its own AJAX request after load.
                try await wait(client,token: token) { _ in
                    try await self.readSemesters(client)
                    return !self.semesterID.isEmpty
                }
                try await Task.sleep(for: .milliseconds(800))
                try check(token)
                _ = try await client.webView.evaluateJavaScript(Self.script("EAMSGuard"))
                let semester = String(data: try JSONEncoder().encode(semesterID), encoding: .utf8)!
                let query = "(\(Self.script("EAMSQuery")))(\(semester))"
                guard (try await client.webView.evaluateJavaScript(query)) as? Bool == true else {
                    throw ImportFailure.message("教务课表查询结构发生变化，未修改本机课表。")
                }
                try await Task.sleep(for: .milliseconds(500))
                try check(token)
                var snapshot: [Course]?
                try await wait(client, token: token) { view in
                    if let failure = try await view.evaluateJavaScript("window.__mychuScheduleQueryError || null") as? String {
                        throw ImportFailure.message(failure)
                    }
                    guard (try? await view.evaluateJavaScript(Self.script("EAMSTableReady"))) as? Bool == true else { return false }
                    if case .courses(let courses) = try await client.capture() { snapshot = courses; return true }
                    return false
                }
                guard let snapshot else { throw ImportFailure.message("学校未返回有效课表。") }
                try check(token)
                try store.importCourses(snapshot)
            } else {
                if kind == .exams && service.id == "exams" {
                    status = "正在读取考试学期与全部批次…"
                    if client.httpStatus.map({ $0 < 400 }) ?? true { try await readSemesters(client) }
                    let selected = semesterID
                    var parts = URLComponents(string: "http://bkjw.chd.edu.cn/eams/stdExamTable!examTable.action")!
                    parts.queryItems = [URLQueryItem(name: "examBatch.id",value: "0"), URLQueryItem(name: "_",value: String(Date().timeIntervalSince1970))]
                    if !selected.isEmpty { parts.queryItems?.append(.init(name: "semester.id",value: selected)) }
                    client.load(parts.url!)
                    try await wait(client, token: token) { view in view.url?.path.contains("!examTable.action") == true }
                }
                status = kind == .grades ? "正在解析成绩与学分…" : "正在解析考试时间与考场…"
                var result: [[[String]]]?
                try await wait(client,token: token) { _ in
                    guard case .tables(let tables) = try await client.capture(),
                          Self.hasTable(tables,kind: kind),
                          Self.hasRecords(tables, kind: kind) || self.pageReportsEmpty else { return false }
                    result = tables; return true
                }
                guard let result else { throw ImportFailure.message("教务系统未返回可识别的数据表。") }
                try check(token)
                _ = try store.importTables(result, kind: kind, allowVerifiedEmpty: true)
            }
            try check(token)
            cacheOwners[kind.rawValue] = service.id
            completed.insert(service.id); lastSuccess[service.id] = Date()
            status = "同步完成，已保存到本机"
        } catch {
            if revision == token {
                if error is CancellationError {
                    self.error = nil
                    status = "已取消同步，保留本机数据"
                } else {
                    self.error = "\(diagnostic)：\(error.localizedDescription)"
                    status = "同步未完成，本机数据已保留"
                }
            }
        }
    }
    private func readSemesters(_ client: CampusBrowser) async throws {
        var text = try await client.webView.evaluateJavaScript(Self.script("EAMSSemesters")) as? String
        if text == nil || semesters.isEmpty {
            let fallback = try await client.webView.evaluateJavaScript("""
            (() => {
              const select=document.querySelector('select[name="semester.id"]');
              if(!select) return null;
              return JSON.stringify({semesterId:select.value,semesterLabel:select.selectedOptions[0]?.textContent || '',
                semesters:[...select.options].filter(o=>o.value).map(o=>({id:o.value,label:o.textContent.trim()}))});
            })()
            """) as? String
            if let fallback { text = fallback }
        }
        if let text, let bytes = text.data(using: .utf8), let context = try? JSONDecoder().decode(SemesterContext.self,from: bytes) {
            semesters = context.semesters
            if semesterID.isEmpty { semesterID = context.semesterId }
        }
    }
    private func check(_ token: UUID) throws {
        guard revision == token, !Task.isCancelled else { throw CancellationError() }
    }
    private struct PageState: Decodable {
        let authentication: Bool
        let risk: Bool
        let serverError: Bool
        let empty: Bool
        let ready: Bool
    }
    static func hasTable(_ tables: [[[String]]], kind: CampusService.Capture) -> Bool {
        tables.contains { AcademicStore.tableHeader(in: $0, kind: kind) != nil }
    }
    static func hasRecords(_ tables: [[[String]]], kind: CampusService.Capture? = nil) -> Bool {
        for rows in tables {
            let headerIndex: Int?
            if let kind { headerIndex = AcademicStore.tableHeader(in: rows, kind: kind) }
            else { headerIndex = AcademicStore.tableHeader(in: rows, kind: .grades) ?? AcademicStore.tableHeader(in: rows, kind: .exams) }
            guard let header = headerIndex,
                  let column = rows[header].firstIndex(where: { ["课程名称", "课程名"].contains(AcademicStore.normalizeHeader($0)) }) else { continue }
            if rows.dropFirst(header + 1).contains(where: { row in
                column < row.count && AcademicStore.isRecordName(row[column])
            }) { return true }
        }
        return false
    }
    private func wait(_ client: CampusBrowser, token: UUID, condition: (WKWebView) async throws -> Bool) async throws {
        var elapsed = 0.0
        var loginElapsed = 0.0
        var scriptFailure: String?
        var checkpoint = ContinuousClock.now
        while elapsed < 45 && loginElapsed < 300 {
            try check(token)
            if let failure = client.error { throw ImportFailure.message(failure) }
            let view = client.webView
            // Never include CAS tickets, query strings or student data in diagnostics.
            if let url = view.url { diagnostic = (url.host ?? "") + url.path }
            var state: PageState?
            if !view.isLoading {
                do {
                    if let text = try await view.evaluateJavaScript(Self.script("AcademicPageState")) as? String {
                        state = try JSONDecoder().decode(PageState.self,from: Data(text.utf8))
                    }
                } catch { scriptFailure = error.localizedDescription }
            }
            pageReportsEmpty = state?.empty == true
            let auth = Self.isAuthenticationURL(view.url) || state?.authentication == true
            needsLogin = auth
            let now = ContinuousClock.now
            let duration = checkpoint.duration(to: now).components
            let seconds = Double(duration.seconds) + Double(duration.attoseconds) / 1e18
            checkpoint = now
            if auth { status = "请完成学校登录，随后会自动继续同步"; loginElapsed += seconds }
            else { elapsed += seconds }
            if state?.risk == true { throw ImportFailure.message("教务系统提示访问过于频繁，请稍候再试。") }
            if state?.serverError == true { throw ImportFailure.message("教务系统返回服务器错误页，请稍后重试。") }
            if !view.isLoading && !auth && state?.ready == true {
                if try await condition(view) { return }
            }
            try await Task.sleep(for: .milliseconds(350))
        }
        let detail = scriptFailure.map { " 页面脚本未能执行：" + $0 } ?? ""
        throw ImportFailure.message(needsLogin ? "学校登录已超时，请重新同步。" : "未取得预期教务数据，请检查校园网或 VPN，或打开教务网页检查登录状态。" + detail)
    }
    static func isAuthenticationURL(_ url: URL?) -> Bool {
        guard let url else { return false }
        let host = url.host?.lowercased() ?? ""
        return host == "ids.chd.edu.cn" || host == "identity.chd.edu.cn" ||
            (["bkjw.chd.edu.cn", "yjs.chd.edu.cn"].contains(host) && url.path.lowercased().contains("login"))
    }
    static func script(_ name: String) -> String {
        guard let url = Bundle.main.url(forResource: name, withExtension: "js"), let text = try? String(contentsOf: url, encoding: .utf8) else { return "null" }
        return text
    }
}
