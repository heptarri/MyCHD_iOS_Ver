import Foundation
import Observation

/// 空闲充电桩的状态源。首屏用站点全校快照（1 个请求），手动刷新走 `/api/pile` 逐批查询。
/// 无轮询：进入页面时加载，下拉 / 点刷新时主动查询。
@MainActor @Observable
final class ChargingPileStore {
    static let shared = ChargingPileStore()

    private(set) var catalog: ChargingPileCatalog?
    private(set) var statuses: [String: ChargingPileDeviceStatus] = [:]
    private(set) var failures: [String: String] = [:]
    private(set) var isRefreshing = false
    private(set) var banner: String?
    private(set) var completed = 0
    private(set) var total = 0
    private(set) var updatedAt: Date?

    static let catalogURL = URL(string: "https://chd-charge.pages.dev/catalog.json")!
    static let snapshotURL = URL(string: "https://chd-charge.pages.dev/api/snap?area=all")!
    static let pileURL = URL(string: "https://chd-charge.pages.dev/api/pile")!

    func status(for device: ChargingPileDevice) -> ChargingPileDeviceStatus? { statuses[device.id] }
    func failure(for device: ChargingPileDevice) -> String? { failures[device.id] }

    func availability(for device: ChargingPileDevice) -> ChargingPileAvailability {
        guard let status = statuses[device.id] else { return .unknown }
        return status.freeSlots > 0 ? .free : .occupied
    }

    /// 至少载入一份目录：内置快照优先，随后用站点目录刷新（站点加桩无需发版）。
    func ensureCatalog() async {
        if catalog != nil { return }
        if let url = Bundle.main.url(forResource: "ChargingPileCatalog", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let doc = try? ChargingPileCatalog.parse(data) {
            catalog = doc
        }
        if let data = try? await Network.fetch(Self.catalogURL),
           let doc = try? ChargingPileCatalog.parse(data) {
            catalog = doc
        }
    }

    /// 用全校快照铺满首屏。
    func refreshSnapshot() async {
        guard let catalog else { return }
        do {
            let data = try await Network.fetch(Self.snapshotURL)
            guard let snapshot = try? ChargingPileSnapshot.parse(data) else { return }
            let areaByKey = Dictionary(uniqueKeysWithValues: catalog.areas.map { ($0.key, $0) })
            for snapArea in snapshot.areas {
                guard let area = areaByKey[snapArea.key] else { continue }
                let at = snapArea.sampledAt ?? Date()
                for device in catalog.devices(in: area) {
                    if let slots = snapArea.devices[device.id] {
                        statuses[device.id] = ChargingPileDeviceStatus(slots: slots, fetchedAt: at)
                    }
                }
            }
            updatedAt = statuses.values.map(\.fetchedAt).max()
        } catch { /* 保留已有数据 */ }
    }

    /// 主动刷新：按站点契约逐批 POST `/api/pile`（同源 12 台/批、双通道）。
    func refreshAll(force: Bool = true) async {
        guard let catalog, !isRefreshing else { return }
        let batches = Self.makeBatches(catalog.devices)
        guard !batches.isEmpty else { return }
        isRefreshing = true; completed = 0; total = catalog.devices.count; banner = nil
        defer { isRefreshing = false }

        await withTaskGroup(of: (ids: [String], results: [String: ChargingPileQueryResult])?.self) { group in
            var iterator = batches.makeIterator()
            let lanes = 2
            func launch() {
                guard let batch = iterator.next() else { return }
                group.addTask {
                    let ids = batch.ids
                    do {
                        let data = try await Network.postPile(ids: ids, source: batch.source, fresh: force)
                        let results = (try? ChargingPileQueryResult.parse(data)) ?? [:]
                        return (ids, results)
                    } catch {
                        return (ids, [:])
                    }
                }
            }
            for _ in 0..<min(lanes, batches.count) { launch() }
            while let result = await group.next() {
                guard let result else { continue }
                apply(result.ids, results: result.results)
                launch()
            }
        }
        updatedAt = statuses.values.map(\.fetchedAt).max()
    }

    private func apply(_ ids: [String], results: [String: ChargingPileQueryResult]) {
        for id in ids {
            switch results[id] {
            case .slots(let slots):
                statuses[id] = ChargingPileDeviceStatus(slots: slots, fetchedAt: Date())
                failures[id] = nil
            case .failure(let message):
                // 与站点口径一致：查询失败清空状态、显示「未知」，不保留上一次绿点。
                statuses[id] = nil
                failures[id] = message
            case nil:
                failures[id] = "设备状态未知"
            }
            completed += 1
        }
    }

    private static func makeBatches(_ devices: [ChargingPileDevice]) -> [(source: String?, ids: [String])] {
        var bySource: [String: [String]] = [:]
        for device in devices { bySource[device.source, default: []].append(device.id) }
        var batches: [(source: String?, ids: [String])] = []
        for source in bySource.keys.sorted() {
            let ids = bySource[source] ?? []
            for start in stride(from: 0, to: ids.count, by: 12) {
                let slice = Array(ids[start..<min(start + 12, ids.count)])
                batches.append((source == "zm" ? nil : source, slice))
            }
        }
        return batches
    }
}

/// 非隔离网络层：只负责 HTTP 往返，不触碰 UI 状态。
enum Network {
    static func fetch(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return data
    }

    static func postPile(ids: [String], source: String?, fresh: Bool) async throws -> Data {
        var request = URLRequest(url: ChargingPileStore.pileURL)
        request.httpMethod = "POST"
        request.timeoutInterval = 25
        request.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        // 站点 Worker 校验同源头，原生客户端不受 CORS 限制，直接带上即可。
        request.setValue("https://chd-charge.pages.dev", forHTTPHeaderField: "Origin")
        request.setValue("https://chd-charge.pages.dev/", forHTTPHeaderField: "Referer")
        var body: [String: Any] = ["ids": ids]
        if let source, source != "zm" { body["src"] = source }
        if fresh { body["fresh"] = true }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return data
    }
}
