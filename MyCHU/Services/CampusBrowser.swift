import SwiftUI
import WebKit
import Combine

@MainActor
final class CampusBrowser: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
    enum CaptureResult { case courses([Course]); case tables([[[String]]]) }
    let webView: WKWebView
    let service: CampusService
    @Published var progress = 0.0
    @Published var isLoading = false
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var error: String?
    @Published var httpStatus: Int?
    @Published var currentURL: URL?
    @Published var downloadedFile: URL?
    private var observations: [NSKeyValueObservation] = []
    private var interruptionRetries = 0
    private var retryTask: Task<Void,Never>?
    private var downloadURLs: [ObjectIdentifier: URL] = [:]

    init(service: CampusService, startURL: URL? = nil) {
        self.service = service
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        config.defaultWebpagePreferences.preferredContentMode = service.capture != nil ? .desktop : .recommended
        // EAMS deliberately serves HTTP in the upstream endpoint registry.
        config.upgradeKnownHostsToHTTPS = false
        config.preferences.inactiveSchedulingPolicy = .none
        webView = WKWebView(frame: CGRect(x: 0,y: 0,width: 1024,height: 768),configuration: config)
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.isInspectable = false
        // Keep the system user agent, including the installed WebKit version.
        // Desktop content mode is enough for legacy academic pages.
        observations = [
            webView.observe(\.estimatedProgress,options: [.new]) { [weak self] view,_ in
                DispatchQueue.main.async { self?.progress = view.estimatedProgress }
            },
            webView.observe(\.isLoading,options: [.new]) { [weak self] view,_ in
                DispatchQueue.main.async { self?.isLoading = view.isLoading }
            }
        ]
        if let url = startURL ?? service.url { load(url) }
    }
    func load(_ url: URL) {
        retryTask?.cancel()
        error = nil; httpStatus = nil; interruptionRetries = 0
        webView.load(Self.request(url))
    }
    func stop() { retryTask?.cancel(); retryTask = nil; webView.stopLoading() }
    static func request(_ url: URL) -> URLRequest {
        var request = URLRequest(url: url,cachePolicy: .reloadIgnoringLocalCacheData,timeoutInterval: 40)
        request.setValue("zh-CN,zh;q=0.9",forHTTPHeaderField: "Accept-Language")
        if url.host == "bkjw.chd.edu.cn" {
            request.setValue("close",forHTTPHeaderField: "Connection")
            request.setValue("http://bkjw.chd.edu.cn/eams/home.action",forHTTPHeaderField: "Referer")
        }
        return request
    }
    func webView(_ webView: WKWebView,didStartProvisionalNavigation navigation: WKNavigation!) {
        error = nil; httpStatus = nil; currentURL = webView.url
    }
    func webView(_ webView: WKWebView,didReceiveServerRedirectForProvisionalNavigation navigation: WKNavigation!) {
        currentURL = webView.url
    }
    func webView(_ webView: WKWebView,didFinish navigation: WKNavigation!) {
        currentURL = webView.url
        canGoBack = webView.canGoBack; canGoForward = webView.canGoForward
    }
    func webView(_ webView: WKWebView,didFailProvisionalNavigation navigation: WKNavigation!,withError error: Error) { failed(error) }
    func webView(_ webView: WKWebView,didFail navigation: WKNavigation!,withError error: Error) { failed(error) }
    private func failed(_ error: Error) {
        let failure = error as NSError
        let code = failure.code
        guard !(failure.domain == NSURLErrorDomain && code == NSURLErrorCancelled) else { return }
        if failure.domain == NSURLErrorDomain, code == NSURLErrorNetworkConnectionLost, interruptionRetries == 0,
           let url = webView.url ?? service.url, url.host == "bkjw.chd.edu.cn" {
            interruptionRetries += 1
            retryTask = Task { @MainActor [weak self] in
                do { try await Task.sleep(for: .milliseconds(1500)) } catch { return }
                guard let self, !Task.isCancelled else { return }
                self.webView.load(Self.request(url))
            }
            return
        }
        self.error = error.localizedDescription
        isLoading = false
    }
    func webView(_ webView: WKWebView,decidePolicyFor action: WKNavigationAction,decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { decisionHandler(.cancel); return }
        if ["http","https","about"].contains(url.scheme?.lowercased() ?? "") {
            if action.targetFrame?.isMainFrame == true, url.host == "bkjw.chd.edu.cn",
               action.request.httpMethod == "GET", action.request.value(forHTTPHeaderField: "Connection")?.lowercased() != "close" {
                var request = action.request
                request.setValue("close",forHTTPHeaderField: "Connection")
                decisionHandler(.cancel)
                webView.load(request)
                return
            }
            decisionHandler(action.shouldPerformDownload ? .download : .allow)
        } else {
            // An external application is opened only following a user gesture.
            self.error = "此链接需要其他客户端，当前原生版本暂不支持。"
            decisionHandler(.cancel)
        }
    }
    func webView(_ webView: WKWebView,decidePolicyFor response: WKNavigationResponse,decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if response.isForMainFrame, let http = response.response as? HTTPURLResponse {
            httpStatus = http.statusCode
            if http.statusCode >= 400 { error = "学校服务返回 HTTP \(http.statusCode)，可打开学校网页检查。" }
        }
        decisionHandler(response.canShowMIMEType ? .allow : .download)
    }
    func webView(_ webView: WKWebView,createWebViewWith configuration: WKWebViewConfiguration,for action: WKNavigationAction,windowFeatures: WKWindowFeatures) -> WKWebView? {
        if action.targetFrame == nil { webView.load(action.request) }
        return nil
    }
    func webView(_ webView: WKWebView,navigationAction: WKNavigationAction,didBecome download: WKDownload) { download.delegate = self }
    func webView(_ webView: WKWebView,navigationResponse: WKNavigationResponse,didBecome download: WKDownload) { download.delegate = self }
    func download(_ download: WKDownload,decideDestinationUsing response: URLResponse,suggestedFilename: String,completionHandler: @escaping (URL?) -> Void) {
        do {
            let directory = URL.documentsDirectory.appending(path: "Downloads",directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: directory,withIntermediateDirectories: true)
            let name = URL(fileURLWithPath: suggestedFilename).lastPathComponent
            let url = directory.appending(path: UUID().uuidString.prefix(8) + "-" + (name.isEmpty ? "download" : name))
            downloadURLs[ObjectIdentifier(download)] = url
            completionHandler(url)
        } catch { self.error = error.localizedDescription; completionHandler(nil) }
    }
    func downloadDidFinish(_ download: WKDownload) { downloadedFile = downloadURLs.removeValue(forKey: ObjectIdentifier(download)) }
    func download(_ download: WKDownload,didFailWithError error: Error,resumeData: Data?) {
        if let file = downloadURLs.removeValue(forKey: ObjectIdentifier(download)) { try? FileManager.default.removeItem(at: file) }
        self.error = error.localizedDescription
    }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { error = "网页进程已结束，请重新加载。" }

    func capture() async throws -> CaptureResult {
        guard let host = webView.url?.host?.lowercased(), ["bkjw.chd.edu.cn","yjs.chd.edu.cn"].contains(host),
              let kind = service.capture else {
            throw ImportFailure.message("教务会话尚未就绪，请重新同步。")
        }
        if kind == .schedule {
            guard let file = Bundle.main.url(forResource: "EAMSSnapshot", withExtension: "js") else {
                throw ImportFailure.message("缺少课表解析资源，请重新安装 App。")
            }
            let script = try String(contentsOf: file,encoding: .utf8)
            let value = try await webView.evaluateJavaScript(script)
            guard let text = value as? String, let data = text.data(using: .utf8) else {
                throw ImportFailure.message("教务接口尚未返回可识别的课表对象。")
            }
            return .courses(try ScheduleParser.parse(data))
        }
        let script = AcademicSync.script("AcademicTables")
        let value = try await webView.evaluateJavaScript(script)
        guard let text = value as? String, text.utf8.count < 5_000_000,
              let bytes = text.data(using: .utf8), let tables = try? JSONDecoder().decode([[[String]]].self,from: bytes) else {
            throw ImportFailure.message("未能读取教务表格，请重新同步。")
        }
        return .tables(tables)
    }
    static func clearSession() async {
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        await WKWebsiteDataStore.default().removeData(ofTypes: types,modifiedSince: .distantPast)
    }
}

struct CampusWebView: UIViewRepresentable {
    @ObservedObject var browser: CampusBrowser
    func makeUIView(context: Context) -> WKWebView { browser.webView }
    func updateUIView(_ view: WKWebView,context: Context) {}
}
